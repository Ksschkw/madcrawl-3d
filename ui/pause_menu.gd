class_name PauseMenu
extends Control
## Pause, opened with Esc: the world stops and a round dial is conjured. Eight things to do sit
## round its rim as wedges, each with its sign; the middle says where you are and what the
## pointed-at wedge does. Help and the settings pages are shown inside the same circle.

signal wants_close

const MID := Vector2(500, 500)
const INNER := 196.0
const OUTER := 452.0
const GAP := 0.028

var world: Node
var hud: Node
var _info := ""
var _hover := -1
var _page_repeat := PadNav.Repeat.new()
var _page := &""           ## "settings" or "controller" while a settings page is up
var _page_box: Control
var _lift := PackedFloat32Array()
var _sure := -1            ## a wedge asking to be clicked again before it throws the run away
var _help := false
var _help_box: Control
var _help_pic: TextureRect
var _help_grid: GridContainer
var _t := 0.0
var _items: Array[Dictionary] = []


func setup(w: Node, h: Node) -> void:
	world = w
	hud = h
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_items = [
		_item("Resume", &"eye", "Esc", "Back into the dark.", func() -> void: wants_close.emit()),
		_item("Map", &"scroll", "M", "The whole floor, as far as you have seen it.", _open_full_map),
		_item("Memories", &"rune", "K", "The Knight's skills.", _open_skills),
		_item("Pack", &"pack", "I", "What you carry and wear.", _open_pack),
		_item("Help", &"unknown", "H", "Every key and what it does.", func() -> void: _show_help(true)),
		_item("Settings", &"gear", "", "Sound, mouse and controller.", func() -> void: _open_page(&"settings")),
		_item("Restart", &"skull", "", "Give up this run and start again from floor 1.", _restart_run, true),
		_item("Memory", &"sunshard", "", "Step back into the Memory.", _return_camp, true),
		_item("Main Menu", &"door", "", "Back to the title screen. Continue starts this floor again.", _to_title, true),
	]
	if Lab.active:
		_items.append(_item("Leave Lab", &"potion", "", "Back to your own run.", _lab))
	_lift.resize(_items.size())
	_build_help()


static func _item(title: String, icon: StringName, key: String, note: String, then: Callable, risky := false) -> Dictionary:
	return {"title": title, "icon": icon, "key": key, "note": note, "then": then, "risky": risky}


func opened() -> void:
	_close_page()
	_show_help(false)
	_hover = -1
	_sure = -1
	_lift.fill(0.0)
	if world and world.player:
		var p: Player = world.player
		var lvl := int(p.xp_sys.level) if p.xp_sys else 1
		_info = "Floor %d  ·  %d / %d health\n%d gold  ·  memory %d" % [int(world.depth), ceili(p.hp), ceili(p.max_hp), int(p.gold), lvl]


## Steers its own highlight with the sticks: the circle's shared walking is not wanted here.
func own_pad() -> void:
	pass


func raw_input(event: InputEvent) -> bool:
	Options.note_input(event)
	if _page != &"":
		return _page_input(event)
	if event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_B, JOY_BUTTON_START:
				if _help:
					_show_help(false)
				else:
					wants_close.emit()
				return true
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER:
				if not _help and not _items.is_empty():
					_hover = posmod((_hover if _hover >= 0 else 0) - 1, _items.size())
					_sure = -1
					Options.ui_tick(-12.0, 1.5)
				return true
			JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER:
				if not _help and not _items.is_empty():
					_hover = posmod((_hover if _hover >= 0 else -1) + 1, _items.size())
					_sure = -1
					Options.ui_tick(-12.0, 1.5)
				return true
			JOY_BUTTON_A, JOY_BUTTON_X:
				if _help:
					_show_help(false)
				elif _hover >= 0:
					press(_hover)
				return true
	if not (event is InputEventKey and event.pressed and not event.echo):
		return false
	match (event as InputEventKey).physical_keycode:
		KEY_ESCAPE:
			if _help:
				_show_help(false)
			else:
				wants_close.emit()
			return true
		KEY_M:
			_open_full_map()
			return true
		KEY_K:
			_open_skills()
			return true
		KEY_I:
			_open_pack()
			return true
		KEY_H:
			_show_help(not _help)
			return true
		KEY_LEFT, KEY_UP:
			if not _help and not _items.is_empty():
				_hover = posmod((_hover if _hover >= 0 else 0) - 1, _items.size())
				_sure = -1
				Options.ui_tick(-12.0, 1.5)
			return true
		KEY_RIGHT, KEY_DOWN:
			if not _help and not _items.is_empty():
				_hover = posmod((_hover if _hover >= 0 else -1) + 1, _items.size())
				_sure = -1
				Options.ui_tick(-12.0, 1.5)
			return true
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _help:
				_show_help(false)
			elif _hover >= 0:
				press(_hover)
			return true
	return false


