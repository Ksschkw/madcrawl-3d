class_name XpSystem
extends Node
## Recall, Memories and learned skills for one clone (docs/plan/14-levels-skills.md §1-4).
## Listens to Bus for XP events, levels up to MAX_LEVEL (20), manages skill ranks,
## cooldowns, passives/modifiers, active skill execution, and run save snapshots.

signal xp_gained(amount: int, source: StringName)
signal leveled_up(new_level: int)
signal skill_learned(id: StringName, rank: int)
signal points_changed(points: int)
signal skill_activated(id: StringName)
signal respec_done

const MAX_LEVEL := 20

## Threat points per monster kind (docs/plan/11-balance.md §3).
const THREAT_POINTS := {
	&"rat": 1.0, &"kobold": 1.0, &"jackal": 1.5, &"monkey": 1.0,
	&"goblin": 2.0, &"goblin_shieldbearer": 3.0, &"goblin_spearman": 2.5,
	&"goblin_archer": 2.5, &"goblin_conjurer": 4.0, &"goblin_mystic": 3.0,
	&"goblin_totem": 2.0, &"goblin_berserker": 3.0, &"goblin_engineer": 3.0,
	&"goblin_pyromaniac": 3.0, &"goblin_warchief": 8.0,
	&"spitter": 2.5, &"bloat": 1.5, &"pit_bloat": 1.5, &"mimic": 4.0,
	&"ogre": 7.0, &"ogre_cook": 8.0, &"ogre_shaman": 7.0, &"ogreling": 4.0,
	&"stalker": 4.0, &"eel": 4.0, &"pink_jelly": 5.0, &"spider": 4.0,
	&"acid_mound": 3.0, &"centipede": 3.0, &"bog_monster": 5.0,
	&"vampire_bat": 3.0, &"will_o_wisp": 3.0, &"wraith": 6.0,
	&"zombie": 6.0, &"hollow": 8.0, &"troll": 10.0, &"underworm": 10.0,
	&"sentinel": 4.0, &"golem": 14.0, &"salamander": 9.0, &"flamedancer": 9.0,
	&"phantom": 7.0, &"imp": 6.0, &"fury": 4.0, &"dragon": 30.0,
}

var xp := 0
var level := 1
var points := 0
var ranks := {}              ## skill_id (StringName) -> int
var cooldowns := {}          ## active skill_id (StringName) -> float seconds left
var unlocked_nodes := {}     ## skill_id (StringName) -> bool
var player: Node = null
var current_depth := 1
var overload_mult := 1.0
var overload_until := 0.0

var _visited_floors := {}
var _visited_rooms := {}
var _identified_items := {}
var _found_lore := {}
var _unaware_passed := {}


static func xp_to_next(lvl: int) -> int:
	return 60 + 60 * lvl


func _init() -> void:
	refresh_unlocks()


func _ready() -> void:
	if player == null and get_parent() is Player:
		player = get_parent()
	refresh_unlocks()
	_connect_bus()


func _process(delta: float) -> void:
	tick_cooldowns(delta)


func tick_cooldowns(delta: float) -> void:
	if delta <= 0.0:
		return
	for id: StringName in cooldowns.keys():
		var left := float(cooldowns[id]) - delta
		if left <= 0.0:
			cooldowns.erase(id)
		else:
			cooldowns[id] = left
	if overload_until > 0.0:
		overload_until -= delta
		if overload_until <= 0.0:
			overload_until = 0.0
			overload_mult = 1.0


func _connect_bus() -> void:
	var bus := get_node_or_null("/root/Bus")
	if bus == null:
		return
	if not bus.creature_died.is_connected(_on_creature_died):
		bus.creature_died.connect(_on_creature_died)
	if not bus.floor_entered.is_connected(_on_floor_entered):
		bus.floor_entered.connect(_on_floor_entered)
	if not bus.room_entered.is_connected(_on_room_entered):
		bus.room_entered.connect(_on_room_entered)
	if not bus.machine_solved.is_connected(_on_machine_solved):
		bus.machine_solved.connect(_on_machine_solved)
	if not bus.item_identified.is_connected(_on_item_identified):
		bus.item_identified.connect(_on_item_identified)
	if not bus.lore_found.is_connected(_on_lore_found):
		bus.lore_found.connect(_on_lore_found)


