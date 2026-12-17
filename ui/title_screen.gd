class_name TitleScreen
extends CanvasLayer
## The front door. A live 3D picture made of the game's own things (TitleDiorama, two covers
## that take turns), the name top right in the first Madcrawl's own lettering and the menu under
## it written in the same hand, which land with a knock. It is on screen before the first floor is dug: PLAY waits, with a bar,
## until the floor is ready, then an iris takes you in.

signal dismissed

static var open_now := false
## The lab's look at one of the backdrops: -1 takes the next in turn, as a real launch does.
static var forced_cover := -1
const COVERS := 3      ## the backdrops: 0 and 1 the pillared hall, 2 the capsule wall
## Opened from the lab only to be looked at: PLAY (or any way into a run) just closes it.
var preview := false

const ART := "res://ui/title/"
const SLAM_AT := TitleDiorama.BURST_AT + 0.16   ## the name lands just after the fist
const TAGLINE := "the stairs only go down. so do you. again."
const CREDITS := [
	["MADCRAWL", "made for OpenGame Game Jam #1"],
	["Engine", "Godot 4 (MIT)"],
	["3D models and motions", "made with Meshy"],
	["Icons", "Icons by game-icons.net contributors (CC BY 3.0)"],
	["Fonts", "Bangers, Cabin Sketch, Alegreya, Nunito (SIL OFL 1.1)"],
	["Breaking things", "Smash The Mesh addon"],
]
const HOW := [
	["WASD", "walk. Shift runs, Space jumps"], ["Left click", "swing. Hold for a heavy blow"],
	["Right click", "guard, parry, or use your off hand"], ["Ctrl / C", "roll out of the way"],
	["Q", "kick things, doors and people"], ["E", "take, use, talk, open, go down"],
	["F", "throw what is in your off hand"], ["Z", "lock on to a monster"], ["Tab", "the item wheel"],
	["P", "first / third person"], ["Esc", "pause, map and help"],
]

var _t := 0.0
var _progress := 0.0
var _shown := 0.0              ## the bar, eased towards _progress
var _stage_text := "digging"
var _ready_to_play := false
var _leaving := false
var _items: Array[Array] = []  ## [label, id]
var _sel := 0
var _rects: Array[Rect2] = []
var _picked_at := 0.0          ## when the chosen line last changed, for its squash
var _shake := 0.0
var _logos: Array[Texture2D] = []
var _canvas: Control
var _view: SubViewportContainer
var _diorama: TitleDiorama
var _panel: Control
var _panel_repeat := PadNav.Repeat.new()
var _panel_id := &""
var _story: Intro              ## the opening story, while it plays over this
var _page_story := false       ## the web page is still telling it


func _ready() -> void:
	open_now = true
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	var options: Dictionary = Profile.data.options
	var cover := int(options.get("cover", 2))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--cover="):
			forced_cover = clampi(int(arg.trim_prefix("--cover=")), 0, COVERS - 1)
	if forced_cover >= 0:
		cover = forced_cover
		forced_cover = -1
	else:
		options["cover"] = (cover + 1) % COVERS
		Profile.save()

	var black := ColorRect.new()
	black.color = Color(0.016, 0.012, 0.022)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	_view = SubViewportContainer.new()
	_view.stretch = true
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.modulate.a = 0.0
	add_child(_view)
	var port := SubViewport.new()
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_2X
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.add_child(port)
	_diorama = TitleDiorama.new()
	port.add_child(_diorama)
	_diorama.build(cover)
	if OS.has_feature("web"):
		_page_story = bool(JavaScriptBridge.eval("window.madcrawlIntroUp === true", true))

	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_paint)
	_canvas.gui_input.connect(_pointer)
	add_child(_canvas)

	_items = [["PLAY", &"play"]]
	if Run.resumed:
		_items = [["CONTINUE", &"play"], ["NEW RUN", &"new"]]
	_items.append_array([["TUTORIAL", &"tutorial"], ["STORY", &"story"], ["TEST LAB", &"lab"], ["HOW TO PLAY", &"how"], ["SETTINGS", &"settings"], ["CREDITS", &"credits"]])
	if not OS.has_feature("web"):
		_items.append(["QUIT", &"quit"])
	for i in 3:
		_logos.append(load(ART + "logo_%d.png" % i))
	_diorama.thumped.connect(func(force: float) -> void: _shake = maxf(_shake, force))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	DisplayServer.window_set_title("Madcrawl")
	if Intro.wanted():
		_tell_story()
	elif _page_story:
		_diorama.process_mode = Node.PROCESS_MODE_DISABLED


