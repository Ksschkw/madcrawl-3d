class_name GridSim
extends Node3D
## The rules under the dungeon, run on its grid TICK_HZ times a second (Brogue's machines
## in miniature). Fire eats grass, hay, oil, lichen, webs, bridges and doors, and spreads to
## what touches it. Gas drifts; swamp gas blows up when it meets a flame. Puddles lie where
## they were spilt. Whoever stands in any of it gets what it gives, and their statuses tick
## here. Every cross-substance interaction routes through Rules.

signal exploded(at: Vector3, power: float)
signal ignited(c: Vector2i)

const TICK_HZ := 5.0
const SPREAD := {DungeonMap.T.GRASS: 0.22, DungeonMap.T.HAY: 0.3, DungeonMap.T.DOOR: 0.04}
const OIL_SPREAD := 0.5
const WEB_SPREAD := 0.9
const CONDUCT_RANGE := 6
const GAS_SHADER := preload("res://shaders/gas.gdshader")
const MAX_FLAMES := 320
const MAX_PUFFS := 400
const MAX_SPLATS := 800
const MAX_RATS := 220
const MAX_BOLTS := 30
const LICHEN_CAP := 60
const FIRE_LIGHTS := 4
var witchfire_cells := {}
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var map: DungeonMap
var view: DungeonView              ## may be null (tests)
var world: Node                    ## creatures and player; may be null
var fire := PackedByteArray()      ## ticks of burning left
var gas := PackedFloat32Array()    ## volume 0..1 (negative: a burnt-out seed refilling)
var gas_kind := PackedByteArray()  ## index into gas_ids; one kind of gas per cell
var gas_item := {}                 ## cell idx -> StringName potion id for potion_mist
var surface := PackedByteArray()   ## index into surface_ids
var surface_t := PackedFloat32Array()
var surface_item := {}             ## cell idx -> StringName potion/gas id for potion puddles or frozen potions
var burning: Array[Vector2i] = []
var wetted: Array[Vector2i] = []   ## cells holding a surface
var watch_point := Vector3.ZERO    ## lights follow the fire nearest to this (the player)
var rng := RandomNumberGenerator.new()
var gas_ids: Array = SubstanceData.GAS.keys()
var surface_ids: Array = SubstanceData.SURFACE.keys()

var _acc := 0.0
var _flames: MultiMesh
var _puffs: MultiMesh
var _splats: MultiMesh
var _splats_dirty := false
var _gas_area := Rect2i()          ## only cells in here hold gas; a quiet floor costs nothing
var _lights: Array[OmniLight3D] = []
var _gas_spread := PackedFloat32Array()
var _gas_keep := PackedFloat32Array()
var _lichen_acc := 0.0
var _potion_fire_t := {}
var _was_levitating := {}
var _drown_acc := {}
var _potion_tick_acc := {}
var _bolts: Array[Node3D] = []
var _explode_depth := 0
var swarm := PackedFloat32Array()
var swarm_cells: Array[Vector2i] = []
var _rats_mm: MultiMesh


func setup(m: DungeonMap, v: DungeonView) -> void:
	map = m
	view = v
	rng.seed = m.rng.seed + 77
	var n := m.w * m.h
	fire.resize(n)
	gas.resize(n)
	gas_kind.resize(n)
	gas_item.clear()
	surface.resize(n)
	surface_t.resize(n)
	surface_item.clear()
	swarm.resize(n)
	swarm_cells.clear()
	_cache_gas_tables()
	for s in m.gas_seeds:
		gas[m.idx(s)] = 1.0
		gas_kind[m.idx(s)] = gas_ids.find(&"methane")
		_mark_gas(s)
	_flames = _mm(_quad(Vector2(1.5, 2.0)), Look.flame(), MAX_FLAMES, true)
	var gm := ShaderMaterial.new()
	gm.shader = GAS_SHADER
	_puffs = _mm(_quad(Vector2(2.2, 2.2)), gm, MAX_PUFFS, true)
	var flat := PlaneMesh.new()
	flat.size = Vector2(1.35, 1.35)
	_splats = _mm(flat, _splat_material(), MAX_SPLATS, true)
	var rat_mesh := BoxMesh.new()
	rat_mesh.size = Vector3(0.18, 0.12, 0.34)
	_rats_mm = _mm(rat_mesh, Look.toon(Color("5c4a3c")), MAX_RATS, false)
	for i in FIRE_LIGHTS:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.5, 0.18)
		l.omni_range = 8.0
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		_lights.append(l)
	if not Bus.effect_applied.is_connected(_on_effect_applied):
		Bus.effect_applied.connect(_on_effect_applied)
	# let the gas settle into its rooms before anyone arrives
	for i in 30:
		_gas_step()


func _exit_tree() -> void:
	if Bus.effect_applied.is_connected(_on_effect_applied):
		Bus.effect_applied.disconnect(_on_effect_applied)


func _cache_gas_tables() -> void:
	_gas_spread.resize(gas_ids.size())
	_gas_keep.resize(gas_ids.size())
	for idx in gas_ids.size():
		var d: Dictionary = SubstanceData.GAS[gas_ids[idx]]
		_gas_spread[idx] = float(d.get("spread", 0.0))
		_gas_keep[idx] = 1.0 - float(d.get("decay", 0.0))


