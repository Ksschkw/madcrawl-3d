class_name Creature
extends Node3D
## Anything that walks the dungeon on its own: people, goblins, rats, ogres. Moves along
## the grid (A* on the map), but slides smoothly between cells in real time. Can be
## kicked flying (and bonks off walls), set on fire (and then runs about lighting the
## grass), woken by noise, and holds grudges. Subclasses give it a body and a temper.

enum S { SLEEP, IDLE, WANDER, HUNT, FLEE, PANIC, FLYING, STUNNED, DEAD, FOLLOW, DOWN, SURRENDER, PATROL, CAPTIVE }

const TELL_COLORS := {
	&"white": Color(1.0, 0.98, 0.92),
	&"yellow": Color(1.0, 0.82, 0.2),
	&"red": Color(1.0, 0.16, 0.14),
}

signal died(c: Creature)

var world: Node          ## Main: map, sim, astar, player, creatures, noise()
var faction := &"beast"
var display_name := "thing"
var state := S.IDLE
var hp := 10.0
var max_hp := 10.0
var speed := 2.4
var damage := 2.0
var reach := 1.5
var sight := 11.0
var head_height := 1.0
var hit_radius := 0.4    ## how fat it is for a swing to find it
var voice_kind := "male"
var voice_pitch := 1.0
var hostile_to := {}      ## faction or Creature (or "player") -> true
var grudge: Node3D = null ## who they are after now
var home := Vector2i.ZERO
var body: Node3D

var velocity := Vector3.ZERO  ## only while flying
var statuses: StatusSet
var _last_kind := &"blunt"   ## what last hurt it
var _path: PackedVector2Array = PackedVector2Array()
var _path_i := 0
var _think := 0.0
var _attack_cd := 0.0
var _windup := 0.0
var windup_time := 0.5      ## how long the tell lasts before the blow lands
var recover_time := 0.7     ## how long it is left open after swinging (takes extra damage)
var stagger_at := 0.85      ## a single massive hit this share of max health breaks its attack
var _recover := 0.0
var _circling := 0.0        ## +1 / -1 while sidestepping round the player, waiting a turn
var _alert: Label3D
var _wound_t := 0.0
var poise_max := 28.0
var poise := 28.0
var _poise_delay := 0.0
var _down_t := 0.0
var _dazed_t := 0.0
var _stagger_cd := 0.0
var _disarmed := false
var _surrendered := false
var tell_kind := &"white"
var interact_reach := 2.8
var _glint: MeshInstance3D
var _glint_mat: StandardMaterial3D
var _daze_stars: Node3D
var _fly_hits := {}
var patrol_loop: Array[Vector2i] = []
var _patrol_i := 0
var loyalty := 60
var ally_cmd := &"follow"
## at most this many creatures swing at the player at once; the rest circle and wait
static var attackers: Array = []
const MAX_ATTACKERS := 2
var _stun := 0.0
var _walk_phase := 0.0
var _moving := false
var _said_cd := 0.0
var rng := RandomNumberGenerator.new()


func _init() -> void:
	statuses = StatusSet.new()
	add_child(statuses)


func setup(w: Node, at: Vector2i) -> void:
	world = w
	home = at
	position = world.map.world_of(at)
	rng.seed = hash(at) + world.map.rng.seed
	_think = rng.randf() * 0.5


func cell() -> Vector2i:
	return world.map.cell_of(global_position)


func alive() -> bool:
	return state != S.DEAD