## Merges default-open skills (first 4 per branch) with Profile meta unlocks and lore fragments.
func refresh_unlocks() -> void:
	unlocked_nodes.clear()
	var profile := get_node_or_null("/root/Profile") if is_inside_tree() else null
	var saved_unlocks: Dictionary = profile.data.get("unlocks", {}) if profile else {}
	var saved_lore: Dictionary = profile.data.get("lore", {}) if profile else {}
	var randomize_run := OS.get_cmdline_user_args().is_empty() and Run.run_seed != 0
	if randomize_run:
		for branch: StringName in SkillData.BRANCHES:
			var candidates: Array[StringName] = []
			for d: Dictionary in SkillData.branch_skills(branch):
				if not bool(d.capstone):
					candidates.append(d.id)
			var srng := RandomNumberGenerator.new()
			srng.seed = hash([Run.run_seed, branch])
			for i in range(candidates.size() - 1, 0, -1):
				var j := srng.randi_range(0, i)
				var tmp: StringName = candidates[i]
				candidates[i] = candidates[j]
				candidates[j] = tmp
			for k in candidates.size():
				var sid: StringName = candidates[k]
				unlocked_nodes[sid] = (k < 4)
	for id: StringName in SkillData.ALL:
		var def: Dictionary = SkillData.ALL[id]
		var open := bool(unlocked_nodes.get(id, SkillData.starts_unlocked(id))) if randomize_run else SkillData.starts_unlocked(id)
		if not open and (saved_unlocks.get(String(id), false) or saved_unlocks.get(id, false)):
			open = true
		var frag: StringName = (def.get("unlock", {}) as Dictionary).get("fragment", &"")
		if not open and frag != &"" and (saved_lore.get(String(frag), false) or saved_lore.get(frag, false)):
			open = true
		unlocked_nodes[id] = open


func is_unlocked(id: StringName) -> bool:
	if unlocked_nodes.has(id):
		return bool(unlocked_nodes[id])
	return SkillData.starts_unlocked(id)


func unlock_node(id: StringName) -> void:
	if SkillData.ALL.has(id):
		unlocked_nodes[id] = true


func reset_run() -> void:
	xp = 0
	level = 1
	points = 0
	ranks.clear()
	cooldowns.clear()
	_visited_floors.clear()
	_visited_rooms.clear()
	_identified_items.clear()
	_found_lore.clear()
	_unaware_passed.clear()
	current_depth = 1
	overload_mult = 1.0
	overload_until = 0.0
	refresh_unlocks()
	points_changed.emit(points)


# --- XP awards ----------------------------------------------------------------------------

func award(amount: int, source: StringName = &"") -> void:
	if amount <= 0:
		return
	xp += amount
	xp_gained.emit(amount, source)
	_check_level_up()


func _check_level_up() -> void:
	while level < MAX_LEVEL:
		var need := xp_to_next(level)
		if xp < need:
			break
		xp -= need
		level += 1
		points += 1
		_apply_level_hp()
		leveled_up.emit(level)
		points_changed.emit(points)


func _apply_level_hp() -> void:
	if player == null or not is_instance_valid(player):
		return
	if player.get(&"max_hp") != null and player.get(&"hp") != null:
		player.max_hp += 6.0
		player.hp = minf(player.max_hp, player.hp + 6.0)
		if player.get(&"max_breath") != null and player.get(&"breath") != null:
			player.max_breath += 1.0
			player.breath = minf(player.max_breath, player.breath + 1.0)
		if player.has_signal(&"hp_changed"):
			player.hp_changed.emit(player.hp, player.max_hp)
		if player.has_signal(&"breath_changed"):
			player.breath_changed.emit(player.breath, player.max_breath)


