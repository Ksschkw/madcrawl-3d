class_name Lab
extends CanvasLayer
## The Test Lab: a scratch floor reached from the menu, with a panel ( ` or F1 ) that hands out
## any item, raises any monster and stages any scene. The real run is shelved on disk first and
## nothing done here is written to the profile.

const REAL_SAVE := "user://run.json"
const LAB_SAVE := "user://lab_run.json"

static var active := false
static var god := true

var world: Node
var open := false
var _root: Control
var _note: Label
var _hint: Label
var _many := 1
var _asleep := false


static func guarded() -> bool:
	return active and god


## Puts the real run away, so nothing that follows can reach it.
static func shelve(from_player: Node = null) -> void:
	if not active:
		if from_player:
			Run.take_from(from_player)
		Run.save_snapshot()
	active = true
	Run.snapshot_path = LAB_SAVE


static func restore() -> void:
	Run.delete_snapshot()       # the lab's own
	active = false
	Run.snapshot_path = REAL_SAVE
	Profile.load_file()         # forget deaths, grudges and unlocks earned in here
	Run.run_seed = 0            # makes the next floor read the shelved run back


static func enter(tree: SceneTree, from_player: Node = null) -> void:
	shelve(from_player)
	Run.new_run()
	tree.paused = false
	Transition.run(tree, tree.reload_current_scene, "TEST LAB")


static func leave(tree: SceneTree) -> void:
	restore()
	tree.paused = false
	Transition.run(tree, tree.reload_current_scene, "BACK TO YOUR RUN")


static func make(w: Node) -> Lab:
	var l := Lab.new()
	l.world = w
	l.layer = 40
	l.process_mode = Node.PROCESS_MODE_ALWAYS
	l.name = "Lab"
	return l


func _ready() -> void:
	_hint = GameTheme.label("TEST LAB   press  `  or  F1  for the toybox", &"Bold")
	_hint.add_theme_color_override(&"font_color", GameTheme.TORCH)
	_hint.add_theme_color_override(&"font_outline_color", GameTheme.INK)
	_hint.add_theme_constant_override(&"outline_size", 8)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_bottom = -96
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_build()
	# a quiet floor to start with
	clear_monsters.call_deferred()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).physical_keycode
	if key in [KEY_QUOTELEFT, KEY_F1]:
		if open:
			close()
		elif not SpellCircle.any_open() and world.player_alive():
			show_panel()
		get_viewport().set_input_as_handled()
	elif open and key == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func show_panel() -> void:
	open = true
	_root.visible = true
	_hint.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root.modulate.a = 0.0
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_root, "modulate:a", 1.0, 0.16)


func close() -> void:
	open = false
	_root.visible = false
	_hint.visible = true
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- the panel --------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.theme = _theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.05, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	_root.add_child(margin)
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.09, 0.07, 0.10, 0.96)
	box.border_color = GameTheme.TORCH
	box.set_border_width_all(3)
	box.set_corner_radius_all(16)
	box.set_content_margin_all(16)
	box.shadow_color = Color(0, 0, 0, 0.5)
	box.shadow_size = 14
	panel.add_theme_stylebox_override(&"panel", box)
	margin.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 8)
	panel.add_child(col)

	var title := GameTheme.label("THE TEST LAB", &"Title30")
	title.add_theme_color_override(&"font_color", GameTheme.TORCH)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(tabs)
	_items_tab(_page(tabs, "Items"))
	_monsters_tab(_page(tabs, "Monsters"))
	_upgrades_tab(_page(tabs, "Upgrades"))
	_scenes_tab(_page(tabs, "Scenarios"))
	_you_tab(_page(tabs, "You"))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 12)
	col.add_child(foot)
	_note = GameTheme.label("Pick anything. You cannot lose your real run in here.", &"Bold")
	_note.add_theme_color_override(&"font_color", GameTheme.RUNE)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_note)
	foot.add_child(_button("Back to the lab floor  [`]", close))
	foot.add_child(_button("Leave the lab", func() -> void: Lab.leave(get_tree())))


