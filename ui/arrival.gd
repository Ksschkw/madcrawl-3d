class_name Arrival
extends CanvasLayer
## How every floor begins. First the words: a memory, if you have just died, then a quote, as the
## first Madcrawl did on the way down. Then you are inside a capsule high on the wall, seeing
## green: you punch the glass until it gives, the camera comes out to watch you drop to the floor,
## and it settles behind your shoulder.
## A tap moves the words on; a tap during the break-out skips it.

const HAND := preload("res://assets/fonts/CabinSketch.ttf")
const HEADS := {&"memory": "A MEMORY SURFACES", &"note": "A TORN NOTE", &"order": "AN ORDER", &"letter": "AN OLD LETTER"}
const EYE := 1.88                ## how high you look from, stood in the capsule

var main: Node
var row: CapsuleRow
var _stand := Vector3.ZERO       ## where you end up
var _face := Vector3.FORWARD     ## the way the capsules look
var _yaw := 0.0
var _pages: Array = []           ## the cards still to show: {head, words, by}
var _page := {}
var _t := 0.0                    ## since this card, or the break-out, began
var _phase := &"idle"            ## card, break, done
var _card: Control
var _cover := 1.0                ## how black the card is
var _liquid := 0.0               ## how much of the screen is under the green
var _flash := 0.0
var _cam: Camera3D
var _rig: Node3D                 ## the two fists, on the camera
var _fists: Array[Node3D] = []
var _body: PlayerBody            ## you, seen from outside once the glass has gone
var _pace := Vector3.ZERO        ## how fast that body is walking
var _shake := 0.0
var _airborne := false           ## the body outside is between the capsule and the floor
var _rng := RandomNumberGenerator.new()


## Only a real game: the test runs walk straight in.
static func wanted() -> bool:
	var args := OS.get_cmdline_user_args()
	return (args.is_empty() or args.has("--arrivalshot")) and not Lab.active


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS


## Stands the capsules in the start room (floor 1) or places you under the summon shaft (floor 2+).
func setup(world: Node) -> void:
	main = world
	var map: DungeonMap = main.map
	if main.depth == 1:
		var plan := CapsuleRow.plan(map)
		row = CapsuleRow.make(map, plan)
		main.add_child(row)
		_face = plan.face
		_yaw = atan2(-_face.x, -_face.z)
		_stand = (plan.land as Vector3) + Vector3(0, 0.15, 0)
	else:
		_stand = map.world_of(map.start) + Vector3(0, 0.15, 0)
		var away := map.world_of(map.exit) - _stand
		away.y = 0.0
		_face = away.normalized() if away.length_squared() > 0.01 else Vector3.FORWARD
		_yaw = atan2(-_face.x, -_face.z)
	var player: Player = main.player
	player.position = _stand
	player.rotation.y = _yaw
	# nothing of the floor's should stand where you come out
	for thing: Node3D in get_tree().get_nodes_in_group(&"breakables"):
		if Vector2(_stand.x - thing.global_position.x, _stand.z - thing.global_position.z).length() < 1.8:
			thing.queue_free()
	visible = false


func begin() -> void:
	visible = true
	if Profile.data.get("memory_due", false) or OS.get_cmdline_user_args().has("--arrivalshot"):
		var seen := int(Profile.data.get("memories", 0))
		var memory := Story.memory(seen)
		_pages.append({"head": HEADS[memory[0]], "words": memory[1], "by": ""})
		if OS.get_cmdline_user_args().is_empty():
			Profile.data["memory_due"] = false
			Profile.data["memories"] = seen + 1
			Profile.save()
	var quote := Quotes.pick(main.depth == 1)
	_pages.append({"head": "", "words": "\"%s\"" % quote[0], "by": quote[1]})
	_card = Control.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.draw.connect(_paint)
	add_child(_card)
	_next_page()
	_phase = &"card"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.hud.visible = false
	# a few frames of the world behind the black, for the sight lines and your footing, then hold it
	for i in 12:
		await get_tree().process_frame
	if _phase == &"card":
		get_tree().paused = true
		main.player.visible = false
	if OS.get_cmdline_user_args().has("--arrivalshot"):
		_shots()