func _quad(size: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	q.center_offset = Vector3(0, size.y * 0.5, 0)
	return q


func _mm(mesh: Mesh, mat: Material, n: int, colours := false) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = colours
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Updated inside _process() at 5 Hz; disable physics interpolation to avoid warnings.
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mmi.custom_aabb = AABB(Vector3(0, -2, 0), Vector3(map.w * DungeonMap.CELL, 26, map.h * DungeonMap.CELL))
	add_child(mmi)
	return mm


## A ragged round blot, made once in code.
func _splat_material() -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.09
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5 + noise.get_noise_2d(x, y) * 0.45
			img.set_pixel(x, y, Color(1, 1, 1, clampf((0.92 - r) * 5.0, 0.0, 1.0)))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.25
	return mat


# --- asking -------------------------------------------------------------------------------

func is_burning(c: Vector2i) -> bool:
	return map.inside(c) and fire[map.idx(c)] > 0


## Volume of gas here that a flame would set off.
func gas_at(c: Vector2i) -> float:
	if not map.inside(c) or not _flammable(map.idx(c)):
		return 0.0
	return gas[map.idx(c)]


func gas_kind_at(c: Vector2i) -> StringName:
	if not map.inside(c) or gas[map.idx(c)] <= 0.0:
		return &"none"
	return gas_ids[gas_kind[map.idx(c)]]


func surface_at(c: Vector2i) -> StringName:
	return surface_ids[surface[map.idx(c)]] if map.inside(c) else &"none"


func _flammable(i: int) -> bool:
	var k_name: StringName = gas_ids[gas_kind[i]]
	if k_name == &"potion_mist":
		var pid: StringName = gas_item.get(i, &"")
		return pid == &"incineration" or pid == &"methane"
	return SubstanceData.GAS[k_name].get("flammable", false)


## A cloud that does not go bang but feeds a flame, which eats it cell by cell.
func _burns(i: int) -> bool:
	return gas[i] > 0.05 and bool(SubstanceData.GAS[gas_ids[gas_kind[i]]].get("burns", false))


## The flame takes the gas in this cell and stands there a moment, ready to take the next.
func _eat_gas(c: Vector2i) -> void:
	var i := map.idx(c)
	gas[i] = 0.0
	gas_kind[i] = 0
	gas_item.erase(i)
	if fire[i] == 0:
		burning.append(c)
		ignited.emit(c)
	fire[i] = maxi(fire[i], 2)


# --- changing -------------------------------------------------------------------------------

## Sets a cell alight. Bare stone only flickers for a moment; grass, hay, oil, lichen, webs,
## bridges, barricades and doors burn.
func ignite(c: Vector2i, strength := 2) -> void:
	if not map.inside(c):
		return
	var t := map.at(c)
	var is_burnable_solid := Rules.is_tile(t, &"BARRICADE") or t == DungeonMap.T.DOOR
	if not map.walkable(c) and not is_burnable_solid:
		return
	var i := map.idx(c)
	if gas[i] > 0.18 and _flammable(i):
		_explode(c)
		return
	if _burns(i):
		_eat_gas(c)
		return
	var on := surface_at(c)
	var allow_witch: bool = world != null and world.get(&"player") != null and world.player.get(&"xp_sys") != null and bool(world.player.xp_sys.has_flag(&"greek_fire"))
	if not allow_witch and (Rules.is_water_tile(map, c) or on == &"water" or on == &"deep_water"):
		add_gas(c, &"steam", 0.5)
		if on == &"water":
			_set_surface(i, c, 0, 0.0)
		return
	if allow_witch:
		witchfire_cells[i] = true
	if on == &"ice" or Rules.is_tile(t, &"ICE"):
		Rules.melt_ice(self, c)
		return
	if on == &"potion" or on == &"healing":
		if on == &"healing" and not surface_item.has(i):
			if strength >= 3:
				add_gas(c, &"steam", 0.5)
				_set_surface(i, c, 0, 0.0)
			return
		Rules.evaporate_potion(self, c)
		return
	# bare stone: a thrown flame stays a few seconds; only the flicker under a burning body is brief
	var fuel := _fuel_for(t, on, strength * 5 if strength >= 2 else strength)
	if fire[i] == 0:
		burning.append(c)
		ignited.emit(c)
	fire[i] = maxi(fire[i], fuel)


func _fuel_for(t: int, on: StringName, fallback: int) -> int:
	if SubstanceData.SURFACE.has(on) and SubstanceData.SURFACE[on].has("fuel"):
		return int(SubstanceData.SURFACE[on].fuel)
	if DungeonMap.FUEL.has(t):
		return int(DungeonMap.FUEL[t])
	if Rules.is_tile(t, &"BRIDGE"):
		return 40
	if Rules.is_tile(t, &"BARRICADE"):
		return 25
	if Rules.is_tile(t, &"LICHEN"):
		return 10
	return fallback


func douse(c: Vector2i) -> void:
	if map.inside(c):
		fire[map.idx(c)] = 0


## One cell holds one kind of gas: when two meet, the larger volume wins.
func add_gas(c: Vector2i, kind: StringName, volume: float) -> void:
	var k := gas_ids.find(kind)
	if k <= 0 or not map.inside(c) or not map.walkable(c):
		return
	var i := map.idx(c)
	if gas_kind[i] == k:
		gas[i] = minf(1.0, maxf(gas[i], 0.0) + volume)
	elif volume >= gas[i]:
		gas_kind[i] = k
		gas[i] = minf(1.0, volume)
		if kind != &"potion_mist":
			gas_item.erase(i)
	else:
		return
	_mark_gas(c)
	if _flammable(i) and fire[i] > 0:
		_explode(c)
	elif fire[i] > 0 and _burns(i):
		gas[i] = 0.0
		gas_kind[i] = 0
		gas_item.erase(i)


func add_potion_gas(c: Vector2i, potion_id: StringName, volume := 0.8) -> void:
	if not map.inside(c) or not map.walkable(c):
		return
	var i := map.idx(c)
	gas_item[i] = potion_id
	add_gas(c, &"potion_mist", volume)


func add_surface(c: Vector2i, kind: StringName, secs := -1.0) -> void:
	var k := surface_ids.find(kind)
	if k <= 0 or not map.inside(c) or not map.walkable(c):
		return
	if Rules.is_water_tile(map, c) and kind != &"ice":
		return
	var i := map.idx(c)
	if fire[i] > 0 and (kind == &"water" or kind == &"healing" or kind == &"deep_water"):
		fire[i] = 0
		add_gas(c, &"steam", 0.5)
		return
	if secs < 0.0:
		secs = float(SubstanceData.SURFACE[kind].get("secs", 10.0))
	if kind != &"potion" and kind != &"ice":
		surface_item.erase(i)
	_set_surface(i, c, k, secs)
	if fire[i] > 0 and SubstanceData.SURFACE[kind].has("fuel"):
		fire[i] = maxi(fire[i], int(SubstanceData.SURFACE[kind].fuel))


func add_potion_surface(c: Vector2i, potion_id: StringName, secs := 10.0) -> void:
	if not map.inside(c) or not map.walkable(c):
		return
	var i := map.idx(c)
	surface_item[i] = potion_id
	add_surface(c, &"potion", secs)


func _set_surface(i: int, c: Vector2i, k: int, secs: float) -> void:
	if k != 0 and surface[i] == 0:
		wetted.append(c)
	elif k == 0 and surface[i] != 0:
		wetted.erase(c)
	if k == 0:
		surface_item.erase(i)
	surface[i] = k
	surface_t[i] = secs
	_splats_dirty = true


## Cold puts fire out, condenses gas into puddles, and turns water/puddles to ice.
func freeze_cell(c: Vector2i) -> void:
	if not map.inside(c):
		return
	douse(c)
	var i := map.idx(c)
	if gas[i] > 0.05 and gas_kind[i] != 0:
		Rules.condense_gas(self, c)
		return
	var on := surface_at(c)
	if Rules.is_water_tile(map, c) or on in [&"water", &"healing", &"deep_water", &"potion"]:
		var kept: StringName = surface_item.get(i, &"healing" if on == &"healing" else &"")
		if kept != &"":
			surface_item[i] = kept
		add_surface(c, &"ice", 180.0 if Rules.is_water_tile(map, c) else 90.0)
		if kept != &"":
			surface_item[i] = kept


func conducts(c: Vector2i) -> bool:
	if not map.inside(c) or surface_at(c) == &"ice":
		return false
	return Rules.is_water_tile(map, c) or SubstanceData.SURFACE[surface_at(c)].get("conducts", false)


## Lightning runs through connected water and shocks everyone standing in it.
func conduct(from: Vector2i, amount: float, skip: Array = []) -> void:
	conduct_shock(from, amount, 1.0, skip)


func conduct_shock(origin: Vector2i, dmg: float, power := 1.0, skip: Array = []) -> Array[Vector2i]:
	var visited: Array[Vector2i] = []
	if map == null:
		return visited
	if Rules.is_tile(map.at(origin), &"CRYSTAL"):
		Rules.light_crystal(world, map, origin)
	if not conducts(origin):
		return visited
	var seen := {origin: true}
	var todo: Array[Vector2i] = [origin]
	var head := 0
	var edges: Array[Array] = []
	while head < todo.size():
		var p := todo[head]
		head += 1
		visited.append(p)
		for dir in DIRS:
			var n := p + dir
			if map.inside(n) and Rules.is_tile(map.at(n), &"CRYSTAL"):
				Rules.light_crystal(world, map, n)
			if not seen.has(n) and conducts(n) and (n - origin).length_squared() <= CONDUCT_RANGE * CONDUCT_RANGE:
				seen[n] = true
				todo.append(n)
				if edges.size() < MAX_BOLTS:
					edges.append([p, n])
	if world != null:
		for a: Node3D in Effects.actors(world):
			if skip.has(a) or not Effects.alive(a):
				continue
			if a.get(&"statuses") is StatusSet and (a.statuses as StatusSet).flag(&"levitating"):
				continue
			if seen.has(map.cell_of(a.global_position)):
				var total := dmg * power * Rules.shock_metal_mult(a)
				a.take_hit(total, null, Vector3.ZERO, &"shock")
	if is_inside_tree() and not edges.is_empty():
		_spawn_bolts(edges)
	return visited


func _spawn_bolts(edges: Array[Array]) -> void:
	for b in _bolts:
		if is_instance_valid(b):
			b.queue_free()
	_bolts.clear()
	for edge: Array in edges:
		var a := map.world_of(edge[0]) + Vector3(rng.randf_range(-0.2, 0.2), 0.15, rng.randf_range(-0.2, 0.2))
		var b := map.world_of(edge[1]) + Vector3(rng.randf_range(-0.2, 0.2), 0.15, rng.randf_range(-0.2, 0.2))
		var delta := b - a
		var len := delta.length()
		if len < 0.05:
			continue
		var m := MeshInstance3D.new()
		m.mesh = Look.box(Vector3(0.05, 0.05, len))
		m.material_override = Look.toon(Color(0.55, 0.88, 1.0), 3.0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		m.global_position = (a + b) * 0.5
		m.look_at(b, Vector3.UP)
		_bolts.append(m)
		var tw := m.create_tween()
		tw.tween_interval(0.3)
		tw.tween_callback(m.queue_free)


func handle_explosion(at: Vector3, power: float) -> Dictionary:
	if _explode_depth >= 3:
		return {"cracked": 0, "secret_doors": 0, "statues": 0, "potions": 0, "chasms": 0}
	_explode_depth += 1
	var res := Rules.apply_explosion_cells(world, map, self, at, power, rng)
	_explode_depth -= 1
	return res


func _on_effect_applied(verb: StringName, ctx: EffectCtx) -> void:
	if ctx == null or ctx.world != world or world == null:
		return
	if verb == &"explode":
		var pwr := float(ctx.item.get("power", 4.0)) * ctx.power if ctx.item is Dictionary else 4.0 * ctx.power
		handle_explosion(ctx.pos, pwr)
	elif verb == &"heal" and ctx.item is Dictionary and ctx.item.get("id") == &"life" and ctx.target == null:
		Rules.raise_corpse_with_life(world, ctx.pos, 2.5)
	elif verb == &"noise" and ctx.item is Dictionary and ctx.item.has("id") and StringName(ctx.item.get("id", &"")) in Rules.FOOD_IDS:
		Rules.lure_beasts_to_food(world, ctx.pos, 10.0)


# --- the tick -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_acc += delta
	while _acc >= 1.0 / TICK_HZ:
		_acc -= 1.0 / TICK_HZ
		step()
	_place_lights(delta)


## One tick of the rules: fire, then gas and puddles, then everyone standing in them.
func add_swarm(c: Vector2i, density := 0.8) -> void:
	if map == null or not map.inside(c) or not map.walkable(c):
		return
	var i := map.idx(c)
	if fire[i] > 0:
		return
	if swarm[i] <= 0.0 and not swarm_cells.has(c):
		swarm_cells.append(c)
	swarm[i] = minf(1.0, swarm[i] + density)


func _swarm_step() -> void:
	if swarm_cells.is_empty():
		return
	var pc := map.cell_of(watch_point)
	var next_cells: Array[Vector2i] = []
	var adds := {}
	for c in swarm_cells:
		var i := map.idx(c)
		if fire[i] > 0 or Rules.is_water_tile(map, c):
			swarm[i] = 0.0
			continue
		var d := swarm[i]
		if d < 0.05:
			swarm[i] = 0.0
			continue
		var best := c
		var bd := Vector2(c).distance_squared_to(Vector2(pc))
		for dir in DIRS:
			var n := c + dir
			if map.inside(n) and map.walkable(n) and map.at(n) != DungeonMap.T.DOOR and fire[map.idx(n)] == 0:
				var nd := Vector2(n).distance_squared_to(Vector2(pc))
				if nd < bd:
					bd = nd
					best = n
		if best != c and d > 0.2:
			var flow := d * 0.35
			swarm[i] = d - flow
			adds[best] = float(adds.get(best, 0.0)) + flow
		if swarm[i] >= 0.05:
			next_cells.append(c)
	for nc: Vector2i in adds:
		var ni := map.idx(nc)
		swarm[ni] = minf(1.0, swarm[ni] + float(adds[nc]))
		if not next_cells.has(nc):
			next_cells.append(nc)
	swarm_cells = next_cells
	if world and world.player_alive():
		var pcell := map.cell_of(world.player.global_position)
		if swarm[map.idx(pcell)] >= 0.3:
			world.player.hurt(swarm[map.idx(pcell)] * 0.4, &"cut")


func step() -> void:
	_fire_step()
	_fire_items_step()
	_gas_step()
	_surface_step()
	_swarm_step()
	_actors_step()
	Rules.apply_darkness_to_lights(world, self)
	_draw()


func _fire_step() -> void:
	var next: Array[Vector2i] = []
	var astar: Variant = world.get(&"astar") if world else null
	for c in burning:
		var i := map.idx(c)
		if fire[i] == 0:
			continue
		var cur_t := map.at(c)
		var cur_on := surface_at(c)
		if cur_t == DungeonMap.T.GRASS or cur_t == DungeonMap.T.HAY or Rules.is_tile(cur_t, &"LICHEN") or cur_on in [&"web", &"lichen"]:
			add_gas(c, &"smoke", 0.15)
		for dir in DIRS:
			var n := c + dir
			if not map.inside(n):
				continue
			var ni := map.idx(n)
			if gas[ni] > 0.18 and _flammable(ni):
				_explode(n)
				continue
			if map.walkable(n) and _burns(ni):
				_eat_gas(n)
				next.append(n)
				continue
			if fire[ni] > 0:
				continue
			var nt := map.at(n)
			var on := surface_at(n)
			var chance: float = SPREAD.get(nt, 0.0)
			if on == &"oil":
				chance = OIL_SPREAD
			elif on == &"web":
				chance = WEB_SPREAD
			elif on == &"lichen" or Rules.is_tile(nt, &"LICHEN") or Rules.is_tile(nt, &"BRIDGE") or Rules.is_tile(nt, &"BARRICADE"):
				chance = 0.25
			if rng.randf() < chance:
				fire[ni] = _fuel_for(nt, on, 2)
				next.append(n)
				ignited.emit(n)
		fire[i] -= 1
		if view:
			view.scorch(c, 0.5)
		if fire[i] == 0:
			if cur_on == &"oil":
				_set_surface(i, c, surface_ids.find(&"embers"), SubstanceData.SURFACE[&"embers"].secs)
			elif cur_on == &"web" or cur_on == &"lichen":
				_set_surface(i, c, 0, 0.0)
			if cur_t == DungeonMap.T.GRASS or cur_t == DungeonMap.T.HAY:
				map.put(c, DungeonMap.T.ASH)
				_changed(c)
			elif cur_t == DungeonMap.T.DOOR or Rules.is_tile(cur_t, &"BARRICADE") or Rules.is_tile(cur_t, &"LICHEN"):
				map.put(c, DungeonMap.T.FLOOR)
				if astar is AStarGrid2D and (astar as AStarGrid2D).is_in_boundsv(c):
					(astar as AStarGrid2D).set_point_solid(c, false)
				_changed(c)
			elif Rules.is_tile(cur_t, &"BRIDGE"):
				var chasm_t := Rules.tile_id(&"CHASM")
				map.put(c, chasm_t if chasm_t >= 0 else DungeonMap.T.FLOOR)
				if chasm_t >= 0 and astar is AStarGrid2D and (astar as AStarGrid2D).is_in_boundsv(c):
					(astar as AStarGrid2D).set_point_solid(c, true)
				_changed(c)
		else:
			next.append(c)
	burning = next


func _fire_items_step() -> void:
	if burning.is_empty() or world == null or not world.is_inside_tree():
		return
	var dt := 1.0 / TICK_HZ
	for node: Node in world.get_tree().get_nodes_in_group(&"plants"):
		if node is Plant and is_instance_valid(node):
			var pc := map.cell_of((node as Plant).global_position)
			if is_burning(pc):
				(node as Plant).burn()
	for group_name: StringName in [&"pickups", &"loot"]:
		for node: Node in world.get_tree().get_nodes_in_group(group_name):
			if not (node is Node3D) or not is_instance_valid(node):
				continue
			if node is Pickup and (node as Pickup).flying:
				continue
			var n3 := node as Node3D
			var nc := map.cell_of(n3.global_position)
			var near_fire := is_burning(nc)
			if not near_fire:
				for dir in DIRS:
					if is_burning(nc + dir):
						near_fire = true
						break
			if not near_fire:
				_potion_fire_t.erase(n3.get_instance_id())
				continue
			var iid: StringName = n3.get(&"item_id") if n3 is Pickup else (n3.get(&"id") if n3 is Loot else &"")
			if iid == &"" and n3 is Pickup:
				iid = (n3 as Pickup).kind
			var def := Defs.item(iid)
			var cat: StringName = def.get("cat", &"")
			if cat == &"scroll":
				Rules.burn_scroll_node(world, n3)
			elif cat == &"potion":
				var id_key := n3.get_instance_id()
				var elapsed := float(_potion_fire_t.get(id_key, 0.0)) + dt
				if elapsed >= 3.0:
					_potion_fire_t.erase(id_key)
					Rules.boil_potion_node(self, n3)
				else:
					_potion_fire_t[id_key] = elapsed


func _changed(c: Vector2i) -> void:
	if view:
		view.cell_changed(c)


func _mark_gas(c: Vector2i) -> void:
	var one := Rect2i(c, Vector2i.ONE)
	_gas_area = _gas_area.merge(one) if _gas_area.has_area() else one


func _gas_step() -> void:
	if not _gas_area.has_area():
		return
	var reach := _gas_area.grow(1).intersection(Rect2i(1, 1, map.w - 2, map.h - 2))
	var lo := Vector2i(map.w, map.h)
	var hi := Vector2i.ZERO
	var out := gas.duplicate()
	var kinds := gas_kind.duplicate()
	var door_t := DungeonMap.T.DOOR
	var wall_t := DungeonMap.T.WALL
	for y in range(reach.position.y, reach.end.y):
		var row := y * map.w
		for x in range(reach.position.x, reach.end.x):
			var i := row + x
			if gas_kind[i] != 0 and gas[i] < 0.0:
				out[i] = minf(0.0, gas[i] + 0.08) if fire[i] == 0 else gas[i]
				kinds[i] = gas_kind[i]
				continue
			if gas_kind[i] == 0 and gas_kind[i - 1] == 0 and gas_kind[i + 1] == 0 \
					and gas_kind[i - map.w] == 0 and gas_kind[i + map.w] == 0:
				continue
			if map.cells[i] == wall_t:
				continue
			var k := gas_kind[i]
			var best := maxf(gas[i], 0.0)
			var best_j := i
			var near: Array[int] = [i - 1, i + 1, i - map.w, i + map.w]
			for j in near:
				if gas_kind[j] != 0 and (gas[j] > best or (k == 0 and gas[j] < 0.0)):
					k = gas_kind[j]
					best = maxf(gas[j], 0.0)
					best_j = j
			if k == 0:
				continue
			var sum := 0.0
			var n := 0
			for j in near:
				if map.cells[j] != wall_t and map.cells[j] != door_t:
					if gas_kind[j] == k:
						sum += gas[j]
					n += 1
			var own := gas[i] if gas_kind[i] == k else 0.0
			var v := (own * (1.0 - _gas_spread[k]) + sum / maxf(n, 1) * _gas_spread[k]) * _gas_keep[k]
			if absf(v) < 0.0005:
				v = 0.0
				k = 0
				gas_item.erase(i)
			elif gas_item.has(best_j) and not gas_item.has(i):
				gas_item[i] = gas_item[best_j]
			out[i] = v
			kinds[i] = k
			if k != 0:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x + 1), maxi(hi.y, y + 1))
	var methane := gas_ids.find(&"methane")
	for s in map.gas_seeds:
		var i := map.idx(s)
		if out[i] < 0.0:
			if fire[i] == 0:
				out[i] = minf(0.0, out[i] + 0.08)
			kinds[i] = methane
			continue
		if fire[i] == 0:
			out[i] = minf(1.0, out[i] + 0.08)
		kinds[i] = methane
		lo = Vector2i(mini(lo.x, s.x), mini(lo.y, s.y))
		hi = Vector2i(maxi(hi.x, s.x + 1), maxi(hi.y, s.y + 1))
	gas = out
	gas_kind = kinds
	_gas_area = Rect2i(lo, hi - lo) if hi.x > lo.x else Rect2i()


