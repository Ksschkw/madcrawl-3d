class_name HubRoom
extends Node3D
## Camp: where every clone wakes between delves. One firelit chamber with four places in it,
## each labelled where it stands: the grudges (your promoted killers, on pedestals), the
## trader, the journal and the way down. Choosing a place glides the camera to it and lays
## its page beside it.

const ORDER := [2, 1, 3, 0, 4]     ## the worst grudge takes the middle pedestal
const PEDESTALS := [Vector3(-4.6, 0, -2.6), Vector3(-2.4, 0, -3.9), Vector3(0, 0, -4.4), Vector3(2.4, 0, -3.9), Vector3(4.6, 0, -2.6)]
const TRADER_AT := Vector3(-5.0, 0, 1.0)
const JOURNAL_AT := Vector3(5.0, 0, 1.0)
const STAIRS_AT := Vector3(0, 0, 2.3)
const FIRE_AT := Vector3(0, 0, -0.9)
const HOME_EYE := Vector3(0, 4.7, 9.2)
const HOME_LOOK := Vector3(0, 0.9, -1.2)
const INK := Color("3a2614")

var _station := &""
var _picked := 0                   ## which grudge is being looked at
var _grudges: Array = []
var _slots: Array[Vector3] = []    ## where each grudge stands
var _cam: Camera3D
var _cam_tw: Tween
var _fire: OmniLight3D
var _beam_light: OmniLight3D
var _beam_outer: MeshInstance3D
var _beam_core: MeshInstance3D
var _descending := false
var _layer: CanvasLayer
var _ui: Control
var _sheet: Control
var _shards: Label
var _labels := {}                  ## station -> Label3D
var _plates: Array[Label3D] = []   ## names on the plinths, hidden up close (the page has them)
var _t := 0.0
var _medals: Array = []            ## [Medal, station] along the bottom
var _pad_was := false
var _pick := -1                    ## medal lit by the keys or a controller (-1: none, the mouse leads)
var _pad_repeat := PadNav.Repeat.new()
var _menu_hint: HBoxContainer


func _ready() -> void:
	_grudges = Grudge.active_list().duplicate()
	_grudges.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("rank", 0)) != int(b.get("rank", 0)):
			return int(a.get("rank", 0)) > int(b.get("rank", 0))
		return int(a.get("kills", 1)) > int(b.get("kills", 1)))
	_build_room()
	_build_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	LoreData.unlock_fragment(&"fr_luc_01")
	_refresh_shards()


# --- the room --------------------------------------------------------------------------------

func _build_room() -> void:
	_cam = Camera3D.new()
	_cam.fov = 55.0
	add_child(_cam)
	_cam.look_at_from_position(HOME_EYE, HOME_LOOK)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("0b080d")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("6a5a68")
	e.ambient_light_energy = 0.9
	e.fog_enabled = true
	e.fog_light_color = Color("140c14")
	e.fog_density = 0.022
	env.environment = e
	add_child(env)

	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# flagstones in rings round the fire
	var disc := Look.part(self, Look.cyl(12.0, 12.0, 0.2, 40), Color("0d1c16"), Vector3(0, -0.14, 0))
	var fsh := Shader.new()
	fsh.code = """shader_type spatial;
uniform float t = 0.0;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 24.0;
	float r = length(p);
	float ring = smoothstep(0.06, 0.0, abs(fract(r * 0.45 - TIME * 0.12) - 0.5));
	float grid = max(smoothstep(0.05, 0.0, abs(fract(p.x) - 0.5)), smoothstep(0.05, 0.0, abs(fract(p.y) - 0.5)));
	float pulse = 0.65 + 0.35 * sin(TIME * 2.0 + r * 0.6);
	vec3 base = vec3(0.05, 0.11, 0.08);
	vec3 glow = vec3(0.14, 0.92, 0.52) * (ring * 0.55 + grid * 0.25) * pulse;
	ALBEDO = base;
	EMISSION = glow;
}"""
	var fmat := ShaderMaterial.new()
	fmat.shader = fsh
	disc.material_override = fmat
	for ring in range(1, 8):
		var r := ring * 1.35
		var n := int(TAU * r / 1.5)
		for i in n:
			var a := TAU * (i + rng.randf() * 0.12) / n + ring * 0.4
			var stone := Color("4a423e").lerp(Color("3a3440"), rng.randf())
			Look.part(self, Look.box(Vector3(1.34, 0.08, 1.16)), stone, FIRE_AT + Vector3(sin(a) * r, -0.02, cos(a) * r), Vector3(0, a, 0))
	# a curved wall of blocks behind
	for course in 7:
		for i in 26:
			var a := PI + (i - 12.5 + (course % 2) * 0.5) * 0.115
			var stone := Color("453c3a").lerp(Color("2f2a34"), rng.randf())
			Look.part(self, Look.box(Vector3(1.0, 0.72, 0.6 + rng.randf() * 0.2)), stone, Vector3(sin(a) * 8.6, 0.36 + course * 0.74, cos(a) * 8.6 + 0.6), Vector3(0, a, 0))
	# the vats the clones come out of, glowing against the wall: the same capsules every floor
	# starts in, so the camp and the dungeon are one place
	var number := 41
	for x: float in [-6.7, -5.4, 5.4, 6.7]:
		var at := Vector3(x, 0, -3.6 - (6.7 - absf(x)) * 0.9)
		var pod := CapsuleRow.pod(self, at, number)
		var root: Node3D = pod.root
		root.scale = Vector3.ONE * 0.82
		root.rotation.y = PI + atan2(-at.x, -at.z + FIRE_AT.z) * 0.6
		CapsuleRow.sleeper(pod.glass)
		number += 1
	_build_trader()
	_campfire()
	_build_pedestals()
	_build_journal()
	_build_stairs()
	_labels[&"grudges"] = _sign("GRUDGES", PEDESTALS[2] + Vector3(0, 4.0, 0), Color("ff8a6a"))
	_labels[&"journal"] = _sign("JOURNAL", JOURNAL_AT + Vector3(0, 2.6, 0), Color("9ad0ff"))
	_labels[&"down"] = _sign("THE WAY DOWN", STAIRS_AT + Vector3(0, 1.1, 0.4), Color("7af0d0"))


