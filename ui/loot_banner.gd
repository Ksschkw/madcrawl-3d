class_name LootBanner
extends CanvasLayer
## "You got it": a slow sunburst, the thing's name slamming in, and a line of what it can do.
## Plays over the game without stopping it, and leaves by itself.

var head := "NEW WEAPON"
var title := ""
var sub := ""
var tint := Color("ffd24a")


static func show_for(where: Node, head_: String, title_: String, sub_: String, tint_: Color) -> void:
	for old: Node in where.get_tree().get_nodes_in_group(&"loot_banner"):
		old.queue_free()
	var b := LootBanner.new()
	b.head = head_
	b.title = title_
	b.sub = sub_
	b.tint = tint_
	where.add_child(b)


func _ready() -> void:
	layer = 12
	add_to_group(&"loot_banner")
	var face := Face.new()
	face.owner_layer = self
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(face)


class Face extends Control:
	var owner_layer: LootBanner
	var _t := 0.0

	func _process(delta: float) -> void:
		# in real time: the game is slowed while this plays
		_t += delta / maxf(Engine.time_scale, 0.05)
		if _t > 2.0:
			owner_layer.queue_free()
		queue_redraw()

	func _draw() -> void:
		var tint := owner_layer.tint
		var grow := ease(clampf(_t / 0.28, 0.0, 1.0), 0.3)
		var fade := 1.0 - clampf((_t - 1.55) / 0.45, 0.0, 1.0)
		var c := Vector2(size.x * 0.5, size.y * 0.27)
		var reach := 330.0 * grow
		for i in 18:
			var a := TAU * i / 18.0 + _t * 0.35
			var long := reach * (1.0 if i % 2 == 0 else 0.68)
			draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - 0.07) * long, c + Vector2.from_angle(a + 0.07) * long]),
				PackedColorArray([Color(tint, 0.34 * fade), Color(tint, 0.0), Color(tint, 0.0)]))
		for i in 3:
			var ring := (40.0 + i * 34.0) * grow + _t * 26.0
			draw_arc(c, ring, 0, TAU, 72, Color(tint, maxf(0.0, 0.5 - _t * 0.35) * fade), 3.0 - i * 0.7, true)
		var slam := 1.0 + maxf(0.0, 0.2 - _t) * 4.0
		draw_set_transform(c, 0.0, Vector2.ONE * slam)
		_line(GameTheme.TITLE, owner_layer.head, -40.0, 26, Color("fff1d6", fade), fade)
		_line(GameTheme.TITLE, owner_layer.title, 18.0, 62, Color(tint.lightened(0.3), fade), fade)
		if owner_layer.sub != "":
			_line(GameTheme.body(800), owner_layer.sub, 56.0, 20, Color("fff1d6", 0.92 * fade), fade)
		draw_set_transform(Vector2.ZERO)

	func _line(font: Font, text: String, y: float, fs: int, col: Color, fade: float) -> void:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(font, Vector2(-w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.28), Color(0.05, 0.02, 0.06, 0.9 * fade))
		draw_string(font, Vector2(-w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
