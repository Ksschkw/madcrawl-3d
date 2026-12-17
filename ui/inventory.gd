class_name InventoryScreen
extends Control
## The pack, as the content of a spell circle (docs/plan/02 §4). Left: what you carry, what
## you wear and the four quick slots. Right: the card of what you point at.
## Mouse: hover reads, click selects, right click offers its uses, drag onto 1-4 or off the
## panel. Keys: arrows move, E uses, T throws, Q drops, 1-4 binds, I or Esc closes.

signal wants_close

const TABS := [["ALL", []], ["WEAPONS", [&"weapon"]], ["ARMOUR", [&"armour"]], ["POTIONS", [&"potion"]],
	["SCROLLS", [&"scroll"]], ["WANDS", [&"wand"]], ["CHARMS", [&"charm"]], ["OTHER", [&"throwable", &"food", &"seed"]]]
const COLUMNS := 6

var player: Player
var _header: Label
var _tabs: Array[Button] = []
var _tab := 0
var _grid: GridContainer
var _equipped := {}          ## slot name -> ItemSlot
var _quick: Array[ItemSlot] = []
var _card: ItemCard
var _menu: PanelContainer
var _quick_btns: Array[Button] = []
var _selected := 0           ## uid
var _pick_scroll := 0        ## uid of a scroll waiting to be told what it is for; 0 = none
var _pick_need: StringName   ## &"enchant" or &"identify"
var _built := false
var _menu_from: ItemSlot     ## the slot whose actions menu is open


func _init(the_player: Player) -> void:
	player = the_player


func _ready() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override(&"separation", 32)
	margin.add_child(halves)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.2
	left.add_theme_constant_override(&"separation", 16)
	halves.add_child(left)
	_header = GameTheme.label("", &"Title30")
	left.add_child(_header)
	var tabs := HFlowContainer.new()
	left.add_child(tabs)
	for i in TABS.size():
		var b := Button.new()
		b.text = TABS[i][0]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 40)
		b.pressed.connect(_show_tab.bind(i))
		tabs.add_child(b)
		_tabs.append(b)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	left.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	scroll.add_child(_grid)

	var worn := HBoxContainer.new()
	left.add_child(worn)
	var worn_label := GameTheme.label("WORN", &"Bold")
	worn_label.custom_minimum_size = Vector2(90, 0)
	worn.add_child(worn_label)
	for spec: Array in [[&"weapon", &"weapon"], [&"armour", &"armour"], [&"off_hand", &"torch"]]:
		var s := ItemSlot.new()
		s.hint_icon = spec[1]
		_wire(s)
		worn.add_child(s)
		_equipped[spec[0]] = s
	var quick := HBoxContainer.new()
	left.add_child(quick)
	var quick_label := GameTheme.label("KEYS", &"Bold")
	quick_label.custom_minimum_size = Vector2(90, 0)
	quick.add_child(quick_label)
	for i in 4:
		var box := VBoxContainer.new()
		quick.add_child(box)
		var s := ItemSlot.new()
		_wire(s)
		s.dropped_on.connect(_bind_uid.bind(i))
		box.add_child(s)
		var n := GameTheme.label(str(i + 1), &"Small")
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(n)
		_quick.append(s)

	var right := PanelContainer.new()
	right.theme_type_variation = &"Inner"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	halves.add_child(right)
	var right_col := VBoxContainer.new()
	right_col.add_theme_constant_override(&"separation", 10)
	right.add_child(right_col)
	var card_scroll := ScrollContainer.new()
	card_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_col.add_child(card_scroll)
	_card = ItemCard.new()
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_scroll.add_child(_card)
	var q_bar := HBoxContainer.new()
	q_bar.add_theme_constant_override(&"separation", 8)
	right_col.add_child(q_bar)
	q_bar.add_child(GameTheme.label("PUT ON KEY", &"Bold"))
	for qi in 4:
		var qb := Button.new()
		qb.text = "[%d]" % (qi + 1)
		qb.focus_mode = Control.FOCUS_NONE
		qb.custom_minimum_size = Vector2(64, 40)
		qb.pressed.connect(_bind.bind(qi))
		q_bar.add_child(qb)
		_quick_btns.append(qb)

	_menu = PanelContainer.new()
	_menu.visible = false
	add_child(_menu)
	player.pack.changed.connect(_refresh)
	_built = true