func _sign(text: String, at: Vector3, col: Color, size := 80) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = GameTheme.TITLE
	l.font_size = size
	l.outline_size = 20
	l.pixel_size = 0.0055
	l.modulate = col
	l.outline_modulate = Color("140808")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 2
	l.outline_render_priority = 1
	l.position = at
	add_child(l)
	return l


func _campfire() -> void:
	# green sci-fi memory core in the middle of the chamber
	Look.part(self, Look.cyl(0.82, 0.95, 0.18, 18), Color("1f322a"), FIRE_AT + Vector3(0, 0.08, 0))
	Look.part(self, Look.cyl(0.55, 0.55, 0.08, 18), Color("28ff8c"), FIRE_AT + Vector3(0, 0.19, 0), Vector3.ZERO, 1.8)
	var core := Look.part(self, Look.cyl(0.28, 0.34, 1.15, 14), Color("36ffa0"), FIRE_AT + Vector3(0, 0.78, 0), Vector3.ZERO, 2.2)
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.albedo_color = Color(0.22, 1.0, 0.62, 0.72)
	core.material_override = cmat
	_fire = OmniLight3D.new()
	_fire.position = FIRE_AT + Vector3(0, 1.5, 0)
	_fire.light_color = Color("36ffa0")
	_fire.light_energy = 2.6
	_fire.omni_range = 14.0
	add_child(_fire)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 5.5, 3.0)
	fill.light_color = Color("32b878")
	fill.light_energy = 0.9
	fill.omni_range = 18.0
	add_child(fill)


func _build_pedestals() -> void:
	const METAL := [Color("b0703c"), Color("c2c6d0"), Color("f0c040")]
	_slots.clear()
	for i in mini(_grudges.size(), 5):
		_slots.append(PEDESTALS[ORDER[i]])
	for p: int in 5:
		var at: Vector3 = PEDESTALS[p]
		var who := ORDER.find(p)
		var taken := who < _grudges.size()
		var rank := int(_grudges[who].get("rank", 0)) if taken else 0
		var high := 0.7 + rank * 0.22 if taken else 0.5
		var stone := Color("6a6066") if taken else Color("3c3740")
		_plinth(at, high, stone, taken)
		if not taken:
			_sign("?", at + Vector3(0, high + 1.1, 0), Color("6a6478"), 130).no_depth_test = false
			continue
		var metal: Color = METAL[clampi(rank, 0, 2)]
		_band(at, high, metal)
		var toward := (HOME_EYE - at).normalized()
		var yaw := atan2(toward.x, toward.z)
		for s in rank + 1:
			var side := Vector3(cos(yaw), 0, -sin(yaw)) * (s - rank * 0.5) * 0.3
			var star := Look.part(self, Look.box(Vector3(0.16, 0.16, 0.05)), metal, at + Vector3(0, 0.18 + high * 0.45, 0) + Vector3(toward.x, 0, toward.z).normalized() * 0.82 + side, Vector3(0, yaw, 0), 0.7)
			star.rotate_object_local(Vector3.BACK, PI * 0.25)
		var fig := Monster.figure(StringName(_grudges[who].get("species", "goblin")))
		add_child(fig)
		fig.position = at + Vector3(0, 0.34 + high, 0)
		fig.scale = Vector3.ONE * clampf(1.45 / maxf(fig.head_height, 0.4), 0.7, 2.0)
		fig.rotation.y = yaw + PI
		for l: Label3D in fig.find_children("*", "Label3D", true, false):
			l.visible = false
		var lamp := OmniLight3D.new()
		lamp.position = at + Vector3(0, high + 2.3, 1.0)
		lamp.light_color = metal.lightened(0.3)
		lamp.light_energy = 0.9
		lamp.omni_range = 3.4
		add_child(lamp)
		var plate := _sign(String(_grudges[who].get("name", "?")), at + Vector3(0, 0.2, 1.1), Color("fff1d6"), 42)
		_plates.append(plate)


