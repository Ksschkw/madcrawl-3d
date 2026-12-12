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
	var l := Label3D.new()
	l.text = "LOCKED"
	l.font_size = 64
	l.pixel_size = 0.005
	Look.lettering(l)
	l.outline_size = 14
	l.modulate = Color(1.0, 0.55, 0.3)
	l.outline_modulate = Color(0.05, 0.02, 0.02)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 3.5, 0)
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
