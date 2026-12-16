class_name Rules
extends RefCounted
## Every interaction between terrain, surfaces, gases, statuses, items and actors
## (docs/plan/04-world-sim.md §13, 01-architecture.md §5).
## Resolves optional DungeonMap.T values dynamically via tile_id() so map additions
## compile cleanly in any order.

const PAIRS := {
	[&"fire", &"methane"]: [{"do": &"explode"}],
	[&"fire", &"water"]: [{"do": &"douse"}, {"do": &"gas", "type": &"steam", "volume": 0.5}],
	[&"fire", &"deep_water"]: [{"do": &"douse"}, {"do": &"gas", "type": &"steam", "volume": 0.5}],
	[&"fire", &"ice"]: [{"do": &"melt"}, {"do": &"gas", "type": &"steam", "volume": 0.3}],
	[&"fire", &"web"]: [{"do": &"burn", "fuel": 3, "spread": 0.9, "smoke": 0.15}],
	[&"fire", &"oil"]: [{"do": &"burn", "fuel": 30, "spread": 0.5, "then": &"embers"}],
	[&"fire", &"potion"]: [{"do": &"evaporate_potion"}],
	[&"fire", &"potion_item"]: [{"do": &"boil_potion", "delay": 3.0}],
	[&"fire", &"lichen"]: [{"do": &"burn", "fuel": 10, "smoke": 0.15, "then": &"none"}],
	[&"fire", &"bridge"]: [{"do": &"burn", "fuel": 40, "then": &"CHASM"}],
	[&"fire", &"barricade"]: [{"do": &"burn", "fuel": 25, "then": &"FLOOR"}],
	[&"fire", &"door"]: [{"do": &"burn", "fuel": 50, "then": &"FLOOR"}],
	[&"fire", &"wet"]: [{"do": &"cure", "ids": [&"wet"]}],
	[&"fire", &"creature"]: [{"do": &"status", "id": &"burning"}],
	[&"fire", &"scroll_item"]: [{"do": &"burn_scroll"}],
	[&"cold", &"water"]: [{"do": &"freeze_surface"}],
	[&"cold", &"deep_water"]: [{"do": &"freeze_surface"}],
	[&"cold", &"healing"]: [{"do": &"freeze_surface"}],
	[&"cold", &"potion"]: [{"do": &"freeze_surface", "keep_item": true}],
	[&"cold", &"gas_any"]: [{"do": &"condense"}],
	[&"cold", &"creature_in_water"]: [{"do": &"status", "id": &"frozen", "secs": 4.0}],
	[&"cold", &"fire"]: [{"do": &"douse"}],
	[&"shock", &"water"]: [{"do": &"conduct"}],
	[&"shock", &"deep_water"]: [{"do": &"conduct"}],
	[&"shock", &"healing"]: [{"do": &"conduct"}],
	[&"shock", &"potion"]: [{"do": &"conduct"}],
	[&"shock", &"metal_armour"]: [{"do": &"mult_damage", "mult": 1.5}],
	[&"shock", &"crystal"]: [{"do": &"light_crystal"}],
	[&"shock", &"wet"]: [{"do": &"mult_damage", "mult": 2.0}],
	[&"explosion", &"cracked"]: [{"do": &"open_wall"}],
	[&"explosion", &"secret_door"]: [{"do": &"open_secret_door"}],
	[&"explosion", &"statue"]: [{"do": &"break_statue"}],
	[&"explosion", &"creature"]: [{"do": &"knock_and_damage"}],
	[&"explosion", &"potion_item"]: [{"do": &"shatter_potion"}],
	[&"explosion", &"chasm_edge"]: [{"do": &"collapse_edge", "chance": 0.3}],
	[&"water", &"burning"]: [{"do": &"cure", "ids": [&"burning"]}, {"do": &"status", "id": &"wet"}],
	[&"water", &"lichen"]: [],
	[&"steam", &"invisible"]: [{"do": &"reveal_outline"}],
	[&"smoke", &"invisible"]: [{"do": &"reveal_outline"}],
	[&"darkness", &"light"]: [{"do": &"dim_light", "mult": 0.2}],
	[&"light", &"phantom"]: [{"do": &"reveal_phantom"}],
	[&"levitating", &"plate"]: [],
	[&"levitating", &"hazard"]: [],
	[&"levitating_end", &"chasm"]: [{"do": &"fall"}],
	[&"heavy", &"plate"]: [{"do": &"press_plate"}],
	[&"creature", &"oil"]: [{"do": &"slip"}],
	[&"creature", &"ice"]: [{"do": &"slip"}],
	[&"creature", &"web"]: [{"do": &"status", "id": &"stuck", "secs": 3.0}],
	[&"creature", &"mud"]: [{"do": &"slow", "mult": 0.5}],
	[&"creature", &"lava"]: [{"do": &"lava_kill"}],
	[&"creature", &"rune_tele"]: [{"do": &"teleport_rune"}],
	[&"grass", &"sleeping"]: [{"do": &"hide_sleeper", "range": 4.0}],
	[&"healing", &"creature"]: [{"do": &"heal"}],
	[&"burning", &"grass"]: [{"do": &"ignite"}],
	[&"burning", &"hay"]: [{"do": &"ignite"}],
	[&"burning", &"oil"]: [{"do": &"ignite"}],
	[&"burning", &"pack_potion"]: [{"do": &"boil_pack_potion", "delay": 3.0, "chance_per_sec": 0.25}],
	[&"meat", &"beast"]: [{"do": &"lure_beast", "range": 10.0}],
	[&"food", &"beast"]: [{"do": &"lure_beast", "range": 10.0}],
	[&"life", &"corpse"]: [{"do": &"raise_corpse"}],
}

