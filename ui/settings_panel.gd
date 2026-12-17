class_name SettingsPanel
extends PanelContainer
## The settings, in four tabs: Gameplay, Audio, Video and Controller. One row is highlighted at a
## time: the D-pad, the left stick or the arrow keys move it, left and right change the row's value,
## A / Enter flips or presses it, LB / RB or Q / E change tab, and the mouse clicks and drags.
## The title screen and the pause menu both show it, so a change made in either is the same change.

signal back_requested

const TABS := ["Gameplay", "Audio", "Video", "Controller"]
const TEXT := Color("fff1d6")
const VALUE := Color("ffd98a")
const DIM := Color("b9ab95")
const ROW := Color("241a2c")
const ROW_ON := Color("4a3418")

var _tab := 0
var _row := -1                ## the highlighted row of the open tab; -1 is the tab bar itself
var _rows: Array[Dictionary] = []
var _tab_btns: Array[Button] = []
var _list: VBoxContainer
var _scroll: ScrollContainer
var _hint: Label
var _live: Label
var _repeat := PadNav.Repeat.new()
var _list_height := 420.0
var _dragging: Dictionary = {}


## `list_height` is how tall the rows may get before they scroll.
func _init(list_height := 420.0) -> void:
	_list_height = list_height


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(640, 0)
	add_theme_stylebox_override(&"panel", _box(Color("140f19", 0.98), MapArt.BRASS, 3, 12, 18))
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 10)
	add_child(col)

	var head := Control.new()
	head.custom_minimum_size = Vector2(0, 46)
	head.draw.connect(func() -> void:
		Scrawl.draw(head, "SETTINGS", head.size * 0.5, 32.0, Color(1.0, 0.82, 0.38), 0, 0.1))
	col.add_child(head)

	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override(&"separation", 6)
	col.add_child(bar)
	for i in TABS.size():
		var b := Button.new()
		b.text = TABS[i]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(138, 40)
		b.add_theme_font_override(&"font", GameTheme.body(800))
		b.add_theme_font_size_override(&"font_size", 19)
		var at := i
		b.pressed.connect(func() -> void: _open_tab(at, true))
		bar.add_child(b)
		_tab_btns.append(b)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(600, 120)
	col.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 6)
	_scroll.add_child(_list)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 10)
	col.add_child(foot)
	_hint = Label.new()
	_hint.add_theme_font_override(&"font", GameTheme.body(700))
	_hint.add_theme_font_size_override(&"font_size", 16)
	_hint.add_theme_color_override(&"font_color", DIM)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(_hint)
	var back := Button.new()
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(130, 40)
	back.add_theme_font_override(&"font", GameTheme.body(800))
	back.pressed.connect(func() -> void: back_requested.emit())
	foot.add_child(back)
	_style_button(back, false)
	set_meta(&"back", back)

	var tick := Timer.new()
	tick.wait_time = 0.1
	tick.autostart = true
	tick.process_mode = Node.PROCESS_MODE_ALWAYS
	tick.timeout.connect(_refresh_live)
	add_child(tick)
	_open_tab(0, false)


# ---------------------------------------------------------------- the rows of each tab

