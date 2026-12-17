class_name Options
## The settings from the title screen, put to work.


static func sound() -> void:
	var v := float(Profile.data.options.get("volume", 0.8))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v / 0.8, 0.0001)))
	ambience = clampf(float(Profile.data.options.get("ambience", 1.0)), 0.0, 1.0)
	if Sfx.inst:
		Sfx.inst.call(&"set_ambience_level", ambience)


## Screen settings: fullscreen (not on the web page, which has its own button) and shake.
static func video() -> void:
	shake = clampf(float(Profile.data.options.get("shake", 1.0)), 0.0, 1.0)
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	var full := bool(Profile.data.options.get("fullscreen", false))
	var mode := DisplayServer.window_get_mode()
	var is_full := mode in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if full and not is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not full and is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


static var input_is_pad := false
static var _pad_inited := false
static var last_pad := -1      ## the controller that last did something: the one we read
static var swap_sticks := false ## the left stick turns the view and the right one walks (Controller settings)
static var dead_left := 0.26    ## how far each stick must lean before it counts: raised for a stick that drifts
static var dead_right := 0.28
static var shake := 1.0         ## how hard the screen shakes, 0 to 1 (Video settings)
static var ambience := 1.0      ## the cave's background sound, 0 to 1 (Audio settings)


## The dead centre of one stick, by where it sits on the controller (not by what it does).
static func stick_dead(physical_right: bool) -> float:
	return dead_right if physical_right else dead_left


## The stick that walks and the stick that looks, by where they sit on the controller.
static func walk_is_right() -> bool:
	return swap_sticks


static func note_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		input_is_pad = true
		last_pad = event.device
	elif event is InputEventJoypadMotion:
		# only a real push counts: an axis that rests away from the middle (a trigger read raw, a
		# worn stick) or a twitch of a resting stick must not take the screen from the keyboard
		var m := event as InputEventJoypadMotion
		var key := "%d:%d" % [m.device, m.axis]
		var v := m.axis_value
		var prev := float(_axis_last.get(key, v))
		_axis_last[key] = v
		if absf(v) < 0.6:
			_axis_ok[key] = true
		if bool(_axis_ok.get(key, false)) and absf(v) > 0.6 and absf(prev) <= 0.6:
			input_is_pad = true
			last_pad = event.device
	elif event is InputEventKey and event.pressed:
		input_is_pad = false
	elif event is InputEventMouseButton and event.pressed:
		input_is_pad = false


static func using_controller() -> bool:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return false
	if not _pad_inited:
		_pad_inited = true
		input_is_pad = true
	return input_is_pad


## The controller to read sticks from: the one last used, or the first one plugged in.
## Reading only one stops a second (or phantom, e.g. Steam's virtual) pad from steering.
static func active_pad() -> int:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return -1
	if last_pad in pads:
		return last_pad
	return pads[0]


static var _axis_ok := {}
static var _axis_last := {}
static var _tick_ms := -1000


## A DualShock that Godot has no layout for reports its axes raw: the right stick's up-down is
## axis 5 and the triggers sit on 3 and 4 at -1 when let go.
static func unmapped_ds(jid: int) -> bool:
	if jid < 0 or Input.is_joy_known(jid):
		return false
	var n := Input.get_joy_name(jid).to_lower()
	return "dual" in n or "sony" in n or "wireless controller" in n or "ps4" in n or "ps5" in n


## One stick of the controller in use, already past a round dead centre (zero inside it). An
## axis that has never been seen near the middle (a trigger read as a stick) counts as zero.
static func stick(jid: int, right: bool, dead := 0.3) -> Vector2:
	if jid < 0:
		return Vector2.ZERO
	if swap_sticks:
		right = not right
	dead = maxf(dead, stick_dead(right))
	var ax := JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X
	var ay := JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y
	if right and unmapped_ds(jid):
		ay = JOY_AXIS_TRIGGER_RIGHT
	var v := Vector2(_calibrated(jid, ax), _calibrated(jid, ay))
	return v if v.length() > dead else Vector2.ZERO


static var _trig_lo := {}


## How far a trigger is pulled, 0 to 1, for the controller in use. Mapped pads give 0..1; a
## DualShock the system does not know gives raw axes (L2 on 3, R2 on 4) that rest at -1, and
## some drivers rest them at 0: the lowest value seen is taken as "let go".
static func trigger(jid: int, left: bool) -> float:
	if jid < 0:
		return 0.0
	if unmapped_ds(jid):
		var axis := JOY_AXIS_RIGHT_Y if left else JOY_AXIS_TRIGGER_LEFT
		var v := Input.get_joy_axis(jid, axis)
		var key := "%d:%d" % [jid, axis]
		var lo := minf(float(_trig_lo.get(key, 0.0)), v)
		lo = maxf(lo, -1.0)
		_trig_lo[key] = lo
		return clampf((v - lo) / maxf(1.0 - lo, 0.01), 0.0, 1.0)
	return clampf(Input.get_joy_axis(jid, JOY_AXIS_TRIGGER_LEFT if left else JOY_AXIS_TRIGGER_RIGHT), 0.0, 1.0)