const HEAVY_ARMOURS: Array[StringName] = [&"splint", &"plate"]
const BEAST_KINDS: Array[StringName] = [&"rat", &"jackal", &"spider", &"ogreling"]
const FOOD_IDS: Array[StringName] = [&"meat", &"ration", &"mango"]

static var _tile_cache := {}
static var _burn_timers := {}  ## instance_id -> float seconds burning


## Looks up a DungeonMap.T enum value by name; returns -1 if not present yet.
static func tile_id(name: StringName) -> int:
	if not _tile_cache.has(name):
		_tile_cache[name] = int(DungeonMap.T.get(String(name), -1))
	return int(_tile_cache[name])


static func is_tile(t: int, name: StringName) -> bool:
	var tid := tile_id(name)
	return tid >= 0 and t == tid


static func terrain_name(t: int) -> StringName:
	for key: String in DungeonMap.T:
		if int(DungeonMap.T[key]) == t:
			return StringName(key.to_lower())
	return &"wall"


static func pair_rule(a: StringName, b: StringName) -> Array:
	if PAIRS.has([a, b]):
		return PAIRS[[a, b]]
	if PAIRS.has([b, a]):
		return PAIRS[[b, a]]
	if a == &"cold" and SubstanceData.GAS.has(b) and b != &"none":
		return PAIRS[[&"cold", &"gas_any"]]
	if b == &"cold" and SubstanceData.GAS.has(a) and a != &"none":
		return PAIRS[[&"cold", &"gas_any"]]
	return []