func _surface_step() -> void:
	var dt := 1.0 / TICK_HZ
	var lichen_cells: Array[Vector2i] = []
	for c: Vector2i in wetted.duplicate():
		var i := map.idx(c)
		var on := surface_at(c)
		if on == &"lichen":
			lichen_cells.append(c)
		surface_t[i] -= dt
		if surface_t[i] <= 0.0 and fire[i] == 0:
			if on == &"ice":
				var kept: StringName = surface_item.get(i, &"")
				surface_item.erase(i)
				_set_surface(i, c, 0, 0.0)
				if kept == &"healing":
					add_surface(c, &"healing")
				elif kept != &"":
					add_potion_surface(c, kept)
				elif not Rules.is_water_tile(map, c):
					add_surface(c, &"water", 30.0)
			else:
				_set_surface(i, c, 0, 0.0)
	if not lichen_cells.is_empty() and lichen_cells.size() < LICHEN_CAP:
		_lichen_acc += dt
		if _lichen_acc >= 8.0:
			_lichen_acc -= 8.0
			var src := lichen_cells[rng.randi() % lichen_cells.size()]
			var dir := DIRS[rng.randi() % DIRS.size()]
			var dst := src + dir
			if map.inside(dst) and surface_at(dst) == &"none" and map.at(dst) in [DungeonMap.T.FLOOR, DungeonMap.T.GRASS]:
				add_surface(dst, &"lichen")
	else:
		_lichen_acc = 0.0