## The show waits while the story is being told: the name lands when it ends.
func held() -> bool:
	return is_instance_valid(_story) or _page_story


func _tell_story() -> void:
	_close_panel()
	_story = Intro.new()
	add_child(_story)
	_diorama.process_mode = Node.PROCESS_MODE_DISABLED
	_story.finished.connect(func() -> void:
		_story = null
		_diorama.process_mode = Node.PROCESS_MODE_INHERIT
		Profile.data["intro_seen"] = true
		Profile.save())


## However the title goes away (play, new run, test lab), the world is drawn again. The flag
## lives on the root window, so it would outlast a scene reload.
func _exit_tree() -> void:
	open_now = false
	get_viewport().disable_3d = false


## The floor is being dug behind the picture: how far it has got.
func progress(f: float, what: String) -> void:
	_progress = f
	_stage_text = what


func ready_to_play() -> void:
	_progress = 1.0
	_ready_to_play = true


## The fist is up and the name has landed: now the floor can be dug without the show stuttering.
func settled() -> bool:
	return held() or _t > SLAM_AT + 0.7


func _process(delta: float) -> void:
	# held to the same clock as the picture, so a slow frame cannot pull name and fist apart
	delta = minf(delta, 1.0 / 30.0)
	if _page_story:
		_page_story = bool(JavaScriptBridge.eval("window.madcrawlIntroUp === true", true))
		if not _page_story:
			_diorama.process_mode = Node.PROCESS_MODE_INHERIT
	if held():
		return
	if _panel and not _leaving:
		var d := _panel_repeat.tick(delta)
		if d != Vector2.ZERO:
			_panel_step(d)
	_t += delta
	_shown = move_toward(_shown, _progress, delta * 0.8)
	_view.modulate.a = move_toward(_view.modulate.a, 1.0, delta * 2.0)
	_shake = maxf(0.0, _shake - delta * 3.0)
	if _t - delta < SLAM_AT and _t >= SLAM_AT:
		_shake = maxf(_shake, 0.8)
		Sfx.play(&"slam", -3.0, 0.75)
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	Options.note_input(event)
	if _leaving or held():
		return
	if event is InputEventJoypadButton and event.pressed:
		get_viewport().set_input_as_handled()
		_hurry()
		var jb := (event as InputEventJoypadButton).button_index
		if _panel:
			if jb in [JOY_BUTTON_B, JOY_BUTTON_START]:
				_close_panel()
			elif PadNav.dir_of(event) != Vector2.ZERO:
				_panel_step(PadNav.dir_of(event))
			elif jb == JOY_BUTTON_A:
				_panel_press()
			return
		match jb:
			JOY_BUTTON_DPAD_UP:
				_select(_sel - 1)
			JOY_BUTTON_DPAD_DOWN:
				_select(_sel + 1)
			JOY_BUTTON_A, JOY_BUTTON_START:
				_choose(_items[_sel][1])
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).physical_keycode
	get_viewport().set_input_as_handled()
	_hurry()
	if _panel:
		if key in [KEY_ESCAPE, KEY_BACKSPACE]:
			_close_panel()
		elif PadNav.dir_of(event) != Vector2.ZERO:
			_panel_step(PadNav.dir_of(event))
		elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_panel_press()
		return
	match key:
		KEY_UP, KEY_W:
			_select(_sel - 1)
		KEY_DOWN, KEY_S:
			_select(_sel + 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
			_choose(_items[_sel][1])


func _pointer(event: InputEvent) -> void:
	if _leaving or held():
		return
	if event is InputEventMouseMotion:
		for i in _rects.size():
			if _rects[i].has_point(event.position):
				_select(i)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _hurry():
			return
		if _panel:
			_close_panel()
			return
		for i in _rects.size():
			if _rects[i].has_point(event.position):
				_select(i)
				_choose(_items[i][1])


## Pressing anything while it is still coming up brings it up at once.
func _hurry() -> bool:
	if _t >= SLAM_AT + 0.6:
		return false
	_diorama.skip()
	_t = SLAM_AT + 0.6
	return true


func _select(i: int) -> void:
	i = posmod(i, _items.size())
	if i != _sel:
		_sel = i
		_picked_at = _t
		Sfx.play(&"ui_pick", -8.0, randf_range(0.85, 1.25))


func _choose(id: StringName) -> void:
	if preview and id in [&"play", &"new", &"lab", &"tutorial", &"quit"]:
		_leaving = true
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		dismissed.emit()
		queue_free()
		return
	match id:
		&"play":
			if _ready_to_play:
				_start()
		&"new":
			if _ready_to_play:
				_leaving = true
				Sfx.play(&"unlock", -2.0, 0.8)
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				_diorama.leave()
				Transition.run(get_tree(), func() -> void:
					Run.new_run()
					get_tree().paused = false
					get_tree().reload_current_scene(), "FLOOR 1")
		&"lab":
			if _ready_to_play:
				_leaving = true
				Sfx.play(&"unlock", -2.0, 0.8)
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				_diorama.leave()
				Lab.enter(get_tree())
		&"tutorial":
			if _ready_to_play:
				_leaving = true
				Sfx.play(&"unlock", -2.0, 0.8)
				_diorama.leave()
				Transition.run(get_tree(), func() -> void:
					Run.new_run()
					Run.tutorial = true
					Run.coached.clear()
					get_tree().paused = false
					get_tree().reload_current_scene(), "TUTORIAL")
		&"story":
			_tell_story()
		&"quit":
			get_tree().quit()
		_:
			_open_panel(id)


func _start() -> void:
	_leaving = true
	# the browser only hands over the mouse from inside the click itself
	if not Arrival.wanted():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play(&"unlock", -2.0, 0.8)
	_diorama.leave()
	var tree := get_tree()
	await tree.create_timer(0.32, true, false, true).timeout
	Transition.run(tree, func() -> void:
		tree.paused = false
		dismissed.emit()
		queue_free(), "FLOOR %d" % Run.depth, 0.26, 0.7)


func _layout() -> Array:
	var s := _canvas.size
	var u := minf(s.x / 1280.0, s.y / 800.0)
	return [s, u, s.x - maxf(500.0 * u, s.x * 0.36)]


func _paint() -> void:
	var l := _layout()
	var s: Vector2 = l[0]
	var u: float = l[1]
	var left: float = l[2]
	# a torn dark flank down the right, so the words read over the picture
	var edge := PackedVector2Array([Vector2(s.x, 0), Vector2(left - 40 * u, 0)])
	for i in 13:
		var y := s.y * i / 12.0
		edge.append(Vector2(left - 90 * u + sin(i * 7.3) * 34 * u + (20 * u if i % 2 else 0.0), y))
	edge.append(Vector2(s.x, s.y))
	_canvas.draw_colored_polygon(edge, Color(0.02, 0.01, 0.03, 0.62 * smoothstep(0.2, 0.7, _t)))
	var mid := (left + s.x - 40 * u) * 0.5
	var jolt := Vector2(sin(_t * 71.0), cos(_t * 57.0)) * _shake * _shake * 8.0 * u
	_paint_name(mid, u, s, jolt)
	_paint_menu(mid, u, s, jolt)
	if not _ready_to_play or _shown < 0.999:
		_paint_bar(mid, u, s)


## The redrawing the pen is on: three of them, a few times a second.
func _frame() -> int:
	return int(_t * 5.0) % 3


## The name drops on, squashes once and stays, its line shivering.
func _paint_name(mid: float, u: float, s: Vector2, jolt: Vector2) -> void:
	var v := _t - SLAM_AT
	if v < -0.1:
		return
	var logo := _logos[_frame()]
	var w := minf(s.x * 0.44, 500.0 * u)
	var h := w * logo.get_height() / logo.get_width()
	var scale := Vector2.ONE
	if v < 0.0:
		scale *= lerpf(1.7, 1.0, (v + 0.1) / 0.1)
	else:
		var ring := exp(-v * 9.0) * cos(v * 30.0)
		scale = Vector2(1.0 + 0.09 * ring, 1.0 - 0.12 * ring)
	_canvas.draw_set_transform(Vector2(mid, 58 * u + h * 0.5) + jolt, -0.03, scale)
	var box := Rect2(-w * 0.5, -h * 0.5, w, h)
	# a dark edge all round, and a shadow, so the thin line holds against the picture
	for off: Vector2 in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3), Vector2(5, 8)]:
		_canvas.draw_texture_rect(logo, Rect2(box.position + off * u, box.size), false, Color(0, 0, 0, 0.9))
	_canvas.draw_texture_rect(logo, box, false, Color(1.0, 0.97, 0.88))
	_canvas.draw_set_transform(Vector2.ZERO)
	if v > 0.25:
		var shown := TAGLINE.substr(0, int((v - 0.25) * 55.0))
		var size := 17.0 * u
		var left := mid - Scrawl.width(TAGLINE, size) * 0.5
		Scrawl.draw(_canvas, shown, Vector2(left + Scrawl.width(shown, size) * 0.5, 58 * u + h + 36 * u) + jolt * 0.5,
				size, Color(0.66, 0.86, 0.82), 0, 0.1, 0.4)


