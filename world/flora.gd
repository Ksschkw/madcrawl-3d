class_name Flora
extends RefCounted
## What makes each cavern somewhere: giant glowing fungi, crystal sprays, stone teeth,
## hanging roots and glow-worm silk, egg nests and webs, the ribs of something vast, ruined
## columns, hide tents, shafts of light. Geometry is merged per chunk; each glowing thing
## also records a `glows` entry that CaveMesher bakes into the rock around it.

const CHUNK_M := CaveMesher.CHUNK_V * DungeonMap.VOX

const STONE := Color(0.34, 0.30, 0.30)
const BONE := Color(0.72, 0.66, 0.52)
const SILK := Color(0.62, 0.64, 0.70)
const HIDE := Color(0.45, 0.28, 0.17)
const WOOD := Color(0.24, 0.14, 0.08)
const CYAN := Color(0.15, 0.85, 0.95)
const TEAL := Color(0.10, 0.90, 0.60)
const VIOLET := Color(0.62, 0.25, 1.0)
const ROSE := Color(1.0, 0.28, 0.55)
const AMBER := Color(1.0, 0.58, 0.15)
const LIME := Color(0.55, 1.0, 0.20)
const BLUE := Color(0.25, 0.45, 1.0)

var map: DungeonMap
var mesher: CaveMesher
var glows: Array = []
var shafts: Array[Dictionary] = []   ## {pos, height, radius, color}
var fires: Array[Vector3] = []       ## campfires and braziers wanting a real light
var motes: Array[Dictionary] = []    ## {pos, radius, color}
var rng := RandomNumberGenerator.new()
var _chunks := {}                    ## Vector2i -> [verts, normals, colors, uvs]
var _taken: Array[Vector3] = []
## Scenery you cannot walk through: {a, b, radius, sharp}. Sharp things hurt to land on.
var solids: Array[Dictionary] = []


func setup(m: DungeonMap, cm: CaveMesher) -> void:
	map = m
	mesher = cm
	rng.seed = m.rng.seed + 31


# --- raw geometry ----------------------------------------------------------------

func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color, sa := 0.0, sb := 0.0, sc := 0.0, phase := 0.0) -> void:
	var key := Vector2i(floori(a.x / CHUNK_M), floori(a.z / CHUNK_M))
	if not _chunks.has(key):
		_chunks[key] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
	var d: Array = _chunks[key]
	var n := (c - a).cross(b - a).normalized()
	d[0].append_array(PackedVector3Array([a, b, c]))
	d[1].append_array(PackedVector3Array([n, n, n]))
	d[2].append_array(PackedColorArray([col, col, col]))
	d[3].append_array(PackedVector2Array([Vector2(sa, phase), Vector2(sb, phase), Vector2(sc, phase)]))


## A tube through `pts` with a radius at each point. `jag` roughens it.
func tube(pts: PackedVector3Array, radii: PackedFloat32Array, col: Color, sides := 6, sway := 0.0, jag := 0.0, col_end := Color(0, 0, 0, -1)) -> void:
	var rings: Array[PackedVector3Array] = []
	var phase := rng.randf()
	for i in pts.size():
		var dir := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.FORWARD).normalized()
		var other := dir.cross(side)
		var ring := PackedVector3Array()
		for k in sides:
			var a := TAU * k / sides
			var r := radii[i] * (1.0 + rng.randf_range(-jag, jag))
			ring.append(pts[i] + (side * cos(a) + other * sin(a)) * r)
		rings.append(ring)
	for i in pts.size() - 1:
		var f := i / float(pts.size() - 1)
		var c := col if col_end.a < 0.0 else col.lerp(col_end, f)
		var s0 := sway * f * f
		var g := (i + 1) / float(pts.size() - 1)
		var s1 := sway * g * g
		for k in sides:
			var j := (k + 1) % sides
			_tri(rings[i][k], rings[i][j], rings[i + 1][j], c, s0, s0, s1, phase)
			_tri(rings[i][k], rings[i + 1][j], rings[i + 1][k], c, s0, s1, s1, phase)


## A shape turned about the Y of `basis`: profile points are (radius, height).
func lathe(at: Vector3, basis: Basis, profile: PackedVector2Array, col: Color, sides := 10, wobble := 0.0) -> void:
	var phase := rng.randf()
	var wob := PackedFloat32Array()
	for k in sides:
		wob.append(1.0 + rng.randf_range(-wobble, wobble))
	for i in profile.size() - 1:
		for k in sides:
			var j := (k + 1) % sides
			var a0 := TAU * k / sides
			var a1 := TAU * j / sides
			var p := profile[i]
			var q := profile[i + 1]
			var v0 := at + basis * Vector3(cos(a0) * p.x * wob[k], p.y, sin(a0) * p.x * wob[k])
			var v1 := at + basis * Vector3(cos(a1) * p.x * wob[j], p.y, sin(a1) * p.x * wob[j])
			var v2 := at + basis * Vector3(cos(a1) * q.x * wob[j], q.y, sin(a1) * q.x * wob[j])
			var v3 := at + basis * Vector3(cos(a0) * q.x * wob[k], q.y, sin(a0) * q.x * wob[k])
			_tri(v0, v1, v2, col, 0, 0, 0, phase)
			_tri(v0, v2, v3, col, 0, 0, 0, phase)


