class_name SpecialRoom
extends Node3D
## A room with a story: NetHack's zoo, beehive, anthole, morgue, leprechaun hall, cockatrice
## nest, barracks, court, temple and swamp, and Brogue-style prize rooms that turn on whoever
## takes the prize. It furnishes itself, fills itself, speaks when you walk in, and springs.

const ALL := {
	# kind: [first floor, what is said on the way in]
	&"zoo": [2, "You enter a zoo! Something stirs in its sleep."],
	&"beehive": [2, "You hear a low buzzing. A beehive!"],
	&"anthole": [3, "The ground is crawling. An anthole!"],
	&"morgue": [3, "It smells of old graves. You have found the morgue."],
	&"leprechaun_hall": [3, "You hear coins being counted, very quickly."],
	&"cockatrice_nest": [5, "Stone people stand about, mid-scream. A nest!"],
	&"barracks": [2, "Snoring. A great deal of snoring."],
	&"court": [4, "You have walked into a royal court."],
	&"temple": [2, "A hush. An altar waits."],
	&"swamp": [3, "Your boots sink. The water is moving."],
	&"ambush": [1, "It is very quiet in here. Too quiet."],
	&"prize_gas": [2, "Something precious sits alone on a pedestal."],
	&"prize_flame": [3, "Something precious, ringed by scorched stone."],
	&"prize_guardians": [4, "Something precious, and statues that face it."],
	&"prize_flood": [2, "Something precious. The floor is damp."],
	# rooms of this game's own: each has a danger to read, a trap to spring and a reason to stay
	&"gauntlet": [2, "Every tile here is scratched with a number. Someone counted their steps."],
	&"powder_store": [3, "Barrels stacked to the roof. The air tastes of sulphur."],
	&"web_hollow": [1, "Silk hangs in sheets. Something here keeps a larder."],
	&"rockfall": [2, "Cracks run across the ceiling. Dust sifts down as you breathe."],
	&"glowcap_grotto": [3, "Pale mushrooms glow in rings. The air is thick with spores."],
	&"alchemist": [4, "Glass crunches underfoot. Something on the bench is still bubbling."],
}
const STONE := Color("5e544e")

var world: Node
var kind: StringName
var room_index := -1
var centre := Vector3.ZERO
var spots: Array[Vector2i] = []
var rng := RandomNumberGenerator.new()
var _entered := false
var _t := 0.0
var _prize: Node3D
var _had_prize := false
var _waves := 0
var _wave: Array[Monster] = []


## Picks which rooms of this floor get a story, before anything is spawned in them.
static func assign(map: DungeonMap, depth: int, the_rng: RandomNumberGenerator) -> void:
	var kinds: Array = ALL.keys().filter(func(k: StringName) -> bool: return depth >= int(ALL[k][0]))
	var rooms: Array[int] = []
	for i in map.rooms.size():
		var r: Dictionary = map.rooms[i]
		if r.role in [&"start", &"rest", &"vault", &"stairs", &"hall"] or r.centerpiece or r.get("is_secret", false) or r.get("is_vault", false):
			continue
		if r.kind in [&"merchant", &"shrine", &"library", &"apothecary", &"pedestal", &"captives", &"lore_altar", &"blood_altar", &"gamble_chest", &"secret_stash", &"chasm", &"catwalk", &"exit"]:
			continue
		rooms.append(i)
	var want := 2 if depth <= 2 else (3 if depth <= 5 else 4)
	while want > 0 and not rooms.is_empty() and not kinds.is_empty():
		var room: int = rooms[the_rng.randi() % rooms.size()]
		var pick: StringName = kinds[the_rng.randi() % kinds.size()]
		rooms.erase(room)
		kinds.erase(pick)
		map.rooms[room]["special"] = pick
		want -= 1


static func make(w: Node, index: int, free: Array[Vector2i], the_rng: RandomNumberGenerator) -> SpecialRoom:
	var s := SpecialRoom.new()
	s.world = w
	s.room_index = index
	s.kind = w.map.rooms[index].special
	s.spots = free
	s.rng.seed = the_rng.randi()
	s.centre = w.map.world_of(w.map.rooms[index].centre)
	w.add_child(s)
	s._fill()
	return s


func _spot() -> Vector2i:
	return spots.pop_back() if not spots.is_empty() else world.map.rooms[room_index].centre


func _at(c: Vector2i) -> Vector3:
	return world.map.world_of(c)


func _spawn(who: StringName, asleep := true) -> Monster:
	var m: Monster = world._monster(_spot(), who)
	if m and asleep:
		m.state = Creature.S.SLEEP
	return m


func _gold(amount: int) -> void:
	var g := Pickup.wrap(world, Props.gold())
	g.purse = amount
	world.add_child(g)
	g.global_position = _at(_spot()) + Vector3.UP * 0.2


func _decor(at: Vector3, build: Callable) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = rng.randf() * TAU
	build.call(n)
	Look.bake(n, "", 0.01)
	world.add_child(n)
	if world.view:
		world.view.decor.append(n)
	return n