func _on_creature_died(c: Creature, by: Node3D, _kind: StringName) -> void:
	if not (c is Monster):
		return
	var m := c as Monster
	if by != null and not (by is Player):
		var by_ally := by is Creature and ((by as Creature).state == Creature.S.FOLLOW or (by as Creature).faction == &"people")
		if not by_ally and not (m.grudge is Player):
			return
	var m_def: Dictionary = m._def if m.get(&"_def") is Dictionary else Defs.monster(m.kind)
	var amount := 0
	if m.kind == &"ogreking" or bool(m_def.get("boss", false)) or bool(m.get_meta(&"boss", false)):
		amount = 200
	elif bool(m_def.get("miniboss", false)) or bool(m.get_meta(&"miniboss", false)):
		amount = 90
	else:
		var threat := float(m_def.get("threat", THREAT_POINTS.get(m.kind, 2.0)))
		if bool(m_def.get("mutated", false)) or bool(m.get_meta(&"mutated", false)):
			threat *= 1.6
		amount = maxi(3, roundi(threat * 4.5))
	var rank_val: Variant = m.get_meta(&"grudge_rank", -1)
	if (rank_val is int and int(rank_val) >= 2) or (rank_val is StringName and rank_val == &"captain") or m.kind == &"goblin_warchief":
		amount += 60
	elif (rank_val is int and int(rank_val) >= 0) or (rank_val is StringName and rank_val == &"named") or m.has_meta(&"grudge_id"):
		amount += 30
	award(amount, &"kill")


func _on_floor_entered(depth: int) -> void:
	current_depth = depth
	if depth > 1 and not _visited_floors.has(depth):
		_visited_floors[depth] = true


func _on_room_entered(room_index: int, _kind: StringName) -> void:
	var key := "%d:%d" % [current_depth, room_index]
	if not _visited_rooms.has(key):
		_visited_rooms[key] = true
		award(3, &"room")


func _on_machine_solved(_machine_id: StringName, _depth: int) -> void:
	award(30, &"machine")


func _on_item_identified(id: StringName) -> void:
	if not _identified_items.has(id):
		_identified_items[id] = true
		award(10, &"identify")


func _on_lore_found(id: StringName) -> void:
	if not _found_lore.has(id):
		_found_lore[id] = true
		award(15, &"lore")
	for skill_id: StringName in SkillData.ALL:
		var frag: StringName = (SkillData.ALL[skill_id].get("unlock", {}) as Dictionary).get("fragment", &"")
		if frag == id:
			unlocked_nodes[skill_id] = true


func award_unaware_pass(creature: Node) -> bool:
	if creature == null:
		return false
	var cid := creature.get_instance_id()
	if _unaware_passed.has(cid):
		return false
	_unaware_passed[cid] = true
	award(4, &"stealth")
	return true


func award_captive_freed() -> void:
	award(25, &"captive")


# --- Skill learning & queries -------------------------------------------------------------

func rank(id: StringName) -> int:
	return int(ranks.get(id, 0))


func has_skill(id: StringName) -> bool:
	return rank(id) > 0


func branch_points(branch: StringName) -> int:
	var total := 0
	for id: StringName in ranks:
		var def := SkillData.get_skill(id)
		if def.get("branch", &"") == branch:
			total += int(ranks[id])
	return total


func total_points_spent() -> int:
	var total := 0
	for r: int in ranks.values():
		total += r
	return total


func can_learn(id: StringName) -> bool:
	var def := SkillData.get_skill(id)
	if def.is_empty() or id in SkillData.NOT_BUILT:
		return false
	if points <= 0 or not is_unlocked(id):
		return false
	if rank(id) >= int(def.ranks):
		return false
	return branch_points(def.branch) >= int(def.get("needs", 0))


func learn(id: StringName) -> bool:
	if not can_learn(id):
		return false
	points -= 1
	ranks[id] = rank(id) + 1
	_sync_passive_statuses()
	skill_learned.emit(id, ranks[id])
	points_changed.emit(points)
	return true


func respec_cost() -> int:
	return 40 * level


