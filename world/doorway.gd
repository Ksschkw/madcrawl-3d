class_name Doorway
extends Node3D
## A way through, closed properly: a wall of laid stone filling the throat from rock to rock,
## and in it a pair of wooden leaves, a vault's iron doors, a hidden stone slab, or (for a
## cave-in) a heap of boulders. Local X runs across the passage, local Z along it.

const DOOR_H := 2.6           ## height of the opening
const COURSE := 0.46

var world: Node
var cells: Array = []
var kind: StringName = &"wood"
var half := 1.0               ## half the opening
var interact_reach := 2.2
var leaves: Array = []        ## [hinge Node3D, +1 / -1]
var _slab: Node3D
var _body: StaticBody3D
var _gone := false
var _glow: Array[ShaderMaterial] = []  ## lit until you have been through
var _side := 0.0              ## which side of it you were last seen on, close by

static var _rocks: Array[ArrayMesh] = []


## `record` is one of the map's door records: pos, dir, half (to the rock), dw, cells.
static func make(w: Node, map: DungeonMap, record: Dictionary, the_kind: StringName) -> Doorway:
	var d := Doorway.new()
	d.world = w
	d.kind = the_kind
	d.cells = record.cells
	d.half = float(record.get("dw", 2.0)) * 0.5
	var pos: Vector2 = record.pos
	var dir: Vector2 = record.dir
	d.position = Vector3(pos.x, map.sample(map.floor_f, pos.x, pos.y), pos.y)
	d.rotation.y = atan2(dir.x, dir.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pos)
	var reach := float(record.half) + 0.7
	var high := clampf(map.sample(map.ceil_f, pos.x, pos.y) - d.position.y + 0.4, 4.2, 7.5)
	var room := map.room_at(Vector2i(pos))
	var stone: Color = (room.get("color", Color(0.38, 0.33, 0.30)) as Color).lerp(Color(0.34, 0.31, 0.31), 0.55)
	match the_kind:
		&"cracked":
			d._rockfall(rng, stone, reach, high)
		_:
			d._masonry(rng, stone, reach, high)
			if the_kind == &"secret":
				d._secret(rng, stone)
			else:
				d._leaves(rng, the_kind == &"vault")
				d._beckon(the_kind == &"vault")
	return d


# --- not yet been through ----------------------------------------------------------------

## A faint rim of light on both faces, gone for good once you have passed. Hidden ways and
## cave-ins get none: that would give them away.
func _beckon(vault: bool) -> void:
	var card := Vector2(half * 2.0 + 1.2, DOOR_H + 0.7)
	for face: float in [-0.36, 0.36]:
		var quad := QuadMesh.new()
		quad.size = card
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/door_glow.gdshader")
		mat.set_shader_parameter(&"card", card)
		mat.set_shader_parameter(&"opening", Vector2(half * 2.0, DOOR_H))
		if vault:
			mat.set_shader_parameter(&"colour", Color(0.55, 0.8, 1.0))
		var glow := MeshInstance3D.new()
		glow.mesh = quad
		glow.material_override = mat
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow.position = Vector3(0, card.y * 0.5, face)
		add_child(glow)
		_glow.append(mat)


func _process(delta: float) -> void:
	if _glow.is_empty():
		set_process(false)
		return
	var p: Node3D = world.get(&"player") if world else null
	if p == null or not is_instance_valid(p):
		return
	var at := to_local(p.global_position)
	# been through: seen close on one side of the leaves and then on the other
	if absf(at.x) > half + 0.4 or absf(at.z) > 2.6:
		_side = 0.0
		return
	if absf(at.z) < 0.15:
		return
	var side := signf(at.z)
	if _side != 0.0 and side != _side:
		_dim()
	_side = side


func _dim() -> void:
	var mats := _glow.duplicate()
	_glow.clear()
	var tw := create_tween().set_parallel()
	for mat: ShaderMaterial in mats:
		tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"power", v), 1.0, 0.0, 1.2)


# --- the wall around the opening -------------------------------------------------------

