class_name Fall
extends RefCounted
## Chasm and pit-trap falling helpers (docs/plan/04-world-sim.md §10).
## Falling is not instant death: actors and items drop to the next floor at the same x, z.


static func chasm_damage(depth: int, actor: Node3D = null) -> float:
	if actor != null and is_instance_valid(actor):
		var st: Variant = actor.get(&"statuses")
		if st is StatusSet:
			if (st as StatusSet).flag(&"levitating") or (st as StatusSet).has(&"slowed"):
				return 0.0
	return float(3 + maxi(depth, 1))


static func is_immune(actor: Node3D) -> bool:
	if actor == null or not is_instance_valid(actor):
		return true
	if actor is Creature and (actor as Creature).state == Creature.S.FLYING:
		return true
	var st: Variant = actor.get(&"statuses")
	if st is StatusSet and (st as StatusSet).flag(&"levitating"):
		return true
	return false


static func _record_fallen(world: Node, entry: Dictionary) -> void:
	if "fallen" in Run and Run.get(&"fallen") is Array:
		(Run.get(&"fallen") as Array).append(entry)
	else:
		var arr: Array = Run.get_meta(&"fallen", [])
		arr.append(entry)
		Run.set_meta(&"fallen", arr)
	if world != null:
		var w_arr: Array = world.get_meta(&"fallen", [])
		w_arr.append(entry)
		world.set_meta(&"fallen", w_arr)


static func drop_into_chasm(world: Node, actor: Node3D) -> bool:
	if actor == null or not is_instance_valid(actor):
		return false
	if actor.get_meta(&"falling", false):
		return false
	if Run.depth >= Run.MAX_DEPTH:
		return false
	if (actor is Creature or actor is Player) and is_immune(actor):
		return false

	var pos := Vector2(actor.global_position.x, actor.global_position.z)

	if actor is Player or (world != null and actor == world.get(&"player")):
		actor.set_meta(&"falling", true)
		actor.set_physics_process(false)
		var vkind := String(actor.get(&"voice_kind")) if actor.get(&"voice_kind") != null else "male"
		Babble.voice(vkind, "fall", actor.global_position)
		var arrival := {"how": &"fell", "pos": pos}
		if "arrival" in Run:
			Run.set(&"arrival", arrival)
		Run.set_meta(&"arrival", arrival)
		if actor is Player:
			Run.take_from(actor as Player)
		Bus.stairs_taken.emit(Run.depth, &"chasm")
		Run.depth += 1
		if world != null and world.get(&"hud") != null and world.hud.has_method(&"fade_out"):
			world.hud.fade_out(0.4)
		var tree := actor.get_tree() if actor.is_inside_tree() else null
		if tree != null and world != null and not world.get_meta(&"test_world", false) and tree.current_scene == world:
			var cam: Variant = actor.get(&"cam")
			var tw := actor.create_tween()
			if cam is Node3D:
				tw.tween_property(cam, ^"position:y", (cam as Node3D).position.y - 3.0, 0.4)
			else:
				tw.tween_property(actor, ^"position:y", actor.position.y - 3.0, 0.4)
			tw.tween_callback(func() -> void:
				Transition.run(tree, tree.reload_current_scene, "FLOOR %d" % Run.depth, 0.25))
		return true

	if actor is Creature:
		var c := actor as Creature
		if not c.alive():
			return false
		c.set_meta(&"falling", true)
		var st_dict := {}
		if c.statuses != null:
			for sid: StringName in c.statuses.active:
				st_dict[sid] = (c.statuses.active[sid] as Dictionary).duplicate()
		var entry := {
			"type": &"creature",
			"kind": c.get(&"kind") if c.get(&"kind") != null else &"beast",
			"name_id": c.get_meta(&"name_id", 0),
			"hp": c.hp,
			"statuses": st_dict,
			"pos": pos,
			"items": [],
		}
		_record_fallen(world, entry)
		if world != null and world.has_method(&"remove_creature"):
			world.remove_creature(c)
		else:
			if world != null and world.get(&"creatures") is Array:
				(world.creatures as Array).erase(c)
			c.queue_free()
		return true

	if actor is Pickup or actor is Loot:
		actor.set_meta(&"falling", true)
		var item_id := StringName(actor.get(&"item_id")) if actor is Pickup and actor.get(&"item_id") != &"" else (StringName(actor.get(&"id")) if actor is Loot else StringName(actor.get(&"kind")))
		var entry := {
			"type": &"item",
			"kind": actor.get(&"kind") if actor.get(&"kind") != null else &"consumable",
			"id": item_id,
			"pos": pos,
		}
		_record_fallen(world, entry)
		actor.queue_free()
		return true

	return false


static func apply_landing(world: Node, actor: Node3D, pos: Vector2) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	var map: DungeonMap = world.get(&"map") as DungeonMap if world else null
	if map != null:
		var c := map.cell_of(Vector3(pos.x, 0.0, pos.y))
		var best := c
		if not map.walkable(c) or Rules.is_tile(map.at(c), &"CHASM"):
			var best_d := 999999
			for r in range(1, 8):
				for dy in range(-r, r + 1):
					for dx in range(-r, r + 1):
						var n := c + Vector2i(dx, dy)
						if map.inside(n) and map.walkable(n) and not Rules.is_tile(map.at(n), &"CHASM"):
							var d2 := dx * dx + dy * dy
							if d2 < best_d:
								best_d = d2
								best = n
				if best_d < 999999:
					break
		actor.global_position = map.world_of(best) + Vector3.UP * 0.2
	var dmg := chasm_damage(Run.depth, actor)
	if dmg > 0.0 and actor.has_method(&"hurt"):
		actor.hurt(dmg, &"blunt", null)
	if actor is Creature and (actor as Creature).alive():
		(actor as Creature).statuses.add(&"dazed", 3.0)


static func pit_trap(world: Node, center: Vector2i, radius := 1) -> Array[Vector2i]:
	var opened: Array[Vector2i] = []
	if world == null or Run.depth >= Run.MAX_DEPTH:
		return opened
	var map: DungeonMap = world.get(&"map") as DungeonMap
	if map == null:
		return opened
	var chasm_t := Rules.tile_id(&"CHASM")
	var astar: Variant = world.get(&"astar")
	var view: Variant = world.get(&"view")
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius:
				continue
			var c := center + Vector2i(dx, dy)
			if not map.inside(c) or c == map.exit or c == map.start:
				continue
			if map.at(c) == DungeonMap.T.WALL:
				continue
			if chasm_t >= 0:
				map.put(c, chasm_t)
			if astar is AStarGrid2D and (astar as AStarGrid2D).is_in_boundsv(c):
				(astar as AStarGrid2D).set_point_solid(c, true)
			if view != null and view.has_method(&"cell_changed"):
				view.cell_changed(c)
			opened.append(c)
	if opened.is_empty():
		return opened
	if world.is_inside_tree():
		for c in opened:
			_spawn_void_decal(world, map.world_of(c))
	for a: Node3D in Effects.actors(world):
		var ac := map.cell_of(a.global_position)
		if ac in opened:
			drop_into_chasm(world, a)
	return opened


static func _spawn_void_decal(world: Node, at: Vector3) -> void:
	var m := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.48
	disc.bottom_radius = 0.48
	disc.height = 0.02
	disc.radial_segments = 14
	m.mesh = disc
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.01, 0.01, 0.02, 0.95)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = false
	mat.render_priority = 4
	m.material_override = mat
	m.position = at + Vector3.UP * 0.02
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(m)