func _lit(col: Color, glow: float) -> Color:
	return Color(col.r, col.g, col.b, 1.0 - glow)


func _glow(pos: Vector3, col: Color, radius: float, power: float) -> void:
	glows.append({"pos": pos, "color": col, "radius": radius, "power": power})


func _leaning(up: Vector3) -> Basis:
	var u := up.normalized()
	var side := u.cross(Vector3.FORWARD if absf(u.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(side, u, side.cross(u))


## A rounded bar of solid from a to b. Left out on the ways between rooms, which it would block.
func _solid(a: Vector3, b: Vector3, radius: float, sharp := false) -> void:
	if map == null or _near_tunnel((a + b) * 0.5, radius + 0.5):
		return
	solids.append({"a": a, "b": b, "radius": radius, "sharp": sharp})


# --- the growing things -----------------------------------------------------------

func mushroom(at: Vector3, height: float, col: Color) -> void:
	var lean := Vector3(rng.randf_range(-0.25, 0.25), 1.0, rng.randf_range(-0.25, 0.25)).normalized()
	var bend := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15)) * height
	var top := at + lean * height
	if height > 1.1:
		_solid(at, top, maxf(0.24, height * 0.085))
	var stem := Color(0.62, 0.56, 0.62).lerp(col, 0.25)
	tube(PackedVector3Array([at - Vector3.UP * 0.1, at.lerp(top, 0.45) + bend, top]),
		PackedFloat32Array([height * 0.11, height * 0.055, height * 0.045]), _lit(stem, 0.06), 7)
	var cap := height * rng.randf_range(0.34, 0.55)
	var droop := rng.randf_range(0.5, 1.1)
	var b := _leaning(lean)
	# the dome, then the shining gills under it
	lathe(top, b, PackedVector2Array([Vector2(cap, -cap * 0.12 * droop), Vector2(cap * 0.86, cap * 0.2), Vector2(cap * 0.5, cap * 0.42), Vector2(0.001, cap * 0.5)]), _lit(col.darkened(0.25), 0.28), 12, 0.07)
	lathe(top, b, PackedVector2Array([Vector2(height * 0.05, cap * 0.1), Vector2(cap * 0.97, -cap * 0.13 * droop)]), _lit(col.lightened(0.15), 0.75), 12, 0.07)
	# freckles
	for i in int(4 + height * 3):
		var a := rng.randf() * TAU
		var f := rng.randf_range(0.35, 0.8)
		var p := top + b * Vector3(cos(a) * cap * f, cap * (0.52 - f * f * 0.42), sin(a) * cap * f)
		lathe(p, b, PackedVector2Array([Vector2(cap * 0.07, 0), Vector2(cap * 0.045, cap * 0.035), Vector2(0.001, cap * 0.05)]), _lit(col.lightened(0.5), 0.9), 5)
	if height > 0.35:
		_glow(top - Vector3.UP * 0.15, col, 1.8 + height * 1.6, 0.18 + height * 0.09)


func crystals(at: Vector3, up: Vector3, size: float, col: Color) -> void:
	if size > 0.6 and up.normalized().y > 0.65:
		_solid(at, at + up.normalized() * size * 0.75, maxf(0.16, size * 0.17), true)
	for i in rng.randi_range(4, 8):
		var main := i == 0
		var dir := (up + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.4, 0.8), rng.randf_range(-0.8, 0.8)) * (0.2 if main else 0.9)).normalized()
		var len := size * (1.0 if main else rng.randf_range(0.3, 0.65))
		var r := len * rng.randf_range(0.07, 0.12)
		var base := at + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * size * (0.05 if main else 0.2)
		# dark and glassy at the root, burning at the point
		var from := base - dir * 0.15
		var b := _leaning(dir)
		var hue := col.lerp(Color.WHITE, rng.randf_range(0.0, 0.2))
		lathe(from, b, PackedVector2Array([Vector2(r * 0.7, 0), Vector2(r * 0.95, len * 0.4)]), _lit(hue.darkened(0.55), 0.18), 6)
		lathe(from, b, PackedVector2Array([Vector2(r * 0.95, len * 0.4), Vector2(r, len * 0.74)]), _lit(hue.darkened(0.2), 0.38), 6)
		lathe(from, b, PackedVector2Array([Vector2(r, len * 0.74), Vector2(0.001, len)]), _lit(hue, 0.7), 6)
	_glow(at + up * size * 0.6, col, 2.2 + size * 2.2, 0.25 + size * 0.16)


func spike(at: Vector3, up: Vector3, length: float, radius: float, col: Color) -> void:
	var tip := at + up * length
	var kink := Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1)) * length
	tube(PackedVector3Array([at - up * 0.3, at.lerp(tip, 0.3) + kink * 0.5, at.lerp(tip, 0.65) + kink, tip]),
		PackedFloat32Array([radius * 1.6, radius * 0.75, radius * 0.4, 0.01]), col, 7, 0.0, 0.22)


func roots(at: Vector3, length: float, col: Color) -> void:
	for i in rng.randi_range(2, 4):
		var p := at + Vector3(rng.randf_range(-0.4, 0.4), 0.2, rng.randf_range(-0.4, 0.4))
		var pts := PackedVector3Array([p])
		var l := length * rng.randf_range(0.45, 1.0)
		for s in 5:
			p += Vector3(rng.randf_range(-0.18, 0.18), -l / 5.0, rng.randf_range(-0.18, 0.18))
			pts.append(p)
		tube(pts, PackedFloat32Array([0.07, 0.055, 0.04, 0.03, 0.022, 0.008]), col, 5, 1.0)


