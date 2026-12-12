class_name StairsReveal
extends CanvasLayer
## The moment the way down is first seen: the picture letterboxes, a flash, a flight of steps
## builds itself under a turning sunburst and the words drop in letter by letter. Plays over
## the game (which slows for it) and leaves by itself.

var title := "THE WAY DOWN"
var sub := ""
var tint := MapArt.EXIT


static func show_for(where: Node, title_: String, sub_: String, tint_: Color) -> void:
	var r := StairsReveal.new()
	r.title = title_
	r.sub = sub_
	r.tint = tint_
	where.add_child(r)


func _ready() -> void:
	layer = 13
	add_to_group(&"stairs_reveal")
	var face := Face.new()
	face.says = self
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(face)


class Face extends Control:
	var says: StairsReveal
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta / maxf(Engine.time_scale, 0.05)     # real time: the game is slowed
		if _t > 3.0:
			says.queue_free()
		queue_redraw()

	func _draw() -> void:
		var tint := says.tint
		var out := clampf((_t - 2.45) / 0.5, 0.0, 1.0)
		var fade := 1.0 - out
		var come := ease(clampf(_t / 0.35, 0.0, 1.0), 0.35)
		if _t < 0.35:
			draw_rect(Rect2(Vector2.ZERO, size), Color(tint, 0.28 * (1.0 - _t / 0.35)))
		var bar := size.y * 0.085 * come * fade
		for y: float in [0.0, size.y - bar]:
			draw_rect(Rect2(0, y, size.x, bar), Color(0.02, 0.01, 0.02, 0.96))
		draw_line(Vector2(0, bar), Vector2(size.x, bar), Color(tint, 0.8 * fade), 3.0)
		draw_line(Vector2(0, size.y - bar), Vector2(size.x, size.y - bar), Color(tint, 0.8 * fade), 3.0)

		var c := Vector2(size.x * 0.5, size.y * 0.3)
		for i in 24:
			var a := TAU * i / 24.0 + _t * 0.3
			var long := (420.0 if i % 2 == 0 else 270.0) * come
			draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - 0.05) * long, c + Vector2.from_angle(a + 0.05) * long]),
				PackedColorArray([Color(tint, 0.3 * fade), Color(tint, 0.0), Color(tint, 0.0)]))
		# the steps, one after another, each dropping into place
		for i in 5:
			var k := clampf((_t - 0.1 - i * 0.11) / 0.18, 0.0, 1.0)
			if k <= 0.0:
				continue
			var step := Rect2(c.x - 80 + i * 32, c.y - 130 + i * 14 - (1.0 - k) * 26, 32, 72 - i * 14)
			draw_rect(Rect2(step.position + Vector2(4, 5), step.size), Color(0, 0, 0, 0.45 * k * fade))
			draw_rect(step, Color(tint.darkened(i * 0.11), k * fade))
			draw_rect(step, Color(0.02, 0.06, 0.05, k * fade), false, 3.0)

		var font := GameTheme.TITLE
		var fs := 72
		var wide := font.get_string_size(says.title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := c.x - wide * 0.5
		for i in says.title.length():
			var letter := says.title[i]
			var k := clampf((_t - 0.3 - i * 0.04) / 0.22, 0.0, 1.0)
			if k > 0.0:
				var at := Vector2(x, c.y + 26 - (1.0 - ease(k, 0.3)) * 80.0 - out * 30.0)
				draw_char_outline(font, at, letter, fs, 20, Color(0.02, 0.07, 0.05, k * fade))
				draw_char(font, at, letter, fs, Color(tint.lightened(0.45), k * fade))
			x += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var sweep := ease(clampf((_t - 0.7) / 0.35, 0.0, 1.0), 0.35)
		var half := (wide * 0.5 + 30.0) * sweep
		draw_line(c + Vector2(-half, 48), c + Vector2(half, 48), Color(MapArt.BRASS, fade), 4.0, true)
		for s: float in [-1.0, 1.0]:
			var tip := c + Vector2(s * half, 48)
			draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -8), tip + Vector2(s * 14, 0), tip + Vector2(0, 8)]), Color(MapArt.BRASS, sweep * fade))
		var small := clampf((_t - 0.95) / 0.3, 0.0, 1.0)
		var body := GameTheme.body(800)
		var w2 := body.get_string_size(says.sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_string_outline(body, c + Vector2(-w2 * 0.5, 88), says.sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color(0, 0, 0, 0.9 * small * fade))
		draw_string(body, c + Vector2(-w2 * 0.5, 88), says.sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("fff1d6", small * fade))