func _fill() -> void:
	match kind:
		&"zoo":
			var pool: Array = [&"rat", &"jackal", &"monkey", &"bat", &"goblin"]
			for i in mini(11, spots.size()):
				_spawn(pool[rng.randi() % pool.size()])
				if i % 2 == 0:
					_gold(rng.randi_range(4, 12))
			for i in 4:
				_decor(_at(_spot()), _bones)
		&"beehive":
			for i in 7:
				_spawn(&"killer_bee", false)
			for i in 6:
				_decor(_at(_spot()), _comb)
			for i in 2:
				world._loot(&"consumable", &"brew", _spot())      # royal jelly
		&"anthole":
			for i in 9:
				_spawn(&"soldier_ant", i % 3 != 0)
			for i in 5:
				_decor(_at(_spot()), _mound)
			world._loot_from_bag(_spot(), rng, 1)
		&"morgue":
			for i in 6:
				_spawn(&"skeleton" if i % 2 == 0 else &"drowned_zombie")
			for i in 7:
				_decor(_at(_spot()), _grave)
			for i in 2:
				world._loot_from_bag(_spot(), rng, 1)
		&"leprechaun_hall":
			for i in 5:
				_spawn(&"leprechaun", false)
			for i in 7:
				_gold(rng.randi_range(10, 22))
			for i in 4:
				var pot := GoldPot.new()
				pot.world = world
				pot.purse = rng.randi_range(18, 34)
				pot.position = _at(_spot())
				world.add_child(pot)
				if world.view:
					world.view.decor.append(pot)
		&"cockatrice_nest":
			for i in 2:
				_spawn(&"cockatrice")
			_decor(centre, _nest)
			for i in 3:
				# someone who got here first, and what they were carrying
				_decor(_at(_spot()), _guardian).remove_meta(&"guardian")
				world._loot_from_bag(_spot(), rng, 1)
		&"barracks":
			for i in 6:
				_spawn([&"goblin", &"goblin_archer", &"goblin_shieldbearer"][i % 3])
				_decor(_at(_spot()), _bedroll)
			_decor(_at(_spot()), _rack)
			world._loot_from_bag(_spot(), rng, 1)
		&"court":
			_decor(centre + Vector3(0, 0, -1.2), _throne)
			var throne := Throne.new()
			throne.world = world
			throne.position = centre + Vector3(0, 0, -1.2)
			world.add_child(throne)
			_spawn(&"goblin_warchief")
			for i in 4:
				_spawn(&"goblin" if i % 2 == 0 else &"ogreling")
			for i in 3:
				_gold(rng.randi_range(8, 20))
		&"temple":
			_decor(centre, _altar)
			var shrine := Offering.new()
			shrine.world = world
			shrine.position = centre
			world.add_child(shrine)
			for i in 4:
				_decor(_at(_spot()), _candles)
		&"swamp":
			for i in spots.size():
				if i % 3 == 0 and world.sim:
					world.sim.add_surface(spots[i], &"water", 9999.0)
			for i in 2:
				_spawn(&"bog_monster")
			for i in 3:
				_spawn(&"spitter")
			world._loot_from_bag(_spot(), rng, 1)
		&"ambush":
			_prize_on_pedestal(1)
			_decor(centre + Vector3(1.6, 0, 1.0), _bones)
		&"gauntlet":
			_fill_gauntlet()
		&"powder_store":
			for i in mini(7, spots.size() - 4):
				world._breakable(&"oilbarrel", _spot())
			for i in 3:
				_decor(_at(_spot()), _crates)
			_spawn(&"goblin_engineer")
			_spawn(&"goblin_pyromaniac")
			if world.depth >= 4:
				_spawn(&"goblin_pyromaniac")
			for i in 2:
				world._loot(&"consumable", &"firebomb", _spot()).stack = ItemStack.make(&"firebomb", rng.randi_range(2, 3))
			_gold(rng.randi_range(15, 30))
		&"web_hollow":
			for i in mini(6, spots.size() / 3):
				world.add_child(Trap.make(world, _at(_spot()), &"web", rng.randf() < 0.5))
			for i in 2 + mini(2, world.depth / 2):
				_spawn(&"cave_spider", i % 2 == 0)
			for i in 3:
				# what the spiders caught, still wrapped, and what it was carrying
				var at := _spot()
				_decor(_at(at), _cocoon)
				if i < 2:
					world._loot_from_bag(at, rng, 0)
				else:
					_gold(rng.randi_range(8, 18))
		&"rockfall":
			for i in mini(5, spots.size() / 3):
				world.add_child(Trap.make(world, _at(_spot()), &"falling_rock", false))
			for i in 5:
				_decor(_at(_spot()), _rubble)
			_decor(_at(_spot()), _minecart)
			var miner := _spot()
			_decor(_at(miner), _bones)
			world._loot_from_bag(miner, rng, 1)
			for i in 4:
				_gold(rng.randi_range(6, 14))
			_spawn(&"centipede" if world.depth >= 3 else &"rat", false)
		&"glowcap_grotto":
			for i in 7:
				_decor(_at(_spot()), _glowcaps)
			for i in 2:
				world.add_child(Trap.make(world, _at(_spot()), &"gas_confusion", false))
			for i in 2:
				_spawn(&"bloat" if i == 0 else &"spitter", false)
			for i in 3:
				world._loot(&"consumable", &"mushroom", _spot())
			world._loot_from_bag(_spot(), rng, 1)
		&"alchemist":
			_decor(centre + Vector3(0, 0, -1.4), _bench)
			var pot := Cauldron.new()
			pot.world = world
			pot.position = centre + Vector3(0, 0, 0.6)
			world.add_child(pot)
			if world.view:
				world.view.decor.append(pot)
			for i in 2:
				world.add_child(Trap.make(world, _at(_spot()), &"gas_poison" if i == 0 else &"gas_confusion", false))
			for i in 4:
				_decor(_at(_spot()), _glass)
			for i in 2:
				world._loot(&"consumable", &"brew", _spot())
			_spawn(&"acid_mound", false)
			_spawn(&"goblin_mystic")
		_:
			_prize_on_pedestal(2)
			if kind == &"prize_guardians":
				for i in 4:
					var a := TAU * i / 4.0 + PI * 0.25
					_decor(centre + Vector3(cos(a), 0, sin(a)) * 2.6, _guardian).rotation.y = atan2(-cos(a), -sin(a))
			elif kind == &"prize_flame":
				_decor(centre, _scorch)


