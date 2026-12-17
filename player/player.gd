class_name Player
extends CharacterBody3D
## You. First person, easy controls:
##   WASD move · mouse look · Shift run · Space jump
##   LEFT CLICK swing (hold to keep swinging)     RIGHT CLICK kick (things, doors, you name it)
##   E  take / use / descend whatever the prompt says      F  throw your torch
##   1-4  quick slots     I  the pack     Q  shout
## You start with a torch in the left hand: it is your light. Throw it and you are in the
## dark, but whatever it lands on burns.

signal hp_changed(hp: float, max_hp: float)
signal breath_changed(breath: float, max_breath: float)
signal offhand_changed
signal died
signal said(text: String)
signal quick_used(slot: int)
signal hit_landed(at: Vector3, amount: float, creature: Creature)

var world: Node
var killed_by: Node3D          ## who finished this clone, for the screens after
var hp := 30.0
var max_hp := 30.0
var breath := 100.0
var max_breath := 100.0
var walk_speed := 4.9
var kick_power := 15.0
var head_height := 1.65
var voice_kind := "male"
var voice_pitch := 1.0
var gold := 0
var keys := 0
var pack := Pack.new()
var equipped := {}             ## slot (&"weapon", &"armour", &"offhand") -> uid in the pack
var strength := 4              ## carries 10 + this many slots
var quick: Array[StringName] = [&"brew", &"firebomb", &"", &""]
var pack_spell: SpellCircle    ## the inventory, conjured
var wheel_spell: SpellCircle   ## the radial menu
var skill_spell: SpellCircle   ## the Memories constellation tree (K)
var vitals: VitalsProjection   ## health and quick slots, hanging in the air
var xp_sys: XpSystem           ## Recall, Memories and learned skills
var auto_explore: AutoExplore
var weapon_id: StringName:
	get:
		return _equipped_id(&"weapon", &"fists")
var armor_id: StringName:
	get:
		return _equipped_id(&"armour", &"rags")
var shield_id: StringName:
	get:
		return _equipped_id(&"offhand", &"")
var off_hand: Node3D           ## held item (torch, chicken, mug...) in the left hand
var poly_kind: StringName = &""
var _poly_t := 0.0
var _poly_saved := {}
var _poly_node: Node3D
var statuses: StatusSet
var mouse_sens := 0.0025
var pad_sens := 2.6
var pad_deadzone := 0.30
var pad_invert_y := false
var pad_rumble := true
var _joy_axis_ok := {}
var _rt_down := false
var _lt_down := false
var _l1_down_ms := -1          ## L1 / LB went down: a quick tap rolls, holding it opens the wheel
var _l1_dev := -1
var _stick_last := Vector2.ZERO
var _stick_same_t := 0.0
var _stick_stuck := false      ## the right stick reads the same tilt for ages: a value left behind, not a thumb
var _stick_stuck_at := Vector2.ZERO
var _pad_flicked := false
const L1_HOLD_MS := 220

## what the HUD shows about what is in front of you
var target: Creature           ## the thing your next swing would hit
var focus: Node3D              ## the thing E would act on
var focus_text := ""
var lock: Creature             ## Z-targeting: the thing you are locked on to
var _lock_auto := false        ## this lock took itself
var _lock_veto: Creature       ## let go of by hand: not to be re-taken until it backs off
var _auto_lock_cd := 0.0      ## after a lock that took itself lets go, a breath before the next
var hit_zone := &"body"
var last_slot := &"light_1"
var guarding := false
var parry_t := 0.0
var riposte_t := 0.0
var riposte_target: Creature
var dodge_attack_t := 0.0
var assists := {"parry_bonus": false, "slowmo_red": false, "hold_repeat": false}

const LOCK_RANGE := 15.0
const AUTO_LOCK_NEAR := 5.0    ## an enemy this close is locked on to by itself
const AUTO_LOCK_FAR := 8.0     ## and let go past this

const EYE_Y := 1.6
const JUMP_DOUSE := 1.5   ## seconds of burning each jump takes off     ## where the head sits (player.tscn)
var _hover := 0.0
@onready var head: Node3D = $Head
@onready var cam: Camera3D = $Head/Camera
@onready var hands: Node3D = $Head/Camera/Hands

var _right: Node3D
var _weapon_node: Node3D
var _left_anchor: Node3D
var _grip_r: Node3D             ## first-person fists, turned to close on what each hand holds
var _grip_l: Node3D
## F5: the camera swings out behind the shoulder and your own body is drawn. Aiming, reach and
## everything else still work from the eyes (`eye()`), so nothing plays differently.
var haul: Haul                  ## carrying a crate or barrel in both arms
var third_person := true        ## the default view; F5 / P switches to first person
var _tp_blend := 1.0            ## 0 first person .. 1 third person, eased
var _wheel_t := 0.0             ## 0 .. 1 while the Tab wheel is up: the camera comes in
var _ghosts: Array[MeshInstance3D] = []  ## the body again, faint, drawn over the wheel
var _body: Node3D               ## the body seen in third person (a modular rider, or primitives)
var _body_model: PlayerBody
var _combat_t := 0.0            ## a fight just now: the body keeps squared up to it
var _cam_pivot := Vector3.ZERO  ## the third-person camera follows a little behind the head
var _cam_reach := 1.0           ## how far out of its full distance the walls let it be
var _body_r: Node3D             ## things held in the body's hands
var _body_l: Node3D
const HAND_R := preload("res://player/models/hand_l.glb")
const HAND_L := preload("res://player/models/hand_r.glb")

const TP_OFFSET := Vector3(0.85, 0.5, 3.3)
const TP_LETTERING := 1.6     ## world text is this much bigger seen from behind
const TP_WHEEL := Vector3(0.9, 0.3, 0.48)     ## TP_OFFSET's share while the wheel is up: over the shoulder
const WHEEL_ASIDE := 0.34                     ## the wheel stands this far right, ahead of you
const WHEEL_TURN := -0.34                     ## and turns a little to face you
const GHOST_ALPHA := 0.85                     ## how much of you shows over the wheel
## the hands rig sits a little up and in, so the fists closed round the handles are on screen
const HANDS_REST := Vector3(-0.03, 0.2, 0.03)
var _tp_seen_swing := 0
var _swing_t := 0.0
var _swing_no := 0              ## goes up with every blow, for the third-person body
const DROP_SPEED := -6.5        ## falling faster than this is a fall, not a jump
const LAND_T := 0.45
var _rooted_t := 0.0            ## feet planted while you drink or eat
var _swing_len := 0.3
var _kick_t := 0.0
var _swing_cd := 0.0
var _kick_cd := 0.0
var _buffered_swing := 0.0
var _shake := 0.0
var _bob := 0.0
var _last_step := 0
var _hurt_flash := 0.0
var _burden_t := 0.0    ## seconds spent in armour of Burden, which grows heavier
var _leg: Node3D
var _was_on_floor := true
var _lock_marker: MeshInstance3D
var _flick := 0.0
var _fov_kick := 0.0
var zoom := 0.0                  ## degrees the view has closed in (weapon compare)
var peer := 0.0                  ## and closes in on its own beside something that matters
var _magnet := 0.0
var _magnet_on: Creature
var _lock_lost := 0.0
var _dodge_t := 0.0            ## roll time left; the first stretch of it cannot be hit
var _dodge_cd := 0.0
var _dodge_dir := Vector3.ZERO
var _combo := 0                ## 0, 1, 2 (the heavy finisher)
var _combo_t := 0.0
var _swing_step := 0
var _breath_delay := 0.0
var _guard_break_t := 0.0
var _heavy_charging := false
var _heavy_t := 0.0
var _seen_tells := {}
var _coated_effects: Array = []
var _coated_hits := 0
var _wisp_cd := 40.0
var _charm_regen_acc := 0.0
var _shuffling_used := false
var _recharge_acc := 0.0
const DODGE_TIME := 0.38
const DODGE_SPEED := 11.0
var _fire_fx: Node3D
var _fall_speed := 0.0
var _sharp_cd := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

const HOLD := {
	&"spear": Vector3(-1.05, 0.0, -0.1),
	&"maul": Vector3(-0.75, 0.0, -0.1),
	&"axe": Vector3(-0.55, 0.0, -0.15),
	&"sword": Vector3(-0.55, 0.0, -0.1),
}


func _init() -> void:
	statuses = StatusSet.new()
	add_child(statuses)
	xp_sys = XpSystem.new()
	xp_sys.player = self
	add_child(xp_sys)
	auto_explore = AutoExplore.new(self)
	add_child(auto_explore)
	pack.changed.connect(_check_load)


func setup(w: Node) -> void:
	world = w
	xp_sys.current_depth = Run.depth
	Run.give_to(self)
	if Profile.get(&"assists") is Dictionary:
		for k: String in Profile.assists:
			assists[k] = Profile.assists[k]
	if Run.has_boon(&"bulk") and max_hp <= 30.0:
		max_hp += 8.0
		hp += 8.0
	if has_charm(&"brewing"):
		_brew_charm_copy()


func _ready() -> void:
	collision_mask |= DungeonView.SCENERY_LAYER
	floor_max_angle = deg_to_rad(52.0)
	haul = Haul.new()
	haul.player = self
	add_child(haul)
	_build_hands()
	Options.apply(self)
	pack_spell = SpellCircle.new()
	pack_spell.setup(InventoryScreen.new(self), Vector2i(1280, 800), false, 0.05)
	cam.add_child(pack_spell)
	wheel_spell = SpellCircle.new()
	wheel_spell.setup(RadialMenu.new(self), Vector2i(1000, 1000), true, 0.12)
	wheel_spell.free_mouse = false
	wheel_spell.fill = 0.61      # owner: 'a lil too big' at 0.78; rings included it is 2/3 of the screen
	cam.add_child(wheel_spell)
	skill_spell = SpellCircle.new()
	skill_spell.setup(SkillTreeScreen.new(xp_sys, self), Vector2i(1080, 1080), true, 0.005)
	skill_spell.pause_world = true
	cam.add_child(skill_spell)
	xp_sys.leveled_up.connect(func(lvl: int) -> void:
		said.emit("LEVEL %d! MEMORY AWAKENS!" % lvl)
		Sfx.play(&"ui_praise", 2.0, 1.1)
		Sfx.play(&"unlock", 0.0, 1.35)
		kick_fov(9.0)
		_shake = maxf(_shake, 0.55)
		Clock.hold(&"levelup", 0.25, 0.50)
		var flash := OmniLight3D.new()
		flash.light_color = Color("ffdc6a")
		flash.light_energy = 5.0
		flash.omni_range = 10.0
		flash.position = Vector3(0.0, 1.4, 0.0)
		add_child(flash)
		var ltw := flash.create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		ltw.tween_property(flash, ^"light_energy", 0.0, 0.55)
		ltw.tween_callback(flash.queue_free)
		if (OS.get_cmdline_user_args().is_empty() or Lab.active) and hp > 0.0 and skill_spell:
			_open_level_up_deferred.call_deferred())
	vitals = VitalsProjection.new(self)
	cam.add_child(vitals)
	hp_changed.emit(hp, max_hp)
	breath_changed.emit(breath, max_breath)


func _build_hands() -> void:
	_build_body()
	hands.position = HANDS_REST
	_right = Node3D.new()
	_right.position = Vector3(0.44, -0.44, -0.5)
	hands.add_child(_right)
	_grip_r = _gauntlet(1.0)
	_right.add_child(_grip_r)
	_left_anchor = Node3D.new()
	_left_anchor.position = Vector3(-0.44, -0.46, -0.52)
	hands.add_child(_left_anchor)
	_grip_l = _gauntlet(-1.0)
	_left_anchor.add_child(_grip_l)
	_right.scale = Vector3.ONE * 0.62
	_left_anchor.scale = Vector3.ONE * 0.62
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.75, 0.5)
	fill.light_energy = 0.55
	fill.omni_range = 2.5
	fill.light_cull_mask = 2
	fill.position = Vector3(0, 0.4, 0.3)
	cam.add_child(fill)
	_leg = Node3D.new()
	Look.part(_leg, Look.box(Vector3(0.16, 0.14, 0.34)), Color("3a2a20"), Vector3(0, 0, -0.1))
	Look.outline(_leg, 0.005)
	_leg.position = Vector3(0.1, -0.9, -0.3)
	_leg.visible = false
	cam.add_child(_leg)
	_show_weapon()
	_layer(hands, 2)


## A first-person armoured hand closed round a handle that runs along its local Y at the origin,
## with the forearm reaching back out of the bottom corner of the screen. `side` 1 right, -1 left.
## The gauntlet of the title screen, cut from its sword (tools/art/hand.py).
func _gauntlet(side: float) -> Node3D:
	var g := Node3D.new()
	g.name = "Gauntlet"
	var hand: Node3D = (HAND_R if side > 0.0 else HAND_L).instantiate()
	g.add_child(hand)
	for mi: MeshInstance3D in hand.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = Look.ink(0.005)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g


## Where you see from: the head, wherever the camera is (third person pulls it back).
func eye() -> Vector3:
	return head.global_position


## Whether the last move ran into something that cuts.
func _sharp_under() -> bool:
	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider()
		if other is Node and (other as Node).has_meta(&"sharp"):
			return true
	return false


## Coming down: onto a point it hurts from a hop, onto bare floor only from a real drop.
func _land_hurt(speed: float) -> void:
	if statuses.has(&"levitating"):
		return
	if _sharp_under():
		if speed > 3.0:
			_sharp_cd = 1.2
			said.emit("You come down on something sharp!")
			hurt(2.0 + speed * 0.7, &"pierce", null)
	elif speed > 9.0:
		said.emit("You land badly.")
		hurt((speed - 9.0) * 2.5, &"blunt", null)


## The body drawn in third person: the modular rider if its files are there, else primitives.
func _build_body() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_body_model = PlayerBody.make()
	if _body_model:
		_body.add_child(_body_model)
		_body_hands()
	else:
		var steel := Color("8d939c")
		var dark := Color("3d4047")
		var red := Color("8c2a22")
		for sx: float in [-1.0, 1.0]:
			Look.part(_body, Look.box(Vector3(0.17, 0.8, 0.2)), dark, Vector3(sx * 0.12, 0.4, 0.0))
			Look.part(_body, Look.box(Vector3(0.2, 0.12, 0.28)), Color("4a3222"), Vector3(sx * 0.12, 0.06, -0.04))
			Look.part(_body, Look.box(Vector3(0.14, 0.56, 0.15)), steel, Vector3(sx * 0.34, 1.1, 0.0))
			Look.part(_body, Look.ball(0.12), steel, Vector3(sx * 0.32, 1.38, 0.0))
		Look.part(_body, Look.box(Vector3(0.52, 0.62, 0.32)), steel, Vector3(0.0, 1.1, 0.0))
		Look.part(_body, Look.box(Vector3(0.38, 0.7, 0.34)), red, Vector3(0.0, 1.0, 0.0))
		Look.part(_body, Look.cyl(0.17, 0.19, 0.3, 12), steel, Vector3(0.0, 1.6, 0.0))
		Look.part(_body, Look.ball(0.17, 0.2), steel, Vector3(0.0, 1.75, 0.0))
		Look.part(_body, Look.box(Vector3(0.26, 0.04, 0.05)), Color("101014"), Vector3(0.0, 1.62, -0.17))
		Look.part(_body, Look.box(Vector3(0.5, 0.7, 0.04)), red, Vector3(0.0, 1.0, 0.2), Vector3(0.12, 0.0, 0.0))
		_body_r = Node3D.new()
		_body_r.position = Vector3(0.34, 0.8, -0.08)
		_body.add_child(_body_r)
		_body_l = Node3D.new()
		_body_l.position = Vector3(-0.34, 0.8, -0.08)
		_body.add_child(_body_l)
		Look.outline(_body, 0.012)
	_body.visible = false


func _body_hands() -> void:
	_body_r = Node3D.new()
	_body_model.socket(&"HandR").add_child(_body_r)
	_body_l = Node3D.new()
	_body_model.socket(&"HandL").add_child(_body_l)


## Copies what the hands hold, and the armour you wear, onto the third-person body.
func _dress_body() -> void:
	if _body == null:
		return
	if _body_model and _body_model.armour != armor_id and is_inside_tree():
		_body_model.dress(armor_id)
		_body_hands()
	else:
		for n: Node in _body_r.get_children() + _body_l.get_children():
			n.queue_free()
	var w := Items.weapon_model(weapon_id)
	_body_grip(_body_r, w, false, 1.0)
	if off_hand and off_hand.name == "Torch":
		var t := Props.torch(true)
		for l: Light3D in t.find_children("*", "Light3D", true, false):
			l.queue_free()     # the hand-held torch already lights the world
		_body_grip(_body_l, t, true, -1.0)


