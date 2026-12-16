class_name IntroCave
extends Node3D
## The set of the opening story: one long cave, a tableau of statues for each section, explosions
## stopped in mid-burst, and a camera that drifts from one to the next. Primitives and the game's
## own bodies only, so it is up in a moment.

const SPACING := 11.0
const STATIONS := 7
const STONE := Color("6e6674")
const ROCK := Color("2b2432")

var camera: Camera3D
var _look := Vector3.ZERO
var _from: Array = []          ## [position, target] at the start of the move
var _to: Array = []
var _move := 1.0               ## 0 .. 1 of the way from _from to _to
var _move_time := 3.0
var _creep := 0.0              ## the slow push in once there
var _t := 0.0
var _flicker: Array[OmniLight3D] = []
var _motes: Array[MeshInstance3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2026
	_stage()
	for i in STATIONS:
		var at := Node3D.new()
		at.position = Vector3(0, 0, -i * SPACING)
		add_child(at)
		_shell(at, i)
		# a lamp on the watcher's side, so the faces are lit
		_light(at, Vector3(_side(i) * 0.6, 3.4, 3.0), Color(1.0, 0.82, 0.62), 1.5, 8.0)
		match i:
			0: _ruins(at)
			1: _lich(at)
			2: _formula(at)
			3: _vat(at)
			4: _army(at)
			5: _descent(at)
			6: _gate(at)
	_to = view(0)
	_from = [_to[0] + Vector3(0, 0.3, 1.8), _to[1]]
	_move = 0.0
	_move_time = 4.0
	_place()


## Where the camera stands and what it looks at for a section.
func view(i: int) -> Array:
	var z := -i * SPACING
	var side := _side(i)
	return [Vector3(-side * 0.9, 2.1, z + 6.6), Vector3(side * 0.9, 1.75, z - 0.5)]


## -1 or 1: which side of the aisle this tableau stands, so the camera can pass it. The last is
## straight ahead.
func _side(i: int) -> float:
	if i == STATIONS - 1:
		return 0.0
	return 1.0 if i % 2 == 0 else -1.0


func travel(i: int, seconds := 3.2) -> void:
	_from = [camera.position, _look]
	_to = view(clampi(i, 0, STATIONS - 1))
	_move = 0.0
	_move_time = seconds
	_creep = 0.0


## Straight to a section, for the stills.
func jump(i: int) -> void:
	_to = view(i)
	_from = _to
	_move = 1.0
	_creep = 0.0
	_place()


func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 20.0)
	_t += delta
	_move = minf(1.0, _move + delta / _move_time)
	if _move >= 1.0:
		_creep = minf(_creep + delta * 0.09, 1.4)
	_place()
	for i in _flicker.size():
		var l := _flicker[i]
		l.light_energy = float(l.get_meta(&"base")) * (1.0 + 0.09 * sin(_t * 7.0 + i * 2.1) + 0.05 * sin(_t * 17.0 + i))
	for i in _motes.size():
		var m := _motes[i]
		m.position.y = fposmod(m.position.y + delta * (0.06 + 0.02 * (i % 4)), 4.2)
		m.position.x += sin(_t * 0.7 + i) * delta * 0.05


func _place() -> void:
	var k := smoothstep(0.0, 1.0, _move)
	var at: Vector3 = (_from[0] as Vector3).lerp(_to[0], k)
	_look = (_from[1] as Vector3).lerp(_to[1], k)
	at += (_look - at).normalized() * _creep
	at += Vector3(sin(_t * 0.31) * 0.08, sin(_t * 0.43) * 0.05, 0)
	camera.look_at_from_position(at, _look)


# --- the set ------------------------------------------------------------------------------------

func _stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.009, 0.018)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.33, 0.35, 0.62)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.35
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.05, 0.11)
	env.fog_density = 0.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	camera = Camera3D.new()
	camera.fov = 52.0
	add_child(camera)
	camera.current = true
	var moon := DirectionalLight3D.new()
	moon.rotation = Vector3(-0.8, 0.7, 0.0)
	moon.light_color = Color("8fa4ff")
	moon.light_energy = 0.5
	add_child(moon)
	var ember := _lit(Color(3.0, 1.6, 0.5))
	for i in 160:
		var m := MeshInstance3D.new()
		m.mesh = Look.ball(0.011)
		m.material_override = ember
		m.position = Vector3(_rng.randf_range(-4.5, 4.5), _rng.randf_range(0.0, 4.2), _rng.randf_range(-STATIONS * SPACING, 5.0))
		add_child(m)
		_motes.append(m)