func _actors_step() -> void:
	var dt := 1.0 / TICK_HZ
	var plants: Array = world.get_tree().get_nodes_in_group(&"plants") if (world != null and world.is_inside_tree()) else []
	for a: Node3D in Effects.actors(world):
		if not Effects.alive(a):
			continue
		var c := map.cell_of(a.global_position)
		if not map.inside(c):
			continue
		var i := map.idx(c)
		var t := map.at(c)
		var st: StatusSet = a.statuses
		var aid := a.get_instance_id()
		var flying: bool = a is Creature and (a as Creature).state == Creature.S.FLYING
		var levitating := st.flag(&"levitating")
		var was_lev := bool(_was_levitating.get(aid, false))
		_was_levitating[aid] = levitating
		if (was_lev and not levitating and Rules.is_tile(t, &"CHASM")) or (Rules.is_tile(t, &"CHASM") and not flying and not levitating):
			if Fall.drop_into_chasm(world, a):
				continue
		if (Rules.is_tile(t, &"LAVA") or surface_at(c) == &"lava") and not flying and not levitating:
			Rules.apply_lava(a)
			if not Effects.alive(a):
				continue
		if Rules.is_deep_water(map, c, self) and not flying and not levitating:
			st.event(&"enter_water")
			st.add(&"wet")
			st.add(&"slowed", 0.4)
			if a is Player:
				var pl := a as Player
				if pl.off_hand != null and pl.off_hand.name == "Torch":
					pl._drop_off_hand()
			if Rules.is_heavy_armour(a) and not st.flag(&"swimming"):
				var drown := float(_drown_acc.get(aid, 0.0)) + dt
				if drown >= 1.0:
					drown -= 1.0
					if a.has_method(&"hurt"):
						a.hurt(1.5, &"drown", null)
					if a.has_signal(&"said"):
						a.said.emit("Sinking in heavy armour!")
				_drown_acc[aid] = drown
		elif (t == DungeonMap.T.WATER or surface_at(c) == &"water") and not flying and not levitating:
			# a pool, or a puddle on the floor: either one puts you out
			st.event(&"enter_water")
			st.add(&"wet")
			_drown_acc.erase(aid)
		else:
			_drown_acc.erase(aid)
			if fire[i] > 0 and not flying:
				st.add(&"burning")
		var para_charge := float(a.get_meta(&"paralysis_charge", 0.0))
		if gas[i] > 0.15 and not (a is Player and Runics.wards(a as Player, &"respiration", "CLEAN AIR")):
			var g_name := gas_kind_at(c)
			if g_name == &"potion_mist":
				var p_acc := float(_potion_tick_acc.get(aid, 0.0)) + dt
				if p_acc >= 1.0:
					p_acc -= 1.0
					_apply_potion_effects(a, gas_item.get(i, &"brew"), 0.3)
				_potion_tick_acc[aid] = p_acc
			elif g_name == &"paralysis":
				var rate := clampf(gas[i], 0.15, 1.5) * 1.45 * dt
				para_charge = minf(1.0, para_charge + rate)
				if para_charge >= 1.0:
					para_charge = 0.0
					st.add(&"paralysed", 2.4, 1)
				else:
					if para_charge > 0.15:
						st.add(&"slowed", 0.35)
					if a is Player and para_charge > 0.2 and not a.has_meta(&"para_warned"):
						a.set_meta(&"para_warned", true)
						a.said.emit("Your limbs stiffen in the paralysis gas!")
			else:
				_touch(a, SubstanceData.GAS[g_name])
		else:
			para_charge = maxf(0.0, para_charge - dt * 0.55)
			if para_charge <= 0.05 and a.has_meta(&"para_warned"):
				a.remove_meta(&"para_warned")
		a.set_meta(&"paralysis_charge", para_charge)
		Rules.check_invisible_reveal(a, self, c)
		var on := surface_at(c)
		if not flying and not levitating:
			if Rules.is_tile(t, &"MUD") or on == &"mud":
				st.add(&"slowed", 0.4)
			if Rules.is_tile(t, &"ICE") or on == &"oil" or on == &"ice":
				Rules.apply_slip(a, rng)
			if Rules.is_tile(t, &"LICHEN") or on == &"lichen":
				st.add(&"poisoned", 8.0, 1)
			if on != &"none":
				if on == &"potion":
					var s_acc := float(_potion_tick_acc.get(aid, 0.0)) + dt
					if s_acc >= 1.0:
						s_acc -= 1.0
						_apply_potion_effects(a, surface_item.get(i, &"brew"), 0.5)
					_potion_tick_acc[aid] = s_acc
				elif on in [&"rune_tele", &"rune_exp", &"rune_sleep"]:
					Rules.trigger_rune(self, c, a)
				else:
					_touch(a, SubstanceData.SURFACE[on])
					if on == &"web":
						_set_surface(i, c, 0, 0.0)
					elif on == &"embers" and rng.randf() < 0.04:
						st.add(&"burning")
		if st.has(&"burning"):
			ignite(c, 1)
			Rules.boil_pack_potions(a, self, dt)
		for pl_node: Node in plants:
			if pl_node is Plant and is_instance_valid(pl_node):
				var pl_obj := pl_node as Plant
				if map.cell_of(pl_obj.global_position) == c or pl_obj.global_position.distance_to(a.global_position) <= 1.2:
					pl_obj.step_near(a)
		st.tick()


