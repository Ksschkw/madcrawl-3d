class_name TitleDiorama
extends Node3D
## The home screen: a heap of skulls that trembles, and a great gauntleted fist that punches up
## out of it with its sword. The skulls are thrown about and roll back down, and whoever was
## sitting on the heap is thrown with them. Two covers take turns:
##   0  skulls, a goblin left hanging off the blade, a rat riding it
##   1  the same out of a mound of the dungeon's dead, with more of the living about
## Everything keeps the right third clear for the name and the menu.

signal burst          ## the fist has come through
signal thumped(force: float)

const HAND := "res://ui/models/fist_sword.glb"
const HAND_SHADER := preload("res://shaders/toon_tex.gdshader")
const SKULL_SHADER := preload("res://shaders/skull.gdshader")
const RAT := "res://creatures/models/static/rat.glb"
const EYE := Vector3(0.0, 1.35, 4.6)
const BURST_AT := 1.05
const ARM_AT := Vector3(-1.4, 1.8, 0.12)     ## where the hand model sits once it is up
const AXIS := Vector2(-0.72, 0.12)           ## the forearm, seen from above
const PILE := Vector3(-0.85, 1.32, 0.0)      ## centre x, height, centre z
const SPREAD := Vector2(2.45, 1.4)
const GRAVITY := 11.0
const DEAD := [&"goblin_grunt", &"ogreling", &"skeleton", &"goblin_archer", &"hollow", &"goblin_mystic"]

var cover := 0
var camera: Camera3D
var shake := 0.0
var _t := 0.0
var _burst := false
var _leave_t := -1.0
var _jerk_t := -10.0
var _next_jerk := 7.0
var _next_slip := 3.0
var _next_mood := 4.0
var _fov_kick := 0.0
var _clack := 0.0
var _arm: Node3D
var _flash: OmniLight3D
var _lights: Array[OmniLight3D] = []
var _skulls: Array[Dictionary] = []
var _actors: Array[Dictionary] = []
var _puffs: Array[Dictionary] = []
var _embers: Array[MeshInstance3D] = []
var _hanger: Node3D
var _hanger_skel: Skeleton3D
var _rat: Node3D
var _rng := RandomNumberGenerator.new()

static var _skull_mesh: ArrayMesh
static var _skull_mat: ShaderMaterial


func build(which: int) -> void:
	cover = which
	_rng.seed = 41 + which
	_stage()
	if cover == 2:
		_capsule_backdrop()
	_pile()
	_hand()
	_cast()


## The wall every floor starts in: rows of capsules on stone ledges, curving round the room as the
## rows do down there, each row on its own shelf with the rock behind. One in the low row is
## open and empty: somebody already climbed out.
func _capsule_backdrop() -> void:
	var row := Node3D.new()
	row.position = Vector3(-0.8, -0.4, -9.5)
	add_child(row)
	var rock := Node3D.new()
	row.add_child(rock)
	const PER := 9
	const RISE := 4.4                      ## one row's foot to the next: a capsule, its ledge and rock
	const BEND := 6.5                      ## the radius the rows curve round
	for tier in 2:
		var foot := 1.6 + tier * RISE
		for i in PER:
			var a := (i - (PER - 1) * 0.5) * (CapsuleRow.PITCH * 1.08 / BEND)
			var at := Vector3(sin(a) * BEND, foot, BEND - cos(a) * BEND)
			# the shelf under it, with an iron bracket, and the rock behind it
			Look.part(rock, Look.box(Vector3(1.36, 0.26, 1.25)), Color("3a3240"), at + Vector3(0, -0.13, 0.08), Vector3(0, -a, 0))
			Look.part(rock, Look.box(Vector3(1.38, 0.07, 1.3)), Color("4c4452"), at + Vector3(0, 0.02, 0.08), Vector3(0, -a, 0))
			Look.part(rock, Look.box(Vector3(0.1, 0.5, 0.5)), Props.IRON, at + Vector3(0, -0.45, -0.25).rotated(Vector3.UP, -a), Vector3(0.6, -a, 0))
			Look.part(rock, Look.box(Vector3(1.42, RISE + 0.05, 0.5)), Color("3a3046").lerp(Color("2e2738"), _rng.randf()), at + Vector3(0, RISE * 0.5 - 0.3, -0.95).rotated(Vector3.UP, -a), Vector3(0, -a, 0))
			if tier == 0:
				Look.part(rock, Look.box(Vector3(1.42, foot + 0.5, 0.6)), Color("2c2534").lerp(Color("3a3046"), _rng.randf()), Vector3(at.x, (foot - 0.3) * 0.5, at.z) + Vector3(0, 0, -0.9).rotated(Vector3.UP, -a), Vector3(0, -a, 0))
			var open := tier == 0 and i == 3
			var p := CapsuleRow.pod(row, at, 100 + tier * PER + i)
			var root: Node3D = p.root
			root.rotation.y = -a
			if open:
				(p.glass as Node3D).visible = false
			else:
				CapsuleRow.sleeper(p.glass)
	Look.bake(rock, "title_capsule_rock", 0.008)
	_light(Vector3(-0.8, 3.2, -6.0), Color(0.35, 1.0, 0.5), 3.0, 12.0)
	_light(Vector3(-0.8, 7.5, -6.5), Color(0.35, 1.0, 0.5), 1.8, 10.0)


