class_name Toast
extends InkPanel
## A small note that slides in from the right, stays 3 s and goes (docs/plan/02 §2).
## Put it in a VBoxContainer anchored to the right edge.


func _init(text: String, icon_id: StringName = &"", seconds := 3.0) -> void:
	super()
	theme = GameTheme.make()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_END
	var row := HBoxContainer.new()
	add_child(row)
	if icon_id != &"":
		var pic := TextureRect.new()
		pic.texture = GameTheme.icon(icon_id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.custom_minimum_size = Vector2(28, 28)
		pic.modulate = GameTheme.INK
		row.add_child(pic)
	row.add_child(GameTheme.label(text, &"Bold"))
	set_meta(&"seconds", seconds)


func _ready() -> void:
	super()
	modulate.a = 0.0
	offset_transform_position = Vector2(80, 0)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(self, ^"offset_transform_position", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, ^"modulate:a", 1.0, 0.15)
	tw.tween_interval(get_meta(&"seconds"))
	tw.tween_property(self, ^"offset_transform_position", Vector2(80, 0), 0.18).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, ^"modulate:a", 0.0, 0.18)
	tw.tween_callback(queue_free)