## A walk across a floor of traps to a chest of good things on the far side. Some traps show, some
## do not, and the one who tried before you lies where theirs went off.
func _fill_gauntlet() -> void:
	var map: DungeonMap = world.map
	var pool: Array = [&"dart", &"arrow", &"net", &"squeaky_board"]
	if world.depth >= 2:
		pool.append(&"bear_trap")
	if world.depth >= 3:
		pool.append_array([&"gas_confusion", &"flamethrower"])
	var far := _spot()
	for c: Vector2i in spots:
		if Vector2(c - map.rooms[room_index].centre).length() > Vector2(far - map.rooms[room_index].centre).length():
			far = c
	spots.erase(far)
	var at := _at(far)
	_decor(at, _pedestal)
	var loot: Loot = world._loot_from_bag(far, rng, 1)
	loot.global_position = at + Vector3.UP * 1.05
	var laid := 0
	for c: Vector2i in spots.duplicate():
		if laid >= mini(9, spots.size() / 2):
			break
		if (c.x + c.y) % 2 != 0 or c.distance_to(far) < 1.5:
			continue
		spots.erase(c)
		world.add_child(Trap.make(world, _at(c), pool[rng.randi() % pool.size()], rng.randf() < 0.55))
		laid += 1
	var fallen := _spot()
	_decor(_at(fallen), _bones)
	_gold(rng.randi_range(10, 20))


func _prize_on_pedestal(rarity: int) -> void:
	_decor(centre, _pedestal)
	var loot: Loot = world._loot_from_bag(world.map.cell_of(centre), rng, rarity)
	loot.global_position = centre + Vector3.UP * 1.05
	if loot.stack:
		loot.stack.enchant = maxi(loot.stack.enchant, 1)
	_prize = loot
	_had_prize = true


func _process(delta: float) -> void:
	_t += delta
	if _t < 0.25 or world == null or not world.player_alive():
		return
	_t = 0.0
	var map: DungeonMap = world.map
	var here := map.cell_of(world.player.global_position)
	if not _entered and map.inside(here) and map.room_id[map.idx(here)] == room_index + 1:
		_entered = true
		world.player.said.emit(String(ALL[kind][1]))
	if _had_prize and (not is_instance_valid(_prize) or _moved_off(_prize)):
		_had_prize = false
		# only your own hand on the prize: not a blast, a thief or a settling from across the floor
		var d: Vector3 = world.player.global_position - centre
		if _entered and Vector2(d.x, d.z).length() < 5.0:
			_spring()
	if _waves > 0 and _waves < 100:
		_wave = _wave.filter(func(m: Variant) -> bool: return is_instance_valid(m) and m.alive())
		if _wave.is_empty():
			if _waves < 2:
				_next_wave()
			else:
				_waves = 100
				world.player.said.emit("The room falls still. Something gleams.")
				world._loot_from_bag(map.cell_of(centre + Vector3(0, 0, 1.5)), rng, 2)
				Sfx.play(&"ui_praise")


## Sideways only: loot bobs and settles up and down on its own.
func _moved_off(prize: Node3D) -> bool:
	var d := prize.global_position - centre
	return Vector2(d.x, d.z).length() > 0.6


