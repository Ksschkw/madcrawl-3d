class_name Meter
extends Control
## An ink-bordered bar with a pale "ghost" that drains 0.4 s after the real value drops
## (docs/plan/02 §2).

var fill := GameTheme.BLOOD
var _value := 1.0
var _ghost := 1.0
var _wait := 0.0


func _init(color := GameTheme.BLOOD, min_size := Vector2(240, 18)) -> void:
	fill = color
	custom_minimum_size = min_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func set_value(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if v < _value:
		_wait = 0.4
	else:
		_ghost = maxf(_ghost, v)
	_value = v
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	# real seconds, even while a menu has slowed the world
	var real := delta / maxf(Engine.time_scale, 0.01)
	_wait -= real
	if _wait <= 0.0:
		_ghost = move_toward(_ghost, _value, real * 1.5)
	if is_equal_approx(_ghost, _value):
		set_process(false)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), GameTheme.INK)
	var inner := Rect2(Vector2(4, 4), size - Vector2(8, 8))
	draw_rect(inner, Color(0.2, 0.14, 0.12))
	draw_rect(Rect2(inner.position, Vector2(inner.size.x * _ghost, inner.size.y)), Color(1, 0.94, 0.85, 0.85))
	draw_rect(Rect2(inner.position, Vector2(inner.size.x * _value, inner.size.y)), fill)
