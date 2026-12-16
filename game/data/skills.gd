class_name SkillData
## The Knight's Memory: 6 branches x 7 nodes = 42 skills (docs/plan/14-levels-skills.md §3).
## Each node lives in ALL with:
##   id, name, branch, order (0-6), ranks, cost, capstone, needs, desc,
##   mods (per-rank scalar or per-rank Array), flags (optional), rank_flags (optional),
##   unlock ({default, sunshards, fragment}), offset (2D tangent coords on branch constellation),
##   and active ({cooldown, breath, radius, effects, icon, note}) for the 6 active skills.

const BRANCHES := [&"steel", &"shadow", &"ember", &"galvanics", &"alchemy", &"kinship"]

const BRANCH_INFO := {
	&"steel": {
		"title": "Steel",
		"subtitle": "Heavy Melee",
		"color": Color("d8dfe8"),
		"axis": Vector3(0.0, 0.0, 1.0),
		"edges": [[0, 1], [1, 2], [2, 3], [1, 4], [4, 5], [3, 6], [5, 6]],
	},
	&"shadow": {
		"title": "Shadow",
		"subtitle": "Finesse & Stealth",
		"color": Color("a482f2"),
		"axis": Vector3(1.0, 0.0, 0.0),
		"edges": [[0, 1], [1, 2], [2, 3], [0, 4], [4, 5], [3, 6], [5, 6]],
	},
	&"ember": {
		"title": "Ember",
		"subtitle": "Fire",
		"color": Color("ff7a2a"),
		"axis": Vector3(0.0, 1.0, 0.0),
		"edges": [[0, 1], [1, 2], [2, 3], [1, 4], [4, 5], [2, 6], [5, 6]],
	},
	&"galvanics": {
		"title": "Galvanics",
		"subtitle": "Wands & Lightning",
		"color": Color("5ab8ff"),
		"axis": Vector3(-1.0, 0.0, 0.0),
		"edges": [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [2, 6], [5, 6]],
	},
	&"alchemy": {
		"title": "Alchemy",
		"subtitle": "Potions, Gas & Throwing",
		"color": Color("8fc23c"),
		"axis": Vector3(0.0, -1.0, 0.0),
		"edges": [[0, 1], [1, 2], [2, 3], [0, 4], [4, 5], [3, 6], [5, 6]],
	},
	&"kinship": {
		"title": "Kinship",
		"subtitle": "Allies & Beasts",
		"color": Color("ffd24a"),
		"axis": Vector3(0.0, 0.0, -1.0),
		"edges": [[0, 1], [1, 2], [2, 3], [1, 4], [4, 5], [3, 6], [5, 6]],
	},
}

