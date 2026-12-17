class_name Pickup
extends Node3D
## A thing lying about (or flying through the air): a torch, a mug, gold, a club. Anyone
## can pick it up. Thrown, it arcs, bonks whoever it hits, and a lit torch sets fire to
## where it lands (and ignites any gas it flies through). A fire flask bursts into flame
## on whatever it meets.

var world: Node
var kind := &"mug"
var purse := 10            ## a gold pile pays this much; other kinds ignore it
var item: Node3D
var velocity := Vector3.ZERO
var flying := false
var thrower: Node3D
var vanish := false        ## a firebolt: gone once it lands
var item_id := &""         ## a flask or potion: it bursts into its on_throw effects
var interact_reach := 2.4
const GRAVITY := 16.0
var seek: Creature           ## a throw bends towards this until it lands
var _spin := Vector3.ZERO
var _struck := false
var _hit_effect_done := false
var _bursted := false
var _landed_noise := false


static func wrap(w: Node, the_item: Node3D) -> Pickup:
	var p := Pickup.new()
	p.world = w
	p.item = the_item
	p.kind = StringName(the_item.name.to_lower())
	p.name = "Pickup_" + the_item.name
	return p


func _ready() -> void:
	if item.get_parent() != self:
		if item.get_parent():
			item.get_parent().remove_child(item)
		add_child(item)
	item.transform = Transform3D.IDENTITY
	add_to_group(&"pickups")
	if not flying and has_meta(&"stack"):
		add_to_group(&"interact")


func throw_from(from: Vector3, v: Vector3, by: Node3D) -> void:
	global_position = from
	velocity = v
	flying = true
	thrower = by
	_hit_effect_done = false
	_bursted = false
	_struck = false
	seek = null
	if is_in_group(&"interact"):
		remove_from_group(&"interact")
	_spin = Vector3(randf_range(6, 12), randf_range(-3, 3), 0)


func is_lit() -> bool:
	return kind == &"torch"


func _shatters() -> bool:
	if item_id == &"":
		return false
	var def := Defs.item(item_id)
	var cat: StringName = def.get("cat", &"")
	# every flask, bottle and charge goes off; darts and the like stick where they land
	return cat == &"potion" or (cat == &"throwable" and not String(item_id).ends_with("darts"))


## What it does to whoever it hits square: a real weapon hurts like one.
func _weight_of_blow() -> float:
	var dmg := float(Defs.item(item_id).get("dmg", 0.0)) if item_id != &"" else 0.0
	if dmg > 0.0:
		return maxf(5.0, dmg * 1.5)
	return 5.0 if kind in [&"club", &"barrel", &"crate"] else 3.0


func prompt(_p: Node3D) -> String:
	if flying or not has_meta(&"stack"):
		return ""
	var st := get_meta(&"stack") as ItemStack
	return "[E] Take %s" % Run.display_name(st) if st else ""


func interact(p: Node3D) -> void:
	if flying or not (p is Player) or not has_meta(&"stack"):
		return
	var pl := p as Player
	var st := get_meta(&"stack") as ItemStack
	if st == null or not pl.make_room(st):
		return
	pl.pack.add(st)
	pl.said.emit("Picked up " + Run.display_name(st))
	Sfx.play(&"ui_pick")
	remove_from_group(&"pickups")
	remove_from_group(&"interact")
	queue_free()


