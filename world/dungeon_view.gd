class_name DungeonView
extends Node3D
## Turns a DungeonMap into things you can see and walk on: the sculpted cave in chunks
## (each with its own growth merged into one mesh), collision, doors, torches, grass, hay,
## water, light shafts. The floor's look comes from cell_map, one texel per cell, which the
## sim writes to when things burn, so changing a cell never rebuilds a mesh.

const CHUNK_M := Flora.CHUNK_M
const CAVE_SHADER := preload("res://shaders/cave.gdshader")
const FLORA_SHADER := preload("res://shaders/flora.gdshader")
const SHAFT_SHADER := preload("res://shaders/shaft.gdshader")
const GRASS_SHADER := preload("res://shaders/grass.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")

var map: DungeonMap
var mesher: CaveMesher
var flora: Flora
var cell_img: Image
var cell_tex: ImageTexture
var stone: ShaderMaterial
var _growth: ShaderMaterial
var doors := {}          ## Vector2i -> Node3D (pivot); a wide door covers several cells
var grass_mm: MultiMesh
var grass_of := {}       ## Vector2i -> Array[int] instance ids
var bales := {}          ## Vector2i -> Node3D
var specials := {}       ## Vector2i -> Node3D (cracked walls, secret doors, bridges)
var flicker_lights: Array[OmniLight3D] = []
var chunk_nodes := {}    ## Vector2i chunk -> Node3D holding rock and growth
var decor: Array[Node3D] = []  ## doors, sconces, bales: hidden when out of sight
var _dirty_tex := false
var _t := 0.0
var _scan := 0.0
var breathe := Callable()   ## set to let a frame through between the heavy steps


func _step(f: float) -> void:
	if breathe.is_valid():
		await breathe.call(f)


func build(m: DungeonMap) -> void:
	map = m
	cell_img = Image.create(m.w, m.h, false, Image.FORMAT_RGBA8)
	for y in m.h:
		for x in m.w:
			_paint_cell(Vector2i(x, y))
	cell_tex = ImageTexture.create_from_image(cell_img)
	mesher = CaveMesher.new()
	mesher.setup(m)
	await _step(0.2)
	flora = Flora.new()
	flora.setup(m, mesher)
	flora.populate()
	_build_solids()
	_plan_torches()
	await _step(0.35)
	await _build_cave()
	await _step(0.8)
	_build_water()
	_build_special_surfaces()
	_build_grass()
	_build_doors()
	_build_hay()
	_build_shafts()
	_build_fires()
	_build_motes()


## The scenery you bump into. It has a layer of its own, so the third-person camera, which
## rays against the world, is not yanked about by every mushroom.
const SCENERY_LAYER := 32


func _build_solids() -> void:
	var bodies := {}
	for sharp: bool in [false, true]:
		var body := StaticBody3D.new()
		body.name = "Sharp" if sharp else "Solid"
		body.collision_layer = SCENERY_LAYER
		body.collision_mask = 0
		if sharp:
			body.set_meta(&"sharp", true)
		add_child(body)
		bodies[sharp] = body
	for s: Dictionary in flora.solids:
		var a: Vector3 = s.a
		var b: Vector3 = s.b
		var along := b - a
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = s.radius
		capsule.height = along.length() + 2.0 * float(s.radius)
		shape.shape = capsule
		var up := along.normalized() if along.length() > 0.01 else Vector3.UP
		var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		shape.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)
		(bodies[bool(s.sharp)] as StaticBody3D).add_child(shape)


## The sharp scenery at a point, for things with no body of their own.
func sharp_at(p: Vector3) -> bool:
	for s: Dictionary in flora.solids:
		if not s.sharp:
			continue
		var near := Geometry3D.get_closest_point_to_segment(p, s.a, s.b)
		if near.distance_to(p) < float(s.radius) + 0.45:
			return true
	return false


# --- cell texture ---------------------------------------------------------------
# R moss, G scorch, B hay, A wet

func _paint_cell(c: Vector2i) -> void:
	var t := map.at(c)
	var old := cell_img.get_pixelv(c)
	var burnt := 1.0 if t == DungeonMap.T.ASH else old.g
	cell_img.set_pixelv(c, Color(
		1.0 if t == DungeonMap.T.GRASS else (0.75 if t == DungeonMap.T.LICHEN else 0.0),
		burnt,
		1.0 if t == DungeonMap.T.HAY else 0.0,
		1.0 if t in [DungeonMap.T.WATER, DungeonMap.T.DEEP_WATER, DungeonMap.T.MUD] else 0.0))


