class_name DeathFlow
extends CanvasLayer
## What happens after a run ends, one step at a time: a stamped report on parchment; then,
## if the killer was promoted, the camera closes on it while it crows; then a short summary
## with Play Again. A win gets the report and the summary.
##
##   DeathFlow.start(main, false)

const INK := Color("3a2614")          ## iron-gall ink gone brown
const RED := Color("7e1a12")
const GREEN := Color("2c4f22")

static var active := false

var main: Node
var victory := false
var _stage := &"wait"
var _root: Control
var _dim: ColorRect
var _sheet: Control
var _stamps: Array[Control] = []
var _rows: Array[Control] = []
var _seal: Medal
var _build_tw: Tween
var _promo := {}
var _killer: Monster
var _cam: Camera3D


static func start(the_main: Node, won: bool) -> void:
	if active:
		return
	var f := DeathFlow.new()
	f.main = the_main
	f.victory = won
	the_main.add_child(f)


func _ready() -> void:
	active = true
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_promo = Grudge.last_promotion.duplicate() if not victory else {}
	var k: Variant = main.player.killed_by
	if not _promo.is_empty() and is_instance_valid(k) and k is Monster and (k as Monster).alive():
		_killer = k
	else:
		_promo.clear()
	_root = Control.new()
	_root.theme = GameTheme.make()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_dim = ColorRect.new()
	_dim.color = Color(0.12, 0.0, 0.0, 0.0) if not victory else Color(0.1, 0.08, 0.02, 0.0)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dim)
	# let the fall be seen before the paperwork arrives
	var tw := _tween()
	tw.tween_property(_dim, ^"color:a", 0.35, 1.3)
	tw.tween_callback(_show_report)


func _exit_tree() -> void:
	active = false


func _tween() -> Tween:
	return create_tween().set_ignore_time_scale(true)


func _freeze() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


# --- step one: the report -------------------------------------------------------------------

