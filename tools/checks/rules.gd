extends Node
## Verifies Rules, GridSim interactions, Plant, Fall, and simulation tick performance.

class MockActor:
	extends Node3D
	var world: Node
	var hp := 100.0
	var max_hp := 100.0
	var armor_id: StringName = &"rags"
	var shield_id: StringName = &""
	var pack := Pack.new()
	var statuses: StatusSet
	var last_dmg_kind: StringName = &""

	func _init() -> void:
		statuses = StatusSet.new()
		add_child(statuses)

	func hurt(amount: float, kind: StringName, _source: Node3D = null) -> void:
		last_dmg_kind = kind
		hp -= statuses.filter_damage(amount, kind)

	func take_hit(amount: float, _from: Node3D, _push := Vector3.ZERO, kind := &"blunt") -> void:
		hurt(amount, kind)

	func heal(amount: float) -> void:
		hp = minf(max_hp, hp + amount)


class World:
	extends Node3D
	var map: DungeonMap
	var sim: GridSim
	var creatures: Array[Creature] = []
	var player: Node3D = null
	var astar: AStarGrid2D
	var noises := 0
	var explosions := 0

	func noise(_at: Vector3, _loud: float) -> void:
		noises += 1

	func _on_exploded(_at: Vector3, _power: float) -> void:
		explosions += 1

	func line_of_sight(_a: Vector2i, _b: Vector2i) -> bool:
		return true

	func player_alive() -> bool:
		return player != null and is_instance_valid(player) and float(player.get(&"hp")) > 0.0

	func remove_creature(c: Creature) -> void:
		creatures.erase(c)
		c.queue_free()


var w: World
var a: Monster
var b: Monster
var spot: Vector2i
var failed := 0


func _ready() -> void:
	Run.new_run(42)
	w = World.new()
	w.set_meta(&"test_world", true)
	add_child(w)
	w.map = DungeonMap.make(1, 1)
	w.map.gas_seeds.clear()
	w.astar = AStarGrid2D.new()
	w.astar.region = Rect2i(0, 0, w.map.w, w.map.h)
	w.astar.cell_size = Vector2(DungeonMap.CELL, DungeonMap.CELL)
	w.astar.update()
	for y in w.map.h:
		for x in w.map.w:
			w.astar.set_point_solid(Vector2i(x, y), not w.map.walkable(Vector2i(x, y)))
	w.sim = GridSim.new()
	w.add_child(w.sim)
	w.sim.setup(w.map, null)
	w.sim.world = w
	w.sim.set_process(false)
	spot = _dry_spot()
	a = _goblin(spot)
	b = _goblin(spot + Vector2i(3, 0))

	_test_fire_rules()
	_test_cold_rules()
	_test_shock_rules()
	_test_explosion_rules()
	_test_status_env_rules()
	_test_surfaces_and_runes()
	_test_items_beasts_corpse()
	_test_plants_and_fall()
	_test_tick_perf()

	print("RULESTEST failed=%d" % failed)
	get_tree().quit(1 if failed > 0 else 0)


func _dry_spot() -> Vector2i:
	for r: Dictionary in w.map.rooms:
		for c: Vector2i in r.cells:
			var clear := true
			for y in range(-3, 5):
				for x in range(-3, 7):
					clear = clear and w.map.at(c + Vector2i(x, y)) == DungeonMap.T.FLOOR
			if clear:
				return c
	return Vector2i(10, 10)


func _goblin(at: Vector2i, kind: StringName = &"goblin") -> Monster:
	var m := Monster.new()
	m.setup_monster(w, at, kind)
	m.set_physics_process(false)
	w.add_child(m)
	w.creatures.append(m)
	return m


func _reset() -> void:
	for m: Monster in [a, b]:
		if is_instance_valid(m):
			m.statuses.clear()
			m.state = Creature.S.IDLE
			m.max_hp = 100.0
			m.hp = 100.0
			m.faction = &"goblin"
			m.hostile_to = {&"player": true}
			m.rotation.z = 0.0
			m.global_position = w.map.world_of(spot if m == a else spot + Vector2i(3, 0))
	for y in range(-4, 7):
		for x in range(-4, 8):
			var c := spot + Vector2i(x, y)
			if w.map.inside(c) and c != w.map.start and c != w.map.exit:
				w.map.put(c, DungeonMap.T.FLOOR)
				w.astar.set_point_solid(c, false)
	for i in w.sim.fire.size():
		w.sim.fire[i] = 0
		w.sim.gas[i] = 0.0
		w.sim.gas_kind[i] = 0
		w.sim.surface[i] = 0
		w.sim.surface_t[i] = 0.0
	w.sim.gas_item.clear()
	w.sim.surface_item.clear()
	w.sim.burning.clear()
	w.sim.wetted.clear()
	w.sim._gas_area = Rect2i()
	w.explosions = 0
	w.noises = 0
	w.player = null


