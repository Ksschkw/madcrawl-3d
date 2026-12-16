class_name Grudge
## Persisted enemy champions across clone deaths (docs/plan/07-grudge.md).
## Lives inside Profile.data.grudges (cap 40). Handles naming, traits, promotions, counters,
## succession, hunter bands, looting the player's weapon/armour, and run serialization.

const MAX_ROSTER := 40

static var last_promotion := {}


## What a promoted monster has to show for itself, in one line.
static func describe(entry: Dictionary) -> String:
	if entry.is_empty():
		return ""
	var bits := PackedStringArray()
	for t: String in entry.get("traits", []):
		var def: Dictionary = TraitsData.TRAITS.get(StringName(t), {})
		bits.append(String(def.get("name", t.capitalize())))
	var said := ", ".join(bits)
	var stolen := String(entry.get("stolen", ""))
	if stolen != "":
		said += "  •  now carries your %s" % String(Defs.item(StringName(stolen)).get("name", stolen))
	return said


static func rank_title(r: int) -> String:
	return String(TraitsData.RANKS[clampi(r, 0, TraitsData.RANKS.size() - 1)])


static func roster() -> Array:
	if not Profile.data.has("grudges") or not (Profile.data.grudges is Array):
		Profile.data["grudges"] = []
	return Profile.data["grudges"]


static func active_list() -> Array:
	return roster().filter(func(e: Dictionary) -> bool: return bool(e.get("alive", true)))


static func top_habit() -> StringName:
	var h: Dictionary = Profile.data.get("habits", {})
	var best_k := &"melee"
	var best_v := -1
	for k: String in h:
		if int(h[k]) > best_v:
			best_v = int(h[k])
			best_k = StringName(k)
	return best_k


static func record_habit(kind: StringName, delta := 1) -> void:
	var h: Dictionary = Profile.data.get("habits", {})
	var k := String(kind)
	h[k] = int(h.get(k, 0)) + delta
	Profile.data["habits"] = h


static func _is_intelligent(m: Monster) -> bool:
	if m == null:
		return false
	if m.faction in [&"beast", &"construct"]:
		return false
	return m.kind not in [&"rat", &"bloat", &"spider", &"bat", &"ooze", &"slime", &"wisp", &"killer_bee", &"salamander", &"clockwork_hound"]


static func record_killer(killer: Node3D, depth: int, stolen_weapon: StringName = &"", chance := 1.0) -> Dictionary:
	last_promotion = {}
	if killer == null or not (killer is Monster) or not (killer as Monster).alive():
		return {}
	var m := killer as Monster
	if m.kind in BOSS_KINDS:
		return {}
	var nid := String(m.get_meta(&"grudge_id", ""))
	if nid != "":
		var existing := find_id(nid)
		if not existing.is_empty():
			existing["kills"] = int(existing.get("kills", 1)) + 1
			existing["depth"] = depth
			promote(existing)
			Profile.save()
			return existing

	if randf() > chance:
		last_promotion = {}
		return {}

	var list := roster()
	var id := "nem_%d_%d" % [Time.get_unix_time_from_system(), list.size() + 1]
	var tkeys := TraitsData.TRAITS.keys()
	var trait_id: StringName = tkeys[randi() % tkeys.size()]
	var pool := TraitsData.NAMES_OGRE if &"ogre" in String(m.kind) else (TraitsData.NAMES_BEAST if m.faction == &"beast" else TraitsData.NAMES_GOBLIN)
	var base_name: String = pool[randi() % pool.size()]
	var ep: String = TraitsData.pick_suffix(m.kind, m.faction, TraitsData.TRAITS[trait_id].epithet) if randf() < 0.65 else TraitsData.TRAITS[trait_id].epithet
	var full_name := "%s %s" % [base_name, ep]
	var hab := top_habit()
	var entry := {
		"id": id,
		"name": full_name,
		"species": String(m.kind),
		"faction": String(m.faction),
		"rank": 0,
		"kills": 1,
		"depth": depth,
		"alive": true,
		"traits": [String(trait_id)],
		"counters": [String(hab)],
		"stolen": String(stolen_weapon) if (_is_intelligent(m) and stolen_weapon not in [&"", &"fists", &"club"]) else "",
		"fled": 0,
		"scars": [],
	}
	list.append(entry)
	last_promotion = {"id": id, "name": full_name, "rank": 0, "rank_name": rank_title(0), "new": true}
	Bus.grudge_event.emit(0, &"promoted")
	if list.size() > MAX_ROSTER:
		_trim_roster(list)
	Profile.save()
	return entry


static func promote(entry: Dictionary) -> void:
	var r := int(entry.get("rank", 0))
	if r >= 2:
		return
	entry["rank"] = r + 1
	var tkeys := TraitsData.TRAITS.keys()
	var traits: Array = entry.get("traits", [])
	for _i in 6:
		var cand := String(tkeys[randi() % tkeys.size()])
		if not traits.has(cand):
			traits.append(cand)
			break
	entry["traits"] = traits
	var ctrs: Array = entry.get("counters", [])
	var hab := String(top_habit())
	if not ctrs.has(hab):
		ctrs.append(hab)
	entry["counters"] = ctrs
	var sp := StringName(String(entry.get("species", "")))
	var fac := StringName(String(entry.get("faction", "")))
	var base := String(entry.get("name", "?")).split(" ")[0]
	var new_suf := TraitsData.pick_suffix(sp, fac, TraitsData.TRAITS[StringName(traits[traits.size() - 1])].epithet)
	if r + 1 >= 1 and new_suf != "":
		entry["name"] = "%s %s" % [base, new_suf]
	last_promotion = {"id": String(entry.get("id", "")), "name": String(entry.get("name", "?")), "rank": r + 1, "rank_name": rank_title(r + 1), "new": false}
	Bus.grudge_event.emit(r + 1, &"promoted")