# --- each frame ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if state == S.DEAD:
		_update_glint(delta)
		_update_daze_stars(delta)
		return
	_attack_cd -= delta
	_said_cd -= delta
	_wound_t = maxf(0.0, _wound_t - delta)
	_poise_delay = maxf(0.0, _poise_delay - delta)
	_stagger_cd = maxf(0.0, _stagger_cd - delta)
	if _poise_delay <= 0.0 and poise < poise_max and state not in [S.DOWN, S.STUNNED, S.SURRENDER]:
		poise = minf(poise_max, poise + poise_max * 0.65 * delta)
	if faction == &"player" and hp < max_hp:
		heal(maxf(0.45, max_hp * 0.035) * delta)
	var adrift := statuses.has(&"levitating") and not has_meta(&"flies")
	if adrift and state != S.FLYING:
		rotation.y += delta * 0.9
	if (statuses.flag(&"cannot_act") or adrift) and state != S.FLYING:
		# frozen, paralysed, stone, dazed or floating: whatever it was winding up is lost
		if _windup > 0.0:
			_cancel_windup()
		_moving = false
		if (statuses.has(&"dazed") or _dazed_t > 0.0) and not statuses.stiff():
			_dazed_t = maxf(0.0, _dazed_t - delta)
			rotation.y += delta * 2.0
		_update_glint(delta)
		_update_daze_stars(delta)
		return
	if state == S.FLYING:
		_fly(delta)
		_animate(delta)
		_update_glint(delta)
		_update_daze_stars(delta)
		return
	if state == S.DOWN:
		if _windup > 0.0:
			_cancel_windup()
		_moving = false
		_down_t -= delta
		var target_tilt := PI * 0.5 if _down_t > 0.35 else 0.0
		rotation.z = lerpf(rotation.z, target_tilt, minf(1.0, delta * 12.0))
		if _down_t <= 0.0:
			rotation.z = 0.0
			poise = poise_max
			state = S.HUNT if grudge else S.IDLE
		_update_glint(delta)
		_update_daze_stars(delta)
		return
	if state == S.SURRENDER:
		if _windup > 0.0:
			_cancel_windup()
		_moving = false
		scale.y = lerpf(scale.y, 0.68, minf(1.0, delta * 10.0))
		rotation.x = lerpf(rotation.x, 0.22, minf(1.0, delta * 10.0))
		_update_glint(delta)
		_update_daze_stars(delta)
		return
	if state == S.STUNNED:
		_stun -= delta
		if _stun <= 0.0:
			if poise <= 0.0:
				poise = poise_max
			state = S.HUNT if grudge else S.IDLE
		_animate(delta)
		_update_glint(delta)
		_update_daze_stars(delta)
		return
	_think -= delta
	if _think <= 0.0:
		_think = 0.25 + rng.randf() * 0.15
		_decide()
	if _recover > 0.0:
		_recover -= delta
		_moving = false
	elif _windup > 0.0:
		_windup -= delta
		_moving = false
		# it keeps turning to you for the first part of the tell, then commits: step aside
		if is_instance_valid(grudge) and _windup > windup_time * 0.4:
			_face(grudge.global_position, delta * 1.4)
		if _windup <= 0.0:
			_strike()
	elif state == S.HUNT and is_instance_valid(grudge) and _tactic_move(delta):
		pass
	elif _circling != 0.0 and state == S.HUNT and is_instance_valid(grudge):
		_circle(delta)
	else:
		_follow_path(delta)
	_animate(delta)
	_update_glint(delta)
	_update_daze_stars(delta)


func _decide() -> void:
	match state:
		S.SLEEP:
			if _said_cd <= 0.0 and rng.randf() < 0.08:
				say(&"sleep", 1.6)
		S.IDLE, S.WANDER:
			var foe := _spot_foe()
			if foe:
				_set_grudge(foe)
				return
			if _path_i >= _path.size() and rng.randf() < 0.3:
				var r: Dictionary = world.map.room_at(home)
				var target: Vector2i = home
				if not r.is_empty():
					target = r.cells[rng.randi() % r.cells.size()]
				else:
					target = home + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3))
				go_to(target)
			idle_chatter()
		S.HUNT:
			if not is_instance_valid(grudge) or (grudge is Creature and not (grudge as Creature).alive()):
				grudge = null
				state = S.IDLE
				return
			if hp < max_hp * flee_below():
				state = S.FLEE
				say(&"scared")
				return
			var d := _flat_dist(grudge.global_position)
			_circling = 0.0
			if d <= reach and _attack_cd <= 0.0 and _recover <= 0.0 and _take_turn():
				_windup = windup_time / statuses.mod(&"attack_speed")
				_attack_cd = _windup + recover_time + 0.5 + rng.randf() * 0.5
				_moving = false
				_show_alert(true)
				anim_attack()
				return
			# waiting for a turn: hover a few steps off and circle, rather than queueing up
			if d < reach + 3.2 and attackers.size() >= MAX_ATTACKERS and not attackers.has(self):
				_circling = 1.0 if rng.randf() < 0.5 else -1.0
				_think = 0.5 + rng.randf() * 0.4
				return
			if d > sight * 1.8:
				grudge = null
				state = S.PATROL if not patrol_loop.is_empty() else S.IDLE
				return
			go_to(world.map.cell_of(grudge.global_position))
		S.FLEE:
			if is_instance_valid(grudge):
				var away := (global_position - grudge.global_position)
				away.y = 0
				var target: Vector2i = world.map.cell_of(global_position + away.normalized() * 6.0)
				if world.map.walkable(target):
					go_to(target)
				else:
					go_to(home + Vector2i(rng.randi_range(-5, 5), rng.randi_range(-5, 5)))
			if hp > max_hp * 0.6 or rng.randf() < 0.03:
				state = S.HUNT if grudge else (S.PATROL if not patrol_loop.is_empty() else S.IDLE)
		S.PANIC:
			var c := cell()
			# run for water if any is close, otherwise anywhere
			var best := Vector2i(-1, -1)
			for y in range(-5, 6):
				for x in range(-5, 6):
					var n := c + Vector2i(x, y)
					if world.map.at(n) == DungeonMap.T.WATER and (best.x < 0 or (n - c).length_squared() < (best - c).length_squared()):
						best = n
			go_to(best if best.x >= 0 else c + Vector2i(rng.randi_range(-4, 4), rng.randi_range(-4, 4)))
			if _said_cd <= 0.0:
				say(&"fire", 1.2)
		S.CAPTIVE:
			pass
		S.PATROL:
			var foe_p := _spot_foe()
			if foe_p:
				_set_grudge(foe_p)
				return
			if not patrol_loop.is_empty():
				var wp: Vector2i = patrol_loop[_patrol_i]
				if _path.is_empty() or _path_i >= _path.size() or cell().distance_to(wp) <= 2.2:
					if cell().distance_to(wp) <= 2.2 or _path_i >= _path.size():
						_patrol_i = (_patrol_i + 1) % patrol_loop.size()
					go_to(patrol_loop[_patrol_i])
		S.FOLLOW:
			var p: Node3D = world.player
			if ally_cmd != &"wait" and p and is_instance_valid(p) and _flat_dist(p.global_position) > 2.8:
				go_to(world.map.cell_of(p.global_position))
			var foe2 := _spot_foe()
			if foe2:
				_set_grudge(foe2)


