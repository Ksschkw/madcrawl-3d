class_name Effects
## What anything does, as data (docs/plan/01 §3). A potion, a thrown flask, a trap and a
## monster ability all describe themselves as a list of {"do": verb, ...} and run it here.
## An effect with a "radius" reaches everyone within it; without one it acts on ctx.target.
## No item has code of its own: if something needs a new behaviour, it gets a new verb.

const VERBS: Array[StringName] = [
	&"damage", &"heal", &"status", &"cure", &"ignite", &"douse", &"gas", &"puddle",
	&"explode", &"freeze", &"shock", &"knock", &"pull", &"teleport", &"light", &"noise",
	&"blink", &"tunnel", &"polymorph", &"summon", &"enchant", &"identify", &"recharge",
	&"map_reveal", &"shatter", &"vegetation", &"collect", &"aggravate", &"sanctify",
	&"negate", &"plenty", &"descend", &"boost_max_hp", &"boost_str",
]
const MAX_LIGHTS := 4
const _MAGIC_STATUSES: Array[StringName] = [
	&"shielded", &"hasted", &"slowed", &"invisible", &"telepathic", &"levitating",
	&"fire_immune", &"strong", &"weakened", &"discordant", &"entranced", &"afraid",
	&"confused", &"hallucinating", &"sanctified", &"marked", &"petrified", &"berserk",
	&"regenerating", &"focused", &"darkened",
]

static var _live: Array[OmniLight3D] = []


static func apply(list: Array, ctx: EffectCtx) -> void:
	for e: Dictionary in list:
		var verb: StringName = e.get("do", &"")
		var ok := true
		match verb:
			&"damage": ok = _v_damage(e, ctx)
			&"heal": ok = _v_heal(e, ctx)
			&"status": ok = _v_status(e, ctx)
			&"cure": ok = _v_cure(e, ctx)
			&"ignite": ok = _v_ignite(e, ctx)
			&"douse": ok = _v_douse(e, ctx)
			&"gas": ok = _v_gas(e, ctx)
			&"puddle": ok = _v_puddle(e, ctx)
			&"explode": ok = _v_explode(e, ctx)
			&"freeze": ok = _v_freeze(e, ctx)
			&"shock": ok = _v_shock(e, ctx)
			&"knock": ok = _v_knock(e, ctx, 1.0)
			&"pull": ok = _v_knock(e, ctx, -1.0)
			&"teleport": ok = _v_teleport(e, ctx)
			&"light": ok = _v_light(e, ctx)
			&"noise": ok = _v_noise(e, ctx)
			&"blink": ok = _v_blink(e, ctx)
			&"tunnel": ok = _v_tunnel(e, ctx)
			&"polymorph": ok = _v_polymorph(e, ctx)
			&"summon": ok = _v_summon(e, ctx)
			&"enchant": ok = _v_enchant(e, ctx)
			&"identify": ok = _v_identify(e, ctx)
			&"recharge": ok = _v_recharge(e, ctx)
			&"map_reveal": ok = _v_map_reveal(e, ctx)
			&"shatter": ok = _v_shatter(e, ctx)
			&"vegetation": ok = _v_vegetation(e, ctx)
			&"collect": ok = _v_collect(e, ctx)
			&"aggravate": ok = _v_aggravate(e, ctx)
			&"sanctify": ok = _v_sanctify(e, ctx)
			&"negate": ok = _v_negate(e, ctx)
			&"plenty": ok = _v_plenty(e, ctx)
			&"descend": ok = _v_descend(e, ctx)
			&"boost_max_hp": ok = _v_boost_max_hp(e, ctx)
			&"boost_str": ok = _v_boost_str(e, ctx)
			_:
				push_error("unknown effect verb: %s" % verb)
				continue
		if ok:
			ctx.hits += 1
		elif ctx.why == "":
			ctx.why = String(WHY.get(verb, "Nothing seems to happen."))
		Bus.effect_applied.emit(verb, ctx)