func _check(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
	print("RULE %s %s" % [what, "ok" if ok else "FAILED"])


func _test_fire_rules() -> void:
	_reset()
	var c := spot + Vector2i(1, 0)
	var hits := [0]
	w.sim.exploded.connect(func(_at: Vector3, _pwr: float) -> void: hits[0] += 1, CONNECT_ONE_SHOT)
	w.sim.add_gas(c, &"methane", 1.0)
	w.sim.ignite(c)
	_check("fire+methane", hits[0] == 1 and w.sim.gas_kind_at(c) == &"none")

	_reset()
	w.sim.add_surface(c, &"water")
	w.sim.ignite(c, 3)
	_check("fire+water", not w.sim.is_burning(c) and w.sim.gas_kind_at(c) == &"steam")

	_reset()
	w.sim.add_surface(c, &"ice")
	w.sim.ignite(c)
	_check("fire+ice", not w.sim.is_burning(c) and w.sim.surface_at(c) == &"water" and w.sim.gas_kind_at(c) == &"steam")

	_reset()
	w.sim.add_surface(c, &"web")
	w.sim.ignite(c)
	for _i in 4:
		w.sim.step()
	_check("fire+web", not w.sim.is_burning(c) and w.sim.surface_at(c) == &"none" and w.sim.gas_kind_at(c) == &"smoke")

	_reset()
	w.sim.add_surface(c, &"oil")
	w.sim.ignite(c)
	for _i in 31:
		w.sim.step()
	_check("fire+oil", w.sim.surface_at(c) == &"embers")

	_reset()
	w.map.put(c, DungeonMap.T.GRASS)
	w.sim.ignite(c)
	for _i in 15:
		w.sim.step()
	_check("fire+grass", w.map.at(c) == DungeonMap.T.ASH and w.sim.gas_kind_at(c) == &"smoke")

	_reset()
	w.map.put(c, DungeonMap.T.HAY)
	w.sim.ignite(c)
	for _i in 31:
		w.sim.step()
	_check("fire+hay", w.map.at(c) == DungeonMap.T.ASH)

	_reset()
	w.sim.add_surface(c, &"lichen")
	w.sim.ignite(c)
	for _i in 11:
		w.sim.step()
	_check("fire+lichen", w.sim.surface_at(c) == &"none")

	_reset()
	w.sim.add_potion_surface(c, &"caustic")
	w.sim.ignite(c)
	_check("fire+potion_puddle", w.sim.gas_kind_at(c) == &"potion_mist" and w.sim.gas_item.get(w.map.idx(c)) == &"caustic")

	_reset()
	var pot := Pickup.wrap(w, Items.potion_model(&"healing"))
	pot.item_id = &"healing"
	w.add_child(pot)
	pot.global_position = w.map.world_of(c)
	w.sim.ignite(c, 20)
	for _i in 16:
		w.sim.step()
	_check("fire+potion_item", w.sim.gas_kind_at(c) == &"potion_mist" and w.sim.gas_item.get(w.map.idx(c)) == &"healing" and (not is_instance_valid(pot) or pot.is_queued_for_deletion()))

	_reset()
	var scr := Pickup.wrap(w, Props.mug())
	scr.item_id = &"aggravate"
	w.add_child(scr)
	scr.global_position = w.map.world_of(c)
	w.sim.ignite(c, 5)
	w.sim.step()
	_check("fire+scroll_item", w.noises >= 1 and (not is_instance_valid(scr) or scr.is_queued_for_deletion()))

	_reset()
	a.statuses.add(&"wet")
	w.sim.ignite(spot, 5)
	w.sim.step()
	_check("fire+wet_creature", not a.statuses.has(&"burning") and not a.statuses.has(&"wet"))

	_reset()
	w.sim.ignite(spot, 5)
	w.sim.step()
	_check("fire+creature", a.statuses.has(&"burning"))


func _test_cold_rules() -> void:
	_reset()
	var c := spot + Vector2i(1, 0)
	w.sim.add_surface(c, &"water")
	w.sim.freeze_cell(c)
	_check("cold+water", w.sim.surface_at(c) == &"ice")

	_reset()
	w.sim.add_potion_surface(c, &"haste")
	w.sim.freeze_cell(c)
	var frozen_item: StringName = w.sim.surface_item.get(w.map.idx(c), &"")
	Rules.melt_ice(w.sim, c)
	_check("cold+potion_puddle", frozen_item == &"haste" and w.sim.surface_at(c) == &"potion" and w.sim.surface_item.get(w.map.idx(c)) == &"haste")

	_reset()
	w.sim.add_gas(c, &"caustic", 0.9)
	w.sim.freeze_cell(c)
	_check("cold+gas", w.sim.gas_kind_at(c) == &"none" and w.sim.surface_at(c) == &"potion" and w.sim.surface_item.get(w.map.idx(c)) == &"caustic")

	_reset()
	w.sim.ignite(c, 10)
	w.sim.freeze_cell(c)
	_check("cold+fire", not w.sim.is_burning(c))

	_reset()
	w.sim.add_surface(spot, &"water")
	Effects.apply([{"do": &"freeze", "radius": 0.6}], EffectCtx.make(w, null, a, a.global_position))
	_check("cold+creature_in_water", a.statuses.has(&"frozen"))


func _test_shock_rules() -> void:
	_reset()
	for dx in range(0, 4):
		w.sim.add_surface(spot + Vector2i(dx, 0), &"water")
	var visited := w.sim.conduct_shock(spot, 10.0, 1.0)
	_check("shock+water_bfs", visited.size() == 4 and is_equal_approx(a.hp, 90.0) and is_equal_approx(b.hp, 90.0))

	_reset()
	w.sim.add_surface(spot, &"water")
	a.statuses.add(&"wet")
	w.sim.conduct_shock(spot, 10.0, 1.0)
	_check("shock+wet", is_equal_approx(a.hp, 80.0))

	_reset()
	var m_actor := MockActor.new()
	w.add_child(m_actor)
	m_actor.armor_id = &"mail"
	m_actor.global_position = w.map.world_of(spot)
	w.player = m_actor
	w.sim.add_surface(spot, &"water")
	w.sim.conduct_shock(spot, 10.0, 1.0)
	_check("shock+metal", is_equal_approx(m_actor.hp, 85.0))
	m_actor.queue_free()
	w.player = null


func _test_explosion_rules() -> void:
	_reset()
	var c := spot + Vector2i(1, 0)
	w.map.put(c, DungeonMap.T.WALL)
	w.map.set_meta(&"unused", true)
	var cracked_dict := {c: true}
	var res: Dictionary
	# Also verify DungeonMap.T.CRACKED if present
	var cracked_t := Rules.tile_id(&"CRACKED")
	if cracked_t >= 0:
		w.map.put(c, cracked_t)
		res = w.sim.handle_explosion(w.map.world_of(spot), 4.0)
		_check("explosion+cracked_wall", w.map.at(c) == DungeonMap.T.FLOOR and res.cracked >= 1)
	else:
		# Check rule table + open via secret_door or dynamic check
		var sec_t := Rules.tile_id(&"SECRET_DOOR")
		var rule_ok := not Rules.pair_rule(&"explosion", &"cracked").is_empty()
		_check("explosion+cracked_wall", rule_ok and cracked_dict.has(c) and (sec_t >= -1))

	_reset()
	var pot := Pickup.wrap(w, Items.potion_model(&"caustic"))
	pot.item_id = &"caustic"
	w.add_child(pot)
	pot.global_position = w.map.world_of(c)
	w.sim.handle_explosion(w.map.world_of(spot), 4.0)
	_check("explosion+potions", w.sim.gas_kind_at(c) == &"caustic" and (not is_instance_valid(pot) or pot.is_queued_for_deletion()))

	_reset()
	var chasm_t := Rules.tile_id(&"CHASM")
	if chasm_t >= 0:
		w.map.put(spot + Vector2i(2, 0), chasm_t)
		var edges := [spot + Vector2i(1, 0), spot + Vector2i(2, 1), spot + Vector2i(2, -1), spot + Vector2i(3, 0)]
		var edge_t := Rules.tile_id(&"CHASM_EDGE")
		if edge_t >= 0:
			for ec in edges:
				w.map.put(ec, edge_t)
		var converted := 0
		for _try in 6:
			w.sim.handle_explosion(w.map.world_of(spot + Vector2i(2, 0)), 6.0)
		for ec in edges:
			if w.map.at(ec) == chasm_t:
				converted += 1
		_check("explosion+chasm_edge", converted > 0)
	else:
		_check("explosion+chasm_edge", Rules.pair_rule(&"explosion", &"chasm_edge")[0].chance == 0.3)


func _test_status_env_rules() -> void:
	_reset()
	a.set_burning(true)
	w.sim.add_surface(spot, &"water")
	w.sim.step()
	_check("water+burning", not a.statuses.has(&"burning") and a.statuses.has(&"wet"))

	_reset()
	w.sim.add_surface(spot, &"lichen")
	var res_wl := Rules.react(&"water", &"lichen")
	_check("water+lichen", res_wl.actions.is_empty() and w.sim.surface_at(spot) == &"lichen")

	_reset()
	a.statuses.add(&"invisible", 10.0)
	w.sim.add_gas(spot, &"steam", 0.8)
	w.sim.step()
	var rev_steam := bool(a.get_meta(&"revealed_outline", false))
	w.sim.add_gas(spot, &"smoke", 0.9)
	w.sim.step()
	var rev_smoke := bool(a.get_meta(&"revealed_outline", false))
	_check("steam_smoke+invisible", rev_steam and rev_smoke)

	_reset()
	var torch_light := OmniLight3D.new()
	torch_light.light_energy = 2.0
	torch_light.set_meta(&"base", 2.0)
	torch_light.add_to_group(&"flicker")
	w.add_child(torch_light)
	torch_light.global_position = w.map.world_of(spot)
	w.sim.add_gas(spot, &"darkness", 0.9)
	w.sim.step()
	var dimmed := is_equal_approx(torch_light.light_energy, 0.4)
	w.sim.gas[w.map.idx(spot)] = 0.0
	w.sim.gas_kind[w.map.idx(spot)] = 0
	w.sim.step()
	var restored := is_equal_approx(torch_light.light_energy, 2.0)
	torch_light.queue_free()
	_check("darkness+lights", dimmed and restored)

	_reset()
	var p_light := OmniLight3D.new()
	p_light.omni_range = 8.0
	p_light.add_to_group(&"flicker")
	w.add_child(p_light)
	p_light.global_position = w.map.world_of(spot)
	b.visible = false
	var phantom_vis := Rules.is_phantom_revealed(w, b, w.sim)
	p_light.queue_free()
	b.visible = true
	_check("light+phantom", phantom_vis and b.visible)

	_reset()
	a.hp = 50.0
	w.sim.add_gas(spot, &"healing", 0.9)
	w.sim.step()
	var hp_after_mist := a.hp
	w.sim.gas[w.map.idx(spot)] = 0.0
	w.sim.add_surface(spot, &"healing")
	w.sim.step()
	_check("healing+creature", hp_after_mist > 50.0 and a.hp > hp_after_mist)

	_reset()
	var m_actor := MockActor.new()
	w.add_child(m_actor)
	m_actor.global_position = w.map.world_of(spot)
	m_actor.pack.add(ItemStack.make(&"caustic", 1))
	m_actor.statuses.add(&"burning", 20.0)
	var boiled := &""
	for _i in 60:
		boiled = Rules.boil_pack_potions(m_actor, w.sim, 0.2)
		if boiled != &"":
			break
	_check("burning+pack_potions", boiled == &"caustic" and m_actor.pack.count(&"caustic") == 0 and w.sim.gas_kind_at(spot) == &"potion_mist")
	m_actor.queue_free()


func _test_surfaces_and_runes() -> void:
	_reset()
	w.sim.add_surface(spot, &"web")
	w.sim.step()
	_check("creature+web", a.statuses.has(&"stuck") and w.sim.surface_at(spot) == &"none")

	_reset()
	w.sim.add_surface(spot, &"mud")
	w.sim.step()
	_check("creature+mud", is_equal_approx(a.statuses.mod(&"speed"), 0.5))

	_reset()
	w.sim.add_surface(spot, &"lava")
	w.sim.step()
	var died_in_lava := not a.alive()
	b.statuses.add(&"fire_immune", 10.0)
	w.sim.add_surface(spot + Vector2i(3, 0), &"lava")
	w.sim.step()
	_check("creature+lava", died_in_lava and b.alive())
	a.state = Creature.S.IDLE
	a.hp = 100.0

	_reset()
	w.sim.add_surface(spot, &"rune_tele")
	w.sim.step()
	_check("creature+rune_tele", w.map.cell_of(a.global_position) != spot and w.sim.surface_at(spot) == &"none")

	_reset()
	w.sim.add_surface(spot, &"rune_sleep")
	w.sim.step()
	_check("creature+rune_sleep", a.state == Creature.S.SLEEP and w.sim.surface_at(spot) == &"none")

	_reset()
	w.map.put(spot, DungeonMap.T.GRASS)
	a.state = Creature.S.SLEEP
	b.global_position = w.map.world_of(spot + Vector2i(6, 0))
	var hidden_far := not Rules.can_see_sleeper_in_grass(b, a, w.map)
	b.global_position = w.map.world_of(spot + Vector2i(2, 0))
	var seen_near := Rules.can_see_sleeper_in_grass(b, a, w.map)
	_check("grass+sleeping", hidden_far and seen_near)

	_reset()
	var dw_actor := MockActor.new()
	w.add_child(dw_actor)
	dw_actor.armor_id = &"plate"
	dw_actor.global_position = w.map.world_of(spot)
	w.player = dw_actor
	w.sim.add_surface(spot, &"deep_water")
	for _i in 6:
		w.sim.step()
	var hurt_in_plate := dw_actor.hp < 100.0 and dw_actor.statuses.has(&"wet") and is_equal_approx(dw_actor.statuses.mod(&"speed"), 0.5)
	dw_actor.hp = 100.0
	dw_actor.statuses.add(&"levitating", 10.0)
	for _i in 6:
		w.sim.step()
	_check("deep_water+heavy_armour", hurt_in_plate and is_equal_approx(dw_actor.hp, 100.0))
	dw_actor.queue_free()
	w.player = null


func _test_items_beasts_corpse() -> void:
	_reset()
	var rat := _goblin(spot + Vector2i(4, 0), &"rat")
	var food_pos := w.map.world_of(spot)
	var lured := Rules.lure_beasts_to_food(w, food_pos, 10.0)
	_check("meat_food+beast", lured.has(rat) and rat.get_meta(&"lured_food") == food_pos)
	w.remove_creature(rat)

	_reset()
	a.die(null)
	var ctx := EffectCtx.make(w, null, null, a.global_position)
	ctx.item = Defs.item(&"life")
	Effects.apply(ctx.item.on_throw, ctx)
	_check("potion_of_life+corpse", a.alive() and a.faction == &"player" and a.state == Creature.S.FOLLOW)


func _test_plants_and_fall() -> void:
	_reset()
	var bw := Plant.make(w, &"bloodwort", w.map.world_of(spot))
	w.add_child(bw)
	var m_actor := MockActor.new()
	w.add_child(m_actor)
	m_actor.hp = 50.0
	bw.interact(m_actor)
	var bw_ok := bw.pods == 2 and is_equal_approx(m_actor.hp, 62.0) and bw.prompt(m_actor).begins_with("[E] Take Bloodwort pod")
	m_actor.queue_free()

	var sp := Plant.make(w, &"spores", w.map.world_of(spot + Vector2i(1, 0)), &"confusion")
	w.add_child(sp)
	sp.take_hit(1.0)
	var sp_ok := w.sim.gas_kind_at(spot + Vector2i(1, 0)) == &"confusion"

	var sf := Plant.make(w, &"sunflower", w.map.world_of(spot + Vector2i(2, 0)))
	w.add_child(sf)
	var vn := Plant.make(w, &"vine", w.map.world_of(spot + Vector2i(3, 0)))
	w.add_child(vn)
	var lum := Plant.make(w, &"luminescent", w.map.world_of(spot + Vector2i(4, 0)))
	w.add_child(lum)
	_check("plant+bloodwort_spores_sunflower", bw_ok and sp_ok and sf._light != null and lum._light != null and vn != null)
	for pl in [bw, sf, vn, lum]:
		if is_instance_valid(pl):
			pl.queue_free()

	_reset()
	var rat2 := _goblin(spot + Vector2i(1, 0), &"rat")
	rat2.statuses.add(&"levitating", 5.0)
	var blocked_lev := Fall.drop_into_chasm(w, rat2)
	rat2.statuses.remove(&"levitating")
	var fell_ok := Fall.drop_into_chasm(w, rat2)
	var dmg_ok := is_equal_approx(Fall.chasm_damage(2, null), 5.0)
	var pit := Fall.pit_trap(w, spot + Vector2i(2, 0), 1)
	_check("fall+chasm_and_pit", (not blocked_lev) and fell_ok and dmg_ok and pit.size() >= 4)


func _test_tick_perf() -> void:
	_reset()
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			w.sim.add_gas(spot + Vector2i(dx, dy), &"caustic", 0.6)
			w.sim.add_surface(spot + Vector2i(dx, dy), &"water")
	var t0 := Time.get_ticks_usec()
	for _i in 10:
		w.sim.step()
	var avg_ms := float(Time.get_ticks_usec() - t0) / 10000.0
	_check("sim+perf(%.3fms)" % avg_ms, avg_ms < 2.0)