## Which wedge a point of the dial is over: the first is at the top, then clockwise.
func wedge_at(at: Vector2) -> int:
	var from := at - MID
	var d := from.length()
	if _help or _page != &"" or d < INNER or d > OUTER + 24.0:
		return -1
	var turn := TAU / _items.size()
	return int(floor(wrapf(from.angle() + PI * 0.5 + turn * 0.5, 0.0, TAU) / turn))


func _gui_input(event: InputEvent) -> void:
	if _page != &"":
		return
	if event is InputEventMouseMotion:
		var now := wedge_at((event as InputEventMouseMotion).position)
		if now != _hover:
			_hover = now
			_sure = -1
			if now >= 0:
				Options.ui_tick(-12.0, 1.5)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _help:
			if (event.position as Vector2).distance_to(MID + Vector2(0, 340)) < 80.0:
				_show_help(false)
			return
		press(wedge_at(event.position))


## Does what wedge `i` says. The ones that lose the run ask once first.
func press(i: int) -> void:
	if i < 0:
		return
	if _items[i].risky and _sure != i:
		_sure = i
		_hover = i
		Sfx.play(&"bump", -6.0, 0.9)
		return
	_sure = -1
	Sfx.play(&"ui_pick", -3.0, 1.1)
	(_items[i].then as Callable).call()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var real := delta / maxf(Engine.time_scale, 0.01)
	_t += real
	if _page != &"":
		# the left stick walks the page's rows, one step per push
		var d := _page_repeat.tick(real)
		if d != Vector2.ZERO:
			_page_step(d)
	elif not _help and not _items.is_empty():
		var pads := Input.get_connected_joypads()
		if not pads.is_empty():
			if _hover < 0 and Options.using_controller():
				_hover = 0
			# either stick points straight at a wedge: push it toward the one you want
			var jid := Options.active_pad()
			for right in [false, true]:
				var v := Options.stick(jid, right, 0.6)
				if v == Vector2.ZERO:
					continue
				var now := wedge_at(MID + v.normalized() * ((INNER + OUTER) * 0.5))
				if now >= 0 and now != _hover:
					_hover = now
					_sure = -1
					Options.ui_tick(-12.0, 1.5)
				break
	for i in _items.size():
		_lift[i] = move_toward(_lift[i], 1.0 if i == _hover else 0.0, real * 7.0)
	queue_redraw()


