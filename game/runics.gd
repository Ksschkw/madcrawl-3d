class_name Runics
## What the runes on weapons and armour actually do (the table is in CharmData), how magic gear is
## rolled, and the flourish that tells you one has just gone off.

const COLOURS := {
	&"speed": Color("7ff0ff"), &"quietus": Color("ff4a68"), &"paralysis": Color("c9a6ff"),
	&"multiplicity": Color("b0c8ff"), &"slowing": Color("8ea6c8"), &"confusion": Color("ff9ad5"),
	&"force": Color("ffb04a"), &"slaying": Color("ff7a3a"), &"mercy": Color("9ae88a"), &"plenty": Color("d8e06a"),
	&"mutuality": Color("7fd8b0"), &"absorption": Color("9ac8ff"), &"reprisal": Color("ff6a4a"),
	&"reflection": Color("e8f4ff"), &"respiration": Color("a8e8c0"), &"dampening": Color("c8b8a0"),
	&"burden": Color("9a8a70"), &"vulnerability": Color("d05060"), &"immolation": Color("ff8a2a"),
}
const FAMILIES: Array[StringName] = [&"beast", &"goblin", &"undead", &"construct", &"drowned"]


## Rolls enchantment and runes onto a weapon or a suit. `chance` is how likely it is magic at all.
static func roll(st: ItemStack, cat: StringName, rng: RandomNumberGenerator, chance: float, depth: int) -> void:
	if rng.randf() >= chance:
		return
	st.enchant = 1
	if rng.randf() < 0.15 + 0.08 * depth:
		st.enchant = 2 if rng.randf() < 0.75 or depth < 3 else 3
	if rng.randf() >= 0.6:
		return
	var weapon := cat == &"weapon"
	var table: Dictionary = CharmData.WEAPON_RUNICS if weapon else CharmData.ARMOUR_RUNICS
	var good: Array = []
	var bad: Array = []
	for id: StringName in table:
		(bad if table[id].bad else good).append(id)
	var from := bad if rng.randf() < 0.18 else good    # most magic helps
	st.runic = from[rng.randi() % from.size()]
	if st.runic == &"slaying":
		st.affix = FAMILIES[rng.randi() % FAMILIES.size()]


static func colour(id: StringName) -> Color:
	return COLOURS.get(id, Color("8fd8ff"))


## Slaying is not a chance: it is worth three blows against its own family, every time.
static func damage_mult(p: Player, st: ItemStack, c: Creature) -> float:
	if st == null or st.runic != &"slaying":
		return 1.0
	var family: StringName = st.affix if st.affix != &"" else &"beast"
	if c.faction != family:
		return 1.0
	_reveal(st)
	_flourish(p, c.global_position + Vector3.UP * c.head_height, String(family).to_upper() + " SLAYER!", &"slaying")
	return 3.0


## A blow has landed with a runed weapon.
static func weapon_hit(p: Player, st: ItemStack, c: Creature, dmg: float) -> void:
	if st == null or st.runic == &"" or st.runic == &"slaying":
		return
	var def: Dictionary = CharmData.WEAPON_RUNICS.get(st.runic, {})
	if def.is_empty() or randf() >= float(def.chance):
		return
	_reveal(st)
	var at := c.global_position + Vector3.UP * c.head_height
	var word := ""
	match st.runic:
		&"speed":
			p._swing_cd = 0.05
			p._swing_t = minf(p._swing_t, 0.12)
			word = "SWIFT!"
		&"quietus":
			if c.alive():
				var boss: bool = c is Monster and (c as Monster)._def.get("on_death", &"") == &"boss_died"
				c.take_hit(dmg * 2.0 if boss else c.hp + 999.0, p, Vector3.ZERO, &"pierce")
			word = "QUIETUS!"
		&"paralysis":
			if c.alive():
				c.statuses.add(&"paralysed", 1.5)
			word = "PARALYSED!"
		&"multiplicity":
			_summon(p, c.global_position, 6.0)
			word = "SPECTRAL BLADES!"
		&"slowing":
			if c.alive():
				c.statuses.add(&"slowed", 4.0)
			word = "SLOWED!"
		&"confusion":
			if c.alive():
				c.statuses.add(&"confused", 3.0)
			word = "CONFUSED!"
		&"force":
			if c.alive():
				var away := c.global_position - p.global_position
				c.launch(Vector3(away.x, 0.0, away.z).normalized() * 13.0 + Vector3.UP * 5.0)
			word = "FORCE!"
		&"mercy":
			if not c.alive():
				return
			c.heal(dmg * 0.3)
			word = "MERCY... it heals"
		&"plenty":
			if not c.alive():
				return
			Effects.apply([{"do": &"plenty"}], EffectCtx.make(p.world, p, c, c.global_position))
			word = "PLENTY... one more!"
	_flourish(p, at, word, st.runic)


