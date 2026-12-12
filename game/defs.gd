extends Node
## Autoload "Defs": every definition in the game, by id. Read-only at runtime.
## Content lives in game/data/*.gd as const dictionaries (docs/plan/01 §1).

var items := {}      ## id -> def (weapons, armour, potions, scrolls, wands, throwables, food, charms)
var charms := {}
var boons := {}
var wand_affixes := {}
var weapon_runics := {}
var armour_runics := {}
var statuses := {}
var monsters := {}


func _init() -> void:
	# [table, category or "" when each entry names its own, built-in uses]
	for source: Array in [
		[WeaponsData.ALL, &"weapon", WeaponsData.USES],
		[ArmourData.ALL, &"armour", ArmourData.USES],
		[PotionsData.ALL, &"", []],
		[ScrollData.ALL, &"", []],
		[WandData.ALL, &"", []],
		[ThrowablesData.ALL, &"", []],
		[FoodData.ALL, &"", []],
		[CharmData.ALL, &"charm", [&"carry", &"offer"]],
	]:
		for id: StringName in source[0]:
			var d: Dictionary = (source[0][id] as Dictionary).duplicate(true)
			d.id = id
			if source[1] != &"":
				d.cat = source[1]
			if not d.has("uses"):
				d.uses = (source[2] as Array).duplicate()
			if items.has(id):
				push_error("two items share the id %s" % id)
			items[id] = d
			if d.cat == &"charm":
				charms[id] = d
	_load_table(CharmData.BOONS, boons)
	_load_table(WandData.AFFIXES, wand_affixes)
	_load_table(CharmData.WEAPON_RUNICS, weapon_runics)
	_load_table(CharmData.ARMOUR_RUNICS, armour_runics)
	_load_table(StatusData.ALL, statuses)
	_load_table(MonsterData.ALL, monsters)


func _load_table(src: Dictionary, dst: Dictionary) -> void:
	for id: StringName in src:
		var d: Dictionary = (src[id] as Dictionary).duplicate(true)
		d.id = id
		dst[id] = d


func item(id: StringName) -> Dictionary:
	return items.get(id, {})


func monster(id: StringName) -> Dictionary:
	return monsters.get(id, {})


## Ids of one category, in the order the data file lists them.
func ids_of(cat: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in items:
		if items[id].cat == cat:
			out.append(id)
	return out
