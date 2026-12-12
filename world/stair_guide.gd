class_name StairGuide
extends Node3D
## Once the way down has been seen: a reveal, and from then on a trail that really walks there
## (round walls, hills and pillars, not through them). Chevrons run along the floor, and a dial
## arrow hung before the eyes points the next few paces, with the walk that is left.

const GAP := 1.1          ## metres between chevrons
const AHEAD := 16.0       ## how much of the way is shown
const NEAR := 4.5         ## this close you can see the thing for yourself
const MOST := 128

var world: Node
var found := false
var _graph: WalkGraph
var _stairs: Stairs
var _route := PackedVector3Array()
var _length := 0.0
var _locked := false
var _locks := true
var _strict := true
var _remeasure := 0.0
var _reroute := 0.0
var _age := 0.0
var _since := 0.0         ## since the reveal
var _trail: Array[MultiMeshInstance3D] = []
var _dial: Node3D
var _arrow: Node3D
var _arrow_mat: StandardMaterial3D
var _label: Label3D


func setup(w: Node) -> void:
	world = w
	_graph = WalkGraph.new(w)
	_stairs = w.get_tree().get_first_node_in_group(&"stairs") as Stairs
	var chevron := _flat_mesh([Vector2(0, -0.24), Vector2(0, -0.02), Vector2(-0.34, 0.1),
		Vector2(-0.34, 0.1), Vector2(0, -0.02), Vector2(-0.24, 0.26),
		Vector2(0, -0.24), Vector2(0.34, 0.1), Vector2(0, -0.02),
		Vector2(0.34, 0.1), Vector2(0.24, 0.26), Vector2(0, -0.02)])
	# a dark one under a bright one, so it reads on lit floor and in the dark
	for layer in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = chevron
		mm.instance_count = MOST
		mm.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		var mat := _paint(Color.WHITE, layer, false)
		mat.vertex_color_use_as_albedo = true
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# the instances move about: never cull the lot by where it started
		node.custom_aabb = AABB(Vector3(-200, -60, -200), Vector3(400, 120, 400))
		add_child(node)
		_trail.append(node)