## A blow is about to land on you through runed armour: returns what gets through.
static func armour_hit(p: Player, st: ItemStack, from: Node3D, amount: float) -> float:
	if st == null or st.runic == &"":
		return amount
	var def: Dictionary = CharmData.ARMOUR_RUNICS.get(st.runic, {})
	if def.is_empty() or randf() >= float(def.chance):
		return amount
	var at := p.global_position + Vector3.UP * 2.1
	var word := ""
	match st.runic:
		&"multiplicity":
			_summon(p, p.global_position, 5.0)
			word = "DECOYS!"
		&"mutuality":
			var friends: Array[Creature] = []
			for c: Creature in p.world.creatures:
				if c.alive() and c.faction == &"player" and c.global_position.distance_to(p.global_position) < 6.0:
					friends.append(c)
			if friends.is_empty():
				return amount
			amount /= float(friends.size() + 1)
			for c in friends:
				c.take_hit(amount, from, Vector3.ZERO, &"blunt")
			word = "SHARED"
		&"absorption":
			amount = maxf(0.5, amount - 1.0 - floorf(maxf(float(st.enchant), 0.0) / 2.0))
			word = "ABSORBED"
		&"reprisal":
			if not (from is Creature) or not (from as Creature).alive() or from.global_position.distance_to(p.global_position) > 4.5:
				return amount
			(from as Creature).take_hit(amount * 0.5, p, Vector3.ZERO, &"pierce")
			at = from.global_position + Vector3.UP * (from as Creature).head_height
			word = "REPRISAL!"
		&"vulnerability":
			var to := from.global_position - p.global_position
			if (-p.global_basis.z).dot(Vector3(to.x, 0.0, to.z).normalized()) > -0.3:
				return amount
			amount *= 3.0
			word = "STABBED IN THE BACK!"
		&"immolation":
			p.statuses.add(&"burning")
			word = "IMMOLATION!"
		_:
			return amount    # reflection, breathing, blasts and burden act elsewhere
	_reveal(st)
	_flourish(p, at, word, st.runic)
	return amount


## True if the armour you wear carries this rune; says so the first time it saves you.
static func wards(p: Player, id: StringName, word: String) -> bool:
	var st := p.pack.get_uid(p.equipped.get(&"armour", 0))
	if st == null or st.runic != id:
		return false
	_reveal(st)
	_flourish(p, p.global_position + Vector3.UP * 2.1, word, id)
	return true


## A plain enchantment shows itself once you have the feel of the thing.
static func feel(p: Player, st: ItemStack, at: Vector3) -> void:
	if st == null or st.enchant == 0 or st.known:
		return
	var hits: Dictionary = p.get_meta(&"feel", {})
	hits[st.uid] = int(hits.get(st.uid, 0)) + 1
	p.set_meta(&"feel", hits)
	if hits[st.uid] < 5:
		return
	st.known = true
	p.said.emit("You get the feel of it: %s" % Run.display_name(st))
	_flourish(p, at, "%+d!" % st.enchant, &"speed" if st.enchant > 0 else &"vulnerability")


static func _reveal(st: ItemStack) -> void:
	st.runic_known = true
	st.known = true


static func _summon(p: Player, at: Vector3, secs: float) -> void:
	Effects.apply([{"do": &"summon", "kind": &"spectral_blade", "count": 2, "ally": true, "secs": secs}],
		EffectCtx.make(p.world, p, null, at))


## The word in the rune's colour, a burst of sparks, a flash and a chime. Runes that work on every
## blow only shout once in a while.
static func _flourish(p: Player, at: Vector3, word: String, id: StringName) -> void:
	if word == "" or p.world == null:
		return
	var key := StringName("flourish_%s" % id)
	var now := Time.get_ticks_msec()
	if now - int(p.get_meta(key, -100000)) < 1200:
		return
	p.set_meta(key, now)
	var col := colour(id)
	var w: Node = p.world
	var l := Label3D.new()
	l.text = word
	l.font = GameTheme.TITLE
	l.font_size = 68
	l.pixel_size = 0.0045
	Look.lettering(l)
	l.outline_size = 18
	l.outline_modulate = Color(0.04, 0.02, 0.06)
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 6
	w.add_child(l)
	l.global_position = at + Vector3.UP * 0.5
	l.scale = Vector3.ONE * 0.2
	var tw := l.create_tween()
	tw.tween_property(l, ^"scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.55)
	tw.tween_property(l, ^"position:y", l.position.y + 0.8, 0.35)
	tw.parallel().tween_property(l, ^"modulate:a", 0.0, 0.35)
	tw.tween_callback(l.queue_free)
	var burst := sparks(col, 26, 0.55)
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.initial_velocity_min = 2.0
	burst.initial_velocity_max = 4.5
	burst.gravity = Vector3(0, -5.0, 0)
	w.add_child(burst)
	burst.global_position = at
	w.get_tree().create_timer(1.2).timeout.connect(burst.queue_free)
	var glow := OmniLight3D.new()
	glow.light_color = col
	glow.light_energy = 3.0
	glow.omni_range = 5.0
	w.add_child(glow)
	glow.global_position = at
	var fade := glow.create_tween()
	fade.tween_property(glow, ^"light_energy", 0.0, 0.45)
	fade.tween_callback(glow.queue_free)
	Sfx.at(&"perk", at, 0.0, 1.35)
	Sfx.at(&"zap", at, -6.0, 1.6)


static var _spark_mats := {}


## Little squares of light, in one colour. Also worn by magic gear in your hand.
static func sparks(col: Color, amount: int, life: float) -> CPUParticles3D:
	var mat: StandardMaterial3D = _spark_mats.get(col)
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = col
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_spark_mats[col] = mat
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.06
	q.material = mat
	var p := CPUParticles3D.new()
	p.mesh = q
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 180.0
	p.local_coords = false
	return p