## Routes a rule pair and optionally executes it against `ctx` ({sim, map, world, cell, actor, ...}).
static func react(a: StringName, b: StringName, ctx: Dictionary = {}) -> Dictionary:
	var actions := pair_rule(a, b)
	var out := {"pair": [a, b], "actions": actions, "handled": not actions.is_empty()}
	if ctx.is_empty() or actions.is_empty():
		return out
	var sim: GridSim = ctx.get("sim") as GridSim
	var cell: Vector2i = ctx.get("cell", Vector2i.ZERO)
	var actor: Node3D = ctx.get("actor") as Node3D
	var world: Node = ctx.get("world")
	for act: Dictionary in actions:
		match act.get("do", &""):
			&"explode":
				if sim:
					sim._explode(cell)
			&"douse":
				if sim:
					sim.douse(cell)
			&"gas":
				if sim:
					sim.add_gas(cell, act.type, float(act.get("volume", 0.5)))
			&"melt":
				if sim:
					melt_ice(sim, cell)
			&"evaporate_potion":
				if sim:
					evaporate_potion(sim, cell)
			&"freeze_surface":
				if sim:
					sim.freeze_cell(cell)
			&"condense":
				if sim:
					out["condensed"] = condense_gas(sim, cell)
			&"conduct":
				if sim:
					sim.conduct_shock(cell, float(ctx.get("amount", 4.0)), float(ctx.get("power", 1.0)), ctx.get("skip", []))
			&"burn_scroll":
				var node: Node3D = ctx.get("node") as Node3D
				if node and world:
					burn_scroll_node(world, node)
			&"boil_potion":
				var pnode: Node3D = ctx.get("node") as Node3D
				if sim and pnode:
					boil_potion_node(sim, pnode)
			&"reveal_outline":
				if actor:
					actor.set_meta(&"revealed_outline", true)
			&"reveal_phantom":
				if actor:
					actor.visible = true
					actor.set_meta(&"revealed", true)
			&"slip":
				if actor:
					apply_slip(actor, sim.rng if sim else null)
			&"lava_kill":
				if actor:
					apply_lava(actor)
			&"teleport_rune":
				if sim and actor:
					trigger_rune(sim, cell, actor)
			&"fall":
				if world and actor:
					Fall.drop_into_chasm(world, actor)
			&"lure_beast":
				if world:
					out["lured"] = lure_beasts_to_food(world, ctx.get("pos", Vector3.ZERO), float(act.get("range", 10.0)))
			&"raise_corpse":
				if world:
					out["raised"] = raise_corpse_with_life(world, ctx.get("pos", Vector3.ZERO), float(ctx.get("radius", 2.5)))
			&"status":
				if actor and actor.get(&"statuses") is StatusSet:
					(actor.statuses as StatusSet).add(act.id, float(act.get("secs", -1.0)))
			&"cure":
				if actor and actor.get(&"statuses") is StatusSet:
					for sid: StringName in act.get("ids", []):
						(actor.statuses as StatusSet).remove(sid)
	return out


# --- terrain / armour queries -------------------------------------------------------------

static func is_water_tile(map: DungeonMap, c: Vector2i) -> bool:
	if map == null or not map.inside(c):
		return false
	var t := map.at(c)
	return t == DungeonMap.T.WATER or is_tile(t, &"DEEP_WATER")


static func is_deep_water(map: DungeonMap, c: Vector2i, sim: GridSim = null) -> bool:
	if sim != null and sim.surface_at(c) == &"ice":
		return false
	if map != null and map.inside(c) and is_tile(map.at(c), &"DEEP_WATER"):
		return true
	return sim != null and sim.surface_at(c) == &"deep_water"


static func is_metal_armour(actor: Node3D) -> bool:
	if actor == null or not is_instance_valid(actor):
		return false
	var aid: Variant = actor.get(&"armor_id")
	if aid != null and StringName(aid) != &"" and Defs.items.has(aid):
		if bool(Defs.item(aid).get("metal", false)):
			return true
	var sid: Variant = actor.get(&"shield_id")
	if sid != null and StringName(sid) != &"" and Defs.items.has(sid):
		if bool(Defs.item(sid).get("metal", false)):
			return true
	return bool(actor.get_meta(&"metal_armour", false))


static func is_heavy_armour(actor: Node3D) -> bool:
	if actor == null or not is_instance_valid(actor):
		return false
	var aid: Variant = actor.get(&"armor_id")
	if aid != null and StringName(aid) in HEAVY_ARMOURS:
		return true
	return bool(actor.get_meta(&"heavy_armour", false))


## Extra multiplier for metal armour alone (wet x2 is applied by StatusSet.filter_damage).
static func shock_metal_mult(actor: Node3D) -> float:
	return 1.5 if is_metal_armour(actor) else 1.0