## One grudge's pedestal: a stepped eight-sided plinth, a shaft bound in iron, a carved cap and
## (for a living grudge) the candles somebody keeps lit for it. Drawn in the dungeon's ink.
func _plinth(at: Vector3, high: float, stone: Color, taken: bool) -> void:
	var p := Node3D.new()
	p.position = at
	add_child(p)
	var dark := stone.darkened(0.3)
	Look.part(p, Look.cyl(1.08, 1.16, 0.12, 8), dark, Vector3(0, 0.06, 0), Vector3(0, PI / 8.0, 0))
	Look.part(p, Look.cyl(0.92, 1.0, 0.12, 8), stone.darkened(0.15), Vector3(0, 0.18, 0), Vector3(0, PI / 8.0, 0))
	Look.part(p, Look.cyl(0.66, 0.74, high, 8), stone, Vector3(0, 0.24 + high * 0.5, 0), Vector3(0, PI / 8.0, 0))
	# iron straps down the shaft, and rivets where they bite
	for k in 4:
		var a := k * PI * 0.5
		var out := Vector3(sin(a), 0, cos(a))
		Look.part(p, Look.box(Vector3(0.1, high, 0.05)), Color("2a2630"), out * 0.69 + Vector3(0, 0.24 + high * 0.5, 0), Vector3(0, a, 0))
		for y: float in [0.34, 0.14 + high]:
			Look.part(p, Look.ball(0.04), Color("6a6470"), out * 0.73 + Vector3(0, y, 0))
	# the cap: a lip, a slab, and the iron teeth round its edge
	Look.part(p, Look.cyl(0.8, 0.68, 0.1, 8), stone.lightened(0.08), Vector3(0, 0.29 + high, 0), Vector3(0, PI / 8.0, 0))
	Look.part(p, Look.cyl(0.9, 0.9, 0.1, 8), stone.lightened(0.15), Vector3(0, 0.39 + high, 0), Vector3(0, PI / 8.0, 0))
	if not taken:
		# an empty one is chipped: a bite out of its cap and the piece on the floor
		Look.part(p, Look.box(Vector3(0.36, 0.14, 0.3)), stone.lightened(0.1), Vector3(0.95, 0.31, 0.55), Vector3(0.3, 0.7, 0.4))
		Look.outline(p, 0.012)
		return
	for k in 8:
		var a := k * TAU / 8.0
		Look.part(p, Look.cone(0.06, 0.2), Color("3a3440"), Vector3(sin(a) * 0.86, 0.54 + high, cos(a) * 0.86))
	# candles on the lower step, toward whoever looks
	for c: Array in [[-0.62, 0.2], [0.55, 0.14], [-0.3, 0.12]]:
		var spot := Vector3(c[0], 0.24, 0.0)
		spot.z = sqrt(maxf(0.0, 0.92 * 0.92 - spot.x * spot.x)) - 0.08
		Look.part(p, Look.cyl(0.05, 0.055, c[1], 8), Color("efe3c0"), spot + Vector3(0, c[1] * 0.5, 0))
		Look.part(p, Look.ball(0.045, 0.1), Color("ffc860"), spot + Vector3(0, c[1] + 0.06, 0), Vector3.ZERO, 2.4)
	Look.outline(p, 0.012)


## The metal of a grudge's rank, as a band round its pedestal.
func _band(at: Vector3, high: float, metal: Color) -> void:
	var b := Look.part(self, Look.cyl(0.78, 0.78, 0.12, 8), metal, at + Vector3(0, 0.3 + high * 0.72, 0), Vector3(0, PI / 8.0, 0), 0.25)
	Look.outline(b, 0.01)