## What to say when an item's effect found nothing to work on, so using it is never silent.
const WHY := {
	&"damage": "It hit nothing.", &"status": "It touched no one.", &"knock": "There was no one to push.",
	&"pull": "There was no one to pull.", &"shock": "The spark found nothing to strike.",
	&"teleport": "Nothing was there to send away.", &"polymorph": "There was nothing there to change.",
	&"plenty": "There was nothing there to copy.", &"boost_max_hp": "It touched no one.",
	&"boost_str": "It touched no one.", &"heal": "You were already unhurt.",
	&"cure": "There was nothing to cure.", &"blink": "There was no room to move.",
	&"tunnel": "There was no wall in reach to dig through.", &"summon": "Nothing answered the call.",
	&"enchant": "There was nothing to enchant.", &"identify": "There was nothing left to identify.",
	&"recharge": "Your wands were already full.", &"map_reveal": "You already knew this floor.",
	&"shatter": "There was no stone close enough to break.", &"vegetation": "Nothing could grow on this ground.",
	&"collect": "There was nothing nearby to gather.", &"negate": "There was no magic here to undo.",
	&"descend": "There was nowhere to fall to.", &"freeze": "Nothing was there to freeze.",
	&"explode": "Nothing happened.", &"ignite": "Nothing would catch fire here.",
	&"douse": "Nothing happened.", &"gas": "Nothing happened.", &"puddle": "Nothing happened.",
}


## Says why, when a list an item ran did nothing at all. Returns true if it said something.
static func explain(ctx: EffectCtx, who: Node) -> bool:
	if ctx.hits > 0 or who == null or not who.has_signal(&"said"):
		return false
	who.said.emit(ctx.why if ctx.why != "" else "Nothing seems to happen.")
	return true


# --- who and where -----------------------------------------------------------------------

static func alive(a: Variant) -> bool:
	return is_instance_valid(a) and a.hp > 0.0 and not (a is Creature and not (a as Creature).alive())


## Every living thing on the floor, the player included.
static func actors(world: Node) -> Array:
	var out := []
	if world == null:
		return out
	for c: Creature in world.creatures:
		if alive(c):
			out.append(c)
	if alive(world.player):
		out.append(world.player)
	return out


static func targets(e: Dictionary, ctx: EffectCtx) -> Array:
	if not e.has("radius"):
		return [ctx.target] if alive(ctx.target) else []
	var r: float = e.radius
	return actors(ctx.world).filter(func(a: Node3D) -> bool:
		return Vector2(a.global_position.x - ctx.pos.x, a.global_position.z - ctx.pos.z).length() <= r)


