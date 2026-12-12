extends Node
## A tiny world: a real map and sim, two goblins, no player.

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
		return false


var w: World
var a: Monster
var b: Monster
var spot: Vector2i
var failed := 0


func _ready() -> void:
	w = World.new()
	add_child(w)
	w.map = DungeonMap.make(1, 1)
	w.map.gas_seeds.clear()
	w.sim = GridSim.new()
	w.add_child(w.sim)
	w.sim.setup(w.map, null)
	w.sim.world = w
	w.sim.set_process(false)
	spot = _dry_spot()
	a = _goblin(spot)
	b = _goblin(spot + Vector2i(2, 0))
	_run()
	_statuses()
	_new_verbs()
	_run_items()
	print("EFFECTTEST failed=%d" % failed)
	get_tree().quit(1 if failed > 0 else 0)


## An open patch of bare floor, so nothing but the verb under test happens there.
func _dry_spot() -> Vector2i:
	for r: Dictionary in w.map.rooms:
		for c: Vector2i in r.cells:
			var clear := true
			for y in range(-2, 3):
				for x in range(-2, 5):
					clear = clear and w.map.at(c + Vector2i(x, y)) == DungeonMap.T.FLOOR
			if clear:
				return c
	push_error("no open floor on this map")
	return Vector2i.ZERO


func _goblin(at: Vector2i) -> Monster:
	var m := Monster.new()
	m.setup_monster(w, at, &"goblin")
	m.set_physics_process(false)
	w.add_child(m)
	w.creatures.append(m)
	return m


func _reset() -> void:
	for m: Monster in [a, b]:
		m.statuses.clear()
		m.state = Creature.S.IDLE
		m.max_hp = 100.0
		m.hp = 100.0
		m.global_position = w.map.world_of(spot if m == a else spot + Vector2i(2, 0))
	for i in w.sim.fire.size():
		w.sim.fire[i] = 0
		w.sim.gas[i] = 0.0
		w.sim.gas_kind[i] = 0
		w.sim.surface[i] = 0
	w.sim.burning.clear()
	w.sim.wetted.clear()


func _do(e: Dictionary, target: Node3D = null) -> void:
	var ctx := EffectCtx.make(w, b, target if target else a, a.global_position)
	Effects.apply([e], ctx)


func _check(name: String, ok: bool) -> void:
	if not ok:
		failed += 1
	print("EFFECT %s %s" % [name, "ok" if ok else "FAILED"])


func _run() -> void:
	var c := spot
	_reset()
	_do({"do": &"damage", "amount": 5.0, "kind": &"cut"})
	_check("damage", a.hp == 95.0)
	a.hp = 50.0
	_do({"do": &"heal", "amount": 10.0, "pct": 0.1})
	_check("heal", a.hp == 70.0)
	_do({"do": &"status", "id": &"poisoned"})
	_check("status", a.statuses.has(&"poisoned"))
	_do({"do": &"cure", "ids": [&"poisoned"]})
	_check("cure", not a.statuses.has(&"poisoned"))
	_reset()
	_do({"do": &"ignite", "radius": 1.0})
	_check("ignite", w.sim.is_burning(c))
	_do({"do": &"douse", "radius": 1.0})
	_check("douse", not w.sim.is_burning(c) and w.sim.surface_at(c) == &"water" and a.statuses.has(&"wet"))
	_reset()
	_do({"do": &"gas", "type": &"caustic", "volume": 1.0, "radius": 1.0})
	w.sim.step()
	_check("gas", w.sim.gas_kind_at(c) == &"caustic" and a.statuses.has(&"caustic"))
	_reset()
	_do({"do": &"puddle", "type": &"oil", "radius": 1.0})
	_check("puddle", w.sim.surface_at(c) == &"oil")
	_do({"do": &"explode"})
	_check("explode", w.explosions == 1)
	_reset()
	w.sim.add_surface(c, &"water")
	_do({"do": &"freeze", "radius": 0.5})
	_check("freeze", w.sim.surface_at(c) == &"ice" and a.statuses.has(&"frozen"))
	_reset()
	w.sim.add_surface(c, &"water")
	w.sim.add_surface(c + Vector2i(1, 0), &"water")
	w.sim.add_surface(c + Vector2i(2, 0), &"water")
	_do({"do": &"shock", "amount": 4.0})
	_check("shock", a.hp == 96.0 and b.hp == 96.0)
	_reset()
	_do({"do": &"knock", "force": 9.0})
	_check("knock", a.state == Creature.S.FLYING and a.velocity.x < 0.0)
	_reset()
	_do({"do": &"pull", "force": 9.0})
	_check("pull", a.state == Creature.S.FLYING and a.velocity.x > 0.0)
	_reset()
	_do({"do": &"teleport", "mode": &"swap"})
	_check("teleport", w.map.cell_of(a.global_position) == spot + Vector2i(2, 0) and w.map.cell_of(b.global_position) == spot)
	_reset()
	var lights := w.find_children("*", "OmniLight3D", false, false).size()
	_do({"do": &"light", "radius": 4.0})
	_check("light", w.find_children("*", "OmniLight3D", false, false).size() == lights + 1)
	_do({"do": &"noise", "loud": 5.0})
	_check("noise", w.noises == 1)