## Covers without the capsules stand in a pillared hall: two even rows of the dungeon's own
## pillars with beams across, a few of them broken, as a big room of a floor is built.
func _colonnade(hall: Node3D) -> void:
	const STONE := Color("3e3548")
	var broken := [_rng.randi_range(1, 3), _rng.randi_range(5, 7)]
	for rank in 2:
		var z := -4.2 - rank * 3.0
		var step := 2.3 + rank * 0.4
		for i in 8:
			var x := (i - 3.5) * step - 0.4
			var pil := Props.pillar(STONE.darkened(rank * 0.12))
			pil.position = Vector3(x, -0.12, z)
			pil.scale = Vector3(0.85, 1.25, 0.85)
			hall.add_child(pil)
			if rank == 0 and i in broken:
				# snapped: the top of it gone, its drum on the floor beside it
				pil.scale.y = 0.62
				Look.part(hall, Look.cone(0.42, 0.5), STONE.lightened(0.05), Vector3(x, 1.75, z), Vector3(0.1, _rng.randf() * TAU, -0.12))
				var drum := Props.pillar(STONE)
				drum.position = Vector3(x + 0.95, 0.15, z + 0.75)
				drum.rotation = Vector3(0, _rng.randf_range(-0.6, 0.6), PI * 0.5)
				drum.scale = Vector3(0.8, 0.45, 0.8)
				hall.add_child(drum)
			elif i < 7:
				# a beam to the next one along
				Look.part(hall, Look.box(Vector3(step, 0.36, 0.7)), STONE.lightened(0.04), Vector3(x + step * 0.5, 3.86, z))


func leave() -> void:
	if _leave_t < 0.0:
		_leave_t = 0.0


## Asked to get on with it: the fist comes up now.
func skip() -> void:
	if not _burst:
		_t = maxf(_t, BURST_AT)


# --- the set ------------------------------------------------------------------------------------

func _stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.016, 0.012, 0.022)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.36, 0.70)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.07, 0.13)
	env.fog_density = 0.045
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	camera = Camera3D.new()
	camera.position = EYE
	camera.rotation = Vector3(0.02, 0.0, 0.0)
	camera.fov = 40.0
	add_child(camera)
	var moon := DirectionalLight3D.new()
	moon.rotation = Vector3(-0.75, 0.9, 0.0)
	moon.light_color = Color("7f9cff")
	moon.light_energy = 0.45
	add_child(moon)
	_light(Vector3(-2.8, 1.5, 1.6), Color("ff9a3c"), 1.3, 6.0)
	_light(Vector3(1.4, 0.7, 0.9), Color("3fd6c0"), 0.8, 5.0)
	_light(Vector3(-0.4, 3.0, -1.2), Color("b27ce8"), 1.6, 6.0)
	_flash = _light(Vector3(AXIS.x, 1.6, 0.9), Color("ffd9a0"), 0.0, 6.0)
	var hall := Node3D.new()
	add_child(hall)
	Look.part(hall, Look.box(Vector3(30, 0.4, 16)), Color("1c1620"), Vector3(0, -0.3, -3))
	if cover != 2:
		_colonnade(hall)
	Look.bake(hall, "title_hall_%d" % cover, 0.008)
	var ball := SphereMesh.new()
	ball.radius = 0.008
	ball.height = 0.016
	ball.radial_segments = 4
	ball.rings = 2
	var ember := StandardMaterial3D.new()
	ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember.albedo_color = Color(3.0, 1.5, 0.35)
	for i in 70:
		var e := MeshInstance3D.new()
		e.mesh = ball
		e.material_override = ember
		e.position = Vector3(_rng.randf_range(-4.0, 4.0), _rng.randf_range(0.0, 3.5), _rng.randf_range(-3.0, 2.0))
		add_child(e)
		_embers.append(e)


