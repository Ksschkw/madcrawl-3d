class_name SkillTreeScreen
extends Control
## The Knight's Memory: simple 3-choice constellation draft & owned memories viewer.
## When points > 0, offers 3 learnable memories (one click or 1-3 to awaken).
## When points == 0 (K or Pause Menu), shows all awakened memories and quick-slot bindings.

signal wants_close
signal quick_bound(slot: int, skill_id: StringName)

const SPHERE_RADIUS := 0.45
const PICK_RADIUS := 0.068
const CAM_DIST := 1.24
const MAX_MOTES := 20

var xp: XpSystem
var player: Node

var _vp_container: SubViewportContainer
var _viewport: SubViewport
var _cam: Camera3D
var _sphere: Node3D
var _halo: MeshInstance3D
var _motes: MultiMeshInstance3D
var _stars := {}             ## skill_id -> {mesh, mat, dir}
var _lines := {}             ## branch -> Array[{mesh, mat, a, b}]
var _draft_edges: Array = [] ## 3 glowing chords connecting the 3 draft choices

var _title_lbl: Label
var _status_lbl: Label
var _lvl_banner: Label
var _toggle_btn: Button
var _hint_lbl: Label

var _draft_box: VBoxContainer
var _draft_rows: Array[Dictionary] = []
var _owned_scroll: ScrollContainer
var _owned_box: VBoxContainer
var _done_btn: Button

var _draft_ids: Array[StringName] = []
var _view_owned := false
var _selected: StringName = &""
var _hovered: StringName = &""
var _dragging := false
var _drag_moved := false
var _rot_vel := Vector2.ZERO
var _snap_tween: Tween
var _t := 0.0
var _built := false
var _burst_t := 0.0
var _burst_dur := 0.95
var _burst_col := Color("ffd45a")
var _burst_at := Vector2(540, 540)
var _lvl_flash_t := 0.0


func _init(the_xp: XpSystem = null, the_player: Node = null) -> void:
	xp = the_xp
	player = the_player


func setup(the_xp: XpSystem, the_player: Node = null) -> void:
	xp = the_xp
	player = the_player
	_connect_xp()
	if _built:
		_refresh()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_build_sphere()
	_built = true
	_connect_xp()
	_refresh()
	set_process(true)


func _connect_xp() -> void:
	if xp == null:
		return
	for sig: StringName in [&"points_changed", &"skill_learned", &"leveled_up", &"respec_done", &"xp_gained"]:
		if xp.has_signal(sig) and not xp.is_connected(sig, _on_xp_changed):
			xp.connect(sig, _on_xp_changed)


func _on_xp_changed(_a: Variant = null, _b: Variant = null) -> void:
	if _built:
		_refresh()


func opened() -> void:
	if xp:
		xp.refresh_unlocks()
	_selected = &""
	_hovered = &""
	_view_owned = xp == null or xp.points <= 0
	if not _view_owned:
		_roll_draft()
	_refresh()
	_focus_active_stars()


func _roll_draft() -> void:
	_draft_ids.clear()
	if xp == null or xp.points <= 0:
		return
	var pool: Array[StringName] = []
	for id: StringName in SkillData.ALL:
		if xp.can_learn(id) and not SkillData.is_active(id):
			pool.append(id)
	if pool.is_empty():
		return
	pool.shuffle()
	var seen_branches := {}
	for id: StringName in pool:
		var br: StringName = SkillData.get_skill(id).get("branch", &"")
		if not seen_branches.has(br):
			seen_branches[br] = true
			_draft_ids.append(id)
			if _draft_ids.size() >= 3:
				break
	if _draft_ids.size() < 3:
		for id: StringName in pool:
			if id not in _draft_ids:
				_draft_ids.append(id)
				if _draft_ids.size() >= 3:
					break
	if not _draft_ids.is_empty():
		_selected = _draft_ids[0]