func _masonry(rng: RandomNumberGenerator, stone: Color, reach: float, high: float) -> void:
	var wall := Node3D.new()
	add_child(wall)
	var y := 0.0
	var row := 0
	while y < high:
		var x := -reach - (0.35 if row % 2 else 0.0)
		while x < reach:
			var w := rng.randf_range(0.55, 0.95)
			var a := x
			var b := minf(x + w, reach)
			x = b
			# the opening is left clear; a stone that would cross its edge is cut to it
			if y < DOOR_H - 0.01 and b > -half and a < half:
				if a < -half:
					b = -half
				elif b > half:
					a = half
				else:
					continue
			if b - a < 0.12:
				continue
			Look.part(wall, Look.box(Vector3(b - a - 0.035, COURSE - 0.035, rng.randf_range(0.5, 0.66))), _shade(stone, rng),
					Vector3((a + b) * 0.5, y + COURSE * 0.5, rng.randf_range(-0.035, 0.035)), Vector3(0, rng.randf_range(-0.02, 0.02), rng.randf_range(-0.015, 0.015)))
		y += COURSE
		row += 1
	# jambs, a lintel with a keystone, and a worn sill
	var dressed := stone.lightened(0.14)
	for s: float in [-1.0, 1.0]:
		var jy := 0.0
		var i := 0
		while jy < DOOR_H - 0.1:
			var h := minf(0.52, DOOR_H - jy)
			Look.part(wall, Look.box(Vector3(0.38 if i % 2 else 0.3, h - 0.03, 0.78)), _shade(dressed, rng), Vector3(s * (half + 0.13), jy + h * 0.5, 0))
			jy += h
			i += 1
	Look.part(wall, Look.box(Vector3(half * 2.0 + 0.95, 0.36, 0.82)), dressed, Vector3(0, DOOR_H + 0.18, 0))
	Look.part(wall, Look.box(Vector3(0.42, 0.56, 0.88)), dressed.lightened(0.08), Vector3(0, DOOR_H + 0.26, 0))
	Look.part(wall, Look.box(Vector3(half * 2.0, 0.08, 0.7)), stone.darkened(0.25), Vector3(0, 0.03, 0))
	Look.bake(wall, "", 0.012)
	_body = StaticBody3D.new()
	add_child(_body)
	var side := reach - half
	for s: float in [-1.0, 1.0]:
		_block(_body, Vector3(side, high, 0.6), Vector3(s * (half + side * 0.5), high * 0.5, 0))
	_block(_body, Vector3(half * 2.0, high - DOOR_H, 0.6), Vector3(0, DOOR_H + (high - DOOR_H) * 0.5, 0))


func _block(body: StaticBody3D, size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)


static func _shade(c: Color, rng: RandomNumberGenerator) -> Color:
	# a handful of shades only, so the toon materials are shared
	return c.darkened(0.18) if rng.randf() < 0.3 else (c.lightened(0.07) if rng.randf() < 0.35 else c)


# --- what stands in the opening ---------------------------------------------------------

func _leaves(rng: RandomNumberGenerator, vault: bool) -> void:
	var two := half > 0.9
	var w := half if two else half * 2.0
	var wood := Color("34363d") if vault else Props.WOOD_DARK.lightened(0.04)
	var iron := Props.BRASS if vault else Props.IRON
	for n in (2 if two else 1):
		var side := 1.0 if n == 0 else -1.0       # which jamb it hangs from
		var hinge := Node3D.new()
		hinge.position = Vector3(-half * side, 0, 0)
		add_child(hinge)
		var slab := Node3D.new()
		hinge.add_child(slab)
		var planks := maxi(2, int(w / 0.3))
		var pw := w / planks
		for i in planks:
			var top := DOOR_H - 0.06 - rng.randf() * 0.04
			Look.part(slab, Look.box(Vector3(pw - 0.022, top, 0.13)), wood.lightened(0.05 * (i % 3)), Vector3(side * pw * (i + 0.5), top * 0.5 + 0.02, 0))
		for y: float in [0.34, 1.34, 2.28]:
			Look.part(slab, Look.box(Vector3(w - 0.04, 0.13, 0.17)), iron, Vector3(side * w * 0.5, y, 0))
			for i in planks:
				for z: float in [-0.095, 0.095]:
					Look.part(slab, Look.ball(0.032), iron.lightened(0.25), Vector3(side * pw * (i + 0.5), y, z))
		# a ring to pull, on both faces, by the meeting edge
		for z: float in [-0.12, 0.12]:
			Look.part(slab, Look.cyl(0.1, 0.1, 0.035, 10), iron, Vector3(side * (w - 0.18), 1.12, z), Vector3(PI * 0.5, 0, 0))
			Look.part(slab, Look.cyl(0.062, 0.062, 0.045, 10), wood, Vector3(side * (w - 0.18), 1.12, z), Vector3(PI * 0.5, 0, 0))
		if vault and n == 0:
			for z: float in [-0.13, 0.13]:
				Look.part(slab, Look.box(Vector3(0.34, 0.42, 0.07)), Props.BRASS, Vector3(side * (w - 0.04), 1.55, z))
				Look.part(slab, Look.ball(0.055), Color("ffb040"), Vector3(side * (w - 0.04), 1.6, z * 1.3), Vector3.ZERO, 2.5)
		Look.bake(slab, "", 0.009)
		leaves.append([hinge, side])