func _statuses() -> void:
	_reset()
	a.set_burning(true)
	var panics := a.state == Creature.S.PANIC
	var hp := a.hp
	w.sim.step()
	_check("status:burning_hurts", panics and a.hp < hp)
	# walk it into water: the fire goes out and it is wet
	var water := _water_cell()
	if water.x >= 0:
		a.global_position = w.map.world_of(water)
		w.sim.step()
		_check("status:water_douses", not a.statuses.has(&"burning") and a.statuses.has(&"wet"))
	_reset()
	a.statuses.add(&"wet")
	a.set_burning(true)
	_check("status:wet_dries_first", not a.statuses.has(&"burning") and not a.statuses.has(&"wet"))
	_reset()
	a.statuses.add(&"hasted")
	a.statuses.add(&"focused")
	_check("status:mods", is_equal_approx(a.statuses.mod(&"speed"), 1.5) and is_equal_approx(a.statuses.mod(&"dmg_out"), 1.75))
	a.statuses.event(&"attack_landed")
	_check("status:ends_on", not a.statuses.has(&"focused"))
	for i in 61:
		a.statuses.tick()
	_check("status:expires", not a.statuses.has(&"hasted"))
	_reset()
	a.statuses.add(&"shielded")
	a.take_hit(12.0, b)
	_check("status:shield_absorbs", a.hp == 98.0 and not a.statuses.has(&"shielded"))
	_reset()
	a.hp = 1.0
	a.statuses.add(&"poisoned", 8.0, 5)
	w.sim.step()
	_check("status:poison_kills", not a.alive() and a.statuses.active.is_empty())