static func cells(ctx: EffectCtx, radius: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r := radius / DungeonMap.CELL
	var n := ceili(r)
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			if x * x + y * y <= r * r:
				out.append(ctx.cell + Vector2i(x, y))
	return out


static func _sim(ctx: EffectCtx) -> GridSim:
	return ctx.world.sim if ctx.world and ctx.world.get(&"sim") != null else null


static func _map(ctx: EffectCtx) -> DungeonMap:
	return ctx.world.map if ctx.world and ctx.world.get(&"map") != null else null


static func _rng(ctx: EffectCtx) -> RandomNumberGenerator:
	var sim := _sim(ctx)
	if sim and sim.rng:
		return sim.rng
	var r := RandomNumberGenerator.new()
	r.seed = hash(ctx.cell) + Run.run_seed
	return r


static func _source(ctx: EffectCtx) -> Node3D:
	return ctx.source if is_instance_valid(ctx.source) else null


static func _spawn_creature(world: Node, c: Creature) -> void:
	if world.has_method(&"add_creature"):
		world.add_creature(c)
	else:
		world.add_child(c)
		if world.get(&"creatures") != null:
			world.creatures.append(c)


static func _despawn_creature(world: Node, c: Creature) -> void:
	if world.has_method(&"remove_creature"):
		world.remove_creature(c)
	else:
		if world.get(&"creatures") != null:
			world.creatures.erase(c)
		c.queue_free()


static func _loot_in_radius(ctx: EffectCtx, radius: float) -> Array[Loot]:
	var out: Array[Loot] = []
	if ctx.world == null or not ctx.world.is_inside_tree():
		return out
	for node: Node in ctx.world.get_tree().get_nodes_in_group(&"loot"):
		if node is Loot and (node as Loot).global_position.distance_to(ctx.pos) <= radius:
			out.append(node as Loot)
	return out


# --- verbs -------------------------------------------------------------------------------

static func _v_damage(e: Dictionary, ctx: EffectCtx) -> bool:
	var amount: float = e.get("amount", 1.0) * ctx.power
	var kind: StringName = e.get("kind", &"blunt")
	var hit_list := targets(e, ctx)
	for t: Node3D in hit_list:
		if ctx.quiet:
			t.hurt(amount, kind, _source(ctx))
			continue
		var push := Vector3.ZERO
		if e.has("push"):
			push = (t.global_position - ctx.pos).normalized() * float(e.push)
		t.take_hit(amount, _source(ctx), push, kind)
	return not hit_list.is_empty()


static func _v_heal(e: Dictionary, ctx: EffectCtx) -> bool:
	var hurt_any := false
	var who := targets(e, ctx)
	if who.is_empty() and ctx.why == "":
		ctx.why = "It splashed on no one."
	for t: Node3D in who:
		hurt_any = hurt_any or t.hp < t.max_hp - 0.01
		t.heal((float(e.get("amount", 0.0)) + float(e.get("pct", 0.0)) * t.max_hp) * ctx.power)
	return hurt_any


static func _v_status(e: Dictionary, ctx: EffectCtx) -> bool:
	var hit_list := targets(e, ctx)
	for t: Node3D in hit_list:
		t.statuses.add(e.id, e.get("secs", -1.0), e.get("stacks", 1), _source(ctx))
	return not hit_list.is_empty()


static func _v_cure(e: Dictionary, ctx: EffectCtx) -> bool:
	var cured := false
	for t: Node3D in targets(e, ctx):
		for id: StringName in e.ids:
			cured = cured or t.statuses.has(id)
			t.statuses.remove(id)
	return cured


static func _v_ignite(e: Dictionary, ctx: EffectCtx) -> bool:
	if _sim(ctx):
		for c in cells(ctx, e.get("radius", 0.5)):
			_sim(ctx).ignite(c, e.get("strength", 2))
	return true


static func _v_douse(e: Dictionary, ctx: EffectCtx) -> bool:
	if _sim(ctx):
		for c in cells(ctx, e.get("radius", 0.5)):
			_sim(ctx).douse(c)
			_sim(ctx).add_surface(c, &"water", e.get("secs", -1.0))
	for t: Node3D in targets(e, ctx):
		t.statuses.add(&"wet")
	return true


static func _v_gas(e: Dictionary, ctx: EffectCtx) -> bool:
	if _sim(ctx):
		for c in cells(ctx, e.get("radius", 0.5)):
			_sim(ctx).add_gas(c, e.type, float(e.get("volume", 1.0)) * ctx.power)
	return true


static func _v_puddle(e: Dictionary, ctx: EffectCtx) -> bool:
	if _sim(ctx):
		var m := _map(ctx)
		var spawned := 0
		for c in cells(ctx, e.get("radius", 0.5)):
			_sim(ctx).add_surface(c, e.type, e.get("secs", -1.0))
			if e.type == &"web" and m != null and m.walkable(c) and ctx.world and ctx.world.is_inside_tree() and spawned < 16:
				spawned += 1
				var web := Node3D.new()
				web.position = m.world_of(c) + Vector3(0, 0.05, 0)
				for wi in 3:
					var strand := Look.part(web, Look.box(Vector3(1.25, 0.025, 0.045)), Color("eceae0"), Vector3(0, 0.01 + wi * 0.02, 0), Vector3(0, wi * 1.05, 0))
					strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ctx.world.add_child(web)
	return true


static func _v_explode(e: Dictionary, ctx: EffectCtx) -> bool:
	if ctx.world and ctx.world.has_method(&"_on_exploded"):
		ctx.world._on_exploded(ctx.pos, float(e.get("power", 4.0)) * ctx.power)
	return true


static func _v_freeze(e: Dictionary, ctx: EffectCtx) -> bool:
	if _sim(ctx):
		for c in cells(ctx, e.get("radius", 0.5)):
			_sim(ctx).freeze_cell(c)
	if not e.get("cells_only", false):
		for t: Node3D in targets(e, ctx):
			t.statuses.add(&"frozen", e.get("secs", -1.0), 1, _source(ctx))
	return true


static func _v_shock(e: Dictionary, ctx: EffectCtx) -> bool:
	var amount: float = e.get("amount", 4.0) * ctx.power
	var hit := targets(e, ctx)
	for t: Node3D in hit:
		t.take_hit(amount, _source(ctx), Vector3.ZERO, &"shock")
	if e.get("chain", true) and _sim(ctx):
		_sim(ctx).conduct(ctx.cell, amount, hit)
	return not hit.is_empty()


static func _v_knock(e: Dictionary, ctx: EffectCtx, sign_of: float) -> bool:
	var from := _source(ctx)
	var origin := ctx.pos if e.has("radius") or from == null else from.global_position
	var hit_list := targets(e, ctx)
	for t: Node3D in hit_list:
		var dir := t.global_position - origin
		dir.y = 0.0
		t.shove(dir.normalized() * float(e.get("force", 9.0)) * sign_of * ctx.power + Vector3.UP * float(e.get("up", 3.0)))
	return not hit_list.is_empty()


static func _v_teleport(e: Dictionary, ctx: EffectCtx) -> bool:
	var mode: StringName = e.get("mode", &"random")
	var sim := _sim(ctx)
	if sim == null:
		return false
	var hit_list := targets(e, ctx)
	for t: Node3D in hit_list:
		match mode:
			&"blink":
				if sim.map.walkable(ctx.cell):
					_move(t, sim.map.world_of(ctx.cell))
			&"swap":
				var from := _source(ctx)
				if from:
					var a := t.global_position
					_move(t, from.global_position)
					_move(from, a)
			_:
				var room: Dictionary = sim.map.rooms[sim.rng.randi() % sim.map.rooms.size()]
				var c: Vector2i = room.cells[sim.rng.randi() % room.cells.size()]
				_move(t, sim.map.world_of(c))
	return not hit_list.is_empty()


static func _move(t: Node3D, to: Vector3) -> void:
	t.global_position = to + Vector3.UP * 0.1
	t.reset_physics_interpolation()
	if t is Creature:
		(t as Creature).forget_path()


## Drops lights that have gone out. A loop, not filter(): filter() on a typed array that holds a
## freed light hands back an untyped one, which this typed var will not take.
static func _prune_lights() -> void:
	var keep: Array[OmniLight3D] = []
	for o: Variant in _live:
		if is_instance_valid(o) and not (o as Node).is_queued_for_deletion():
			keep.append(o)
	_live = keep


static func lights_free() -> bool:
	_prune_lights()
	return _live.size() < MAX_LIGHTS


static func _v_light(e: Dictionary, ctx: EffectCtx) -> bool:
	# the web build has a light budget. A brief flash past it is simply not drawn, but a lasting
	# light (a glowcap, a charm) takes the place of the oldest one, so using it is never wasted.
	if ctx.world == null:
		return false
	var secs := float(e.get("secs", 4.0))
	_prune_lights()
	if _live.size() >= MAX_LIGHTS:
		if secs < 2.0:
			return true
		var old: OmniLight3D = _live.pop_front()
		old.queue_free()
	var l := OmniLight3D.new()
	l.light_color = e.get("color", Color(1.0, 0.9, 0.7))
	l.omni_range = e.get("radius", 6.0)
	l.light_energy = 2.5
	l.position = ctx.pos + Vector3.UP * 1.4
	_live.append(l)
	ctx.world.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(secs)
	tw.tween_property(l, ^"light_energy", 0.0, 0.5)
	tw.tween_callback(l.queue_free)
	return true


static func _v_noise(e: Dictionary, ctx: EffectCtx) -> bool:
	if ctx.world:
		ctx.world.noise(ctx.pos, e.get("loud", 8.0))
	return true


static func _v_blink(e: Dictionary, ctx: EffectCtx) -> bool:
	var mover: Node3D = _source(ctx) if e.get("mover", &"source") == &"source" else ctx.target
	if mover == null:
		mover = ctx.target
	var m := _map(ctx)
	if mover == null or m == null:
		return false
	var max_dist: float = float(e.get("range", 6.0)) * ctx.power
	var delta := Vector3(ctx.pos.x - mover.global_position.x, 0.0, ctx.pos.z - mover.global_position.z)
	var dir := (-mover.global_basis.z if delta.length() < 0.1 else delta).normalized()
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	var dist := max_dist if delta.length() < 0.1 else minf(delta.length(), max_dist)
	var best := m.cell_of(mover.global_position)
	var start_c := best
	var steps := maxi(1, ceili(dist / 0.5))
	for i in range(1, steps + 1):
		var p := mover.global_position + dir * (dist * float(i) / float(steps))
		var c := m.cell_of(p)
		if m.walkable(c):
			best = c
	_move(mover, m.world_of(best))
	return m.cell_of(mover.global_position) != start_c


static func _v_tunnel(e: Dictionary, ctx: EffectCtx) -> bool:
	var m := _map(ctx)
	if m == null:
		return false
	var max_dist: float = float(e.get("range", 6.0)) * ctx.power
	var from := _source(ctx)
	var origin := ctx.pos
	var dir := Vector3.RIGHT
	var start_step := 0
	if from != null:
		origin = from.global_position
		var d := Vector3(ctx.pos.x - origin.x, 0.0, ctx.pos.z - origin.z)
		dir = (-from.global_basis.z if d.length() < 0.1 else d).normalized()
		start_step = 1
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.RIGHT
	dir = dir.normalized()
	var steps := maxi(1, ceili(max_dist / 0.5))
	var astar: Variant = ctx.world.get(&"astar")
	var dug := 0
	for i in range(start_step, steps + 1):
		var p := origin + dir * (max_dist * float(i) / float(steps))
		var c := m.cell_of(p)
		if c.x <= 1 or c.y <= 1 or c.x >= m.w - 2 or c.y >= m.h - 2:
			continue
		if m.at(c) == DungeonMap.T.WALL:
			m.put(c, DungeonMap.T.FLOOR)
			dug += 1
			var tview: Variant = ctx.world.get(&"view")
			if tview != null and tview.has_method(&"cell_changed"):
				tview.cell_changed(c)
			if astar is AStarGrid2D:
				(astar as AStarGrid2D).set_point_solid(c, false)
	return dug > 0


static func _v_polymorph(e: Dictionary, ctx: EffectCtx) -> bool:
	var m := _map(ctx)
	var rng := _rng(ctx)
	var pool: Array[StringName] = []
	for id: StringName in Defs.monsters:
		if Defs.monsters[id].get("on_death", &"") != &"boss_died":
			pool.append(id)
	if pool.is_empty():
		return false
	var hit_list := targets(e, ctx)
	for t: Node3D in hit_list:
		if t is Monster:
			var old := t as Monster
			var choices := pool.filter(func(id: StringName) -> bool: return id != old.kind)
			if choices.is_empty():
				choices = pool
			var new_kind: StringName = choices[rng.randi() % choices.size()]
			var pct := old.hp / maxf(old.max_hp, 1.0)
			var pos := old.global_position
			var cell := m.cell_of(pos) if m else Vector2i.ZERO
			var nm := Monster.new()
			nm.setup_monster(ctx.world, cell, new_kind)
			nm.hp = maxf(1.0, nm.max_hp * pct)
			nm.faction = old.faction
			nm.hostile_to = old.hostile_to.duplicate()
			_spawn_creature(ctx.world, nm)
			nm.global_position = pos
			_despawn_creature(ctx.world, old)
		else:
			if t is Player and (t as Player).has_method(&"start_polymorph"):
				var p_kinds: Array[StringName] = [&"ogre", &"goblin_berserker", &"brass_sentry", &"cave_spider", &"stalker", &"killer_bee"]
				var cur_p: StringName = (t as Player).poly_kind
				var p_choices := p_kinds.filter(func(k: StringName) -> bool: return k != cur_p and Defs.monsters.has(k))
				if p_choices.is_empty():
					p_choices = p_kinds
				var picked: StringName = p_choices[rng.randi() % p_choices.size()]
				(t as Player).start_polymorph(picked, float(e.get("secs", 22.0)) * ctx.power)
			else:
				var new_kind: StringName = pool[rng.randi() % pool.size()]
				t.set_meta(&"polymorph", {"kind": new_kind, "t": float(e.get("secs", 20.0))})
	return not hit_list.is_empty()


static func _v_summon(e: Dictionary, ctx: EffectCtx) -> bool:
	var m := _map(ctx)
	if m == null or ctx.world == null:
		return false
	var rng := _rng(ctx)
	var req: StringName = e.get("kind", &"random")
	var count: int = int(e.get("count", 1))
	var pool: Array[StringName] = []
	for id: StringName in Defs.monsters:
		if Defs.monsters[id].get("on_death", &"") != &"boss_died":
			pool.append(id)
	var walkable_cells: Array[Vector2i] = []
	for c in cells(ctx, 2.5):
		if m.inside(c) and m.walkable(c):
			walkable_cells.append(c)
	if walkable_cells.is_empty():
		walkable_cells.append(ctx.cell if m.walkable(ctx.cell) else m.start)
	var made := 0
	for i in count:
		var kind := req
		if kind == &"random" or not Defs.monsters.has(kind):
			if req == &"spectral_blade":
				kind = &"stalker" if Defs.monsters.has(&"stalker") else pool[0]
			elif req == &"wisp":
				kind = &"rat" if Defs.monsters.has(&"rat") else pool[0]
			elif not pool.is_empty():
				kind = pool[rng.randi() % pool.size()]
		if not Defs.monsters.has(kind):
			continue
		var spawn_c := walkable_cells[rng.randi() % walkable_cells.size()]
		var nm := Monster.new()
		nm.setup_monster(ctx.world, spawn_c, kind)
		if req == &"spectral_blade":
			nm.display_name = "Spectral Blade"
			nm.set_meta(&"spectral", true)
			nm.max_hp = 6.0
			nm.hp = 6.0
		elif req == &"wisp":
			nm.display_name = "Will-o-Wisp"
			nm.set_meta(&"spectral", true)
			nm.max_hp = 5.0
			nm.hp = 5.0
		nm.set_meta(&"summoned", true)
		if e.get("ally", false):
			nm.faction = &"player"
			nm.hostile_to = {&"goblin": true, &"beast": true, &"undead": true, &"drowned": true, &"construct": true, &"inquisition": true}
			nm.state = Creature.S.FOLLOW
			nm.set_meta(&"ally", true)
			nm.set_meta(&"no_freeze_watched", true)
		if e.has("secs"):
			nm.set_meta(&"ttl", float(e.secs))
		_spawn_creature(ctx.world, nm)
		made += 1
	return made > 0


static func _v_enchant(e: Dictionary, ctx: EffectCtx) -> bool:
	if ctx.stack != null:
		Run.enchant_item(ctx.stack)
		return true
	var did := false
	if e.has("radius"):
		for l in _loot_in_radius(ctx, float(e.radius)):
			if l.stack == null:
				l.stack = ItemStack.make(l.id)
			Run.enchant_item(l.stack)
			did = true
		return did
	for t: Node3D in targets(e, ctx):
		if t is Creature:
			var c := t as Creature
			c.max_hp *= 1.2
			c.hp = minf(c.max_hp, c.hp * 1.2)
			c.damage *= 1.2
			did = true
		elif t.get(&"equipped") != null and t.get(&"pack") != null:
			var eq: Dictionary = t.equipped
			var uid: int = int(eq.get(&"weapon", eq.get(&"armour", 0)))
			var s: ItemStack = t.pack.get_uid(uid) if uid > 0 else null
			if s != null:
				Run.enchant_item(s)
				did = true
	return did


static func _v_identify(e: Dictionary, ctx: EffectCtx) -> bool:
	if ctx.stack != null:
		Run.identify_stack(ctx.stack)
		return true
	var did := false
	if e.has("radius"):
		for l in _loot_in_radius(ctx, float(e.radius)):
			did = true
			if l.stack != null:
				Run.identify_stack(l.stack)
			else:
				Run.identify(l.id)
		return did
	if ctx.item.has("id"):
		did = not Run.is_known(ctx.item.id)
		Run.identify(ctx.item.id)
	return did


static func _v_recharge(e: Dictionary, ctx: EffectCtx) -> bool:
	var did := false
	if ctx.stack != null and ctx.stack.def().get("cat") == &"wand":
		did = ctx.stack.charges < WandData.max_charges(ctx.stack)
		ctx.stack.charges = WandData.max_charges(ctx.stack)
	for t: Node3D in targets(e, ctx):
		if t.get(&"pack") != null:
			var p: Pack = t.pack
			for s: ItemStack in p.stacks:
				if s.def().get("cat") == &"wand":
					did = did or s.charges < WandData.max_charges(s)
					s.charges = WandData.max_charges(s)
			p.changed.emit()
	if e.has("radius"):
		for l in _loot_in_radius(ctx, float(e.radius)):
			if l.stack != null and l.stack.def().get("cat") == &"wand":
				did = did or l.stack.charges < WandData.max_charges(l.stack)
				l.stack.charges = WandData.max_charges(l.stack)
	return did


static func _v_map_reveal(e: Dictionary, ctx: EffectCtx) -> bool:
	var m := _map(ctx)
	if ctx.world:
		ctx.world.set_meta(&"map_revealed", true)
	if m == null or ctx.world == null:
		return false
	var explored: Explored = ctx.world.get(&"explored") as Explored
	if explored == null and ctx.world.get(&"hud") != null:
		explored = ctx.world.hud.get(&"explored") as Explored
	if explored == null:
		return false
	var r := float(e.get("radius", 999.0))
	var r2 := r * r
	var found := 0
	for y in m.h:
		for x in m.w:
			var c := Vector2i(x, y)
			if Vector2(c - ctx.cell).length_squared() <= r2 and m.walkable(c):
				var idx := y * m.w + x
				if explored._known[idx] == 0:
					found += 1
					explored._known[idx] = 1
					explored.cells.append(c)
					explored._low = explored._low.min(Vector2(c))
					explored._high = explored._high.max(Vector2(c) + Vector2.ONE)
	return found > 0


static func _v_shatter(e: Dictionary, ctx: EffectCtx) -> bool:
	var r := float(e.get("radius", 4.0)) * ctx.power
	var m := _map(ctx)
	var broke := false
	if m != null:
		var astar: Variant = ctx.world.get(&"astar")
		var view: Variant = ctx.world.get(&"view")
		for c in cells(ctx, r):
			if c.x <= 1 or c.y <= 1 or c.x >= m.w - 2 or c.y >= m.h - 2:
				continue
			var t := m.at(c)
			if t in [DungeonMap.T.WALL, DungeonMap.T.RUBBLE, DungeonMap.T.CRACKED, DungeonMap.T.SECRET_DOOR] or Rules.is_tile(t, &"CRYSTAL"):
				m.put(c, DungeonMap.T.FLOOR)
				if astar is AStarGrid2D:
					(astar as AStarGrid2D).set_point_solid(c, false)
				if view != null and view.has_method(&"cell_changed"):
					view.cell_changed(c)
				broke = true
	if ctx.world and ctx.world.is_inside_tree():
		for b: Breakable in ctx.world.get_tree().get_nodes_in_group(&"breakables"):
			if b.global_position.distance_to(ctx.pos) <= r:
				b.take_hit(99.0, _source(ctx), (b.global_position - ctx.pos).normalized() * 4.0)
				broke = true
		Sfx.at(&"shatter", ctx.pos, 2.0, 0.85)
		if ctx.world.get(&"player") and broke:
			ctx.world.player.said.emit("The stone shatters!")
	return broke


static func _v_vegetation(e: Dictionary, ctx: EffectCtx) -> bool:
	var m := _map(ctx)
	if m == null:
		return false
	var rng := _rng(ctx)
	var view: Variant = ctx.world.get(&"view") if ctx.world else null
	var grown := 0
	for c in cells(ctx, e.get("radius", 6.0)):
		if m.inside(c) and m.at(c) == DungeonMap.T.FLOOR:
			if rng.randf() < 0.7:
				m.put(c, DungeonMap.T.GRASS)
				if view != null and view.has_method(&"cell_changed"):
					view.cell_changed(c)
				if ctx.world and ctx.world.is_inside_tree() and grown < 28:
					grown += 1
					var wp := m.world_of(c)
					var tuft := Node3D.new()
					tuft.position = wp
					for bi in 3:
						var blade := Look.part(tuft, Look.box(Vector3(0.08, rng.randf_range(0.32, 0.58), 0.08)), Color("3ea636").darkened(rng.randf_range(0.0, 0.25)), Vector3(rng.randf_range(-0.35, 0.35), 0.2, rng.randf_range(-0.35, 0.35)), Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)))
						blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					ctx.world.add_child(tuft)
	if ctx.world and ctx.world.is_inside_tree():
		Sfx.at(&"perk", ctx.pos, 0.0, 0.85)
		if ctx.world.get(&"player") and grown > 0:
			ctx.world.player.said.emit("Lush vegetation erupts across the stone!")
	return grown > 0