func _build_trader() -> void:
	var stall := Node3D.new()
	stall.position = TRADER_AT
	stall.rotation.y = 0.75
	add_child(stall)
	# posts with brass caps
	for x: float in [-1.15, 1.15]:
		Look.part(stall, Look.cyl(0.09, 0.1, 0.16, 8), Props.WOOD_DARK.darkened(0.2), Vector3(x, 0.08, -0.5))
		Look.part(stall, Look.cyl(0.065, 0.075, 2.35, 8), Props.WOOD_DARK, Vector3(x, 1.25, -0.5))
		Look.part(stall, Look.ball(0.1), Props.BRASS, Vector3(x, 2.48, -0.5))
	# a striped awning, its edge cut in scallops
	for i in 6:
		var col := Color("9c2418") if i % 2 == 0 else Color("e8d9b0")
		Look.part(stall, Look.box(Vector3(0.42, 0.05, 1.25)), col, Vector3(-1.05 + i * 0.42, 2.36, -0.15), Vector3(0.24, 0, 0))
		Look.part(stall, Look.box(Vector3(0.2, 0.2, 0.03)), col, Vector3(-1.05 + i * 0.42, 2.12, 0.47), Vector3(0, 0, PI * 0.25))
	# the counter: a top with a lip, boards down the front, a kick at the foot
	Look.part(stall, Look.box(Vector3(2.5, 0.1, 0.95)), Props.WOOD, Vector3(0, 0.95, 0.1))
	Look.part(stall, Look.box(Vector3(2.56, 0.05, 1.0)), Props.WOOD.lightened(0.12), Vector3(0, 1.02, 0.1))
	for i in 7:
		Look.part(stall, Look.box(Vector3(0.32, 0.86, 0.08)), Props.WOOD_DARK.lerp(Props.WOOD, 0.25 * (i % 3)), Vector3(-1.05 + i * 0.35, 0.47, 0.55))
	Look.part(stall, Look.box(Vector3(2.4, 0.12, 0.12)), Props.WOOD_DARK.darkened(0.25), Vector3(0, 0.06, 0.6))
	Look.part(stall, Look.box(Vector3(2.44, 0.08, 0.1)), Props.BRASS, Vector3(0, 0.84, 0.6), Vector3.ZERO, 0.15)
	# her kettle, her scales, a row of bottles and the shards she takes
	Look.part(stall, Look.ball(0.26, 0.4), Props.BRASS, Vector3(-0.8, 1.24, 0.05))
	Look.part(stall, Look.cyl(0.1, 0.14, 0.08, 10), Props.BRASS.darkened(0.2), Vector3(-0.8, 1.46, 0.05))
	Look.part(stall, Look.cyl(0.04, 0.08, 0.36, 8), Props.BRASS, Vector3(-0.52, 1.3, 0.05), Vector3(0, 0, -0.9))
	Look.part(stall, Look.cyl(0.03, 0.03, 0.55, 6), Props.BRASS.darkened(0.1), Vector3(-0.25, 1.32, -0.2))
	Look.part(stall, Look.box(Vector3(0.5, 0.025, 0.025)), Props.BRASS, Vector3(-0.25, 1.58, -0.2))
	for sx: float in [-0.22, 0.22]:
		Look.part(stall, Look.cyl(0.09, 0.06, 0.03, 10), Props.BRASS, Vector3(-0.25 + sx, 1.42, -0.2))
	for i in 4:
		var col: Color = [Color("e0435a"), Color("4a9ae0"), Color("7ac843"), Color("e0b030")][i]
		var bx := 0.1 + i * 0.24
		Look.part(stall, Look.ball(0.1, 0.18), col, Vector3(bx, 1.13, 0.22), Vector3.ZERO, 0.6)
		Look.part(stall, Look.cyl(0.03, 0.04, 0.12, 8), Color("cfc6b4"), Vector3(bx, 1.27, 0.22))
		Look.part(stall, Look.cyl(0.035, 0.03, 0.05, 6), Props.WOOD, Vector3(bx, 1.35, 0.22))
	for i in 3:
		Look.part(stall, Look.cone(0.09, 0.34), Color("ffd24a"), Vector3(0.85 + i * 0.13, 1.21, -0.15 + i * 0.07), Vector3(0, 0, (i - 1) * 0.35), 1.4)
	# a lantern hung under the awning
	Look.part(stall, Look.cyl(0.01, 0.01, 0.3, 4), Color("2a2630"), Vector3(0.6, 2.05, 0.15))
	Look.part(stall, Look.cyl(0.08, 0.1, 0.2, 6), Props.BRASS.darkened(0.2), Vector3(0.6, 1.82, 0.15))
	Look.part(stall, Look.ball(0.07), Color("ffd08a"), Vector3(0.6, 1.8, 0.15), Vector3.ZERO, 2.2)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0.6, 1.75, 0.5)
	glow.light_color = Color("ffc880")
	glow.light_energy = 0.9
	glow.omni_range = 3.2
	stall.add_child(glow)
	Look.outline(stall, 0.011)
	var barrel := Props.barrel()
	barrel.position = Vector3(1.65, 0, 0.3)
	stall.add_child(barrel)
	var crate := Props.crate()
	crate.position = Vector3(-1.8, 0, 0.1)
	stall.add_child(crate)
	var mother := PlayerBody.make()
	if mother:
		stall.add_child(mother)
		mother.dress(&"leather")
		mother.position = Vector3(0, 0, -0.55)
		mother.rotation.y = PI


