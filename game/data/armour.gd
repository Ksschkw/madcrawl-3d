class_name ArmourData
## Armour (docs/plan/03-items.md §4). `def` is taken off every hit, `noise` is how far off your
## footsteps carry, `speed` multiplies walking. Mail and heavier conducts lightning.

const USES := [&"wear", &"decoy"]

const ALL := {
	&"rags": {"name": "Vat Rags", "def": 0.0, "str": 0, "noise": 0.0, "speed": 1.0, "metal": false,
		"weight": 0, "min_depth": 99, "rarity": 0, "value": 0, "note": "Nothing.",
		"lore": "Still damp from the vat.\nEvery clone's first clothes, and some clones' last."},
	&"leather": {"name": "Leather Vest", "def": 1.0, "str": 2, "noise": 0.0, "speed": 1.0, "metal": false,
		"weight": 1, "min_depth": 1, "rarity": 0, "value": 60, "note": "Silent. -1 damage per hit.",
		"lore": "Silent.\nThe Guild's thieves swore by it, then at it."},
	&"scale": {"name": "Scale Coat", "def": 1.5, "str": 3, "noise": 1.0, "speed": 1.0, "metal": false,
		"weight": 2, "min_depth": 2, "rarity": 0, "value": 80, "note": "-1.5 damage per hit.",
		"lore": "Fish scales over goblin hide.\nSmells exactly how you fear."},
	&"mail": {"name": "Chain Shirt", "def": 2.0, "str": 4, "noise": 2.0, "speed": 0.97, "metal": true,
		"weight": 2, "min_depth": 2, "rarity": 1, "value": 110, "note": "-2 damage per hit.",
		"lore": "Engine guard issue. Rings stamped with a sun.\nSome stamped with a name."},
	&"banded": {"name": "Banded Mail", "def": 2.5, "str": 5, "noise": 3.0, "speed": 0.95, "metal": true,
		"weight": 2, "min_depth": 3, "rarity": 1, "value": 130, "note": "-2.5 damage per hit.",
		"lore": "Riveted by a smith who hated rivets.\nEvery one is a small complaint."},
	&"splint": {"name": "Splint Armour", "def": 3.0, "str": 6, "noise": 4.0, "speed": 0.93, "metal": true,
		"weight": 3, "min_depth": 4, "rarity": 2, "value": 150, "note": "-3 damage per hit.",
		"lore": "Made for the Knight's first copy.\nIt fit. That was the problem."},
	&"plate": {"name": "Ogre Plate", "def": 3.5, "str": 7, "noise": 5.0, "speed": 0.9, "metal": true,
		"weight": 3, "min_depth": 4, "rarity": 2, "value": 180, "note": "Loud. -3.5 damage per hit.",
		"lore": "Cut down from an ogre's breastplate.\nStill dented where the ogre lost."},
	&"shield": {"name": "Kite Shield", "def": 1.0, "guard": 0.85, "off_hand": true, "str": 3, "noise": 1.0, "speed": 1.0, "metal": true,
		"weight": 2, "min_depth": 2, "rarity": 1, "value": 95, "note": "Off-hand. Blocks 85% while raised.",
		"lore": "Painted with the Engine sun.\nThe sun is scratched out on the inside."},
}