static func _v_collect(e: Dictionary, ctx: EffectCtx) -> bool:
	if ctx.world == null or not ctx.world.is_inside_tree():
		return false
	var r := float(e.get("radius", 15.0))
	var moved := 0
	for group_name: StringName in [&"pickups", &"loot"]:
		for node: Node in ctx.world.get_tree().get_nodes_in_group(group_name):
			if node is Node3D and (node as Node3D).global_position.distance_to(ctx.pos) <= r:
				if (node as Node3D).global_position.distance_to(ctx.pos) > 1.0:
					moved += 1
				(node as Node3D).global_position = ctx.pos + Vector3.UP * 0.2
	return moved > 0


static func _v_aggravate(_e: Dictionary, ctx: EffectCtx) -> bool:
	if ctx.world == null or ctx.world.get(&"creatures") == null:
		return false
	var from := _source(ctx)
	var has_astar := ctx.world.get(&"astar") != null
	for c: Creature in ctx.world.creatures:
		if not alive(c):
			continue
		if c.state == Creature.S.SLEEP:
			c.state = Creature.S.HUNT if from else Creature.S.IDLE
		if has_astar:
			c.hear(ctx.pos, 999.0)
			if from and c is Monster:
				c.remember(from)
		elif from and c is Monster:
			c.grudge = from
	return true


