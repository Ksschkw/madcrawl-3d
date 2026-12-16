class_name Trap
extends Node3D
## One trap on the floor. It sleeps until something heavy enough stands on it, then does what
## TrapData says. A hidden one still shows a faint scuff, so a careful eye is never cheated.
## Monsters set them off too.

var world: Node
var kind: StringName
var revealed := true
var uses := 1
var interact_reach := 2.2
var _body: StaticBody3D
var _art: Node3D
var _tell: MeshInstance3D
var _wait := 0.0
var _t := 0.0
var _on: Node3D            ## who is standing on it, so it does not fire every tick
var _spent := false
var _jaw_l: Node3D
var _jaw_r: Node3D


static func make(w: Node, at: Vector3, the_kind: StringName, is_revealed := true) -> Trap:
	var t := Trap.new()
	t.world = w
	t.kind = the_kind
	t.revealed = is_revealed
	t.uses = int(TrapData.ALL[the_kind].uses)
	t.position = at
	t.add_to_group(&"traps")
	t._build()
	if is_revealed:
		t.add_to_group(&"interact")
		t._weigh(30.0)
	return t


func data() -> Dictionary:
	return TrapData.ALL[kind]


# --- the model --------------------------------------------------------------------------

const STONE := Color("5e544e")
const DARK := Color("120d10")


