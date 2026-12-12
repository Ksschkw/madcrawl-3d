class_name Explored
extends Node
## Which cells of the floor you have ever had in sight. The minimap and the big map both read it.

var world: Node
var map: DungeonMap
var cells: Array[Vector2i] = []      ## in the order they were found
var _known := PackedByteArray()
var _low := Vector2.INF
var _high := -Vector2.INF
var _t := 0.0


func setup(w: Node) -> void:
	world = w
	map = w.map
	_known.resize(map.w * map.h)


func has(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < map.w and c.y < map.h and _known[c.y * map.w + c.x] == 1


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.2
	var seen: PackedByteArray = world.fov.seen
	for i in seen.size():
		if seen[i] == 1 and _known[i] == 0:
			_known[i] = 1
			var c := Vector2i(i % map.w, i / map.w)
			cells.append(c)
			_low = _low.min(Vector2(c))
			_high = _high.max(Vector2(c) + Vector2.ONE)


## The part of the floor worth showing, in cells: what has been seen, never less than 24 across.
func window() -> Rect2:
	if cells.is_empty():
		return Rect2(0, 0, map.w, map.h)
	var side := maxf(24.0, maxf(_high.x - _low.x, _high.y - _low.y) + 4.0)
	return Rect2((_low + _high) * 0.5 - Vector2(side, side) * 0.5, Vector2(side, side))