func adjust_loyalty(delta: int) -> void:
	if faction != &"player":
		return
	loyalty = clampi(loyalty + delta, 0, 100)
	if loyalty >= 100 and not statuses.has(&"strong"):
		statuses.add(&"strong", 999999.0, 1, self)
	elif loyalty <= 0:
		faction = &"goblin"
		hostile_to = {&"player": true, &"beast": true}
		state = S.WANDER
		say(&"angry", 1.8)


## Below this share of health, run away. Goblins are cowards; ogres are not.
func flee_below() -> float:
	return 0.25


func idle_chatter() -> void:
	pass


func _spot_foe() -> Node3D:
	var best: Node3D = null
	var best_d := sight
	var p: Node3D = world.player
	if hostile_to.has(&"player") and world.player_alive() and _sees(p):
		best_d = _flat_dist(p.global_position)
		best = p
	for c: Creature in world.creatures:
		if c == self or not c.alive():
			continue
		if hostile_to.has(c.faction) or hostile_to.has(c):
			var d := _flat_dist(c.global_position)
			if d < best_d and _sees(c):
				best_d = d
				best = c
	return best


func _sees(n: Node3D) -> bool:
	var eff_sight := sight
	if n.get(&"statuses") != null and n.statuses.has(&"invisible") and not n.get_meta(&"revealed_outline", false):
		return false
	if n.has_method(&"has_charm") and n.has_charm(&"stealth"):
		eff_sight *= maxf(0.35, 1.0 - 0.25 * float(n.charm_power(&"stealth")))
	var nc_cell: Vector2i = world.map.cell_of(n.global_position)
	if world.map.at(nc_cell) == DungeonMap.T.GRASS and state != S.HUNT:
		eff_sight = minf(eff_sight, 4.0)
	if _flat_dist(n.global_position) > eff_sight:
		return false
	return world.line_of_sight(cell(), nc_cell)


func _set_grudge(n: Node3D) -> void:
	var fresh := grudge != n
	grudge = n
	if state in [S.SLEEP, S.IDLE, S.WANDER, S.FOLLOW, S.PATROL]:
		state = S.HUNT
	if fresh and _said_cd <= 0.0:
		say(&"angry")


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


# --- moving -------------------------------------------------------------------------------

func go_to(target: Vector2i) -> void:
	var astar: AStarGrid2D = world.astar
	var from := cell()
	if not astar.is_in_boundsv(target) or astar.is_point_solid(target) or not astar.is_in_boundsv(from):
		return
	_path = astar.get_point_path(from, target, true)
	_path_i = 1


func _follow_path(delta: float) -> void:
	_moving = false
	if _path_i >= _path.size():
		return
	var p := _path[_path_i]
	var target := Vector3(p.x + DungeonMap.CELL * 0.5, 0.0, p.y + DungeonMap.CELL * 0.5)
	# when hunting, the last step goes to the target itself, not its cell's centre
	if state == S.HUNT and _path_i == _path.size() - 1 and is_instance_valid(grudge):
		target = grudge.global_position
		target.y = 0.0
		if _flat_dist(target) < reach * 0.8:
			_face(target, delta)
			return
	var to := target - global_position
	to.y = 0.0
	var d := to.length()
	var spd := speed * (1.6 if state in [S.PANIC, S.FLEE] else 1.0) * statuses.mod(&"speed")
	if d < 0.12:
		_path_i += 1
		return
	var step := minf(d, spd * delta)
	global_position += to / d * step
	global_position.y = _ground_y()
	_face(target, delta)
	_moving = true
	_walk_phase += delta * spd * 3.2