# --- UI Construction (borderless inside 1080x1080 SpellCircle) ---------------------------

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS

	# Generous safe margins keep every label & button inside the 527 px circle radius
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override(&"margin_left", 198)
	margin.add_theme_constant_override(&"margin_right", 198)
	margin.add_theme_constant_override(&"margin_top", 186)
	margin.add_theme_constant_override(&"margin_bottom", 186)
	add_child(margin)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override(&"separation", 8)
	margin.add_child(root_col)

	var top := VBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override(&"separation", 2)
	root_col.add_child(top)
	_title_lbl = GameTheme.label("THE KNIGHT'S MEMORY", &"Title30")
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_color_override(&"font_color", GameTheme.TORCH)
	top.add_child(_title_lbl)
	_lvl_banner = GameTheme.label("", &"Bold")
	_lvl_banner.add_theme_color_override(&"font_color", Color("ffe87a"))
	_lvl_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lvl_banner.visible = false
	top.add_child(_lvl_banner)
	_status_lbl = GameTheme.label("", &"Small")
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_status_lbl)

	var halves := HBoxContainer.new()
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	halves.add_theme_constant_override(&"separation", 12)
	root_col.add_child(halves)

	# Left: glowing 3D constellation orb + Owned/Choices toggle
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.72
	left.add_theme_constant_override(&"separation", 6)
	halves.add_child(left)

	_vp_container = SubViewportContainer.new()
	_vp_container.stretch = true
	_vp_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vp_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vp_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_vp_container.gui_input.connect(_on_sphere_input)
	left.add_child(_vp_container)

	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.world_3d = World3D.new()
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp_container.add_child(_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.28, 0.4)
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)

	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.position = Vector3(0.0, 0.0, CAM_DIST)
	_cam.current = true
	_viewport.add_child(_cam)

	_toggle_btn = Button.new()
	_toggle_btn.focus_mode = Control.FOCUS_NONE
	_toggle_btn.flat = true
	_toggle_btn.add_theme_color_override(&"font_color", GameTheme.RUNE)
	_toggle_btn.pressed.connect(_on_toggle_view)
	left.add_child(_toggle_btn)

	# Right: borderless 3-choice draft OR owned memories list
	var right := MarginContainer.new()
	right.add_theme_constant_override(&"margin_left", 14)
	right.add_theme_constant_override(&"margin_top", 4)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.28
	halves.add_child(right)

	var right_col := VBoxContainer.new()
	right_col.add_theme_constant_override(&"separation", 8)
	right.add_child(right_col)

	_draft_box = VBoxContainer.new()
	_draft_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_draft_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_draft_box.add_theme_constant_override(&"separation", 14)
	right_col.add_child(_draft_box)

	for i in 3:
		_draft_rows.append(_make_draft_row(i))

	_owned_scroll = ScrollContainer.new()
	_owned_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_owned_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_owned_scroll.visible = false
	right_col.add_child(_owned_scroll)

	_owned_box = VBoxContainer.new()
	_owned_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_owned_box.add_theme_constant_override(&"separation", 12)
	_owned_scroll.add_child(_owned_box)

	_done_btn = Button.new()
	_done_btn.text = Options.adapt_text("Continue  [Esc]")
	_done_btn.focus_mode = Control.FOCUS_NONE
	_done_btn.flat = true
	_done_btn.add_theme_color_override(&"font_color", GameTheme.TORCH)
	_done_btn.pressed.connect(func() -> void: wants_close.emit())
	_done_btn.visible = false
	right_col.add_child(_done_btn)

	_hint_lbl = GameTheme.label("", &"Small")
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.modulate = Color(1.0, 1.0, 1.0, 0.88)
	root_col.add_child(_hint_lbl)


func _make_draft_row(idx: int) -> Dictionary:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.12, 0.16)
	sb.set_border_width_all(0)
	sb.border_width_left = 3
	sb.border_color = Color(GameTheme.RUNE, 0.45)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override(&"panel", sb)

	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(col)

	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override(&"separation", 8)
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top_line)

	var key_lbl := GameTheme.label("[%d]" % (idx + 1), &"Bold")
	key_lbl.add_theme_color_override(&"font_color", GameTheme.TORCH)
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_line.add_child(key_lbl)

	var name_lbl := GameTheme.label("", &"Bold")
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_line.add_child(name_lbl)

	var tag_lbl := GameTheme.label("", &"Small")
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_line.add_child(tag_lbl)

	var desc_lbl := GameTheme.label("", &"Body24", true)
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(desc_lbl)

	panel.mouse_entered.connect(func() -> void: _on_draft_hover(idx, true))
	panel.mouse_exited.connect(func() -> void: _on_draft_hover(idx, false))
	panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_choose_draft(idx)
	)
	_draft_box.add_child(panel)
	return {"panel": panel, "sb": sb, "name": name_lbl, "tag": tag_lbl, "desc": desc_lbl}


# --- 3D Constellation Orb -----------------------------------------------------------------

