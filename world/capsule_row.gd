class_name CapsuleRow
extends Node3D
## The rows of green growing capsules high on the walls of the room every floor starts in. One in
## the lowest row is yours: it cracks, bursts, and you drop out of it (see ui/arrival.gd). The
## rest keep the others, asleep, far too high to reach. The ironwork is a Meshy model; the glass,
## the green and the breaking are made here, because a painted mesh cannot break.
##
## Only your capsule is built in full. All the others are a handful of MultiMeshes (a low model,
## one dark sleeper shape), so a whole wall of them costs about as much as one.

const MODEL := "res://world/models/capsule.glb"
const FAR_MODEL := "res://world/models/capsule_low.glb"
const PITCH := 1.24             ## capsule to capsule along a row: shoulder to shoulder
const TIERS: Array[float] = [3.9, 7.6, 11.3]     ## the foot of each row above the floor
const OUT := 0.66               ## how far a capsule's middle stands off the rock
const DROP := 2.7               ## how far out from yours you come down
const WIDTH := 0.85             ## the model is narrowed to this: its ring then holds the glass
const HEIGHT := 3.46            ## the whole capsule, foot to cap (tools/art/capsule.py prints these)
const GLASS_R := 0.47
const GLASS_LOW := 0.73         ## where the glass starts and ends
const GLASS_HIGH := 2.53
const GREEN := Color(0.35, 1.0, 0.5)

var mine: Dictionary = {}
var _cracks: Node3D
var _drop := DROP
var _up := 0.0                  ## how far your capsule is above the floor


## A capsule standing at `at` under `parent`: {root, glass, gleam}. `number` is stencilled on its foot.
static func pod(parent: Node3D, at: Vector3, number: int) -> Dictionary:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	_ironwork(root)

	var high := GLASS_HIGH - GLASS_LOW
	# the lit wall of the vat behind the sleeper, so the shape inside reads dark against it; only
	# the back half, so you can see out from inside
	var back := MeshInstance3D.new()
	back.mesh = _back_wall()
	back.material_override = _flat(Color(0.2, 0.55, 0.3), false, BaseMaterial3D.CULL_DISABLED)
	root.add_child(back)

	var glass := Node3D.new()
	root.add_child(glass)
	var shell := CylinderMesh.new()
	shell.top_radius = GLASS_R
	shell.bottom_radius = GLASS_R
	shell.height = high
	shell.radial_segments = 20
	shell.cap_top = false
	shell.cap_bottom = false
	var tube := MeshInstance3D.new()
	tube.mesh = shell
	tube.position = Vector3(0, GLASS_LOW + high * 0.5, 0)
	# both sides: you look out through it before you break it
	tube.material_override = _flat(Color(0.45, 1.0, 0.6, 0.14), true, BaseMaterial3D.CULL_DISABLED)
	glass.add_child(tube)
	# reflections: an outside thing, put away while you are looking out from within
	var gleam := Node3D.new()
	glass.add_child(gleam)
	for shine: Array in [[-0.27, 0.05, 1.45, 0.4], [-0.18, 0.022, 1.0, 0.28], [0.29, 0.03, 0.8, 0.22]]:
		var x: float = shine[0]
		var strip := MeshInstance3D.new()
		strip.mesh = Look.box(Vector3(shine[1], shine[2], 0.008))
		strip.material_override = _flat(Color(0.85, 1.0, 0.9, shine[3]), true)
		strip.position = Vector3(x, 1.63, -sqrt(GLASS_R * GLASS_R - x * x) - 0.008)
		strip.rotation.y = -asin(x / GLASS_R)
		gleam.add_child(strip)

	var bubbles := CPUParticles3D.new()
	bubbles.mesh = Look.ball(0.022)
	bubbles.material_override = _flat(Color(0.75, 1.0, 0.8, 0.75), true)
	bubbles.amount = 14
	bubbles.lifetime = 2.8
	bubbles.preprocess = 2.8
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bubbles.emission_box_extents = Vector3(0.28, 0.05, 0.25)
	bubbles.direction = Vector3.UP
	bubbles.spread = 6.0
	bubbles.gravity = Vector3.ZERO
	bubbles.initial_velocity_min = 0.42
	bubbles.initial_velocity_max = 0.66
	bubbles.scale_amount_min = 0.5
	bubbles.position = Vector3(0, GLASS_LOW + 0.05, 0)
	glass.add_child(bubbles)

	var tag := Label3D.new()
	tag.text = "MC-%03d" % number
	tag.font = GameTheme.TITLE
	tag.font_size = 48
	tag.pixel_size = 0.0022
	tag.modulate = Color("f0e2b0")
	tag.outline_modulate = Color("140d06")
	tag.outline_size = 14
	tag.position = Vector3(0, 0.34, -0.9)
	tag.rotation.y = PI
	root.add_child(tag)
	return {"root": root, "glass": glass, "gleam": gleam}


