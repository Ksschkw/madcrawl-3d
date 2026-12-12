class_name Automap
extends Control
## The whole of what you have explored. M conjures it as a spell circle (docs/plan/02 §7.2),
## drawn in rune-light on the black disc.

signal wants_close

const SIDE := 700.0          ## the square of the map inside the disc

var world: Node
var explored: Explored
var _t := 0.0


func setup(w: Node, data: Explored) -> void:
	world = w
	explored = data
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func raw_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode in [KEY_M, KEY_ESCAPE, KEY_TAB]:
		wants_close.emit()
		return true
	return false


func _process(delta: float) -> void:
	_t -= delta / maxf(Engine.time_scale, 0.01)
	if _t > 0.0 or explored == null or not SpellCircle.showing():
		return
	_t = 0.1
	queue_redraw()


func _draw() -> void:
	if explored == null:
		return
	var shown := explored.window()
	var scale_px := SIDE / shown.size.x
	var origin := (size - Vector2(SIDE, SIDE)) * 0.5
	var to_px := Transform2D(0.0, Vector2(scale_px, scale_px), 0.0, origin - shown.position * scale_px)
	MapArt.paint(self, world, explored, to_px, clampf(scale_px * 0.45, 9.0, 15.0))