const ALL := {
	# --- STEEL (heavy melee) ---------------------------------------------------------------
	&"heavy_hand": {
		"id": &"heavy_hand", "name": "Heavy Hand", "branch": &"steel", "order": 0,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Heavy blows shatter guards & launch foes.",
		"mods": {"heavy_dmg": 0.20, "poise_out": 0.25},
		"flags": [&"crush_heavy"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.24, -0.26),
	},
	&"iron_wind": {
		"id": &"iron_wind", "name": "Iron Wind", "branch": &"steel", "order": 1,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Wide sweeps cleave crowds & toss small foes.",
		"mods": {"sweep_targets": 1.0, "sweep_arc": 120.0},
		"rank_flags": {3: [&"launch_small"]},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.10, -0.06),
	},
	&"master_strike": {
		"id": &"master_strike", "name": "Master Strike", "branch": &"steel", "order": 2,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Wider parry window & deadly ripostes.",
		"mods": {"riposte_window": 0.4, "riposte_dmg": 0.6},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.18, -0.18),
	},
	&"bulwark": {
		"id": &"bulwark", "name": "Bulwark", "branch": &"steel", "order": 3,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Stronger blocks; timed parries refill Breath.",
		"mods": {"guard_block": 0.12, "guard_breath": -0.30},
		"flags": [&"parry_refill"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.26, 0.06),
	},
	&"momentum": {
		"id": &"momentum", "name": "Momentum", "branch": &"steel", "order": 4,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Each combo hit ramps strike power.",
		"mods": {"combo_dmg": 0.10, "combo_stacks": 3.0},
		"unlock": {"default": false, "sunshards": 3, "fragment": &""},
		"offset": Vector2(-0.22, 0.14),
	},
	&"ground_breaker": {
		"id": &"ground_breaker", "name": "Ground Breaker", "branch": &"steel", "order": 5,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Use [1-4 / Tab]: Slam ground to stun & crack stone.",
		"mods": {"slam_radius": [3.0, 4.0, 5.0]},
		"flags": [&"crack_chasm"],
		"active": {
			"cooldown": 20.0,
			"breath": 30.0,
			"radius": [3.0, 4.0, 5.0],
			"icon": &"weapon",
			"note": "Slam knockdown (3/4/5 m); cracks weak floors.",
			"effects": [
				{"do": &"knock", "radius": 3.0, "force": 11.0, "up": 5.0},
				{"do": &"damage", "radius": 3.0, "amount": 4.0, "kind": &"blunt"},
				{"do": &"noise", "loud": 18.0},
			],
		},
		"unlock": {"default": false, "sunshards": 3, "fragment": &""},
		"offset": Vector2(-0.04, 0.24),
	},
	&"unbroken": {
		"id": &"unbroken", "name": "Unbroken", "branch": &"steel", "order": 6,
		"ranks": 1, "cost": 1, "capstone": true, "needs": 6,
		"desc": "Above half Breath, immune to stagger & knockdown.",
		"mods": {},
		"flags": [&"unbroken"],
		"unlock": {"default": false, "sunshards": 6, "fragment": &"fr_knight_07"},
		"offset": Vector2(0.08, 0.36),
	},

	# --- SHADOW (finesse, stealth, theft) --------------------------------------------------
	&"soft_step": {
		"id": &"soft_step", "name": "Soft Step", "branch": &"shadow", "order": 0,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Move silently past sleepers without alerting patrols.",
		"mods": {"stealth_noise": -0.40},
		"flags": [&"silent_steps"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.26, -0.20),
	},
	&"assassin": {
		"id": &"assassin", "name": "Assassin", "branch": &"shadow", "order": 1,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Deadly backstabs; stealth kills burst blinding smoke.",
		"mods": {"backstab_mult": 1.2},
		"flags": [&"smoke_on_backstab"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.08, -0.06),
	},
	&"pickpocket": {
		"id": &"pickpocket", "name": "Pickpocket", "branch": &"shadow", "order": 2,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Press E behind unaware/dazed foes to steal.",
		"mods": {"pickpocket_tier": 1.0},
		"rank_flags": {1: [&"pickpocket"], 2: [&"pickpocket_named"], 3: [&"pickpocket_dazed"]},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.16, -0.18),
	},
	&"vanish": {
		"id": &"vanish", "name": "Vanish", "branch": &"shadow", "order": 3,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Use [1-4 / Tab]: Turn invisible & darkened.",
		"mods": {"vanish_secs": [3.0, 4.0, 5.0]},
		"active": {
			"cooldown": 40.0,
			"breath": 20.0,
			"secs": [3.0, 4.0, 5.0],
			"icon": &"invisible",
			"note": "Darkened and invisible for 3/4/5 s.",
			"effects": [
				{"do": &"status", "id": &"darkened", "secs": 3.0},
				{"do": &"status", "id": &"invisible", "secs": 3.0},
			],
		},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.28, 0.04),
	},
	&"shadow_dance": {
		"id": &"shadow_dance", "name": "Shadow Dance", "branch": &"shadow", "order": 4,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Timed dodges turn you invisible.",
		"mods": {"dodge_invis": 1.5},
		"unlock": {"default": false, "sunshards": 3, "fragment": &""},
		"offset": Vector2(-0.22, 0.12),
	},
	&"light_fingers": {
		"id": &"light_fingers", "name": "Light Fingers", "branch": &"shadow", "order": 5,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Pick locks quickly; rank 3 thwarts thieving monkeys.",
		"mods": {"lockpick_speed": 0.40},
		"rank_flags": {3: [&"monkey_proof"]},
		"unlock": {"default": false, "sunshards": 3, "fragment": &""},
		"offset": Vector2(-0.02, 0.24),
	},
	&"death_from_nowhere": {
		"id": &"death_from_nowhere", "name": "Death From Nowhere", "branch": &"shadow", "order": 6,
		"ranks": 1, "cost": 1, "capstone": true, "needs": 6,
		"desc": "Unseen kills reset Vanish & refill Breath.",
		"mods": {},
		"flags": [&"death_from_nowhere"],
		"unlock": {"default": false, "sunshards": 6, "fragment": &"fr_knight_03"},
		"offset": Vector2(0.14, 0.34),
	},

	# --- EMBER (fire) ----------------------------------------------------------------------
	&"kindling": {
		"id": &"kindling", "name": "Kindling", "branch": &"ember", "order": 0,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Heavy hits ignite foes; fires burn longer.",
		"mods": {"fire_duration": 0.45},
		"flags": [&"spark_heavy"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.22, -0.26),
	},
	&"heat_skin": {
		"id": &"heat_skin", "name": "Heat Skin", "branch": &"ember", "order": 1,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Never ignite on fire; resist burn damage.",
		"mods": {"fire_in": -0.35},
		"rank_flags": {1: [&"burn_immune"]},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.0, -0.14),
	},
	&"flame_blast": {
		"id": &"flame_blast", "name": "Flame Blast", "branch": &"ember", "order": 2,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Use [1-4 / Tab]: Hurl a 4 m cone of fire.",
		"mods": {"flame_blast_cd": [15.0, 12.0, 9.0]},
		"active": {
			"cooldown": [15.0, 12.0, 9.0],
			"breath": 25.0,
			"radius": 4.0,
			"icon": &"flame",
			"note": "Cone of fire (4 m), igniting enemies.",
			"effects": [
				{"do": &"ignite", "radius": 2.6, "strength": 5},
				{"do": &"damage", "radius": 3.5, "amount": 5.0, "kind": &"fire"},
				{"do": &"status", "id": &"burning", "radius": 3.5},
				{"do": &"noise", "loud": 14.0},
			],
		},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.24, -0.06),
	},
	&"pyre": {
		"id": &"pyre", "name": "Pyre", "branch": &"ember", "order": 3,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Burning foes take more hurt & burst on death.",
		"mods": {"burning_dmg_taken": 0.20},
		"flags": [&"pyre_burst"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.20, 0.16),
	},
	&"smoke_eyes": {
		"id": &"smoke_eyes", "name": "Smoke Eyes", "branch": &"ember", "order": 4,
		"ranks": 2, "cost": 1, "capstone": false, "needs": 0,
		"desc": "See through smoke; burning shrouds you.",
		"mods": {},
		"rank_flags": {1: [&"see_smoke"], 2: [&"burn_smoke"]},
		"unlock": {"default": false, "sunshards": 3, "fragment": &""},
		"offset": Vector2(-0.24, 0.04),
	},
	&"firewalker": {
		"id": &"firewalker", "name": "Firewalker", "branch": &"ember", "order": 5,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Sprint fast across flames.",
		"mods": {"fire_speed": 0.35},
		"flags": [&"firewalker"],
		"unlock": {"default": false, "sunshards": 3, "fragment": &""},
		"offset": Vector2(-0.10, 0.24),
	},
	&"phoenix_spark": {
		"id": &"phoenix_spark", "name": "Phoenix Spark", "branch": &"ember", "order": 6,
		"ranks": 1, "cost": 1, "capstone": true, "needs": 6,
		"desc": "Survive one fatal hit while burning in a blast.",
		"mods": {},
		"flags": [&"phoenix_spark"],
		"unlock": {"default": false, "sunshards": 6, "fragment": &"fr_engine_08"},
		"offset": Vector2(0.04, 0.36),
	},

	# --- GALVANICS (wands, lightning, steam-magic) -----------------------------------------
	&"capacitor": {
		"id": &"capacitor", "name": "Capacitor", "branch": &"galvanics", "order": 0,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Extra wand charges & stronger zaps.",
		"mods": {"wand_charges": [1.0, 1.0, 2.0], "wand_power": [0.0, 0.15, 0.25]},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.26, -0.22),
	},
	&"quick_recharge": {
		"id": &"quick_recharge", "name": "Quick Recharge", "branch": &"galvanics", "order": 1,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Kills recharge wands; shocks arc farther.",
		"mods": {"wand_recharge": 0.25, "shock_jumps": 1.0},
		"flags": [&"kill_recharge"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.08, -0.10),
	},
	&"arc_conduit": {
		"id": &"arc_conduit", "name": "Arc Conduit", "branch": &"galvanics", "order": 2,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Shock arcs jump across water to extra foes.",
		"mods": {"shock_reach": 2.0, "shock_jumps": 1.0},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.14, -0.02),
	},
	&"overload": {
		"id": &"overload", "name": "Overload", "branch": &"galvanics", "order": 3,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Use [1-4 / Tab]: Supercharge your next wand zap.",
		"mods": {"overload_mult": [2.0, 2.4, 2.8]},
		"active": {
			"cooldown": 30.0,
			"breath": 15.0,
			"mult": [2.0, 2.4, 2.8],
			"icon": &"bolt",
			"note": "Next zap within 5 s deals x2/x2.4/x2.8 power.",
			"effects": [
				{"do": &"status", "id": &"focused", "secs": 5.0},
				{"do": &"light", "color": Color("5ab8ff"), "radius": 5.0, "secs": 2.0},
			],
		},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.28, 0.12),
	},
	&"tinkerer": {
		"id": &"tinkerer", "name": "Tinkerer", "branch": &"galvanics", "order": 4,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Reveal wand affixes & block misfires.",
		"mods": {"bad_affix_reduce": [0.5, 0.75, 1.0]},
		"flags": [&"know_affixes"],
		"unlock": {"default": false, "sunshards": 3, "fragment": &""},
		"offset": Vector2(-0.18, 0.16),
	},
	&"wand_savant": {
		"id": &"wand_savant", "name": "Wand Savant", "branch": &"galvanics", "order": 5,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Auto-identify wands on pickup.",
		"mods": {},
		"flags": [&"wand_savant"],
		"unlock": {"default": false, "sunshards": 3, "fragment": &""},
		"offset": Vector2(-0.02, 0.28),
	},
	&"storm_engine": {
		"id": &"storm_engine", "name": "Storm Engine", "branch": &"galvanics", "order": 6,
		"ranks": 1, "cost": 1, "capstone": true, "needs": 6,
		"desc": "Immune to shock; free zaps in water.",
		"mods": {},
		"flags": [&"storm_engine", &"shock_immune"],
		"unlock": {"default": false, "sunshards": 6, "fragment": &"fr_engine_11"},
		"offset": Vector2(0.18, 0.34),
	},

	# --- ALCHEMY (potions, gas, throwing) --------------------------------------------------
	&"steady_arm": {
		"id": &"steady_arm", "name": "Steady Arm", "branch": &"alchemy", "order": 0,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Hurl darts & flasks farther and harder.",
		"mods": {"throw_range": 0.30, "throw_dmg": 0.40},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.24, -0.22),
	},
	&"brewers_nose": {
		"id": &"brewers_nose", "name": "Brewer's Nose", "branch": &"alchemy", "order": 1,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Identify unfamiliar gear faster by carrying it.",
		"mods": {"potion_sense": 1.0},
		"rank_flags": {1: [&"sense_potion"], 2: [&"narrow_potion"], 3: [&"auto_id_potion"]},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.06, -0.10),
	},
	&"iron_lungs": {
		"id": &"iron_lungs", "name": "Iron Lungs", "branch": &"alchemy", "order": 2,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Resist toxic gas clouds (Rank 3: immune).",
		"mods": {"gas_in": -0.35},
		"rank_flags": {3: [&"gas_immune"]},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.16, -0.14),
	},
	&"coatsmith": {
		"id": &"coatsmith", "name": "Coatsmith", "branch": &"alchemy", "order": 3,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Weapon poison/oil coats last many more hits.",
		"mods": {"coat_hits": 6.0},
		"rank_flags": {3: [&"frugal_coat"]},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.26, 0.08),
	},
	&"potent_mix": {
		"id": &"potent_mix", "name": "Potent Mix", "branch": &"alchemy", "order": 4,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Wider potion splashes & longer brew effects.",
		"mods": {"splash_radius": 0.35, "alchemy_duration": 0.30},
		"unlock": {"default": false, "sunshards": 3, "fragment": &""},
		"offset": Vector2(-0.22, 0.14),
	},
	&"distiller": {
		"id": &"distiller", "name": "Distiller", "branch": &"alchemy", "order": 5,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Merge two identical potions into a potent brew.",
		"mods": {},
		"flags": [&"distiller"],
		"unlock": {"default": false, "sunshards": 3, "fragment": &""},
		"offset": Vector2(-0.02, 0.24),
	},
	&"chain_reaction": {
		"id": &"chain_reaction", "name": "Chain Reaction", "branch": &"alchemy", "order": 6,
		"ranks": 1, "cost": 1, "capstone": true, "needs": 6,
		"desc": "Shattering flasks detonate nearby bottles.",
		"mods": {"cloud_radius": 0.50},
		"flags": [&"chain_reaction"],
		"unlock": {"default": false, "sunshards": 6, "fragment": &"fr_guild_03"},
		"offset": Vector2(0.14, 0.34),
	},

	# --- KINSHIP (allies, beasts, captives) ------------------------------------------------
	&"leader": {
		"id": &"leader", "name": "Leader", "branch": &"kinship", "order": 0,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Command +1 extra ally with stronger blows.",
		"mods": {"ally_hp": 0.25, "ally_dmg": 0.25, "ally_limit": 1.0},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.24, -0.22),
	},
	&"beast_tongue": {
		"id": &"beast_tongue", "name": "Beast Tongue", "branch": &"kinship", "order": 1,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Rats/jackals spare you; press E to tame weak beasts.",
		"mods": {"beast_tier": 1.0},
		"rank_flags": {1: [&"beast_peace"], 2: [&"tame_beast"], 3: [&"beast_scale"]},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.06, -0.08),
	},
	&"rally": {
		"id": &"rally", "name": "Rally", "branch": &"kinship", "order": 2,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Use [1-4 / Tab]: Heal nearby allies & grant Mighty.",
		"mods": {"rally_heal": [0.20, 0.30, 0.40]},
		"active": {
			"cooldown": 40.0,
			"breath": 25.0,
			"radius": 10.0,
			"heal_pct": [0.20, 0.30, 0.40],
			"icon": &"strong",
			"note": "Heal nearby allies within 10 m and grant Mighty.",
			"effects": [
				{"do": &"heal", "pct": 0.20, "radius": 10.0},
				{"do": &"status", "id": &"strong", "secs": 8.0, "radius": 10.0},
				{"do": &"noise", "loud": 14.0},
			],
		},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.16, -0.16),
	},
	&"shared_pain": {
		"id": &"shared_pain", "name": "Shared Pain", "branch": &"kinship", "order": 3,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Allies share part of incoming hits.",
		"mods": {"shared_pain": 0.25},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.26, 0.08),
	},
	&"gratitude": {
		"id": &"gratitude", "name": "Gratitude", "branch": &"kinship", "order": 4,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Freed captives join loyal & hasted.",
		"mods": {"captive_loyalty": 35.0},
		"flags": [&"hasted_allies"],
		"unlock": {"default": false, "sunshards": 3, "fragment": &""},
		"offset": Vector2(-0.22, 0.14),
	},
	&"whistle": {
		"id": &"whistle", "name": "Whistle", "branch": &"kinship", "order": 5,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Use [1-4 / Tab]: Call every ally to your side.",
		"mods": {},
		"flags": [&"whistle"],
		"active": {
			"cooldown": 12.0,
			"breath": 10.0,
			"icon": &"warchief",
			"note": "Summon all allies to your side.",
			"effects": [
				{"do": &"noise", "loud": 22.0},
			],
		},
		"unlock": {"default": false, "sunshards": 3, "fragment": &""},
		"offset": Vector2(-0.02, 0.24),
	},
	&"banner_of_the_lucid": {
		"id": &"banner_of_the_lucid", "name": "Banner of the Lucid", "branch": &"kinship", "order": 6,
		"ranks": 1, "cost": 1, "capstone": true, "needs": 6,
		"desc": "Allies near you never flee or panic.",
		"mods": {},
		"flags": [&"banner_of_the_lucid"],
		"unlock": {"default": false, "sunshards": 6, "fragment": &"fr_luc_10"},
		"offset": Vector2(0.14, 0.34),
	},
	&"deadeye": {
		"id": &"deadeye", "name": "Deadeye", "branch": &"shadow", "order": 6,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Deadlier thrown weapons & faster throws.",
		"mods": {"throw_dmg": 0.25, "throw_range": 0.20},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.26, -0.18),
	},
	&"pinning_throw": {
		"id": &"pinning_throw", "name": "Pinning Throw", "branch": &"shadow", "order": 6,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Thrown weapons knock foes back & stagger harder.",
		"mods": {"throw_knock": 0.35, "poise_out": 0.15},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.32, 0.02),
	},
	&"alchemist_gut": {
		"id": &"alchemist_gut", "name": "Alchemist's Gut", "branch": &"alchemy", "order": 6,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Drinking potions heals extra HP & boosts brew power.",
		"mods": {"potion_heal_bonus": 3.0, "potion_power": 0.25},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.30, 0.04),
	},
	&"spellweaver": {
		"id": &"spellweaver", "name": "Spellweaver", "branch": &"galvanics", "order": 6,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Stronger wand zaps with a chance to spare a charge.",
		"mods": {"wand_power": 0.25, "wand_spare": 0.20},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.28, -0.02),
	},
	&"executioner": {
		"id": &"executioner", "name": "Executioner", "branch": &"steel", "order": 6,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Heavy bonus damage vs staggered, frozen, or paralysed foes.",
		"mods": {"stun_dmg": 0.35},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.30, -0.08),
	},
	&"brawler": {
		"id": &"brawler", "name": "Brawler", "branch": &"steel", "order": 6,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Stronger melee blows & heavier weapon knockback.",
		"mods": {"melee_dmg": 0.15, "melee_knock": 0.25},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.30, -0.06),
	},
	&"scribe_master": {
		"id": &"scribe_master", "name": "Scribe Master", "branch": &"galvanics", "order": 6,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Scrolls gain extra power & grant 4s Shielded.",
		"mods": {"scroll_power": 0.35},
		"flags": [&"scroll_shield"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.30, -0.14),
	},
	&"ink_saver": {
		"id": &"ink_saver", "name": "Ink Saver", "branch": &"ember", "order": 6,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Chance a read scroll is not consumed; resist fire.",
		"mods": {"scroll_spare": 0.25, "fire_in": -0.10},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.30, -0.10),
	},
	&"water_borne": {
		"id": &"water_borne", "name": "Tide-Born", "branch": &"kinship", "order": 6,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Fight stronger, faster, and nimbler in water.",
		"mods": {"water_dmg": 0.30, "water_speed": 0.25, "water_evade": 0.20},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.30, -0.06),
	},
	&"sky_bound": {
		"id": &"sky_bound", "name": "Vaulting Stride", "branch": &"shadow", "order": 6,
		"ranks": 3, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Jump higher & deal stronger jump-attack damage.",
		"mods": {"jump_mult": 0.25, "jump_dmg": 0.20},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.32, 0.04),
	},
	&"greek_fire": {
		"id": &"greek_fire", "name": "Witchfire", "branch": &"ember", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Fire you cause burns on water and blazes violet-purple.",
		"mods": {},
		"flags": [&"greek_fire"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.28, -0.12),
	},
	&"double_brew": {
		"id": &"double_brew", "name": "Alchemist's Vessel", "branch": &"alchemy", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Potions you drink or throw have x2 effectiveness.",
		"mods": {"potion_power": 1.0},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.30, -0.04),
	},
	&"mut_poison_fury": {
		"id": &"mut_poison_fury", "name": "Venom Blood", "branch": &"alchemy", "order": 6,
		"ranks": 2, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Deal more damage while poisoned.",
		"mods": {"poison_dmg": 0.35},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.26, -0.18),
	},
	&"mut_ember_fury": {
		"id": &"mut_ember_fury", "name": "Cinder-Bound", "branch": &"ember", "order": 6,
		"ranks": 2, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Deal more damage while on fire.",
		"mods": {"burn_dmg": 0.35},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.26, -0.22),
	},
	&"mut_gas_fury": {
		"id": &"mut_gas_fury", "name": "Miasma Fury", "branch": &"alchemy", "order": 6,
		"ranks": 2, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Deal more damage while standing in gas.",
		"mods": {"gas_dmg": 0.35},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.22, -0.22),
	},
	&"mut_water_shell": {
		"id": &"mut_water_shell", "name": "Tide-Skin", "branch": &"kinship", "order": 6,
		"ranks": 2, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Take less damage while standing in water.",
		"mods": {"water_in": -0.35},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.30, -0.14),
	},
	&"mut_fire_ward": {
		"id": &"mut_fire_ward", "name": "Ashen Hide", "branch": &"ember", "order": 6,
		"ranks": 2, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Fire deals less damage to you.",
		"mods": {"fire_in": -0.35},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.24, -0.26),
	},
	&"mut_poison_ward": {
		"id": &"mut_poison_ward", "name": "Mithridate", "branch": &"alchemy", "order": 6,
		"ranks": 2, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Poison deals less damage to you.",
		"mods": {"poison_in": -0.40},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.20, -0.26),
	},
	&"mut_ignite_strike": {
		"id": &"mut_ignite_strike", "name": "Spark-Edge", "branch": &"ember", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Strikes have a 1/3 chance to set foes on fire.",
		"mods": {}, "flags": [&"ignite_strike"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.24, -0.20),
	},
	&"mut_static_strike": {
		"id": &"mut_static_strike", "name": "Static Edge", "branch": &"galvanics", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Strikes have a 1/3 chance to apply electric shock.",
		"mods": {}, "flags": [&"static_strike"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.24, -0.24),
	},
	&"mut_sword_master": {
		"id": &"mut_sword_master", "name": "Blade-Born", "branch": &"steel", "order": 6,
		"ranks": 2, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Swords deal more damage.",
		"mods": {"sword_dmg": 0.25},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.26, -0.18),
	},
	&"mut_axe_master": {
		"id": &"mut_axe_master", "name": "Cleaver-Born", "branch": &"steel", "order": 6,
		"ranks": 2, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Axes deal more damage.",
		"mods": {"axe_dmg": 0.25},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.28, -0.22),
	},
	&"mut_feast": {
		"id": &"mut_feast", "name": "Deep Belly", "branch": &"kinship", "order": 6,
		"ranks": 2, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Food heals you much more.",
		"mods": {"food_heal": 0.60},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.28, -0.18),
	},
	&"mut_eat_berserk": {
		"id": &"mut_eat_berserk", "name": "Blood-Feast", "branch": &"kinship", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Enter a short berserk rage when eating food.",
		"mods": {}, "flags": [&"eat_berserk"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.24, -0.22),
	},
	&"mut_kill_rush": {
		"id": &"mut_kill_rush", "name": "Predator's Pace", "branch": &"shadow", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Speed up briefly after every kill.",
		"mods": {}, "flags": [&"kill_rush"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.28, 0.10),
	},
	&"mut_kill_blink": {
		"id": &"mut_kill_blink", "name": "Blink-Reaper", "branch": &"shadow", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "1/3 chance to teleport on a kill.",
		"mods": {}, "flags": [&"kill_blink"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.26, 0.14),
	},
	&"mut_low_hp_dmg": {
		"id": &"mut_low_hp_dmg", "name": "Cornered Fang", "branch": &"steel", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Deal more damage the lower your health is.",
		"mods": {}, "flags": [&"low_hp_dmg"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.24, -0.26),
	},
	&"mut_low_hp_fire": {
		"id": &"mut_low_hp_fire", "name": "Cold Embers", "branch": &"ember", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Take no fire damage when health is low.",
		"mods": {}, "flags": [&"low_hp_fire_immune"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.22, -0.24),
	},
	&"mut_low_hp_speed": {
		"id": &"mut_low_hp_speed", "name": "Adrenaline", "branch": &"shadow", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Move faster when your health is low.",
		"mods": {}, "flags": [&"low_hp_speed"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.24, 0.18),
	},
	&"mut_throw_explode": {
		"id": &"mut_throw_explode", "name": "Volatile Toss", "branch": &"alchemy", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Thrown items have a 1/3 chance to explode.",
		"mods": {}, "flags": [&"throw_explode"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.26, -0.18),
	},
	&"mut_throw_freeze": {
		"id": &"mut_throw_freeze", "name": "Rime Toss", "branch": &"galvanics", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Thrown items have a chance to freeze.",
		"mods": {}, "flags": [&"throw_freeze"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.26, -0.22),
	},
	&"mut_throw_shock": {
		"id": &"mut_throw_shock", "name": "Arc Toss", "branch": &"galvanics", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Thrown items have a chance to shock.",
		"mods": {}, "flags": [&"throw_shock"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.22, -0.26),
	},
	&"mut_throw_execute": {
		"id": &"mut_throw_execute", "name": "Heart-Seeker", "branch": &"shadow", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "1/100 chance to instakill from a thrown item.",
		"mods": {}, "flags": [&"throw_execute"],
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(-0.22, 0.22),
	},
	&"mut_throw_brew": {
		"id": &"mut_throw_brew", "name": "Splash-Master", "branch": &"alchemy", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Potions thrown are x2 more effective.",
		"mods": {"potion_throw_power": 1.0},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.28, -0.14),
	},
	&"mut_drink_brew": {
		"id": &"mut_drink_brew", "name": "Deep Draught", "branch": &"alchemy", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Potions drank are x2 more effective.",
		"mods": {"potion_drink_power": 1.0},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.28, -0.20),
	},
	&"mut_scroll_x2": {
		"id": &"mut_scroll_x2", "name": "Rune-Savant", "branch": &"galvanics", "order": 6,
		"ranks": 1, "cost": 1, "capstone": false, "needs": 0,
		"desc": "Scrolls are x2 more effective.",
		"mods": {"scroll_power": 1.0},
		"unlock": {"default": true, "sunshards": 0, "fragment": &""},
		"offset": Vector2(0.28, -0.10),
	},
}


