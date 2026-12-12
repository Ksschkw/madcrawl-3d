class_name Minimap
extends FloatingView
## The dial in the top right, always there: the floor round you, turning as you turn, with the
## floor number, gold and keys hung under it (docs/plan/02 §7.2, as changed by the owner
## 2026-12-07).

const PX := Vector2i(440, 520)


class Face extends Control:
	const CENTRE := Vector2(220, 198)
	const R := 180.0
	const CELLS := 11.0          ## from you to the rim

	var world: Node
	var explored: Explored
	var t := 0.0

	func _draw() -> void:
		if world == null or explored == null:
			return
		var player: Player = world.player
		var heading := player.rotation.y
		draw_circle(CENTRE, R, Color(0.035, 0.02, 0.025, 0.99))

		var px := (R - 8.0) / CELLS
		var here := Vector2(player.global_position.x, player.global_position.z)
		var to_px := Transform2D(heading, CENTRE) * Transform2D(0.0, Vector2(px, px), 0.0, -here * px)
		MapArt.paint(self, world, explored, to_px, 10.0, here, CELLS - 0.8)

		# the rim: a dark band that hides the ragged edge, brass either side, notches
		draw_arc(CENTRE, R, 0, TAU, 96, Color(0.06, 0.035, 0.03, 0.99), 24.0, true)
		draw_arc(CENTRE, R + 12, 0, TAU, 96, MapArt.BRASS, 3.5, true)
		draw_arc(CENTRE, R - 12, 0, TAU, 96, Color(MapArt.BRASS, 0.85), 2.0, true)
		for k in 24:
			var d := Vector2.from_angle(heading + TAU * k / 24.0)
			var long := 8.0 if k % 6 == 0 else 4.0
			draw_line(CENTRE + d * (R - long), CENTRE + d * (R + long), Color(MapArt.BRASS, 0.8), 2.0, true)
		# north rides round the rim
		var north := CENTRE + Vector2.UP.rotated(heading) * R
		draw_circle(north, 19.0, Color(0.06, 0.035, 0.03))
		draw_arc(north, 19.0, 0, TAU, 28, MapArt.BRASS, 3.0, true)
		_centred("N", north + Vector2(0, 11), 30, GameTheme.TORCH)

		# the floor, on a bold ribbon banner
		var banner := PackedVector2Array([Vector2(56, 402), Vector2(384, 402), Vector2(364, 430), Vector2(384, 458),
			Vector2(56, 458), Vector2(76, 430)])
		draw_colored_polygon(banner, Color(0.36, 0.07, 0.06, 0.98))
		banner.append(banner[0])
		draw_polyline(banner, MapArt.BRASS, 3.5, true)
		_centred("FLOOR %d / %d" % [Run.depth, Run.MAX_DEPTH], Vector2(220, 444), 42, GameTheme.RUNE)
		_count(&"gold", player.gold, Vector2(138, 491), GameTheme.TORCH)
		_count(&"key", player.keys, Vector2(302, 491), GameTheme.RUNE if player.keys > 0 else Color(1, 0.94, 0.84, 0.45))

	func _count(icon: StringName, n: int, at: Vector2, color: Color) -> void:
		var pill := StyleBoxFlat.new()
		pill.bg_color = Color(0.035, 0.02, 0.025, 0.96)
		pill.border_color = Color(MapArt.BRASS, 0.88)
		pill.set_border_width_all(2)
		pill.set_corner_radius_all(24)
		draw_style_box(pill, Rect2(at - Vector2(75, 24), Vector2(150, 48)))
		draw_texture_rect(GameTheme.icon(icon), Rect2(at - Vector2(58, 18), Vector2(36, 36)), false, color)
		_centred(str(n), at + Vector2(22, 13), 38, color)

	func _centred(text: String, at: Vector2, size_px: int, color: Color) -> void:
		var font := GameTheme.TITLE
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		draw_string_outline(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 9, Color.BLACK)
		draw_string(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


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
		redraw(face)
	_mat.set_shader_parameter(&"opacity", 1.0 if player.hp > 0.0 else 0.0)
	place(real)
