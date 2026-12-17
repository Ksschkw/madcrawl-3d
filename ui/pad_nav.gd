class_name PadNav
extends RefCounted
## Moving between the buttons, sliders and ticks of a screen without the mouse: D-pad, left
## stick or arrow keys pick the nearest one that way, A / Cross / Enter presses it, left and
## right nudge a slider. One set of rules for every menu that is made of ordinary controls.

const STICK_DEAD := 0.5
const STICK_REARM := 0.3


## Everything under `root` that can be pressed or changed, in the order it is drawn.
static func controls(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	if root == null:
		return out
	_collect(root, out)
	return out


static func _collect(n: Node, out: Array[Control]) -> void:
	for ch in n.get_children():
		if ch is CanvasItem and not (ch as CanvasItem).visible:
			continue
		if ch is BaseButton:
			if not (ch as BaseButton).disabled and (ch as Control).is_visible_in_tree():
				out.append(ch)
			continue
		if ch is Range and not (ch is ScrollBar):
			if (ch as Control).is_visible_in_tree() and (ch as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
				out.append(ch)
			continue
		_collect(ch, out)


## Puts the highlight on `c` (and makes it able to hold one).
static func focus(c: Control) -> void:
	if c == null or not is_instance_valid(c):
		return
	if c.focus_mode == Control.FOCUS_NONE:
		c.focus_mode = Control.FOCUS_ALL
	c.grab_focus()
	Options.ui_tick(-12.0, 1.5)


## The control nearest to `from` in the direction `dir` (screen space), or the first one.
static func step(root: Node, from: Control, dir: Vector2) -> Control:
	var all := controls(root)
	if all.is_empty():
		return null
	if from == null or not is_instance_valid(from) or not from in all:
		return all[0]
	var at := from.get_global_rect().get_center()
	var best: Control = null
	var best_score := INF
	for c in all:
		if c == from:
			continue
		var to := c.get_global_rect().get_center() - at
		var along := to.dot(dir)
		if along <= 4.0:
			continue
		var across := absf(to.dot(dir.orthogonal()))
		var score := along + across * 2.5
		if score < best_score:
			best_score = score
			best = c
	if best == null:
		# nothing further that way: go round in the drawn order
		var i := all.find(from)
		var by := 1 if dir.x + dir.y > 0.0 else -1
		best = all[posmod(i + by, all.size())]
	return best


## A / Cross / Enter on the highlighted control.
static func press(c: Control) -> void:
	if c == null or not is_instance_valid(c):
		return
	if c is OptionButton:
		var ob := c as OptionButton
		if ob.item_count > 0:
			ob.select(posmod(ob.selected + 1, ob.item_count))
			ob.item_selected.emit(ob.selected)
		return
	if c is BaseButton:
		var b := c as BaseButton
		if b.disabled:
			return
		if b.toggle_mode:
			b.button_pressed = not b.button_pressed
		b.pressed.emit()
		Sfx.play(&"ui_pick", -6.0, 1.1)


## Left / right on a slider moves it a notch. True if it was a slider.
static func nudge(c: Control, by: int) -> bool:
	if not c is Range or not is_instance_valid(c):
		return false
	var r := c as Range
	var notch := r.step if r.step > 0.0 else (r.max_value - r.min_value) / 20.0
	notch = maxf(notch, (r.max_value - r.min_value) / 40.0)
	r.value = clampf(r.value + notch * by, r.min_value, r.max_value)
	Options.ui_tick(-12.0, 1.6)
	return true


## The left stick as single steps: one step per push, and the stick has to come back near the
## middle before the next, so a stick that drifts or was already leaning moves nothing. Keep one
## per screen.
class Repeat:
	var _armed := false

	## The direction to step this frame (zero for none), from the stick of the controller in use.
	func tick(_real: float) -> Vector2:
		var v := Options.stick(Options.active_pad(), false, 0.0)
		if v.length() < STICK_REARM:
			_armed = true
			return Vector2.ZERO
		if not _armed or v.length() < STICK_DEAD:
			return Vector2.ZERO
		_armed = false
		return Vector2(signf(v.x), 0.0) if absf(v.x) > absf(v.y) else Vector2(0.0, signf(v.y))


## For a list or a dial: up or left is back one, down or right is on one, else 0.
static func list_step(d: Vector2) -> int:
	if d == Vector2.ZERO:
		return 0
	return -1 if (d.y < 0.0 or d.x < 0.0) else 1


## The D-pad button or arrow key as a direction, else zero.
static func dir_of(event: InputEvent) -> Vector2:
	if event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_UP: return Vector2.UP
			JOY_BUTTON_DPAD_DOWN: return Vector2.DOWN
			JOY_BUTTON_DPAD_LEFT: return Vector2.LEFT
			JOY_BUTTON_DPAD_RIGHT: return Vector2.RIGHT
	if event is InputEventKey and event.pressed:
		match (event as InputEventKey).physical_keycode:
			KEY_UP: return Vector2.UP
			KEY_DOWN: return Vector2.DOWN
			KEY_LEFT: return Vector2.LEFT
			KEY_RIGHT: return Vector2.RIGHT
	return Vector2.ZERO


static func is_accept(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed:
		return (event as InputEventJoypadButton).button_index == JOY_BUTTON_A
	if event is InputEventKey and event.pressed and not event.echo:
		return (event as InputEventKey).physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	return false
