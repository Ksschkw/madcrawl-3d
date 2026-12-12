class_name Plant
extends Node3D
## Living dungeon flora (docs/plan/04-world-sim.md §8): bloodwort pods, luminescent clusters,
## spore pods, cave sunflowers, vines, and seed-grown plants.

signal harvested(plant: Plant, by: Node3D)
signal burst(plant: Plant, gas_kind: StringName)

const SPORE_KINDS: Array[StringName] = [&"caustic", &"confusion", &"paralysis"]

var world: Node
var kind := &"bloodwort"
var growth := 1.0
var pods := 0
var spore_kind := &"caustic"
var interact_reach := 2.4
var triggered := false

var _pods: Array[Node3D] = []
var _light: OmniLight3D
var _body: Node3D
var _pulse_t := 0.0
var _periodic_t := 0.0
var _spore_cd := 0.0


static func make(w: Node, the_kind: StringName, at: Vector3, the_spore_kind: StringName = &"") -> Plant:
	var p := Plant.new()
	p.world = w
	p.kind = the_kind
	p.position = at
	p.name = "Plant_" + String(the_kind)
	if the_kind == &"bloodwort":
		p.pods = int(_def(the_kind).get("pods", 3))
	if the_spore_kind != &"":
		p.spore_kind = the_spore_kind
	else:
		p.spore_kind = SPORE_KINDS[absi(hash(at)) % SPORE_KINDS.size()]
	p.add_to_group(&"plants")
	if the_kind in [&"bloodwort", &"poisonleaf"]:
		p.add_to_group(&"interact")
	p._build()
	return p


static func _def(k: StringName) -> Dictionary:
	return SubstanceData.PLANTS.get(k, {})


func _build() -> void:
	if _body and is_instance_valid(_body):
		_body.queue_free()
	_pods.clear()
	_body = Node3D.new()
	add_child(_body)
	var d := _def(kind)
	var col: Color = d.get("color", Color("66aa44"))
	var stem: Color = d.get("stem", Color("335522"))
	match kind:
		&"bloodwort":
			Look.part(_body, Look.cyl(0.035, 0.055, 0.45, 7), stem, Vector3(0, 0.22, 0))
			for i in 3:
				var a := TAU * float(i) / 3.0
				var leaf_p := Vector3(cos(a) * 0.16, 0.26 + float(i) * 0.04, sin(a) * 0.16)
				Look.part(_body, Look.cone(0.08, 0.22), stem.lightened(0.15), leaf_p, Vector3(0.55, a, 0.0))
				var pod := Look.part(_body, Look.ball(0.085, 0.2), col, leaf_p + Vector3(cos(a) * 0.08, 0.12, sin(a) * 0.08), Vector3.ZERO, 0.25)
				_pods.append(pod)
			_sync_pods()
		&"luminescent", &"glowcap":
			var glow_val := 1.4
			for i in 4:
				var a := TAU * float(i) / 4.0 + 0.3
				var r := 0.06 if i == 0 else 0.18
				var h := 0.42 if i == 0 else 0.24 + float(i) * 0.04
				var off := Vector3(cos(a) * r, 0.0, sin(a) * r)
				Look.part(_body, Look.cyl(0.025, 0.038, h, 6), stem, off + Vector3(0, h * 0.5, 0))
				Look.part(_body, Look.cone(0.12 if i == 0 else 0.08, 0.11), col, off + Vector3(0, h + 0.03, 0), Vector3.ZERO, glow_val)
			_add_light(col, float(d.get("light_range", 5.5)), float(d.get("light_energy", 1.4)))
		&"spores":
			Look.part(_body, Look.cyl(0.06, 0.09, 0.32, 7), stem, Vector3(0, 0.16, 0))
			var gas_col: Color = SubstanceData.GAS.get(spore_kind, {}).get("color", col)
			Look.part(_body, Look.ball(0.22, 0.34), gas_col, Vector3(0, 0.42, 0), Vector3.ZERO, 0.35)
			for i in 4:
				var a := TAU * float(i) / 4.0
				Look.part(_body, Look.ball(0.065), gas_col.lightened(0.2), Vector3(cos(a) * 0.17, 0.42, sin(a) * 0.17), Vector3.ZERO, 0.5)
		&"sunflower":
			Look.part(_body, Look.cyl(0.04, 0.065, 0.95, 7), stem, Vector3(0, 0.47, 0))
			Look.part(_body, Look.ball(0.18, 0.12), Color("5e3a1e"), Vector3(0, 0.96, -0.08), Vector3(0.45, 0, 0))
			for i in 8:
				var a := TAU * float(i) / 8.0
				var petal := Vector3(cos(a) * 0.2, 0.96 + sin(a) * 0.16, -0.08 + sin(a) * 0.08)
				Look.part(_body, Look.cone(0.06, 0.16), col, petal, Vector3(0.45, 0, a - PI * 0.5), 0.7)
			_add_light(Color("ffd980"), float(d.get("light_range", 6.5)), float(d.get("light_energy", 1.8)))
		&"vine":
			for i in 3:
				var a := TAU * float(i) / 3.0
				var off := Vector3(cos(a) * 0.14, 0.0, sin(a) * 0.14)
				Look.part(_body, Look.cyl(0.025, 0.035, 0.55, 6), stem, off + Vector3(0, 0.27, 0), Vector3(0.25 * cos(a), 0, 0.25 * sin(a)))
				Look.part(_body, Look.cone(0.09, 0.16), col, off + Vector3(cos(a) * 0.1, 0.5, sin(a) * 0.1), Vector3(0.4, a, 0.0))
		_:
			Look.part(_body, Look.cyl(0.035, 0.055, 0.36, 7), stem, Vector3(0, 0.18, 0))
			Look.part(_body, Look.ball(0.16, 0.22), col, Vector3(0, 0.36, 0), Vector3.ZERO, 0.3)
	Look.outline(_body, 0.01)
	_apply_growth_scale()


