class_name AutoExplore
extends Node
## Safe frontier auto-exploration (docs/plan/09-auto-explore.md).
## X, G, the Explore button, or the wheel's Explore action runs to the nearest unexplored cell,
## with the whole game sped up. Stops when a hostile monster is in sight, on being hurt, or when
## a menu opens. An item in sight is walked up to and marked; take it or leave it, it will not
## stop you a second time.

var player: Player
const SPEED := 1.8         ## how fast the world goes while exploring
const RUN := 1.55          ## and you run, as when sprinting

var active := false
var _hp_was := 0.0
var going_to_stairs := false
var reason := ""
var _path := PackedVector2Array()
var _path_i := 0
var _repath := 0.0
var _noted_items := {}
var _item: Node3D          ## something seen that we are on the way over to


func _init(p: Player = null) -> void:
	player = p


func toggle() -> void:
	if active:
		stop("paused")
	else:
		start()


func start() -> void:
	if player == null or player.hp <= 0.0 or player.world == null:
		return
	var stop_why := _danger_check()
	if stop_why != "":
		player.said.emit(stop_why)
		return
	active = true
	going_to_stairs = false
	reason = ""
	_path = PackedVector2Array()
	_path_i = 0
	_repath = 0.0
	_item = null
	if not _plan_frontier():
		if _at_stairs():
			stop("floor explored — at the stairs")
			return
		if _plan_stairs():
			going_to_stairs = true
			_repath = 0.6
			player.said.emit("nowhere left — heading to stairs")
		else:
			stop(_nowhere())
			return
	_hp_was = player.hp
	Clock.want(&"explore", SPEED, 0.15)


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
		_repath = 0.6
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
			stop("floor explored — press X for stairs")
			return
	if _path_i < _path.size():
		var wp := Vector3(_path[_path_i].x + 0.5, player.global_position.y, _path[_path_i].y + 0.5)
		var to := wp - player.global_position
		to.y = 0.0
		if to.length() < 0.8:
			_path_i += 1
		else:
			player.rotation.y = lerp_angle(player.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 12.0))
			var spd := player.walk_speed * RUN * player.statuses.mod(&"speed")
			var flat := to.normalized() * spd
			player.velocity.x = flat.x
			player.velocity.z = flat.z


## Beside the thing: turn to it, mark it, and hand back to the player.
func _arrive() -> void:
	var item := _item
	_item = null
	_noted_items[item.get_instance_id()] = true
	var to := item.global_position - player.global_position
	if Vector2(to.x, to.z).length() > 0.1:
		player.rotation.y = atan2(-to.x, -to.z)
	_mark(item)
	Sfx.play(&"ui_pick", 0.0, 1.25)
	stop("found %s — E to take it, X to walk on" % _name_of(item))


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
	_path = w.astar.get_point_path(w.map.cell_of(player.global_position), w.map.cell_of(_item.global_position), true)
	if _path.is_empty() or _path_locked():
		return false
	if _path.size() == 1:
		# in its cell already: close the last step straight
		_path = PackedVector2Array([Vector2(_item.global_position.x - 0.5, _item.global_position.z - 0.5)])
		_path_i = 0
		return true
	var end := Vector2(_item.global_position.x, _item.global_position.z)
	if _path[-1].distance_to(end - Vector2(0.5, 0.5)) > 1.6:
		return false
	_path_i = 1
	return true


func _danger_check() -> String:
	var w := player.world
	var here: Vector2i = w.map.cell_of(player.global_position)
	for c: Creature in w.creatures:
		if c.alive() and c is Monster and not (c as Monster).disguised and c.hostile_to.has(&"player"):
			if c._flat_dist(player.global_position) < 12.0 and w.line_of_sight(here, c.cell()):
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


func _plan_frontier() -> bool:
	var w := player.world
	var map: DungeonMap = w.map
	var explored: Explored = w.hud.get(&"explored") as Explored
	var from := map.cell_of(player.global_position)
	var found: Array = []       # [distance squared, cell], every unexplored cell beside known ground
	if explored:
		for y in range(1, map.h - 1):
			for x in range(1, map.w - 1):
				var c := Vector2i(x, y)
				if not map.walkable(c) or _door_locked(c):
					continue
				if explored.has(c):
					continue
				# candidate unexplored walkable cell adjacent to an explored cell
				var near_known := false
				for off: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
					var nb := c + off
					if explored.has(nb) and not _door_locked(nb):
						near_known = true
						break
				if near_known and not w.sim.is_burning(c) and w.sim.gas_at(c) < 0.2:
					found.append([Vector2(from).distance_squared_to(Vector2(c)), c])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# the nearest one may sit behind a locked door or out of reach: go down the list
	for f: Array in found:
		_path = w.astar.get_point_path(from, f[1], true)
		if _path.size() > 1 and not _path_locked():
			_path_i = 1
			return true
	return false


func _path_locked() -> bool:
	for pt: Vector2 in _path:
		if _door_locked(Vector2i(pt)):
			return true
	return false


## Why there is nowhere left to walk to, said truthfully.
func _nowhere() -> String:
	var w := player.world
	var path: PackedVector2Array = w.astar.get_point_path(w.map.cell_of(player.global_position), w.map.exit, true)
	for pt: Vector2 in path:
		if _door_locked(Vector2i(pt)):
			return "the way to the stairs is locked — find the key"
	return "nothing left within reach"


func _at_stairs() -> bool:
	var w := player.world
	if w == null or w.map == null:
		return false
	var st: Vector3 = w.map.world_of(w.map.exit)
	var d := Vector2(player.global_position.x - st.x, player.global_position.z - st.z).length()
	return d <= 1.8


func _plan_stairs() -> bool:
	var w := player.world
	if w == null or w.map == null:
		return false
	var from: Vector2i = w.map.cell_of(player.global_position)
	_path = w.astar.get_point_path(from, w.map.exit, true)
	if _path.size() <= 1:
		return false
	for pt: Vector2 in _path:
		if _door_locked(Vector2i(pt)):
			return false
	_path_i = 1
	return true


func _door_locked(c: Vector2i) -> bool:
	var w := player.world
	if w and w.get(&"view") and w.view.doors.has(c):
		var dp: Node3D = w.view.doors[c]
		return is_instance_valid(dp) and bool(dp.get_meta(&"locked", false))
	return false