static func _v_sanctify(e: Dictionary, ctx: EffectCtx) -> bool:
	var secs := float(e.get("secs", 30.0))
	var r := float(e.get("radius", 2.0))
	var rad := r * 1.4
	if ctx.world:
		ctx.world.set_meta(&"sanctuary_cell", {"cell": ctx.cell, "r": r, "t": secs})
		ctx.world.set_meta(&"sanctuary", {"pos": ctx.pos, "r": rad, "until": Time.get_ticks_msec() / 1000.0 + secs})
		var ring := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * (rad * 2.1)
		ring.mesh = plane
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/shine_pool.gdshader")
		mat.set_shader_parameter(&"colour", Color("fff1d6"))
		mat.set_shader_parameter(&"strength", 0.9)
		mat.set_shader_parameter(&"rings", 1.0)
		ring.material_override = mat
		ring.position = Vector3(ctx.pos.x, ctx.pos.y + 0.05, ctx.pos.z)
		var glow := OmniLight3D.new()
		glow.light_color = Color("fff1d6")
		glow.light_energy = 1.4
		glow.omni_range = rad * 1.8
		glow.position = Vector3(0, 0.8, 0)
		ring.add_child(glow)
		ctx.world.add_child(ring)
		ctx.world.get_tree().create_timer(secs).timeout.connect(func() -> void:
			if is_instance_valid(ring):
				ring.queue_free())
	var from := _source(ctx)
	var holder := from if from else ctx.target
	if holder and holder.has_signal(&"said"):
		holder.said.emit("A ring of sanctuary seals the floor.")
	if alive(holder):
		holder.statuses.add(&"sanctified", secs, 1, from)
	for t: Node3D in targets({"radius": r}, ctx):
		if t != holder and t is Monster:
			var dir := (t.global_position - ctx.pos)
			dir.y = 0.0
			(t as Creature).shove((dir.normalized() if dir.length() > 0.1 else Vector3.FORWARD) * 6.0)
	return true