static func _calibrated(jid: int, axis: int) -> float:
	var v := Input.get_joy_axis(jid, axis)
	var key := "%d:%d" % [jid, axis]
	if absf(v) < 0.6:
		_axis_ok[key] = true
	return v if bool(_axis_ok.get(key, false)) else 0.0


## The small tick of a menu moving on. Ticks closer together than this are one tick.
static func ui_tick(db := -12.0, pitch := 1.5) -> void:
	var now := Time.get_ticks_msec()
	if now - _tick_ms < 110:
		return
	_tick_ms = now
	Sfx.play(&"ui_pick", db, pitch)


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
			&"kick": "Touchpad", &"jump": "Cross", &"sprint": "L3", &"lock": "R3",
			&"wheel": "L1", &"back": "Circle", &"help": "Options", &"move": "Left Stick", &"steal": "Square",
			&"confirm": "Cross", &"top": "Triangle", &"west": "Square", &"tabs": "L1 / R1",
		}.get(what, String(what))
	return {
		&"use": "X", &"use_cap": "X", &"examine": "L3", &"throw": "LT",
		&"attack": "Y", &"off_hand": "RB", &"dodge": "LB", &"explore": "RT",
		&"kick": "View", &"jump": "A", &"sprint": "L3", &"lock": "R3",
		&"wheel": "LB", &"back": "B", &"help": "Menu", &"move": "Left Stick", &"steal": "X",
		&"confirm": "A", &"top": "Y", &"west": "X", &"tabs": "LB / RB",
	}.get(what, String(what))


## The whole controller layout, for the legend on the title screen and the help card in the pause.
static func pad_rows(ds: bool) -> Array:
	return [
		["Left / Right Stick", "Move / Look"],
		["Triangle" if ds else "Y", "Attack (hold: heavy)"],
		["L1 tap" if ds else "LB tap", "Roll"],
		["L1 hold" if ds else "LB hold", "Item wheel (sticks pick, %s uses, D-Pad binds)" % ("Cross" if ds else "A")],
		["R1" if ds else "RB", "Guard & parry (off hand)"],
		["L2 / R2" if ds else "LT / RT", "Throw / Auto-explore"],
		["Square" if ds else "X", "Use / pick up"],
		["Cross" if ds else "A", "Jump / confirm"],
		["Circle / Options" if ds else "B / Menu", "Back / pause"],
		["Touchpad" if ds else "View", "Kick"],
		["L3", "Sprint (standing still: examine body)"],
		["R3", "Lock on"],
		["D-Pad", "Quick slots 1-4"],
	]


