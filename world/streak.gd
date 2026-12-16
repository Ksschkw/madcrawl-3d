class_name Streak
extends MeshInstance3D
## The mark a blow leaves in the air: a crescent that sweeps and fades behind the blade, a lance
## for a thrust, and a star of spikes and a ring where it lands. Flat colour added on top, drawn
## anew each frame, so no shader of its own.

enum { SWEEP, THRUST, BURST }

static var _mat: StandardMaterial3D
static var _vfx_tex := {}
static var _active_vfx := 0

var kind := SWEEP
var colour := Color.WHITE
var reach := 2.0
var from_a := 1.2
var to_a := -1.2
var seconds := 0.24
var _t := 0.0
var _mesh := ImmediateMesh.new()


## A sweep from angle `from` to `to` (radians from dead ahead, right is positive), rolled about
## the line of sight. `on` is whoever swings: the mark moves with them.
static func sweep(on: Node3D, at: Vector3, roll: float, pitch: float, from: float, to: float, radius: float, col: Color, secs := 0.24) -> Streak:
	var s := _make(SWEEP, col, radius, secs)
	s.from_a = from
	s.to_a = to
	s.position = at
	s.basis = Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	on.add_child(s)
	return s


static func thrust(on: Node3D, at: Vector3, pitch: float, length: float, col: Color) -> Streak:
	var s := _make(THRUST, col, length, 0.2)
	s.position = at
	s.basis = Basis(Vector3.RIGHT, pitch)
	on.add_child(s)
	return s


## Where the blow landed, turned to face the eye.
static func burst(world: Node, at: Vector3, col: Color, size_m := 0.5) -> Streak:
	var s := _make(BURST, col, size_m, 0.22)
	world.add_child(s)
	s.global_position = at
	var cam := s.get_viewport().get_camera_3d()
	if cam:
		s.global_basis = cam.global_basis * Basis(Vector3.BACK, randf() * TAU)
		# a little toward the eye, or half of it is inside the thing struck
		s.global_position += (cam.global_position - at).normalized() * 0.45
	_spawn_vfx(world, s.global_position, col, size_m)
	return s