func _paint_menu(mid: float, u: float, s: Vector2, jolt: Vector2) -> void:
	var top := 372.0 * u
	var step := minf(68.0 * u, (s.y - top - 56.0 * u) / _items.size())
	_rects.resize(_items.size())
	for i in _items.size():
		var y := top + i * step
		_rects[i] = Rect2(mid - 180 * u, y - step * 0.5, 360 * u, step)
		var v := _t - SLAM_AT - 0.22 - i * 0.075
		if v < 0.0:
			continue
		var id: StringName = _items[i][1]
		var text: String = _items[i][0]
		var chosen := i == _sel
		var h := (33.0 if chosen else 25.0) * u
		var w := Scrawl.width(text, h)
		# set down with a knock: a little too big, a short squash, still
		var k := exp(-v * 13.0)
		var scale := Vector2.ONE * (1.0 + 0.5 * maxf(0.0, 1.0 - v / 0.07))
		scale *= Vector2(1.0 + 0.07 * k * cos(v * 30.0), 1.0 - 0.09 * k * cos(v * 30.0))
		var col := Color(1.0, 0.82, 0.38) if chosen else Color(0.86, 0.83, 0.76)
		if not _ready_to_play and id in [&"play", &"new"]:
			col.a = 0.35
		var p := _t - _picked_at
		if chosen:
			var punch := exp(-p * 11.0) * cos(p * 32.0)
			scale *= Vector2(1.0 + 0.05 * punch, 1.0 - 0.07 * punch)
		_canvas.draw_set_transform(Vector2(mid, y) + jolt, 0.0, scale)
		# only the chosen line shivers
		Scrawl.draw(_canvas, text, Vector2.ZERO, h, col, _frame() if chosen else 0, 0.1 if chosen else 0.085)
		if chosen:
			# underlined with two quick scratches
			var run := minf(1.0, p / 0.12)
			var half := w * 0.5 + 10 * u
			var below := h * 0.5 + 9 * u
			var wob := float(_frame()) - 1.0
			for line: Array in [[Vector2(-half, below), Vector2(half, below - 4 * u)], [Vector2(-half * 0.55, below + 7 * u), Vector2(half * 0.8, below + 4 * u)]]:
				var a: Vector2 = line[0]
				var b: Vector2 = a.lerp(line[1], run)
				var pts := PackedVector2Array([a, a.lerp(b, 0.5) + Vector2(0, (2.0 + wob) * u), b])
				_canvas.draw_polyline(pts, Color(0, 0, 0, 0.85), 7.0 * u, true)
				_canvas.draw_polyline(pts, Color("d2382b"), 3.0 * u, true)
		_canvas.draw_set_transform(Vector2.ZERO)


