class_name LevelUpCard
extends CanvasLayer
## A level gained: the game eases to a stop and three round medals drop in. Each says its name and
## the one thing it does. Click one, or press 1, 2 or 3. That is the whole screen; the
## constellation of everything remembered stays on K.

const SIGNS := {&"steel": &"weapon", &"shadow": &"eye", &"ember": &"flame", &"storm": &"bolt",
	&"alchemy": &"potion", &"bond": &"charm"}

static var open_now := false

var player: Player
var _root: Control
var _title: Label
var _choices: Array[Choice] = []
var _age := 0.0
var _closing := false
var _picking := false
var _sel := 0
var _joy_axis_cd := 0.0
var _stick_armed := false     ## the stick has been seen back in the middle since this opened
var _hint_line: Label
var _dealt := false        ## the medals have finished dropping in
var _pad_was := false


## One per branch where it can be, three at most, and only upgrades that do something.
static func offer(xp: XpSystem) -> Array[StringName]:
	var pool: Array[StringName] = []
	if xp == null or xp.points <= 0:
		return pool
	for id: StringName in SkillData.ALL:
		if xp.can_learn(id) and not SkillData.is_active(id):
			pool.append(id)
	pool.shuffle()
	var out: Array[StringName] = []
	var seen := {}
	for id in pool:
		var branch: StringName = SkillData.get_skill(id).get("branch", &"")
		if out.size() < 3 and not seen.has(branch):
			seen[branch] = true
			out.append(id)
	for id in pool:
		if out.size() < 3 and id not in out:
			out.append(id)
	return out


static func show_for(p: Player) -> bool:
	if open_now or offer(p.xp_sys).is_empty():
		return false
	var card := LevelUpCard.new()
	card.player = p
	p.world.add_child(card)
	return true


func _ready() -> void:
	open_now = true
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.theme = GameTheme.make()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.015, 0.05, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var view := get_viewport().get_visible_rect().size
	_title = GameTheme.label("LEVEL %d" % player.xp_sys.level, &"Title54")
	_title.add_theme_color_override(&"font_color", GameTheme.TORCH)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.position = Vector2(0, view.y * 0.5 - 330.0)
	_title.size = Vector2(view.x, 80)
	_root.add_child(_title)
	_centred_line("Choose one", view.y * 0.5 - 252.0, &"Bold", GameTheme.PAPER)
	_hint_line = _centred_line(_hint_text(), view.y * 0.5 + 290.0, &"Small", Color("b9ac92"))
	_show_hud(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play(&"ui_praise", -2.0, 1.1)
	Clock.want(&"levelup_pick", 0.02, 0.3)
	_root.modulate.a = 0.0
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_root, ^"modulate:a", 1.0, 0.3)
	tw.tween_callback(func() -> void: get_tree().paused = true)
	_deal()


func _hint_text() -> String:
	if Options.using_controller():
		return "[Left / Right] look  ·  [%s] choose  ·  [%s] decide later" % [Options.btn_short(&"confirm"), Options.btn_short(&"back")]
	return "[1 / 2 / 3] or click to choose  ·  [Esc] decide later  ·  [K] everything you remember"


func _centred_line(text: String, y: float, style: StringName, colour: Color) -> Label:
	var l := GameTheme.label(text, style)
	l.add_theme_color_override(&"font_color", colour)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size = Vector2(get_viewport().get_visible_rect().size.x, 34)
	_root.add_child(l)
	return l


