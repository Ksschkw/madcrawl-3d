class_name FloorEvents
extends Node
## Things that happen to a floor while you are on it, as in the first Madcrawl: now and then,
## somewhere you are not looking, something stirs. A run draws its own handful of them.

## id: [first floor, what is heard, who comes, how many]
const ALL := {
	&"march_of_the_dead": [3, "You feel a cold chill run down your spine.", [&"skeleton"], 5],
	&"summon_statues": [2, "You hear a loud THUD.", [], 3],
	&"buzzing": [2, "You hear... buzzing?", [&"killer_bee"], 6],
	&"rat_infestation": [1, "It smells... weird.", [&"rat"], 6],
	&"wisps": [4, "Lights are moving where there were none.", [&"lamplighter"], 2],
	&"bloats": [3, "Something is swelling in the dark.", [&"bloat"], 3],
	&"wolf_pack": [2, "Howling. Not far off.", [&"jackal"], 4],
	&"goblins_and_ogres": [4, "Steel on steel, and a great deal of swearing.", [&"goblin", &"ogreling", &"goblin", &"ogreling"], 6],
	&"goblin_camp": [2, "You smell something cooking.", [&"goblin", &"goblin", &"goblin_archer"], 4],
	&"heat": [5, "Your sweat dries up. The air is much too hot.", [&"goblin_pyromaniac"], 3],
	&"watchers": [6, "You feel watched. By several eyes.", [&"repair_drone"], 3],
	&"wandering_lich": [7, "A voice is counting your breaths.", [&"goblin_mystic", &"skeleton", &"skeleton"], 4],
	&"corruption": [3, "The floor is going bad underneath you.", [&"cave_spider"], 2],
}
const PER_RUN := 7        ## how many of them can happen in one game
const CHANCE := 0.4       ## each time the clock comes round

var world: Node
var rng := RandomNumberGenerator.new()
var _wait := 50.0
var _left := 2            ## at most this many on one floor


static func make(w: Node) -> FloorEvents:
	var e := FloorEvents.new()
	e.world = w
	e.rng.seed = Run.run_seed * 31 + w.depth * 1009
	e._wait = e.rng.randf_range(35.0, 70.0)
	e.name = "FloorEvents"
	return e


static func for_run(run_seed: int) -> Array:
	var pick := RandomNumberGenerator.new()
	pick.seed = run_seed * 977 + 5
	var pool: Array = ALL.keys()
	var out: Array = []
	while out.size() < PER_RUN and not pool.is_empty():
		out.append(pool.pop_at(pick.randi() % pool.size()))
	return out


func _physics_process(delta: float) -> void:
	if Lab.active or _left <= 0 or world == null or not world.player_alive():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = rng.randf_range(40.0, 90.0)
	if rng.randf() > CHANCE:
		return
	var open: Array = for_run(Run.run_seed).filter(func(k: StringName) -> bool: return world.depth >= int(ALL[k][0]))
	if not open.is_empty() and happen(open[rng.randi() % open.size()]):
		_left -= 1


## Cells out of sight, a fair walk from the player, round one spot.
func _unseen(count: int) -> Array[Vector2i]:
	var map: DungeonMap = world.map
	var here := map.cell_of(world.player.global_position)
	var out: Array[Vector2i] = []
	for attempt in 300:
		var c := Vector2i(rng.randi_range(1, map.w - 2), rng.randi_range(1, map.h - 2))
		var d := Vector2(c - here).length()
		if not map.walkable(c) or map.at(c) == DungeonMap.T.DOOR or d < 12.0 or d > 34.0 or world.line_of_sight(here, c):
			continue
		if world.astar.get_point_path(c, here).is_empty():
			continue
		for y in range(-2, 3):
			for x in range(-2, 3):
				var n := c + Vector2i(x, y)
				if out.size() < count and map.walkable(n) and not world.astar.is_point_solid(n):
					out.append(n)
		if out.size() >= count:
			break
	return out


## Makes one happen now. False if there was nowhere to put it.
func happen(kind: StringName) -> bool:
	var spec: Array = ALL[kind]
	var cells := _unseen(int(spec[3]))
	if cells.is_empty():
		return false
	var who: Array = spec[2]
	if kind == &"summon_statues":
		for c in cells.slice(0, int(spec[3])):
			world.add_child(Trap.make(world, world.map.world_of(c), &"statue", true))
	else:
		for i in cells.size():
			var m: Monster = world._monster(cells[i], who[i % who.size()])
			# they come looking
			m.state = Creature.S.HUNT
			m.grudge = world.player
	if kind == &"corruption" and world.sim:
		for c in cells:
			world.sim.add_gas(c, &"caustic", 0.6)
	if kind == &"heat" and world.sim:
		for c in cells:
			if rng.randf() < 0.4:
				world.sim.ignite(c, 2)
	world.player.said.emit(String(spec[1]))
	Sfx.play(&"rumble", -4.0, 0.8)
	return true
