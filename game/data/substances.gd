class_name SubstanceData
## Gas and surface kinds (docs/plan/04-world-sim.md §2-3). The order of the GAS and SURFACE
## keys is their number in the sim's byte arrays: append, never reorder.
##   spread  share of the neighbour average taken each tick
##   decay   share lost each tick
##   status  [id, seconds] put on whoever stands in it
##   damage  [amount, kind] per tick
##   heal    per tick

const GAS := {
	&"none": {},
	&"methane": {"color": Color(0.55, 0.75, 0.25), "spread": 0.25, "decay": 0.002, "flammable": true},
	&"caustic": {"color": Color(0.78, 0.86, 0.18), "burns": true, "spread": 0.25, "decay": 0.01, "status": [&"caustic", 4.0]},
	&"confusion": {"color": Color(1.0, 0.55, 0.82), "burns": true, "spread": 0.3, "decay": 0.02, "status": [&"confused", 2.0]},
	&"paralysis": {"color": Color(0.74, 0.62, 1.0), "burns": true, "spread": 0.3, "decay": 0.025, "status": [&"paralysed", 1.0]},
	&"steam": {"color": Color(0.92, 0.95, 0.97), "spread": 0.35, "decay": 0.05, "damage": [0.5, &"fire"], "status": [&"wet", 6.0], "opaque": true},
	&"smoke": {"color": Color(0.32, 0.3, 0.3), "spread": 0.3, "decay": 0.03, "opaque": true},
	&"darkness": {"color": Color(0.07, 0.03, 0.13), "burns": true, "spread": 0.2, "decay": 0.015, "status": [&"darkened", 1.0], "opaque": true},
	&"healing": {"color": Color(1.0, 0.42, 0.5), "burns": true, "spread": 0.3, "decay": 0.03, "heal": 0.6},
	&"potion_mist": {"color": Color(0.88, 0.65, 0.95), "burns": true, "spread": 0.3, "decay": 0.03},
}

const SURFACE := {
	&"none": {},
	&"water": {"color": Color(0.35, 0.62, 0.9, 0.55), "secs": 30.0, "status": [&"wet", 6.0], "conducts": true},
	&"oil": {"color": Color(0.12, 0.09, 0.04, 0.85), "secs": 120.0, "fuel": 30, "slippery": true},
	&"blood": {"color": Color(0.35, 0.02, 0.02, 0.7), "secs": 60.0},
	&"healing": {"color": Color(0.95, 0.25, 0.32, 0.6), "secs": 10.0, "heal": 0.4, "conducts": true},
	&"web": {"color": Color(0.9, 0.9, 0.86, 0.5), "secs": 99999.0, "fuel": 3, "status": [&"stuck", 3.0]},
	&"embers": {"color": Color(1.0, 0.32, 0.05, 0.8), "secs": 8.0},
	&"ice": {"color": Color(0.72, 0.9, 1.0, 0.8), "secs": 90.0, "slippery": true},
	&"lichen": {"color": Color(0.28, 0.68, 0.22, 0.75), "secs": 99999.0, "fuel": 10, "status": [&"poisoned", 4.0]},
	&"rune_tele": {"color": Color(0.78, 0.52, 1.0, 0.85), "secs": 99999.0, "rune": true},
	&"rune_exp": {"color": Color(1.0, 0.42, 0.16, 0.85), "secs": 99999.0, "rune": true},
	&"rune_sleep": {"color": Color(0.45, 0.72, 1.0, 0.85), "secs": 99999.0, "rune": true},
	&"mud": {"color": Color(0.26, 0.18, 0.11, 0.85), "secs": 99999.0, "speed_mult": 0.5},
	&"deep_water": {"color": Color(0.14, 0.34, 0.68, 0.78), "secs": 99999.0, "status": [&"wet", 6.0], "conducts": true, "speed_mult": 0.5},
	&"lava": {"color": Color(1.0, 0.35, 0.05, 0.95), "secs": 99999.0, "damage": [999.0, &"fire"], "status": [&"burning", 6.0]},
	&"potion": {"color": Color(0.75, 0.55, 0.9, 0.65), "secs": 10.0, "conducts": true},
}

const PLANTS := {
	&"bloodwort": {"name": "Bloodwort", "color": Color("c8323e"), "stem": Color("3c6e34"), "pods": 3, "heal": 12.0, "touch_heal": 6.0},
	&"luminescent": {"name": "Luminescent Cluster", "color": Color("64f0d0"), "stem": Color("2d4f48"), "light_range": 5.5, "light_energy": 1.4},
	&"spores": {"name": "Spore Pod", "color": Color("b8d83a"), "stem": Color("54682e"), "gas_options": [&"caustic", &"confusion", &"paralysis"], "trigger_radius": 1.4},
	&"sunflower": {"name": "Cave Sunflower", "color": Color("ffd248"), "stem": Color("4a7c38"), "light_range": 6.5, "light_energy": 1.8},
	&"vine": {"name": "Cave Vine", "color": Color("3b7a38"), "stem": Color("2a5228"), "fuel": 8},
	&"flamesprout": {"name": "Flamesprout", "color": Color("ff7828"), "stem": Color("5c3c24"), "trigger_radius": 1.5},
	&"fadeleaf": {"name": "Fadeleaf", "color": Color("9cc8d8"), "stem": Color("4a6e78"), "trigger_radius": 1.5},
	&"watersprout": {"name": "Watersprout", "color": Color("5ab8ff"), "stem": Color("346a8a"), "interval": 10.0},
	&"poisonleaf": {"name": "Poisonleaf", "color": Color("8fc23c"), "stem": Color("3e5a24"), "trigger_radius": 1.2},
	&"frostflower": {"name": "Frostflower", "color": Color("bfe8ff"), "stem": Color("4a708a"), "interval": 10.0},
	&"glowcap": {"name": "Glowcap", "color": Color("74e8c0"), "stem": Color("406e5e"), "light_range": 4.5, "light_energy": 1.2},
}