## The sim calls this when a cell changes (grass burnt to ash, a door burnt away).
func cell_changed(c: Vector2i) -> void:
	_paint_cell(c)
	_dirty_tex = true
	var t := map.at(c)
	if specials.has(c) and t not in [DungeonMap.T.CRACKED, DungeonMap.T.SECRET_DOOR, DungeonMap.T.BRIDGE]:
		var sp: Node3D = specials[c]
		specials.erase(c)
		if sp is Doorway:
			# one cell blown is the whole way open
			for other: Vector2i in specials.keys():
				if specials[other] == sp:
					specials.erase(other)
			(sp as Doorway).open_up()
		elif is_instance_valid(sp):
			sp.queue_free()
	if t == DungeonMap.T.ASH or t == DungeonMap.T.FLOOR:
		if grass_of.has(c):
			for i: int in grass_of[c]:
				grass_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))
			grass_of.erase(c)
		if bales.has(c):
			(bales[c] as Node3D).queue_free()
			bales.erase(c)
		if doors.has(c):
			var d: Doorway = doors[c]
			# a wide door covers several cells: forget all of them, or the rest point at a freed door
			for other: Vector2i in doors.keys():
				if doors[other] == d:
					doors.erase(other)
			_door_falls(d)


func scorch(c: Vector2i, amount: float) -> void:
	var px := cell_img.get_pixelv(c)
	px.g = clampf(maxf(px.g, amount), 0.0, 1.0)
	cell_img.set_pixelv(c, px)
	_dirty_tex = true


func _process(delta: float) -> void:
	if _dirty_tex:
		_dirty_tex = false
		cell_tex.update(cell_img)
	_t += delta
	# one loop flickers every torch, held or on the wall (cheaper than a script per light)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.5
		flicker_lights.clear()
		for n in get_tree().get_nodes_in_group(&"flicker"):
			flicker_lights.append(n as OmniLight3D)
		var world_node := get_parent()
		if map != null and world_node != null and world_node.get(&"sim") != null:
			for wt in get_tree().get_nodes_in_group(&"wall_torches"):
				if is_instance_valid(wt):
					var c := map.cell_of((wt as Node3D).global_position)
					if world_node.sim.gas_at(c) > 0.14 or world_node.sim.surface_at(c) in [&"oil", &"web"]:
						world_node.sim.ignite(c, 3)
	for i in flicker_lights.size():
		var l := flicker_lights[i]
		if is_instance_valid(l):
			if not l.has_meta(&"base"):
				l.set_meta(&"base", l.light_energy)
			var n := sin(_t * 9.1 + i * 1.7) * 0.5 + sin(_t * 23.3 + i * 4.1) * 0.3 + sin(_t * 3.3 + i) * 0.2
			l.light_energy = l.get_meta(&"base", 1.4) * (1.0 + n * 0.12)


# --- the rock ---------------------------------------------------------------------

func _build_cave() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.018
	noise.fractal_octaves = 5
	var img := noise.get_seamless_image(256, 256)
	var relief := noise.get_seamless_image(256, 256)
	relief.convert(Image.FORMAT_RGBA8)
	relief.bump_map_to_normal_map(5.0)
	relief.generate_mipmaps()
	img.generate_mipmaps()
	stone = ShaderMaterial.new()
	stone.shader = CAVE_SHADER
	stone.set_shader_parameter(&"noise_tex", ImageTexture.create_from_image(img))
	stone.set_shader_parameter(&"relief_tex", ImageTexture.create_from_image(relief))
	stone.set_shader_parameter(&"cell_map", cell_tex)
	stone.set_shader_parameter(&"map_size", float(DungeonMap.SIZE))
	_growth = ShaderMaterial.new()
	_growth.shader = FLORA_SHADER
	await _step(0.4)
	if breathe.is_valid():
		mesher.breathe = func(f: float) -> void: await _step(lerpf(0.4, 0.7, f))
	var rock := await mesher.build(flora.glows)
	var n := 0
	for key: Vector2i in rock:
		n += 1
		if n % 12 == 0:
			await _step(lerpf(0.7, 0.8, float(n) / rock.size()))
		var mi := MeshInstance3D.new()
		mi.mesh = rock[key].mesh
		mi.material_override = stone
		_chunk(key).add_child(mi)
		var body := StaticBody3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(rock[key].faces)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		add_child(body)
	var grown := flora.meshes()
	for key: Vector2i in grown:
		var mi := MeshInstance3D.new()
		mi.mesh = grown[key]
		mi.material_override = _growth
		_chunk(key).add_child(mi)


