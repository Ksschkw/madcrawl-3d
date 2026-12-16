class_name AutoExplore
extends Node
## Safe frontier auto-exploration (docs/plan/09-auto-explore.md).
## X, the Explore button, or the wheel's Explore action runs to the nearest unexplored cell,
## with the whole game sped up. Stops when a hostile monster is in sight, on being hurt, or when
## a menu opens. An item in sight is walked up to and marked; take it or leave it, it will not
## stop you a second time. With nowhere left to explore and the stairs found, it asks for X once
## more and then walks to them; G walks there at any time once they have been seen.

var player: Player
const SPEED := 1.8         ## how fast the world goes while exploring
const RUN := 1.55          ## and you run, as when sprinting
const ASK_MS := 8000       ## how long "press X again" waits for the second press
const AT_STAIRS := 2.2     ## near enough: a step closer and the light would take you down

var active := false
var _hp_was := 0.0
var going_to_stairs := false
var reason := ""
var _path := PackedVector2Array()
var _path_i := 0
var _repath := 0.0
var _noted_items := {}
var _spotted: Node3D
var _item: Node3D          ## something seen that we are on the way over to
var _graph: WalkGraph
var _goal := Vector2i(-1, -1)   ## the unexplored cell being walked to
var _done := {}            ## goals reached, which are not worth a second walk
var _asking_until := 0
var _watch := Vector3.ZERO      ## where we were half a second ago
var _watch_t := 0.0
var _snags := 0


func _init(p: Player = null) -> void:
	player = p


func toggle() -> void:
	if active:
		stop("paused")
	else:
		start()


## True while "press X again for the stairs" is on the table.
func asking() -> bool:
	return not active and Time.get_ticks_msec() < _asking_until


func stairs_found() -> bool:
	var w := player.world
	var explored: Explored = w.hud.get(&"explored") as Explored if w and w.get(&"hud") else null
	return explored != null and explored.has(w.map.exit)


func start() -> void:
	var yes := asking()
	if not _ready_to_walk():
		return
	if not _plan_frontier():
		if yes and _plan_stairs():
			going_to_stairs = true
		else:
			_nothing_left()
			return
	_set_off()


## G: straight to the stairs, once you have seen them.
func go_stairs() -> void:
	if active and going_to_stairs:
		stop("paused")
		return
	if player == null or player.world == null:
		return
	if not stairs_found():
		player.said.emit("You have not found the stairs yet.")
		return
	stop("")
	if not _ready_to_walk():
		return
	if _at_stairs():
		stop("already at the stairs")
		return
	if not _plan_stairs():
		stop(_nowhere())
		return
	going_to_stairs = true
	_set_off()


func _ready_to_walk() -> bool:
	if player == null or player.hp <= 0.0 or player.world == null:
		return false
	var stop_why := _danger_check()
	if stop_why != "":
		player.said.emit(stop_why)
		return false
	if _graph == null:
		_graph = WalkGraph.new(player.world)
	_graph.forget()
	active = true
	going_to_stairs = false
	reason = ""
	_asking_until = 0
	_path = PackedVector2Array()
	_path_i = 0
	_repath = 0.0
	_item = null
	_goal = Vector2i(-1, -1)
	_snags = 0
	_watch_t = 0.0
	_watch = player.global_position
	return true


func _set_off() -> void:
	_repath = 0.6
	_hp_was = player.hp
	Clock.want(&"explore", SPEED, 0.15)


## Nothing unexplored is left: say so, and offer the stairs.
func _nothing_left() -> void:
	if _at_stairs():
		stop("floor explored — at the stairs")
	elif stairs_found() and _plan_stairs():
		stop("")
		_asking_until = Time.get_ticks_msec() + ASK_MS
		player.said.emit("Nowhere left to explore. Press X again to go to the stairs.")
	else:
		stop(_nowhere())


func stop(why := "") -> void:
	Clock.clear(&"explore", 0.05)
	if not active:
		going_to_stairs = false
		return
	active = false
	going_to_stairs = false
	reason = why
	for a: StringName in [&"move_forward", &"move_left", &"move_right", &"move_back"]:
		Input.action_release(a)
	if why != "" and player:
		player.said.emit(why)


func _exit_tree() -> void:
	Clock.clear(&"explore", 0.0)