func _build() -> void:
	_art = Node3D.new()
	add_child(_art)
	var look: StringName = data().look
	var tint: Color = data().get("tint", Color("ffb648"))
	var p := _art
	match look:
		&"chevron", &"holes":
			Look.part(p, Look.box(Vector3(1.1, 0.07, 1.1)), STONE, Vector3(0, 0.035, 0))
			if look == &"chevron":
				for i in 3:
					for s: float in [-1.0, 1.0]:
						Look.part(p, Look.box(Vector3(0.36, 0.02, 0.08)), DARK, Vector3(s * 0.13, 0.08, -0.28 + i * 0.27), Vector3(0, s * 0.65, 0))
			else:
				for x in 3:
					for z in 3:
						Look.part(p, Look.cyl(0.055, 0.055, 0.03, 8), DARK, Vector3(-0.3 + x * 0.3, 0.075, -0.3 + z * 0.3))
		&"rubble":
			for i in 9:
				var a := i * 2.4
				Look.part(p, Look.ball(0.05 + 0.02 * (i % 3)), STONE.darkened(0.1 * (i % 2)), Vector3(cos(a) * 0.12 * (i % 4), 0.03, sin(a) * 0.12 * (i % 4)))
			for i in 4:
				Look.part(p, Look.box(Vector3(0.6, 0.012, 0.035)), DARK, Vector3(0, 0.012, 0), Vector3(0, i * 0.8, 0))
		&"boards":
			for i in 4:
				Look.part(p, Look.box(Vector3(1.15, 0.06, 0.24)), Props.WOOD.darkened(0.08 * (i % 3)), Vector3(0.03 * (i % 2), 0.04, -0.39 + i * 0.26), Vector3(0, 0.03 * (i - 1.5), 0))
				for s: float in [-0.48, 0.48]:
					Look.part(p, Look.ball(0.025), Props.IRON, Vector3(s, 0.08, -0.39 + i * 0.26))
		&"jaws":
			Look.part(p, Look.cyl(0.16, 0.16, 0.05, 10), Props.IRON, Vector3(0, 0.04, 0))
			_jaw_l = Node3D.new()
			_jaw_r = Node3D.new()
			p.add_child(_jaw_l)
			p.add_child(_jaw_r)
			for s: float in [-1.0, 1.0]:
				var jaw: Node3D = _jaw_l if s < 0.0 else _jaw_r
				for i in 9:
					var a := -1.25 + i * 0.3125
					var at := Vector3(sin(a) * 0.46, 0.08, s * cos(a) * 0.42)
					Look.part(jaw, Look.box(Vector3(0.17, 0.06, 0.07)), Props.IRON, at, Vector3(0, s * a, 0))
					Look.part(jaw, Look.cone(0.04, 0.16), Color("c8ccd4"), at + Vector3(0, 0.1, 0), Vector3(-s * 0.25, 0, 0))
		&"mine":
			Look.part(p, Look.cyl(0.36, 0.42, 0.12, 12), Color("3a4034"), Vector3(0, 0.06, 0))
			Look.part(p, Look.cyl(0.13, 0.16, 0.08, 10), Color("e0442a"), Vector3(0, 0.15, 0), Vector3.ZERO, 1.2)
			for i in 6:
				Look.part(p, Look.cyl(0.025, 0.025, 0.14, 5), Props.IRON, Vector3(cos(i * 1.05) * 0.3, 0.14, sin(i * 1.05) * 0.3))
		&"groove":
			Look.part(p, Look.box(Vector3(1.1, 0.06, 1.1)), STONE, Vector3(0, 0.03, 0))
			Look.part(p, Look.cyl(0.34, 0.34, 0.02, 16), DARK, Vector3(0, 0.07, 0))
			Look.part(p, Look.cyl(0.24, 0.24, 0.03, 16), STONE.lightened(0.15), Vector3(0, 0.075, 0))
		&"grate":
			Look.part(p, Look.box(Vector3(1.0, 0.05, 1.0)), DARK, Vector3(0, 0.02, 0))
			for i in 5:
				Look.part(p, Look.box(Vector3(0.07, 0.06, 1.0)), Props.IRON, Vector3(-0.4 + i * 0.2, 0.06, 0))
			for s: float in [-0.5, 0.5]:
				Look.part(p, Look.box(Vector3(1.1, 0.09, 0.09)), STONE, Vector3(0, 0.05, s))
				Look.part(p, Look.box(Vector3(0.09, 0.09, 1.1)), STONE, Vector3(s, 0.05, 0))
			Look.part(p, Look.cyl(0.18, 0.18, 0.015, 10), tint, Vector3(0, 0.05, 0), Vector3.ZERO, 1.4)
		&"scorch":
			Look.part(p, Look.cyl(0.62, 0.62, 0.02, 16), Color("1c1210"), Vector3(0, 0.012, 0))
			for i in 5:
				var a := i * 1.256
				Look.part(p, Look.cyl(0.08, 0.11, 0.1, 8), Props.IRON, Vector3(cos(a) * 0.34, 0.05, sin(a) * 0.34))
				Look.part(p, Look.ball(0.035), Color("ff7a22"), Vector3(cos(a) * 0.34, 0.1, sin(a) * 0.34), Vector3.ZERO, 2.0)
		&"pit", &"spikes":
			Look.part(p, Look.cyl(0.66, 0.66, 0.015, 14), Color("050307"), Vector3(0, 0.02, 0))
			for i in 12:
				var a := i * TAU / 12.0
				Look.part(p, Look.box(Vector3(0.34, 0.09 + 0.03 * (i % 3), 0.2)), STONE.darkened(0.12 * (i % 3)), Vector3(cos(a) * 0.72, 0.04, sin(a) * 0.72), Vector3(0.05 * (i % 2), -a + PI * 0.5, 0.06))
			if look == &"spikes":
				for i in 7:
					var a := i * 2.4
					Look.part(p, Look.cone(0.05, 0.3), Color("aab0ba"), Vector3(cos(a) * 0.09 * i, 0.15, sin(a) * 0.09 * i))
		&"hatch":
			Look.part(p, Look.box(Vector3(1.2, 0.04, 1.2)), DARK, Vector3(0, 0.015, 0))
			for i in 4:
				Look.part(p, Look.box(Vector3(0.27, 0.06, 1.1)), Props.WOOD_DARK.lightened(0.05 * (i % 2)), Vector3(-0.42 + i * 0.28, 0.05, 0))
			for z: float in [-0.36, 0.36]:
				Look.part(p, Look.box(Vector3(1.14, 0.03, 0.09)), Props.IRON, Vector3(0, 0.09, z))
			Look.part(p, Look.cyl(0.11, 0.11, 0.03, 10), Props.BRASS, Vector3(0.3, 0.1, 0))
		&"rune", &"hum":
			Look.part(p, Look.cyl(0.66, 0.68, 0.04, 20), STONE.darkened(0.35), Vector3(0, 0.02, 0))
			for i in 14:
				var a := i * TAU / 14.0
				Look.part(p, Look.box(Vector3(0.16, 0.02, 0.05)), tint, Vector3(cos(a) * 0.52, 0.05, sin(a) * 0.52), Vector3(0, -a + PI * 0.5, 0), 2.2)
			for i in 3:
				var a := i * TAU / 3.0 + float(hash(kind) % 7)
				Look.part(p, Look.box(Vector3(0.62, 0.02, 0.04)), tint, Vector3(cos(a) * 0.13, 0.05, sin(a) * 0.13), Vector3(0, -a + PI * 0.5, 0), 2.0)
			Look.part(p, Look.ball(0.07), tint.lightened(0.4), Vector3(0, 0.06, 0), Vector3.ZERO, 2.6)
		&"portal":
			for i in 11:
				var a := PI * i / 10.0
				Look.part(p, Look.box(Vector3(0.24, 0.36, 0.3)), STONE.darkened(0.06 * (i % 3)), Vector3(cos(a) * 0.82, 0.14 + sin(a) * 1.75, 0), Vector3(0, 0, a - PI * 0.5))
			var veil := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(1.35, 1.75)
			veil.mesh = quad
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.albedo_color = Color(tint, 0.42)
			veil.material_override = mat
			veil.position = Vector3(0, 0.9, 0)
			p.add_child(veil)
		&"web":
			for i in 8:
				var a := i * TAU / 8.0
				Look.part(p, Look.box(Vector3(0.78, 0.008, 0.012)), Color("cfd4dc"), Vector3(cos(a) * 0.39, 0.06, sin(a) * 0.39), Vector3(0, -a, 0))
			for r: float in [0.22, 0.42, 0.64]:
				for i in 8:
					var a := (i + 0.5) * TAU / 8.0
					Look.part(p, Look.box(Vector3(r * 0.78, 0.008, 0.01)), Color("aab0bc"), Vector3(cos(a) * r * 0.92, 0.062, sin(a) * r * 0.92), Vector3(0, -a + PI * 0.5, 0))
		&"net":
			for i in 7:
				Look.part(p, Look.box(Vector3(1.2, 0.02, 0.025)), Props.ROPE, Vector3(0, 0.04, -0.54 + i * 0.18), Vector3(0, 0.04 * (i - 3), 0))
				Look.part(p, Look.box(Vector3(0.025, 0.02, 1.2)), Props.ROPE.darkened(0.15), Vector3(-0.54 + i * 0.18, 0.055, 0), Vector3(0, 0.04 * (3 - i), 0))
			for x: float in [-0.56, 0.56]:
				for z: float in [-0.56, 0.56]:
					Look.part(p, Look.ball(0.09), Props.IRON, Vector3(x, 0.07, z))
		&"bell":
			Look.part(p, Look.box(Vector3(0.95, 0.07, 0.95)), Props.BRASS.darkened(0.25), Vector3(0, 0.035, 0))
			Look.part(p, Look.cyl(0.09, 0.26, 0.3, 12), Props.BRASS, Vector3(0, 0.22, 0))
			Look.part(p, Look.ball(0.07), Props.BRASS.lightened(0.2), Vector3(0, 0.4, 0))
			for i in 4:
				Look.part(p, Look.box(Vector3(0.2, 0.015, 0.05)), Color("e0442a"), Vector3(cos(i * PI * 0.5) * 0.37, 0.08, sin(i * PI * 0.5) * 0.37), Vector3(0, -i * PI * 0.5, 0), 1.0)
		&"statue":
			var grey := Color("8d8a86")
			Look.part(p, Look.box(Vector3(0.8, 0.28, 0.8)), STONE, Vector3(0, 0.14, 0))
			Look.part(p, Look.cyl(0.19, 0.28, 0.7, 8), grey, Vector3(0, 0.63, 0))
			Look.part(p, Look.ball(0.22), grey.lightened(0.06), Vector3(0, 1.14, 0))
			for s: float in [-1.0, 1.0]:
				Look.part(p, Look.cone(0.07, 0.28), grey, Vector3(s * 0.24, 1.2, 0), Vector3(0, 0, -s * 1.2))
				Look.part(p, Look.box(Vector3(0.11, 0.5, 0.11)), grey.darkened(0.1), Vector3(s * 0.26, 0.78, 0.1), Vector3(-0.7, 0, s * 0.25))
				Look.part(p, Look.ball(0.04), DARK, Vector3(s * 0.08, 1.17, 0.19))
	Look.bake(_art, "trap_%s" % kind, 0.008)
	if data().look == &"statue":
		_body = Props.solid(0.36, 1.4)
		add_child(_body)
	if not revealed:
		_art.visible = false
		# the tell: a patch of floor a shade too dark, with two scratches
		var scuff := Node3D.new()
		add_child(scuff)
		Look.part(scuff, Look.cyl(0.48, 0.48, 0.008, 9), Color("241c1c"), Vector3(0, 0.008, 0))
		for i in 2:
			Look.part(scuff, Look.box(Vector3(0.5, 0.008, 0.02)), DARK, Vector3(0.05, 0.016, -0.1 + i * 0.2), Vector3(0, 0.5 - i * 0.2, 0))
		_tell = Look.bake(scuff, "trap_tell", 0.0)
		# a statue looks like a statue whether or not you know better
		if look == &"statue":
			_art.visible = true