func _wire(s: ItemSlot) -> void:
	s.mouse_entered.connect(func() -> void:
		if s.stack:
			_selected = s.stack.uid
			_mark_selected()
		_read(s.stack))
	s.focus_entered.connect(func() -> void:
		if s.stack:
			_selected = s.stack.uid
			_mark_selected()
		_read(s.stack))
	s.pressed.connect(func() -> void:
		_close_menu()
		if _pick_scroll != 0:
			if s.stack:
				_choose(s.stack.uid)
			return
		if s.stack:
			_selected = s.stack.uid
			_read(s.stack))
	s.right_clicked.connect(func() -> void:
		if s.stack and _pick_scroll == 0:
			_selected = s.stack.uid
			_read(s.stack)
			_open_menu(s))


## A scroll has been read that works on one thing: show only what it can work on.
func start_pick(scroll_uid: int, need: StringName) -> void:
	_close_menu()
	_pick_scroll = scroll_uid
	_pick_need = need
	_selected = 0
	_refresh()
	var first := _grid.get_child(0) as ItemSlot if _grid.get_child_count() > 0 else null
	if first and first.stack:
		_selected = first.stack.uid
		_read(first.stack)
		_mark_selected()
		first.grab_focus.call_deferred()


func _choose(uid: int) -> void:
	var scroll := _pick_scroll
	if player.pack.get_uid(uid) == null:
		return
	_pick_scroll = 0
	wants_close.emit()
	player.read_scroll_on(scroll, uid)


func opened() -> void:
	_close_menu()
	_pick_scroll = 0
	_show_tab(_tab)
	var first := _grid.get_child(0) as ItemSlot if _grid.get_child_count() > 0 else null
	if first:
		first.grab_focus.call_deferred()


func _show_tab(i: int) -> void:
	_tab = i
	for t in _tabs.size():
		_tabs[t].set_pressed_no_signal(t == i)
	_refresh()


func _refresh() -> void:
	if not _built or not is_inside_tree():
		return
	var pack := player.pack
	_header.text = "PACK  %d / %d slots      STR %d      %d gold   %d keys" % [pack.used(), pack.slots, player.strength, player.gold, player.keys]
	_header.modulate = Color(1.0, 0.55, 0.45) if pack.full() else Color.WHITE
	if _pick_scroll != 0:
		_header.text = Options.adapt_text("CHOOSE WHAT TO %s    click or E     Esc keeps the scroll" % ("ENCHANT" if _pick_need == &"enchant" else "IDENTIFY"))
		_header.modulate = GameTheme.TORCH
	var refocus := -1
	var owner_now := get_viewport().gui_get_focus_owner() if get_viewport() else null
	if owner_now and owner_now.get_parent() == _grid:
		refocus = owner_now.get_index()
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	var cats: Array = TABS[_tab][1]
	var shown: Array[ItemStack] = []
	if _pick_scroll != 0:
		shown = player.scroll_targets(_pick_need, _pick_scroll)
	else:
		for s in pack.stacks:
			if cats.is_empty() or s.def().cat in cats:
				shown.append(s)
	# at least two rows, so the pack looks like a pack
	for i in maxi(COLUMNS * 2, ceili(shown.size() / float(COLUMNS)) * COLUMNS):
		var slot := ItemSlot.new()
		_grid.add_child(slot)
		_wire(slot)
		if i < shown.size():
			slot.show_stack(shown[i], shown[i].uid in player.equipped.values())
	if refocus >= 0 and _grid.get_child_count() > 0:
		var back := _grid.get_child(mini(refocus, _grid.get_child_count() - 1)) as Control
		back.grab_focus.call_deferred()
	for key: StringName in _equipped:
		(_equipped[key] as ItemSlot).show_stack(pack.get_uid(player.equipped.get(key, 0)))
	for i in 4:
		var qid: StringName = player.quick[i]
		if qid != &"" and SkillData.ALL.has(qid):
			_quick[i].show_skill(qid)
		else:
			_quick[i].show_stack(pack.find(qid) if qid != &"" else null)
	_read(pack.get_uid(_selected))