func _next_page() -> void:
	_page = _pages.pop_front()
	_t = 0.0
	Sfx.play(&"ui_praise" if _page.head != "" else &"ui_pick", -10.0, 0.6)


func _input(event: InputEvent) -> void:
	if _phase == &"idle" or _phase == &"done":
		return
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventJoypadButton and event.pressed)
	get_viewport().set_input_as_handled()
	if not press or _t < 0.45:
		return
	_advance()


func _advance() -> void:
	if _phase == &"card":
		if _pages.is_empty():
			if main.depth == 1:
				_break_out()
			else:
				_summon_in()
		else:
			_next_page()
	elif _phase == &"break":
		return


func _process(delta: float) -> void:
	if _phase == &"idle" or _phase == &"done":
		return
	delta = minf(delta / maxf(Engine.time_scale, 0.02), 1.0 / 20.0)
	_t += delta
	_shake = maxf(0.0, _shake - delta * 3.0)
	_flash = maxf(0.0, _flash - delta * 3.5)
	if _cam and _rig:
		_cam.h_offset = sin(_t * 61.0) * _shake * _shake * 0.05
		_cam.v_offset = cos(_t * 47.0) * _shake * _shake * 0.05
	if _card:
		_card.queue_redraw()
	if _body and _phase == &"break":
		_body.drive(delta, {"velocity": _pace, "on_floor": not _airborne, "aim_yaw": _yaw, "combat": false,
				"guarding": false, "roll_dir": Vector3.ZERO, "dead": false})


# --- the words ----------------------------------------------------------------------------------

func _paint() -> void:
	var s := _card.size
	var u := minf(s.x / 1280.0, s.y / 800.0)
	if _liquid > 0.001:
		_paint_liquid(s, u)
	if _flash > 0.001:
		_card.draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 1.0, 0.85, _flash * 0.7))
	if _cover <= 0.001:
		return
	var memory: bool = _page.head != ""
	var ink := Color(0.01, 0.03, 0.03) if memory else Color(0.012, 0.008, 0.012)
	_card.draw_rect(Rect2(Vector2.ZERO, s), Color(ink, _cover))
	if _phase != &"card":
		return
	var shown := clampf(_t * 1.4, 0.0, 1.0) * _cover
	var width := minf(s.x * 0.82, 900.0 * u)
	var size := maxi(16, int(44.0 * u))
	var tall := HAND.get_multiline_string_size(_page.words, HORIZONTAL_ALIGNMENT_CENTER, width, size).y
	var left := (s.x - width) * 0.5
	var top := s.y * 0.46 - tall * 0.5
	var accent := Color("7ee8c8") if memory else Color("ffb648")
	var wob := sin(_t * 2.0) * 3.0 * u
	# a scratched rule above and below, with a mark in the middle of each
	for y: float in [top - 46.0 * u, top + tall + (84.0 if _page.by != "" else 46.0) * u]:
		var mid := Vector2(s.x * 0.5, y)
		for side: float in [-1.0, 1.0]:
			_card.draw_line(mid + Vector2(side * 22.0 * u, 0), mid + Vector2(side * (width * 0.3 + wob), side * 3.0 * u),
					Color(accent, 0.55 * shown), 2.5 * u, true)
		var r := 8.0 * u
		_card.draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -r), mid + Vector2(r, 0), mid + Vector2(0, r), mid + Vector2(-r, 0)]),
				Color(accent, shown))
	if memory:
		# it swims a little, as a thing half remembered
		Scrawl.draw(_card, _page.head, Vector2(s.x * 0.5 + sin(_t * 9.0) * 1.5 * u, top - 90.0 * u), 30.0 * u, Color(accent, shown), int(_t * 5.0) % 3, 0.1)
	var rise := (1.0 - shown) * 16.0 * u
	var words := Color(0.93, 0.9, 0.82, shown) if not memory else Color(0.82, 0.95, 0.9, shown)
	_card.draw_multiline_string(HAND, Vector2(left, top + HAND.get_ascent(size) + rise), _page.words,
			HORIZONTAL_ALIGNMENT_CENTER, width, size, -1, words)
	if _page.by != "":
		_card.draw_string(HAND, Vector2(left, top + tall + 52.0 * u + rise), "-  " + String(_page.by),
				HORIZONTAL_ALIGNMENT_RIGHT, width * 0.92, int(size * 0.8), Color(accent, shown))
	if _t > 1.0:
		var beat := 0.55 + 0.45 * sin(_t * 3.4)
		Scrawl.draw(_card, "TAP TO CONTINUE", Vector2(s.x * 0.5, s.y - 56.0 * u), 17.0 * u, Color(0.86, 0.83, 0.76, beat), 0, 0.11)