## Floor, walls of rock and hanging teeth round one tableau.
func _shell(at: Node3D, i: int) -> void:
	var rock := Node3D.new()
	at.add_child(rock)
	Look.part(rock, Look.box(Vector3(20, 0.4, SPACING)), Color("1d1824"), Vector3(0, -0.2, 0))
	for k in 18:
		var p := Vector3(_rng.randf_range(-4.0, 4.0), 0.0, _rng.randf_range(-SPACING * 0.5, SPACING * 0.5))
		Look.part(rock, Look.cyl(snappedf(_rng.randf_range(0.1, 0.3), 0.05), snappedf(_rng.randf_range(0.2, 0.5), 0.05), 0.14, 7), Color("2e2738"), p)
	for side: float in [-1.0, 1.0]:
		for k in 9:
			var z := -SPACING * 0.5 + k * SPACING / 9.0
			var x := side * _rng.randf_range(5.4, 7.0)
			var h := snappedf(_rng.randf_range(2.5, 6.5), 0.5)
			Look.part(rock, Look.cyl(snappedf(_rng.randf_range(0.3, 1.0), 0.1), snappedf(_rng.randf_range(1.1, 1.9), 0.1), h, 6), ROCK.lightened(0.04 * (k % 3)),
					Vector3(x, h * 0.4, z), Vector3(_rng.randf_range(-0.18, 0.18), _rng.randf() * TAU, _rng.randf_range(-0.18, 0.18)))
	for k in 12:
		var x := _rng.randf_range(2.2, 6.0) * (1.0 if k % 2 == 0 else -1.0)
		var h := snappedf(_rng.randf_range(0.5, 1.7), 0.1)
		Look.part(rock, Look.cone(snappedf(_rng.randf_range(0.15, 0.35), 0.05), h), ROCK.darkened(0.15),
				Vector3(x, 6.2 - h * 0.5, _rng.randf_range(-SPACING * 0.5, SPACING * 0.5)), Vector3(PI, 0, 0))
	Look.bake(rock, "intro_rock_%d" % i, 0.022)


func _light(at: Node3D, p: Vector3, col: Color, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.set_meta(&"base", energy)
	at.add_child(l)
	_flicker.append(l)


static func _lit(c: Color, add := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	if add:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _shine(at: Node3D, mesh: Mesh, c: Color, p: Vector3, add := false, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _lit(c, add)
	mi.position = p
	mi.rotation = rot
	at.add_child(mi)
	return mi


## An explosion that stopped half way: a white heart, spikes of flame, a ring and everything it
## threw, all hanging in the air.
func _burst(at: Node3D, p: Vector3, size: float, core: Color, flame: Color) -> void:
	var root := Node3D.new()
	root.position = p
	root.scale = Vector3.ONE * size
	at.add_child(root)
	_shine(root, Look.ball(0.34), core * 2.4, Vector3.ZERO)
	_shine(root, Look.ball(0.6), Color(flame, 0.45), Vector3.ZERO, true)
	_shine(root, Look.ball(0.95), Color(flame, 0.16), Vector3.ZERO, true)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.25
	ring.outer_radius = 1.34
	ring.rings = 28
	ring.ring_segments = 6
	_shine(root, ring, Color(core, 0.5), Vector3.ZERO, true, Vector3(0.35, 0, 0.25))
	for i in 24:
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.7, 1), _rng.randf_range(-1, 1)).normalized()
		var long := snappedf(_rng.randf_range(0.45, 1.2), 0.1)
		var spike := _shine(root, Look.cone(0.1, long), Color(flame.lerp(core, _rng.randf()), 0.75), dir * (0.4 + long * 0.5), true)
		spike.quaternion = Quaternion(Vector3.UP, dir)
	var rubble := Node3D.new()
	root.add_child(rubble)
	for i in 30:
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 1), _rng.randf_range(-1, 1)).normalized()
		var s := snappedf(_rng.randf_range(0.05, 0.19), 0.02)
		Look.part(rubble, Look.box(Vector3(s, s * 0.7, s * 1.2)), Color("241c28"), dir * _rng.randf_range(1.0, 2.1),
				Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0))
	Look.bake(rubble, "", 0.008)
	_light(at, p, flame, 2.6, 7.5)