static func adapt_text(text: String) -> String:
	if not using_controller() or text == "":
		return text
	var s := text
	var wheel := btn_short(&"wheel")
	var swaps := [
		# whole teaching lines first, so the word-by-word swaps below do not mangle them
		["Click to grab the mouse. WASD walks, mouse looks.", "Left stick walks, right stick looks."],
		["WASD to walk, mouse to look, Shift to run, Space to jump.", "Left stick walks, right stick looks, hold %s to run, %s jumps." % [btn_short(&"sprint"), btn_short(&"jump")]],
		["LEFT CLICK swings. Z locks on. RIGHT CLICK blocks.", "%s swings. %s locks on. %s blocks." % [btn_short(&"attack"), btn_short(&"lock"), btn_short(&"off_hand")]],
		["E takes them.", "%s takes them." % btn_short(&"use")],
		["E carries barrels.", "%s carries barrels." % btn_short(&"use")],
		["Press 1 to drink.", "Press D-Pad Up to drink."],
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
		["[1-4 / Tab]", "[D-Pad / hold %s]" % wheel],
		["[T / TAB]", "[%s / hold %s]" % [btn_short(&"throw"), wheel]],
		["Press T or use TAB -> Throw", "Press %s or hold %s -> Throw" % [btn_short(&"throw"), wheel]],
		["T or use TAB -> Throw", "%s or hold %s -> Throw" % [btn_short(&"throw"), wheel]],
		["TAB -> Actions", "hold %s -> Actions" % wheel],
		["press 1-4 over it to bind", "press the D-Pad over it to bind"],
		["Press 1-4 over any to bind to hotkeys", "Press the D-Pad over any to bind it"],
		["(or Tab)", "(or hold %s)" % wheel],
		["[TAB]", "[hold %s]" % wheel],
		["Hold TAB", "Hold %s" % wheel],
		["Hold SHIFT", "Hold %s" % btn_short(&"sprint")],
		["Shift", btn_short(&"sprint")],
		["WASD", btn_short(&"move")],
		["[1-4]", "[D-Pad]"],
		["[E / Esc]", "[%s / %s]" % [btn_short(&"use"), btn_short(&"back")]],
		["click or E", "%s" % btn_short(&"confirm")],
		["Esc keeps the scroll", "%s keeps the scroll" % btn_short(&"back")],
		["K / Esc to close", "%s to close" % btn_short(&"back")],
		["[E]", "[%s]" % btn_short(&"use")],
		["[U]", "[%s]" % btn_short(&"examine")],
		["[F]", "[%s]" % btn_short(&"throw")],
		["F to throw it", "%s to throw it" % btn_short(&"throw")],
		["[Q]", "[%s]" % btn_short(&"kick")],
		["[R]", "[%s]" % btn_short(&"steal")],
		["[Z]", "[%s]" % btn_short(&"lock")],
		[" Z ", " %s " % btn_short(&"lock")],
		["[H]", "[%s]" % btn_short(&"help")],
		["[Esc]", "[%s]" % btn_short(&"back")],
		["(Esc)", "(%s)" % btn_short(&"back")],
		["[X]", "[%s]" % btn_short(&"explore")],
		["(X)", "(%s)" % btn_short(&"explore")],
	]
	for pair: Array in swaps:
		s = s.replace(pair[0], pair[1])
	return s


static func apply_controller() -> void:
	var o: Dictionary = Profile.data.options
	var old_dz := float(o.get("pad_deadzone", 0.26))
	dead_left = clampf(float(o.get("pad_dead_left", old_dz)), 0.08, 0.85)
	dead_right = clampf(float(o.get("pad_dead_right", maxf(old_dz, 0.28))), 0.08, 0.85)
	if not Input.get_connected_joypads().is_empty() and not _pad_inited:
		_pad_inited = true
		input_is_pad = true
	swap_sticks = bool(Profile.data.options.get("pad_swap_sticks", false))
	var dz := stick_dead(swap_sticks)
	# walking is on the left stick, or on the right one when the sticks are swapped (a DualShock the
	# system does not know reports the right stick's up-down on axis 5)
	var walk_x := JOY_AXIS_RIGHT_X if swap_sticks else JOY_AXIS_LEFT_X
	var walk_y := JOY_AXIS_LEFT_Y
	if swap_sticks:
		walk_y = JOY_AXIS_TRIGGER_RIGHT if unmapped_ds(active_pad()) else JOY_AXIS_RIGHT_Y
	var axes := {
		&"move_forward": [walk_y, -1.0],
		&"move_back": [walk_y, 1.0],
		&"move_left": [walk_x, -1.0],
		&"move_right": [walk_x, 1.0],
	}
	# L2 / LT (throw) and R2 / RT (explore) are read by the player through Options.trigger, so a
	# pad whose triggers rest at -1 or sit on other axes still works
	# L1 / LB is read by the player itself: a tap rolls, a hold opens the item wheel
	var btns := {
		&"jump": JOY_BUTTON_A,
		&"sprint": JOY_BUTTON_LEFT_STICK,
		&"attack": JOY_BUTTON_Y,
		&"off_hand": JOY_BUTTON_RIGHT_SHOULDER,
		&"use": JOY_BUTTON_X,
	}
	var extra_btns := {
		&"kick": [JOY_BUTTON_BACK, JOY_BUTTON_TOUCHPAD],     # View on Xbox; Share or the touchpad on DualShock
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
	for act: StringName in extra_btns:
		if not InputMap.has_action(act):
			continue
		for b: int in extra_btns[act]:
			var jb2 := InputEventJoypadButton.new()
			jb2.button_index = b
			InputMap.action_add_event(act, jb2)


static func apply(player: Player) -> void:
	var o: Dictionary = Profile.data.options
	player.mouse_sens = float(o.get("sens", 0.0025))
	player.pad_sens = float(o.get("pad_sens", 2.6))
	player.pad_deadzone = float(o.get("pad_deadzone", 0.30))
	player.pad_invert_y = bool(o.get("pad_invert_y", false))
	player.pad_rumble = bool(o.get("pad_rumble", true))
	player.assists["parry_bonus"] = bool(o.get("parry_assist", false))
	player.assists["hold_repeat"] = bool(o.get("hold_repeat", false))
	apply_controller()
	sound()
	video()
