class_name BigWord
extends Label
## "FLOOR 3", "DOWN", "PARRY": stamps onto the screen askew, holds, fades (docs/plan/02 §2).
## Fill the screen with it and the word sits where its alignment puts it.

var _tween: Tween


func _init() -> void:
	theme = GameTheme.make()
	theme_type_variation = &"Title54"
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_color_override(&"font_color", GameTheme.PAPER)
	add_theme_color_override(&"font_outline_color", GameTheme.INK)
	add_theme_constant_override(&"outline_size", 14)
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	modulate.a = 0.0


func stamp(word: String, seconds := 2.4, color := GameTheme.PAPER) -> void:
	text = word
	add_theme_color_override(&"font_color", color)
	if _tween:
		_tween.kill()
	offset_transform_rotation = deg_to_rad(float(word.hash() % 61) / 10.0 - 3.0)
	offset_transform_scale = Vector2.ONE * 1.6
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_property(self, ^"modulate:a", 1.0, 0.08)
	_tween.parallel().tween_property(self, ^"offset_transform_scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(seconds)
	_tween.tween_property(self, ^"modulate:a", 0.0, 0.4)