func _draw() -> void:
	draw_circle(MID, 484.0, Color("0d0a11", 0.95), true, -1.0, true)
	draw_arc(MID, 484.0, 0, TAU, 128, MapArt.BRASS, 7.0, true)
	draw_arc(MID, 468.0, 0, TAU, 128, Color(MapArt.BRASS, 0.35), 2.0, true)
	for i in 72:
		var dir := Vector2.from_angle(TAU * i / 72.0 + _t * 0.05)
		draw_line(MID + dir * 468.0, MID + dir * (458.0 if i % 6 == 0 else 463.0), Color(MapArt.BRASS, 0.6), 2.0, true)
	if _help:
		_draw_back()
		return
	if _page != &"":
		return
	var turn := TAU / _items.size()
	for i in _items.size():
		var it := _items[i]
		var mid := -PI * 0.5 + turn * i
		var lift := ease(_lift[i], 0.4)
		var asking := _sure == i
		var out := OUTER - 8.0 + lift * 14.0
		var from := mid - turn * 0.5 + GAP
		var to := mid + turn * 0.5 - GAP
		var shape := PackedVector2Array()
		for k in 17:
			shape.append(MID + Vector2.from_angle(lerpf(from, to, k / 16.0)) * out)
		for k in 17:
			shape.append(MID + Vector2.from_angle(lerpf(to, from, k / 16.0)) * INNER)
		var face := Color("241a2c").lerp(Color("8a5c14"), lift * 0.75)
		if asking:
			face = Color("7a2018")
		draw_colored_polygon(shape, face)
		shape.append(shape[0])
		draw_polyline(shape, MapArt.BRASS.lerp(Color("fff1d6"), lift), 2.0 + lift * 2.5, true)
		var at := MID + Vector2.from_angle(mid) * (lerpf(INNER, out, 0.52))
		var s := 68.0 + lift * 16.0
		draw_texture_rect(GameTheme.icon(it.icon), Rect2(at - Vector2(s * 0.5, s * 0.82), Vector2(s, s)), false, Color("fff1d6"))
		_centred(GameTheme.TITLE, "SURE?" if asking else String(it.title).to_upper(), at + Vector2(0, 40), 34, Color("fff1d6"), 2.0 * (lerpf(INNER, out, 0.52)) * sin(turn * 0.5) - 16.0)
		if it.key != "" and not Options.using_controller():
			_centred(GameTheme.body(800), "[%s]" % it.key, at + Vector2(0, 66), 22, Color("ffd98a"))
		elif Options.using_controller() and i == _hover:
			_centred(GameTheme.body(800), "[%s]" % Options.btn_short(&"confirm"), at + Vector2(0, 66), 22, Color("ffd98a"))

	draw_circle(MID, INNER - 16.0, Color("17121d"), true, -1.0, true)
	draw_arc(MID, INNER - 16.0, 0, TAU, 96, MapArt.BRASS, 3.0, true)
	draw_arc(MID, INNER - 26.0, -_t * 0.4, -_t * 0.4 + PI * 0.6, 24, Color(MapArt.BRASS, 0.5), 2.0, true)
	draw_arc(MID, INNER - 26.0, -_t * 0.4 + PI, -_t * 0.4 + PI * 1.6, 24, Color(MapArt.BRASS, 0.5), 2.0, true)
	_centred(GameTheme.TITLE, "PAUSED" if _hover < 0 else String(_items[_hover].title).to_upper(), MID + Vector2(0, -44), 56, GameTheme.TORCH)
	var words := _info
	if _hover >= 0:
		words = (("Press %s again to do it." % Options.btn_short(&"confirm")) if Options.using_controller() else "Click again to do it.") if _sure == _hover else String(_items[_hover].note)
	var font := GameTheme.body(800)
	draw_multiline_string_outline(font, MID + Vector2(-150, 8), words, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 24, -1, 6, Color(0.03, 0.01, 0.04, 0.95))
	draw_multiline_string(font, MID + Vector2(-150, 8), words, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 24, -1,
		Color("ff9a80") if _sure >= 0 else Color("fff4dc"))
	if Options.using_controller():
		_centred(GameTheme.body(800), "Stick: point at one   [%s] choose" % Options.btn_short(&"confirm"), MID + Vector2(0, 130), 20, Color("ffd98a"))


func _draw_back() -> void:
	_centred(GameTheme.TITLE, "HOW TO SURVIVE", MID + Vector2(0, -352), 46, GameTheme.TORCH)
	draw_circle(MID + Vector2(0, 340), 62.0, Color("241a2c"), true, -1.0, true)
	draw_arc(MID + Vector2(0, 340), 62.0, 0, TAU, 64, MapArt.BRASS, 3.0, true)
	_centred(GameTheme.TITLE, "BACK", MID + Vector2(0, 345), 34, Color("fff1d6"))
	_centred(GameTheme.body(800), "[%s]" % Options.btn_short(&"back") if Options.using_controller() else "[Esc]", MID + Vector2(0, 372), 21, Color("ffd98a"))


