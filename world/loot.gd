class_name Loot
extends Node3D
## Gear lying on the floor, made impossible to miss: the item turns slowly in the air above a
## coloured beam of light and carries its name. Walk up, look at it, and the HUD says what it is
## and whether it beats what you hold. E takes it, and for weapons and armour what you held is
## left in its place, so a swap can always be undone.

var kind := &"weapon"           ## weapon, armor, consumable, key
var id := &"club"
var stack: ItemStack            ## this particular one (gear you swapped out keeps its enchant)
var world: Node
var _model: Node3D
var _label: Label3D
var _beam: MeshInstance3D
var _light: OmniLight3D
var _t := 0.0
var _home_y := 0.0
var _floating := false
var interact_reach := 2.6
var altar_mates: Array[Loot] = []   ## on an altar you may take only one: the rest vanish
var choice_link: Node = null        ## the gold chain that ties those together, if one was drawn


static func make(w: Node, the_kind: StringName, the_id: StringName, at: Vector3) -> Loot:
	var l := Loot.new()
	l.world = w
	l.kind = the_kind
	l.id = the_id
	l.position = at
	l.name = "Loot_%s_%s" % [the_kind, the_id]
	l.add_to_group(&"loot")
	l.add_to_group(&"interact")
	return l


func _ready() -> void:
	_t = randf() * TAU
	_build()


func _is_special() -> bool:
	if kind == &"key" or not altar_mates.is_empty():
		return true
	if stack != null and (stack.enchant > 0 or stack.runic != &"" or stack.affix != &""):
		return true
	var cat: StringName = Defs.item(id).get("cat", &"")
	if cat in [&"charm", &"wand"]:
		return true
	return Items.rarity_of(kind, id) >= 2


func _rarity_colour() -> Color:
	if kind == &"consumable":
		return Defs.item(id).color
	if kind == &"key":
		return Color("ffd24a")
	return Items.RARITY_COLOR[Items.rarity_of(kind, id)]


## Its name stands over it until the prompt (which names it too) takes over.
func show_name(yes: bool) -> void:
	if _label and is_instance_valid(_label):
		_label.visible = yes


func _build() -> void:
	for c in get_children():
		c.queue_free()
	var col := _rarity_colour()
	_floating = _is_special()
	_model = Items.model_for(kind, id)
	var top := 0.5
	if kind == &"weapon" or kind == &"armor":
		top = _mount(col)
	else:
		_model.position.y = 0.95 if _floating else 0.14
		add_child(_model)
	# a cone of light and a pool under every item, stronger for the good ones
	var card := Vector2(1.8, 3.8) if _floating else Vector2(1.35, 2.6)
	var m := QuadMesh.new()
	m.size = card
	m.center_offset = Vector3(0, card.y * 0.5, 0)
	_beam = _shine(m, preload("res://shaders/shine_beam.gdshader"), col, 1.0 if _floating else 0.82)
	(_beam.material_override as ShaderMaterial).set_shader_parameter(&"card", card)
	(_beam.material_override as ShaderMaterial).set_shader_parameter(&"seed", randf() * 30.0)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2.ONE * (2.0 if _floating else 1.3)
	var pool := _shine(floor_mesh, preload("res://shaders/shine_pool.gdshader"), col, 0.95 if _floating else 0.6)
	(pool.material_override as ShaderMaterial).set_shader_parameter(&"rings", 1.0 if _floating else 0.0)
	pool.position.y = 0.04
	_light = OmniLight3D.new()
	_light.light_color = col
	_light.light_energy = 0.95 if _floating else 0.65
	_light.omni_range = 4.5 if _floating else 3.2
	_light.position.y = 1.0 if _floating else 0.35
	add_child(_light)
	_label = Label3D.new()
	_label.text = title() + ("\nCHOOSE ONE: the others vanish" if not altar_mates.is_empty() else "")
	_label.font = GameTheme.TITLE
	_label.font_size = 56
	_label.pixel_size = 0.0045
	Look.lettering(_label)
	_label.outline_size = 16
	_label.outline_modulate = Color(0.02, 0.02, 0.03)
	_label.modulate = col.lightened(0.15)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = false
	_label.position.y = (top + 0.3) if kind == &"weapon" or kind == &"armor" else (1.75 if _floating else 0.85)
	_label.no_depth_test = false
	add_child(_label)


const BLADES: Array[StringName] = [&"dagger", &"sword", &"broadsword", &"rapier"]