## Glow-worm threads: beads of light on hanging silk.
func silk_lights(at: Vector3, col: Color, reach: float) -> void:
	for i in rng.randi_range(7, 14):
		var p := at + Vector3(rng.randf_range(-1.2, 1.2), 0.25, rng.randf_range(-1.2, 1.2))
		var hit := mesher.ray(p - Vector3.UP * 0.8, Vector3.UP, 4.0)
		if hit == Vector3.INF:
			continue
		var len := rng.randf_range(0.4, reach)
		var end := hit - Vector3.UP * len
		tube(PackedVector3Array([hit, end]), PackedFloat32Array([0.004, 0.004]), _lit(SILK * 0.6, 0.1), 3, 0.6)
		for b in 3:
			var f := 1.0 - b * 0.27
			var q := hit.lerp(end, f)
			var r := 0.035 - b * 0.008
			tube(PackedVector3Array([q + Vector3.UP * r, q, q - Vector3.UP * r]), PackedFloat32Array([0.001, r, 0.001]), _lit(col, 0.95), 4, 0.6 * f * f)
	_glow(at - Vector3.UP * 0.6, col, 3.5, 0.3)


func eggs(at: Vector3, col: Color) -> void:
	for i in rng.randi_range(5, 11):
		var p := at + Vector3(rng.randf_range(-0.8, 0.8), 0.0, rng.randf_range(-0.8, 0.8))
		p.y = map.height_at(p)
		var r := rng.randf_range(0.12, 0.34)
		var tilt := _leaning(Vector3(rng.randf_range(-0.4, 0.4), 1.0, rng.randf_range(-0.4, 0.4)))
		lathe(p, tilt, PackedVector2Array([Vector2(r * 0.5, 0), Vector2(r, r * 0.8), Vector2(r * 0.8, r * 1.8), Vector2(r * 0.4, r * 2.3), Vector2(0.001, r * 2.45)]), _lit(col, rng.randf_range(0.35, 0.6)), 9)
		# slime roots holding it to the floor
		for k in 3:
			var a := rng.randf() * TAU
			var q := p + Vector3(cos(a), 0, sin(a)) * r * 2.4
			q.y = map.height_at(q) + 0.01
			tube(PackedVector3Array([p + Vector3.UP * r * 0.6, p.lerp(q, 0.5) + Vector3.UP * 0.1, q]), PackedFloat32Array([0.05, 0.03, 0.008]), _lit(col.darkened(0.55), 0.12), 5)
	_glow(at + Vector3.UP * 0.5, col, 4.5, 0.6)


func web(centre: Vector3, normal: Vector3, size: float) -> void:
	var b := _leaning(normal)
	var spokes := 9
	var ends: Array[Vector3] = []
	for i in spokes:
		var a := TAU * i / spokes + rng.randf_range(-0.2, 0.2)
		var dir := b.x * cos(a) + b.z * sin(a)
		var hit := mesher.ray(centre, dir, size)
		ends.append(hit if hit != Vector3.INF else centre + dir * size)
		tube(PackedVector3Array([centre, ends[i]]), PackedFloat32Array([0.008, 0.008]), _lit(SILK, 0.18), 3)
	for ring in range(1, 6):
		for i in spokes:
			var p := centre.lerp(ends[i], ring / 6.0)
			var q := centre.lerp(ends[(i + 1) % spokes], ring / 6.0)
			var sag := p.lerp(q, 0.5).lerp(centre, 0.12)
			tube(PackedVector3Array([p, sag, q]), PackedFloat32Array([0.005, 0.005, 0.005]), _lit(SILK, 0.15), 3)


## The ribcage of something that should not have fitted in here.
func ribcage(at: Vector3, angle: float, span: float) -> void:
	var fwd := Vector3(cos(angle), 0, sin(angle))
	var side := Vector3(-fwd.z, 0, fwd.x)
	var spine := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 8:
		var p := at + fwd * (i - 3.5) * 0.9
		p.y = map.height_at(p) + 0.2 + sin(i / 7.0 * PI) * 0.35
		spine.append(p)
		radii.append(0.28 - absf(i - 3.0) * 0.025)
	tube(spine, radii, BONE.darkened(0.25), 8, 0.0, 0.18)
	for i in 7:
		_solid(spine[i], spine[i + 1], 0.3)
	for i in range(1, 7):
		var size := span * (0.65 + sin(i / 7.0 * PI) * 0.45)
		for s in [-1.0, 1.0]:
			var broken: bool = rng.randf() < 0.2
			var pts := PackedVector3Array()
			var rr := PackedFloat32Array()
			for k in (4 if broken else 8):
				var f := k / 7.0
				var p: Vector3 = spine[i] + side * s * sin(f * PI * 0.82) * size + Vector3.UP * (1.0 - cos(f * PI * 0.82)) * size * 0.72
				pts.append(p)
				rr.append(0.15 * (1.0 - f * 0.8))
			tube(pts, rr, BONE, 6, 0.0, 0.08)
			for k in mini(4, pts.size() - 1):
				_solid(pts[k], pts[k + 1], 0.13, broken and k == pts.size() - 2)
	var head := spine[7] + fwd * 1.2
	_solid(head - Vector3.UP * 0.2, head + _leaning(fwd + Vector3.UP * 0.25).y * 1.2, 0.55)
	lathe(head, _leaning(fwd + Vector3.UP * 0.25), PackedVector2Array([Vector2(0.5, -0.6), Vector2(0.75, 0.0), Vector2(0.45, 0.9), Vector2(0.2, 1.5), Vector2(0.001, 1.65)]), BONE, 9, 0.12)
	for s in [-1.0, 1.0]:
		lathe(head + side * s * 0.42 + Vector3.UP * 0.4 + fwd * 0.3, Basis.IDENTITY, PackedVector2Array([Vector2(0.001, -0.13), Vector2(0.13, 0), Vector2(0.001, 0.13)]), _lit(TEAL, 0.9), 7)
		spike(head + side * s * 0.45 + Vector3.UP * 0.3, (side * s + Vector3.UP * 1.1 - fwd * 0.4).normalized(), 1.6, 0.14, BONE)
	_glow(head + Vector3.UP, TEAL, 5.0, 0.45)