func _build_journal() -> void:
	var desk := Node3D.new()
	desk.position = JOURNAL_AT
	desk.rotation.y = -0.75
	add_child(desk)
	Look.part(desk, Look.cyl(0.12, 0.34, 1.05, 8), Props.WOOD_DARK, Vector3(0, 0.52, 0))
	var top := Node3D.new()
	top.position = Vector3(0, 1.12, 0)
	top.rotation.x = 0.42
	desk.add_child(top)
	Look.part(top, Look.box(Vector3(1.15, 0.09, 0.8)), Props.WOOD, Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		Look.part(top, Look.box(Vector3(0.48, 0.07, 0.62)), Color("f2e6c4"), Vector3(side * 0.25, 0.08, 0), Vector3(0, 0, side * 0.09), 0.25)
		for i in 5:
			Look.part(top, Look.box(Vector3(0.34, 0.01, 0.025)), Color("5a3d1c"), Vector3(side * 0.25, 0.125 + side * 0.0, -0.2 + i * 0.1), Vector3(0, 0, side * 0.09))
	for i in 9:
		var col: Color = [Color("3c201c"), Color("221c28"), Color("2c2a1e"), Color("4a3420")][i % 4]
		Look.part(desk, Look.box(Vector3(0.55, 0.13, 0.4)), col, Vector3(1.05 + (i / 5) * 0.62, 0.07 + (i % 5) * 0.135, -0.35), Vector3(0, (i % 3) * 0.14 - 0.14, 0))
	var lamp := Props.torch(false)
	lamp.position = Vector3(-0.85, 0.9, 0)
	lamp.scale = Vector3.ONE * 0.7
	desk.add_child(lamp)
	var glow := OmniLight3D.new()
	glow.position = Vector3(-0.6, 2.0, 0.4)
	glow.light_color = Color("ffd9a0")
	glow.light_energy = 1.1
	glow.omni_range = 3.5
	desk.add_child(glow)


func _build_stairs() -> void:
	# dark pit opening in the flagstones
	Look.part(self, Look.cyl(1.18, 1.24, 0.18, 24), Color("3c3640"), STAIRS_AT + Vector3(0, 0.05, 0))
	Look.part(self, Look.cyl(0.98, 0.98, 0.2, 24), Color("030408"), STAIRS_AT + Vector3(0, 0.06, 0))
	# glowing cylinder of light descending into the hole and rising offscreen
	var beam_h := 24.0
	var outer_m := CylinderMesh.new()
	outer_m.top_radius = 0.88
	outer_m.bottom_radius = 0.96
	outer_m.height = beam_h
	outer_m.cap_top = false
	outer_m.cap_bottom = false
	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	outer_mat.albedo_color = Color(0.28, 0.9, 0.82, 0.26)
	_beam_outer = MeshInstance3D.new()
	_beam_outer.mesh = outer_m
	_beam_outer.material_override = outer_mat
	_beam_outer.position = STAIRS_AT + Vector3(0, beam_h * 0.5 - 0.1, 0)
	add_child(_beam_outer)

	var core_m := CylinderMesh.new()
	core_m.top_radius = 0.34
	core_m.bottom_radius = 0.44
	core_m.height = beam_h
	core_m.cap_top = false
	core_m.cap_bottom = false
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	core_mat.albedo_color = Color(0.75, 1.0, 0.94, 0.52)
	_beam_core = MeshInstance3D.new()
	_beam_core.mesh = core_m
	_beam_core.material_override = core_mat
	_beam_core.position = STAIRS_AT + Vector3(0, beam_h * 0.5 - 0.1, 0)
	add_child(_beam_core)

	_beam_light = OmniLight3D.new()
	_beam_light.position = STAIRS_AT + Vector3(0, 1.1, 0)
	_beam_light.light_color = Color("58f0d0")
	_beam_light.light_energy = 2.2
	_beam_light.omni_range = 5.5
	add_child(_beam_light)


func _process(delta: float) -> void:
	_t += delta
	if not _descending:
		var sd := _pad_repeat.tick(delta)
		if sd != Vector2.ZERO:
			_nav(sd)
	var pad_now := Options.using_controller()
	if pad_now != _pad_was:
		_pad_was = pad_now
		_relabel_medals()
	if _fire:
		_fire.light_energy = 2.4 + sin(_t * 9.0) * 0.18 + sin(_t * 23.0) * 0.1
	if _beam_outer and _beam_core:
		var pulse := 1.0 + sin(_t * 2.8) * 0.06
		_beam_outer.scale = Vector3(pulse, 1.0, pulse)
		_beam_core.scale = Vector3(1.0 + sin(_t * 4.2) * 0.09, 1.0, 1.0 + sin(_t * 4.2) * 0.09)
		if _beam_light and not _descending:
			_beam_light.light_energy = 2.1 + sin(_t * 3.1) * 0.35
	var near := _station_under_mouse()
	for id: StringName in _labels:
		var want := Vector3.ONE * (1.22 if id == near else 1.0)
		var l: Label3D = _labels[id]
		l.scale = l.scale.lerp(want, minf(1.0, delta * 12.0))
		l.visible = _station == &""
	for plate in _plates:
		plate.visible = _station != &"grudges"


# --- moving about ----------------------------------------------------------------------------

func _station_under_mouse() -> StringName:
	if _station != &"" or _cam == null:
		return &""
	var mouse := get_viewport().get_mouse_position()
	var best := &""
	var closest := 150.0
	for pair: Array in [[&"grudges", PEDESTALS[2] + Vector3.UP * 1.8], [&"journal", JOURNAL_AT + Vector3.UP * 1.2], [&"down", STAIRS_AT + Vector3.UP * 0.4]]:
		var d := _cam.unproject_position(pair[1]).distance_to(mouse)
		if d < closest:
			closest = d
			best = pair[0]
	return best


func _go(station: StringName) -> void:
	if station == &"down":
		_descend()
		return
	Sfx.play(&"ui_pick")
	_station = station
	_picked = clampi(_picked, 0, maxi(0, _slots.size() - 1))
	_aim()
	_lay_page()


func _aim() -> void:
	var eye := HOME_EYE
	var look := HOME_LOOK
	match _station:
		&"grudges":
			if _slots.is_empty():
				eye = Vector3(0, 3.2, 2.6)
				look = Vector3(0, 1.4, -4.0)
			else:
				var at := _slots[_picked]
				eye = at + Vector3(at.x * -0.12, 2.5, 4.2)
				look = at + Vector3(0, 1.55, 0)
		&"trader":
			eye = TRADER_AT + Vector3(2.9, 2.5, 3.2)
			look = TRADER_AT + Vector3(0, 1.3, 0)
		&"journal":
			eye = JOURNAL_AT + Vector3(-2.6, 2.6, 3.0)
			look = JOURNAL_AT + Vector3(0, 1.1, 0)
	var goal := Transform3D(Basis.IDENTITY, eye).looking_at(look, Vector3.UP)
	if _station != &"":
		# the page covers the right of the screen: slide sideways so the thing sits on the left
		goal.origin += goal.basis.x * eye.distance_to(look) * 0.26
	var from := _cam.global_transform
	if _cam_tw:
		_cam_tw.kill()
	_cam_tw = create_tween()
	_cam_tw.tween_method(func(k: float) -> void: _cam.global_transform = from.interpolate_with(goal, k), 0.0, 1.0, 0.7) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _home() -> void:
	Sfx.play(&"ui_pick", -6.0, 0.8)
	_station = &""
	_close_page()
	_aim()


func _cycle(by: int) -> void:
	if _station != &"grudges" or _slots.size() < 2:
		return
	# left and right as they stand on screen, not in order of rank
	var order: Array = range(_slots.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _slots[a].x < _slots[b].x)
	_picked = order[posmod(order.find(_picked) + by, order.size())]
	Sfx.play(&"ui_pick")
	_aim()
	_lay_page()


func _descend() -> void:
	if _descending or Transition.busy():
		return
	_descending = true
	Sfx.play(&"ui_praise")
	if _cam_tw:
		_cam_tw.kill()
	if _cam:
		var from := _cam.global_transform
		var goal := Transform3D(Basis.IDENTITY, STAIRS_AT + Vector3(0, 1.45, 0.35)).looking_at(STAIRS_AT + Vector3(0, 0.15, 0), Vector3.UP)
		var tw := create_tween().set_parallel()
		tw.tween_method(func(k: float) -> void:
			if is_instance_valid(_cam):
				_cam.global_transform = from.interpolate_with(goal, k), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		if _beam_light:
			tw.tween_property(_beam_light, ^"light_energy", 5.5, 0.5)
		tw.chain().tween_callback(func() -> void:
			Run.new_run()
			Transition.run(get_tree(), get_tree().change_scene_to_file.bind("res://game/main.tscn"), "FLOOR 1"))
	else:
		Run.new_run()
		Transition.run(get_tree(), get_tree().change_scene_to_file.bind("res://game/main.tscn"), "FLOOR 1")


func _input(event: InputEvent) -> void:
	Options.note_input(event)
	if event is InputEventMouseMotion and _pick >= 0 and _station == &"":
		_light(-1)       # the mouse leads again


func _unhandled_input(event: InputEvent) -> void:
	if _descending:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var over := _station_under_mouse()
		if over != &"":
			_go(over)
		return
	var d := PadNav.dir_of(event)
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_A: d = Vector2.LEFT
			KEY_D: d = Vector2.RIGHT
			KEY_W: d = Vector2.UP
			KEY_S: d = Vector2.DOWN
	if d != Vector2.ZERO and not (event is InputEventKey and event.echo):
		_nav(d)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A:
				_accept()
			JOY_BUTTON_B, JOY_BUTTON_START:
				if _station != &"":
					_home()
				else:
					_to_title()
			JOY_BUTTON_LEFT_SHOULDER:
				_cycle(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				_cycle(1)
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).physical_keycode:
		KEY_1, KEY_KP_1:
			_go(&"grudges")
		KEY_2, KEY_KP_2:
			_go(&"trader")
		KEY_3, KEY_KP_3:
			_go(&"journal")
		KEY_ENTER, KEY_KP_ENTER:
			_accept()
		KEY_SPACE, KEY_E:
			if _station != &"" or _pick >= 0:
				_accept()
		KEY_ESCAPE, KEY_BACKSPACE:
			if _station != &"":
				_home()
			elif (event as InputEventKey).physical_keycode == KEY_ESCAPE:
				_to_title()


## By the fire, Esc (or B / Circle) leaves the camp for the main menu. The next run starts there.
func _to_title() -> void:
	if _descending or Transition.busy():
		return
	_descending = true
	Sfx.play(&"ui_pick", -6.0, 0.8)
	var main_script := load("res://game/main.gd") as GDScript
	main_script.set(&"_title_shown", false)
	Run.new_run()
	Transition.run(get_tree(), get_tree().change_scene_to_file.bind("res://game/main.tscn"), "MADCRAWL")


## Arrows, WASD, the D-pad or the stick. By the fire: walk the medals along the bottom. On a page:
## left / right turn to the next grudge, otherwise walk the page's buttons.
func _nav(d: Vector2) -> void:
	if _station == &"":
		if _medals.is_empty():
			return
		var by := PadNav.list_step(d)
		_light(posmod((_pick if _pick >= 0 else (_medals.size() - 1 if by < 0 else -1)) + by, _medals.size()))
		return
	if d.x != 0.0 and _station == &"grudges" and _slots.size() > 1:
		_cycle(int(d.x))
		return
	if _sheet == null:
		return
	_pick = maxi(_pick, 0)
	var cur := get_viewport().gui_get_focus_owner()
	PadNav.focus(PadNav.step(_sheet, cur if cur and _sheet.is_ancestor_of(cur) else null, d))


## Enter, Space, E or A: by the fire, go where the lit medal says (with none lit, go down, as
## Enter always did); on a page, press the button the highlight is on.
func _accept() -> void:
	if _station == &"":
		if _pick >= 0 and _pick < _medals.size():
			_go(_medals[_pick][1])
		else:
			_descend()
		return
	var cur := get_viewport().gui_get_focus_owner()
	if cur and _sheet and _sheet.is_ancestor_of(cur):
		PadNav.press(cur)
	else:
		_focus_page()


func _focus_page() -> void:
	if _sheet == null or not is_instance_valid(_sheet):
		return
	var all := PadNav.controls(_sheet)
	if not all.is_empty():
		var first: Control = all[0]
		first.focus_mode = Control.FOCUS_ALL
		first.grab_focus()


## Lights medal `i` for the keys or a controller (-1 lights none).
func _light(i: int) -> void:
	if i == _pick:
		return
	if _pick >= 0 and _pick < _medals.size():
		(_medals[_pick][0])._hover(false)
	_pick = i
	if _pick >= 0:
		(_medals[_pick][0])._hover(true)
	_relabel_medals()


## With a controller the medals have no number keys: the lit one shows the button that takes you.
func _relabel_medals() -> void:
	var pad := Options.using_controller()
	if _menu_hint:
		for ch in _menu_hint.get_children():
			ch.queue_free()
		_menu_hint.add_child(KeyHint.new(Options.btn_short(&"back") if pad else "Esc", "main menu").tint(GameTheme.RUNE, true))
	var keys := ["1", "2", "3", "Enter"]
	for i in _medals.size():
		var m: Control = _medals[i][0]
		if pad:
			m.set(&"key", Options.btn_short(&"confirm") if i == _pick else "")
		else:
			m.set(&"key", keys[i] if i < keys.size() else "")


# --- the pages -------------------------------------------------------------------------------

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	_ui = Control.new()
	_ui.theme = GameTheme.make()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_ui)

	var head := VBoxContainer.new()
	head.position = Vector2(34, 18)
	head.add_theme_constant_override(&"separation", 0)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(head)
	var title := DeathFlow._ink("THE MEMORY", GameTheme.TITLE, 64, GameTheme.RUNE)
	title.add_theme_constant_override(&"outline_size", 10)
	title.add_theme_color_override(&"font_outline_color", Color("140808"))
	head.add_child(title)
	var sub := DeathFlow._ink("Every clone wakes here. Settle up, then go back down.", GameTheme.LORE, 24, Color(GameTheme.RUNE, 0.85))
	sub.add_theme_constant_override(&"outline_size", 6)
	sub.add_theme_color_override(&"font_outline_color", Color("140808"))
	head.add_child(sub)

	_shards = DeathFlow._ink("", GameTheme.TITLE, 40, Color("ffd24a"))
	_shards.add_theme_constant_override(&"outline_size", 8)
	_shards.add_theme_color_override(&"font_outline_color", Color("140808"))
	_shards.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_shards.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_shards.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_shards.offset_left = -420
	_shards.offset_right = -34
	_shards.offset_top = 24
	_ui.add_child(_shards)

	_menu_hint = HBoxContainer.new()
	_menu_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_menu_hint)

	var bar := Control.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(bar)
	var x := 40.0
	for spec: Array in [["GRUDGES", "1", Color("7e1a12"), 56.0, &"grudges"], ["TRADER", "2", Color("8a5c14"), 56.0, &"trader"], ["JOURNAL", "3", Color("2c4466"), 56.0, &"journal"], ["GO DOWN", "Enter", Color("1c6a56"), 74.0, &"down"]]:
		var m := DeathFlow.Medal.new()
		m.text = spec[0]
		m.key = spec[1]
		m.colour = spec[2]
		m.size = Vector2.ONE * float(spec[3]) * 2.0
		m.pivot_offset = m.size * 0.5
		m.position = Vector2(x, -m.size.y - 30.0)
		x += m.size.x + 20.0
		var station: StringName = spec[4]
		m.pressed.connect(func() -> void: _go(station))
		bar.add_child(m)
		_medals.append([m, station])
	_relabel_medals()