static func _v_negate(e: Dictionary, ctx: EffectCtx) -> bool:
	var did := false
	for t: Node3D in targets(e, ctx):
		if t.get(&"statuses") != null:
			for sid: StringName in _MAGIC_STATUSES:
				did = did or t.statuses.has(sid)
				t.statuses.remove(sid)
		if t is Creature and (t.get_meta(&"spectral", false) or t.get_meta(&"summoned", false)):
			did = true
			(t as Creature).die(_source(ctx))
		if t.get(&"pack") != null:
			for s: ItemStack in (t.pack as Pack).stacks:
				if s.runic != &"":
					did = did or not s.runic_known
					s.runic_known = true
					var is_w: bool = s.def().get("cat") == &"weapon"
					if CharmData.is_bad_runic(s.runic, is_w):
						s.runic = &""
	return did


static func _v_plenty(e: Dictionary, ctx: EffectCtx) -> bool:
	var m := _map(ctx)
	if ctx.world == null:
		return false
	var made := 0
	for t: Node3D in targets(e, ctx):
		if t is Monster:
			made += 1
			var src := t as Monster
			var cell := m.cell_of(src.global_position) if m else Vector2i.ZERO
			var copy := Monster.new()
			copy.setup_monster(ctx.world, cell, src.kind)
			copy.max_hp = src.max_hp
			copy.hp = maxf(1.0, src.hp * 0.5)
			copy.faction = src.faction
			copy.hostile_to = src.hostile_to.duplicate()
			copy.state = src.state
			_spawn_creature(ctx.world, copy)
			copy.global_position = src.global_position + Vector3(0.5, 0.0, 0.5)
	return made > 0