# --- the built things ---------------------------------------------------------------

func column(at: Vector3, height: float, broken: bool) -> void:
	var h := height * (rng.randf_range(0.25, 0.6) if broken else 1.0)
	var col := STONE * rng.randf_range(1.0, 1.35)
	col.a = 1.0
	_solid(at, at + Vector3.UP * h, 0.45, broken)
	lathe(at, Basis.IDENTITY, PackedVector2Array([Vector2(0.62, -0.1), Vector2(0.62, 0.22), Vector2(0.46, 0.3), Vector2(0.46, 0.4), Vector2(0.38, 0.5), Vector2(0.31, h - 0.5), Vector2(0.4, h - 0.36), Vector2(0.58, h - 0.2), Vector2(0.58, h)]), col, 9, 0.02)
	if broken:
		lathe(at + Vector3.UP * h, _leaning(Vector3(0.25, 1.0, 0.1)), PackedVector2Array([Vector2(0.5, -0.1), Vector2(0.15, 0.25), Vector2(0.001, 0.2)]), col, 7, 0.5)
		var p := at + Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
		p.y = map.height_at(p) + 0.25
		var dir := Vector3(rng.randf_range(-1, 1), 0.05, rng.randf_range(-1, 1)).normalized()
		lathe(p, _leaning(dir), PackedVector2Array([Vector2(0.001, 0), Vector2(0.3, 0.02), Vector2(0.31, 1.3), Vector2(0.001, 1.35)]), col, 9, 0.05)


func arch(a: Vector3, b: Vector3, spring: float, rise: float) -> void:
	var pts := PackedVector3Array()
	var rr := PackedFloat32Array()
	for i in 11:
		var f := i / 10.0
		pts.append(a.lerp(b, f) + Vector3.UP * (spring + sin(f * PI) * rise))
		rr.append(0.24)
	tube(pts, rr, STONE * 1.15, 4, 0.0, 0.1)


func brazier(at: Vector3, col: Color) -> void:
	_solid(at, at + Vector3.UP * 1.0, 0.36, true)
	var iron := Color(0.14, 0.13, 0.15)
	lathe(at, Basis.IDENTITY, PackedVector2Array([Vector2(0.32, 0), Vector2(0.08, 0.15), Vector2(0.07, 0.8), Vector2(0.34, 1.0), Vector2(0.38, 1.12), Vector2(0.001, 1.05)]), iron, 9)
	crystals(at + Vector3.UP * 1.05, Vector3.UP, 0.45, col)


## A seated stone giant with burning eyes, for the shrine.
func idol(at: Vector3, facing: Vector3) -> void:
	var col := STONE * 1.25
	col.a = 1.0
	var side := facing.cross(Vector3.UP).normalized()
	if _near_tunnel(at + Vector3.UP * 1.5, 1.95):
		# by a way through: a slimmer core, so it cannot be walked into and still leaves room
		solids.append({"a": at, "b": at + Vector3.UP * 3.0, "radius": 0.8, "sharp": false})
	else:
		_solid(at, at + Vector3.UP * 3.0, 1.45)
	lathe(at, Basis.IDENTITY, PackedVector2Array([Vector2(1.7, -0.1), Vector2(1.7, 0.45), Vector2(1.35, 0.5), Vector2(1.35, 0.85), Vector2(0.001, 0.9)]), col, 8)
	lathe(at + Vector3.UP * 0.8, Basis.IDENTITY, PackedVector2Array([Vector2(1.15, 0), Vector2(0.95, 0.9), Vector2(1.05, 1.7), Vector2(0.55, 2.3), Vector2(0.001, 2.35)]), col, 9, 0.06)
	var head := at + Vector3.UP * 3.15
	lathe(head, Basis.IDENTITY, PackedVector2Array([Vector2(0.35, 0), Vector2(0.72, 0.45), Vector2(0.66, 1.1), Vector2(0.001, 1.35)]), col, 9, 0.05)
	for s in [-1.0, 1.0]:
		spike(head + side * s * 0.55 + Vector3.UP * 0.9, (side * s * 0.8 + Vector3.UP).normalized(), 1.5, 0.15, col)
		lathe(head + facing * 0.66 + side * s * 0.26 + Vector3.UP * 0.6, Basis.IDENTITY, PackedVector2Array([Vector2(0.001, -0.09), Vector2(0.12, 0), Vector2(0.001, 0.09)]), _lit(AMBER, 0.95), 7)
		tube(PackedVector3Array([at + Vector3.UP * 2.6 + side * s * 0.9, at + Vector3.UP * 1.7 + side * s * 1.4 + facing * 0.5, at + Vector3.UP * 1.3 + side * s * 0.4 + facing * 1.2]), PackedFloat32Array([0.32, 0.27, 0.22]), col, 6)
	_glow(head + facing * 1.2, AMBER, 8.0, 0.8)