## The dark rune theme, with the buttons packed tighter and tabs to match.
static func _theme() -> Theme:
	var t := GameTheme.spell().duplicate() as Theme
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var box := t.get_stylebox(state, &"Button").duplicate() as StyleBox
		box.set_content_margin_all(5)
		box.content_margin_left = 14
		box.content_margin_right = 14
		t.set_stylebox(state, &"Button", box)
	for tab: Array in [[&"tab_selected", GameTheme.TORCH, GameTheme.INK, &"font_selected_color"],
			[&"tab_unselected", GameTheme.DISC, GameTheme.RUNE, &"font_unselected_color"],
			[&"tab_hovered", GameTheme.PAPER, GameTheme.INK, &"font_hovered_color"]]:
		var flat := StyleBoxFlat.new()
		flat.bg_color = tab[1]
		flat.border_color = GameTheme.TORCH
		flat.set_border_width_all(2)
		flat.corner_radius_top_left = 12
		flat.corner_radius_top_right = 4
		flat.set_content_margin_all(6)
		flat.content_margin_left = 22
		flat.content_margin_right = 22
		t.set_stylebox(tab[0], &"TabContainer", flat)
		t.set_color(tab[3], &"TabContainer", tab[2])
	t.set_font(&"font", &"TabContainer", GameTheme.TITLE)
	t.set_font_size(&"font_size", &"TabContainer", 24)
	t.set_constant(&"side_margin", &"TabContainer", 4)
	return t


func _page(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override(&"separation", 8)
	scroll.add_child(col)
	return col


func _section(page: VBoxContainer, title: String) -> HFlowContainer:
	var head := GameTheme.label(title, &"Bold")
	head.add_theme_color_override(&"font_color", GameTheme.TORCH)
	page.add_child(head)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 6)
	flow.add_theme_constant_override(&"v_separation", 6)
	page.add_child(flow)
	return flow


func _button(text: String, on_press: Callable, tint := Color.WHITE) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 36)
	b.add_theme_font_size_override(&"font_size", 16)
	if tint != Color.WHITE:
		b.add_theme_color_override(&"font_color", tint)
	b.pressed.connect(func() -> void:
		Sfx.play(&"ui_pick", -8.0)
		on_press.call())
	b.mouse_entered.connect(_pop.bind(b, 1.07))
	b.mouse_exited.connect(_pop.bind(b, 1.0))
	return b


