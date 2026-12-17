class_name KeyHint
extends HBoxContainer
## A key cap and what it does: [E] use (docs/plan/02 §2).


class KeyCap extends PanelContainer:
	const KEY_FACE := Color("faf3e0")
	const KEY_LIP := Color("9e8c68")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(32, 0)
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 8
		empty.content_margin_right = 8
		empty.content_margin_top = 3
		empty.content_margin_bottom = 7
		add_theme_stylebox_override(&"panel", empty)

	func _draw() -> void:
		if size.x < 4.0 or size.y < 8.0:
			return
		var lip := StyleBoxFlat.new()
		lip.bg_color = KEY_LIP
		lip.border_color = GameTheme.INK
		lip.set_border_width_all(2)
		lip.set_corner_radius_all(6)
		draw_style_box(lip, Rect2(Vector2(0, 2), size - Vector2(0, 2)))

		var face := StyleBoxFlat.new()
		face.bg_color = KEY_FACE
		face.border_color = GameTheme.INK
		face.set_border_width_all(2)
		face.set_corner_radius_all(6)
		draw_style_box(face, Rect2(Vector2.ZERO, size - Vector2(0, 4)))

		draw_line(Vector2(6, 3.5), Vector2(size.x - 6, 3.5), Color(1.0, 1.0, 1.0, 0.8), 2.0, true)


func _init(key: String, what := "") -> void:
	add_theme_constant_override(&"separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := KeyCap.new()
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := GameTheme.label(key, &"Bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override(&"font_size", 16)
	l.add_theme_color_override(&"font_color", GameTheme.INK)
	cap.add_child(l)
	add_child(cap)
	if what != "":
		var desc := GameTheme.label(what, &"Small")
		desc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(desc)


## Colours the words after the cap: dark ink on paper, or pale with a dark edge on a dark ground.
func tint(col: Color, edged := false) -> KeyHint:
	for ch in get_children():
		if ch is Label:
			var l := ch as Label
			l.add_theme_color_override(&"font_color", col)
			l.theme_type_variation = &"Bold"
			l.add_theme_font_size_override(&"font_size", 19)
			if edged:
				l.add_theme_constant_override(&"outline_size", 6)
				l.add_theme_color_override(&"font_outline_color", Color(0.04, 0.02, 0.05, 0.95))
	return self