## Full shock multiplier summary (for inspection / tests).
static func shock_multiplier(actor: Node3D) -> float:
	var m := shock_metal_mult(actor)
	var st: Variant = actor.get(&"statuses") if actor else null
	if st is StatusSet and (st as StatusSet).flag(&"wet"):
		m *= 2.0
	return m


# --- cell & surface reactions -------------------------------------------------------------

static func melt_ice(sim: GridSim, c: Vector2i) -> void:
	if sim == null or sim.map == null or not sim.map.inside(c):
		return
	var i := sim.map.idx(c)
	var melted := false
	if sim.surface_at(c) == &"ice":
		var item_id: StringName = sim.surface_item.get(i, &"")
		sim.surface_item.erase(i)
		sim._set_surface(i, c, 0, 0.0)
		if item_id == &"healing":
			sim.add_surface(c, &"healing")
		elif item_id != &"":
			sim.add_potion_surface(c, item_id)
		elif not is_water_tile(sim.map, c):
			sim.add_surface(c, &"water", 30.0)
		melted = true
	if is_tile(sim.map.at(c), &"ICE"):
		sim.map.put(c, DungeonMap.T.WATER)
		sim._changed(c)
		melted = true
	if melted:
		sim.add_gas(c, &"steam", 0.3)


static func evaporate_potion(sim: GridSim, c: Vector2i) -> void:
	if sim == null or sim.map == null or not sim.map.inside(c):
		return
	var i := sim.map.idx(c)
	var on := sim.surface_at(c)
	if on != &"potion" and on != &"healing":
		return
	var item_id: StringName = sim.surface_item.get(i, &"healing" if on == &"healing" else &"brew")
	sim.surface_item.erase(i)
	sim._set_surface(i, c, 0, 0.0)
	sim.douse(c)
	if on == &"healing" and item_id == &"healing":
		sim.add_gas(c, &"healing", 0.8)
	else:
		sim.add_potion_gas(c, item_id, 0.8)


static func condense_gas(sim: GridSim, c: Vector2i) -> StringName:
	if sim == null or sim.map == null or not sim.map.inside(c):
		return &"none"
	var i := sim.map.idx(c)
	var k_name := sim.gas_kind_at(c)
	if k_name == &"none" or sim.gas[i] <= 0.05:
		return &"none"
	var item_id: StringName = sim.gas_item.get(i, &"")
	sim.gas[i] = 0.0
	sim.gas_kind[i] = 0
	sim.gas_item.erase(i)
	match k_name:
		&"steam":
			sim.add_surface(c, &"water")
			return &"water"
		&"healing":
			sim.add_surface(c, &"healing")
			return &"healing"
		&"potion_mist":
			var pid := item_id if item_id != &"" else &"brew"
			sim.add_potion_surface(c, pid)
			return pid
		&"smoke":
			return &"smoke"
		_:
			sim.add_potion_surface(c, k_name)
			return k_name


# --- actor & terrain interactions ---------------------------------------------------------

static func apply_slip(actor: Node3D, rng: RandomNumberGenerator = null) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	if actor is Creature:
		var c := actor as Creature
		if not c.alive() or c.statuses.flag(&"cannot_act"):
			return
		var roll := rng.randf() if rng else randf()
		if roll < 0.2:
			c.statuses.add(&"dazed", 0.8)
	elif actor is Player:
		var p := actor as Player
		if p.velocity.length() > 0.5:
			p.velocity.x *= 1.05
			p.velocity.z *= 1.05


static func apply_lava(actor: Node3D) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	var st: Variant = actor.get(&"statuses")
	if st is StatusSet:
		if (st as StatusSet).flag(&"levitating") or (st as StatusSet).flag(&"fire_immune"):
			return
	if actor is Creature:
		var c := actor as Creature
		if c.alive() and c.state != Creature.S.FLYING:
			c.hurt(maxf(c.hp + 99.0, 999.0), &"fire", null)
	elif actor.has_method(&"hurt"):
		actor.hurt(999.0, &"fire", null)


