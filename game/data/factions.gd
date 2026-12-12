class_name FactionsData
## Faction hostility matrix & territory tags (docs/plan/16-bestiary.md §1, K1).

const ALL := {
	&"player": {"name": "Clones & Allies", "color": Color("5ab8ff"), "hostile": [&"goblin", &"beast", &"undead", &"drowned", &"construct", &"inquisition"]},
	&"goblin": {"name": "Goblin Hordes", "color": Color("8fc23c"), "hostile": [&"player", &"beast", &"undead", &"drowned", &"construct", &"inquisition"]},
	&"ogre": {"name": "Ogre Clans", "color": Color("ff8c3a"), "hostile": [&"player", &"undead", &"drowned", &"construct", &"inquisition"]},
	&"beast": {"name": "Wild Beasts", "color": Color("c45448"), "hostile": [&"player", &"goblin", &"undead", &"inquisition"]},
	&"undead": {"name": "The Dead", "color": Color("c8c0d8"), "hostile": [&"player", &"goblin", &"ogre", &"beast", &"drowned"]},
	&"drowned": {"name": "The Drowned", "color": Color("48a8c8"), "hostile": [&"player", &"goblin", &"ogre", &"undead"]},
	&"construct": {"name": "Guild Constructs", "color": Color("e0b848"), "hostile": [&"player", &"goblin", &"ogre", &"beast"]},
	&"inquisition": {"name": "Inquisition", "color": Color("ff5820"), "hostile": [&"player", &"goblin", &"ogre", &"undead"]},
}


static func are_hostile(a: StringName, b: StringName) -> bool:
	if a == b:
		return false
	return b in ALL.get(a, {}).get("hostile", []) or a in ALL.get(b, {}).get("hostile", [])