## Seen from inside the vat: everything green, the edges thick, bubbles going up past your eyes.
func _paint_liquid(s: Vector2, u: float) -> void:
	# it drains from the top down
	var top := s.y * (1.0 - _liquid)
	_card.draw_rect(Rect2(0, top, s.x, s.y - top), Color(0.15, 0.75, 0.35, 0.2))
	_card.draw_rect(Rect2(0, top, s.x, 7.0 * u), Color(0.8, 1.0, 0.85, 0.45 * float(_liquid < 0.999)))
	for i in 4:
		var w := (26.0 + i * 34.0) * u
		_card.draw_rect(Rect2(0, top, w, s.y - top), Color(0.02, 0.18, 0.09, 0.16))
		_card.draw_rect(Rect2(s.x - w, top, w, s.y - top), Color(0.02, 0.18, 0.09, 0.16))
	_rng.seed = 12
	for i in 34:
		var x := _rng.randf() * s.x
		var speed := _rng.randf_range(60.0, 170.0) * u
		var y := s.y - fposmod(_rng.randf() * s.y + _t * speed, s.y)
		var r := _rng.randf_range(2.0, 9.0) * u
		if y > top + r:
			var at := Vector2(x + sin(_t * 3.0 + i) * 6.0 * u, y)
			_card.draw_arc(at, r, 0.0, TAU, 14, Color(0.82, 1.0, 0.88, 0.5), 1.6 * u, true)
			_card.draw_circle(at + Vector2(-r, -r) * 0.35, r * 0.22, Color(1, 1, 1, 0.6))


# --- summoning in (floors 2+) -------------------------------------------------------------------

