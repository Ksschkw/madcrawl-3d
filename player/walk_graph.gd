class_name WalkGraph
extends RefCounted
## Where the Knight can really walk. The monsters' grid is flat: it takes the steep side of a
## terrace or a hill for open floor, and anything walking by itself grinds to a halt against it.
## This one steps between two cells only where the ground between can be climbed (dropping down
## is one way), and goes round scenery that is solid.
##
## flood() measures out from one cell (or, `toward` it, from everywhere back to it); reach() and
## path() then read the answer, in cell corners as AStarGrid2D gives them.

const STEEP := 1.2        ## rise over run past which the player's capsule treats ground as wall
const LIP := 0.2          ## how much steep rise a step may still slide up
const DROP := 2.0         ## how far down it will step off
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1)]   ## pairs: k ^ 1 is the way back
const UNKNOWN := 0
const CLEAR := 1
const FILLED := 2

var world: Node
var map: DungeonMap
var _links := PackedByteArray()     ## bit k: you can step from the cell along DIRS[k]
var _linked := PackedByteArray()
var _scenery := PackedByteArray()   ## UNKNOWN, CLEAR or FILLED
var _bumped := {}                   ## cell -> true: walked into and could not get past
var _dist := PackedInt32Array()     ## tenths of a metre from the root, -1 unreached
var _next := PackedInt32Array()     ## the cell one step nearer the root
var _root := -1
var _locks := true
var _strict := true
var _ball := SphereShape3D.new()


func _init(w: Node) -> void:
	world = w
	map = w.map
	var n := map.w * map.h
	for a: Variant in [_links, _linked, _scenery, _dist, _next]:
		a.resize(n)
	_ball.radius = 0.28


## Barrels get smashed and doors opened: look again, and forgive what was bumped into.
func forget() -> void:
	_scenery.fill(UNKNOWN)
	_bumped.clear()


func bump(c: Vector2i) -> void:
	_bumped[c] = true


## Measure the floor from `root`, nearest first. `toward` measures the other way, the walk from
## each cell TO the root. Without `locks`, locked doors count as open; without `strict`, scenery
## is ignored. With `until`, stop at the first cell it accepts and return that cell, else
## (-1, -1).
func flood(root: Vector2i, locks := true, strict := true, toward := false, until := Callable()) -> Vector2i:
	_locks = locks
	_strict = strict
	_dist.fill(-1)
	if not map.inside(root):
		_root = -1
		return Vector2i(-1, -1)
	_root = root.y * map.w + root.x
	_dist[_root] = 0
	var buckets: Array = [PackedInt32Array([_root])]
	var d := 0
	while d < buckets.size():
		for i: int in (buckets[d] as PackedInt32Array):
			if _dist[i] != d:
				continue
			var c := Vector2i(i % map.w, i / map.w)
			if until.is_valid() and until.call(c):
				return c
			for k in 8:
				var n := c + DIRS[k]
				if not _open(n):
					continue
				if toward:
					if not _steps(n, k ^ 1):
						continue
				elif not _steps(c, k):
					continue
				# no squeezing between two corners
				if k >= 4 and not (_open(Vector2i(n.x, c.y)) and _open(Vector2i(c.x, n.y))):
					continue
				var nd := d + (14 if k >= 4 else 10)
				var j := n.y * map.w + n.x
				if _dist[j] < 0 or nd < _dist[j]:
					_dist[j] = nd
					_next[j] = i
					while buckets.size() <= nd:
						buckets.append(PackedInt32Array())
					var row: PackedInt32Array = buckets[nd]
					row.append(j)
					buckets[nd] = row
		d += 1
	return Vector2i(-1, -1)


## Walking distance in metres between `c` and the flood's root, or -1.
func reach(c: Vector2i) -> float:
	if not map.inside(c):
		return -1.0
	var d := _dist[c.y * map.w + c.x]
	return -1.0 if d < 0 else d / 10.0


## The cells from the root to `c`; after a `toward` flood, from `c` to the root.
func path(c: Vector2i, toward := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	if reach(c) < 0.0:
		return out
	var i := c.y * map.w + c.x
	for guard in map.w * map.h:
		out.append(Vector2(i % map.w, i / map.w))
		if i == _root:
			break
		i = _next[i]
	if not toward:
		out.reverse()
	return out


func locked(c: Vector2i) -> bool:
	if world and world.get(&"view") and world.view.doors.has(c):
		var door: Node3D = world.view.doors[c]
		return is_instance_valid(door) and bool(door.get_meta(&"locked", false))
	return false


func _open(c: Vector2i) -> bool:
	if not map.inside(c) or world.astar.is_point_solid(c) or _bumped.has(c):
		return false
	if _locks and locked(c):
		return false
	return not _strict or not _filled(c)


func _steps(c: Vector2i, k: int) -> bool:
	var i := c.y * map.w + c.x
	if _linked[i] == 0:
		_linked[i] = 1
		var bits := 0
		for side in 8:
			if map.inside(c + DIRS[side]) and _climbs(c, c + DIRS[side]):
				bits |= 1 << side
		_links[i] = bits
	return _links[i] & (1 << k) != 0


func _height(x: float, z: float) -> float:
	return map.sample(map.floor_f, x, z)


func _climbs(a: Vector2i, b: Vector2i) -> bool:
	var p := Vector2(a) + Vector2(0.5, 0.5)
	var q := Vector2(b) + Vector2(0.5, 0.5)
	var from := _height(p.x, p.y)
	var to := _height(q.x, q.y)
	if from - to > DROP:
		return false
	var half := (p + q) * 0.5
	if absf(to - from) < 0.15 and absf(_height(half.x, half.y) - from) < 0.15:
		return true
	var last := from
	var wall := 0.0
	for s in range(1, 6):
		var at := p.lerp(q, s / 5.0)
		var h := _height(at.x, at.y)
		if h > last:
			var slope := Vector2(_height(at.x + 0.3, at.y) - _height(at.x - 0.3, at.y),
				_height(at.x, at.y + 0.3) - _height(at.x, at.y - 0.3)) / 0.6
			if slope.length() > STEEP:
				wall += h - last
		last = h
	return wall <= LIP


## Is there a mushroom, pillar, barrel or the like standing in the middle of this cell?
func _filled(c: Vector2i) -> bool:
	var i := c.y * map.w + c.x
	if _scenery[i] == UNKNOWN:
		_scenery[i] = CLEAR
		var player: Player = world.player
		if player and player.is_inside_tree():
			var space := player.get_world_3d().direct_space_state
			var ask := PhysicsShapeQueryParameters3D.new()
			ask.shape = _ball
			ask.exclude = [player.get_rid()]
			var x := c.x + 0.5
			var z := c.y + 0.5
			var floor_y := _height(x, z)
			# low down, only scenery: at knee height a slope is not an obstacle
			for probe: Array in [[0.55, DungeonView.SCENERY_LAYER], [1.15, DungeonView.SCENERY_LAYER | 1]]:
				ask.transform = Transform3D(Basis(), Vector3(x, floor_y + float(probe[0]), z))
				ask.collision_mask = probe[1]
				for hit: Dictionary in space.intersect_shape(ask, 4):
					if hit.collider is StaticBody3D:
						_scenery[i] = FILLED
	return _scenery[i] == FILLED