static func trigger_rune(sim: GridSim, c: Vector2i, actor: Node3D) -> StringName:
	if sim == null or sim.map == null or not sim.map.inside(c) or actor == null:
		return &""
	var on := sim.surface_at(c)
	if on not in [&"rune_tele", &"rune_exp", &"rune_sleep"]:
		return &""
	var i := sim.map.idx(c)
	sim._set_surface(i, c, 0, 0.0)
	match on:
		&"rune_tele":
			if not sim.map.rooms.is_empty():
				var room: Dictionary = sim.map.rooms[sim.rng.randi() % sim.map.rooms.size()]
				if not room.cells.is_empty():
					var dst: Vector2i = room.cells[sim.rng.randi() % room.cells.size()]
					actor.global_position = sim.map.world_of(dst) + Vector3.UP * 0.1
					actor.reset_physics_interpolation()
					if actor is Creature:
						(actor as Creature).forget_path()
		&"rune_exp":
			if sim.world and sim.world.has_method(&"_on_exploded"):
				sim.world._on_exploded(sim.map.world_of(c), 4.0)
			else:
				sim._explode(c)
		&"rune_sleep":
			if actor is Creature:
				(actor as Creature).state = Creature.S.SLEEP
			elif actor.get(&"statuses") is StatusSet:
				(actor.statuses as StatusSet).add(&"paralysed", 3.0)
	return on


## Handles burning potions inside an actor's pack (boils after 3 s, 25%/s chance).
static func boil_pack_potions(actor: Node3D, sim: GridSim, dt: float) -> StringName:
	if actor == null or not is_instance_valid(actor) or sim == null:
		return &""
	var st: Variant = actor.get(&"statuses")
	var aid := actor.get_instance_id()
	if not (st is StatusSet) or not (st as StatusSet).has(&"burning"):
		_burn_timers.erase(aid)
		return &""
	var pack: Variant = actor.get(&"pack")
	if not (pack is Pack):
		return &""
	var t := float(_burn_timers.get(aid, 0.0)) + dt
	_burn_timers[aid] = t
	if t < 3.0:
		return &""
	if sim.rng.randf() >= 0.25 * dt:
		return &""
	var pots: Array[ItemStack] = []
	for s: ItemStack in (pack as Pack).stacks:
		if s.def().get("cat") == &"potion":
			pots.append(s)
	if pots.is_empty():
		return &""
	var pick := pots[sim.rng.randi() % pots.size()]
	var pid := pick.id
	(pack as Pack).take(pick.uid, 1)
	var cell := sim.map.cell_of(actor.global_position)
	sim.douse(cell)  # the boil-over smothers its own flame, or the flame would eat the cloud at once
	sim.add_potion_gas(cell, pid, 0.8)
	if actor.has_signal(&"said"):
		actor.said.emit("Your %s boiled!" % Defs.item(pid).get("name", "potion"))
	return pid


# --- explosions ---------------------------------------------------------------------------

