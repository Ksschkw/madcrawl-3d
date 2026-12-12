class_name CompareCard
extends CanvasLayer
## Picking up a weapon or armour: the game eases to a stop, the view closes in on the item,
## and a small card sets what you hold against what you found. E takes it, Q leaves it.

const ZOOM := 26.0
const EASE_TIME := 0.28

static var open_now := false

var loot: Loot
var player: Player
var _root: Control
var _panel: PanelContainer
var _closing := false
var _tween: Tween


static func show_for(the_loot: Loot, p: Player) -> void:
	if open_now:
		return
	var card := CompareCard.new()
	card.loot = the_loot
	card.player = p
	p.world.add_child(card)


func _ready() -> void:
	open_now = true
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play(&"ui_pick", -4.0, 0.8)
	Clock.want(&"compare", 0.02, EASE_TIME)
	# turn to the item, a little below centre so it sits above the card
	var to := loot.global_position + Vector3.UP * 0.9 - player.head.global_position
	var yaw := player.rotation.y + wrapf(atan2(-to.x, -to.z) - player.rotation.y, -PI, PI)
	var pitch := clampf(atan2(to.y, maxf(Vector2(to.x, to.z).length(), 0.5)) - 0.2, -0.9, 0.5)
	_root.modulate.a = 0.0
	_panel.scale = Vector2.ONE * 0.85
	_tween = create_tween().set_ignore_time_scale(true).set_parallel() \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_zoom, 0.0, ZOOM, EASE_TIME)
	_tween.tween_property(player, ^"rotation:y", yaw, EASE_TIME)
	_tween.tween_property(player.head, ^"rotation:x", pitch, EASE_TIME)
	_tween.tween_property(_root, ^"modulate:a", 1.0, EASE_TIME)
	_tween.tween_property(_panel, ^"scale", Vector2.ONE, EASE_TIME).set_trans(Tween.TRANS_BACK)
	_tween.chain().tween_callback(func() -> void: get_tree().paused = true)


func _zoom(v: float) -> void:
	player.zoom = v
	player.cam.fov = 80.0 - v


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).physical_keycode:
		KEY_E, KEY_ENTER:
			_choose(true)
		KEY_Q, KEY_ESCAPE:
			_choose(false)
	get_viewport().set_input_as_handled()


func _choose(take: bool) -> void:
	if _closing:
		return
	_closing = true
	if _tween:
		_tween.kill()
	if take and is_instance_valid(loot):
		loot.take(player)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var tw := create_tween().set_ignore_time_scale(true).set_parallel()
	tw.tween_method(_zoom, player.zoom, 0.0, 0.2)
	tw.tween_property(_root, ^"modulate:a", 0.0, 0.18)
	# unpause late, so the E that closed this is not read again as a second pick-up
	tw.chain().tween_callback(func() -> void:
		get_tree().paused = false
		Clock.clear(&"compare", 0.2)
		open_now = false
		queue_free())


func _exit_tree() -> void:
	open_now = false


func _build() -> void:
	var def := Defs.item(loot.id)
	var cat := StringName(def.get("cat", &""))
	var slot := &"weapon" if loot.kind == &"weapon" else (&"offhand" if bool(def.get("off_hand", false)) else &"armour")
	var bare: StringName = &"fists" if slot == &"weapon" else &"rags"
	var held: ItemStack = player.pack.get_uid(player.equipped.get(slot, 0))
	var old_def: Dictionary = held.def() if held else Defs.item(bare)

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.01, 0.03, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var hold := VBoxContainer.new()
	hold.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hold.offset_bottom = -36.0
	hold.alignment = BoxContainer.ALIGNMENT_END
	_root.add_child(hold)

	_panel = PanelContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.045, 0.038, 0.058, 0.96)
	box.border_color = MapArt.BRASS
	box.set_border_width_all(3)
	box.set_corner_radius_all(14)
	box.set_content_margin_all(18)
	box.shadow_color = Color(0, 0, 0, 0.6)
	box.shadow_size = 14
	_panel.add_theme_stylebox_override(&"panel", box)
	_panel.resized.connect(func() -> void: _panel.pivot_offset = _panel.size * 0.5)
	hold.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 10)
	_panel.add_child(col)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 28)
	grid.add_theme_constant_override(&"v_separation", 4)
	col.add_child(grid)

	_cell(grid, "", GameTheme.RUNE)
	_cell(grid, "YOU HOLD\n%s" % (Run.display_name(held) if held else String(old_def.get("name", bare))), GameTheme.PAPER)
	_cell(grid, "FOUND\n%s" % loot.title(), loot._rarity_colour().lightened(0.2))

	var new_rows: Array = ItemCard._numbers(def, cat, old_def)
	var old_rows: Array = ItemCard._numbers(old_def, StringName(old_def.get("cat", &"")), {})
	for row: Array in new_rows:
		if row[0] == "strength needed" and int(def.get("str", 0)) <= player.strength:
			continue
		var before := "-"
		for o: Array in old_rows:
			if o[0] == row[0]:
				before = o[1]
		var better: int = row[2]
		var tint := GameTheme.PAPER
		var value: String = row[1]
		if better > 0:
			tint = Color("7ee06a")
			value += "  ▲"
		elif better < 0:
			tint = Color("ff6a55")
			value += "  ▼"
		_cell(grid, String(row[0]).to_upper(), GameTheme.RUNE)
		_cell(grid, before, GameTheme.PAPER)
		_cell(grid, value, tint)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 18)
	col.add_child(buttons)
	_button(buttons, "TAKE  [E]", GameTheme.TORCH, true)
	_button(buttons, "LEAVE  [Q]", GameTheme.PAPER, false)


func _cell(to: Node, text: String, tint: Color) -> void:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 150.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override(&"font", GameTheme.body(800))
	l.add_theme_font_size_override(&"font_size", 20)
	l.add_theme_color_override(&"font_color", tint)
	to.add_child(l)


func _button(to: Node, text: String, tint: Color, take: bool) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override(&"font", GameTheme.TITLE)
	b.add_theme_font_size_override(&"font_size", 26)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = tint if state != &"hover" else tint.lightened(0.25)
		s.border_color = GameTheme.INK
		s.set_border_width_all(3)
		s.set_corner_radius_all(8)
		s.content_margin_left = 22
		s.content_margin_right = 22
		s.content_margin_top = 5
		s.content_margin_bottom = 5
		b.add_theme_stylebox_override(state, s)
	for c: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		b.add_theme_color_override(c, GameTheme.INK)
	b.pressed.connect(_choose.bind(take))
	to.add_child(b)
