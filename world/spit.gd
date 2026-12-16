class_name Spit
extends Node3D
## Projectiles fired by monsters: acid spit, arrows, firebolts, tinker bombs, arcane bolts,
## lightning, and boiling stew. Roll through them (a slipped blow earns the same opening as any
## other) or step aside: none of them turn mid-flight.

const KINDS := {
	&"spit": {
		"speed": 9.5, "gravity": 1.6, "life": 3.2, "arc": 0.0, "push": 2.5,
		"dmg_kind": &"poison", "shape": &"blob", "color": Color("9be63a"), "glow": 3.0, "orient": true,
		"light_color": Color(0.6, 1.0, 0.3), "light_energy": 1.2,
		"sfx_fire": &"splash", "sfx_hit": &"splash",
	},
	&"arrow": {
		"speed": 18.0, "gravity": 2.2, "life": 2.4, "arc": 1.0, "push": 2.0,
		"dmg_kind": &"pierce", "shape": &"arrow", "color": Color("7d522c"), "glow": 0.0,
		"light_energy": 0.0, "orient": true,
		"sfx_fire": &"jump", "sfx_hit": &"crate",
	},
	&"firebolt": {
		"speed": 12.5, "gravity": 3.0, "life": 2.8, "arc": 1.0, "push": 2.5,
		"dmg_kind": &"fire", "shape": &"flask", "color": Color("ff7a22"), "glow": 3.5,
		"light_color": Color(1.0, 0.48, 0.12), "light_energy": 1.8,
		"sfx_fire": &"burst", "sfx_hit": &"burst",
		"impact": [
			{"do": &"ignite", "radius": 1.6, "strength": 5},
			{"do": &"status", "id": &"burning", "radius": 1.8},
		],
	},
	&"bomb": {
		"speed": 10.0, "gravity": 9.8, "life": 2.6, "arc": 1.0, "push": 4.0,
		"dmg_kind": &"fire", "shape": &"bomb", "color": Color("2b2a2e"), "glow": 0.0,
		"light_color": Color(1.0, 0.6, 0.15), "light_energy": 1.5,
		"sfx_fire": &"jump", "sfx_hit": &"burst",
		"impact": [{"do": &"explode", "power": 2.5}],
	},
	# the bottle a goblin carries: lobbed, not shot
	&"firebomb": {
		"speed": 10.0, "gravity": 9.8, "life": 2.6, "arc": 1.0, "push": 3.0,
		"dmg_kind": &"fire", "shape": &"flask", "color": Color("ff7a22"), "glow": 3.5,
		"light_color": Color(1.0, 0.48, 0.12), "light_energy": 1.6,
		"sfx_fire": &"jump", "sfx_hit": &"burst",
		"impact": [
			{"do": &"ignite", "radius": 1.8, "strength": 6},
			{"do": &"status", "id": &"burning", "radius": 1.8},
		],
	},
	&"arcane": {
		"speed": 12.0, "gravity": 0.4, "life": 3.0, "arc": 1.0, "push": 2.0,
		"dmg_kind": &"arcane", "shape": &"orb", "color": Color("b066ff"), "glow": 3.5,
		"light_color": Color(0.7, 0.4, 1.0), "light_energy": 1.6,
		"sfx_fire": &"zap", "sfx_hit": &"zap",
	},
	&"lightning": {
		"speed": 19.0, "gravity": 0.0, "life": 2.2, "arc": 0.0, "push": 3.0,
		"dmg_kind": &"shock", "shape": &"bolt", "color": Color("7ae6ff"), "glow": 4.0,
		"light_color": Color(0.45, 0.9, 1.0), "light_energy": 2.0, "orient": true,
		"sfx_fire": &"zap", "sfx_hit": &"thunder", "conduct": true,
		"impact": [{"do": &"light", "color": Color(0.45, 0.9, 1.0), "radius": 5.0, "secs": 0.3}],
	},
	&"stew": {
		"speed": 10.5, "gravity": 9.5, "life": 2.6, "arc": 1.0, "push": 3.0,
		"dmg_kind": &"poison", "shape": &"cauldron", "color": Color("c48a28"), "glow": 1.5,
		"light_color": Color(0.95, 0.65, 0.2), "light_energy": 1.0,
		"sfx_fire": &"splash", "sfx_hit": &"splash",
		"impact": [
			{"do": &"puddle", "type": &"oil", "radius": 1.6, "secs": 60.0},
			{"do": &"gas", "type": &"caustic", "volume": 0.9, "radius": 1.6},
		],
	},
}