## The iron of one capsule, open at the front.
static func _ironwork(root: Node3D) -> void:
	var scene: Node3D = (load(MODEL) as PackedScene).instantiate()
	scene.scale = Vector3(WIDTH, 1.0, WIDTH)
	root.add_child(scene)
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = Look.ink(0.012)


## A half round wall standing behind whoever is in the glass.
static var _wall: ArrayMesh

static func _back_wall() -> ArrayMesh:
	if _wall:
		return _wall
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := GLASS_R - 0.03
	for k in 12:
		var a := -PI * 0.5 + PI * k / 12.0
		var b := -PI * 0.5 + PI * (k + 1) / 12.0
		var la := Vector3(sin(a) * r, GLASS_LOW, cos(a) * r)
		var lb := Vector3(sin(b) * r, GLASS_LOW, cos(b) * r)
		var up := Vector3(0, GLASS_HIGH - GLASS_LOW, 0)
		for v: Vector3 in [la, lb, la + up, lb, lb + up, la + up]:
			st.add_vertex(v)
	_wall = st.commit()
	return _wall


## Freezes a body part of the way through one of its clips.
static func pose(body: PlayerBody, clip: StringName, at: float) -> void:
	var path := "m/%s" % clip
	if not body.anims.has_animation(path):
		return
	body.anims.play(path)
	body.anims.seek(minf(at, body.anims.get_animation(path).length), true)
	body.anims.pause()