func _centred(font: Font, text: String, at: Vector2, size_px: int, col: Color, fit := 0.0) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	if fit > 0.0 and w > fit:
		# too wide for its wedge: a smaller size that fits
		size_px = maxi(16, int(floor(size_px * fit / w)))
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string_outline(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 8, Color(0.03, 0.01, 0.04, 0.9))
	draw_string(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


func _build_help() -> void:
	_help_box = CenterContainer.new()
	_help_box.position = MID - Vector2(360, 300)
	_help_box.size = Vector2(720, 580)
	_help_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_box.visible = false
	add_child(_help_box)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_box.add_child(box)
	_help_pic = TextureRect.new()
	_help_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_help_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_help_pic.custom_minimum_size = Vector2(300, 200)
	_help_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_help_pic)
	_help_grid = GridContainer.new()
	_help_grid.columns = 2
	_help_grid.add_theme_constant_override(&"h_separation", 30)
	_help_grid.add_theme_constant_override(&"v_separation", 7)
	_help_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_help_grid)


## The help page: the keys, or the controller in hand with its picture.
func _fill_help() -> void:
	if _help_grid == null:
		return
	for ch in _help_grid.get_children():
		ch.queue_free()
	var pad := Options.using_controller()
	_help_pic.visible = pad
	if pad:
		var style := Options.pad_style_resolved()
		var path := "res://assets/ui/controller_%s.png" % style
		if ResourceLoader.exists(path):
			_help_pic.texture = load(path)
		for r: Array in Options.pad_rows(style == "dualshock"):
			_help_grid.add_child(KeyHint.new(String(r[0]), String(r[1])).tint(GameTheme.RUNE, true))
	elif hud:
		for row: Array in hud.CONTROLS:
			_help_grid.add_child(KeyHint.new(row[0], row[1]).tint(GameTheme.RUNE, true))


func _show_help(yes: bool) -> void:
	if yes:
		_close_page()
	_help = yes
	_hover = -1
	_sure = -1
	if _help_box:
		_help_box.visible = yes
	if yes:
		_fill_help()


func _handoff_to_spell(spell: SpellCircle, paused_follow := false) -> void:
	wants_close.emit()
	if spell == null:
		return
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(0.05, true, false, true).timeout
	if not is_inside_tree() or world == null or not world.player_alive():
		return
	if paused_follow:
		spell.pause_world = true
		spell.closed.connect(func() -> void: spell.pause_world = false, CONNECT_ONE_SHOT)
	spell.open()


func _open_full_map() -> void:
	if hud and hud.map_spell:
		_handoff_to_spell(hud.map_spell, true)


func _open_skills() -> void:
	wants_close.emit()
	if world and world.player:
		await get_tree().create_timer(0.3, true, false, true).timeout
		world.player.open_skills()


func _open_pack() -> void:
	if world and world.player and world.player.pack_spell:
		_handoff_to_spell(world.player.pack_spell)


func _lab() -> void:
	var tree := get_tree()
	wants_close.emit()
	if tree == null:
		return
	if Lab.active:
		Lab.leave(tree)
	else:
		Lab.enter(tree, world.player)


## Back to the title screen. The run is kept as it was when this floor began, so Continue on the
## title starts this floor again (as closing the game would).
func _to_title() -> void:
	var tree := get_tree()
	wants_close.emit()
	if tree == null or Transition.busy():
		return
	if Lab.active:
		Lab.restore()
	else:
		Run.run_seed = 0       # the next floor reads the run back from where this floor began
	Profile.save()
	var main_script := load("res://game/main.gd") as GDScript
	main_script.set(&"_title_shown", false)
	tree.paused = false
	Transition.run(tree, tree.change_scene_to_file.bind("res://game/main.tscn"), "MADCRAWL")