func _apply_potion_effects(a: Node3D, item_id: StringName, dur_mult: float) -> void:
	if not Effects.alive(a):
		return
	if SubstanceData.GAS.has(item_id) and item_id != &"none":
		var gdef: Dictionary = SubstanceData.GAS[item_id]
		if gdef.has("status"):
			a.statuses.add(gdef.status[0], float(gdef.status[1]) * dur_mult)
		if gdef.has("heal"):
			a.heal(float(gdef.heal) * dur_mult)
		return
	var def := Defs.item(item_id)
	if def.is_empty():
		return
	for e: Dictionary in def.get("on_drink", []):
		match e.get("do", &""):
			&"status":
				a.statuses.add(e.id, float(e.get("secs", 6.0)) * dur_mult)
			&"heal":
				var amt := float(e.get("amount", 0.0)) + float(e.get("pct", 0.0)) * float(a.max_hp)
				a.heal(amt * dur_mult)
			&"cure":
				for cid: StringName in e.get("ids", []):
					a.statuses.remove(cid)
			&"damage":
				a.hurt(float(e.get("amount", 1.0)) * dur_mult, e.get("kind", &"poison"), null)


func _touch(a: Node3D, def: Dictionary) -> void:
	if def.has("status"):
		a.statuses.add(def.status[0], def.status[1])
	if def.has("damage"):
		a.hurt(def.damage[0], def.damage[1], null)
	if def.has("heal") and Effects.alive(a):
		a.heal(def.heal)