func _build_tab() -> void:
	for ch in _list.get_children():
		ch.queue_free()
	_rows.clear()
	_live = null
	var o: Dictionary = Profile.data.options
	match TABS[_tab]:
		"Gameplay":
			_toggle("Longer parry window", "More time to block a blow as it lands.", o, "parry_assist", false, _player_changed)
			_toggle("Hold to keep swinging", "Keep the attack button down to swing again and again.", o, "hold_repeat", false, _player_changed)
			_slider("Mouse look speed", "How far the view turns for each move of the mouse.", o, "sens", 0.001, 0.006, 0.0025, 0.00025,
				func(v: float) -> String: return "%d%%" % roundi(v / 0.0025 * 100.0), _player_changed)
		"Audio":
			_slider("Volume", "Everything you hear.", o, "volume", 0.0, 1.0, 0.8, 0.05, _percent, func() -> void: Options.sound())
			_slider("Cave ambience", "The low wind and drip under everything else.", o, "ambience", 0.0, 1.0, 1.0, 0.05, _percent, func() -> void: Options.sound())
		"Video":
			if not OS.has_feature("web"):
				_toggle("Fullscreen", "Fill the whole screen.", o, "fullscreen", false, func() -> void: Options.video())
			_slider("Screen shake", "How hard the view jolts when you hit or are hit.", o, "shake", 0.0, 1.0, 1.0, 0.1, _percent, func() -> void: Options.video())
		"Controller":
			_choice("Button pictures", "Which controller's buttons the game shows.", o, "pad_style",
				["auto", "xbox", "dualshock"], ["Auto", "Xbox", "PlayStation"], func() -> void: Options.apply_controller())
			_slider("Look speed", "How fast the view turns with the stick.", o, "pad_sens", 1.0, 5.0, 2.6, 0.2,
				func(v: float) -> String: return "%.1f" % v, _player_changed)
			_toggle("Invert look up and down", "Push up to look down.", o, "pad_invert_y", false, _player_changed)
			_toggle("Vibration", "The controller shakes on big hits.", o, "pad_rumble", true, _player_changed)
			_toggle("Swap sticks", "The left stick looks and the right stick walks.", o, "pad_swap_sticks", false, _pad_changed)
			_slider("Left stick dead zone", "How far the left stick must lean before it counts. Raise it if that stick drifts.", o, "pad_dead_left", 0.08, 0.85, Options.dead_left, 0.01,
				func(v: float) -> String: return "%.2f" % v, _pad_changed)
			_slider("Right stick dead zone", "The same for the right stick. Raise it if the view turns by itself.", o, "pad_dead_right", 0.08, 0.85, Options.dead_right, 0.01,
				func(v: float) -> String: return "%.2f" % v, _pad_changed)
			_button("Set dead zones from my sticks", "Let go of both sticks, then press this: each dead zone is set just past where its stick rests.", _measure_drift)
			_live = Label.new()
			_live.add_theme_font_override(&"font", GameTheme.body(800))
			_live.add_theme_font_size_override(&"font_size", 17)
			_live.add_theme_color_override(&"font_color", VALUE)
			_live.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_list.add_child(_live)
			_refresh_live()
	_paint_rows()


func _toggle(text: String, note: String, o: Dictionary, key: String, default: bool, then: Callable) -> void:
	var r := _row_box(text, note)
	var val := _value_label(r)
	var row := {"kind": &"toggle", "box": r, "note": note, "val": val}
	row["show"] = func() -> void: val.text = "On" if bool(o.get(key, default)) else "Off"
	row["change"] = func(_by: int) -> void:
		o[key] = not bool(o.get(key, default))
		then.call()
	_add(row)


