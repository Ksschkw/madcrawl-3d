extends Node

const PRIMITIVE_MODELS := [
	&"rat", &"spitter", &"bloat", &"mimic", &"stalker",
	&"war_boiler", &"great_cube", &"lich", &"drowned_horror", &"first_hollow",
	&"brass_sentry", &"clockwork_hound", &"gear_spider", &"repair_drone", &"lamplighter",
	&"skeleton", &"jackal", &"monkey", &"bat", &"cave_spider", &"bog_monster", &"drowned_zombie",
]
const MONSTER_ROLES := [&"melee", &"ranged", &"caster", &"berserker", &"shield", &"leader", &"bomber"]

var errors := 0


func _ready() -> void:
	for id: StringName in Defs.items:
		_item(id, Defs.items[id])
	for id: StringName in Defs.statuses:
		var s: Dictionary = Defs.statuses[id]
		for key: String in ["name", "icon", "color", "good", "secs"]:
			_need(s.has(key), "status %s has no %s" % [id, key])
		_need(ResourceLoader.exists("res://assets/icons/%s.svg" % s.get("icon", "")), "status %s has no icon file" % id)
		for key: String in ["tick", "on_start", "on_end"]:
			_effects("status %s.%s" % [id, key], s.get(key, []))
		for key: String in ["blocks", "removes", "consumed_by"]:
			for other: StringName in s.get(key, []):
				_need(Defs.statuses.has(other), "status %s.%s names unknown status %s" % [id, key, other])
	for table: Dictionary in [SubstanceData.GAS, SubstanceData.SURFACE]:
		for id: StringName in table:
			if table[id].has("status"):
				_need(Defs.statuses.has(table[id].status[0]), "substance %s gives unknown status" % id)
	for id: StringName in Defs.monsters:
		_monster(id, Defs.monsters[id])
	for id: StringName in Defs.boons:
		var bo: Dictionary = Defs.boons[id]
		_need(bo.has("name") and bo.has("note"), "boon %s missing name or note" % id)
	for id: StringName in Defs.wand_affixes:
		var wa: Dictionary = Defs.wand_affixes[id]
		_need(wa.has("name") and wa.has("note") and wa.has("weight"), "wand affix %s missing fields" % id)
	for id: StringName in Defs.weapon_runics:
		var wr: Dictionary = Defs.weapon_runics[id]
		_need(wr.has("name") and wr.has("note") and wr.has("chance") and wr.has("bad"), "weapon runic %s missing fields" % id)
	for id: StringName in Defs.armour_runics:
		var ar: Dictionary = Defs.armour_runics[id]
		_need(ar.has("name") and ar.has("note") and ar.has("chance") and ar.has("bad"), "armour runic %s missing fields" % id)
	print("DATATEST items=%d boons=%d affixes=%d runics=%d statuses=%d monsters=%d errors=%d" % [
		Defs.items.size(), Defs.boons.size(), Defs.wand_affixes.size(),
		Defs.weapon_runics.size() + Defs.armour_runics.size(),
		Defs.statuses.size(), Defs.monsters.size(), errors])
	get_tree().quit(1 if errors > 0 else 0)