func _deal() -> void:
	for c in _choices:
		c.queue_free()
	_choices.clear()
	_picking = false
	_age = 0.0
	var ids := offer(player.xp_sys)
	var view := get_viewport().get_visible_rect().size
	for i in ids.size():
		var id := ids[i]
		var def := SkillData.get_skill(id)
		var c := Choice.new()
		c.title = String(def.name)
		# the tag already says it goes on a key
		c.words = String(def.get("desc", "")).trim_prefix("Use [1-4 / Tab]: ")
		c.key = i + 1
		var branch: StringName = def.get("branch", &"steel")
		c.colour = SkillData.branch_info(branch).get("color", GameTheme.TORCH)
		c.icon = GameTheme.icon(SIGNS.get(branch, &"rune"))
		var rank := player.xp_sys.rank(id)
		c.tag = "STRONGER" if rank > 0 else ("NEW ABILITY" if SkillData.is_active(id) else "NEW")
		c.size = Vector2(350, 350)
		c.pivot_offset = c.size * 0.5
		c.position = Vector2(view.x * 0.5 + (i - (ids.size() - 1) * 0.5) * 410.0, view.y * 0.5 + 24.0) - c.size * 0.5
		c.pressed.connect(choose.bind(i, true))
		c.set_meta(&"id", id)
		_root.add_child(c)
		_choices.append(c)
		c.scale = Vector2.ONE * 0.3
		c.modulate.a = 0.0
		var tw := create_tween().set_ignore_time_scale(true).set_parallel()
		tw.tween_property(c, ^"scale", Vector2.ONE, 0.35).set_delay(i * 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, ^"modulate:a", 1.0, 0.2).set_delay(i * 0.07)
	_sel = mini(1, _choices.size() - 1) if _choices.size() > 1 else 0
	_dealt = false
	# once they have landed, the one the controller is on stands out (doing it sooner, the drop
	# would set every medal back to the same size)
	var settle := create_tween().set_ignore_time_scale(true)
	settle.tween_interval(0.35 + ids.size() * 0.07)
	settle.tween_callback(func() -> void:
		_dealt = true
		if Options.using_controller():
			_focus_choice(_sel, true))