static func _v_descend(e: Dictionary, ctx: EffectCtx) -> bool:
	if ctx.world == null:
		return false
	var player: Variant = ctx.world.get(&"player")
	if not e.has("radius") and ctx.target != null and ctx.target == player and ctx.world.has_method(&"descend"):
		ctx.world.descend()
		return true
	var did := false
	for t: Node3D in targets(e, ctx):
		did = true
		if t == player and ctx.world.has_method(&"descend"):
			ctx.world.descend()
		elif t is Monster and Defs.monster((t as Monster).kind).get("on_death", &"") != &"boss_died":
			t.take_hit(t.hp + 99.0, _source(ctx), Vector3.DOWN * 6.0, &"blunt")
		elif alive(t):
			t.take_hit(15.0, _source(ctx), Vector3.DOWN * 6.0, &"blunt")
	return did


static func _v_boost_max_hp(e: Dictionary, ctx: EffectCtx) -> bool:
	var amt := float(e.get("amount", 6.0)) * ctx.power
	var full := bool(e.get("full_heal", true))
	var hit_list := targets(e, ctx)
	for t: Node3D in hit_list:
		t.max_hp += amt
		t.hp = t.max_hp if full else minf(t.max_hp, t.hp + amt)
		if t.has_signal(&"hp_changed"):
			t.hp_changed.emit(t.hp, t.max_hp)
	return not hit_list.is_empty()


static func _v_boost_str(e: Dictionary, ctx: EffectCtx) -> bool:
	var delta := int(e.get("amount", 1))
	var hit_list := targets(e, ctx)
	for t: Node3D in hit_list:
		if t.get(&"strength") != null:
			t.strength += delta
			if t.get(&"pack") != null:
				t.pack.slots = 20 + t.strength
			if ctx.world and t == ctx.world.get(&"player"):
				Run.strength = t.strength
		elif t is Creature:
			var c := t as Creature
			var mult := 1.0 + 0.25 * float(delta)
			c.max_hp *= mult
			c.hp *= mult
			c.damage *= mult
	return not hit_list.is_empty()
