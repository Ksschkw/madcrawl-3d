class_name MoodDirector
extends CanvasLayer
## Drives the full-screen mood post shader (docs/plan/13-art-direction.md §6).
## Blends active moods in unscaled real time so slow motion never freezes moods,
## and hides the overlay when idle so steady frames cost zero.

const SHADER := preload("res://shaders/mood.gdshader")
const IDLE_EPS := 0.005
const ACT_START_FLOORS := [1, 4, 7]

const STATUS_MOODS: Array[Array] = [
	[&"berserk", &"berserk", 1.0],
	[&"strong", &"berserk", 1.0],
	[&"darkened", &"darkened", 1.0],
	[&"hasted", &"hasted", 1.0],
	[&"poisoned", &"poisoned", 1.0],
	[&"caustic", &"poisoned", 1.0],
	[&"hallucinating", &"hallucinating", 1.0],
	[&"burning", &"burning", 1.0],
	[&"frozen", &"frozen", 1.0],
	[&"slowed", &"frozen", 0.3 / 0.7],
	[&"telepathic", &"telepathic", 1.0],
]

var quality := 0                 ## 0 = full, 1 = reduced (no hatch/halftone/wobble), 2 = off
var reduce_flashes := false      ## skips comic_beat when true

var _world: Node
var _rect: ColorRect
var _mat: ShaderMaterial
var _active: Dictionary = {}     ## merged active mood id -> strength 0..1
var _manual: Dictionary = {}     ## id -> strength (via set_mood)
var _pulses: Dictionary = {}     ## id -> {until: int usec, strength: float}
var _auto: Dictionary = {}       ## id -> strength (from world / Bus / statuses)
var _knobs: Dictionary = {}      ## current blended float knob values
var _last_out: Dictionary = {}   ## knob -> out_s of last driving mood
var _current_tint: Color = Color(1.0, 1.0, 1.0, 1.0)
var _posterize_levels := 0.0
var _posterize_amount := 0.0
var _posterize_in := 0.2
var _posterize_out := 0.4
var _last_usec := 0
var _real_time := 0.0
var _player_hp_ratio := 1.0
var _dead := false
var _darkness_check_t := 0.0
var _darkness_near := false


func _init() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_usec = Time.get_ticks_usec()
	for k: StringName in MoodData.FLOAT_KNOBS:
		_knobs[k] = 0.0
		_last_out[k] = 0.5
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect = ColorRect.new()
	_rect.name = &"MoodOverlay"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)


func setup(world: Node) -> void:
	_world = world
	_auto.clear()
	_dead = false
	_darkness_near = false
	_darkness_check_t = 0.0
	if not Bus.player_hit.is_connected(_on_player_hit):
		Bus.player_hit.connect(_on_player_hit)
	if not Bus.player_died.is_connected(_on_player_died):
		Bus.player_died.connect(_on_player_died)
	if not Bus.floor_entered.is_connected(_on_floor_entered):
		Bus.floor_entered.connect(_on_floor_entered)
	_poll_world(0.0)


func set_mood(id: StringName, active: bool, strength := 1.0, instant := false) -> void:
	if not MoodData.ALL.has(id):
		push_error("MoodDirector: unknown mood %s" % id)
		return
	if active:
		_manual[id] = clampf(strength, 0.0, 1.0)
	else:
		_manual.erase(id)
	if instant:
		_step(0.0, true)


func pulse(id: StringName, duration: float, strength := 1.0) -> void:
	if not MoodData.ALL.has(id):
		push_error("MoodDirector: unknown mood %s" % id)
		return
	if id == &"comic_beat" and reduce_flashes:
		return
	var until := Time.get_ticks_usec() + int(maxf(duration, 0.0) * 1_000_000.0)
	_pulses[id] = {"until": until, "strength": clampf(strength, 0.0, 1.0)}


