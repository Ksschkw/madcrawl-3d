class_name Intro
extends CanvasLayer
## The opening story, inside the game: the IntroCave drifting past, one section of words per tap,
## a skip at the bottom corner after the first. On the web the page tells it first (web/shell.html)
## while the game is still coming down, and this is what STORY on the title plays.

signal finished

const HAND := preload("res://assets/fonts/CabinSketch.ttf")
const SOUNDS := [[&"thunder", 0.8], [&"roar", 0.55], [&"zap", 0.6], [&"splash", 0.5], [&"stomp", 0.6], [&"creak", 0.7], [&"slam", 0.55]]

var _i := 0
var _t := 0.0
var _out := -1.0              ## fading away, once >= 0
var _tapped := false
var _cave: IntroCave
var _words: Control
var _skip: Button


## The first launch of the desktop game tells it unasked.
static func wanted() -> bool:
	return not OS.has_feature("web") and OS.get_cmdline_user_args().is_empty() and not bool(Profile.data.get("intro_seen", false))


func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	var port := SubViewport.new()
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_2X
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.add_child(port)
	_cave = IntroCave.new()
	port.add_child(_cave)
	_words = Control.new()
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.mouse_filter = Control.MOUSE_FILTER_STOP
	_words.draw.connect(_paint)
	_words.gui_input.connect(_pointer)
	add_child(_words)
	_skip = Button.new()
	_skip.text = Options.adapt_text("SKIP  [SPACE] >>")
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.add_theme_font_override(&"font", GameTheme.TITLE)
	_skip.add_theme_font_size_override(&"font_size", 24)
	_skip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip.offset_right = -18.0
	_skip.offset_bottom = -14.0
	_skip.visible = false
	_skip.pressed.connect(_leave)
	add_child(_skip)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_sound()


func _sound() -> void:
	Sfx.play(SOUNDS[_i][0], -8.0, SOUNDS[_i][1])


func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 20.0)
	_t += delta
	if _out >= 0.0:
		_out += delta
		if _out > 0.8:
			set_process(false)
			finished.emit()
			queue_free()
	_words.queue_redraw()


func _input(event: InputEvent) -> void:
	Options.note_input(event)
	if event is InputEventJoypadButton and event.pressed:
		get_viewport().set_input_as_handled()
		var jb := (event as InputEventJoypadButton).button_index
		if _skip.visible and jb in [JOY_BUTTON_B, JOY_BUTTON_START]:
			_leave()
		else:
			_next()
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	get_viewport().set_input_as_handled()
	if (event as InputEventKey).physical_keycode == KEY_ESCAPE or (_skip.visible and (event as InputEventKey).physical_keycode == KEY_SPACE):
		_leave()
	else:
		_next()


func _pointer(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_next()


func _next() -> void:
	if _out >= 0.0 or _t < 0.35:
		return
	if not _tapped:
		_tapped = true
		_skip.visible = true
	if _i >= Story.INTRO.size() - 1:
		_leave()
		return
	_i += 1
	_t = 0.0
	_cave.travel(_i)
	_sound()


func _leave() -> void:
	if _out < 0.0:
		_out = 0.0
		_skip.visible = false


func _paint() -> void:
	var s := _words.size
	var u := minf(s.x / 1280.0, s.y / 800.0)
	var words: String = Story.INTRO[_i]
	var last := _i == Story.INTRO.size() - 1
	var width := minf(s.x * 0.86, 980.0 * u)
	var size := maxi(14, int((52.0 if last else 30.0) * u))
	var tall := HAND.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, width, size).y
	var top := s.y * 0.5 - tall * 0.5 if last else s.y - tall - 92.0 * u
	# dark under the words, thinning upwards
	if not last:
		for k in 8:
			var y := top - 90.0 * u + k * 16.0 * u
			_words.draw_rect(Rect2(0, y, s.x, s.y - y), Color(0, 0, 0, 0.12))
	var shown := clampf((_t - 0.15) * 1.6, 0.0, 1.0)
	var at := Vector2((s.x - width) * 0.5, top + HAND.get_ascent(size) + (1.0 - shown) * 14.0 * u)
	_words.draw_multiline_string_outline(HAND, at, words, HORIZONTAL_ALIGNMENT_CENTER, width, size, -1, int(10.0 * u) + 2, Color(0, 0, 0, 0.85 * shown))
	_words.draw_multiline_string(HAND, at, words, HORIZONTAL_ALIGNMENT_CENTER, width, size, -1,
			Color(1.0, 0.82, 0.38, shown) if last else Color(0.95, 0.91, 0.82, shown))
	if _t > 0.9:
		var beat := 0.55 + 0.45 * sin(_t * 3.4)
		var tap_txt := "TAP TO MOVE ON" if not Options.using_controller() else ("TAP / [Cross] TO MOVE ON" if Options.pad_style_resolved() == "dualshock" else "TAP / [A] TO MOVE ON")
		Scrawl.draw(_words, tap_txt, Vector2(s.x * 0.5, s.y - 40.0 * u), 15.0 * u, Color(0.7, 0.9, 0.84, beat), 0, 0.11)
	# up out of black at the start, and back into it at the end
	var dark := maxf(1.0 - _t * 1.2 if _i == 0 else 0.0, _out / 0.7 if _out >= 0.0 else 0.0)
	if dark > 0.0:
		_words.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, clampf(dark, 0.0, 1.0)))
