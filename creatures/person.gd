class_name Person
extends Creature
## A person of the dungeon, built from beast-gen's riders (body, head, hair, helmet, gear,
## all randomised), holding things in their hands. Their role decides what they carry and
## how they behave:
##   drunk       mug in hand, wanders and sings, picks fights when kicked
##   farmer      chicken under the arm. Lose it and hear about it forever
##   torchbearer a lit torch: a real light that walks around (and into swamp gas)
##   merchant    sits on a pile of gold, will not forgive a thief
##   brawler     a club, and an opinion about goblins
## There is no walk clip, so they waddle: a bob and a sway over the standing pose.

const ROLES := [&"drunk", &"farmer", &"torchbearer", &"merchant", &"brawler"]

var role := &"drunk"
var avatar: RiderAvatar
var held_r: Node3D
var held_l: Node3D
var _hit_t := 0.0
var _swing_t := 0.0
var _fire_fx: Node3D
var _sing_cd := 0.0
var home_pos := Vector3.ZERO


func setup_person(w: Node, at: Vector2i, the_role: StringName, seed_value: int) -> void:
	setup(w, at)
	role = the_role
	faction = &"people"
	display_name = String(role)
	hostile_to = {&"goblin": true}
	rng.seed = seed_value
	var sex := RiderPart.Sex.MALE if rng.randf() < 0.55 else RiderPart.Sex.FEMALE
	voice_kind = "male" if sex == RiderPart.Sex.MALE else "female"
	if rng.randf() < 0.15:
		voice_kind = "elder"
	voice_pitch = rng.randf_range(0.9, 1.15)
	var look := RiderLook.random(rng, sex)
	# shenanigans need faces you can read: the bucket helm is rarer than a bare head
	avatar = RiderAvatar.new()
	add_child(avatar)
	avatar.wear(look)
	avatar.play(&"stand")
	body = avatar
	head_height = 1.75
	Look.outline(avatar, 0.01)
	match role:
		&"drunk":
			hp = 8.0; speed = 1.5
			held_r = Props.mug()
		&"farmer":
			hp = 8.0; speed = 2.0
			held_l = Props.chicken()
			held_l.rotation = Vector3(0, PI / 2, 0)
			held_l.position = Vector3(0.05, -0.1, 0.08)
		&"torchbearer":
			hp = 10.0; speed = 2.2
			held_r = Props.torch(true)
			for l: OmniLight3D in held_r.find_children("*", "OmniLight3D", true, false):
				l.set_meta(&"base", l.light_energy)
		&"merchant":
			hp = 60.0; speed = 1.6
			display_name = "Shopkeeper"
			held_r = Props.gold()
			hostile_to = {&"thief": true}
			home_pos = position
			add_to_group(&"interact")
			Look.part(self, Look.cyl(0.22, 0.25, 0.14, 8), Color("d9b53a"), Vector3(0, 1.92, 0))
		&"brawler":
			hp = 16.0; speed = 2.4; damage = 3.0
			held_r = Props.club()
	max_hp = hp
	_hold(held_r, "HandR")
	_hold(held_l, "HandL")


func _hold(item: Node3D, bone: String) -> void:
	if item == null:
		return
	var skels := avatar.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		add_child(item)
		item.position = Vector3(0.3, 1.0, -0.2)
		return
	var skel := skels[0] as Skeleton3D
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	skel.add_child(att)
	var grip := Node3D.new()
	# the item's own transform sits under a grip node tuned to the rider's hand
	grip.rotation = Vector3(deg_to_rad(-90), 0, 0) if item.name != "Chicken" else Vector3.ZERO
	grip.scale = Vector3.ONE / maxf(avatar.scale.x, 0.01)
	att.add_child(grip)
	grip.add_child(item)


## Lets go of what's in a hand: it drops to the floor, where anyone can take it.
func drop(which_right := true) -> Node3D:
	var item := held_r if which_right else held_l
	if item == null:
		return null
	var at := item.global_transform
	item.get_parent().remove_child(item)
	world.add_child(item)
	item.global_transform = at
	if which_right:
		held_r = null
	else:
		held_l = null
	world.dropped(item, self)
	return item


func idle_chatter() -> void:
	_sing_cd -= 0.3
	if _said_cd > 0.0:
		return
	var p: Node3D = world.player
	var near := _flat_dist(p.global_position) < 5.0
	match role:
		&"drunk":
			if _sing_cd <= 0.0 and rng.randf() < 0.15:
				_sing_cd = 6.0
				say(&"drunk")
				return
		&"farmer":
			if held_l == null and rng.randf() < 0.3:
				say(&"chicken")
				return
		&"merchant":
			if near and rng.randf() < 0.25:
				say(&"gold")
				return
	if near and rng.randf() < 0.12:
		say(&"greet" if not hostile_to.has(&"player") else &"angry")
	elif rng.randf() < 0.03:
		say(&"gossip")