static func apply_explosion_cells(world: Node, map: DungeonMap, sim: GridSim, at: Vector3, power: float, rng: RandomNumberGenerator = null) -> Dictionary:
	var stats := {"cracked": 0, "secret_doors": 0, "statues": 0, "potions": 0, "chasms": 0}
	if map == null:
		return stats
	if rng == null:
		rng = sim.rng if sim else map.rng
	var radius := 3.4 + power * 0.65
	var center := map.cell_of(at)
	var sr := ceili(radius)
	var astar: Variant = world.get(&"astar") if world else null
	var view: Variant = sim.view if sim else (world.get(&"view") if world else null)
	var cracked_dict: Variant = map.get(&"cracked")
	var chasm_t := tile_id(&"CHASM")
	var chasm_edge_t := tile_id(&"CHASM_EDGE")

	for dy in range(-sr, sr + 1):
		for dx in range(-sr, sr + 1):
			var c := center + Vector2i(dx, dy)
			if not map.inside(c):
				continue
			if Vector2(dx, dy).length() > radius:
				continue
			var t := map.at(c)
			var is_cracked := is_tile(t, &"CRACKED") or (cracked_dict is Dictionary and (cracked_dict as Dictionary).has(c))
			if is_cracked and c.x > 1 and c.y > 1 and c.x < map.w - 2 and c.y < map.h - 2:
				map.put(c, DungeonMap.T.FLOOR)
				if cracked_dict is Dictionary:
					(cracked_dict as Dictionary).erase(c)
				_cell_opened(c, map, astar, view)
				stats.cracked += 1
				continue
			if is_tile(t, &"SECRET_DOOR"):
				map.put(c, DungeonMap.T.FLOOR)
				_cell_opened(c, map, astar, view)
				stats.secret_doors += 1
				continue
			if is_tile(t, &"STATUE"):
				map.put(c, DungeonMap.T.RUBBLE)
				_cell_opened(c, map, astar, view)
				stats.statues += 1
				continue
			if chasm_t >= 0 and c != map.start and c != map.exit and Run.depth < Run.MAX_DEPTH:
				var is_edge := is_tile(t, &"CHASM_EDGE")
				if not is_edge and chasm_edge_t < 0 and map.walkable(c) and t != chasm_t:
					for d in GridSim.DIRS:
						if map.at(c + d) == chasm_t:
							is_edge = true
							break
				if is_edge and rng.randf() < 0.3:
					map.put(c, chasm_t)
					if astar is AStarGrid2D and (astar as AStarGrid2D).is_in_boundsv(c):
						(astar as AStarGrid2D).set_point_solid(c, true)
					if view != null and view.has_method(&"cell_changed"):
						view.cell_changed(c)
					stats.chasms += 1

	if world != null and world.is_inside_tree():
		for b: Breakable in world.get_tree().get_nodes_in_group(&"breakables"):
			if is_instance_valid(b) and b.get(&"kind") == &"statue" and b.global_position.distance_to(at) <= radius:
				b.take_hit(999.0, null, (b.global_position - at).normalized() * 4.0)
				stats.statues += 1
		stats.potions += _shatter_potions_in_radius(world, at, radius)
	return stats


static func _cell_opened(c: Vector2i, map: DungeonMap, astar: Variant, view: Variant) -> void:
	if astar is AStarGrid2D and (astar as AStarGrid2D).is_in_boundsv(c):
		(astar as AStarGrid2D).set_point_solid(c, not map.walkable(c))
	if view != null and view.has_method(&"cell_changed"):
		view.cell_changed(c)


static func _shatter_potions_in_radius(world: Node, at: Vector3, radius: float) -> int:
	var count := 0
	var pickups_hit: Array[Pickup] = []
	for p: Pickup in world.get_tree().get_nodes_in_group(&"pickups"):
		if not is_instance_valid(p) or p.is_queued_for_deletion() or p.flying:
			continue
		if p.global_position.distance_to(at) <= radius:
			var pid := p.item_id if p.item_id != &"" else p.kind
			if Defs.item(pid).get("cat") == &"potion":
				p.remove_from_group(&"pickups")
				p.queue_free()
				pickups_hit.append(p)
	for p: Pickup in pickups_hit:
		var pid := p.item_id if p.item_id != &"" else p.kind
		var def := Defs.item(pid)
		var ctx := EffectCtx.make(world, null, null, p.global_position)
		ctx.item = def
		Effects.apply(def.get("on_throw", []), ctx)
		count += 1
	var loot_hit: Array[Loot] = []
	for l: Loot in world.get_tree().get_nodes_in_group(&"loot"):
		if not is_instance_valid(l) or l.is_queued_for_deletion() or l.global_position.distance_to(at) > radius:
			continue
		var def := Defs.item(l.id)
		if l.kind == &"consumable" and def.get("cat") == &"potion":
			l.remove_from_group(&"loot")
			l.queue_free()
			loot_hit.append(l)
	for l: Loot in loot_hit:
		var def := Defs.item(l.id)
		var ctx := EffectCtx.make(world, null, null, l.global_position)
		ctx.item = def
		Effects.apply(def.get("on_throw", []), ctx)
		count += 1
	return count