func _explode(c: Vector2i) -> void:
	var power := 0.0
	var todo: Array[Vector2i] = [c]
	var seen := {c: true}
	var centre := Vector3.ZERO
	while not todo.is_empty() and seen.size() < 700:
		var p: Vector2i = todo.pop_back()
		var pi := map.idx(p)
		power += gas[pi]
		centre += map.world_of(p)
		gas[pi] = 0.0
		gas_kind[pi] = 0
		gas_item.erase(pi)
		if map.walkable(p) and not Rules.is_water_tile(map, p):
			if fire[pi] == 0:
				burning.append(p)
			fire[pi] = maxi(fire[pi], DungeonMap.FUEL.get(map.at(p), 2))
			if view:
				view.scorch(p, 0.8)
		for dir in DIRS:
			var n := p + dir
			if map.inside(n) and not seen.has(n) and gas[map.idx(n)] > 0.08 and _flammable(map.idx(n)):
				seen[n] = true
				todo.append(n)
	var methane_k := gas_ids.find(&"methane")
	for s in map.gas_seeds:
		if seen.has(s):
			var si := map.idx(s)
			gas[si] = -12.0
			gas_kind[si] = methane_k
			if fire[si] > 0:
				fire[si] = 0
	var center_pos := centre / seen.size()
	var final_power := clampf(maxf(power * 0.35, 2.2), 2.0, 12.0)
	if _explode_depth < 3:
		_explode_depth += 1
		Rules.apply_explosion_cells(world, map, self, center_pos, final_power, rng)
		exploded.emit(center_pos, final_power)
		_explode_depth -= 1