func _mark_selected() -> void:
	for child in _grid.get_children():
		if child is ItemSlot:
			var slot := child as ItemSlot
			slot.selected = slot.stack != null and slot.stack.uid == _selected


func _read(s: ItemStack) -> void:
	if s == null:
		if player.pack.get_uid(_selected) == null:
			_card.show_item(null)
		return
	var def := s.def()
	var held: ItemStack = null
	if def.cat in [&"weapon", &"armour"]:
		held = player.pack.get_uid(player.equipped.get(def.cat, 0))
	if _pick_scroll != 0:
		var pick_key := Options.btn_short(&"confirm") if Options.using_controller() else "E"
		_card.show_item(s, held, [[pick_key, String(_pick_need)], [Options.btn_short(&"back"), "cancel"]], player.strength)
		return
	var keys := []
	if Options.using_controller():
		keys.append([Options.btn_short(&"confirm"), "actions"])
		if player.primary_use(s) != &"":
			keys.append([Options.btn_short(&"west"), String(player.primary_use(s))])
		keys.append([Options.btn_short(&"tabs"), "tabs"])
		keys.append([Options.btn_short(&"back"), "close"])
	else:
		if player.primary_use(s) != &"":
			keys.append(["E", String(player.primary_use(s))])
		if player.can_do(s, &"throw"):
			keys.append(["T", "throw"])
		keys.append(["Q", "drop"])
		keys.append(["1-4", "quick slot"])
	_card.show_item(s, held, keys, player.strength)
	for qi in _quick_btns.size():
		var bound := s != null and player.quick[qi] == s.id
		_quick_btns[qi].text = "[%d]*" % (qi + 1) if bound else "[%d]" % (qi + 1)
		_quick_btns[qi].modulate = GameTheme.TORCH if bound else Color.WHITE


func _open_menu(at: ItemSlot) -> void:
	_close_menu()
	var s := at.stack
	var col := VBoxContainer.new()
	_menu.add_child(col)
	for use: StringName in s.def().uses:
		if player.can_do(s, use):
			_menu_button(col, String(use).capitalize(), _use.bind(use))
	_menu_button(col, "Drop", _drop)
	for i in 4:
		_menu_button(col, "Quick slot %d" % (i + 1), _bind.bind(i))
	_menu.visible = true
	_menu_from = at
	if col.get_child_count() > 0:
		(col.get_child(0) as Control).grab_focus.call_deferred()
	_menu.reset_size()
	var want := at.global_position - global_position + Vector2(at.size.x + 8, 0)
	_menu.position = Vector2(minf(want.x, size.x - _menu.size.x - 8), minf(want.y, size.y - _menu.size.y - 8))