## One of the others: a dark shape hanging in the green.
static func sleeper(into: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _sleeper_dude()
	mi.material_override = _flat(Color(0.03, 0.12, 0.07), false)
	into.add_child(mi)


static var _shape: ArrayMesh

static func _sleeper_shape() -> ArrayMesh:
	if _shape:
		return _shape
	var st := SurfaceTool.new()
	for part: Array in [
			[Look.ball(0.15), Vector3(0, 2.14, 0), 0.0], [Look.cyl(0.05, 0.06, 0.12, 6), Vector3(0, 1.98, 0), 0.0],
			[Look.cyl(0.25, 0.14, 0.52, 8), Vector3(0, 1.69, 0), 0.0], [Look.cyl(0.14, 0.18, 0.2, 8), Vector3(0, 1.36, 0), 0.0],
			[Look.cyl(0.085, 0.065, 0.5, 6), Vector3(-0.1, 1.08, 0), -0.04], [Look.cyl(0.085, 0.065, 0.5, 6), Vector3(0.1, 1.08, 0), 0.04],
			[Look.cyl(0.062, 0.045, 0.42, 6), Vector3(-0.13, 0.95, 0.03), -0.06], [Look.cyl(0.062, 0.045, 0.42, 6), Vector3(0.13, 0.95, 0.03), 0.06],
			[Look.cyl(0.065, 0.055, 0.42, 6), Vector3(-0.29, 1.69, 0), -0.34], [Look.cyl(0.065, 0.055, 0.42, 6), Vector3(0.29, 1.69, 0), 0.34],
			[Look.cyl(0.052, 0.038, 0.4, 6), Vector3(-0.37, 1.34, 0), -0.12], [Look.cyl(0.052, 0.038, 0.4, 6), Vector3(0.37, 1.34, 0), 0.12]]:
		st.append_from(part[0], 0, Transform3D(Basis(Vector3.BACK, part[2]), part[1]))
	_shape = st.commit()
	return _shape


static func _flat(c: Color, clear: bool, cull := BaseMaterial3D.CULL_BACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = cull
	if clear:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Where the capsules go: along the start room's walls, the half of it behind the way onward.
## Returns {spots: [{at, out}] with yours first (at is on the floor, under the capsule; out is the
## flat way into the room), face, land (where you come down), floor}.
static func plan(map: DungeonMap) -> Dictionary:
	var start := map.world_of(map.start)
	var room: Dictionary = {}
	for r: Dictionary in map.rooms:
		if r.kind == &"start":
			room = r
	var centre := Vector3(room.pos.x, 0.0, room.pos.y) if room else Vector3(start.x, 0.0, start.z)
	var reach: float = (float(room.r) if room else 5.0) * 1.1
	var floor_y := map.height_at(start)
	var back := Vector3(0, 0, 1)
	if map.critical.size() > 1:
		var to := start - map.world_of(map.rooms[map.critical[1]].centre)
		back = Vector3(to.x, 0, to.z).normalized()

	# yours: as near the very back as there is rock to hang it on and floor to drop to
	var first := {}
	var turn := 0.0
	for k in 72:
		var a := ceilf(k / 2.0) * TAU / 72.0 * (1.0 if k % 2 == 1 else -1.0)
		var spot := _against_wall(map, centre, back.rotated(Vector3.UP, a), reach, floor_y)
		if spot and map.walkable(map.cell_of(spot.at + spot.out * 1.6)):
			first = spot
			turn = a
			break
	if first.is_empty():
		first = {"at": Vector3(start.x, floor_y, start.z), "out": -back}
	var spots: Array = [first]
	# then outwards to both sides until the arc is used up
	for side: float in [-1.0, 1.0]:
		var last: Vector3 = first.at
		var a := turn
		while absf(a - turn) < PI and absf(a) < PI * 0.62:
			a += side * 0.02
			var spot := _against_wall(map, centre, back.rotated(Vector3.UP, a), reach, floor_y)
			if spot and (spot.at as Vector3).distance_to(last) >= PITCH:
				spots.append(spot)
				last = spot.at
	var out: Vector3 = first.out
	var drop := DROP
	while drop > 1.3 and not map.walkable(map.cell_of(first.at + out * drop)):
		drop -= 0.2
	var land: Vector3 = first.at + out * drop
	land.y = map.height_at(land)
	return {"spots": spots, "face": out, "land": land, "floor": floor_y}


## The place for a capsule against the rock in direction `dir` from `centre`, or nothing where the
## wall there is a way out.
static func _against_wall(map: DungeonMap, centre: Vector3, dir: Vector3, reach: float, floor_y: float) -> Dictionary:
	var far := 1.0
	while far < reach + 0.3:
		if map.sample(map.sdf, centre.x + dir.x * far, centre.z + dir.z * far) >= 0.0:
			break
		far += 0.1
	if far >= reach:
		return {}
	var wall := centre + dir * far
	# straight off the rock, so that a flat wall carries a straight row
	var slope := Vector3(map.sample(map.sdf, wall.x + 0.4, wall.z) - map.sample(map.sdf, wall.x - 0.4, wall.z), 0.0,
			map.sample(map.sdf, wall.x, wall.z + 0.4) - map.sample(map.sdf, wall.x, wall.z - 0.4))
	var out := -slope.normalized() if slope.length() > 0.01 else -dir
	var at := wall + out * OUT
	at.y = floor_y
	return {"at": at, "out": out}


static func make(map: DungeonMap, plan_of: Dictionary) -> CapsuleRow:
	var row := CapsuleRow.new()
	row.name = "Capsules"
	var rng := RandomNumberGenerator.new()
	rng.seed = map.rng.seed + 77
	var spots: Array = plan_of.spots
	var mine_idx := rng.randi_range(0, spots.size() - 1)
	var mine_tier := rng.randi_range(0, mini(1, TIERS.size() - 1))
	var first: Dictionary = spots[mine_idx]
	var floor_y: float = plan_of.floor
	var number := rng.randi_range(120, 800)

	row.mine = pod(row, (first.at as Vector3) + Vector3(0, TIERS[mine_tier], 0), number)
	var out: Vector3 = first.out
	(row.mine.root as Node3D).rotation.y = atan2(-out.x, -out.z)
	row._up = TIERS[mine_tier]
	row._drop = Vector2(plan_of.land.x - first.at.x, plan_of.land.z - first.at.z).length()

	var bodies: Array[Transform3D] = []
	var shapes: Array[Transform3D] = []
	var planks: Array[Transform3D] = []
	var lips: Array[Transform3D] = []
	var struts: Array[Transform3D] = []
	for tier in TIERS.size():
		for i in spots.size():
			var spot: Dictionary = spots[i]
			var into: Vector3 = spot.out
			var yaw := Basis(Vector3.UP, atan2(-into.x, -into.z))
			var at: Vector3 = spot.at
			at.y = floor_y + TIERS[tier]
			# the shelf it stands on, out of the rock (local -Z is into the room)
			planks.append(Transform3D(yaw, at + yaw * Vector3(0, -0.08, -0.02)))
			lips.append(Transform3D(yaw, at + yaw * Vector3(0, -0.04, -0.64)))
			struts.append(Transform3D(yaw * Basis(Vector3.RIGHT, -0.62), at + yaw * Vector3(0, -0.42, 0.2)))
			if tier == mine_tier and i == mine_idx:
				continue
			bodies.append(Transform3D(yaw, at))
			var lean := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)).scaled(Vector3.ONE * rng.randf_range(0.88, 0.97))
			shapes.append(Transform3D(yaw * lean, at + Vector3(0, rng.randf_range(-0.03, 0.09), 0)))

	row._far_rows(bodies, shapes)
	var iron := Look.toon(Color("3b352e"))
	row._many(Look.box(Vector3(PITCH + 0.08, 0.14, 1.3)), iron, planks)
	row._many(Look.box(Vector3(PITCH + 0.08, 0.07, 0.06)), Look.toon(Color("a88a48")), lips)
	row._many(Look.box(Vector3(0.1, 0.09, 1.0)), iron, struts)

	for i: int in [0, 3, 4]:
		var spot: Dictionary = spots[mini(i, spots.size() - 1)]
		var glow := OmniLight3D.new()
		glow.light_color = GREEN
		glow.light_energy = 1.0
		glow.omni_range = 7.0
		glow.position = (spot.at as Vector3) + (spot.out as Vector3) * 1.7 + Vector3(0, TIERS[0] + (1.4 if i == 0 else 4.8), 0)
		row.add_child(glow)
	return row