func tent(at: Vector3, facing_angle: float) -> void:
	var r := rng.randf_range(1.0, 1.35)
	var h := r * 1.55
	var sides := 7
	var top := at + Vector3.UP * h
	_solid(at, at + Vector3.UP * h * 0.7, r * 0.72)
	for k in sides:
		if k == 0:
			continue  # the door
		var a := facing_angle + TAU * (k - 0.5) / sides
		var b := facing_angle + TAU * (k + 0.5) / sides
		var p := at + Vector3(cos(a), 0, sin(a)) * r
		var q := at + Vector3(cos(b), 0, sin(b)) * r
		var mid := p.lerp(q, 0.5).lerp(top, 0.35)
		mid = mid.lerp(at + Vector3.UP * mid.y - Vector3.UP * at.y, 0.1)
		var col := HIDE * rng.randf_range(0.7, 1.25)
		col.a = 1.0
		_tri(p, q, mid, col)
		_tri(p, mid, top, col.darkened(0.12))
		_tri(q, top, mid, col.darkened(0.2))
	for k in sides:
		var a := facing_angle + TAU * (k + 0.5) / sides
		var p := at + Vector3(cos(a), 0, sin(a)) * r * 1.02
		tube(PackedVector3Array([p, top + (top - p) * 0.2]), PackedFloat32Array([0.045, 0.03]), WOOD, 5)


func totem(at: Vector3) -> void:
	_solid(at, at + Vector3.UP * 2.6, 0.24, true)
	tube(PackedVector3Array([at, at + Vector3(0.1, 1.3, 0), at + Vector3(-0.05, 2.6, 0.05)]), PackedFloat32Array([0.14, 0.11, 0.09]), WOOD, 6, 0.0, 0.15)
	for i in 3:
		var p := at + Vector3(0.0, 1.0 + i * 0.65, 0)
		lathe(p, _leaning(Vector3(rng.randf_range(-0.3, 0.3), 1, rng.randf_range(-0.3, 0.3))), PackedVector2Array([Vector2(0.1, 0), Vector2(0.24, 0.14), Vector2(0.2, 0.34), Vector2(0.001, 0.4)]), BONE, 8, 0.1)
	spike(at + Vector3(0, 2.7, 0), Vector3(0.6, 1, 0).normalized(), 0.7, 0.06, BONE)
	spike(at + Vector3(0, 2.7, 0), Vector3(-0.6, 1, 0).normalized(), 0.7, 0.06, BONE)


## A slumped heap of straw.
func haystack(at: Vector3) -> void:
	var r := rng.randf_range(0.35, 0.6)
	var straw := Color(0.55, 0.40, 0.13)
	lathe(at - Vector3.UP * 0.05, Basis.IDENTITY, PackedVector2Array([Vector2(r * 1.25, 0), Vector2(r, r * 0.4), Vector2(r * 0.62, r * 0.8), Vector2(0.001, r)]), straw, 11, 0.25)
	for i in 34:
		var a := rng.randf() * TAU
		var f := rng.randf()
		var p := at + Vector3(cos(a) * r * f * 1.1, r * (1.0 - f * f) * 0.85, sin(a) * r * f * 1.1)
		var q := p + Vector3(cos(a) * 0.22, rng.randf_range(-0.06, 0.18), sin(a) * 0.22)
		tube(PackedVector3Array([p, q]), PackedFloat32Array([0.012, 0.002]), straw.lightened(rng.randf() * 0.4), 3)


func campfire(at: Vector3) -> void:
	for i in 9:
		var a := TAU * i / 9.0
		lathe(at + Vector3(cos(a) * 0.55, 0, sin(a) * 0.55), Basis.IDENTITY, PackedVector2Array([Vector2(0.15, -0.05), Vector2(0.17, 0.08), Vector2(0.001, 0.19)]), STONE, 6, 0.3)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		tube(PackedVector3Array([at + Vector3(cos(a) * 0.5, 0.05, sin(a) * 0.5), at + Vector3(-cos(a) * 0.08, 0.34, -sin(a) * 0.08)]), PackedFloat32Array([0.07, 0.05]), WOOD, 6)
	lathe(at + Vector3.UP * 0.02, Basis.IDENTITY, PackedVector2Array([Vector2(0.4, 0), Vector2(0.001, 0.12)]), _lit(AMBER, 0.9), 9, 0.2)
	fires.append(at + Vector3.UP * 0.2)
	_glow(at + Vector3.UP * 0.9, AMBER, 8.0, 0.55)