func _body_grip(on: Node3D, thing: Node3D, upright: bool, side: float) -> void:
	on.add_child(thing)
	if _body_model == null:
		thing.rotation = Vector3(-0.9 if not upright else -0.2, 0.0, 0.0)
		return
	# the hand socket has the model's axes: a blade points ahead, a torch stands up and out
	var along := Vector3(0.55 * side, 1.0, -0.25).normalized() if upright else Vector3(0.0, 0.3, -1.0).normalized()
	thing.quaternion = Quaternion(Vector3.UP, along)
	thing.position = -along * (0.12 if upright else 0.05)


func toggle_third_person() -> void:
	third_person = not third_person
	said.emit("THIRD PERSON  [F5 / P]" if third_person else "FIRST PERSON  [F5 / P]")
	Sfx.play(&"ui_pick", -6.0)


## Eases the camera between the eyes and over the shoulder, keeps it out of walls, and swaps
## which you see: your fists (layer 2) or your body.
func _third_person_view(delta: float, spd: float) -> void:
	_tp_blend = move_toward(_tp_blend, 1.0 if third_person else 0.0, delta * 4.0)
	var k := smoothstep(0.0, 1.0, _tp_blend)
	var show_body := k > 0.35
	_body.visible = show_body
	# hide the fists by layer, not visibility: the torch's light rides in the left one
	cam.set_cull_mask_value(2, not show_body)
	hands.position = HANDS_REST
	var lettering := TP_LETTERING if third_person else 1.0
	if Look.text_scale != lettering:
		Look.set_text_scale(get_tree(), lettering)
	if k <= 0.0:
		return
	var from := head.global_position
	if _cam_pivot.distance_to(from) > 3.0:
		_cam_pivot = from
	# a soft follow: quick sideways, slower up and down, so jumps and steps do not jolt
	var flat := 1.0 - exp(-18.0 * delta)
	_cam_pivot.x = lerpf(_cam_pivot.x, from.x, flat)
	_cam_pivot.z = lerpf(_cam_pivot.z, from.z, flat)
	_cam_pivot.y = lerpf(_cam_pivot.y, from.y, 1.0 - exp(-10.0 * delta))
	var wheel_up := wheel_spell != null and wheel_spell.is_open
	# in real time: the camera has to arrive before the world stops
	_wheel_t = move_toward(_wheel_t, 1.0 if wheel_up else 0.0, delta / maxf(Engine.time_scale, 0.02) * 5.0)
	_ghost_body(wheel_up and show_body)
	# the wheel brings the camera in a little, and you more to the middle of it
	var offset := TP_OFFSET * Vector3.ONE.lerp(TP_WHEEL, smoothstep(0.0, 1.0, _wheel_t)) * k
	var to := head.global_transform * offset + (_cam_pivot - from) * k
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	q.collision_mask = ~DungeonView.SCENERY_LAYER
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var whole := maxf(0.01, from.distance_to(to))
	var room := 1.0
	if hit:
		room = clampf((from.distance_to(hit.position) - 0.25) / whole, 0.0, 1.0)
	# walls pull the camera in at once; it eases back out
	_cam_reach = room if room < _cam_reach else move_toward(_cam_reach, room, delta * 1.8)
	var want := head.global_transform.basis.inverse() * ((to - from) * _cam_reach)
	cam.position = cam.position * (1.0 - 0.7 * k) + want
	# the hands (and the torch light in them) stay at the eyes while the camera pulls back
	hands.position = HANDS_REST - cam.position
	_drive_body(delta)


## The body again, faint, after the wheel has been drawn: the disc then reads as in front of
## you. Built as the wheel opens (what you wear can change) and dropped as it shuts.
func _ghost_body(on: bool) -> void:
	if on == not _ghosts.is_empty():
		return
	if not on:
		for g in _ghosts:
			if is_instance_valid(g):
				g.queue_free()
		_ghosts.clear()
		return
	for mi: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null or mi.mesh is QuadMesh:
			continue                  # flames and glows are cards: a copy would be a grey square
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/ghost.gdshader")
		mat.render_priority = 120
		mat.set_shader_parameter(&"alpha", GHOST_ALPHA)
		var was: Material = mi.material_override if mi.material_override else mi.get_active_material(0)
		if was is ShaderMaterial:
			var from := was as ShaderMaterial
			# what each of the body's shaders calls a thing -> what the ghost calls it
			for pair: Array in [[&"albedo", &"albedo"], [&"albedo_map", &"albedo"], [&"tint", &"tint"],
					[&"base_color", &"tint"], [&"color", &"tint"], [&"mask_map", &"mask_map"],
					[&"use_mask", &"use_mask"], [&"whole_zone", &"whole_zone"], [&"skin_tint", &"skin_tint"],
					[&"hair_tint", &"hair_tint"], [&"cloth_tint", &"cloth_tint"], [&"zone_light", &"zone_light"]]:
				var v: Variant = from.get_shader_parameter(pair[0])
				if v != null:
					mat.set_shader_parameter(pair[1], v)
			if from.shader == Look.TOON_VC:
				mat.set_shader_parameter(&"vertex_colours", true)
		elif was is BaseMaterial3D:
			mat.set_shader_parameter(&"tint", (was as BaseMaterial3D).albedo_color)
			if (was as BaseMaterial3D).albedo_texture:
				mat.set_shader_parameter(&"albedo", (was as BaseMaterial3D).albedo_texture)
		var ghost := MeshInstance3D.new()
		ghost.mesh = mi.mesh
		ghost.skin = mi.skin
		ghost.transform = mi.transform
		ghost.material_override = mat
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost.extra_cull_margin = 2.0
		mi.get_parent().add_child(ghost)
		ghost.skeleton = mi.skeleton
		_ghosts.append(ghost)


## The third-person body: what it is doing, and which blow it is throwing.
func _drive_body(delta: float) -> void:
	_combat_t = maxf(0.0, _combat_t - delta)
	# counted, not guessed from the timer: a blow thrown before the last one ran out counts too
	var new_swing := _swing_no != _tp_seen_swing
	_tp_seen_swing = _swing_no
	if _body_model == null:
		# primitive body: swing the right arm's hand forward on a blow
		_body_r.rotation.x = -sin(swing_progress() * PI) * 1.4
		return
	if _body_model.armour != armor_id:
		_dress_body()
	if new_swing:
		_combat_t = 3.0
		_body_model.swing([&"attack", &"slash_l", &"heavy"][clampi(_swing_step, 0, 2)],
				_swing_len * 0.45, _swing_len)
	_body_model.drive(delta, {
		"velocity": velocity, "on_floor": is_on_floor(), "aim_yaw": global_rotation.y,
		"combat": lock != null or guarding or _combat_t > 0.0 or off_hand != null and off_hand.name != "Torch",
		"guarding": guarding, "roll_dir": _dodge_dir if _dodge_t > 0.0 else Vector3.ZERO,
		"dead": hp <= 0.0,
	})


## A one-off move of the third-person body (a drink, a kick, a flinch).
func _body_act(clip: StringName, seconds: float, speed := 1.0, from := 0.0) -> void:
	if _body_model:
		_body_model.act(clip, seconds, speed, from)


func _show_weapon() -> void:
	if _weapon_node:
		_weapon_node.queue_free()
	_weapon_node = Items.weapon_model(weapon_id)
	_weapon_node.position = Vector3(0, -0.05, 0)
	_weapon_node.rotation = HOLD.get(weapon_id, Vector3(-0.5, 0, -0.15))
	_right.add_child(_weapon_node)
	var held := pack.get_uid(equipped.get(&"weapon", 0))
	if held and (held.enchant > 0 or held.runic != &""):
		var twinkle := Runics.sparks(Runics.colour(held.runic if held.runic_known else &""), 12, 0.8)
		twinkle.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		twinkle.emission_box_extents = Vector3(0.04, 0.3, 0.04)
		twinkle.position = Vector3(0, 0.4, 0)
		twinkle.gravity = Vector3(0, 0.3, 0)
		twinkle.initial_velocity_max = 0.15
		twinkle.local_coords = true
		_weapon_node.add_child(twinkle)
	_layer(_weapon_node, 2)
	# the fist closes on the handle, so it turns with the weapon
	_grip_r.position = _weapon_node.position
	_grip_r.rotation = _weapon_node.rotation
	_dress_body()


func _equipped_id(slot: StringName, bare: StringName) -> StringName:
	var s := pack.get_uid(equipped.get(slot, 0))
	return s.id if s else bare


## Puts `s` on, and hands back what was in that slot (null if nothing), out of the pack.
func swap_equipped(slot: StringName, s: ItemStack) -> ItemStack:
	var old := pack.take(equipped.get(slot, 0))
	equipped[slot] = pack.add(s).uid
	if slot == &"weapon" and _right:
		_show_weapon()
	return old


## The player has picked what the scroll is for.
func read_scroll_on(scroll_uid: int, target_uid: int) -> void:
	var s := pack.get_uid(scroll_uid)
	var t := pack.get_uid(target_uid)
	if s != null and t != null:
		_read_scroll(s, t)


## Why `s` will not go in, in a few words.
func no_room_for(s: ItemStack) -> String:
	var free := maxi(0, pack.slots - pack.used())
	if free > 0:
		return "NEEDS %d SLOTS, %d FREE" % [s.weight(), free]
	return "PACK FULL %d/%d" % [pack.used(), pack.slots]


## True if `s` can go in; if not, says so. Every pickup, purchase and theft asks this first.
func make_room(s: ItemStack) -> bool:
	if pack.can_take(s):
		return true
	var why := "%s. Drop something first [I]." % no_room_for(s).capitalize()
	for st: ItemStack in pack.stacks:
		if st.def().get("cat") == &"wand" and st.charges <= 0:
			why = "%s. Your %s is dry: snap or drop it [I]." % [no_room_for(s).capitalize(), Run.display_name(st)]
			break
	said.emit(why)
	Sfx.play(&"bump", -4.0, 0.7)
	return false


func add_item(id: StringName, n := 1) -> void:
	pack.add(ItemStack.make(id, n))


func has_charm(id: StringName) -> bool:
	return pack.count(id) > 0


func charm_power(id: StringName) -> int:
	return pack.count(id)


func _brew_charm_copy() -> void:
	var pots: Array[ItemStack] = []
	for s: ItemStack in pack.stacks:
		if s.def().get("cat") == &"potion":
			pots.append(s)
	if not pots.is_empty() and not pack.full():
		var src := pots[randi() % pots.size()]
		var copy := ItemStack.make(src.id, 1)
		copy.known = src.known
		pack.add(copy)


func can_do(s: ItemStack, use: StringName) -> bool:
	if s == null or use not in s.def().uses or not Items.usable(s.def(), use):
		return false
	if use == &"zap" and s.charges <= 0:
		return false
	if use == &"use" and s.def().get("cat") == &"charm" and int(Run.charm_cooldowns.get(s.id, 0)) > 0:
		return false
	# what you already hold or wear cannot be put on again
	return not (use in [&"wield", &"wear"] and s.uid in equipped.values())


## What E does: the first of its uses that can be done now.
func primary_use(s: ItemStack) -> StringName:
	for use: StringName in s.def().uses:
		if can_do(s, use):
			return use
	return &""


func _blocked_by_status() -> bool:
	if statuses.flag(&"cannot_act"):
		_shake = maxf(_shake, 0.45)
		Sfx.play(&"ui_pick", 2.0, 0.32)
		said.emit("You cannot move!")
		return true
	return false


func use_stack(uid: int, use: StringName) -> void:
	if _blocked_by_status():
		return
	var s := pack.get_uid(uid)
	if not can_do(s, use):
		return
	var def := s.def()
	match use:
		&"wield", &"wear":
			var slot: StringName = &"offhand" if (use == &"wear" and bool(def.get("off_hand", false))) else def.cat
			equipped[slot] = uid
			if use == &"wield":
				_show_weapon()
			if s.runic != &"" and not s.runic_known:
				var is_w := slot == &"weapon"
				if CharmData.is_bad_runic(s.runic, is_w):
					s.runic_known = true
					s.known = true
			if slot == &"offhand":
				offhand_changed.emit()
			said.emit(("Equipped " if use == &"wield" else "Wearing ") + Run.display_name(s))
			pack.changed.emit()
		&"drink":
			_drink_stack(s)
		&"throw":
			throw_stack(s)
		&"pour":
			_pour(s)
		&"read":
			_read_scroll(s)
		&"burn":
			_burn_scroll(s)
		&"zap":
			_zap_wand(s)
		&"snap":
			_snap_wand(s)
		&"eat":
			_eat_food(s)
		&"plant":
			_plant_seed(s)
		&"coat":
			_coat_weapon(s)
		&"decoy":
			_drop_decoy(s)
		&"offer":
			if focus is Shrine:
				(focus as Shrine).interact(self)
			else:
				said.emit("take this to a Shrine")
		&"use":
			_use_charm(s)


func _use_charm(s: ItemStack) -> void:
	var left := int(Run.charm_cooldowns.get(s.id, 0))
	if left > 0:
		said.emit("%s cooling down (%d floor%s)" % [Run.display_name(s), left, "" if left == 1 else "s"])
		return
	var def := s.def()
	var on_use: Array = def.get("on_use", [])
	if on_use.is_empty():
		return
	var ctx := EffectCtx.make(world, self, self, global_position)
	ctx.item = def
	ctx.power = 1.0 + 0.25 * float(maxi(0, charm_power(s.id) - 1))
	Effects.apply(on_use, ctx)
	var cd := int(def.get("cd_floors", 1))
	Run.charm_cooldowns[s.id] = cd
	Sfx.play(&"perk", 0.0, 1.15)
	said.emit("%s invoked! (Ready in %d floor%s)" % [Run.display_name(s), cd, "" if cd == 1 else "s"])
	Effects.explain(ctx, self)
	pack.changed.emit()


func is_polymorphed() -> bool:
	return poly_kind != &""


func start_polymorph(kind: StringName, secs: float) -> void:
	if not Defs.monsters.has(kind):
		return
	if poly_kind == &"":
		_poly_saved = {
			"max_hp": max_hp,
			"hp_ratio": clampf(hp / maxf(max_hp, 1.0), 0.1, 1.0),
			"strength": strength,
			"walk_speed": walk_speed,
		}
	if is_instance_valid(_poly_node):
		_poly_node.queue_free()
		_poly_node = null
	poly_kind = kind
	_poly_t = maxf(6.0, secs)
	var mdef := Defs.monster(kind)
	var ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.1, 1.0)
	max_hp = maxf(24.0, float(mdef.get("hp", 30.0)) * 1.4)
	hp = maxf(2.0, max_hp * ratio)
	strength = maxi(4, roundi(float(mdef.get("dmg", 4.0)) * 1.1))
	walk_speed = clampf(float(mdef.get("speed", 3.2)) * 1.45, 3.6, 7.2)
	if _body_model:
		_body_model.visible = false
	_poly_node = Monster.figure(kind)
	if _poly_node and _body:
		_body.add_child(_poly_node)
	hp_changed.emit(hp, max_hp)
	kick_fov(10.0)
	Sfx.play(&"perk", 2.0, 0.75)
	said.emit("You transform into a %s!" % String(mdef.get("name", kind)))


func end_polymorph() -> void:
	if poly_kind == &"":
		return
	var ratio := clampf(hp / maxf(max_hp, 1.0), 0.1, 1.0)
	poly_kind = &""
	_poly_t = 0.0
	if not _poly_saved.is_empty():
		max_hp = float(_poly_saved.get("max_hp", 20.0))
		hp = maxf(1.0, max_hp * ratio)
		strength = int(_poly_saved.get("strength", 4))
		walk_speed = float(_poly_saved.get("walk_speed", 4.6))
		_poly_saved.clear()
	if is_instance_valid(_poly_node):
		_poly_node.queue_free()
		_poly_node = null
	if _body_model:
		_body_model.visible = true
	hp_changed.emit(hp, max_hp)
	Sfx.play(&"ui_pick", 0.0, 0.85)
	said.emit("You shift back into your own skin!")


