class_name Haul
extends Node
## Two-handed carrying: lift a crate, barrel or urn, walk it somewhere, set it down on the
## ring or heave it. While your hands are full there is no swinging, guarding or sprinting.

const REACH := 1.0           ## gap between you and the near side of where it lands
const LIFT_TIME := 0.22
const SPEED := 0.72          ## walking speed with your arms full

var player: Player
var held: Breakable
var spot := Vector3.ZERO     ## where it would be set down
var clear := false           ## is that a place it can go
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _lift_t := 0.0
var _from := Vector3.ZERO


func carrying() -> bool:
	return held != null and is_instance_valid(held)


func lift(b: Breakable) -> void:
	if carrying() or player.hp <= 0.0:
		return
	if player.statuses.flag(&"cannot_act"):
		return
	held = b
	_from = b.global_position
	_lift_t = 0.0
	b.lift()
	Sfx.at(&"crate", b.global_position, -4.0)
	player.kick_fov(2.0)


## E or click: put it on the ring.
func place() -> void:
	if not carrying():
		return
	_aim_spot()
	if not clear:
		player.said.emit("No room there.")
		return
	var b := _let_go()
	b.set_down(spot)
	Sfx.at(&"crate", spot, -2.0)
	player.world.noise(spot, 5.0)


## F: heave it where you look. It bursts on whatever it meets.
func toss() -> void:
	if not carrying():
		return
	var dir := -player.cam.global_basis.z
	var b := _let_go()
	b.global_position = player.eye() + dir * 0.9 - Vector3.UP * 0.55
	b.throw_from(dir * 10.0 + Vector3.UP * 3.0, player, true)
	player._body_threw()
	Sfx.play(&"jump", -4.0, 0.7)


## Knocked out of your arms: it lands without breaking if there is room.
func drop() -> void:
	if not carrying():
		return
	var fwd := _forward()
	var b := _let_go()
	b.global_position = player.global_position + Vector3.UP * 1.0
	b.throw_from(fwd * 2.6, player, false)


func _let_go() -> Breakable:
	var b := held
	held = null
	b.model_scale(1.0)
	_show_ring(false)
	player.hands.visible = not player.third_person
	return b


func _forward() -> Vector3:
	var fwd := -player.global_basis.z
	fwd.y = 0.0
	return fwd.normalized()


func _process(delta: float) -> void:
	if not carrying():
		if _ring and _ring.visible:
			# the floor went away with the thing still in your arms
			_show_ring(false)
			player.hands.visible = not player.third_person
		held = null
		return
	if player.hp <= 0.0:
		drop()
		return
	_lift_t = minf(LIFT_TIME, _lift_t + delta)
	var k := ease(_lift_t / LIFT_TIME, -2.0)
	var to: Vector3
	var shrink := 1.0
	if player.third_person:
		# over the head, small enough not to wall off the view
		to = player.global_position + Vector3.UP * 1.72 + _forward() * 0.15
		shrink = 0.66
	else:
		# low on the right, so the landing ring stays in sight
		to = player.cam.global_transform * Vector3(0.6, -0.92, -1.25)
		shrink = 0.58
	player.hands.visible = false
	held.global_position = _from.lerp(to, k)
	held.rotation.y = player.rotation.y
	held.model_scale(lerpf(1.0, shrink, k))
	_aim_spot()
	_show_ring(true)


func _aim_spot() -> void:
	var map: DungeonMap = player.world.map
	var half := held.size.x * 0.5
	spot = player.global_position + _forward() * (REACH + half)
	spot.y = map.height_at(spot)
	clear = absf(spot.y - player.global_position.y) < 0.8
	for off: Vector3 in [Vector3.ZERO, Vector3(half, 0, 0), Vector3(-half, 0, 0), Vector3(0, 0, half), Vector3(0, 0, -half)]:
		clear = clear and map.walkable(map.cell_of(spot + off))
	if not clear:
		return
	for c: Creature in player.world.creatures:
		if c != player and c.alive() and c._flat_dist(spot) < half + 0.35:
			clear = false
			return
	for b: Breakable in get_tree().get_nodes_in_group(&"breakables"):
		var d := Vector2(b.global_position.x - spot.x, b.global_position.z - spot.z).length()
		if d < half + b.size.x * 0.5:
			clear = false
			return


func _show_ring(on: bool) -> void:
	if _ring == null or not is_instance_valid(_ring):
		if not on:
			return
		var torus := TorusMesh.new()
		torus.inner_radius = 0.44
		torus.outer_radius = 0.56
		torus.rings = 24
		torus.ring_segments = 4
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		torus.material = _ring_mat
		_ring = MeshInstance3D.new()
		_ring.mesh = torus
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.world.add_child(_ring)
	_ring.visible = on
	if not on:
		return
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	var col := GameTheme.TORCH if clear else GameTheme.BLOOD
	_ring_mat.albedo_color = Color(col, 0.55 + 0.35 * pulse)
	_ring.global_position = spot + Vector3.UP * 0.06
	_ring.scale = Vector3(1.0, 0.4, 1.0) * (held.size.x / 0.8) * (1.0 + 0.05 * pulse)