func _physics_process(delta: float) -> void:
	if not flying:
		return
	velocity.y -= GRAVITY * delta
	if is_instance_valid(seek) and seek.alive() and not _struck:
		var to := seek.global_position - global_position
		var flat := Vector2(velocity.x, velocity.z)
		if Vector2(to.x, to.z).length() > 0.3:
			flat = flat.lerp(Vector2(to.x, to.z).normalized() * flat.length(), minf(1.0, 12.0 * delta))
			velocity.x = flat.x
			velocity.z = flat.y
	var next := global_position + velocity * delta
	var map: DungeonMap = world.map
	var nc := map.cell_of(next)
	var cur_now := map.cell_of(global_position)
	if is_lit():
		for chk: Vector2i in [cur_now, nc]:
			if world.sim.gas_at(chk) > 0.12:
				world.sim.ignite(chk, 3)
	if not map.walkable(nc) or next.y > map.ceil_at(next) - 0.3:
		if _shatters():
			_burst()
			return
		velocity = Vector3(-velocity.x * 0.3, velocity.y, -velocity.z * 0.3)
		world.bonk(global_position, null)
		next = global_position
	# hit someone on the way?
	for c: Creature in world.creatures:
		if c == thrower or not c.alive():
			continue
		var head := c.global_position + Vector3.UP * c.head_height * 0.5
		if head.distance_to(next) < maxf(c.hit_radius + 0.3, 0.55 + c.head_height * 0.15):
			if _shatters():
				c.take_hit(3.0, thrower, velocity * 0.2)      # the glass itself
				_burst(c)
				return
			_struck = true
			seek = null
			var blow := _weight_of_blow()
			var push_vel := velocity * 0.4
			if thrower is Player:
				blow *= 1.30
				var xs: XpSystem = (thrower as Player).xp_sys
				if xs != null:
					blow *= xs.skill_mult(&"throw_dmg")
					push_vel *= xs.skill_mult(&"throw_knock")
					if xs.has_flag(&"throw_execute") and randf() < 0.01:
						blow = 9999.0
						if world and world.get(&"hud"):
							world.hud.trigger_upgrade(&"mut_throw_execute", "Heart-Seeker", Color("a482f2"))
			c.take_hit(blow, thrower, push_vel, &"pierce" if item_id == &"darts" else &"blunt", -1.0, &"body", [&"thrown"])
			if thrower is Player and (thrower as Player).xp_sys != null and world:
				var xs2: XpSystem = (thrower as Player).xp_sys
				if xs2.has_flag(&"throw_explode") and randf() < 0.333:
					Effects.apply([{"do": &"explode", "power": 3.0}], EffectCtx.make(world, thrower, c, c.global_position))
					if world.get(&"hud"):
						world.hud.trigger_upgrade(&"mut_throw_explode", "Volatile Toss", Color("8fc23c"))
				if xs2.has_flag(&"throw_freeze") and randf() < 0.333:
					Effects.apply([{"do": &"freeze", "radius": 1.5}], EffectCtx.make(world, thrower, c, c.global_position))
					if world.get(&"hud"):
						world.hud.trigger_upgrade(&"mut_throw_freeze", "Rime Toss", Color("5ab8ff"))
				if xs2.has_flag(&"throw_shock") and randf() < 0.333:
					Effects.apply([{"do": &"shock", "amount": 4.0}], EffectCtx.make(world, thrower, c, c.global_position))
					if world.get(&"hud"):
						world.hud.trigger_upgrade(&"mut_throw_shock", "Arc Toss", Color("5ab8ff"))
			if is_lit():
				c.set_burning(true)
			if kind == &"mug":
				Babble.voice("male", "oof", head)
			if item_id != &"" and not _hit_effect_done:
				_hit_effect_done = true
				var def := Defs.item(item_id)
				var on_throw: Array = def.get("on_throw", [])
				if not on_throw.is_empty():
					var by: Node3D = thrower if is_instance_valid(thrower) else null
					var ctx := EffectCtx.make(world, by, c, c.global_position)
					ctx.item = def
					if thrower is Player and (thrower as Player).xp_sys != null and StringName(def.get("cat", &"")) == &"potion":
						var pxs: XpSystem = (thrower as Player).xp_sys
						ctx.power *= pxs.skill_mult(&"potion_power") * pxs.skill_mult(&"potion_throw_power")
						if pxs.skill_mod(&"potion_throw_power") > 0.0 and world and world.get(&"hud"):
							world.hud.trigger_upgrade(&"mut_throw_brew", "Splash-Master", Color("8fc23c"))
					Effects.apply(on_throw, ctx)
			velocity = -velocity * 0.2
			next = global_position
			break
	for b: Breakable in world.get_tree().get_nodes_in_group(&"breakables"):
		if b.global_position.distance_to(next) < b.size.x * 0.5 + 0.3 and next.y < b.global_position.y + b.size.y:
			if _shatters():
				_burst()
				return
			b.take_hit(2.0, thrower, velocity * 0.3)
			velocity = -velocity * 0.2
			next = global_position
			break
	global_position = next
	item.rotation += _spin * delta
	var ground := map.height_at(global_position) + 0.05
	if global_position.y <= ground and velocity.y < 0.0:
		global_position.y = ground
		var cur_cell := map.cell_of(global_position)
		var soft_landing: bool = map.at(cur_cell) in [DungeonMap.T.WATER, DungeonMap.T.DEEP_WATER, DungeonMap.T.HAY, DungeonMap.T.MUD]
		if _shatters():
			_burst()
			return
		if not _struck and thrower is Player:
			# a near miss still counts: it comes down among their feet
			_struck = true
			seek = null
			for c: Creature in world.creatures:
				if c.alive() and c._flat_dist(global_position) < 1.4:
					c.take_hit(_weight_of_blow() * 0.6, thrower, (c.global_position - global_position).normalized() * 2.0)
			if not has_meta(&"stack") and kind in [&"mug", &"urn", &"bottle"]:
				if Smash.inst:
					Smash.inst.burst(&"urn", Transform3D(Basis.from_scale(Vector3.ONE * 0.3), global_position), Vector3.UP, 2.0)
				Sfx.at(&"shatter", global_position)
				queue_free()
				return
		if velocity.length() > 4.0 and not soft_landing:
			velocity = Vector3(velocity.x * 0.35, -velocity.y * 0.3, velocity.z * 0.35)
			_spin *= 0.5
		else:
			flying = false
			velocity = Vector3.ZERO
			item.rotation = Vector3(PI / 2 if kind in [&"torch", &"club"] else 0.0, item.rotation.y, 0)
			if has_meta(&"stack") and not is_in_group(&"interact"):
				add_to_group(&"interact")
		if is_lit():
			for d: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var chk := cur_cell + d
				if d == Vector2i.ZERO or world.sim.gas_at(chk) > 0.12 or world.sim.surface_at(chk) in [&"oil", &"web"]:
					world.sim.ignite(chk, 4 if d == Vector2i.ZERO else 3)
		if not _landed_noise:
			_landed_noise = true
			world.noise(global_position, 4.5)
		if vanish and not flying:
			queue_free()