## The prize was taken: the room has something to say about it.
func _spring() -> void:
	var map: DungeonMap = world.map
	Sfx.play(&"slam", 0.0, 0.8)
	var ctx := EffectCtx.make(world, self, null, centre)
	match kind:
		&"ambush":
			if _waves == 0:
				_next_wave()
		&"prize_gas":
			world.player.said.emit("The pedestal sighs out a foul gas!")
			Effects.apply([{"do": &"gas", "type": &"confusion", "radius": 3.5, "volume": 1.0}, {"do": &"gas", "type": &"caustic", "radius": 2.0, "volume": 0.6}], ctx)
		&"prize_flame":
			world.player.said.emit("The floor bursts into flame!")
			for i in 8:
				var c := map.cell_of(centre + Vector3(cos(i * PI * 0.25), 0, sin(i * PI * 0.25)) * 2.2)
				if world.sim and map.walkable(c):
					world.sim.ignite(c, 3)
		&"prize_flood":
			world.player.said.emit("Water roars up through the floor!")
			Effects.apply([{"do": &"puddle", "type": &"water", "radius": 6.0, "secs": 120.0}], ctx)
			for i in 3:
				var m: Monster = world._monster(map.cell_of(centre + Vector3(2.5 - i * 2.5, 0, -2.0)), &"drowned_zombie")
				m.state = Creature.S.HUNT
		&"prize_guardians":
			world.player.said.emit("The statues turn their heads.")
			for n in world.get_children():
				if n is Node3D and n.has_meta(&"guardian"):
					var c := map.cell_of(n.position)
					var m: Monster = world._monster(c if map.walkable(c) else map.cell_of(centre), &"brass_sentry" if world.depth >= 5 else &"skeleton")
					m.state = Creature.S.HUNT
					n.queue_free()
					if world.view:
						world.view.decor.erase(n)
	world.noise(centre, 20.0)


## Monsters claw up out of the floor round the player, two waves of them.
func _next_wave() -> void:
	if world == null or not world.player_alive():
		return
	_waves += 1
	var map: DungeonMap = world.map
	var pool: Array = [[&"rat", &"rat", &"jackal"], [&"goblin", &"goblin_archer", &"skeleton"], [&"skeleton", &"ogreling", &"goblin_berserker"]]
	var tier: Array = pool[clampi((world.depth - 1) / 2, 0, 2)]
	var origin := map.cell_of(world.player.global_position)
	var made := 0
	var count := 3 + mini(3, world.depth / 2) + _waves - 1
	for tries in 60:
		if made >= count:
			break
		var a := rng.randf() * TAU
		var c := origin + Vector2i(Vector2(cos(a), sin(a)) * rng.randf_range(3.0, 6.0))
		if not map.inside(c) or not map.walkable(c) or not world.line_of_sight(c, origin):
			continue
		var m: Monster = world._monster(c, tier[made % tier.size()])
		m.state = Creature.S.HUNT
		m.grudge = world.player
		_wave.append(m)
		made += 1
		Effects.apply([{"do": &"light", "radius": 3.0, "secs": 0.5, "color": Color("b060ff")}], EffectCtx.make(world, self, null, map.world_of(c)))
	Sfx.play(&"rumble", 0.0, 1.2)
	world.player.said.emit("They come up through the floor!" if _waves == 1 else "More of them!")
	if _had_prize and _waves == 1:
		# the prize waits till the room is quiet
		pass


# --- furniture --------------------------------------------------------------------------

func _crates(n: Node3D) -> void:
	var wood := Color("6b4a2a")
	for i in 3:
		var h := 0.45 if i < 2 else 0.38
		var p := Vector3(-0.28 + i * 0.56, h * 0.5, 0) if i < 2 else Vector3(0, 0.45 + h * 0.5, 0)
		Look.part(n, Look.box(Vector3(h + 0.05, h, h + 0.05)), wood if i != 1 else wood.lightened(0.1), p, Vector3(0, rng.randf_range(-0.2, 0.2), 0))
		Look.part(n, Look.box(Vector3(h + 0.07, 0.05, h + 0.07)), wood.darkened(0.35), p + Vector3(0, h * 0.25, 0))
	n.add_child(Props.solid(0.6, 0.9))


func _cocoon(n: Node3D) -> void:
	var silk := Color("e8e2d2")
	Look.part(n, Look.ball(0.32, 0.95), silk, Vector3(0, 0.36, 0), Vector3(0.3, 0, 0.9))
	for i in 4:
		Look.part(n, Look.cyl(0.33, 0.33, 0.03, 10), silk.darkened(0.15), Vector3(-0.25 + i * 0.17, 0.36, 0), Vector3(0, 0, PI * 0.5 + 0.9))
	for i in 3:
		Look.part(n, Look.box(Vector3(0.01, 1.6, 0.01)), silk, Vector3(rng.randf_range(-0.3, 0.3), 1.2, rng.randf_range(-0.3, 0.3)))


func _rubble(n: Node3D) -> void:
	for i in 6:
		var r := rng.randf_range(0.12, 0.3)
		Look.part(n, Look.ball(r, r * 1.3), STONE.lightened(rng.randf_range(-0.1, 0.1)), Vector3(rng.randf_range(-0.45, 0.45), r * 0.5, rng.randf_range(-0.45, 0.45)), Vector3(rng.randf(), rng.randf(), 0))
	Look.part(n, Look.box(Vector3(1.1, 0.06, 0.12)), Color("5a3e24"), Vector3(0, 0.3, 0.1), Vector3(0, 0.5, 0.25))