## Written down but not yet built: no code reads what these promise, so none is offered or sold.
const NOT_BUILT: Array[StringName] = [
	&"iron_wind", &"momentum", &"unbroken", &"soft_step", &"pickpocket", &"shadow_dance",
	&"light_fingers", &"death_from_nowhere", &"smoke_eyes", &"firewalker", &"phoenix_spark",
	&"arc_conduit", &"tinkerer", &"wand_savant", &"storm_engine", &"steady_arm", &"brewers_nose",
	&"iron_lungs", &"coatsmith", &"potent_mix", &"distiller", &"chain_reaction", &"leader",
	&"beast_tongue", &"shared_pain", &"gratitude", &"banner_of_the_lucid"]


static func get_skill(id: StringName) -> Dictionary:
	return ALL.get(id, {})


static func branch_info(branch: StringName) -> Dictionary:
	return BRANCH_INFO.get(branch, {})


static func branch_skills(branch: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in ALL:
		var def: Dictionary = ALL[id]
		if def.branch == branch:
			out.append(def)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.order) < int(b.order))
	return out


static func actives() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ALL:
		if is_active(id):
			out.append(id)
	return out


static func is_active(id: StringName) -> bool:
	var def: Dictionary = ALL.get(id, {})
	return not (def.get("active", {}) as Dictionary).is_empty()


