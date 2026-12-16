class_name Machine
extends Node
## Spawns and coordinates floor machines, reward rooms, traps and floor modifiers (05-floors-and-machines.md).

var world: Node
var modifier: StringName = &""
var floor_t := 0.0
var _sneeze_t := 12.0
var _forsaken_t := 240.0
var _shock_gates: Array[Dictionary] = []
var _fuses: Array[Dictionary] = []
var _wired := false


static func setup_floor(w: Node, rng: RandomNumberGenerator) -> Machine:
	var m := Machine.new()
	m.world = w
	w.add_child(m)
	m._build_rooms(rng)
	m._place_traps(rng)
	m._roll_modifier(rng)
	return m


func _build_rooms(rng: RandomNumberGenerator) -> void:
	var map: DungeonMap = world.map
	for i in map.rooms.size():
		var room: Dictionary = map.rooms[i]
		var spots: Array[Vector2i] = world._free_cells(room.cells, rng)
		if spots.is_empty():
			continue
		match room.kind:
			&"library":
				_build_library(spots, rng)
			&"apothecary":
				_build_apothecary(spots, rng)
			&"pedestal":
				_build_pedestal(spots, rng)
			&"captives":
				_build_captives(room, spots, rng)
			&"lore_altar":
				_build_lore_altar(room, spots, rng)
			&"blood_altar":
				_build_blood_altar(room, spots)
			&"gamble_chest":
				_build_gamble_chest(room, spots)
			&"bones":
				_build_bones(room, spots, rng)
			&"merchant":
				_build_merchant(room, spots, rng)
			&"bloodwort":
				var pl := Plant.make(world, &"bloodwort", map.world_of(room.centre))
				world.add_child(pl)
			&"secret_stash":
				for k in 2:
					if not spots.is_empty():
						world._loot_from_bag(spots.pop_back(), rng, 1)
		if i in map.key_rooms:
			var pair := map.key_rooms.find(i)
			if pair >= 0 and pair < map.vaults.size():
				_build_key_holder(room, spots, rng, map.vaults[pair])