func reveal() -> void:
	if revealed:
		return
	revealed = true
	_art.visible = true
	if is_instance_valid(_tell):
		_tell.get_parent().queue_free()
	add_to_group(&"interact")
	_weigh(30.0)


## Paths go round a trap that is known about, when there is a way round.
func _weigh(cost: float) -> void:
	var astar: AStarGrid2D = world.astar if world else null
	var c: Vector2i = world.map.cell_of(position)
	if astar and astar.is_in_boundsv(c) and not astar.is_point_solid(c):
		astar.set_point_weight_scale(c, cost)


func prompt(_p: Player) -> String:
	if _spent:
		return ""
	if kind in [&"pit", &"spiked_pit", &"hole", &"magic_portal", &"vibrating_square"]:
		return ""
	return "[E] Disarm the %s" % String(data().name).to_lower()


func interact(by: Player) -> void:
	if _spent:
		return
	by.said.emit("You disarm the %s." % String(data().name).to_lower())
	Sfx.at(&"crate", global_position, -2.0, 1.4)
	_spend()


func _spend() -> void:
	_spent = true
	remove_from_group(&"interact")
	_art.scale.y = 0.55
	_weigh(1.0)


# --- going off --------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if world == null or _spent:
		return
	_wait -= delta
	_t += delta
	if _t < 0.1:
		return
	_t = 0.0
	var p: Node3D = world.get(&"player")
	if not revealed and p and p.has_method(&"has_charm") and p.has_charm(&"awareness"):
		if p.global_position.distance_to(global_position) <= 4.0 + 2.0 * float(p.charm_power(&"awareness")):
			reveal()
	var near := 2.4 if kind == &"statue" else 0.75
	if _on:
		if not is_instance_valid(_on) or _flat(_on.global_position) > near + 0.4:
			_on = null
		return
	if _wait > 0.0:
		return
	var who: Node3D = null
	if p and p.get(&"hp") != null and float(p.hp) > 0.0 and not p.statuses.has(&"levitating") and _flat(p.global_position) < near and absf(p.global_position.y - global_position.y) < 1.2:
		who = p
	elif kind not in [&"statue", &"magic_portal", &"vibrating_square", &"level_teleport"]:
		for c: Creature in world.creatures:
			if c.alive() and not c.statuses.has(&"levitating") and _flat(c.global_position) < near and absf(c.global_position.y - global_position.y) < 1.2:
				who = c
				break
	if who:
		fire(who)


