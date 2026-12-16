class_name TrapData
## Every trap of NetHack and the hazards of Brogue, in this game's terms (design reference only).
##   depth  first floor it can be on        uses   how many times it goes off (0 = for ever)
##   look   which model Trap builds         say    what the player reads when it goes off
##   fx     effects run at the trap (game/effects.gd); kinds with more to do are handled by name

const ALL := {
	# --- NetHack --------------------------------------------------------------------------
	&"arrow": {"name": "Arrow Trap", "depth": 1, "uses": 3, "look": &"chevron", "say": "An arrow shoots out at you!"},
	&"dart": {"name": "Dart Trap", "depth": 1, "uses": 3, "look": &"holes", "say": "A little dart stings you."},
	&"falling_rock": {"name": "Falling Rock", "depth": 1, "uses": 1, "look": &"rubble", "say": "A rock falls from the ceiling!"},
	&"squeaky_board": {"name": "Squeaky Board", "depth": 1, "uses": 0, "look": &"boards", "say": "A board beneath you squeaks loudly.",
		"fx": [{"do": &"noise", "radius": 20.0}]},
	&"bear_trap": {"name": "Bear Trap", "depth": 2, "uses": 1, "look": &"jaws", "say": "A bear trap closes on your foot!",
		"fx": [{"do": &"damage", "amount": 4.0, "kind": &"pierce"}, {"do": &"status", "id": &"stuck", "secs": 3.5}, {"do": &"status", "id": &"limping", "secs": 9.0}]},
	&"land_mine": {"name": "Land Mine", "depth": 4, "uses": 1, "look": &"mine", "say": "KAABLAMM! A land mine!",
		"fx": [{"do": &"explode", "power": 2.5}]},
	&"rolling_boulder": {"name": "Rolling Boulder", "depth": 3, "uses": 1, "look": &"groove", "say": "Click! Something heavy starts to roll."},
	&"sleep_gas": {"name": "Paralysis Gas", "depth": 2, "uses": 1, "look": &"grate", "tint": Color("9a7ae0"), "say": "A cloud of purple gas paralyses you!",
		"fx": [{"do": &"gas", "type": &"paralysis", "radius": 2.0, "volume": 0.9}]},
	&"rust": {"name": "Rust Trap", "depth": 2, "uses": 2, "look": &"grate", "tint": Color("b8652a"), "say": "A gush of rusty water hits you!"},
	&"fire": {"name": "Fire Trap", "depth": 2, "uses": 3, "look": &"scorch", "say": "A tower of flame erupts!",
		"fx": [{"do": &"ignite", "radius": 1.5, "strength": 4}, {"do": &"damage", "amount": 5.0, "kind": &"fire", "radius": 1.4}]},
	&"pit": {"name": "Pit", "depth": 2, "uses": 0, "look": &"pit", "say": "You fall into a pit!",
		"fx": [{"do": &"damage", "amount": 6.0, "kind": &"blunt"}, {"do": &"status", "id": &"stuck", "secs": 2.5}]},
	&"spiked_pit": {"name": "Spiked Pit", "depth": 3, "uses": 0, "look": &"spikes", "say": "You land on iron spikes!",
		"fx": [{"do": &"damage", "amount": 10.0, "kind": &"pierce"}, {"do": &"status", "id": &"poisoned", "secs": 5.0}, {"do": &"status", "id": &"stuck", "secs": 2.5}]},
	&"hole": {"name": "Hole", "depth": 3, "uses": 0, "look": &"pit", "say": "You drop through a hole in the floor!"},
	&"trapdoor": {"name": "Trap Door", "depth": 2, "uses": 1, "look": &"hatch", "say": "A trap door opens under you!"},
	&"teleport": {"name": "Teleport Trap", "depth": 2, "uses": 0, "look": &"rune", "tint": Color("b060ff"), "say": "You feel a wrenching sensation.",
		"fx": [{"do": &"teleport", "mode": &"random"}]},
	&"level_teleport": {"name": "Level Teleporter", "depth": 4, "uses": 1, "look": &"rune", "tint": Color("e8f4ff"), "say": "The floor forgets which floor it is."},
	&"magic_portal": {"name": "Magic Portal", "depth": 4, "uses": 0, "look": &"portal", "tint": Color("40e0d0"), "say": "You step through a shimmering portal."},
	&"web": {"name": "Web", "depth": 1, "uses": 1, "look": &"web", "say": "You are caught in a web!",
		"fx": [{"do": &"puddle", "type": &"web", "radius": 1.2, "secs": 60.0}, {"do": &"status", "id": &"stuck", "secs": 3.0}]},
	&"statue": {"name": "Statue Trap", "depth": 2, "uses": 1, "look": &"statue", "say": "The statue comes to life!"},
	&"magic": {"name": "Magic Trap", "depth": 3, "uses": 2, "look": &"rune", "tint": Color("ff70c0"), "say": "You are caught in a magical explosion!"},
	&"anti_magic": {"name": "Anti-magic Field", "depth": 3, "uses": 2, "look": &"rune", "tint": Color("8890a0"), "say": "Your magic drains away."},
	&"polymorph": {"name": "Polymorph Trap", "depth": 4, "uses": 1, "look": &"rune", "tint": Color("60ff70"), "say": "Something nearby changes shape!",
		"fx": [{"do": &"polymorph", "radius": 7.0}, {"do": &"status", "id": &"confused", "secs": 3.0}]},
	&"vibrating_square": {"name": "Vibrating Square", "depth": 1, "uses": 1, "look": &"hum", "tint": Color("ffd24a"), "say": "You feel a strange vibration. The floor shows you the way."},
	# --- Brogue ----------------------------------------------------------------------------
	&"gas_poison": {"name": "Caustic Gas Trap", "depth": 2, "uses": 1, "look": &"grate", "tint": Color("b6d83a"), "say": "Caustic gas pours from the floor!",
		"fx": [{"do": &"gas", "type": &"caustic", "radius": 2.5, "volume": 1.0}]},
	&"gas_confusion": {"name": "Confusion Gas Trap", "depth": 3, "uses": 1, "look": &"grate", "tint": Color("ff9ad5"), "say": "Sparkling gas fills your head.",
		"fx": [{"do": &"gas", "type": &"confusion", "radius": 2.5, "volume": 1.0}]},
	&"gas_paralysis": {"name": "Paralysis Gas Trap", "depth": 4, "uses": 1, "look": &"grate", "tint": Color("c9a6ff"), "say": "Numbing gas hisses out!",
		"fx": [{"do": &"gas", "type": &"paralysis", "radius": 3.0, "volume": 1.0}]},
	&"flamethrower": {"name": "Flame Vents", "depth": 3, "uses": 2, "look": &"scorch", "say": "Flame races across the floor!",
		"fx": [{"do": &"ignite", "radius": 3.0, "strength": 3}]},
	&"flood": {"name": "Flood Trap", "depth": 2, "uses": 1, "look": &"grate", "tint": Color("5ab8ff"), "say": "Water bursts up and floods the floor!",
		"fx": [{"do": &"puddle", "type": &"water", "radius": 3.5, "secs": 90.0}, {"do": &"douse", "radius": 1.5}]},
	&"net": {"name": "Net Trap", "depth": 2, "uses": 1, "look": &"net", "say": "A net drops over you!",
		"fx": [{"do": &"status", "id": &"stuck", "secs": 4.5}]},
	&"alarm": {"name": "Alarm Trap", "depth": 1, "uses": 1, "look": &"bell", "say": "A piercing alarm rings out!",
		"fx": [{"do": &"noise", "radius": 34.0}, {"do": &"aggravate"}]},
}


static func for_depth(depth: int) -> Array:
	return ALL.keys().filter(func(k: StringName) -> bool: return int(ALL[k].depth) <= depth)