func _crystals(at: Node3D, p: Vector3, col: Color, n := 5) -> void:
	for i in n:
		var h := snappedf(_rng.randf_range(0.35, 1.1), 0.1)
		var off := Vector3(_rng.randf_range(-0.45, 0.45), 0, _rng.randf_range(-0.45, 0.45))
		_shine(at, Look.cyl(0.0, 0.13, h, 5), col, p + off + Vector3(0, h * 0.45, 0), false,
				Vector3(off.z * 0.9, 0, -off.x * 0.9))
	_light(at, p + Vector3.UP * 0.9, col, 1.4, 5.0)


## A Madcrawler in stone: your own body in one of its moves, held for good.
func _statue(at: Node3D, p: Vector3, yaw: float, clip: StringName, when: float, size := 1.0, armour := &"plate", weapon := &"sword") -> void:
	var root := Node3D.new()
	root.position = p
	root.rotation.y = yaw
	at.add_child(root)
	var block := Node3D.new()
	root.add_child(block)
	Look.part(block, Look.box(Vector3(1.1, 0.3, 1.1) * size), STONE.darkened(0.35), Vector3(0, 0.15 * size, 0))
	Look.part(block, Look.box(Vector3(0.9, 0.14, 0.9) * size), STONE.darkened(0.2), Vector3(0, 0.37 * size, 0))
	Look.bake(block, "intro_plinth_%.2f" % size, 0.012)
	var body := PlayerBody.make()
	if body == null:
		return
	body.position.y = 0.44 * size
	body.scale = Vector3.ONE * size
	root.add_child(body)
	body.dress(armour)
	if weapon != &"":
		var w := Items.weapon_model(weapon)
		body.socket(&"HandR").add_child(w)
		var along := Vector3(0.0, 0.3, -1.0).normalized()
		w.quaternion = Quaternion(Vector3.UP, along)
		w.position = -along * 0.05
	var stone := Look.toon(STONE)
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = stone
	CapsuleRow.pose(body, clip, when)


## Broken pillar: the stump, and the rest of it on the floor.
func _stump(into: Node3D, p: Vector3, h: float) -> void:
	Look.part(into, Look.box(Vector3(1.0, 0.25, 1.0)), STONE.darkened(0.3), p + Vector3(0, 0.12, 0))
	Look.part(into, Look.cyl(0.3, 0.42, h, 8), STONE.darkened(0.15), p + Vector3(0, h * 0.5, 0))
	Look.part(into, Look.cone(0.28, 0.5), STONE.darkened(0.15), p + Vector3(0.05, h + 0.18, 0), Vector3(0.2, 0, 0.25))
	Look.part(into, Look.cyl(0.3, 0.32, 1.5, 8), STONE.darkened(0.25), p + Vector3(0.9, 0.3, 0.7), Vector3(0, _rng.randf() * TAU, 1.52))


# --- the tableaux ---------------------------------------------------------------------------------

## The blight comes down on the kingdoms.
func _ruins(at: Node3D) -> void:
	var g := Node3D.new()
	at.add_child(g)
	_stump(g, Vector3(1.2, 0, -1.6), 2.6)
	_stump(g, Vector3(4.2, 0, -0.4), 1.5)
	_stump(g, Vector3(-3.6, 0, -2.4), 3.4)
	Look.bake(g, "intro_ruins", 0.014)
	_statue(at, Vector3(2.4, 0, 1.2), PI + 0.5, &"stagger", 0.5, 1.15, &"banded", &"")
	_statue(at, Vector3(-3.0, 0, 0.2), PI - 0.7, &"death", 0.8, 1.0, &"mail", &"")
	_burst(at, Vector3(2.9, 2.7, -1.0), 1.15, Color(1.0, 0.92, 0.6), Color(1.0, 0.4, 0.08))
	_burst(at, Vector3(-2.7, 3.2, -3.6), 0.6, Color(1.0, 0.85, 0.5), Color(0.9, 0.2, 0.1))


