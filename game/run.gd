extends Node
## The run: what survives from floor to floor and what ends with you. Autoload "Run".
## One run seed makes every floor (floor N depends only on the seed and N, so two players
## on one seed see the same dungeon, whatever they did upstairs). Reloading the scene builds
## the next floor from this.

const MAX_DEPTH := 8

var run_seed := 0
var depth := 1
var weapon_id := &"club"     ## last known, for the profile's record of a clone
var armor_id := &"rags"
var carried: Array = []       ## the pack as dictionaries (ItemStack.to_dict)
var equipped := {}            ## slot -> uid
var strength := 4
var next_uid := 1
var quick: Array = [&"brew", &"firebomb", &"", &""]   ## item ids on keys 1-4
var hp := 30.0
var max_hp := 30.0
var gold := 0
var keys := 0
var kills := 0
var smashed := 0
var seconds := 0.0
var cause := ""
var won := false
var fresh := true             ## no coaching has been given yet in this run
var boss_dead := false
var coached := {}             ## tutorial steps already shown, kept across floors
var tutorial := false
var statuses := {}            ## status id -> {t, stacks}, carried down the stairs
var bags := {}                ## name -> Bag, one deck each for the whole run
var appearance := {}          ## id -> disguised name for potions, scrolls, wands
var known := {}               ## id -> true for identified kinds
var boons: Array = []         ## active shrine boon ids for this run
var charm_cooldowns := {}     ## charm id -> floors left before usable again
var identified_pairs := {}    ## potion id -> [id_a, id_b] Archivist's notes pair
var xp_data: Dictionary = {}  ## serialized XpSystem state

## what survives a closed tab; read once, then deleted (strict permadeath)
const SAVED := [&"run_seed", &"depth", &"weapon_id", &"armor_id", &"hp", &"max_hp", &"gold", &"carried",
	&"equipped", &"strength", &"next_uid", &"quick", &"keys", &"kills", &"smashed", &"seconds", &"boss_dead", &"coached",
	&"appearance", &"known", &"boons", &"charm_cooldowns", &"identified_pairs", &"xp_data"]
var snapshot_path := "user://run.json"
var resumed := false          ## this floor came from the file: do not write it again

const _SCROLL_SYLLABLES := [
	"ZUN", "KLAATA", "BLORF", "MEX", "VEX", "DRAK", "SOL", "THAR", "QUEL", "MOR",
	"NIK", "YAR", "FENN", "GUL", "TAR", "XEN", "RATH", "KOZ", "BRIM", "VEL",
]


func new_run(seed_value := -1) -> void:
	run_seed = seed_value if seed_value >= 0 else int(Time.get_unix_time_from_system()) % 1000000
	depth = 1
	weapon_id = &"club"
	armor_id = &"rags"
	max_hp = 30.0
	hp = max_hp
	gold = 0
	keys = 0
	kills = 0
	smashed = 0
	_starting_kit()
	seconds = 0.0
	cause = ""
	won = false
	boss_dead = false
	coached = {}
	tutorial = false
	statuses = {}
	boons = []
	charm_cooldowns = {}
	xp_data = {}
	_init_appearances()
	make_bags()