func _minecart(n: Node3D) -> void:
	var iron := Color("3c3a40")
	Look.part(n, Look.box(Vector3(1.0, 0.5, 0.7)), Color("5a3e24"), Vector3(0, 0.55, 0))
	Look.part(n, Look.box(Vector3(1.06, 0.07, 0.76)), iron, Vector3(0, 0.82, 0))
	for x: float in [-0.35, 0.35]:
		for z: float in [-0.38, 0.38]:
			Look.part(n, Look.cyl(0.17, 0.17, 0.07, 10), iron, Vector3(x, 0.2, z), Vector3(PI * 0.5, 0, 0))
	for i in 5:
		Look.part(n, Look.ball(0.1), Color("ffd24a"), Vector3(rng.randf_range(-0.3, 0.3), 0.85, rng.randf_range(-0.2, 0.2)), Vector3.ZERO, 0.4)
	n.add_child(Props.solid(0.6, 1.0))


func _glowcaps(n: Node3D) -> void:
	var hue: Color = [Color("7fe0ff"), Color("b58cff"), Color("9dff8a")][rng.randi() % 3]
	for i in 5:
		var h := rng.randf_range(0.15, 0.55)
		var at := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
		Look.part(n, Look.cyl(0.035, 0.05, h, 6), Color("e8e0d0"), at + Vector3(0, h * 0.5, 0))
		Look.part(n, Look.ball(0.09 + h * 0.2, 0.08 + h * 0.12), hue, at + Vector3(0, h, 0), Vector3.ZERO, 1.6)
	var light := OmniLight3D.new()
	light.light_color = hue
	light.light_energy = 0.9
	light.omni_range = 3.2
	light.position = Vector3(0, 0.6, 0)
	n.add_child(light)


func _bench(n: Node3D) -> void:
	var wood := Color("5a3e24")
	Look.part(n, Look.box(Vector3(2.2, 0.1, 0.8)), wood, Vector3(0, 0.9, 0))
	for x: float in [-1.0, 1.0]:
		Look.part(n, Look.box(Vector3(0.1, 0.9, 0.7)), wood.darkened(0.2), Vector3(x, 0.45, 0))
	var glass := [Color("6fd06f"), Color("e05a8a"), Color("5ab8ff"), Color("ffd24a")]
	for i in 6:
		var at := Vector3(-0.85 + i * 0.34, 0.95, rng.randf_range(-0.2, 0.2))
		var g: Color = glass[i % glass.size()]
		Look.part(n, Look.cyl(0.05, 0.1, 0.24, 8), g, at + Vector3(0, 0.12, 0), Vector3.ZERO, 0.5)
		Look.part(n, Look.cyl(0.025, 0.025, 0.1, 6), g.lightened(0.2), at + Vector3(0, 0.29, 0), Vector3.ZERO, 0.5)
	n.add_child(Props.solid(1.1, 1.0))


func _glass(n: Node3D) -> void:
	for i in 6:
		Look.part(n, Look.box(Vector3(0.12, 0.02, 0.08)), Color(0.75, 0.95, 0.85), Vector3(rng.randf_range(-0.35, 0.35), 0.02, rng.randf_range(-0.35, 0.35)), Vector3(0, rng.randf() * TAU, 0), 0.3)
	Look.part(n, Look.cyl(0.3, 0.3, 0.01, 12), Color(0.35, 0.7, 0.3, 1.0), Vector3(0, 0.01, 0), Vector3.ZERO, 0.4)


func _bones(n: Node3D) -> void:
	for i in 5:
		Look.part(n, Look.cyl(0.035, 0.035, 0.5, 6), Color("c8bc9a"), Vector3(rng.randf_range(-0.4, 0.4), 0.05, rng.randf_range(-0.4, 0.4)), Vector3(PI * 0.5, rng.randf() * TAU, 0))
	Look.part(n, Look.ball(0.14), Color("d8ccaa"), Vector3(0.1, 0.13, 0.05))


func _comb(n: Node3D) -> void:
	for i in 9:
		var row := i / 3
		var h := rng.randf_range(0.3, 0.75)
		Look.part(n, Look.cyl(0.19, 0.19, h, 6), Color("e8a820") if i % 2 else Color("ffc83c"), Vector3((i % 3) * 0.33 + (row % 2) * 0.16 - 0.4, h * 0.5, row * 0.29 - 0.3), Vector3.ZERO, 0.25 if i % 3 == 0 else 0.0)
		Look.part(n, Look.cyl(0.11, 0.11, 0.02, 6), Color("6a4408"), Vector3((i % 3) * 0.33 + (row % 2) * 0.16 - 0.4, h + 0.005, row * 0.29 - 0.3))