func _need(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		print("DATATEST ", what)


func _item(id: StringName, d: Dictionary) -> void:
	var types := {"name": TYPE_STRING, "cat": TYPE_STRING_NAME, "lore": TYPE_STRING, "uses": TYPE_ARRAY,
		"weight": TYPE_INT, "rarity": TYPE_INT, "min_depth": TYPE_INT, "value": TYPE_INT}
	for key: String in types:
		_need(d.has(key) and typeof(d[key]) == types[key], "item %s: %s missing or wrong type" % [id, key])
	if not d.has("uses") or not d.has("lore"):
		return
	_need(d.uses.size() >= 2, "item %s has fewer than 2 uses" % id)
	# wield, wear, throw (a weapon), decoy, carry and offer are done by code; every other use is data
	var built_in := {&"weapon": WeaponsData.USES, &"armour": ArmourData.USES, &"charm": [&"carry", &"offer"]}
	for use: StringName in d.uses:
		if not use in built_in.get(d.cat, []):
			_need(d.has("on_" + use), "item %s: use %s has no on_%s list" % [id, use, use])
			_effects("item %s.on_%s" % [id, use], d.get("on_" + use, []))
	if d.cat not in [&"weapon", &"armour"]:
		_need(d.has("color") and typeof(d["color"]) == TYPE_COLOR, "item %s: missing color" % id)
	var lines: int = d.lore.count("\n") + 1
	_need(lines >= 2 and lines <= 3 and d.lore.length() < 240, "item %s: lore must be 2-3 lines under 240 characters" % id)
	if d.cat == &"weapon":
		for key: String in ["dmg", "cd", "reach", "cone", "knock", "smash", "sweep", "str", "note"]:
			_need(d.has(key), "weapon %s has no %s" % [id, key])
		for slot_name: StringName in WeaponsData.SLOT_NAMES:
			var sl := WeaponsData.slot_for(id, slot_name)
			_need(sl.has("dmg") and sl.has("poise") and sl.has("breath"), "weapon %s missing slot %s" % [id, slot_name])
	if d.cat == &"armour":
		for key: String in ["def", "str", "noise", "speed", "metal", "note"]:
			_need(d.has(key), "armour %s has no %s" % [id, key])


func _effects(where: String, list: Array) -> void:
	for e: Dictionary in list:
		_need(e.get("do", &"") in Effects.VERBS, "%s: unknown verb %s" % [where, e.get("do")])
		for id: StringName in e.get("ids", []):
			_need(Defs.statuses.has(id), "%s cures unknown status %s" % [where, id])
		if e.get("do") == &"status":
			_need(Defs.statuses.has(e.get("id")), "%s gives unknown status %s" % [where, e.get("id")])
		if e.get("do") == &"gas":
			_need(SubstanceData.GAS.has(e.get("type")), "%s makes unknown gas %s" % [where, e.get("type")])
		if e.get("do") == &"puddle":
			_need(SubstanceData.SURFACE.has(e.get("type")), "%s makes unknown surface %s" % [where, e.get("type")])


func _monster(id: StringName, m: Dictionary) -> void:
	var types := {
		"name": TYPE_STRING, "faction": TYPE_STRING_NAME, "hp": TYPE_FLOAT, "speed": TYPE_FLOAT,
		"dmg": TYPE_FLOAT, "reach": TYPE_FLOAT, "sight": TYPE_FLOAT, "model": TYPE_STRING_NAME,
		"role": TYPE_STRING_NAME, "lore": TYPE_STRING,
	}
	for key: String in types:
		_need(m.has(key) and typeof(m[key]) == types[key], "monster %s: %s missing or wrong type" % [id, key])
	if m.has("hp"):
		_need(float(m.hp) > 0.0, "monster %s: hp must be > 0" % id)
	if m.has("speed"):
		_need(float(m.speed) > 0.0, "monster %s: speed must be > 0" % id)
	if m.has("lore"):
		_need(not String(m.lore).strip_edges().is_empty(), "monster %s: empty lore" % id)
	if m.has("role"):
		_need(m.role in MONSTER_ROLES, "monster %s: unknown role %s" % [id, m.role])
	if m.has("model"):
		var model_id: StringName = m.model
		_need(model_id in PRIMITIVE_MODELS or CreatureModel.exists(model_id), "monster %s: missing model %s" % [id, model_id])
	if m.has("projectile"):
		_need(Spit.KINDS.has(m.projectile), "monster %s: unknown projectile %s" % [id, m.projectile])
	if m.has("buff"):
		for st: StringName in (m.buff as Dictionary).get("statuses", []):
			_need(Defs.statuses.has(st), "monster %s: buff names unknown status %s" % [id, st])