func poly_abilities() -> Array:
	match poly_kind:
		&"ogre":
			return [
				{"name": "Boulder Slam", "icon": &"weapon", "color": Color("ff8c3a"), "note": "Smash the ground, knocking foes away.", "effects": [{"do": &"knock", "radius": 4.5, "force": 13.0, "up": 4.5}, {"do": &"damage", "radius": 4.0, "amount": 8.0, "kind": &"blunt"}]},
				{"name": "Terrifying Roar", "icon": &"warchief", "color": Color("ffd24a"), "note": "Roar to scatter nearby enemies.", "effects": [{"do": &"status", "id": &"afraid", "secs": 6.0, "radius": 8.0}, {"do": &"noise", "loud": 20.0}]},
			]
		&"cave_spider":
			return [
				{"name": "Acid Spit", "icon": &"spit", "color": Color("8fc23c"), "note": "Splash caustic venom ahead.", "effects": [{"do": &"damage", "radius": 3.5, "amount": 6.0, "kind": &"acid"}, {"do": &"status", "id": &"poisoned", "secs": 6.0, "radius": 3.5}]},
				{"name": "Spin Web", "icon": &"trap", "color": Color("e6e4d8"), "note": "Blanket the floor in sticky web.", "effects": [{"do": &"puddle", "type": &"web", "radius": 2.5, "secs": 40.0}]},
			]
		&"brass_sentry":
			return [
				{"name": "Steam Blast", "icon": &"bolt", "color": Color("e0b848"), "note": "Vent scalding steam around you.", "effects": [{"do": &"gas", "type": &"steam", "radius": 3.5, "volume": 1.0}, {"do": &"knock", "radius": 3.5, "force": 9.0, "up": 2.0}]},
				{"name": "Brass Guard", "icon": &"armour", "color": Color("5ab8ff"), "note": "Harden plating for 8 s.", "effects": [{"do": &"status", "id": &"shielded", "secs": 8.0}]},
			]
		&"stalker":
			return [
				{"name": "Shadow Blink", "icon": &"eye", "color": Color("a482f2"), "note": "Blink forward through the dark.", "effects": [{"do": &"blink", "range": 7.0}]},
				{"name": "Phantom Veil", "icon": &"stealth", "color": Color("7a68a8"), "note": "Vanish into shadow for 6 s.", "effects": [{"do": &"status", "id": &"invisible", "secs": 6.0}]},
			]
		&"killer_bee":
			return [
				{"name": "Venom Sting", "icon": &"poisoned", "color": Color("ffd24a"), "note": "Lunge & poison nearby foes.", "effects": [{"do": &"damage", "radius": 3.0, "amount": 5.0, "kind": &"pierce"}, {"do": &"status", "id": &"poisoned", "secs": 8.0, "radius": 3.0}]},
				{"name": "Wing Surge", "icon": &"hasted", "color": Color("ffe680"), "note": "Fly fast & dodge for 6 s.", "effects": [{"do": &"status", "id": &"hasted", "secs": 6.0}, {"do": &"status", "id": &"levitating", "secs": 6.0}]},
			]
		_:
			return [
				{"name": "Frenzied Cleave", "icon": &"weapon", "color": Color("ff5820"), "note": "Lash out around you.", "effects": [{"do": &"damage", "radius": 3.2, "amount": 7.0, "kind": &"cut"}, {"do": &"knock", "radius": 3.2, "force": 8.0, "up": 2.0}]},
				{"name": "Berserk Surge", "icon": &"strong", "color": Color("ff8c3a"), "note": "Gain Mighty & Haste for 6 s.", "effects": [{"do": &"status", "id": &"strong", "secs": 6.0}, {"do": &"status", "id": &"hasted", "secs": 6.0}]},
			]


func use_poly_ability(idx: int) -> void:
	if poly_kind == &"":
		return
	var abs_list := poly_abilities()
	if idx < 0 or idx >= abs_list.size():
		return
	if breath < 12.0:
		said.emit("out of breath")
		return
	_spend_breath(12.0)
	var ab: Dictionary = abs_list[idx]
	var ctx := EffectCtx.make(world, self, null, global_position)
	Effects.apply(ab.get("effects", []), ctx)
	Sfx.play(&"perk", 0.0, 0.9)
	said.emit(String(ab.get("name", "Ability")))


func _pour(s: ItemStack) -> void:
	var def := s.def()
	pack.take(s.uid)
	var at := global_position - global_basis.z * 1.2
	var ctx := EffectCtx.make(world, self, null, at)
	ctx.item = def
	Effects.apply(def.on_pour, ctx)
	Run.identify(def.id)
	said.emit("poured the " + Run.display_name(s))
	Effects.explain(ctx, self)
	Bus.item_used.emit(def.id, &"pour", self)


func _auto_target_stack(uses_needed: StringName) -> ItemStack:
	if uses_needed == &"identify":
		for st: ItemStack in pack.stacks:
			if not Run.is_known(st.id) or not st.known or (st.runic != &"" and not st.runic_known):
				return st
	if uses_needed == &"recharge":
		for st: ItemStack in pack.stacks:
			if st.def().get("cat") == &"wand" and st.charges < WandData.max_charges(st):
				return st
	var w := pack.get_uid(equipped.get(&"weapon", 0))
	if w != null and w.id != &"fists":
		return w
	var a := pack.get_uid(equipped.get(&"armour", 0))
	if a != null and a.id != &"rags":
		return a
	for st: ItemStack in pack.stacks:
		if st.def().get("cat") in [&"weapon", &"armour", &"wand"]:
			return st
	return null


## What a scroll can be turned on, for those that work on one thing: &"enchant" or &"identify".
func scroll_targets(need: StringName, scroll_uid := 0) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for st: ItemStack in pack.stacks:
		if st.uid == scroll_uid:
			continue
		if need == &"enchant":
			if st.def().get("cat") in [&"weapon", &"armour", &"wand"] and st.id not in [&"fists", &"rags"] and st.enchant < 10:
				out.append(st)
		elif not Run.is_known(st.id) or not st.known or (st.runic != &"" and not st.runic_known):
			out.append(st)
	return out


## Enchanting and Identify ask what you mean them for. (Protect Armour already says.)
func _scroll_need(def: Dictionary) -> StringName:
	if def.id == &"protect_armour":
		return &""
	for e: Dictionary in def.get("on_read", []):
		if e.get("do") in [&"enchant", &"identify"]:
			return e.do
	return &""


func _read_scroll(s: ItemStack, chosen: ItemStack = null) -> void:
	var need := _scroll_need(s.def())
	if need != &"" and chosen == null:
		var can := scroll_targets(need, s.uid)
		if can.is_empty() and Run.is_known(s.id):
			# keep the scroll: there is nothing for it to do
			said.emit("Nothing to %s." % ("enchant" if need == &"enchant" else "identify"))
			return
		if can.size() > 1 and pack_spell:
			pack_spell.open()
			(pack_spell.content as InventoryScreen).start_pick(s.uid, need)
			return
		if can.size() == 1:
			chosen = can[0]
	_body_act(&"cast", 0.8, 1.7)
	var def := s.def()
	var on_list: Array = def.get("on_read", [])
	var spare_scroll := xp_sys != null and randf() < xp_sys.skill_mod(&"scroll_spare")
	if not spare_scroll:
		pack.take(s.uid)
	else:
		said.emit("Ink Saver spared the scroll!")
	var ctx := EffectCtx.make(world, self, self, global_position)
	ctx.item = def
	ctx.stack = chosen
	if xp_sys:
		ctx.power *= xp_sys.skill_mult(&"scroll_power")
		if xp_sys.has_flag(&"scroll_shield"):
			statuses.add(&"shielded", 4.0, 1, self)
	if def.id == &"protect_armour":
		# it wards the suit you wear, never the weapon
		var worn := pack.get_uid(equipped.get(&"armour", 0))
		if worn != null and worn.id != &"rags":
			ctx.stack = worn
		else:
			on_list = on_list.filter(func(e: Dictionary) -> bool: return e.get("do") != &"enchant")
	for e: Dictionary in on_list:
		if e.get("do") in [&"enchant", &"identify", &"recharge"] and ctx.stack == null:
			ctx.stack = _auto_target_stack(e.get("do"))
	Effects.apply(on_list, ctx)
	Run.identify(def.id)
	if ctx.stack != null:
		said.emit("%s -> %s" % [def.name, Run.display_name(ctx.stack)])
	else:
		said.emit("read " + def.name)
	Effects.explain(ctx, self)
	Sfx.play(&"ui_praise", -2.0, 1.15)
	Bus.item_used.emit(def.id, &"read", self)


func _burn_scroll(s: ItemStack) -> void:
	var def := s.def()
	pack.take(s.uid)
	var at := global_position - global_basis.z * 1.4
	var ctx := EffectCtx.make(world, self, target, at)
	ctx.item = def
	Effects.apply(def.get("on_burn", []), ctx)
	Run.identify(def.id)
	said.emit("burned " + def.name)
	Effects.explain(ctx, self)
	Sfx.at(&"ignite", at, -2.0, 1.1)
	Bus.item_used.emit(def.id, &"burn", self)


func _ray_aim_point(max_dist := 18.0) -> Dictionary:
	var from := eye()
	var dir := -cam.global_basis.z
	var best_c: Creature = null
	var best_d := max_dist
	for c: Creature in world.creatures:
		if not c.alive():
			continue
		var to := c.global_position + Vector3.UP * (c.head_height * 0.55) - from
		var proj := to.dot(dir)
		if proj > 0.3 and proj < best_d:
			var perp := (to - dir * proj).length()
			if perp <= c.hit_radius + 0.55:
				best_d = proj
				best_c = c
	var hit_pos: Vector3
	if best_c != null:
		hit_pos = best_c.global_position + Vector3.UP * (best_c.head_height * 0.5)
	else:
		var ray := PhysicsRayQueryParameters3D.create(from, from + dir * max_dist)
		ray.exclude = [get_rid()]
		ray.collision_mask = 1
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		hit_pos = hit.position if hit else (from + dir * minf(10.0, max_dist))
	return {"creature": best_c, "pos": hit_pos}


func _zap_wand(s: ItemStack) -> void:
	_body_act(&"cast", 0.6, 2.2, 0.15)
	var affix: Dictionary = WandData.AFFIXES.get(s.affix, {})
	var cost: int = int(affix.get("charge_cost", 1))
	if s.charges < cost:
		said.emit("wand is dry")
		return
	var def := s.def()
	if randf() < float(affix.get("fizzle", 0.0)):
		said.emit("wand fizzled")
		Sfx.play(&"ui_pick", -4.0, 0.7)
		return
	var spare_wand := xp_sys != null and randf() < xp_sys.skill_mod(&"wand_spare")
	if not spare_wand:
		s.charges -= cost
	var aim := _ray_aim_point()
	var at: Vector3 = aim.pos
	var tgt: Node3D = aim.creature
	if tgt == null and def.id in [&"wand_healing", &"protection", &"invisibility", &"haste_other"]:
		tgt = self
	var ctx := EffectCtx.make(world, self, tgt, at)
	ctx.item = def
	ctx.stack = s
	ctx.power = (1.0 + 0.25 * maxf(0.0, float(s.enchant)) + 0.25 * float(affix.get("power_bonus", 0.0))) * (xp_sys.skill_mult(&"wand_power") if xp_sys else 1.0)
	if affix.get("random_effect", false):
		var wids := Defs.ids_of(&"wand")
		var rdef := Defs.item(wids[randi() % wids.size()])
		Effects.apply(rdef.get("on_zap", []), ctx)
	else:
		Effects.apply(def.get("on_zap", []), ctx)
	if float(affix.get("hp_cost", 0.0)) > 0.0:
		hurt(float(affix.hp_cost), &"magic", self)
	if randf() < float(affix.get("self_burn", 0.0)):
		statuses.add(&"burning", 4.0, 1, self)
	if randf() < float(affix.get("self_shock", 0.0)):
		hurt(3.0, &"shock", self)
	if float(affix.get("recoil", 0.0)) > 0.0:
		velocity += cam.global_basis.z * float(affix.recoil)
	Run.identify(def.id)
	_wand_beam(eye() - cam.global_basis.z * 0.5 + cam.global_basis.x * 0.2, at, def.get("color", Color.CYAN))
	Sfx.play(&"perk", -1.0, 1.3)
	said.emit(Run.display_name(s))
	Effects.explain(ctx, self)
	pack.changed.emit()
	Bus.item_used.emit(def.id, &"zap", self)


func _snap_wand(s: ItemStack) -> void:
	var def := s.def()
	var affix: Dictionary = WandData.AFFIXES.get(s.affix, {})
	pack.take(s.uid, 1)
	var at := global_position - global_basis.z * 2.2
	var ctx := EffectCtx.make(world, self, target, at)
	ctx.item = def
	ctx.power = (1.0 + 0.25 * maxf(0.0, float(s.enchant)) + 0.25 * float(affix.get("power_bonus", 0.0))) * 1.5
	Effects.apply(def.get("on_snap", def.get("on_zap", [])), ctx)
	Run.identify(def.id)
	_wand_beam(eye() - cam.global_basis.z * 0.4, at, def.get("color", Color.WHITE))
	Sfx.at(&"boom", at, 0.0, 1.3)
	said.emit("SNAPPED " + def.name)
	Effects.explain(ctx, self)
	Bus.item_used.emit(def.id, &"snap", self)