## The settings pages, drawn in the circle where the wedges were.
func _open_page(id: StringName) -> void:
	_close_page()
	_help = false
	_help_box.visible = false
	_page = id
	_hover = -1
	_sure = -1
	var wrap := CenterContainer.new()
	wrap.position = MID - Vector2(330, 380)
	wrap.size = Vector2(660, 760)
	wrap.theme = GameTheme.make()
	add_child(wrap)
	_page_box = wrap
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(600, 0)
	wrap.add_child(card)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override(&"separation", 8)
	card.add_child(outer)
	var head := Control.new()
	var title := "SETTINGS" if id == &"settings" else "CONTROLLER"
	head.custom_minimum_size = Vector2(0, 50)
	head.draw.connect(func() -> void:
		Scrawl.draw(head, title, head.size * 0.5, 32.0, Color(1.0, 0.82, 0.38), 0, 0.1))
	outer.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size = Vector2(580, 300)
	outer.add_child(scroll)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	if id == &"settings":
		SettingsRows.general(col, func() -> void: _open_page(&"controller"))
	else:
		SettingsRows.controller(col, false)
	var back := Button.new()
	back.text = "Back   [%s]" % (Options.btn_short(&"back") if Options.using_controller() else "Esc")
	back.focus_mode = Control.FOCUS_NONE
	back.add_theme_font_override(&"font", GameTheme.body(800))
	back.pressed.connect(_page_back)
	outer.add_child(back)
	await get_tree().process_frame
	if is_instance_valid(wrap) and _page_box == wrap:
		# as tall as its rows, up to what fits in the circle (more than that scrolls)
		scroll.custom_minimum_size.y = minf(col.get_combined_minimum_size().y + 4.0, 560.0)
		var all := PadNav.controls(wrap)
		if not all.is_empty() and Options.using_controller():
			all[0].focus_mode = Control.FOCUS_ALL
			all[0].grab_focus()


func _close_page() -> void:
	if _page_box:
		_page_box.queue_free()
		_page_box = null
	if _page != &"":
		Profile.save()
	_page = &""


## Back from a page: the controller page goes back to Settings, Settings back to the wedges.
func _page_back() -> void:
	Sfx.play(&"ui_pick", -6.0, 0.9)
	if _page == &"controller":
		_open_page(&"settings")
	else:
		_close_page()
		_hover = 5


func _page_step(d: Vector2) -> void:
	if _page_box == null:
		return
	var cur := get_viewport().gui_get_focus_owner()
	if cur and not _page_box.is_ancestor_of(cur):
		cur = null
	if d.x != 0.0 and cur and PadNav.nudge(cur, int(d.x)):
		return
	PadNav.focus(PadNav.step(_page_box, cur, d))


func _page_input(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_B, JOY_BUTTON_START:
				_page_back()
				return true
			JOY_BUTTON_A:
				var cur := get_viewport().gui_get_focus_owner()
				if cur and _page_box and _page_box.is_ancestor_of(cur):
					PadNav.press(cur)
				else:
					_page_step(Vector2.DOWN)
				return true
	var d := PadNav.dir_of(event)
	if d != Vector2.ZERO:
		_page_step(d)
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_ESCAPE:
				_page_back()
				return true
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				var cur := get_viewport().gui_get_focus_owner()
				if cur and _page_box and _page_box.is_ancestor_of(cur):
					PadNav.press(cur)
				return true
	# the mouse goes on to the page's own buttons and sliders
	return false


func _restart_run() -> void:
	var tree := get_tree()
	wants_close.emit()
	if tree:
		tree.paused = false
		Run.new_run()
		Transition.run(tree, tree.reload_current_scene, "FLOOR 1")


func _return_camp() -> void:
	if Lab.active:
		Lab.restore()
	var tree := get_tree()
	Profile.save()
	wants_close.emit()
	if tree:
		tree.paused = false
		Transition.run(tree, tree.change_scene_to_file.bind("res://hub/hub.tscn"), "THE MEMORY")