func _show_report() -> void:
	_stage = &"report"
	_freeze()
	if main.hud:
		main.hud.visible = false
	var view := _root.size
	_tween().tween_property(_dim, ^"color:a", 0.72, 0.35)
	_sheet = Parchment.new()
	_sheet.size = Vector2(620, minf(800.0, view.y - 40.0))
	_sheet.position = Vector2((view.x - _sheet.size.x) * 0.5, view.y)
	_sheet.pivot_offset = _sheet.size * 0.5
	_sheet.rotation = deg_to_rad(-4.0)
	_root.add_child(_sheet)

	var col := VBoxContainer.new()
	col.position = Vector2(56, 40)
	col.size = Vector2(_sheet.size.x - 112, _sheet.size.y - 80)
	col.add_theme_constant_override(&"separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(col)
	var clones := (Profile.data.get("clones", []) as Array).size()
	col.add_child(_ink("CHRONICLE OF THE DEPTHS" if victory else "REPORT OF A DEATH", _hand(3), 36, INK, true))
	col.add_child(_ink("set down for clone the %s" % _ordinal(maxi(1, clones + (1 if victory else 0))), GameTheme.LORE, 23, Color(INK, 0.7), true))
	var rule := Rule.new()
	rule.custom_minimum_size = Vector2(0, 26)
	col.add_child(rule)

	var secs := int(Run.seconds)
	var rows: Array = [
		["Reached" if victory else "Fell on", "floor %d of %d" % [Run.depth, Run.MAX_DEPTH]],
		["Foes felled", "%d" % Run.kills],
		["Gold carried", "%d" % main.player.gold],
		["Things smashed", "%d" % Run.smashed],
		["Time below", "%d:%02d" % [secs / 60, secs % 60]],
	]
	if not victory:
		rows.insert(1, ["Done in by", Run.cause if Run.cause != "" else "the dungeon"])
		rows.append(["Sunshards salvaged", "+%d" % maxi(1, Run.depth / 2)])
	_rows.clear()
	for r: Array in rows:
		var row := LedgerRow.new()
		row.key = r[0]
		row.value = r[1]
		row.custom_minimum_size = Vector2(0, 44)
		row.modulate.a = 0.0
		col.add_child(row)
		_rows.append(row)
	col.add_child(_ink("chart no. %d" % Run.run_seed, GameTheme.LORE, 17, Color(INK, 0.45), true))

	_stamps.clear()
	var w := _sheet.size.x
	var h := _sheet.size.y
	_stamps.append(_stamp("ESCAPED" if victory else "DECEASED", "FLOOR %d OF %d" % [Run.depth, Run.MAX_DEPTH],
		&"sunshard" if victory else &"skull", GREEN if victory else RED, 104.0, Vector2(w * 0.69, h * 0.80), -13.0))
	if not _promo.is_empty():
		var mark := _stamp("KILLER PROMOTED", "GRUDGE ENTERED", &"", Color("232052"), 82.0, Vector2(w * 0.29, h * 0.83), 11.0)
		(mark as Stamp).stars = int(_promo.get("rank", 0)) + 1
		_stamps.append(mark)

	_seal = _medal("NEXT", "Space", RED, 62.0, null, &"confirm")
	_seal.position = Vector2(_sheet.position.x + _sheet.size.x - 70, view.y - 180)
	_seal.modulate.a = 0.0
	_seal.pressed.connect(_advance)

	_build_tw = _tween()
	_build_tw.tween_property(_sheet, ^"position:y", (view.y - _sheet.size.y) * 0.5, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_build_tw.parallel().tween_property(_sheet, ^"rotation", deg_to_rad(-1.2), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for row in _rows:
		_build_tw.tween_callback(Sfx.play.bind(&"ui_pick", -6.0, 1.3))
		_build_tw.tween_property(row, ^"modulate:a", 1.0, 0.14)
	for s in _stamps:
		_build_tw.tween_interval(0.2)
		_build_tw.tween_property(s, ^"scale", Vector2.ONE, 0.16).from(Vector2.ONE * 3.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_build_tw.parallel().tween_property(s, ^"modulate:a", 1.0, 0.1)
		_build_tw.tween_callback(_thump)
	_build_tw.tween_property(_seal, ^"modulate:a", 1.0, 0.2)


func _thump() -> void:
	Sfx.play(&"slam", -4.0, 1.15)
	var at := _sheet.position
	var tw := _tween()
	for off: Vector2 in [Vector2(7, 9), Vector2(-5, -4), Vector2(2, 3), Vector2.ZERO]:
		tw.tween_property(_sheet, ^"position", at + off, 0.035)


func _stamp(top: String, bottom: String, icon_id: StringName, col: Color, radius: float, at: Vector2, degrees: float) -> Control:
	var s := Stamp.new()
	s.top = top
	s.bottom = bottom
	s.icon_id = icon_id
	s.ink = col
	s.size = Vector2.ONE * radius * 2.0
	s.pivot_offset = s.size * 0.5
	s.position = at - s.size * 0.5
	s.rotation = deg_to_rad(degrees)
	s.modulate.a = 0.0
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(s)
	return s


## The serif the report is written in, its letters spread as on an old letterhead.
static func _hand(spread: int) -> Font:
	var f := FontVariation.new()
	f.base_font = GameTheme.LORE
	f.spacing_glyph = spread
	return f


static func _ordinal(n: int) -> String:
	var tail := "th"
	if n % 100 < 11 or n % 100 > 13:
		tail = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, tail]


# --- step two: the killer crows --------------------------------------------------------------

func _show_killer() -> void:
	_stage = &"killer"
	var out := _tween().set_parallel()
	out.tween_property(_sheet, ^"position:y", -_sheet.size.y - 60.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	out.tween_property(_seal, ^"modulate:a", 0.0, 0.2)
	out.tween_property(_dim, ^"color:a", 0.0, 0.5)
	out.chain().tween_callback(_sheet.queue_free)
	out.tween_callback(_seal.queue_free)
	# colour comes back for the show, and the body steps out of the shot
	if main.mood:
		main.mood.visible = false
	for n: Node3D in [main.player.hands, main.player._body_model]:
		if n:
			n.visible = false
	_frame_killer()


## A camera of its own that glides from the player's eyes to a few steps in front of the
## killer, on whichever side has room.
func _frame_killer() -> void:
	var from: Camera3D = get_viewport().get_camera_3d()
	var at := _killer.global_position
	var tall := maxf(_killer.head_height, 0.8)
	var look := at + Vector3.UP * tall * 0.62
	var dist := clampf(tall * 2.6, 2.8, 6.5)
	var toward: Vector3 = main.player.global_position - at
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.1 else Vector3.BACK
	var map: DungeonMap = main.map
	var spot := look + toward * dist
	var found := false
	for scale: float in [1.0, 0.75, 0.55]:
		for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2, PI]:
			var p := look + toward.rotated(Vector3.UP, turn) * dist * scale
			var c := map.cell_of(p)
			if map.inside(c) and map.walkable(c) and main.line_of_sight(map.cell_of(at), c):
				spot = p
				found = true
				break
		if found:
			break
	spot.y = look.y + 0.25
	var face := spot - at
	_killer.rotation = Vector3(0.0, atan2(-face.x, -face.z), 0.0)
	_killer.process_mode = Node.PROCESS_MODE_ALWAYS
	_killer.set_physics_process(false)
	_killer.celebrate()

	_cam = Camera3D.new()
	_cam.process_mode = Node.PROCESS_MODE_ALWAYS
	main.add_child(_cam)
	_cam.global_transform = from.global_transform
	_cam.fov = from.fov
	_cam.make_current()
	# aimed a little low, so the banner does not cover its feet
	var goal := Transform3D(Basis.IDENTITY, spot).looking_at(look + Vector3.DOWN * tall * 0.22, Vector3.UP)
	var start_xf := from.global_transform
	var tw := _tween()
	tw.tween_method(func(k: float) -> void: _cam.global_transform = start_xf.interpolate_with(goal, k), 0.0, 1.0, 1.1) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(_cam, ^"fov", 52.0, 1.1)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffd9a0")
	lamp.light_energy = 0.0
	lamp.omni_range = dist * 2.4
	_cam.add_child(lamp)
	lamp.position = Vector3(1.0, 0.8, -dist * 0.35)
	tw.parallel().tween_property(lamp, ^"light_energy", 1.8, 1.1)
	tw.tween_callback(_show_promotion)
	Sfx.play(&"roar", -2.0, 1.1)


func _show_promotion() -> void:
	Sfx.play(&"ui_praise")
	var view := _root.size
	var banner := Banner.new()
	banner.size = Vector2(minf(880.0, view.x - 80.0), 210)
	banner.position = Vector2((view.x - banner.size.x) * 0.5, view.y)
	banner.name_text = String(_promo.get("name", _killer.display_name))
	var rank := int(_promo.get("rank", 0))
	banner.rank = rank
	banner.line_text = "has earned a name" if bool(_promo.get("new", false)) else "is now a %s" % String(_promo.get("rank_name", "Captain"))
	var entry := Grudge.find_id(String(_promo.get("id", "")))
	if entry.is_empty():
		for e: Dictionary in Grudge.active_list():
			if e.get("name") == banner.name_text:
				entry = e
	banner.detail_text = Grudge.describe(entry)
	_root.add_child(banner)
	_tween().tween_property(banner, ^"position:y", view.y - banner.size.y - 30.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sheet = banner
	_seal = _medal("NEXT", "Space", RED, 58.0, null, &"confirm")
	_seal.position = Vector2(banner.position.x + banner.size.x - 90, view.y - banner.size.y - 130.0)
	_seal.pressed.connect(_advance)
	_stage = &"crowing"


# --- step three: the summary ------------------------------------------------------------------

func _show_summary() -> void:
	_stage = &"summary"
	var view := _root.size
	var old := _sheet
	var out := _tween().set_parallel()
	out.tween_property(old, ^"position:y", view.y + 40.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	out.tween_property(_seal, ^"modulate:a", 0.0, 0.2)
	out.tween_property(_dim, ^"color:a", 0.7, 0.35)
	out.chain().tween_callback(old.queue_free)
	out.tween_callback(_seal.queue_free)

	var box := Control.new()
	box.size = Vector2(900, 560)
	box.position = (view - box.size) * 0.5
	box.pivot_offset = box.size * 0.5
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	var head := _ink("YOU ESCAPED" if victory else "YOU DIED", GameTheme.TITLE, 130, Color("ffcf6a") if victory else Color("ff5b4a"), true)
	head.add_theme_constant_override(&"outline_size", 18)
	head.add_theme_color_override(&"font_outline_color", Color("140808"))
	head.position = Vector2(0, 0)
	head.size = Vector2(box.size.x, 160)
	box.add_child(head)
	var said := "All eight floors, and out into the air." if victory else "Floor %d, done in by %s." % [Run.depth, Run.cause if Run.cause != "" else "the dungeon"]
	var sub := _ink(said, GameTheme.LORE, 34, GameTheme.RUNE, true)
	sub.position = Vector2(0, 168)
	sub.size = Vector2(box.size.x, 48)
	box.add_child(sub)

	var badges: Array = [[&"torch", "%d" % Run.depth, "floor"], [&"skull", "%d" % Run.kills, "kills"], [&"gold", "%d" % main.player.gold, "gold"]]
	for i in badges.size():
		var b := Coin.new()
		b.icon_id = badges[i][0]
		b.value = badges[i][1]
		b.label = badges[i][2]
		b.size = Vector2(120, 120)
		b.position = Vector2(box.size.x * 0.5 - 210 + i * 150, 232)
		box.add_child(b)

	var again := _medal("PLAY AGAIN", "R", Color("b86a14"), 86.0, box, &"confirm")
	again.position = Vector2(box.size.x * 0.5 - 230, 372)
	again.pressed.connect(_play_again)
	var camp := _medal("MEMORY", "B", Color("41364f"), 68.0, box, &"back")
	camp.position = Vector2(box.size.x * 0.5 + 90, 390)
	camp.pressed.connect(_go_camp)
	box.scale = Vector2.ONE * 0.7
	box.modulate.a = 0.0
	var tw := _tween().set_parallel()
	tw.tween_property(box, ^"scale", Vector2.ONE, 0.4).set_delay(0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, ^"modulate:a", 1.0, 0.25).set_delay(0.15)


# --- moving on -------------------------------------------------------------------------------

func _advance() -> void:
	match _stage:
		&"report":
			if _build_tw and _build_tw.is_running():
				_build_tw.set_speed_scale(8.0)    # a second press moves on
				return
			Sfx.play(&"ui_pick")
			if _killer and is_instance_valid(_killer):
				_show_killer()
			else:
				_show_summary()
		&"crowing":
			Sfx.play(&"ui_pick")
			_show_summary()


func _play_again() -> void:
	var tree := get_tree()
	Sfx.play(&"ui_pick")
	Run.new_run()
	Transition.run(tree, func() -> void:
		tree.paused = false
		tree.reload_current_scene(), "FLOOR 1")


func _go_camp() -> void:
	var tree := get_tree()
	Sfx.play(&"ui_pick")
	if Lab.active:
		Lab.restore()
	Transition.run(tree, func() -> void:
		tree.paused = false
		tree.change_scene_to_file("res://hub/hub.tscn"), "THE MEMORY")


func _input(event: InputEvent) -> void:
	Options.note_input(event)
	if event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if not event.pressed or Transition.busy():
			return
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A, JOY_BUTTON_X:
				if _stage == &"summary":
					_play_again()
				else:
					_advance()
			JOY_BUTTON_B:
				if _stage == &"summary":
					_go_camp()
		return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if not event.pressed or event.echo or Transition.busy():
			return
		match event.keycode:
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E:
				_advance()
			KEY_R:
				if _stage == &"summary":
					_play_again()
			KEY_B:
				if _stage == &"summary":
					_go_camp()


# --- drawn things ------------------------------------------------------------------------------

static func _ink(text: String, font: Font, size: int, col: Color, centred := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centred:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## key: the keyboard's key; pad: the button's name for Options.btn_short, shown instead while a
## controller is in hand (it follows the hand that last moved, so it is always the right one)
func _medal(text: String, key: String, col: Color, radius: float, parent: Control = null, pad := &"") -> Medal:
	var m := Medal.new()
	m.text = text
	m.key = key
	m.kb_key = key
	m.pad_key = pad
	m.colour = col
	m.size = Vector2.ONE * radius * 2.0
	m.pivot_offset = m.size * 0.5
	(parent if parent else _root).add_child(m)
	return m


## A round button like a wax seal: a wobbly blob, its word, and the key under it.
class Medal extends Control:
	signal pressed
	var text := ""
	var key := ""
	var colour := Color.RED
	var hot := false
	var kb_key := ""
	var pad_key := &""
	var _t := 0.0

	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void: _hover(true))
		mouse_exited.connect(func() -> void: _hover(false))

	func _hover(on: bool) -> void:
		hot = on
		if on:
			Sfx.play(&"ui_pick", -12.0, 1.6)
		create_tween().set_ignore_time_scale(true).tween_property(self, ^"scale", Vector2.ONE * (1.12 if on else 1.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _process(delta: float) -> void:
		_t += delta / maxf(Engine.time_scale, 0.02)
		if pad_key != &"":
			key = Options.btn_short(pad_key) if Options.using_controller() else kb_key
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			pressed.emit()

	func _blob(r: float, at: Vector2) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 64:
			var a := TAU * i / 64.0
			pts.append(at + Vector2.from_angle(a) * r * (1.0 + 0.04 * sin(a * 3.0 + 1.3) + 0.028 * sin(a * 7.0 + 0.4) + 0.014 * sin(a * 17.0)))
		return pts

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5 - 4.0
		var base := colour.lightened(0.08) if hot else colour
		draw_colored_polygon(_blob(r, c + Vector2(3, 6)), Color(0, 0, 0, 0.45))
		draw_colored_polygon(_blob(r, c), base.darkened(0.18))
		# the raised ring the die pushed up, lit from the top left
		draw_circle(c, r * 0.80, base.darkened(0.38), true, -1.0, true)
		draw_circle(c + Vector2(1.5, 2.0), r * 0.76, base.lightened(0.14), true, -1.0, true)
		draw_circle(c, r * 0.745, base.darkened(0.06), true, -1.0, true)
		for i in 7:
			draw_circle(c - Vector2.ONE * r * 0.025 * i, r * (0.72 - i * 0.085), Color(base.lightened(0.22), 0.09), true, -1.0, true)
		draw_arc(c, r * 0.90, PI * 1.02, PI * 1.55, 24, Color(1, 0.85, 0.75, 0.28), 3.0, true)
		draw_arc(c, r * 0.66, 0, TAU, 56, Color(base.darkened(0.45), 0.7), 1.5, true)
		var words := text.split(" ")
		var font := DeathFlow._hand(1)
		var fs := int(r * (0.38 if words.size() == 1 else 0.33))
		var y := c.y - (words.size() - 1) * fs * 0.52 + fs * 0.32
		for w in words:
			var width := font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var at := Vector2(c.x - width * 0.5, y)
			draw_string(font, at + Vector2(1.5, 2.0), w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, base.darkened(0.6))
			draw_string(font, at, w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("f3ddc0"))
			y += fs * 1.04
		if key != "":
			var kf := GameTheme.body(700)
			var kw := kf.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 14.0
			draw_string(kf, Vector2(c.x - kw * 0.5, size.y + 16.0), key, HORIZONTAL_ALIGNMENT_CENTER, kw, 14, Color("f3ddc0", 0.65))


## The sheet: a soft shadow, then the paper itself on top (shaders/parchment.gdshader).
class Parchment extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var paper := ColorRect.new()
		paper.size = size
		paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/parchment.gdshader")
		mat.set_shader_parameter(&"px", size)
		paper.material = mat
		add_child(paper)
		move_child(paper, 0)

	func _draw() -> void:
		for i in 6:
			var grow := 2.0 + i * 4.0
			draw_rect(Rect2(Vector2(14, 18) - Vector2.ONE * grow * 0.5, size - Vector2(20, 20) + Vector2.ONE * grow), Color(0, 0, 0, 0.09))


## Two thin ruled lines and a small flourish between them.
class Rule extends Control:
	func _draw() -> void:
		var y := size.y * 0.5
		var c := Color("3a2614", 0.6)
		var mid := size.x * 0.5
		for side: float in [-1.0, 1.0]:
			draw_line(Vector2(mid + side * 30, y - 1.5), Vector2(mid + side * mid, y - 1.5), c, 1.2, true)
			draw_line(Vector2(mid + side * 30, y + 2.5), Vector2(mid + side * mid * 0.92, y + 2.5), Color(c, 0.35), 1.0, true)
			draw_arc(Vector2(mid + side * 17, y), 9.0, -PI * 0.5, -PI * 0.5 + side * TAU * 0.8, 20, c, 1.2, true)
		draw_circle(Vector2(mid, y), 2.6, c, true, -1.0, true)


## "Fell on . . . . . floor 3"
class LedgerRow extends Control:
	var key := ""
	var value := ""

	func _draw() -> void:
		var f := GameTheme.LORE
		var base := size.y - 12.0
		var kw := f.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var vs := 31
		var vw := f.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, vs).x
		while vw > size.x - kw - 40.0 and vs > 18:
			vs -= 2
			vw = f.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, vs).x
		draw_string(f, Vector2(0, base), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("3a2614", 0.72))
		var x := kw + 12.0
		while x < size.x - vw - 14.0:
			draw_circle(Vector2(x, base - 1), 1.0, Color("3a2614", 0.35), true, -1.0, true)
			x += 9.0
		# written twice, a hair apart, so the nib looks to have bitten
		for off: float in [0.0, 0.7]:
			draw_string(f, Vector2(size.x - vw + off, base), value, HORIZONTAL_ALIGNMENT_LEFT, -1, vs, Color("2a180a", 0.9))


## A round rubber stamp: two rings, words bent round them, a mark in the middle, and ink
## that did not take everywhere.
class Stamp extends Control:
	var top := ""
	var bottom := ""
	var icon_id := &"skull"
	var stars := 0
	var ink := Color.RED
	var _rng := RandomNumberGenerator.new()

	func _draw() -> void:
		_rng.seed = hash(top)
		var c := size * 0.5
		var r := size.x * 0.5 - 4.0
		_ring(c, r, 4.0)
		_ring(c, r * 0.93, 1.4)
		_ring(c, r * 0.64, 1.8)
		var fs := int(r * 0.19)
		_bend(top, c, r * 0.73, fs, true)
		_bend(bottom, c, r * 0.83, int(r * 0.145), false)
		for side: float in [-1.0, 1.0]:
			draw_circle(c + Vector2(side * r * 0.785, 0), r * 0.028, Color(ink, 0.8), true, -1.0, true)
		if icon_id != &"":
			draw_texture_rect(GameTheme.icon(icon_id), Rect2(c - Vector2.ONE * r * 0.36, Vector2.ONE * r * 0.72), false, Color(ink, 0.82))
		# or one star for each rank reached
		for i in stars:
			var at := c + Vector2((i - (stars - 1) * 0.5) * r * 0.36, 0)
			var pts := PackedVector2Array()
			for k in 10:
				pts.append(at + Vector2.from_angle(-PI * 0.5 + k * PI * 0.2) * r * (0.2 if k % 2 == 0 else 0.085))
			draw_colored_polygon(pts, Color(ink, 0.84))

	func _ring(c: Vector2, r: float, wide: float) -> void:
		var n := 72
		for i in n:
			# patchy: heavier where the hand leaned, faint where it did not
			var press := 0.72 + 0.24 * sin(i * TAU / n + 0.9) + _rng.randf_range(-0.22, 0.12)
			draw_arc(c, r, TAU * i / n, TAU * (i + 1.08) / n, 4, Color(ink, clampf(press, 0.2, 0.95)), wide, true)

	func _bend(words: String, c: Vector2, r: float, fs: int, over: bool) -> void:
		var f := GameTheme.body(800)
		var spread := 1.0 + fs * 0.12
		var total := 0.0
		for ch in words:
			total += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + spread
		var turn := 1.0 if over else -1.0
		var a := (-PI * 0.5 if over else PI * 0.5) - turn * total / r * 0.5
		for ch in words:
			var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var mid := a + turn * (w + spread) * 0.5 / r
			draw_set_transform(c + Vector2.from_angle(mid) * r, mid + turn * PI * 0.5, Vector2.ONE)
			draw_string(f, Vector2(-w * 0.5, fs * 0.36), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ink, _rng.randf_range(0.66, 0.95)))
			a += turn * (w + spread) / r
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The ribbon under the crowing killer: its name, its new standing and what it gained.
class Banner extends Control:
	var name_text := ""
	var line_text := ""
	var detail_text := ""
	var rank := 0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		# swallow tails behind
		for side: float in [-1.0, 1.0]:
			var x := 0.0 if side < 0.0 else w
			draw_colored_polygon(PackedVector2Array([Vector2(x - side * 60, 50), Vector2(x + side * 40, 50), Vector2(x + side * 8, h * 0.55), Vector2(x + side * 40, h - 20), Vector2(x - side * 60, h - 20)]), Color("5e130d"))
		var body := PackedVector2Array([Vector2(24, 12), Vector2(w * 0.5, 0), Vector2(w - 24, 12), Vector2(w - 8, h - 14), Vector2(w * 0.5, h - 2), Vector2(8, h - 14)])
		draw_colored_polygon(body, Color("9c2418"))
		var loop := body.duplicate()
		loop.append(body[0])
		draw_polyline(loop, Color("140808"), 5.0, true)
		draw_line(Vector2(34, 24), Vector2(w - 34, 24), Color("f0c36a", 0.8), 2.0, true)
		draw_line(Vector2(24, h - 26), Vector2(w - 24, h - 26), Color("f0c36a", 0.8), 2.0, true)
		# one star for each rank reached
		for i in rank + 1:
			_star(Vector2(w * 0.5 + (i - rank * 0.5) * 44.0, 2.0), 20.0)
		_line(GameTheme.TITLE, name_text.to_upper(), 82.0, 60, Color("fff1d6"), 10)
		_line(GameTheme.LORE, line_text, 124.0, 30, Color("ffd98a"), 6)
		_line(GameTheme.body(700), detail_text, 164.0, 20, Color("fff1d6", 0.9), 4)

	func _line(font: Font, text: String, y: float, fs: int, col: Color, outline: int) -> void:
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		while width > size.x - 70.0 and fs > 14:
			fs -= 2
			width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2((size.x - width) * 0.5, y)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline, Color("140808"))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

	func _star(c: Vector2, r: float) -> void:
		var pts := PackedVector2Array()
		for i in 10:
			pts.append(c + Vector2.from_angle(-PI * 0.5 + i * PI * 0.2) * (r if i % 2 == 0 else r * 0.45))
		draw_colored_polygon(pts, Color("f0c36a"))
		pts.append(pts[0])
		draw_polyline(pts, Color("140808"), 2.5, true)


## A little round tally on the summary.
class Coin extends Control:
	var icon_id := &"skull"
	var value := ""
	var label := ""

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c + Vector2(3, 5), 56, Color(0, 0, 0, 0.4))
		draw_circle(c, 56, Color("1a1320"))
		draw_arc(c, 53, 0, TAU, 48, Color("b08d4c"), 4.0, true)
		draw_texture_rect(GameTheme.icon(icon_id), Rect2(c + Vector2(-15, -40), Vector2(30, 30)), false, Color("f0d594"))
		var width := GameTheme.TITLE.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
		draw_string(GameTheme.TITLE, Vector2(c.x - width * 0.5, c.y + 22), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color("fff1d6"))
		draw_string(GameTheme.body(700), Vector2(0, c.y + 42), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color("fff1d6", 0.65))