## Weapons and armour are put on show: blades driven into a stone, hafted things stood upright
## in it, suits hung on a wooden stand. The special ones hang turning above, with motes round them.
## Returns how high the whole display reaches.
func _mount(col: Color) -> float:
	var stone := Node3D.new()
	Look.part(stone, Look.cyl(0.36, 0.47, 0.2, 9), Color("5d574f"), Vector3(0, 0.1, 0))
	Look.part(stone, Look.cyl(0.27, 0.3, 0.09, 9), Color("746c62"), Vector3(0, 0.245, 0))
	Look.part(stone, Look.cyl(0.385, 0.385, 0.035, 9), col.darkened(0.15), Vector3(0, 0.19, 0), Vector3.ZERO, 0.5)
	if kind == &"armor" and id != &"shield" and not _floating:
		Look.part(stone, Look.cyl(0.035, 0.045, 1.0, 6), Props.WOOD_DARK, Vector3(0, 0.78, 0))
		Look.part(stone, Look.cyl(0.03, 0.03, 0.62, 6), Props.WOOD, Vector3(0, 1.1, 0), Vector3(0, 0, PI * 0.5))
		Look.part(stone, Look.ball(0.085), Props.WOOD, Vector3(0, 1.36, 0))
	Look.bake(stone, "plinth_%s_%s_%s" % [col.to_html(false), kind == &"armor" and id != &"shield", _floating], 0.008)
	add_child(stone)
	var bounds := _bounds(_model)
	var top := 1.0
	if _floating:
		var fit := minf(1.0, 1.25 / maxf(bounds.size.y, 0.01))    # a spear must clear the roof
		_model.scale = Vector3.ONE * fit
		_model.position.y = 1.05 - bounds.get_center().y * fit
		top = 1.05 + bounds.size.y * fit * 0.5
		var motes := Runics.sparks(Runics.colour(stack.runic) if stack and stack.runic != &"" else col, 16, 1.6)
		motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		motes.emission_ring_axis = Vector3.UP
		motes.emission_ring_radius = 0.42
		motes.emission_ring_inner_radius = 0.34
		motes.emission_ring_height = 0.1
		motes.direction = Vector3.UP
		motes.spread = 8.0
		motes.gravity = Vector3.ZERO
		motes.initial_velocity_min = 0.35
		motes.initial_velocity_max = 0.8
		motes.position.y = 0.3
		add_child(motes)
	elif kind == &"weapon" and id in BLADES:
		# point down, the tip a hand deep in the stone, leaning a little
		_model.rotation = Vector3(PI, 0.4, 0.14)
		_model.position.y = 0.16 + bounds.end.y
		top = _model.position.y - bounds.position.y
	elif kind == &"weapon":
		_model.rotation.z = -0.16
		_model.position.y = 0.2 - bounds.position.y
		top = _model.position.y + bounds.end.y
	elif id == &"shield":
		_model.position = Vector3(0, 0.3 - bounds.position.y, 0.06)
		_model.rotation.x = -0.22
		top = 0.3 + bounds.size.y
	else:
		_model.scale = Vector3.ONE * 1.1
		_model.position.y = 0.66
		top = 1.5
	add_child(_model)
	_home_y = _model.position.y
	return top


