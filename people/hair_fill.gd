extends RefCounted
## Fills the holes in hair and beards: the skin lying under them is tinted the hair's
## colour, so a gap between locks reads as hair and not as bare skin. Which points are
## covered is found by looking straight out from the head into the hair meshes; small
## holes in that cover are then closed over. The face itself is left alone. Remembered
## per head, hair, beard and fit.

const REACH := 0.065             ## how far above the scalp hair still counts as over it, m
const BEARD_REACH := 0.032       ## the same for a beard, which sits closer
const GROW := 4                  ## rings of the head mesh a hole may be closed across

static var _made := {}
static var _average := {}


## `head` and `covers` are [MeshInstance3D, to_head Transform3D] pairs.
static func apply(head: Array, covers: Array, marks: Dictionary, key: String) -> void:
	var mi: MeshInstance3D = head[0]
	if mi.mesh == null or covers.is_empty():
		return
	key = "%d|%s" % [mi.mesh.get_instance_id(), key]
	if not _made.has(key):
		_made[key] = [mi.mesh, _marked(mi.mesh, head[1], covers, marks)]
	var mats: Array[Material] = []
	for s in mi.mesh.get_surface_count():
		mats.append(mi.get_surface_override_material(s))
	mi.mesh = _made[key][1]
	for s in mats.size():
		mi.set_surface_override_material(s, mats[s])


## The painted hair's own mean colour, for when no dye is worn.
static func average(tex: Texture2D) -> Color:
	if tex == null:
		return Color(0.2, 0.15, 0.1)
	if not _average.has(tex):
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		# the Meshy textures carry the whole head, skin and all: the hair is their darker part
		img.resize(32, 32, Image.INTERPOLATE_BILINEAR)
		var px: Array[Color] = []
		for y in 32:
			for x in 32:
				px.append(img.get_pixel(x, y))
		px.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
		var sum := Color(0, 0, 0, 0)
		var n := px.size() * 2 / 5
		for i in n:
			sum += px[i]
		_average[tex] = Color(sum.r / n, sum.g / n, sum.b / n)
	return _average[tex]


static func _marked(source: Mesh, to_head: Transform3D, covers: Array, marks: Dictionary) -> ArrayMesh:
	var shells: Array = []
	for c: Array in covers:
		var m: Mesh = (c[0] as MeshInstance3D).mesh
		shells.append([m.generate_triangle_mesh(), (c[1] as Transform3D).affine_inverse(), c[2]])
	var has_beard := covers.any(func(c: Array) -> bool: return c[2])
	var out := ArrayMesh.new()
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		# points that share a place (UV seams) count as one
		var ids := PackedInt32Array()
		ids.resize(points.size())
		var seen := {}
		for v in points.size():
			var at := Vector3i((points[v] * 5000.0).round())
			ids[v] = seen.get_or_add(at, seen.size())
		var cover := PackedFloat32Array()
		cover.resize(seen.size())
		var face := PackedByteArray()
		face.resize(seen.size())
		for v in points.size():
			var p := to_head * points[v]
			var n := (to_head.basis * normals[v]).normalized()
			for shell: Array in shells:
				var is_beard: bool = shell[2]
				if _bare(p, marks, is_beard):
					continue
				# the neck is never filled from the hair: long hair hides it anyway, and a
				# knot hanging over it would paint a stripe
				if not is_beard and not marks.is_empty() and p.y < (marks.ear as Vector3).y - 0.03:
					continue
				var inv: Transform3D = shell[1]
				var reach := BEARD_REACH if is_beard else REACH
				var hit: Dictionary = (shell[0] as TriangleMesh).intersect_segment(inv * (p - n * 0.006), inv * (p + n * reach))
				if not hit.is_empty():
					# hair lying on the skin covers it fully; hair hanging well clear of it
					# (a knot over the neck) only a little, so no painted patch shows
					var gap := ((shell[1] as Transform3D).affine_inverse() * (hit.position as Vector3)).distance_to(p)
					cover[ids[v]] = maxf(cover[ids[v]], 1.0 - smoothstep(reach * 0.35, reach, gap))
			if has_beard and _sideburn(p, marks):
				cover[ids[v]] = 1.0
			if _bare(p, marks, false) and _bare(p, marks, true):
				face[ids[v]] = 1
		var near: Array[PackedInt32Array] = []
		near.resize(seen.size())
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for t in range(0, index.size(), 3):
			for e in 3:
				var a := ids[index[t + e]]
				var b := ids[index[t + (e + 1) % 3]]
				near[a].append(b)
				near[b].append(a)
		# grow over the holes, shrink back, soften the edge
		for pass_ in GROW * 2 + 1:
			var next := cover.duplicate()
			for i in cover.size():
				if near[i].is_empty() or face[i] == 1:
					continue
				var value := cover[i]
				var sum := 0.0
				for j in near[i]:
					if pass_ < GROW:
						value = maxf(value, cover[j])
					elif pass_ < GROW * 2:
						value = minf(value, cover[j])
					else:
						sum += cover[j]
				next[i] = value if pass_ < GROW * 2 else (value + sum / near[i].size()) * 0.5
			cover = next
		var colours := PackedColorArray()
		colours.resize(points.size())
		for v in points.size():
			colours[v] = Color(cover[ids[v]], 0.0, 0.0)
		arrays[Mesh.ARRAY_COLOR] = colours
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(s, source.surface_get_material(s))
	return out


## The strip in front of the ear that joins a beard to the hairline: the sculpts stop
## short of it and leave bare skin between.
static func _sideburn(p: Vector3, marks: Dictionary) -> bool:
	if marks.is_empty():
		return false
	var ear: Vector3 = marks.ear
	var jaw: Vector3 = marks.jaw
	return absf(p.x) > jaw.x - 0.008 and p.y > jaw.y - 0.005 and p.y < ear.y + 0.022 			and p.z > ear.z - 0.05 and p.z < ear.z - 0.018


## Skin that must stay skin: forehead, eyes, nose and lips; for hair, the whole front of
## the face; for a beard, everything above the nose.
static func _bare(p: Vector3, marks: Dictionary, is_beard: bool) -> bool:
	if marks.is_empty():
		return false
	var brow: Vector3 = marks.brow
	var nose: Vector3 = marks.nose
	var mouth: Vector3 = marks.mouth
	var front := p.z < brow.z + 0.035
	if is_beard:
		if p.y > nose.y + 0.012 and absf(p.x) < (marks.jaw as Vector3).x - 0.004:
			return true
		return front and Vector2(p.x / 0.026, (p.y - mouth.y) / 0.011).length() < 1.0
	return front and p.y < brow.y + 0.038