func _chunk(key: Vector2i) -> Node3D:
	if not chunk_nodes.has(key):
		var n := Node3D.new()
		n.name = "Chunk_%d_%d" % [key.x, key.y]
		add_child(n)
		chunk_nodes[key] = n
	return chunk_nodes[key]


# --- water, grass, hay ---------------------------------------------------------------

## A sheet over every wet cell and its neighbours; the sunken floor cuts the shoreline.
func _build_water() -> void:
	var wet := {}
	for y in map.h:
		for x in map.w:
			if map.at(Vector2i(x, y)) not in [DungeonMap.T.WATER, DungeonMap.T.DEEP_WATER]:
				continue
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					wet[Vector2i(x + dx, y + dy)] = true
	if wet.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var S := DungeonMap.CELL
	var Y := DungeonMap.WATER_Y
	for c: Vector2i in wet:
		var a := Vector3(c.x * S, Y, c.y * S)
		var b := a + Vector3(S, 0, 0)
		var d := a + Vector3(0, 0, S)
		var e := a + Vector3(S, 0, S)
		for v: Vector3 in [a, b, e, a, e, d]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_special_surfaces() -> void:
	var S := DungeonMap.CELL
	var lava_st := SurfaceTool.new()
	lava_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_lava := false
	var lava_lights := 0
	for y in map.h:
		for x in map.w:
			var c := Vector2i(x, y)
			var t := map.at(c)
			var wy := map.height_at(map.world_of(c))
			if t == DungeonMap.T.LAVA:
				has_lava = true
				var ly := wy + 0.05
				var a := Vector3(x * S, ly, y * S)
				var b := a + Vector3(S, 0, 0)
				var d := a + Vector3(0, 0, S)
				var e := a + Vector3(S, 0, S)
				for v: Vector3 in [a, b, e, a, e, d]:
					lava_st.set_normal(Vector3.UP)
					lava_st.add_vertex(v)
				if lava_lights < 6 and (x + y) % 5 == 0:
					lava_lights += 1
					var l := OmniLight3D.new()
					l.light_color = Color("ff6418")
					l.light_energy = 1.6
					l.omni_range = 8.0
					l.position = map.world_of(c) + Vector3.UP * 0.9
					add_child(l)
					decor.append(l)
			elif t == DungeonMap.T.BRIDGE:
				var bridge := Node3D.new()
				bridge.position = Vector3((x + 0.5) * S, wy, (y + 0.5) * S)
				Look.part(bridge, Look.box(Vector3(S * 0.96, 0.22, S * 0.96)), Props.WOOD_DARK, Vector3(0, -0.06, 0))
				Look.bake(bridge, "", 0.01)
				var body := StaticBody3D.new()
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(S, 0.25, S)
				cs.shape = bs
				body.position = Vector3(0, -0.06, 0)
				body.add_child(cs)
				bridge.add_child(body)
				add_child(bridge)
				specials[c] = bridge
				decor.append(bridge)
	if has_lava:
		var mi := MeshInstance3D.new()
		mi.mesh = lava_st.commit()
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color("ff5c18")
		lm.emission_enabled = true
		lm.emission = Color("ff7a22")
		lm.emission_energy_multiplier = 2.4
		mi.material_override = lm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		decor.append(mi)


