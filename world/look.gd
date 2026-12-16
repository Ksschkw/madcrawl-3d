class_name Look
## Shared materials, so every brown barrel uses the same one (cheaper draws), plus the ink
## outline that makes things read as cartoon characters in a dark place.

const TOON := preload("res://shaders/toon_prop.gdshader")
const INK := preload("res://shaders/ink_outline.gdshader")
const FLAME := preload("res://shaders/flame.gdshader")

static var _toons := {}
static var _inks := {}
static var _flame: ShaderMaterial


static func toon(c: Color, glow := 0.0) -> ShaderMaterial:
	var key := "%s|%.2f" % [c.to_html(false), glow]
	if not _toons.has(key):
		var m := ShaderMaterial.new()
		m.shader = TOON
		m.set_shader_parameter(&"color", Vector3(c.r, c.g, c.b))
		m.set_shader_parameter(&"glow", glow)
		_toons[key] = m
	return _toons[key]


static func ink(width := 0.012) -> ShaderMaterial:
	var key := snappedf(width, 0.001)
	if not _inks.has(key):
		var m := ShaderMaterial.new()
		m.shader = INK
		m.set_shader_parameter(&"width", width)
		_inks[key] = m
	return _inks[key]


static func flame() -> ShaderMaterial:
	if _flame == null:
		_flame = ShaderMaterial.new()
		_flame.shader = FLAME
	return _flame


const ICE := preload("res://shaders/ice.gdshader")
static var _iced := {}
static var _coats := {}       ## the overlay underneath -> ice with that as its next pass


## Ices over every mesh under `root`, or thaws it again. The ink line stays.
static func chill(root: Node, on: bool) -> void:
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh is QuadMesh:
			continue
		if on and not mi.has_meta(&"thawed"):
			var under := mi.material_overlay
			if not _iced.has(under):
				var m := ShaderMaterial.new()
				m.shader = ICE
				m.next_pass = under
				_iced[under] = m
			mi.set_meta(&"thawed", [under])
			mi.material_overlay = _iced[under]
		elif not on and mi.has_meta(&"thawed"):
			mi.material_overlay = (mi.get_meta(&"thawed") as Array)[0]
			mi.remove_meta(&"thawed")


static func coat(root: Node, on: bool, key: StringName, col: Color) -> void:
	if root == null:
		return
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh is QuadMesh:
			continue
		if on and not mi.has_meta(key):
			var under := mi.material_overlay
			var ck := "%s|%d" % [key, under.get_instance_id() if under else 0]
			if not _coats.has(ck):
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color = col
				m.next_pass = under
				_coats[ck] = m
			mi.set_meta(key, [under])
			mi.material_overlay = _coats[ck]
		elif not on and mi.has_meta(key):
			mi.material_overlay = (mi.get_meta(key) as Array)[0]
			mi.remove_meta(key)


## Flames licking up a body `height` tall and `radius` round: hung on the body itself, not over it.
static func ablaze(height: float, radius: float) -> Node3D:
	var root := Node3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.62, 1.0)
	for f: Array in [[0.0, 0.42, 1.0, 1.35], [1.0, 0.24, -0.8, 1.0], [-1.0, 0.62, 0.3, 0.9], [0.2, 0.14, -1.0, 0.8]]:
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = flame()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s := float(f[3]) * clampf(height * 0.85, 0.7, 2.6)
		mi.scale = Vector3.ONE * s
		mi.position = Vector3(float(f[0]) * radius * 0.8, height * float(f[1]) + 0.1 * s, float(f[2]) * radius * 0.8)
		root.add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.light_energy = 1.3
	light.omni_range = 4.0
	light.position = Vector3(0, height * 0.5, 0)
	light.add_to_group(&"flicker")
	root.add_child(light)
	return root


static var _enraged: Dictionary = {}


## A red glaze over a body that has lost its head.
static func rage(root: Node, on: bool) -> void:
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh is QuadMesh or not on:
			continue
		var under := mi.material_overlay
		if not _enraged.has(under):
			var m := ShaderMaterial.new()
			m.shader = ICE
			m.set_shader_parameter(&"core", Color(0.85, 0.08, 0.04))
			m.set_shader_parameter(&"edge_colour", Color(1.0, 0.55, 0.2))
			m.next_pass = under
			_enraged[under] = m
		mi.material_overlay = _enraged[under]


static var text_scale := 1.0    ## world lettering grows when the camera stands back