func _light(at: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.set_meta(&"base", energy)
	add_child(l)
	_lights.append(l)
	return l


# --- skulls -------------------------------------------------------------------------------------

## A skull, built once: a ball drawn down into a jaw and pinched at the cheeks. The holes are
## painted by the shader.
static func skull_mesh() -> ArrayMesh:
	if _skull_mesh:
		return _skull_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var rings := 14
	var sides := 20
	var points: Array[Vector3] = []
	for r in rings + 1:
		var phi := PI * r / rings
		for s in sides + 1:
			var th := TAU * s / sides
			var d := Vector3(sin(phi) * sin(th), cos(phi), sin(phi) * cos(th))
			var p := d * Vector3(1.0, 0.96, 1.05)
			if d.y < -0.35:
				var t := clampf((-d.y - 0.35) / 0.65, 0.0, 1.0)
				p.x *= 1.0 - 0.40 * t
				p.z = p.z * (1.0 - 0.25 * t) + 0.24 * t * maxf(d.z, 0.0)
				p.y -= 0.2 * t
			if d.z > 0.0 and absf(d.y + 0.27) < 0.22:
				p.x *= 0.9
			points.append(p)
	var w := sides + 1
	for r in rings:
		for s in sides:
			var a := r * w + s
			for i: int in [a, a + 1, a + w, a + 1, a + w + 1, a + w]:
				st.add_vertex(points[i])
	st.index()
	st.generate_normals()
	_skull_mesh = st.commit()
	return _skull_mesh


## How high the heap stands over a spot on the floor.
func _height(x: float, z: float) -> float:
	var d := Vector2((x - PILE.x) / SPREAD.x, (z - PILE.z) / SPREAD.y).length()
	return PILE.y * pow(maxf(0.0, 1.0 - d), 0.7)


func _skull(at: Vector3, size: float, face: Basis = Basis()) -> Dictionary:
	var mi := MeshInstance3D.new()
	mi.mesh = skull_mesh()
	if _skull_mat == null:
		_skull_mat = ShaderMaterial.new()
		_skull_mat.shader = SKULL_SHADER
	mi.material_override = _skull_mat
	mi.material_overlay = Look.ink(0.007)
	if face == Basis():
		# mostly looking out and a little up, at whoever is looking in
		face = Basis(Vector3.UP, _rng.randf_range(-0.8, 0.8) - at.x * 0.1) \
				* Basis(Vector3.RIGHT, _rng.randf_range(-0.6, -0.05)) * Basis(Vector3.BACK, _rng.randf_range(-0.55, 0.55))
		if _rng.randf() < 0.18:
			face = face * Basis(Vector3.UP, _rng.randf_range(1.6, 3.1))
	mi.transform = Transform3D(face.scaled(Vector3.ONE * size), at)
	add_child(mi)
	var s := {"node": mi, "home": at, "face": face.orthonormalized(), "size": size, "vel": Vector3.ZERO, "spin": Vector3.ZERO, "awake": false, "wait": -1.0, "hop": 0.0}
	_skulls.append(s)
	return s


## Placed by hand in courses, like a wall: a solid core, a skin of faces, and a few big ones
## right under your nose to frame it.
func _pile() -> void:
	for layer in 2:
		var step := 0.29 if layer == 0 else 0.4
		var z := -SPREAD.y
		var row := 0
		while z <= SPREAD.y:
			var x := PILE.x - SPREAD.x + (step * 0.5 if row % 2 else 0.0)
			while x <= PILE.x + SPREAD.x:
				var at := Vector2(x + _rng.randf_range(-0.07, 0.07), z + _rng.randf_range(-0.07, 0.07))
				var h := _height(at.x, at.y)
				var size := _rng.randf_range(0.155, 0.215) + 0.02 * layer
				x += step
				if h < 0.03 or (at - AXIS).length() < 0.26:
					continue
				if layer == 0 and at.y < -0.55:
					continue          # the back is never seen
				_skull(Vector3(at.x, maxf(size * 0.55, h - size * 0.45 - 0.3 * layer), at.y), size)
			z += step * 0.9
			row += 1
	for k in 11:
		var ang := TAU * k / 11.0 + _rng.randf_range(-0.12, 0.12)
		var ring := 0.31 + 0.05 * (k % 2)
		_skull(Vector3(AXIS.x + cos(ang) * ring, 1.04 + _rng.randf_range(0.0, 0.14), AXIS.y + sin(ang) * ring),
				_rng.randf_range(0.17, 0.21))
	for big: Array in [[-2.62, 0.42, 1.55, 0.36, 0.45], [-1.62, 0.2, 1.8, 0.31, 0.12], [-0.22, 0.3, 1.62, 0.34, -0.42], [0.5, 0.13, 1.15, 0.2, -0.7], [-3.1, 0.3, 0.6, 0.27, 0.6]]:
		_skull(Vector3(big[0], big[1], big[2]), big[3],
				Basis(Vector3.UP, big[4]) * Basis(Vector3.RIGHT, -0.25) * Basis(Vector3.BACK, big[4] * -0.4))
	for i in 26:
		var x := _rng.randf_range(1.1, 3.4)
		var size := _rng.randf_range(0.13, 0.19)
		_skull(Vector3(x, size * 0.6 + maxf(0.0, 0.45 - absf(x - 2.2) * 0.45) * _rng.randf(), _rng.randf_range(-1.6, -0.6)), size)
	# bones sticking out at angles
	var bones := Node3D.new()
	add_child(bones)
	for spot: Array in [[-2.5, 0.55, 0.5, 0.8], [-1.9, 0.95, 0.35, -0.5], [-0.15, 1.05, 0.2, 0.9], [0.35, 0.65, 0.55, 1.9], [-1.35, 0.8, 0.95, 1.3], [-0.6, 0.55, 1.2, -1.1], [-2.9, 0.25, 1.0, -1.5], [1.0, 0.2, 0.4, 1.4]]:
		var bone := Node3D.new()
		bone.position = Vector3(spot[0], spot[1], spot[2])
		bone.rotation = Vector3(0.3, spot[3], spot[3])
		bones.add_child(bone)
		Look.part(bone, Look.cyl(0.03, 0.03, 0.5, 6), Color("a89a78"))
		for end: float in [-0.25, 0.25]:
			for side: float in [-0.028, 0.028]:
				Look.part(bone, Look.ball(0.045), Color("b7a986"), Vector3(side, end, 0))
	Look.bake(bones, "", 0.006)


# --- the hand -----------------------------------------------------------------------------------

func _hand() -> void:
	_arm = Node3D.new()
	_arm.position = ARM_AT + Vector3(0, -2.6, 0)
	add_child(_arm)
	if ResourceLoader.exists(HAND):
		var model: Node3D = (load(HAND) as PackedScene).instantiate()
		model.scale = Vector3.ONE * 2.75
		model.rotation = Vector3(0.0, 0.12, -0.03)
		_arm.add_child(model)
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var paint := ShaderMaterial.new()
			paint.shader = HAND_SHADER
			var from := mi.mesh.surface_get_material(0) as BaseMaterial3D
			if from:
				paint.set_shader_parameter(&"albedo", from.albedo_texture)
			mi.material_override = paint
			mi.material_overlay = Look.ink(0.007)
	for spec: Array in [[Vector3(0.9, 0.7, 1.2), Color("ffe2b0"), 1.4], [Vector3(-1.3, 0.2, 0.9), Color("7fd8ff"), 0.9]]:
		var l := OmniLight3D.new()
		l.position = spec[0]
		l.light_color = spec[1]
		l.light_energy = spec[2]
		l.omni_range = 3.5
		_arm.add_child(l)


# --- whoever was sitting on it ------------------------------------------------------------------

func _cast() -> void:
	if cover == 1:
		var spots := [[-2.3, 0.5, 0.7, 2.1, 0.12], [-1.2, 0.98, 0.55, -0.6, -0.2], [0.05, 0.75, 0.6, 1.2, 0.35],
				[-2.9, 0.2, 0.2, 0.4, 0.1], [0.7, 0.2, 0.55, -2.0, -0.1]]
		for i in spots.size():
			var s: Array = spots[i]
			var a := _actor(DEAD[i % DEAD.size()], Vector3(s[0], s[1], s[2]), 1.0, s[3], Vector3(0, 1.3, 0))
			if a.is_empty():
				continue
			(a.node as Node3D).rotation.z = s[4]
			a.model.pose_end(&"death" if i % 2 == 0 else &"knockdown")
			a.dead = true
	# the lookers: thrown when the fist comes up, then back on their feet, shaking a fist at it
	_living(&"goblin_grunt", Vector3(-0.02, 0.5, 1.1), 1.0, Vector3(0.2, 2.4, 0.2), &"knockdown", &"taunt")
	_living(&"goblin_archer", Vector3(-2.05, 0.45, 1.05), 0.92, Vector3(-0.15, 2.0, 0.2), &"hit", &"combat_idle")
	if cover == 1:
		_living(&"skeleton", Vector3(-0.1, 0.72, -0.25), 1.05, Vector3(0.2, 1.6, 0.0), &"stagger", &"cast")
		_living(&"ogre", Vector3(-2.75, -0.15, -0.55), 1.7, Vector3(-0.3, 1.0, 0.0), &"hit", &"taunt")
	_hang(&"goblin_pyromaniac" if cover == 1 else &"goblin_mystic")
	_perch_rat()


func _actor(id: StringName, at: Vector3, tall: float, yaw: float, knock: Vector3) -> Dictionary:
	var m := CreatureModel.make(id)
	if m == null:
		return {}
	var holder := Node3D.new()
	holder.position = at
	holder.rotation.y = yaw
	add_child(holder)
	holder.add_child(m)
	m.scale = Vector3.ONE * (tall / maxf(m.height, 0.3))
	var a := {"node": holder, "model": m, "home": at, "vel": Vector3.ZERO, "knock": knock, "air": false,
			"hit": &"hit", "after": &"idle", "settle": -1.0, "dead": false, "spin": 0.0, "yaw": yaw}
	_actors.append(a)
	return a


func _living(id: StringName, at: Vector3, tall: float, knock: Vector3, hit: StringName, after: StringName) -> void:
	# turned to the hand, but not so far that its face is lost to you
	var to := Vector2(AXIS.x - at.x, AXIS.y - at.z)
	var yaw := lerp_angle(atan2(-to.x, -to.y), PI, 0.45)
	var a := _actor(id, at, tall, yaw, knock)
	if a.is_empty():
		return
	a.hit = hit
	a.after = after
	a.model.play(&"idle", 1.0)


## A goblin that was on top when the sword came up, hanging off the blade by both hands.
func _hang(id: StringName) -> void:
	var m := CreatureModel.make(id)
	if m == null:
		return
	_hanger = Node3D.new()
	_hanger.position = Vector3(-1.8, 2.33, 0.34) - ARM_AT
	_arm.add_child(_hanger)
	var tall := 0.72
	_hanger.add_child(m)
	m.scale = Vector3.ONE * (tall / maxf(m.height, 0.3))
	m.rotation.y = PI + 0.25
	m.position = Vector3(0, -tall * 1.12, 0)
	m.anims.stop()
	_hanger_skel = m.find_children("*", "Skeleton3D", true, false)[0]
	for side: String in ["Left", "Right"]:
		var out := 1.0 if side == "Left" else -1.0
		_aim(side + "Arm", side + "ForeArm", Vector3(out * 0.22, 1.0, 0.0))
		_aim(side + "ForeArm", side + "Hand", Vector3(out * -0.05, 1.0, 0.0))


## Points one bone of the hanging goblin along `dir` (the skeleton's own space).
func _aim(bone: String, child: String, dir: Vector3) -> void:
	var i := _hanger_skel.find_bone("mixamorig_" + bone)
	var c := _hanger_skel.find_bone("mixamorig_" + child)
	if i < 0 or c < 0:
		return
	var rest := _hanger_skel.get_bone_global_rest(i)
	var from := (_hanger_skel.get_bone_global_rest(c).origin - rest.origin).normalized()
	var want := Quaternion(from, dir.normalized()) * rest.basis.get_rotation_quaternion()
	var parent := _hanger_skel.get_bone_parent(i)
	var up := _hanger_skel.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	_hanger_skel.set_bone_pose_rotation(i, up.inverse() * want)


func _perch_rat() -> void:
	if not ResourceLoader.exists(RAT):
		return
	var scene: Node3D = (load(RAT) as PackedScene).instantiate()
	var rat := CreatureModel.from_rigged(&"rat", scene, 1.0)
	_rat = Node3D.new()
	_rat.position = Vector3(-2.1, 2.52, 0.16) - ARM_AT
	_rat.rotation.y = -1.9
	_arm.add_child(_rat)
	if rat:
		_rat.add_child(rat)
		rat.scale = Vector3.ONE * 0.34
		rat.play(&"idle")
	else:
		scene.queue_free()


# --- what happens -------------------------------------------------------------------------------

func _launch(s: Dictionary, vel: Vector3) -> void:
	s.vel = vel
	s.spin = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(2.0, 6.0)
	s.awake = true


func _erupt() -> void:
	_burst = true
	shake = 0.55
	_fov_kick = 2.0
	for s: Dictionary in _skulls:
		var p: Vector3 = (s.node as Node3D).position
		var away := Vector2(p.x, p.z) - AXIS
		var d := away.length()
		var near := clampf(1.0 - d / 0.9, 0.0, 1.0)
		if near > 0.0:
			# shouldered aside: a short hop outwards, and it comes back to its place
			var out := away.normalized() if d > 0.01 else Vector2.RIGHT
			var push := (0.3 + 0.7 * near) * _rng.randf_range(0.7, 1.3)
			_launch(s, Vector3(out.x * push, (0.8 + 1.7 * near) * _rng.randf_range(0.75, 1.2), out.y * push * 0.6))
		else:
			s.wait = d * 0.07            # the shock runs out through the heap
			s.hop = maxf(0.2, 0.9 - d * 0.25) * _rng.randf_range(0.6, 1.3)
	for a: Dictionary in _actors:
		a.vel = a.knock
		a.air = true
		a.spin = _rng.randf_range(-1.0, 1.0) if a.dead else 0.0
		if not a.dead:
			a.model.restart(a.hit, 1.3)
	for i in 10:
		var ang := TAU * i / 10.0
		_puff(Vector3(AXIS.x + cos(ang) * 0.45, 1.15, AXIS.y + sin(ang) * 0.4),
				Vector3(cos(ang) * 1.1, _rng.randf_range(0.2, 0.7), sin(ang) * 0.6))
	_sound(&"slam", 1.0)
	_sound(&"stone", 0.9)
	_sound(&"rumble", 1.1, -4.0)
	thumped.emit(0.8)
	burst.emit()


func _sound(id: StringName, pitch := 1.0, db := 0.0) -> void:
	if Sfx.inst:
		Sfx.play(id, db, pitch)


## A soft smudge of dust, turned to the camera.
func _puff(at: Vector3, vel: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.34)
	mi.mesh = quad
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.5, 0.42, 0.38, 0.45)
	mi.material_override = mat
	mi.position = at
	add_child(mi)
	_puffs.append({"node": mi, "vel": vel, "age": 0.0})