func _menu_button(col: VBoxContainer, text: String, then: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(func() -> void:
		_close_menu()
		then.call())
	col.add_child(b)


func _close_menu() -> void:
	var had := _menu.visible
	_menu.visible = false
	if had and _menu_from and is_instance_valid(_menu_from) and _menu_from.is_inside_tree():
		_menu_from.grab_focus.call_deferred()
	_menu_from = null
	for c in _menu.get_children():
		_menu.remove_child(c)
		c.queue_free()


func _use(use: StringName) -> void:
	var s := player.pack.get_uid(_selected)
	if s == null or not player.can_do(s, use):
		return
	player.use_stack(s.uid, use)
	if _pick_scroll != 0:
		return       # the scroll wants to know what it is for: stay open
	# world-targeted uses happen outside the pack: get out of the way
	if use in [&"drink", &"throw", &"pour", &"read", &"burn", &"zap", &"snap", &"eat", &"plant", &"decoy", &"offer"]:
		wants_close.emit()
	else:
		_refresh()


func _drop() -> void:
	player.drop_stack(_selected)
	_refresh()


func _bind(i: int) -> void:
	_bind_uid(_selected, i)


func _bind_uid(uid: int, i: int) -> void:
	var s := player.pack.get_uid(uid)
	if s:
		player.bind_quick(i, s.id)
		_refresh()


## While the actions menu is open the highlight stays inside it.
func pad_root() -> Node:
	return _menu if _menu.visible else self


func _focused_slot() -> ItemSlot:
	var f := get_viewport().gui_get_focus_owner()
	return f as ItemSlot if f is ItemSlot else null


## Controller buttons: A opens the actions for the highlighted thing (or chooses it for a
## scroll), X / Square uses it straight away, LB / RB change tab, B shuts the menu or the pack.
func raw_input(event: InputEvent) -> bool:
	if not (event is InputEventJoypadButton and event.pressed):
		return false
	var b := (event as InputEventJoypadButton).button_index
	if b in [JOY_BUTTON_B, JOY_BUTTON_START]:
		if _menu.visible:
			_close_menu()
		else:
			_pick_scroll = 0
			wants_close.emit()
		return true
	if _menu.visible:
		return false            # A presses the highlighted menu line, the D-pad walks it
	var slot := _focused_slot()
	if slot and slot.stack:
		_selected = slot.stack.uid
	match b:
		JOY_BUTTON_A:
			if slot == null:
				return false    # a tab or a key button: just press it
			if slot.stack == null:
				return true
			if _pick_scroll != 0:
				_choose(slot.stack.uid)
			else:
				_read(slot.stack)
				_open_menu(slot)
			return true
		JOY_BUTTON_X:
			if _pick_scroll != 0:
				if slot and slot.stack:
					_choose(slot.stack.uid)
				return true
			var s := player.pack.get_uid(_selected)
			if s and player.primary_use(s) != &"":
				_use(player.primary_use(s))
			return true
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if _pick_scroll == 0:
				_show_tab(posmod(_tab + (1 if b == JOY_BUTTON_RIGHT_SHOULDER else -1), TABS.size()))
				Options.ui_tick(-10.0, 1.3)
				var first := _grid.get_child(0) as Control if _grid.get_child_count() > 0 else null
				if first:
					first.grab_focus.call_deferred()
			return true
	return false


func handle_key(event: InputEventKey) -> bool:
	if event.echo:
		return false
	if _pick_scroll != 0:
		match event.physical_keycode:
			KEY_I, KEY_ESCAPE, KEY_TAB:
				_pick_scroll = 0
				wants_close.emit()
			KEY_E:
				_choose(_selected)
			KEY_T, KEY_Q, KEY_1, KEY_2, KEY_3, KEY_4, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4:
				pass
			_:
				return false
		return true
	match event.physical_keycode:
		KEY_I, KEY_ESCAPE, KEY_TAB:
			if _menu.visible:
				_close_menu()
			else:
				wants_close.emit()
		KEY_E:
			var s := player.pack.get_uid(_selected)
			if s and player.primary_use(s) != &"":
				_use(player.primary_use(s))
		KEY_T:
			_use(&"throw")
		KEY_Q:
			_drop()
		KEY_1, KEY_2, KEY_3, KEY_4:
			_bind(event.physical_keycode - KEY_1)
		KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4:
			_bind(event.physical_keycode - KEY_KP_1)
		_:
			return false
	return true


## Dragged off the panel altogether: that is dropping it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _built and not is_drag_successful():
		var data: Variant = get_meta(&"dragging", null)
		if data != null and not Rect2(Vector2.ZERO, size).has_point(get_viewport().get_mouse_position()):
			_selected = data
			_drop.call_deferred()
		remove_meta(&"dragging")
	elif what == NOTIFICATION_DRAG_BEGIN and _built:
		var d: Variant = get_viewport().gui_get_drag_data()
		if d is Dictionary and d.has("uid"):
			set_meta(&"dragging", d.uid)
