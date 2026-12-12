class_name CharmData
## Charms, shrine boons, and weapon/armour runics (docs/plan/03-items.md §12-14).

const ALL := {
	&"combustion": {"name": "Charm of Combustion", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 1, "min_depth": 1, "value": 110, "color": Color("ff6a28"),
		"note": "While burning, your damage scales by x(1.3 + 0.1 * power).",
		"lore": "A coal that never goes out.\nIt wants company."},
	&"hotfeet": {"name": "Charm of Hot Feet", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 1, "min_depth": 1, "value": 95, "color": Color("ff8c3a"),
		"note": "On a burning cell, move speed x1.4.",
		"lore": "Goblin dancers wore them at the fire festival.\nThey still wear them. They are still dancing."},
	&"immolation": {"name": "Charm of Immolation", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 1, "min_depth": 2, "value": 110, "color": Color("ff5820"),
		"note": "Kills have a 20% * power chance to burst into flame.",
		"lore": "Smells of pyres and old tallow.\nWarm at night."},
	&"sun": {"name": "Charm of the Sun", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 2, "min_depth": 2, "value": 140, "color": Color("ffd852"),
		"note": "All burning anywhere deals +50% damage.",
		"lore": "A sliver of the Engine's core.\nIt hates shade."},
	&"respiration": {"name": "Charm of Respiration", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 2, "min_depth": 2, "value": 135, "color": Color("98e8d8"),
		"note": "Gases cannot hurt you.",
		"lore": "A clam shell that breathes for you.\nPolite. Damp."},
	&"wisps": {"name": "Charm of Wisps", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 1, "min_depth": 2, "value": 115, "color": Color("ffbe68"),
		"note": "Every 60 s, a friendly will-o-wisp follows you for 30 s.",
		"lore": "Dead lights from the marsh,\ngiven a job and a tether."},
	&"thieving": {"name": "Charm of Thieving", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 1, "min_depth": 1, "value": 105, "color": Color("c8a058"),
		"note": "10% * power of hits steal an item from the target.",
		"lore": "A dried monkey's paw.\nThe monkey still wants it back."},
	&"rodents": {"name": "Charm of Rodents", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 1, "min_depth": 1, "value": 100, "color": Color("a88e78"),
		"note": "Rats are allies; 2 rats join you on every floor.",
		"lore": "Squeaks softly when you are sad.\nThe rats come to check."},
	&"impact": {"name": "Charm of Impact", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 1, "min_depth": 2, "value": 110, "color": Color("ff9040"),
		"note": "Thrown items have a 15% * power chance to explode.",
		"lore": "Bound in brass wire.\nMakes every pebble a promise."},
	&"reaction": {"name": "Charm of Reaction", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 2, "min_depth": 3, "value": 145, "color": Color("ff5c48"),
		"note": "Hits have a 5% * power chance to trigger an explosion.",
		"lore": "Unstable, unstoppable, unwise.\nGuild apprentices wore them on dares."},
	&"vampirism": {"name": "Charm of Vampirism", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 2, "min_depth": 2, "value": 135, "color": Color("c8283c"),
		"note": "Kills heal 2 * power health.",
		"lore": "A fang on a braided string.\nIt drinks first."},
	&"regeneration": {"name": "Charm of Regeneration", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 2, "min_depth": 2, "value": 145, "color": Color("ff6a7a"),
		"note": "Heal 0.2 health per second, always.",
		"lore": "A newt's heart in clear amber.\nIt keeps beating, and keeps you beating."},
	&"stealth": {"name": "Charm of Stealth", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 1, "min_depth": 1, "value": 105, "color": Color("6a6884"),
		"note": "You are 25% * power harder to notice.",
		"lore": "A cat's whisker knotted in silk.\nThe cat is still looking for it."},
	&"charm_light": {"name": "Charm of Light", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 0, "min_depth": 1, "value": 85, "color": Color("ffe680"),
		"note": "Increases your light radius by 2 * power m.",
		"lore": "A firefly in amber.\nIt forgives you."},
	&"awareness": {"name": "Charm of Awareness", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 1, "min_depth": 1, "value": 105, "color": Color("8ce8ff"),
		"note": "Reveals traps and secret doors within 4 + 2 * power m.",
		"lore": "An eye carved in quartz that never closes.\nIt does get tired."},
	&"wisdom": {"name": "Charm of Wisdom", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 1, "min_depth": 2, "value": 120, "color": Color("68c8ff"),
		"note": "Wands recharge x(1 + 0.3 * power) faster.",
		"lore": "A Guild master's thumb bone.\nStill clever."},
	&"hunger": {"name": "Charm of Hunger", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 2, "min_depth": 2, "value": 130, "color": Color("b83830"),
		"note": "Deal x1.4 damage while below half health.",
		"lore": "Gnaws quietly inside your pack.\nOn what, nobody can tell."},
	&"brewing": {"name": "Charm of Brewing", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 2, "min_depth": 2, "value": 140, "color": Color("74d88a"),
		"note": "Copies one random potion in your pack each floor.",
		"lore": "An alchemist's ring of keys.\nEvery key opens a bottle."},
	&"carnivore": {"name": "Charm of the Carnivore", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 0, "min_depth": 1, "value": 85, "color": Color("c45448"),
		"note": "Raw meat grants Mighty for 15 s and never nauseates.",
		"lore": "Bone teeth strung on sinew.\nThey are hungry for you."},
	&"shuffling": {"name": "Charm of Shuffling", "cat": &"charm", "uses": [&"carry", &"offer"],
		"weight": 1, "rarity": 2, "min_depth": 3, "value": 125, "color": Color("c48cff"),
		"note": "Below 25% health, once per floor, teleports everything in sight.",
		"lore": "Two bone dice in a stitched bag.\nThey are never still."},
}