func _mound(n: Node3D) -> void:
	Look.part(n, Look.cone(0.75, 0.6), Color("6a4228"), Vector3(0, 0.3, 0))
	Look.part(n, Look.cyl(0.16, 0.18, 0.06, 8), Color("120a06"), Vector3(0, 0.6, 0))
	for i in 5:
		Look.part(n, Look.ball(0.1, 0.26), Color("e8e0c8"), Vector3(cos(i * 1.3) * 0.75, 0.1, sin(i * 1.3) * 0.75), Vector3(0, i, 1.2))


func _grave(n: Node3D) -> void:
	Look.part(n, Look.box(Vector3(0.62, 0.8, 0.16)), STONE.lightened(0.1), Vector3(0, 0.4, -0.55), Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12)))
	Look.part(n, Look.cyl(0.31, 0.31, 0.16, 12), STONE.lightened(0.1), Vector3(0, 0.8, -0.55), Vector3(PI * 0.5, 0, 0))
	Look.part(n, Look.box(Vector3(0.6, 0.24, 1.15)), Color("3a2c22"), Vector3(0, 0.12, 0.15))
	Look.part(n, Look.box(Vector3(0.68, 0.08, 1.23)), Props.WOOD_DARK, Vector3(rng.randf_range(0, 0.25), 0.28, 0.15), Vector3(0, rng.randf_range(-0.2, 0.2), 0))


func _nest(n: Node3D) -> void:
	for i in 26:
		var a := i * TAU / 26.0
		Look.part(n, Look.cyl(0.045, 0.035, 0.9, 5), Color("7a5a30").darkened(0.1 * (i % 3)), Vector3(cos(a) * 0.95, 0.12 + 0.05 * (i % 2), sin(a) * 0.95), Vector3(PI * 0.5 + 0.2 * (i % 3 - 1), -a, 0))
	for i in 3:
		Look.part(n, Look.ball(0.19, 0.5), Color("cfe0b0"), Vector3(cos(i * 2.1) * 0.3, 0.24, sin(i * 2.1) * 0.3), Vector3(0.2, 0, 0.3))


func _bedroll(n: Node3D) -> void:
	Look.part(n, Look.box(Vector3(0.8, 0.1, 1.5)), Color("6d3a2a").darkened(rng.randf() * 0.2), Vector3(0, 0.05, 0))
	Look.part(n, Look.cyl(0.14, 0.14, 0.8, 8), Color("c8b890"), Vector3(0, 0.17, -0.6), Vector3(0, 0, PI * 0.5))


func _rack(n: Node3D) -> void:
	for y: float in [0.45, 1.25]:
		Look.part(n, Look.box(Vector3(1.7, 0.09, 0.12)), Props.WOOD_DARK, Vector3(0, y, 0))
	for x: float in [-0.85, 0.85]:
		Look.part(n, Look.box(Vector3(0.12, 1.5, 0.14)), Props.WOOD_DARK, Vector3(x, 0.75, 0))
	for i in 5:
		var x := -0.62 + i * 0.31
		Look.part(n, Look.cyl(0.028, 0.028, 1.6, 6), Props.WOOD, Vector3(x, 0.82, 0.09))
		Look.part(n, Look.cone(0.07, 0.26), Color("c8ccd4"), Vector3(x, 1.74, 0.09))


func _throne(n: Node3D) -> void:
	n.rotation.y = 0.0
	Look.part(n, Look.box(Vector3(2.2, 0.22, 1.8)), STONE.darkened(0.15), Vector3(0, 0.11, 0))
	Look.part(n, Look.box(Vector3(1.0, 0.5, 0.85)), Props.BRASS, Vector3(0, 0.47, -0.1))
	Look.part(n, Look.box(Vector3(0.84, 0.12, 0.7)), Color("8a1c28"), Vector3(0, 0.76, -0.04))
	Look.part(n, Look.box(Vector3(1.1, 1.6, 0.18)), Props.BRASS, Vector3(0, 1.5, -0.55))
	Look.part(n, Look.box(Vector3(0.8, 1.2, 0.05)), Color("8a1c28"), Vector3(0, 1.45, -0.44))
	for x: float in [-0.55, 0.55]:
		Look.part(n, Look.box(Vector3(0.18, 0.36, 0.8)), Props.BRASS.darkened(0.15), Vector3(x, 0.92, -0.08))
		Look.part(n, Look.ball(0.14), Color("ffd24a"), Vector3(x, 2.4, -0.55), Vector3.ZERO, 0.6)
	Look.part(n, Look.ball(0.17), Color("e0344a"), Vector3(0, 2.45, -0.55), Vector3.ZERO, 1.6)