## A new clone wakes with a club, the vat's rags and one brew.
func _starting_kit() -> void:
	var pack := Pack.new()
	var kit := String(Profile.data.get("active_kit", "")) if OS.get_cmdline_user_args().is_empty() else ""
	var unlocks: Dictionary = Profile.data.get("unlocks", {}) if OS.get_cmdline_user_args().is_empty() else {}
	if kit != "" and not bool(unlocks.get(kit, false)):
		kit = ""
	strength = 4
	var weap: ItemStack = null
	var arm: ItemStack = null
	match kit:
		"kit_brute":
			weap = pack.add(ItemStack.make(&"axe"))
			arm = pack.add(ItemStack.make(&"leather"))
			pack.add(ItemStack.make(&"strength"))
			quick = [&"brew", &"strength", &"", &""]
		"kit_sneak":
			weap = pack.add(ItemStack.make(&"dagger"))
			arm = pack.add(ItemStack.make(&"rags"))
			pack.add(ItemStack.make(&"darkness"))
			pack.add(ItemStack.make(&"stealth"))
			quick = [&"brew", &"darkness", &"", &""]
		"kit_wizard":
			weap = pack.add(ItemStack.make(&"club"))
			arm = pack.add(ItemStack.make(&"rags"))
			pack.add(ItemStack.make(&"firebolt"))
			pack.add(ItemStack.make(&"haste"))
			pack.add(ItemStack.make(&"frost"))
			quick = [&"brew", &"firebolt", &"", &""]
		"kit_gardener":
			weap = pack.add(ItemStack.make(&"club"))
			arm = pack.add(ItemStack.make(&"rags"))
			pack.add(ItemStack.make(&"seed_bloodwort"))
			pack.add(ItemStack.make(&"seed_flamesprout"))
			pack.add(ItemStack.make(&"seed_watersprout"))
			pack.add(ItemStack.make(&"vegetation"))
			quick = [&"brew", &"vegetation", &"seed_bloodwort", &""]
		"kit_packrat":
			strength = 7
			keys = 1
			arm = pack.add(ItemStack.make(&"rags"))
			quick = [&"brew", &"firebomb", &"", &""]
		_:
			weap = pack.add(ItemStack.make(&"club"))
			arm = pack.add(ItemStack.make(&"rags"))
			quick = [&"brew", &"firebomb", &"", &""]
	pack.add(ItemStack.make(&"brew"))
	carried = pack.to_array()
	equipped = {&"weapon": weap.uid if weap else 0, &"armour": arm.uid if arm else 0}
	next_uid = pack.next_uid


func _init_appearances() -> void:
	appearance = {}
	known = {&"brew": true, &"water": true, &"club": true, &"rags": true, &"fists": true, &"firebomb": true}
	identified_pairs = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = sub_seed("appearances")

	var colours := PotionsData.COLOURS.duplicate()
	_shuffle_with(colours, rng)
	var ci := 0
	var potion_pool: Array[StringName] = []
	for id: StringName in Defs.ids_of(&"potion"):
		known[id] = true
		if id == &"water":
			appearance[id] = "clear potion"
		else:
			var col: String = colours[ci % colours.size()]
			ci += 1
			appearance[id] = "swirling %s potion" % col
			if id != &"brew":
				potion_pool.append(id)
	var paired := potion_pool.duplicate()
	_shuffle_with(paired, rng)
	for i in potion_pool.size():
		var a: StringName = potion_pool[i]
		var b: StringName = paired[(i + 1) % paired.size()]
		if b == a and paired.size() > 1:
			b = paired[(i + 2) % paired.size()]
		identified_pairs[a] = [a, b] if rng.randf() < 0.5 else [b, a]

	var used_titles := {}
	for id: StringName in Defs.ids_of(&"scroll"):
		known[id] = true
		var title := ""
		while title == "" or used_titles.has(title):
			var s1: String = _SCROLL_SYLLABLES[rng.randi() % _SCROLL_SYLLABLES.size()]
			var s2: String = _SCROLL_SYLLABLES[rng.randi() % _SCROLL_SYLLABLES.size()]
			if s1 != s2:
				title = "%s %s" % [s1, s2]
		used_titles[title] = true
		appearance[id] = "scroll '%s'" % title

	var mats := WandData.MATERIALS.duplicate()
	_shuffle_with(mats, rng)
	var wi := 0
	for id: StringName in Defs.ids_of(&"wand"):
		known[id] = true
		var mat: String = mats[wi % mats.size()]
		wi += 1
		appearance[id] = "%s wand" % mat