const BOONS := {
	&"quickhands": {"name": "Quick Hands", "note": "Throwing is instant and 30% farther.", "rarity": 0},
	&"quickstep": {"name": "Quickstep", "note": "Move speed x1.1, dodge Breath -40%.", "rarity": 0},
	&"bulk": {"name": "Bulk", "note": "+8 max health.", "rarity": 0},
	&"vampirism": {"name": "Vampirism", "note": "Kills have a 30% chance to heal 4.", "rarity": 1},
	&"bloodlust": {"name": "Bloodlust", "note": "Kills grant Hasted for 3 s.", "rarity": 1},
	&"ghost": {"name": "Ghost", "note": "Kills grant Invisible for 3 s.", "rarity": 1},
	&"stress": {"name": "Stress", "note": "Deal x1.3 damage below 30% health.", "rarity": 1},
	&"hothead": {"name": "Hothead", "note": "Hits have a 15% chance to ignite the target.", "rarity": 0},
	&"firepunch": {"name": "Fire Punch", "note": "Kills heal 3 while you are burning.", "rarity": 1},
	&"fireforce": {"name": "Fire Force", "note": "Killed enemies burst into flame.", "rarity": 1},
	&"flaming_feet": {"name": "Flaming Feet", "note": "Move speed x1.15 while burning.", "rarity": 0},
	&"hephaestus": {"name": "Hephaestus' Heat", "note": "Deal x1.3 damage while burning.", "rarity": 1},
	&"thunderstep": {"name": "Thunderstep", "note": "After any teleport or blink, shock within 3 m for 5 damage.", "rarity": 2},
	&"tactical_retreat": {"name": "Tactical Retreat", "note": "Kill: blink 4 m away from the nearest other enemy.", "rarity": 2},
	&"teleheal": {"name": "Teleheal", "note": "After any teleport, heal 5.", "rarity": 1},
	&"sturdy": {"name": "Sturdy", "note": "Cannot be knocked back or launched.", "rarity": 0},
	&"joykill": {"name": "Joykill", "note": "10% of kills grant +1 strength (max 3 per run).", "rarity": 2},
	&"bombsquad": {"name": "Bomb Squad", "note": "Explosions do not hurt you; bombs carry 2 more.", "rarity": 2},
	&"allmight": {"name": "All-Might", "note": "First 20 s of each floor: Strong and Hasted.", "rarity": 2},
	&"dragon_orb": {"name": "Dragon Orb", "note": "Kill: gain one random good status for 6 s.", "rarity": 2},
	&"riposte": {"name": "Master Strike", "note": "Ripostes deal x4 damage and refill Breath.", "rarity": 1},
	&"packleader": {"name": "Pack Leader", "note": "Allies deal +30% damage and follow faster.", "rarity": 1},
}