func debug_snapshot() -> Dictionary:
	return {
		"active": _active.duplicate(),
		"knobs": _knobs.duplicate(),
		"posterize_amount": _posterize_amount,
		"tint": _current_tint,
		"visible": _rect.visible,
		"quality": quality,
		"reduce_flashes": reduce_flashes,
	}


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real_dt := clampf(float(now - _last_usec) / 1_000_000.0, 0.0, 0.1)
	_last_usec = now
	_real_time += real_dt
	_poll_world(real_dt)
	_step(real_dt, false)


func _on_player_hit(_by: Node3D, _amount: float, _kind: StringName) -> void:
	_poll_world(0.0)


func _on_player_died(_by: Node3D, _kind: StringName, _cause: String) -> void:
	_dead = true
	_auto[&"death"] = 1.0


func _on_floor_entered(depth: int) -> void:
	_dead = false
	_auto.erase(&"death")
	if depth in ACT_START_FLOORS:
		pulse(&"act_arrival", 0.25, 1.0)


func _poll_world(real_dt: float) -> void:
	_auto.clear()
	if _dead:
		_auto[&"death"] = 1.0

	if SpellCircle.showing():
		_auto[&"spell_open"] = 1.0

	if _world == null or not is_instance_valid(_world):
		return
	var p: Node = _world.get(&"player")
	if p == null or not is_instance_valid(p):
		return

	var hp := float(p.get(&"hp"))
	var max_hp := maxf(float(p.get(&"max_hp")), 0.001)
	_player_hp_ratio = clampf(hp / max_hp, 0.0, 1.0)
	if hp <= 0.0:
		_dead = true
		_auto[&"death"] = 1.0
	elif not _dead and _player_hp_ratio < 0.30:
		_auto[&"low_health"] = clampf((0.30 - _player_hp_ratio) / 0.20, 0.05, 1.0)

	var statuses: StatusSet = p.get(&"statuses") as StatusSet
	if statuses != null:
		for entry: Array in STATUS_MOODS:
			if statuses.has(entry[0]):
				var mood_id: StringName = entry[1]
				_auto[mood_id] = maxf(float(_auto.get(mood_id, 0.0)), float(entry[2]))

	_darkness_check_t -= real_dt
	if _darkness_check_t <= 0.0:
		_darkness_check_t = 0.15
		_darkness_near = _check_darkness_near(p as Node3D)
	if _darkness_near:
		_auto[&"darkness_coming"] = 1.0


func _check_darkness_near(player_node: Node3D) -> bool:
	if player_node == null or not player_node.is_inside_tree():
		return false
	var sim: GridSim = _world.get(&"sim") as GridSim
	var map: DungeonMap = _world.get(&"map") as DungeonMap
	if sim == null or map == null:
		return false
	var center: Vector2i = map.cell_of(player_node.global_position)
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			if dx * dx + dy * dy <= 16:
				var c := Vector2i(center.x + dx, center.y + dy)
				if sim.gas_at(c) > 0.05 and sim.gas_kind_at(c) == &"darkness":
					return true
	return false


func _rebuild_active() -> void:
	var now := Time.get_ticks_usec()
	for id: StringName in _pulses.keys():
		if now >= int(_pulses[id].until):
			_pulses.erase(id)

	_active.clear()
	for source: Dictionary in [_auto, _manual]:
		for id: StringName in source:
			var s := float(source[id])
			if s > 0.0:
				_active[id] = maxf(float(_active.get(id, 0.0)), s)
	for id: StringName in _pulses:
		var s := float(_pulses[id].strength)
		if s > 0.0:
			_active[id] = maxf(float(_active.get(id, 0.0)), s)
	if reduce_flashes:
		_active.erase(&"comic_beat")