## Every capsule but yours: a few draw calls between them.
func _far_rows(bodies: Array[Transform3D], shapes: Array[Transform3D]) -> void:
	var scene: Node3D = (load(FAR_MODEL) as PackedScene).instantiate()
	var meshes := scene.find_children("*", "MeshInstance3D", true, false)
	var iron := meshes[0] as MeshInstance3D
	var within := iron.transform
	var up := iron.get_parent()
	while up != scene and up is Node3D:
		within = (up as Node3D).transform * within
		up = up.get_parent()
	var narrow := Transform3D(Basis.from_scale(Vector3(WIDTH, 1.0, WIDTH))) * within
	var irons: Array[Transform3D] = []
	var tubes: Array[Transform3D] = []
	for body in bodies:
		irons.append(body * narrow)
		tubes.append(body * Transform3D(Basis(), Vector3(0, (GLASS_LOW + GLASS_HIGH) * 0.5, 0)))
	_many(iron.mesh, null, irons).material_overlay = Look.ink(0.012)
	scene.free()

	_many(_back_wall(), _flat(Color(0.2, 0.55, 0.3), false, BaseMaterial3D.CULL_DISABLED), bodies)
	if OS.get_cmdline_user_args().has("--sleeper=billboard"):
		_far_billboards(shapes)
	else:
		_many(_sleeper_dude(), _flat(Color(0.03, 0.12, 0.07), false), shapes)
	var shell := CylinderMesh.new()
	shell.top_radius = GLASS_R
	shell.bottom_radius = GLASS_R
	shell.height = GLASS_HIGH - GLASS_LOW
	shell.radial_segments = 12
	shell.cap_top = false
	shell.cap_bottom = false
	_many(shell, _flat(Color(0.45, 1.0, 0.6, 0.2), true), tubes)