func shaft(at: Vector3, col: Color, radius: float) -> void:
	var up := mesher.ray(at + Vector3.UP * 1.0, Vector3.UP, 26.0)
	var h := (up.y if up != Vector3.INF else at.y + 16.0) - at.y + 0.4
	shafts.append({"pos": at, "height": h, "radius": radius, "color": col})
	_glow(at + Vector3.UP * h * 0.92, col, 7.0, 1.0)
	_glow(at + Vector3.UP * 0.8, col, 6.0, 0.75)


# --- where it all goes -----------------------------------------------------------------

func _free(p: Vector3, radius: float) -> bool:
	for t in _taken:
		if Vector2(p.x - t.x, p.z - t.y).length() < radius + t.z:
			return false
	return true


func _take(p: Vector3, radius: float) -> void:
	_taken.append(Vector3(p.x, p.z, radius))


func _floor_point(c: Vector2i) -> Vector3:
	var p := map.world_of(c) + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
	p.y = map.height_at(p)
	return p


## A point on the cave wall seen from `from`, with the direction out of the rock.
func wall_point(from: Vector3, angle: float) -> Array:
	var hit := mesher.ray(from, Vector3(cos(angle), 0, sin(angle)), 30.0)
	if hit == Vector3.INF:
		return []
	return [hit, mesher.normal_at(hit)]


func populate() -> void:
	for room in map.rooms:
		_dress_room(room)
	_dress_everywhere()