func _shuffle_with(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func is_known(id: StringName) -> bool:
	return bool(known.get(id, false)) or not appearance.has(id)


func identify(id: StringName) -> void:
	if known.get(id, false):
		return
	known[id] = true
	Bus.item_identified.emit(id)
	var cat: StringName = Defs.item(id).get("cat", &"")
	if cat in [&"potion", &"scroll", &"wand"]:
		var unknown_ids: Array[StringName] = []
		for other: StringName in Defs.ids_of(cat):
			if not known.get(other, false):
				unknown_ids.append(other)
		if unknown_ids.size() == 1:
			var last_id: StringName = unknown_ids[0]
			known[last_id] = true
			Bus.item_identified.emit(last_id)


func identify_stack(s: ItemStack) -> void:
	if s == null:
		return
	identify(s.id)
	s.known = true
	s.runic_known = true


func display_name(s: ItemStack) -> String:
	if s == null:
		return ""
	var def := s.def()
	var cat: StringName = def.get("cat", &"")
	var kind_known := is_known(s.id)
	var fallback := String(s.id).replace("_", " ").capitalize()
	var base_name := String(def.get("name", fallback))
	if base_name == "":
		base_name = fallback
	var name: String = base_name if kind_known else String(appearance.get(s.id, base_name))
	if cat == &"wand" and s.affix != &"" and Defs.wand_affixes.has(s.affix):
		name = "%s %s" % [Defs.wand_affixes[s.affix].name, name]
	if s.enchant != 0:
		name = ("%+d %s" % [s.enchant, name]) if s.known else "%s (+?)" % name
	if s.runic != &"" and not s.runic_known:
		name += " (unknown)"
	if s.runic != &"" and s.runic_known:
		var rdef: Dictionary = Defs.weapon_runics.get(s.runic, Defs.armour_runics.get(s.runic, {}))
		if s.runic == &"slaying":
			name += " of %s Slaying" % String(s.affix if s.affix != &"" else &"beast").capitalize()
		elif not rdef.is_empty():
			name += " " + String(rdef.name)
	return name


func strength_penalty(def: Dictionary) -> Dictionary:
	var need: int = int(def.get("str", 0))
	var diff := strength - need
	if diff < 0:
		var short := -diff
		return {
			"short": short, "excess": 0,
			"swing_mult": 1.0 + 0.08 * short,
			"poise_mult": maxf(0.1, 1.0 - 0.10 * short),
			"def_delta": -0.5 * short,
			"speed_mult": maxf(0.1, 1.0 - 0.04 * short),
			"dmg_mult": 1.0,
		}
	var capped := mini(diff, 5)
	return {
		"short": 0, "excess": diff,
		"swing_mult": 1.0, "poise_mult": 1.0,
		"def_delta": 0.0, "speed_mult": 1.0,
		"dmg_mult": 1.0 + 0.03 * capped,
	}


func enchant_item(s: ItemStack) -> void:
	if s == null:
		return
	s.enchant = mini(s.enchant + 1, 10)
	s.known = true
	var cat: StringName = s.def().get("cat", &"")
	if s.runic != &"" and s.runic_known and cat in [&"weapon", &"armour"]:
		var is_w := cat == &"weapon"
		if CharmData.is_bad_runic(s.runic, is_w) and randf() < 0.5:
			var table: Dictionary = Defs.weapon_runics if is_w else Defs.armour_runics
			var good: Array[StringName] = []
			for rid: StringName in table:
				if not bool(table[rid].get("bad", false)):
					good.append(rid)
			if not good.is_empty():
				s.runic = good[randi() % good.size()]
	if cat == &"wand":
		s.charges = mini(s.charges + 1, WandData.max_charges(s))


func add_boon(id: StringName) -> void:
	if id in boons or not Defs.boons.has(id):
		return
	boons.append(id)
	if id == &"bulk":
		max_hp += 8.0
		hp += 8.0


func has_boon(id: StringName) -> bool:
	return id in boons


## Loot and encounters come from shuffle bags, not dice (docs/plan/01 §8). Item bags are
## built from whatever Defs holds, so new content joins them by itself.
func make_bags() -> void:
	bags = {&"loot_cat": Bag.new({&"potion": 6, &"scroll": 4, &"throwable": 4, &"food": 3, &"wand": 1,
		&"weapon": 1, &"armour": 1, &"charm": 1}, sub_seed("bag_loot_cat"), 0, 12)}
	var copies := [6, 3, 2, 1]
	for cat: StringName in [&"potion", &"scroll", &"throwable", &"food", &"wand", &"weapon", &"armour", &"charm"]:
		var deck := {}
		for id in Defs.ids_of(cat):
			if Defs.item(id).min_depth <= MAX_DEPTH:
				deck[id] = copies[Defs.item(id).rarity]
		bags[cat] = Bag.new(deck, sub_seed("bag_" + cat))
	var boon_deck := {}
	for id: StringName in Defs.boons:
		boon_deck[id] = copies[int(Defs.boons[id].get("rarity", 0))]
	bags[&"boons"] = Bag.new(boon_deck, sub_seed("bag_boons"))
	var affix_deck := {}
	for id: StringName in Defs.wand_affixes:
		affix_deck[id] = int(Defs.wand_affixes[id].get("weight", 1))
	bags[&"wand_affix"] = Bag.new(affix_deck, sub_seed("bag_wand_affix"))
	var mod_deck := {}
	for id: StringName in MachineData.MODIFIERS:
		mod_deck[id] = int(MachineData.MODIFIERS[id].get("weight", 1))
	bags[&"modifiers"] = Bag.new(mod_deck, sub_seed("bag_modifiers"))


func save_snapshot() -> void:
	var d := {}
	for key: StringName in SAVED:
		d[key] = get(key)
	var f := FileAccess.open(snapshot_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(JSON.from_native(d)))


## Continue a run left in a closed tab. The file is gone as soon as it is read.
func load_snapshot() -> bool:
	if not FileAccess.file_exists(snapshot_path):
		return false
	# to_native without objects: a tampered file cannot run code
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(snapshot_path))
	var d: Variant = JSON.to_native(parsed) if parsed != null else null
	delete_snapshot()
	if not d is Dictionary or not d.has(&"run_seed"):
		return false
	new_run(d[&"run_seed"])
	for key: StringName in SAVED:
		if d.has(key):
			set(key, d[key])
	resumed = true
	return true