## The Lich of Chaos, over everyone's heads.
func _lich(at: Node3D) -> void:
	var g := Node3D.new()
	at.add_child(g)
	for step in 3:
		Look.part(g, Look.cyl(2.2 - step * 0.35, 2.35 - step * 0.35, 0.28, 12), STONE.darkened(0.45 - step * 0.06), Vector3(-2.3, 0.14 + step * 0.28, -0.6))
	Look.bake(g, "intro_dais", 0.014)
	var lich := CreatureModel.make(&"lich", Color(0.35, 1.0, 0.45))
	if lich:
		lich.position = Vector3(-2.3, 0.84, -0.6)
		lich.rotation.y = PI + 0.25
		lich.scale = Vector3.ONE * (3.3 / maxf(lich.height, 0.5))
		at.add_child(lich)
		lich.anims.play(&"idle")
		lich.anims.seek(0.4, true)
		lich.anims.pause()
	_crystals(at, Vector3(-4.3, 0, 0.6), Color(0.75, 0.35, 1.0), 7)
	_crystals(at, Vector3(-0.4, 0, -2.2), Color(0.4, 1.0, 0.45), 6)
	_burst(at, Vector3(-3.9, 3.9, -1.6), 0.55, Color(0.8, 1.0, 0.8), Color(0.3, 1.0, 0.35))
	_burst(at, Vector3(-0.5, 3.4, -2.0), 0.42, Color(0.95, 0.8, 1.0), Color(0.65, 0.2, 1.0))
	_statue(at, Vector3(1.9, 0, 0.8), 2.0, &"combat_idle", 0.3, 0.9, &"mail", &"spear")
	_statue(at, Vector3(3.3, 0, -0.9), 2.3, &"guard", 0.2, 0.9, &"scale", &"axe")


## Chaos crosses out chaos: the two of them struck through each other over the alchemists' bench.
func _formula(at: Node3D) -> void:
	var g := Node3D.new()
	at.add_child(g)
	var wood := Color("4a2f22")
	Look.part(g, Look.box(Vector3(3.2, 0.14, 1.3)), wood, Vector3(2.3, 0.95, 0))
	for s: Vector2 in [Vector2(-1.4, -0.5), Vector2(1.4, -0.5), Vector2(-1.4, 0.5), Vector2(1.4, 0.5)]:
		Look.part(g, Look.box(Vector3(0.14, 0.95, 0.14)), wood.darkened(0.2), Vector3(2.3 + s.x, 0.47, s.y))
	Look.bake(g, "intro_bench", 0.012)
	var brews := [Color(1.0, 0.3, 0.25), Color(0.3, 1.0, 0.6), Color(0.45, 0.6, 1.0), Color(1.0, 0.8, 0.2), Color(0.8, 0.35, 1.0)]
	for i in 7:
		var x := 1.0 + i * 0.43
		var col: Color = brews[i % brews.size()]
		var h := snappedf(_rng.randf_range(0.2, 0.42), 0.02)
		_shine(at, Look.cyl(0.07, 0.12, h, 8), col, Vector3(x, 1.02 + h * 0.5, _rng.randf_range(-0.35, 0.35)))
	for s: float in [-1.0, 1.0]:
		var col := Color(1.0, 0.2, 0.15) if s < 0.0 else Color(0.2, 0.95, 0.85)
		_shine(at, Look.box(Vector3(0.16, 3.0, 0.08)), Color(col, 0.85), Vector3(2.3, 2.9, -0.3), true, Vector3(0, 0, s * 0.75))
		_shine(at, Look.box(Vector3(0.5, 3.2, 0.04)), Color(col, 0.22), Vector3(2.3, 2.9, -0.34), true, Vector3(0, 0, s * 0.75))
		_light(at, Vector3(2.3 + s * 1.3, 2.6, 0.4), col, 1.8, 5.5)
	_burst(at, Vector3(2.3, 2.9, -0.5), 0.45, Color(1, 1, 1), Color(0.6, 0.5, 1.0))
	_statue(at, Vector3(0.3, 0, -0.9), PI - 0.5, &"idle", 0.4, 0.95, &"rags", &"")
	_statue(at, Vector3(4.5, 0, -0.6), PI + 0.55, &"idle", 1.3, 0.95, &"rags", &"")


## The vat where a warrior born of madness is grown, and grown again.
func _vat(at: Node3D) -> void:
	var big := CapsuleRow.pod(at, Vector3(-2.2, 0, 0), 1)
	(big.root as Node3D).scale = Vector3.ONE * 1.35
	(big.root as Node3D).rotation.y = PI + 0.3
	CapsuleRow.sleeper(big.root)
	for i in 6:
		var p := CapsuleRow.pod(at, Vector3(-5.4 + i * 1.6, 0, -3.4), 2 + i)
		(p.root as Node3D).rotation.y = PI
		CapsuleRow.sleeper(p.root)
	_light(at, Vector3(-2.2, 2.2, 1.8), CapsuleRow.GREEN, 2.2, 7.0)
	_light(at, Vector3(0.0, 2.0, -2.2), CapsuleRow.GREEN, 1.4, 6.0)
	_statue(at, Vector3(1.7, 0, 0.3), 0.7, &"idle", 0.9, 0.95, &"rags", &"")