## The flask breaks: whatever its data says happens, happens here.
func _burst(direct_target: Node3D = null) -> void:
	if _bursted:
		return
	_bursted = true
	flying = false
	remove_from_group(&"pickups")
	remove_from_group(&"interact")
	var by: Node3D = thrower if is_instance_valid(thrower) else null
	var def := Defs.item(item_id)
	var ctx := EffectCtx.make(world, by, direct_target, global_position)
	ctx.item = def
	var on_throw: Array = def.get("on_throw", [])
	if not on_throw.is_empty():
		Effects.apply(on_throw, ctx)
		if by is Player:
			Effects.explain(ctx, by)
	if by is Player and def.get("cat") == &"potion":
		Run.identify(item_id)
	Sfx.at(&"burst", global_position)
	var col: Color = def.get("color", Color("ff9e40"))
	_spawn_splash_fx(col)
	if item_id == &"firebomb":
		world.flash(global_position, 5.0)
		ExplosionFX.spawn(world, global_position, 2.0)
	Bus.item_used.emit(item_id, &"throw", by)
	queue_free()


func _spawn_splash_fx(col: Color) -> void:
	if world == null or not is_inside_tree():
		return
	var ring := Node3D.new()
	ring.position = global_position + Vector3.UP * 0.15
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var d := Vector3(cos(ang), 0.35, sin(ang)) * 0.45
		Look.part(ring, Look.ball(0.08), col, d, Vector3.ZERO, 1.8)
	world.add_child(ring)
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, ^"scale", Vector3(2.8, 1.4, 2.8), 0.28).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, ^"position:y", ring.position.y - 0.18, 0.28)
	tw.chain().tween_callback(ring.queue_free)


## Too big to carry: these get kicked, not picked up.
func heavy() -> bool:
	if kind in [&"barrel", &"oilbarrel", &"crate"]:
		return true
	return item_id != &"" and int(Defs.item(item_id).get("weight", 1)) >= 2