## The fist's own motion: nothing, a punch up past its mark, a wobble, and later sharp tugs.
func _arm_motion() -> void:
	var y := -2.6
	var roll := 0.0
	var u := _t - BURST_AT
	if u >= 0.0:
		if u < 0.11:
			y = lerpf(-2.6, 0.18, u / 0.11)
		else:
			var v := u - 0.11
			y = 0.18 * exp(-v * 8.0) * cos(v * 22.0)
			roll = 0.045 * exp(-v * 6.0) * sin(v * 26.0)
	var j := _t - _jerk_t
	if j >= 0.0 and j < 1.0:
		# a tug: down, then a snap up
		y += -0.06 * sin(minf(j / 0.16, 1.0) * PI) if j < 0.16 else 0.07 * exp(-(j - 0.16) * 8.0) * sin((j - 0.16) * 22.0)
		roll += 0.018 * exp(-j * 6.0) * sin(j * 24.0)
	if _leave_t >= 0.0:
		# up for one last stab, then dragged under
		if _leave_t < 0.14:
			y += 0.42 * sin(_leave_t / 0.14 * PI * 0.5)
		else:
			var v := (_leave_t - 0.14) / 0.2
			y += 0.42 - 3.6 * v * v
	_arm.position = ARM_AT + Vector3(0, y, 0)
	_arm.rotation.z = roll
	if _rat:
		_rat.scale.y = 1.0 - clampf(absf(y) * 0.6, 0.0, 0.35)


