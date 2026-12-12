class_name StatusSet
extends Node
## The timed states on one actor (docs/plan/01 §4). A child of every Creature and of the
## Player; GridSim ticks it 5 times a second. The actor may have status_started(id) and
## status_ended(id) to show or react.

const TICK := 0.2

var active := {}        ## id -> {t, stacks, source, absorb}


func add(id: StringName, secs := -1.0, stacks := 1, source: Node3D = null) -> bool:
	var def: Dictionary = Defs.statuses.get(id, {})
	if def.is_empty():
		push_error("unknown status: %s" % id)
		return false
	for other: StringName in active.keys():
		var o: Dictionary = Defs.statuses[other]
		if id in o.get("consumed_by", []):
			remove(other)          # fire on someone wet only dries them
			return false
		if id in o.get("blocks", []):
			return false
	for other: StringName in def.get("removes", []):
		remove(other)
	if secs < 0.0:
		secs = def.secs
	if active.has(id):
		var a: Dictionary = active[id]
		match def.get("stack", &"refresh"):
			&"add":
				a.t += secs
			&"intensity":
				a.stacks += stacks
				a.t = maxf(a.t, secs)
			_:
				a.t = maxf(a.t, secs)
		return true
	active[id] = {"t": secs, "stacks": stacks, "source": source, "absorb": def.get("absorb", 0.0)}
	_run(def.get("on_start", []), id)
	_tell(&"status_started", id)
	return true


func has(id: StringName) -> bool:
	return active.has(id)


## Frozen, paralysed or turned to stone: the body cannot so much as twitch.
func stiff() -> bool:
	return active.has(&"frozen") or active.has(&"paralysed") or active.has(&"petrified")


func remove(id: StringName) -> void:
	if not active.has(id):
		return
	_run(Defs.statuses[id].get("on_end", []), id)
	active.erase(id)
	_tell(&"status_ended", id)


## Take `secs` off a timed status, ending it if nothing is left.
func shorten(id: StringName, secs: float) -> void:
	if not active.has(id):
		return
	active[id].t -= secs
	if active[id].t <= 0.0001:
		remove(id)


func clear() -> void:
	for id: StringName in active.keys():
		remove(id)


## Any active status has this flag.
func flag(f: StringName) -> bool:
	for id: StringName in active:
		if f in Defs.statuses[id].get("flags", []):
			return true
	return false


## The product of every active status' multiplier for `key` (speed, dmg_out, dmg_in...).
func mod(key: StringName) -> float:
	var m := 1.0
	for id: StringName in active:
		var mods: Dictionary = Defs.statuses[id].get("mods", {})
		if mods.has(String(key)):
			m *= pow(float(mods[String(key)]), active[id].stacks)
	return m


## Something happened that can end statuses: "enter_water", "attack_landed"...
func event(what: StringName) -> void:
	for id: StringName in active.keys():
		if what in Defs.statuses[id].get("ends_on", []):
			remove(id)


## What a hit of `kind` really does to this actor.
func filter_damage(amount: float, kind: StringName) -> float:
	if flag(&"immune") or (kind == &"fire" and flag(&"fire_immune")):
		return 0.0
	if kind == &"shock" and flag(&"wet"):
		amount *= 2.0
	if kind == &"blunt" and has(&"frozen"):
		amount = amount * 1.5 + 5.0      # the ice shatters
		remove(&"frozen")
	amount *= mod(&"dmg_in")
	for id: StringName in active.keys():
		var pool: float = active[id].absorb
		if pool > 0.0:
			var take := minf(pool, amount)
			amount -= take
			active[id].absorb = pool - take
			if active[id].absorb <= 0.0:
				remove(id)
	return amount


func tick() -> void:
	for id: StringName in active.keys():
		if not active.has(id):
			continue
		_run(Defs.statuses[id].get("tick", []), id)
		if not active.has(id):
			continue
		active[id].t -= TICK
		if active[id].t <= 0.0001:
			remove(id)


func _run(list: Array, id: StringName) -> void:
	var host := get_parent() as Node3D
	if list.is_empty() or host == null or not host.is_inside_tree():
		return
	var a: Dictionary = active[id]
	var by: Node3D = a.source if is_instance_valid(a.source) else null
	var ctx := EffectCtx.make(host.get(&"world"), by, host, host.global_position)
	ctx.power = a.stacks
	if host is Player:
		ctx.power *= float(Defs.statuses[id].get("player_mult", 1.0))
	ctx.quiet = true
	Effects.apply(list, ctx)


func _tell(what: StringName, id: StringName) -> void:
	var host := get_parent()
	if host and host.has_method(what):
		host.call(what, id)
