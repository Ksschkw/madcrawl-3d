class_name CaveMesher
extends RefCounted
## Sculpts DungeonMap's column field into one continuous rock surface: a 3D density
## (positive = rock) with bulges, ledges and rounded joins, meshed with surface nets and
## cut into chunks. Light from glowing things is baked into the vertices, so a cave can
## hold hundreds of coloured glows without a single real light.

const Y0 := -2.0
const CHUNK_V := 14                  ## voxels along a chunk side

var map: DungeonMap
var nx := 0
var ny := 0
var field := PackedFloat32Array()
## per column: the first and last voxel that is not flat solid rock. Everything outside is 2.0,
## so the surface can only pass through here: the meshing walks nothing else.
var _lo := PackedInt32Array()
var _hi := PackedInt32Array()
var breathe := Callable()   ## set to let a frame through between the heavy loops
var _n := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()


func setup(m: DungeonMap) -> void:
	map = m
	nx = m.nc
	ny = int((25.0 - Y0) / DungeonMap.VOX) + 1
	_n.seed = m.rng.seed + 1
	_n.frequency = 0.21
	_n.fractal_octaves = 3
	_n2.seed = m.rng.seed + 2
	_n2.frequency = 0.5
	_n2.fractal_octaves = 2
	_fill()


func _smax(a: float, b: float, k: float) -> float:
	var t := clampf(0.5 + 0.5 * (a - b) / k, 0.0, 1.0)
	return lerpf(b, a, t) + k * t * (1.0 - t)


func _fill() -> void:
	var V := DungeonMap.VOX
	field.resize(nx * ny * nx)
	field.fill(2.0)
	_lo.resize(nx * nx)
	_hi.resize(nx * nx)
	for iz in nx:
		for ix in nx:
			var c := iz * nx + ix
			var wall: float = map.sdf[c]
			# far inside rock: the whole column stays solid
			if wall > 3.0:
				_lo[c] = ny
				_hi[c] = -1
				continue
			var fy: float = map.floor_f[c]
			var cy: float = map.ceil_f[c]
			var rg: float = map.rough[c]
			var y0i := clampi(ceili((fy - 1.2 - Y0) / V), 0, ny)
			var y1i := clampi(floori((cy + 2.5 - Y0) / V), -1, ny - 1)
			_lo[c] = y0i
			_hi[c] = y1i
			var x := ix * V
			var z := iz * V
			var ledge_at := _n.get_noise_2d(x * 0.6, z * 0.6) * 5.0
			var ground_n := _n2.get_noise_3d(x * 1.6, 0.0, z * 1.6) * 0.07 * rg
			var rule := map.sdf[c] + 0.15
			for iy in range(y0i, y1i + 1):
				var y := Y0 + iy * V
				var d := wall
				var up := clampf((y - fy) / 2.2, 0.0, 1.0)   # keep the walking floor honest
				if wall > -3.5:
					var bulge := _n.get_noise_3d(x, y * 1.4, z) * 2.3 + _n2.get_noise_3d(x, y * 2.2, z) * 0.55
					var ledge := sin(y * 3.4 + ledge_at) * 0.17
					# walls lean in overhead, like water cut them
					var lean := smoothstep(0.45, 1.0, (y - fy) / maxf(cy - fy, 1.0)) * 0.9
					d += (bulge * up + ledge + lean * up) * rg
				var roof := y - cy
				if roof > -2.5:
					roof += (_n.get_noise_3d(x * 1.5, y, z * 1.5) * 1.8 + absf(_n2.get_noise_3d(x, y, z)) * 0.9) * rg
				var ground := fy - y + ground_n
				var s := _smax(d, ground, 0.25 + 0.55 * rg)
				s = _smax(s, roof, 0.25 + 1.2 * rg)
				# whatever the rock does, a walker's body always fits where the rules say floor
				field[c * ny + iy] = minf(s, maxf(maxf(rule, fy + 0.14 - y), y - fy - 3.2))


## Density at any world point (positive = rock).
func density(p: Vector3) -> float:
	var V := DungeonMap.VOX
	var gx := clampf(p.x / V, 0.0, nx - 1.001)
	var gy := clampf((p.y - Y0) / V, 0.0, ny - 1.001)
	var gz := clampf(p.z / V, 0.0, nx - 1.001)
	var ix := int(gx)
	var iy := int(gy)
	var iz := int(gz)
	var fx := gx - ix
	var fy := gy - iy
	var fz := gz - iz
	var i := (iz * nx + ix) * ny + iy
	var dx := ny
	var dz := nx * ny
	var a := lerpf(lerpf(field[i], field[i + dx], fx), lerpf(field[i + dz], field[i + dz + dx], fx), fz)
	var b := lerpf(lerpf(field[i + 1], field[i + dx + 1], fx), lerpf(field[i + dz + 1], field[i + dz + dx + 1], fx), fz)
	return lerpf(a, b, fy)