func respec(gold: int) -> int:
	if ranks.is_empty():
		return 0
	var cost := respec_cost()
	if gold < cost:
		return 0
	points += total_points_spent()
	ranks.clear()
	cooldowns.clear()
	overload_mult = 1.0
	overload_until = 0.0
	_sync_passive_statuses()
	respec_done.emit()
	points_changed.emit(points)
	return cost


## Additive modifier sum across all learned skills (0.0 if none).
func skill_mod(key: StringName) -> float:
	var sum := 0.0
	for id: StringName in ranks:
		sum += SkillData.mod_at_rank(id, key, int(ranks[id]))
	return sum


## Multiplier form (1.0 + skill_mod(key), clamped >= 0.0).
func skill_mult(key: StringName) -> float:
	return maxf(0.0, 1.0 + skill_mod(key))


func has_flag(flag: StringName) -> bool:
	for id: StringName in ranks:
		if flag in SkillData.flags_at_rank(id, int(ranks[id])):
			return true
	return false


func cooldown_left(id: StringName) -> float:
	return maxf(0.0, float(cooldowns.get(id, 0.0)))


func active_cooldown(id: StringName) -> float:
	var def := SkillData.get_skill(id)
	var act: Dictionary = def.get("active", {})
	if act.is_empty():
		return 0.0
	var cd: Variant = act.get("cooldown", 0.0)
	if cd is Array:
		var arr := cd as Array
		if arr.is_empty():
			return 0.0
		return float(arr[clampi(rank(id) - 1, 0, arr.size() - 1)])
	return float(cd)


func active_breath(id: StringName) -> float:
	var act: Dictionary = SkillData.get_skill(id).get("active", {})
	return float(act.get("breath", 0.0))


func activate_skill(id: StringName, actor: Node, world: Node = null) -> bool:
	var r := rank(id)
	if r <= 0 or not SkillData.is_active(id):
		return false
	if cooldown_left(id) > 0.0:
		return false
	var def := SkillData.get_skill(id)
	var act: Dictionary = def.active
	var cost := float(act.get("breath", 0.0))
	if actor != null and actor.get(&"breath") != null:
		if float(actor.breath) < cost:
			if actor.has_signal(&"said"):
				actor.said.emit("out of breath")
			return false
		actor.breath = maxf(0.0, float(actor.breath) - cost)
	cooldowns[id] = active_cooldown(id)
	_execute_active(id, r, act, actor, world)
	skill_activated.emit(id)
	return true


func _execute_active(id: StringName, r: int, act: Dictionary, actor: Node, world: Node) -> void:
	var origin := Vector3.ZERO
	var fwd := Vector3.FORWARD
	if actor is Node3D:
		var n3 := actor as Node3D
		origin = n3.global_position
		fwd = -n3.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var pos := origin
	var list: Array = (act.get("effects", []) as Array).duplicate(true)
	match id:
		&"ground_breaker":
			var rad: float = SkillData.mod_at_rank(id, &"slam_radius", r)
			for e: Dictionary in list:
				if e.has("radius"):
					e["radius"] = rad
			if world and world.get(&"sim") and world.get(&"map"):
				var c: Vector2i = world.map.cell_of(origin)
				if world.sim.has_method(&"crack_floor"):
					world.sim.crack_floor(c)
		&"vanish":
			var secs := SkillData.mod_at_rank(id, &"vanish_secs", r)
			for e: Dictionary in list:
				e["secs"] = secs
		&"flame_blast":
			pos = origin + fwd * 2.0
		&"overload":
			overload_mult = SkillData.mod_at_rank(id, &"overload_mult", r)
			overload_until = 5.0
		&"rally":
			var pct := SkillData.mod_at_rank(id, &"rally_heal", r)
			for e: Dictionary in list:
				if e.get("do") == &"heal":
					e["pct"] = pct
			_rally_allies(origin, float(act.get("radius", 10.0)), pct, actor, world)
			list = list.filter(func(e: Dictionary) -> bool: return e.get("do") == &"noise")
		&"whistle":
			if actor and actor.has_method(&"shout"):
				actor.shout()
			_summon_allies(origin, world)
	if not list.is_empty():
		var ctx := EffectCtx.make(world, actor as Node3D, actor as Node3D, pos)
		if ctx.target != null and ctx.target.get(&"statuses") == null:
			ctx.target = null
		Effects.apply(list, ctx)