func _altar(n: Node3D) -> void:
	n.rotation.y = 0.0
	Look.part(n, Look.cyl(1.35, 1.5, 0.16, 8), STONE.darkened(0.1), Vector3(0, 0.08, 0))
	Look.part(n, Look.box(Vector3(0.95, 0.75, 0.6)), STONE.lightened(0.18), Vector3(0, 0.53, 0))
	Look.part(n, Look.box(Vector3(1.25, 0.14, 0.82)), STONE.lightened(0.3), Vector3(0, 0.97, 0))
	Look.part(n, Look.box(Vector3(0.45, 0.03, 0.86)), Color("7c1d28"), Vector3(0, 1.05, 0))
	Look.part(n, Look.cyl(0.16, 0.09, 0.14, 10), Props.BRASS, Vector3(0, 1.14, 0))
	Look.part(n, Look.ball(0.1), Color("9fd8ff"), Vector3(0, 1.3, 0), Vector3.ZERO, 2.6)


func _candles(n: Node3D) -> void:
	for i in 5:
		var h := rng.randf_range(0.14, 0.42)
		var at := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
		Look.part(n, Look.cyl(0.045, 0.055, h, 7), Color("e8e0c8"), at + Vector3(0, h * 0.5, 0))
		Look.part(n, Look.ball(0.03, 0.09), Color("ffb648"), at + Vector3(0, h + 0.05, 0), Vector3.ZERO, 3.0)


func _pedestal(n: Node3D) -> void:
	Look.part(n, Look.cyl(0.55, 0.65, 0.14, 8), STONE.darkened(0.1), Vector3(0, 0.07, 0))
	Look.part(n, Look.cyl(0.22, 0.28, 0.72, 8), STONE.lightened(0.15), Vector3(0, 0.5, 0))
	Look.part(n, Look.cyl(0.42, 0.34, 0.14, 8), STONE.lightened(0.28), Vector3(0, 0.92, 0))
	for i in 8:
		var a := i * TAU / 8.0
		Look.part(n, Look.box(Vector3(0.1, 0.02, 0.04)), Color("ffd24a"), Vector3(cos(a) * 0.5, 0.15, sin(a) * 0.5), Vector3(0, -a, 0), 2.0)


func _scorch(n: Node3D) -> void:
	for i in 8:
		var a := i * PI * 0.25
		Look.part(n, Look.cyl(0.35, 0.35, 0.015, 10), Color("150e0c"), Vector3(cos(a) * 2.2, 0.012, sin(a) * 2.2))
		Look.part(n, Look.ball(0.04), Color("ff7a22"), Vector3(cos(a) * 2.2, 0.05, sin(a) * 2.2), Vector3.ZERO, 2.0)


func _guardian(n: Node3D) -> void:
	n.set_meta(&"guardian", true)
	var grey := Color("8d8a86")
	Look.part(n, Look.box(Vector3(0.75, 0.3, 0.75)), STONE, Vector3(0, 0.15, 0))
	Look.part(n, Look.cyl(0.2, 0.3, 0.95, 8), grey, Vector3(0, 0.77, 0))
	Look.part(n, Look.ball(0.21), grey.lightened(0.08), Vector3(0, 1.45, 0))
	Look.part(n, Look.box(Vector3(0.09, 1.35, 0.14)), grey.darkened(0.12), Vector3(0.34, 0.98, 0.14))
	Look.part(n, Look.box(Vector3(0.4, 0.09, 0.14)), grey.darkened(0.12), Vector3(0.34, 1.35, 0.14))
	n.add_child(Props.solid(0.4, 1.7))


## A leprechaun's pot: E tips the coins into your purse and leaves it empty.
class GoldPot extends Node3D:
	var world: Node
	var purse := 25
	var interact_reach := 2.6
	var _coins: Node3D

	func _ready() -> void:
		add_to_group(&"interact")
		var pot := Node3D.new()
		add_child(pot)
		Look.part(pot, Look.cyl(0.34, 0.24, 0.48, 10), Color("26262c"), Vector3(0, 0.24, 0))
		Look.part(pot, Look.cyl(0.37, 0.37, 0.07, 10), Color("3a3a44"), Vector3(0, 0.49, 0))
		Look.bake(pot, "goldpot", 0.01)
		_coins = Node3D.new()
		add_child(_coins)
		for i in 9:
			Look.part(_coins, Look.cyl(0.08, 0.08, 0.03, 8), Color("ffd24a"), Vector3(randf_range(-0.2, 0.2), 0.53 + randf() * 0.08, randf_range(-0.2, 0.2)), Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)), 0.5)

	func prompt(_p: Player) -> String:
		return "[E] Take the gold"

	func interact(p: Player) -> void:
		remove_from_group(&"interact")
		_coins.queue_free()
		p.gold += purse
		p.said.emit("+%d gold" % purse)
		Sfx.play(&"ui_pick")


