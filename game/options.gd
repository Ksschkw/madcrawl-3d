class_name Options
## The settings from the title screen, put to work.


static func sound() -> void:
	var v := float(Profile.data.options.get("volume", 0.8))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v / 0.8, 0.0001)))


static var input_is_pad := false
static var _pad_inited := false


static func note_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		input_is_pad = true
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.35:
		input_is_pad = true
	elif event is InputEventKey and event.pressed:
		input_is_pad = false


static func using_controller() -> bool:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return false
	if not _pad_inited:
		_pad_inited = true
		input_is_pad = true
	return input_is_pad


static func pad_style_resolved() -> String:
	var pref := String(Profile.data.options.get("pad_style", "auto"))
	if pref in ["xbox", "dualshock"]:
		return pref
	for jid: int in Input.get_connected_joypads():
		var jname := Input.get_joy_name(jid).to_lower()
		if "dualshock" in jname or "dualsense" in jname or "ps4" in jname or "ps5" in jname or "sony" in jname or "wireless controller" in jname:
			return "dualshock"
	return "xbox"


static func btn_short(what: StringName) -> String:
	if not using_controller():
		return {
			&"use": "E", &"use_cap": "E", &"examine": "U", &"throw": "F",
			&"attack": "Left Click", &"off_hand": "Right Click", &"dodge": "Ctrl/C",
			&"kick": "Q", &"jump": "Space", &"sprint": "Shift", &"lock": "Z",
			&"wheel": "Tab", &"back": "Esc", &"help": "H", &"move": "WASD", &"steal": "R",
		}.get(what, String(what))
	var ds := pad_style_resolved() == "dualshock"
	if ds:
		return {
			&"use": "Square", &"use_cap": "□", &"examine": "L3", &"throw": "L2",
			&"attack": "Triangle", &"off_hand": "R1", &"dodge": "L1", &"explore": "R2",
			&"kick": "Q", &"jump": "Cross", &"sprint": "L3", &"lock": "R3",
			&"wheel": "Touchpad", &"back": "Circle", &"help": "Options", &"move": "Left Stick", &"steal": "Square",
		}.get(what, String(what))
	return {
		&"use": "X", &"use_cap": "X", &"examine": "L3", &"throw": "LT",
		&"attack": "Y", &"off_hand": "RB", &"dodge": "LB", &"explore": "RT",
		&"kick": "Q", &"jump": "A", &"sprint": "L3", &"lock": "R3",
		&"wheel": "View", &"back": "B", &"help": "Menu", &"move": "Left Stick", &"steal": "X",
	}.get(what, String(what))


static func adapt_text(text: String) -> String:
	if not using_controller() or text == "":
		return text
	var s := text
	var swaps := [
		["[CTRL/C]", "[%s]" % btn_short(&"dodge")],
		["[Ctrl/C]", "[%s]" % btn_short(&"dodge")],
		["Ctrl / C", btn_short(&"dodge")],
		["CTRL or C", btn_short(&"dodge")],
		["[SPACE]", "[%s]" % btn_short(&"jump")],
		["[Space]", "[%s]" % btn_short(&"jump")],
		["LEFT CLICK", btn_short(&"attack").to_upper()],
		["Left click", btn_short(&"attack")],
		["RIGHT CLICK", btn_short(&"off_hand").to_upper()],
		["Right click", btn_short(&"off_hand")],
		["[T / TAB]", "[%s / %s]" % [btn_short(&"throw"), btn_short(&"wheel")]],
		["T or use TAB -> Throw", "%s or %s -> Throw" % [btn_short(&"throw"), btn_short(&"wheel")]],
		["[TAB]", "[%s]" % btn_short(&"wheel")],
		["Hold TAB", "Press %s" % btn_short(&"wheel")],
		["Hold SHIFT", "Click %s" % btn_short(&"sprint")],
		["Shift", btn_short(&"sprint")],
		["WASD", btn_short(&"move")],
		["[1-4]", "[D-Pad]"],
		["[E]", "[%s]" % btn_short(&"use")],
		["[U]", "[%s]" % btn_short(&"examine")],
		["[F]", "[%s]" % btn_short(&"throw")],
		["F to throw it", "%s to throw it" % btn_short(&"throw")],
		["[R]", "[%s]" % btn_short(&"steal")],
		["[Z]", "[%s]" % btn_short(&"lock")],
		[" Z ", " %s " % btn_short(&"lock")],
		["[H]", "[%s]" % btn_short(&"help")],
		["[Esc]", "[%s]" % btn_short(&"back")],
		["[X]", "[%s]" % btn_short(&"explore")],
		["(X)", "(%s)" % btn_short(&"explore")],
	]
	for pair: Array in swaps:
		s = s.replace(pair[0], pair[1])
	return s


static func apply_controller() -> void:
	var dz := clampf(float(Profile.data.options.get("pad_deadzone", 0.30)), 0.12, 0.50)
	if not Input.get_connected_joypads().is_empty() and not _pad_inited:
		_pad_inited = true
		input_is_pad = true
	var axes := {
		&"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
		&"move_back": [JOY_AXIS_LEFT_Y, 1.0],
		&"move_left": [JOY_AXIS_LEFT_X, -1.0],
		&"move_right": [JOY_AXIS_LEFT_X, 1.0],
		&"throw": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	}
	var btns := {
		&"jump": JOY_BUTTON_A,
		&"sprint": JOY_BUTTON_LEFT_STICK,
		&"attack": JOY_BUTTON_Y,
		&"off_hand": JOY_BUTTON_RIGHT_SHOULDER,
		&"use": JOY_BUTTON_X,
	}
	for act: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"sprint", &"attack", &"kick", &"off_hand", &"use", &"throw"]:
		if not InputMap.has_action(act):
			continue
		for ev: InputEvent in InputMap.action_get_events(act).duplicate():
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				InputMap.action_erase_event(act, ev)
	for act: StringName in axes:
		if not InputMap.has_action(act):
			continue
		InputMap.action_set_deadzone(act, dz)
		var spec: Array = axes[act]
		var jm := InputEventJoypadMotion.new()
		jm.axis = spec[0]
		jm.axis_value = spec[1]
		InputMap.action_add_event(act, jm)
	for act: StringName in btns:
		if not InputMap.has_action(act):
			continue
		var jb := InputEventJoypadButton.new()
		jb.button_index = btns[act]
		InputMap.action_add_event(act, jb)


static func apply(player: Player) -> void:
	var o: Dictionary = Profile.data.options
	player.mouse_sens = float(o.get("sens", 0.0025))
	player.pad_sens = float(o.get("pad_sens", 2.6))
	player.pad_deadzone = float(o.get("pad_deadzone", 0.30))
	player.pad_invert_y = bool(o.get("pad_invert_y", false))
	player.pad_rumble = bool(o.get("pad_rumble", true))
	player.assists["parry_bonus"] = bool(o.get("parry_assist", false))
	player.assists["hold_repeat"] = bool(o.get("hold_repeat", false))
	var first := bool(o.get("first_person", false))
	player.third_person = not first
	player._tp_blend = 0.0 if first else 1.0
	apply_controller()
	sound()
