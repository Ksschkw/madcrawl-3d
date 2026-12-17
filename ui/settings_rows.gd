class_name SettingsRows
extends RefCounted
## The rows of the Settings and Controller Settings pages, built into a column. The title screen
## and the pause menu both show them, so a change made in either is the same change.


## Volume, mouse, the play toggles and a button that opens the controller page.
static func general(col: VBoxContainer, open_controller: Callable) -> void:
	var o: Dictionary = Profile.data.options
	slider(col, "Volume", 0.0, 1.0, float(o.get("volume", 0.8)), func(v: float) -> void:
		o["volume"] = v
		Options.sound())
	slider(col, "Mouse sensitivity", 0.001, 0.006, float(o.get("sens", 0.0025)), func(v: float) -> void:
		o["sens"] = v
		_reread())
	toggle(col, "Start in first person", "first_person", o)
	toggle(col, "Longer parry window", "parry_assist", o, func(_on: bool) -> void: _reread())
	toggle(col, "Hold the button to keep swinging", "hold_repeat", o, func(_on: bool) -> void: _reread())
	var pad_btn := Button.new()
	pad_btn.text = "Controller Settings  (%s)" % Options.pad_style_resolved().capitalize()
	pad_btn.focus_mode = Control.FOCUS_NONE
	pad_btn.add_theme_font_override(&"font", GameTheme.body(800))
	pad_btn.pressed.connect(open_controller)
	col.add_child(pad_btn)


## The controller page. `with_picture` adds the pad drawing and its button list (left out where
## there is no room, as in the pause menu, whose Help page shows them).
static func controller(col: VBoxContainer, with_picture := true) -> void:
	var o: Dictionary = Profile.data.options
	var style_row := HBoxContainer.new()
	style_row.alignment = BoxContainer.ALIGNMENT_CENTER
	style_row.add_theme_constant_override(&"separation", 8)
	col.add_child(style_row)

	var pic: TextureRect = null
	var legend: GridContainer = null
	if with_picture:
		pic = TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(260, 175)
		col.add_child(pic)
		legend = GridContainer.new()
		legend.columns = 2
		legend.add_theme_constant_override(&"h_separation", 24)
		legend.add_theme_constant_override(&"v_separation", 4)
		col.add_child(legend)

	var style_btns := {}
	var refresh := func() -> void:
		var pref := String(o.get("pad_style", "auto"))
		var resolved := Options.pad_style_resolved()
		for k: String in style_btns:
			var b: Button = style_btns[k]
			b.modulate = GameTheme.TORCH if k == pref else Color(0.85, 0.82, 0.76)
		if pic == null:
			return
		var path := "res://assets/ui/controller_%s.png" % resolved
		if ResourceLoader.exists(path):
			pic.texture = load(path)
		for ch in legend.get_children():
			ch.queue_free()
		for r: Array in Options.pad_rows(resolved == "dualshock"):
			legend.add_child(KeyHint.new(String(r[0]), String(r[1])).tint(GameTheme.RUNE, true))

	for pair: Array in [["auto", "Auto"], ["xbox", "Xbox"], ["dualshock", "DualShock"]]:
		var btn := Button.new()
		btn.text = pair[1]
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override(&"font", GameTheme.body(800))
		var key: String = pair[0]
		btn.pressed.connect(func() -> void:
			o["pad_style"] = key
			Options.apply_controller()
			refresh.call())
		style_btns[key] = btn
		style_row.add_child(btn)

	refresh.call()
	slider(col, "Stick sensitivity", 1.0, 5.0, float(o.get("pad_sens", 2.6)), func(v: float) -> void:
		o["pad_sens"] = v
		_reread())
	slider(col, "Stick deadzone", 0.12, 0.45, float(o.get("pad_deadzone", 0.26)), func(v: float) -> void:
		o["pad_deadzone"] = v
		Options.apply_controller()
		_reread())
	toggle(col, "Swap sticks (left stick looks, right stick walks)", "pad_swap_sticks", o, func(_on: bool) -> void:
		Options.apply_controller())
	toggle(col, "Invert Y axis", "pad_invert_y", o, func(_on: bool) -> void: _reread())
	toggle(col, "Controller vibration", "pad_rumble", o, func(_on: bool) -> void: _reread())
	# what the sticks report right now: let go of them and both should read close to 0
	var live := GameTheme.label("", &"Bold")
	live.add_theme_font_size_override(&"font_size", 18)
	col.add_child(live)
	var tick := Timer.new()
	tick.wait_time = 0.1
	tick.autostart = true
	tick.process_mode = Node.PROCESS_MODE_ALWAYS
	live.add_child(tick)
	var show_live := func() -> void:
		var jid := Options.active_pad()
		if jid < 0:
			live.text = "No controller found."
			return
		var ry_axis := JOY_AXIS_TRIGGER_RIGHT if Options.unmapped_ds(jid) else JOY_AXIS_RIGHT_Y
		live.text = "Stick check (let go: both near 0)\nLeft  %+.2f  %+.2f     Right  %+.2f  %+.2f" % [
			Input.get_joy_axis(jid, JOY_AXIS_LEFT_X), Input.get_joy_axis(jid, JOY_AXIS_LEFT_Y),
			Input.get_joy_axis(jid, JOY_AXIS_RIGHT_X), Input.get_joy_axis(jid, ry_axis)]
	tick.timeout.connect(show_live)
	show_live.call()


static func slider(col: VBoxContainer, text: String, from: float, to: float, value: float, changed: Callable) -> void:
	col.add_child(GameTheme.label(text, &"Bold"))
	var bar := HSlider.new()
	bar.min_value = from
	bar.max_value = to
	bar.step = (to - from) / 50.0
	bar.value = value
	bar.focus_mode = Control.FOCUS_NONE
	bar.custom_minimum_size = Vector2(420, 24)
	bar.value_changed.connect(changed)
	col.add_child(bar)


static func toggle(col: VBoxContainer, text: String, key: String, o: Dictionary, after := Callable()) -> void:
	var box := CheckButton.new()
	box.text = text
	box.focus_mode = Control.FOCUS_NONE
	box.button_pressed = bool(o.get(key, false))
	box.toggled.connect(func(on: bool) -> void:
		o[key] = on
		if after.is_valid():
			after.call(on))
	col.add_child(box)


## Mid-run, the player reads its settings again so a change shows at once.
static func _reread() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var p: Variant = tree.current_scene.get(&"player")
	if not (p is Player and is_instance_valid(p)):
		return
	# everything Options.apply sets but the camera, which the player may have switched themselves
	var player := p as Player
	var o: Dictionary = Profile.data.options
	player.mouse_sens = float(o.get("sens", 0.0025))
	player.pad_sens = float(o.get("pad_sens", 2.6))
	player.pad_deadzone = float(o.get("pad_deadzone", 0.30))
	player.pad_invert_y = bool(o.get("pad_invert_y", false))
	player.pad_rumble = bool(o.get("pad_rumble", true))
	player.assists["parry_bonus"] = bool(o.get("parry_assist", false))
	player.assists["hold_repeat"] = bool(o.get("hold_repeat", false))