func _secret(rng: RandomNumberGenerator, stone: Color) -> void:
	_slab = Node3D.new()
	add_child(_slab)
	var y := 0.0
	var row := 0
	while y < DOOR_H - 0.05:
		var x := -half
		while x < half - 0.05:
			var w := minf(rng.randf_range(0.5, 0.85), half - x)
			Look.part(_slab, Look.box(Vector3(w - 0.035, COURSE - 0.035, rng.randf_range(0.46, 0.54))), _shade(stone, rng),
					Vector3(x + w * 0.5, y + COURSE * 0.5, 0))
			x += w
		y += COURSE
		row += 1
	# the tell: one stone that sits proud of the rest, rubbed pale by hands
	for z: float in [-0.3, 0.3]:
		Look.part(_slab, Look.box(Vector3(0.24, 0.2, 0.1)), stone.lightened(0.3), Vector3(half * 0.45, 1.15, z))
	Look.bake(_slab, "", 0.01)
	var body := StaticBody3D.new()
	_slab.add_child(body)
	_block(body, Vector3(half * 2.0, DOOR_H, 0.55), Vector3(0, DOOR_H * 0.5, 0))
	add_to_group(&"interact")


# --- the cave-in ------------------------------------------------------------------------

## A boulder: an icosahedron knocked about, flat faced.
static func _rock(i: int) -> ArrayMesh:
	if _rocks.is_empty():
		var t := (1.0 + sqrt(5.0)) * 0.5
		var verts := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
				Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
		var faces := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
				3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for v in 4:
			var pts: Array[Vector3] = []
			for p: Vector3 in verts:
				pts.append(p.normalized() * rng.randf_range(0.72, 1.18))
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(-1)
			for f in faces.size() / 3:
				for k: int in [0, 2, 1]:
					st.add_vertex(pts[faces[f * 3 + k]])
			st.generate_normals()
			_rocks.append(st.commit())
	return _rocks[i % _rocks.size()]


func _rockfall(rng: RandomNumberGenerator, stone: Color, reach: float, high: float) -> void:
	_slab = Node3D.new()
	add_child(_slab)
	var y := 0.0
	var row := 0
	while y < high:
		var size := 0.62 if row < 2 else (0.55 if row < 4 else 0.45)
		var x := -reach + rng.randf_range(0.0, 0.3)
		while x < reach:
			var s := size * rng.randf_range(0.75, 1.2)
			Look.part(_slab, _rock(rng.randi() % 4), _shade(stone, rng), Vector3(x, y + s * 0.55, rng.randf_range(-0.22, 0.22)),
					Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)).scale = Vector3(s, s * rng.randf_range(0.7, 1.0), s * 0.8)
			x += s * 1.25
		y += size * 1.05
		row += 1
	# a line of warm light through the gaps says there is something behind
	for i in 4:
		Look.part(_slab, Look.box(Vector3(0.05, 0.5, 0.06)), Color("ffb648"), Vector3(rng.randf_range(-0.5, 0.5) + (i - 1.5) * 0.12, 0.4 + i * 0.4, 0.0),
				Vector3(0, 0, rng.randf_range(-0.7, 0.7)), 2.0)
	Look.bake(_slab, "", 0.012)
	var body := StaticBody3D.new()
	_slab.add_child(body)
	_block(body, Vector3(reach * 2.0, high, 0.9), Vector3(0, high * 0.5, 0))


# --- opening ----------------------------------------------------------------------------

func prompt(_p: Player) -> String:
	return "" if _gone else "[E] Push the loose stone"


func interact(p: Player) -> void:
	if _gone or kind != &"secret":
		return
	p.said.emit("A hidden way grinds open!")
	open_up()


## A hidden door sinks into the floor; a cave-in bursts apart. Either way the cells are floor now.
func open_up() -> void:
	if _gone:
		return
	_gone = true
	remove_from_group(&"interact")
	var map: DungeonMap = world.map
	for c: Vector2i in cells:
		if map.at(c) in [DungeonMap.T.CRACKED, DungeonMap.T.SECRET_DOOR]:
			map.put(c, DungeonMap.T.FLOOR)
		var astar: AStarGrid2D = world.get(&"astar")
		if astar and astar.is_in_boundsv(c):
			astar.set_point_solid(c, not map.walkable(c))
	if _slab == null:
		return
	Sfx.at(&"stone", global_position, 2.0, 0.7)
	for body in _slab.find_children("*", "StaticBody3D", true, false):
		body.queue_free()
	var tw := _slab.create_tween()
	if kind == &"secret":
		tw.tween_property(_slab, ^"position:y", -DOOR_H - 0.1, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	else:
		tw.tween_property(_slab, ^"scale", Vector3(1.12, 0.12, 1.5), 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_slab, ^"position:y", -0.15, 0.45)
		tw.tween_interval(5.0)
		tw.tween_property(_slab, ^"position:y", -1.2, 1.5)
	tw.tween_callback(_slab.queue_free)