static func _bounds(model: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = m.transform * m.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func _shine(mesh: Mesh, shader: Shader, col: Color, power: float) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter(&"colour", col)
	mat.set_shader_parameter(&"power", power)
	var at := MeshInstance3D.new()
	at.mesh = mesh
	at.material_override = mat
	at.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the card turns itself to the camera, so its own box does not say where it is
	at.extra_cull_margin = 2.0
	add_child(at)
	return at


func _process(delta: float) -> void:
	if not _floating:
		return
	_t += delta
	if _model:
		_model.rotation.y += delta * 1.1
		var rest := _home_y if kind == &"weapon" or kind == &"armor" else 0.95
		_model.position.y = rest + sin(_t * 2.0) * 0.07


func title() -> String:
	return Run.display_name(stack) if stack else Items.title(kind, id)


func prompt(p: Player) -> String:
	var full := kind == &"consumable" and not p.pack.can_take(stack if stack else ItemStack.make(id))
	var only_one := "  (the others vanish)" if not altar_mates.is_empty() else ""
	return (p.no_room_for(stack if stack else ItemStack.make(id)) + "  —  " if full else "[E] take%s  " % only_one) + describe(p)


func interact(p: Player) -> void:
	if kind in [&"weapon", &"armor"]:
		CompareCard.show_for(self, p)    # weigh it up first
	else:
		take(p)


## What the HUD says while you look at it.
func describe(p: Player) -> String:
	if stack != null and not Run.is_known(id):
		return "%s\nUnknown until identified." % Run.display_name(stack)
	return Items.describe(kind, id, p.weapon_id, p.armor_id)


## New gear: it leaps from the stone into your hands, the world holds its breath, and its name
## goes up.
func _celebrate(p: Player, got: ItemStack) -> void:
	var col := _rarity_colour()
	if got.runic != &"" and got.runic_known:
		col = Runics.colour(got.runic)
	var sub := String(Defs.item(got.id).get("note", ""))
	if got.runic != &"":
		sub = String(CharmData.runic_def(got.runic, kind == &"weapon").get("note", sub)) if got.runic_known else "Something is cut into it. Use it and find out."
	elif got.enchant != 0 and not got.known:
		sub = "It hums in your grip."
	LootBanner.show_for(world, "NEW WEAPON" if kind == &"weapon" else "NEW ARMOUR", Run.display_name(got), sub, col.lightened(0.1))
	Clock.hold(&"loot_take", 0.3, 0.55)
	Sfx.play(&"ui_praise", 0.0, 1.0)
	Sfx.play(&"unlock", -3.0, 0.8)
	p.kick_fov(8.0)
	p._shake = maxf(p._shake, 0.35)
	p._body_act(&"cast", 0.7, 1.6)

	var from := global_position + Vector3.UP * 0.9
	var ghost := Items.model_for(kind, got.id)
	world.add_child(ghost)
	ghost.global_position = from
	var over := p.global_position + Vector3.UP * 2.35
	var tw := ghost.create_tween().set_ignore_time_scale()
	tw.tween_property(ghost, ^"global_position", over, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ghost, ^"rotation:y", TAU * 2.0, 0.75)
	tw.parallel().tween_property(ghost, ^"scale", Vector3.ONE * 1.35, 0.32)
	tw.tween_interval(0.25)
	tw.tween_property(ghost, ^"global_position", p.global_position + Vector3.UP * 1.1, 0.18).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ghost, ^"scale", Vector3.ONE * 0.2, 0.18)
	tw.tween_callback(ghost.queue_free)

	var burst := Runics.sparks(col, 44, 0.8)
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.initial_velocity_min = 2.0
	burst.initial_velocity_max = 5.5
	burst.gravity = Vector3(0, -6.0, 0)
	world.add_child(burst)
	burst.global_position = from
	world.get_tree().create_timer(2.0).timeout.connect(burst.queue_free)
	world.flash(from, 1.5)


## Taken by the player. Gear swaps with what they hold; the rest is simply theirs.
func take(p: Player) -> void:
	if kind == &"consumable" and not p.make_room(stack if stack else ItemStack.make(id)):
		return                      # it stays where it is
	Sfx.play(&"ui_pick")
	var from_altar := not altar_mates.is_empty()
	if is_instance_valid(choice_link):
		choice_link.call(&"snap", self)
	else:
		for o in altar_mates:
			if is_instance_valid(o) and o != self:
				o.queue_free()
	altar_mates.clear()
	choice_link = null
	var real_kind := kind
	if real_kind in [&"weapon", &"armor"] and Defs.item(id).get("cat", &"") not in [&"weapon", &"armour"]:
		real_kind = &"consumable"
	match real_kind:
		&"weapon", &"armor":
			var def := Defs.item(id)
			var slot := &"weapon" if kind == &"weapon" else (&"offhand" if bool(def.get("off_hand", false)) else &"armour")
			var s_in := stack if stack else ItemStack.make(id)
			var old := p.swap_equipped(slot, s_in)
			if s_in.runic != &"" and not s_in.runic_known and CharmData.is_bad_runic(s_in.runic, slot == &"weapon"):
				s_in.runic_known = true
				s_in.known = true
			p.said.emit(("Equipped " if kind == &"weapon" else "Wearing ") + Run.display_name(s_in))
			_celebrate(p, s_in)
			# what you had is left where the new one was; bare hands and rags are not worth leaving
			if old == null or old.id == &"rags" or old.id == &"fists":
				queue_free()
			else:
				stack = old
				id = old.id
				_build()
		&"consumable":
			var n := stack.count if stack else 1
			var label_name := Run.display_name(stack) if stack else Items.title(kind, id)
			if stack:
				p.pack.add(stack)
			else:
				p.add_item(id)
			Bus.item_picked.emit(id)
			p.said.emit("+%d %s" % [n, label_name])
			queue_free()
		&"key":
			p.keys += 1
			p.said.emit("Got a key")
			Sfx.play(&"unlock")
			queue_free()
	if from_altar:
		queue_free()