const WEAPON_RUNICS := {
	&"speed": {"name": "of Speed", "chance": 0.15, "bad": false, "note": "Hits can make your next swing instant."},
	&"quietus": {"name": "of Quietus", "chance": 0.06, "bad": false, "note": "Chance to kill outright (x3 on bosses)."},
	&"paralysis": {"name": "of Paralysis", "chance": 0.10, "bad": false, "note": "Hits can paralyse for 1.5 s."},
	&"multiplicity": {"name": "of Multiplicity", "chance": 0.08, "bad": false, "note": "Spawns 2 spectral blades for 6 s."},
	&"slowing": {"name": "of Slowing", "chance": 0.15, "bad": false, "note": "Hits can slow target for 4 s."},
	&"confusion": {"name": "of Confusion", "chance": 0.12, "bad": false, "note": "Hits can confuse target for 3 s."},
	&"force": {"name": "of Force", "chance": 0.15, "bad": false, "note": "Hits can launch target x3 farther."},
	&"slaying": {"name": "of Slaying", "chance": 1.0, "bad": false, "note": "Deals x3 damage to one monster family."},
	&"mercy": {"name": "of Mercy", "chance": 0.50, "bad": true, "note": "Half of hits heal the target 30%."},
	&"plenty": {"name": "of Plenty", "chance": 0.10, "bad": true, "note": "Hits can clone the target."},
}

const ARMOUR_RUNICS := {
	&"multiplicity": {"name": "of Multiplicity", "chance": 0.15, "bad": false, "note": "When hit, spawns 2 spectral decoys for 5 s."},
	&"mutuality": {"name": "of Mutuality", "chance": 1.0, "bad": false, "note": "Damage taken is shared with allies within 6 m."},
	&"absorption": {"name": "of Absorption", "chance": 1.0, "bad": false, "note": "-1 extra damage per hit per 2 enchant."},
	&"reprisal": {"name": "of Reprisal", "chance": 1.0, "bad": false, "note": "Melee attackers take 50% of the damage they deal."},
	&"reflection": {"name": "of Reflection", "chance": 0.30, "bad": false, "note": "Bolts and spit bounce back."},
	&"respiration": {"name": "of Respiration", "chance": 1.0, "bad": false, "note": "Immune to all gases."},
	&"dampening": {"name": "of Dampening", "chance": 1.0, "bad": false, "note": "Immune to explosions."},
	&"burden": {"name": "of Burden", "chance": 1.0, "bad": true, "note": "Strength need +1 every 60 s worn."},
	&"vulnerability": {"name": "of Vulnerability", "chance": 1.0, "bad": true, "note": "Backstabs on you deal x3 damage."},
	&"immolation": {"name": "of Immolation", "chance": 0.10, "bad": true, "note": "10% of hits taken set you on fire."},
}


static func runic_def(id: StringName, is_weapon: bool) -> Dictionary:
	return WEAPON_RUNICS.get(id, {}) if is_weapon else ARMOUR_RUNICS.get(id, {})


static func is_bad_runic(id: StringName, is_weapon := true) -> bool:
	if WEAPON_RUNICS.has(id) and is_weapon:
		return bool(WEAPON_RUNICS[id].bad)
	if ARMOUR_RUNICS.has(id) and not is_weapon:
		return bool(ARMOUR_RUNICS[id].bad)
	if WEAPON_RUNICS.has(id):
		return bool(WEAPON_RUNICS[id].bad)
	if ARMOUR_RUNICS.has(id):
		return bool(ARMOUR_RUNICS[id].bad)
	return false
