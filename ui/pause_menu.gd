class_name PauseMenu
extends Control
## Pause menu opened with Esc during gameplay: freezes the world and offers quick access to
## the full map, Knight's Memory, Pack, expanded Help/Controls, Restart Run, or Return to Camp.

signal wants_close

var world: Node
var hud: Node
var _info_lbl: Label
var _menu_box: VBoxContainer
var _help_box: VBoxContainer
var _help_grid: GridContainer


func setup(w: Node, h: Node) -> void:
	world = w
	hud = h
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func opened() -> void:
	_show_help(false)
	if _info_lbl and world and world.player:
		var lvl := int(world.player.xp_sys.level) if world.player.xp_sys else 1
		_info_lbl.text = "Floor %d   •   HP %d/%d   •   Gold %d   •   Memory %d" % [
			int(world.depth), ceili(world.player.hp), ceili(world.player.max_hp),
			int(world.player.gold), lvl
		]


func raw_input(event: InputEvent) -> bool:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return false
	match (event as InputEventKey).physical_keycode:
		KEY_ESCAPE:
			if _help_box and _help_box.visible:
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
			_show_help(not (_help_box and _help_box.visible))
			return true
	return false


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 90)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 64)
	add_child(margin)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override(&"separation", 12)
	margin.add_child(col)

	var title := GameTheme.label("PAUSED", &"Title54")
	title.add_theme_color_override(&"font_color", GameTheme.TORCH)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	_info_lbl = GameTheme.label("", &"Bold")
	_info_lbl.add_theme_color_override(&"font_color", GameTheme.RUNE)
	_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_info_lbl)

	col.add_child(HSeparator.new())

	_menu_box = VBoxContainer.new()
	_menu_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_menu_box.add_theme_constant_override(&"separation", 10)
	col.add_child(_menu_box)

	var entries: Array[Array] = [
		["Resume Adventure   [Esc]", func() -> void: wants_close.emit()],
		["View Full Map   [M]", _open_full_map],
		["Knight's Memory (Skills)   [K]", _open_skills],
		["Pack & Gear   [I]", _open_pack],
		["Controls & Help   [H]", func() -> void: _show_help(true)],
		["Restart Run", _restart_run],
		["Leave the Test Lab" if Lab.active else "Test Lab", _lab],
		["Return to Camp", _return_camp],
	]
	for item: Array in entries:
		var b := Button.new()
		b.text = String(item[0])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(420, 48)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override(&"font_size", 21)
		b.pressed.connect(item[1] as Callable)
		_menu_box.add_child(b)

	_help_box = VBoxContainer.new()
	_help_box.visible = false
	_help_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_help_box.add_theme_constant_override(&"separation", 12)
	col.add_child(_help_box)

	var help_title := GameTheme.label("CONTROLS & SURVIVAL GUIDE", &"Title30")
	help_title.add_theme_color_override(&"font_color", GameTheme.TORCH)
	help_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help_box.add_child(help_title)

	_help_grid = GridContainer.new()
	_help_grid.columns = 2
	_help_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_help_grid.add_theme_constant_override(&"h_separation", 28)
	_help_grid.add_theme_constant_override(&"v_separation", 8)
	_help_box.add_child(_help_grid)
	if hud:
		for row: Array in hud.CONTROLS:
			_help_grid.add_child(KeyHint.new(row[0], row[1]))

	var tip := GameTheme.label("Tip: Sneak, vanish, or press [R] at a Shopkeeper's pedestal to steal!", &"Small", true)
	tip.add_theme_color_override(&"font_color", GameTheme.TORCH)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help_box.add_child(tip)

	var back_btn := Button.new()
	back_btn.text = "Back to Pause Menu   [Esc]"
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.custom_minimum_size = Vector2(360, 44)
	back_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_btn.pressed.connect(func() -> void: _show_help(false))
	_help_box.add_child(back_btn)


func _show_help(yes: bool) -> void:
	if _menu_box:
		_menu_box.visible = not yes
	if _help_box:
		_help_box.visible = yes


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
	if world and world.player and world.player.skill_spell:
		_handoff_to_spell(world.player.skill_spell)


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
		Transition.run(tree, tree.change_scene_to_file.bind("res://hub/hub.tscn"), "CAMP")
