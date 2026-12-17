extends Node
## Every potion, scroll, wand, food, charm and throwable, used every way it can be used, in two
## small worlds. In the first there is a hurt, sick goblin to act on: each use must do something.
## In the second there is nothing at all nearby: each use must either still do something you can
## see, or say why it did nothing. No item may ever be used in silence.

const KEY := {&"drink": "on_drink", &"read": "on_read", &"burn": "on_burn", &"zap": "on_zap",
	&"snap": "on_snap", &"eat": "on_eat", &"plant": "on_plant", &"use": "on_use", &"pour": "on_pour",
	&"throw": "on_throw"}
const CATS: Array[StringName] = [&"potion", &"scroll", &"wand", &"food", &"seed", &"charm", &"throwable"]
## Effects that only work where something is (a wall to dig, loot to gather): with a goblin in reach
## they may still find nothing, so for these the check is only that they say why.
const NEEDS_A_PLACE: Array[StringName] = [&"tunnel", &"collect"]
const SICK: Array[StringName] = [&"poisoned", &"confused", &"burning", &"slowed", &"weakened", &"caustic", &"hallucinating", &"darkened", &"paralysed", &"afraid", &"entranced", &"discordant", &"hasted", &"shielded"]


class World:
	extends Node3D
	var map: DungeonMap
	var sim: GridSim
	var creatures: Array[Creature] = []
	var player: Node3D = null
	var astar: AStarGrid2D
	var explored: Explored

	func noise(_at: Vector3, _loud: float) -> void:
		pass

	func _on_exploded(_at: Vector3, _power: float) -> void:
		pass

	func line_of_sight(_a: Vector2i, _b: Vector2i) -> bool:
		return true

	func player_alive() -> bool:
		return false


var w: World
var spot: Vector2i
var far: Vector2i
var failed := 0
var checked := 0


func _ready() -> void:
	Run.new_run(91)
	w = World.new()
	add_child(w)
	w.map = DungeonMap.make(1, 1)
	w.map.gas_seeds.clear()
	w.sim = GridSim.new()
	w.add_child(w.sim)
	w.sim.setup(w.map, null)
	w.sim.world = w
	w.sim.set_process(false)
	spot = _open_spot(Vector2i(-99, -99))
	far = _open_spot(spot)
	for cat in CATS:
		for id: StringName in Defs.ids_of(cat):
			var d := Defs.item(id)
			for u: StringName in d.get("uses", []):
				if not KEY.has(u):
					continue
				var list := _list(d, u)
				checked += 1
				if list.is_empty():
					_fail("%s %s: using it has no effect at all" % [id, u])
					continue
				_rich(id, u, list)
				_empty(id, u, list)
	print("ITEMTEST checked=%d failed=%d" % [checked, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _list(d: Dictionary, u: StringName) -> Array:
	var l: Array = d.get(KEY[u], [])
	if u == &"snap" and l.is_empty():
		l = d.get("on_zap", [])
	return l


func _open_spot(away: Vector2i) -> Vector2i:
	for r: Dictionary in w.map.rooms:
		for c: Vector2i in r.cells:
			if Vector2(c - away).length() < 18.0:
				continue
			var clear := true
			for y in range(-2, 3):
				for x in range(-2, 3):
					clear = clear and w.map.at(c + Vector2i(x, y)) == DungeonMap.T.FLOOR
			if clear:
				return c
	return w.map.rooms[0].centre


func _clear() -> void:
	for c in w.creatures.duplicate():
		if is_instance_valid(c):
			c.queue_free()
	w.creatures.clear()
	for i in w.sim.fire.size():
		w.sim.fire[i] = 0
		w.sim.gas[i] = 0.0
		w.sim.gas_kind[i] = 0
		w.sim.surface[i] = 0
	w.sim.burning.clear()
	w.sim.wetted.clear()
	if w.explored:
		w.explored.queue_free()
	w.explored = Explored.new()
	w.add_child(w.explored)
	w.explored.setup(w)
	w.explored.set_process(false)
	for n in get_tree().get_nodes_in_group(&"loot"):
		n.queue_free()


func _goblin(at: Vector2i) -> Monster:
	var m := Monster.new()
	m.setup_monster(w, at, &"goblin")
	m.set_physics_process(false)
	w.add_child(m)
	w.creatures.append(m)
	return m


func _rich(id: StringName, u: StringName, list: Array) -> void:
	_clear()
	var a := _goblin(spot)
	var b := _goblin(spot + Vector2i(2, 0))
	a.max_hp = 100.0
	a.hp = 40.0
	for s in SICK:
		if Defs.statuses.has(s):
			a.statuses.add(s, 20.0)
	var ctx := EffectCtx.make(w, b, a, a.global_position)
	ctx.item = Defs.item(id)
	var thing := ItemStack.make(&"firebolt")
	thing.charges = 0
	thing.known = false
	thing.runic = &""
	ctx.stack = thing
	Effects.apply(list, ctx)
	if ctx.hits == 0 and list.all(func(e: Dictionary) -> bool: return e.get("do") in NEEDS_A_PLACE) and ctx.why != "":
		return
	if ctx.hits == 0:
		_fail("%s %s: did nothing even with a hurt goblin in reach (%s)" % [id, u, ctx.why])


func _empty(id: StringName, u: StringName, list: Array) -> void:
	_clear()
	Run.identify(&"firebolt")
	var at := w.map.world_of(far)
	var ctx := EffectCtx.make(w, null, null, at)
	ctx.item = {}
	Effects.apply(list, ctx)
	if ctx.hits == 0 and ctx.why == "":
		_fail("%s %s: did nothing and said nothing with no one near" % [id, u])


func _fail(msg: String) -> void:
	failed += 1
	print("ITEM FAILED " + msg)