func _build_grass() -> void:
	var spots: Array[Transform3D] = []
	var owners: Array[Vector2i] = []
	for y in map.h:
		for x in map.w:
			var c := Vector2i(x, y)
			if map.at(c) != DungeonMap.T.GRASS:
				continue
			for i in 2:
				var p := map.world_of(c) + Vector3(map.rng.randf_range(-0.55, 0.55), 0, map.rng.randf_range(-0.55, 0.55))
				p.y = map.height_at(p) - 0.03
				var s := map.rng.randf_range(0.5, 1.1)
				spots.append(Transform3D(Basis(Vector3.UP, map.rng.randf() * TAU).scaled(Vector3(s, s * map.rng.randf_range(0.7, 1.5), s)), p))
				owners.append(c)
	if spots.is_empty():
		return
	grass_mm = MultiMesh.new()
	grass_mm.transform_format = MultiMesh.TRANSFORM_3D
	grass_mm.mesh = _tuft_mesh()
	grass_mm.instance_count = spots.size()
	for i in spots.size():
		grass_mm.set_instance_transform(i, spots[i])
		if not grass_of.has(owners[i]):
			grass_of[owners[i]] = []
		grass_of[owners[i]].append(i)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = grass_mm
	var mat := ShaderMaterial.new()
	mat.shader = GRASS_SHADER
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

## Three crossed cards; the shader cuts blades out of them.
func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := k * PI / 3.0
		var d := Vector3(cos(a), 0, sin(a)) * 0.32
		var v := [-d, d, d + Vector3.UP * 0.45, -d + Vector3.UP * 0.45]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[i])
			st.add_vertex(v[i])
	return st.commit()


func _build_hay() -> void:
	for y in map.h:
		for x in map.w:
			var c := Vector2i(x, y)
			if map.at(c) == DungeonMap.T.HAY and map.rng.randf() < 0.045:
				var b := Node3D.new()
				var heap := Flora.new()
				heap.setup(map, mesher)
				heap.rng.seed = hash(c)
				heap.haystack(Vector3.ZERO)
				for m: ArrayMesh in heap.meshes().values():
					var part := MeshInstance3D.new()
					part.mesh = m
					part.material_override = _growth
					b.add_child(part)
				b.position = map.world_of(c)
				add_child(b)
				bales[c] = b
				decor.append(b)


# --- doors, torches, lights --------------------------------------------------------

## Doors, vaults, hidden ways and cave-ins: each a Doorway filling its throat.
func _build_doors() -> void:
	var world := get_parent()
	for d: Dictionary in map.doors:
		var locked := bool(d.get("locked", false))
		var way := Doorway.make(world, map, d, &"vault" if locked else &"wood")
		add_child(way)
		decor.append(way)
		way.set_meta(&"open", 0.0)
		way.set_meta(&"centre", way.position)
		way.set_meta(&"cells", d.cells)
		way.set_meta(&"locked", locked)
		if locked:
			add_child(VaultDoor.make(way, way.position, way.rotation.y, way.half, int(d.get("vault_idx", -1))))
		for c: Vector2i in d.cells:
			doors[c] = way
	for pair: Array in [[map.secret_doors, &"secret"], [map.cracked_walls, &"cracked"]]:
		for d: Dictionary in pair[0]:
			var way := Doorway.make(world, map, d, pair[1])
			add_child(way)
			decor.append(way)
			for c: Vector2i in d.cells:
				specials[c] = way


## Doors swing open towards whoever is near. `near` is a list of world positions.
func update_doors(near: PackedVector3Array, delta: float) -> void:
	var done := {}
	for c: Vector2i in doors:
		var d: Doorway = doors[c]
		if done.has(d):
			continue
		done[d] = true
		var centre: Vector3 = d.get_meta(&"centre")
		var want := 0.0
		if d.get_meta(&"locked", false):
			continue
		for p in near:
			if Vector2(p.x - centre.x, p.z - centre.z).length() < 2.8:
				want = 1.0
				break
		var o: float = d.get_meta(&"open")
		if o == want:
			continue
		o = move_toward(o, want, delta * 3.0)
		d.set_meta(&"open", o)
		for leaf: Array in d.leaves:
			(leaf[0] as Node3D).rotation.y = float(leaf[1]) * ease(o, -2.0) * PI * 0.55


