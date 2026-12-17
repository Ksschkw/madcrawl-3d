class_name Monster
extends Creature
## Monsters: data-driven stats, roles and Meshy models (CreatureModel) where available,
## falling back to primitives with googly eyes and ink.

var kind := &"goblin"
var _def: Dictionary = {}
var _parts: Node3D
var _shed := 0         ## how many times it has come apart
var _lift := 0.0       ## held off the floor by levitation
var _body_lift := 0.0  ## how far above its own feet a flier's body is drawn
var _trim: Node3D      ## stripes, combs and hats, carried on a borrowed body
var _guard_shield: Node3D  ## the shield brought round in front, for those that carry one
var _guard_up := 0.0       ## 0 at the side .. 1 squarely in front
var _pupils: Array[Node3D] = []
var _swing := 0.0
var _hurt := 0.0
var held: Node3D
var _size := 1.0
var disguised := false          ## a mimic is a chest until you get close
var _lid: Node3D
var _hidden: Array[Node3D] = []
var _wave := 0                  ## how many times the boss has called for help
var _pop_t := 0.0
var _model: CreatureModel       ## null: this one is still primitives
var _static_model: Node3D       ## a Meshy mesh with no rig, animated like the primitives were
var _floats: Array[Tween] = []     ## the idle drift of loose armour pieces
var _fought := 0.0                 ## seconds spent after someone, for those who lose their heads
var _asleep := false
var _swings := 0
var _breath := 0.0
var _awake_scale := Vector3.ZERO
var _buff_cd := 1.5
var _shot_cd := 0.0
var _oil_cd := 0.0
var _aura_cd := 0.0
var _nameplate: Label3D
var _examine_tag: Label3D
var _last_hit_kind: StringName = &"blunt"
var _last_hit_thrown := false
var _corpse_clue := ""
var _killed_by_name := ""
var _death_statuses: Array[String] = []
var _pending_shot := false
var carried_item: StringName = &""
var _item_cd := 0.0
var holds_key := false
var _howled := false
var _stolen := false
var _stolen_stack: ItemStack
var _stolen_gold := 0
var _submerge_t := 1.0

## How an animal fights, beyond walking up and swinging (see _tactic_decide).
## r: how far out it circles. orbit / dart / back: pace while circling, going in, backing off.
## wait: seconds it circles before going in. back: seconds it backs off after a bite.
## high / low: flying height while circling and while diving. one_at_a_time: of one kind,
## only one goes in at once. feint: chance a dart peels off before biting. zigzag: weaves.
const TACTICS := {
	&"swoop": {"r": 3.8, "orbit": 0.9, "dart": 1.9, "back": 1.0, "wait": [1.3, 2.6],
		"high": 1.9, "low": 0.85, "one_at_a_time": true, "flutter": 0.6},
	&"pack": {"r": 4.6, "orbit": 0.85, "dart": 1.5, "back": 1.0, "wait": [0.8, 2.2],
		"one_at_a_time": true, "feint": 0.3},
	&"skitter": {"r": 2.6, "orbit": 0.75, "dart": 1.3, "back": 0.7, "wait": [0.3, 1.0],
		"zigzag": true},
}
var tactic: StringName = &""
var _tac: Dictionary = {}
var _tac_phase := &""           ## "" walks the path in; then orbit, dart, back
var _tac_t := 0.0
var _tac_ang := 0.0
var _tac_dir := 1.0
var _tac_r := 4.0
var _fly_h := 0.0
var _feinting := false
var _last_yaw := 0.0
var _kill_push := Vector3.ZERO  ## the last blow's shove: the killing one throws the body
static var _darting := {}       ## grudge instance id -> the one of its kind going in now


func setup_monster(w: Node, at: Vector2i, the_kind: StringName) -> void:
	setup(w, at)
	kind = the_kind
	_def = Defs.monster(kind)
	faction = _def.get("faction", &"beast")
	display_name = String(_def.get("name", kind))
	var depth_n := maxi(1, int(w.depth) if w and w.get(&"depth") != null else 1)
	var hp_scale := 0.75 if (Run.tutorial and depth_n == 1) else (1.0 + float(depth_n - 1) * 0.25)
	var dmg_scale := 0.75 if (Run.tutorial and depth_n == 1) else (1.0 + float(depth_n - 1) * 0.20)
	hp = float(_def.get("hp", 10.0)) * hp_scale
	max_hp = hp
	poise_max = maxf(24.0, float(_def.get("poise", max_hp * 2.8)))
	poise = poise_max
	speed = float(_def.get("speed", 2.4))
	damage = float(_def.get("dmg", 2.0)) * dmg_scale
	reach = float(_def.get("reach", 1.5))
	sight = float(_def.get("sight", 11.0))
	head_height = float(_def.get("head_height", 1.2))
	hit_radius = float(_def.get("hit_radius", 0.5))
	_size = float(_def.get("size", 1.0))
	windup_time = float(_def.get("windup", 0.5))
	recover_time = float(_def.get("recover", 0.7))
	stagger_at = float(_def.get("stagger_at", 0.6))
	tactic = _def.get("tactic", &"")
	_tac = TACTICS.get(tactic, {})
	_tac_dir = 1.0 if rng.randf() < 0.5 else -1.0
	_fly_h = float(_tac.get("high", 0.0))
	if _fly_h > 0.0:
		set_meta(&"flies", true)
	var voice: Array = _def.get("voice", ["male", 1.0])
	voice_kind = String(voice[0])
	voice_pitch = float(voice[1])
	hostile_to = {}
	for h: StringName in _def.get("hostile_to", [&"player"]):
		hostile_to[h] = true
	if _def.get("disguised", false):
		disguised = true
		display_name = "chest"
		add_to_group(&"interact")
	if float((_def.get("resist", {}) as Dictionary).get(&"fire", 1.0)) <= 0.0:
		statuses.add(&"fire_immune", 999999.0)
	if _def.has("drop"):
		carried_item = _def.drop
	elif faction == &"goblin" and rng.randf() < 0.25:
		carried_item = &"brew" if rng.randf() < 0.6 else &"firebomb"
	_buff_cd = rng.randf_range(0.8, 2.5)
	_parts = Node3D.new()
	add_child(_parts)
	body = _parts
	_build_body()
	if not disguised:                 # a mimic wears the chest until it springs
		_use_static(_def.get("model", kind))
	if _def.has("tint"):
		_paint(&"tint", _def.tint)
	if _def.has("paint"):
		_paint(&"paint", _def.paint)
	if bool(_def.get("boss", false)):
		show_nameplate()
	var bare := _parts.get_child_count()
	_extras()
	if _model and _parts.get_child_count() > bare:
		var worn := _parts.get_children().slice(bare)
		_trim = Node3D.new()
		_model.add_child(_trim)
		_trim.transform = _model.transform.affine_inverse()
		for part: Node in worn:
			part.reparent(_trim, false)
	var drawn: Node3D = _model if _model else _static_model
	if drawn:
		_body_lift = drawn.position.y
	MonsterArmour.dress(_model, kind, rng)
	if _model == null and _static_model == null:
		Look.bake(_parts, "", 0.012)
	_parts.scale = Vector3.ONE * _size
	for p in _pupils:
		p.set_meta(&"base", p.position)


func flee_below() -> float:
	return float(_def.get("flee_below", 0.0))


func _eyes(at: Vector3, r: float, gap: float) -> void:
	# plain dark dots, no whites
	for s in [-1.0, 1.0]:
		var p := Look.part(_parts, Look.ball(r * 0.6), Color("0b0a0a"), at + Vector3(s * gap, 0, -r * 0.7))
		p.scale = Vector3(1.0, 1.25, 0.6)
		p.set_meta(&"keep", true)
		_pupils.append(p)


## The body alone, for a pedestal or a celebration: no dungeon under it, no thinking.
static func figure(the_kind: StringName) -> Monster:
	var m := Monster.new()
	m.kind = the_kind
	m._def = Defs.monster(the_kind)
	m.faction = m._def.get("faction", &"beast")
	m.display_name = String(m._def.get("name", the_kind))
	m.head_height = float(m._def.get("head_height", 1.2))
	m.hit_radius = float(m._def.get("hit_radius", 0.5))
	m._size = float(m._def.get("size", 1.0))
	m.rng.seed = hash(the_kind)
	m._parts = Node3D.new()
	m.add_child(m._parts)
	m.body = m._parts
	m._build_body()
	m._use_static(m._def.get("model", the_kind))
	if m._def.has("tint"):
		m._paint(&"tint", m._def.tint)
	if m._def.has("paint"):
		m._paint(&"paint", m._def.paint)
	m._extras()
	MonsterArmour.dress(m._model, the_kind, m.rng)
	if m._model == null and m._static_model == null:
		Look.bake(m._parts, "", 0.012)
	m._parts.scale = Vector3.ONE * m._size
	m.ready.connect(m.set_physics_process.bind(false))
	m.ready.connect(m._idle_bob)
	return m


## A body with no clips of its own still breathes.
func _idle_bob() -> void:
	if _model != null:
		return
	var rest := _parts.scale
	var tw := _parts.create_tween().set_loops()
	tw.tween_property(_parts, ^"scale", rest * Vector3(1.03, 0.96, 1.03), 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_parts, ^"scale", rest * Vector3(0.98, 1.03, 0.98), 0.8).set_trans(Tween.TRANS_SINE)