func _add_light(col: Color, rng_m: float, energy: float) -> void:
	_light = OmniLight3D.new()
	_light.light_color = col
	_light.omni_range = rng_m
	_light.light_energy = energy
	_light.position = Vector3(0, 0.65, 0)
	add_child(_light)


func _sync_pods() -> void:
	for i in _pods.size():
		if is_instance_valid(_pods[i]):
			_pods[i].visible = i < pods


func _apply_growth_scale() -> void:
	if _body:
		var s := lerpf(0.25, 1.0, clampf(growth, 0.0, 1.0))
		_body.scale = Vector3.ONE * s


func grow(amount := 1.0) -> void:
	growth = clampf(growth + amount, 0.0, 1.0)
	_apply_growth_scale()


func _process(delta: float) -> void:
	_pulse_t += delta
	if growth < 1.0:
		grow(delta / 20.0)
	if _spore_cd > 0.0:
		_spore_cd = maxf(0.0, _spore_cd - delta)
	if _light and is_instance_valid(_light):
		var base := float(_def(kind).get("light_energy", 1.4))
		_light.light_energy = base * (0.92 + sin(_pulse_t * 2.5) * 0.08) * clampf(growth, 0.25, 1.0)
	if kind in [&"watersprout", &"frostflower"] and growth >= 1.0:
		_periodic_t += delta
		var interval := float(_def(kind).get("interval", 10.0))
		if _periodic_t >= interval:
			_periodic_t -= interval
			_run_periodic()


func _run_periodic() -> void:
	if world == null or world.get(&"sim") == null:
		return
	var sim: GridSim = world.sim
	var cell: Vector2i = world.map.cell_of(global_position)
	if kind == &"watersprout":
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if dx * dx + dy * dy <= 4:
					sim.add_surface(cell + Vector2i(dx, dy), &"water", 15.0)
	elif kind == &"frostflower":
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				if dx * dx + dy * dy <= 9:
					sim.freeze_cell(cell + Vector2i(dx, dy))


func prompt(p: Node) -> String:
	if kind == &"bloodwort" and pods > 0:
		return "[E] Take Bloodwort pod (%d left)" % pods
	if kind == &"poisonleaf" and p and p.get(&"pack") is Pack and (p.pack as Pack).find(&"darts") != null:
		return "[E] Coat darts with Poisonleaf"
	return ""


