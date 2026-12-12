class_name WeaponsData
## Weapons (docs/plan/03-items.md §3). A weapon's feel is its numbers: how hard, how fast, how
## far, how wide (cone is the cosine of the half angle: 0.0 sweeps nearly everything in front,
## 0.8 is a narrow thrust), how much it shoves, how well it breaks things.
## "wield" and "throw" are built-in uses: the code does them, they need no effect list.

const USES := [&"wield", &"throw"]
const SLOT_NAMES: Array[StringName] = [
	&"light_1", &"light_2", &"light_3", &"heavy", &"run", &"dodge",
	&"jump", &"strafe", &"back", &"riposte", &"finisher", &"backstab",
]
const DEFAULT_SLOTS := {
	&"light_1": {"dmg": 1.0, "poise": 1.0, "time": 1.0, "reach": 1.0, "cone_delta": 0.0, "knock": 1.0, "smash": 1.0, "breath": 0.0, "lunge": 0.35},
	&"light_2": {"dmg": 1.05, "poise": 1.1, "time": 0.95, "reach": 1.0, "cone_delta": -0.05, "knock": 1.05, "smash": 1.0, "breath": 0.0, "lunge": 0.4},
	&"light_3": {"dmg": 1.5, "poise": 1.6, "time": 1.35, "reach": 1.1, "cone_delta": -0.05, "knock": 1.5, "smash": 1.35, "breath": 8.0, "lunge": 0.55},
	&"heavy": {"dmg": 1.85, "poise": 2.4, "time": 1.6, "reach": 1.1, "cone_delta": -0.1, "knock": 1.75, "smash": 1.85, "breath": 18.0, "lunge": 0.65},
	&"run": {"dmg": 1.3, "poise": 1.5, "time": 1.0, "reach": 1.25, "cone_delta": 0.15, "knock": 1.5, "smash": 1.2, "breath": 12.0, "lunge": 0.9, "sweep": false},
	&"dodge": {"dmg": 1.4, "poise": 1.5, "time": 0.85, "reach": 1.2, "cone_delta": 0.05, "knock": 1.3, "smash": 1.1, "breath": 6.0, "lunge": 0.7},
	&"jump": {"dmg": 1.65, "poise": 2.2, "time": 1.25, "reach": 1.05, "cone_delta": -0.15, "knock": 1.8, "smash": 1.6, "breath": 14.0, "lunge": 0.45, "slam": true},
	&"strafe": {"dmg": 1.0, "poise": 1.1, "time": 0.95, "reach": 1.05, "cone_override": 0.0, "knock": 1.1, "smash": 1.0, "breath": 4.0, "lunge": 0.3, "sweep": true},
	&"back": {"dmg": 0.95, "poise": 1.0, "time": 0.85, "reach": 1.25, "cone_override": 0.65, "knock": 1.6, "smash": 0.9, "breath": 4.0, "lunge": -0.25, "sweep": false},
	&"riposte": {"dmg": 2.5, "poise": 3.0, "time": 0.7, "reach": 1.2, "cone_override": 0.7, "knock": 1.8, "smash": 1.2, "breath": 0.0, "lunge": 0.6, "kind": &"pierce"},
	&"finisher": {"dmg": 3.2, "poise": 4.0, "time": 0.85, "reach": 1.15, "cone_override": 0.65, "knock": 1.4, "smash": 1.5, "breath": 0.0, "lunge": 0.5, "kind": &"pierce"},
	&"backstab": {"dmg": 3.0, "poise": 3.0, "time": 0.8, "reach": 1.1, "cone_override": 0.65, "knock": 0.8, "smash": 1.0, "breath": 0.0, "lunge": 0.4, "kind": &"pierce"},
}
const SLOT_OVERRIDES := {
	&"dagger": {&"backstab": {"dmg": 4.5}, &"riposte": {"dmg": 3.0}},
	&"rapier": {&"run": {"dmg": 1.45, "reach": 1.35}, &"riposte": {"dmg": 2.9}},
	&"spear": {&"run": {"dmg": 1.4, "reach": 1.3}, &"strafe": {"sweep": false, "cone_override": 0.55}},
	&"axe": {&"heavy": {"sweep": true, "cone_override": -0.1}},
	&"war_axe": {&"heavy": {"sweep": true, "dmg": 2.0, "cone_override": -0.1}},
	&"mace": {&"heavy": {"poise": 3.0, "smash": 2.4}, &"jump": {"poise": 2.8}},
	&"maul": {&"heavy": {"dmg": 2.1, "poise": 3.4, "smash": 2.8, "sweep": true}},
	&"whip": {&"heavy": {"pull": true, "knock": -1.2}, &"back": {"pull": true, "knock": -1.0}},
}


static func slot_for(weapon_id: StringName, slot_name: StringName) -> Dictionary:
	var base: Dictionary = DEFAULT_SLOTS.get(slot_name, DEFAULT_SLOTS[&"light_1"]).duplicate()
	var custom: Dictionary = SLOT_OVERRIDES.get(weapon_id, {}).get(slot_name, {})
	for k: String in custom:
		base[k] = custom[k]
	var w: Dictionary = ALL.get(weapon_id, ALL[&"fists"])
	if not base.has("sweep"):
		base["sweep"] = bool(w.get("sweep", false))
	if not base.has("kind"):
		var is_slash := weapon_id in [&"dagger", &"sword", &"axe", &"broadsword", &"war_axe"]
		var is_pierce := weapon_id in [&"rapier", &"spear"]
		base["kind"] = &"pierce" if is_pierce else (&"slash" if is_slash else &"blunt")
	return base

