class_name SpellCircle
extends Node3D
## Any Spell menu (docs/plan/02 §6.1): ordinary Controls drawn into a SubViewport and shown on
## a disc conjured in front of the camera, ringed with rune-light. Opening slows the world,
## never pauses it. Add it under the player's camera.
##
## The content Control may have:  signal wants_close,  opened(),  handle_key(event) -> bool,
## and raw_input(event) -> bool, which sees events before they are turned into disc pixels.

signal closed

const DISTANCE := 1.1

static var _open_count := 0
static var _closed_frame := -10

var content: Control
var is_open := false
var slow := 0.05
var pause_world := false    ## true: the slower, grander way in; every circle freezes the world
var fill := 0.86            ## share of the screen's height the quad takes
var free_mouse := true      ## false: the mouse stays captured while open
var _paused_tree := false
var _px := Vector2i(1280, 800)
var _circular := false
var _view: SubViewport
var _pad_repeat := PadNav.Repeat.new()
var _quad: MeshInstance3D
var _mat: ShaderMaterial
var _rings: Array[MeshInstance3D] = []
var _motes: MultiMeshInstance3D
var _light: OmniLight3D
var _tween: Tween
var _t := 0.0
var _scale_was := 1.0
var _dimmed: Array[Light3D] = []
var _size := Vector2(1.6, 1.0)


## Also true for the physics tick in which one closed: the key that closed it (E to drink)
## must not also act on the world.
static func showing() -> bool:
	return _open_count > 0


static func any_open() -> bool:
	return _open_count > 0 or Engine.get_physics_frames() <= _closed_frame + 1


func setup(the_content: Control, px: Vector2i, circular: bool, slow_to: float) -> void:
	content = the_content
	_px = px
	_circular = circular
	slow = slow_to
	_size = Vector2(float(px.x) / px.y, 1.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	position = Vector3(0, 0, -DISTANCE)
	_view = SubViewport.new()
	_view.size = _px
	_view.transparent_bg = true
	_view.gui_embed_subwindows = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	content.theme = GameTheme.spell()
	_view.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if content.has_signal(&"wants_close"):
		content.connect(&"wants_close", close)

	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/spell_ui.gdshader")
	_mat.set_shader_parameter(&"content", _view.get_texture())
	_mat.set_shader_parameter(&"circular", _circular)
	_mat.set_shader_parameter(&"shape", _size)
	_mat.render_priority = 100
	_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = _size
	_quad.mesh = q
	_quad.material_override = _mat
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_quad)

	# two rings of rune-light and a third of small marks, behind the disc
	for spec: Array in [[0.610, 0.622, 0.85, 99], [0.575, 0.579, 0.5, 98]]:
		var r := MeshInstance3D.new()
		r.set_meta(&"radii", Vector2(spec[0], spec[1]))
		r.material_override = _glow(Color(GameTheme.RUNE, spec[2]), spec[3])
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(r)
		_rings.append(r)
	var marks := MeshInstance3D.new()
	marks.mesh = _marks_mesh()
	marks.material_override = _glow(Color(GameTheme.TORCH, 0.8), 97)
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marks)
	_rings.append(marks)
	# a round disc wears its rings close; the wide pack needs them to clear its corners
	if _circular:
		for r in _rings:
			r.scale = Vector3.ONE * 0.87

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var dot := QuadMesh.new()
	dot.size = Vector2(0.008, 0.008)
	mm.mesh = dot
	mm.instance_count = 60
	_motes = MultiMeshInstance3D.new()
	_motes.multimesh = mm
	var glow := _glow(Color(GameTheme.TORCH, 0.7), 96)
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_motes.material_override = glow
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# moved every frame, not every physics tick
	_motes.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_motes)

	_light = OmniLight3D.new()
	_light.light_color = GameTheme.TORCH
	_light.omni_range = 3.0
	_light.light_energy = 0.0
	add_child(_light)
	visible = false
	set_process(false)