func _refresh_shards() -> void:
	_shards.text = "%d SUNSHARDS" % int(Profile.data.get("sunshards", 0))


func _close_page() -> void:
	if _sheet:
		var old := _sheet
		_sheet = null
		var tw := create_tween()
		tw.tween_property(old, ^"position:x", _ui.size.x + 40.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_callback(old.queue_free)


func _lay_page() -> void:
	var fresh := _sheet == null
	if _sheet:
		_sheet.queue_free()
	var view := _ui.size
	_sheet = DeathFlow.Parchment.new()
	_sheet.size = Vector2(570, minf(690.0, view.y - 120.0))
	_sheet.position = Vector2(view.x - _sheet.size.x - 36.0, 92.0)
	_ui.add_child(_sheet)
	var col := VBoxContainer.new()
	col.position = Vector2(46, 34)
	col.size = _sheet.size - Vector2(92, 68)
	col.add_theme_constant_override(&"separation", 8)
	_sheet.add_child(col)
	match _station:
		&"grudges":
			_page_grudges(col)
		&"trader":
			_page_trader(col)
		&"journal":
			_page_journal(col)
	var spring := Control.new()
	spring.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spring)
	var back := _button(Options.adapt_text("back to the fire  (Esc)"))
	back.pressed.connect(_home)
	col.add_child(back)
	if _pick >= 0 or Options.using_controller():
		_focus_page.call_deferred()
	if fresh:
		var rest := _sheet.position.x
		_sheet.position.x = view.x + 40.0
		create_tween().tween_property(_sheet, ^"position:x", rest, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _head(col: VBoxContainer, title: String, says: String) -> void:
	var t := DeathFlow._ink(title, DeathFlow._hand(3), 34, INK, true)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	if says != "":
		_line(col, says, 20, 0.7, true)
	var rule := DeathFlow.Rule.new()
	rule.custom_minimum_size = Vector2(0, 22)
	col.add_child(rule)


func _line(col: Container, text: String, size: int, strength := 1.0, centred := false) -> Label:
	var l := DeathFlow._ink(text, GameTheme.LORE, size, Color(INK, strength), centred)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(l)
	return l


## A button that belongs on paper: ink rule round it, filled with ink under the mouse.
func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override(&"font", GameTheme.LORE)
	b.add_theme_font_size_override(&"font_size", 21)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(INK, 0.9) if state in [&"hover", &"pressed"] else Color(INK, 0.07)
		box.border_color = Color(INK, 0.3 if state == &"disabled" else 0.75)
		box.set_border_width_all(2)
		if state == &"focus":
			# the keys or a controller are on it: a thick ring of ink, the face left as it is
			box.bg_color = Color(INK, 0.0)
			box.border_color = Color("b0331f")
			box.set_border_width_all(4)
		box.set_corner_radius_all(3)
		box.content_margin_left = 14
		box.content_margin_right = 14
		box.content_margin_top = 5
		box.content_margin_bottom = 6
		b.add_theme_stylebox_override(state, box)
	b.add_theme_color_override(&"font_color", INK)
	b.add_theme_color_override(&"font_hover_color", Color("f3e6c4"))
	b.add_theme_color_override(&"font_pressed_color", Color("f3e6c4"))
	b.add_theme_color_override(&"font_disabled_color", Color(INK, 0.4))
	return b


func _scroller(col: VBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 20.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 14)
	scroll.add_child(list)
	return list


func _page_grudges(col: VBoxContainer) -> void:
	if _slots.is_empty():
		_head(col, "NO GRUDGES YET", "")
		_line(col, "When a monster kills you it takes a name, grows stronger and waits for you on a later floor. It stands here until you settle the score.", 24, 0.9, true)
		return
	var e: Dictionary = _grudges[_picked]
	var rank := int(e.get("rank", 0))
	_head(col, String(e.get("name", "?")).to_upper(), "%s  •  %s" % [Grudge.rank_title(rank), String(Defs.monster(StringName(e.get("species", "goblin"))).get("name", "monster"))])
	var kills := int(e.get("kills", 1))
	_line(col, "Has killed you %s. Last seen on floor %d." % ["once" if kills == 1 else ("twice" if kills == 2 else "%d times" % kills), int(e.get("depth", 1))], 23)
	for t: String in e.get("traits", []):
		var id := StringName(t)
		var name := String((TraitsData.TRAITS.get(id, {}) as Dictionary).get("name", t.capitalize()))
		_line(col, "%s. %s" % [name, TraitsData.SAYS.get(id, "")], 22)
	var stolen := String(e.get("stolen", ""))
	if stolen != "":
		_line(col, "It carries your %s. Kill it to take it back." % Defs.item(StringName(stolen)).get("name", stolen), 22)
	_line(col, "Settle it: kill it below for 50 gold or more.", 20, 0.65)
	if _slots.size() > 1:
		var turn := HBoxContainer.new()
		turn.alignment = BoxContainer.ALIGNMENT_CENTER
		turn.add_theme_constant_override(&"separation", 16)
		col.add_child(turn)
		var prev := _button("<  previous")
		prev.pressed.connect(_cycle.bind(-1))
		turn.add_child(prev)
		var next := _button("next  >")
		next.pressed.connect(_cycle.bind(1))
		turn.add_child(next)


func _page_trader(col: VBoxContainer) -> void:
	var clones := (Profile.data.get("clones", []) as Array).size()
	_head(col, "MOTHER BRASS", "\"%s\"" % HubLines.line_for(&"mother", clones, Run.depth))
	_line(col, "Sunshards buy things that last: a clone keeps them through death. You earn shards by dying deep and finding journal pages.", 19, 0.7)
	var list := _scroller(col)
	var unlocks: Dictionary = Profile.data.get("unlocks", {})
	var shards := int(Profile.data.get("sunshards", 0))
	var active := String(Profile.data.get("active_kit", ""))
	for uid: StringName in LoreData.META_UNLOCKS:
		if uid == &"decay_ladder":
			continue
		var u: Dictionary = LoreData.META_UNLOCKS[uid]
		var key := String(uid)
		var owned := bool(unlocks.get(key, false))
		var cost := int(u.get("cost", 0))
		var kit := key.begins_with("kit_")
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 10)
		list.add_child(row)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override(&"separation", 0)
		row.add_child(words)
		_line(words, String(u.name).replace("Kit: ", "Start as "), 23)
		_line(words, String(u.note), 17, 0.65)
		var b := _button("%d shards" % cost if not owned else (("equipped" if active == key else "equip") if kit else "owned"))
		b.disabled = (not owned and cost > shards) or (owned and not kit)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size = Vector2(116, 0)
		b.pressed.connect(_buy.bind(key, cost, kit))
		row.add_child(b)