func _wand_beam(from: Vector3, to: Vector3, col: Color) -> void:
	var diff := to - from
	var length := diff.length()
	if length < 0.1 or world == null:
		return
	var m := MeshInstance3D.new()
	m.mesh = Look.cyl(0.035, 0.035, length, 6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material_override = mat
	world.add_child(m)
	m.global_position = (from + to) * 0.5
	m.look_at(to, Vector3.UP)
	m.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var tw := m.create_tween()
	tw.tween_property(mat, ^"albedo_color:a", 0.0, 0.25)
	tw.tween_callback(m.queue_free)


func _eat_food(s: ItemStack) -> void:
	_body_act(&"drink", 0.9, 3.0, 0.8)
	_rooted_t = 0.75
	var def := s.def()
	pack.take(s.uid)
	var ctx := EffectCtx.make(world, self, self, global_position)
	ctx.item = def
	if def.id == &"meat" and has_charm(&"carnivore"):
		statuses.add(&"strong", 15.0, 1, self)
		heal(4.0)
	else:
		Effects.apply(def.get("on_eat", []), ctx)
		if ctx.hits == 0:
			ctx.why = "Filling, but it did nothing more for you."
	Sfx.play(&"ui_pick", 0.0, 0.85)
	if xp_sys:
		if xp_sys.skill_mod(&"food_heal") > 0.0:
			heal(4.0 * xp_sys.skill_mod(&"food_heal"))
			if world and world.hud:
				world.hud.trigger_upgrade(&"mut_feast", "Deep Belly", Color("ffd24a"))
		if xp_sys.has_flag(&"eat_berserk"):
			statuses.add(&"strong", 6.0, 1, self)
			statuses.add(&"hasted", 6.0, 1, self)
			if world and world.hud:
				world.hud.trigger_upgrade(&"mut_eat_berserk", "Blood-Feast", Color("ff6a4a"))
	said.emit("ate " + def.name)
	if not def.get("on_eat", []).is_empty():
		Effects.explain(ctx, self)
	Bus.item_used.emit(def.id, &"eat", self)


func _plant_seed(s: ItemStack) -> void:
	var def := s.def()
	pack.take(s.uid)
	var at := global_position - global_basis.z * 1.4
	var ctx := EffectCtx.make(world, self, null, at)
	ctx.item = def
	Effects.apply(def.get("on_plant", []), ctx)
	Sfx.at(&"land", at, -2.0, 0.9)
	said.emit("planted " + def.name)
	Effects.explain(ctx, self)
	Bus.item_used.emit(def.id, &"plant", self)


func _coat_weapon(s: ItemStack) -> void:
	var def := s.def()
	pack.take(s.uid)
	_coated_effects = def.get("on_throw", def.get("on_drink", [])).duplicate()
	_coated_hits = 5
	Run.identify(def.id)
	Sfx.play(&"perk", -2.0, 1.1)
	said.emit("coated blade with " + Run.display_name(s))
	Bus.item_used.emit(def.id, &"coat", self)


func _drop_decoy(s: ItemStack) -> void:
	drop_stack(s.uid)
	world.noise(global_position, 10.0)
	said.emit("left decoy")


func toggle_explore() -> void:
	if auto_explore:
		auto_explore.toggle()


## K: with a choice waiting it is the three medals, otherwise the constellation.
func open_skills() -> void:
	if hp > 0.0 and not SpellCircle.showing() and skill_spell and not LevelUpCard.show_for(self):
		skill_spell.open()


func _open_level_up_deferred() -> void:
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(0.6, true, false, true).timeout
	# whatever else is on screen goes first
	while is_inside_tree() and hp > 0.0 and (SpellCircle.showing() or CompareCard.open_now or tree.paused):
		await tree.create_timer(0.3, true, false, true).timeout
	if is_inside_tree() and hp > 0.0:
		if not LevelUpCard.open_now and not LevelUpCard.show_for(self):
			if xp_sys and xp_sys.points > 0 and LevelUpCard.offer(xp_sys).is_empty():
				xp_sys.points -= 1
				max_hp += 8.0
				hp = minf(max_hp, hp + 8.0)
				strength += 1
				hp_changed.emit(hp, max_hp)
				xp_sys.points_changed.emit(xp_sys.points)
				said.emit("Body honed! +8 Max HP, +1 STR")


## Puts the whole stack on the floor in front of you.
func drop_stack(uid: int) -> void:
	var s := pack.get_uid(uid)
	if s == null or s.id == &"rags":
		return
	var slot: Variant = equipped.find_key(uid)
	pack.take(uid, s.count)
	if slot != null:
		equipped.erase(slot)
		if slot == &"weapon" and _right:
			_show_weapon()
	var at := global_position - global_basis.z * 1.4
	at.y = world.map.height_at(at)
	var kind := &"weapon" if s.def().cat == &"weapon" else (&"armor" if s.def().cat == &"armour" else &"consumable")
	var loot := Loot.make(world, kind, s.id, at)
	loot.stack = s
	world.add_child(loot)
	Sfx.play(&"land", -6.0, 1.3)


func bind_quick(i: int, id: StringName) -> void:
	# one key per thing: if it was on another, the two swap
	var had := quick[i]
	for k in quick.size():
		if quick[k] == id and k != i:
			quick[k] = had
	quick[i] = id
	Sfx.play(&"ui_pick")
	var thing: String = SkillData.ALL[id].name if SkillData.ALL.has(id) else Run.display_name(pack.find(id))
	said.emit("%s is now on key %d" % [thing, i + 1])


## Keys 1-4: wear it, drink it, throw it, or trigger a bound active skill.
func use_quick(i: int) -> void:
	if _blocked_by_status():
		return
	var id := quick[i]
	if id == &"":
		if Options.using_controller():
			said.emit("D-Pad %s is empty. Hold %s, pick something and press D-Pad %s." % [["Up", "Right", "Down", "Left"][i], Options.btn_short(&"wheel"), ["Up", "Right", "Down", "Left"][i]])
		else:
			said.emit("Key %d is empty. Hold Tab, point at something and press %d." % [i + 1, i + 1])
		return
	if SkillData.ALL.has(id):
		if xp_sys and xp_sys.activate_skill(id, self, world):
			quick_used.emit(i)
		elif xp_sys and xp_sys.cooldown_left(id) > 0.0:
			said.emit("%s cooling down (%.1fs)" % [SkillData.ALL[id].name, xp_sys.cooldown_left(id)])
		else:
			said.emit("memory not ready")
		return
	var s := pack.find(id)
	if s == null:
		said.emit("none left")
		return
	var use := primary_use(s)
	if use != &"":
		use_stack(s.uid, use)
		quick_used.emit(i)


func open_pack() -> void:
	if hp > 0.0 and not SpellCircle.showing():
		pack_spell.open()


func open_wheel() -> void:
	if hp > 0.0 and not SpellCircle.any_open():
		# seen from behind, it stands ahead of you to one side; through your own eyes, dead centre
		wheel_spell.stand(WHEEL_ASIDE if third_person else 0.0, WHEEL_TURN if third_person else 0.0)
		wheel_spell.open()


func shout() -> void:
	Babble.voice(voice_kind, "shout", global_position, voice_pitch)
	world.noise(global_position, 22.0)
	said.emit("HEY!")


func throw_off_hand() -> void:
	_throw()


func _check_load() -> void:
	pack.slots = 20 + strength
	if pack.over():
		statuses.add(&"burdened")
	else:
		statuses.remove(&"burdened")


## The player's torch lights the world, not the hands holding it.
func _light_own_torch(torch: Node3D) -> void:
	for l: OmniLight3D in torch.find_children("*", "OmniLight3D", true, false):
		l.omni_range = 11.0
		l.light_energy = 1.3
		l.light_cull_mask = 1
		l.shadow_enabled = world.lantern_shadows
		l.set_meta(&"base", 1.3)
		# from in front of you, so the walls ahead get it and your fist doesn't
		l.position = Vector3(0.3, 1.1, -0.6)


func _layer(root: Node, layer: int) -> void:
	if root is VisualInstance3D and not (root is Light3D):
		(root as VisualInstance3D).layers = 1 << (layer - 1)
	for gi: Node in root.find_children("*", "VisualInstance3D", true, false):
		if not (gi is Light3D):
			(gi as VisualInstance3D).layers = 1 << (layer - 1)


## Puts something in the off hand (dropping what was there).
func hold(item: Node3D) -> void:
	if off_hand:
		_drop_off_hand()
	off_hand = item
	if item.get_parent():
		item.get_parent().remove_child(item)
	_left_anchor.add_child(item)
	item.transform = Transform3D.IDENTITY
	_layer(item, 2)
	if item.name == "Torch":
		_light_own_torch(item)
	match item.name:
		"Torch":
			item.position = Vector3(0, -0.05, 0)
			item.rotation = Vector3(-0.25, 0, 0.12)
		"Chicken":
			item.position = Vector3(0.05, -0.15, -0.05)
			item.rotation = Vector3(0, PI, 0)
		_:
			item.position = Vector3(0, -0.02, 0)
	# the left fist closes on a torch's handle; anything else sits on the knuckles
	if item.name == "Torch":
		_grip_l.position = item.position
		_grip_l.rotation = item.rotation
	else:
		_grip_l.position = Vector3(0.0, -0.09, 0.02)
		_grip_l.rotation = Vector3(-0.3, 0.0, 0.0)
	_dress_body()


func _drop_off_hand() -> void:
	if off_hand == null:
		return
	var item := off_hand
	off_hand = null
	_dress_body()
	_layer(item, 1)
	var p := Pickup.wrap(world, item)
	world.add_child(p)
	p.throw_from(eye() - cam.global_basis.z * 0.6, -cam.global_basis.z * 2.0, self)


# --- input ----------------------------------------------------------------------------------

## Looking runs in _input, ahead of the interface, so nothing drawn on screen can swallow it.
func _input(event: InputEvent) -> void:
	Options.note_input(event)
	if hp <= 0.0 or SpellCircle.any_open():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if lock != null:
			# locked on: a hard flick of the mouse hops to the next enemy that way
			_flick += (event as InputEventMouseMotion).relative.x
			if absf(_flick) > 160.0:
				_switch_lock(signf(_flick))
				_flick = 0.0
		else:
			_look((event as InputEventMouseMotion).relative * mouse_sens)
	elif event is InputEventPanGesture:
		# some touchpads send a two-finger drag as a pan gesture instead of motion
		_look((event as InputEventPanGesture).delta * 0.04)


func _look(by: Vector2) -> void:
	rotate_y(-by.x)
	head.rotate_x(-by.y)
	head.rotation.x = clampf(head.rotation.x, -1.45, 1.45)


func _unhandled_input(event: InputEvent) -> void:
	if SpellCircle.any_open() or TitleScreen.open_now or get_tree().paused or not visible:
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and hp > 0.0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_MIDDLE and hp > 0.0:
		toggle_lock()
	if event is InputEventJoypadButton and not event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_LEFT_SHOULDER:
		# let go before it counted as a hold: that was a tap, so roll
		if _l1_down_ms >= 0 and hp > 0.0:
			_l1_down_ms = -1
			_dodge()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed and hp > 0.0:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_LEFT_SHOULDER:
				_l1_down_ms = Time.get_ticks_msec()
				_l1_dev = event.device
				get_viewport().set_input_as_handled()
				return
			JOY_BUTTON_LEFT_STICK:
				if not in_combat() and Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back").length() < 0.25:
					var corpse := nearest_corpse()
					if corpse != null:
						corpse.interact(self)
						get_viewport().set_input_as_handled()
						return
			JOY_BUTTON_RIGHT_STICK:
				toggle_lock()
				get_viewport().set_input_as_handled()
				return
			JOY_BUTTON_DPAD_UP:
				use_quick(0)
				get_viewport().set_input_as_handled()
				return
			JOY_BUTTON_DPAD_RIGHT:
				use_quick(1)
				get_viewport().set_input_as_handled()
				return
			JOY_BUTTON_DPAD_DOWN:
				use_quick(2)
				get_viewport().set_input_as_handled()
				return
			JOY_BUTTON_DPAD_LEFT:
				use_quick(3)
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey and event.pressed and not event.echo and hp > 0.0:
		match (event as InputEventKey).physical_keycode:
			KEY_F5, KEY_P:
				toggle_third_person()
				get_viewport().set_input_as_handled()
			KEY_TAB:
				open_wheel()
				get_viewport().set_input_as_handled()
			KEY_Z:
				toggle_lock()
			KEY_C, KEY_CTRL:
				_dodge()
			KEY_1, KEY_2, KEY_3, KEY_4:
				use_quick((event as InputEventKey).physical_keycode - KEY_1)
			KEY_I:
				open_pack()
				get_viewport().set_input_as_handled()
			KEY_K:
				open_skills()
				get_viewport().set_input_as_handled()
			KEY_X:
				toggle_explore()
				get_viewport().set_input_as_handled()
			KEY_G:
				if auto_explore:
					auto_explore.go_stairs()
				get_viewport().set_input_as_handled()
			KEY_R:
				if focus and is_instance_valid(focus) and focus.has_method(&"steal"):
					focus.call(&"steal", self)
					get_viewport().set_input_as_handled()
			KEY_U:
				var corpse := nearest_corpse()
				if corpse != null:
					corpse.interact(self)
					get_viewport().set_input_as_handled()


func in_combat() -> bool:
	if _combat_t > 0.0:
		return true
	if world == null or not world.get(&"creatures"):
		return false
	for c: Creature in world.creatures:
		if c is Monster and c.alive() and c.state != Creature.S.SLEEP and _flat_to(c).length() < 8.0:
			return true
	return false


func nearest_corpse() -> Monster:
	if world == null or not world.get(&"creatures"):
		return null
	var best: Monster = null
	var best_d := 3.0
	for c: Creature in world.creatures:
		if c is Monster and c.state == Creature.S.DEAD and (c._parts == null or c._parts.visible):
			var d := _flat_to(c).length()
			if d <= best_d:
				best_d = d
				best = c as Monster
	return best


func _spend_breath(amt: float) -> void:
	if amt <= 0.0:
		return
	breath = maxf(0.0, breath - amt)
	_breath_delay = 0.65
	breath_changed.emit(breath, max_breath)


func _tick_charms(delta: float) -> void:
	if has_charm(&"regeneration") and hp > 0.0 and hp < max_hp:
		_charm_regen_acc += 0.2 * float(charm_power(&"regeneration")) * delta
		if _charm_regen_acc >= 0.5:
			var amt := floorf(_charm_regen_acc * 2.0) * 0.5
			_charm_regen_acc -= amt
			heal(amt)
	if has_charm(&"wisps"):
		_wisp_cd -= delta
		if _wisp_cd <= 0.0 and world:
			_wisp_cd = 60.0
			Effects.apply([{"do": &"summon", "kind": &"rat", "ally": true, "secs": 30.0}], EffectCtx.make(world, self, null, global_position))
	if has_charm(&"shuffling") and not _shuffling_used and hp < max_hp * 0.25 and world:
		_shuffling_used = true
		for c: Creature in world.creatures:
			if c.alive() and c._flat_dist(global_position) < 12.0:
				Effects.apply([{"do": &"teleport", "radius": 1.0}], EffectCtx.make(world, self, c, c.global_position))
		said.emit("CHARM OF SHUFFLING!")
	var wisdom := 1.0 + 0.3 * float(charm_power(&"wisdom"))
	_recharge_acc += delta * wisdom
	if _recharge_acc >= 1.0:
		var step := _recharge_acc
		_recharge_acc = 0.0
		for s: ItemStack in pack.stacks:
			if s.def().get("cat") == &"wand" and s.charges < WandData.max_charges(s):
				var rt := WandData.recharge_time(s)
				var prog := float(s.get_meta(&"rprog", 0.0)) + step
				if prog >= rt:
					s.charges += 1
					prog -= rt
					pack.changed.emit()
				s.set_meta(&"rprog", prog)


## Levitating lifts eye and body off the floor, bobbing.
func _hoist(delta: float) -> void:
	var up := statuses.has(&"levitating")
	if not up and _hover <= 0.0:
		return
	_hover = move_toward(_hover, 0.55 if up else 0.0, delta * 1.4)
	var y := _hover + (sin(Time.get_ticks_msec() * 0.0028) * 0.06 if up else 0.0)
	head.position.y = EYE_Y + y
	if _body:
		_body.position.y = y


func _physics_process(delta: float) -> void:
	if hp <= 0.0:
		return
	_hoist(delta)
	_l1_tick()
	var busy := SpellCircle.any_open() or CompareCard.open_now
	var turn := float(Input.is_physical_key_pressed(KEY_L)) - float(Input.is_physical_key_pressed(KEY_J))
	var tilt := float(Input.is_physical_key_pressed(KEY_U))
	if not busy and (turn != 0.0 or tilt != 0.0):
		_look(Vector2(turn * 2.2 * delta, -tilt * 1.6 * delta))
	_swing_cd -= delta
	if poly_kind != &"":
		_poly_t -= delta
		if _poly_t <= 0.0:
			end_polymorph()
	_kick_cd -= delta
	_dodge_cd -= delta
	_combo_t -= delta
	_buffered_swing -= delta
	parry_t = maxf(0.0, parry_t - delta)
	riposte_t = maxf(0.0, riposte_t - delta)
	dodge_attack_t = maxf(0.0, dodge_attack_t - delta)
	_guard_break_t = maxf(0.0, _guard_break_t - delta)
	_breath_delay = maxf(0.0, _breath_delay - delta)
	if _guard_break_t <= 0.0 and not busy and not statuses.flag(&"cannot_act"):
		_tick_charms(delta)
	_lock_step(delta)
	_sharp_cd = maxf(0.0, _sharp_cd - delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
		_fall_speed = minf(velocity.y, _fall_speed)
	elif not _was_on_floor and _fall_speed < -3.0:
		Sfx.play(&"land", clampf(_fall_speed * 0.4, -10.0, 0.0))
		_shake = 0.1
		_land_hurt(-_fall_speed)
		if _fall_speed < DROP_SPEED:
			_rooted_t = maxf(_rooted_t, LAND_T)       # feet first, then you may move
		_fall_speed = 0.0
	_was_on_floor = is_on_floor()
	if statuses.flag(&"cannot_act") or _guard_break_t > 0.0:
		guarding = false
		velocity.x = 0.0
		velocity.z = 0.0
		_dodge_t = 0.0
		move_and_slide()
		_feel(delta, 0.0)
		return
	# stood still for a swallow, so the body does not slide about; a roll breaks it off
	_rooted_t = maxf(0.0, _rooted_t - delta)
	if _rooted_t > 0.0 and _dodge_t <= 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 40.0 * delta)
		move_and_slide()
		_update_focus()
		_joy_look(delta)
		_feel(delta, 0.0)
		return
	if Input.is_action_just_pressed(&"jump") and is_on_floor():
		if breath >= 6.0:
			velocity.y = 4.6 * (xp_sys.skill_mult(&"jump_mult") if xp_sys else 1.0)
			Sfx.play(&"jump")
			_spend_breath(12.0)
			_beat_flames()
	if _dodge_t > 0.0:
		# rolling: a fast, committed slide that eases out
		_dodge_t -= delta
		var k := clampf(_dodge_t / DODGE_TIME, 0.0, 1.0)
		velocity.x = _dodge_dir.x * DODGE_SPEED * (0.35 + k * 0.65)
		velocity.z = _dodge_dir.z * DODGE_SPEED * (0.35 + k * 0.65)
		move_and_slide()
		# throwing yourself at a broken rib or a bed of crystals has a price
		if _sharp_cd <= 0.0 and _sharp_under():
			_sharp_cd = 1.2
			said.emit("You throw yourself onto something sharp!")
			hurt(3.0, &"pierce", null)
		_update_focus()
		_feel(delta, DODGE_SPEED)
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not Input.get_connected_joypads().is_empty()
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if auto_explore and auto_explore.active:
		if input.length() > 0.1 or (captured and Input.is_action_just_pressed(&"attack")):
			auto_explore.stop("")
		else:
			auto_explore.step(delta)
			move_and_slide()
			_collect_nearby_gold()
			_update_focus()
			_joy_look(delta)
			_feel(delta, walk_speed)
			return
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var full := haul.carrying()     # both arms round a barrel
	var sprinting := Input.is_action_pressed(&"sprint") and dir.length() > 0.1 and breath > 2.0 and not full
	if sprinting:
		_spend_breath(14.0 * delta)
	var armor_def := Defs.item(armor_id)
	var worn := pack.get_uid(equipped.get(&"armour", 0))
	_burden_t = _burden_t + delta if worn and worn.runic == &"burden" else 0.0
	var str_pen := Run.strength_penalty(_weighed(armor_def))
	var spd := walk_speed * (1.55 if sprinting else 1.0) \
		* statuses.mod(&"speed") * float(armor_def.get("speed", 1.0)) * float(str_pen.speed_mult)
	if full:
		spd *= Haul.SPEED
	if Run.has_boon(&"quickstep"):
		spd *= 1.1
	if xp_sys:
		spd *= xp_sys.skill_mult(&"move_speed")
		var in_water := world != null and world.map != null and Rules.is_water_tile(world.map, world.map.cell_of(global_position))
		if in_water:
			spd *= xp_sys.skill_mult(&"water_speed")
			if xp_sys.has_skill(&"water_borne"):
				if _body_model:
					Look.coat(_body_model, true, &"water_coat", Color(0.25, 0.72, 1.0, 0.42))
				if world and world.hud:
					world.hud.trigger_upgrade(&"water_borne", "Tide-Born", Color("5ab8ff"))
		elif _body_model:
			Look.coat(_body_model, false, &"water_coat", Color.WHITE)
		if xp_sys.has_flag(&"low_hp_speed") and hp < max_hp * 0.35:
			spd *= 1.25
			if world and world.hud:
				world.hud.trigger_upgrade(&"mut_low_hp_speed", "Adrenaline", Color("a482f2"))
	if has_charm(&"hotfeet") and world and world.sim.burning.has(world.map.cell_of(global_position)):
		spd *= 1.4
	var want_offhand := captured and not busy and not full and Input.is_action_pressed(&"off_hand")
	if captured and not busy and not full and Input.is_action_just_pressed(&"off_hand"):
		var oh_s := pack.get_uid(equipped.get(&"offhand", 0))
		if oh_s != null and oh_s.def().get("cat") == &"wand":
			_zap_wand(oh_s)
		else:
			parry_t = 0.22 * (1.5 if bool(assists.get("parry_bonus", false)) else 1.0)
	guarding = want_offhand and breath > 0.5
	if guarding:
		spd *= 0.6
	elif _breath_delay <= 0.0 and breath < max_breath:
		var regen := 42.0 if dir.length() < 0.05 else 34.0
		if xp_sys:
			regen *= xp_sys.skill_mult(&"breath_regen")
		breath = minf(max_breath, breath + regen * delta)
		breath_changed.emit(breath, max_breath)
	# dropping further than a jump: no steering until you are down
	if not is_on_floor() and _fall_speed < DROP_SPEED and not statuses.has(&"levitating"):
		dir = Vector3.ZERO
	var accel := 14.0 if is_on_floor() else 3.0
	velocity.x = move_toward(velocity.x, dir.x * spd, accel * spd * delta)
	velocity.z = move_toward(velocity.z, dir.z * spd, accel * spd * delta)
	move_and_slide()
	if world.map.at(world.map.cell_of(global_position)) == DungeonMap.T.WATER:
		velocity.x *= 0.92
		velocity.z *= 0.92
	_collect_nearby_gold()
	_update_focus()
	if haul.carrying():
		# hands full: the only things to do are set it down or throw it
		focus = haul.held
		focus_text = "[E] Set down %s\nF to throw it" % Breakable.NAMES.get(haul.held.kind, "it")
		_heavy_charging = false
		_buffered_swing = 0.0
		var throw_now := _throw_pressed()
		if not busy:
			if Input.is_action_just_pressed(&"use") or (captured and Input.is_action_just_pressed(&"attack")):
				haul.place()
			elif throw_now:
				haul.toss()
		_joy_look(delta)
		_feel(delta, Vector2(velocity.x, velocity.z).length())
		return
	if captured and not busy and Input.is_action_just_pressed(&"attack") and not Input.is_action_pressed(&"attack"):
		if _swing_cd <= 0.0:
			_attack()
		else:
			_buffered_swing = 0.35
	if captured and not busy and Input.is_action_pressed(&"attack"):
		if bool(assists.get("hold_repeat", false)):
			if _swing_cd <= 0.0:
				_attack()
		else:
			if Input.is_action_just_pressed(&"attack"):
				_heavy_charging = true
				_heavy_t = 0.0
			elif _heavy_charging:
				_heavy_t += delta
				if _heavy_t >= 0.28 and _swing_cd <= 0.0:
					_heavy_charging = false
					_attack(&"heavy")
	elif _heavy_charging:
		_heavy_charging = false
		if captured and not busy:
			if _swing_cd <= 0.0:
				_attack()
			else:
				_buffered_swing = 0.3
	if _buffered_swing > 0.0 and _swing_cd <= 0.0:
		_buffered_swing = 0.0
		_attack()
	if Input.is_action_just_pressed(&"kick") and _kick_cd <= 0.0 and captured and not busy:
		_kick()
	if Input.is_action_just_pressed(&"use") and not busy:
		_use()
	if _throw_pressed() and not busy:
		_throw()
	if Input.is_action_just_pressed(&"shout") and not busy:
		shout()
	_joy_look(delta)
	_feel(delta, Vector2(velocity.x, velocity.z).length())
	# torch-carrying through gas, oil, hay, or webs sets them alight
	if off_hand and off_hand.name == "Torch":
		var c: Vector2i = world.map.cell_of(global_position)
		if world.sim.gas_at(c) > 0.14 or world.sim.surface_at(c) in [&"oil", &"web"] or world.map.at(c) == DungeonMap.T.HAY:
			world.sim.ignite(c, 3)


## L1 / LB held past a tap: the item wheel opens (and a later let-go picks, as with Tab).
func _l1_tick() -> void:
	if _l1_down_ms < 0:
		return
	if SpellCircle.any_open() or get_tree().paused or not Input.is_joy_button_pressed(_l1_dev, JOY_BUTTON_LEFT_SHOULDER):
		# the let-go was missed (a menu took it): forget the press rather than roll later
		if not Input.is_joy_button_pressed(_l1_dev, JOY_BUTTON_LEFT_SHOULDER) or SpellCircle.any_open():
			_l1_down_ms = -1
		return
	if Time.get_ticks_msec() - _l1_down_ms >= L1_HOLD_MS:
		_l1_down_ms = -1
		open_wheel()


## F, or a pull of L2 / LT (once per pull: it has to be let go before the next).
func _throw_pressed() -> bool:
	var pull := Options.trigger(Options.active_pad(), true)
	var edge := false
	if pull > 0.5 and not _lt_down:
		_lt_down = true
		edge = true
	elif pull < 0.3:
		_lt_down = false
	return edge or Input.is_action_just_pressed(&"throw")


## The right stick turns the view. Only the controller in use is read, a small dead centre is
## ignored, and nothing is carried over: when the stick is back in the middle the view stops.
func _joy_look(delta: float) -> void:
	var jid := Options.active_pad()
	if jid < 0 or hp <= 0.0 or statuses.flag(&"cannot_act") or get_tree().paused or SpellCircle.any_open() or TitleScreen.open_now or not visible:
		return
	# the looking stick's own dead centre (raised in the settings for a stick that drifts)
	var eff_dz := Options.stick_dead(not Options.swap_sticks)
	var jname := Input.get_joy_name(jid).to_lower()
	var unmapped_ds := not Input.is_joy_known(jid) and ("dual" in jname or "sony" in jname or "wireless controller" in jname or "ps4" in jname or "ps5" in jname)
	# R2 / RT: auto-explore, once per pull
	var rt := Options.trigger(jid, false)
	if rt > 0.55 and not _rt_down:
		_rt_down = true
		toggle_explore()
	elif rt < 0.3:
		_rt_down = false
	var rx := Input.get_joy_axis(jid, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(jid, JOY_AXIS_TRIGGER_RIGHT if unmapped_ds else JOY_AXIS_RIGHT_Y)
	if Options.swap_sticks:
		# swapped in the Controller settings: the left stick turns the view
		rx = Input.get_joy_axis(jid, JOY_AXIS_LEFT_X)
		ry = Input.get_joy_axis(jid, JOY_AXIS_LEFT_Y)
	# an axis that sits away from the middle when first seen is a trigger or a broken pad: not used
	var xk := "%d:rx%d" % [jid, int(Options.swap_sticks)]
	var yk := "%d:ry%d" % [jid, int(Options.swap_sticks)]
	if absf(rx) < 0.60:
		_joy_axis_ok[xk] = true
	if absf(ry) < 0.60:
		_joy_axis_ok[yk] = true
	if not bool(_joy_axis_ok.get(xk, false)):
		rx = 0.0
	if not bool(_joy_axis_ok.get(yk, false)):
		ry = 0.0
	var raw := Vector2(rx, ry)
	# a tilt that has not moved by a hair in a second and a half is a value the driver left behind when
	# the stick was let go (no thumb is that still): treat it as centred until it changes
	if raw.distance_to(_stick_last) < 0.004:
		_stick_same_t += delta
	else:
		_stick_same_t = 0.0
	_stick_last = raw
	# a thumb is never this still: a reading that has not changed at all for a third of a second is
	# one the driver left behind when the stick sprang back, so it counts as let go (any change at
	# all, even a hair, gives the stick back at once)
	if not _stick_stuck and _stick_same_t > 0.35 and raw.length() > eff_dz and raw.length() < 0.95:
		_stick_stuck = true
		_stick_stuck_at = raw
	elif _stick_stuck and raw.distance_to(_stick_stuck_at) > 0.012:
		_stick_stuck = false
		_stick_same_t = 0.0
	if _stick_stuck:
		return
	if lock != null:
		# locked on, the view follows the foe. A lock that took itself is let go of by pushing
		# the stick (so it never seems to turn on its own); a lock you chose hops with a hard flick.
		if _lock_auto:
			# with a controller the lock that took itself does not hold the view: the stick still
			# turns it, and a firm push lets go of the lock as well
			if raw.length() > 0.5:
				_lock_veto = lock
				_lock_auto = false
				_set_lock(null)
		else:
			if absf(raw.x) > 0.85 and not _pad_flicked:
				_pad_flicked = true
				_switch_lock(signf(raw.x))
			elif absf(raw.x) < 0.4:
				_pad_flicked = false
			return
	# one round dead centre for the whole stick, scaled so the edge of it is a gentle start
	var slen := raw.length()
	if slen <= eff_dz:
		return
	var mag := clampf((slen - eff_dz) / maxf(0.05, 1.0 - eff_dz), 0.0, 1.0)
	var look_v := raw.normalized() * pow(mag, 1.6)
	if pad_invert_y:
		look_v.y = -look_v.y
	_look(look_v * pad_sens * delta)


## A big blow to you shakes the controller, harder the bigger it is. Chip damage does not.
func _rumble_hit(amount: float) -> void:
	if not pad_rumble or not Options.using_controller():
		return
	var big := maxf(8.0, max_hp * 0.15)
	if amount < big and hp > 0.0:
		return
	var k := clampf(amount / maxf(1.0, max_hp * 0.4), 0.0, 1.0)
	var weak := lerpf(0.55, 1.0, k)
	var strong := lerpf(0.7, 1.0, k)
	var secs := lerpf(0.22, 0.5, k) if hp > 0.0 else 0.7
	var jid := Options.active_pad()
	if jid >= 0:
		Input.start_joy_vibration(jid, weak, strong, secs)


# --- what is in front of you -------------------------------------------------------------------

# --- Z-targeting ---------------------------------------------------------------------------------

## A roll in the way you are moving (back if you are standing still). The first part cannot be hit.
func _dodge() -> void:
	if _dodge_cd > 0.0 or _dodge_t > 0.0 or hp <= 0.0 or not is_on_floor() or statuses.flag(&"cannot_act"):
		return
	if statuses.flag(&"burdened"):
		said.emit("too much to roll with")
		return
	var cost := 22.0 * (0.6 if Run.has_boon(&"quickstep") else 1.0)
	if xp_sys:
		cost *= xp_sys.skill_mult(&"dodge_cost")
	_spend_breath(cost)
	haul.drop()
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if input.length() < 0.2:
		input = Vector2(0, 1)
	_dodge_dir = (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	_dodge_t = DODGE_TIME
	_dodge_cd = 0.75
	dodge_attack_t = DODGE_TIME + 0.45
	_beat_flames(2.5)
	Sfx.play(&"jump", -3.0, 1.3)


func is_dodging() -> bool:
	return _dodge_t > DODGE_TIME * 0.12


## Something swung at you and you were not there.
func dodged(_by: Node3D) -> void:
	statuses.add(&"focused")
	dodge_attack_t = 0.85
	Sfx.play(&"ui_praise", -4.0, 1.4)
	world.hitstop(0.10)
	said.emit("SLIPPED IT: hit back!")


func _is_ally(c: Creature) -> bool:
	return c != null and (c.faction == &"player" or c.state == Creature.S.FOLLOW or c.has_meta(&"ally"))


func _lockable(c: Creature) -> bool:
	if not is_instance_valid(c) or not c.alive() or _is_ally(c):
		return false
	if not (c is Monster or c.hostile_to.has(&"player")):
		return false
	var to := c.global_position - global_position
	to.y = 0.0
	return to.length() < LOCK_RANGE and world.line_of_sight(world.map.cell_of(global_position), c.cell())


## Locks on to whatever is nearest the middle of your view, or lets go.
func toggle_lock() -> void:
	if lock != null:
		# letting go by hand: do not snatch it straight back
		_lock_veto = lock
		_lock_auto = false
		_set_lock(null)
		return
	_lock_veto = null
	_lock_auto = false
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var best: Creature = null
	var best_score := INF
	for c: Creature in world.creatures:
		if not _lockable(c):
			continue
		var to := _flat_to(c)
		var facing := fwd.dot(to.normalized()) if to.length() > 0.05 else 1.0
		var score := to.length() * 0.35 + (1.0 - facing) * 9.0
		if score < best_score:
			best_score = score
			best = c
	if best == null:
		said.emit("nothing to lock on to")
		return
	_set_lock(best)


## Hops the lock to the next enemy to the right (+1) or left (-1).
func _switch_lock(dir: float) -> void:
	var right := global_basis.x
	right.y = 0.0
	var best: Creature = null
	var best_d := INF
	for c: Creature in world.creatures:
		if c == lock or not _lockable(c):
			continue
		var side := _flat_to(c).dot(right) - _flat_to(lock).dot(right)
		if side * dir <= 0.0:
			continue
		if absf(side) < best_d:
			best_d = absf(side)
			best = c
	if best:
		_set_lock(best)


func _set_lock(c: Creature, quiet := false) -> void:
	if _lock_marker and is_instance_valid(_lock_marker):
		_lock_marker.queue_free()
	_lock_marker = null
	lock = c
	_lock_lost = 0.0
	if c == null:
		return
	if not quiet:
		Sfx.play(&"ui_pick", -2.0, 1.4)
	_lock_marker = MeshInstance3D.new()
	_lock_marker.mesh = _lock_reticle_mesh()
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lmat.albedo_color = Color(1.0, 0.24, 0.16, 0.92)
	_lock_marker.material_override = lmat
	var r := maxf(0.78, c.hit_radius * 1.5)
	_lock_marker.scale = Vector3(r, 1.0, r)
	_lock_marker.position = Vector3(0, 0.04, 0)
	_lock_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(_lock_marker)


static func _lock_reticle_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 32
	var r_in := 0.86
	var r_out := 0.98
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var p0 := Vector3(cos(a0) * r_in, 0.0, sin(a0) * r_in)
		var p1 := Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out)
		var p2 := Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out)
		var p3 := Vector3(cos(a1) * r_in, 0.0, sin(a1) * r_in)
		st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p2)
		st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p3)
	for k in 4:
		var a := k * PI * 0.5
		var fwd := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a))
		var tip := fwd * 0.60
		var b_l := fwd * 0.94 + side * 0.17
		var b_r := fwd * 0.94 - side * 0.17
		st.add_vertex(tip); st.add_vertex(b_l); st.add_vertex(b_r)
	return st.commit()