# --- drawing -------------------------------------------------------------------------------

func _draw() -> void:
	var n := 0
	var cam_seed := 0
	for c in burning:
		var i := map.idx(c)
		var heat := clampf(fire[i] / 8.0, 0.35, 1.0)
		if n >= MAX_FLAMES:
			break
		# the same place and size every draw, so a fire dances in its shader and does not jump about
		var h := hash(c)
		var off := Vector3(float(h % 71) / 100.0 - 0.35, -0.05, float((h / 71) % 71) / 100.0 - 0.35)
		var s := (0.8 + float(h % 53) / 100.0) * (0.65 + heat * 0.45)
		_flames.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(s, s * 1.2, s)), map.world_of(c) + off))
		_flames.set_instance_color(n, Color(0.68, 0.22, 1.0) if witchfire_cells.has(i) else Color.WHITE)
		_flames.set_instance_custom_data(n, Color(float(cam_seed) * 0.13, heat, 0, 0))
		cam_seed += 1
		n += 1
	_flames.visible_instance_count = n
	var p := 0
	var methane := gas_ids.find(&"methane")
	var potion_mist := gas_ids.find(&"potion_mist")
	var player_pos := watch_point
	var cull_far := _gas_area.get_area() > 600
	for y in range(_gas_area.position.y, _gas_area.end.y):
		for x in range(_gas_area.position.x, _gas_area.end.x):
			var i := y * map.w + x
			var g := gas[i]
			if g <= 0.12 or p >= MAX_PUFFS:
				continue
			if (x + y * 2) % (3 if gas_kind[i] == methane else 2) != 0:
				continue
			var cell_pos := map.world_of(Vector2i(x, y))
			if cull_far and cell_pos.distance_squared_to(player_pos) > 625.0:
				continue
			var w := cell_pos + Vector3(sin(x * 3.1 + y) * 0.5, -0.2, cos(y * 2.7 + x) * 0.5)
			var col: Color = SubstanceData.GAS[gas_ids[gas_kind[i]]].color
			if gas_kind[i] == potion_mist and gas_item.has(i):
				var pid: StringName = gas_item[i]
				if Defs.items.has(pid) and Defs.item(pid).has("color"):
					col = Defs.item(pid).color
			_puffs.set_instance_transform(p, Transform3D(Basis.IDENTITY, w))
			_puffs.set_instance_color(p, col)
			_puffs.set_instance_custom_data(p, Color(g, float(x * 7 + y * 13) * 0.01, 0, 0))
			p += 1
	_puffs.visible_instance_count = p
	if _splats_dirty:
		_splats_dirty = false
		_draw_splats()
	if _rats_mm != null:
		var r_i := 0
		for c in swarm_cells:
			if r_i >= MAX_RATS:
				break
			var count := mini(4, ceili(swarm[map.idx(c)] * 4.0))
			var base := map.world_of(c)
			for k in count:
				if r_i >= MAX_RATS:
					break
				var off := Vector3(sin(k * 2.1 + c.x) * 0.42, 0.08, cos(k * 1.7 + c.y) * 0.42)
				_rats_mm.set_instance_transform(r_i, Transform3D(Basis(Vector3.UP, float(c.x + k)), base + off))
				r_i += 1
		_rats_mm.visible_instance_count = r_i