# --- item / light / visibility / creature interactions ------------------------------------

static func boil_potion_node(sim: GridSim, node: Node3D) -> bool:
	if sim == null or node == null or not is_instance_valid(node):
		return false
	var pid := _item_id_of(node)
	var def := Defs.item(pid)
	if def.get("cat") != &"potion":
		return false
	var cell := sim.map.cell_of(node.global_position)
	sim.douse(cell)  # the boil-over smothers its own flame, or the flame would eat the cloud at once
	sim.add_potion_gas(cell, pid, 0.8)
	node.queue_free()
	return true


static func burn_scroll_node(world: Node, node: Node3D) -> bool:
	if world == null or node == null or not is_instance_valid(node):
		return false
	var sid := _item_id_of(node)
	var def := Defs.item(sid)
	if def.get("cat") != &"scroll":
		return false
	var ctx := EffectCtx.make(world, null, null, node.global_position)
	ctx.item = def
	Effects.apply(def.get("on_burn", []), ctx)
	node.queue_free()
	return true


static func _item_id_of(node: Node3D) -> StringName:
	if node is Pickup:
		var p := node as Pickup
		return p.item_id if p.item_id != &"" else p.kind
	if node is Loot:
		return (node as Loot).id
	return &""


static func apply_darkness_to_lights(world: Node, sim: GridSim) -> void:
	if world == null or sim == null or sim.map == null or not world.is_inside_tree():
		return
	var dark_id := sim.gas_ids.find(&"darkness")
	if dark_id <= 0:
		return
	for n: Node in world.get_tree().get_nodes_in_group(&"flicker"):
		var l := n as OmniLight3D
		if l == null or not is_instance_valid(l) or not l.is_inside_tree():
			continue
		var c := sim.map.cell_of(l.global_position)
		var in_dark := sim.map.inside(c) and sim.gas_kind[sim.map.idx(c)] == dark_id and sim.gas[sim.map.idx(c)] > 0.15
		if in_dark:
			if not l.has_meta(&"orig_base"):
				l.set_meta(&"orig_base", l.get_meta(&"base", l.light_energy))
			var orig := float(l.get_meta(&"orig_base", 1.4))
			l.set_meta(&"base", orig * 0.2)
			l.light_energy = orig * 0.2
			l.set_meta(&"in_darkness", true)
		elif l.has_meta(&"in_darkness"):
			var orig := float(l.get_meta(&"orig_base", 1.4))
			l.set_meta(&"base", orig)
			l.light_energy = orig
			l.remove_meta(&"in_darkness")
			l.remove_meta(&"orig_base")


static func check_invisible_reveal(actor: Node3D, sim: GridSim, c: Vector2i) -> bool:
	if actor == null or sim == null or not sim.map.inside(c):
		return false
	var st: Variant = actor.get(&"statuses")
	if not (st is StatusSet) or not (st as StatusSet).flag(&"invisible"):
		if actor.has_meta(&"revealed_outline"):
			actor.remove_meta(&"revealed_outline")
		return false
	var g := sim.gas_kind_at(c)
	var revealed := (g == &"steam" or g == &"smoke") and sim.gas[sim.map.idx(c)] > 0.15
	if revealed:
		actor.set_meta(&"revealed_outline", true)
		actor.visible = true
	else:
		actor.remove_meta(&"revealed_outline")
	return revealed


static func can_see_sleeper_in_grass(observer: Node3D, sleeper: Node3D, map: DungeonMap) -> bool:
	if observer == null or sleeper == null or map == null:
		return true
	if sleeper is Creature and (sleeper as Creature).state == Creature.S.SLEEP:
		var c := map.cell_of(sleeper.global_position)
		if map.at(c) == DungeonMap.T.GRASS:
			var dist := Vector2(observer.global_position.x - sleeper.global_position.x, observer.global_position.z - sleeper.global_position.z).length()
			return dist <= 4.0
	return true