func _aim_at(c: Creature, yaw_rate: float, pitch_rate: float, delta: float) -> void:
	var aim := c.global_position + Vector3.UP * c.head_height * 0.6
	var to := aim - head.global_position
	var flat := Vector2(to.x, to.z).length()
	if flat > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1.0, yaw_rate * delta))
	if pitch_rate > 0.0:
		head.rotation.x = lerpf(head.rotation.x, clampf(atan2(to.y, maxf(flat, 0.5)), -0.7, 0.7), minf(1.0, pitch_rate * delta))


## Takes the nearest enemy that comes close, so a fight needs no button.
func _auto_lock() -> void:
	if _lock_veto != null and (not is_instance_valid(_lock_veto) or _flat_to(_lock_veto).length() > AUTO_LOCK_FAR):
		_lock_veto = null
	if auto_explore and auto_explore.active:
		return
	if _auto_lock_cd > 0.0:
		return
	var best: Creature = null
	var best_d := AUTO_LOCK_NEAR
	for c: Creature in world.creatures:
		if c == _lock_veto or not _lockable(c) or c.state == Creature.S.SLEEP or (c is Monster and (c as Monster).disguised):
			continue
		var d := _flat_to(c).length()
		if d < best_d and absf(c.global_position.y - global_position.y) < 2.5:
			best_d = d
			best = c
	if best:
		_lock_auto = true
		_set_lock(best, true)


