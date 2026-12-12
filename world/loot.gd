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
	if _floating:
		_model.position.y = 0.95
	else:
		_model.position.y = 0.14
		if kind == &"weapon":
			_model.rotation.x = PI * 0.5
		elif kind == &"armor":
			_model.rotation.x = PI * 0.4
	if kind == &"weapon":
		_model.scale = Vector3.ONE * 0.85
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
	_label.text = title()
	_label.font = GameTheme.TITLE
	_label.font_size = 56
	_label.pixel_size = 0.0045
	Look.lettering(_label)
	_label.outline_size = 16
	_label.outline_modulate = Color(0.02, 0.02, 0.03)
	_label.modulate = col.lightened(0.15)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = false
	_label.position.y = 1.75 if _floating else 0.85
	_label.no_depth_test = false
	add_child(_label)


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
		_model.position.y = 0.95 + sin(_t * 2.0) * 0.07


func title() -> String:
	return Run.display_name(stack) if stack else Items.title(kind, id)


func prompt(p: Player) -> String:
	var full := kind == &"consumable" and not p.pack.can_take(stack if stack else ItemStack.make(id))
	return ("PACK FULL  —  " if full else "[E] take  ") + describe(p)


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


## Taken by the player. Gear swaps with what they hold; the rest is simply theirs.
func take(p: Player) -> void:
	if kind == &"consumable" and not p.make_room(stack if stack else ItemStack.make(id)):
		return                      # it stays where it is
	Sfx.play(&"ui_pick")
	var from_altar := not altar_mates.is_empty()
	for o in altar_mates:
		if is_instance_valid(o) and o != self:
			o.queue_free()
	altar_mates.clear()
	match kind:
		&"weapon", &"armor":
			var def := Defs.item(id)
			var slot := &"weapon" if kind == &"weapon" else (&"offhand" if bool(def.get("off_hand", false)) else &"armour")
			var s_in := stack if stack else ItemStack.make(id)
			var old := p.swap_equipped(slot, s_in)
			if s_in.runic != &"" and not s_in.runic_known and CharmData.is_bad_runic(s_in.runic, slot == &"weapon"):
				s_in.runic_known = true
				s_in.known = true
			p.said.emit(("Equipped " if kind == &"weapon" else "Wearing ") + Run.display_name(s_in))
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