func _flat(at: Vector3) -> float:
	return Vector2(at.x - global_position.x, at.z - global_position.z).length()


func fire(who: Node3D) -> void:
	if _spent:
		return
	_on = who
	_wait = 1.5
	reveal()
	var mine: bool = who == world.player
	if mine:
		world.player.said.emit(String(data().say))
	Sfx.at(&"crate", global_position, 0.0, 0.7)
	_kick()
	var ctx := EffectCtx.make(world, self, who, global_position)
	if data().has("fx"):
		Effects.apply(data().fx, ctx)
	match kind:
		&"arrow":
			_shoot(who, Color("d8c8a0"), 0.55, func() -> void: _hit(who, 7.0, &"pierce"))
		&"dart":
			_shoot(who, Color("8fc23c"), 0.25, func() -> void:
				_hit(who, 3.0, &"pierce")
				if is_instance_valid(who):
					who.statuses.add(&"poisoned", 6.0))
		&"falling_rock":
			_drop_rock(who.global_position)
		&"rolling_boulder":
			_boulder(who.global_position)
		&"rust":
			_rust(who)
		&"hole", &"trapdoor":
			_fall_through(who, 1)
		&"level_teleport":
			_fall_through(who, 1 if randf() < 0.6 else 2)
		&"magic_portal":
			_portal(who)
		&"statue":
			_wake()
		&"magic":
			_wild(who)
		&"anti_magic":
			_drain(who)
		&"vibrating_square":
			Effects.apply([{"do": &"map_reveal", "radius": 40.0}], ctx)
	if int(data().uses) > 0:
		uses -= 1
		if uses <= 0:
			_spend()