static func is_phantom_revealed(world: Node, phantom: Node3D, sim: GridSim = null) -> bool:
	if world == null or phantom == null or not is_instance_valid(phantom):
		return false
	var player: Variant = world.get(&"player")
	if player is Node3D and is_instance_valid(player):
		var p3 := player as Node3D
		if p3.get(&"off_hand") != null and p3.off_hand.name == "Torch":
			if p3.global_position.distance_to(phantom.global_position) <= 9.0:
				phantom.visible = true
				phantom.set_meta(&"revealed", true)
				return true
	if world.is_inside_tree():
		for n: Node in world.get_tree().get_nodes_in_group(&"flicker"):
			if n is OmniLight3D and (n as OmniLight3D).visible:
				var l := n as OmniLight3D
				if l.global_position.distance_to(phantom.global_position) <= l.omni_range:
					phantom.visible = true
					phantom.set_meta(&"revealed", true)
					return true
	if sim != null and sim.burning.size() > 0:
		for bc: Vector2i in sim.burning:
			if sim.map.world_of(bc).distance_to(phantom.global_position) <= 8.0:
				phantom.visible = true
				phantom.set_meta(&"revealed", true)
				return true
	return false


static func light_crystal(world: Node, map: DungeonMap, c: Vector2i) -> void:
	if map == null:
		return
	var pos := map.world_of(c)
	if world != null and world.is_inside_tree():
		for n: Node in world.get_tree().get_nodes_in_group(&"crystals"):
			if n is Node3D and map.cell_of((n as Node3D).global_position) == c:
				n.set_meta(&"lit", true)
				if n.has_method(&"ignite_crystal"):
					n.call(&"ignite_crystal")
	if world != null:
		var lit_map: Dictionary = world.get_meta(&"lit_crystals", {})
		lit_map[c] = true
		world.set_meta(&"lit_crystals", lit_map)
		if world.is_inside_tree() and Effects._lights < Effects.MAX_LIGHTS:
			var l := OmniLight3D.new()
			l.light_color = Color(0.45, 0.85, 1.0)
			l.omni_range = 7.0
			l.light_energy = 2.0
			l.position = pos + Vector3.UP * 1.2
			world.add_child(l)


static func lure_beasts_to_food(world: Node, food_pos: Vector3, radius := 10.0) -> Array[Creature]:
	var lured: Array[Creature] = []
	if world == null or world.get(&"creatures") == null or world.get(&"map") == null:
		return lured
	var map: DungeonMap = world.map
	var target_cell := map.cell_of(food_pos)
	for c: Creature in world.creatures:
		if not is_instance_valid(c) or not c.alive():
			continue
		var is_beast := c.faction == &"beast" or (c is Monster and (c as Monster).kind in BEAST_KINDS)
		if not is_beast:
			continue
		if Vector2(c.global_position.x - food_pos.x, c.global_position.z - food_pos.z).length() <= radius:
			c.set_meta(&"lured_food", food_pos)
			if c.state == Creature.S.SLEEP:
				c.state = Creature.S.IDLE
			if world.get(&"astar") != null:
				c.go_to(target_cell)
			lured.append(c)
	return lured


static func raise_corpse_with_life(world: Node, pos: Vector3, radius := 2.5) -> Array[Creature]:
	var raised: Array[Creature] = []
	if world == null or world.get(&"creatures") == null:
		return raised
	for c: Creature in world.creatures:
		if not is_instance_valid(c) or c.alive():
			continue
		if Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length() <= radius:
			c.state = Creature.S.FOLLOW
			c.hp = maxf(1.0, c.max_hp * 0.6)
			c.faction = &"player"
			c.hostile_to = {&"goblin": true, &"beast": true}
			c.grudge = null
			c.rotation.z = 0.0
			c.statuses.clear()
			c.set_meta(&"risen_ally", true)
			raised.append(c)
	return raised
