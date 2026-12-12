class_name PlayerBody
extends Node3D
## Your own body in third person: a clothed rider body (people/) with the helmet that never
## comes off, the armour you are wearing laid over it piece by piece, and the movement: it turns
## to where you run, squares up to what you fight, rolls, jumps and lands.

const ANIMS := "res://creatures/anims/rider.res"
const SCALE := 1.08
## armour id -> [shoulders, waist, arms, feet, helmet, cloth dye]. There is always a helmet.
const WEAR := {
	&"rags": [&"", &"", &"", &"", &"hat_visorhelm", Color("8c4a36")],
	&"leather": [&"", &"gear_belt_m", &"gear_bracer_m", &"", &"hat_visorhelm", Color("6b4a2c")],
	&"scale": [&"", &"gear_tassets_m", &"gear_bracer_m", &"gear_boot_m", &"hat_barbute", Color("3d6a4c")],
	&"mail": [&"gear_mantle_m", &"gear_belt_m", &"gear_bracer_m", &"gear_boot_m", &"hat_barbute", Color("2f5f6e")],
	&"banded": [&"gear_plates_m", &"gear_belt_m", &"gear_vambrace_m", &"gear_boot_m", &"hat_eaglehelm", Color("7a2e28")],
	&"splint": [&"gear_plates_m", &"gear_tassets_m", &"gear_vambrace_m", &"gear_greave_m", &"hat_eaglehelm", Color("46446e")],
	&"plate": [&"gear_plates_m", &"gear_tassets_m", &"gear_vambrace_m", &"gear_greave_m", &"hat_greathelm", Color("8a6a26")],
}
## the strafing clips, by which way they travel (degrees, + is your left)
const RUNS := [[0.0, &"run"], [45.0, &"run_fl"], [-45.0, &"run_fr"], [135.0, &"run_bl"],
	[-135.0, &"run_br"], [180.0, &"walk_back"]]
const BLEND := 0.2
const RUN_SPEED := 4.6       ## ground speed the run clips look right at
## A plain jump goes up at 4.6 and is over in under a second. Flailing and a heavy landing are
## for being thrown or dropping further than that.
const FALLING := -6.5
const LONG_AIR := 1.15
const WALK_SPEED := 2.0

var avatar: RiderAvatar
var anims: AnimationPlayer
var armour := &""
var clip := &""
var held := false            ## stiff: frozen, paralysed or stone
var _skel: Skeleton3D
var _sockets := {}
var _yaw := 0.0              ## which way the body faces, in the world
var _strike_t := 0.0           ## left of the blow being thrown
var _busy := 0.0             ## a one-shot is showing: walking does not interrupt it
var _air := 0.0
var _started := false
var _lean := 0.0


static func make() -> PlayerBody:
	if not ResourceLoader.exists(ANIMS) or RiderCatalog.find(&"jockey_m") == null:
		return null
	var b := PlayerBody.new()
	b.name = "PlayerBody"
	b.dress(&"rags")
	return b


static var _calmed: AnimationLibrary
var _dropped := 0.0    ## fastest downward speed since leaving the floor


## The idle clip as captured keeps peering about (the head swings 56 degrees). Standing still
## should read as standing still: every track of it is drawn most of the way back to its first
## pose, which leaves the breathing and the small shifts of weight.
static func _calm(lib: AnimationLibrary) -> AnimationLibrary:
	if _calmed:
		return _calmed
	_calmed = lib.duplicate()
	var idle: Animation = lib.get_animation(&"idle").duplicate(true)
	for t in idle.get_track_count():
		var keys := idle.track_get_key_count(t)
		if keys < 2:
			continue
		var first: Variant = idle.track_get_key_value(t, 0)
		var head := str(idle.track_get_path(t)).ends_with("Head") or str(idle.track_get_path(t)).ends_with("Neck")
		var keep := 0.1 if head else 0.25
		for k in range(1, keys):
			var v: Variant = idle.track_get_key_value(t, k)
			if v is Quaternion:
				idle.track_set_key_value(t, k, (first as Quaternion).slerp(v, keep))
			elif v is Vector3:
				idle.track_set_key_value(t, k, (first as Vector3).lerp(v, keep))
	_calmed.remove_animation(&"idle")
	_calmed.add_animation(&"idle", idle)
	return _calmed


