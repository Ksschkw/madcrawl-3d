class_name Breakable
extends StaticBody3D
## Something solid you can smash: a pillar, a crate, a barrel, an urn. It has collision, so
## you walk round it, and the cell under it is blocked for everyone else's pathing. Swing at
## it, kick it, blow it up, or get an ogre to run into it, and it bursts into real chunks
## (the Smash The Mesh caches). A pillar coming down hurts whatever is standing at its foot.

signal broke(b: Breakable, by: Node3D)

const KINDS := {
	# kind: [hp, cache, baked height, baked radius/half width, loot weight]
	&"pillar": [14.0, &"pillar", 3.0, 0.5],
	&"crate": [4.0, &"crate", 1.0, 0.5],
	&"barrel": [4.0, &"barrel", 0.9, 0.42],
	&"oilbarrel": [4.0, &"barrel", 0.9, 0.42],
	&"urn": [2.0, &"urn", 0.8, 0.4],
}

const LIFTABLE: Array[StringName] = [&"crate", &"barrel", &"oilbarrel", &"urn"]
const NAMES := {&"crate": "crate", &"barrel": "barrel", &"oilbarrel": "oil barrel", &"urn": "urn"}

var interact_reach := 2.1
var carried := false
var _shape: CollisionShape3D
var _flying := false
var _hard := false              ## thrown: it breaks on arrival. Dropped: it does not
var _vel := Vector3.ZERO
var _thrower: Node3D
var world: Node
var kind := &"crate"
var hp := 4.0
var tint := Color(0.5, 0.45, 0.4)
var size := Vector3.ONE          ## width, height, depth as built
var loot := true
var cells: Array[Vector2i] = []  ## cells this blocks for pathing
var _model: Node3D
var _wobble := 0.0
var _gone := false


## `at` is where it stands on the floor. `height` and `radius` size a pillar; the rest have a fixed size.
static func make(w: Node, the_kind: StringName, at: Vector3, color := Color(0.5, 0.45, 0.4), height := 3.0, radius := 0.5) -> Breakable:
	var b := Breakable.new()
	b.world = w
	b.kind = the_kind
	b.tint = color
	b.hp = KINDS[the_kind][0]
	b.position = at
	var shape := CollisionShape3D.new()
	match the_kind:
		&"pillar":
			b.size = Vector3(radius * 2.0, height, radius * 2.0)
			b._model = Props.pillar(color)
			b._model.scale = Vector3(radius / 0.5, height / 3.0, radius / 0.5)
			var cyl := CylinderShape3D.new()
			cyl.radius = radius
			cyl.height = height
			shape.shape = cyl
			shape.position.y = height * 0.5
			b.hp *= radius / 0.5
		&"crate":
			b.size = Vector3(0.75, 0.75, 0.75)
			b._model = Props.crate()
			var box := BoxShape3D.new()
			box.size = b.size
			shape.shape = box
			shape.position.y = 0.375
		&"barrel", &"oilbarrel":
			b.size = Vector3(0.8, 0.9, 0.8)
			b._model = Props.barrel(the_kind == &"oilbarrel")
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.4
			cyl.height = 0.9
			shape.shape = cyl
			shape.position.y = 0.45
			if the_kind == &"oilbarrel":
				b.tint = Color(0.18, 0.16, 0.14)
			else:
				b.tint = Props.WOOD
		&"urn":
			b.size = Vector3(0.7, 0.8, 0.7)
			b._model = Props.urn()
			var cyl2 := CylinderShape3D.new()
			cyl2.radius = 0.33
			cyl2.height = 0.8
			shape.shape = cyl2
			shape.position.y = 0.4
			b.tint = Color("a8643c")
	if the_kind == &"crate":
		b.tint = Color("7d5a36")
	b.add_child(b._model)
	b.add_child(shape)
	b._shape = shape
	b.add_to_group(&"breakables")
	if the_kind in LIFTABLE:
		b.add_to_group(&"interact")
	b.set_physics_process(false)
	b.name = "Breakable_" + String(the_kind)
	return b


## Pathing: blocks the cell under it. Call once in the tree.
func block_pathing() -> void:
	var c: Vector2i = world.map.cell_of(global_position)
	cells = [c]
	if world.astar.is_in_boundsv(c):
		world.astar.set_point_solid(c, true)


func prompt(_p: Node3D) -> String:
	return "" if carried or _flying else "[E] Lift %s" % NAMES.get(kind, "it")


func interact(p: Node3D) -> void:
	if p is Player and not carried and not _flying:
		(p as Player).haul.lift(self)


## Off the floor and into somebody's arms: no collision, nothing blocked, nothing to hit.
func lift() -> void:
	carried = true
	remove_from_group(&"breakables")
	remove_from_group(&"interact")
	_shape.disabled = true
	_unblock()


func set_down(at: Vector3) -> void:
	global_position = at
	carried = false
	_flying = false
	set_physics_process(false)
	_model.rotation = Vector3.ZERO
	_shape.disabled = false
	add_to_group(&"breakables")
	add_to_group(&"interact")
	block_pathing()


func throw_from(v: Vector3, by: Node3D, hard: bool) -> void:
	_vel = v
	_thrower = by
	_hard = hard
	_flying = true
	carried = false
	set_physics_process(true)


func model_scale(s: float) -> void:
	_model.scale = Vector3.ONE * s


func _unblock() -> void:
	for c in cells:
		if not world.astar.is_in_boundsv(c):
			continue
		var shared := false
		for b: Breakable in get_tree().get_nodes_in_group(&"breakables"):
			if b != self and c in b.cells:
				shared = true
		if not shared:
			world.astar.set_point_solid(c, not world.map.walkable(c))
	cells = []


