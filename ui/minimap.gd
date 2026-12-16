class_name Minimap
extends FloatingView
## The dial in the top right, always there: the floor round you, turning as you turn, with the
## floor number, gold and keys hung under it (docs/plan/02 §7.2, as changed by the owner
## 2026-12-07).

const PX := Vector2i(440, 520)


## Three layers: the dark disc, the floor and walls (drawn only when something new is in
## sight, then just turned and slid under you), and everything that sits on top.
class Face extends Control:
	const CENTRE := Vector2(220, 198)
	const R := 180.0
	const CELLS := 11.0          ## from you to the rim
	const PPC := (R - 8.0) / CELLS

	var world: Node
	var explored: Explored
	var t := 0.0
	var ground := Node2D.new()
	var front := Control.new()
	var _drawn := ""

	func _ready() -> void:
		add_child(ground)
		front.size = size
		add_child(front)
		ground.draw.connect(_draw_ground)
		front.draw.connect(_draw_front)

	## Call in place of queue_redraw.
	func refresh() -> void:
		if world == null or explored == null:
			return
		var player: Player = world.player
		var here := Vector2(player.global_position.x, player.global_position.z)
		ground.transform = Transform2D(player.rotation.y, CENTRE) * Transform2D(0.0, Vector2(PPC, PPC), 0.0, -here * PPC)
		var key := "%s %d %d" % [Vector2i(here), explored.cells.size(), world.fov._open_doors]
		if key != _drawn:
			_drawn = key
			ground.queue_redraw()
		front.queue_redraw()

	func _draw() -> void:
		draw_circle(CENTRE, R, Color(0.035, 0.02, 0.025, 0.99))

	func _draw_ground() -> void:
		var here := Vector2(world.player.global_position.x, world.player.global_position.z)
		# a little short of the rim, so sliding by part of a cell never carries it outside
		MapArt.paint_cells(ground, world, explored, PPC, Vector2(Vector2i(here)) + Vector2(0.5, 0.5), CELLS - 1.0)

	func _draw_front() -> void:
		var player: Player = world.player
		var heading := player.rotation.y
		var here := Vector2(player.global_position.x, player.global_position.z)
		var to_px := Transform2D(heading, CENTRE) * Transform2D(0.0, Vector2(PPC, PPC), 0.0, -here * PPC)
		MapArt.paint_marks(front, world, explored, to_px, 10.0, here, CELLS - 0.8)

		# the rim: a dark band that hides the ragged edge, brass either side, notches
		front.draw_arc(CENTRE, R, 0, TAU, 96, Color(0.06, 0.035, 0.03, 0.99), 24.0, true)
		front.draw_arc(CENTRE, R + 12, 0, TAU, 96, MapArt.BRASS, 3.5, true)
		front.draw_arc(CENTRE, R - 12, 0, TAU, 96, Color(MapArt.BRASS, 0.85), 2.0, true)
		for k in 24:
			var d := Vector2.from_angle(heading + TAU * k / 24.0)
			var long := 8.0 if k % 6 == 0 else 4.0
			front.draw_line(CENTRE + d * (R - long), CENTRE + d * (R + long), Color(MapArt.BRASS, 0.8), 2.0, true)
		# north rides round the rim
		var north := CENTRE + Vector2.UP.rotated(heading) * R
		front.draw_circle(north, 19.0, Color(0.06, 0.035, 0.03))
		front.draw_arc(north, 19.0, 0, TAU, 28, MapArt.BRASS, 3.0, true)
		_centred("N", north + Vector2(0, 11), 30, GameTheme.TORCH)

		# blue pointer to stairs when seen; gold pointers to locked doors
		if explored.has(world.map.exit):
			var sp := to_px * (Vector2(world.map.exit) + Vector2(0.5, 0.5))
			_rim_pointer(sp - CENTRE, Color(0.28, 0.78, 1.0))
		var seen_doors := {}
		for dw: Node in world.view.doors.values():
			if dw is Doorway and not seen_doors.has(dw):
				seen_doors[dw] = true
				var door := dw as Doorway
				if door.kind == &"vault" and not door._gone:
					var dp := to_px * Vector2(door.global_position.x, door.global_position.z)
					_rim_pointer(dp - CENTRE, Color(1.0, 0.82, 0.22))

		# the floor, on a bold ribbon banner
		var banner := PackedVector2Array([Vector2(56, 402), Vector2(384, 402), Vector2(364, 430), Vector2(384, 458),
			Vector2(56, 458), Vector2(76, 430)])
		front.draw_colored_polygon(banner, Color(0.36, 0.07, 0.06, 0.98))
		banner.append(banner[0])
		front.draw_polyline(banner, MapArt.BRASS, 3.5, true)
		_centred("FLOOR %d / %d" % [Run.depth, Run.MAX_DEPTH], Vector2(220, 444), 42, GameTheme.RUNE)
		_count(&"gold", player.gold, Vector2(138, 491), GameTheme.TORCH)
		_count(&"key", player.keys, Vector2(302, 491), GameTheme.RUNE if player.keys > 0 else Color(1, 0.94, 0.84, 0.45))

	func _rim_pointer(offset: Vector2, color: Color) -> void:
		if offset.length_squared() < 4.0:
			return
		var dir := offset.normalized()
		var side := dir.orthogonal()
		var tip := CENTRE + dir * (R + 8.0)
		var base := CENTRE + dir * (R - 14.0)
		var pts := PackedVector2Array([tip, base + side * 10.0, base - side * 10.0])
		var edge := pts.duplicate()
		edge.append(pts[0])
		front.draw_colored_polygon(pts, color)
		front.draw_polyline(edge, Color.BLACK, 3.0, true)


	func _count(icon: StringName, n: int, at: Vector2, color: Color) -> void:
		var pill := StyleBoxFlat.new()
		pill.bg_color = Color(0.035, 0.02, 0.025, 0.96)
		pill.border_color = Color(MapArt.BRASS, 0.88)
		pill.set_border_width_all(2)
		pill.set_corner_radius_all(24)
		front.draw_style_box(pill, Rect2(at - Vector2(75, 24), Vector2(150, 48)))
		front.draw_texture_rect(GameTheme.icon(icon), Rect2(at - Vector2(58, 18), Vector2(36, 36)), false, color)
		_centred(str(n), at + Vector2(22, 13), 38, color)

	func _centred(text: String, at: Vector2, size_px: int, color: Color) -> void:
		var font := GameTheme.TITLE
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		front.draw_string_outline(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 9, Color.BLACK)
		front.draw_string(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


var face: Face
var explored: Explored
var _wait := 0.0
var _web := OS.has_feature("web")
var _was := ""


func _init(the_player: Player, data: Explored) -> void:
	player = the_player
	explored = data
	side = 1.0
	lean = Vector2(7.0, 12.0)
	tall_share = 0.32


func _ready() -> void:
	face = Face.new()
	face.world = player.world
	face.explored = explored
	hang(face, PX)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	visible = shown_now()
	if not visible:
		return
	face.t += real
	# at once when you move or turn (up to 30 a second), else ten times a second for the marks
	_wait -= real
	var key := "%.2f %.1f %.1f %d %d" % [player.rotation.y, player.global_position.x, player.global_position.z,
		player.gold, player.keys]
	# in the browser every redraw of the dial is dear: 8 a second is plenty there
	if _wait <= 0.0 or (not _web and key != _was and _wait <= 0.067):
		_wait = 0.125 if _web else 0.1
		_was = key
		face.refresh()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_mat.set_shader_parameter(&"opacity", 1.0 if player.hp > 0.0 else 0.0)
	place(real)