## Walks from `from` along `dir` until rock; returns the hit, or Vector3.INF.
func ray(from: Vector3, dir: Vector3, max_len := 14.0) -> Vector3:
	var t := 0.0
	var prev := from
	while t < max_len:
		t += 0.25
		var p := from + dir * t
		if density(p) > 0.0:
			var lo := prev
			var hi := p
			for k in 4:
				var mid := (lo + hi) * 0.5
				if density(mid) > 0.0:
					hi = mid
				else:
					lo = mid
			return lo
		prev = p
	return Vector3.INF


## Direction out of the rock at a surface point.
func normal_at(p: Vector3) -> Vector3:
	var e := 0.35
	var g := Vector3(
		density(p + Vector3(e, 0, 0)) - density(p - Vector3(e, 0, 0)),
		density(p + Vector3(0, e, 0)) - density(p - Vector3(0, e, 0)),
		density(p + Vector3(0, 0, e)) - density(p - Vector3(0, 0, e)))
	return -g.normalized() if g.length_squared() > 0.000001 else Vector3.UP


# --- surface nets --------------------------------------------------------------

## Returns {Vector2i chunk: {mesh: ArrayMesh, faces: PackedVector3Array}}.
## `glows` is an array of {pos, color, radius, power}.
func build(glows: Array) -> Dictionary:
	var V := DungeonMap.VOX
	var cx := nx - 1
	var cy := ny - 1
	var vert_of := PackedInt32Array()
	vert_of.resize(cx * cy * cx)
	vert_of.fill(-1)
	var verts := PackedVector3Array()
	var corner := [0, ny, nx * ny, nx * ny + ny, 1, ny + 1, nx * ny + 1, nx * ny + ny + 1]
	var corner_p := [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1)]
	var edges := [0, 1, 2, 3, 4, 5, 6, 7, 0, 2, 1, 3, 4, 6, 5, 7, 0, 4, 1, 5, 2, 6, 3, 7]
	var v := PackedFloat32Array()
	v.resize(8)
	# one vertex in every cube the surface passes through
	for z in cx:
		if breathe.is_valid() and z % 24 == 0:
			await breathe.call(0.4 * z / cx)
		for x in cx:
			var c0 := z * nx + x
			var from := mini(mini(_lo[c0], _lo[c0 + 1]), mini(_lo[c0 + nx], _lo[c0 + nx + 1]))
			var to := maxi(maxi(_hi[c0], _hi[c0 + 1]), maxi(_hi[c0 + nx], _hi[c0 + nx + 1]))
			for y in range(maxi(0, from - 1), mini(cy, to + 1)):
				var base := c0 * ny + y
				var mask := 0
				for k in 8:
					v[k] = field[base + corner[k]]
					if v[k] > 0.0:
						mask |= 1 << k
				if mask == 0 or mask == 255:
					continue
				var sum := Vector3.ZERO
				var n := 0
				for e in 12:
					var a: int = edges[e * 2]
					var b: int = edges[e * 2 + 1]
					if (v[a] > 0.0) != (v[b] > 0.0):
						var t := v[a] / (v[a] - v[b])
						sum += (corner_p[a] as Vector3).lerp(corner_p[b], t)
						n += 1
				vert_of[(z * cx + x) * cy + y] = verts.size()
				verts.append((Vector3(x, y, z) + sum / n) * V + Vector3(0, Y0, 0))
	# per-vertex normal, colour and baked light
	var buckets := {}
	for g: Dictionary in glows:
		var r: float = g.radius
		var p: Vector3 = g.pos
		for bz in range(floori((p.z - r) / 4.0), floori((p.z + r) / 4.0) + 1):
			for bx in range(floori((p.x - r) / 4.0), floori((p.x + r) / 4.0) + 1):
				var key := Vector2i(bx, bz)
				if not buckets.has(key):
					buckets[key] = []
				buckets[key].append(g)
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	normals.resize(verts.size())
	colors.resize(verts.size())
	uv.resize(verts.size())
	uv2.resize(verts.size())
	for i in verts.size():
		if breathe.is_valid() and i % 3500 == 0:
			await breathe.call(0.4 + 0.35 * i / verts.size())
		var p := verts[i]
		var nrm := normal_at(p)
		var gx := clampi(roundi(p.x / V), 0, nx - 1)
		var gz := clampi(roundi(p.z / V), 0, nx - 1)
		var c := gz * nx + gx
		# the foot of a wall tucks under its own bulge and would face the floor, where no
		# lamp can reach it (lights are worked out per vertex): tip it up to face the room
		if p.y < map.floor_f[c] + 1.6 and nrm.y < 0.2 and nrm.y > -0.85:
			nrm = Vector3(nrm.x, 0.2, nrm.z).normalized()
		normals[i] = nrm
		var col: Color = map.tint[c]
		col.a = map.rough[c]
		colors[i] = col
		# open air a little way out means an exposed face; rock means a crevice
		var ao := clampf(0.55 - density(p + nrm * 0.9) * 0.9, 0.28, 1.0)
		var lit := Vector3.ZERO
		for g: Dictionary in buckets.get(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)), []):
			var to: Vector3 = g.pos - p
			var dist := to.length()
			if dist >= g.radius:
				continue
			var fall: float = 1.0 - dist / g.radius
			var face := 0.3 + 0.7 * maxf(0.0, nrm.dot(to / maxf(dist, 0.001)))
			var gc: Color = g.color
			lit += Vector3(gc.r, gc.g, gc.b) * (fall * fall * face * g.power)
		uv[i] = Vector2(lit.x, lit.y)
		uv2[i] = Vector2(lit.z, ao)
	# a quad across every grid edge that crosses the surface
	var chunks := {}
	var strides := [ny, 1, nx * ny]
	var axis := [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)]
	for z in range(1, cx):
		if breathe.is_valid() and z % 30 == 0:
			await breathe.call(0.75 + 0.25 * z / cx)
		for x in range(1, cx):
			var c0 := z * nx + x
			var from := mini(mini(_lo[c0], _lo[c0 + 1]), _lo[c0 + nx])
			var to := maxi(maxi(_hi[c0], _hi[c0 + 1]), _hi[c0 + nx])
			for y in range(maxi(1, from - 1), mini(cy, to + 2)):
				var base := c0 * ny + y
				var here := field[base] > 0.0
				for a in 3:
					if (field[base + strides[a]] > 0.0) == here:
						continue
					var u: Vector3i = axis[(a + 1) % 3]
					var w2: Vector3i = axis[(a + 2) % 3]
					var p := Vector3i(x, y, z)
					var quad := [p - u - w2, p - w2, p, p - u]
					var ids := PackedInt32Array()
					for q: Vector3i in quad:
						var id := vert_of[(q.z * cx + q.x) * cy + q.y]
						if id < 0:
							break
						ids.append(id)
					if ids.size() < 4:
						continue
					var key := Vector2i(x / CHUNK_V, z / CHUNK_V)
					if not chunks.has(key):
						chunks[key] = PackedInt32Array()
					var list: PackedInt32Array = chunks[key]
					for tri in [[0, 1, 2], [0, 2, 3]]:
						var i0 := ids[tri[0]]
						var i1 := ids[tri[1]]
						var i2 := ids[tri[2]]
						# Godot's front faces are clockwise: flip if wound the other way
						var face := (verts[i1] - verts[i0]).cross(verts[i2] - verts[i0])
						if face.dot(normals[i0] + normals[i1] + normals[i2]) > 0.0:
							var t := i1
							i1 = i2
							i2 = t
						list.append(i0)
						list.append(i1)
						list.append(i2)
					chunks[key] = list
	var out := {}
	for key: Vector2i in chunks:
		var list: PackedInt32Array = chunks[key]
		var remap := {}
		var cv := PackedVector3Array()
		var cn := PackedVector3Array()
		var cc := PackedColorArray()
		var cu := PackedVector2Array()
		var cu2 := PackedVector2Array()
		var ci := PackedInt32Array()
		var faces := PackedVector3Array()
		for id in list:
			if not remap.has(id):
				remap[id] = cv.size()
				cv.append(verts[id])
				cn.append(normals[id])
				cc.append(colors[id])
				cu.append(uv[id])
				cu2.append(uv2[id])
			ci.append(remap[id])
			faces.append(verts[id])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = cv
		arrays[Mesh.ARRAY_NORMAL] = cn
		arrays[Mesh.ARRAY_COLOR] = cc
		arrays[Mesh.ARRAY_TEX_UV] = cu
		arrays[Mesh.ARRAY_TEX_UV2] = cu2
		arrays[Mesh.ARRAY_INDEX] = ci
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out[key] = {"mesh": mesh, "faces": faces}
	return out