func _paint(color: Color, priority: int, on_top: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	mat.render_priority = priority + (20 if on_top else 0)
	mat.no_depth_test = on_top
	return mat


static func _flat_mesh(points: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	for p: Vector2 in points:
		verts.append(Vector3(p.x, 0.0, p.y))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _make_dial() -> void:
	_dial = Node3D.new()
	_dial.position = Vector3(0, 0.44, -1.35)
	world.player.cam.add_child(_dial)
	_arrow = Node3D.new()
	_dial.add_child(_arrow)
	var shape := _flat_mesh([Vector2(0, -0.17), Vector2(0.12, 0.01), Vector2(-0.12, 0.01),
		Vector2(-0.048, 0.01), Vector2(0.048, 0.01), Vector2(0.048, 0.12),
		Vector2(-0.048, 0.01), Vector2(0.048, 0.12), Vector2(-0.048, 0.12)])
	for layer in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = shape
		mi.material_override = _paint(Color(0.02, 0.07, 0.05, 0.9) if layer == 0 else MapArt.EXIT, layer, true)
		if layer == 0:
			mi.scale = Vector3(1.3, 1.0, 1.25)
		else:
			_arrow_mat = mi.material_override
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arrow.add_child(mi)
	_label = Label3D.new()
	_label.font = GameTheme.TITLE
	_label.font_size = 56
	_label.pixel_size = 0.0011
	_label.outline_size = 16
	_label.outline_modulate = Color(0.02, 0.04, 0.03)
	_label.no_depth_test = true
	_label.render_priority = 23
	_label.outline_render_priority = 22
	_label.position = Vector3(0, -0.15, 0)
	_dial.add_child(_label)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	_age += real
	var p: Player = world.player
	if p == null or not is_instance_valid(p) or world.get(&"hud") == null or _stairs == null:
		return
	if not found:
		var explored: Explored = world.hud.explored
		if _age > 2.0 and p.hp > 0.0 and explored and explored.has(world.map.exit) and not SpellCircle.any_open():
			reveal()
		return
	_since += real
	var on := p.hp > 0.0 and not SpellCircle.showing()
	_remeasure -= real
	_reroute -= real
	if _reroute <= 0.0:
		_reroute = 0.2
		_find_route()
	on = on and _route.size() > 1 and _length > NEAR
	visible = on
	_dial.visible = on
	if on:
		_draw_trail()
		_point(real)


## Seen for the first time.
func reveal() -> void:
	found = true
	_since = 0.0
	_make_dial()
	var down := _stairs.down
	Clock.hold(&"stairs", 0.3, 1.0)
	Sfx.play(&"unlock", 0.0, 0.65)
	Sfx.play(&"rumble", -8.0, 1.3)
	Sfx.play(&"ui_praise")
	_stairs.flare()
	world.player.kick_fov(9.0)
	StairsReveal.show_for(world, "THE WAY DOWN" if down else "THE WAY OUT",
		"Follow the light.   G walks you there." if not _stairs.locked else "Barred until its guardian falls.",
		MapArt.EXIT if down else Color(1.0, 0.85, 0.35))
	world.player.said.emit("You have found the stairs. G walks there.")
	_find_route()


## Measure the whole floor back from the stairs, trying harder each time you are not on it.
func _measure(here: Vector2i) -> void:
	_remeasure = 3.0
	_graph.forget()
	for way: Array in [[true, true], [true, false], [false, true], [false, false]]:
		_locks = way[0]
		_strict = way[1]
		_graph.flood(world.map.exit, _locks, _strict, true)
		if _near(here).x >= 0:
			return


## `here`, or the cell beside it that the measure reached, or (-1, -1).
func _near(here: Vector2i) -> Vector2i:
	if _graph.reach(here) >= 0.0:
		return here
	for off: Vector2i in WalkGraph.DIRS:
		if _graph.reach(here + off) >= 0.0:
			return here + off
	return Vector2i(-1, -1)


func _find_route() -> void:
	var p: Player = world.player
	var here: Vector2i = world.map.cell_of(p.global_position)
	if _remeasure <= 0.0 or (_near(here).x < 0 and _remeasure < 2.0):
		_measure(here)
	_route = PackedVector3Array()
	_length = 0.0
	_locked = false
	var from := _near(here)
	if from.x < 0:
		return
	var cells := _graph.path(from, true)
	var flat := PackedVector2Array([Vector2(p.global_position.x, p.global_position.z)])
	for i in range(1, cells.size()):
		var c := Vector2i(cells[i])
		flat.append(cells[i] + Vector2(0.5, 0.5))
		if not _locks and _graph.locked(c):
			_locked = true
			break
	# round off the corners of the grid
	for pass_i in 2:
		for i in range(1, flat.size() - 1):
			flat[i] = (flat[i - 1] + flat[i] * 2.0 + flat[i + 1]) * 0.25
	for i in flat.size():
		var at := Vector3(flat[i].x, 0.0, flat[i].y)
		at.y = world.map.height_at(at) + 0.16
		_route.append(at)
		if i > 0:
			_length += Vector2(flat[i].x - flat[i - 1].x, flat[i].y - flat[i - 1].y).length()


## The point `d` metres along the way, and which way it is heading there.
func _along(d: float) -> Array:
	var gone := 0.0
	for i in range(1, _route.size()):
		var a := _route[i - 1]
		var b := _route[i]
		var step := Vector2(b.x - a.x, b.z - a.z).length()
		if gone + step >= d and step > 0.001:
			return [a.lerp(b, (d - gone) / step), b - a]
		gone += step
	return [_route[-1], _route[-1] - _route[-2]]


func _draw_trail() -> void:
	# at the reveal the light races the whole way; after, only the next stretch shows
	var racing := _since < 3.0
	var end := minf(_length - 0.6, _length * clampf((_since - 0.2) / 1.2, 0.0, 1.0) if racing else AHEAD)
	var d := 1.6 + fmod(_age * 1.8, GAP)
	var n := 0
	while d < end and n < MOST:
		var spot := _along(d)
		var at: Vector3 = spot[0]
		var heading: Vector3 = spot[1]
		at.y = world.map.height_at(at) + 0.16
		var turn := Basis(Vector3.UP, atan2(-heading.x, -heading.z))
		var a := clampf((d - 1.4) * 0.8, 0.0, 1.0)
		if not racing:
			a *= clampf((AHEAD - d) / 5.0, 0.0, 1.0)
		var pulse := 0.75 + 0.25 * sin(d * 1.3 - _age * 6.0)
		var color := Color(1.0, 0.72, 0.25) if _locked else MapArt.EXIT
		_trail[0].multimesh.set_instance_transform(n, Transform3D(turn.scaled_local(Vector3(1.28, 1, 1.28)), at - Vector3(0, 0.012, 0)))
		_trail[0].multimesh.set_instance_color(n, Color(0.01, 0.06, 0.04, 0.55 * a))
		_trail[1].multimesh.set_instance_transform(n, Transform3D(turn.scaled_local(Vector3.ONE * (0.9 + 0.2 * pulse)), at))
		_trail[1].multimesh.set_instance_color(n, Color(color, a * pulse))
		n += 1
		d += GAP
	for node in _trail:
		node.multimesh.visible_instance_count = n


func _point(real: float) -> void:
	var cam: Camera3D = world.player.cam
	var aim: Vector3 = _along(minf(3.2, _length))[0]
	var to: Vector3 = aim - world.player.global_position
	var rel := wrapf(atan2(-to.x, -to.z) - cam.global_rotation.y, -PI, PI)
	# a compass dial tipped towards you: up the screen is straight ahead
	var want := Basis(Vector3.RIGHT, 0.95) * Basis(Vector3.UP, rel)
	_arrow.basis = _arrow.basis.orthonormalized().slerp(want, 1.0 - exp(-real * 12.0))
	_arrow.position.y = sin(_age * 4.0) * 0.008
	_arrow_mat.albedo_color = Color(1.0, 0.72, 0.25) if _locked else MapArt.EXIT
	_label.modulate = _arrow_mat.albedo_color.lightened(0.45)
	var text := ("LOCKED DOOR  %d m" if _locked else "STAIRS  %d m") % roundi(_length)
	if _label.text != text:
		_label.text = text