## Puts on the look of a piece of armour. Sockets are remade: hang held things again after.
func dress(armour_id: StringName) -> void:
	armour = armour_id
	var w: Array = WEAR.get(armour_id, WEAR[&"rags"])
	var look := RiderLook.new()
	look.body = &"jockey_m"
	look.head = &"head_male_young"
	look.shoulders = w[0]
	look.waist = w[1]
	look.arms = w[2]
	look.feet = w[3]
	look.headgear = w[4]
	look.cloth_color = w[5]
	if avatar:
		remove_child(avatar)
		avatar.queue_free()
	avatar = RiderAvatar.new()
	add_child(avatar)
	avatar.wear(look)
	avatar.scale = Vector3.ONE * SCALE
	_skel = avatar.find_children("*", "Skeleton3D", true, false)[0]
	anims = avatar.find_children("*", "AnimationPlayer", true, false)[0]
	anims.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var lib := _calm(load(ANIMS))
	anims.add_animation_library(&"m", lib)
	# the same clips under a second name, so a clip can cross-fade into itself
	var again := AnimationLibrary.new()
	for c in lib.get_animation_list():
		again.add_animation(c, lib.get_animation(c))
	anims.add_animation_library(&"again", again)
	for mi: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = Look.ink(0.009)
		mi.extra_cull_margin = 1.5
	_sockets.clear()
	clip = &""
	_play(&"idle", 1.0, 0.0)


## A node riding a hand or the head, with the model's own axes (+Y up, -Z ahead) at rest.
func socket(bone: StringName) -> Node3D:
	if _sockets.has(bone):
		return _sockets[bone]
	var on := BoneAttachment3D.new()
	_skel.add_child(on)
	on.bone_name = bone
	var i := _skel.find_bone(bone)
	var rest := _skel.get_bone_global_rest(i)
	var at := Node3D.new()
	on.add_child(at)
	var into := rest.basis.orthonormalized().inverse()
	var palm := Vector3.ZERO
	var parent := _skel.get_bone_parent(i)
	if parent >= 0 and String(bone).begins_with("Hand"):
		palm = (rest.origin - _skel.get_bone_global_rest(parent).origin).normalized() * 0.07
	at.transform = Transform3D(into, into * palm)
	_sockets[bone] = at
	return at


func hold(on: bool) -> void:
	if held == on:
		return
	held = on
	if on:
		anims.pause()
	else:
		anims.play()


## A move of its own (drinking, throwing, a kick): shows for `seconds`, then you are moving again.
func act(name_: StringName, seconds: float, speed := 1.0, from := 0.0) -> void:
	_restart(name_, speed, from)
	_busy = seconds


## A swing whose blow lands `seconds` from now.
func swing(name_: StringName, seconds: float, total: float) -> void:
	var a := anims.get_animation("m/%s" % name_)
	var hit_at: float = a.get_meta(&"hit_at", a.length * 0.4)
	var speed := clampf(hit_at / maxf(seconds, 0.05), 0.7, 2.6)
	_restart(name_, speed, maxf(0.0, hit_at - seconds * speed))
	_busy = maxf(total, seconds + 0.12)
	_strike_t = _busy


func _restart(name_: StringName, speed: float, from: float) -> void:
	if held:
		return
	var as_name := StringName("m/%s" % name_)
	if anims.assigned_animation == String(as_name):
		as_name = StringName("again/%s" % name_)
	anims.play(as_name, 0.12 * maxf(speed, 1.0))
	anims.speed_scale = speed
	if from > 0.0:
		anims.seek(from, true)
	clip = name_


func _play(name_: StringName, speed: float, blend := BLEND) -> void:
	if clip != name_ or not anims.is_playing():
		anims.play("m/%s" % name_, blend * maxf(speed, 1.0))
		clip = name_
	anims.speed_scale = speed