func _physics_process(delta: float) -> void:
	if not _flying:
		return
	_vel.y -= 16.0 * delta
	var next := global_position + _vel * delta
	var map: DungeonMap = world.map
	var by: Node3D = _thrower if is_instance_valid(_thrower) else null
	if not map.walkable(map.cell_of(next)):
		if _hard:
			smash(by, _vel)
			return
		_vel = Vector3(0, _vel.y, 0)
		next = Vector3(global_position.x, next.y, global_position.z)
	if _hard:
		_model.rotate_x(delta * 7.0)
		for c: Creature in world.creatures:
			if c != by and c.alive() and c._flat_dist(next) < size.x * 0.5 + 0.45 \
					and next.y - c.global_position.y < c.head_height + 0.3:
				c.take_hit(9.0, by, _vel * 0.5)
				smash(by, _vel)
				return
	var ground := map.height_at(next)
	if next.y <= ground and _vel.y < 0.0:
		global_position = Vector3(next.x, ground, next.z)
		if _hard:
			smash(by, _vel)
		else:
			Sfx.at(&"crate", global_position, -2.0)
			set_down(global_position)
		return
	global_position = next


func is_oil() -> bool:
	return kind == &"oilbarrel"


func _process(delta: float) -> void:
	if _wobble > 0.0:
		_wobble = maxf(0.0, _wobble - delta)
		_model.rotation = Vector3(sin(_wobble * 50.0) * _wobble * 0.5, 0, cos(_wobble * 43.0) * _wobble * 0.5)
	else:
		set_process(false)


## Hit by a swing, a kick, a thrown thing, a blast.
func take_hit(amount: float, from: Node3D, push := Vector3.ZERO) -> void:
	if _gone:
		return
	hp -= amount
	_wobble = 0.3
	set_process(true)
	Sfx.at(&"stone" if kind == &"pillar" else &"crate", global_position, -6.0 if hp > 0.0 else 0.0)
	if hp <= 0.0:
		smash(from, push)


func smash(by: Node3D, push := Vector3.ZERO) -> void:
	if _gone:
		return
	_gone = true
	_flying = false
	remove_from_group(&"breakables")
	remove_from_group(&"interact")
	var centre := global_position + Vector3.UP * size.y * 0.5
	var xf := Transform3D(Basis.from_scale(_cache_scale()), centre)
	var away := push
	away.y = 0.0
	if Smash.inst:
		Smash.inst.burst(KINDS[kind][1], xf, away * 0.5 + Vector3.UP * 2.0, 4.0 if kind == &"pillar" else 3.0, tint)
	Sfx.at(&"shatter", global_position, 2.0 if kind == &"pillar" else 0.0)
	if kind == &"pillar":
		Sfx.at(&"stone", global_position, 3.0)
		Sfx.at(&"rumble", global_position, -6.0)
		world.noise(global_position, 18.0)
		_crush()
	else:
		world.noise(global_position, 8.0)
	_unblock()
	broke.emit(self, by)
	if is_oil():
		var c: Vector2i = world.map.cell_of(global_position)
		for d: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			if world.map.walkable(c + d):
				world.sim.add_surface(c + d, &"oil", 45.0)
				world.sim.ignite(c + d, 4)
		if world.has_method(&"_on_exploded"):
			world._on_exploded(global_position + Vector3.UP * 0.4, 4.5)
	queue_free()


func _cache_scale() -> Vector3:
	var baked: Array = KINDS[kind]
	var h: float = baked[2]
	var r: float = baked[3]
	return Vector3(size.x * 0.5 / r, size.y / h, size.z * 0.5 / r)


## The stump and the fallen stones: they stay, they are in the way, and they are jagged.
func _leave_rubble() -> void:
	var heap := StaticBody3D.new()
	heap.collision_layer = DungeonView.SCENERY_LAYER
	heap.collision_mask = 0
	heap.set_meta(&"sharp", true)
	var art := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(global_position)
	var r := size.x * 0.5
	Look.part(art, Look.cyl(r * 0.8, r, 0.45, 8), tint.darkened(0.1), Vector3(0, 0.22, 0))
	for i in 5:
		var a := rng.randf() * TAU
		var out := rng.randf_range(r * 0.6, r * 1.9)
		var s := rng.randf_range(0.16, 0.34)
		Look.part(art, Look.box(Vector3(s, s * 0.75, s * 1.2)), tint.darkened(rng.randf() * 0.25), Vector3(cos(a) * out, s * 0.3, sin(a) * out), Vector3(rng.randf(), a, rng.randf()))
	Look.part(art, Look.cone(r * 0.4, 0.45), tint, Vector3(r * 0.2, 0.62, 0), Vector3(0, 0, -0.3))
	Look.bake(art, "", 0.012)
	heap.add_child(art)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = r
	cylinder.height = 0.55
	shape.shape = cylinder
	shape.position.y = 0.27
	heap.add_child(shape)
	get_parent().add_child(heap)
	heap.global_position = global_position


## A pillar falling on whoever stands beside it.
func _crush() -> void:
	_leave_rubble.call_deferred()
	var p: Node3D = world.get(&"player")
	if p and Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < 1.7:
		p.hurt(6.0, &"blunt", null)
		p.said.emit("Stone comes down on you!")
	for c: Creature in world.creatures:
		if c.alive() and c._flat_dist(global_position) < 2.4:
			var to := c.global_position - global_position
			to.y = 0.0
			c.take_hit(5.0, null, to.normalized() * 6.0 + Vector3.UP * 3.0)