func _ground_y() -> float:
	return maxf(world.map.height_at(global_position), DungeonMap.WATER_Y - 0.1)


func _face(target: Vector3, delta: float) -> void:
	var to := target - global_position
	if Vector2(to.x, to.z).length() < 0.01:
		return
	var want := atan2(-to.x, -to.z)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 10.0))


# --- fighting -------------------------------------------------------------------------------

func _take_turn() -> bool:
	attackers = attackers.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.alive())
	if attackers.has(self):
		return true
	if attackers.size() < MAX_ATTACKERS:
		attackers.append(self)
		return true
	return false


func _release_turn() -> void:
	attackers.erase(self)


func _show_alert(yes: bool) -> void:
	if yes and _windup > 0.0:
		_pick_tell()
	if yes and _alert == null:
		_alert = Label3D.new()
		_alert.text = "!"
		_alert.font = GameTheme.TITLE
		_alert.font_size = 120
		_alert.pixel_size = 0.008
		Look.lettering(_alert)
		_alert.outline_size = 24
		_alert.modulate = Color(1.0, 0.25, 0.15)
		_alert.outline_modulate = Color(0.1, 0.0, 0.0)
		_alert.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_alert.no_depth_test = true
		_alert.position = Vector3(0, head_height + 0.7, 0)
		add_child(_alert)
	if _alert:
		_alert.visible = yes


## True while winding up a parryable attack (red tells are unblockable).
func can_parry() -> bool:
	return _windup > 0.0 and tell_kind != &"red"


func _pick_tell() -> void:
	if Run.depth > 1 and _is_heavy() and rng.randf() < 0.3:
		tell_kind = &"red"
	elif rng.randf() < 0.25:
		tell_kind = &"yellow"
	else:
		tell_kind = &"white"


func _cancel_windup() -> void:
	_windup = 0.0
	_show_alert(false)
	_release_turn()
	if _glint:
		_glint.visible = false


func _update_glint(_delta: float) -> void:
	var active := _windup > 0.0 and state != S.DEAD
	if not active:
		if _glint:
			_glint.visible = false
		return
	if _glint == null:
		_glint = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.42, 0.42)
		_glint.mesh = q
		_glint_mat = StandardMaterial3D.new()
		_glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glint_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_glint_mat.no_depth_test = true
		_glint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glint_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_glint_mat.emission_enabled = true
		_glint_mat.emission_energy_multiplier = 2.6
		_glint_mat.albedo_texture = _glint_star_tex()
		_glint.material_override = _glint_mat
		add_child(_glint)
	var col: Color = TELL_COLORS.get(tell_kind, TELL_COLORS[&"white"])
	_glint_mat.albedo_color = col
	_glint_mat.emission = col
	_glint.position = Vector3(0.24, head_height * 0.9, -0.35)
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.025) * 0.22
	_glint.scale = Vector3.ONE * pulse
	_glint.visible = true


