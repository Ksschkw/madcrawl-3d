class_name StatusRow
extends Control
## The statuses on someone: an icon each, in a ring that drains with the time left
## (docs/plan/02 §2). Give it the StatusSet and it keeps up.

const CELL := 46.0

var statuses: StatusSet
var _longest := {}      ## id -> the most time seen, which is the full ring
var _since := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(CELL, CELL)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_since += delta
	if _since >= 0.1 * Engine.time_scale:
		_since = 0.0
		queue_redraw()


func _draw() -> void:
	if statuses == null:
		return
	var x := 0.0
	for id: StringName in statuses.active:
		var def: Dictionary = Defs.statuses[id]
		var left: float = statuses.active[id].t
		_longest[id] = maxf(left, _longest.get(id, 0.0))
		var c := Vector2(x + CELL * 0.5, CELL * 0.5)
		var color: Color = def.color
		draw_circle(c, CELL * 0.46, GameTheme.DISC)
		var share: float = 1.0 if def.secs > 9000.0 else clampf(left / maxf(_longest[id], 0.01), 0.0, 1.0)
		draw_arc(c, CELL * 0.43, -PI / 2, -PI / 2 + TAU * share, 32, color, 3.0, true)
		draw_texture_rect(GameTheme.icon(def.icon), Rect2(c - Vector2(13, 13), Vector2(26, 26)), false, color)
		x += CELL + 4.0
	for id: StringName in _longest.keys():
		if not statuses.has(id):
			_longest.erase(id)
	custom_minimum_size.x = maxf(CELL, x)