func _focus_choice(idx: int, quiet := false) -> void:
	if _choices.is_empty() or _picking or _closing:
		return
	_sel = posmod(idx, _choices.size())
	if not quiet:
		Options.ui_tick(-8.0, 1.35)
	for i in _choices.size():
		var c := _choices[i]
		if not is_instance_valid(c):
			continue
		var want := 1.18 if i == _sel else 0.88
		var tw := create_tween().set_ignore_time_scale(true).set_parallel()
		tw.tween_property(c, ^"scale", Vector2.ONE * want, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, ^"modulate", Color.WHITE if i == _sel else Color(0.75, 0.72, 0.70, 0.85), 0.14)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.02)
	_age += real
	_joy_axis_cd = maxf(0.0, _joy_axis_cd - real)
	var pad := Options.using_controller()
	if pad != _pad_was:
		_pad_was = pad
		if _hint_line:
			_hint_line.text = _hint_text()
		if pad and _dealt:
			_focus_choice(_sel, true)
	var jid := Options.active_pad()
	if not _closing and not _picking and _dealt and jid >= 0:
		var lx := Options.stick(jid, false, 0.0).x
		var rx := Options.stick(jid, true, 0.0).x
		if absf(rx) > absf(lx):
			lx = rx
		# one step per push, and the stick has to come back to the middle before the next: a stick
		# already leaning when the card opened, or one that drifts or sticks, moves nothing more
		if absf(lx) < 0.3:
			_stick_armed = true
		elif _stick_armed and absf(lx) > 0.6 and _joy_axis_cd <= 0.0:
			_stick_armed = false
			_joy_axis_cd = 0.15
			_focus_choice(_sel + (1 if lx > 0.0 else -1))
	if not _closing and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _input(event: InputEvent) -> void:
	Options.note_input(event)
	if event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_B:
				_close()
			JOY_BUTTON_A, JOY_BUTTON_X:
				if _dealt:
					choose(_sel, true)
				else:
					_focus_choice(_sel, true)
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER:
				_focus_choice(_sel - 1)
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER:
				_focus_choice(_sel + 1)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in _choices.size():
			var c := _choices[i]
			if is_instance_valid(c) and c._has_point(c.get_local_mouse_position()):
				choose(i, true)
				get_viewport().set_input_as_handled()
				return
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).physical_keycode:
		KEY_1:
			choose(0)
		KEY_2:
			choose(1)
		KEY_3:
			choose(2)
		KEY_LEFT, KEY_A:
			if _dealt:
				_focus_choice(_sel - 1)
		KEY_RIGHT, KEY_D:
			if _dealt:
				_focus_choice(_sel + 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _dealt:
				choose(_sel)
		KEY_ESCAPE:
			_close()
		KEY_K:
			_close(true)
	get_viewport().set_input_as_handled()


## Takes medal `i`. A key pressed in the first moment was meant for the fight, not for this.
func choose(i: int, from_mouse := false) -> void:
	var min_age := 0.12 if from_mouse else 0.45
	if _closing or _picking or _age < min_age or i < 0 or i >= _choices.size():
		return
	var id: StringName = _choices[i].get_meta(&"id")
	if not player.xp_sys.learn(id):
		return
	_picking = true
	Sfx.play(&"unlock", -2.0, 1.4)
	player.kick_fov(6.0)
	if SkillData.is_active(id):
		player.said.emit("New ability in TAB -> Actions (press 1-4 over it to bind).")     # the log puts it in controller words
	var tw := create_tween().set_ignore_time_scale(true).set_parallel()
	for k in _choices.size():
		var c := _choices[k]
		tw.tween_property(c, ^"scale", Vector2.ONE * (1.18 if k == i else 0.6), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if k != i:
			tw.tween_property(c, ^"modulate:a", 0.0, 0.2)
	tw.chain().tween_interval(0.3)
	tw.chain().tween_callback(func() -> void:
		if offer(player.xp_sys).is_empty():
			_close()
		else:
			_deal())


func _close(then_map := false) -> void:
	if _closing:
		return
	_closing = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_root, ^"modulate:a", 0.0, 0.18)
	tw.tween_callback(func() -> void:
		get_tree().paused = false
		_show_hud(true)
		Clock.clear(&"levelup_pick", 0.2)
		open_now = false
		if then_map and player.skill_spell:
			player.skill_spell.open()
		queue_free())


func _show_hud(yes: bool) -> void:
	var hud: Variant = player.world.get(&"hud")
	if hud:
		(hud as CanvasLayer).visible = yes


func _exit_tree() -> void:
	open_now = false


## A round medal in its branch's colour: sign, name, the one line, and its number key.
class Choice extends Control:
	signal pressed
	var title := ""
	var words := ""
	var tag := ""
	var key := 1
	var colour := Color.WHITE
	var icon: Texture2D
	var _hot := 0.0
	var _over := false
	var _t := 0.0

	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void:
			_over = true
			Sfx.play(&"ui_pick", -12.0, 1.6))
		mouse_exited.connect(func() -> void: _over = false)

	func _process(delta: float) -> void:
		var real := delta / maxf(Engine.time_scale, 0.02)
		_t += real
		_hot = move_toward(_hot, 1.0 if _over else 0.0, real * 8.0)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			pressed.emit()

	func _has_point(at: Vector2) -> bool:
		return at.distance_to(size * 0.5) <= size.x * 0.5

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5 - 12.0 + _hot * 8.0
		for i in 3:
			draw_circle(c, r + 8.0 + i * 7.0, Color(colour, (0.05 + _hot * 0.07) / (i + 1)), true, -1.0, true)
		draw_circle(c, r, Color("17111f").lerp(colour.darkened(0.65), _hot * 0.6), true, -1.0, true)
		draw_arc(c, r, 0, TAU, 96, colour, 6.0 + _hot * 3.0, true)
		draw_arc(c, r - 12.0, _t * 0.5, _t * 0.5 + TAU * 0.3, 32, Color(colour, 0.45), 2.0, true)
		draw_arc(c, r - 12.0, _t * 0.5 + PI, _t * 0.5 + PI + TAU * 0.3, 32, Color(colour, 0.45), 2.0, true)
		draw_texture_rect(icon, Rect2(c + Vector2(-38, -126), Vector2(76, 76)), false, colour.lightened(0.2))
		var head := GameTheme.TITLE
		var fs := 40
		while fs > 26 and head.get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r * 1.7:
			fs -= 2
		_line(head, title.to_upper(), c + Vector2(0, -10), fs, Color("fff1d6"))
		draw_multiline_string(GameTheme.body(700), c + Vector2(-124, 24), words, HORIZONTAL_ALIGNMENT_CENTER, 248.0, 20, 3, Color("e8dcc0"))
		_line(GameTheme.body(900), tag, c + Vector2(0, 108), 17, colour.lightened(0.15))
		var chip := c + Vector2(0, r)
		draw_circle(chip, 25.0, colour, true, -1.0, true)
		draw_circle(chip, 21.0, Color("17111f"), true, -1.0, true)
		_line(GameTheme.TITLE, str(key), chip + Vector2(0, 10), 30, Color("fff1d6"))

	func _line(font: Font, text: String, at: Vector2, size_px: int, col: Color) -> void:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		draw_string(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)