## Billboard imposter of the real PlayerBody silhouette, rendered once into an offscreen viewport.
func _far_billboards(shapes: Array[Transform3D]) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 384)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.9
	cam.position = Vector3(0, 0.95, 3.0)
	vp.add_child(cam)

	var body := PlayerBody.make()
	if body:
		vp.add_child(body)
		pose(body, &"idle", 0.0)
		var dark := _flat(Color(0.03, 0.12, 0.07), false)
		for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = null
			mi.material_override = dark

	var quad := QuadMesh.new()
	quad.size = Vector2(1.15, 1.72)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.billboard_keep_scale = true
	mat.albedo_texture = vp.get_texture()

	var cards: Array[Transform3D] = []
	for s in shapes:
		cards.append(s * Transform3D(Basis(), Vector3(0, 1.56, 0)))
	_many(quad, mat, cards)


## Untextured, unshaded 3D PlayerBody silhouette baked into one static ArrayMesh for MultiMesh instancing.
static var _dude: ArrayMesh

static func _sleeper_dude() -> ArrayMesh:
	if _dude:
		return _dude
	var body := PlayerBody.make()
	if body == null:
		return _sleeper_shape()
	pose(body, &"idle", 0.0)
	var skel: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	skel.force_update_all_bone_transforms()
	for pair: Array in [["UpperArmL", "LowerArmL"], ["UpperArmR", "LowerArmR"]]:
		var ua := skel.find_bone(pair[0])
		var la := skel.find_bone(pair[1])
		if ua < 0 or la < 0:
			continue
		var ua_pos := skel.get_bone_global_pose(ua).origin
		var la_pos := skel.get_bone_global_pose(la).origin
		var arm_dir := (la_pos - ua_pos).normalized()
		var want_dir := Vector3(-signf(ua_pos.x) * 0.16, -1.0, 0.0).normalized()
		var delta_q := Quaternion(arm_dir, want_dir)
		var parent := skel.get_bone_parent(ua)
		var p_basis := skel.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
		var new_basis := p_basis.inverse() * Basis(delta_q) * skel.get_bone_global_pose(ua).basis
		skel.set_bone_pose_rotation(ua, new_basis.get_rotation_quaternion())
		skel.set_bone_pose_rotation(la, Quaternion.IDENTITY)
	skel.force_update_all_bone_transforms()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var skin := mi.skin
		var to_body := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != body:
			if cur is Node3D:
				to_body = (cur as Node3D).transform * to_body
			cur = cur.get_parent()
		var bone_xforms: Array[Transform3D] = []
		if skin:
			for b in skin.get_bind_count():
				var idx := skel.find_bone(skin.get_bind_name(b))
				var pose_xf := skel.get_bone_global_pose(idx) if idx >= 0 else Transform3D.IDENTITY
				bone_xforms.append(pose_xf * skin.get_bind_pose(b))
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays[Mesh.ARRAY_BONES] != null else PackedInt32Array()
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] if arrays[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var skinned := PackedVector3Array()
			skinned.resize(verts.size())
			var stride := bones.size() / maxi(1, verts.size())
			for v in verts.size():
				var p := verts[v]
				if stride > 0 and not bone_xforms.is_empty():
					var acc := Vector3.ZERO
					var wsum := 0.0
					for k in stride:
						var w := weights[v * stride + k]
						var bi := bones[v * stride + k]
						if w > 0.0 and bi < bone_xforms.size():
							acc += (bone_xforms[bi] * p) * w
							wsum += w
					if wsum > 0.0:
						p = acc / wsum
				var wp := (to_body * p) * 0.78
				skinned[v] = wp + Vector3(0, 0.80, 0)
			if indices.is_empty():
				for v in skinned:
					st.add_vertex(v)
			else:
				for idx in indices:
					st.add_vertex(skinned[idx])
	body.free()
	_dude = st.commit()
	return _dude


func _many(mesh: Mesh, mat: Material, at: Array[Transform3D]) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = at.size()
	for i in at.size():
		many.set_instance_transform(i, at[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	if mat:
		node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## A crack across your glass, on the side you hit from inside; each call adds more of them.
func crack(step: int) -> void:
	var glass: Node3D = mine.glass
	if _cracks == null:
		_cracks = Node3D.new()
		glass.add_child(_cracks)
	var white := _flat(Color(0.95, 1.0, 0.95), false, BaseMaterial3D.CULL_DISABLED)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + step
	var from := Vector2(0.12 if step % 2 == 1 else -0.12, rng.randf_range(1.65, 1.95))
	for arm in 4 + step * 3:
		var p := from
		var heading := rng.randf() * TAU
		for seg in 3:
			heading += rng.randf_range(-0.8, 0.8)
			var q := p + Vector2.from_angle(heading) * rng.randf_range(0.07, 0.17)
			q.x = clampf(q.x, -0.38, 0.38)
			var mid := (p + q) * 0.5
			var line := MeshInstance3D.new()
			line.mesh = Look.box(Vector3(maxf(0.02, p.distance_to(q)), 0.0035, 0.003))
			line.material_override = white
			line.position = Vector3(mid.x, mid.y, -sqrt(GLASS_R * GLASS_R - mid.x * mid.x) + 0.006)
			line.rotation = Vector3(0, -asin(mid.x / GLASS_R), (q - p).angle())
			_cracks.add_child(line)
			p = q
	var shake := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for k in 6:
		shake.tween_property(glass, ^"position:x", (0.02 if k % 2 == 0 else -0.02) * (1.0 - k / 6.0), 0.03)
	shake.tween_property(glass, ^"position:x", 0.0, 0.03)


## Your glass gives way: pieces over the floor, the green stuff with them.
func burst() -> void:
	var glass: Node3D = mine.glass
	if not glass.visible:
		return
	glass.visible = false
	var root: Node3D = mine.root
	var shard_mats := [
		_flat(Color(0.72, 1.0, 0.82, 0.58), true, BaseMaterial3D.CULL_DISABLED),
		_flat(Color(0.88, 1.0, 0.94, 0.68), true, BaseMaterial3D.CULL_DISABLED),
		_flat(Color(0.45, 0.92, 0.62, 0.52), true, BaseMaterial3D.CULL_DISABLED),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var shard_shapes: Array[ArrayMesh] = []
	for k in 5:
		shard_shapes.append(_shard_mesh(rng))
	for i in 32:
		var piece := MeshInstance3D.new()
		piece.mesh = shard_shapes[i % shard_shapes.size()]
		piece.material_override = shard_mats[i % shard_mats.size()]
		piece.scale = Vector3(rng.randf_range(0.6, 1.45), rng.randf_range(0.6, 1.55), 1.0)
		var x := rng.randf_range(-0.42, 0.42)
		piece.position = Vector3(x, rng.randf_range(GLASS_LOW + 0.1, GLASS_HIGH - 0.1), -sqrt(GLASS_R * GLASS_R - x * x))
		root.add_child(piece)
		var far := rng.randf_range(0.5, 1.45)
		var land := Vector3(x * rng.randf_range(1.6, 5.4) + rng.randf_range(-0.45, 0.45), 0.025 + i * 0.0008 - _up, -_drop * far + rng.randf_range(-0.7, 0.6))
		var fall := rng.randf_range(0.7, 1.2)
		var tw := piece.create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(piece, ^"position:x", land.x, fall).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(piece, ^"position:z", land.z, fall).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(piece, ^"position:y", land.y, fall).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(piece, ^"rotation", Vector3(PI * 0.5 + rng.randf_range(-0.18, 0.18), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)), fall)
	var splash := CPUParticles3D.new()
	splash.mesh = Look.ball(0.045)
	splash.material_override = _flat(Color(0.4, 0.95, 0.5, 0.8), true)
	splash.one_shot = true
	splash.explosiveness = 0.95
	splash.amount = 70
	splash.lifetime = 1.3
	splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	splash.emission_box_extents = Vector3(0.35, 0.8, 0.1)
	splash.direction = Vector3(0, 0.25, -1)
	splash.spread = 45.0
	splash.gravity = Vector3(0, -9.0, 0)
	splash.initial_velocity_min = 1.5
	splash.initial_velocity_max = 5.0
	splash.scale_amount_min = 0.4
	splash.position = Vector3(0, 1.6, -0.55)
	root.add_child(splash)
	splash.emitting = true
	var puddle_mat := _flat(Color(0.25, 0.8, 0.4, 0.42), true, BaseMaterial3D.CULL_DISABLED)
	var puddle := MeshInstance3D.new()
	puddle.mesh = _puddle_mesh(rng)
	puddle.material_override = puddle_mat
	puddle.position = Vector3(rng.randf_range(-0.2, 0.2), 0.04 - _up, -_drop * 0.82)
	puddle.rotation.y = rng.randf() * TAU
	puddle.scale = Vector3(0.2, 1, 0.2)
	root.add_child(puddle)
	puddle.visible = false
	var spread := puddle.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	spread.tween_interval(0.7)
	spread.tween_callback(puddle.show)
	spread.tween_property(puddle, ^"scale", Vector3(1.25, 1, 1.05), 0.7) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for d in 7:
		var drop_m := MeshInstance3D.new()
		drop_m.mesh = _puddle_mesh(rng)
		drop_m.material_override = puddle_mat
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(1.15, 2.05)
		drop_m.position = puddle.position + Vector3(cos(ang) * dist, 0.002 * d, sin(ang) * dist)
		drop_m.rotation.y = rng.randf() * TAU
		var ds := rng.randf_range(0.14, 0.34)
		drop_m.scale = Vector3(ds * rng.randf_range(0.7, 1.3), 1, ds)
		drop_m.visible = false
		root.add_child(drop_m)
		var dtw := drop_m.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		dtw.tween_interval(0.85 + d * 0.04)
		dtw.tween_callback(drop_m.show)


static func _shard_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var n := rng.randi_range(3, 5)
	var pts: Array[Vector2] = []
	for i in n:
		var a := TAU * i / float(n) + rng.randf_range(-0.28, 0.28)
		var r := rng.randf_range(0.07, 0.22)
		pts.append(Vector2(cos(a) * r, sin(a) * r * rng.randf_range(0.8, 1.7)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, n - 1):
		for p: Vector2 in [pts[0], pts[i], pts[i + 1]]:
			st.add_vertex(Vector3(p.x, p.y, 0.0))
	return st.commit()


static func _puddle_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	const SEGS := 28
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	var p3 := rng.randf() * TAU
	var ring: Array[Vector3] = []
	for i in SEGS:
		var a := TAU * i / float(SEGS)
		var r := 0.92 + 0.24 * sin(a * 3.0 + p1) + 0.14 * cos(a * 5.0 + p2) + 0.08 * sin(a * 7.0 + p3)
		ring.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGS:
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(ring[i])
		st.add_vertex(ring[(i + 1) % SEGS])
	return st.commit()