func _slider(text: String, note: String, o: Dictionary, key: String, from: float, to: float, default: float, step: float, fmt: Callable, then: Callable) -> void:
	var r := _row_box(text, note)
	var track := Control.new()
	track.custom_minimum_size = Vector2(170, 26)
	track.mouse_filter = Control.MOUSE_FILTER_STOP
	(r.get_meta(&"line") as HBoxContainer).add_child(track)
	var val := _value_label(r)
	val.custom_minimum_size.x = 62
	var row := {"kind": &"slider", "box": r, "note": note, "val": val}
	var get_v := func() -> float: return clampf(float(o.get(key, default)), from, to)
	var set_v := func(v: float) -> void:
		o[key] = clampf(snappedf(v, step), from, to)
		then.call()
		track.queue_redraw()
	track.draw.connect(func() -> void:
		var f := inverse_lerp(from, to, get_v.call())
		var y := track.size.y * 0.5
		track.draw_line(Vector2(6, y), Vector2(track.size.x - 6, y), Color("3b2f45"), 8.0, true)
		track.draw_line(Vector2(6, y), Vector2(lerpf(6.0, track.size.x - 6.0, f), y), MapArt.BRASS, 8.0, true)
		track.draw_circle(Vector2(lerpf(6.0, track.size.x - 6.0, f), y), 10.0, TEXT, true, -1.0, true)
		track.draw_circle(Vector2(lerpf(6.0, track.size.x - 6.0, f), y), 10.0, MapArt.BRASS, false, 2.0, true))
	track.gui_input.connect(func(ev: InputEvent) -> void:
		var drag := false
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			drag = mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed
		elif ev is InputEventMouseMotion:
			drag = ((ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
		if drag:
			_focus(_rows.find(row))
			var x: float = (ev as InputEventMouse).position.x
			set_v.call(lerpf(from, to, clampf((x - 6.0) / maxf(track.size.x - 12.0, 1.0), 0.0, 1.0)))
			row.show.call())
	row["show"] = func() -> void:
		val.text = fmt.call(get_v.call())
		track.queue_redraw()
	row["change"] = func(by: int) -> void:
		if by != 0:
			set_v.call(get_v.call() + step * by)
	_add(row)


func _choice(text: String, note: String, o: Dictionary, key: String, ids: Array, names: Array, then: Callable) -> void:
	var r := _row_box(text, note)
	var val := _value_label(r)
	val.custom_minimum_size.x = 150
	var row := {"kind": &"choice", "box": r, "note": note, "val": val}
	row["show"] = func() -> void:
		var i := maxi(ids.find(String(o.get(key, ids[0]))), 0)
		val.text = "<  %s  >" % names[i]
	row["change"] = func(by: int) -> void:
		var i := maxi(ids.find(String(o.get(key, ids[0]))), 0)
		o[key] = ids[posmod(i + (by if by != 0 else 1), ids.size())]
		then.call()
	_add(row)


func _button(text: String, note: String, then: Callable) -> void:
	var r := _row_box(text, note)
	(r.get_meta(&"name") as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := {"kind": &"button", "box": r, "note": note}
	row["show"] = func() -> void: pass
	row["change"] = func(by: int) -> void:
		if by == 0:
			then.call()
	_add(row)


func _row_box(text: String, note: String) -> PanelContainer:
	var r := PanelContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	r.tooltip_text = ""
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(line)
	var name_l := Label.new()
	name_l.text = text
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.add_theme_font_override(&"font", GameTheme.body(800))
	name_l.add_theme_font_size_override(&"font_size", 20)
	name_l.add_theme_color_override(&"font_color", TEXT)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(name_l)
	r.set_meta(&"line", line)
	r.set_meta(&"name", name_l)
	_list.add_child(r)
	return r


func _value_label(r: PanelContainer) -> Label:
	var val := Label.new()
	val.custom_minimum_size = Vector2(70, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_override(&"font", GameTheme.body(900))
	val.add_theme_font_size_override(&"font_size", 20)
	val.add_theme_color_override(&"font_color", VALUE)
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(r.get_meta(&"line") as HBoxContainer).add_child(val)
	return val


func _add(row: Dictionary) -> void:
	_rows.append(row)
	var box: PanelContainer = row.box
	box.mouse_entered.connect(func() -> void: _focus(_rows.find(row), false))
	box.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			var by := 0
			var bi := (ev as InputEventMouseButton).button_index
			if bi == MOUSE_BUTTON_WHEEL_UP or bi == MOUSE_BUTTON_WHEEL_DOWN:
				return
			if bi == MOUSE_BUTTON_RIGHT:
				by = -1
			elif row.kind == &"choice" or row.kind == &"toggle":
				by = 1
			_focus(_rows.find(row))
			if row.kind != &"slider":
				_change(0 if row.kind == &"button" else by))
	row.show.call()


# ---------------------------------------------------------------- moving about

func _open_tab(i: int, sound: bool) -> void:
	_tab = posmod(i, TABS.size())
	for k in _tab_btns.size():
		_style_button(_tab_btns[k], k == _tab)
	if sound:
		Options.ui_tick(-10.0, 1.3)
	_build_tab()
	_row = 0 if Options.using_controller() and not _rows.is_empty() else -1
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_scroll.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y + 4.0, _list_height)
	_paint_rows()


func _focus(i: int, sound := true) -> void:
	if i == _row or i < -1 or i >= _rows.size():
		return
	_row = i
	if sound:
		Options.ui_tick(-12.0, 1.5)
	_paint_rows()
	if _row >= 0:
		_scroll.ensure_control_visible(_rows[_row].box)


func _change(by: int) -> void:
	if _row < 0 or _row >= _rows.size():
		return
	var row: Dictionary = _rows[_row]
	row.change.call(by)
	row.show.call()
	Sfx.play(&"ui_pick", -10.0, 1.2 + 0.05 * by)


func _paint_rows() -> void:
	for i in _rows.size():
		var on := i == _row
		var box: PanelContainer = _rows[i].box
		box.add_theme_stylebox_override(&"panel", _box(ROW_ON if on else ROW, GameTheme.TORCH if on else Color("3b2f45"), 2, 8, 12))
	var pad := Options.using_controller()
	var note := "" if _row < 0 else String(_rows[_row].note)
	var how := ("%s change tab   D-pad move   %s back" % [Options.btn_short(&"tabs"), Options.btn_short(&"back")]) if pad \
		else "Q / E change tab   arrows move and change   Esc back"
	_hint.text = (note + "\n" if note != "" else "") + how
	var back: Button = get_meta(&"back")
	back.text = "Back  [%s]" % (Options.btn_short(&"back") if pad else "Esc")


## Feeds a key or button press to the settings. True when it was one of theirs.
func handle(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_B, JOY_BUTTON_START:
				back_requested.emit()
				return true
			JOY_BUTTON_LEFT_SHOULDER:
				_open_tab(_tab - 1, true)
				return true
			JOY_BUTTON_RIGHT_SHOULDER:
				_open_tab(_tab + 1, true)
				return true
			JOY_BUTTON_A:
				_press()
				return true
	if event is InputEventKey and event.pressed:
		match (event as InputEventKey).physical_keycode:
			KEY_ESCAPE, KEY_BACKSPACE:
				if not event.echo:
					back_requested.emit()
				return true
			KEY_Q:
				_open_tab(_tab - 1, true)
				return true
			KEY_E, KEY_TAB:
				_open_tab(_tab + 1, true)
				return true
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if not event.echo:
					_press()
				return true
	var d := PadNav.dir_of(event)
	if d != Vector2.ZERO:
		step(d)
		return true
	return false


## The left stick, one step per push. Call every frame with the real time passed.
func stick_tick(real: float) -> void:
	var d := _repeat.tick(real)
	if d != Vector2.ZERO:
		step(d)


func step(d: Vector2) -> void:
	if d.y != 0.0:
		if _rows.is_empty():
			return
		_focus(clampi(_row + int(d.y), -1, _rows.size() - 1))
	elif _row < 0:
		_open_tab(_tab + int(d.x), true)
	else:
		_change(int(d.x))


func _press() -> void:
	if _row < 0:
		_focus(0 if not _rows.is_empty() else -1)
		return
	var kind: StringName = _rows[_row].kind
	_change(0 if kind == &"button" else 1)


# ---------------------------------------------------------------- what the rows do

func _percent(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


func _pad_changed() -> void:
	Options.apply_controller()
	_player_changed()


## Mid-run, the player takes the change at once (the camera view is left as it is).
func _player_changed() -> void:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return
	var p: Variant = tree.current_scene.get(&"player")
	if not (p is Player and is_instance_valid(p)):
		return
	var player := p as Player
	var o: Dictionary = Profile.data.options
	player.mouse_sens = float(o.get("sens", 0.0025))
	player.pad_sens = float(o.get("pad_sens", 2.6))
	player.pad_invert_y = bool(o.get("pad_invert_y", false))
	player.pad_rumble = bool(o.get("pad_rumble", true))
	player.assists["parry_bonus"] = bool(o.get("parry_assist", false))
	player.assists["hold_repeat"] = bool(o.get("hold_repeat", false))


## Each stick's dead zone is put just past where it rests now (both should be let go).
func _measure_drift() -> void:
	var jid := Options.active_pad()
	if jid < 0:
		_live.text = "No controller found."
		return
	var o: Dictionary = Profile.data.options
	var l := _rest(jid, false)
	var r := _rest(jid, true)
	o["pad_dead_left"] = clampf(snappedf(l + 0.08, 0.01), 0.12, 0.85)
	o["pad_dead_right"] = clampf(snappedf(r + 0.08, 0.01), 0.14, 0.85)
	_pad_changed()
	for row in _rows:
		row.show.call()
	Sfx.play(&"unlock", -8.0, 1.2)


func _rest(jid: int, right: bool) -> float:
	var ry := JOY_AXIS_TRIGGER_RIGHT if Options.unmapped_ds(jid) else JOY_AXIS_RIGHT_Y
	if right:
		return Vector2(Input.get_joy_axis(jid, JOY_AXIS_RIGHT_X), Input.get_joy_axis(jid, ry)).length()
	return Vector2(Input.get_joy_axis(jid, JOY_AXIS_LEFT_X), Input.get_joy_axis(jid, JOY_AXIS_LEFT_Y)).length()


## What the sticks report right now, against their dead zones: let go, each should read "quiet".
func _refresh_live() -> void:
	if _live == null or not is_instance_valid(_live):
		return
	var jid := Options.active_pad()
	if jid < 0:
		_live.text = "Stick check: no controller found."
		return
	var l := _rest(jid, false)
	var r := _rest(jid, true)
	_live.text = "Stick check   Left %.2f %s     Right %.2f %s" % [
		l, "(quiet)" if l <= Options.dead_left else "(moving)",
		r, "(quiet)" if r <= Options.dead_right else "(moving)"]


# ---------------------------------------------------------------- looks

static func _box(fill: Color, edge: Color, border: int, radius: int, pad: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = edge
	b.set_border_width_all(border)
	b.set_corner_radius_all(radius)
	b.content_margin_left = pad
	b.content_margin_right = pad
	b.content_margin_top = pad * 0.5
	b.content_margin_bottom = pad * 0.5
	b.anti_aliasing = true
	return b


static func _style_button(b: Button, on: bool) -> void:
	var fill := Color("8a5c14") if on else Color("241a2c")
	var edge := GameTheme.TORCH if on else Color("5a4668")
	for s: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		var bx := _box(fill.lightened(0.08) if s == &"hover" else fill, edge, 2, 8, 10)
		b.add_theme_stylebox_override(s, bx)
	b.add_theme_color_override(&"font_color", TEXT)
	b.add_theme_color_override(&"font_hover_color", Color.WHITE)
	b.add_theme_color_override(&"font_pressed_color", Color.WHITE)