## A bubbling pot on the alchemist's fire: E stirs it, and what comes out is anyone's guess.
class Cauldron extends Node3D:
	var world: Node
	var interact_reach := 2.6
	var _stirs := 0

	func _ready() -> void:
		add_to_group(&"interact")
		var pot := Node3D.new()
		add_child(pot)
		Look.part(pot, Look.cyl(0.5, 0.36, 0.6, 12), Color("2a2a30"), Vector3(0, 0.42, 0))
		Look.part(pot, Look.cyl(0.53, 0.53, 0.06, 12), Color("3a3a44"), Vector3(0, 0.74, 0))
		Look.part(pot, Look.cyl(0.46, 0.46, 0.03, 12), Color("7aff6a"), Vector3(0, 0.7, 0), Vector3.ZERO, 1.4)
		for i in 3:
			var a := TAU * i / 3.0
			Look.part(pot, Look.cyl(0.05, 0.05, 0.3, 6), Color("2a2a30"), Vector3(cos(a) * 0.3, 0.1, sin(a) * 0.3))
		for i in 5:
			Look.part(pot, Look.ball(0.08), Color("ff8a2a"), Vector3(randf_range(-0.2, 0.2), 0.05, randf_range(-0.2, 0.2)), Vector3.ZERO, 2.0)
		Look.bake(pot, "cauldron", 0.012)
		var glow := OmniLight3D.new()
		glow.light_color = Color("7aff6a")
		glow.light_energy = 1.1
		glow.omni_range = 4.0
		glow.position = Vector3(0, 1.0, 0)
		add_child(glow)
		add_child(Props.solid(0.55, 0.8))

	func prompt(_p: Player) -> String:
		return "[E] Stir the cauldron"

	func interact(p: Player) -> void:
		_stirs += 1
		var ctx := EffectCtx.make(world, self, p, global_position)
		match randi() % 5:
			0:
				p.said.emit("A fresh brew bobs to the surface. You fish it out.")
				world._loot(&"consumable", &"brew", world.map.cell_of(global_position + Vector3(0, 0, 1.0)))
			1:
				p.said.emit("The pot belches a cloud of green fumes!")
				Effects.apply([{"do": &"gas", "type": &"caustic", "radius": 2.5, "volume": 0.7}], ctx)
			2:
				p.said.emit("The brew boils over and bursts into flame!")
				var c: Vector2i = world.map.cell_of(global_position)
				if world.sim:
					world.sim.ignite(c + Vector2i(1, 0), 2)
					world.sim.ignite(c + Vector2i(-1, 0), 2)
			3:
				p.statuses.add(&"hasted", 12.0)
				p.said.emit("You taste the steam. Your heart races.")
			_:
				p.gold += 15
				p.said.emit("Something clinks at the bottom: a handful of coins, boiled clean.")
		Sfx.play(&"ui_pick", -2.0, 0.8)
		if _stirs >= 2:
			remove_from_group(&"interact")
			p.said.emit("The cauldron goes cold and still.")


## NetHack's throne: sit and see what the crown of the dungeon gives you.
class Throne extends Node3D:
	var world: Node
	var interact_reach := 2.6
	var used := 0

	func _ready() -> void:
		add_to_group(&"interact")

	func prompt(_p: Player) -> String:
		return "[E] Sit on the throne"

	func interact(p: Player) -> void:
		used += 1
		match randi() % 6:
			0:
				p.hp = p.max_hp
				p.hp_changed.emit(p.hp, p.max_hp)
				p.said.emit("You feel royally refreshed.")
			1:
				p.gold += 60
				p.said.emit("Coins were stuffed down the cushion. Yours now.")
			2:
				p.said.emit("A voice booms: GUARDS!")
				for i in 3:
					var c: Vector2i = world.map.cell_of(global_position) + Vector2i(i * 2 - 2, 3)
					if world.map.walkable(c):
						world._monster(c, &"goblin_shieldbearer").state = Creature.S.HUNT
			3:
				p.said.emit("The throne throws you out of the court!")
				Effects.apply([{"do": &"teleport", "mode": &"random"}], EffectCtx.make(world, self, p, p.global_position))
			4:
				p.statuses.add(&"strong", 30.0)
				p.said.emit("You feel entitled to hit things harder.")
			_:
				p.statuses.add(&"confused", 5.0)
				p.said.emit("The crown was not meant for your head.")
		Sfx.play(&"ui_praise")
		if used >= 2:
			remove_from_group(&"interact")
			p.said.emit("The throne crumbles.")


## NetHack's temple: give gold at the altar and be blessed; come empty handed twice and be judged.
class Offering extends Node3D:
	var world: Node
	var interact_reach := 2.6
	var done := false
	var _begged := false

	func _ready() -> void:
		add_to_group(&"interact")

	func prompt(_p: Player) -> String:
		return "" if done else "[E] Offer 30 gold at the altar"

	func interact(p: Player) -> void:
		if done:
			return
		if p.gold < 30:
			if not _begged:
				_begged = true
				p.said.emit("The altar waits for more than good wishes.")
				return
			done = true
			p.said.emit("Your empty hands give offence!")
			Effects.apply([{"do": &"shock", "amount": 6.0, "radius": 2.0, "chain": false}], EffectCtx.make(world, self, p, p.global_position))
			return
		done = true
		p.gold -= 30
		p.hp = p.max_hp
		p.hp_changed.emit(p.hp, p.max_hp)
		p.statuses.add(&"shielded", 60.0)
		p.statuses.add(&"sanctified", 60.0)
		p.said.emit("A warm light settles on you.")
		Sfx.play(&"ui_praise")