func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 30.0)
	_t += delta
	if _leave_t >= 0.0:
		var before := _leave_t
		_leave_t += delta
		if before < 0.14 and _leave_t >= 0.14:
			shake = 0.8
			_sound(&"slam", 0.8)
	if not _burst and _t >= BURST_AT:
		_erupt()
	_tremble(delta)
	_arm_motion()
	_skull_step(delta)
	_actor_step(delta)
	_mischief()
	_hanging()
	_air(delta)
	_look(delta)


## Before it comes up the heap rattles, harder and harder.
func _tremble(delta: float) -> void:
	if _burst or _t < 0.3:
		return
	var amp := smoothstep(0.3, BURST_AT, _t)
	for s: Dictionary in _skulls:
		var home: Vector3 = s.home
		var d := (Vector2(home.x, home.z) - AXIS).length()
		var k := clampf(1.0 - d / 1.2, 0.0, 1.0) * amp * 0.022
		(s.node as Node3D).position = home + Vector3(_rng.randf_range(-k, k), _rng.randf_range(0.0, k * 1.6), _rng.randf_range(-k, k))
	shake = maxf(shake, amp * 0.08)
	_clack -= delta
	if _clack <= 0.0:
		_clack = lerpf(0.3, 0.07, amp)
		_sound(&"stone", _rng.randf_range(1.5, 2.2), -10.0)