## The army of them, driving it back.
func _army(at: Node3D) -> void:
	for row in 3:
		for k in 4:
			var p := Vector3(0.9 + k * 1.35 + row * 0.35, 0, 1.3 - row * 1.8)
			_statue(at, p, 2.1, &"heavy" if (row + k) % 3 == 0 else &"combat_idle", 0.2 + 0.17 * k, 0.92,
					[&"plate", &"splint", &"banded"][row], &"sword" if k % 2 == 0 else &"axe")
	_light(at, Vector3(4.0, 3.2, 1.0), Color(1.0, 0.65, 0.3), 2.4, 8.0)
	_light(at, Vector3(0.0, 2.4, -2.0), Color(0.35, 0.55, 1.0), 1.6, 7.0)
	_burst(at, Vector3(-2.8, 2.6, -2.8), 1.0, Color(0.9, 1.0, 0.8), Color(0.55, 0.15, 1.0))
	_crystals(at, Vector3(-3.6, 0, 0.4), Color(1.0, 0.3, 0.3), 5)


## Marched down, one behind another, into the hole.
func _descent(at: Node3D) -> void:
	var g := Node3D.new()
	at.add_child(g)
	for i in 6:
		Look.part(g, Look.box(Vector3(2.8, 0.2, 0.55)), STONE.darkened(0.3 + i * 0.09), Vector3(-2.8, 0.55 - i * 0.11, -1.4 - i * 0.5))
	for s: float in [-1.0, 1.0]:
		Look.part(g, Look.box(Vector3(0.7, 4.0, 0.8)), STONE.darkened(0.25), Vector3(-2.8 + s * 1.8, 2.0, -3.2))
	Look.part(g, Look.box(Vector3(4.4, 0.7, 1.0)), STONE.darkened(0.3), Vector3(-2.8, 4.3, -3.2))
	Look.bake(g, "intro_steps", 0.014)
	_shine(at, Look.box(Vector3(2.9, 3.9, 0.05)), Color(0.0, 0.0, 0.005), Vector3(-2.8, 2.0, -3.45))
	for i in 4:
		_statue(at, Vector3(0.2 - i * 0.95, 0, 1.8 - i * 1.15), 0.7, &"walk", 0.22 * i, 0.9, &"leather", &"")
	_light(at, Vector3(-2.8, 3.2, -1.8), Color(0.35, 1.0, 0.75), 2.2, 6.5)
	_light(at, Vector3(1.0, 2.4, 1.6), Color(1.0, 0.6, 0.25), 1.6, 6.0)


## The way shut behind them, under the seal.
func _gate(at: Node3D) -> void:
	var g := Node3D.new()
	at.add_child(g)
	for s: float in [-1.0, 1.0]:
		Look.part(g, Look.box(Vector3(1.0, 5.4, 1.0)), STONE.darkened(0.2), Vector3(s * 2.5, 2.7, -1.0))
		Look.part(g, Look.box(Vector3(1.9, 4.6, 0.4)), Color("2a2028"), Vector3(s * 1.0, 2.3, -1.2))
		for k in 4:
			Look.part(g, Look.box(Vector3(1.9, 0.14, 0.1)), Color("6b5424"), Vector3(s * 1.0, 0.7 + k * 1.15, -0.98))
	Look.part(g, Look.box(Vector3(6.4, 0.9, 1.2)), STONE.darkened(0.25), Vector3(0, 5.7, -1.0))
	Look.bake(g, "intro_gate", 0.016)
	var gold := Color(1.0, 0.82, 0.35)
	for r: Array in [[1.15, 1.25], [0.72, 0.78]]:
		var ring := TorusMesh.new()
		ring.inner_radius = r[0]
		ring.outer_radius = r[1]
		ring.rings = 40
		ring.ring_segments = 6
		_shine(at, ring, gold * 1.5, Vector3(0, 2.6, -0.85), false, Vector3(PI * 0.5, 0, 0))
	for i in 6:
		_shine(at, Look.box(Vector3(0.05, 1.9, 0.03)), gold * 1.3, Vector3(0, 2.6, -0.86), false, Vector3(0, 0, PI * i / 6.0))
	_light(at, Vector3(0, 2.6, 0.6), gold, 2.4, 7.0)
	_statue(at, Vector3(-4.0, 0, 0.6), PI + 0.9, &"guard", 0.4, 1.35, &"plate", &"sword")
	_statue(at, Vector3(4.0, 0, 0.6), PI - 0.9, &"guard", 0.4, 1.35, &"plate", &"sword")