func delete_snapshot() -> void:
	if FileAccess.file_exists(snapshot_path):
		DirAccess.remove_absolute(snapshot_path)


## A stable sub-seed: the same on every machine and every process.
func sub_seed(purpose: String, n := 0) -> int:
	var h := run_seed * 73856093 + n * 19349663
	for ch in purpose.to_utf8_buffer():
		h = (h ^ ch) * 16777619
		h &= 0x7fffffff
	h ^= h >> 15
	h = (h * 0x2c1b3c6d) & 0x7fffffff
	h ^= h >> 12
	return h & 0x7fffffff


func floor_seed() -> int:
	return sub_seed("map", depth)


func act_of(d := -1) -> int:
	var target := depth if d < 0 else d
	if target <= 2:
		return 1
	if target <= 5:
		return 2
	return 3


func take_from(p: Player) -> void:
	hp = p.hp
	max_hp = p.max_hp
	weapon_id = p.weapon_id
	armor_id = p.armor_id
	gold = p.gold
	carried = p.pack.to_array()
	equipped = p.equipped.duplicate()
	strength = p.strength
	next_uid = p.pack.next_uid
	quick = Array(p.quick)
	keys = p.keys
	statuses = {}
	for id: StringName in p.statuses.active:
		statuses[id] = {"t": p.statuses.active[id].t, "stacks": p.statuses.active[id].stacks}
	if p.get(&"xp_sys") != null:
		xp_data = p.xp_sys.to_dict()


func give_to(p: Player) -> void:
	p.hp = hp
	p.max_hp = max_hp
	p.gold = gold
	p.keys = keys
	p.statuses.active.clear()
	p.strength = strength
	p.pack.slots = 20 + strength
	p.pack.load_array(carried, next_uid)
	p.equipped = equipped.duplicate()
	p.quick.assign(quick)
	for id: StringName in statuses:
		p.statuses.add(id, statuses[id].t, statuses[id].stacks)
	if p.get(&"xp_sys") != null and not xp_data.is_empty():
		p.xp_sys.from_dict(xp_data)