func _lock_step(delta: float) -> void:
	_auto_lock_cd = maxf(0.0, _auto_lock_cd - delta)
	if lock == null and hp > 0.0:
		_auto_lock()
	if lock != null:
		if _lock_auto and is_instance_valid(lock) and _flat_to(lock).length() > AUTO_LOCK_FAR:
			_set_lock(null)
			_auto_lock_cd = 1.2
			return
		if not is_instance_valid(lock) or not lock.alive():
			# the kill: hop to the next one if the fight goes on, otherwise let go
			var gone := lock
			var was_auto := _lock_auto
			_set_lock(null)
			var near: Creature = null
			var near_d := 8.0
			for c: Creature in world.creatures:
				if c != gone and _lockable(c) and _flat_to(c).length() < near_d:
					near_d = _flat_to(c).length()
					near = c
			if near and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				_set_lock(near, was_auto)
			return
		if not _lockable(lock):
			_lock_lost += delta
			if _lock_lost > 1.5:
				if _lock_auto:
					_auto_lock_cd = 1.2
				_set_lock(null)
			return
		_lock_lost = 0.0
		if _lock_marker and is_instance_valid(_lock_marker):
			_lock_marker.rotation.y += delta * 1.4
		# a lock you did not ask for leans on the view more gently, and with a controller only while
		# you swing (otherwise the view would keep turning after the sticks are let go)
		var steer := not (_lock_auto and Options.using_controller()) or _swing_cd > 0.0 \
			or Input.is_action_pressed(&"attack")
		if steer:
			_aim_at(lock, 6.0 if _lock_auto else 9.0, 4.0 if _lock_auto else 7.0, delta)
	elif _magnet > 0.0:
		_magnet -= delta
		if is_instance_valid(_magnet_on) and _magnet_on.alive():
			_aim_at(_magnet_on, 14.0, 0.0, delta)


func _flat_to(n: Node3D) -> Vector3:
	var to := n.global_position - global_position
	to.y = 0.0
	return to


## Chooses what a swing would hit and what E would do, every physics frame.
func _update_focus() -> void:
	var w := Items.weapon(weapon_id)
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	target = null
	var best := INF
	for c: Creature in world.creatures:
		if not c.alive() or c.get(&"disguised") or _is_ally(c):
			continue
		var to := _flat_to(c)
		var d := to.length() - c.hit_radius
		if d > float(w.reach):
			continue
		var facing: float = fwd.dot(to.normalized()) if to.length() > 0.05 else 1.0
		if d < 0.5 or facing > float(w.cone):
			# the closest, and a little pull towards the middle of the screen
			var score := d - facing * 0.8
			if score < best:
				best = score
				target = c
	focus = null
	focus_text = ""
	var best_f := INF
	for n: Node3D in get_tree().get_nodes_in_group(&"interact"):
		if not n.visible:
			continue
		var to := _flat_to(n)
		var d := to.length()
		var reach: float = n.get(&"interact_reach") if n.get(&"interact_reach") != null else 3.0
		if d > reach:
			continue
		var facing := fwd.dot(to.normalized()) if d > 0.05 else 1.0
		if d > 1.3 and facing < 0.35:
			continue
		var score := d - facing * 1.5
		if n is Breakable:
			score += 0.8            # gear and levers win over lifting furniture
		if score < best_f:
			best_f = score
			focus = n
	if focus:
		focus_text = focus.call(&"prompt", self)


## Standing by something that matters (not a crate, a door or a stick), with nothing hunting near.
func _worth_a_closer_look(spd: float) -> bool:
	if focus == null or spd > 3.0 or haul.carrying() or lock != null:
		return false
	if focus is Breakable or focus is Pickup or focus is Doorway:
		return false
	for c: Creature in world.creatures:
		if c is Monster and c.alive() and c.state != Creature.S.SLEEP and _flat_to(c).length() < 8.0:
			return false
	return true


func _creature_dead_ends(c: Creature) -> bool:
	return c.hp <= 0.0


func _pick_hit_zone(c: Creature) -> StringName:
	if c == null:
		return &"body"
	if head.rotation.x > 0.18:
		return &"head"
	if head.rotation.x < -0.22:
		return &"legs"
	return &"body"


func _choose_attack_slot(forced: StringName) -> StringName:
	if forced != &"":
		return forced
	if riposte_t > 0.0:
		return &"riposte"
	var look_c := target if target else lock
	if look_c and is_instance_valid(look_c):
		if look_c.state in [Creature.S.DOWN, Creature.S.STUNNED, Creature.S.SURRENDER]:
			return &"finisher"
		var fwd := -look_c.global_basis.z
		fwd.y = 0.0
		var from_p := (global_position - look_c.global_position)
		from_p.y = 0.0
		var behind := fwd.length() > 0.05 and from_p.length() > 0.05 and fwd.normalized().dot(from_p.normalized()) < -0.25
		if (look_c.state == Creature.S.SLEEP or look_c.state == Creature.S.IDLE) and behind:
			return &"backstab"
	if not is_on_floor():
		return &"jump"
	if dodge_attack_t > 0.0:
		return &"dodge"
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if Input.is_action_pressed(&"sprint") and input.length() > 0.2 and breath > 4.0:
		return &"run"
	if input.y > 0.4:
		return &"back"
	if absf(input.x) > 0.45 and absf(input.y) < 0.4:
		return &"strafe"
	_combo = (_combo + 1) % 3 if _combo_t > 0.0 else 0
	return [&"light_1", &"light_2", &"light_3"][_combo]


func _attack(forced_slot: StringName = &"") -> void:
	var w_stack := pack.get_uid(equipped.get(&"weapon", 0))
	var w := Items.weapon(weapon_id)
	var pen := Run.strength_penalty(w)
	var slot_name := _choose_attack_slot(forced_slot)
	last_slot = slot_name
	var sl := WeaponsData.slot_for(weapon_id, slot_name)
	_swing_step = 2 if slot_name in [&"light_3", &"heavy", &"jump", &"finisher"] else (1 if slot_name in [&"light_2", &"strafe"] else 0)
	var is_combo_end := slot_name in [&"light_3", &"heavy", &"finisher", &"riposte"]
	var cd_base := float(w.cd) * float(sl.get("time", 1.0)) * float(pen.swing_mult)
	if xp_sys:
		cd_base /= maxf(0.5, xp_sys.skill_mult(&"swing_speed"))
	_combo_t = cd_base + 0.55
	_swing_cd = cd_base / statuses.mod(&"attack_speed")
	_swing_len = minf(_swing_cd * 0.9, 0.55)
	_swing_t = _swing_len
	_swing_no += 1
	var streak_col := _streak_colour(w_stack, slot_name)
	_streak(slot_name, float(w.reach) * float(sl.get("reach", 1.0)), streak_col)
	_spend_breath(float(sl.get("breath", 0.0)))
	riposte_t = 0.0
	dodge_attack_t = 0.0
	var reach := float(w.reach) * float(sl.get("reach", 1.0))
	if xp_sys:
		reach += xp_sys.skill_mod(&"melee_reach")
	var cone := float(sl.get("cone_override", float(w.cone) + float(sl.get("cone_delta", 0.0))))
	var do_sweep := bool(sl.get("sweep", w.sweep))
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var hit_any := false
	var crit_hit := false
	var victims: Array[Creature] = []
	for c: Creature in world.creatures:
		if not c.alive():
			continue
		var to := _flat_to(c)
		var d := to.length() - c.hit_radius
		if d > reach:
			continue
		var facing: float = fwd.dot(to.normalized()) if to.length() > 0.05 else 1.0
		if d < 0.5 or facing > cone:
			victims.append(c)
	if not do_sweep and victims.size() > 1:
		var keep: Array[Creature] = []
		if target and victims.has(target):
			keep.append(target)
		else:
			keep.append(victims[0])
		if weapon_id == &"spear":
			for c in victims:
				if c != keep[0] and keep.size() < 2:
					keep.append(c)
		victims = keep
	if not victims.is_empty():
		_magnet = 0.25
		_magnet_on = lock if (lock != null and victims.has(lock)) else victims[0]
	var focused := statuses.has(&"focused")
	var enchant_bonus := float(w_stack.enchant) * 1.2 if w_stack else 0.0
	var sl_kind: StringName = sl.get("kind", &"blunt")
	for c in victims:
		var zone := _pick_hit_zone(c)
		hit_zone = zone
		var dmg := (float(w.dmg) + enchant_bonus) * 0.80 * randf_range(0.9, 1.15) * statuses.mod(&"dmg_out") * float(pen.dmg_mult) * float(sl.get("dmg", 1.0))
		if xp_sys:
			dmg *= xp_sys.skill_mult(&"melee_dmg")
			if slot_name == &"light_3":
				dmg *= 1.20
			if slot_name == &"jump":
				dmg *= xp_sys.skill_mult(&"jump_dmg")
			if world and world.map and Rules.is_water_tile(world.map, world.map.cell_of(global_position)):
				dmg *= xp_sys.skill_mult(&"water_dmg")
			if statuses.has(&"poisoned") and xp_sys.skill_mod(&"poison_dmg") > 0.0:
				dmg *= xp_sys.skill_mult(&"poison_dmg")
				if world and world.hud:
					world.hud.trigger_upgrade(&"mut_poison_fury", "Venom Blood", Color("8fc23c"))
			if statuses.has(&"burning") and xp_sys.skill_mod(&"burn_dmg") > 0.0:
				dmg *= xp_sys.skill_mult(&"burn_dmg")
				if world and world.hud:
					world.hud.trigger_upgrade(&"mut_ember_fury", "Cinder-Bound", Color("ff7a2a"))
			if world and world.get(&"sim") and world.sim.gas_at(world.map.cell_of(global_position)) > 0.05 and xp_sys.skill_mod(&"gas_dmg") > 0.0:
				dmg *= xp_sys.skill_mult(&"gas_dmg")
				if world and world.hud:
					world.hud.trigger_upgrade(&"mut_gas_fury", "Miasma Fury", Color("8fc23c"))
			if xp_sys.has_flag(&"low_hp_dmg") and hp < max_hp:
				dmg *= 1.0 + 0.6 * (1.0 - hp / maxf(1.0, max_hp))
				if hp < max_hp * 0.5 and world and world.hud:
					world.hud.trigger_upgrade(&"mut_low_hp_dmg", "Cornered Fang", Color("ff6a4a"))
			if weapon_id in [&"dagger", &"sword", &"broadsword", &"rapier"] and xp_sys.skill_mod(&"sword_dmg") > 0.0:
				dmg *= xp_sys.skill_mult(&"sword_dmg")
			elif weapon_id in [&"axe", &"war_axe"] and xp_sys.skill_mod(&"axe_dmg") > 0.0:
				dmg *= xp_sys.skill_mult(&"axe_dmg")
			if c.statuses.flag(&"cannot_act") or c.state == Creature.S.STUNNED:
				dmg *= xp_sys.skill_mult(&"stun_dmg")
		if has_charm(&"combustion") and statuses.has(&"burning"):
			dmg *= (1.3 + 0.1 * float(charm_power(&"combustion")))
		if has_charm(&"hunger") and hp < max_hp * 0.5:
			dmg *= 1.4
		if c.state == Creature.S.SLEEP and slot_name != &"backstab":
			dmg *= 3.0 if weapon_id == &"dagger" else 2.0
		elif c.statuses.has(&"paralysed"):
			dmg *= 1.75
			Streak.burst(world, c.global_position + Vector3.UP * c.head_height * 0.7, Color("c48cff"), 1.0)
		var ench_knock := 1.0 + maxf(0.0, float(w_stack.enchant)) * 0.28 if w_stack else 1.0
		var push_vec := fwd * float(w.knock) * float(sl.get("knock", 1.0)) * ench_knock * (xp_sys.skill_mult(&"melee_knock") if xp_sys else 1.0)
		var poise_dmg := float(w.dmg) * 1.15 * float(sl.get("poise", 1.0)) * float(pen.poise_mult)
		if xp_sys:
			poise_dmg *= xp_sys.skill_mult(&"poise_dmg")
			if slot_name == &"heavy":
				dmg *= 1.0 + xp_sys.skill_mod(&"heavy_dmg")
				poise_dmg *= 1.0 + xp_sys.skill_mod(&"poise_out")
				if xp_sys.has_flag(&"crush_heavy"):
					push_vec = push_vec * 1.45 + Vector3.UP * 2.2
			elif slot_name == &"riposte":
				dmg *= 1.0 + xp_sys.skill_mod(&"riposte_dmg")
			elif slot_name == &"backstab":
				dmg *= 1.0 + xp_sys.skill_mod(&"backstab_mult")
			if c.statuses.has(&"burning"):
				dmg *= xp_sys.skill_mult(&"burning_dmg_taken")
		var is_crit := slot_name in [&"riposte", &"finisher", &"backstab", &"heavy"] or zone == &"head" or c.state == Creature.S.SLEEP or c.statuses.has(&"paralysed")
		var props: Array = []
		if slot_name in [&"heavy", &"riposte", &"finisher"]:
			props.append(slot_name)
		dmg *= Runics.damage_mult(self, w_stack, c)
		c.take_hit(dmg, self, push_vec, sl_kind, poise_dmg, zone, props)
		Runics.feel(self, w_stack, c.global_position + Vector3.UP * c.head_height)
		if c.alive() and slot_name in [&"heavy", &"finisher"] and xp_sys and xp_sys.has_flag(&"spark_heavy"):
			c.set_burning(true)
		if not c.alive() or is_crit:
			crit_hit = true
		if focused and c.alive() and c.state not in [Creature.S.FLYING, Creature.S.DOWN]:
			#Making it random, 70% chance to stagger
			if randf() <= 0.7:
				c.stagger(0.8)
		_on_weapon_hit_effects(w_stack, c, slot_name, dmg)
		Streak.burst(world, c.global_position + Vector3.UP * c.head_height * 0.7, streak_col, 0.85 if is_crit else 0.55)
		hit_landed.emit(c.global_position + Vector3.UP * c.head_height * 0.8, dmg, c)
		hit_any = true
	var broke_any := false
	for b: Breakable in get_tree().get_nodes_in_group(&"breakables"):
		var to := _flat_to(b)
		var d := to.length() - b.size.x * 0.5
		if d > reach - 0.2:
			continue
		var facing := fwd.dot(to.normalized()) if to.length() > 0.05 else 1.0
		if d < 0.5 or facing > maxf(cone, 0.35):
			b.take_hit(float(w.dmg) * float(w.smash) * float(sl.get("smash", 1.0)), self, fwd * float(w.knock))
			broke_any = true
			if not do_sweep:
				break
	if hit_any or broke_any:
		if int(pen.get("short", 0)) > 0 and float(w.get("knock", 0.0)) >= 5.0:
			var short_f := float(pen.get("short", 0))
			shove(-fwd * minf(9.0, 2.5 + short_f * 1.4))
			_rooted_t = maxf(_rooted_t, 0.28 + 0.08 * short_f)
			said.emit("Too heavy — the swing recoils!")
		_shake = maxf(_shake, 0.28 + float(w.knock) * 0.025 + (0.48 if crit_hit else (0.38 if is_combo_end else 0.0)))
		kick_fov(3.0 + (6.5 if crit_hit else (4.0 if is_combo_end else 0.0)))
		Sfx.at(&"punch", global_position + fwd, 2.0 if crit_hit else 0.0, 0.72 if crit_hit else (0.8 + float(w.cd) * 0.3))
		world.noise(global_position, 14.0 if (w_stack and w_stack.runic == &"noisy") else 9.0)
		var freeze_t := 0.065 + float(w.dmg) * 0.009 + (0.14 if crit_hit else (0.09 if is_combo_end else 0.0))
		world.hitstop(maxf(freeze_t, 0.11 if crit_hit else 0.045))
		_shake = maxf(_shake, 0.42 if crit_hit else 0.20)
		kick_fov(7.0 if crit_hit else 3.2)
		if victims.size() > 0:
			statuses.event(&"attack_landed")
			var to_t := _flat_to(victims[0])
			var lunge := clampf(float(sl.get("lunge", 0.35)), -0.3, 0.9)
			if lunge < 0.0:
				velocity -= fwd * absf(lunge) * 10.0
			else:
				var step := clampf(to_t.length() - victims[0].hit_radius - 1.1, 0.0, lunge)
				if step > 0.02:
					velocity += to_t.normalized() * clampf(step * 12.0, 2.0, 8.5)
	else:
		Sfx.play(&"jump", -6.0, 0.7 + float(w.cd) * 0.2)