func _rally_allies(origin: Vector3, radius: float, pct: float, actor: Node, world: Node) -> void:
	if world == null or world.get(&"creatures") == null:
		return
	for c: Creature in world.creatures:
		if not is_instance_valid(c) or not c.alive():
			continue
		if c.state != Creature.S.FOLLOW and c.faction != &"people":
			continue
		if c.global_position.distance_to(origin) <= radius:
			c.heal(c.max_hp * pct)
			c.statuses.add(&"strong", 8.0, 1, actor as Node3D)


func _summon_allies(origin: Vector3, world: Node) -> void:
	if world == null or world.get(&"creatures") == null:
		return
	var offset_idx := 0
	for c: Creature in world.creatures:
		if not is_instance_valid(c) or not c.alive():
			continue
		if c.state != Creature.S.FOLLOW:
			continue
		var angle := float(offset_idx) * 1.4
		c.global_position = origin + Vector3(cos(angle), 0.0, sin(angle)) * 1.4
		c.reset_physics_interpolation()
		c.forget_path()
		offset_idx += 1


## Mirrors learned passive bonuses into StatusSet when matching definitions exist in Defs.statuses.
func _sync_passive_statuses() -> void:
	if player == null or not is_instance_valid(player):
		return
	var statuses: Variant = player.get(&"statuses")
	if statuses == null or not (statuses is StatusSet):
		return
	var defs := get_node_or_null("/root/Defs") if is_inside_tree() else null
	if defs == null:
		return
	for id: StringName in SkillData.ALL:
		var st_id := StringName("skill_" + String(id))
		if not defs.statuses.has(st_id):
			continue
		var r := rank(id)
		(statuses as StatusSet).remove(st_id)
		if r > 0:
			(statuses as StatusSet).add(st_id, 999999.0, r, player as Node3D)


# --- Snapshot serialization ---------------------------------------------------------------

func to_dict() -> Dictionary:
	var saved_ranks := {}
	for id: StringName in ranks:
		saved_ranks[String(id)] = int(ranks[id])
	var saved_cds := {}
	for id: StringName in cooldowns:
		saved_cds[String(id)] = float(cooldowns[id])
	return {
		"xp": xp,
		"level": level,
		"points": points,
		"ranks": saved_ranks,
		"cooldowns": saved_cds,
		"visited_floors": _visited_floors.keys(),
		"visited_rooms": _visited_rooms.keys(),
		"identified_items": _StringName_array(_identified_items.keys()),
		"found_lore": _StringName_array(_found_lore.keys()),
	}


func from_dict(d: Dictionary) -> void:
	reset_run()
	xp = int(d.get("xp", 0))
	level = clampi(int(d.get("level", 1)), 1, MAX_LEVEL)
	points = int(d.get("points", 0))
	var r_dict: Dictionary = d.get("ranks", {})
	for k: Variant in r_dict:
		var id := StringName(String(k))
		if SkillData.ALL.has(id):
			ranks[id] = clampi(int(r_dict[k]), 0, int(SkillData.ALL[id].ranks))
	var cd_dict: Dictionary = d.get("cooldowns", {})
	for k: Variant in cd_dict:
		cooldowns[StringName(String(k))] = maxf(0.0, float(cd_dict[k]))
	for f: Variant in d.get("visited_floors", []):
		_visited_floors[int(f)] = true
	for r: Variant in d.get("visited_rooms", []):
		_visited_rooms[String(r)] = true
	for it: Variant in d.get("identified_items", []):
		_identified_items[StringName(String(it))] = true
	for lo: Variant in d.get("found_lore", []):
		_found_lore[StringName(String(lo))] = true
	_sync_passive_statuses()
	points_changed.emit(points)


static func _StringName_array(arr: Array) -> Array[String]:
	var out: Array[String] = []
	for item: Variant in arr:
		out.append(String(item))
	return out
