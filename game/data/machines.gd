class_name MachineData
## Distant key holders, traps and floor modifiers (docs/plan/05-floors-and-machines.md).
## Each holder lives in the far key room and opens the vault throat, or earns a key. Two ways each.

const KEY_HOLDERS := [
	&"lever_gate",
	&"throw_plate",
	&"captain_key",
	&"fire_fuse",
	&"sacrifice",
	&"shock_pool",
]

const TRAPS := {
	&"dart": {"name": "Dart Trap", "effects": [{"do": &"damage", "amount": 5.0, "kind": &"pierce"}, {"do": &"status", "id": &"poisoned", "secs": 6.0}]},
	&"caustic_vent": {"name": "Caustic Vent", "effects": [{"do": &"gas", "type": &"caustic", "radius": 2.5, "amount": 0.9}]},
	&"paralysis_vent": {"name": "Paralysis Vent", "effects": [{"do": &"gas", "type": &"paralysis", "radius": 2.5, "amount": 0.9}]},
	&"alarm": {"name": "Alarm Plate", "effects": [{"do": &"noise", "radius": 24.0}, {"do": &"aggravate"}]},
	&"fire_jet": {"name": "Flame Jet", "effects": [{"do": &"ignite", "radius": 2.0, "strength": 5}, {"do": &"damage", "amount": 5.0, "kind": &"fire", "radius": 1.6}]},
	&"pit": {"name": "Pitfall Trap", "effects": [{"do": &"damage", "amount": 6.0, "kind": &"blunt"}]},
}

const MODIFIERS := {
	&"sniffles": {"name": "SNIFFLES", "log": "The dungeon has the sniffles.", "weight": 2},
	&"death_veil": {"name": "THIN VEIL", "log": "The barrier between life and death thins.", "weight": 2},
	&"stingy": {"name": "STINGY FLOOR", "log": "This floor seems stingy...", "weight": 2},
	&"battle": {"name": "SKIRMISH", "log": "The sense of battle lingers...", "weight": 3},
	&"silence": {"name": "DEAD SILENCE", "log": "It is very quiet.", "weight": 2},
	&"dark": {"name": "FORSAKEN LIGHT", "log": "This place is forsaken by light.", "weight": 2},
	&"forsaken": {"name": "THE FORSAKING", "log": "The forsaking begins...", "weight": 1},
	&"wisps": {"name": "WILL-O-WISPS", "log": "Lights move in the dark.", "weight": 2},
	&"monkeys": {"name": "THIEVING APES", "log": "Something giggles.", "weight": 2},
	&"gods_watching": {"name": "WATCHING STATUES", "log": "The gods are watching...", "weight": 2},
	&"dead_present": {"name": "THE RESTLESS", "log": "It feels like the dead are present.", "weight": 2},
	&"flooded": {"name": "DRIPPING WORKS", "log": "Water drips everywhere.", "weight": 3},
	&"festival": {"name": "GOBLIN FEAST", "log": "Drums and laughter echo.", "weight": 2},
}