func step(delta: float) -> void:
	if not active or player == null or player.world == null:
		return
	if SpellCircle.any_open():
		stop("")
		return
	if player.hp < _hp_was - 0.01:
		stop("hurt")
		return
	_hp_was = player.hp
	var danger := _danger_check()
	if danger != "":
		if is_instance_valid(_spotted):
			_look_at(_spotted.global_position + Vector3.UP * (float(_spotted.get(&"head_height")) * 0.6 if _spotted.get(&"head_height") != null else 0.7))
		stop(danger)
		return
	if _item == null or not is_instance_valid(_item):
		_item = _seen_item(player.world.map.cell_of(player.global_position))
		if _item:
			player.said.emit("something there: " + _name_of(_item))
			_repath = 0.0
			_path_i = _path.size()
	if _item and _flat_sq(_item.global_position) < 1.7 * 1.7:
		_arrive()
		return
	if going_to_stairs and _item == null and _at_stairs():
		stop("at the stairs")
		return
	_repath -= delta
	if _path_i >= _path.size() or _repath <= 0.0:
		_repath = 0.8
		if _item:
			if not _plan_item():
				_noted_items[_item.get_instance_id()] = true    # no way over to it: forget it
				_item = null
				return
		elif going_to_stairs:
			if not _plan_stairs():
				stop("at the stairs" if _at_stairs() else "no path to stairs")
				return
		elif not _plan_frontier():
			_nothing_left()
			return
	if _path_i < _path.size():
		var wp := Vector3(_path[_path_i].x + 0.5, player.global_position.y, _path[_path_i].y + 0.5)
		var to := wp - player.global_position
		to.y = 0.0
		if to.length() < 0.5:
			_path_i += 1
			if _path_i >= _path.size() and _item == null and not going_to_stairs:
				_done[_goal] = true
		else:
			player.rotation.y = lerp_angle(player.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 12.0))
			var spd := player.walk_speed * RUN * player.statuses.mod(&"speed")
			var flat := to.normalized() * spd
			player.velocity.x = flat.x
			player.velocity.z = flat.z
			_watch_step(delta, spd)


## Half a second of walking that went nowhere means something is in the way.
func _watch_step(delta: float, spd: float) -> void:
	if spd < 1.0:
		_watch_t = 0.0
		return
	_watch_t += delta
	if _watch_t < 0.5:
		return
	var gone := Vector2(player.global_position.x - _watch.x, player.global_position.z - _watch.z).length()
	_watch_t = 0.0
	_watch = player.global_position
	if gone > 0.7:
		return
	_snagged()


## First a hop, then a way round, and after enough of those, an honest "no".
func _snagged() -> void:
	_snags += 1
	if _snags == 1:
		if player.is_on_floor():
			player.velocity.y = 4.6
		return
	if _snags >= 7:
		stop("something is in the way — step round it, then press X")
		return
	var here: Vector2i = player.world.map.cell_of(player.global_position)
	var i := _path_i
	while i < _path.size() - 1 and Vector2i(_path[i]) == here:
		i += 1
	if i < _path.size():
		var c := Vector2i(_path[i])
		if c == _goal:
			_done[c] = true
			_goal = Vector2i(-1, -1)
		if c != player.world.map.exit:
			_graph.bump(c)
	_repath = 0.0


## Beside the thing: turn to it, mark it, and hand back to the player.
func _arrive() -> void:
	var item := _item
	_item = null
	_noted_items[item.get_instance_id()] = true
	_look_at(item.global_position + Vector3.UP * 0.35)
	_mark(item)
	Sfx.play(&"ui_pick", 0.0, 1.25)
	stop("found %s — E to take it, X to walk on" % _name_of(item))


