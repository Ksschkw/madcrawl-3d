class_name VaultDoor
extends StaticBody3D
## A barred door in front of a vault. It blocks the way until you bring it the key this floor
## hides in one of its caverns. Press E beside it.

var pivot: Node3D
var vault_idx := -1
var interact_reach := 3.6
var _label: Label3D


static func make(door: Node3D, at: Vector3, yaw: float, half: float, the_vault := -1) -> VaultDoor:
	var v := VaultDoor.new()
	v.pivot = door
	v.vault_idx = the_vault
	v.position = at
	v.rotation.y = yaw
	v.name = "VaultDoor"
	v.add_to_group(&"interact")
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(half * 2.0 + 0.8, 3.2, 0.5)
	cs.shape = bx
	cs.position.y = 1.6
	v.add_child(cs)
	# a padlock and the word on each face, standing proud of the door: above it is solid rock
	for side: float in [-1.0, 1.0]:
		var lock := Node3D.new()
		var brass := Color("d9a63c")
		Look.part(lock, Look.box(Vector3(0.34, 0.3, 0.12)), brass, Vector3(0, 0, 0), Vector3.ZERO, 0.35)
		Look.part(lock, Look.cyl(0.035, 0.035, 0.2, 6), Color("8a8d94"), Vector3(-0.1, 0.23, 0))
		Look.part(lock, Look.cyl(0.035, 0.035, 0.2, 6), Color("8a8d94"), Vector3(0.1, 0.23, 0))
		Look.part(lock, Look.box(Vector3(0.27, 0.07, 0.07)), Color("8a8d94"), Vector3(0, 0.34, 0))
		Look.part(lock, Look.box(Vector3(0.06, 0.13, 0.02)), Color("2a1c10"), Vector3(0, -0.02, side * 0.07))
		Look.bake(lock, "padlock_%d" % int(side), 0.01)
		lock.position = Vector3(0, 1.45, side * 0.42)
		v.add_child(lock)
		var l := Label3D.new()
		l.text = "LOCKED"
		l.font = GameTheme.TITLE
		l.font_size = 72
		l.pixel_size = 0.005
		Look.lettering(l)
		l.outline_size = 18
		l.modulate = Color(1.0, 0.62, 0.3)
		l.outline_modulate = Color(0.05, 0.02, 0.02)
		# fixed to its own face, so it never swings into the stonework
		l.rotation.y = 0.0 if side > 0.0 else PI
		l.double_sided = false
		l.position = Vector3(0, 2.1, side * 0.45)
		v.add_child(l)
	return v


func prompt(p: Player) -> String:
	if p.keys > 0:
		return "[E] unlock (uses a key)"
	return "Locked. Its switch is elsewhere."


## The key room solved its rule. Same swing as a key, and the key stays in your pocket.
func unlock_from_afar() -> void:
	Sfx.play(&"unlock")
	if is_instance_valid(pivot):
		pivot.set_meta(&"locked", false)
	queue_free()


func interact(p: Player) -> void:
	if p.keys <= 0:
		Sfx.play(&"bump", -4.0, 0.7)
		p.said.emit("It is locked. Find the key.")
		return
	p.keys -= 1
	Sfx.play(&"unlock")
	p.said.emit("Vault unlocked")
	if is_instance_valid(pivot):
		pivot.set_meta(&"locked", false)
	queue_free()
