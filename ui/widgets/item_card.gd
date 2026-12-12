class_name ItemCard
extends VBoxContainer
## The full description of one item, the same everywhere (docs/plan/02 §5): name, numbers
## against what you hold, what each use does, the lore, and the keys.

const VERB_NOTE := {
	&"wield": "fight with it", &"wear": "put it on", &"drink": "swallow it", &"throw": "throw it",
	&"pour": "pour it at your feet", &"decoy": "leave it as a lure",
	&"read": "read it aloud", &"burn": "set it alight", &"zap": "fire a charge",
	&"snap": "break it for a blast", &"eat": "eat it", &"plant": "sow it underfoot",
	&"coat": "coat your weapon", &"offer": "offer at a shrine",
	&"hold": "hold in off hand", &"place": "set it down", &"carry": "passive while carried",
}


func _init() -> void:
	custom_minimum_size = Vector2(420, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `held` is the stack in the same slot now (null: bare). `keys` is [[key, what], ...].
func show_item(s: ItemStack, held: ItemStack = null, keys: Array = [], player_str := 4) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if s == null:
		return
	var def := s.def()
	var cat := StringName(def.cat)

	var title := GameTheme.label(Run.display_name(s), &"Title30", true)
	title.add_theme_color_override(&"font_color", Items.RARITY_COLOR[int(def.get("rarity", 0))])
	title.add_theme_color_override(&"font_outline_color", GameTheme.INK)
	title.add_theme_constant_override(&"outline_size", 6)
	add_child(title)

	var numbers := _numbers(def, cat, held.def() if held and held != s else {})
	if not numbers.is_empty():
		var grid := GridContainer.new()
		grid.columns = 2
		for row: Array in numbers:
			var kl := GameTheme.label(row[0], &"Body24")
			grid.add_child(kl)
			var v := GameTheme.label(row[1], &"Body24")
			if row[2] != 0:
				v.add_theme_color_override(&"font_color", GameTheme.BETTER if row[2] > 0 else GameTheme.WORSE)
			grid.add_child(v)
		add_child(grid)

	var need := int(def.get("str", 0))
	var eff_str := player_str if player_str != 4 else Run.strength
	var pen := Run.strength_penalty(def)
	var short: int = maxi(0, need - eff_str) if need > 0 else int(pen.get("short", 0))
	if short > 0:
		var warn := GameTheme.label("Too heavy: needs STR %d (%d short)." % [need, short], &"Body24", true)
		warn.add_theme_color_override(&"font_color", GameTheme.WORSE)
		add_child(warn)

	if s.runic != &"" and s.runic_known:
		var table: Dictionary = Defs.weapon_runics if cat == &"weapon" else Defs.armour_runics
		var rdef: Dictionary = table.get(s.runic, Defs.weapon_runics.get(s.runic, Defs.armour_runics.get(s.runic, {})))
		if not rdef.is_empty():
			var rl := GameTheme.label("Runic %s: %s" % [String(rdef.name), String(rdef.get("note", ""))], &"Body24", true)
			rl.add_theme_color_override(&"font_color", GameTheme.WORSE if bool(rdef.get("bad", false)) else GameTheme.ARCANE)
			add_child(rl)

	if s.affix != &"" and Defs.wand_affixes.has(s.affix):
		var adef: Dictionary = Defs.wand_affixes[s.affix]
		var al := GameTheme.label("Affix %s: %s" % [String(adef.name), String(adef.get("note", ""))], &"Body24", true)
		al.add_theme_color_override(&"font_color", GameTheme.TORCH)
		add_child(al)

	if not Run.is_known(s.id):
		var un := GameTheme.label("Unidentified — use or identify to learn what it does.", &"Body24", true)
		add_child(un)
	elif def.get("note", "") != "":
		var nt := GameTheme.label(def.note, &"Body24", true)
		add_child(nt)

	for use: StringName in def.get("uses", []):
		if not Items.usable(def, use):
			continue
		var row := HBoxContainer.new()
		var verb := GameTheme.label(String(use).to_upper(), &"Body24")
		verb.custom_minimum_size = Vector2(96, 0)
		row.add_child(verb)
		var vn := GameTheme.label(VERB_NOTE.get(use, ""), &"Body24", true)
		row.add_child(vn)
		add_child(row)

	if def.get("lore", "") != "":
		add_child(HSeparator.new())
		add_child(GameTheme.label(def.lore, &"Lore", true))
	if not keys.is_empty():
		var hints := HFlowContainer.new()
		hints.add_theme_constant_override(&"h_separation", 16)
		for k: Array in keys:
			hints.add_child(KeyHint.new(k[0], k[1]))
		add_child(hints)


static func title_of(s: ItemStack) -> String:
	return Run.display_name(s)


## [label, value, better(1) / worse(-1) / same(0)] against `other` (empty: nothing to compare).
static func _numbers(def: Dictionary, cat: StringName, other: Dictionary) -> Array:
	var out := []
	match cat:
		&"weapon":
			var o := other if other.get("cat") == &"weapon" else {}
			out.append(["damage", "%.1f" % def.dmg, _vs(def, o, "dmg")])
			out.append(["hits a second", "%.1f" % (1.0 / float(def.cd)), -_vs(def, o, "cd")])
			out.append(["reach", "%.1f m" % def.reach, _vs(def, o, "reach")])
			out.append(["strength needed", "%d" % def.str, -_vs(def, o, "str")])
		&"armour":
			var a := other if other.get("cat") == &"armour" else {}
			out.append(["blocks per hit", "%.1f" % def.def, _vs(def, a, "def")])
			out.append(["noise", "%d m" % int(def.noise), -_vs(def, a, "noise")])
			out.append(["speed", "%d%%" % roundi(float(def.speed) * 100.0), _vs(def, a, "speed")])
			out.append(["strength needed", "%d" % def.str, -_vs(def, a, "str")])
	return out


static func _vs(a: Dictionary, b: Dictionary, key: String) -> int:
	if b.is_empty() or is_equal_approx(float(a[key]), float(b[key])):
		return 0
	return 1 if float(a[key]) > float(b[key]) else -1
