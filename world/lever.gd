class_name Lever
extends Node3D
## Wall/pedestal lever that flips to open vaults, trigger floods/drains, or operate machines.

signal pulled(by: Node3D, state: bool)

var world: Node
var kind: StringName = &"unlock"
var pulled_state := false
var toggleable := false
var interact_reach := 2.6
var on_pull: Callable = Callable()
var _arm: Node3D
var _tip: MeshInstance3D


static func make(w: Node, at: Vector3, the_kind := &"unlock", can_toggle := false) -> Lever:
	var l := Lever.new()
	l.world = w
	l.kind = the_kind
	l.toggleable = can_toggle
	l.position = at
	l.add_to_group(&"interact")
	l._build()
	return l


func _build() -> void:
	Look.part(self, Look.box(Vector3(0.45, 0.72, 0.45)), Color("5a5248"), Vector3(0, 0.36, 0))
	Look.part(self, Look.box(Vector3(0.52, 0.1, 0.52)), Props.IRON, Vector3(0, 0.74, 0))
	_arm = Node3D.new()
	_arm.position = Vector3(0, 0.8, 0)
	_arm.rotation.x = -0.5
	add_child(_arm)
	Look.part(_arm, Look.cyl(0.035, 0.035, 0.72, 6), Props.IRON, Vector3(0, 0.36, 0))
	_tip = Look.part(_arm, Look.ball(0.11), Props.BRASS, Vector3(0, 0.74, 0), Vector3.ZERO, 0.8)
	Look.bake(self, "", 0.01)


func prompt(_p: Player) -> String:
	if pulled_state and not toggleable:
		return "Pulled lever"
	return "[E] Pull lever"


func interact(by: Player) -> void:
	if pulled_state and not toggleable:
		by.said.emit("already pulled")
		return
	pulled_state = not pulled_state
	var tw := create_tween()
	tw.tween_property(_arm, ^"rotation:x", 0.5 if pulled_state else -0.5, 0.18).set_trans(Tween.TRANS_BACK)
	if _tip and _tip.material_override is StandardMaterial3D:
		(_tip.material_override as StandardMaterial3D).albedo_color = Color("5ab8ff") if pulled_state else Props.BRASS
	Sfx.at(&"unlock", global_position, 0.0, 1.1 if pulled_state else 0.9)
	if world:
		world.noise(global_position, 8.0)
	pulled.emit(by, pulled_state)
	if on_pull.is_valid():
		on_pull.call(by, pulled_state)