func _paint_bar(mid: float, u: float, s: Vector2) -> void:
	var w := 300.0 * u
	var box := Rect2(mid - w * 0.5, s.y - 26 * u, w, 7 * u)
	_canvas.draw_rect(box.grow(3 * u), Color(0, 0, 0, 0.8))
	_canvas.draw_rect(Rect2(box.position, Vector2(w * _shown, box.size.y)), Color("ffb648"))
	Scrawl.draw(_canvas, _stage_text, Vector2(mid, box.position.y - 17 * u), 13.0 * u, Color(0.85, 0.82, 0.72), 0, 0.11, 0.4)


func _open_panel(id: StringName) -> void:
	_close_panel()
	_panel_id = id
	Sfx.play(&"ui_pick", -4.0, 0.9)
	var wrap := CenterContainer.new()
	wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.theme = GameTheme.make()
	add_child(wrap)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 0)
	wrap.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 10)
	card.add_child(col)
	var head := Control.new()
	var title: String = {&"how": "HOW TO PLAY", &"settings": "SETTINGS", &"controller": "CONTROLLER", &"credits": "CREDITS"}[id]
	head.custom_minimum_size = Vector2(0, 54)
	head.draw.connect(func() -> void:
		Scrawl.draw(head, title, head.size * 0.5, 34.0, Color(1.0, 0.82, 0.38), 0, 0.1))
	col.add_child(head)
	match id:
		&"how":
			for row: Array in HOW:
				col.add_child(KeyHint.new(row[0], row[1]))
		&"credits":
			for row: Array in CREDITS:
				var a := GameTheme.label(row[0], &"Bold")
				a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				col.add_child(a)
				var b := GameTheme.label(row[1], &"Small", true)
				b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				col.add_child(b)
		&"settings":
			_settings(col)
		&"controller":
			_controller_settings(col)
	var back := Button.new()
	back.text = Options.adapt_text("Back   [Esc]")
	back.focus_mode = Control.FOCUS_NONE
	back.add_theme_font_override(&"font", GameTheme.body(800))
	back.pressed.connect(_close_panel)
	col.add_child(back)
	_panel = wrap
	card.scale = Vector2(0.7, 0.7)
	card.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(card):
		return
	card.pivot_offset = card.size * 0.5
	var first := PadNav.controls(wrap)
	if not first.is_empty():
		first[0].focus_mode = Control.FOCUS_ALL
		first[0].grab_focus()
	var tw := card.create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
	tw.tween_property(card, ^"scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, ^"modulate:a", 1.0, 0.18)


## Up / down walks the open panel's buttons, ticks and sliders; left / right moves a slider.
func _panel_step(d: Vector2) -> void:
	if _panel == null:
		return
	var cur := get_viewport().gui_get_focus_owner()
	if d.x != 0.0 and cur and PadNav.nudge(cur, int(d.x)):
		return
	PadNav.focus(PadNav.step(_panel, cur, d))


## A / Enter presses what the highlight is on (with nothing highlighted, it closes the panel).
func _panel_press() -> void:
	var cur := get_viewport().gui_get_focus_owner()
	if cur == null or not _panel.is_ancestor_of(cur):
		_close_panel()
		return
	PadNav.press(cur)


func _close_panel() -> void:
	if _panel:
		_panel.queue_free()
		_panel = null
		if _panel_id in [&"settings", &"controller"]:
			Profile.save()
		_panel_id = &""


func _settings(col: VBoxContainer) -> void:
	var o: Dictionary = Profile.data.options
	_slider(col, "Volume", 0.0, 1.0, float(o.get("volume", 0.8)), func(v: float) -> void:
		o["volume"] = v
		Options.sound())
	_slider(col, "Mouse sensitivity", 0.001, 0.006, float(o.get("sens", 0.0025)), func(v: float) -> void:
		o["sens"] = v)
	_toggle(col, "Start in first person", "first_person", o)
	_toggle(col, "Longer parry window", "parry_assist", o)
	_toggle(col, "Hold the button to keep swinging", "hold_repeat", o)
	var pad_btn := Button.new()
	pad_btn.text = "Controller Settings  (%s)" % Options.pad_style_resolved().capitalize()
	pad_btn.focus_mode = Control.FOCUS_NONE
	pad_btn.add_theme_font_override(&"font", GameTheme.body(800))
	pad_btn.pressed.connect(func() -> void: _open_panel(&"controller"))
	col.add_child(pad_btn)


func _controller_settings(col: VBoxContainer) -> void:
	var o: Dictionary = Profile.data.options
	var style_row := HBoxContainer.new()
	style_row.alignment = BoxContainer.ALIGNMENT_CENTER
	style_row.add_theme_constant_override(&"separation", 8)
	col.add_child(style_row)

	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(260, 175)
	col.add_child(pic)

	var legend := GridContainer.new()
	legend.columns = 2
	legend.add_theme_constant_override(&"h_separation", 24)
	legend.add_theme_constant_override(&"v_separation", 4)
	col.add_child(legend)

	var style_btns := {}
	var refresh := func() -> void:
		var pref := String(o.get("pad_style", "auto"))
		var resolved := Options.pad_style_resolved()
		var path := "res://assets/ui/controller_%s.png" % resolved
		if ResourceLoader.exists(path):
			pic.texture = load(path)
		for k: String in style_btns:
			var b: Button = style_btns[k]
			b.modulate = GameTheme.TORCH if k == pref else Color(0.85, 0.82, 0.76)
		for ch in legend.get_children():
			ch.queue_free()
		var rows: Array = Options.pad_rows(resolved == "dualshock")
		for r: Array in rows:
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
	_slider(col, "Stick sensitivity", 1.0, 5.0, float(o.get("pad_sens", 2.6)), func(v: float) -> void:
		o["pad_sens"] = v)
	_slider(col, "Stick deadzone", 0.12, 0.45, float(o.get("pad_deadzone", 0.26)), func(v: float) -> void:
		o["pad_deadzone"] = v
		Options.apply_controller())
	_toggle(col, "Invert Y axis", "pad_invert_y", o)
	_toggle(col, "Controller vibration", "pad_rumble", o)
	# what the sticks report right now: let go of them and both should read close to 0
	var live := GameTheme.label("", &"Bold")
	live.add_theme_font_size_override(&"font_size", 18)
	col.add_child(live)
	var tick := Timer.new()
	tick.wait_time = 0.1
	tick.autostart = true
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


func _slider(col: VBoxContainer, text: String, from: float, to: float, value: float, changed: Callable) -> void:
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


func _toggle(col: VBoxContainer, text: String, key: String, o: Dictionary) -> void:
	var box := CheckButton.new()
	box.text = text
	box.focus_mode = Control.FOCUS_NONE
	box.button_pressed = bool(o.get(key, false))
	box.toggled.connect(func(on: bool) -> void: o[key] = on)
	col.add_child(box)
