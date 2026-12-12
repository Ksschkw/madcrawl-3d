class_name MapArt
## How the floor is drawn, on the minimap and on the big map alike: lit flagstones, brass lines
## where there is wall, and marks for the stairs, loot, monsters and you. Nothing is drawn for
## what you have not seen.

const BRASS := Color("e2b455")
const EXIT := Color(0.35, 1.0, 0.75)


## `to_px` takes cell coordinates to the canvas. With `within` > 0 only that many cells round
## `centre` are drawn. `dot` is the size of a mark in pixels.
static func paint(ci: CanvasItem, world: Node, explored: Explored, to_px: Transform2D, dot: float,
		centre := Vector2.ZERO, within := 0.0) -> void:
	ci.draw_set_transform_matrix(to_px)
	paint_cells(ci, world, explored, to_px.get_scale().x, centre, within)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	paint_marks(ci, world, explored, to_px, dot, centre, within)


## Flagstones and walls, drawn in cell units: whoever draws them sets the transform, so a
## dial that only turns and slides need not draw them again. `px` is pixels to a cell.
static func paint_cells(ci: CanvasItem, world: Node, explored: Explored, px: float,
		centre := Vector2.ZERO, within := 0.0) -> void:
	var map: DungeonMap = explored.map
	var fov: Fov = world.fov
	var list: Array[Vector2i] = explored.cells
	if within > 0.0:
		list = []
		var reach := ceili(within)
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var c := Vector2i(centre) + Vector2i(dx, dy)
				if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(centre) <= within and explored.has(c):
					list.append(c)

	var walls := PackedVector2Array()
	for c in list:
		var kind: int = map.at(c)
		if kind == DungeonMap.T.WALL:
			continue
		var lit := fov.visible_cell(c)
		var color := Color(0.98, 0.76, 0.40, 0.62) if lit else Color(0.60, 0.43, 0.26, 0.46)
		match kind:
			DungeonMap.T.WATER:
				color = Color(GameTheme.ARCANE, 0.85 if lit else 0.55)
			DungeonMap.T.DOOR:
				color = Color(GameTheme.TORCH, 1.0)
			DungeonMap.T.GRASS, DungeonMap.T.HAY:
				color = Color(GameTheme.BILE, 0.7 if lit else 0.42)
		# flagstones: a hair of dark between them
		ci.draw_rect(Rect2(Vector2(c) + Vector2(0.04, 0.04), Vector2(0.92, 0.92)), color)
		var at := Vector2(c)
		for side: Array in [[Vector2i.UP, Vector2(0, 0), Vector2(1, 0)], [Vector2i.DOWN, Vector2(0, 1), Vector2(1, 1)],
				[Vector2i.LEFT, Vector2(0, 0), Vector2(0, 1)], [Vector2i.RIGHT, Vector2(1, 0), Vector2(1, 1)]]:
			var n: Vector2i = c + side[0]
			if n.x < 0 or n.y < 0 or n.x >= map.w or n.y >= map.h or map.at(n) == DungeonMap.T.WALL:
				walls.append(at + side[1])
				walls.append(at + side[2])
	if not walls.is_empty():
		ci.draw_multiline(walls, BRASS, maxf(2.0, px * 0.16) / px)


## Stairs, loot, monsters and you.
static func paint_marks(ci: CanvasItem, world: Node, explored: Explored, to_px: Transform2D, dot: float,
		centre := Vector2.ZERO, within := 0.0) -> void:
	var map: DungeonMap = explored.map
	var fov: Fov = world.fov
	var half := Vector2(0.5, 0.5)
	var near := func(c: Vector2i) -> bool: return within <= 0.0 or (Vector2(c) + half).distance_to(centre) <= within
	var pulse := 1.0 + 0.18 * sin(Time.get_ticks_msec() * 0.005)
	if explored.has(map.exit) and near.call(map.exit):
		var p := to_px * (Vector2(map.exit) + half)
		_mark(ci, [p + Vector2(0, -dot * 1.9) * pulse, p + Vector2(dot * 1.6, dot) * pulse, p + Vector2(-dot * 1.6, dot) * pulse], EXIT)
	for l: Node3D in ci.get_tree().get_nodes_in_group(&"loot"):
		var c := map.cell_of(l.global_position)
		if l.visible and fov.visible_cell(c) and near.call(c):
			var p := to_px * (Vector2(c) + half)
			_mark(ci, [p + Vector2(0, -dot), p + Vector2(dot, 0), p + Vector2(0, dot), p + Vector2(-dot, 0)], Color("9be15d"))
	for m in world.creatures:
		if m.alive() and m is Monster and not m.disguised and fov.visible_cell(m.cell()) and near.call(m.cell()):
			var p := to_px * (Vector2(m.cell()) + half)
			ci.draw_circle(p, dot * 1.15, Color.BLACK)
			ci.draw_circle(p, dot * 0.85, Color(1.0, 0.25, 0.2))
	# you: an arrow pointing the way you face
	var pl: Player = world.player
	var at := to_px * Vector2(pl.global_position.x, pl.global_position.z)
	var f := to_px.basis_xform(Vector2(-pl.global_basis.z.x, -pl.global_basis.z.z)).normalized()
	var r := f.orthogonal()
	_mark(ci, [at + f * dot * 2.2, at - f * dot * 1.2 + r * dot * 1.3, at - f * dot * 0.4, at - f * dot * 1.2 - r * dot * 1.3], Color("fff1d6"))


## A filled shape with an ink edge.
static func _mark(ci: CanvasItem, points: Array, color: Color) -> void:
	var pts := PackedVector2Array(points)
	var edge := pts.duplicate()
	edge.append(pts[0])
	ci.draw_polyline(edge, Color.BLACK, 5.0, true)
	ci.draw_colored_polygon(pts, color)