func _build_sphere() -> void:
	_sphere = Node3D.new()
	_viewport.add_child(_sphere)

	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = SPHERE_RADIUS * 0.92
	sm.height = sm.radius * 2.0
	sm.radial_segments = 24
	sm.rings = 14
	orb.mesh = sm
	var orb_mat := StandardMaterial3D.new()
	orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	orb_mat.albedo_color = Color(0.025, 0.02, 0.045, 0.68)
	orb_mat.render_priority = -2
	orb.material_override = orb_mat
	_sphere.add_child(orb)

	var grid := MeshInstance3D.new()
	grid.mesh = _sphere_grid_mesh(SPHERE_RADIUS * 0.97)
	var grid_mat := StandardMaterial3D.new()
	grid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grid_mat.albedo_color = Color(GameTheme.RUNE, 0.12)
	grid_mat.render_priority = -1
	grid.material_override = grid_mat
	_sphere.add_child(grid)

	_halo = MeshInstance3D.new()
	_halo.mesh = _ring_mesh(0.088, 0.066)
	_halo.material_override = _star_material(GameTheme.TORCH, 3)
	_sphere.add_child(_halo)

	var star_mesh := _star_mesh(0.056, 5)
	var cap_mesh := _star_mesh(0.068, 6)
	for branch: StringName in SkillData.BRANCHES:
		var list := SkillData.branch_skills(branch)
		var info := SkillData.branch_info(branch)
		for def: Dictionary in list:
			var id: StringName = def.id
			var dir := SkillData.sphere_dir(id)
			var star := MeshInstance3D.new()
			star.mesh = cap_mesh if bool(def.capstone) else star_mesh
			var mat := _star_material(info.color, 2)
			star.material_override = mat
			star.position = dir * SPHERE_RADIUS
			_sphere.add_child(star)
			_stars[id] = {"mesh": star, "mat": mat, "dir": dir}

		var branch_lines: Array = []
		for edge: Array in info.get("edges", []):
			var a_id: StringName = list[int(edge[0])].id
			var b_id: StringName = list[int(edge[1])].id
			var pa := SkillData.sphere_dir(a_id) * (SPHERE_RADIUS * 0.992)
			var pb := SkillData.sphere_dir(b_id) * (SPHERE_RADIUS * 0.992)
			var line := _make_line_quad(pa, pb, 0.0042, Color(info.color, 0.25))
			_sphere.add_child(line.mesh)
			branch_lines.append({"mesh": line.mesh, "mat": line.mat, "a": a_id, "b": b_id})
		_lines[branch] = branch_lines

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _star_mesh(0.014, 4)
	mm.instance_count = MAX_MOTES
	mm.visible_instance_count = 0
	_motes = MultiMeshInstance3D.new()
	_motes.multimesh = mm
	_motes.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mm_mat := _star_material(GameTheme.TORCH, 4)
	mm_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_motes.material_override = mm_mat
	_viewport.add_child(_motes)


func _make_line_quad(a: Vector3, b: Vector3, width: float, color: Color) -> Dictionary:
	var mi := MeshInstance3D.new()
	var mid := (a + b) * 0.5
	var chord := b - a
	var q := QuadMesh.new()
	q.size = Vector2(maxf(0.001, chord.length()), width)
	mi.mesh = q
	mi.position = mid
	var x_axis := chord.normalized()
	var z_axis := mid.normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	if y_axis.length_squared() < 0.001:
		y_axis = Vector3.UP
	z_axis = x_axis.cross(y_axis).normalized()
	mi.basis = Basis(x_axis, y_axis, z_axis)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	mat.render_priority = 1
	mi.material_override = mat
	return {"mesh": mi, "mat": mat}