func _glow(color: Color, priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	m.disable_fog = true
	m.render_priority = priority
	return m


## A flat ring from angle 0 round to `share` of a turn.
func _arc_mesh(radii: Vector2, share: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var steps := maxi(1, int(96 * share))
	for i in steps + 1:
		var a := PI * 0.5 - TAU * share * float(i) / steps
		var d := Vector3(cos(a), sin(a), 0)
		verts.append(d * radii.x)
		verts.append(d * radii.y)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	return mesh


## 24 little strokes round a circle, each a different rune-like pair of lines.
func _marks_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 24:
		var a := TAU * i / 24.0
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-out.y, out.x, 0)
		var at := out * 0.595
		for stroke in 3:
			var from := at + side * rng.randf_range(-0.011, 0.011) + out * rng.randf_range(-0.011, 0.011)
			var to := at + side * rng.randf_range(-0.011, 0.011) + out * rng.randf_range(-0.011, 0.011)
			var w := (to - from).normalized().cross(Vector3.BACK) * 0.0017
			verts.append_array([from - w, from + w, to + w, from - w, to + w, to - w])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Where the disc stands: `aside` is how far right of the middle, as a share of half the
## screen's width, and `turn` swings it to face back towards whoever stands on the left.
func stand(aside: float, turn: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var view := get_viewport().get_visible_rect().size
	var half := DISTANCE * tan(deg_to_rad(cam.fov) * 0.5) * view.x / maxf(view.y, 1.0)
	position = Vector3(aside * half, 0.0, -DISTANCE)
	rotation.y = turn


## How big the disc must be to fill the screen the same on any window shape.
func _fit() -> float:
	var cam := get_viewport().get_camera_3d()
	var view := get_viewport().get_visible_rect().size
	if cam == null or view.y <= 0.0:
		return 1.0
	var tall := 2.0 * DISTANCE * tan(deg_to_rad(cam.fov) * 0.5)
	var wide := tall * view.x / view.y
	return minf(tall * fill / _size.y, wide * 0.94 / _size.x)


func open() -> void:
	if is_open:
		return
	is_open = true
	_open_count += 1
	visible = true
	set_process(true)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# the world is drawn at 3/4 size for speed; a menu in the world must be sharp
	_scale_was = get_viewport().scaling_3d_scale
	get_viewport().scaling_3d_scale = 1.0
	if free_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Clock.want(&"menu", slow, 0.45 if pause_world else 0.3)
	Sfx.play(&"ui_pick", -3.0, 0.7)
	# the spell's own light takes over a little from the torch
	_dimmed.clear()
	var player := get_viewport().get_camera_3d().owner as Node
	if player is Player and (player as Player).off_hand:
		for l: Light3D in (player as Player).off_hand.find_children("*", "Light3D", true, false):
			l.set_meta(&"full", l.get_meta(&"base", l.light_energy))
			l.set_meta(&"base", l.get_meta(&"full") * 0.7)
			_dimmed.append(l)
	if content.has_method(&"opened"):
		content.call(&"opened")
	var s := _fit()
	var tw := _fresh().set_parallel()
	if pause_world:
		scale = Vector3.ONE * s * 0.72
		_set_opacity(0.0)
		tw.tween_property(self, ^"scale", Vector3.ONE * s, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(_set_opacity, 0.0, 1.0, 0.42).set_ease(Tween.EASE_OUT)
		tw.tween_method(_sweep, 0.01, 1.0, 0.45)
		tw.tween_property(_light, ^"light_energy", 0.8, 0.42)
	else:
		scale = Vector3.ONE * s * 0.3
		tw.tween_property(self, ^"scale", Vector3.ONE * s, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_method(_set_opacity, 0.0, 1.0, 0.22)
		tw.tween_method(_sweep, 0.01, 1.0, 0.35)
		tw.tween_property(_light, ^"light_energy", 0.8, 0.28)
	# time eases down, then the world stops outright: nothing unseen can hit you
	tw.chain().tween_callback(_freeze)


func _freeze() -> void:
	if is_open and get_tree() and not get_tree().paused:
		_paused_tree = true
		get_tree().paused = true


func close() -> void:
	if not is_open:
		return
	is_open = false
	_open_count -= 1
	_closed_frame = Engine.get_physics_frames()
	get_viewport().scaling_3d_scale = _scale_was
	for l in _dimmed:
		if is_instance_valid(l):
			l.set_meta(&"base", l.get_meta(&"full"))
	_dimmed.clear()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _paused_tree:
		_paused_tree = false
		if get_tree():
			get_tree().paused = false
	Clock.clear(&"menu", 0.2)
	Sfx.play(&"ui_pick", -5.0, 0.55)
	var tw := _fresh().set_parallel()
	tw.tween_property(self, ^"scale", scale * 0.6, 0.18).set_ease(Tween.EASE_IN)
	tw.tween_method(_set_opacity, 1.0, 0.0, 0.18)
	tw.tween_method(_sweep, 1.0, 0.01, 0.18)
	tw.tween_property(_light, ^"light_energy", 0.0, 0.18)
	tw.chain().tween_callback(_hide)
	closed.emit()


func _exit_tree() -> void:
	if _paused_tree:
		_paused_tree = false
		if get_tree():
			get_tree().paused = false
	if is_open:
		is_open = false
		_open_count -= 1


func _hide() -> void:
	visible = false
	set_process(false)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _fresh() -> Tween:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return _tween


func _set_opacity(v: float) -> void:
	_mat.set_shader_parameter(&"opacity", v)
	for r in _rings:
		r.transparency = 1.0 - v
	_motes.transparency = 1.0 - v


## The rings draw themselves on, round the circle.
func _sweep(share: float) -> void:
	for r in _rings:
		if r.has_meta(&"radii"):
			r.mesh = _arc_mesh(r.get_meta(&"radii"), share)


func _process(delta: float) -> void:
	# real time: the rings keep turning while the world crawls
	var real := delta / maxf(Engine.time_scale, 0.01)
	_t += real
	_rings[0].rotate_z(deg_to_rad(6.0) * real)
	_rings[1].rotate_z(deg_to_rad(-10.0) * real)
	_rings[2].rotate_z(deg_to_rad(6.0) * real)
	_pad_stick(real)
	var mm := _motes.multimesh
	for i in mm.instance_count:
		var k := float(i) * 2.399
		var r := 0.62 * sqrt(float(i % 31) / 31.0 + 0.15)
		var at := Vector3(cos(k + _t * 0.12) * r * _size.x * 0.62, sin(k * 1.7 + _t * 0.09) * r, -0.03 - 0.2 * fmod(k, 1.0))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))


## Where the mouse is on the disc, in the content's pixels (may be outside it).
func _to_content(screen: Vector2) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var plane := Plane(global_basis.z.normalized(), global_position)
	var hit: Variant = plane.intersects_ray(from, dir)
	if hit == null:
		return Vector2(-1, -1)
	var local := to_local(hit)
	return Vector2(local.x / _size.x + 0.5, 0.5 - local.y / _size.y) * Vector2(_px)


## The screen point over a point of the content (for tests).
func screen_of(content_px: Vector2) -> Vector2:
	var uv := content_px / Vector2(_px)
	var local := Vector3((uv.x - 0.5) * _size.x, (0.5 - uv.y) * _size.y, 0)
	return get_viewport().get_camera_3d().unproject_position(to_global(local))


## A menu made of ordinary controls (not one that steers itself, like the wheel or the pause
## dial): the left stick walks the highlight round it.
func _pad_stick(real: float) -> void:
	if not is_open or content == null or content.has_method(&"own_pad"):
		return
	var d := _pad_repeat.tick(real)
	if d != Vector2.ZERO:
		_pad_step(d)


func _pad_step(d: Vector2) -> void:
	var cur := _view.gui_get_focus_owner()
	if d.x != 0.0 and cur and PadNav.nudge(cur, int(d.x)):
		return
	PadNav.focus(PadNav.step(_pad_root(), cur, d))


## Where the highlight may go: the whole menu, or only a pop-up the menu has open.
func _pad_root() -> Node:
	if content.has_method(&"pad_root"):
		var r: Variant = content.call(&"pad_root")
		if r is Node:
			return r
	return content


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if content.has_method(&"raw_input") and content.call(&"raw_input", event):
		get_viewport().set_input_as_handled()
		return
	if not content.has_method(&"own_pad"):
		# D-pad / arrows walk the highlight, A / Enter presses what it is on
		var d := PadNav.dir_of(event)
		if d != Vector2.ZERO:
			if not (event is InputEventKey and content.has_method(&"handle_key") and content.call(&"handle_key", event)):
				_pad_step(d)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventJoypadButton and PadNav.is_accept(event):
			var cur := _view.gui_get_focus_owner()
			if cur == null:
				PadNav.focus(PadNav.step(_pad_root(), null, Vector2.DOWN))
			else:
				PadNav.press(cur)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouse:
		var copy := event.duplicate() as InputEventMouse
		copy.position = _to_content((event as InputEventMouse).position)
		copy.global_position = copy.position
		_view.push_input(copy, true)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		if (event as InputEventJoypadButton).button_index in [JOY_BUTTON_B, JOY_BUTTON_START]:
			close()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		if (event as InputEventKey).pressed and content.has_method(&"handle_key") and content.call(&"handle_key", event):
			get_viewport().set_input_as_handled()
			return
		_view.push_input(event.duplicate(), true)
		get_viewport().set_input_as_handled()
