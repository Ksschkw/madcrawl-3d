class_name Boss
extends Monster
## Multi-phase Sovereign bosses replacing the Ogre King (docs/plan/15-bosses.md).
## Supports: war_boiler, great_cube, lich (+ phylactery jar), drowned_horror, first_hollow.

var phase := 1
var phylactery: Node3D = null
var _special_cd := 4.5
var is_floor_boss := false


func setup_boss(w: Node, at: Vector2i, the_kind: StringName, guards_exit := true) -> void:
	is_floor_boss = guards_exit
	setup_monster(w, at, the_kind)
	if kind == &"lich" and world and world.map:
		var spot := at + Vector2i(3, 0)
		if not world.map.walkable(spot):
			spot = at
		var jar := PhylacteryJar.make(world, self, world.map.world_of(spot))
		world.add_child(jar)
		phylactery = jar


func take_hit(amount: float, from: Node3D, push := Vector3.ZERO, kind_of_hit := &"blunt", poise_dmg := -1.0, zone := &"body", props: Array = []) -> void:
	if kind == &"lich" and phylactery != null and is_instance_valid(phylactery) and not phylactery.broken:
		amount *= 0.05
		if world and world.player and from == world.player:
			world.player.said.emit("Her jar soaks the blow! Smash it!")
	super(amount, from, push, kind_of_hit, poise_dmg, zone, props)
	if state != S.DEAD:
		_stagger_cd = maxf(_stagger_cd, 1.5)
	if phase == 1 and alive() and hp <= max_hp * 0.6:
		_enter_phase_two()


func _enter_phase_two() -> void:
	phase = 2
	damage *= 1.3
	speed *= 1.2
	poise = poise_max
	_stagger_cd = 4.0
	Sfx.at(&"roar", global_position, 3.0, 0.8)
	if world and world.has_method(&"noise"):
		world.noise(global_position, 24.0)
	if world and world.player:
		world.player._shake = maxf(world.player._shake, 0.7)
		world.player.kick_fov(6.0)
		world.player.said.emit(display_name.to_upper() + " ENRAGES!")
	statuses.add(&"strong", 20.0, 1, self)
	_shockwave()
	if world and world.creatures.size() < 42:
		var minion_kind: StringName = &"goblin_engineer" if kind == &"war_boiler" else (&"skeleton" if kind == &"lich" else (&"bloat" if kind == &"great_cube" else (&"drowned_zombie" if kind == &"drowned_horror" else &"stalker")))
		var m: Monster = world._monster(cell(), minion_kind)
		m.grudge = grudge
		m.state = S.HUNT
	_boss_special()


func _physics_process(delta: float) -> void:
	super(delta)
	if not alive() or state != S.HUNT or not is_instance_valid(grudge):
		return
	_special_cd -= delta
	if _special_cd <= 0.0:
		_special_cd = 4.2 if phase == 2 else 6.0
		_boss_special()


func _boss_special() -> void:
	if world == null or not world.has_node("."):
		return
	var ctx := EffectCtx.make(world, self, grudge, global_position)
	match kind:
		&"war_boiler":
			Effects.apply([{"do": &"gas", "type": &"steam", "radius": 3.0, "amount": 0.8}, {"do": &"ignite", "radius": 2.0, "strength": 4}], ctx)
			_shockwave()
		&"great_cube":
			Effects.apply([{"do": &"puddle", "type": &"healing", "radius": 2.0, "secs": 15.0}, {"do": &"pull", "force": 7.0, "radius": 7.0}], ctx)
			if phase == 2 and world.creatures.size() < 42:
				var sl: Monster = world._monster(cell(), &"bloat")
				sl.grudge = grudge
				sl.state = S.HUNT
		&"lich":
			Effects.apply([{"do": &"gas", "type": &"darkness", "radius": 3.5, "amount": 0.9}], ctx)
			if world.creatures.size() < 42:
				var sk: Monster = world._monster(cell(), &"skeleton")
				sk.grudge = grudge
				sk.state = S.HUNT
		&"drowned_horror":
			Effects.apply([{"do": &"douse", "radius": 4.0}, {"do": &"shock", "amount": 4.0, "radius": 3.5}], ctx)
		&"first_hollow":
			Effects.apply([{"do": &"shock", "amount": 4.0, "radius": 3.5}, {"do": &"blink", "dist": 4.0}], ctx)
			statuses.add(&"hasted", 5.0, 1, self)


func die(by: Node3D = null) -> void:
	super(by)
	if is_floor_boss and world and world.has_method(&"boss_died"):
		world.boss_died()


class PhylacteryJar extends Node3D:
	var world: Node
	var owner_boss: Boss
	var broken := false
	var interact_reach := 2.6
	var _orb: MeshInstance3D

	static func make(w: Node, b: Boss, at: Vector3) -> PhylacteryJar:
		var j := PhylacteryJar.new()
		j.world = w
		j.owner_boss = b
		j.position = at
		j.add_to_group(&"interact")
		j.add_to_group(&"breakables")
		Look.part(j, Look.cyl(0.32, 0.36, 0.85, 8), Color("3c3a44"), Vector3(0, 0.42, 0))
		j._orb = Look.part(j, Look.ball(0.22), Color("70ffd8"), Vector3(0, 1.05, 0), Vector3.ZERO, 2.8)
		j._orb.set_meta(&"keep", true)
		Look.bake(j, "", 0.01)
		return j

	func prompt(_p: Player) -> String:
		return "" if broken else "[E] Smash Phylactery Jar"

	func interact(by: Player) -> void:
		shatter(by)

	func take_hit(_amt: float, by: Node3D, _push := Vector3.ZERO) -> void:
		shatter(by)

	func shatter(by: Node3D) -> void:
		if broken:
			return
		broken = true
		remove_from_group(&"interact")
		remove_from_group(&"breakables")
		if is_instance_valid(_orb):
			_orb.visible = false
		Sfx.at(&"boom", global_position, 0.0, 1.5)
		if world and world.player:
			world.player.said.emit("THE PHYLACTERY SHATTERS!")
		if is_instance_valid(owner_boss):
			owner_boss.stagger(2.5)
			if owner_boss.alive():
				owner_boss.take_hit(10.0, by)