## Steel is pale; a heavy blow is gold; a known rune paints the air its own colour.
func _streak_colour(w_stack: ItemStack, slot_name: StringName) -> Color:
	if w_stack and w_stack.runic != &"" and w_stack.runic_known:
		return Runics.colour(w_stack.runic)
	if w_stack and w_stack.enchant > 0:
		return Color("8fd0ff")
	if slot_name in [&"heavy", &"finisher", &"riposte", &"backstab"]:
		return Color("ffc04a")
	return Color("a8c4ff")


## The mark the swing leaves: left and right cuts cross, a heavy one falls from overhead.
func _streak(slot_name: StringName, reach: float, col: Color) -> void:
	var at := Vector3(0, 1.25, 0)
	var pitch := head.rotation.x * 0.8
	if weapon_id == &"spear":
		Streak.thrust(self, at, pitch, reach, col)
		return
	var radius := maxf(1.2, reach * 0.95)
	if _swing_step == 2:
		Streak.sweep(self, at + Vector3(0.25, 0, 0), PI * 0.27, pitch, 1.4, -0.9, radius, col, 0.3)
	elif _swing_step == 1:
		Streak.sweep(self, at, 0.32, pitch, -1.25, 1.25, radius, col)
	else:
		Streak.sweep(self, at, -0.32, pitch, 1.25, -1.25, radius, col)


## Armour of Burden asks one more strength for every minute you have worn it.
func _weighed(def: Dictionary) -> Dictionary:
	if _burden_t < 60.0:
		return def
	var heavier := def.duplicate()
	heavier["str"] = int(def.get("str", 0)) + int(_burden_t / 60.0)
	return heavier


func _on_weapon_hit_effects(w_stack: ItemStack, c: Creature, slot_name: StringName = &"", dmg := 0.0) -> void:
	if _coated_hits > 0 and not _coated_effects.is_empty():
		_coated_hits -= 1
		Effects.apply(_coated_effects, EffectCtx.make(world, self, c, c.global_position))
	Runics.weapon_hit(self, w_stack, c, dmg)
	if has_charm(&"reaction") and randf() < 0.05 * float(charm_power(&"reaction")) and world:
		Effects.apply([{"do": &"explode", "power": 3.5}], EffectCtx.make(world, self, null, c.global_position))
	if has_charm(&"thieving") and randf() < 0.1 * float(charm_power(&"thieving")) and c is Monster:
		var loot_id: StringName = (c as Monster)._def.get("drop", &"brew")
		if loot_id != &"" and Defs.items.has(loot_id) and not pack.full():
			add_item(loot_id, 1)
			said.emit("Stole " + Defs.item(loot_id).name)
	if not c.alive():
		if has_charm(&"vampirism"):
			heal(2.0 * float(charm_power(&"vampirism")))
		if has_charm(&"immolation") and randf() < 0.2 * float(charm_power(&"immolation")):
			Effects.apply([{"do": &"ignite", "radius": 2.0}, {"do": &"explode", "power": 3.0}], EffectCtx.make(world, self, null, c.global_position))
		if xp_sys:
			if c.alive() and xp_sys.has_flag(&"ignite_strike") and randf() < 0.333:
				c.set_burning(true)
				if world and world.hud:
					world.hud.trigger_upgrade(&"mut_ignite_strike", "Spark-Edge", Color("ff7a2a"))
			if c.alive() and xp_sys.has_flag(&"static_strike") and randf() < 0.333 and world:
				Effects.apply([{"do": &"shock", "amount": 3.5}], EffectCtx.make(world, self, c, c.global_position))
				if world.hud:
					world.hud.trigger_upgrade(&"mut_static_strike", "Static Edge", Color("5ab8ff"))
			if not c.alive():
				if xp_sys.has_flag(&"kill_rush"):
					statuses.add(&"hasted", 4.0, 1, self)
					if world and world.hud:
						world.hud.trigger_upgrade(&"mut_kill_rush", "Predator's Pace", Color("a482f2"))
				if xp_sys.has_flag(&"kill_blink") and randf() < 0.333 and world:
					Effects.apply([{"do": &"teleport", "mode": &"random"}], EffectCtx.make(world, self, self, global_position))
					if world.hud:
						world.hud.trigger_upgrade(&"mut_kill_blink", "Blink-Reaper", Color("a482f2"))
			if xp_sys.has_flag(&"pyre_burst") and c.statuses.has(&"burning") and world:
				Effects.apply([{"do": &"explode", "power": 3.5}, {"do": &"ignite", "radius": 2.2}], EffectCtx.make(world, self, null, c.global_position))
			if slot_name == &"backstab" and xp_sys.has_flag(&"smoke_on_backstab") and world:
				Effects.apply([{"do": &"gas", "type": &"smoke", "radius": 3.0, "amount": 1.6}], EffectCtx.make(world, self, null, c.global_position))
			if xp_sys.has_flag(&"kill_recharge"):
				for s: ItemStack in pack.items:
					if Defs.item(s.id).get("cat") == &"wand":
						var max_c := int(Defs.item(s.id).get("charges", 4)) + int(xp_sys.skill_mod(&"wand_charges"))
						if s.charges < max_c:
							s.charges += 1
							break


func _kick() -> void:
	_kick_cd = 0.7
	_kick_t = 0.35
	_leg.visible = not third_person
	_combat_t = 3.0
	if _body_model:
		_body_model.swing(&"kick", 0.16, 0.45)
	var hit := false
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	for c: Creature in world.creatures:
		if not c.alive():
			continue
		var to := _flat_to(c)
		var d := to.length() - c.hit_radius
		if d > 2.3 or (d > 0.5 and fwd.dot(to.normalized()) < 0.4):
			continue
		var push := fwd * kick_power + Vector3.UP * kick_power * 0.45
		if c is Monster and (c as Monster).kind == &"ogre":
			push *= 0.25   # ogres barely move. You, however...
			velocity += global_basis.z * 8.0 + Vector3.UP * 3.0
			said.emit("ow ow ow")
		c.take_hit(1.0, self, push)
		world.witness(&"kicked", c)
		hit = true
	for b: Breakable in get_tree().get_nodes_in_group(&"breakables"):
		var to := _flat_to(b)
		var d := to.length() - b.size.x * 0.5
		if d < 2.1 and (d < 0.5 or fwd.dot(to.normalized()) > 0.4):
			b.take_hit(kick_power * 0.3, self, fwd * 6.0)
			hit = true
	for p: Pickup in get_tree().get_nodes_in_group(&"pickups"):
		if not p.flying and p.global_position.distance_to(global_position) < 1.8:
			p.throw_from(p.global_position + Vector3.UP * 0.3, fwd * 9.0 + Vector3.UP * 4.0, self)
			hit = true
	if hit:
		_shake = maxf(_shake, 0.42)
		kick_fov(4.5)
		world.hitstop(0.09)
		world.noise(global_position, 10.0)
		Sfx.at(&"slam", global_position + fwd, -3.0)
	else:
		Sfx.play(&"jump", -6.0, 0.6)


func _collect_nearby_gold() -> void:
	if hp <= 0.0:
		return
	for p: Pickup in get_tree().get_nodes_in_group(&"pickups"):
		if is_instance_valid(p) and not p.flying:
			var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
			if d < 2.6 and absf(p.global_position.y - global_position.y) < 1.8:
				if p.kind == &"gold":
					gold += p.purse
					said.emit("+%d gold" % p.purse)
					Sfx.play(&"ui_pick")
					p.remove_from_group(&"pickups")
					p.queue_free()
				elif p.has_meta(&"stack") and not pack.full():
					var st: ItemStack = p.get_meta(&"stack")
					if st != null and (st.id == &"darts" or st.def().get("cat") == &"throwable"):
						var age := Time.get_ticks_msec() / 1000.0 - float(p.get_meta(&"thrown_at", -99.0))
						if age >= 0.85 and d < 2.2:
							pack.add(st)
							said.emit("Picked up " + Run.display_name(st))
							Sfx.play(&"ui_pick", -4.0, 1.25)
							p.remove_from_group(&"pickups")
							p.queue_free()
	for l: Loot in get_tree().get_nodes_in_group(&"loot"):
		if is_instance_valid(l) and l.visible and l.kind == &"gold":
			var d := Vector2(l.global_position.x - global_position.x, l.global_position.z - global_position.z).length()
			if d < 2.6 and absf(l.global_position.y - global_position.y) < 1.8:
				var amt := maxi(1, l.stack.count if l.stack else 10)
				gold += amt
				said.emit("+%d gold" % amt)
				Sfx.play(&"ui_pick")
				l.remove_from_group(&"loot")
				l.queue_free()


func _use() -> void:
	# whatever the prompt says first: gear, stairs, a lever, a prisoner
	if focus and is_instance_valid(focus) and not focus is Breakable:
		focus.call(&"interact", self)
		return
	# pick up the nearest thing in front: a loose chicken, a dropped torch, gold
	var best: Node3D = null
	var best_d := 2.2
	for p: Pickup in get_tree().get_nodes_in_group(&"pickups"):
		var d := p.global_position.distance_to(global_position)
		if d < best_d and not p.flying and not p.heavy():
			best = p
			best_d = d
	for c: Creature in world.creatures:
		if c is Chicken and c.alive() and c.global_position.distance_to(global_position) < best_d:
			best = c
			best_d = c.global_position.distance_to(global_position)
	if best is Pickup:
		var p := best as Pickup
		var item := p.item
		if p.kind == &"gold":
			gold += p.purse
			said.emit("+%d gold" % p.purse)
			Sfx.play(&"ui_pick")
			p.queue_free()
			return
		if p.has_meta(&"stack"):
			p.interact(self)
			return
		p.remove_child(item)
		p.queue_free()
		hold(item)
		return
	if best is Chicken:
		var ch := best as Chicken
		world.remove_creature(ch)
		var model := Props.chicken()
		hold(model)
		world.witness(&"chicken", self)
		return
	# nothing loose: lift the barrel or crate you are looking at
	if focus is Breakable and is_instance_valid(focus):
		focus.call(&"interact", self)


## One key per item for now: drink it if it can be drunk, otherwise throw it. (The radial
## menu will offer every use: docs/plan/02.)
## A jump knocks some of the fire off you.
func _beat_flames(amount := JUMP_DOUSE) -> void:
	if not statuses.has(&"burning"):
		return
	statuses.shorten(&"burning", amount)
	_splash(Color("8a817c"))
	Sfx.play(&"splash", -12.0, 1.8)
	said.emit("You beat the flames out!" if not statuses.has(&"burning") else "The jump knocks back the flames.")


func _splash(col: Color) -> void:
	var p := Runics.sparks(col, 36, 0.9)
	p.one_shot = true
	p.explosiveness = 0.75
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.55
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.1
	p.gravity = Vector3(0, 1.4, 0)
	p.position = Vector3(0, 0.9, 0)
	p.finished.connect(p.queue_free)
	add_child(p)
	p.emitting = true


func use_item(id: StringName) -> void:
	if pack.count(id) <= 0:
		said.emit("none left")
		return
	if &"drink" in Defs.item(id).uses:
		drink(id)
	else:
		throw_item(id)


func drink(id: StringName) -> void:
	var s := pack.find(id)
	if s:
		_drink_stack(s)


func _drink_stack(s: ItemStack) -> void:
	var def := s.def()
	if s.id == &"brew":
		var sick := statuses.active.keys().any(func(st: StringName) -> bool: return not Defs.statuses[st].good)
		if hp >= max_hp - 0.5 and not sick:
			said.emit("already healthy")
			return
	pack.take(s.uid)
	var ctx := EffectCtx.make(world, self, self, global_position)
	ctx.item = def
	if xp_sys:
		ctx.power *= xp_sys.skill_mult(&"potion_power") * xp_sys.skill_mult(&"potion_drink_power")
		if xp_sys.skill_mod(&"potion_drink_power") > 0.0 and world and world.hud:
			world.hud.trigger_upgrade(&"mut_drink_brew", "Deep Draught", Color("8fc23c"))
	var before := hp
	Effects.apply(def.on_drink, ctx)
	if xp_sys and xp_sys.skill_mod(&"potion_heal_bonus") > 0.0:
		heal(xp_sys.skill_mod(&"potion_heal_bonus"))
	Run.identify(def.id)
	_body_act(&"drink", 1.0, 3.0, 0.8)
	_rooted_t = 0.75
	Sfx.play(&"perk")
	said.emit("+%d health" % roundi(hp - before) if hp > before else "%s: %s" % [Run.display_name(s), def.get("note", "")])
	if hp <= before:
		Effects.explain(ctx, self)
	_splash(def.get("color", Color.WHITE))
	Bus.item_used.emit(def.id, &"drink", self)


func throw_item(id: StringName) -> void:
	var s := pack.find(id)
	if s:
		throw_stack(s)


func throw_stack(s: ItemStack) -> void:
	if _blocked_by_status():
		return
	var thrown := ItemStack.make(s.id, 1)
	thrown.known = s.known
	thrown.enchant = s.enchant
	thrown.runic = s.runic
	thrown.runic_known = s.runic_known
	thrown.affix = s.affix
	thrown.charges = s.charges
	pack.take(s.uid, 1)
	if thrown.uid in equipped.values():
		var slot: Variant = equipped.find_key(s.uid)
		if slot != null and s.count <= 0:
			equipped.erase(slot)
			if slot == &"weapon":
				_show_weapon()
	var cat := StringName(thrown.def().get("cat", &"consumable"))
	var model := Items.model_for(&"consumable" if cat not in [&"weapon", &"armour"] else cat, thrown.id)
	var p := Pickup.wrap(world, model)
	p.item_id = thrown.id
	p.set_meta(&"stack", thrown)
	p.set_meta(&"thrown_at", Time.get_ticks_msec() / 1000.0)
	world.add_child(p)
	var mult := 1.3 if Run.has_boon(&"quickhands") else 1.0
	_hurl(p, eye() - cam.global_basis.z * 0.6, 14.0 * mult, 3.5)
	_body_threw()
	if has_charm(&"impact") and randf() < 0.15 * float(charm_power(&"impact")):
		Effects.apply([{"do": &"explode", "power": 3.5}], EffectCtx.make(world, self, null, global_position - cam.global_basis.z * 5.0))
	Sfx.play(&"jump", -4.0, 0.9)


func _throw() -> void:
	if off_hand == null or _blocked_by_status():
		return
	var item := off_hand
	off_hand = null
	if item.name == "Chicken":
		item.queue_free()
		var ch := Chicken.new()
		ch.setup_chicken(world, eye() - cam.global_basis.z * 0.8, null)
		world.add_creature(ch)
		ch.launch(-cam.global_basis.z * 9.0 + Vector3.UP * 3.0)
		return
	_layer(item, 1)
	for l: OmniLight3D in item.find_children("*", "OmniLight3D", true, false):
		l.light_cull_mask = 0xFFFFF
		l.position = Vector3(0, 0.8, 0)
	var p := Pickup.wrap(world, item)
	world.add_child(p)
	_hurl(p, eye() - cam.global_basis.z * 0.6 + cam.global_basis.x * -0.2, 13.0, 2.5)
	_dress_body()
	_body_threw()


## Who a throw is meant for: the lock, else whoever is nearest where you look, else anyone close.
func _throw_target() -> Creature:
	if lock != null and _lockable(lock):
		return lock
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var best: Creature = null
	var best_score := INF
	for c: Creature in world.creatures:
		if not _lockable(c) or (c is Monster and (c as Monster).disguised):
			continue
		var to := _flat_to(c)
		var facing := fwd.dot(to.normalized()) if to.length() > 0.05 else 1.0
		if facing < 0.4 and to.length() > 6.0:
			continue
		var score := to.length() * 0.3 + (1.0 - facing) * 8.0
		if score < best_score:
			best_score = score
			best = c
	return best