static func mark_dead(nid: String) -> Dictionary:
	last_promotion = {}
	var entry := find_id(nid)
	if entry.is_empty():
		return {}
	entry["alive"] = false
	_promote_successor(entry)
	Profile.save()
	return entry


static func _promote_successor(fallen: Dictionary) -> void:
	if int(fallen.get("rank", 0)) < 1:
		return
	for e: Dictionary in active_list():
		if e.get("faction") == fallen.get("faction") and int(e.get("rank", 0)) < 2:
			promote(e)
			return


static func find_id(nid: String) -> Dictionary:
	for e: Dictionary in roster():
		if e.get("id") == nid:
			return e
	return {}


static func _trim_roster(list: Array) -> void:
	for i in list.size():
		if not bool(list[i].get("alive", true)):
			list.remove_at(i)
			return
	while list.size() > MAX_ROSTER:
		list.pop_front()


## Floor bosses are one of a kind: one that killed you is not copied onto other floors.
const BOSS_KINDS := [&"war_boiler", &"great_cube", &"lich", &"drowned_horror", &"first_hollow", &"ogreking"]


static func pick_for_floor(depth: int, rng: RandomNumberGenerator) -> Dictionary:
	# Floor 1 is where a clone learns its hands: no named grudges wait there (owner, 2026-12-11)
	if depth <= 1:
		return {}
	var pool: Array = active_list().filter(func(e: Dictionary) -> bool:
		if StringName(e.get("species", "goblin")) in BOSS_KINDS:
			return false
		return absi(int(e.get("depth", 1)) - depth) <= 2 or int(e.get("rank", 0)) >= 1)
	if pool.is_empty():
		return {}
	return pool[rng.randi() % pool.size()]


static func hunter_cap(depth: int) -> int:
	if depth < 3:
		return 0
	return 1 if depth <= 5 else 2


static func apply_to_monster(m: Monster, entry: Dictionary) -> void:
	if m == null or entry.is_empty():
		return
	m.set_meta(&"grudge_id", String(entry.id))
	var r := int(entry.get("rank", 0))
	var prefix: String = "" if r == 0 else (String(TraitsData.RANKS[mini(r, 2)]) + " ")
	m.display_name = prefix + String(entry.name)
	m.max_hp *= (1.35 + 0.35 * r)
	m.hp = m.max_hp
	m.poise_max *= (1.3 + 0.3 * r)
	m.poise = m.poise_max
	m.damage *= (1.2 + 0.18 * r)
	for tr_str: String in entry.get("traits", []):
		var tr := StringName(tr_str)
		var tdef: Dictionary = TraitsData.TRAITS.get(tr, {})
		if tdef.has("speed"):
			m.speed *= float(tdef.speed)
		if tdef.has("dmg"):
			m.damage *= float(tdef.dmg)
		if tdef.has("hp"):
			m.max_hp *= float(tdef.hp)
			m.hp = m.max_hp
		if tdef.has("sight"):
			m.sight *= float(tdef.sight)
		if tdef.has("enrage"):
			m._def = m._def.duplicate()
			m._def["enrage_below"] = float(tdef.enrage)
		if tdef.has("regen"):
			m.set_meta(&"regen_rate", float(tdef.regen))
		if tdef.has("evade"):
			m.set_meta(&"evade", float(tdef.evade))
		if tdef.has("gold_drop"):
			m.set_meta(&"purse", int(tdef.gold_drop))
		if tr == &"fireproof":
			m.statuses.add(&"fire_immune", 999999.0)
		if tdef.has("scale"):
			m.scale *= float(tdef.scale)
	if _is_intelligent(m):
		if entry.get("stolen", "") != "":
			var sw := StringName(entry.stolen)
			m.set_meta(&"stolen_weapon", sw)
			if m.has_method(&"hold_stolen_weapon"):
				m.hold_stolen_weapon(sw)
		else:
			var wrng := RandomNumberGenerator.new()
			wrng.seed = hash(String(entry.id)) + r * 97 + 13
			var wpool: Array[StringName] = [&"war_axe", &"mace", &"broadsword", &"flail", &"spear", &"axe"]
			var sw2: StringName = wpool[wrng.randi() % wpool.size()]
			m.set_meta(&"held_weapon_id", sw2)
			m.set_meta(&"held_weapon_enchant", 1 + mini(r, 2))
			var rpool: Array[StringName] = [&"flaming", &"chilling", &"venom", &"vampiric", &"force"]
			m.set_meta(&"held_weapon_runic", rpool[wrng.randi() % rpool.size()])
			if m.has_method(&"hold_stolen_weapon"):
				m.hold_stolen_weapon(sw2)
	else:
		# Unintelligent beasts mutate visibly instead of wielding weapons
		m.scale *= (1.16 + 0.08 * r)
		m.set_meta(&"mutated", true)
		var mut_col := Color(0.85, 0.25, 0.9, 0.36) if r > 0 else Color(0.95, 0.45, 0.18, 0.34)
		Look.coat(m, true, &"mut_trait", mut_col)
	m.set_meta(&"grudge_rank", r)
	m.set_meta(&"named", true)
	if m.has_method(&"show_nameplate"):
		m.show_nameplate()