var world: Node
var kind := &"spit"
var vel := Vector3.ZERO
var damage := 2.5
var shooter: Node3D
var _life := 3.2
var _turned := false    ## thrown back by runed armour, and now after whoever sent it
var _gravity := 1.6
var _light: OmniLight3D
var _body: Node3D
var _spin := 0.0        ## thrown things turn end over end
var _jags: Array[MeshInstance3D] = []
var _spec: Dictionary = KINDS[&"spit"]


static func fire(w: Node, from_pos: Vector3, to_pos: Vector3, dmg: float, who: Node3D) -> Spit:
	return shoot(w, from_pos, to_pos, dmg, who, &"spit")


static func shoot(w: Node, from_pos: Vector3, to_pos: Vector3, dmg: float, who: Node3D, proj_kind: StringName = &"spit") -> Spit:
	var s := Spit.new()
	s.kind = proj_kind
	s._spec = KINDS.get(proj_kind, KINDS[&"spit"])
	s.world = w
	s.damage = dmg
	s.shooter = who
	s.position = from_pos
	s._life = float(s._spec.get("life", 3.2))
	s._gravity = float(s._spec.get("gravity", 1.6))
	var diff := to_pos - from_pos
	var spd := float(s._spec.get("speed", 9.5))
	var dir := diff.normalized() if diff.length() > 0.001 else Vector3.FORWARD
	s.vel = dir * spd
	var arc := float(s._spec.get("arc", 0.0))
	if arc > 0.0 and s._gravity > 0.0:
		var flat := Vector2(diff.x, diff.z).length()
		var t := flat / maxf(spd, 1.0)
		s.vel.y += 0.5 * s._gravity * t * arc
	w.add_child(s)
	return s


func _ready() -> void:
	_build_visual()
	if _spec.get("orient", false) and vel.length_squared() > 0.01 and absf(vel.normalized().dot(Vector3.UP)) < 0.99:
		look_at(global_position + vel, Vector3.UP)
	Sfx.at(_spec.get("sfx_fire", &"splash"), global_position, -6.0, 1.6 if kind == &"spit" else 1.1)


