extends SceneTree
## Bakes the chunk caches the game bursts at runtime (res://stm_cache/), in the layout
## Smash The Mesh loads: root > RigidBody3D > CollisionShape3D > MeshInstance3D.
##   godot --headless --path . --script res://tools/build_smash.gd
## Copied from beast-gen's tools/build_smash.gd (Smash The Mesh by cloudofoz, MIT).
## Every piece is a SOLID lump cut from a closed shape by Voronoi planes, so a smashed
## pillar leaves real slabs with thickness, not paper. Shapes are baked at unit size and
## scaled when they burst.

const OUT := "res://stm_cache/%s.scn"
const EPS := 1e-5


func _initialize() -> void:
	await process_frame
	var skin := _plain(Color.WHITE)
	var inner := _plain(Color(0.78, 0.74, 0.7))
	# pillar: 3 m tall, 0.5 m radius. Cells are stretched across, so it falls as drums and slabs
	_bake("pillar", _drum(0.5, 0.55, 3.0, 9), 16, Vector3(1.0, 0.55, 1.0), 0.05, skin, inner, 21)
	# crate: a closed box that comes apart in boards
	_bake("crate", _box(Vector3(1.0, 1.0, 1.0)), 14, Vector3(1.0, 0.42, 1.0), 0.0, skin, _plain(Color(0.86, 0.66, 0.42)), 11)
	# barrel: staves
	_bake("barrel", _drum(0.42, 0.42, 0.9, 10), 12, Vector3(0.5, 1.0, 0.5), 0.0, skin, _plain(Color(0.8, 0.62, 0.4)), 12)
	# urn / pot: shards
	_bake("urn", _drum(0.3, 0.42, 0.8, 8), 12, Vector3.ONE, 0.03, skin, inner, 13)
	# statue / boulder: lumps
	_bake("rock", _drum(0.7, 0.85, 1.6, 8), 20, Vector3.ONE, 0.08, skin, _plain(Color(0.5, 0.47, 0.44)), 5)
	quit()


func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.vertex_color_use_as_albedo = true        # each face its own shade (see _bake)
	return m


## The mean colour of a mesh's texture, `fallback` without one.
func _average(mesh: Mesh, fallback: Color) -> Color:
	var m := mesh.surface_get_material(0) as BaseMaterial3D
	if m == null or m.albedo_texture == null:
		return m.albedo_color if m else fallback
	var img := m.albedo_texture.get_image()
	if img == null:
		return fallback
	if img.is_compressed():
		img.decompress()
	var sum := Vector3.ZERO
	var n := 0
	for y in range(0, img.get_height(), 8):
		for x in range(0, img.get_width(), 8):
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and c.v > 0.04:           # skip the empty parts of the atlas
				sum += Vector3(c.r, c.g, c.b)
				n += 1
	return Color(sum.x / n, sum.y / n, sum.z / n) * m.albedo_color if n > 0 else fallback


# ---------------------------------------------------------------- outer shapes
# A shape is a list of planes facing outward; the solid is behind all of them.

func _box(s: Vector3) -> Array[Plane]:
	var out: Array[Plane] = []
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			out.append(Plane(n, s[axis] * 0.5))
	return out


func _drum(top: float, bottom: float, height: float, sides: int) -> Array[Plane]:
	var out: Array[Plane] = [Plane(Vector3.UP, height * 0.5), Plane(Vector3.DOWN, height * 0.5)]
	for i in sides:
		var a := TAU * i / sides
		var dir := Vector3(cos(a), 0.0, sin(a))
		# the flank leans from `bottom` at the foot to `top` at the rim
		var n := (dir * height + Vector3.UP * (bottom - top)).normalized()
		out.append(Plane(n, n.dot(dir * (top + bottom) * 0.5)))
	return out