func _glint_star_tex() -> ImageTexture:
	const N := 32
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var mid := (N - 1) * 0.5
	for y in N:
		for x in N:
			var dx := absf(float(x) - mid) / mid
			var dy := absf(float(y) - mid) / mid
			var core := maxf(0.0, 1.0 - Vector2(dx, dy).length() * 2.2)
			var rays := maxf(maxf(0.0, 1.0 - dx * 5.0) * maxf(0.0, 1.0 - dy * 1.15), maxf(0.0, 1.0 - dy * 5.0) * maxf(0.0, 1.0 - dx * 1.15))
			var a := clampf(core + rays * 0.85, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _update_daze_stars(delta: float) -> void:
	var active := state != S.DEAD and (statuses.has(&"dazed") or _dazed_t > 0.0)
	if not active:
		if _daze_stars:
			_daze_stars.visible = false
		return
	if _daze_stars == null:
		_daze_stars = Node3D.new()
		add_child(_daze_stars)
		for i in 3:
			var a := TAU * i / 3.0
			Look.part(
				_daze_stars,
				Look.cone(0.055, 0.13),
				Color(1.0, 0.88, 0.2),
				Vector3(cos(a) * 0.28, 0.0, sin(a) * 0.28),
				Vector3(0.0, 0.0, 0.25),
				2.5
			)
	_daze_stars.position = Vector3(0.0, head_height + 0.35, 0.0)
	_daze_stars.rotation.y += delta * 5.0
	_daze_stars.visible = true


## Sidestep round the target at walking pace, always facing it.
## A kind with its own way of fighting (circling packs, swooping bats) moves here while it
## hunts. Returns false to walk the path in the ordinary way.
func _tactic_move(_delta: float) -> bool:
	return false


func _circle(delta: float) -> void:
	var to := grudge.global_position - global_position
	to.y = 0.0
	var d := to.length()
	if d < 0.1:
		return
	var tangent := Vector3(-to.z, 0.0, to.x).normalized() * _circling
	var want := tangent * 0.8 + (to / d) * clampf(d - (reach + 1.6), -0.5, 0.5)
	var step := global_position + want.normalized() * speed * statuses.mod(&"speed") * 0.7 * delta
	if world.map.walkable(world.map.cell_of(step)):
		global_position = step
		global_position.y = _ground_y()
		_moving = true
		_walk_phase += delta * speed * 2.2
	else:
		_circling = -_circling
	_face(grudge.global_position, delta)


func _strike() -> void:
	_show_alert(false)
	_recover = recover_time
	if not is_instance_valid(grudge):
		_release_turn()
		return
	_lunge_forward()
	var gap := _flat_dist(grudge.global_position)
	if gap <= reach + 2.6 and grudge.has_method(&"is_dodging") and grudge.is_dodging():
		# it would have landed, had they stayed: the roll earns them the opening
		_release_turn()
		Sfx.at(&"jump", global_position, -4.0, 0.7)
		if grudge.has_method(&"dodged"):
			grudge.dodged(self)
		return
	if gap > reach + 0.4:
		_release_turn()
		Sfx.at(&"jump", global_position, -8.0, 0.6)
		return
	var dir := (grudge.global_position - global_position)
	dir.y = 0
	_release_turn()
	if grudge.has_method(&"take_hit"):
		grudge.take_hit(damage * statuses.mod(&"dmg_out"), self, dir.normalized() * 3.0)


## A short step into the blow, so it reads as a lunge. Subclasses may override.
func _lunge_forward() -> void:
	var fwd := -global_basis.z
	fwd.y = 0.0
	var step := global_position + fwd.normalized() * 0.5
	if world.map.walkable(world.map.cell_of(step)):
		global_position = step


## Hit by something. `push` shoves (and, if strong, sends them flying).
func take_hit(amount: float, from: Node3D, push := Vector3.ZERO, kind := &"blunt", poise_dmg := -1.0, zone := &"body", props: Array = []) -> void:
	if state == S.DEAD:
		return
	if faction == &"player" and world and from == world.player:
		adjust_loyalty(-20)
	if poise_dmg < 0.0:
		poise_dmg = amount * 1.3
	if from != null and is_instance_valid(from) and from != self:
		var dir_to_from := from.global_position - global_position
		if dir_to_from.length_squared() > 0.0001 and (-global_basis.z).dot(dir_to_from.normalized()) < -0.5:
			amount *= 1.5
			poise_dmg *= 2.0
	if zone == &"head":
		amount *= 1.4
		poise_dmg *= 1.5
	elif zone == &"legs":
		amount *= 0.8
	# caught mid-swing, or just after one: a clean opening
	var opening := _recover > 0.0
	if opening:
		amount *= 1.5
	if _has_prop(props, &"finisher"):
		amount *= 3.0
	elif state == S.DOWN:
		amount *= 2.0
	amount = statuses.filter_damage(amount, kind)
	_last_kind = kind
	hp -= amount
	Bus.creature_hit.emit(self, from, amount, kind, zone)
	if from and from != self:
		remember(from)
	if hp <= 0.0:
		die(from)
		return
	_wound_t = 0.25
	var heavy := _is_heavy()
	if _windup <= 0.0 and _recover <= 0.0:
		anim_hit()
	if _windup > 0.0 and _stagger_cd <= 0.0 and amount >= max_hp * stagger_at:
		_stagger_cd = 3.2
		_interrupt(0.35 if amount < max_hp * 0.7 else 0.55)
	_poise_delay = 0.55
	var active_swing := _windup > 0.0 and not _has_prop(props, &"riposte") and not _has_prop(props, &"finisher")
	if active_swing:
		poise_dmg *= 0.30 if heavy else 0.45
	poise -= poise_dmg
	var knocked_down := false
	if poise <= 0.0:
		if _stagger_cd > 0.0:
			poise = poise_max
		elif _has_prop(props, &"trip") or _has_prop(props, &"ground") or (zone == &"legs" and _has_prop(props, &"heavy")) or (_has_prop(props, &"heavy") and not active_swing):
			_knockdown()
			knocked_down = true
		elif state not in [S.DOWN, S.STUNNED] and not statuses.has(&"dazed"):
			if zone == &"head":
				_daze(1.1)
			else:
				_stagger_break(from, push)
	var launch_thresh := 12.5 if heavy else 8.5
	if push.length() > launch_thresh:
		launch(push)
	elif push.length() > 0.0 and not knocked_down:
		global_position += Vector3(push.x, 0, push.z) * 0.08
		_unstick()
	if not _disarmed and (_has_prop(props, &"disarm") or (_has_prop(props, &"riposte") and rng.randf() < 0.35)):
		_disarm()
	if faction != &"player" and state != S.SURRENDER and state != S.FLYING and flee_below() > 0.0 and hp > 0.0 and hp < max_hp * 0.2 and rng.randf() < 0.35 and not statuses.flag(&"berserk"):
		if not _has_nearby_ally(8.0):
			_surrender()
	if state == S.SLEEP:
		state = S.HUNT


func _has_prop(props: Array, tag: StringName) -> bool:
	return tag in props or String(tag) in props


func _is_heavy() -> bool:
	var def: Variant = get(&"_def")
	return (def is Dictionary and bool(def.get("heavy", false))) or max_hp >= 30.0


func _knockdown() -> void:
	_cancel_windup()
	_moving = false
	scale = Vector3.ONE
	rotation.x = 0.0
	remove_from_group(&"interact")
	state = S.DOWN
	_down_t = 1.35
	poise = poise_max
	_stagger_cd = 4.2
	Sfx.at(&"land", global_position, -2.0, 0.8)


func _daze(secs: float) -> void:
	_cancel_windup()
	_moving = false
	poise = poise_max
	_stagger_cd = 4.0
	_dazed_t = secs
	statuses.add(&"dazed", secs)


func _stagger_break(from: Node3D, push: Vector3) -> void:
	poise = poise_max
	_stagger_cd = 4.0
	_interrupt(0.45)
	var back := Vector3.ZERO
	if push.length_squared() > 0.001:
		back = Vector3(push.x, 0.0, push.z).normalized()
	elif from != null and is_instance_valid(from):
		back = Vector3(global_position.x - from.global_position.x, 0.0, global_position.z - from.global_position.z).normalized()
	if back != Vector3.ZERO and world:
		var step := global_position + back * 0.6
		if world.map.walkable(world.map.cell_of(step)):
			global_position = step
			global_position.y = _ground_y()


func _disarm() -> void:
	if _disarmed:
		return
	var dropped_any := false
	var item_node: Variant = get(&"held")
	if item_node is Node3D and is_instance_valid(item_node):
		set(&"held", null)
		_drop_as_pickup(item_node as Node3D)
		dropped_any = true
	elif has_method(&"drop"):
		var hr: Variant = get(&"held_r")
		if hr is Node3D and is_instance_valid(hr):
			call(&"drop", true)
			dropped_any = true
	if dropped_any:
		_disarmed = true
		damage *= 0.5
		say(&"kicked", 1.4)


func _drop_as_pickup(item: Node3D) -> void:
	if world == null:
		return
	var at := item.global_position if item.is_inside_tree() else (global_position + Vector3.UP * head_height * 0.5)
	if item.get_parent():
		item.get_parent().remove_child(item)
	if world.has_method(&"dropped"):
		world.add_child(item)
		item.global_position = at
		world.dropped(item, self)
	else:
		var p := Pickup.wrap(world, item)
		world.add_child(p)
		p.throw_from(at, Vector3(rng.randf_range(-1.5, 1.5), 2.5, rng.randf_range(-1.5, 1.5)), self)


func _has_nearby_ally(radius: float) -> bool:
	if world == null or world.get(&"creatures") == null:
		return false
	for c: Creature in world.creatures:
		if c != self and c.alive() and c.state != S.SURRENDER and c.faction == faction and _flat_dist(c.global_position) <= radius:
			return true
	return false


func _surrender() -> void:
	if state == S.DEAD or state == S.SURRENDER:
		return
	_cancel_windup()
	_moving = false
	_path = PackedVector2Array()
	_path_i = 0
	state = S.SURRENDER
	_surrendered = true
	_disarm()
	add_to_group(&"interact")
	say(&"scared", 2.4)


func prompt(_by: Node3D) -> String:
	if state == S.SURRENDER:
		return "[E] Spare %s (Befriend)" % display_name
	return ""


func interact(by: Node3D) -> void:
	if state == S.SURRENDER:
		spare(by)


func spare(by: Node3D) -> void:
	if state != S.SURRENDER:
		return
	remove_from_group(&"interact")
	scale = Vector3.ONE
	rotation.x = 0.0
	grudge = null
	_think = 0.2
	if world and by == world.player:
		faction = &"player"
		hostile_to = {&"goblin": true, &"beast": true, &"undead": true, &"construct": true, &"drowned": true}
		ally_cmd = &"follow"
		loyalty = maxi(loyalty, 70)
		state = S.FOLLOW
		statuses.remove(&"afraid")
		statuses.remove(&"discordant")
		heal(max_hp * 0.25)
		if world.player and world.player.has_signal(&"said"):
			world.player.said.emit("%s became your friend!" % display_name)
	else:
		if by is Creature:
			hostile_to.erase(by)
		state = S.FLEE
		if is_instance_valid(by) and world:
			var away := global_position - by.global_position
			away.y = 0.0
			if away.length_squared() > 0.001:
				var target: Vector2i = world.map.cell_of(global_position + away.normalized() * 6.0)
				if world.map.walkable(target):
					go_to(target)
	say(&"hero", 1.8)


## Damage with no blow behind it (burning, poison, steam): no flinch, no grudge.
func hurt(amount: float, kind: StringName, source: Node3D = null) -> void:
	if state == S.DEAD:
		return
	_last_kind = kind
	hp -= statuses.filter_damage(amount, kind)
	if hp <= 0.0:
		die(source)


func heal(amount: float) -> void:
	if state != S.DEAD:
		hp = minf(max_hp, hp + amount)


## Thrown or dragged by a force.
func shove(v: Vector3) -> void:
	if v.length() > 6.0:
		launch(v)
	else:
		global_position += Vector3(v.x, 0, v.z) * 0.08
		_unstick()


func forget_path() -> void:
	_path = PackedVector2Array()
	_path_i = 0


## Knocked off balance for a moment, whatever it was doing.
func stagger(seconds: float) -> void:
	if state == S.DEAD or state == S.FLYING:
		return
	_interrupt(seconds)


## Breaks an attack in progress: it flinches, loses its turn, and has to start over.
func _interrupt(seconds: float) -> void:
	_windup = 0.0
	_show_alert(false)
	_release_turn()
	state = S.STUNNED
	_stun = seconds
	_attack_cd = 0.4
	Sfx.at(&"stone", global_position, -2.0, 1.2)


## Someone wronged us. People with grudges against the player tell their friends.
func remember(from: Node3D) -> void:
	if from == world.player:
		hostile_to[&"player"] = true
		_set_grudge(from)
	elif from is Creature:
		var other := from as Creature
		# A clipped packmate is not a new enemy. A different kind still answers a blow.
		if faction != &"" and other.faction == faction:
			return
		hostile_to[from] = true
		_set_grudge(from)


func launch(v: Vector3) -> void:
	_cancel_windup()
	remove_from_group(&"interact")
	scale = Vector3.ONE
	rotation.z = 0.0
	_fly_hits.clear()
	velocity = v
	velocity.y = maxf(velocity.y, 3.5)
	state = S.FLYING
	_path = PackedVector2Array()


func _fly(delta: float) -> void:
	velocity.y -= 18.0 * delta
	var next := global_position + velocity * delta
	var nc: Vector2i = world.map.cell_of(next)
	if not world.map.walkable(nc):
		# bonk: bounce off the wall and hurt a bit
		var c := cell()
		if nc.x != c.x:
			velocity.x = -velocity.x * 0.45
		if nc.y != c.y:
			velocity.z = -velocity.z * 0.45
		if velocity.length() > 5.0:
			hurt(maxf(2.0, velocity.length() * 0.45), &"blunt", null)
			world.bonk(global_position, self)
		next = global_position + velocity * delta
		if not world.map.walkable(world.map.cell_of(next)):
			next = global_position
	var roof: float = world.map.ceil_at(next) - 0.35
	if next.y > roof and velocity.y > 0.0:
		next.y = roof
		velocity.y = -velocity.y * 0.35
	if world and world.get(&"creatures") != null:
		for c: Creature in world.creatures:
			if c == self or not c.alive() or _fly_hits.has(c.get_instance_id()):
				continue
			var d_hit := minf(next.distance_to(c.global_position), next.distance_to(c.global_position + Vector3.UP * c.head_height * 0.5))
			if d_hit < 1.0:
				_fly_hits[c.get_instance_id()] = true
				c._fly_hits[get_instance_id()] = true
				var impact := maxf(2.0, velocity.length() * 0.4)
				var knock := Vector3(velocity.x, 0.0, velocity.z) * 0.5 + Vector3.UP * 2.0
				var props: Array = [&"trip"] if (_is_heavy() and not c._is_heavy()) else []
				c.take_hit(impact, self, knock, &"blunt", impact * 2.0, &"body", props)
				hurt(impact, &"blunt", c)
				velocity = Vector3(-velocity.x * 0.4, velocity.y * 0.5, -velocity.z * 0.4)
				if hp <= 0.0:
					return
	if world and world.is_inside_tree():
		for b: Breakable in world.get_tree().get_nodes_in_group(&"breakables"):
			if not is_instance_valid(b) or _fly_hits.has(b.get_instance_id()):
				continue
			var d_b := minf(next.distance_to(b.global_position), next.distance_to(b.global_position + Vector3.UP * b.size.y * 0.5))
			if d_b < 1.0:
				_fly_hits[b.get_instance_id()] = true
				b.take_hit(velocity.length() * 0.8, self, velocity)
				hurt(maxf(1.5, velocity.length() * 0.25), &"blunt", null)
				velocity *= 0.6
	if velocity.length() > 4.0 and world.view and world.view.sharp_at(next + Vector3.UP * 0.5) and not _fly_hits.has(&"sharp"):
		# knocked onto a point
		_fly_hits[&"sharp"] = true
		hurt(maxf(3.0, velocity.length() * 0.6), &"pierce", null)
		velocity *= 0.3
		if hp <= 0.0:
			return
	global_position = next
	rotation.x = lerpf(rotation.x, -0.9, delta * 6.0)
	if global_position.y <= _ground_y() and velocity.y < 0.0:
		global_position.y = _ground_y()
		if velocity.length() > 7.0:
			velocity = Vector3(velocity.x * 0.4, -velocity.y * 0.3, velocity.z * 0.4)
			return
		velocity = Vector3.ZERO
		rotation.x = 0.0
		if hp <= 0.0:
			die(null)
			return
		state = S.PANIC if statuses.has(&"burning") else S.STUNNED
		_stun = 0.9
		if _said_cd <= 0.0:
			say(&"kicked", 1.6)


## Nudges back onto the nearest open cell if a shove pushed it into rock.
func _unstick() -> void:
	if world.map.walkable(cell()):
		return
	global_position = world.map.world_of(home)


func die(by: Node3D) -> void:
	state = S.DEAD
	_show_held()                  # a body that dies frozen still falls down
	remove_from_group(&"interact")
	scale = Vector3.ONE
	rotation.x = 0.0
	rotation.z = 0.0
	_cancel_windup()
	_dazed_t = 0.0
	if _daze_stars:
		_daze_stars.visible = false
	statuses.clear()
	Run.kills += 1
	anim_die()
	died.emit(self)
	Bus.creature_died.emit(self, by, _last_kind)


# --- statuses ------------------------------------------------------------------------------

func set_burning(yes: bool) -> void:
	if yes:
		statuses.add(&"burning")
	else:
		statuses.remove(&"burning")


## Ice, stone and paralysis stop a body dead: not a twitch. Ice turns it blue.
func _show_held() -> void:
	var alive := state != S.DEAD
	var model := get(&"_model") as CreatureModel
	if model:
		model.hold(alive and statuses.stiff())
	Look.chill(self, alive and statuses.has(&"frozen"))


func status_started(id: StringName) -> void:
	_show_held()
	if id == &"burning" and state != S.DEAD:
		if state != S.FLYING:
			state = S.PANIC
			_think = 0.0
		_show_fire(true)


func status_ended(id: StringName) -> void:
	_show_held()
	if id == &"dazed":
		_dazed_t = 0.0
		if poise <= 0.0:
			poise = poise_max
		if _daze_stars:
			_daze_stars.visible = false
		return
	if id != &"burning":
		return
	_show_fire(false)
	if state == S.PANIC:
		state = S.HUNT if grudge else S.IDLE
		if world and world.map.at(cell()) == DungeonMap.T.WATER:
			say(&"hero", 1.4)


var _fire_fx: Node3D


func _show_fire(yes: bool) -> void:
	if yes and _fire_fx == null:
		_fire_fx = Look.ablaze(head_height, hit_radius)
		add_child(_fire_fx)
	elif not yes and _fire_fx:
		_fire_fx.queue_free()
		_fire_fx = null


## Heard a noise at `at`. Sleepers wake; the curious come and look.
func hear(at: Vector3, loudness: float) -> void:
	if state == S.DEAD:
		return
	var d := _flat_dist(at)
	if d > loudness:
		return
	if state == S.SLEEP:
		state = S.IDLE
		say(&"angry", 1.4)
	if state in [S.IDLE, S.WANDER]:
		go_to(world.map.cell_of(at))


func say(topic: StringName, seconds := 2.4) -> void:
	_said_cd = seconds + 1.5
	Babble.say(self, topic, seconds)


# --- body hooks (subclasses) ---------------------------------------------------------------

func _animate(_delta: float) -> void:
	pass

func anim_attack() -> void:
	pass

func anim_hit() -> void:
	pass

func anim_die() -> void:
	var tw := create_tween()
	tw.tween_property(self, ^"rotation:z", PI / 2, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, ^"position:y", position.y + 0.15, 0.4)