## Every missile is a thing you could name: a blob of bile, a fletched arrow, a stoppered bottle
## with its rag alight, a fused iron bomb, a ringed spell, a jagged bolt, a cauldron of stew.
func _build_visual() -> void:
	var col: Color = _spec.get("color", Color("9be63a"))
	var glow: float = float(_spec.get("glow", 2.0))
	_body = Node3D.new()
	add_child(_body)
	match _spec.get("shape", &"blob"):
		&"arrow":
			Look.part(_body, Look.cyl(0.018, 0.018, 0.74, 6), col, Vector3.ZERO, Vector3(PI / 2, 0, 0))
			Look.part(_body, Look.cone(0.05, 0.17), Color("9aa4b4"), Vector3(0, 0, -0.44), Vector3(-PI / 2, 0, 0))
			Look.part(_body, Look.cyl(0.028, 0.028, 0.05, 6), Color("4a2f18"), Vector3(0, 0, -0.34), Vector3(PI / 2, 0, 0))
			for i in 3:
				var vane := Look.part(_body, Look.box(Vector3(0.008, 0.11, 0.2)), Color("d84032"), Vector3(0, 0, 0.27))
				vane.transform = Transform3D(Basis(Vector3.BACK, TAU * i / 3.0), Vector3(0, 0, 0.27)) * Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0))
		&"flask":
			# a clay bottle, corked, with a burning rag stuffed beside the cork
			Look.part(_body, Look.ball(0.17, 0.3), Color("a8683a"), Vector3.ZERO)
			Look.part(_body, Look.cyl(0.055, 0.085, 0.14), Color("8c5230"), Vector3(0, 0.19, 0))
			Look.part(_body, Look.cyl(0.068, 0.068, 0.035), Color("8c5230"), Vector3(0, 0.27, 0))
			Look.part(_body, Look.cyl(0.045, 0.04, 0.07), Color("caa46a"), Vector3(0, 0.31, 0))
			Look.part(_body, Look.box(Vector3(0.05, 0.16, 0.02)), Color("e8dcc0"), Vector3(0.07, 0.3, 0), Vector3(0, 0, -0.7))
			Look.part(_body, _ring(0.155, 0.022), Color("5c3a22"), Vector3(0, -0.01, 0))
			_fire_on(_body, Vector3(0.13, 0.43, 0), 0.6)
			_trail(Color("ff8a2a"), 24, 0.45, Vector3(0, 0.8, 0))
			_spin = 7.0
		&"bomb":
			Look.part(_body, Look.ball(0.19), Color("34323a"))
			Look.part(_body, _ring(0.19, 0.022), Color("b98a3a"))
			Look.part(_body, _ring(0.19, 0.022), Color("b98a3a"), Vector3.ZERO, Vector3(0, 0, PI / 2))
			Look.part(_body, Look.cyl(0.06, 0.07, 0.07), Color("b98a3a"), Vector3(0, 0.2, 0))
			Look.part(_body, Look.cyl(0.016, 0.016, 0.1, 6), Color("caa46a"), Vector3(0.015, 0.27, 0), Vector3(0, 0, -0.35))
			Look.part(_body, Look.cyl(0.016, 0.016, 0.08, 6), Color("caa46a"), Vector3(0.06, 0.33, 0), Vector3(0, 0, -1.0))
			Look.part(_body, Look.ball(0.035), Color("ffd060"), Vector3(0.1, 0.35, 0), Vector3.ZERO, 5.0)
			_trail(Color("ffc040"), 22, 0.3, Vector3(0, -2.0, 0), Vector3(0.1, 0.32, 0))
			_spin = 6.0
		&"orb":
			Look.part(_body, Look.ball(0.11), Color("f4e0ff"), Vector3.ZERO, Vector3.ZERO, glow)
			Look.part(_body, _ring(0.22, 0.016), col, Vector3.ZERO, Vector3(0.5, 0, 0.3), glow)
			Look.part(_body, _ring(0.27, 0.012), col, Vector3.ZERO, Vector3(-0.9, 0, -0.5), glow)
			for i in 3:
				var at := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0) * 0.24
				Look.part(_body, Look.box(Vector3.ONE * 0.06), col, at, Vector3(0.7, 0.7, 0), glow)
			_trail(col, 30, 0.4, Vector3.ZERO)
			_spin = 9.0
		&"bolt":
			for i in 7:
				_jags.append(Look.part(_body, Look.box(Vector3(0.05, 0.05, 1.0)), col if i % 2 else Color("eafcff"), Vector3.ZERO, Vector3.ZERO, glow))
			_crackle()
			_trail(col, 20, 0.2, Vector3.ZERO)
		&"cauldron":
			Look.part(_body, Look.ball(0.21, 0.34), Color("2e2c33"))
			Look.part(_body, _ring(0.17, 0.035), Color("46434c"), Vector3(0, 0.12, 0))
			Look.part(_body, Look.cyl(0.155, 0.155, 0.03, 14), col, Vector3(0, 0.125, 0), Vector3.ZERO, glow)
			Look.part(_body, Look.ball(0.05), Color("b6e85a"), Vector3(0.05, 0.14, 0.03), Vector3.ZERO, 1.5)
			Look.part(_body, _ring(0.2, 0.014), Color("6a6672"), Vector3(0, 0.15, 0), Vector3(PI / 2, 0, 0))
			for i in 3:
				Look.part(_body, Look.cyl(0.03, 0.022, 0.08, 6), Color("2e2c33"), Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0) * 0.12 + Vector3(0, -0.18, 0))
			_trail(col, 26, 0.5, Vector3(0, -5.0, 0))
			_spin = 4.0
		_:
			# bile: a fat leading drop dragging smaller ones
			Look.part(_body, Look.ball(0.15), col, Vector3(0, 0, -0.06), Vector3.ZERO, glow)
			Look.part(_body, Look.ball(0.1), col.darkened(0.2), Vector3(0.06, 0.04, 0.1), Vector3.ZERO, glow * 0.6)
			Look.part(_body, Look.ball(0.075), col, Vector3(-0.05, -0.03, 0.2), Vector3.ZERO, glow)
			Look.part(_body, Look.ball(0.05), col.darkened(0.15), Vector3(0.02, 0.01, 0.31), Vector3.ZERO, glow * 0.6)
			Look.part(_body, Look.ball(0.045), Color("eaffb0"), Vector3(-0.05, 0.08, -0.13), Vector3.ZERO, 2.0)
			_trail(col, 18, 0.35, Vector3(0, -4.0, 0))
	var energy := float(_spec.get("light_energy", 0.0))
	if energy > 0.0:
		_light = OmniLight3D.new()
		_light.light_color = _spec.get("light_color", Color.WHITE)
		_light.light_energy = energy
		_light.omni_range = 4.0
		add_child(_light)


static func _ring(radius: float, thick: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = radius - thick
	t.outer_radius = radius + thick
	t.rings = 20
	t.ring_segments = 6
	return t


func _fire_on(on: Node3D, at: Vector3, size: float) -> void:
	var f := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.48, 0.68) * size
	f.mesh = q
	f.material_override = Look.flame()
	f.position = at
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(f)


## What it sheds as it flies.
func _trail(col: Color, amount: int, life: float, gravity: Vector3, at := Vector3.ZERO) -> void:
	var p := Runics.sparks(col, amount, life)
	p.position = at
	p.gravity = gravity
	p.spread = 30.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.06
	add_child(p)