## Thrown, but never far: each is drawn back to its own place, lands, and turns its face out again.
func _skull_step(delta: float) -> void:
	_clack -= delta
	for s: Dictionary in _skulls:
		if s.wait >= 0.0:
			s.wait -= delta
			if s.wait < 0.0:
				_launch(s, Vector3(0.0, s.hop, 0.0))
		if not s.awake:
			continue
		var node: MeshInstance3D = s.node
		var home: Vector3 = s.home
		var vel: Vector3 = s.vel
		vel.y -= GRAVITY * delta
		vel.x += (home.x - node.position.x) * 16.0 * delta
		vel.z += (home.z - node.position.z) * 16.0 * delta
		var p := node.position + vel * delta
		var grounded := p.y <= home.y and vel.y <= 0.0
		if grounded:
			p.y = home.y
			if vel.y < -1.0:
				if _clack <= 0.0:
					_clack = 0.07
					_sound(&"stone", _rng.randf_range(1.4, 2.4), -14.0)
				vel.y = -vel.y * 0.3
			else:
				vel.y = 0.0
			vel.x *= maxf(0.0, 1.0 - 7.0 * delta)
			vel.z *= maxf(0.0, 1.0 - 7.0 * delta)
		var q := node.basis.orthonormalized().get_rotation_quaternion()
		var spin: Vector3 = s.spin
		if not grounded and spin.length() > 0.05:
			q = Quaternion(spin.normalized(), spin.length() * delta) * q
		else:
			q = q.slerp((s.face as Basis).get_rotation_quaternion(), minf(1.0, delta * 9.0))
		var size: float = s.size
		node.transform = Transform3D(Basis(q).scaled(Vector3.ONE * size), p)
		s.vel = vel
		if grounded and p.distance_to(home) < 0.015 and vel.length() < 0.2:
			s.awake = false
			node.transform = Transform3D((s.face as Basis).scaled(Vector3.ONE * size), home)


