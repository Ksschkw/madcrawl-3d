class_name Stairs
extends Node3D
## The way down: a stone gate with a glowing stair behind it and a tall beam of light you can see
## across a cavern. Step into the light, or press E beside it. On the last floor it is the way
## OUT, and stays barred until the thing that guards it is dead.

var world: Node
var down := true
var interact_reach := 5.0
var locked := false
var _portal: MeshInstance3D
var _beam: MeshInstance3D
var _light: OmniLight3D
var _t := 0.0
var _ready_to_go := 0.0


static func make(w: Node, at: Vector3, yaw: float, is_down: bool) -> Stairs:
	var s := Stairs.new()
	s.world = w
	s.down = is_down
	s.position = at
	s.rotation.y = yaw
	s.name = "Stairs"
	s.add_to_group(&"interact")
	s.add_to_group(&"stairs")
	return s


func _ready() -> void:
	var stone := Color("6b625c")
	var glow := Color(0.35, 1.0, 0.75) if down else Color(1.0, 0.85, 0.35)
	var g := Node3D.new()
	add_child(g)
	# a round dais, two steps up
	Look.part(g, Look.cyl(3.0, 3.2, 0.28, 16), stone.darkened(0.2), Vector3(0, 0.14, 0))
	Look.part(g, Look.cyl(2.4, 2.6, 0.28, 16), stone, Vector3(0, 0.42, 0))
	# the gate
	for s in [-1.0, 1.0]:
		Look.part(g, Look.box(Vector3(0.7, 4.3, 0.8)), stone.lightened(0.05), Vector3(s * 1.55, 2.5, 0))
		Look.part(g, Look.box(Vector3(0.95, 0.3, 1.05)), stone.darkened(0.1), Vector3(s * 1.55, 0.7, 0))
		Look.part(g, Look.box(Vector3(0.95, 0.3, 1.05)), stone.darkened(0.1), Vector3(s * 1.55, 4.55, 0))
	Look.part(g, Look.box(Vector3(4.2, 0.7, 1.0)), stone.darkened(0.1), Vector3(0, 4.85, 0))
	Look.part(g, Look.box(Vector3(1.2, 0.5, 0.85)), stone.lightened(0.12), Vector3(0, 5.45, 0))
	# steps going down inside it
	for i in 5:
		Look.part(g, Look.box(Vector3(2.4, 0.22, 0.5)), stone.darkened(0.3 + i * 0.1), Vector3(0, 0.62 - i * 0.12, 0.4 - i * 0.12 * 0.0 + i * 0.0 - 0.0))
	Look.bake(g, "stairs_%s" % ("down" if down else "up"), 0.01)
	# the light in the doorway
	var q := QuadMesh.new()
	q.size = Vector2(2.4, 3.9)
	_portal = MeshInstance3D.new()
	_portal.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(glow.r, glow.g, glow.b, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_portal.material_override = mat
	_portal.position = Vector3(0, 2.55, 0)
	_portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_portal)
	# a beam to the ceiling
	var m := CylinderMesh.new()
	m.top_radius = 0.35
	m.bottom_radius = 1.3
	m.height = 12.0
	m.cap_top = false
	m.cap_bottom = false
	m.radial_segments = 14
	var beam := MeshInstance3D.new()
	_beam = beam
	beam.mesh = m
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(glow.r, glow.g, glow.b, 0.13)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.position.y = 6.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	var l := OmniLight3D.new()
	_light = l
	l.light_color = glow
	l.light_energy = 2.2
	l.omni_range = 13.0
	l.position = Vector3(0, 2.4, 1.2)
	add_child(l)
	var label := Label3D.new()
	label.text = "STAIRS DOWN" if down else "THE WAY OUT"
	label.font = GameTheme.TITLE
	label.font_size = 72
	label.pixel_size = 0.006
	Look.lettering(label)
	label.outline_size = 20
	label.modulate = glow.lightened(0.2)
	label.outline_modulate = Color(0.02, 0.03, 0.03)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 6.4, 0)
	add_child(label)
	# the gate's two legs are solid
	var body := StaticBody3D.new()
	for s in [-1.0, 1.0]:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.9, 5.0, 1.0)
		cs.shape = bx
		cs.position = Vector3(s * 1.55, 2.5, 0)
		body.add_child(cs)
	add_child(body)


## Found: the beam swells, the light leaps and rings roll out across the floor.
func flare() -> void:
	var glow := Color(0.35, 1.0, 0.75) if down else Color(1.0, 0.85, 0.35)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_beam, ^"scale", Vector3(2.8, 1.0, 2.8), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_light, ^"light_energy", 7.0, 0.2)
	tw.tween_property(_beam, ^"scale", Vector3.ONE, 1.8).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_light, ^"light_energy", 2.2, 1.8)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	for i in 3:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(glow, 0.8)
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = 0.7
		ring.visible = false
		add_child(ring)
		var out := ring.create_tween().set_ignore_time_scale(true)
		out.tween_interval(0.05 + i * 0.3)
		out.tween_callback(ring.show)
		out.tween_property(ring, ^"scale", Vector3(11.0, 2.0, 11.0), 1.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		out.parallel().tween_property(mat, ^"albedo_color:a", 0.0, 1.3)
		out.tween_callback(ring.queue_free)


func in_light(p: Player) -> bool:
	if p == null or not is_instance_valid(p):
		return false
	var local := to_local(p.global_position)
	return absf(local.x) < 1.15 and absf(local.z) < 0.9 and local.y > -0.5 and local.y < 3.0


func _process(delta: float) -> void:
	_t += delta
	var m := _portal.material_override as StandardMaterial3D
	m.albedo_color.a = (0.4 if locked else 0.5) + sin(_t * 2.2) * 0.12
	_portal.rotation.z = sin(_t * 0.7) * 0.015
	# stepping into the light takes you through
	var p: Player = world.player
	if p and is_instance_valid(p) and p.hp > 0.0 and not locked:
		if in_light(p):
			_ready_to_go += delta
			if _ready_to_go > 0.35:
				world.descend(true)
		else:
			_ready_to_go = 0.0


func prompt(_p: Player) -> String:
	if locked:
		return "Barred. Something big guards it."
	if down:
		return "[E] go down to floor %d" % (Run.depth + 1)
	return "[E] ESCAPE"


func interact(p: Player) -> void:
	if locked:
		return
	if in_light(p):
		world.descend(true)
		return
	if p and is_instance_valid(p):
		p.set_physics_process(false)
		var goal := global_position + Vector3(0, 0.4, 0)
		var tw := create_tween()
		tw.tween_property(p, ^"global_position", goal, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func() -> void: world.descend(true))
