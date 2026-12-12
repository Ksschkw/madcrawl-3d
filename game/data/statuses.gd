class_name StatusData
## Timed states on creatures and the player (docs/plan/03-items.md §2).
##   stack   refresh (keep the longer time), add (times add), intensity (stacks add power)
##   tick    effects applied to the bearer every sim tick (0.2 s)
##   mods    multipliers read by movement and combat: speed, attack_speed, dmg_out, dmg_in
##   flags   booleans read by AI and the player (any active status with the flag counts)
##   blocks  statuses that cannot be added while this one is on
##   consumed_by  an incoming status that uses this one up instead of being added
##   removes statuses that end when this one starts
##   ends_on events that end it (StatusSet.event)
##   player_mult  scales the tick effects when the bearer is the player

const ALL := {
	&"burning": {"name": "Burning", "icon": &"burning", "color": Color("ff7a2a"), "good": false, "secs": 6.0,
		"tick": [{"do": &"damage", "amount": 0.8, "kind": &"fire"}], "flags": [&"burning"], "ends_on": [&"enter_water"],
		"removes": [&"frozen"], "player_mult": 0.7},
	&"wet": {"name": "Wet", "icon": &"wet", "color": Color("5ab8ff"), "good": false, "secs": 10.0,
		"flags": [&"wet"], "consumed_by": [&"burning"], "removes": [&"burning"]},
	&"poisoned": {"name": "Poisoned", "icon": &"poisoned", "color": Color("8fc23c"), "good": false, "secs": 8.0, "stack": &"intensity",
		"tick": [{"do": &"damage", "amount": 0.25, "kind": &"poison"}], "player_mult": 0.5},
	&"caustic": {"name": "Choking", "icon": &"caustic", "color": Color("b6d83a"), "good": false, "secs": 4.0,
		"tick": [{"do": &"damage", "amount": 0.25, "kind": &"poison"}], "player_mult": 0.5},
	&"confused": {"name": "Confused", "icon": &"confused", "color": Color("ff9ad5"), "good": false, "secs": 6.0, "flags": [&"confused"]},
	&"paralysed": {"name": "Paralysed", "icon": &"paralysed", "color": Color("c9a6ff"), "good": false, "secs": 5.0,
		"flags": [&"cannot_act"], "mods": {"speed": 0.0}},
	&"nauseous": {"name": "Nauseous", "icon": &"nauseous", "color": Color("9fae4a"), "good": false, "secs": 6.0, "flags": [&"nauseous"]},
	&"blind": {"name": "Blind", "icon": &"blind", "color": Color("55505e"), "good": false, "secs": 8.0, "flags": [&"blind"]},
	&"darkened": {"name": "Darkened", "icon": &"darkened", "color": Color("5a4a88"), "good": true, "secs": 30.0, "flags": [&"darkened"]},
	&"hallucinating": {"name": "Hallucinating", "icon": &"hallucinating", "color": Color("ff66ff"), "good": false, "secs": 30.0, "flags": [&"hallucinating"]},
	&"hasted": {"name": "Hasted", "icon": &"hasted", "color": Color("9fd8ff"), "good": true, "secs": 12.0,
		"mods": {"speed": 1.5, "attack_speed": 1.3}, "removes": [&"slowed"]},
	&"slowed": {"name": "Slowed", "icon": &"slowed", "color": Color("7a90a8"), "good": false, "secs": 8.0,
		"mods": {"speed": 0.5, "attack_speed": 0.6}, "removes": [&"hasted"]},
	&"levitating": {"name": "Levitating", "icon": &"levitating", "color": Color("d8f0ff"), "good": true, "secs": 15.0, "flags": [&"levitating"]},
	&"fire_immune": {"name": "Fireproof", "icon": &"fire_immune", "color": Color("ffb648"), "good": true, "secs": 25.0,
		"flags": [&"fire_immune"], "blocks": [&"burning"], "removes": [&"burning"]},
	&"telepathic": {"name": "Telepathic", "icon": &"telepathic", "color": Color("b08cff"), "good": true, "secs": 40.0, "flags": [&"telepathic"]},
	&"invisible": {"name": "Invisible", "icon": &"invisible", "color": Color("cfe8ef"), "good": true, "secs": 20.0, "flags": [&"invisible"], "ends_on": []},
	&"shielded": {"name": "Shielded", "icon": &"shielded", "color": Color("8fe0ff"), "good": true, "secs": 10.0, "flags": [&"shielded"], "absorb": 10.0},
	&"regenerating": {"name": "Mending", "icon": &"regenerating", "color": Color("ff6a7a"), "good": true, "secs": 10.0,
		"tick": [{"do": &"heal", "amount": 0.3}]},
	&"strong": {"name": "Mighty", "icon": &"strong", "color": Color("ff9a3c"), "good": true, "secs": 15.0,
		"mods": {"dmg_out": 1.4, "poise_out": 1.5}},
	&"weakened": {"name": "Weakened", "icon": &"weakened", "color": Color("8a7f6a"), "good": false, "secs": 20.0, "stack": &"intensity",
		"mods": {"dmg_out": 0.7}},
	&"frozen": {"name": "Frozen", "icon": &"frozen", "color": Color("bfe8ff"), "good": false, "secs": 4.0,
		"flags": [&"cannot_act", &"frozen"], "mods": {"speed": 0.0}, "removes": [&"burning"]},
	&"petrified": {"name": "Stone", "icon": &"petrified", "color": Color("8f8a80"), "good": false, "secs": 6.0,
		"flags": [&"cannot_act", &"immune"], "mods": {"speed": 0.0}},
	&"stuck": {"name": "Stuck", "icon": &"stuck", "color": Color("e8e4d6"), "good": false, "secs": 6.0, "flags": [&"stuck"], "mods": {"speed": 0.0}},
	&"discordant": {"name": "Discordant", "icon": &"discordant", "color": Color("ff5a5a"), "good": false, "secs": 8.0, "flags": [&"discordant"]},
	&"afraid": {"name": "Afraid", "icon": &"afraid", "color": Color("d8d070"), "good": false, "secs": 8.0, "flags": [&"afraid"]},
	&"entranced": {"name": "Entranced", "icon": &"entranced", "color": Color("8affd0"), "good": false, "secs": 10.0, "flags": [&"entranced"]},
	&"berserk": {"name": "Berserk", "icon": &"berserk", "color": Color("d23a2b"), "good": true, "secs": 8.0,
		"flags": [&"berserk"], "mods": {"dmg_out": 1.5, "dmg_in": 1.25, "speed": 1.4, "attack_speed": 1.45}},
	&"focused": {"name": "Focused", "icon": &"focused", "color": Color("ffd24a"), "good": true, "secs": 2.5, "flags": [&"focused"],
		"mods": {"dmg_out": 1.75}, "ends_on": [&"attack_landed"]},
	&"limping": {"name": "Limping", "icon": &"limping", "color": Color("a8705a"), "good": false, "secs": 6.0, "mods": {"speed": 0.6}},
	&"dazed": {"name": "Dazed", "icon": &"dazed", "color": Color("ffe06a"), "good": false, "secs": 1.6,
		"flags": [&"cannot_act"], "mods": {"speed": 0.0, "dmg_in": 1.3}},
	&"burdened": {"name": "Burdened", "icon": &"burdened", "color": Color("9a8a70"), "good": false, "secs": 99999.0,
		"flags": [&"burdened"], "mods": {"speed": 0.7}},
	&"sanctified": {"name": "Sanctuary", "icon": &"sanctified", "color": Color("fff1d6"), "good": true, "secs": 1.0, "flags": [&"sanctified"]},
	&"marked": {"name": "Hunted", "icon": &"marked", "color": Color("d23a2b"), "good": false, "secs": 30.0, "flags": [&"marked"]},
}