func _build_library(spots: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	var offers: Array[Loot] = []
	for k in 3:
		if spots.is_empty():
			break
		offers.append(world._loot_from_bag(spots.pop_back(), rng, 1))
	for o in offers:
		o.altar_mates = offers.duplicate()


func _build_apothecary(spots: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	for k in 4:
		if spots.is_empty():
			break
		var cat: StringName = &"potion" if k % 2 == 0 else &"scroll"
		var ids := Defs.ids_of(cat)
		var id: StringName = ids[rng.randi() % ids.size()] if not ids.is_empty() else &"brew"
		world._loot(&"consumable", id, spots.pop_back())


func _build_pedestal(spots: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	for k in 2:
		if spots.is_empty():
			break
		var lt: Loot = world._loot_from_bag(spots.pop_back(), rng, 1)
		if lt.stack:
			lt.stack.enchant = maxi(lt.stack.enchant, 2)
			lt.stack.known = true


func _build_captives(room: Dictionary, spots: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	var center: Vector3 = world.map.world_of(room.centre)
	var cage := Cage.make(world, center)
	world.add_child(cage)
	var ally: Monster = world._monster(spots.pop_back() if not spots.is_empty() else room.centre, &"goblin")
	ally.faction = &"player"
	ally.hostile_to = {&"goblin": true, &"beast": true}
	ally.state = Creature.S.IDLE
	cage.opened.connect(func(_by: Node3D) -> void:
		if is_instance_valid(ally) and ally.alive():
			ally.state = Creature.S.FOLLOW
			ally.say(&"ally_happy" if Babble.TOPICS.has(&"ally_happy") else &"gossip", 2.0))


func _build_lore_altar(room: Dictionary, spots: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	var s1: Vector2i = spots.pop_back() if not spots.is_empty() else room.centre
	var power_loot: Loot = world._loot_from_bag(s1, rng, 2)
	var orb := LoreOrb.make(world, world.map.world_of(room.centre), power_loot)
	world.add_child(orb)


func _build_blood_altar(room: Dictionary, spots: Array[Vector2i]) -> void:
	var altar := BloodAltar.make(world, world.map.world_of(room.centre), spots.pop_back() if not spots.is_empty() else room.centre)
	world.add_child(altar)


func _build_gamble_chest(room: Dictionary, spots: Array[Vector2i]) -> void:
	var chest := GambleChest.make(world, world.map.world_of(room.centre), spots.pop_back() if not spots.is_empty() else room.centre)
	world.add_child(chest)


func _build_bones(room: Dictionary, spots: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	if not spots.is_empty():
		world._loot_from_bag(spots.pop_back(), rng, 1)
	if not spots.is_empty():
		var g := Pickup.wrap(world, Props.gold())
		world.add_child(g)
		g.global_position = world.map.world_of(spots.pop_back()) + Vector3.UP * 0.2


func _build_merchant(room: Dictionary, spots: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	var c_pos: Vector3 = world.map.world_of(room.centre)
	# Built timber-and-stone shop booth, awning beams, back wall, lanterns, counter & rug
	var decor := Node3D.new()
	decor.position = c_pos
	Look.part(decor, Look.box(Vector3(4.8, 0.05, 4.8)), Color("7c1d28"), Vector3(0, 0.025, 0))
	Look.part(decor, Look.box(Vector3(5.0, 0.03, 5.0)), Props.BRASS, Vector3(0, 0.015, 0))
	# Rear dressed-stone shop wall & timber shelves
	Look.part(decor, Look.box(Vector3(4.2, 2.75, 0.32)), Color("5c4a38"), Vector3(0, 1.38, -2.35))
	Look.part(decor, Look.box(Vector3(4.35, 0.22, 0.42)), Props.WOOD_DARK, Vector3(0, 2.75, -2.32))
	Look.part(decor, Look.box(Vector3(2.4, 0.14, 0.45)), Props.WOOD_DARK, Vector3(0, 1.55, -2.1))
	Look.part(decor, Look.box(Vector3(0.45, 0.45, 0.08)), Props.BRASS, Vector3(0, 2.25, -2.15), Vector3.ZERO, 1.3)
	# Four timber booth pillars & overhead beams
	for px: float in [-2.1, 2.1]:
		for pz: float in [-2.2, 2.0]:
			Look.part(decor, Look.box(Vector3(0.24, 2.85, 0.24)), Props.WOOD_DARK, Vector3(px, 1.42, pz))
	Look.part(decor, Look.box(Vector3(4.6, 0.22, 0.24)), Props.WOOD_DARK, Vector3(0, 2.82, 2.0))
	Look.part(decor, Look.box(Vector3(0.22, 0.22, 4.5)), Props.WOOD_DARK, Vector3(-2.1, 2.82, -0.1))
	Look.part(decor, Look.box(Vector3(0.22, 0.22, 4.5)), Props.WOOD_DARK, Vector3(2.1, 2.82, -0.1))
	Look.part(decor, Look.box(Vector3(4.4, 0.12, 1.15)), Color("6d1a24"), Vector3(0, 2.95, 1.55), Vector3(0.18, 0, 0))
	# Front counter & counter lanterns
	Look.part(decor, Look.box(Vector3(2.4, 0.92, 0.72)), Props.WOOD_DARK, Vector3(0, 0.46, -1.05))
	Look.part(decor, Look.box(Vector3(2.5, 0.08, 0.8)), Props.BRASS, Vector3(0, 0.94, -1.05))
	Look.part(decor, Look.cyl(0.18, 0.22, 0.24, 6), Color("ffbe44"), Vector3(-0.95, 1.08, -1.05), Vector3.ZERO, 2.2)
	Look.part(decor, Look.cyl(0.18, 0.22, 0.24, 6), Color("ffbe44"), Vector3(0.95, 1.08, -1.05), Vector3.ZERO, 2.2)
	Look.part(decor, Look.cyl(0.18, 0.24, 0.28, 6), Color("ffd866"), Vector3(0.0, 2.65, 2.0), Vector3.ZERO, 2.4)
	Look.bake(decor, "", 0.01)
	var shop_light := OmniLight3D.new()
	shop_light.light_color = Color("ffbf54")
	shop_light.light_energy = 2.4
	shop_light.omni_range = 10.5
	shop_light.position = Vector3(0, 2.8, 0.3)
	decor.add_child(shop_light)
	world.add_child(decor)
	if world.view:
		world.view.decor.append(decor)
		world.view.decor.append(shop_light)
	var k_pos: Vector3 = c_pos + Vector3(0, 0, -1.68)
	var keeper_cell: Vector2i = world.map.cell_of(k_pos)
	if not world.map.walkable(keeper_cell):
		keeper_cell = room.centre
		k_pos = c_pos
	var keeper: Person = world._person(keeper_cell, &"merchant", rng)
	keeper.global_position = Vector3(k_pos.x, world.map.height_at(k_pos), k_pos.z)
	keeper.home_pos = keeper.global_position
	keeper.state = Creature.S.IDLE
	keeper.say(&"gold", 2.5)
	var offsets: Array[Vector3] = [Vector3(-1.35, 0, 0.8), Vector3(0.0, 0, 1.15), Vector3(1.35, 0, 0.8)]
	for off: Vector3 in offsets:
		var pos: Vector3 = c_pos + off
		var sc: Vector2i = world.map.cell_of(pos)
		if not world.map.walkable(sc) and not spots.is_empty():
			pos = world.map.world_of(spots.pop_back())
		var stall := ShopPedestal.make(world, pos, rng)
		world.add_child(stall)
		if not spots.is_empty() and off.x < 0.0:
			world._breakable(&"crate", spots.pop_back())


## The key room is far from its vault. `vault_idx` is the vault's room index, stamped on its door.
func _build_key_holder(room: Dictionary, spots: Array[Vector2i], rng: RandomNumberGenerator, vault_idx: int) -> void:
	var kind: StringName = MachineData.KEY_HOLDERS[rng.randi() % MachineData.KEY_HOLDERS.size()]
	var centre: Vector2i = room.centre
	match kind:
		&"lever_gate":
			var pool := _cell_off(room, spots, centre)
			_soak(pool, &"water")
			var gate := _gate(vault_idx, kind, world.map.world_of(pool), true)
			var lv := Lever.make(world, world.map.world_of(pool), kind, false)
			lv.pulled.connect(func(_by: Node3D, _st: bool) -> void: _solve_gate(gate))
			world.add_child(lv)
		&"throw_plate":
			var gate := _gate(vault_idx, kind, Vector3.ZERO, false)
			var pl := PressurePlate.make(world, world.map.world_of(centre), &"altar", true)
			pl.accepts_player = false
			pl.accepts_items = true
			pl.refuse_line = "Your weight does nothing. It wants a body, or something heavy."
			pl.triggered.connect(func(_by: Node3D) -> void: _solve_gate(gate))
			world.add_child(pl)
			_heavy(_cell_off(room, spots, centre))
			_asleep(_cell_off(room, spots, centre), &"rat")
		&"captain_key":
			# floor 1 hides it in a fat rat; deeper, a captain carries it
			var boss: StringName = &"ogre" if world.depth >= 4 else (&"goblin_warchief" if world.depth >= 3 else (&"goblin_shieldbearer" if world.depth == 2 else &"rat"))
			var m: Monster = world._monster(_cell_off(room, spots, centre), boss)
			if m:
				m.holds_key = true
		&"fire_fuse":
			_build_fuse(room, spots, centre)
		&"sacrifice":
			var gate := _gate(vault_idx, kind, Vector3.ZERO, false)
			var pl := PressurePlate.make(world, world.map.world_of(centre), &"altar", true)
			pl.accepts_player = false
			pl.accepts_items = false
			pl.refuse_line = "It wants a life that is not yours."
			pl.triggered.connect(func(_by: Node3D) -> void: _solve_gate(gate))
			world.add_child(pl)
			_asleep(_cell_off(room, spots, centre), &"rat" if world.depth < 3 else &"goblin")
		&"shock_pool":
			var pool := _cell_off(room, spots, centre)
			_soak(pool, &"water")
			if not spots.is_empty():
				_soak(spots.pop_back(), &"water")
			_gate(vault_idx, kind, world.map.world_of(pool), true)
			_conduit(world.map.world_of(pool))
			var wand_cell: Vector2i = spots.pop_back() if not spots.is_empty() else pool
			var lt: Loot = world._loot(&"consumable", &"lightning", wand_cell)
			if lt and lt.stack:
				lt.stack.charges = 2


func _build_fuse(room: Dictionary, spots: Array[Vector2i], centre: Vector2i) -> void:
	var cage := Cage.make(world, world.map.world_of(centre))
	cage.blurb = "Caged key\nBurn the fuse or pick the lock."
	world.add_child(cage)
	var drop := {"done": false}
	cage.opened.connect(func(_by: Node3D) -> void:
		if drop.done:
			return
		drop.done = true
		world._loot(&"key", &"key", centre)
		if world.player:
			world.player.said.emit("The cage springs. A key drops free."))
	var fuse_cell := _far_cell(room, spots)
	var goal := _lay_fuse(fuse_cell, centre)
	world._breakable(&"oilbarrel", fuse_cell)
	_fuses.append({"done": false, "goal": goal, "cage": cage})
	_wire()


func _gate(vault_idx: int, kind: StringName, pool: Vector3, listen_shock: bool) -> Dictionary:
	var gate := {"done": false, "vault_idx": vault_idx, "kind": kind, "pool": pool, "listen_shock": listen_shock}
	if listen_shock:
		_shock_gates.append(gate)
		_wire()
	return gate


func _solve_gate(g: Dictionary) -> void:
	if bool(g.get("done", false)):
		return
	g.done = true
	_open_vault(int(g.vault_idx), g.kind)


func _open_vault(vault_idx: int, kind: StringName) -> void:
	for n in get_tree().get_nodes_in_group(&"interact"):
		if n is VaultDoor and (n as VaultDoor).vault_idx == vault_idx:
			(n as VaultDoor).unlock_from_afar()
			break
	Bus.machine_solved.emit(kind, world.depth)
	if world.player:
		world.player.said.emit("Something clanks open in the distance.")


func _on_effect(verb: StringName, ctx: EffectCtx) -> void:
	if verb != &"shock" or ctx == null:
		return
	for g in _shock_gates:
		if g.done or not bool(g.get("listen_shock", false)):
			continue
		var pool: Vector3 = g.pool
		if ctx.pos.distance_to(pool) <= 5.0:
			_solve_gate(g)


func _on_ignited(c: Vector2i) -> void:
	for f in _fuses:
		if f.done:
			continue
		var goal: Vector2i = f.goal
		if (c - goal).length_squared() <= 2:
			f.done = true
			var cage: Cage = f.cage
			if is_instance_valid(cage):
				cage.unlock(world.player if world else null)


func _wire() -> void:
	if _wired:
		return
	_wired = true
	if not Bus.effect_applied.is_connected(_on_effect):
		Bus.effect_applied.connect(_on_effect)
	if is_instance_valid(world) and is_instance_valid(world.sim) and not world.sim.ignited.is_connected(_on_ignited):
		world.sim.ignited.connect(_on_ignited)


func _exit_tree() -> void:
	if Bus.effect_applied.is_connected(_on_effect):
		Bus.effect_applied.disconnect(_on_effect)
	if is_instance_valid(world) and is_instance_valid(world.sim) and world.sim.ignited.is_connected(_on_ignited):
		world.sim.ignited.disconnect(_on_ignited)


func _soak(cell: Vector2i, kind: StringName) -> void:
	if world.sim == null:
		return
	for d: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
		var c := cell + d
		if world.map.walkable(c):
			world.sim.add_surface(c, kind, 999.0)


## Oil from the barrel toward the cage, stopping short so the dropped key is not sitting in fire.
func _lay_fuse(from: Vector2i, goal: Vector2i) -> Vector2i:
	var cur := from
	var last := from
	if world.sim == null:
		return last
	for _step in 14:
		if absi(cur.x - goal.x) + absi(cur.y - goal.y) <= 2:
			break
		if world.map.walkable(cur):
			world.sim.add_surface(cur, &"oil", 999.0)
			last = cur
		if cur.x != goal.x:
			cur.x += signi(goal.x - cur.x)
		elif cur.y != goal.y:
			cur.y += signi(goal.y - cur.y)
		else:
			break
	return last


func _cell_off(room: Dictionary, spots: Array[Vector2i], avoid: Vector2i) -> Vector2i:
	while not spots.is_empty():
		var c: Vector2i = spots.pop_back()
		if c != avoid and world.map.walkable(c):
			return c
	var centre: Vector2i = room.centre
	for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(3, 1), Vector2i(-3, -1)]:
		var c := centre + d
		if c != avoid and world.map.walkable(c):
			return c
	return centre


func _far_cell(room: Dictionary, spots: Array[Vector2i]) -> Vector2i:
	var centre: Vector2i = room.centre
	var best := centre
	var best_d := -1
	for c: Vector2i in spots:
		var dist := absi(c.x - centre.x) + absi(c.y - centre.y)
		if dist > best_d and world.map.walkable(c):
			best_d = dist
			best = c
	if best_d >= 0:
		return best
	for c in room.cells:
		var cell: Vector2i = c
		var dist := absi(cell.x - centre.x) + absi(cell.y - centre.y)
		if dist > best_d and world.map.walkable(cell):
			best_d = dist
			best = cell
	return best


func _heavy(cell: Vector2i) -> void:
	var barrel := Pickup.wrap(world, Props.barrel())
	world.add_child(barrel)
	barrel.global_position = world.map.world_of(cell) + Vector3.UP * 0.2


func _asleep(cell: Vector2i, kind: StringName) -> void:
	var m: Monster = world._monster(cell, kind)
	if m:
		m.state = Creature.S.SLEEP


func _conduit(at: Vector3) -> void:
	var post := Node3D.new()
	post.position = at
	Look.part(post, Look.cyl(0.28, 0.34, 0.24, 8), Color("4f4b46"), Vector3(0, 0.12, 0))
	Look.part(post, Look.cyl(0.08, 0.1, 1.15, 8), Color("b87333"), Vector3(0, 0.72, 0))
	Look.part(post, Look.ball(0.14), Color("5ab8ff"), Vector3(0, 1.32, 0))
	Look.outline(post, 0.012)
	var glow := OmniLight3D.new()
	glow.light_color = Color("5ab8ff")
	glow.light_energy = 1.2
	glow.omni_range = 4.5
	glow.position = Vector3(0, 1.35, 0)
	post.add_child(glow)
	var sparks := Runics.sparks(Color("5ab8ff"), 10, 0.7)
	sparks.one_shot = false
	sparks.explosiveness = 0.0
	sparks.position = Vector3(0, 1.32, 0)
	sparks.emitting = true
	post.add_child(sparks)
	world.add_child(post)


func _sign(at: Vector3, text: String) -> void:
	var lab := Label3D.new()
	lab.text = text
	lab.font_size = 48
	lab.pixel_size = 0.006
	Look.lettering(lab)
	lab.outline_size = 12
	lab.modulate = Color(0.65, 0.9, 1.0)
	lab.outline_modulate = Color(0.04, 0.05, 0.08)
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.position = at + Vector3(0, 2.2, 0)
	world.add_child(lab)


## Traps in rooms and on the ways between them. Each floor draws its own handful of kinds, so
## no two floors are trapped alike; deeper floors have more, better hidden.
func _place_traps(rng: RandomNumberGenerator) -> void:
	var map: DungeonMap = world.map
	var pool := TrapData.for_depth(map.depth)
	var kinds: Array = []
	while kinds.size() < mini(3 + map.depth, pool.size()):
		var k: StringName = pool[rng.randi() % pool.size()]
		if not kinds.has(k):
			kinds.append(k)
	var safe: Array[int] = []
	for i in map.rooms.size():
		var room: Dictionary = map.rooms[i]
		if room.role in [&"start", &"rest", &"vault"] or room.kind in [&"secret_stash", &"merchant"] or room.get("is_vault", false) or room.get("is_secret", false):
			safe.append(i)
	var spots: Array[Vector2i] = []
	for y in map.h:
		for x in map.w:
			var c := Vector2i(x, y)
			if map.at(c) != DungeonMap.T.FLOOR or safe.has(map.room_id[map.idx(c)] - 1):
				continue
			if Vector2(c - map.start).length() < 14.0 or Vector2(c - map.exit).length() < 3.0:
				continue
			spots.append(c)
	var placed: Array[Vector2i] = []
	var want := clampi(2 + map.depth * 2, 3, 16)
	var tries := 0
	while placed.size() < want and tries < 600 and not spots.is_empty():
		tries += 1
		var c: Vector2i = spots[rng.randi() % spots.size()]
		# room to step round it, and not on top of another
		var open := 0
		for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			if map.walkable(c + d):
				open += 1
		if open < 2 or placed.any(func(o: Vector2i) -> bool: return Vector2(c - o).length() < 7.0):
			continue
		var kind: StringName = kinds[placed.size() % kinds.size()]
		var hidden := map.depth >= 2 and rng.randf() < 0.3 + map.depth * 0.06
		world.add_child(Trap.make(world, map.world_of(c), kind, not hidden))
		placed.append(c)


func _roll_modifier(rng: RandomNumberGenerator) -> void:
	if world.depth < 2 or rng.randf() > 0.38:
		return
	var mods := MachineData.MODIFIERS.keys()
	modifier = mods[rng.randi() % mods.size()]
	var mdef: Dictionary = MachineData.MODIFIERS[modifier]
	if world.hud:
		world.hud.call_deferred(&"title", String(mdef.name))
		world.hud.call_deferred(&"hint", String(mdef.log), 5.0)
	match modifier:
		&"flooded":
			for room in world.map.rooms:
				for k in 4:
					var c: Vector2i = room.cells[rng.randi() % room.cells.size()]
					if world.map.walkable(c):
						world.sim.add_surface(c, &"water", 999.0)
		&"wisps":
			for i in 3:
				for room in world.map.rooms:
					if room.role != &"start" and not room.cells.is_empty():
						world._monster(room.cells[0], &"spitter")
						break
		&"dead_present":
			for room in world.map.rooms:
				if room.role not in [&"start", &"vault"] and not room.cells.is_empty():
					world.sim.add_surface(room.cells[rng.randi() % room.cells.size()], &"web", 999.0)
		&"battle":
			for room in world.map.rooms:
				if room.kind == &"hall" and not room.cells.is_empty():
					world._monster(room.cells[0], &"goblin_berserker")
					break


func _process(delta: float) -> void:
	if modifier == &"" or world == null or not world.player_alive():
		return
	floor_t += delta
	if modifier == &"sniffles":
		_sneeze_t -= delta
		if _sneeze_t <= 0.0:
			_sneeze_t = 14.0
			world.noise(world.player.global_position, 8.0)
			world.player.said.emit("*achoo!*")
	elif modifier == &"forsaken" and floor_t > _forsaken_t:
		_forsaken_t += 40.0
		world._monster(world.map.exit, &"stalker")


class LoreOrb extends Node3D:
	var world: Node
	var rival_loot: Loot
	var used := false
	var interact_reach := 2.6

	static func make(w: Node, at: Vector3, rival: Loot) -> LoreOrb:
		var o := LoreOrb.new()
		o.world = w
		o.rival_loot = rival
		o.position = at
		o.add_to_group(&"interact")
		Look.part(o, Look.ball(0.24), Color("7de8ff"), Vector3(0, 1.1, 0), Vector3.ZERO, 2.2)
		Look.part(o, Look.cyl(0.38, 0.44, 0.9, 8), Color("524a46"), Vector3(0, 0.45, 0))
		Look.bake(o, "", 0.01)
		return o

	func prompt(_p: Player) -> String:
		return "[E] Claim memory\nThe altar gear is lost."

	func interact(p: Player) -> void:
		if used:
			return
		used = true
		if is_instance_valid(rival_loot):
			rival_loot.queue_free()
		var frag := "fr_cre_%02d" % randi_range(1, 10)
		Bus.lore_found.emit(StringName(frag))
		if p.xp_sys:
			p.xp_sys.award(50, &"lore")
		p.said.emit("MEMORY FRAGMENT FOUND")
		Sfx.play(&"ui_praise")
		queue_free()


class BloodAltar extends Node3D:
	var world: Node
	var drop_cell: Vector2i
	var used := false
	var interact_reach := 2.6

	static func make(w: Node, at: Vector3, spot: Vector2i) -> BloodAltar:
		var b := BloodAltar.new()
		b.world = w
		b.drop_cell = spot
		b.position = at
		b.add_to_group(&"interact")
		Look.part(b, Look.box(Vector3(1.1, 0.95, 0.85)), Color("5c1e24"), Vector3(0, 0.47, 0))
		Look.part(b, Look.ball(0.2), Color("d42430"), Vector3(0, 1.1, 0), Vector3.ZERO, 1.6)
		Look.bake(b, "", 0.01)
		return b

	func prompt(_p: Player) -> String:
		return "Spent Blood Altar" if used else "[E] Bleed for the vault\nCosts 25% max HP"

	func interact(p: Player) -> void:
		if used:
			return
		var cost := maxf(2.0, p.max_hp * 0.25)
		if p.hp <= cost:
			p.said.emit("not enough blood")
			return
		used = true
		p.hurt(cost, &"bleed", self)
		if randf() < 0.7:
			var lt: Loot = world._loot_from_bag(drop_cell, world.rng_visual, 2)
			if lt.stack:
				lt.stack.enchant = maxi(lt.stack.enchant, 2)
				lt.stack.known = true
			p.said.emit("the altar answers in steel")
		else:
			world._monster(drop_cell, &"stalker")
			p.said.emit("the blood woke something")
		Sfx.play(&"slam")


class GambleChest extends Node3D:
	var world: Node
	var drop_cell: Vector2i
	var opened := false
	var interact_reach := 2.6

	static func make(w: Node, at: Vector3, spot: Vector2i) -> GambleChest:
		var g := GambleChest.new()
		g.world = w
		g.drop_cell = spot
		g.position = at
		g.add_to_group(&"interact")
		Look.part(g, Look.box(Vector3(1.0, 0.65, 0.7)), Props.WOOD_DARK, Vector3(0, 0.32, 0))
		Look.part(g, Look.box(Vector3(1.04, 0.14, 0.74)), Props.BRASS, Vector3(0, 0.62, 0))
		Look.bake(g, "", 0.01)
		return g

	func prompt(p: Player) -> String:
		if opened:
			return ""
		return "[E] Unlock chest (1 key)" if p.keys > 0 else "Locked Chest (needs key)"

	func interact(p: Player) -> void:
		if opened or p.keys <= 0:
			return
		opened = true
		p.keys -= 1
		if randf() < 0.15:
			world._monster(drop_cell, &"mimic")
			p.said.emit("IT WAS A MIMIC!")
		else:
			var lt: Loot = world._loot_from_bag(drop_cell, world.rng_visual, 1)
			if lt.stack:
				lt.stack.known = true
			p.said.emit("unlocked treasure")
		Sfx.play(&"unlock")
		queue_free()


class ShopPedestal extends Node3D:
	var world: Node
	var item_id: StringName
	var price := 40
	var sold := false
	var interact_reach := 2.6

	static func make(w: Node, at: Vector3, rng: RandomNumberGenerator) -> ShopPedestal:
		var sp := ShopPedestal.new()
		sp.world = w
		var ids := Defs.ids_of(&"potion") + Defs.ids_of(&"scroll") + Defs.ids_of(&"weapon")
		sp.item_id = ids[rng.randi() % ids.size()] if not ids.is_empty() else &"brew"
		sp.price = clampi(int(Defs.item(sp.item_id).get("value", 45)), 20, 140)
		sp.position = at
		sp.add_to_group(&"interact")
		Look.part(sp, Look.cyl(0.35, 0.42, 0.8, 8), Color("62564e"), Vector3(0, 0.4, 0))
		Look.part(sp, Look.cyl(0.45, 0.46, 0.1, 8), Props.BRASS, Vector3(0, 0.78, 0))
		Look.part(sp, Look.cyl(0.48, 0.48, 0.04, 8), Color("ffd864"), Vector3(0, 0.03, 0), Vector3.ZERO, 1.4)
		Look.bake(sp, "", 0.01)
		var mod := Items.model_for(&"consumable" if Defs.item(sp.item_id).cat not in [&"weapon", &"armour"] else Defs.item(sp.item_id).cat, sp.item_id)
		mod.position.y = 1.0
		sp.add_child(mod)
		return sp

	func prompt(p: Player) -> String:
		if sold:
			return ""
		var thieves := int(world.reputation.get(&"thief", 0))
		var p_cost := price * (2 if thieves > 0 else 1)
		var label := String(Defs.item(item_id).get("name", item_id))
		if p and p.gold >= p_cost:
			return "[E] Buy %s\n%dg  ·  R to steal" % [label, p_cost]
		return "[E] Steal %s\nNo coin: that is theft" % label

	func interact(p: Player) -> void:
		if sold or not p.make_room(ItemStack.make(item_id, 1)):
			return                  # no charge for what you cannot carry
		var thieves := int(world.reputation.get(&"thief", 0))
		var p_cost := price * (2 if thieves > 0 else 1)
		if p.gold < p_cost:
			steal(p)
			return
		p.gold -= p_cost
		sold = true
		var st := ItemStack.make(item_id, 1)
		st.known = true
		Run.identify_stack(st)
		p.pack.add(st)
		p.said.emit("Bought " + Run.display_name(st))
		Sfx.play(&"ui_pick")
		queue_free()

	func steal(p: Player) -> void:
		if sold or p == null:
			return
		sold = true
		var st := ItemStack.make(item_id, 1)
		st.known = true
		Run.identify_stack(st)
		p.pack.add(st)
		world.reputation[&"thief"] = int(world.reputation.get(&"thief", 0)) + 1
		var unseen := p.statuses.flag(&"invisible") or p.statuses.flag(&"darkened")
		var spotted := false
		for c in world.creatures:
			if c is Person and (c as Person).role == &"merchant" and c.alive() and c.state not in [Creature.S.SLEEP, Creature.S.STUNNED, Creature.S.DOWN, Creature.S.CAPTIVE]:
				var keeper := c as Person
				var d: float = keeper.global_position.distance_to(global_position)
				if not unseen and d < 12.0:
					spotted = true
					keeper.hostile_to[&"player"] = true
					keeper.grudge = p
					keeper.state = Creature.S.HUNT
					keeper.speed = maxf(keeper.speed, 3.8)
					keeper.damage = maxf(keeper.damage, 8.0)
					keeper.say(&"thief", 3.0)
		if spotted:
			p.said.emit("THIEF! Shopkeeper raises the alarm!")
			p._shake = maxf(p._shake, 0.65)
			p.kick_fov(7.5)
			world.hitstop(0.32)
			world.noise(global_position, 24.0)
			for off: Vector2i in [Vector2i(0, 2), Vector2i(2, 1), Vector2i(-2, 1), Vector2i(0, -2)]:
				var g_cell: Vector2i = world.map.cell_of(global_position) + off
				if world.map.walkable(g_cell):
					var guard: Creature = world._monster(g_cell, &"brass_sentry") as Creature
					if guard:
						guard.hostile_to[&"player"] = true
						guard.grudge = p
						guard.state = Creature.S.HUNT
					break
			Sfx.play(&"slam", 0.0, 1.3)
		else:
			p.said.emit("Pilfered " + Run.display_name(st) + " unseen!")
			p._shake = maxf(p._shake, 0.25)
			world.hitstop(0.14)
			Sfx.play(&"ui_pick", -2.0, 1.3)
		queue_free()