## A button leans out to meet the pointer.
func _pop(b: Button, to: float) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(b, ^"scale", Vector2.ONE * to, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _say(text: String) -> void:
	_note.text = text


func _nice(id: StringName) -> String:
	return String(id).capitalize()


func _items_tab(page: VBoxContainer) -> void:
	for cat: StringName in [&"potion", &"scroll", &"wand", &"weapon", &"armour", &"throwable", &"food", &"seed", &"charm"]:
		var ids := Defs.ids_of(cat)
		ids.erase(&"fists")
		if ids.is_empty():
			continue
		var flow := _section(page, _nice(cat).to_upper())
		for id: StringName in ids:
			var def := Defs.item(id)
			flow.add_child(_button(String(def.get("name", _nice(id))), give.bind(id),
					Items.RARITY_COLOR[int(def.get("rarity", 0))]))
	var all := _section(page, "IN BULK")
	all.add_child(_button("One of every potion", func() -> void:
		for id: StringName in Defs.ids_of(&"potion"):
			give(id, 1)
		_say("A shelf of every potion.")))


func _monsters_tab(page: VBoxContainer) -> void:
	var how := _section(page, "HOW")
	var many := _button("Spawn 1 at a time", func() -> void: pass)
	many.pressed.connect(func() -> void:
		_many = {1: 3, 3: 8, 8: 1}[_many]
		many.text = "Spawn %d at a time" % _many)
	how.add_child(many)
	var sleep := _button("Awake", func() -> void: pass)
	sleep.pressed.connect(func() -> void:
		_asleep = not _asleep
		sleep.text = "Asleep" if _asleep else "Awake")
	how.add_child(sleep)
	how.add_child(_button("Clear them all", func() -> void:
		clear_monsters()
		_say("All gone."), Color("ff9a8a")))
	var flow := _section(page, "WHO  (they appear in front of you)")
	for id: StringName in Defs.monsters:
		flow.add_child(_button(String(Defs.monster(id).get("name", _nice(id))), func() -> void:
			close()
			spawn(id)))


func _upgrades_tab(page: VBoxContainer) -> void:
	var quick := _section(page, "LEVEL & POINTS")
	quick.add_child(_button("+1 Level (open card)", func() -> void:
		var xp: XpSystem = world.player.xp_sys
		xp.award(xp.xp_to_next(xp.level), &"lab")
		close()
		LevelUpCard.show_for(world.player), GameTheme.TORCH))
	quick.add_child(_button("+1 Skill Point", func() -> void:
		world.player.xp_sys.points += 1
		world.player.xp_sys.points_changed.emit(world.player.xp_sys.points)
		_say("Skill points: %d" % world.player.xp_sys.points)))
	quick.add_child(_button("Open Level Card [K]", func() -> void:
		close()
		LevelUpCard.show_for(world.player)))
	for branch: StringName in SkillData.BRANCHES:
		var binfo: Dictionary = SkillData.branch_info(branch)
		var bcol: Color = binfo.get("color", GameTheme.RUNE)
		var sec := _section(page, String(binfo.get("title", branch)).to_upper() + " — " + String(binfo.get("subtitle", "")))
		for id: StringName in SkillData.ALL:
			var sdef: Dictionary = SkillData.ALL[id]
			if sdef.get("branch", &"") != branch:
				continue
			sec.add_child(_button(String(sdef.get("name", _nice(id))), func() -> void:
				var xp: XpSystem = world.player.xp_sys
				xp.unlocked_nodes[id] = true
				xp.points += 1
				if xp.learn(id):
					_say("%s -> Rank %d/%d" % [sdef.get("name", id), xp.rank(id), int(sdef.get("ranks", 1))])
				else:
					xp.points = maxi(0, xp.points - 1)
					_say("%s already maxed or needs more %s points." % [sdef.get("name", id), branch]), bcol))


func _scenes_tab(page: VBoxContainer) -> void:
	var gas := _section(page, "GAS AND FIRE  (a cloud ahead of you, then set it alight)")
	for id: StringName in SubstanceData.GAS:
		if id == &"potion_mist":
			continue
		gas.add_child(_button(_nice(id) + " cloud", func() -> void:
			close()
			cloud(id)))
	for id: StringName in [&"oil", &"water", &"web"]:
		gas.add_child(_button(_nice(id) + " on the floor", func() -> void:
			close()
			pour(id)))
	gas.add_child(_button("SET IT ALIGHT", func() -> void:
		close()
		light(), Color("ffb648")))
	gas.add_child(_button("Distant Horror Wall", func() -> void:
		close()
		if world.has_method(&"spawn_horror_wall"):
			world.spawn_horror_wall(world.player.global_position + (-world.player.global_basis.z * 7.0))
			_say("Distant horror sound placed behind the wall."), Color("c48cff")))
	var rooms := _section(page, "SPECIAL ROOMS  (one is built and you are stood in it)")
	for id: StringName in SpecialRoom.ALL:
		rooms.add_child(_button(_nice(id), func() -> void:
			close()
			room(id)))
	var traps := _section(page, "TRAPS  (set just ahead of you)")
	for id: StringName in TrapData.ALL:
		traps.add_child(_button(String(TrapData.ALL[id].name), func() -> void:
			close()
			trap(id)))
	var events := _section(page, "FLOOR EVENTS  (something stirs out of sight)")
	for id: StringName in FloorEvents.ALL:
		events.add_child(_button(_nice(id), func() -> void:
			close()
			event(id)))
	var floors := _section(page, "GO TO FLOOR  (keeps your pack)")
	for n in range(1, Run.MAX_DEPTH + 1):
		floors.add_child(_button("Floor %d" % n, go_floor.bind(n)))
	var tools := _section(page, "TOOLS")
	tools.add_child(_button("Font Lab", func() -> void:
		close()
		world.add_child(load("res://ui/font_lab.gd").new()), GameTheme.RUNE))
	var looks := _section(page, "MAIN MENU LOOKS  (PLAY comes back here)")
	for spec: Array in [[0, "Pillared hall"], [1, "Pillared hall, other seed"], [2, "Capsule wall"]]:
		var which: int = spec[0]
		looks.add_child(_button(String(spec[1]), func() -> void:
			close()
			TitleScreen.forced_cover = which
			var t := TitleScreen.new()
			t.preview = true
			world.add_child(t)
			t.ready_to_play(), GameTheme.RUNE))


func _you_tab(page: VBoxContainer) -> void:
	var body := _section(page, "YOU")
	var shield := _button("God mode: on" if god else "God mode: off", func() -> void: pass)
	shield.pressed.connect(func() -> void:
		Lab.god = not Lab.god
		shield.text = "God mode: on" if Lab.god else "God mode: off")
	body.add_child(shield)
	body.add_child(_button("Heal and cure", func() -> void:
		world.player.hp = world.player.max_hp
		world.player.statuses.active.clear()
		world.player.hp_changed.emit(world.player.hp, world.player.max_hp)
		_say("Good as new.")))
	body.add_child(_button("+200 gold", func() -> void:
		world.player.gold += 200
		_say("Clink.")))
	body.add_child(_button("+5 keys", func() -> void:
		world.player.keys += 5
		_say("Five keys.")))
	body.add_child(_button("First / third person", func() -> void:
		close()
		world.player.toggle_third_person()))
	var feel := _section(page, "GIVE YOURSELF A STATUS")
	for id: StringName in Defs.statuses:
		feel.add_child(_button(_nice(id), func() -> void:
			world.player.statuses.add(id, 12.0, 1, null)
			_say("You are now: " + _nice(id)),
			Color("9be08a") if bool(Defs.statuses[id].get("good", false)) else Color("ffb0a0")))


# --- what the buttons do -------------------------------------------------------------------

func give(id: StringName, n := -1) -> void:
	var p: Player = world.player
	var def := Defs.item(id)
	var cat: StringName = def.cat
	if n < 0:
		n = 3 if cat in ItemStack.STACKING else 1
	var s := ItemStack.make(id, n)
	s.known = true
	if cat == &"wand":
		s.charges = WandData.max_charges(s)
	Run.identify(id)
	p.pack.slots = 999
	s = p.pack.add(s)
	if cat in [&"weapon", &"armour"] and p.can_do(s, &"wield" if cat == &"weapon" else &"wear"):
		p.use_stack(s.uid, &"wield" if cat == &"weapon" else &"wear")
	elif not (id in p.quick):
		for i in p.quick.size():
			if p.quick[i] == &"":
				p.bind_quick(i, id)
				break
	_say("Yours: %s%s" % ["%d x " % n if n > 1 else "", def.get("name", _nice(id))])


func _forward() -> Vector3:
	var f: Vector3 = -world.player.global_basis.z
	f.y = 0.0
	return f.normalized()


## The open cell nearest to a point `dist` ahead of you.
func _ahead(dist: float) -> Vector2i:
	var map: DungeonMap = world.map
	var from: Vector3 = world.player.global_position
	var d := dist
	while d > 0.5:
		var c := map.cell_of(from + _forward() * d)
		if map.walkable(c) and map.at(c) != DungeonMap.T.DOOR:
			return c
		d -= 0.7
	return map.cell_of(from)


func _around(c: Vector2i, count: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r in 5:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var n := c + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and out.size() < count and world.map.walkable(n):
					out.append(n)
	return out


func spawn(id: StringName) -> void:
	for c in _around(_ahead(5.0), _many):
		var m: Monster = world._monster(c, id)
		if _asleep:
			m.state = Creature.S.SLEEP


func clear_monsters() -> void:
	for c: Creature in world.creatures.duplicate():
		if c != world.player:
			world.remove_creature(c)


func cloud(kind: StringName) -> void:
	for c in _around(_ahead(6.0), 16):
		world.sim.add_gas(c, kind, 0.9)


func pour(kind: StringName) -> void:
	for c in _around(_ahead(5.0), 12):
		world.sim.add_surface(c, kind, 60.0)


func light() -> void:
	world.sim.ignite(_ahead(4.0), 3)


func trap(id: StringName) -> void:
	var at: Vector3 = world.map.world_of(_ahead(3.5))
	at.y = world.map.height_at(at)
	world.add_child(Trap.make(world, at, id, true))


func event(id: StringName) -> void:
	var events: FloorEvents = world.get_node_or_null(^"FloorEvents")
	if events == null or not events.happen(id):
		world.player.said.emit("Nowhere out of sight for that here: walk on and try again.")


## Turns the biggest plain room on the floor into one of the story rooms.
func room(kind: StringName) -> void:
	var map: DungeonMap = world.map
	var best := -1
	for i in map.rooms.size():
		var r: Dictionary = map.rooms[i]
		if r.role == &"start" or r.has("special") or r.centerpiece or r.kind in [&"chasm", &"catwalk"]:
			continue
		if best < 0 or r.cells.size() > map.rooms[best].cells.size():
			best = i
	if best < 0:
		world.player.said.emit("No free room left on this floor. Go to a floor to get fresh ones.")
		return
	var data: Dictionary = map.rooms[best]
	data["special"] = kind
	clear_monsters()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	SpecialRoom.make(world, best, world._free_cells(data.cells, rng), rng)
	# stand on the far side of the room, looking at its middle
	var centre: Vector3 = map.world_of(data.centre)
	var stand := centre
	for c: Vector2i in data.cells:
		var at := map.world_of(c)
		if map.walkable(c) and at.distance_to(centre) > stand.distance_to(centre) and at.distance_to(centre) < 9.0:
			stand = at
	stand.y = map.height_at(stand) + 0.1
	world.player.global_position = stand
	world.player.velocity = Vector3.ZERO
	var look := centre - stand
	if look.length() > 0.5:
		world.player.rotation.y = atan2(-look.x, -look.z)


func go_floor(n: int) -> void:
	Run.take_from(world.player)
	Run.depth = n
	var tree := get_tree()
	tree.paused = false
	Transition.run(tree, tree.reload_current_scene, "LAB FLOOR %d" % n)