const ALL := {
	&"fists": {"name": "Fists", "dmg": 1.5, "cd": 0.3, "reach": 1.8, "cone": 0.4, "knock": 1.5, "smash": 0.4, "sweep": false,
		"str": 0, "weight": 0, "min_depth": 99, "rarity": 0, "value": 0, "note": "Always with you.",
		"lore": "Every clone wakes with these.\nMost never learn what they are for."},
	&"club": {"name": "Wooden Club", "dmg": 4.0, "cd": 0.5, "reach": 2.5, "cone": 0.35, "knock": 4.0, "smash": 1.0, "sweep": false,
		"str": 2, "weight": 1, "min_depth": 1, "rarity": 0, "value": 20, "note": "Solid. Hits what you aim near.",
		"lore": "Table leg, goblin-made.\nStill has the varnish on one side."},
	&"dagger": {"name": "Rusty Dagger", "dmg": 2.5, "cd": 0.26, "reach": 2.1, "cone": 0.4, "knock": 1.5, "smash": 0.6, "sweep": false,
		"str": 1, "weight": 1, "min_depth": 1, "rarity": 0, "value": 60, "note": "Very fast. x3 on sleepers.",
		"lore": "Guild apprentices carried these for cutting herbs.\nThen for other things."},
	&"rapier": {"name": "Duelling Rapier", "dmg": 4.0, "cd": 0.36, "reach": 2.9, "cone": 0.6, "knock": 1.5, "smash": 0.5, "sweep": false,
		"str": 2, "weight": 1, "min_depth": 2, "rarity": 1, "value": 90, "note": "Thin, fast, precise.",
		"lore": "The Knight fenced with the Master of Coin every Sunday\nand let him win. He never knew."},
	&"sword": {"name": "Soldier's Sword", "dmg": 5.5, "cd": 0.4, "reach": 2.8, "cone": 0.3, "knock": 3.0, "smash": 1.0, "sweep": false,
		"str": 3, "weight": 1, "min_depth": 1, "rarity": 1, "value": 90, "note": "Quick and sharp.",
		"lore": "Standard issue for the Engine's guard.\nThe guard is gone. The swords were not hard to find."},
	&"whip": {"name": "Drover's Whip", "dmg": 3.0, "cd": 0.55, "reach": 5.0, "cone": 0.75, "knock": 1.0, "smash": 0.3, "sweep": false,
		"str": 2, "weight": 1, "min_depth": 2, "rarity": 1, "value": 80, "note": "Very long. Pulls things.",
		"lore": "Used to move the vat-oxen.\nCracks louder than it hurts, until it doesn't."},
	&"spear": {"name": "Long Spear", "dmg": 4.5, "cd": 0.5, "reach": 4.0, "cone": 0.72, "knock": 2.0, "smash": 0.8, "sweep": false,
		"str": 3, "weight": 1, "min_depth": 2, "rarity": 2, "value": 100, "note": "Reaches far. Narrow.",
		"lore": "Goblins hold them by the wrong end.\nIt works better than it should."},
	&"axe": {"name": "Goblin Axe", "dmg": 6.5, "cd": 0.62, "reach": 2.5, "cone": 0.0, "knock": 4.0, "smash": 1.5, "sweep": true,
		"str": 4, "weight": 1, "min_depth": 2, "rarity": 1, "value": 110, "note": "Sweeps everything in front.",
		"lore": "Notched forty times.\nGoblins notch for kills and for birthdays."},
	&"flail": {"name": "Chain Flail", "dmg": 6.0, "cd": 0.7, "reach": 2.9, "cone": 0.15, "knock": 5.0, "smash": 1.4, "sweep": true,
		"str": 4, "weight": 1, "min_depth": 3, "rarity": 1, "value": 120, "note": "Swings round shields.",
		"lore": "A censer once, swung in the Engine chapel.\nSomeone added spikes. Prayer changed."},
	&"mace": {"name": "Iron Mace", "dmg": 8.5, "cd": 0.8, "reach": 2.6, "cone": 0.3, "knock": 7.0, "smash": 2.2, "sweep": false,
		"str": 5, "weight": 1, "min_depth": 3, "rarity": 1, "value": 130, "note": "Dents armour. Breaks stone.",
		"lore": "Built to dent armour without cutting the man inside.\nCourtesy, of a kind."},
	&"broadsword": {"name": "Broadsword", "dmg": 9.0, "cd": 0.7, "reach": 3.0, "cone": 0.1, "knock": 5.0, "smash": 1.4, "sweep": true,
		"str": 6, "weight": 2, "min_depth": 4, "rarity": 2, "value": 160, "note": "Wide and heavy.",
		"lore": "The Knight's own pattern.\nEach clone reaches for it as if it remembers the weight."},
	&"war_axe": {"name": "War Axe", "dmg": 9.0, "cd": 0.85, "reach": 2.7, "cone": 0.0, "knock": 6.0, "smash": 2.0, "sweep": true,
		"str": 6, "weight": 2, "min_depth": 4, "rarity": 2, "value": 160, "note": "Cleaves a whole crowd.",
		"lore": "Ogre-made for an ogre.\nA Knight can lift it. Barely, and only angry."},
	&"maul": {"name": "Ogre Maul", "dmg": 12.0, "cd": 1.05, "reach": 2.7, "cone": 0.2, "knock": 11.0, "smash": 3.0, "sweep": false,
		"str": 7, "weight": 2, "min_depth": 4, "rarity": 2, "value": 180, "note": "Slow. Smashes pillars.",
		"lore": "Not a weapon.\nA decision."},
}