## Everything that moves when it goes off: the plate sinks and springs.
func _kick() -> void:
	if is_instance_valid(_jaw_l) and is_instance_valid(_jaw_r):
		var jtw := _art.create_tween().set_parallel()
		jtw.tween_property(_jaw_l, ^"rotation:x", 1.12, 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		jtw.tween_property(_jaw_r, ^"rotation:x", -1.12, 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		Sfx.at(&"crate", global_position, 2.0, 1.45)
	var tw := _art.create_tween()
	tw.tween_property(_art, ^"position:y", -0.04, 0.05)
	tw.tween_property(_art, ^"position:y", 0.0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _hit(who: Node3D, amount: float, how: StringName) -> void:
	if not is_instance_valid(who):
		return
	if who is Creature:
		(who as Creature).take_hit(amount * 1.6, null, Vector3.ZERO, how)
	elif who.has_method(&"hurt"):
		who.hurt(amount, how, self)


## A shaft out of the nearest wall.
func _shoot(who: Node3D, col: Color, length: float, landed: Callable) -> void:
	var map: DungeonMap = world.map
	var from := Vector3.ZERO
	var best := 99
	for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		var c := map.cell_of(global_position)
		for i in range(1, 9):
			c += d
			if not map.walkable(c):
				if i < best:
					best = i
					from = global_position + Vector3(d.x, 0, d.y) * i
				break
	if best == 99:
		from = global_position + Vector3(4, 0, 0)
	var shaft := Node3D.new()
	Look.part(shaft, Look.box(Vector3(0.04, 0.04, length)), col, Vector3.ZERO)
	Look.part(shaft, Look.cone(0.05, 0.14), Color("c8ccd4"), Vector3(0, 0, -length * 0.5 - 0.06), Vector3(-PI * 0.5, 0, 0))
	Look.bake(shaft, "", 0.006)
	world.add_child(shaft)
	var to := who.global_position + Vector3.UP * 0.9
	shaft.look_at_from_position(from + Vector3.UP * 1.0, to)
	Sfx.at(&"swing", from, 2.0, 1.5)
	var tw := shaft.create_tween()
	tw.tween_property(shaft, ^"position", to, 0.16)
	tw.tween_callback(landed)
	tw.tween_callback(shaft.queue_free)


func _drop_rock(at: Vector3) -> void:
	var rock := Node3D.new()
	Look.part(rock, Doorway._rock(randi() % 4), STONE, Vector3.ZERO).scale = Vector3.ONE * 0.55
	Look.bake(rock, "", 0.012)
	world.add_child(rock)
	var floor_y: float = world.map.height_at(at)
	rock.global_position = Vector3(at.x, world.map.ceil_at(at) - 0.3, at.z)
	var tw := rock.create_tween()
	tw.tween_property(rock, ^"position:y", floor_y + 0.45, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(rock, ^"rotation", Vector3(2.0, 1.0, 1.4), 0.4)
	tw.tween_callback(func() -> void:
		Sfx.at(&"slam", rock.global_position)
		for body: Node3D in _bodies(rock.global_position, 1.1):
			_hit(body, 10.0, &"blunt")
			body.statuses.add(&"dazed", 1.2))
	tw.tween_property(rock, ^"position:y", floor_y + 0.25, 0.12)
	tw.tween_interval(6.0)
	tw.tween_property(rock, ^"scale", Vector3.ONE * 0.01, 0.6)
	tw.tween_callback(rock.queue_free)


func _bodies(at: Vector3, radius: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var p: Node3D = world.player
	if p and float(p.hp) > 0.0 and Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < radius:
		out.append(p)
	for c: Creature in world.creatures:
		if c.alive() and Vector2(c.global_position.x - at.x, c.global_position.z - at.z).length() < radius:
			out.append(c)
	return out


func _boulder(at: Vector3) -> void:
	var map: DungeonMap = world.map
	# it comes down the longest clear line that ends where you stand
	var best_dir := Vector2i.RIGHT
	var best := 0
	for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		var c := map.cell_of(at)
		var n := 0
		while n < 10 and map.walkable(c + d):
			c += d
			n += 1
		if n > best:
			best = n
			best_dir = d
	var ball := Boulder.new()
	ball.world = world
	ball.roll = Vector3(-best_dir.x, 0, -best_dir.y)
	world.add_child(ball)
	ball.global_position = at + Vector3(best_dir.x, 0, best_dir.y) * maxf(3.0, best)


func _rust(who: Node3D) -> void:
	who.statuses.add(&"wet")
	if who != world.player:
		return
	for slot: StringName in [&"armour", &"weapon"]:
		var stack: ItemStack = world.player.pack.get_uid(world.player.equipped.get(slot, 0))
		if stack and stack.enchant > -2:
			stack.enchant -= 1
			world.player.said.emit("Your %s rusts!" % Run.display_name(stack))
			return


func _fall_through(who: Node3D, floors: int) -> void:
	if who == world.player:
		if floors > 1 and Run.depth + floors <= Run.MAX_DEPTH:
			Run.depth += floors - 1
		if Run.depth >= Run.MAX_DEPTH:
			who.hurt(8.0, &"blunt", self)
			return
		who.hurt(4.0, &"blunt", self)
		# nobody walks on thin air while the floor below comes up
		who.velocity = Vector3.ZERO
		who.set_physics_process(false)
		world.descend.call_deferred()
	elif who is Creature:
		(who as Creature).take_hit((who as Creature).hp + 99.0, null, Vector3.DOWN * 6.0, &"blunt")


func _portal(who: Node3D) -> void:
	var map: DungeonMap = world.map
	var near: Array[Vector2i] = []
	for dy in range(-7, 8):
		for dx in range(-7, 8):
			var c := map.exit + Vector2i(dx, dy)
			if map.walkable(c) and Vector2(dx, dy).length() > 4.0:
				near.append(c)
	if near.is_empty():
		return
	Effects._move(who, map.world_of(near[randi() % near.size()]))
	Sfx.play(&"unlock", -2.0, 1.6)


func _wake() -> void:
	_art.visible = false
	if is_instance_valid(_body):
		_body.queue_free()       # the stone has got up and walked
	var pool: Array = [&"goblin_shieldbearer", &"skeleton", &"ogreling", &"brass_sentry"]
	var m: Monster = world._monster(world.map.cell_of(global_position), pool[mini(randi() % (1 + world.depth / 2), pool.size() - 1)])
	m.state = Creature.S.HUNT
	Sfx.at(&"stone", global_position, 2.0, 1.2)


func _wild(who: Node3D) -> void:
	var ctx := EffectCtx.make(world, self, who, global_position)
	Effects.apply([{"do": &"light", "radius": 7.0, "secs": 1.0, "color": Color("ff70c0")}], ctx)
	match randi() % 5:
		0:
			who.statuses.add(&"hasted", 10.0)
		1:
			who.statuses.add(&"blind", 6.0)
		2:
			who.statuses.add(&"levitating", 10.0)
		3:
			Effects.apply([{"do": &"summon", "count": 3, "kind": &"bat"}], ctx)
			Effects.apply([{"do": &"noise", "radius": 18.0}], ctx)
		_:
			who.statuses.add(&"invisible", 12.0)


func _drain(who: Node3D) -> void:
	who.statuses.add(&"darkened", 8.0)
	if who != world.player:
		return
	for stack: ItemStack in world.player.pack.stacks:
		if stack.charges > 0:
			stack.charges -= 1


## A boulder that rolls until a wall stops it, flattening whatever is in the way.
class Boulder extends Node3D:
	var world: Node
	var roll := Vector3.FORWARD
	var _ball: Node3D
	var _hit := {}
	var _life := 4.0

	func _ready() -> void:
		_ball = Node3D.new()
		_ball.position.y = 0.8
		add_child(_ball)
		Look.part(_ball, Doorway._rock(1), Color("5e544e"), Vector3.ZERO).scale = Vector3.ONE * 0.8
		Look.bake(_ball, "", 0.015)
		Sfx.at(&"rumble", global_position, 4.0, 1.1)

	func _physics_process(delta: float) -> void:
		_life -= delta
		var next := global_position + roll * 7.5 * delta
		var map: DungeonMap = world.map
		if _life <= 0.0 or not map.walkable(map.cell_of(next + roll * 0.6)):
			Sfx.at(&"slam", global_position, 0.0, 0.8)
			queue_free()
			return
		next.y = map.height_at(next)
		global_position = next
		_ball.rotate(roll.cross(Vector3.UP).normalized(), -7.5 * delta / 0.8)
		var p: Node3D = world.player
		if p and not _hit.has(p) and Vector2(p.global_position.x - next.x, p.global_position.z - next.z).length() < 1.0:
			_hit[p] = true
			p.hurt(14.0, &"blunt", self)
			p.statuses.add(&"dazed", 1.0)
		for c: Creature in world.creatures.duplicate():
			if c.alive() and not _hit.has(c) and Vector2(c.global_position.x - next.x, c.global_position.z - next.z).length() < 1.0:
				_hit[c] = true
				c.take_hit(30.0, null, roll * 9.0, &"blunt")