func _actor_step(delta: float) -> void:
	for a: Dictionary in _actors:
		var node: Node3D = a.node
		if a.air:
			var vel: Vector3 = a.vel
			vel.y -= GRAVITY * delta
			node.position += vel * delta
			node.rotation.z += float(a.spin) * delta
			a.vel = vel
			var home: Vector3 = a.home
			var floor_y := maxf(home.y - 0.25, _height(node.position.x, node.position.z) - 0.25) if not a.dead else home.y - 0.1
			if vel.y < 0.0 and node.position.y <= floor_y:
				node.position.y = floor_y
				a.air = false
				a.settle = 0.35
				_puff(node.position + Vector3(0, 0.05, 0.1), Vector3(0, 0.5, 0.3))
				_sound(&"crate", 1.4, -8.0)
		elif a.settle >= 0.0:
			a.settle -= delta
			if a.settle < 0.0 and not a.dead:
				if a.hit == &"knockdown":
					a.model.restart(&"getup", 3.2)
					_later(1.1, a)
				else:
					_after(a)


func _later(seconds: float, a: Dictionary) -> void:
	get_tree().create_timer(seconds, true, false, true).timeout.connect(_after.bind(a))


func _after(a: Dictionary) -> void:
	if is_inside_tree():
		a.model.restart(a.after, 1.4)