## The bolt is never the same shape twice.
func _crackle() -> void:
	var last := Vector3(0, 0, -0.5)
	for i in _jags.size():
		var next := Vector3(randf_range(-0.11, 0.11), randf_range(-0.11, 0.11), -0.5 + (i + 1) * (1.0 / _jags.size()))
		if i == _jags.size() - 1:
			next = Vector3(0, 0, 0.5)
		var way := next - last
		var jag := _jags[i]
		jag.transform = Transform3D(Basis.looking_at(way.normalized()).scaled_local(Vector3(1, 1, way.length())), (last + next) * 0.5)
		last = next


func _physics_process(dt: float) -> void:
	_life -= dt
	position += vel * dt
	vel.y -= _gravity * dt
	if _spin > 0.0:
		_body.rotate(Vector3(0.8, 0.2, 0.55).normalized(), _spin * dt)
	elif not _jags.is_empty():
		_crackle()
	if _spec.get("orient", false) and vel.length_squared() > 0.01 and absf(vel.normalized().dot(Vector3.UP)) < 0.99:
		look_at(global_position + vel, Vector3.UP)
	var push := float(_spec.get("push", 2.5))
	var dmg_kind: StringName = _spec.get("dmg_kind", &"blunt")
	var p := world.get(&"player") as Player
	if _turned and is_instance_valid(shooter) and shooter is Creature and (shooter as Creature).alive():
		var sender := shooter as Creature
		if global_position.distance_to(sender.global_position + Vector3.UP * (sender.head_height * 0.6)) < sender.hit_radius + 0.55:
			sender.take_hit(damage * 2.0, p, vel.normalized() * push, dmg_kind)
			_splash(true)
			return
	if not _turned and is_instance_valid(p) and p.hp > 0.0:
		var chest := p.global_position + Vector3.UP * 1.0
		if global_position.distance_to(chest) < 0.85:
			if p.is_dodging():
				p.dodged(shooter)
				_splash(false)
			elif randf() < 0.3 and Runics.wards(p, &"reflection", "REFLECTED!"):
				_turned = true
				_life = 2.0
				_gravity = 0.0
				var back := (shooter.global_position + Vector3.UP if is_instance_valid(shooter) else global_position - vel) - global_position
				vel = back.normalized() * vel.length() * 1.4
				return
			else:
				var who := (shooter as Creature).display_name if is_instance_valid(shooter) and shooter is Creature else "Something"
				var proj_name: String = {"spit": "acid spit", "arrow": "an arrow", "flask": "a firebomb", "bomb": "a bomb", "bolt": "a magic bolt", "shock": "a lightning bolt", "stew": "boiling stew"}.get(kind, "a thrown " + String(kind))
				p.said.emit("%s hits you with %s!" % [who, proj_name])
				p.take_hit(damage, shooter, vel.normalized() * push, dmg_kind)
				_splash(true, [p])
			return
	if is_instance_valid(shooter) and shooter is Creature:
		var sc := shooter as Creature
		for c: Creature in world.creatures:
			if c == sc or not c.alive():
				continue
			if not (sc.hostile_to.has(c.faction) or sc.hostile_to.has(c) or c == sc.grudge):
				continue
			var chest := c.global_position + Vector3.UP * (c.head_height * 0.6)
			if global_position.distance_to(chest) < c.hit_radius + 0.45:
				c.take_hit(damage, shooter, vel.normalized() * push, dmg_kind)
				_splash(true, [c])
				return
	var hit_wall: bool = not world.map.walkable(world.map.cell_of(global_position))
	if hit_wall or _life <= 0.0 or global_position.y < world.map.height_at(global_position):
		_splash(true)
		return
	for b: Breakable in get_tree().get_nodes_in_group(&"breakables"):
		var d := Vector2(b.global_position.x - global_position.x, b.global_position.z - global_position.z).length()
		if d < b.size.x * 0.5 + 0.15 and global_position.y < b.global_position.y + b.size.y:
			_splash(true)
			return


func _splash(apply_impact := true, hit_actors: Array = []) -> void:
	if apply_impact:
		var impact: Array = _spec.get("impact", [])
		if not impact.is_empty():
			var ctx := EffectCtx.make(world, shooter if is_instance_valid(shooter) else null, null, global_position)
			Effects.apply(impact, ctx)
		if _spec.get("conduct", false) and world and world.get(&"sim"):
			world.sim.conduct(world.map.cell_of(global_position), damage, hit_actors)
	Sfx.at(_spec.get("sfx_hit", &"splash"), global_position, -2.0, 1.3)
	set_physics_process(false)
	visible = false
	queue_free()