func _dress_room(room: Dictionary) -> void:
	var cs: Array = room.cells
	if cs.is_empty():
		return
	var c := map.world_of(room.centre)
	var r: float = room.r
	var pick := func() -> Vector3:
		return _floor_point(cs[rng.randi() % cs.size()])
	var palette: Array = {
		&"idyll": [TEAL, CYAN, LIME], &"nest": [VIOLET, ROSE, VIOLET], &"camp": [AMBER, AMBER, ROSE],
		&"swamp": [LIME, TEAL, LIME], &"bog": [LIME, TEAL, AMBER], &"lake": [CYAN, TEAL, BLUE],
		&"fungus": [VIOLET, TEAL, ROSE], &"flooded_hall": [CYAN, BLUE, TEAL],
		&"shrine": [AMBER, CYAN, AMBER], &"larder": [AMBER, LIME, AMBER],
		&"barracks": [AMBER, ROSE, AMBER], &"warren": [AMBER, LIME, ROSE],
		&"furnace": [AMBER, ROSE, AMBER], &"vat_hall": [CYAN, LIME, AMBER],
		&"chasm": [BLUE, CYAN, VIOLET], &"catwalk": [CYAN, AMBER, BLUE],
		&"gallery": [CYAN, AMBER, TEAL], &"archive_ruin": [CYAN, VIOLET, AMBER],
		&"merchant": [AMBER, CYAN, AMBER], &"library": [CYAN, AMBER, VIOLET],
		&"apothecary": [LIME, CYAN, ROSE], &"pedestal": [AMBER, CYAN, AMBER],
		&"captives": [ROSE, AMBER, BLUE], &"lore_altar": [CYAN, VIOLET, AMBER],
		&"blood_altar": [ROSE, VIOLET, AMBER], &"gamble_chest": [AMBER, CYAN, ROSE],
		&"bones": [BLUE, VIOLET, AMBER], &"secret_stash": [AMBER, CYAN, AMBER],
		&"crevasse": [BLUE, CYAN, VIOLET], &"grotto": [ROSE, VIOLET, AMBER], &"exit": [CYAN, BLUE, CYAN],
		&"start": [AMBER, TEAL, CYAN], &"hall": [AMBER, CYAN, AMBER], &"throne": [ROSE, VIOLET, AMBER],
		&"rest": [AMBER, AMBER, TEAL], &"vault": [AMBER, AMBER, CYAN],
	}.get(room.kind, [AMBER, TEAL, CYAN])
	# a biome with colours of its own paints every room in them
	var biome: Array = Biomes.of(map.depth).palette
	if not biome.is_empty():
		palette = biome

	match room.kind:
		&"idyll":
			var heart := c
			shaft(heart, Color(0.7, 0.85, 1.0), clampf(r * 0.22, 1.6, 3.2))
			_take(heart, 2.0)
			_giants(cs, clampi(int(r * 0.52), 3, 9), 2.0, clampf(room.height * 0.4, 3.6, 6.2), palette)
		&"grotto":
			_giants(cs, clampi(int(r * 0.48), 2, 7), 1.4, clampf(room.height * 0.36, 2.8, 5.2), palette)
		&"swamp", &"fungus", &"bog", &"lake":
			_giants(cs, clampi(int(r * 0.42), 2, 7), 1.2, clampf(room.height * 0.36, 2.4, 4.8), palette)
		&"nest":
			for i in 9:
				var p: Vector3 = pick.call()
				if _free(p, 1.0):
					eggs(p, [VIOLET, ROSE][i % 2])
					_take(p, 0.9)
			for i in 6:
				var a := rng.randf() * TAU
				var from := c + Vector3(cos(a), 0, sin(a)) * r * 0.4 + Vector3.UP * rng.randf_range(2.2, 4.5)
				if mesher.density(from) < 0.0:
					web(from, Vector3(rng.randf_range(-1, 1), 0.1, rng.randf_range(-1, 1)), rng.randf_range(1.5, 3.5))
		&"camp":
			campfire(c)
			_take(c, 1.6)
			for i in 5:
				var a := TAU * i / 5.0 + rng.randf_range(-0.3, 0.3)
				var p := c + Vector3(cos(a), 0, sin(a)) * r * 0.62
				if map.walkable(map.cell_of(p)):
					p.y = map.height_at(p)
					tent(p, a + PI)
					_take(p, 1.4)
			for i in 3:
				var p: Vector3 = pick.call()
				if _free(p, 0.6):
					totem(p)
					_take(p, 0.5)
		&"crevasse":
			var p: Vector3 = c
			ribcage(p, room.angle, 2.4)
			_take(p, 3.0)
			shaft(p + Vector3(cos(room.angle), 0, sin(room.angle)) * 3.0, Color(0.55, 0.65, 1.0), 1.2)
		&"shrine":
			var back := Vector3(cos(room.angle), 0, sin(room.angle))
			var at := c + back * r * 0.55
			at.y = map.height_at(at)
			idol(at, -back)
			_take(at, 2.0)
			shaft(c, Color(1.0, 0.82, 0.55), 1.7)
			for s in [-1.0, 1.0]:
				var b: Vector3 = at - back * 2.2 + back.cross(Vector3.UP) * s * 2.0
				b.y = map.height_at(b)
				brazier(b, AMBER)
				_take(b, 0.6)
		&"exit":
			_exit_ring(map.world_of(map.exit))
			_take(map.world_of(map.exit), 2.4)
		&"rest":
			campfire(c)
			_take(c, 1.6)
		&"vault":
			for sd in [-1.0, 1.0]:
				var vb: Vector3 = c + Vector3(cos(room.angle), 0, sin(room.angle)).cross(Vector3.UP) * sd * 2.3
				vb.y = map.height_at(vb)
				brazier(vb, AMBER)
				_take(vb, 0.6)
		&"hall", &"throne", &"flooded_hall", &"furnace", &"vat_hall":
			var along := Vector3(cos(room.angle), 0, sin(room.angle))
			var across := along.cross(Vector3.UP)
			for f in [-0.5, 0.5]:
				var sp: Vector3 = c + along * float(room.hx) * f
				shaft(sp, Color(0.75, 0.85, 1.0) if room.kind == &"hall" else Color(1.0, 0.5, 0.4), 2.2)
				_take(sp, 2.0)
			for f in [-0.75, -0.25, 0.25, 0.75]:
				for sd in [-1.0, 1.0]:
					var hb: Vector3 = c + along * float(room.hx) * f + across * sd * (float(room.hy) - 1.1)
					if map.walkable(map.cell_of(hb)):
						hb.y = map.height_at(hb)
						brazier(hb, palette[0])
						_take(hb, 0.6)
			if room.kind == &"throne":
				var at: Vector3 = c + along * float(room.hx) * 0.82
				at.y = map.height_at(at)
				idol(at, -along)
				_take(at, 2.0)

	# built halls: a ring of columns joined overhead, some long since fallen
	if false:
		var n := 8
		var top := minf(room.height * 0.8, 4.6)
		var stood: Array = []
		for i in n:
			var a: float = room.angle + TAU * (i + 0.5) / n
			var p: Vector3 = c + Vector3(cos(a), 0, sin(a)) * r * 0.7
			if not map.walkable(map.cell_of(p)) or _near_tunnel(p, 1.3):
				stood.append(null)
				continue
			p.y = map.height_at(p)
			var broken := rng.randf() < 0.3
			column(p, top, broken)
			_take(p, 0.8)
			stood.append(null if broken else p)
		for i in n:
			var a = stood[i]
			var b = stood[(i + 1) % n]
			if a != null and b != null:
				arch(a, b, top - 0.15, 0.7)

	# crystals bursting from the walls
	var sprays := {&"nest": 7, &"crevasse": 9, &"exit": 8, &"grotto": 5, &"idyll": 5, &"swamp": 2, &"shrine": 3, &"start": 2}
	for i in sprays.get(room.kind, 1):
		var hit := wall_point(c + Vector3.UP * rng.randf_range(0.5, 3.0), rng.randf() * TAU)
		if hit.is_empty():
			continue
		crystals(hit[0], (hit[1] + Vector3.UP * 0.5).normalized(), rng.randf_range(0.5, 1.7), palette[i % 3])

	# small fungi in drifts
	for i in int(r * 1.6):
		var p: Vector3 = pick.call()
		if room.shape in [&"ruin", &"hall"] and i % 3 != 0:
			continue
		if map.at(map.cell_of(p)) == DungeonMap.T.WATER or not _free(p, 0.2):
			continue
		var col: Color = palette[rng.randi() % 3]
		for k in rng.randi_range(2, 6):
			var q := p + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
			q.y = map.height_at(q)
			mushroom(q, rng.randf_range(0.08, 0.34), col)
		_glow(p + Vector3.UP * 0.35, col, 2.4, 0.45)

	# things overhead
	for i in int(r * 0.7):
		var p: Vector3 = pick.call()
		var up := mesher.ray(p + Vector3.UP * 1.2, Vector3.UP, 24.0)
		if up == Vector3.INF:
			continue
		var clear := up.y - p.y
		if clear < 3.4:
			continue
		var roll := rng.randf()
		if roll < 0.35:
			silk_lights(up, palette[rng.randi() % 3], minf(5.5, minf(clear * 0.36, clear - 3.0)))
		elif roll < 0.65 and room.kind != &"crevasse":
			roots(up, minf(7.5, minf(clear * 0.42, clear - 3.0)), WOOD.lerp(room.color, 0.35))
		elif not room.shape in [&"ruin", &"hall"]:
			var len := rng.randf_range(0.6, minf(5.8, minf(clear * 0.32, clear - 3.0)))
			spike(up, Vector3.DOWN, len, minf(len * 0.13, 0.55), room.color.darkened(0.15))

	if room.kind != &"larder":
		var half_h := clampf(room.height * 0.25, 2.0, 5.5)
		motes.append({"pos": c + Vector3.UP * half_h, "radius": r * 0.8, "half_h": half_h, "color": palette[0]})