static func starts_unlocked(id: StringName) -> bool:
	var def: Dictionary = ALL.get(id, {})
	var unlock: Dictionary = def.get("unlock", {})
	return bool(unlock.get("default", int(def.get("order", 99)) < 4))


static func mod_at_rank(id: StringName, key: StringName, r: int) -> float:
	if r <= 0:
		return 0.0
	var def: Dictionary = ALL.get(id, {})
	var mods: Dictionary = def.get("mods", {})
	var k := String(key)
	if not mods.has(k):
		return 0.0
	var val: Variant = mods[k]
	if val is Array:
		var arr := val as Array
		if arr.is_empty():
			return 0.0
		return float(arr[clampi(r - 1, 0, arr.size() - 1)])
	return float(val) * float(r)


static func flags_at_rank(id: StringName, r: int) -> Array[StringName]:
	var out: Array[StringName] = []
	if r <= 0:
		return out
	var def: Dictionary = ALL.get(id, {})
	for f: StringName in def.get("flags", []):
		out.append(f)
	var rf: Dictionary = def.get("rank_flags", {})
	for req_rank: int in rf:
		if r >= req_rank:
			for f: StringName in rf[req_rank]:
				if not f in out:
					out.append(f)
	return out


## 3D position on the unit sphere (multiply by radius) for constellation display.
static func sphere_dir(id: StringName) -> Vector3:
	var def: Dictionary = ALL.get(id, {})
	if def.is_empty():
		return Vector3.FORWARD
	var axis: Vector3 = BRANCH_INFO[def.branch].axis.normalized()
	var up := Vector3.UP if absf(axis.y) < 0.9 else Vector3.FORWARD
	var right := up.cross(axis).normalized()
	var local_up := axis.cross(right).normalized()
	var off: Vector2 = def.get("offset", Vector2.ZERO)
	return (axis + right * off.x + local_up * off.y).normalized()