## Lets fly: at the target if there is one, straight ahead if not.
func _hurl(p: Pickup, from: Vector3, speed: float, loft: float) -> void:
	var at := _throw_target()
	var v := -cam.global_basis.z * speed + Vector3.UP * loft
	if at:
		var diff := at.global_position + Vector3.UP * at.head_height * 0.6 - from
		var t := clampf(Vector2(diff.x, diff.z).length() / (speed * 1.15), 0.08, 1.2)
		v = diff / t + Vector3.UP * (0.5 * Pickup.GRAVITY * t)
	p.throw_from(from, v, self)
	p.seek = at


func _body_threw() -> void:
	_combat_t = 3.0
	if _body_model:
		_body_model.swing(&"throw", 0.14, 0.5)


# --- being hurt ----------------------------------------------------------------------------------

func take_hit(amount: float, from: Node3D, push := Vector3.ZERO, kind := &"blunt") -> void:
	if has_meta(&"cutscene_invuln"):
		return
	if xp_sys:
		if kind in [&"fire", &"burning"] and hp < max_hp * 0.35 and xp_sys.has_flag(&"low_hp_fire_immune"):
			if world and world.hud:
				world.hud.trigger_upgrade(&"mut_low_hp_fire", "Cold Embers", Color("ff7a2a"))
			return
		if kind == &"fire":
			amount *= maxf(0.15, xp_sys.skill_mult(&"fire_in"))
		elif kind == &"burning" and xp_sys.has_flag(&"burn_immune"):
			return
		if world and world.map and Rules.is_water_tile(world.map, world.map.cell_of(global_position)) and xp_sys.skill_mod(&"water_in") < 0.0:
			amount *= maxf(0.15, xp_sys.skill_mult(&"water_in"))
			if world.hud:
				world.hud.trigger_upgrade(&"mut_water_shell", "Tide-Skin", Color("5ab8ff"))
	if from != null and from is Creature and global_position.distance_to(from.global_position) > 4.0:
		set_meta(&"ranged_hit_t", Time.get_ticks_msec() / 1000.0)
	if hp <= 0.0:
		return
	if _dodge_t > DODGE_TIME * 0.12 and from != null:
		return
	var evade_ch := xp_sys.skill_mod(&"evade") if xp_sys else 0.0
	if xp_sys and world and world.map and Rules.is_water_tile(world.map, world.map.cell_of(global_position)):
		evade_ch += xp_sys.skill_mod(&"water_evade")
	if xp_sys and randf() < evade_ch:
		said.emit("EVADED!")
		return
	amount = statuses.filter_damage(amount, kind)
	if amount <= 0.0:
		velocity += push
		return
	# Parry and Guard (F3, F4): red tells pierce guard
	var red_tell := from is Creature and (from as Creature).tell_kind == &"red"
	if guarding and from != null and not red_tell:
		var fwd := -global_basis.z
		fwd.y = 0.0
		var to_from := from.global_position - global_position
		to_from.y = 0.0
		if fwd.length() > 0.05 and to_from.length() > 0.05 and fwd.normalized().dot(to_from.normalized()) > 0.15:
			if parry_t > 0.0 and from is Creature and (from as Creature).can_parry():
				var attacker := from as Creature
				attacker.take_hit(0.0, self, -to_from.normalized() * 3.5, &"blunt", attacker.poise_max + 10.0)
				riposte_t = 1.2 + (xp_sys.skill_mod(&"riposte_window") if xp_sys else 0.0)
				riposte_target = attacker
				if xp_sys and xp_sys.has_flag(&"parry_refill"):
					breath = minf(max_breath, breath + max_breath * 0.45)
					breath_changed.emit(breath, max_breath)
				_shake = maxf(_shake, 0.5)
				kick_fov(6.0)
				Sfx.play(&"ui_pick", 2.0, 1.4)
				world.hitstop(0.22)
				said.emit("PARRY! Strike back!")
				return
			var guard_mult := float(Defs.item(shield_id).get("guard", 0.55)) if shield_id != &"" else 0.55
			if xp_sys:
				guard_mult = minf(0.95, guard_mult + xp_sys.skill_mod(&"guard_block"))
			var block_cost := amount * 3.0 * (xp_sys.skill_mult(&"guard_breath") if xp_sys else 1.0)
			_spend_breath(block_cost)
			if breath <= 0.0:
				guarding = false
				_guard_break_t = 0.65
				world.hitstop(0.22)
				said.emit("GUARD BROKEN!")
				Sfx.play(&"bump", 2.0, 0.7)
			else:
				amount *= (1.0 - guard_mult)
				push *= 0.25
				Sfx.play(&"crate", 0.0, 1.35)
				velocity += push
				if amount < 0.25:
					return
	if from != null:
		var a_stack := pack.get_uid(equipped.get(&"armour", 0))
		var adef := Defs.item(armor_id)
		var apen := Run.strength_penalty(_weighed(adef))
		var def_val := float(adef.def) + (float(a_stack.enchant) * 0.5 if a_stack else 0.0) + float(apen.def_delta)
		if xp_sys:
			def_val += xp_sys.skill_mod(&"armour_bonus")
		if shield_id != &"":
			def_val += float(Defs.item(shield_id).get("def", 0.0))
		amount = maxf(0.5, amount - maxf(0.0, def_val))
		amount = Runics.armour_hit(self, a_stack, from, amount)
	hp -= amount
	if amount >= 4.0:
		haul.drop()
	Bus.player_hit.emit(from, amount, kind)
	_shake = maxf(_shake, clampf(0.35 + amount * 0.04, 0.35, 0.95))
	_hurt_flash = 0.38
	kick_fov(-3.5)
	if amount >= 4.0 and world:
		world.hitstop(0.14)
	_rumble_hit(amount)
	velocity += push
	Babble.voice(voice_kind, "oof", global_position + Vector3.UP, voice_pitch)
	Sfx.play(&"bump", 2.0)
	hp_changed.emit(hp, max_hp)
	if hp <= 0.0:
		_die(from, kind)


## Damage with no blow behind it (burning, poison, steam): armour does not help.
func hurt(amount: float, kind: StringName, source: Node3D = null) -> void:
	if hp <= 0.0:
		return
	if xp_sys:
		if kind in [&"fire", &"burning"] and hp < max_hp * 0.35 and xp_sys.has_flag(&"low_hp_fire_immune"):
			if world and world.hud:
				world.hud.trigger_upgrade(&"mut_low_hp_fire", "Cold Embers", Color("ff7a2a"))
			return
		if kind == &"burning" and xp_sys.has_flag(&"burn_immune"):
			return
		if kind == &"fire":
			amount *= maxf(0.15, xp_sys.skill_mult(&"fire_in"))
		if kind == &"poison" and xp_sys.skill_mod(&"poison_in") < 0.0:
			amount *= maxf(0.15, xp_sys.skill_mult(&"poison_in"))
			if world and world.hud:
				world.hud.trigger_upgrade(&"mut_poison_ward", "Mithridate", Color("8fc23c"))
	amount = statuses.filter_damage(amount, kind)
	if amount <= 0.0 or Lab.guarded():
		return
	if kind == &"poison":
		if hp <= 1.0:
			return
		hp = maxf(1.0, hp - amount)
		_hurt_flash = maxf(_hurt_flash, 0.08)
		hp_changed.emit(hp, max_hp)
		return
	if Lab.guarded():
		amount = 0.0
	hp -= amount
	_hurt_flash = maxf(_hurt_flash, 0.18)
	if amount >= 1.5:
		_shake = maxf(_shake, clampf(amount * 0.08, 0.16, 0.5))
		_combat_t = 3.0
		if _swing_t <= 0.0:
			_body_act(&"hit", 0.3, 2.4, 0.1)
	_rumble_hit(amount)
	hp_changed.emit(hp, max_hp)
	if hp <= 0.0:
		_die(source, kind)


func heal(amount: float) -> void:
	if hp <= 0.0 or hp >= max_hp:
		return
	hp = minf(max_hp, hp + amount)
	hp_changed.emit(hp, max_hp)


func shove(v: Vector3) -> void:
	velocity += v


## Your own body stops as stiff as anyone's: the one seen from behind holds its pose (the
## hands do too, in _feel), and ice covers both.
func _show_held() -> void:
	var iced := hp > 0.0 and statuses.has(&"frozen")
	if _body_model:
		_body_model.hold(hp > 0.0 and statuses.stiff())
		Look.chill(_body_model, iced)
	if hands:
		Look.chill(hands, iced)


func status_ended(id: StringName) -> void:
	_show_held()
	if id == &"paralysed":
		said.emit("The paralysis fades — you can move again!")
	if id == &"burning" and _fire_fx:
		_fire_fx.queue_free()
		_fire_fx = null


func status_started(id: StringName) -> void:
	_show_held()
	if id == &"burning":
		if xp_sys and xp_sys.has_flag(&"burn_immune"):
			statuses.remove(&"burning")
			return
		said.emit("YOU ARE ON FIRE!")
		if _fire_fx == null and _body:
			# flames on the body you see from behind; through your own eyes the HUD shows them
			_fire_fx = Look.ablaze(1.7, 0.4)
			_body.add_child(_fire_fx)
	elif id == &"levitating":
		said.emit("Your feet leave the floor!")
	elif id in [&"poisoned", &"caustic", &"paralysed", &"frozen", &"petrified", &"confused"]:
		kick_fov(-7.5 if id in [&"frozen", &"petrified"] else 7.5)
		_shake = maxf(_shake, 0.42)
		if cam:
			var roll := -0.075 if randf() < 0.5 else 0.075
			var rtw := cam.create_tween()
			rtw.tween_property(cam, ^"rotation:z", roll, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			rtw.tween_property(cam, ^"rotation:z", 0.0, 0.42).set_trans(Tween.TRANS_SINE)


func _die(by: Node3D, kind: StringName) -> void:
	hp = 0.0
	_show_held()                  # let go, so the body can fall
	killed_by = by
	# what the clone was wearing, for the record
	Run.weapon_id = weapon_id
	Run.armor_id = armor_id
	if by is Creature and is_instance_valid(by):
		Run.cause = (by as Creature).display_name
		Grudge.record_killer(by, Run.depth, weapon_id, 0.45)
		if (by as Creature).has_meta(&"grudge_id"):
			if LoreData.unlock_fragment(&"fr_dth_03"):
				Bus.lore_found.emit(&"fr_dth_03")
	else:
		Run.cause = {&"fire": "fire", &"poison": "poison", &"shock": "lightning", &"blunt": "an explosion"}.get(kind, "something")
	if kind == &"fire" and LoreData.unlock_fragment(&"fr_dth_01"):
		Bus.lore_found.emit(&"fr_dth_01")
	if Run.depth >= 3 and LoreData.unlock_fragment(&"fr_dth_02"):
		Bus.lore_found.emit(&"fr_dth_02")
	var bones_list: Array = Profile.data.get("bones", [])
	bones_list.append({
		"depth": Run.depth, "gold": gold,
		"weapon": String(weapon_id), "armor": String(armor_id),
		"cause": Run.cause,
	})
	while bones_list.size() > 5:
		bones_list.pop_front()
	Profile.data["bones"] = bones_list
	Profile.data["sunshards"] = int(Profile.data.get("sunshards", 0)) + maxi(1, Run.depth / 2)
	Profile.save()
	statuses.clear()
	for spell: SpellCircle in [pack_spell, wheel_spell, skill_spell]:
		if spell:
			spell.close()
	died.emit()
	Bus.player_died.emit(by, kind, Run.cause)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var tw := create_tween()
	if third_person and _body_model:
		# watch the body fall: the camera rises and looks down on it
		_body_act(&"death", 99.0, 1.2)
		tw.tween_property(cam, ^"position", cam.position + Vector3(-0.6, 1.1, 0.2), 1.6).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(cam, ^"rotation:x", cam.rotation.x - 0.42, 1.6).set_trans(Tween.TRANS_SINE)
	else:
		tw.tween_property(head, ^"position:y", 0.3, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(head, ^"rotation:z", 1.2, 0.6)


func hurt_flash() -> float:
	return _hurt_flash


func kick_fov(amount: float) -> void:
	_fov_kick = clampf(maxf(_fov_kick, amount), 0.0, 12.0)


func swing_progress() -> float:
	return 0.0 if _swing_t <= 0.0 else 1.0 - _swing_t / _swing_len


## Head bob, weapon sway, swing and kick motion, screen shake.
func _feel(delta: float, spd: float) -> void:
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	if is_on_floor() and spd > 0.5:
		_bob += delta * spd * 2.2
		var step_i := int(_bob / PI)
		if step_i != _last_step:
			_last_step = step_i
			Sfx.play(&"step", -4.0 + minf(spd, 7.0) * 0.4)
	var bob_y := sin(_bob * 2.0) * 0.035 * minf(spd / 4.0, 1.5)
	var bob_x := cos(_bob) * 0.03 * minf(spd / 4.0, 1.5)
	var real_dt := delta / maxf(Engine.time_scale, 0.01)
	cam.position = Vector3(bob_x, bob_y, 0)
	cam.rotation.x = 0.0
	_shake = maxf(0.0, _shake - real_dt * 1.8)
	if _shake > 0.0:
		var trauma := minf(_shake, 1.0) * Options.shake
		var amp := trauma * trauma
		cam.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * amp * 0.24
		cam.rotation.x = randf_range(-1, 1) * amp * 0.055
		if _dodge_t <= 0.0:
			cam.rotation.z = randf_range(-1, 1) * amp * 0.075
	_third_person_view(real_dt, spd)
	_fov_kick = move_toward(_fov_kick, 0.0, real_dt * 28.0)
	peer = move_toward(peer, 14.0 if _worth_a_closer_look(spd) else 0.0, real_dt * 26.0)
	cam.fov = 80.0 + _fov_kick - maxf(zoom, peer)
	# swing: the right hand sweeps across (held stiff, it hangs wherever it had got to)
	if not statuses.stiff():
		_swing_t = maxf(0.0, _swing_t - delta)
	var s := swing_progress()
	var arc := sin(s * PI)
	match _swing_step:
		1:    # back-hand sweep, the other way
			_right.position = Vector3(0.44 - arc * 0.1, -0.44 + arc * 0.2 + bob_y * 0.5, -0.5 - arc * 0.25)
			_right.rotation = Vector3(-arc * 0.6, -arc * 0.9, -arc * 1.1)
		2:    # overhead chop: up, then all the way down
			var chop := sin(s * PI)
			_right.position = Vector3(0.3 - chop * 0.1, -0.44 + chop * 0.35 * (1.0 - s), -0.5 - chop * 0.3)
			_right.rotation = Vector3((0.9 - 2.9 * s) * sqrt(chop), 0.0, 0.2 * chop)
		_:
			_right.position = Vector3(0.44 - arc * 0.45, -0.44 + arc * 0.16 + bob_y * 0.5, -0.5 - arc * 0.15)
			_right.rotation = Vector3(-arc * 1.1, arc * 0.6, arc * 0.9)
	# rolling dips the view and tips it into the roll
	if _dodge_t > 0.0:
		var rk := sin(clampf(1.0 - _dodge_t / DODGE_TIME, 0.0, 1.0) * PI)
		cam.position.y -= rk * 0.4
		var side := _dodge_dir.dot(global_basis.x)
		cam.rotation.z = lerpf(cam.rotation.z, -side * rk * 0.2, 0.5)
	else:
		cam.rotation.z = lerpf(cam.rotation.z, 0.0, 0.2)
	# kick: the boot shoots forward from below
	if not statuses.stiff():
		_kick_t = maxf(0.0, _kick_t - delta)
	if _kick_t > 0.0:
		var k := sin((1.0 - _kick_t / 0.35) * PI)
		_leg.position = Vector3(0.1, -0.9 + k * 0.45, -0.3 - k * 0.55)
	else:
		_leg.visible = false
	var oh_y := 0.18 if guarding else 0.0
	var oh_z := -0.08 if guarding else 0.0
	_left_anchor.position = Vector3(-0.44 + bob_x * 0.5 + (0.14 if guarding else 0.0), -0.46 + bob_y * 0.7 + oh_y, -0.52 + oh_z)
	_left_anchor.rotation = Vector3(0.45 if guarding else 0.0, 0.0, -0.35 if guarding else 0.0)
