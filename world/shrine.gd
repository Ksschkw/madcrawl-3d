class_name Shrine
extends Node3D
## Boon Shrine altar (docs/plan/03-items.md §14, docs/plan/14-levels-skills.md §4).
## Praying offers 3 shrine boons; carrying a charm lets you OFFER it for a higher-rarity boon;
## paying gold lets you respec your Memories (XpSystem).

var world: Node
var prayed := false
var offered := false
var interact_reach := 2.8
var boons: Array[StringName] = []
var spell: SpellCircle
var _orb: MeshInstance3D
var _light: OmniLight3D


static func make(w: Node, at: Vector3) -> Shrine:
	var s := Shrine.new()
	s.world = w
	s.position = at
	s.add_to_group(&"interact")
	s.interact_reach = 2.8
	s._build()
	s._roll_boons()
	return s


func _build() -> void:
	var root := Node3D.new()
	add_child(root)
	Look.part(root, Look.cyl(0.62, 0.72, 0.28, 8), Color("4e4742"), Vector3(0, 0.14, 0))
	Look.part(root, Look.cyl(0.45, 0.5, 0.75, 8), Color("625a52"), Vector3(0, 0.65, 0))
	Look.part(root, Look.cyl(0.56, 0.48, 0.16, 8), Color("7a6d58"), Vector3(0, 1.08, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.28
	ring.outer_radius = 0.34
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color("f0b848")
	rm.emission_enabled = true
	rm.emission = Color("ffd060")
	rm.emission_energy_multiplier = 1.6
	Look.part(root, ring, Color("f0b848"), Vector3(0, 1.2, 0), Vector3.ZERO, 1.6)
	_orb = Look.part(root, Look.ball(0.18), Color("7de8ff"), Vector3(0, 1.55, 0), Vector3.ZERO, 2.2)
	_light = OmniLight3D.new()
	_light.light_color = Color("ffd884")
	_light.light_energy = 1.6
	_light.omni_range = 7.0
	_light.position = Vector3(0, 1.8, 0)
	add_child(_light)
	Look.bake(root, "", 0.015)


func _roll_boons(min_rarity := 0) -> void:
	boons.clear()
	var pool: Array[StringName] = []
	for i in 12:
		var bid: StringName = Run.bags[&"boons"].draw() if Run.bags.has(&"boons") else &"quickstep"
		if Defs.boons.has(bid) and not Run.has_boon(bid) and not (bid in pool):
			if int(Defs.boons[bid].get("rarity", 0)) >= min_rarity:
				pool.append(bid)
		if pool.size() >= 3:
			break
	if pool.size() < 3:
		for bid: StringName in Defs.boons:
			if not Run.has_boon(bid) and not (bid in pool):
				pool.append(bid)
			if pool.size() >= 3:
				break
	for bid in pool:
		boons.append(bid)


func _process(delta: float) -> void:
	if _orb and is_instance_valid(_orb):
		_orb.position.y = 1.52 + sin(Time.get_ticks_msec() * 0.0025) * 0.08
		_orb.rotation.y += delta * 0.9


func prompt(p: Player) -> String:
	if prayed and _find_charm(p) == null:
		return "Respec Memories (30g)" if p.gold >= 30 and p.xp_sys and p.xp_sys.level > 1 else "Spent Shrine"
	if prayed:
		return "Offer Charm to Shrine"
	return "Pray at Shrine"


func _find_charm(p: Player) -> ItemStack:
	if p == null or p.pack == null:
		return null
	for s: ItemStack in p.pack.stacks:
		if s.def().get("cat") == &"charm":
			return s
	return null


func interact(p: Player) -> void:
	if p == null or not is_instance_valid(p):
		return
	if prayed and _find_charm(p) == null and (p.gold < 30 or p.xp_sys == null or p.xp_sys.level <= 1):
		p.said.emit("the shrine is quiet")
		return
	if boons.is_empty():
		_roll_boons()
	if spell == null:
		var panel := ShrinePanel.new(self, p)
		spell = SpellCircle.new()
		spell.setup(panel, Vector2i(760, 760), true, 0.08)
		spell.free_mouse = true
		p.cam.add_child(spell)
	else:
		(spell.content as ShrinePanel).refresh()
	spell.open()         # E only reaches a shrine while its panel is shut


func take_boon(p: Player, idx: int) -> void:
	if idx < 0 or idx >= boons.size() or prayed:
		return
	var bid := boons[idx]
	prayed = true
	Run.add_boon(bid)
	var bdef: Dictionary = Defs.boons.get(bid, {})
	if bid == &"bulk":
		p.max_hp += 8.0
		p.hp += 8.0
		p.hp_changed.emit(p.hp, p.max_hp)
	elif bid == &"pack_sense":
		Effects.apply([{"do": &"map_reveal", "radius": 999.0}], EffectCtx.make(world, p, p, p.global_position))
	p.said.emit("BLESSING: " + String(bdef.get("name", bid)))
	Bus.notify.emit(&"boon", bid, p)
	Sfx.play(&"ui_praise")
	if _orb:
		_orb.visible = false
	if _light:
		_light.light_energy = 0.35


func offer_charm(p: Player) -> void:
	var charm := _find_charm(p)
	if charm == null or offered:
		return
	p.pack.take(charm.uid, 1)
	offered = true
	prayed = false
	_roll_boons(1)
	if _orb:
		_orb.visible = true
	if _light:
		_light.light_energy = 2.0
	p.said.emit("Offered " + Run.display_name(charm))
	Sfx.play(&"ui_praise", 0.0, 1.2)


func respec_memories(p: Player) -> void:
	if p.gold < 30 or p.xp_sys == null or p.xp_sys.level <= 1:
		return
	p.gold -= 30
	p.xp_sys.respec(0)
	p.said.emit("Memories washed clean")
	Sfx.play(&"ui_praise", -2.0, 0.85)


class ShrinePanel extends PanelContainer:
	var shrine: Shrine
	var player: Player
	var _box: VBoxContainer

	func _init(sh: Shrine, p: Player) -> void:
		shrine = sh
		player = p
		theme = GameTheme.make()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var pad := MarginContainer.new()
		pad.add_theme_constant_override(&"margin_left", 120)
		pad.add_theme_constant_override(&"margin_right", 120)
		pad.add_theme_constant_override(&"margin_top", 115)
		pad.add_theme_constant_override(&"margin_bottom", 115)
		add_child(pad)
		_box = VBoxContainer.new()
		_box.add_theme_constant_override(&"separation", 12)
		pad.add_child(_box)

	func opened() -> void:
		refresh()
		_focus_first.call_deferred()

	## The highlight starts on the first thing to press, so a controller or the arrows can go.
	func _focus_first() -> void:
		var all := PadNav.controls(_box)
		if not all.is_empty():
			all[0].grab_focus()

	func refresh() -> void:
		for c in _box.get_children():
			_box.remove_child(c)
			c.queue_free()
		var head := GameTheme.label("ALTAR OF THE FIRST CLONES", &"Title28", true)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_box.add_child(head)
		if not shrine.prayed:
			var how := ("Choose one blessing (stick or D-Pad, then %s):" % Options.btn_short(&"confirm")) if Options.using_controller() else "Choose one blessing (keys 1-3, arrows and Enter, or click):"
			var sub := GameTheme.label(how, &"Body18")
			sub.modulate = Color(0.86, 0.82, 0.72)
			sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_box.add_child(sub)
			for i in shrine.boons.size():
				var bid := shrine.boons[i]
				var d: Dictionary = Defs.boons.get(bid, {})
				var btn := Button.new()
				btn.text = "[%d] %s — %s" % [i + 1, d.get("name", bid), d.get("note", "")]
				btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
				btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				btn.pressed.connect(func() -> void:
					shrine.take_boon(player, i)
					shrine.spell.close())
				_box.add_child(btn)
		else:
			_box.add_child(GameTheme.label("The altar has given its blessing.", &"Body20"))
		var charm := shrine._find_charm(player)
		if charm != null and not shrine.offered:
			var ob := Button.new()
			ob.text = "[O] Offer %s for greater blessings" % Run.display_name(charm)
			ob.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ob.pressed.connect(func() -> void:
				shrine.offer_charm(player)
				refresh()
				_focus_first.call_deferred())
			_box.add_child(ob)
		if player.xp_sys and player.xp_sys.level > 1:
			var rb := Button.new()
			rb.text = "[R] Wash Memories clean (30 gold) — you have %d gold" % player.gold
			rb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rb.disabled = player.gold < 30
			rb.pressed.connect(func() -> void:
				shrine.respec_memories(player)
				shrine.spell.close())
			_box.add_child(rb)
		var close := Button.new()
		close.text = Options.adapt_text("[E / Esc] Step back")
		close.pressed.connect(func() -> void: shrine.spell.close())
		_box.add_child(close)

	func handle_key(event: InputEventKey) -> bool:
		if event.echo:
			return false
		var k := event.physical_keycode
		match k:
			KEY_1, KEY_2, KEY_3:
				var idx := int(k) - int(KEY_1)
				if not shrine.prayed and idx < shrine.boons.size():
					shrine.take_boon(player, idx)
					shrine.spell.close()
				return true
			KEY_O:
				if shrine._find_charm(player) != null and not shrine.offered:
					shrine.offer_charm(player)
					refresh()
				return true
			KEY_R:
				if player.gold >= 30 and player.xp_sys and player.xp_sys.level > 1:
					shrine.respec_memories(player)
					shrine.spell.close()
				return true
			KEY_E, KEY_ESCAPE, KEY_TAB:
				shrine.spell.close()
				return true
		return false
