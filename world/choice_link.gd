class_name ChoiceLink
extends Node3D
## Things you may take only one of, chained together on the floor in glowing gold so the choice
## is plain to see. Walk near and you are told; take one and the chain snaps, and the others
## crumble away in a puff of gold dust.

const GOLD := Color("ffc63a")

var world: Node
var offers: Array[Loot] = []
var _mat: StandardMaterial3D
var _told := false
var _t := 0.0


## Ties these together: taking one makes the rest vanish.
static func bind(w: Node, the_offers: Array[Loot]) -> ChoiceLink:
	var link := ChoiceLink.new()
	link.world = w
	link.offers = the_offers.duplicate()
	for o in the_offers:
		o.altar_mates = the_offers.duplicate()
		o.choice_link = link
	w.add_child(link)
	return link


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = GOLD
	_mat.metallic = 0.6
	_mat.roughness = 0.3
	_mat.emission_enabled = true
	_mat.emission = GOLD
	_mat.emission_energy_multiplier = 1.6
	var ring := TorusMesh.new()
	ring.inner_radius = 0.07
	ring.outer_radius = 0.12
	ring.rings = 10
	ring.ring_segments = 6
	ring.material = _mat
	var xforms: Array[Transform3D] = []
	var pts: Array[Vector3] = []
	for o in offers:
		if is_instance_valid(o):
			pts.append(o.global_position)
	# one strand from each to the next, and round to the first when there are three or more
	var pairs := []
	for i in pts.size() - 1:
		pairs.append([pts[i], pts[i + 1]])
	if pts.size() >= 3:
		pairs.append([pts[pts.size() - 1], pts[0]])
	var map: DungeonMap = world.map if world and world.get(&"map") != null else null
	var n := 0
	for pr: Array in pairs:
		var a: Vector3 = pr[0]
		var b: Vector3 = pr[1]
		var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var len := flat.length()
		if len < 0.5:
			continue
		var dir := flat / len
		var count := int(len / 0.2)
		for k in range(2, count - 1):
			var p := a + flat * (float(k) / float(count))
			p.y = (map.height_at(p) if map else a.y) + 0.09
			var basis := Basis.looking_at(dir, Vector3.UP)
			# every other link turns on its side, as a chain does
			basis = basis * Basis(Vector3.FORWARD, PI * 0.5 if k % 2 == 0 else 0.0) * Basis(Vector3.RIGHT, PI * 0.5)
			xforms.append(Transform3D(basis, p))
			n += 1
	if n == 0:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ring
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _process(delta: float) -> void:
	_t += delta
	if _mat:
		_mat.emission_energy_multiplier = 1.4 + 0.6 * sin(_t * 3.0)
	if _told or world == null or world.get(&"player") == null:
		return
	var p: Node3D = world.player
	for o in offers:
		if is_instance_valid(o) and o.global_position.distance_to(p.global_position) < 3.2:
			_told = true
			if p.has_signal(&"said"):
				p.said.emit("These are chained together in gold. Take one, and the others vanish.")
			break


## One was taken: the chain breaks and the others go.
func snap(kept: Loot) -> void:
	var gone := 0
	for o in offers:
		if is_instance_valid(o) and o != kept:
			gone += 1
			_crumble(o)
	offers.clear()
	if world and world.get(&"player") != null and gone > 0 and world.player.has_signal(&"said"):
		world.player.said.emit("The gold chain snaps. The other %s crumble%s to dust." % ["offer" if gone == 1 else "offers", "s" if gone == 1 else ""])
	Sfx.play(&"shatter", -4.0, 1.4)
	set_process(false)
	if _mat:
		var tw := create_tween()
		tw.tween_property(_mat, ^"emission_energy_multiplier", 6.0, 0.12)
		tw.tween_property(_mat, ^"albedo_color", Color(GOLD, 0.0), 0.6)
		tw.parallel().tween_property(_mat, ^"emission_energy_multiplier", 0.0, 0.6)
		tw.tween_callback(queue_free)
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else:
		queue_free()


func _crumble(o: Loot) -> void:
	o.remove_from_group(&"interact")
	o.remove_from_group(&"loot")
	o.altar_mates.clear()
	var at := o.global_position + Vector3.UP * 0.8
	var dust := Runics.sparks(GOLD, 40, 0.9)
	dust.one_shot = true
	dust.explosiveness = 0.85
	dust.initial_velocity_min = 0.6
	dust.initial_velocity_max = 2.2
	dust.gravity = Vector3(0, -1.5, 0)
	world.add_child(dust)
	dust.global_position = at
	world.get_tree().create_timer(2.5).timeout.connect(dust.queue_free)
	if world.has_method(&"flash"):
		world.flash(at, 0.8)
	var tw := o.create_tween()
	tw.tween_property(o, ^"scale", Vector3(1.15, 1.15, 1.15), 0.12)
	tw.tween_property(o, ^"scale", Vector3(0.01, 0.01, 0.01), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(o.queue_free)