## Burnt through: the leaves drop, the stone round them stays.
func _door_falls(d: Doorway) -> void:
	for leaf: Array in d.leaves:
		var hinge: Node3D = leaf[0]
		var tw := create_tween()
		tw.tween_property(hinge, ^"rotation:x", PI / 2, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_property(hinge, ^"scale", Vector3(1, 0.2, 1), 0.6)
		tw.tween_callback(hinge.queue_free)
	d.leaves = []


## Iron sconces driven into the rock of the halls and camps, where people live.
func _plan_torches() -> void:
	var want := {&"start": 3, &"shrine": 2, &"larder": 2, &"camp": 2, &"hall": 2}
	for room in map.rooms:
		var from := map.world_of(room.centre) + Vector3.UP * 2.2
		var base := flora.rng.randf() * TAU
		for i: int in want.get(room.kind, 0):
			var hit := flora.wall_point(from, base + TAU * i / want[room.kind])
			if hit.is_empty():
				continue
			var n: Vector3 = hit[1]
			n.y = 0.0
			if n.length() < 0.3:
				continue
			n = n.normalized()
			var wt := WallTorch.new()
			wt.view = self
			wt.position = hit[0] + n * 0.06
			# -Z away from the room, so the sconce's +Z faces into it
			wt.basis = Basis.looking_at(-n, Vector3.UP)
			var s := Props.sconce()
			wt.add_child(s)
			wt.add_to_group(&"interact")
			wt.add_to_group(&"wall_torches")
			add_child(wt)
			decor.append(wt)
			for l: OmniLight3D in s.find_children("*", "OmniLight3D", true, false):
				l.set_meta(&"base", l.light_energy)
				flicker_lights.append(l)
				wt.lights.append(l)


func _build_fires() -> void:
	for p in flora.fires:
		for i in 3:
			var q := QuadMesh.new()
			q.size = Vector2(0.75, 1.15)
			var f := MeshInstance3D.new()
			f.mesh = q
			f.material_override = Look.flame()
			f.position = p + Vector3(cos(i * 2.1) * 0.18, 0.45, sin(i * 2.1) * 0.18)
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(f)
			decor.append(f)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.22)
		l.light_energy = 2.2
		l.omni_range = 10.0
		l.position = p + Vector3.UP * 0.8
		l.add_to_group(&"flicker")
		add_child(l)
		decor.append(l)


class WallTorch extends Node3D:
	var view: DungeonView
	var interact_reach := 2.8
	var lights: Array[OmniLight3D] = []

	func prompt(_p: Player) -> String:
		return "[E] take torch"

	func interact(p: Player) -> void:
		if view:
			for l in lights:
				view.flicker_lights.erase(l)
			view.decor.erase(self)
		p.hold(Props.torch(true))
		Sfx.play(&"ui_pick", -2.0, 1.1)
		queue_free()


func _build_shafts() -> void:
	for s: Dictionary in flora.shafts:
		var m := CylinderMesh.new()
		m.top_radius = s.radius * 0.45
		m.bottom_radius = s.radius
		m.height = s.height
		m.cap_top = false
		m.cap_bottom = false
		m.radial_segments = 24
		var mi := MeshInstance3D.new()
		mi.mesh = m
		var mat := ShaderMaterial.new()
		mat.shader = SHAFT_SHADER
		var col: Color = s.color
		mat.set_shader_parameter(&"tint", Vector3(col.r, col.g, col.b))
		mi.material_override = mat
		mi.position = s.pos + Vector3.UP * s.height * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		decor.append(mi)
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 1.1
		l.omni_range = 8.0
		l.position = s.pos + Vector3.UP * 3.0
		add_child(l)
		decor.append(l)


## Spores and fireflies drifting in each cavern, in its own colour.
func _build_motes() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.045, 0.045)
	for s: Dictionary in flora.motes:
		var half_h: float = s.get("half_h", 2.0)
		var p := CPUParticles3D.new()
		p.amount = clampi(int(s.radius * 3.5), 35, 90)
		p.lifetime = 9.0
		p.preprocess = 9.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(s.radius, half_h, s.radius)
		p.gravity = Vector3(0, 0.015, 0)
		p.initial_velocity_min = 0.03
		p.initial_velocity_max = 0.18
		p.spread = 180.0
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = s.color
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		p.mesh = q
		p.material_override = mat
		p.position = s.pos
		p.custom_aabb = AABB(Vector3(-s.radius - 1, -half_h - 1, -s.radius - 1), Vector3(s.radius * 2 + 2, half_h * 2 + 3, s.radius * 2 + 2))
		add_child(p)
		decor.append(p)