func interact(p: Node) -> void:
	if p == null:
		return
	if kind == &"bloodwort" and pods > 0:
		pods -= 1
		_sync_pods()
		var healed := false
		var cur_hp: Variant = p.get(&"hp")
		var max_hp_v: Variant = p.get(&"max_hp")
		if cur_hp != null and max_hp_v != null and float(cur_hp) < float(max_hp_v) - 0.1 and p.has_method(&"heal"):
			p.heal(12.0)
			healed = true
			if p.has_signal(&"said"):
				p.said.emit("+12 health (Bloodwort)")
		elif p.get(&"pack") is Pack and Defs.items.has(&"seed_bloodwort"):
			(p.pack as Pack).add(ItemStack.make(&"seed_bloodwort", 1))
			if p.has_signal(&"said"):
				p.said.emit("Stored Bloodwort herb")
		elif p.has_method(&"heal"):
			p.heal(12.0)
			healed = true
		if not healed and p.get(&"statuses") is StatusSet:
			(p.statuses as StatusSet).remove(&"poisoned")
		Sfx.play(&"ui_pick")
		harvested.emit(self, p as Node3D)
		if pods <= 0:
			remove_from_group(&"interact")
		return
	if kind == &"poisonleaf":
		if p.get(&"pack") is Pack and (p.pack as Pack).find(&"darts") != null:
			p.set_meta(&"coated_darts", 5)
			if p.has_signal(&"said"):
				p.said.emit("Coated darts in poison")
			Sfx.play(&"ui_pick")


## Called when hit by a swing, projectile, or explosion.
func take_hit(_amount: float, from: Node3D = null, _push := Vector3.ZERO, hit_kind := &"blunt") -> void:
	if kind == &"spores":
		burst_spores(from)
		return
	if hit_kind == &"fire":
		burn()
		return
	if kind == &"bloodwort" and pods > 0:
		pods -= 1
		_sync_pods()
		if world and world.get(&"sim") != null:
			var sim: GridSim = world.sim
			sim.add_surface(world.map.cell_of(global_position), &"healing", 10.0)
		return
	queue_free()


## Called by GridSim when an actor steps onto or beside the plant.
func step_near(actor: Node3D) -> void:
	if actor == null:
		return
	if actor.get(&"statuses") is StatusSet and (actor.statuses as StatusSet).flag(&"levitating"):
		return
	match kind:
		&"bloodwort":
			if pods > 0 and actor.get(&"hp") != null and actor.get(&"max_hp") != null:
				if float(actor.hp) < float(actor.max_hp) - 0.5 and actor.has_method(&"heal"):
					pods -= 1
					_sync_pods()
					actor.heal(6.0)
					if pods <= 0:
						remove_from_group(&"interact")
		&"spores":
			if _spore_cd <= 0.0:
				burst_spores(actor)
		&"flamesprout":
			if not triggered and world and world.get(&"sim") != null:
				triggered = true
				var sim: GridSim = world.sim
				var c: Vector2i = world.map.cell_of(global_position)
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						sim.ignite(c + Vector2i(dx, dy), 5)
				if actor.get(&"statuses") is StatusSet:
					(actor.statuses as StatusSet).add(&"burning")
				queue_free()
		&"fadeleaf":
			if actor.get(&"statuses") is StatusSet:
				(actor.statuses as StatusSet).add(&"invisible", 3.0)
		&"poisonleaf":
			if actor.get(&"statuses") is StatusSet:
				(actor.statuses as StatusSet).add(&"poisoned", 6.0, 1)


func burst_spores(_by: Node3D = null) -> void:
	if _spore_cd > 0.0:
		return
	_spore_cd = 2.0
	if world and world.get(&"sim") != null and world.get(&"map") != null:
		var sim: GridSim = world.sim
		var c: Vector2i = world.map.cell_of(global_position)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				sim.add_gas(c + Vector2i(dx, dy), spore_kind, 0.85 if (dx == 0 and dy == 0) else 0.5)
	Sfx.at(&"burst", global_position, -4.0)
	burst.emit(self, spore_kind)
	if not triggered:
		triggered = true
		queue_free()


func burn() -> void:
	if world and world.get(&"sim") != null and world.get(&"map") != null:
		var sim: GridSim = world.sim
		sim.add_gas(world.map.cell_of(global_position), &"smoke", 0.25)
	queue_free()
