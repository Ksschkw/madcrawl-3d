class_name Fov
extends Node
## What the player can see, worked out on the grid the way Brogue does it (recursive
## shadowcasting), a few times a second. Anything whose cell is out of sight is not drawn:
## chunks of stone, people, props, wall torches. In a dungeon nearly everything in front
## of the camera is behind rock, so this does what frustum culling cannot.

const RADIUS := 26
const OCTANTS := [
	[1, 0, 0, 1], [0, 1, 1, 0], [0, -1, 1, 0], [-1, 0, 0, 1],
	[-1, 0, 0, -1], [0, -1, -1, 0], [0, 1, -1, 0], [1, 0, 0, -1],
]

var world: Node
var map: DungeonMap
var seen := PackedByteArray()   ## 1 = in sight now
var _acc := 0.0
var _last := Vector2i(-99, -99)
var _stale := 0.0
var _open_doors := -1
var _held := {}               ## cell index -> when it was last truly in sight (ms)
const HOLD_MS := 900


func setup(w: Node) -> void:
	world = w
	map = w.map
	seen.resize(map.w * map.h)


func _process(delta: float) -> void:
	_acc += delta
	var here: Vector2i = map.cell_of(world.player.global_position)
	var open_n := 0
	if world.view:
		for dp: Node3D in world.view.doors.values():
			if is_instance_valid(dp) and float(dp.get_meta(&"open", 0.0)) >= 0.45:
				open_n += 1
	var moved := here != _last or open_n != _open_doors
	if _acc < 0.1 and not moved:
		return
	_stale += _acc
	_acc = 0.0
	_last = here
	_open_doors = open_n
	# walls break and gas drifts, so look again now and then even standing still
	if moved or _stale >= 0.5:
		_stale = 0.0
		compute(here)
		_apply_still()
	_apply_moving()


func visible_cell(c: Vector2i) -> bool:
	return map.inside(c) and seen[map.idx(c)] == 1


## In sight, or right next to something in sight (so things at a doorway's edge do
## not pop).
func near_visible(c: Vector2i) -> bool:
	if visible_cell(c):
		return true
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var nb := c + d
		if visible_cell(nb) and not _opaque(nb.x, nb.y):
			return true
	return false


func compute(origin: Vector2i) -> void:
	seen.fill(0)
	if map.inside(origin):
		seen[map.idx(origin)] = 1
	for o in OCTANTS:
		_cast(origin, 1, 1.0, 0.0, o[0], o[1], o[2], o[3])
	_linger()


## A step across a doorway changes the whole picture. Cells just lost stay drawn a little
## longer, so rooms and things do not flicker while you shuffle on the edge of seeing them.
func _linger() -> void:
	var now := Time.get_ticks_msec()
	var i := seen.find(1)
	while i >= 0:
		_held[i] = now
		i = seen.find(1, i + 1)
	for k: int in _held.keys():
		if now - int(_held[k]) > HOLD_MS:
			_held.erase(k)
		else:
			seen[k] = 1


func _opaque(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= map.w or y >= map.h:
		return true
	if world and world.has_method(&"cell_opaque"):
		return world.cell_opaque(Vector2i(x, y))
	return map.cells[y * map.w + x] in [DungeonMap.T.WALL, DungeonMap.T.DOOR, DungeonMap.T.CRACKED, DungeonMap.T.SECRET_DOOR]


func _cast(o: Vector2i, row: int, start: float, end: float, xx: int, xy: int, yx: int, yy: int) -> void:
	if start < end:
		return
	var r2 := RADIUS * RADIUS
	var new_start := 0.0
	for j in range(row, RADIUS + 1):
		var dx := -j - 1
		var dy := -j
		var blocked := false
		while dx <= 0:
			dx += 1
			var x := o.x + dx * xx + dy * xy
			var y := o.y + dx * yx + dy * yy
			var l_slope := (dx - 0.5) / (dy + 0.5)
			var r_slope := (dx + 0.5) / (dy - 0.5)
			if start < r_slope:
				continue
			elif end > l_slope:
				break
			if dx * dx + dy * dy < r2 and x >= 0 and y >= 0 and x < map.w and y < map.h:
				seen[y * map.w + x] = 1
			if blocked:
				if _opaque(x, y):
					new_start = r_slope
					continue
				blocked = false
				start = new_start
			elif _opaque(x, y) and j < RADIUS:
				blocked = true
				_cast(o, j + 1, start, l_slope, xx, xy, yx, yy)
				new_start = r_slope
		if blocked:
			break


func apply() -> void:
	_apply_still()
	_apply_moving()


## Rock and dressing stay put: they change only when what is in sight does.
func _apply_still() -> void:
	var view: DungeonView = world.view
	var C := DungeonView.CHUNK_M
	for ch: Vector2i in view.chunk_nodes:
		var any := false
		# a margin around the chunk: rock bulges past the cells that can be seen
		for y in range(floori(ch.y * C) - 3, ceili((ch.y + 1) * C) + 3):
			for x in range(floori(ch.x * C) - 3, ceili((ch.x + 1) * C) + 3):
				if x >= 0 and y >= 0 and x < map.w and y < map.h and seen[y * map.w + x] == 1:
					any = true
					break
			if any:
				break
		(view.chunk_nodes[ch] as Node3D).visible = any
	var here: Vector3 = world.player.global_position
	for d in view.decor:
		if is_instance_valid(d):
			d.visible = near_visible(map.cell_of(d.global_position)) or d.global_position.distance_to(here) < 6.0

	# the gate is tall and lit: only when some of its dais is really in sight
	for st: Node3D in world.get_tree().get_nodes_in_group(&"stairs"):
		var at := map.cell_of(st.global_position)
		var shown := false
		for d: Vector2i in [Vector2i.ZERO, Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			if visible_cell(at + d) and not _opaque(at.x + d.x, at.y + d.y):
				shown = true
				break
		st.visible = shown


## People and things move about, so they are looked at every time.
func _apply_moving() -> void:
	var here: Vector3 = world.player.global_position
	for c: Creature in world.creatures:
		if is_instance_valid(c):
			c.visible = near_visible(c.cell())
	for p: Node3D in world.get_tree().get_nodes_in_group(&"pickups"):
		p.visible = near_visible(map.cell_of(p.global_position))
	for p: Node3D in world.get_tree().get_nodes_in_group(&"loot"):
		p.visible = near_visible(map.cell_of(p.global_position)) or p.global_position.distance_to(here) < 6.0
	for p: Node3D in world.get_tree().get_nodes_in_group(&"breakables"):
		p.visible = near_visible(map.cell_of(p.global_position)) or p.global_position.distance_to(here) < 6.0