## Call on every Label3D hung in the world, after giving it its pixel_size.
static func lettering(label: Label3D) -> void:
	label.add_to_group(&"lettering")
	label.set_meta(&"px", label.pixel_size)
	label.pixel_size *= text_scale


static func set_text_scale(tree: SceneTree, s: float) -> void:
	text_scale = s
	for n in tree.get_nodes_in_group(&"lettering"):
		(n as Label3D).pixel_size = float(n.get_meta(&"px")) * s


## Puts the ink line on every mesh under `root`.
static func outline(root: Node, width := 0.012) -> void:
	var m := ink(width)
	if root is GeometryInstance3D:
		(root as GeometryInstance3D).material_overlay = m
	for gi: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if gi is MeshInstance3D:
			(gi as MeshInstance3D).material_overlay = m


const TOON_VC := preload("res://shaders/toon_vc.gdshader")
static var _vc_mat: ShaderMaterial
static var _baked := {}


static func vc_material() -> ShaderMaterial:
	if _vc_mat == null:
		_vc_mat = ShaderMaterial.new()
		_vc_mat.shader = TOON_VC
	return _vc_mat


## Merges every toon part under `root` into one mesh with the colours in its vertices:
## a goblin of fifteen primitives becomes one draw (two with its ink line). Parts with the
## meta "keep" (googly pupils) stay live and are moved up onto `root`. With a `key`, the
## merged mesh is shared by everything baked under that key (every barrel is one mesh).
static func bake(root: Node3D, key := "", ink_width := 0.012) -> MeshInstance3D:
	var parts: Array[MeshInstance3D] = []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.has_meta(&"keep"):
			continue
		var mat := mi.material_override as ShaderMaterial
		if mat == null or mat.shader != TOON:
			continue
		parts.append(mi)
	if parts.is_empty():
		return null
	var mesh: ArrayMesh = _baked.get(key) if key != "" else null
	if mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi in parts:
			var xf := _relative(mi, root)
			var nb := xf.basis.inverse().transposed()
			var mat := mi.material_override as ShaderMaterial
			var c: Vector3 = mat.get_shader_parameter(&"color")
			var glow: float = mat.get_shader_parameter(&"glow")
			var col := Color(c.x, c.y, c.z, 1.0 - clampf(glow / 4.0, 0.0, 0.99))
			var arrays := mi.mesh.surface_get_arrays(0)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				idx.resize(verts.size())
				for i in verts.size():
					idx[i] = i
			for i in idx:
				st.set_color(col)
				st.set_normal((nb * norms[i]).normalized())
				st.add_vertex(xf * verts[i])
		st.index()
		mesh = st.commit()
		if key != "":
			_baked[key] = mesh
	for mi in parts:
		# whatever lives under a baked part (a pupil, a flame, a light) moves up to root
		for child in mi.get_children():
			if child is Node3D:
				var xf := _relative(child, root)
				mi.remove_child(child)
				root.add_child(child)
				(child as Node3D).transform = xf
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	var out := MeshInstance3D.new()
	out.name = "Baked"
	out.mesh = mesh
	out.material_override = vc_material()
	if ink_width > 0.0:
		out.material_overlay = ink(ink_width)
	root.add_child(out)
	return out


static func _relative(node: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n := node
	while n != root and n != null:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## A mesh instance of a primitive in a toon colour, as a child of `parent`.
static func part(parent: Node3D, mesh: Mesh, c: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = toon(c, glow)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## primitives are shared too: same size, same mesh
static var _meshes := {}

static func box(size: Vector3) -> BoxMesh:
	var key := "b%s" % size
	if not _meshes.has(key):
		var b := BoxMesh.new()
		b.size = size
		_meshes[key] = b
	return _meshes[key]


static func ball(r: float, h := -1.0) -> SphereMesh:
	var key := "s%.3f|%.3f" % [r, h]
	if not _meshes.has(key):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0 if h < 0.0 else h
		s.radial_segments = 16
		s.rings = 8
		_meshes[key] = s
	return _meshes[key]


static func cyl(top: float, bottom: float, h: float, sides := 10) -> CylinderMesh:
	var key := "c%.3f|%.3f|%.3f|%d" % [top, bottom, h, sides]
	if not _meshes.has(key):
		var c := CylinderMesh.new()
		c.top_radius = top
		c.bottom_radius = bottom
		c.height = h
		c.radial_segments = sides
		c.rings = 1
		_meshes[key] = c
	return _meshes[key]


static func cone(r: float, h: float) -> CylinderMesh:
	return cyl(0.0, r, h, 8)