func _look_at(at: Vector3) -> void:
	var to := at - player.head.global_position
	var flat := Vector2(to.x, to.z).length()
	if flat > 0.1:
		var want_yaw := atan2(-to.x, -to.z)
		var want_pitch := clampf(atan2(to.y, flat), -0.65, 0.65)
		var tw := player.create_tween().set_parallel()
		tw.tween_method(func(a: float) -> void: player.rotation.y = a, player.rotation.y, wrapf(want_yaw - player.rotation.y, -PI, PI) + player.rotation.y, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(player.head, ^"rotation:x", want_pitch, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## A gold arrow bobbing over a thing auto-explore has shown you.
func _mark(item: Node3D) -> void:
	if item.has_node(^"ExploreMark"):
		return
	var mark := Label3D.new()
	mark.name = "ExploreMark"
	mark.text = "▼"
	mark.font = GameTheme.body(800)
	mark.font_size = 72
	mark.pixel_size = 0.0045
	Look.lettering(mark)
	mark.outline_size = 18
	mark.outline_modulate = Color(0.08, 0.04, 0.0)
	mark.modulate = Color("ffd24a")
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var base := 2.2 if item is Loot else 1.1
	mark.position.y = base
	item.add_child(mark)
	var bob := mark.create_tween().set_loops()
	bob.tween_property(mark, ^"position:y", base + 0.22, 0.5).set_trans(Tween.TRANS_SINE)
	bob.tween_property(mark, ^"position:y", base, 0.5).set_trans(Tween.TRANS_SINE)


func _plan_item() -> bool:
	var w := player.world
	var from: Vector2i = w.map.cell_of(player.global_position)
	var at := _item.global_position
	var to: Vector2i = w.map.cell_of(at)
	var near := func(c: Vector2i) -> bool: return Vector2(c.x + 0.5 - at.x, c.y + 0.5 - at.z).length() < 1.5
	for strict: bool in [true, false]:
		var hit := _graph.flood(from, true, strict, false, near)
		if hit.x < 0:
			continue
		_path = _graph.path(hit)
		if w.map.walkable(to):
			_path.append(Vector2(at.x - 0.5, at.z - 0.5))     # the last step, straight to it
		_path_i = mini(1, _path.size() - 1)
		return true
	return false


## The walk to the nearest cell you have not seen. Keeps the one in hand while it still is one.
func _plan_frontier() -> bool:
	var w := player.world
	var explored: Explored = w.hud.get(&"explored") as Explored
	if explored == null:
		return false
	var from: Vector2i = w.map.cell_of(player.global_position)
	var fresh := func(c: Vector2i) -> bool:
		return c != from and not explored.has(c) and not _done.has(c) \
			and not w.sim.is_burning(c) and w.sim.gas_at(c) < 0.2
	var keep: bool = _goal.x >= 0 and fresh.call(_goal)
	var goal := _goal
	var wanted := func(c: Vector2i) -> bool: return c == goal
	for strict: bool in [true, false]:
		var hit := Vector2i(-1, -1)
		if keep:
			hit = _graph.flood(from, true, strict, false, wanted)
		if hit.x < 0:
			hit = _graph.flood(from, true, strict, false, fresh)
		if hit.x < 0:
			continue
		_goal = hit
		_path = _graph.path(hit)
		_path_i = 1
		return true
	return false


## Why there is nowhere left to walk to, said truthfully.
func _nowhere() -> String:
	var w := player.world
	_graph.flood(w.map.cell_of(player.global_position), false, false)
	for pt: Vector2 in _graph.path(w.map.exit):
		if _graph.locked(Vector2i(pt)):
			return "the way to the stairs is locked — find the key"
	return "nothing left within reach"


func _danger_check() -> String:
	_spotted = null
	var w := player.world
	var here: Vector2i = w.map.cell_of(player.global_position)
	for c: Creature in w.creatures:
		if c.alive() and c is Monster and not (c as Monster).disguised and c.hostile_to.has(&"player"):
			if c._flat_dist(player.global_position) < 12.0 and w.line_of_sight(here, c.cell()):
				_spotted = c
				return "spotted " + c.display_name
	return ""


## The nearest un-noted loot or settled pickup inside 12 m with a clear line, or null.
func _seen_item(here: Vector2i) -> Node3D:
	var w := player.world
	var best: Node3D = null
	var best_d := 12.0 * 12.0
	var seen: Array = w.get_tree().get_nodes_in_group(&"loot")
	seen.append_array(w.get_tree().get_nodes_in_group(&"pickups"))
	for node: Node in seen:
		if not (node is Loot or node is Pickup) or not is_instance_valid(node) or _noted_items.has(node.get_instance_id()):
			continue
		if node is Pickup and ((node as Pickup).flying or (node as Pickup).heavy()):
			continue
		var at := (node as Node3D).global_position
		var d := _flat_sq(at)
		if d < best_d and w.line_of_sight(here, w.map.cell_of(at)):
			best_d = d
			best = node as Node3D
	return best


func _name_of(node: Node3D) -> String:
	return _loot_name(node as Loot) if node is Loot else _pickup_name(node as Pickup)


func _flat_sq(at: Vector3) -> float:
	var d := at - player.global_position
	return d.x * d.x + d.z * d.z


func _loot_name(loot: Loot) -> String:
	if loot.stack:
		return Run.display_name(loot.stack)
	if loot.kind == &"key":
		return "a key"
	return String(Defs.item(loot.id).get("name", "something"))


func _pickup_name(pile: Pickup) -> String:
	if pile.kind == &"gold":
		return "gold"
	if pile.item_id != &"":
		return String(Defs.item(pile.item_id).get("name", String(pile.item_id)))
	return String(pile.kind).capitalize()


func _at_stairs() -> bool:
	var w := player.world
	if w == null or w.map == null:
		return false
	var st: Vector3 = w.map.world_of(w.map.exit)
	return Vector2(player.global_position.x - st.x, player.global_position.z - st.z).length() <= AT_STAIRS


func _plan_stairs() -> bool:
	var w := player.world
	if w == null or w.map == null:
		return false
	var from: Vector2i = w.map.cell_of(player.global_position)
	var exit: Vector2i = w.map.exit
	var there := func(c: Vector2i) -> bool: return c == exit
	for strict: bool in [true, false]:
		if _graph.flood(from, true, strict, false, there).x >= 0:
			_path = _graph.path(exit)
			_path_i = 1
			return _path.size() > 1
	return false