## Crowing over a fallen clone: hops, twirls and waves whatever it holds, round and round.
func celebrate() -> void:
	for l: Label3D in find_children("*", "Label3D", true, false):
		l.visible = false
	if _model:
		_model.anims.speed_scale = 1.0
	var base := _parts.position.y
	var rest := _parts.scale
	var yaw := _parts.rotation.y
	var tw := create_tween().set_loops().set_ignore_time_scale(true)
	for i in 3:
		tw.tween_callback(func() -> void:
			if _model:
				_model.restart([&"attack", &"slash", &"heavy"][i], 1.25))
		tw.tween_property(_parts, ^"scale", rest * Vector3(1.15, 0.8, 1.15), 0.1)
		tw.tween_property(_parts, ^"position:y", base + 0.45, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_parts, ^"scale", rest * Vector3(0.9, 1.15, 0.9), 0.2)
		if i == 2:
			tw.parallel().tween_property(_parts, ^"rotation:y", yaw + TAU, 0.4).from(yaw)
		tw.tween_property(_parts, ^"position:y", base, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(_parts, ^"scale", rest, 0.12)
		tw.tween_interval(0.35)


## Swaps the primitive body for a Meshy one, if its files are there.
func _use_model(id: StringName) -> bool:
	_model = CreatureModel.make(id)
	if _model == null:
		return false
	_parts.add_child(_model)
	_pupils.assign(_model.pupils)
	return true



## A borrowed body in its own colour.
func _paint(uniform: StringName, color: Color) -> void:
	for mi: MeshInstance3D in _parts.find_children("*", "MeshInstance3D", true, false):
		var mat := mi.material_override as ShaderMaterial
		if mat == null:
			continue
		mat = mat.duplicate()
		mat.set_shader_parameter(uniform, color)
		mi.material_override = mat


## What tells a borrowed body apart from its owner, at a glance.
func _extras() -> void:
	if kind not in [&"killer_bee", &"cockatrice", &"leprechaun"]:
		return
	# measured off the body as it ended up, so they sit on it whatever model it is
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in _parts.find_children("*", "MeshInstance3D", true, false):
		box = _relative_box(mi) if first else box.merge(_relative_box(mi))
		first = false
	var mid := box.get_center()
	var top := box.end.y
	match kind:
		&"killer_bee":
			var back := box.end.z
			for i in 3:
				Look.part(_parts, Look.cyl(0.2 - i * 0.045, 0.2 - i * 0.045, 0.09, 10), Color("ffd21e") if i % 2 == 0 else Color("14100a"), Vector3(mid.x, mid.y - 0.12 - i * 0.05, back + 0.02 + i * 0.1), Vector3(PI * 0.5, 0, 0), 0.3 if i % 2 == 0 else 0.0)
			Look.part(_parts, Look.cone(0.06, 0.3), Color("14100a"), Vector3(mid.x, mid.y - 0.28, back + 0.42), Vector3(PI * 0.62, 0, 0))
		&"cockatrice":
			for i in 3:
				Look.part(_parts, Look.cone(0.07 - i * 0.012, 0.22 - i * 0.04), Color("e0262e"), Vector3(mid.x, top - 0.02 - i * 0.04, mid.z - 0.08 + i * 0.11), Vector3.ZERO, 0.6)
			# a long barbed tail
			for i in 5:
				Look.part(_parts, Look.ball(0.085 - i * 0.012), Color("4c7a3a"), Vector3(mid.x, box.position.y + 0.12 - i * 0.07, mid.z + 0.2 + i * 0.13))
			Look.part(_parts, Look.cone(0.08, 0.2), Color("e0262e"), Vector3(mid.x, box.position.y - 0.25, mid.z + 0.9), Vector3(PI * 0.5, 0, 0), 0.6)
		&"leprechaun":
			Look.part(_parts, Look.cyl(0.26, 0.26, 0.05, 12), Color("14561f"), Vector3(mid.x, top - 0.08, mid.z))
			Look.part(_parts, Look.cyl(0.15, 0.17, 0.28, 10), Color("14561f"), Vector3(mid.x, top + 0.08, mid.z))
			Look.part(_parts, Look.cyl(0.175, 0.175, 0.06, 10), Color("ffd24a"), Vector3(mid.x, top - 0.02, mid.z), Vector3.ZERO, 0.5)


const STATIC_DIR := "res://creatures/models/static/"


## A Meshy creature without a rig takes the place of the primitive body: it is fitted to the
## box the primitives filled, so reach, hit size and head height stay as they were, and the
## body's bob, squash and tilt move it the same way. Lights and other kept parts stay.
func _use_static(id: StringName) -> void:
	if id == &"first_hollow":
		_use_hollow_set()
		return
	var path := "%s%s.glb" % [STATIC_DIR, id]
	if _model != null or not ResourceLoader.exists(path):
		return
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in _parts.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = _parts.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb() \
			if mi.is_inside_tree() else _relative_box(mi)
		box = b if first else box.merge(b)
		first = false
	for c: Node in _parts.get_children():
		if c is MeshInstance3D:
			c.queue_free()
			_parts.remove_child(c)
	_pupils.clear()
	var scene: Node3D = (load(path) as PackedScene).instantiate()
	scene.rotation.y = PI       # the file faces +Z, everything here faces -Z
	var h := box.size.y if not first else 1.0
	scene.scale = Vector3.ONE * h
	scene.position = Vector3(box.get_center().x, box.position.y, box.get_center().z)
	# rigged (tools/art/rig_static.py): it plays its own clips, as the bipeds do
	var rigged := CreatureModel.from_rigged(id, scene, h)
	if rigged:
		scene.scale = Vector3.ONE
		scene.position = Vector3.ZERO
		rigged.scale = Vector3.ONE * h
		rigged.height = h
		rigged.head_top = 0.12
		rigged.position = Vector3(box.get_center().x, box.position.y, box.get_center().z)
		_parts.add_child(rigged)
		_model = rigged
		return
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = CreatureModel._material(StringName("static_" + String(id)), mi)
		mi.material_overlay = Look.ink(0.011)
	_parts.add_child(scene)
	_static_model = scene



## The First Hollow is empty armour: helmet, breastplate and boots each float on their own,
## with nothing between them, bobbing out of step. The pieces are separate files so a helmet
## (or any piece) can be swapped for another.
const HOLLOW_SET := [[&"hollow_boots", 0.0, 0.55], [&"hollow_chest", 0.75, 0.8], [&"hollow_helmet", 1.68, 0.5]]


func _use_hollow_set() -> void:
	for piece: Array in HOLLOW_SET:
		if not ResourceLoader.exists("%s%s.glb" % [STATIC_DIR, piece[0]]):
			return
	for c: Node in _parts.get_children():
		if c is MeshInstance3D:
			c.queue_free()
			_parts.remove_child(c)
	_pupils.clear()
	var holder := Node3D.new()
	holder.name = "HollowSet"
	_parts.add_child(holder)
	var i := 0
	for piece: Array in HOLLOW_SET:
		var scene: Node3D = (load("%s%s.glb" % [STATIC_DIR, piece[0]]) as PackedScene).instantiate()
		scene.name = String(piece[0])
		scene.rotation.y = PI
		scene.scale = Vector3.ONE * float(piece[2])
		scene.position.y = float(piece[1])
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = CreatureModel._material(StringName("static_" + String(piece[0])), mi)
			mi.material_overlay = Look.ink(0.011)
		holder.add_child(scene)
		# each piece drifts on its own loop, out of step with the others (once it is in the tree)
		_bob_piece.call_deferred(scene, 0.9 + i * 0.17)
		i += 1
	_static_model = holder


func _bob_piece(piece: Node3D, half: float) -> void:
	if not is_instance_valid(piece) or not piece.is_inside_tree():
		return
	var base := piece.position.y
	var tw := piece.create_tween().set_loops()
	tw.tween_property(piece, ^"position:y", base + 0.07, half).set_trans(Tween.TRANS_SINE)
	tw.tween_property(piece, ^"position:y", base - 0.03, half).set_trans(Tween.TRANS_SINE)
	_floats.append(tw)
	if statuses.stiff():
		tw.pause()


## Floating armour stops floating too.
func _show_held() -> void:
	super()
	for tw in _floats:
		if tw.is_valid():
			if state != S.DEAD and statuses.stiff():
				tw.pause()
			else:
				tw.play()


func _relative_box(mi: MeshInstance3D) -> AABB:
	var t := Transform3D.IDENTITY
	var n: Node = mi
	while n != null and n != _parts:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t * mi.get_aabb()


func _build_body() -> void:
	var model_id: StringName = _def.get("model", kind)
	# a rigged Meshy biped wins over any primitive builder
	if CreatureModel.exists(model_id) and _use_model(model_id):
		_equip_gear(_def.get("gear", &""))
		return
	match model_id:
		&"rat":
			_rat()
		&"spitter":
			_spitter()
		&"bloat":
			_bloat()
		&"mimic":
			_mimic()
		&"stalker":
			_stalker()
		&"war_boiler", &"brass_sentry", &"clockwork_hound", &"gear_spider", &"repair_drone", &"lamplighter":
			_construct_primitives(model_id)
		&"great_cube", &"lich", &"drowned_horror", &"first_hollow", &"skeleton", &"jackal", &"monkey", &"bat", &"cave_spider", &"bog_monster", &"drowned_zombie":
			_bestiary_primitives(model_id)
		_:
			if not _use_model(model_id):
				if faction == &"goblin":
					_size = float(_def.get("fallback_size", _size))
					_goblin_primitives()
				else:
					_ogre_primitives()
			_equip_gear(_def.get("gear", &""))


func _construct_primitives(mid: StringName) -> void:
	var brass := Props.BRASS
	var iron := Color("4c4946")
	var copper := Color("b86a3a")
	match mid:
		&"war_boiler":
			Look.part(_parts, Look.cyl(1.02, 1.08, 1.75, 10), iron, Vector3(0, 1.45, 0))
			Look.part(_parts, Look.ball(1.02, 0.45), brass, Vector3(0, 2.32, 0)) # riveted dome lid
			Look.part(_parts, Look.cyl(0.22, 0.26, 1.15, 8), brass, Vector3(0.48, 2.85, 0.25)) # smokestack
			Look.part(_parts, Look.cyl(0.3, 0.3, 0.12, 8), copper, Vector3(0.48, 3.4, 0.25))
			Look.part(_parts, Look.box(Vector3(0.65, 0.55, 0.18)), Color("2b2826"), Vector3(0, 1.25, -0.96)) # furnace hatch
			Look.part(_parts, Look.ball(0.36), Color("ff6420"), Vector3(0, 1.25, -0.98), Vector3.ZERO, 2.6)
			Look.part(_parts, Look.cyl(0.24, 0.24, 0.08, 8), Color("f2ead6"), Vector3(-0.38, 1.85, -0.96), Vector3(PI / 2, 0, 0)) # pressure gauge
			for s in [-1.0, 0.0, 1.0]:
				Look.part(_parts, Look.cyl(0.18, 0.24, 0.9, 6), brass, Vector3(s * 0.72, 0.45, 0.15 if s == 0.0 else -0.25))
			for s in [-1.0, 1.0]:
				Look.part(_parts, Look.cyl(0.15, 0.18, 1.0, 6), iron, Vector3(s * 1.12, 1.5, -0.1), Vector3(0.25, 0, s * 0.25))
			_eyes(Vector3(0, 2.15, -0.92), 0.11, 0.26)
		&"brass_sentry":
			Look.part(_parts, Look.cyl(0.34, 0.4, 0.95, 8), brass, Vector3(0, 0.95, 0))
			Look.part(_parts, Look.cyl(0.28, 0.3, 0.35, 8), iron, Vector3(0, 1.62, 0)) # diving helm
			Look.part(_parts, Look.ball(0.28, 0.18), brass, Vector3(0, 1.8, 0))
			Look.part(_parts, Look.box(Vector3(0.36, 0.07, 0.08)), Color("1a1818"), Vector3(0, 1.64, -0.25)) # visor slit
			for s in [-1.0, 1.0]:
				Look.part(_parts, Look.cyl(0.11, 0.13, 0.55, 6), iron, Vector3(s * 0.18, 0.28, 0))
				Look.part(_parts, Look.ball(0.16), copper, Vector3(s * 0.44, 1.32, 0)) # pauldrons
				Look.part(_parts, Look.cyl(0.08, 0.09, 0.6, 6), brass, Vector3(s * 0.48, 0.95, -0.1), Vector3(-0.3, 0, s * 0.15))
			Look.part(_parts, Look.cyl(0.03, 0.03, 1.7, 6), Props.WOOD_DARK, Vector3(0.56, 1.0, -0.22)) # halberd
			Look.part(_parts, Look.box(Vector3(0.04, 0.36, 0.22)), iron, Vector3(0.56, 1.85, -0.3))
			_eyes(Vector3(0, 1.64, -0.22), 0.055, 0.09)
		&"clockwork_hound":
			Look.part(_parts, Look.box(Vector3(0.42, 0.36, 0.88)), brass, Vector3(0, 0.56, 0))
			Look.part(_parts, Look.ball(0.18), Color("ff8c2e"), Vector3(0, 0.56, -0.3), Vector3.ZERO, 1.8) # boiler core
			Look.part(_parts, Look.box(Vector3(0.3, 0.26, 0.38)), iron, Vector3(0, 0.76, -0.52)) # head
			Look.part(_parts, Look.box(Vector3(0.2, 0.12, 0.24)), brass, Vector3(0, 0.68, -0.74)) # snout
			Look.part(_parts, Look.cyl(0.025, 0.025, 0.25, 6), brass, Vector3(0, 0.85, 0.15)) # windup key
			Look.part(_parts, Look.cyl(0.12, 0.12, 0.03, 8), brass, Vector3(0, 1.0, 0.15), Vector3(0, 0, PI / 2))
			for sx in [-1.0, 1.0]:
				Look.part(_parts, Look.cone(0.05, 0.18), copper, Vector3(sx * 0.12, 0.95, -0.45)) # ears
				for sz in [-0.32, 0.32]:
					Look.part(_parts, Look.cyl(0.055, 0.045, 0.44, 6), iron, Vector3(sx * 0.2, 0.22, sz))
			_eyes(Vector3(0, 0.81, -0.68), 0.05, 0.08)
		&"gear_spider":
			Look.part(_parts, Look.ball(0.36, 0.24), brass, Vector3(0, 0.55, 0))
			Look.part(_parts, Look.cyl(0.42, 0.42, 0.06, 10), copper, Vector3(0, 0.72, 0.04)) # top gear plate
			Look.part(_parts, Look.ball(0.2), iron, Vector3(0, 0.52, -0.34))
			for i in 6:
				var side := -1.0 if i < 3 else 1.0
				var dz := -0.25 + (i % 3) * 0.25
				Look.part(_parts, Look.cyl(0.035, 0.03, 0.45, 6), iron, Vector3(side * 0.42, 0.48, dz), Vector3(0, 0, side * 0.7))
				Look.part(_parts, Look.cyl(0.028, 0.02, 0.48, 6), brass, Vector3(side * 0.65, 0.24, dz), Vector3(0, 0, -side * 0.2))
			_eyes(Vector3(0, 0.58, -0.48), 0.055, 0.08)
		&"repair_drone":
			Look.part(_parts, Look.ball(0.32), brass, Vector3(0, 1.2, 0))
			Look.part(_parts, Look.cyl(0.35, 0.35, 0.05, 10), iron, Vector3(0, 1.2, 0)) # equatorial band
			Look.part(_parts, Look.cyl(0.03, 0.03, 0.24, 6), copper, Vector3(0, 1.6, 0))
			Look.part(_parts, Look.box(Vector3(0.8, 0.025, 0.1)), copper, Vector3(0, 1.7, 0)) # rotor
			Look.part(_parts, Look.ball(0.11), Color("6cff88"), Vector3(0, 1.24, -0.26), Vector3.ZERO, 2.0) # optic lamp
			for s in [-1.0, 1.0]:
				Look.part(_parts, Look.cyl(0.035, 0.035, 0.36, 6), iron, Vector3(s * 0.3, 0.92, -0.06), Vector3(-0.3, 0, s * 0.2))
			_eyes(Vector3(0, 1.24, -0.3), 0.05, 0.09)
		_:
			Look.part(_parts, Look.cyl(0.24, 0.32, 1.25, 8), brass, Vector3(0, 0.75, 0))
			Look.part(_parts, Look.cone(0.32, 0.4), iron, Vector3(0, 1.85, 0)) # pointed oil-cap hood
			Look.part(_parts, Look.ball(0.22), iron, Vector3(0, 1.56, 0))
			Look.part(_parts, Look.box(Vector3(0.26, 0.42, 0.2)), copper, Vector3(0, 0.95, 0.28)) # oil pack
			Look.part(_parts, Look.ball(0.16), Color("ffbe44"), Vector3(0.45, 1.32, -0.28), Vector3.ZERO, 2.2) # lantern
			for s in [-1.0, 1.0]:
				Look.part(_parts, Look.cyl(0.08, 0.1, 0.45, 6), iron, Vector3(s * 0.14, 0.22, 0))
			_eyes(Vector3(0, 1.56, -0.2), 0.05, 0.08)


func _bestiary_primitives(mid: StringName) -> void:
	match mid:
		&"great_cube":
			Look.part(_parts, Look.box(Vector3(2.2, 2.2, 2.2)), Color("5ed488"), Vector3(0, 1.1, 0), Vector3.ZERO, 0.45)
			Look.part(_parts, Look.ball(0.28), Color("d6ceb8"), Vector3(-0.45, 0.95, -0.2)) # suspended skull
			Look.part(_parts, Look.cyl(0.35, 0.35, 0.08, 10), Props.BRASS, Vector3(0.42, 1.35, 0.1), Vector3(0.6, 0.4, 0.2))
			Look.part(_parts, Look.box(Vector3(0.18, 0.9, 0.18)), Color("b8aa90"), Vector3(0.35, 0.7, -0.4), Vector3(0.4, 0.1, 0.3))
			_eyes(Vector3(0, 1.65, -1.04), 0.12, 0.36)
		&"lich":
			var robe := Color("3e2b4e")
			Look.part(_parts, Look.cyl(0.2, 0.48, 1.48, 8), robe, Vector3(0, 0.82, 0))
			Look.part(_parts, Look.box(Vector3(0.46, 0.14, 0.24)), Props.BRASS, Vector3(0, 1.46, 0)) # mantle collar
			for r in 3:
				Look.part(_parts, Look.box(Vector3(0.32, 0.05, 0.24)), Color("dcd6c8"), Vector3(0, 1.1 + r * 0.12, -0.12)) # ribcage
			Look.part(_parts, Look.ball(0.24), Color("dcd6c8"), Vector3(0, 1.82, 0))
			_eyes(Vector3(0, 1.84, -0.2), 0.06, 0.08)
			_crown(Color("68f0ff"), robe, false)
			var staff := _make_staff(Color("68f0ff"), 1.6)
			staff.position = Vector3(0.48, 0.4, -0.15)
			_grip(staff, true)
		&"first_hollow":
			var armor := Color("565864")
			Look.part(_parts, Look.cyl(0.28, 0.36, 1.25, 8), armor, Vector3(0, 0.95, 0))
			Look.part(_parts, Look.ball(0.16), Color("ffe494"), Vector3(0, 1.18, -0.16), Vector3.ZERO, 2.2) # Engine fracture core
			Look.part(_parts, Look.ball(0.26), Color("70727c"), Vector3(0, 1.78, 0))
			Look.part(_parts, Look.box(Vector3(0.36, 0.06, 0.08)), Color("0f0e12"), Vector3(0, 1.8, -0.24))
			for s in [-1.0, 1.0]:
				Look.part(_parts, Look.cyl(0.1, 0.12, 0.55, 6), armor.darkened(0.15), Vector3(s * 0.17, 0.28, 0))
				Look.part(_parts, Look.ball(0.18), Props.BRASS, Vector3(s * 0.42, 1.45, 0))
			Look.part(_parts, Look.box(Vector3(0.08, 1.45, 0.18)), Color("b8c2d0"), Vector3(0.55, 1.05, -0.25), Vector3(-0.35, 0, 0)) # greatblade
			_eyes(Vector3(0, 1.8, -0.21), 0.06, 0.08)
			_crown(Color("d9b53a"), Color("2f2b38"), false)
		&"skeleton":
			var bone := Color("dcd6c4")
			Look.part(_parts, Look.cyl(0.05, 0.06, 0.62, 6), bone, Vector3(0, 1.05, 0)) # spine
			for r in 3:
				Look.part(_parts, Look.box(Vector3(0.34, 0.05, 0.2)), bone, Vector3(0, 0.92 + r * 0.13, 0))
			Look.part(_parts, Look.box(Vector3(0.3, 0.12, 0.2)), bone.darkened(0.08), Vector3(0, 0.68, 0))
			Look.part(_parts, Look.ball(0.21), bone, Vector3(0, 1.56, 0))
			Look.part(_parts, Look.box(Vector3(0.18, 0.1, 0.18)), bone, Vector3(0, 1.38, -0.05))
			for s in [-1.0, 1.0]:
				Look.part(_parts, Look.cyl(0.045, 0.04, 0.62, 6), bone, Vector3(s * 0.12, 0.34, 0))
				Look.part(_parts, Look.cyl(0.04, 0.035, 0.55, 6), bone, Vector3(s * 0.28, 1.02, -0.05), Vector3(-0.2, 0, s * 0.2))
			Look.part(_parts, Look.box(Vector3(0.04, 0.65, 0.12)), Props.IRON, Vector3(0.36, 0.95, -0.35), Vector3(-1.1, 0, 0))
			_eyes(Vector3(0, 1.58, -0.18), 0.055, 0.08)
		&"drowned_zombie":
			var skin := Color("4f746e")
			Look.part(_parts, Look.ball(0.38, 0.55), Color("3c524f"), Vector3(0, 0.95, 0)) # waterlogged belly
			Look.part(_parts, Look.cyl(0.28, 0.3, 0.12, 8), Props.BRASS, Vector3(0, 1.38, 0)) # rusted diving collar
			Look.part(_parts, Look.ball(0.24), skin, Vector3(0.04, 1.62, -0.05))
			Look.part(_parts, Look.cyl(0.12, 0.16, 0.85, 6), skin.darkened(0.1), Vector3(0.42, 0.9, -0.2), Vector3(-0.5, 0, 0.15)) # swollen club arm
			Look.part(_parts, Look.cyl(0.07, 0.08, 0.65, 6), skin.darkened(0.1), Vector3(-0.38, 0.85, -0.1), Vector3(-0.3, 0, -0.2))
			for s in [-1.0, 1.0]:
				Look.part(_parts, Look.cyl(0.09, 0.1, 0.55, 6), Color("34403e"), Vector3(s * 0.16, 0.28, 0))
			_eyes(Vector3(0.04, 1.64, -0.25), 0.06, 0.09)
		&"bog_monster":
			var moss := Color("3b5c42")
			Look.part(_parts, Look.ball(0.65, 0.8), moss, Vector3(0, 0.8, 0))
			Look.part(_parts, Look.ball(0.42), moss.darkened(0.15), Vector3(0, 1.35, -0.15))
			Look.part(_parts, Look.ball(0.14), Color("52f0c8"), Vector3(-0.3, 1.25, 0.1), Vector3.ZERO, 1.8) # swamp spore
			Look.part(_parts, Look.ball(0.12), Color("52f0c8"), Vector3(0.32, 0.95, -0.2), Vector3.ZERO, 1.8)
			for s in [-1.0, 1.0]:
				Look.part(_parts, Look.cyl(0.12, 0.16, 1.05, 6), Color("4f4634"), Vector3(s * 0.62, 0.82, -0.25), Vector3(-0.6, 0, s * 0.25))
			_eyes(Vector3(0, 1.42, -0.45), 0.075, 0.12)
		&"drowned_horror":
			var skin := Color("385b5e")
			Look.part(_parts, Look.cyl(0.48, 0.62, 1.7, 8), skin, Vector3(0, 1.55, 0))
			Look.part(_parts, Look.ball(0.44), Color("9a7644"), Vector3(0, 2.55, -0.05)) # cracked brass dive helm
			Look.part(_parts, Look.cyl(0.22, 0.22, 0.16, 8), Color("68f0d8"), Vector3(0, 2.55, -0.4), Vector3(PI / 2, 0, 0), 1.6)
			Look.part(_parts, Look.cone(0.18, 0.85), Props.IRON, Vector3(0.85, 1.45, -0.45), Vector3(-0.8, 0, -0.3)) # anchor claw
			Look.part(_parts, Look.cyl(0.16, 0.2, 1.1, 6), skin.darkened(0.15), Vector3(-0.78, 1.55, -0.15), Vector3(-0.3, 0, 0.35))
			for i in 4:
				var a := TAU * i / 4.0
				Look.part(_parts, Look.cone(0.14, 0.9), skin.darkened(0.12), Vector3(cos(a) * 0.38, 0.42, sin(a) * 0.38), Vector3(PI, 0, 0))
			_eyes(Vector3(0, 2.58, -0.44), 0.08, 0.14)
		&"bat":
			var fur := Color("3c2a3a")
			Look.part(_parts, Look.ball(0.2, 0.26), fur, Vector3(0, 1.35, 0))
			Look.part(_parts, Look.ball(0.15), fur.lightened(0.08), Vector3(0, 1.54, -0.06))
			for s in [-1.0, 1.0]:
				Look.part(_parts, Look.cone(0.055, 0.18), fur.lightened(0.12), Vector3(s * 0.09, 1.72, -0.05)) # big bat ears
				Look.part(_parts, Look.box(Vector3(0.62, 0.03, 0.36)), Color("4a3248"), Vector3(s * 0.46, 1.42, 0.04), Vector3(0.15, 0, s * 0.28))
				Look.part(_parts, Look.cyl(0.018, 0.015, 0.65, 5), Color("281b26"), Vector3(s * 0.44, 1.45, -0.14), Vector3(0, 0, s * (PI / 2 - 0.28)))
			_eyes(Vector3(0, 1.56, -0.18), 0.045, 0.065)
		&"cave_spider":
			Look.part(_parts, Look.ball(0.46, 0.56), Color("28222a"), Vector3(0, 0.62, 0.28))
			Look.part(_parts, Look.ball(0.18), Color("9448d8"), Vector3(0, 0.84, 0.34), Vector3.ZERO, 1.6) # venom sac band
			Look.part(_parts, Look.ball(0.26), Color("362e38"), Vector3(0, 0.54, -0.26))
			for s in [-1.0, 1.0]:
				Look.part(_parts, Look.cone(0.035, 0.16), Color("e6dec8"), Vector3(s * 0.09, 0.44, -0.5), Vector3(PI * 0.75, 0, 0)) # fangs
				for l in 4:
					var dz := -0.3 + l * 0.2
					Look.part(_parts, Look.cyl(0.032, 0.028, 0.52, 5), Color("241f26"), Vector3(s * 0.4, 0.52, dz), Vector3(0, 0, s * 0.75))
					Look.part(_parts, Look.cyl(0.025, 0.016, 0.52, 5), Color("241f26"), Vector3(s * 0.68, 0.26, dz), Vector3(0, 0, -s * 0.25))
			_eyes(Vector3(0, 0.62, -0.48), 0.048, 0.075)
		&"jackal":
			var fur := Color("967244")
			Look.part(_parts, Look.ball(0.24, 0.48), fur, Vector3(0, 0.52, 0))
			Look.part(_parts, Look.ball(0.19), fur.lightened(0.06), Vector3(0, 0.72, -0.36))
			Look.part(_parts, Look.cone(0.08, 0.26), fur.darkened(0.08), Vector3(0, 0.68, -0.56), Vector3(-PI / 2, 0, 0)) # snout
			Look.part(_parts, Look.cyl(0.04, 0.02, 0.35, 5), fur.darkened(0.2), Vector3(0, 0.54, 0.44), Vector3(0.9, 0, 0)) # tail
			for s in [-1.0, 1.0]:
				Look.part(_parts, Look.cone(0.05, 0.22), Color("36281c"), Vector3(s * 0.1, 0.94, -0.32)) # tall ears
				for sz in [-0.24, 0.24]:
					Look.part(_parts, Look.cyl(0.045, 0.035, 0.45, 5), fur.darkened(0.12), Vector3(s * 0.14, 0.22, sz))
			_eyes(Vector3(0, 0.77, -0.5), 0.045, 0.07)
		_:
			var fur := Color("6e523a")
			Look.part(_parts, Look.ball(0.24, 0.4), fur, Vector3(0, 0.46, 0))
			Look.part(_parts, Look.ball(0.19), Color("b89072"), Vector3(0, 0.78, -0.14))
			Look.part(_parts, Look.cyl(0.025, 0.02, 0.55, 5), fur.darkened(0.15), Vector3(0, 0.58, 0.34), Vector3(0.65, 0, 0)) # curled tail
			for s in [-1.0, 1.0]:
				Look.part(_parts, Look.ball(0.07), Color("c69c7e"), Vector3(s * 0.19, 0.82, -0.1)) # round ears
				Look.part(_parts, Look.cyl(0.04, 0.035, 0.34, 5), fur, Vector3(s * 0.12, 0.17, 0))
				Look.part(_parts, Look.cyl(0.038, 0.032, 0.44, 5), fur, Vector3(s * 0.24, 0.48, -0.18), Vector3(-0.5, 0, s * 0.2))
			_eyes(Vector3(0, 0.8, -0.3), 0.048, 0.07)


func _goblin_primitives() -> void:
	var skin := Color("4f9a3a")
	Look.part(_parts, Look.ball(0.32, 0.6), Color("5a3b2a"), Vector3(0, 0.42, 0))       # sack-cloth body
	Look.part(_parts, Look.ball(0.27), skin, Vector3(0, 0.9, 0))                          # big head
	Look.part(_parts, Look.cone(0.1, 0.38), skin, Vector3(-0.32, 0.98, 0), Vector3(0, 0, PI / 2.4))
	Look.part(_parts, Look.cone(0.1, 0.38), skin, Vector3(0.32, 0.98, 0), Vector3(0, 0, -PI / 2.4))
	Look.part(_parts, Look.cone(0.06, 0.16), Color("8fa94e"), Vector3(0, 0.86, -0.28), Vector3(-PI / 2, 0, 0))
	_eyes(Vector3(0, 0.98, -0.2), 0.08, 0.1)
	for s in [-1.0, 1.0]:
		Look.part(_parts, Look.cyl(0.05, 0.05, 0.3, 6), skin, Vector3(s * 0.12, 0.12, 0))
		Look.part(_parts, Look.cyl(0.04, 0.04, 0.34, 6), skin, Vector3(s * 0.33, 0.45, 0), Vector3(0, 0, s * 0.4))


func _ogre_primitives() -> void:
	var skin := Color("8c7a5c")
	Look.part(_parts, Look.ball(0.75, 1.5), skin, Vector3(0, 1.2, 0))           # belly
	Look.part(_parts, Look.ball(0.7, 0.9), Color("5e4630"), Vector3(0, 0.75, 0)) # loincloth
	Look.part(_parts, Look.ball(0.34), skin, Vector3(0, 2.15, -0.1))             # small head
	Look.part(_parts, Look.box(Vector3(0.4, 0.12, 0.2)), Color("6d5e45"), Vector3(0, 2.0, -0.38))
	Look.part(_parts, Look.cone(0.04, 0.12), Color("f0ead6"), Vector3(-0.12, 2.1, -0.42))
	Look.part(_parts, Look.cone(0.04, 0.12), Color("f0ead6"), Vector3(0.12, 2.1, -0.42))
	_eyes(Vector3(0, 2.25, -0.38), 0.07, 0.11)
	for s in [-1.0, 1.0]:
		Look.part(_parts, Look.cyl(0.16, 0.2, 0.7, 8), skin, Vector3(s * 0.35, 0.35, 0))
		Look.part(_parts, Look.cyl(0.14, 0.2, 1.2, 8), skin, Vector3(s * 0.85, 1.25, 0), Vector3(0, 0, s * 0.25))
		Look.part(_parts, Look.ball(0.22), skin, Vector3(s * 1.0, 0.65, 0))


func _equip_gear(gear: StringName) -> void:
	match gear:
		&"random_goblin":
			_goblin_gear()
		&"torch":
			held = _make_torch(0.8)
			_grip(held, true)
		&"bow":
			held = _make_bow()
			held.position = Vector3(-0.4, 0.7, -0.15)
			_grip_left(held, true)
			if _model:
				# stood up in the fist (the arm hangs: +X is up), limbs top and bottom
				held.quaternion = Quaternion(Vector3.UP, Vector3(1.0, 0.0, 0.2).normalized())
				held.position = Vector3(0.0, 0.02, -0.2)
		&"axe":
			held = _make_axe(false)
			held.position = Vector3(0.42, 0.35, -0.1)
			_grip(held)
		&"bomb":
			held = _make_bomb_prop()
			held.position = Vector3(0.4, 0.4, -0.15)
			_grip(held, true)
		&"staff":
			var orb_col := Color("7ae6ff") if faction == &"beast" else Color("b066ff")
			held = _make_staff(orb_col, 1.35 if faction == &"beast" else 0.95)
			held.position = Vector3(0.55, 0.4, -0.15)
			_grip(held, true)
		&"shield":
			held = Props.club()
			held.position = Vector3(0.42, 0.35, -0.1)
			held.scale = Vector3.ONE * 0.7
			_grip(held)
			var shield := _make_shield()
			shield.position = Vector3(-0.42, 0.5, -0.12)
			_attach_left_arm(shield)
			_guard_shield = _make_shield()
			_guard_shield.name = "Guard"
			Look.part(_guard_shield, Look.ball(0.11), Color("c9b25a"), Vector3(0, 0, 0.05))
			Look.bake(_guard_shield, "", 0.014)
			_guard_shield.visible = false
			_parts.add_child(_guard_shield)
		&"warchief":
			held = _make_axe(true)
			held.position = Vector3(0.48, 0.4, -0.15)
			_grip(held)
			_crown(Color("d9b53a"), Color("8a1f2b"), true)
		&"cleaver":
			held = _make_cleaver()
			held.position = Vector3(1.0, 0.6, -0.2)
			held.rotation = Vector3(-0.6, 0, 0)
			_grip(held, false, Vector3(-0.9, 0.3, 0.3))
		&"club":
			held = _make_ogre_club()
			held.position = Vector3(1.0, 0.6, -0.2)
			held.rotation = Vector3(-0.6, 0, 0)
			_grip(held, false, Vector3(-0.9, 0.3, 0.3))
		&"crown":
			held = _make_ogre_club()
			held.position = Vector3(1.0, 0.6, -0.2)
			held.rotation = Vector3(-0.6, 0, 0)
			_grip(held, false, Vector3(-0.9, 0.3, 0.3))
			_crown()


## A torch, a club or empty hands.
func _goblin_gear() -> void:
	if rng.randf() < 0.35:
		held = _make_torch(0.8)
		_grip(held, true)
	elif rng.randf() < 0.5:
		held = Props.club()
		held.position = Vector3(0.42, 0.35, -0.1)
		held.scale = Vector3.ONE * 0.7
		_grip(held)


func _make_torch(scale_val: float) -> Node3D:
	var t := Props.torch(true)
	t.position = Vector3(0.42, 0.35, -0.1)
	t.scale = Vector3.ONE * scale_val
	for l: OmniLight3D in t.find_children("*", "OmniLight3D", true, false):
		l.light_energy = 0.9
		l.set_meta(&"base", 0.9)
	return t


func _make_ogre_club() -> Node3D:
	var c := Node3D.new()
	c.name = "OgreClub"
	Look.part(c, Look.cyl(0.07, 0.07, 1.2, 6), Props.WOOD_DARK, Vector3(0, 0.6, 0))
	Look.part(c, Look.ball(0.25), Color("6d6a64"), Vector3(0, 1.22, 0))
	return c


func _make_cleaver() -> Node3D:
	var c := Node3D.new()
	c.name = "Cleaver"
	Look.part(c, Look.cyl(0.055, 0.055, 0.65, 6), Props.WOOD_DARK, Vector3(0, 0.3, 0))
	Look.part(c, Look.box(Vector3(0.06, 0.85, 0.36)), Color("a8aeb8"), Vector3(0, 0.95, 0.06))
	return c


func _make_axe(heavy_axe: bool) -> Node3D:
	var a := Node3D.new()
	a.name = "GoblinAxe"
	var h := 0.85 if heavy_axe else 0.65
	Look.part(a, Look.cyl(0.03, 0.03, h, 6), Props.WOOD_DARK, Vector3(0, h * 0.45, 0))
	Look.part(a, Look.box(Vector3(0.04, 0.24, 0.26)), Props.IRON, Vector3(0, h * 0.78, 0.1))
	Look.part(a, Look.cone(0.035, 0.14), Props.IRON, Vector3(0, h * 0.92, 0))
	return a


## Limbs along Y, the belly of the arc to +Z, the string straight across behind it.
func _make_bow() -> Node3D:
	var b := Node3D.new()
	b.name = "Bow"
	var wood := Color("b9793a")
	var half := 0.55
	for side: float in [-1.0, 1.0]:
		var was := Vector3(0, 0, 0.24)
		for i in 4:
			var k := float(i + 1) / 4.0
			var at := Vector3(0, side * half * k, 0.24 * (1.0 - k * k))
			var seg := at - was
			Look.part(b, Look.cyl(0.04 - k * 0.018, 0.045 - k * 0.018, seg.length() * 1.1, 6), wood, (was + at) * 0.5, Vector3(seg.angle_to(Vector3.UP) * (1.0 if seg.z > 0.0 else -1.0), 0, 0))
			was = at
		Look.part(b, Look.ball(0.035), Color("e8dcc0"), was)
	Look.part(b, Look.cyl(0.055, 0.055, 0.14, 6), Color("7a2d24"), Vector3(0, 0, 0.24))
	Look.part(b, Look.cyl(0.007, 0.007, half * 2.0, 5), Color("f2ead0"), Vector3.ZERO)
	return b


func _make_bomb_prop() -> Node3D:
	var b := Node3D.new()
	b.name = "Bomb"
	Look.part(b, Look.ball(0.14), Color("2b2a2e"), Vector3(0, 0.14, 0))
	Look.part(b, Look.ball(0.05), Color("ff9922"), Vector3(0, 0.3, 0), Vector3.ZERO, 3.5)
	return b


func _make_staff(orb_col: Color, height_val: float) -> Node3D:
	var s := Node3D.new()
	s.name = "Staff"
	Look.part(s, Look.cyl(0.035, 0.03, height_val, 6), Props.WOOD_DARK, Vector3(0, height_val * 0.45, 0))
	Look.part(s, Look.ball(0.11), orb_col, Vector3(0, height_val * 0.96, 0), Vector3.ZERO, 3.5)
	return s


func _make_shield() -> Node3D:
	var sh := Node3D.new()
	sh.name = "Shield"
	Look.part(sh, Look.cyl(0.28, 0.28, 0.05, 10), Props.WOOD, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	Look.part(sh, Look.cyl(0.3, 0.3, 0.03, 10), Props.IRON, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	Look.part(sh, Look.ball(0.07), Props.IRON, Vector3(0, 0, 0.04))
	return sh


## In the model's right hand, or at the primitive body's side. `upright` keeps a torch's
## flame up; `way` overrides which way the thing points.
func _grip(thing: Node3D, upright := false, way := Vector3.ZERO) -> void:
	if _model == null:
		_parts.add_child(thing)
		return
	# in the hand's own space, with the arm hanging: +X is up, +Y out from the side, +Z forward
	var along := Vector3(0.6, 0.4, 0.7).normalized() if upright else Vector3(0, 0, 1)
	if way != Vector3.ZERO:
		along = way.normalized()
	thing.quaternion = Quaternion(Vector3.UP, along)
	thing.position = Vector3(-0.07, 0.04 if upright else -0.02, 0.02) - along * (0.12 if upright else 0.04)
	Look.bake(thing, "", 0.01)
	_model.hand.add_child(thing)


func _grip_left(thing: Node3D, upright := false) -> void:
	if _model == null:
		_parts.add_child(thing)
		return
	var along := Vector3(-0.6, 0.3, 0.7).normalized() if upright else Vector3(0, 0, 1)
	thing.quaternion = Quaternion(Vector3.UP, along)
	thing.position = Vector3(0.06, 0.02, 0.03)
	Look.bake(thing, "", 0.01)
	_model.socket(&"LeftHand").add_child(thing)


func show_nameplate() -> void:
	if _nameplate and is_instance_valid(_nameplate):
		_nameplate.text = display_name
		return
	_nameplate = Label3D.new()
	_nameplate.text = display_name
	_nameplate.font = GameTheme.TITLE
	_nameplate.font_size = 76
	_nameplate.pixel_size = 0.0055
	Look.lettering(_nameplate)
	_nameplate.outline_size = 18
	_nameplate.modulate = Color("ffd24a") if not bool(_def.get("boss", false)) else Color("ff6a4a")
	_nameplate.outline_modulate = Color(0.06, 0.02, 0.02)
	_nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nameplate.no_depth_test = true
	_nameplate.render_priority = 5
	_nameplate.position = Vector3(0, head_height + 0.55, 0)
	add_child(_nameplate)


func hold_stolen_weapon(wid: StringName) -> void:
	if Defs.items.has(wid):
		set_meta(&"held_weapon_id", wid)
	var thing := Items.model_for(&"weapon", wid)
	if thing == null:
		return
	if _model != null:
		var sock := _model.socket(&"RightHand")
		if sock != null:
			var along := sock.to_local(_model.to_global(_model.socket(&"RightForeArm").position)) if _model.socket(&"RightForeArm") else Vector3.DOWN
			thing.quaternion = Quaternion(Vector3.UP, along.normalized() if along.length() > 0.01 else Vector3.DOWN)
			thing.position = Vector3(-0.04, 0.02, 0.03)
			sock.add_child(thing)
			return
	thing.position = Vector3(0.45, 1.0, -0.25)
	_parts.add_child(thing)


func _attach_left_arm(thing: Node3D) -> void:
	if _model == null:
		_parts.add_child(thing)
		return
	thing.position = Vector3(0.0, 0.06, 0.14)
	thing.rotation = Vector3(0.0, 0.3, 0.0)
	Look.bake(thing, "", 0.01)
	_model.socket(&"LeftForeArm").add_child(thing)


func _rat() -> void:
	var fur := Color("5b4c44")
	Look.part(_parts, Look.ball(0.2, 0.28), fur, Vector3(0, 0.17, 0))
	Look.part(_parts, Look.ball(0.12), fur, Vector3(0, 0.22, -0.24))
	Look.part(_parts, Look.cone(0.06, 0.12), Color("d49b94"), Vector3(0, 0.2, -0.38), Vector3(-PI / 2, 0, 0))
	Look.part(_parts, Look.ball(0.07), Color("d49b94"), Vector3(-0.08, 0.34, -0.2))
	Look.part(_parts, Look.ball(0.07), Color("d49b94"), Vector3(0.08, 0.34, -0.2))
	Look.part(_parts, Look.cyl(0.015, 0.03, 0.45, 5), Color("d49b94"), Vector3(0, 0.12, 0.38), Vector3(PI / 2.3, 0, 0))
	_eyes(Vector3(0, 0.27, -0.32), 0.035, 0.05)


func _spitter() -> void:
	var skin := Color("a3c23c")
	Look.part(_parts, Look.ball(0.3, 0.55), skin, Vector3(0, 0.3, 0))
	Look.part(_parts, Look.ball(0.2), skin.lightened(0.12), Vector3(0, 0.46, -0.3))
	Look.part(_parts, Look.ball(0.13), Color("e6f26a"), Vector3(0, 0.5, 0.12), Vector3.ZERO, 2.0)   # acid sac
	Look.part(_parts, Look.cone(0.1, 0.5), skin.darkened(0.1), Vector3(0, 0.22, 0.5), Vector3(PI / 2.2, 0, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-0.18, 0.18]:
			Look.part(_parts, Look.cyl(0.04, 0.05, 0.24, 6), skin.darkened(0.15), Vector3(sx * 0.22, 0.1, sz), Vector3(0, 0, sx * 0.5))
	_eyes(Vector3(0, 0.56, -0.4), 0.06, 0.09)


func _bloat() -> void:
	Look.part(_parts, Look.ball(0.5), Color("b9a35a"), Vector3(0, 0.52, 0))
	Look.part(_parts, Look.ball(0.28), Color("d8c46f"), Vector3(0.28, 0.72, 0.1))
	Look.part(_parts, Look.ball(0.22), Color("d8c46f"), Vector3(-0.25, 0.44, 0.2))
	Look.part(_parts, Look.ball(0.12), Color("b6e85a"), Vector3(0.0, 0.84, 0.2), Vector3.ZERO, 2.0)
	for i in 4:
		var a := TAU * i / 4.0
		Look.part(_parts, Look.cone(0.05, 0.5), Color("8f7e3c"), Vector3(cos(a) * 0.2, 0.22, sin(a) * 0.2), Vector3(PI, 0, 0))
	_eyes(Vector3(0, 0.62, -0.42), 0.09, 0.14)


func _mimic() -> void:
	var wood := Color("6b4a2c")
	Look.part(_parts, Look.box(Vector3(0.9, 0.5, 0.6)), wood, Vector3(0, 0.25, 0))
	Look.part(_parts, Look.box(Vector3(0.94, 0.06, 0.1)), Color("c9a44a"), Vector3(0, 0.3, -0.3))
	Look.part(_parts, Look.box(Vector3(0.84, 0.02, 0.5)), Color("8a1f2b"), Vector3(0, 0.505, 0))
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.5, 0.3)
	_parts.add_child(_lid)
	var lm := Look.part(_lid, Look.box(Vector3(0.92, 0.2, 0.62)), wood.lightened(0.05), Vector3(0, 0.1, -0.3))
	lm.set_meta(&"keep", true)
	var gold := Look.part(_lid, Look.box(Vector3(0.1, 0.12, 0.06)), Color("e0bb4e"), Vector3(0, 0.02, -0.62))
	gold.set_meta(&"keep", true)
	for i in 5:
		var tx := -0.32 + i * 0.16
		for row in [[_lid, Vector3(tx, -0.02, -0.55), PI], [_parts, Vector3(tx, 0.52, -0.25), 0.0]]:
			var t := Look.part(row[0], Look.cone(0.04, 0.16), Color("f2ecd8"), row[1], Vector3(row[2], 0, 0))
			t.set_meta(&"keep", true)
			_hidden.append(t)
	for sx in [-1.0, 1.0]:
		var e := Look.part(_lid, Look.ball(0.06), Color("0b0a0a"), Vector3(sx * 0.2, 0.22, -0.34))
		e.set_meta(&"keep", true)
		_hidden.append(e)
	for n in _hidden:
		n.visible = false


func _stalker() -> void:
	var skin := Color("c9c3b4")
	Look.part(_parts, Look.cyl(0.14, 0.2, 1.1, 8), skin, Vector3(0, 1.15, 0))
	Look.part(_parts, Look.ball(0.22, 0.34), skin, Vector3(0, 1.85, -0.05))
	for sx in [-1.0, 1.0]:
		Look.part(_parts, Look.cyl(0.04, 0.06, 1.3, 6), skin.darkened(0.1), Vector3(sx * 0.3, 1.0, 0), Vector3(0, 0, sx * 0.12))
		Look.part(_parts, Look.cyl(0.05, 0.08, 0.9, 6), skin.darkened(0.2), Vector3(sx * 0.11, 0.45, 0))
		Look.part(_parts, Look.cone(0.035, 0.34), Color("e8e4d6"), Vector3(sx * 0.35, 0.28, -0.02), Vector3(PI, 0, 0))
		Look.part(_parts, Look.ball(0.035), Color("ff3b2a"), Vector3(sx * 0.08, 1.9, -0.25), Vector3.ZERO, 3.0)


func _crown(crown_col := Color("d9b53a"), cape_col := Color("8a1f2b"), banner := false) -> void:
	# on the primitive body, or riding the model's head and back (which faces +Z in there)
	var on: Node3D = _parts
	var back: Node3D = _parts
	var at := Vector3(0, 2.5, -0.1) if faction == &"beast" else Vector3(0, 1.25, 0)
	var cape := Vector3(0, 1.45, 0.65) if faction == &"beast" else Vector3(0, 0.65, 0.35)
	var cloth := Vector3(1.3, 1.9, 0.08) if faction == &"beast" else Vector3(0.65, 0.9, 0.06)
	var wide := 1.0 if faction == &"beast" else 0.65
	if _model:
		on = _model.socket(&"Head")
		back = _model.socket(&"Spine2")
		at = Vector3(0, _model.head_top - 0.04, 0.02)
		cape = Vector3(0, -0.35 if banner else -0.6, -0.25 if banner else -0.42)
		cloth = Vector3(0.55, 0.95, 0.05) if banner else Vector3(0.95, 1.6, 0.06)
		wide = 0.55 if banner else 0.75
	Look.part(on, Look.cyl(0.27 * wide, 0.3 * wide, 0.14, 8), crown_col, at)
	for i in 5:
		var a := TAU * i / 5.0
		Look.part(on, Look.cone(0.05 * wide, 0.2), crown_col.lightened(0.15), at + Vector3(cos(a) * 0.25 * wide, 0.16, sin(a) * 0.25 * wide))
	Look.part(back, Look.box(cloth), cape_col, cape)
	if banner:
		Look.part(back, Look.cyl(0.02, 0.02, 1.1, 6), Props.WOOD_DARK, cape + Vector3(0, 0.45, -0.04))


func prompt(by: Node3D) -> String:
	if state == S.DEAD:
		return "[E] examine body"
	if disguised:
		return "[E] Open Chest"
	return super.prompt(by)


func interact(by: Node3D) -> void:
	if state == S.DEAD and by is Player:
		_examine_body(by as Player)
		return
	if disguised and by is Player:
		_reveal(true)
		grudge = by
		state = S.HUNT
		return
	super.interact(by)


## The chest is swapped for the creature it always was, a good deal bigger than the chest.
func _spring() -> bool:
	if not ResourceLoader.exists("%smimic.glb" % STATIC_DIR):
		return false
	_hidden.clear()
	if _lid:
		_parts.remove_child(_lid)     # so it is not measured as part of the body
		_lid.queue_free()
		_lid = null
	_use_static(&"mimic")
	if _model == null:
		return false
	_model.scale *= 1.5
	_model.height *= 1.5
	var full := _model.scale
	_model.scale = full * Vector3(1.0, 0.45, 1.0)
	create_tween().tween_property(_model, "scale", full, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return true


## A chest no more: the lid flies open, the teeth show, and it snaps at whoever got close.
func _reveal(ambush := false) -> void:
	if not disguised:
		return
	disguised = false
	if is_in_group(&"interact"):
		remove_from_group(&"interact")
	display_name = String(_def.get("name", "mimic"))
	sight = 15.0
	var sprung := _spring()
	_show_held.call_deferred()        # a frozen chest springs into a frozen mimic
	if not sprung:
		# no model for it: the chest opens its own lid and shows its own teeth
		for n in _hidden:
			n.visible = true
		if _lid:
			create_tween().tween_property(_lid, "rotation:x", 1.15, 0.1)
	Sfx.at(&"roar", global_position, 2.0, 1.45)
	world.noise(global_position, 14.0)
	_attack_cd = 0.25
	var p := world.get(&"player") as Player if world else null
	if p and is_instance_valid(p) and p.hp > 0.0 and (ambush or _flat_dist(p.global_position) < 3.2):
		grudge = p
		state = S.HUNT
		p.said.emit("IT'S A MIMIC!")
		p._shake = maxf(p._shake, 0.55)
		p.kick_fov(6.0)
		world.hitstop(0.20)
		# the bite itself, not just the lid
		if _model:
			_model.restart(&"attack", 1.6)
		_swing = 0.3
		var dir := (p.global_position - global_position)
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
		p.take_hit(6.0, self, dir * 5.0, &"cut")
		p.statuses.add(&"stuck", 1.8, 1, self)
		p.statuses.add(&"bleeding", 3.5, 1, self)


func idle_chatter() -> void:
	if _said_cd > 0.0:
		return
	if _def.get("chatter", false) and rng.randf() < 0.06:
		say(&"gold" if rng.randf() < 0.5 else &"gossip", 1.8)



## The tell: a growl, and the body rears back for the rest of the wind-up (see _animate).
func _is_heavy() -> bool:
	return bool(_def.get("heavy", false) or _def.get("shockwave", false) or _def.get("slam", false))


func anim_attack() -> void:
	if _model:
		_swings += 1
		var clip: StringName = &"heavy" if _def.get("heavy", false) else ([&"attack", &"slash"][_swings % 2] as StringName)
		_model.swing(clip, _windup)
	var sfx: StringName = _def.get("sfx_attack", &"snarl")
	var pitch := 1.0 if sfx == &"roar" else (1.2 if sfx == &"screech" else 1.15)
	var gain := 0.0 if sfx == &"roar" else (-3.0 if sfx == &"screech" else -2.0)
	Sfx.at(sfx, global_position, gain, pitch)


func anim_hit() -> void:
	_hurt = 0.28
	# a blow during a swing/recovery does not snap-cancel the attack animation
	if _model and _windup <= 0.0 and _recover <= 0.0:
		_model.restart(&"hit", 1.35, 0.0, 0.2)
	Babble.voice(voice_kind, "oof", global_position + Vector3.UP * head_height, voice_pitch, -2.0)


func anim_die() -> void:
	_death_toss()
	# a body that was drawn above its own feet (a bat, a bee) drops the rest of the way
	for n: Node3D in [_model, _static_model]:
		if n and n.position.y > 0.15:
			create_tween().tween_property(n, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _model == null:
		var tw := create_tween()
		tw.tween_property(self, ^"rotation:z", PI / 2, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		return
	rotation.x = 0.0
	_model.rotation = Vector3.ZERO
	if _model.anims.get_animation(&"death").length > 2.0:
		# the humanoid clip rears up for a second first: start where the fall begins
		_model.restart(&"death", 1.7, 1.0)
	else:
		_model.restart(&"death", 1.5)


## The killing blow carries the body: light things are flung and tumble, heavy ones stagger
## back a step and drop, fliers fall out of the air. A puff of dust where it lands.
func _death_toss() -> void:
	if world == null or not is_inside_tree():
		return
	var dir := _kill_push
	dir.y = 0.0
	var force := dir.length()
	if force < 0.01:
		dir = global_basis.z
		force = 3.0
	dir = dir.normalized()
	var weight := clampf(max_hp / 12.0, 0.6, 6.0) * (2.5 if _is_heavy() else 1.0)
	var dist := clampf(force * 0.6 / weight, 0.15, 3.4)
	var start := global_position
	var land := start
	for i in 8:
		var c := start + dir * dist * float(i + 1) / 8.0
		if not world.map.walkable(world.map.cell_of(c)):
			break
		land = c
	land.y = world.map.height_at(land)
	var hop := clampf(0.8 / weight, 0.1, 0.8)
	var secs := clampf(0.26 + start.distance_to(land) * 0.07 + (start.y - land.y) * 0.08, 0.22, 0.55)
	var spin := rng.randf_range(-1.4, 1.4) / weight
	var yaw := rotation.y
	_fly_h = 0.0
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		if not is_instance_valid(self):
			return
		var p := start.lerp(land, k)
		p.y = lerpf(start.y, land.y, k * k) + sin(k * PI) * hop
		global_position = p
		rotation.y = yaw + spin * k, 0.0, 1.0, secs)
	tw.tween_callback(func() -> void: _dust_puff(land, clampf(0.5 + weight * 0.25, 0.5, 1.6)))
	if weight < 2.5:
		# one small bounce and a skid
		var skid := land + dir * minf(0.4, dist * 0.2)
		if not world.map.walkable(world.map.cell_of(skid)):
			skid = land
		tw.tween_method(func(k: float) -> void:
			if not is_instance_valid(self):
				return
			var p := land.lerp(skid, k)
			p.y = land.y + sin(k * PI) * hop * 0.25
			global_position = p, 0.0, 1.0, 0.18)


## A cartoon puff of dust: a few soft balls that swell and fade.
func _dust_puff(at: Vector3, size: float) -> void:
	if world == null:
		return
	Sfx.at(&"land", at, -6.0 + size * 2.0, 1.25 - size * 0.2)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.78, 0.74, 0.68, 0.8)
	var root := Node3D.new()
	world.add_child(root)
	root.global_position = at + Vector3.UP * 0.12
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	var tw := root.create_tween().set_parallel(true)
	for i in 6:
		var mi := MeshInstance3D.new()
		mi.mesh = ball
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * float(i) / 6.0 + rng.randf() * 0.5
		var out := Vector3(cos(a), 0.0, sin(a))
		mi.position = out * 0.15 * size
		mi.scale = Vector3.ONE * 0.12 * size
		root.add_child(mi)
		tw.tween_property(mi, ^"position", out * 0.75 * size + Vector3.UP * rng.randf_range(0.05, 0.3) * size, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(mi, ^"scale", Vector3.ONE * 0.45 * size, 0.5).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, ^"albedo_color:a", 0.0, 0.55).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(root.queue_free)


## Held still by ice, stone or paralysis (Creature._show_held); dazed ones stagger.
func status_started(id: StringName) -> void:
	super(id)
	if _model == null or state == S.DEAD or not statuses.flag(&"cannot_act"):
		return
	if id == &"dazed":
		_model.play(&"stagger")
	else:
		_model.anims.pause()


func status_ended(id: StringName) -> void:
	super(id)
	if _model and state != S.DEAD and not statuses.flag(&"cannot_act") and not _model.anims.is_playing():
		_model.anims.play()


func _physics_process(delta: float) -> void:
	if state != S.DEAD:
		_hoist(delta)
	var after := float(_def.get("enrage_after", 0.0))
	if after > 0.0 and state == S.HUNT and is_instance_valid(grudge) and not statuses.flag(&"cannot_act"):
		_fought += delta
		if _fought >= after:
			_go_berserk()
	if state != S.DEAD and has_meta(&"regen_rate") and not statuses.has(&"burning"):
		hp = minf(max_hp, hp + float(get_meta(&"regen_rate")) * delta)
	_buff_cd -= delta
	_shot_cd -= delta
	_oil_cd -= delta
	_aura_cd -= delta
	if state != S.DEAD and _aura_cd <= 0.0 and _def.has("aura_inflict") and not statuses.flag(&"cannot_act") and world and world.has_method(&"player_alive") and world.player_alive():
		var aura: Array = _def.aura_inflict
		if _flat_dist(world.player.global_position) <= float(aura[2]):
			_aura_cd = 0.85
			world.player.statuses.add(aura[0], float(aura[1]), 1, self)
	super(delta)
	_separate(delta)
	if state != S.DEAD and world and world.has_meta(&"sanctuary") and not bool(_def.get("boss", false)):
		var sanc: Dictionary = world.get_meta(&"sanctuary")
		if Time.get_ticks_msec() / 1000.0 < float(sanc.get("until", 0.0)):
			var sp: Vector3 = sanc.pos
			var off := Vector2(global_position.x - sp.x, global_position.z - sp.z)
			var want := float(sanc.r) + hit_radius
			if off.length() < want:
				var push := (off.normalized() if off.length_squared() > 0.0001 else Vector2(0, 1)) * want
				global_position.x = sp.x + push.x
				global_position.z = sp.z + push.y
	_submerge(delta)
	_settle(delta)
	if state == S.DEAD and _examine_tag != null and is_instance_valid(_examine_tag):
		var p: Player = world.player if world and world.get(&"player") else null
		var show_tag: bool = p != null and is_instance_valid(p) and p.hp > 0.0 and not p.in_combat() and (_parts == null or _parts.visible) \
			and not SpellCircle.showing() and not DeathFlow.active and not CompareCard.open_now \
			and _flat_dist(p.global_position) <= interact_reach
		_examine_tag.visible = show_tag
		if show_tag:
			_examine_tag.text = "[%s] Examine" % Options.btn_short(&"examine")
			_examine_tag.modulate = Color("ffd875") if p.nearest_corpse() == self else Color(0.90, 0.86, 0.74, 0.82)
	if _guard_shield and state != S.DEAD:
		_guard(delta)
	if state != S.DEAD and _def.get("ignites_floor", false) and world and world.get(&"sim"):
		var c := cell()
		var t: int = world.map.at(c)
		var surf: StringName = world.sim.surface_at(c)
		if t == DungeonMap.T.GRASS or t == DungeonMap.T.HAY or surf == &"oil" or surf == &"web" or world.sim.gas_at(c) > 0.18:
			world.sim.ignite(c, 3)


## A shield-bearer with someone near brings the shield round in front and squares up behind
## it. It drops while they swing and recover: that, or their back, is the opening.
func _guard(delta: float) -> void:
	var want := state == S.HUNT and is_instance_valid(grudge) and _flat_dist(grudge.global_position) < 7.0 \
		and _windup <= 0.0 and _recover <= 0.0 and not statuses.flag(&"cannot_act")
	_guard_up = move_toward(_guard_up, 1.0 if want else 0.0, delta * 5.0)
	_guard_shield.visible = _guard_up > 0.05
	if not _guard_shield.visible:
		return
	var tall: float = _model.height if _model else 1.3
	var side := Vector3(-0.45, tall * 0.4, -0.1)
	var front := Vector3(-0.06, tall * 0.46, -0.48)
	_guard_shield.position = side.lerp(front, _guard_up)
	_guard_shield.rotation.y = lerpf(PI * 0.5, PI, _guard_up)
	_guard_shield.scale = Vector3.ONE * lerpf(1.0, 1.75, _guard_up)
	if want and not _moving:
		_face(grudge.global_position, delta * 0.9)


## A blow caught on the shield: it rocks back, throws sparks and says so.
func _show_block() -> void:
	Sfx.at(&"crate", global_position, 3.0, 1.6)
	if world == null or not is_inside_tree():
		return
	var at := global_position + Vector3.UP * head_height * 0.6 - global_basis.z * 0.7
	var sparks := Runics.sparks(Color("ffe08a"), 18, 0.35)
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.initial_velocity_min = 1.5
	sparks.initial_velocity_max = 4.0
	world.add_child(sparks)
	sparks.global_position = at
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)
	var word := Label3D.new()
	word.text = "BLOCKED"
	word.font = GameTheme.TITLE
	word.font_size = 64
	word.pixel_size = 0.005
	Look.lettering(word)
	word.outline_size = 18
	word.outline_modulate = Color(0.02, 0.02, 0.03)
	word.modulate = Color("cfe6ff")
	word.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	world.add_child(word)
	word.global_position = at + Vector3.UP * 0.4
	var tw := word.create_tween().set_parallel()
	tw.tween_property(word, ^"position:y", word.position.y + 0.7, 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_property(word, ^"modulate:a", 0.0, 0.6).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(word.queue_free)
	if _guard_shield:
		var jolt := _guard_shield.create_tween()
		jolt.tween_property(_parts, ^"position:z", 0.14, 0.05)
		jolt.tween_property(_parts, ^"position:z", 0.0, 0.15)


## A flier that is asleep, felled or held does not stay hung in the air: it comes down to the
## floor, and climbs again once it can.
func _settle(delta: float) -> void:
	if not _tac.has("high") or state in [S.DEAD, S.FLYING] or world == null:
		return
	var grounded := state in [S.SLEEP, S.DOWN, S.STUNNED, S.SURRENDER, S.CAPTIVE] or statuses.flag(&"cannot_act")
	# the body is drawn well above its own feet, so that has to come down too
	var drawn: Node3D = _model if _model else _static_model
	if drawn:
		drawn.position.y = move_toward(drawn.position.y, 0.0 if grounded else _body_lift, delta * 4.0)
	if grounded:
		_fly_h = move_toward(_fly_h, 0.0, delta * 7.0)
	elif not _moving:
		_fly_h = move_toward(_fly_h, float(_tac.get("high", 0.0)), delta * 3.0)
	global_position.y = _ground_y()


## The chest swells and settles as a sleeper's does (quick in, slow out), and a Z drifts up
## with each breath.
func _breathe_asleep(delta: float) -> void:
	if _awake_scale == Vector3.ZERO:
		_awake_scale = _model.scale
		_breath = rng.randf()
	var was := _breath
	_breath = fposmod(_breath + delta / 3.2, 1.0)
	var puff := smoothstep(0.0, 0.38, _breath) - smoothstep(0.45, 1.0, _breath)
	_model.scale = _awake_scale * Vector3(1.0 + 0.045 * puff, 1.0 + 0.11 * puff, 1.0 + 0.06 * puff)
	if was < 0.4 and _breath >= 0.4:
		_snore_z()


func _snore_z() -> void:
	var p: Player = world.player
	if not is_instance_valid(p) or _flat_dist(p.global_position) > 22.0:
		return
	for i in 2:
		var z := Label3D.new()
		z.text = "Z" if i == 0 else "z"
		z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		z.font_size = 96 if i == 0 else 72
		z.outline_size = 22
		z.pixel_size = 0.0035
		Look.lettering(z)
		z.modulate = Color(0.78, 0.9, 1.0, 0.0)
		z.outline_modulate = Color(0.08, 0.06, 0.16, 0.0)
		world.add_child(z)
		z.global_position = global_position + Vector3(0.15, head_height * 0.55 + 0.2, 0.0)
		var rise := z.global_position + Vector3(rng.randf_range(0.2, 0.55), 1.0 + rng.randf() * 0.3, rng.randf_range(-0.2, 0.2))
		var tw := z.create_tween()
		tw.tween_interval(i * 0.35)
		tw.tween_property(z, ^"global_position", rise, 1.9).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(z, ^"scale", Vector3.ONE * 1.45, 1.9).from(Vector3.ONE * 0.5)
		tw.parallel().tween_property(z, ^"modulate:a", 1.0, 0.35)
		tw.parallel().tween_property(z, ^"outline_modulate:a", 0.9, 0.35)
		tw.parallel().tween_property(z, ^"modulate:a", 0.0, 0.6).set_delay(1.3)
		tw.parallel().tween_property(z, ^"outline_modulate:a", 0.0, 0.6).set_delay(1.3)
		tw.tween_callback(z.queue_free)


func _animate_model(delta: float) -> void:
	_hurt -= delta
	for p in _pupils:
		var base: Vector3 = p.get_meta(&"base", p.position)
		var want := base.x + sin(Time.get_ticks_msec() * 0.003 + rng.seed) * 0.008
		p.position.x = lerpf(p.position.x, want, minf(1.0, delta * 8.0))
	if state == S.DEAD:
		return
	_parts.position.x = 0.0
	# lean into turns and into the run, so the clips don't look like they ride on rails
	var yaw_rate := wrapf(rotation.y - _last_yaw, -PI, PI) / maxf(delta, 0.001)
	_last_yaw = rotation.y
	var flier := _tac.has("high")
	var bank := clampf(-yaw_rate * (0.14 if flier else 0.06), -0.5, 0.5) if _moving else 0.0
	var tilt := (0.14 if state in [S.HUNT, S.FLEE, S.PANIC] else 0.05) if _moving else 0.0
	if flier and _tac_phase == &"dart":
		tilt = 0.45
	_model.rotation.z = lerpf(_model.rotation.z, bank, minf(1.0, delta * 6.0))
	_model.rotation.x = lerpf(_model.rotation.x, -tilt, minf(1.0, delta * 5.0))
	if state == S.SLEEP:
		if not _asleep:
			_asleep = true
			_model.pose_end(&"knockdown")
		_breathe_asleep(delta)
		return
	if _asleep:
		_model.scale = _awake_scale
		# heave up off the floor, not a hop
		_asleep = false
		_hurt = 0.4
		_model.play(&"guard", 1.0, 0.45)
		return
	if state == S.FLYING:
		_model.play(&"stagger", 1.5)
	elif _windup > 0.0:
		# the swing is playing; it also trembles with it
		_parts.position.x = sin(Time.get_ticks_msec() * 0.06) * 0.02 * (1.0 - _windup / maxf(windup_time, 0.01))
	elif _hurt > 0.0 or _recover > 0.0:
		# Smoothly cross-fade into guard/idle once a one-shot blow or flinch finishes instead of freezing on end frame
		if not _model.anims.is_playing():
			_model.play(&"guard" if state == S.HUNT else &"idle", 1.0, 0.32)
	elif state == S.STUNNED:
		_model.play(&"stagger")
	elif _moving:
		var pace := speed * statuses.mod(&"speed")
		var hip := _model.height * 0.36
		if state in [S.HUNT, S.PANIC, S.FLEE, S.FOLLOW]:
			_model.play(&"run", clampf(pace * (1.6 if state in [S.PANIC, S.FLEE] else 1.0) / (hip * 4.2), 0.7, 2.2))
		else:
			_model.play(&"walk", clampf(pace / (hip * 2.4), 0.7, 2.2))
	elif flier:
		# hovering is still flying: the wings never stop
		_model.play(&"walk", 1.1)
	else:
		_model.play(&"guard" if state == S.HUNT else &"idle")


func _animate(delta: float) -> void:
	if _model:
		_animate_model(delta)
		return
	_swing -= delta
	_hurt -= delta
	if state == S.DEAD:
		return
	# googly eyes: pupils roll about with movement, and lock on to a target
	var look_dir := Vector3(sin(Time.get_ticks_msec() * 0.003 + rng.seed) * 0.4, 0, 0)
	for p in _pupils:
		var base: Vector3 = p.get_meta(&"base", p.position)
		var want := base.x + look_dir.x * 0.03 + (sin(_walk_phase * 2.0) * 0.02 if _moving else 0.0)
		p.position.x = lerpf(p.position.x, want, minf(1.0, delta * 8.0))
	var squash := 1.0
	var bob := 0.0
	if state == S.SLEEP:
		squash = 1.0 + sin(Time.get_ticks_msec() * 0.002) * 0.04
		_parts.rotation.z = lerpf(_parts.rotation.z, 0.5, delta * 2.0)
	else:
		_parts.rotation.z = lerpf(_parts.rotation.z, sin(_walk_phase) * 0.12 if _moving else 0.0, minf(1.0, delta * 10.0))
	if _moving:
		bob = absf(sin(_walk_phase)) * (0.06 if faction == &"beast" and _def.get("model", &"") == &"ogre" else 0.12)
	if _windup > 0.0:
		# rearing back, swelling, shaking with it: you can see it coming
		var t := 1.0 - _windup / maxf(windup_time, 0.01)
		_parts.rotation.x = lerpf(_parts.rotation.x, 0.55 * minf(t * 2.0, 1.0), minf(1.0, delta * 14.0))
		squash = 1.0 + 0.12 * t
		_parts.position.x = sin(Time.get_ticks_msec() * 0.06) * 0.03 * t
	elif _swing > 0.0:
		_parts.rotation.x = -sin((0.3 - _swing) / 0.3 * PI) * 0.9
		_parts.position.x = 0.0
	elif _recover > 0.0:
		# winded after the swing: hunched over, open to a hit
		_parts.rotation.x = lerpf(_parts.rotation.x, -0.25, minf(1.0, delta * 8.0))
	else:
		_parts.rotation.x = lerpf(_parts.rotation.x, 0.0, minf(1.0, delta * 10.0))
	if _hurt > 0.0:
		squash = 0.8
	_parts.position.y = bob + _lift
	_parts.scale = _parts.scale.lerp(Vector3(1.0 / sqrt(squash), squash, 1.0 / sqrt(squash)) * _size, minf(1.0, delta * 12.0))


# --- what makes each one itself ------------------------------------------------------------------

func _decide() -> void:
	if disguised:
		# still a chest: it waits for someone to come close
		var foe := _spot_foe()
		if foe:
			_set_grudge(foe)
		return
	if state == S.HUNT and is_instance_valid(grudge):
		if grudge is Creature and not (grudge as Creature).alive():
			grudge = null
			state = S.IDLE
			return
		# A visible player wins. A nearer monster does not keep them duelling.
		if grudge != world.player and _windup <= 0.0 and _recover <= 0.0 and _player_is_the_quarry():
			_set_grudge(world.player)
		_item_cd = maxf(0.0, _item_cd - _think)
		if _windup <= 0.0 and _recover <= 0.0 and _try_steal():
			return
		if carried_item != &"" and _item_cd <= 0.0:
			if _try_use_carried_item():
				return
		if hp < max_hp * flee_below():
			state = S.FLEE
			say(&"scared")
			return
		if _def.has("buff") and _buff_cd <= 0.0 and _windup <= 0.0 and _recover <= 0.0:
			if _try_buff():
				return
		var role: StringName = _def.get("role", &"melee")
		if role == &"ranged" or role == &"caster":
			_decide_ranged()
			return
		if _def.has("projectile") and _shot_cd <= 0.0 and _attack_cd <= 0.0 and _windup <= 0.0 and _recover <= 0.0:
			var d := _flat_dist(grudge.global_position)
			var r: Array = _def.get("range", [4.0, 10.0])
			if d >= float(r[0]) and d <= float(r[1]) and world.line_of_sight(cell(), world.map.cell_of(grudge.global_position)):
				_shot_cd = float(_def.get("shoot_cd", 4.5))
				_start_ranged_windup()
				return
		if not _tac.is_empty():
			_tactic_decide()
			return
	elif not _tac.is_empty() and _tac_phase != &"":
		_end_dart()
		_tac_phase = &""
	super()


func _set_grudge(n: Node3D) -> void:
	var fresh := grudge != n
	if fresh and n != null and _def.get("howl", false) and not _howled:
		_howl(n)
	super(n)
	if disguised:
		_reveal()


func hear(at: Vector3, loudness: float) -> void:
	if disguised:
		return
	super(at, loudness)


func _player_is_the_quarry() -> bool:
	var p: Node3D = world.player
	return faction != &"player" and (hostile_to.has(&"player") or FactionsData.are_hostile(faction, &"player")) and world.player_alive() and _sees(p)


func _spot_foe() -> Node3D:
	if _player_is_the_quarry():
		return world.player
	# Other creatures only from this monster's own list or a personal grudge.
	# The faction table made nearly every kind hunt every other kind.
	var best: Node3D = null
	var best_d := sight
	for c: Creature in world.creatures:
		if c == self or not c.alive():
			continue
		if hostile_to.has(c.faction) or hostile_to.has(c):
			var d := _flat_dist(c.global_position)
			if d < best_d and _sees(c):
				best_d = d
				best = c
	return best


func _try_use_carried_item() -> bool:
	if carried_item == &"":
		return false
	var def := Defs.item(carried_item)
	if def.is_empty():
		return false
	if carried_item in [&"brew", &"healing"] and hp < max_hp * 0.42:
		carried_item = &""
		_item_cd = 6.0
		Effects.apply(def.get("on_drink", []), EffectCtx.make(world, self, self, global_position))
		say(&"happy" if Babble.TOPICS.has(&"happy") else &"gossip", 1.2)
		return true
	if carried_item == &"firebomb" and is_instance_valid(grudge):
		var d := _flat_dist(grudge.global_position)
		if d >= 3.5 and d <= 9.0:
			carried_item = &""
			_item_cd = 6.0
			Spit.shoot(world, global_position + Vector3.UP * head_height * 0.65, grudge.global_position + Vector3.UP, 6.0, self, &"firebomb")
			return true
	return false


func take_hit(amount: float, from: Node3D, push := Vector3.ZERO, kind_of_hit := &"blunt", poise_dmg := -1.0, zone := &"body", props: Array = []) -> void:
	# a charmed one sometimes steps out from under a blow
	if state != S.DEAD and not statuses.flag(&"cannot_act") and rng.randf() < float(get_meta(&"evade", 0.0)):
		if world and world.get(&"player") and from == world.player:
			world.player.said.emit("%s slips aside!" % display_name)
		return
	_kill_push = push
	_last_hit_kind = kind_of_hit
	_last_hit_thrown = &"thrown" in props or (from is Pickup)
	if push.length() < 0.01 and from != null and is_instance_valid(from):
		_kill_push = (global_position - from.global_position).normalized() * 3.0
	if disguised:
		_reveal()
	amount *= float((_def.get("resist", {}) as Dictionary).get(kind_of_hit, 1.0))
	if faction == &"construct" and kind_of_hit == &"shock":
		amount *= 2.0
		stagger(1.5)
	if _def.has("frontal_mult") and from != null:
		var vulnerable := state in [S.STUNNED, S.SLEEP, S.FLYING, S.DOWN, S.SURRENDER] or _recover > 0.0 or statuses.flag(&"cannot_act")
		if not vulnerable:
			var to_from := from.global_position - global_position
			to_from.y = 0.0
			var fwd := -global_basis.z
			fwd.y = 0.0
			if to_from.length() > 0.01 and fwd.length() > 0.01 and fwd.normalized().dot(to_from.normalized()) > 0.25:
				amount *= float(_def.frontal_mult)
				push *= 0.5
				if _guard_shield:
					_show_block()
				else:
					Sfx.at(&"crate", global_position, -2.0, 1.4)
	super(amount, from, push, kind_of_hit, poise_dmg, zone, props)
	if _def.get("retaliate_acid", false) and from != null and is_instance_valid(from) and kind_of_hit in [&"cut", &"blunt", &"pierce"] and global_position.distance_to(from.global_position) <= 3.4:
		if from.has_method(&"take_hit"):
			from.take_hit(2.5, self, Vector3.ZERO, &"acid")
		if from.get(&"statuses") != null:
			from.statuses.add(&"weakened", 6.0, 1, self)
		if world and world.get(&"player") and from == world.player:
			world.player.said.emit("Acid splashes back across your weapon! You feel weakened.")
		Sfx.at(&"spit", global_position, -2.0, 1.2)
	if state == S.DEAD:
		return
	# pulled apart: two come away at three quarters, half and a quarter of its life
	while _def.has("sheds") and _shed < 3 and hp <= max_hp * (0.75 - 0.25 * _shed):
		_shed += 1
		_split.call_deferred(_def.sheds)
	var enrage := float(_def.get("enrage_below", 0.0))
	if enrage > 0.0 and hp <= max_hp * enrage:
		_go_berserk()
	if _def.get("drop_oil_on_hurt", false) and _oil_cd <= 0.0 and world and world.get(&"sim"):
		_oil_cd = 4.0
		Effects.apply([{"do": &"puddle", "type": &"oil", "radius": 1.0, "secs": 60.0}], EffectCtx.make(world, self, null, global_position))
	if _def.get("summon_waves", false) and _wave < 2 and hp < max_hp * [0.66, 0.33][_wave]:
		_wave += 1
		_summon()


## Two smaller ones burst out of this one and come for whoever it was after.
func _split(into: StringName) -> void:
	if world == null or not is_inside_tree():
		return
	Sfx.at(&"crate", global_position, 2.0, 0.55)
	world.noise(global_position, 12.0)
	var side := global_basis.x
	for i in 2:
		var at := global_position + side * (hit_radius + 0.4) * (1.0 if i == 0 else -1.0)
		var cell_at: Vector2i = world.map.cell_of(at)
		if not world.map.walkable(cell_at):
			cell_at = cell()
			at = global_position
		var piece: Monster = world._monster(cell_at, into)
		piece.global_position = global_position
		piece.faction = faction
		piece.grudge = grudge if is_instance_valid(grudge) else world.player
		piece.state = S.HUNT
		var full: Vector3 = piece._parts.scale
		piece._parts.scale = full * 0.15
		var tw := piece.create_tween().set_parallel()
		tw.tween_property(piece, ^"global_position", at, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(piece._parts, ^"scale", full, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if world.player:
		world.player.said.emit("The %s comes apart!" % display_name)


## Levitating, a thing that cannot fly hangs helpless off the floor.
func _hoist(delta: float) -> void:
	var up := _fly_h <= 0.0 and statuses.has(&"levitating")
	if not up and _lift <= 0.0:
		return
	_lift = move_toward(_lift, 1.1 if up else 0.0, delta * 2.2)
	_parts.position.y = _lift + (sin(Time.get_ticks_msec() * 0.003) * 0.09 if up else 0.0)


## For good: faster, harder, bigger, red all over, and it says so.
func _go_berserk() -> void:
	if state == S.DEAD or statuses.has(&"berserk"):
		return
	statuses.add(&"berserk", 9999.0, 1, self)
	Sfx.at(&"roar", global_position, 2.0, 1.35)
	say(&"angry", 1.5)
	Look.rage(body if body else self, true)
	create_tween().tween_property(_parts, "scale", Vector3.ONE * _size * 1.18, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if world and world.player:
		world.player.said.emit("The %s goes BERSERK!" % display_name)


func hurt(amount: float, kind_of_hit: StringName, source: Node3D = null) -> void:
	amount *= float((_def.get("resist", {}) as Dictionary).get(kind_of_hit, 1.0))
	if amount <= 0.0:
		return
	super(amount, kind_of_hit, source)


## Stays at range, sidesteps, and shoots on a tell.
func _decide_ranged() -> void:
	var d := _flat_dist(grudge.global_position)
	var sees: bool = world.line_of_sight(cell(), world.map.cell_of(grudge.global_position))
	if d > sight * 1.5 or not is_instance_valid(grudge):
		grudge = null
		state = S.IDLE
		return
	var r: Array = _def.get("range", [4.0, 11.0])
	var range_min := float(r[0])
	var range_max := float(r[1])
	if d < range_min:
		# too close: back off, and shoot if cornered
		_circling = 0.0
		var away := global_position - grudge.global_position
		away.y = 0.0
		var spot: Vector2i = world.map.cell_of(global_position + away.normalized() * 5.0)
		if world.map.walkable(spot):
			go_to(spot)
		elif d <= reach and _attack_cd <= 0.0 and _recover <= 0.0 and _windup <= 0.0:
			_start_ranged_windup()
		return
	if not sees or d > range_max:
		_circling = 0.0
		go_to(world.map.cell_of(grudge.global_position))
		return
	if _circling == 0.0 or rng.randf() < 0.25:
		_circling = 1.0 if rng.randf() < 0.5 else -1.0
	if _attack_cd <= 0.0 and _recover <= 0.0 and _windup <= 0.0:
		_start_ranged_windup()


func _start_ranged_windup() -> void:
	_pending_shot = true
	_windup = windup_time / statuses.mod(&"attack_speed")
	_attack_cd = _windup + recover_time + float(_def.get("shot_gap", 0.8)) + rng.randf() * 0.8
	_moving = false
	_show_alert(true)
	if _model:
		anim_attack()
	else:
		Sfx.at(_def.get("sfx_attack", &"screech"), global_position, -4.0, 1.5)


func _try_buff() -> bool:
	var buff: Dictionary = _def.get("buff", {})
	var max_range := float(buff.get("range", 9.0))
	var factions: Array = buff.get("factions", [faction])
	var wake: bool = buff.get("wake", false)
	var all_allies: bool = buff.get("all", false)
	var status_list: Array = buff.get("statuses", [&"strong"])
	var candidates: Array[Creature] = []
	for c: Creature in world.creatures:
		if c == self or not c.alive() or c.get(&"disguised"):
			continue
		if not (c.faction in factions):
			continue
		if _flat_dist(c.global_position) > max_range:
			continue
		if wake and c.state == S.SLEEP:
			c.state = S.HUNT if is_instance_valid(grudge) else S.IDLE
			if is_instance_valid(grudge):
				c.grudge = grudge
		candidates.append(c)
	if candidates.is_empty():
		return false
	var applied := false
	var col: Color = buff.get("color", Color(0.65, 0.4, 1.0))
	if all_allies:
		for c: Creature in candidates:
			for st: StringName in status_list:
				c.statuses.add(st, -1.0, 1, self)
			_buff_flash(c.global_position, col)
		applied = true
	else:
		var chosen: Creature = candidates[rng.randi() % candidates.size()]
		var pick: StringName = status_list[0]
		for st: StringName in status_list:
			if not chosen.statuses.has(st):
				pick = st
				break
		if status_list.size() > 1 and chosen.statuses.has(pick):
			pick = status_list[rng.randi() % status_list.size()]
		chosen.statuses.add(pick, -1.0, 1, self)
		_buff_flash(chosen.global_position, col)
		applied = true
	if not applied:
		return false
	_buff_cd = float(buff.get("cd", 7.0))
	_moving = false
	_recover = 0.35
	if _model:
		_model.restart(&"attack", 1.2)
	if wake:
		Sfx.at(&"roar", global_position, 1.0, 1.15)
		world.noise(global_position, 16.0)
		say(&"angry", 1.8)
	else:
		Sfx.at(&"perk", global_position, -2.0, 1.1)
	_buff_flash(global_position, col)
	return true


func _buff_flash(at: Vector3, col: Color) -> void:
	var ctx := EffectCtx.make(world, self, null, at)
	Effects.apply([{"do": &"light", "color": col, "radius": 4.5, "secs": 0.6}], ctx)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.65
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(col.r, col.g, col.b, 0.75)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring.material_override = rm
	ring.position = at + Vector3.UP * 0.25
	world.add_child(ring)
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "position:y", at.y + 1.3, 0.45)
	tw.tween_property(ring, "scale", Vector3(1.8, 1.0, 1.8), 0.45)
	tw.tween_property(rm, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(ring.queue_free)


func _strike() -> void:
	# what hits you leaves a mark too, in an angry red
	var up := head_height * 0.75 if head_height > 0.0 else 1.0
	Streak.sweep(self, Vector3(0, up, 0), -0.4 if rng.randf() < 0.5 else 0.4, 0.0, 1.2, -1.2, reach + hit_radius * 0.5, Color("ff5a3c"), 0.26)
	if _pending_shot:
		_pending_shot = false
		_show_alert(false)
		_recover = recover_time
		if is_instance_valid(grudge):
			if _def.get("lays_web", false):
				_lay_web(grudge.global_position)
			else:
				var lead := Vector3.ZERO
				if grudge is CharacterBody3D:
					lead = (grudge as CharacterBody3D).velocity * float(_def.get("lead", 0.2))
				var proj: StringName = _def.get("projectile", &"spit")
				var from_h := 0.7 if kind == &"spitter" else head_height * 0.65
				Spit.shoot(world, global_position + Vector3.UP * from_h, grudge.global_position + Vector3.UP * 1.0 + lead, damage * statuses.mod(&"dmg_out"), self, proj)
		return
	if _def.get("burst_on_strike", false):
		# it simply bursts on you
		_show_alert(false)
		die(grudge)
		return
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
	var knock := float(_def.get("knock", 3.0))
	var melee_kind: StringName = _def.get("melee_kind", &"blunt")
	var dealt := damage * statuses.mod(&"dmg_out")
	if grudge.has_method(&"take_hit"):
		grudge.take_hit(dealt, self, dir.normalized() * knock, melee_kind)
	if _def.get("drain", false):
		heal(dealt * 0.5)
	if _def.has("inflict") and is_instance_valid(grudge) and grudge.get(&"statuses") != null:
		grudge.statuses.add(_def.inflict[0], float(_def.inflict[1]), 1, self)
	if _def.get("grab", false) and is_instance_valid(grudge) and float(grudge.get(&"hp")) > 0.0:
		_grab(grudge)
	if melee_kind == &"fire" and is_instance_valid(grudge) and grudge.has_method(&"set_burning"):
		grudge.set_burning(true)


func _lunge_forward() -> void:
	var step_dist := float(_def.get("lunge", 0.5))
	var fwd := -global_basis.z
	fwd.y = 0.0
	var dir := fwd.normalized()
	var mid := global_position + dir * (step_dist * 0.5)
	var step := global_position + dir * step_dist
	if world.map.walkable(world.map.cell_of(mid)) and world.map.walkable(world.map.cell_of(step)):
		global_position = step
	elif world.map.walkable(world.map.cell_of(mid)):
		global_position = mid
	_swing = 0.3
	if _def.get("slam", false):
		Sfx.at(&"slam", global_position - global_basis.z * 1.5, -2.0, 0.9)
	if _def.get("shockwave", false):
		_shockwave()


## The slam sends a ring across the floor: jump it, roll it, or be far away.
func _shockwave() -> void:
	world.noise(global_position, 22.0)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(1.0, 0.55, 0.2, 0.6)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring.material_override = rm
	ring.position = Vector3(global_position.x, global_position.y + 0.1, global_position.z)
	world.add_child(ring)
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector3(6.0, 1.0, 6.0), 0.5)
	tw.tween_property(rm, "albedo_color:a", 0.0, 0.5)
	tw.chain().tween_callback(ring.queue_free)
	var p: Player = world.player
	if is_instance_valid(p) and p.hp > 0.0:
		var d := _flat_dist(p.global_position)
		if d > reach + 0.4 and d < 5.6 and p.global_position.y - global_position.y < 0.8:
			if p.is_dodging():
				p.dodged(self)
			else:
				p.take_hit(damage * 0.6, self, (p.global_position - global_position).normalized() * 6.0)


func _summon() -> void:
	_interrupt(1.1)
	Sfx.at(&"roar", global_position, 3.0, 0.7)
	world.noise(global_position, 30.0)
	var made := 0
	for t in 30:
		if made >= 3:
			break
		var a := rng.randf() * TAU
		var spot: Vector2i = world.map.cell_of(global_position + Vector3(cos(a), 0, sin(a)) * rng.randf_range(3.0, 6.0))
		if world.map.walkable(spot):
			var g: Monster = world._monster(spot, &"goblin")
			g.grudge = world.player
			g.state = S.HUNT
			made += 1


## One howl. Allies are pointed at the same grudge directly, so they do not howl too.
func _howl(target: Node3D) -> void:
	_howled = true
	if world == null:
		return
	world.noise(global_position, 16.0)
	Sfx.at(&"snarl", global_position)
	if world.player:
		world.player.said.emit("A howl rolls through the cavern. The pack hears it.")
	for c: Creature in world.creatures:
		if c == self or not c.alive() or c.faction != faction:
			continue
		if _flat_dist(c.global_position) > 16.0:
			continue
		c.grudge = target
		if c.state != S.FLYING:
			c.state = S.HUNT


## Snatch one loose thing, or a handful of gold, then run. Kill it to get the haul back.
func _try_steal() -> bool:
	if _stolen or not _def.get("steal", false) or not (grudge is Player):
		return false
	if _flat_dist(grudge.global_position) > reach + 0.5:
		return false
	var p := grudge as Player
	var uid := -1
	for s: ItemStack in p.pack.stacks:
		if s.id == &"key":
			continue
		var cat: StringName = s.def().get("cat", &"")
		if cat in [&"weapon", &"armour", &"wand", &"charm"]:
			continue
		uid = s.uid
		break
	if uid >= 0:
		var taken := p.pack.take(uid, 1)
		if taken == null:
			return false
		_stolen = true
		_stolen_stack = taken
		state = S.FLEE
		p.said.emit("It stole your %s!" % Run.display_name(taken))
		return true
	if p.gold >= 5:
		var chunk := mini(p.gold, maxi(5, int(p.gold / 4)))
		p.gold -= chunk
		_stolen = true
		_stolen_gold = chunk
		state = S.FLEE
		p.said.emit("It snatches %d gold and runs." % chunk)
		return true
	return false


func _lay_web(at: Vector3) -> void:
	if world == null or world.sim == null or world.map == null:
		return
	var target: Vector2i = world.map.cell_of(at)
	world.sim.add_surface(target, &"web", 25.0)
	var mid := cell() + (target - cell()) / 2
	if mid != cell() and mid != target and world.map.walkable(mid):
		world.sim.add_surface(mid, &"web", 25.0)


func _grab(victim: Node3D) -> void:
	if victim.get(&"statuses") != null:
		victim.statuses.add(&"stuck", 2.5, 1, self)
	var pull := global_position - victim.global_position
	pull.y = 0.0
	if pull.length_squared() > 0.04 and victim.has_method(&"shove"):
		victim.shove(pull.normalized() * 4.5)
	if victim is Player:
		(victim as Player).said.emit("It grabs you and hauls you in.")


func _submerge(delta: float) -> void:
	if state == S.DEAD or not _def.get("submerge", false) or world == null or world.map == null:
		return
	_submerge_t -= delta
	if _submerge_t > 0.0:
		return
	_submerge_t = 1.0
	if hp >= max_hp:
		return
	var c := cell()
	var wet := false
	var t: int = world.map.at(c)
	if t == DungeonMap.T.WATER or t == DungeonMap.T.DEEP_WATER:
		wet = true
	elif world.sim:
		var surf: StringName = world.sim.surface_at(c)
		wet = surf == &"water" or surf == &"deep_water"
	if wet:
		heal(2.0)


func _drop_stolen() -> void:
	if world == null:
		return
	if _stolen_stack != null and world.has_method(&"_loot"):
		var cat: StringName = _stolen_stack.def().get("cat", &"")
		var loot_kind := &"weapon" if cat == &"weapon" else (&"armor" if cat == &"armour" else &"consumable")
		var loot: Loot = world._loot(loot_kind, _stolen_stack.id, cell())
		if loot:
			loot.stack = _stolen_stack
		_stolen_stack = null
	if _stolen_gold > 0:
		var pile := Pickup.wrap(world, Props.gold())
		pile.purse = _stolen_gold
		world.add_child(pile)
		pile.global_position = world.map.world_of(cell()) + Vector3.UP * 0.2
		_stolen_gold = 0


func die(by: Node3D) -> void:
	if state != S.DEAD and (has_meta(&"grudge_id") or has_meta(&"named")) and not has_meta(&"defied_death") and not bool(_def.get("boss", false)) and rng.randf() < 0.35:
		set_meta(&"defied_death", true)
		hp = maxf(4.0, max_hp * 0.25)
		statuses.add(&"hasted", 7.0, 1, self)
		state = S.FLEE
		Sfx.at(&"roar", global_position, 2.0, 1.35)
		if world and world.get(&"sim"):
			Effects.apply([{"do": &"gas", "type": &"smoke", "radius": 2.2, "volume": 0.9}], EffectCtx.make(world, self, null, global_position))
		if world and world.get(&"player"):
			world.player.said.emit("%s defies death and flees!" % display_name)
		return
	var was_alive := state != S.DEAD
	if was_alive:
		_death_statuses.clear()
		for st_id: StringName in statuses.active.keys():
			_death_statuses.append(String(st_id).replace("_", " ").capitalize())
		_killed_by_name = "You" if by is Player else (by.display_name if by is Creature else "the dungeon")
	_end_dart()
	super(by)
	if not was_alive:
		return
	if has_meta(&"grudge_id") or has_meta(&"named"):
		Clock.hold(&"rival_kill", 0.14, 0.55)
		if by is Player:
			(by as Player).kick_fov(9.0)
			(by as Player).said.emit("RIVAL FELLED: %s!" % display_name)
	_corpse_clue = _build_corpse_clue()
	_ensure_examine_tag()
	if holds_key and world and world.has_method(&"_loot"):
		holds_key = false
		world._loot(&"key", &"key", cell())
		if world.player:
			world.player.said.emit("A key clatters free.")
	_drop_stolen()
	if has_meta(&"held_weapon_id") and world and world.has_method(&"_loot"):
		var hwid := StringName(get_meta(&"held_weapon_id"))
		remove_meta(&"held_weapon_id")
		if Defs.items.has(hwid):
			var w_loot: Loot = world._loot(&"weapon", hwid, cell())
			if w_loot != null:
				if w_loot.stack == null:
					w_loot.stack = ItemStack.make(hwid)
				if has_meta(&"held_weapon_enchant"):
					w_loot.stack.enchant = int(get_meta(&"held_weapon_enchant"))
				if has_meta(&"held_weapon_runic"):
					w_loot.stack.runic = StringName(get_meta(&"held_weapon_runic"))
			if world.player:
				world.player.said.emit("%s drops its %s!" % [display_name, String(Defs.items[hwid].get("name", hwid))])
	if _nameplate and is_instance_valid(_nameplate):
		_nameplate.visible = false
	elif world and world.has_method(&"_loot") and _def.get("gear", &"") in [&"axe", &"warchief", &"cleaver"]:
		var drop_w: StringName = {&"axe": &"axe", &"warchief": &"war_axe", &"cleaver": &"broadsword"}.get(_def.gear, &"")
		if drop_w != &"" and (bool(get_meta(&"boss", false)) or kind in [&"goblin_warchief", &"ogre_cook"] or randf() < 0.35):
			world._loot(&"weapon", drop_w, cell())
	if _trim:
		_trim.visible = false      # it does not follow the body down, so it goes
	if _guard_shield:
		_guard_shield.visible = false
	if _def.has("splits_into"):
		_split.call_deferred(_def.splits_into)
		# nothing is left of it but the two pieces
		create_tween().tween_property(_parts, ^"scale", Vector3.ZERO, 0.25)
	match _def.get("on_death", &""):
		&"release_gas":
			_release_gas(&"methane", 3.2)
			_parts.visible = false
		&"release_caustic":
			_release_gas(&"caustic", 2.4)
			_parts.visible = false
		&"oil_sparks":
			Sfx.at(&"burst", global_position, -2.0, 1.3)
			if world and world.get(&"sim"):
				Effects.apply([
					{"do": &"puddle", "type": &"oil", "radius": 1.5, "secs": 60.0},
					{"do": &"ignite", "radius": 1.2, "strength": 3},
				], EffectCtx.make(world, self, null, global_position))
		&"boss_died":
			world.boss_died()


func _ensure_examine_tag() -> void:
	if _examine_tag != null and is_instance_valid(_examine_tag):
		return
	_examine_tag = Label3D.new()
	_examine_tag.text = "[U] Examine"
	_examine_tag.font = GameTheme.body(800)
	_examine_tag.font_size = 28
	_examine_tag.pixel_size = 0.0016
	Look.lettering(_examine_tag)
	_examine_tag.outline_size = 12
	_examine_tag.outline_modulate = Color(0.02, 0.02, 0.03)
	_examine_tag.modulate = Color("ffd875")
	_examine_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_examine_tag.no_depth_test = true
	_examine_tag.fixed_size = true
	_examine_tag.render_priority = 40
	_examine_tag.position = Vector3(0.0, 0.78, 0.0)
	_examine_tag.visible = false
	add_child(_examine_tag)


func _build_corpse_clue() -> String:
	var cause := ""
	if _last_hit_thrown:
		cause = "You remember hurling something sharp at this creature." if _last_hit_kind == &"pierce" else "Dented where something heavy struck it from afar."
	else:
		match _last_hit_kind:
			&"fire", &"burning":
				cause = "Covered in deep char marks and smelling of scorched soot."
			&"acid", &"caustic":
				cause = "Flesh blistered and dissolved by caustic acid."
			&"shock":
				cause = "Blackened by branching lightning burns."
			&"cut":
				cause = "Slashed open with clean, deep blade wounds."
			&"pierce":
				cause = "Pierced clean through with narrow puncture wounds."
			&"poison", &"poisoned":
				cause = "Veins darkened around the neck from creeping venom."
			_:
				cause = "It looks battered and bludgeoned."
	var lore := String(_def.get("lore", "")).strip_edges()
	return cause if lore == "" else "%s\n\n%s" % [cause, lore]


func _examine_body(p: Player) -> void:
	if state != S.DEAD or p == null or not is_instance_valid(p) or p.cam == null:
		return
	var tree := get_tree()
	if tree.paused:
		return
	tree.paused = true
	var from_tf := p.cam.global_transform
	var look_at := global_position + Vector3(0.0, 0.25, 0.0)
	var to_p := p.global_position - global_position
	to_p.y = 0.0
	var dir := to_p.normalized() if to_p.length() > 0.1 else Vector3.BACK
	var goal_pos := look_at + dir * 2.1 + Vector3(0.0, 1.15, 0.0)
	var right_vec := dir.cross(Vector3.UP).normalized()
	var aim_pos := look_at + right_vec * 0.45
	var goal_tf := Transform3D(Basis.looking_at(aim_pos - goal_pos, Vector3.UP), goal_pos)

	var cam := Camera3D.new()
	cam.process_mode = Node.PROCESS_MODE_ALWAYS
	cam.fov = maxf(45.0, p.cam.fov - 12.0)
	cam.near = 0.04
	p.world.add_child(cam)
	cam.global_transform = from_tf
	cam.make_current()

	var ui := CanvasLayer.new()
	ui.layer = 22
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	p.world.add_child(ui)

	var view := p.get_viewport().get_visible_rect().size
	var sheet := DeathFlow.Parchment.new()
	sheet.size = Vector2(minf(470.0, view.x * 0.46), minf(470.0, view.y - 60.0))
	var goal_x := view.x - sheet.size.x - 42.0
	sheet.position = Vector2(view.x + 40.0, (view.y - sheet.size.y) * 0.5)
	sheet.pivot_offset = sheet.size * 0.5
	sheet.rotation = deg_to_rad(-1.8)
	ui.add_child(sheet)

	var box := VBoxContainer.new()
	box.position = Vector2(44, 34)
	box.size = Vector2(sheet.size.x - 88, sheet.size.y - 68)
	box.add_theme_constant_override(&"separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(box)

	var title := Label.new()
	title.text = display_name.to_upper()
	title.add_theme_font_override(&"font", GameTheme.TITLE)
	title.add_theme_font_size_override(&"font_size", 32)
	title.add_theme_color_override(&"font_color", DeathFlow.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var sp_name := String(_def.get("name", String(kind).replace("_", " ").capitalize()))
	var sub := Label.new()
	sub.text = "%s  •  Slain" % sp_name
	sub.add_theme_font_override(&"font", GameTheme.LORE)
	sub.add_theme_font_size_override(&"font_size", 21)
	sub.add_theme_color_override(&"font_color", Color(DeathFlow.INK, 0.72))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var rule1 := DeathFlow.Rule.new()
	rule1.custom_minimum_size = Vector2(0, 22)
	box.add_child(rule1)

	var cod_hdr := Label.new()
	cod_hdr.text = "CAUSE OF DEATH"
	cod_hdr.add_theme_font_override(&"font", GameTheme.body(800))
	cod_hdr.add_theme_font_size_override(&"font_size", 16)
	cod_hdr.add_theme_color_override(&"font_color", DeathFlow.RED)
	box.add_child(cod_hdr)

	var blow_desc := "thrown %s" % String(_last_hit_kind) if _last_hit_thrown else String(_last_hit_kind)
	var killer_txt := _killed_by_name if _killed_by_name != "" else "the dungeon"
	var fatal := Label.new()
	fatal.text = "Felled by %s (%s)" % [killer_txt, blow_desc]
	fatal.add_theme_font_override(&"font", GameTheme.body(800))
	fatal.add_theme_font_size_override(&"font_size", 21)
	fatal.add_theme_color_override(&"font_color", DeathFlow.INK)
	fatal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(fatal)

	var clue_full := _corpse_clue if _corpse_clue != "" else _build_corpse_clue()
	var parts := clue_full.split("\n\n", false, 1)
	var wounds := Label.new()
	wounds.text = parts[0]
	wounds.add_theme_font_override(&"font", GameTheme.LORE)
	wounds.add_theme_font_size_override(&"font_size", 20)
	wounds.add_theme_color_override(&"font_color", Color(DeathFlow.INK, 0.9))
	wounds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(wounds)

	if not _death_statuses.is_empty():
		var aff := Label.new()
		aff.text = "Afflictions: " + ", ".join(_death_statuses)
		aff.add_theme_font_override(&"font", GameTheme.body(700))
		aff.add_theme_font_size_override(&"font_size", 16)
		aff.add_theme_color_override(&"font_color", Color("5e2366"))
		aff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(aff)

	if parts.size() > 1 and parts[1].strip_edges() != "":
		var rule2 := DeathFlow.Rule.new()
		rule2.custom_minimum_size = Vector2(0, 18)
		box.add_child(rule2)
		var lore_lbl := Label.new()
		lore_lbl.text = parts[1]
		lore_lbl.add_theme_font_override(&"font", GameTheme.LORE)
		lore_lbl.add_theme_font_size_override(&"font_size", 19)
		lore_lbl.add_theme_color_override(&"font_color", Color(DeathFlow.INK, 0.78))
		lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(lore_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)

	var foot := Label.new()
	foot.text = "[%s / %s] Close" % [Options.btn_short(&"examine"), Options.btn_short(&"back")]
	foot.add_theme_font_override(&"font", GameTheme.body(800))
	foot.add_theme_font_size_override(&"font_size", 16)
	foot.add_theme_color_override(&"font_color", Color(DeathFlow.INK, 0.65))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(foot)

	var closer := _CorpseCloser.new()
	closer.process_mode = Node.PROCESS_MODE_ALWAYS
	closer.on_close = func() -> void:
		if is_instance_valid(p) and is_instance_valid(p.cam):
			p.cam.make_current()
		if is_instance_valid(cam):
			cam.queue_free()
		if is_instance_valid(ui):
			ui.queue_free()
		tree.paused = false
	ui.add_child(closer)

	var stw := sheet.create_tween().set_ignore_time_scale(true)
	stw.tween_property(sheet, ^"position:x", goal_x, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var tw := cam.create_tween().set_ignore_time_scale(true)
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(cam):
			cam.global_transform = from_tf.interpolate_with(goal_tf, k), 0.0, 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


class _CorpseCloser extends Node:
	var on_close: Callable
	var _opened_ms := 0

	func _ready() -> void:
		_opened_ms = Time.get_ticks_msec()

	func _input(event: InputEvent) -> void:
		if Time.get_ticks_msec() - _opened_ms < 140:
			return
		if event is InputEventJoypadButton and event.pressed:
			if (event as InputEventJoypadButton).button_index in [JOY_BUTTON_START, JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_LEFT_STICK]:
				get_viewport().set_input_as_handled()
				if on_close.is_valid():
					on_close.call()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var k := event as InputEventKey
			if k.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_U] or k.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_U]:
				get_viewport().set_input_as_handled()
				if on_close.is_valid():
					on_close.call()


## A burst bloat leaves a cloud of swamp gas: harmless alone, a bomb beside a flame.
func _release_gas(gas_kind: StringName = &"methane", radius := 3.2) -> void:
	Sfx.at(&"burst", global_position, 0.0, 0.9)
	var c := cell()
	var span := ceili(radius)
	for dy in range(-span, span + 1):
		for dx in range(-span, span + 1):
			var n := c + Vector2i(dx, dy)
			if Vector2(dx, dy).length() <= radius:
				world.sim.add_gas(n, gas_kind, 1.0 - Vector2(dx, dy).length() * 0.14)


func _ground_y() -> float:
	var y := super()
	var hover := float(_def.get("hover", 0.0))
	if hover > 0.0:
		y += hover + sin(Time.get_ticks_msec() * 0.003 + rng.seed) * 0.15
	if _tac.has("high"):
		y += _fly_h + sin(Time.get_ticks_msec() * 0.009 + rng.seed) * 0.12 * clampf(_fly_h, 0.0, 1.0)
	return y


## Keeps bodies from piling into one spot: each one eases out of anyone it overlaps.
func _separate(delta: float) -> void:
	if world == null or disguised or state in [S.DEAD, S.SLEEP, S.FLYING, S.DOWN, S.CAPTIVE] or _windup > 0.0:
		return
	var push := Vector3.ZERO
	for c: Creature in world.creatures:
		if c == self or not c.alive() or c.state == S.FLYING:
			continue
		var to := global_position - c.global_position
		to.y = 0.0
		var want := hit_radius + c.hit_radius + 0.45
		var d := to.length()
		if d >= want:
			continue
		if d < 0.01:
			to = Vector3(rng.randf() - 0.5, 0.0, rng.randf() - 0.5)
			d = to.length()
		push += to / d * (want - d)
	if push.length_squared() < 0.0001:
		return
	var step := push.limit_length(maxf(speed, 2.0) * 0.8 * delta)
	var next := global_position + step
	if world.map.walkable(world.map.cell_of(next)):
		global_position.x = next.x
		global_position.z = next.z


# --- tactics ---------------------------------------------------------------------------------------

## Decides, a few times a second, what a hunting animal with a tactic does next: walk in, circle,
## go in for a bite, or back off. The bite itself is the usual wind-up and strike, so its tell,
## dodging and parrying work as for everything else.
func _tactic_decide() -> void:
	var d := _flat_dist(grudge.global_position)
	if d > sight * 1.8:
		_end_dart()
		_tac_phase = &""
		grudge = null
		state = S.PATROL if not patrol_loop.is_empty() else S.IDLE
		return
	if _windup > 0.0 or _recover > 0.0:
		return
	var near: bool = d < float(_tac.r) + 4.0 and world.line_of_sight(cell(), world.map.cell_of(grudge.global_position))
	if not near:
		_end_dart()
		_tac_phase = &""
		go_to(world.map.cell_of(grudge.global_position))
		return
	match _tac_phase:
		&"":
			_start_orbit()
		&"back":
			if _tac_t <= 0.0:
				_start_orbit()
		&"orbit":
			if _tac_t <= 0.0 and _attack_cd <= 0.0 and _claim_dart():
				_tac_phase = &"dart"
				_feinting = rng.randf() < float(_tac.get("feint", 0.0))
				_tac_t = 2.5
				Sfx.at(_def.get("sfx_attack", &"snarl"), global_position, -9.0, 1.4)
		&"dart":
			if d <= reach and not _feinting:
				if _attack_cd <= 0.0 and _take_turn():
					_windup = windup_time / statuses.mod(&"attack_speed")
					_attack_cd = _windup + recover_time + 0.3
					_moving = false
					_show_alert(true)
					anim_attack()
					_end_dart()
					_tac_phase = &"back"
					_tac_t = float(_tac.back)
				else:
					_back_off()
			elif _tac_t <= 0.0 or (_feinting and d < float(_tac.r) * 0.5):
				_back_off()


func _start_orbit() -> void:
	_tac_phase = &"orbit"
	_tac_t = rng.randf_range(float(_tac.wait[0]), float(_tac.wait[1]))
	_tac_r = float(_tac.r) * rng.randf_range(0.85, 1.15)
	var from_g := global_position - grudge.global_position
	_tac_ang = atan2(from_g.z, from_g.x)
	if rng.randf() < 0.3:
		_tac_dir = -_tac_dir


func _back_off() -> void:
	_end_dart()
	_tac_phase = &"back"
	_tac_t = float(_tac.back)


## Of one kind, only one goes in at a time; the rest keep circling.
func _claim_dart() -> bool:
	if not _tac.get("one_at_a_time", false):
		return true
	var gid := grudge.get_instance_id()
	var holder: Variant = _darting.get(gid)
	if holder != null and holder != self and is_instance_valid(holder):
		var h := holder as Monster
		if h.alive() and h.state == S.HUNT and h._tac_phase == &"dart" and h.kind == kind:
			return false
	_darting[gid] = self
	return true


func _end_dart() -> void:
	for gid: int in _darting.keys():
		if _darting[gid] == self:
			_darting.erase(gid)


func _tactic_move(delta: float) -> bool:
	if _tac.is_empty() or _tac_phase == &"":
		_fly_toward(float(_tac.get("high", 0.0)), delta)
		return false
	_tac_t -= delta
	var g := grudge.global_position
	g.y = 0.0
	var from_g := global_position - g
	from_g.y = 0.0
	var pace := speed * statuses.mod(&"speed")
	var want := global_position
	var low := false
	match _tac_phase:
		&"orbit":
			_tac_ang += _tac_dir * pace * float(_tac.orbit) / maxf(_tac_r, 1.0) * delta
			_tac_ang += _spread_on_ring() * delta
			var wob := sin(Time.get_ticks_msec() * 0.004 + rng.seed) * float(_tac.get("flutter", 0.0))
			want = g + Vector3(cos(_tac_ang), 0.0, sin(_tac_ang)) * (_tac_r + wob)
			pace *= float(_tac.orbit) * 1.25
		&"dart":
			if from_g.length() <= reach * 0.9:
				# arrived: bite (or think better of it) now, not on the next think
				_moving = false
				_face(grudge.global_position, delta)
				_tactic_decide()
				return true
			want = g + from_g.normalized() * reach * 0.8
			pace *= float(_tac.dart)
			low = from_g.length() < 4.0
			if _tac.get("zigzag", false) and from_g.length() > reach + 0.4:
				var side := Vector3(-from_g.z, 0.0, from_g.x).normalized()
				want += side * sin(Time.get_ticks_msec() * 0.012 + rng.seed) * 1.6
		&"back":
			want = global_position + from_g.normalized() * 3.0
			pace *= float(_tac.back) * 1.1
	_fly_toward(float(_tac.get("low" if low else "high", 0.0)), delta)
	var to := want - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.05:
		_moving = false
		_face(grudge.global_position, delta)
		return true
	var step := to / dist * minf(dist, pace * delta)
	var next := global_position + step
	if not world.map.walkable(world.map.cell_of(next)):
		# slide along the wall on one axis, else turn round
		var sx := global_position + Vector3(step.x, 0.0, 0.0)
		var sz := global_position + Vector3(0.0, 0.0, step.z)
		if world.map.walkable(world.map.cell_of(sx)):
			next = sx
		elif world.map.walkable(world.map.cell_of(sz)):
			next = sz
		else:
			_tac_dir = -_tac_dir
			_tac_r = maxf(reach + 1.0, _tac_r * 0.8)
			if _tac_phase != &"orbit":
				_end_dart()
				_start_orbit()
			_moving = false
			return true
	global_position = next
	global_position.y = _ground_y()
	# bats and packs look where they run; skitterers keep their eyes on you
	_face(g if _tac.get("zigzag", false) or _tac_phase == &"dart" else next + step * 4.0, delta)
	_moving = true
	_walk_phase += delta * pace * 3.2
	return true


## Packmates circling the same quarry ease apart round the ring, so they come from all sides.
func _spread_on_ring() -> float:
	var nudge := 0.0
	for c: Creature in world.creatures:
		if c == self or not (c is Monster) or not c.alive():
			continue
		var m := c as Monster
		if m.tactic != tactic or m.grudge != grudge or m._tac_phase != &"orbit":
			continue
		var diff := wrapf(_tac_ang - m._tac_ang, -PI, PI)
		if absf(diff) < 1.6:
			nudge += signf(diff if diff != 0.0 else 1.0) * (1.6 - absf(diff)) * 1.2
	return clampf(nudge, -2.0, 2.0)


func _fly_toward(h: float, delta: float) -> void:
	if _tac.has("high"):
		_fly_h = move_toward(_fly_h, h, delta * 3.0)


## The stalker only moves while nobody is looking at it.
func _follow_path(delta: float) -> void:
	if _def.get("freeze_watched", false) and not has_meta(&"no_freeze_watched") and state != S.FOLLOW and faction != &"player" and _watched():
		_moving = false
		return
	super(delta)


func _watched() -> bool:
	var p: Player = world.player
	if not is_instance_valid(p) or p.hp <= 0.0:
		return false
	var to := global_position + Vector3.UP * 1.2 - p.eye()
	if to.length() > 40.0:
		return false
	var seen: bool = (-p.cam.global_basis.z).dot(to.normalized()) > 0.55
	return seen and world.line_of_sight(cell(), world.map.cell_of(p.global_position))