func _draw_splats() -> void:
	var n := mini(wetted.size(), MAX_SPLATS)
	for k in n:
		var c := wetted[k]
		var i := map.idx(c)
		var at := map.world_of(c)
		at.y = maxf(map.height_at(at), DungeonMap.WATER_Y) + 0.03 + (c.x % 3 + c.y % 3 * 3) * 0.001
		var sk := surface_at(c)
		var col: Color = SubstanceData.SURFACE[sk].color
		if sk == &"potion" and surface_item.has(i):
			var pid: StringName = surface_item[i]
			if Defs.items.has(pid) and Defs.item(pid).has("color"):
				col = Defs.item(pid).color
				col.a = 0.65
			elif SubstanceData.GAS.has(pid) and SubstanceData.GAS[pid].has("color"):
				col = SubstanceData.GAS[pid].color
				col.a = 0.65
		_splats.set_instance_transform(k, Transform3D(Basis(Vector3.UP, float(c.x * 7 + c.y * 13)), at))
		_splats.set_instance_color(k, col)
	_splats.visible_instance_count = n


## Put the few fire lights on the fires nearest the player, so a burning meadow lights
## up around you without spending a light per burning cell.
func _place_lights(delta: float) -> void:
	var picks: Array[Vector2i] = []
	if not burning.is_empty():
		var sorted := burning.duplicate()
		var wp := watch_point
		sorted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return map.world_of(a).distance_squared_to(wp) < map.world_of(b).distance_squared_to(wp))
		for c: Vector2i in sorted:
			var far := true
			for q in picks:
				if (q - c).length_squared() < 9:
					far = false
					break
			if far:
				picks.append(c)
			if picks.size() >= FIRE_LIGHTS:
				break
	for i in FIRE_LIGHTS:
		var l := _lights[i]
		if i < picks.size():
			var target := map.world_of(picks[i]) + Vector3.UP * 1.2
			if not l.visible:
				l.position = target
			l.visible = true
			l.light_color = Color(0.72, 0.24, 1.0) if witchfire_cells.has(map.idx(picks[i])) else Color("ff923a")
			l.position = l.position.lerp(target, minf(1.0, delta * 4.0))
			l.light_energy = move_toward(l.light_energy, 2.2 + sin(Time.get_ticks_msec() * 0.02 + i) * 0.4, delta * 6.0)
		else:
			l.light_energy = move_toward(l.light_energy, 0.0, delta * 4.0)
			if l.light_energy <= 0.01:
				l.visible = false