func remember(from: Node3D) -> void:
	super.remember(from)
	# drop what you're holding when you get angry: the drunk throws his mug down, the
	# farmer's chicken bolts
	if from == world.player and role == &"farmer" and held_l and rng.randf() < 0.7:
		drop(false)


func _show_fire(yes: bool) -> void:
	if yes and _fire_fx == null:
		_fire_fx = Props.torch(false)
		_fire_fx.position = Vector3(0, 0.9, 0)
		_fire_fx.scale = Vector3.ONE * 2.5
		for m: MeshInstance3D in _fire_fx.find_children("*", "MeshInstance3D", true, false):
			if m.name != "Flame":
				m.visible = false
		add_child(_fire_fx)
		# a burning farmer lets go of the chicken
		if held_l:
			drop(false)
	elif not yes and _fire_fx:
		_fire_fx.queue_free()
		_fire_fx = null


func prompt(by: Node3D) -> String:
	var base := super.prompt(by)
	if not base.is_empty():
		return base
	return "[E] Shopkeeper\n25g names an item" if role == &"merchant" and alive() and not hostile_to.has(&"player") else ""


func interact(by: Node3D) -> void:
	if state == S.SURRENDER:
		super.interact(by)
		return
	var p := by as Player
	if p == null or role != &"merchant" or not alive() or hostile_to.has(&"player"):
		return
	for st: ItemStack in p.pack.stacks:
		var cat := StringName(st.def().get("cat", &""))
		if (cat in [&"potion", &"scroll", &"wand", &"charm"] and not Run.is_known(st.id)) or not st.known:
			if p.gold >= 25:
				p.gold -= 25
				st.known = true
				Run.identify_stack(st)
				p.pack.changed.emit()
				p.said.emit("Shopkeeper identifies: " + Run.display_name(st))
				Sfx.play(&"ui_pick")
				return
			p.said.emit("Shopkeeper: '25 gold to name an item.'")
			return
	p.said.emit("Shopkeeper: 'Best gear on floor %d!'" % Run.depth)


func anim_attack() -> void:
	_swing_t = 0.45
	avatar.play(&"bash", 0.08)


func anim_hit() -> void:
	_hit_t = 0.5
	avatar.play(&"hit", 0.05)
	if _said_cd <= 0.0:
		_said_cd = 1.0
		Babble.voice(voice_kind, "oof" if voice_kind != "elder" else "huh", global_position + Vector3.UP * 1.6, voice_pitch)


func anim_die() -> void:
	avatar.play(&"hit", 0.05)
	super.anim_die()
	if held_r:
		drop(true)
	if held_l:
		drop(false)


func _animate(delta: float) -> void:
	_hit_t -= delta
	_swing_t -= delta
	if state == S.DEAD or state == S.FLYING:
		return
	if role == &"merchant" and home_pos != Vector3.ZERO and not hostile_to.has(&"player"):
		if global_position.distance_to(home_pos) > 2.2 and state == S.IDLE:
			var back := (home_pos - global_position)
			back.y = 0.0
			if back.length() > 0.2:
				global_position += back.normalized() * speed * delta
	var busy := _hit_t > 0.0 or _swing_t > 0.0
	if not busy:
		var want := &"stand"
		if state == S.SLEEP:
			want = &"idle"
		elif role == &"drunk" and not _moving and rng.randf() < 0.002:
			want = &"cheer"
		if avatar._clip != want and (avatar._clip != &"cheer" or _moving):
			avatar.play(want, 0.25)
	# the waddle: a bounce and a side-to-side sway while walking
	var target_bob := 0.0
	var target_roll := 0.0
	if _moving:
		target_bob = absf(sin(_walk_phase)) * 0.09
		target_roll = sin(_walk_phase) * (0.16 if role == &"drunk" else 0.09)
	avatar.position.y = lerpf(avatar.position.y, target_bob, minf(1.0, delta * 14.0))
	avatar.rotation.z = lerpf(avatar.rotation.z, target_roll, minf(1.0, delta * 10.0))
	avatar.rotation.x = lerpf(avatar.rotation.x, -0.12 if (_moving and state in [S.PANIC, S.FLEE, S.HUNT]) else 0.0, minf(1.0, delta * 6.0))
	if role == &"drunk":
		avatar.rotation.z += sin(Time.get_ticks_msec() * 0.0017 + rng.seed) * 0.05 * delta * 10.0