## Now and then, one small thing: the fist tugs, a skull shifts, someone jeers.
func _mischief() -> void:
	if not _burst or _leave_t >= 0.0:
		return
	var u := _t - BURST_AT
	if u >= _next_jerk:
		_next_jerk = u + _rng.randf_range(9.0, 14.0)
		_jerk_t = _t
		shake = maxf(shake, 0.18)
		_sound(&"slam", 1.5, -16.0)
	if u >= _next_slip:
		_next_slip = u + _rng.randf_range(4.0, 7.0)
		var s := _skulls[_rng.randi() % _skulls.size()]
		if not s.awake:
			_launch(s, Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.5, 0.9), _rng.randf_range(0.0, 0.3)))
	if u >= _next_mood:
		_next_mood = u + _rng.randf_range(5.0, 8.0)
		var alive := _actors.filter(func(a: Dictionary) -> bool: return not a.dead and not a.air)
		if not alive.is_empty():
			var a: Dictionary = alive[_rng.randi() % alive.size()]
			a.model.restart([&"taunt", &"cheer"][_rng.randi() % 2], 1.2)


func _hanging() -> void:
	if _hanger == null:
		return
	# it kicks in little frantic bursts, and swings
	var frantic := 0.2 + 0.35 * maxf(0.0, sin(_t * 1.1)) + clampf(shake, 0.0, 1.0) * 0.6
	_hanger.rotation.z = sin(_t * 3.1) * 0.13 * frantic + clampf(_arm.rotation.z * -2.0, -0.3, 0.3)
	if _hanger_skel:
		var k := sin(_t * 9.0) * 0.5 * frantic
		for side: String in ["Left", "Right"]:
			var out := 1.0 if side == "Left" else -1.0
			_aim(side + "UpLeg", side + "Leg", Vector3(out * 0.18, -1.0, out * k))
			_aim(side + "Leg", side + "Foot", Vector3(out * 0.05, -1.0, out * k - 0.45 * frantic))


func _air(delta: float) -> void:
	for i in _lights.size():
		var l := _lights[i]
		l.light_energy = float(l.get_meta(&"base")) * (1.0 + 0.14 * sin(_t * 9.0 + i * 2.0) * sin(_t * 3.7 + i))
	var u := _t - BURST_AT
	_flash.light_energy = 7.0 * exp(-u * 7.0) if u >= 0.0 else 0.0
	for e_i in _embers.size():
		var e := _embers[e_i]
		e.position.y += delta * (0.12 + 0.2 * absf(sin(e_i * 3.1)) + shake * 0.4)
		e.position.x += sin(_t * 1.3 + e_i) * delta * 0.08
		if e.position.y > 3.6:
			e.position.y = 0.05
	for i in range(_puffs.size() - 1, -1, -1):
		var p: Dictionary = _puffs[i]
		p.age += delta
		var mi: MeshInstance3D = p.node
		mi.position += (p.vel as Vector3) * delta
		p.vel *= 1.0 - 3.5 * delta
		mi.scale = Vector3.ONE * (1.0 + 1.8 * (1.0 - exp(-p.age * 5.0)))
		(mi.material_override as StandardMaterial3D).albedo_color.a = 0.45 * maxf(0.0, 1.0 - p.age / 0.8)
		if p.age > 0.8:
			mi.queue_free()
			_puffs.remove_at(i)


func _look(delta: float) -> void:
	shake = maxf(0.0, shake - delta * 2.6)
	_fov_kick = move_toward(_fov_kick, 0.0, delta * 18.0)
	var root := get_tree().root
	var m := (root.get_mouse_position() / Vector2(root.size) - Vector2(0.5, 0.5)).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	var want := EYE + Vector3(m.x * 0.16, -m.y * 0.1, 0.0)
	var dive := clampf((_leave_t - 0.1) / 0.45, 0.0, 1.0) if _leave_t >= 0.0 else 0.0
	want += Vector3(-0.5, -0.1, -2.0) * dive * dive
	camera.position = camera.position.lerp(want, minf(1.0, delta * 8.0))
	var k := shake * shake
	camera.h_offset = _rng.randf_range(-k, k) * 0.08
	camera.v_offset = _rng.randf_range(-k, k) * 0.08
	camera.fov = 40.0 + _fov_kick