func _buy(key: String, cost: int, kit: bool) -> void:
	var unlocks: Dictionary = Profile.data.get("unlocks", {})
	if bool(unlocks.get(key, false)):
		if kit:
			Profile.data["active_kit"] = "" if String(Profile.data.get("active_kit", "")) == key else key
	elif int(Profile.data.get("sunshards", 0)) >= cost:
		Profile.data["sunshards"] = int(Profile.data.get("sunshards", 0)) - cost
		unlocks[key] = true
		Profile.data["unlocks"] = unlocks
		if kit:
			Profile.data["active_kit"] = key
		Sfx.play(&"unlock")
	Profile.save()
	_refresh_shards()
	_lay_page()


func _page_journal(col: VBoxContainer) -> void:
	var known: Dictionary = Profile.data.get("lore", {})
	var found: Array = []
	for fid: StringName in LoreData.FRAGMENTS:
		if bool(known.get(String(fid), false)):
			found.append(LoreData.FRAGMENTS[fid])
	_head(col, "THE JOURNAL", "%d of %d pages found" % [found.size(), LoreData.FRAGMENTS.size()])
	var list := _scroller(col)
	for f: Dictionary in found:
		var entry := VBoxContainer.new()
		entry.add_theme_constant_override(&"separation", 2)
		list.add_child(entry)
		_line(entry, String(f.title), 24)
		_line(entry, String(f.text), 19, 0.75)
	if found.is_empty():
		_line(list, "Pages turn up down below, on the dead and in quiet rooms.", 22, 0.8, true)
