class_name PressurePlate
extends Node3D
## Floor pressure plate (weighted by players, monsters, or heavy items; ignored while levitating).

signal triggered(by: Node3D)

var world: Node
var kind: StringName = &"dart"
var revealed := true
var fired := false
var one_shot := true
var accepts_player := true
var accepts_items := true
var refuse_line := ""
var interact_reach := 2.4
var on_trigger: Callable = Callable()
var _pad: MeshInstance3D
var _t := 0.0
var _refused := false


static func make(w: Node, at: Vector3, the_kind := &"dart", is_revealed := true) -> PressurePlate:
	var p := PressurePlate.new()
	p.world = w
	p.kind = the_kind
	p.revealed = is_revealed
	p.position = at
	p.add_to_group(&"plates")
	if not is_revealed:
		p.add_to_group(&"interact")
	p._build()
	return p


func _build() -> void:
	_pad = Look.part(self, Look.box(Vector3(1.15, 0.09, 1.15)), Color("6e6258") if kind != &"altar" else Color("a88844"), Vector3(0, 0.045, 0))
	visible = revealed
	Look.bake(self, "", 0.008)


func reveal() -> void:
	if revealed:
		return
	revealed = true
	visible = true
	add_to_group(&"interact")


func prompt(_p: Player) -> String:
	return "[E] Disarm plate" if (revealed and not fired and one_shot and kind != &"altar") else ""


func interact(by: Player) -> void:
	if fired or kind == &"altar":
		return
	fired = true
	if is_instance_valid(_pad):
		_pad.position.y = 0.015
	else:
		scale.y = 0.4
	by.said.emit("disarmed " + String(kind) + " trap")
	Sfx.at(&"crate", global_position, -2.0, 1.4)
	remove_from_group(&"interact")


func _physics_process(delta: float) -> void:
	if world == null or (fired and one_shot):
		return
	_t += delta
	if _t < 0.12:
		return
	_t = 0.0
	var p: Node3D = world.get(&"player") as Node3D
	if not revealed and p and p.has_method(&"has_charm") and p.has_charm(&"awareness"):
		if p.global_position.distance_to(global_position) <= 4.0 + 2.0 * float(p.charm_power(&"awareness")):
			reveal()
	var who := _find_weight(p)
	if who:
		_press(who)


func _find_weight(p: Node3D) -> Node3D:
	var player_here := false
	if p and is_instance_valid(p) and p.get(&"hp") != null and float(p.hp) > 0.0:
		var levitating := false
		if p.get(&"statuses") != null and p.statuses.has(&"levitating"):
			levitating = true
		var flat := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		if not levitating and flat < 0.85:
			player_here = true
			if accepts_player:
				_refused = false
				return p
	for c: Creature in world.creatures:
		if c.alive() and not c.statuses.has(&"levitating"):
			if Vector2(c.global_position.x - global_position.x, c.global_position.z - global_position.z).length() < 0.85:
				_refused = false
				return c
	if accepts_items:
		for pk: Pickup in get_tree().get_nodes_in_group(&"pickups"):
			if pk.heavy() and Vector2(pk.global_position.x - global_position.x, pk.global_position.z - global_position.z).length() < 0.85:
				_refused = false
				return pk
	if player_here:
		if refuse_line != "" and not _refused and p is Player:
			_refused = true
			(p as Player).said.emit(refuse_line)
	else:
		_refused = false
	return null


func _press(by: Node3D) -> void:
	if fired and one_shot:
		return
	fired = true
	reveal()
	if is_instance_valid(_pad):
		_pad.position.y = 0.015
	else:
		scale.y = 0.4
	Sfx.at(&"crate", global_position, 0.0, 0.85)
	if by is Player:
		(by as Player).said.emit("You step on the altar plate." if kind == &"altar" else "You step on a pressure plate!")
	if on_trigger.is_valid():
		on_trigger.call(by)
	triggered.emit(by)
