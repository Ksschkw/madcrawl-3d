class_name TraitsData
## Nemesis traits, epithets, rank progression and counter habits (docs/plan/07-nemesis.md §2-4).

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
}

const NAMES_GOBLIN := ["Grik", "Snag", "Brog", "Kriv", "Skab", "Murg", "Vex", "Dreg", "Tark", "Nub"]
const NAMES_OGRE := ["Thok", "Grum", "Balgor", "Krag", "Hulk", "Maw", "Dorg", "Gorg"]
const NAMES_BEAST := ["Fang", "Retch", "Skitter", "Gloom", "Blight", "Mire"]

## Player combat habit -> counter gear/ability carried on promoted nemeses.
const COUNTERS := {
	&"fire": {"id": &"flame_ward", "name": "Ash Cloak", "note": "Resists fire 50%."},
	&"melee": {"id": &"spiked_plate", "name": "Barbed Mail", "note": "Thorns on melee hit."},
	&"dodge": {"id": &"net_pouch", "name": "Trap Nets", "note": "Throws sticky webs."},
	&"wand": {"id": &"null_charm", "name": "Warded Talisman", "note": "Halves wand power."},
	&"stealth": {"id": &"torch_cap", "name": "Seeker Lantern", "note": "Spots hidden threats."},
	&"poison": {"id": &"antidote_flask", "name": "Bitter Flask", "note": "Immune to poison."},
}