static func _spawn_vfx(world: Node, at: Vector3, col: Color, size_m: float) -> void:
	if world == null or _active_vfx >= 12 or DisplayServer.get_name() == "headless":
		return
	var tex_key := &"impact_star"
	if col.r > 0.85 and col.g < 0.55 and col.b < 0.35:
		tex_key = &"cfxr_fire_circle"
	elif col.b > 0.85 and col.r < 0.6:
		tex_key = &"cfxr_magic_star"
	elif size_m >= 0.8:
		tex_key = &"impact_ring"
	if not _vfx_tex.has(tex_key):
		var path := "res://assets/vfx/%s.png" % tex_key
		_vfx_tex[tex_key] = load(path) if ResourceLoader.exists(path) else null
	var tex: Texture2D = _vfx_tex[tex_key]
	if tex == null:
		return
	_active_vfx += 1
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.transparent = true
	sp.no_depth_test = false
	sp.modulate = Color(col, 0.92)
	sp.pixel_size = 0.0042 * clampf(size_m, 0.4, 1.8)
	sp.render_priority = 18
	world.add_child(sp)
	sp.global_position = at
	var tw := sp.create_tween().set_parallel(true)
	tw.tween_property(sp, ^"scale", Vector3.ONE * 1.45, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(sp, ^"modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.set_parallel(false)
	tw.tween_callback(func() -> void:
		_active_vfx = maxi(0, _active_vfx - 1)
		if is_instance_valid(sp):
			sp.queue_free())


static func _make(what: int, col: Color, size_m: float, secs: float) -> Streak:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
		_mat.disable_fog = true
	var s := Streak.new()
	s.kind = what
	s.colour = col
	s.reach = size_m
	s.seconds = secs
	s.mesh = s._mesh
	s.material_override = _mat
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return s


func _ready() -> void:
	_draw_at(0.12)


func _process(delta: float) -> void:
	_t += delta
	var p := _t / seconds
	if p >= 1.0:
		queue_free()
		return
	_draw_at(maxf(p, 0.12))


func _draw_at(p: float) -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var fade := 1.0 - smoothstep(0.55, 1.0, p)
	match kind:
		SWEEP:
			var head := lerpf(from_a, to_a, ease(minf(1.0, p * 1.7), 0.45))
			var tail := lerpf(from_a, to_a, ease(clampf(p * 1.7 - 0.55, 0.0, 1.0), 0.45))
			for i in 16:
				var k0 := i / 16.0
				var k1 := (i + 1) / 16.0
				_band(lerpf(tail, head, k0), lerpf(tail, head, k1), k0, k1, fade)
		THRUST:
			var far := reach * ease(minf(1.0, p * 1.8), 0.4)
			var near := reach * clampf(p * 1.8 - 0.7, 0.0, 0.9)
			for side: Vector3 in [Vector3.RIGHT, Vector3.UP]:
				var mid := Vector3(0, 0, -lerpf(near, far, 0.7))
				_tri(Vector3(0, 0, -near), Color(colour, 0.0), mid + side * 0.09, Color(colour, 0.55 * fade), Vector3(0, 0, -far), Color(Color.WHITE, fade))
				_tri(Vector3(0, 0, -near), Color(colour, 0.0), mid - side * 0.09, Color(colour, 0.55 * fade), Vector3(0, 0, -far), Color(Color.WHITE, fade))
		BURST:
			var grow := ease(p, 0.35)
			for i in 9:
				var a := TAU * i / 9.0
				var length := reach * (1.0 if i % 2 == 0 else 0.6) * grow
				var dir := Vector3(cos(a), sin(a), 0)
				var side := Vector3(-dir.y, dir.x, 0) * reach * 0.07 * (1.0 - p)
				var from := dir * length * p * 0.7
				_tri(from + side, Color(colour, fade), from - side, Color(colour, fade), dir * length, Color(Color.WHITE, fade))
			var r := reach * 0.75 * grow
			var thick := reach * 0.14 * (1.0 - p)
			for i in 24:
				var u := Vector3(cos(TAU * i / 24.0), sin(TAU * i / 24.0), 0)
				var v := Vector3(cos(TAU * (i + 1) / 24.0), sin(TAU * (i + 1) / 24.0), 0)
				var c := Color(colour, fade * 0.7)
				_tri(u * r, c, v * r, c, u * (r + thick), c)
				_tri(v * r, c, v * (r + thick), c, u * (r + thick), c)
	_mesh.surface_end()


## One slice of the crescent: clear at the inner edge, white-hot at the rim near the blade.
func _band(a0: float, a1: float, k0: float, k1: float, fade: float) -> void:
	var rim0 := Color(colour.lerp(Color.WHITE, k0 * k0), minf(1.0, k0 * 1.8) * fade)
	var rim1 := Color(colour.lerp(Color.WHITE, k1 * k1), minf(1.0, k1 * 1.8) * fade)
	var clear := Color(colour, 0.12 * fade)
	var o0 := Vector3(sin(a0), 0, -cos(a0))
	var o1 := Vector3(sin(a1), 0, -cos(a1))
	# thin at the tail, broad just behind the blade
	var in0 := o0 * reach * lerpf(0.9, 0.34, k0)
	var in1 := o1 * reach * lerpf(0.9, 0.34, k1)
	_tri(in0, clear, o0 * reach, rim0, o1 * reach, rim1)
	_tri(in0, clear, o1 * reach, rim1, in1, clear)


func _tri(a: Vector3, ca: Color, b: Vector3, cb: Color, c: Vector3, cc: Color) -> void:
	_mesh.surface_set_color(ca)
	_mesh.surface_add_vertex(a)
	_mesh.surface_set_color(cb)
	_mesh.surface_add_vertex(b)
	_mesh.surface_set_color(cc)
	_mesh.surface_add_vertex(c)