func _water_cell() -> Vector2i:
	for y in w.map.h:
		for x in w.map.w:
			if w.map.at(Vector2i(x, y)) == DungeonMap.T.WATER:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _new_verbs() -> void:
	_reset()
	var blink_ctx := EffectCtx.make(w, b, a, w.map.world_of(spot))
	Effects.apply([{"do": &"blink", "range": 4.0}], blink_ctx)
	_check("blink", w.map.cell_of(b.global_position) != spot + Vector2i(2, 0))

	_reset()
	var wall_c := Vector2i(-1, -1)
	for y in range(2, w.map.h - 2):
		for x in range(2, w.map.w - 2):
			var c := Vector2i(x, y)
			if w.map.at(c) == DungeonMap.T.WALL:
				wall_c = c
				break
		if wall_c.x >= 0:
			break
	if wall_c.x >= 0:
		var t_ctx := EffectCtx.make(w, null, null, w.map.world_of(wall_c))
		Effects.apply([{"do": &"tunnel", "range": 2.0}], t_ctx)
		_check("tunnel", w.map.at(wall_c) == DungeonMap.T.FLOOR)

	_reset()
	var wall_s := Vector2i(-1, -1)
	for y in range(2, w.map.h - 2):
		for x in range(2, w.map.w - 2):
			var c := Vector2i(x, y)
			if w.map.at(c) == DungeonMap.T.WALL:
				wall_s = c
				break
		if wall_s.x >= 0:
			break
	if wall_s.x >= 0:
		Effects.apply([{"do": &"shatter", "radius": 1.5}], EffectCtx.make(w, null, null, w.map.world_of(wall_s)))
		_check("shatter", w.map.at(wall_s) == DungeonMap.T.FLOOR)

	_reset()
	Effects.apply([{"do": &"vegetation", "radius": 2.0}], EffectCtx.make(w, null, null, w.map.world_of(spot)))
	var has_grass := false
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if w.map.at(spot + Vector2i(dx, dy)) == DungeonMap.T.GRASS:
				has_grass = true
	_check("vegetation", has_grass)

	_reset()
	_do({"do": &"boost_max_hp", "amount": 6.0, "full_heal": true})
	_check("boost_max_hp", a.max_hp == 106.0 and a.hp == 106.0)

	_reset()
	var dmg0 := a.damage
	_do({"do": &"boost_str", "amount": 1})
	_check("boost_str", a.damage > dmg0 and a.max_hp > 100.0)

	_reset()
	a.statuses.add(&"hasted")
	a.statuses.add(&"shielded")
	_do({"do": &"negate"})
	_check("negate", not a.statuses.has(&"hasted") and not a.statuses.has(&"shielded"))

	_reset()
	_do({"do": &"sanctify", "radius": 2.0, "secs": 15.0})
	_check("sanctify", b.statuses.has(&"sanctified") and w.has_meta(&"sanctuary_cell"))

	_reset()
	a.state = Creature.S.SLEEP
	_do({"do": &"aggravate"})
	_check("aggravate", a.state != Creature.S.SLEEP)

	_reset()
	_do({"do": &"map_reveal"})
	_check("map_reveal", w.get_meta(&"map_revealed", false))

	_reset()
	_do({"do": &"detect_magic"})
	_check("detect_magic", w.get_meta(&"detect_magic", false))

	_reset()
	var n_before := w.creatures.size()
	_do({"do": &"summon", "kind": &"spectral_blade", "count": 2, "ally": true})
	_check("summon", w.creatures.size() == n_before + 2)

	_reset()
	n_before = w.creatures.size()
	_do({"do": &"plenty"})
	_check("plenty", w.creatures.size() == n_before + 1)

	_reset()
	var old_kind := a.kind
	_do({"do": &"polymorph"})
	var poly_ok := not is_instance_valid(a) or a.is_queued_for_deletion() or not w.creatures.has(a)
	var found_new := false
	for c: Creature in w.creatures:
		if c is Monster and (c as Monster).kind != old_kind:
			found_new = true
	_check("polymorph", poly_ok and found_new)

	# enchant, identify, recharge on ItemStack
	Run.new_run(42)
	var wand := ItemStack.make(&"firebolt")
	wand.charges = 0
	var e_ctx := EffectCtx.make(w, null, null, Vector3.ZERO)
	e_ctx.stack = wand
	Effects.apply([{"do": &"enchant"}], e_ctx)
	Effects.apply([{"do": &"identify"}], e_ctx)
	Effects.apply([{"do": &"recharge"}], e_ctx)
	_check("enchant", wand.enchant == 1 and wand.known)
	_check("identify", Run.is_known(&"firebolt") and wand.runic_known)
	_check("recharge", wand.charges == WandData.max_charges(wand))


func _run_items() -> void:
	Run.new_run(77)
	var p_names := {}
	for id: StringName in Defs.ids_of(&"potion"):
		p_names[Run.appearance[id]] = true
	_check("appearances_unique", p_names.size() == Defs.ids_of(&"potion").size())
	_check("water_clear", Run.appearance[&"water"] == "clear potion" and Run.is_known(&"water") and Run.is_known(&"brew"))
	var unknown_wands := Defs.ids_of(&"wand").duplicate()
	for i in unknown_wands.size() - 1:
		Run.identify(unknown_wands[i])
	_check("identify_elimination", Run.is_known(unknown_wands[unknown_wands.size() - 1]))
	var pen := Run.strength_penalty(Defs.item(&"maul"))
	_check("strength_penalty", pen.short == 3 and is_equal_approx(pen.swing_mult, 1.24))
	Run.new_run(78)
	var w_item := ItemStack.make(&"firebolt")
	w_item.affix = &"overcharged"
	_check("display_name_unknown_wand", Run.display_name(w_item).begins_with("Overcharged ") and Run.display_name(w_item).ends_with(" wand"))
	Run.identify_stack(w_item)
	_check("display_name_known_wand", Run.display_name(w_item) == "Overcharged Wand of Firebolt")
	for sample_id: StringName in [&"enchanting", &"firebolt", &"combustion", &"ration", &"seed_bloodwort", &"shield", &"darts"]:
		var mdl := Items.model_for(&"consumable", sample_id)
		_check("model_" + String(sample_id), mdl != null)
		if mdl:
			mdl.free()
