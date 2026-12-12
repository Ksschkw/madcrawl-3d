class_name MonsterArmour
## Odds and ends of armour scavenged by the humanoids, hung on their head and shoulder bones so
## it moves as they do. Looks only: it changes nothing about the fight. Most goblins are painted
## with a hat already, so only the bare-headed are given a helmet.

const BARE_HEADED: Array[StringName] = [&"skeleton", &"ogre"]
const SHOULDERED: Array[StringName] = [&"skeleton", &"ogre", &"ogreling", &"drowned_zombie",
	&"goblin", &"goblin_archer", &"goblin_shieldbearer", &"goblin_pyromaniac"]
const METALS: Array[Color] = [Color("727886"), Color("8a4b32"), Color("b0802e"), Color("4a4652")]

static var always := false     ## for the monster sheet: everyone wears everything


static func dress(model: CreatureModel, kind: StringName, rng: RandomNumberGenerator) -> void:
	if model == null or model.meta.is_empty():
		return
	var metal := METALS[rng.randi() % METALS.size()]
	if kind in BARE_HEADED and (always or rng.randf() < 0.6):
		_helmet(model, metal, rng.randi() % 3)
	if kind in SHOULDERED and (always or rng.randf() < 0.45):
		var one := not always and rng.randf() < 0.5
		for side: String in (["Left"] if one else ["Left", "Right"]):
			_pauldron(model, StringName(side + "Arm"), metal)


static func _dome(radius: float, tall: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = tall
	m.is_hemisphere = true
	m.radial_segments = 12
	m.rings = 5
	return m


static func _helmet(model: CreatureModel, metal: Color, style: int) -> void:
	var head := Vector3(model.meta.head[0], model.meta.head[1], model.meta.head[2])
	var eye := Vector3.ZERO
	for at: Array in model.meta.eyes:
		eye += Vector3(at[0], at[1], at[2]) / float(model.meta.eyes.size())
	var brim := eye.y + (model.height - eye.y) * 0.3
	var r := maxf(model.height - brim, (eye.z - head.z) * 0.6) * 1.28
	var hat := model.socket(&"Head")
	hat.position = Vector3(eye.x, brim - r * 0.08, lerpf(head.z, eye.z, 0.4)) - head
	hat.rotation.z = 0.12           # nobody wears it straight
	Look.part(hat, _dome(r, r), metal, Vector3.ZERO)
	Look.part(hat, Look.cyl(r * 1.14, r * 1.18, r * 0.2, 12), metal.darkened(0.3), Vector3.ZERO)
	match style:
		0:      # horns
			for s: float in [-1.0, 1.0]:
				Look.part(hat, Look.cone(r * 0.28, r * 1.1), Color("e8dcc0"), Vector3(s * r * 1.2, r * 0.7, 0), Vector3(0, 0, -s * 0.8))
		1:      # a red crest
			Look.part(hat, Look.box(Vector3(r * 0.22, r * 0.5, r * 1.5)), Color("b8322a"), Vector3(0, r * 1.1, -r * 0.1))
		_:      # a spike
			Look.part(hat, Look.cone(r * 0.22, r * 0.8), metal.lightened(0.25), Vector3(0, r * 1.35, 0))
	Look.outline(hat, 0.008)


static func _pauldron(model: CreatureModel, bone: StringName, metal: Color) -> void:
	var fat := 1.5 if model.height > 2.2 else 1.0
	var r := model.height * 0.072 * fat
	var at := model.socket(bone)
	var out := 1.0 if bone == &"LeftArm" else -1.0    # the file faces +Z, so its left is +X
	at.position = Vector3(out * r * 0.35, r * 0.15, 0.0)
	at.rotation.z = -out * 0.45
	Look.part(at, _dome(r, r * 0.9), metal, Vector3.ZERO)
	Look.part(at, Look.cyl(r * 1.08, r * 1.08, r * 0.16, 10), metal.darkened(0.35), Vector3.ZERO)
	Look.part(at, Look.cone(r * 0.2, r * 0.6), Color("e8dcc0"), Vector3(out * r * 0.35, r * 0.75, 0.0), Vector3(0, 0, -out * 0.45))
	Look.outline(at, 0.007)