## The mesh's outline as 26 planes pushed in to touch its furthest vertex.
func _hull_planes(mesh: Mesh) -> Array[Plane]:
	var verts := PackedVector3Array()
	for s in mesh.get_surface_count():
		verts.append_array(mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	var out: Array[Plane] = []
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				if x == 0 and y == 0 and z == 0:
					continue
				var n := Vector3(x, y, z).normalized()
				var far := -INF
				for v in verts:
					far = maxf(far, n.dot(v))
				out.append(Plane(n, far))
	return out


# ---------------------------------------------------------------- cells

## Faces of a convex solid: [polygon (Vector3 loop), is it part of the outer skin].
func _solid(planes: Array[Plane], reach: float) -> Array:
	var faces := []
	for side in _box(Vector3.ONE * reach * 2.0):
		var u := side.normal.cross(Vector3.UP if absf(side.normal.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := side.normal.cross(u)
		var c := side.normal * side.d
		faces.append([PackedVector3Array([c + (u + v) * reach, c + (-u + v) * reach,
			c + (-u - v) * reach, c + (u - v) * reach]), false])
	for p in planes:
		faces = _clip(faces, p, true)
	return faces


## Cuts away what is in front of `p` and closes the wound with a new face.
func _clip(faces: Array, p: Plane, outer: bool) -> Array:
	var out := []
	var rim: Array[Vector3] = []
	for f: Array in faces:
		var poly: PackedVector3Array = f[0]
		var kept := PackedVector3Array()
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			var da := p.distance_to(a)
			var db := p.distance_to(b)
			if da <= EPS:
				kept.append(a)
				if da >= -EPS:
					rim.append(a)
			if (da < -EPS and db > EPS) or (da > EPS and db < -EPS):
				var hit := a.lerp(b, da / (da - db))
				kept.append(hit)
				rim.append(hit)
		if kept.size() >= 3:
			out.append([kept, f[1]])
	var loop: Array[Vector3] = []
	for v in rim:
		if loop.all(func(w: Vector3) -> bool: return w.distance_to(v) > 1e-3):
			loop.append(v)
	if loop.size() >= 3:
		var mid := Vector3.ZERO
		for v in loop:
			mid += v / loop.size()
		var u := (loop[0] - mid).normalized()
		var w := p.normal.cross(u)
		loop.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return atan2((a - mid).dot(w), (a - mid).dot(u)) < atan2((b - mid).dot(w), (b - mid).dot(u)))
		out.append([PackedVector3Array(loop), outer])
	return out


## Breaks a face's middle or a corner out or in a little, so a cut reads as stone and
## not glass.
func _rough_point(v: Vector3, amount: float, rng: RandomNumberGenerator) -> Vector3:
	return v + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * amount


## Index of corner `v` in `corners`, added if new: each is moved once, so faces that
## share a corner stay joined.
func _corner(v: Vector3, corners: Array[Vector3]) -> int:
	for i in corners.size():
		if corners[i].distance_to(v) < 0.004:
			return i
	corners.append(v)
	return corners.size() - 1


## A face's loop with every corner that lies along one of its edges put into it, so the
## faces either side of an edge bend it at the same points (no cracks).
func _stitched(poly: PackedVector3Array, corners: Array[Vector3]) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		out.append(a)
		var along := b - a
		if along.length_squared() < 1e-8:
			continue
		var between := []
		for c in corners:
			var t := (c - a).dot(along) / along.length_squared()
			if c.distance_to(a) > 0.004 and c.distance_to(b) > 0.004 and t > 0.0 and t < 1.0 					and c.distance_to(a + along * t) < 0.004:
				between.append([t, c])
		between.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		for x: Array in between:
			out.append(x[1])
	return out


func _bake(cache: String, shape: Array[Plane], count: int, stretch: Vector3, rough: float,
		skin: Material, inner: Material, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var reach := 0.0
	for p in shape:
		reach = maxf(reach, absf(p.d))
	reach *= 2.0
	var whole := _solid(shape, reach)
	var box := AABB(whole[0][0][0], Vector3.ZERO)
	for f: Array in whole:
		for v: Vector3 in f[0]:
			box = box.expand(v)
	# seeds spread through the solid, none crowding another
	var seeds: Array[Vector3] = []
	var apart := pow(box.get_volume() / count, 1.0 / 3.0) * 0.75
	var tries := 0
	while seeds.size() < count and tries < 4000:
		tries += 1
		if tries % 400 == 0:
			apart *= 0.85
		var q := box.position + box.size * Vector3(rng.randf(), rng.randf(), rng.randf())
		if shape.any(func(p: Plane) -> bool: return p.distance_to(q) > -box.size.length() * 0.04):
			continue
		if seeds.all(func(s: Vector3) -> bool: return ((s - q) / stretch).length() > apart):
			seeds.append(q)

	var parent := Node3D.new()
	parent.name = "STMChunks"
	var made := 0
	var fill := 0.0
	var big := 0.0
	var total := 0.0
	for i in seeds.size():
		var cell := whole
		for j in seeds.size():
			if i == j:
				continue
			# distances are measured in stretched space: that squashes the cells
			var d := (seeds[j] - seeds[i]) / (stretch * stretch)
			var mid := (seeds[i] + seeds[j]) * 0.5
			cell = _clip(cell, Plane(d.normalized(), d.normalized().dot(mid)), false)
			if cell.is_empty():
				break
		if cell.size() < 4:
			continue
		var centre := Vector3.ZERO
		var points := 0
		for f: Array in cell:
			for v: Vector3 in f[0]:
				centre += v
				points += 1
		centre /= points
		var corners: Array[Vector3] = []
		var moved: Array[Vector3] = []
		for f: Array in cell:
			for v: Vector3 in f[0]:
				if _corner(v, corners) == moved.size():
					moved.append(_rough_point(v, rough * 0.6, rng))
		var mesh := ArrayMesh.new()
		var volume := 0.0
		for outer: bool in [true, false]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var tris := 0
			for f: Array in cell:
				if f[1] != outer:
					continue
				var poly := _stitched(f[0], corners)
				var hub := Vector3.ZERO
				for v in poly:
					hub += v / poly.size()
				# one winding for the whole face, read off the flat polygon: Godot's front
				# is clockwise seen from outside, so a loop running the other way is turned
				var turn := Vector3.ZERO
				for e in poly.size():
					turn += (poly[e] - hub).cross(poly[(e + 1) % poly.size()] - hub)
				var flip := turn.dot(hub - centre) > 0.0
				hub = _rough_point(hub, rough, rng)
				var shade := rng.randf_range(0.82, 1.12)
				for e in poly.size():
					var a := moved[_corner(poly[e], corners)]
					var b := moved[_corner(poly[(e + 1) % poly.size()], corners)]
					if flip:
						var swap := a
						a = b
						b = swap
					var n := (b - hub).cross(a - hub)
					if a.is_equal_approx(b):
						continue
					volume += absf((hub - centre).dot((a - centre).cross(b - centre))) / 6.0
					for v: Vector3 in [hub, a, b]:
						st.set_normal(n.normalized())
						st.set_color(Color(shade, shade, shade))
						st.add_vertex(v)
					tris += 1
			if tris > 0:
				st.commit(mesh)
				mesh.surface_set_material(mesh.get_surface_count() - 1, skin if outer else inner)
		if volume < box.get_volume() * 0.004:
			continue                       # slivers
		var rb := RigidBody3D.new()
		var cs := CollisionShape3D.new()
		var mi := MeshInstance3D.new()
		var bb := mesh.get_aabb()
		var bs := BoxShape3D.new()
		bs.size = bb.size * 0.85
		cs.shape = bs
		cs.position = bb.get_center()
		mi.mesh = mesh
		mi.position = -bb.get_center()
		parent.add_child(rb)
		rb.add_child(cs)
		cs.add_child(mi)
		for n: Node in [rb, cs, mi]:
			n.owner = parent
		made += 1
		fill += volume / maxf(bb.get_volume(), 1e-6)
		big = maxf(big, bb.get_longest_axis_size())
		total += volume
	var scene := PackedScene.new()
	scene.pack(parent)
	var err := ResourceSaver.save(scene, OUT % cache, ResourceSaver.FLAG_COMPRESS)
	var span := box.get_longest_axis_size()
	print("[smash] %s: %d solid chunks, fill %.2f, longest %.0f%% of the whole, volume %.2f of the box (%s)" % [cache, made,
		fill / maxf(made, 1), big / span * 100.0, total / box.get_volume(), error_string(err)])
	parent.free()