func _step(real_dt: float, snap: bool) -> void:
	_rebuild_active()

	if quality >= 2:
		for k: StringName in MoodData.FLOAT_KNOBS:
			_knobs[k] = 0.0
		_posterize_amount = 0.0
		_rect.visible = false
		return

	var targets := {}
	var target_in := {}
	for k: StringName in MoodData.FLOAT_KNOBS:
		targets[k] = 0.0
		target_in[k] = 0.5

	var best_tint := Color(1.0, 1.0, 1.0, 1.0)
	var best_tint_prio := -1
	var best_tint_val := 0.0

	var best_post_prio := -1
	var target_post_levels := 0.0
	var target_post_amount := 0.0

	for id: StringName in _active:
		var def: Dictionary = MoodData.ALL[id]
		var strength: float = float(_active[id])
		var prio: int = int(def.priority)
		var knobs: Dictionary = def.knobs
		var in_s: float = float(def.in_s)
		var out_s: float = float(def.out_s)

		for k: StringName in MoodData.FLOAT_KNOBS:
			if k == &"posterize":
				continue
			var ks := String(k)
			if not knobs.has(ks):
				continue
			var v: float = float(knobs[ks]) * strength
			if v > float(targets[k]):
				targets[k] = v
				target_in[k] = in_s
				_last_out[k] = out_s

		if knobs.has("tint") and knobs.has("tint_amount"):
			var ta: float = float(knobs["tint_amount"]) * strength
			if ta > 0.0 and (prio > best_tint_prio or (prio == best_tint_prio and ta > best_tint_val)):
				best_tint_prio = prio
				best_tint_val = ta
				best_tint = knobs["tint"] as Color

		if knobs.has("posterize"):
			target_post_amount = maxf(target_post_amount, strength)
			if prio > best_post_prio:
				best_post_prio = prio
				target_post_levels = float(knobs["posterize"])
				_posterize_in = in_s
				_posterize_out = out_s

	if target_post_amount > 0.0:
		_posterize_levels = target_post_levels

	for k: StringName in MoodData.FLOAT_KNOBS:
		if k == &"posterize":
			continue
		var cur := float(_knobs[k])
		var tgt := float(targets[k])
		if snap:
			cur = tgt
		elif absf(cur - tgt) > 0.0001:
			var rate_s := float(target_in[k]) if tgt > cur else float(_last_out[k])
			cur = tgt if rate_s <= 0.0001 else move_toward(cur, tgt, real_dt / rate_s)
		_knobs[k] = cur

	if snap:
		_posterize_amount = target_post_amount
	elif absf(_posterize_amount - target_post_amount) > 0.0001:
		var post_rate := _posterize_in if target_post_amount > _posterize_amount else _posterize_out
		_posterize_amount = target_post_amount if post_rate <= 0.0001 else move_toward(_posterize_amount, target_post_amount, real_dt / post_rate)
	_knobs[&"posterize"] = _posterize_levels if _posterize_amount >= IDLE_EPS else 0.0

	if best_tint_val > 0.0:
		if snap or float(_knobs[&"tint_amount"]) <= IDLE_EPS:
			_current_tint = best_tint
		else:
			_current_tint = _current_tint.lerp(best_tint, clampf(real_dt * 8.0, 0.0, 1.0))

	var edge_val := float(_knobs[&"edge_ink"])
	if edge_val >= IDLE_EPS:
		if _active.has(&"low_health"):
			var bpm := 108.0 if _player_hp_ratio < 0.15 else 70.0
			edge_val = maxf(0.0, edge_val + sin(_real_time * TAU * (bpm / 60.0)) * 0.08 * float(_active[&"low_health"]))
		elif _active.has(&"darkness_coming"):
			edge_val = maxf(0.0, edge_val + sin(_real_time * 1.4) * 0.06 * float(_active[&"darkness_coming"]))

	var any_active := _posterize_amount >= IDLE_EPS or edge_val >= IDLE_EPS
	if not any_active:
		for k: StringName in MoodData.FLOAT_KNOBS:
			if k != &"posterize" and float(_knobs[k]) >= IDLE_EPS:
				any_active = true
				break

	_rect.visible = any_active
	if not any_active:
		return

	_mat.set_shader_parameter(&"u_time", _real_time)
	_mat.set_shader_parameter(&"u_reduced", 1.0 if quality == 1 else 0.0)
	_mat.set_shader_parameter(&"tint", _current_tint)
	_mat.set_shader_parameter(&"posterize_amount", _posterize_amount)
	for k: StringName in MoodData.FLOAT_KNOBS:
		var val: float = edge_val if k == &"edge_ink" else float(_knobs[k])
		_mat.set_shader_parameter(k, val)
