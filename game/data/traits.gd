class_name TraitsData
## Grudge traits, epithets, rank progression and counter habits (docs/plan/07-grudge.md §2-4).

const RANKS := ["Named", "Captain", "Sovereign"]

const TRAITS := {
	&"fireproof": {"name": "Fireproof", "epithet": "the Unburned", "resist": {&"fire": 0.0}},
	&"fast": {"name": "Quickstep", "epithet": "the Swift", "speed": 1.35},
	&"vicious": {"name": "Vicious", "epithet": "the Cruel", "dmg": 1.3},
	&"ironhide": {"name": "Ironhide", "epithet": "the Ironclad", "hp": 1.4, "poise": 1.5},
	&"regen": {"name": "Regenerating", "epithet": "the Undying", "regen": 0.6},
	&"cunning": {"name": "Cunning", "epithet": "the Clever", "sight": 1.35},
	&"greedy": {"name": "Hoarder", "epithet": "the Greedy", "gold_drop": 35},
	&"lucky": {"name": "Charmed", "epithet": "the Lucky", "evade": 0.18},
	&"berserk": {"name": "Frenzied", "epithet": "the Mad", "enrage": 0.55},
	&"vengeful": {"name": "Vengeful", "epithet": "the Bitter", "dmg": 1.2, "speed": 1.15},
	&"juggernaut": {"name": "Juggernaut", "epithet": "the Juggernaut", "dmg": 1.45, "speed": 0.72, "hp": 1.85, "scale": 1.38, "enemy_only": true},
}

## What each trait means to whoever has to fight it.
const SAYS := {
	&"fireproof": "Fire does not touch it.",
	&"fast": "Moves much faster.",
	&"vicious": "Hits much harder.",
	&"ironhide": "Takes far more killing.",
	&"regen": "Heals while you fight it, unless it burns.",
	&"cunning": "Spots you from further away.",
	&"greedy": "Carries a fat purse.",
	&"lucky": "Some blows just miss.",
	&"berserk": "Goes berserk once hurt.",
	&"vengeful": "Quicker and meaner.",
	&"juggernaut": "Slower, huge, and hits like a battering ram.",
}

const NAMES_GOBLIN := ["Grik", "Snag", "Brog", "Kriv", "Skab", "Murg", "Vex", "Dreg", "Tark", "Nub"]
const NAMES_OGRE := ["Thok", "Grum", "Balgor", "Krag", "Hulk", "Maw", "Dorg", "Gorg"]
const NAMES_BEAST := ["Fang", "Retch", "Skitter", "Gloom", "Blight", "Mire"]

const SPECIES_SUFFIXES := {
	&"rat": ["the Gnawer", "of the Drain", "the Plague-Tooth", "the Scurrier"],
	&"bloat": ["the Swollen", "the Festering", "of the Sump", "the Bile-Sac"],
	&"spider": ["the Spinner", "of the Web", "the Eight-Eyed", "the Silk-Fang"],
	&"goblin": ["the Cutthroat", "the Scrap-King", "of the Warren", "the Kneecapper"],
	&"goblin_archer": ["the Fletched", "the Dead-Eye", "of the Arrow-Slit", "the Longshot"],
	&"goblin_berserker": ["the Frothing", "the Cleaver", "the Blood-Drunk", "the Unchained"],
	&"goblin_shieldbearer": ["the Bulwark", "the Iron-Wall", "the Unyielding", "the Shield-Biter"],
	&"goblin_mystic": ["the Spark-Caller", "of the Storm", "the Hex-Tongue", "the Ash-Scribe"],
	&"goblin_warchief": ["the Banner-Bearer", "the War-Horn", "of the Red Pit"],
	&"ogre": ["the Bone-Crusher", "the Mountain", "the Gate-Breaker", "the Heavy-Hand"],
	&"troll": ["the Moss-Back", "the Unkillable", "of the Deep", "the Flesh-Mender"],
	&"brass_sentry": ["Mk. IV", "the Riveted", "the Boiler-Heart", "of the Foundry"],
	&"clockwork_hound": ["the Wound-Spring", "the Gear-Jaw", "the Brass-Fang", "the Tracker"],
	&"wraith": ["the Pale", "of the Shroud", "the Hollow-Breath", "the Cold-Touch"],
	&"hollow": ["the Empty", "the Remnant", "of the Dust", "the Forsaken"],
	&"salamander": ["the Cinder-Scale", "of the Kiln", "the Ember-Tail", "the Scorched"],
}

const FACTION_SUFFIXES := {
	&"beast": ["the Feral", "the Stalker", "of the Cavern", "the Rabid"],
	&"goblin": ["the Scrapper", "the Gutter-Born", "the Raider", "of the Pack"],
	&"undead": ["the Risen", "the Grave-Bound", "the Ash-Bone", "of the Crypt"],
	&"construct": ["the Forged", "the Clockwork", "the Piston-Born", "of the Works"],
	&"demon": ["the Brimstone", "the Cinder-Born", "the Pit-Fiend", "of the Furnace"],
}


static func pick_suffix(species: StringName, faction: StringName, fallback: String) -> String:
	var pool: Array = SPECIES_SUFFIXES.get(species, FACTION_SUFFIXES.get(faction, []))
	if pool.is_empty():
		return fallback
	return String(pool[randi() % pool.size()])

## Player combat habit -> counter gear/ability carried on promoted grudges.
const COUNTERS := {
	&"fire": {"id": &"flame_ward", "name": "Ash Cloak", "note": "Resists fire 50%."},
	&"melee": {"id": &"spiked_plate", "name": "Barbed Mail", "note": "Thorns on melee hit."},
	&"dodge": {"id": &"net_pouch", "name": "Trap Nets", "note": "Throws sticky webs."},
	&"wand": {"id": &"null_charm", "name": "Warded Talisman", "note": "Halves wand power."},
	&"stealth": {"id": &"torch_cap", "name": "Seeker Lantern", "note": "Spots hidden threats."},
	&"poison": {"id": &"antidote_flask", "name": "Bitter Flask", "note": "Immune to poison."},
}