func _summon_in() -> void:
	_phase = &"break"
	_t = 0.0
	get_tree().paused = true
	var player: Player = main.player
	player.visible = false
	var ray := PhysicsRayQueryParameters3D.create(_stand + Vector3(0, 0.5, 0), _stand + Vector3(0, 14.0, 0))
	ray.exclude = [player.get_rid()]
	ray.collision_mask = ~DungeonView.SCENERY_LAYER
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	var ceil_y: float = hit.position.y if hit else (_stand.y + 4.8)
	var span := maxf(2.4, ceil_y - _stand.y + 0.2)

	var fx := Node3D.new()
	fx.process_mode = Node.PROCESS_MODE_ALWAYS
	main.add_child(fx)

	var hole := MeshInstance3D.new()
	var hole_m := CylinderMesh.new()
	hole_m.top_radius = 0.95
	hole_m.bottom_radius = 0.95
	hole_m.height = 0.08
	hole.mesh = hole_m
	hole.material_override = CapsuleRow._flat(Color(0.01, 0.015, 0.03), false)
	hole.position = Vector3(_stand.x, ceil_y - 0.03, _stand.z)
	fx.add_child(hole)

	var beam_mat := CapsuleRow._flat(Color(0.25, 0.72, 1.0, 0.48), true, BaseMaterial3D.CULL_DISABLED)
	var beam := MeshInstance3D.new()
	var beam_m := CylinderMesh.new()
	beam_m.top_radius = 0.68
	beam_m.bottom_radius = 0.76
	beam_m.height = span
	beam_m.cap_top = false
	beam_m.cap_bottom = false
	beam.mesh = beam_m
	beam.material_override = beam_mat
	beam.position = Vector3(_stand.x, _stand.y + span * 0.5 - 0.15, _stand.z)
	fx.add_child(beam)

	var core_mat := CapsuleRow._flat(Color(0.7, 0.95, 1.0, 0.72), true, BaseMaterial3D.CULL_DISABLED)
	var core := MeshInstance3D.new()
	var core_m := CylinderMesh.new()
	core_m.top_radius = 0.26
	core_m.bottom_radius = 0.32
	core_m.height = span
	core_m.cap_top = false
	core_m.cap_bottom = false
	core.mesh = core_m
	core.material_override = core_mat
	core.position = beam.position
	fx.add_child(core)

	var glow := OmniLight3D.new()
	glow.light_color = Color(0.35, 0.78, 1.0)
	glow.light_energy = 2.6
	glow.omni_range = 7.5
	glow.position = _stand + Vector3(0, 1.4, 0)
	fx.add_child(glow)

	_body = PlayerBody.make()
	if _body:
		_body.process_mode = Node.PROCESS_MODE_ALWAYS
		main.add_child(_body)
		_body.dress(player.armor_id)
		_body.global_position = _stand - Vector3(0, 0.15, 0)

	var side := _face.cross(Vector3.UP)
	var look := _stand + Vector3(0, 1.2, 0)
	var start_at := _clear_of_rock(player, look, _stand + _face * 3.0 + side * 1.1 + Vector3(0, 1.2, 0))
	_cam = Camera3D.new()
	_cam.process_mode = Node.PROCESS_MODE_ALWAYS
	_cam.fov = player.cam.fov
	_cam.near = 0.04
	main.add_child(_cam)
	_cam.global_transform = Transform3D(Basis.looking_at(look - start_at), start_at)
	_cam.make_current()

	Sfx.play(&"ui_praise", -4.0, 0.9)
	beam.scale = Vector3(0.05, 1.0, 0.05)
	core.scale = Vector3(0.05, 1.0, 0.05)
	if _body:
		_body.scale = Vector3(0.35, 1.45, 0.35)
		var btw := create_tween()
		btw.tween_property(_body, ^"scale", Vector3.ONE, 0.42).set_delay(0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var open := create_tween().set_parallel()
	open.tween_property(self, ^"_cover", 0.0, 0.55).set_trans(Tween.TRANS_SINE)
	open.tween_property(beam, ^"scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	open.tween_property(core, ^"scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for ri in 3:
		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.62
		rm.outer_radius = 0.72
		ring.mesh = rm
		var rmat := CapsuleRow._flat(Color(0.65, 0.94, 1.0, 0.8), true, BaseMaterial3D.CULL_DISABLED)
		ring.material_override = rmat
		ring.position = Vector3(_stand.x, ceil_y - 0.15, _stand.z)
		fx.add_child(ring)
		var rtw := create_tween().set_parallel()
		rtw.tween_property(ring, ^"position:y", _stand.y + 0.08, 0.65).set_delay(ri * 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		rtw.tween_property(ring, ^"scale", Vector3(1.35, 1.0, 1.35), 0.65).set_delay(ri * 0.16)
		rtw.tween_property(rmat, ^"albedo_color:a", 0.0, 0.22).set_delay(ri * 0.16 + 0.43)
	var fade := create_tween().set_parallel()
	fade.tween_property(beam, ^"scale", Vector3(0.05, 1.0, 0.05), 0.95).set_delay(0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade.tween_property(core, ^"scale", Vector3(0.02, 1.0, 0.02), 0.85).set_delay(0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade.tween_property(beam_mat, ^"albedo_color:a", 0.0, 1.15).set_delay(0.45)
	fade.tween_property(core_mat, ^"albedo_color:a", 0.0, 1.0).set_delay(0.35)
	fade.tween_property(glow, ^"light_energy", 0.0, 1.2).set_delay(0.45)

	if not await _wait(0.85):
		fx.queue_free()
		return
	await _come_round(player)
	fx.queue_free()
	_finish()


# --- breaking out -------------------------------------------------------------------------------

func _break_out() -> void:
	_phase = &"break"
	_t = 0.0
	get_tree().paused = true
	var player: Player = main.player
	player.visible = false
	row.process_mode = Node.PROCESS_MODE_ALWAYS
	var pod: Node3D = row.mine.root
	var eye := pod.global_position + Vector3(0, EYE, 0)
	_cam = Camera3D.new()
	_cam.process_mode = Node.PROCESS_MODE_ALWAYS
	_cam.fov = player.cam.fov
	_cam.near = 0.04
	main.add_child(_cam)
	_cam.global_position = eye
	_cam.rotation = Vector3(-0.24, _yaw, 0.0)
	_cam.make_current()
	_rig = Node3D.new()
	_rig.scale = Vector3.ONE * 0.6
	_cam.add_child(_rig)
	for side: float in [1.0, -1.0]:
		var fist := player._gauntlet(side)
		fist.position = Vector3(side * 0.34, -0.29, -0.52)
		fist.rotation = Vector3(0.5, 0.0, -0.12 * side)
		fist.scale = Vector3.ONE * 0.8
		_rig.add_child(fist)
		_fists.append(fist)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.95, 0.95, 0.8)
	lamp.light_energy = 0.8
	lamp.omni_range = 1.6
	lamp.position = Vector3(0, 0.1, -0.05)
	_cam.add_child(lamp)
	(row.mine.gleam as Node3D).visible = false
	_liquid = 1.0
	Sfx.play(&"splash", -6.0, 0.6)
	var open := create_tween()
	open.tween_property(self, ^"_cover", 0.0, 0.7).set_trans(Tween.TRANS_SINE)

	if not await _wait(0.85):
		return
	await _punch([0], 1)
	if not await _wait(0.34):
		return
	await _punch([1], 2)
	if not await _wait(0.4):
		return
	await _punch([0, 1], 3)
	if _phase != &"break":
		return
	_shatter()

	if not await _wait(0.45):
		return
	await _lean_out()
	if _phase != &"break":
		return
	await _watch(player, eye)
	if not await _wait(0.08):
		return
	await _fall(player)
	if not await _wait(0.6):
		return
	await _come_round(player)
	_finish()


## A real-time wait. False if the break-out was skipped meanwhile.
func _wait(seconds: float) -> bool:
	await get_tree().create_timer(seconds, true, false, true).timeout
	return _phase == &"break"


func _punch(hands: Array, step: int) -> void:
	var jab := create_tween().set_parallel()
	for i: int in hands:
		var fist := _fists[i]
		var side := 1.0 if i == 0 else -1.0
		var rest := fist.position
		var rest_rot := fist.rotation
		var to := Vector3(rest.x * 0.34, -0.17, -0.68)
		var to_rot := Vector3(0.25, 0.14 * side, -0.22 * side)
		jab.tween_property(fist, ^"position", to, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		jab.tween_property(fist, ^"rotation", to_rot, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		jab.tween_property(fist, ^"position", rest, 0.2).set_delay(0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		jab.tween_property(fist, ^"rotation", rest_rot, 0.2).set_delay(0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not await _wait(0.11):
		return
	row.crack(step)
	_shake = 0.4 + step * 0.2
	Sfx.play(&"bump", -2.0 + step, 1.25 - step * 0.15)
	Sfx.play(&"shatter", -16.0 + step * 3.0, 1.5)


func _shatter() -> void:
	row.burst()
	_shake = 1.2
	_flash = 1.0
	Sfx.play(&"shatter", 3.0, 0.8)
	Sfx.play(&"burst", -3.0, 1.1)
	Sfx.play(&"splash", 2.0, 0.8)
	create_tween().tween_property(self, ^"_liquid", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## To the lip of the capsule, and a look down at how far it is.
func _lean_out() -> void:
	for fist in _fists:
		fist.visible = false
	var over := create_tween().set_parallel()
	over.tween_property(_cam, ^"global_position", _cam.global_position + _face * 0.6 + Vector3(0, -0.12, 0), 0.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	over.tween_property(_cam, ^"rotation:x", -0.8, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await over.finished


## Out of your own eyes: the rows of capsules, and you stepping out of the broken one.
func _watch(player: Player, eye: Vector3) -> void:
	var pod: Node3D = row.mine.root
	var inside := pod.global_position + Vector3(0, CapsuleRow.GLASS_LOW, 0) - _face * 0.12
	var lip := pod.global_position + Vector3(0, CapsuleRow.GLASS_LOW, 0) + _face * 0.24
	_body = PlayerBody.make()
	if _body:
		_body.process_mode = Node.PROCESS_MODE_ALWAYS
		main.add_child(_body)
		_body.dress(player.armor_id)
		_body.global_position = inside
		_body.visible = false
	# the witness: out on the floor, far enough off to take in the drop and the rows above it
	var side := _face.cross(Vector3.UP)
	var look := pod.global_position + Vector3(0, 0.6, 0)
	var want := _stand + _face * 2.9 + side * 0.9 + Vector3(0, 1.6, 0)
	want = _clear_of_rock(player, look, want)
	var from := _cam.global_transform
	var to := Transform3D(Basis.looking_at(look - want), want)
	# straight out into the open air past your shoulder, then down: the shelves along the walls
	# have nothing to stop a camera going through them
	var bend := _clear_of_rock(player, eye, eye + _face * 3.2 + side * 0.9)
	var out := create_tween()
	out.tween_method(func(k: float) -> void:
		var at := from.origin.lerp(bend, k).lerp(bend.lerp(want, k), k)
		var turned := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, k))
		_cam.global_transform = Transform3D(Basis(turned), at)
		if _body:
			var step_k := clampf((k - 0.4) / 0.55, 0.0, 1.0)
			_body.global_position = inside.lerp(lip, step_k)
			_pace = _face * 1.4 if (k > 0.4 and k < 0.95) else Vector3.ZERO
		_show_body(), 0.0, 1.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await out.finished
	_pace = Vector3.ZERO


## Off the lip and down, the camera following, and a landing you can feel.
func _fall(player: Player) -> void:
	if _body == null:
		return
	var from := _body.global_position
	var to := _stand - Vector3(0, 0.15, 0)
	const TIME := 0.9
	const PULL := 14.0
	var up_speed := (to.y - from.y + 0.5 * PULL * TIME * TIME) / TIME
	var horiz := Vector3(to.x - from.x, 0.0, to.z - from.z) / TIME
	var eye := _cam.global_position
	var first_look := (row.mine.root as Node3D).global_position + Vector3(0, 0.6, 0)
	_airborne = true
	_pace = horiz + Vector3(0, up_speed, 0)
	Sfx.play(&"bump", -8.0, 1.6)
	var drop := create_tween()
	drop.tween_method(func(t: float) -> void:
		var at := from.lerp(to, t / TIME)
		at.y = from.y + up_speed * t - 0.5 * PULL * t * t
		_body.global_position = at
		_pace = horiz + Vector3(0, up_speed - PULL * t, 0)
		var look := first_look.lerp(at + Vector3(0, 1.0, 0), smoothstep(0.0, 0.7, t / TIME))
		_cam.global_transform = Transform3D(Basis.looking_at(look - eye), eye), 0.0, TIME, TIME)
	await drop.finished
	if _phase != &"break":
		return
	_airborne = false
	_pace = Vector3.ZERO
	_shake = 1.0
	Sfx.play(&"bump", 4.0, 0.55)
	Sfx.play(&"splash", -4.0, 1.2)
	_dust(to)
	var squash := create_tween()
	squash.tween_property(_body, ^"scale", Vector3(1.06, 0.9, 1.06), 0.07)
	squash.tween_property(_body, ^"scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A ring of grit thrown up where you hit.
func _dust(at: Vector3) -> void:
	var puff := CPUParticles3D.new()
	puff.process_mode = Node.PROCESS_MODE_ALWAYS
	puff.mesh = Look.ball(0.07)
	puff.material_override = CapsuleRow._flat(Color(0.62, 0.6, 0.52, 0.6), true)
	puff.one_shot = true
	puff.explosiveness = 0.95
	puff.amount = 26
	puff.lifetime = 0.7
	puff.direction = Vector3.RIGHT
	puff.spread = 180.0
	puff.flatness = 0.9
	puff.gravity = Vector3(0, 0.6, 0)
	puff.initial_velocity_min = 1.6
	puff.initial_velocity_max = 3.2
	puff.damping_min = 3.0
	puff.damping_max = 4.0
	row.add_child(puff)
	puff.global_position = at + Vector3(0, 0.12, 0)
	puff.emitting = true


## The body from outside is only drawn while the camera is clear of it.
func _show_body() -> void:
	if _body:
		var gap := _cam.global_position - (_body.global_position + Vector3(0, 1.2, 0))
		_body.visible = gap.length() > 1.25


## Round you to where the game's camera will be: over your shoulder, or back into your eyes.
func _come_round(player: Player) -> void:
	var head := player.head.global_transform
	var far := head.origin
	if player.third_person:
		far = _clear_of_rock(player, head.origin, head * Player.TP_OFFSET)
	var from := _cam.global_transform
	var to := Transform3D(head.basis, far)
	# swung round the body, not through it
	var hub := Vector3(_stand.x, head.origin.y, _stand.z)
	var a := from.origin - hub
	var b := to.origin - hub
	var from_angle := atan2(a.x, a.z)
	var turn := wrapf(atan2(b.x, b.z) - from_angle, -PI, PI)
	var from_reach := Vector2(a.x, a.z).length()
	var to_reach := Vector2(b.x, b.z).length()
	var round_ := create_tween()
	round_.tween_method(func(k: float) -> void:
		if not is_instance_valid(_cam):
			return
		var angle := from_angle + turn * k
		var reach := lerpf(from_reach, to_reach, k)
		var at := hub + Vector3(sin(angle) * reach, lerpf(a.y, b.y, k), cos(angle) * reach)
		var basis := Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k))
		_cam.global_transform = Transform3D(basis, at)
		_show_body(), 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await round_.finished


## `to`, pulled in along the way from `from` if rock is between.
func _clear_of_rock(player: Player, from: Vector3, to: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(from, to)
	ray.exclude = [player.get_rid()]
	ray.collision_mask = ~DungeonView.SCENERY_LAYER
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit:
		return to
	var whole := maxf(0.01, from.distance_to(to))
	return from.lerp(to, clampf((from.distance_to(hit.position) - 0.25) / whole, 0.0, 1.0))


func _finish() -> void:
	if _phase == &"done":
		return
	_phase = &"done"
	if _card:
		_card.visible = false
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().gui_release_focus()
	if row:
		row.burst()
		row.process_mode = Node.PROCESS_MODE_INHERIT
	var player: Player = main.player
	player.visible = true
	player.velocity = Vector3.ZERO
	player.cam.make_current()
	if _cam:
		_cam.queue_free()
	if _body:
		_body.queue_free()
	main.hud.visible = true
	get_tree().paused = false
	if not OS.get_cmdline_user_args().has("--arrivalshot"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	main.hud.title("FLOOR %d  -  %s" % [main.depth, Biomes.of(main.depth).name])
	if not OS.get_cmdline_user_args().has("--arrivalshot"):
		queue_free()


## -- --arrivalshot: the cards and the break-out, photographed as they go, then a look at the
## hands in first person once you are down.
func _shots() -> void:
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	var taken: Array[Image] = []
	var snap := func() -> void:
		await RenderingServer.frame_post_draw
		taken.append(tree.root.get_texture().get_image())
	await tree.create_timer(1.6, true, false, true).timeout
	await snap.call()
	_advance()
	await tree.create_timer(1.6, true, false, true).timeout
	await snap.call()
	_advance()
	var began := Time.get_ticks_msec()
	for at: float in [0.8, 1.6, 2.15, 2.75, 3.4, 3.85, 4.35, 4.75, 5.3, 7.6]:
		while (Time.get_ticks_msec() - began) / 1000.0 < at:
			await tree.process_frame
		await snap.call()
	var world: Node = main
	var player: Player = world.player
	player.third_person = false
	player.head.rotation.x = -0.1
	await tree.create_timer(1.2).timeout
	await snap.call()
	for i in taken.size():
		taken[i].save_png("%s/arrival_%02d.png" % [dir, i])
	print("ARRIVALSHOT done %d" % taken.size())
	tree.quit()