func _giants(cs: Array, count: int, low: float, high: float, palette: Array) -> void:
	var made := 0
	for t in count * 12:
		if made >= count:
			return
		var p := _floor_point(cs[rng.randi() % cs.size()])
		var s := rng.randf_range(low, high)
		# giants root where the floor meets the wall, leaving walkways and ramps clear
		if map.sample(map.sdf, p.x, p.z) < -3.2 or _near_tunnel(p, 2.6) or not _free(p, 1.2):
			continue
		var col: Color = palette[made % 3]
		mushroom(p, s, col)
		for k in 3:
			var q := p + Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8))
			q.y = map.height_at(q)
			mushroom(q, s * rng.randf_range(0.2, 0.4), col)
		_take(p, 1.1)
		made += 1


func _near_tunnel(p: Vector3, dist: float) -> bool:
	var q := Vector2(p.x, p.z)
	for line in map.tunnels:
		for s in line.size() - 1:
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, line[s], line[s + 1])) < dist:
				return true
	return false


func _exit_ring(at: Vector3) -> void:
	for i in 7:
		var a := TAU * i / 7.0
		var p := at + Vector3(cos(a), 0, sin(a)) * 2.1
		p.y = map.height_at(p)
		var inward := Vector3(-cos(a), 0, -sin(a))
		spike(p, (Vector3.UP * 1.0 + inward * 0.35).normalized(), rng.randf_range(1.8, 3.0), 0.24, STONE.darkened(0.35))
		crystals(p + inward * 0.35, Vector3.UP, 0.4, CYAN)
	lathe(at + Vector3.UP * 0.05, Basis.IDENTITY, PackedVector2Array([Vector2(1.35, 0.0), Vector2(1.15, 0.04)]), _lit(CYAN, 0.95), 28)
	lathe(at + Vector3.UP * 0.04, Basis.IDENTITY, PackedVector2Array([Vector2(1.15, 0.0), Vector2(0.001, -0.01)]), Color(0.005, 0.01, 0.02), 28)
	shaft(at, CYAN, 1.2)


## Teeth, crumbs and pillars of stone for the tunnels and every wall.
func _dress_everywhere() -> void:
	for q in map.pillars:
		var p := Vector3(q.x, 0, q.y)
		for i in 3:
			var a := rng.randf() * TAU
			var b: Vector3 = p + Vector3(cos(a), 0, sin(a)) * (q.z + 0.1)
			b.y = map.height_at(b)
			spike(b, Vector3.UP, rng.randf_range(0.5, 1.4), 0.16, DungeonMap.TUNNEL_COL)
	for line in map.tunnels:
		for s in range(1, line.size() - 1):
			var p := Vector3(line[s].x, 0, line[s].y)
			if not map.walkable(map.cell_of(p)) or map.room_at(map.cell_of(p)).size() > 0:
				continue
			p.y = map.height_at(p)
			var a := rng.randf() * TAU
			var hit := wall_point(p + Vector3.UP * rng.randf_range(0.2, 1.8), a)
			if hit.is_empty():
				continue
			var roll := rng.randf()
			if roll < 0.22:
				crystals(hit[0], (hit[1] + Vector3.UP * 0.4).normalized(), rng.randf_range(0.35, 0.8), [CYAN, VIOLET, BLUE][rng.randi() % 3])
			elif roll < 0.5:
				var col: Color = [TEAL, AMBER, ROSE][rng.randi() % 3]
				var foot: Vector3 = hit[0] + hit[1] * 0.35
				foot.y = map.height_at(foot)
				for k in rng.randi_range(3, 7):
					var q := foot + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
					q.y = map.height_at(q)
					mushroom(q, rng.randf_range(0.1, 0.4), col)
				_glow(foot + Vector3.UP * 0.4, col, 3.0, 0.5)
			elif roll < 0.7:
				var up := mesher.ray(p + Vector3.UP * 1.2, Vector3.UP, 6.0)
				if up != Vector3.INF and up.y - p.y > 2.9:
					roots(up, up.y - p.y - 2.1, WOOD)


## Hands the merged meshes over, one per chunk.
func meshes() -> Dictionary:
	var out := {}
	for key: Vector2i in _chunks:
		var d: Array = _chunks[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = d[0]
		arrays[Mesh.ARRAY_NORMAL] = d[1]
		arrays[Mesh.ARRAY_COLOR] = d[2]
		arrays[Mesh.ARRAY_TEX_UV] = d[3]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out[key] = mesh
	return out