func _star_material(color: Color, priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	m.render_priority = priority
	return m


static func _star_mesh(outer: float, points: int) -> ArrayMesh:
	var inner := outer * 0.4
	var verts := PackedVector3Array()
	var n := points * 2
	for i in n:
		var a0 := -PI * 0.5 + TAU * float(i) / float(n)
		var a1 := -PI * 0.5 + TAU * float(i + 1) / float(n)
		var r0 := outer if i % 2 == 0 else inner
		var r1 := inner if i % 2 == 0 else outer
		verts.append(Vector3.ZERO)
		verts.append(Vector3(cos(a0) * r0, sin(a0) * r0, 0.0))
		verts.append(Vector3(cos(a1) * r1, sin(a1) * r1, 0.0))
	return _mesh_from(verts)


static func _ring_mesh(outer: float, inner: float) -> ArrayMesh:
	var segs := 28
	var verts := PackedVector3Array()
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var o0 := Vector3(cos(a0), sin(a0), 0.0) * outer
		var o1 := Vector3(cos(a1), sin(a1), 0.0) * outer
		var i0 := Vector3(cos(a0), sin(a0), 0.0) * inner
		var i1 := Vector3(cos(a1), sin(a1), 0.0) * inner
		verts.append(o0)
		verts.append(i0)
		verts.append(o1)
		verts.append(o1)
		verts.append(i0)
		verts.append(i1)
	return _mesh_from(verts)


static func _mesh_from(verts: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _sphere_grid_mesh(radius: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var segs := 48
	for ring in 3:
		var axis_rot := Basis(Vector3.UP, PI * float(ring) / 3.0)
		for i in segs:
			var a0 := TAU * float(i) / segs
			var a1 := TAU * float(i + 1) / segs
			verts.append(axis_rot * Vector3(cos(a0), sin(a0), 0.0) * radius)
			verts.append(axis_rot * Vector3(cos(a1), sin(a1), 0.0) * radius)
	for i in segs:
		var a0 := TAU * float(i) / segs
		var a1 := TAU * float(i + 1) / segs
		verts.append(Vector3(cos(a0), 0.0, sin(a0)) * radius)
		verts.append(Vector3(cos(a1), 0.0, sin(a1)) * radius)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	return mesh


# --- Animation & Visual Updates -----------------------------------------------------------

func _process(delta: float) -> void:
	# nothing to animate while the circle that shows it is shut
	var shown_in := get_viewport() as SubViewport
	if shown_in and shown_in.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	var real := delta / maxf(Engine.time_scale, 0.01)
	_t += real

	if _snap_tween == null or not _snap_tween.is_running():
		if not _dragging:
			var speed := _rot_vel.length()
			if speed > 0.001:
				_apply_sphere_rotation(_rot_vel * real)
				_rot_vel = _rot_vel.lerp(Vector2.ZERO, minf(1.0, real * 6.5))
			else:
				_apply_sphere_rotation(Vector2(0.14 * real, 0.0))

	_pad_frame(real)
	_update_star_visuals()
	_update_motes()
	if _burst_t > 0.0:
		_burst_t = maxf(0.0, _burst_t - real)
		queue_redraw()
	if _lvl_flash_t > 0.0:
		_lvl_flash_t = maxf(0.0, _lvl_flash_t - real)
		if _lvl_banner and _lvl_banner.visible:
			var pulse := 0.5 + 0.5 * sin(_t * 9.0)
			_lvl_banner.modulate = Color(1.0 + pulse * 0.4, 0.92 + pulse * 0.3, 0.5 + pulse * 0.3)
		queue_redraw()


func _apply_sphere_rotation(yaw_pitch: Vector2) -> void:
	if _sphere == null:
		return
	var b := Basis(Vector3.UP, yaw_pitch.x) * Basis(Vector3.RIGHT, yaw_pitch.y) * _sphere.basis
	_sphere.basis = b.orthonormalized()


func _update_star_visuals() -> void:
	var cam_pos := _cam.global_position if _cam else Vector3(0, 0, CAM_DIST)
	var draft_mode := not _view_owned and not _draft_ids.is_empty()
	for id: StringName in _stars:
		var entry: Dictionary = _stars[id]
		var star: MeshInstance3D = entry.mesh
		var mat: StandardMaterial3D = entry.mat
		star.look_at(cam_pos, Vector3.UP)

		var def := SkillData.get_skill(id)
		var info := SkillData.branch_info(def.branch)
		var b_col: Color = info.color
		var r := xp.rank(id) if xp else 0
		var in_draft := draft_mode and (id in _draft_ids)

		if draft_mode:
			if in_draft:
				star.visible = true
				var pulse := 0.5 + 0.5 * sin(_t * 4.5 + float(def.order))
				mat.albedo_color = b_col.lerp(GameTheme.TORCH, 0.35 * pulse)
				var s := 1.18 + 0.14 * pulse
				if id == _selected or id == _hovered:
					s *= 1.24
				star.scale = Vector3.ONE * s
			else:
				star.visible = r > 0
				mat.albedo_color = Color(GameTheme.TORCH, 0.32) if r > 0 else Color(0, 0, 0, 0)
				star.scale = Vector3.ONE * 0.45
		else:
			if r > 0:
				star.visible = true
				var pulse := 0.5 + 0.5 * sin(_t * 3.0 + float(def.order))
				mat.albedo_color = GameTheme.TORCH.lerp(b_col, 0.25 + 0.15 * pulse)
				star.scale = Vector3.ONE * (1.15 + 0.1 * pulse)
			else:
				star.visible = false

	var focus_id := _hovered if _hovered != &"" else _selected
	if _halo and focus_id != &"" and _stars.has(focus_id) and (_stars[focus_id].mesh as MeshInstance3D).visible:
		_halo.visible = true
		_halo.global_position = (_stars[focus_id].mesh as MeshInstance3D).global_position
		_halo.look_at(cam_pos, Vector3.UP)
		_halo.scale = Vector3.ONE * (1.0 + 0.1 * sin(_t * 5.0))
	elif _halo:
		_halo.visible = false

	for branch: StringName in _lines:
		for edge: Dictionary in _lines[branch]:
			var mat: StandardMaterial3D = edge.mat
			var lit_a := xp != null and xp.rank(edge.a) > 0
			var lit_b := xp != null and xp.rank(edge.b) > 0
			var mesh: MeshInstance3D = edge.mesh
			if draft_mode:
				mesh.visible = (edge.a in _draft_ids) or (edge.b in _draft_ids)
				mat.albedo_color = Color(GameTheme.RUNE, 0.22)
			else:
				mesh.visible = lit_a or lit_b
				var info := SkillData.branch_info(branch)
				mat.albedo_color = Color(info.color, 0.72 if (lit_a and lit_b) else 0.3)


func _update_motes() -> void:
	if _motes == null:
		return
	var pts := xp.points if xp else 0
	var count := clampi(pts * 4, 0, MAX_MOTES)
	_motes.multimesh.visible_instance_count = count
	var cam_pos := _cam.global_position if _cam else Vector3(0, 0, CAM_DIST)
	for i in count:
		var phase := float(i) * 2.39996 + _t * (0.9 + 0.12 * float(i % 4))
		var tilt := float(i % 5) * 0.45 - 0.9
		var r := SPHERE_RADIUS + 0.08 + 0.018 * sin(_t * 2.0 + float(i))
		var p := Vector3(cos(phase) * r, sin(phase * 0.7 + tilt) * r * 0.55, sin(phase) * r)
		var basis := Basis.looking_at((cam_pos - p).normalized(), Vector3.UP)
		_motes.multimesh.set_instance_transform(i, Transform3D(basis, p))


# --- Input & Picking ----------------------------------------------------------------------

func _on_sphere_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				if _snap_tween:
					_snap_tween.kill()
			else:
				var was_click := _dragging and not _drag_moved
				_dragging = false
				if was_click:
					var hit := _pick_star(mb.position)
					if hit != &"":
						_selected = hit
						var di := _draft_ids.find(hit)
						if di >= 0 and not _view_owned:
							_choose_draft(di)
						else:
							Sfx.play(&"ui_pick", -4.0, 1.0)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			if mm.relative.length() > 1.5:
				_drag_moved = true
			var rot := Vector2(mm.relative.x * 0.0065, mm.relative.y * 0.0065)
			_apply_sphere_rotation(rot)
			_rot_vel = rot * 24.0
		else:
			_hovered = _pick_star(mm.position)


func _pick_star(local_pos: Vector2) -> StringName:
	if _vp_container == null or _cam == null:
		return &""
	var csize := _vp_container.size
	if csize.x <= 1.0 or csize.y <= 1.0:
		return &""
	var vp_pos := local_pos * Vector2(_viewport.size) / csize
	var ray_origin := _cam.project_ray_origin(vp_pos)
	var ray_dir := _cam.project_ray_normal(vp_pos)

	var best_id := &""
	var best_dist := PICK_RADIUS
	for id: StringName in _stars:
		var star: MeshInstance3D = _stars[id].mesh
		if not star.visible:
			continue
		var star_pos := star.global_position
		if star_pos.z < -0.05:
			continue
		var to_star := star_pos - ray_origin
		var proj := to_star.dot(ray_dir)
		if proj <= 0.0:
			continue
		var dist := star_pos.distance_to(ray_origin + ray_dir * proj)
		if dist < best_dist:
			best_dist = dist
			best_id = id
	return best_id


func _focus_active_stars() -> void:
	if _sphere == null:
		return
	var target_id := _draft_ids[0] if (not _view_owned and not _draft_ids.is_empty()) else &""
	if target_id == &"" and xp and not xp.ranks.is_empty():
		target_id = xp.ranks.keys()[0]
	if target_id == &"" or not _stars.has(target_id):
		return
	var dir: Vector3 = (_stars[target_id].dir as Vector3).normalized()
	_rotate_to_dir(dir)


func _rotate_to_dir(dir: Vector3) -> void:
	if _sphere == null or dir.length_squared() < 0.001:
		return
	var q_to: Quaternion
	if dir.dot(Vector3.BACK) < -0.999:
		q_to = Quaternion(Vector3.UP, PI)
	else:
		q_to = Quaternion(dir.normalized(), Vector3.BACK)
	var q_from := _sphere.basis.get_rotation_quaternion()
	_rot_vel = Vector2.ZERO
	if _snap_tween:
		_snap_tween.kill()
	_snap_tween = create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_snap_tween.tween_method(
		func(w: float) -> void: _sphere.basis = Basis(q_from.slerp(q_to, w)).orthonormalized(),
		0.0, 1.0, 0.35
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func handle_key(event: InputEventKey) -> bool:
	if event.echo:
		return false
	match event.physical_keycode:
		KEY_K, KEY_ESCAPE:
			wants_close.emit()
		KEY_TAB:
			_on_toggle_view()
		KEY_1, KEY_2, KEY_3:
			if not _view_owned and not _draft_ids.is_empty():
				_choose_draft(event.physical_keycode - KEY_1)
			else:
				return false
		_:
			return false
	return true


var _pad_draft := -1
var _pad_repeat := PadNav.Repeat.new()


func _drafts_up() -> bool:
	return _draft_box != null and _draft_box.visible and not _view_owned and not _draft_ids.is_empty()


## Moves the controller's highlight along the offered memories.
func _pad_draft_step(by: int) -> void:
	if not _drafts_up():
		return
	if _pad_draft >= 0:
		_on_draft_hover(_pad_draft, false)
	if _pad_draft < 0:
		_pad_draft = 0 if by > 0 else _draft_ids.size() - 1
	else:
		_pad_draft = posmod(_pad_draft + by, _draft_ids.size())
	_on_draft_hover(_pad_draft, true)
	Options.ui_tick(-10.0, 1.4)


## Called each frame by _process: the left stick walks the memories on offer, the right stick
## turns the sphere.
func _pad_frame(real: float) -> void:
	var jid := Options.active_pad()
	if jid < 0:
		return
	var d := _pad_repeat.tick(real)
	if d.x != 0.0 and _drafts_up():
		_pad_draft_step(int(d.x))
	var rs := Options.stick(jid, true, 0.3)
	if rs != Vector2.ZERO and not _dragging:
		_apply_sphere_rotation(rs * real * 2.2)
		_rot_vel = Vector2.ZERO


func raw_input(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_B, JOY_BUTTON_START:
				wants_close.emit()
				return true
			JOY_BUTTON_Y:
				_on_toggle_view()
				return true
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER:
				if _drafts_up():
					_pad_draft_step(-1)
					return true
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER:
				if _drafts_up():
					_pad_draft_step(1)
					return true
			JOY_BUTTON_A:
				if _drafts_up():
					if _pad_draft < 0:
						_pad_draft_step(1)
					else:
						_choose_draft(_pad_draft)
						_pad_draft = -1
					return true
				if _done_btn and _done_btn.visible:
					wants_close.emit()
					return true
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).physical_keycode
		if kc in [KEY_K, KEY_ESCAPE]:
			wants_close.emit()
			return true
		if kc == KEY_TAB:
			_on_toggle_view()
			return true
		if _drafts_up():
			if kc in [KEY_LEFT, KEY_A, KEY_UP, KEY_W]:
				_pad_draft_step(-1)
				return true
			if kc in [KEY_RIGHT, KEY_D, KEY_DOWN, KEY_S]:
				_pad_draft_step(1)
				return true
			if kc in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and _pad_draft >= 0:
				_choose_draft(_pad_draft)
				_pad_draft = -1
				return true
	return false


## Tells the spell circle this screen does its own controller and arrow-key moving.
func own_pad() -> bool:
	return true


# --- Actions & Refresh --------------------------------------------------------------------

func trigger_levelup_fx(lvl: int) -> void:
	_lvl_flash_t = 1.6
	_burst_col = Color("ffdc6a")
	_burst_dur = 1.4
	_burst_t = 1.4
	_burst_at = size * 0.5
	if _lvl_banner:
		_lvl_banner.text = "LEVEL %d AWAKENED  —  CHOOSE 1 OF 3" % lvl
		_lvl_banner.visible = true
	if _sphere:
		_rot_vel = Vector2(3.6, 0.75)
		var tw := create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_sphere.scale = Vector3.ONE * 1.28
		tw.tween_property(_sphere, ^"scale", Vector3.ONE, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _on_toggle_view() -> void:
	if xp == null or xp.points <= 0:
		wants_close.emit()
		return
	_view_owned = not _view_owned
	_refresh()
	_focus_active_stars()


func _on_draft_hover(idx: int, inside: bool) -> void:
	if idx < 0 or idx >= _draft_ids.size():
		return
	var id: StringName = _draft_ids[idx]
	_hovered = id if inside else &""
	var row: Dictionary = _draft_rows[idx]
	var sb: StyleBoxFlat = row.sb
	var br: StringName = SkillData.get_skill(id).get("branch", &"steel")
	var col: Color = SkillData.branch_info(br).get("color", GameTheme.RUNE)
	sb.bg_color = Color(col, 0.16 if inside else 0.07)
	sb.border_color = Color(GameTheme.TORCH if inside else col, 0.9 if inside else 0.45)
	if inside and _stars.has(id):
		_rotate_to_dir(_stars[id].dir)


func _choose_draft(idx: int) -> void:
	if idx < 0 or idx >= _draft_ids.size() or xp == null:
		return
	var id: StringName = _draft_ids[idx]
	if not xp.learn(id):
		return
	Sfx.play(&"ui_praise", -1.0, 1.15)
	Sfx.play(&"unlock", -2.0, 1.4)
	var def := SkillData.get_skill(id)
	var info := SkillData.branch_info(def.get("branch", &"steel"))
	_burst_col = info.get("color", GameTheme.TORCH)
	_burst_dur = 0.95
	_burst_t = 0.95
	_burst_at = size * 0.5
	if _sphere:
		var tw := create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_sphere.scale = Vector3.ONE * 1.2
		tw.tween_property(_sphere, ^"scale", Vector3.ONE, 0.38).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if player and player.has_method(&"kick_fov"):
		player.kick_fov(6.0)
	if player and player.get(&"_shake") != null:
		player._shake = maxf(float(player._shake), 0.35)
	# Auto-bind active skills into first open quick slot (or slot 4) and tell player how to trigger
	if SkillData.is_active(id) and player and player.get(&"quick") != null:
		var q: Array = player.quick
		var bound_slot := q.find(id)
		if bound_slot < 0:
			for slot in 4:
				if slot < q.size() and q[slot] == &"":
					bound_slot = slot
					break
			if bound_slot < 0:
				bound_slot = 3
			_bind_skill_to_slot(id, bound_slot)
		if player.has_signal(&"said"):
			player.said.emit("%s bound to [%d] (or Tab)" % [String(def.name), bound_slot + 1])
	_selected = id
	if xp.points > 0:
		_roll_draft()
		_view_owned = false
	else:
		_draft_ids.clear()
		_view_owned = true
		if _lvl_banner:
			_lvl_banner.visible = false
	_refresh()
	_focus_active_stars()


func _bind_skill_to_slot(id: StringName, slot: int) -> void:
	if xp == null or xp.rank(id) <= 0 or not SkillData.is_active(id):
		return
	if player and SkillData.is_active(id):
		player.said.emit("New ability in TAB -> Actions (press 1-4 over it to bind).")
	quick_bound.emit(slot, id)
	_refresh()


func _draw() -> void:
	if _lvl_flash_t > 0.0:
		var fk := clampf(_lvl_flash_t / 1.6, 0.0, 1.0)
		draw_circle(size * 0.5, 515.0 * (1.0 - fk * 0.15), Color(1.0, 0.85, 0.35, fk * 0.22))
	if _burst_t <= 0.0:
		return
	var dur := maxf(_burst_dur, 0.1)
	var k := 1.0 - _burst_t / dur
	var a := clampf(1.0 - k, 0.0, 1.0)
	var span := 480.0 if dur > 1.0 else 340.0
	var r1 := 36.0 + k * span
	var r2 := 16.0 + k * (span * 0.65)
	draw_arc(_burst_at, r1, 0.0, TAU, 56, Color(_burst_col, a * 0.9), 6.0 * a + 1.5, true)
	draw_arc(_burst_at, r2, 0.0, TAU, 44, Color(GameTheme.TORCH, a * 0.95), 4.0 * a + 1.0, true)
	var rays := 24 if dur > 1.0 else 16
	for i in rays:
		var ang := TAU * float(i) / float(rays) + k * 0.85
		var d0 := Vector2.from_angle(ang) * (r2 * 0.4)
		var d1 := Vector2.from_angle(ang) * (r1 * 1.1)
		draw_line(_burst_at + d0, _burst_at + d1, Color(GameTheme.RUNE, a * 0.78), 2.8, true)


func _refresh() -> void:
	if not _built:
		return
	var lvl := xp.level if xp else 1
	var cur_xp := xp.xp if xp else 0
	var need_xp := XpSystem.xp_to_next(lvl)
	var pts := xp.points if xp else 0
	var owned_count := xp.ranks.size() if xp else 0
	var has_pts := pts > 0

	if not has_pts:
		_view_owned = true
	elif _draft_ids.is_empty():
		_roll_draft()

	var draft_active := not _view_owned and not _draft_ids.is_empty()
	_title_lbl.text = "CHOOSE A MEMORY" if draft_active else "LEARNED MEMORIES"
	_status_lbl.text = "Level %d   •   Recall %d / %d   •   %d %s" % [
		lvl, cur_xp, need_xp, pts, "Point" if pts == 1 else "Points"
	]
	_status_lbl.modulate = GameTheme.TORCH if has_pts else GameTheme.RUNE

	_toggle_btn.visible = has_pts
	if has_pts:
		var tk := ("[%s]" % Options.btn_short(&"top")) if Options.using_controller() else "[Tab]"
		_toggle_btn.text = ("← Back to 3 Choices %s" % tk) if _view_owned else ("Owned Memories (%d) %s" % [owned_count, tk])

	_draft_box.visible = draft_active
	_owned_scroll.visible = not draft_active
	_done_btn.visible = not draft_active

	if draft_active:
		for i in 3:
			var row: Dictionary = _draft_rows[i]
			var panel: PanelContainer = row.panel
			if i >= _draft_ids.size():
				panel.visible = false
				continue
			panel.visible = true
			var id: StringName = _draft_ids[i]
			var def := SkillData.get_skill(id)
			var info := SkillData.branch_info(def.branch)
			var col: Color = info.get("color", GameTheme.RUNE)
			var cur_r := xp.rank(id) if xp else 0
			var max_r := int(def.ranks)
			var act_tag := "Active" if SkillData.is_active(id) else ("Capstone" if bool(def.capstone) else "Passive")

			var name_lbl: Label = row.name
			name_lbl.text = String(def.name)
			name_lbl.add_theme_color_override(&"font_color", GameTheme.TORCH if id == _selected else Color.WHITE)

			var tag_lbl: Label = row.tag
			tag_lbl.text = "%s • %s (%d/%d)" % [info.title, act_tag, cur_r + 1, max_r]
			tag_lbl.add_theme_color_override(&"font_color", col)

			var desc_lbl: Label = row.desc
			desc_lbl.text = String(def.desc)

			var sb: StyleBoxFlat = row.sb
			sb.bg_color = Color(col, 0.08)
			sb.border_color = Color(col, 0.55)
		if Options.using_controller():
			_hint_lbl.text = "Left / right to pick a memory  •  %s to awaken  •  %s owned memories" % [Options.btn_short(&"confirm"), Options.btn_short(&"top")]
		else:
			_hint_lbl.text = "Click a choice, or arrows then Enter, or press 1–3 to awaken"
		if _pad_draft >= _draft_ids.size():
			_pad_draft = -1
		if _pad_draft >= 0:
			_on_draft_hover(_pad_draft, true)
	else:
		_rebuild_owned_list()
		_hint_lbl.text = Options.adapt_text("Your awakened memories  •  K / Esc to close")


func _rebuild_owned_list() -> void:
	for child: Node in _owned_box.get_children():
		child.queue_free()
	if xp == null or xp.ranks.is_empty():
		var empty := GameTheme.label("No memories awakened yet.\nFight monsters to earn your first upgrade.", &"Body24", true)
		empty.add_theme_color_override(&"font_color", Color(GameTheme.RUNE, 0.8))
		_owned_box.add_child(empty)
		return

	var q: Array = player.quick if (player and player.get(&"quick") != null) else []
	for id: StringName in xp.ranks:
		var r := int(xp.ranks[id])
		if r <= 0:
			continue
		var def := SkillData.get_skill(id)
		if def.is_empty():
			continue
		var info := SkillData.branch_info(def.get("branch", &"steel"))
		var col: Color = info.get("color", GameTheme.RUNE)

		var entry := VBoxContainer.new()
		entry.add_theme_constant_override(&"separation", 2)

		var head := HBoxContainer.new()
		head.add_theme_constant_override(&"separation", 8)
		var nm := GameTheme.label(String(def.name), &"Bold")
		nm.add_theme_color_override(&"font_color", GameTheme.TORCH)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(nm)

		var meta := GameTheme.label("%s  Rank %d/%d" % [info.title, r, int(def.ranks)], &"Small")
		meta.add_theme_color_override(&"font_color", col)
		head.add_child(meta)
		entry.add_child(head)

		var desc := GameTheme.label(String(def.desc), &"Small", true)
		entry.add_child(desc)

		if SkillData.is_active(id):
			var bind_row := HBoxContainer.new()
			bind_row.add_theme_constant_override(&"separation", 6)
			bind_row.add_child(GameTheme.label("Slot:", &"Small"))
			for slot in 4:
				var sb := Button.new()
				sb.text = str(slot + 1)
				sb.focus_mode = Control.FOCUS_NONE
				sb.custom_minimum_size = Vector2(40, 32)
				var bound: bool = slot < q.size() and q[slot] == id
				sb.modulate = GameTheme.TORCH if bound else Color.WHITE
				sb.pressed.connect(_bind_skill_to_slot.bind(id, slot))
				bind_row.add_child(sb)
			entry.add_child(bind_row)

		_owned_box.add_child(entry)