## Every frame. `s`: velocity (world), on_floor, aim_yaw, combat, guarding, roll_dir (zero when
## not rolling), dead.
func drive(delta: float, s: Dictionary) -> void:
	if held and not s.dead:
		global_rotation.y = _yaw      # nor does it turn when you look about
		return
	var aim: float = s.aim_yaw
	if not _started:
		_started = true
		_yaw = aim
	# `delta` is real time; the clips run on game time, which a hit freezes for a moment
	var played := delta * Engine.time_scale
	_busy = maxf(0.0, _busy - played)
	_strike_t = maxf(0.0, _strike_t - played)
	if s.dead:
		if clip != &"death":
			_restart(&"death", 1.0, 0.0)
		global_rotation.y = _yaw
		return
	var v: Vector3 = s.velocity
	var spd := Vector2(v.x, v.z).length()
	var move_yaw := atan2(-v.x, -v.z) if spd > 0.3 else _yaw
	var face := _yaw
	var turn_rate := 12.0
	var roll: Vector3 = s.roll_dir

	if roll != Vector3.ZERO:
		face = atan2(-roll.x, -roll.z)
		turn_rate = 30.0
		# a blow thrown out of a roll keeps its own swing
		if clip != &"roll" and _strike_t <= 0.0:
			act(&"roll", 0.45, 3.2, 0.3)
	elif not s.on_floor:
		_air += delta
		if s.combat:
			face = aim
		if _busy <= 0.0:
			if v.y > 0.5:
				if clip != &"jump":
					_restart(&"jump", 1.5, 0.45)
			elif v.y < FALLING or _air > LONG_AIR:
				_play(&"fall", 1.0, 0.25)
		_dropped = minf(_dropped, v.y)
	else:
		if _air > 0.2 and (_dropped < FALLING or _air > LONG_AIR) and _busy <= 0.0:
			act(&"land", 0.28 if spd > 1.0 else 0.5, 2.0, 1.25)
		_air = 0.0
		_dropped = 0.0
		if s.combat:
			# square up to the camera and strafe with the feet
			face = aim
			var want := &"combat_idle" if not s.guarding else &"guard"
			var pace := 1.0
			if spd > 0.5:
				var th := rad_to_deg(wrapf(move_yaw - aim, -PI, PI))
				var best: Array = RUNS[0]
				var off := 999.0
				for r: Array in RUNS:
					var d := wrapf(th - float(r[0]), -180.0, 180.0)
					if absf(d) < absf(off):
						off = d
						best = r
				want = best[1]
				# between two clips (a pure side step) the hips turn to make up the difference
				face = aim + deg_to_rad(clampf(off, -45.0, 45.0))
				pace = clampf(spd / (WALK_SPEED if want == &"walk_back" else RUN_SPEED), 0.55, 1.6)
			if _busy <= 0.0:
				_play(want, pace)
		elif spd > 0.3:
			face = move_yaw
			turn_rate = 10.0
			if _busy <= 0.0 or (clip == &"land" and spd > 2.0):
				_busy = 0.0
				if spd > 2.8:
					_play(&"run", clampf(spd / RUN_SPEED, 0.75, 1.6))
				else:
					_play(&"walk", clampf(spd / WALK_SPEED, 0.6, 1.5))
		else:
			# standing: leave the body where it is until the view swings well round it
			if absf(wrapf(aim - _yaw, -PI, PI)) > 1.75:
				face = aim
				turn_rate = 5.0
			if _busy <= 0.0:
				_play(&"idle", 1.0, 0.3)

	var before := _yaw
	_yaw = lerp_angle(_yaw, face, 1.0 - exp(-turn_rate * delta))
	global_rotation.y = _yaw
	# lean into the turn while running
	var turned := wrapf(_yaw - before, -PI, PI) / maxf(delta, 0.001)
	_lean = lerpf(_lean, clampf(turned * spd * 0.006, -0.14, 0.14), 1.0 - exp(-8.0 * delta))
	avatar.rotation.z = _lean
