class_name RiderAvatar
extends Node3D
## A rider assembled from a RiderLook: the outfit's body (skeleton and clips), with the
## head, hair and headgear hung on its Head bone. Faces -Z; standing, the origin is at
## the feet. mount() moves the origin to the hips, for a saddle.

const SHADER := preload("res://shaders/rider.gdshader")
const HairFill := preload("res://people/hair_fill.gd")
const HEAD_BONE := "Head"
const HIP_BONE := "Hips"
## how far the hip bone rides above the avatar's origin in a saddle, so the seat of the
## trousers rests on the leather instead of sinking into it
const SEAT_LIFT := 0.04
## how far a full step of height and of head size goes
const HEIGHT_RANGE := 0.09
const HEAD_RANGE := 0.07

var look: RiderLook

var _body: Node3D
var _skel: Skeleton3D
var _anim: AnimationPlayer
var _body_fields: Array = []         ## the body's growth, which its gear follows
var _head_space: Node3D            ## on the Head bone, axes and metres as the avatar's
var _worn := {}                    ## slot -> the node wearing it
var _clip := &""
var _mounted := false


## Builds (or rebuilds) the rider to match `wanted`.
func wear(wanted: RiderLook) -> void:
	look = wanted
	if _body:
		remove_child(_body)
		_body.queue_free()
	_body = null
	_skel = null
	_anim = null
	_head_space = null
	_worn.clear()

	var body := RiderCatalog.find(look.body)
	if body == null:
		return
	_body = body.model.instantiate() as Node3D
	add_child(_body)
	_body.scale = Vector3.ONE * (1.0 + HEIGHT_RANGE * look.height)
	_paint(_body, body)
	var skels := _body.find_children("*", "Skeleton3D", true, false)
	_skel = skels[0] if not skels.is_empty() else null
	var anims := _body.find_children("*", "AnimationPlayer", true, false)
	_anim = anims[0] if not anims.is_empty() else null
	if _anim:
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS

	_body_fields.clear()
	if _skel:
		for mi: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
			var field: Variant = BodyShaper.apply(mi, _skel, look)
			if field != null:
				_body_fields.append(field)
	_head_space = _make_head_space()
	if _head_space:
		_head_space.transform = _head_space.transform \
				* Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + HEAD_RANGE * look.head_size)))
	for slot: RiderPart.Slot in [RiderPart.Slot.HEAD, RiderPart.Slot.HAIR,
			RiderPart.Slot.BEARD, RiderPart.Slot.HEADGEAR]:
		_hang(slot)
	_fill_hair()
	for slot: RiderPart.Slot in [RiderPart.Slot.SHOULDERS, RiderPart.Slot.WAIST,
			RiderPart.Slot.ARMS, RiderPart.Slot.FEET]:
		_don(slot)
	BodyShaper.stretch_skeleton(_skel, look)
	if _clip != &"":
		play(_clip)
	_seat()


## Performance, for riders in a race: only the body and head draw into the sun's
## shadow map (gear, hair and beard add a third of a rider's triangles there and
## nothing you can see in a shadow), and the small pieces stop drawing once the rider
## is far enough away to be a few pixels tall.
const GEAR_SIGHT := 70.0
const HAIR_SIGHT := 140.0

func trim_for_race() -> void:
	for slot: RiderPart.Slot in _worn:
		_trim(_worn[slot], HAIR_SIGHT if slot in [RiderPart.Slot.HAIR, RiderPart.Slot.HEADGEAR] else GEAR_SIGHT)
	if _skel:
		for mi: MeshInstance3D in _skel.find_children("*", "MeshInstance3D", false, false):
			if mi.has_meta("gear"):
				_trim(mi, GEAR_SIGHT)


func _trim(node: Node, sight: float) -> void:
	if node == null:
		return
	var meshes := node.find_children("*", "GeometryInstance3D", true, false)
	if node is GeometryInstance3D:
		meshes.append(node)
	for gi: GeometryInstance3D in meshes:
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.visibility_range_end = sight
		gi.visibility_range_end_margin = 4.0
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


## Puts the current fit of the hair or headgear back on it (after changing the numbers).
func refit(slot: RiderPart.Slot) -> void:
	var node := _worn.get(slot) as Node3D
	var part := RiderCatalog.find(look.part(slot))
	if node == null or part == null:
		return
	var fit := part.fit_for(look.head)
	var turn: Vector3 = fit.turn
	node.transform = Transform3D(Basis.from_euler(turn * (PI / 180.0)) \
			* Basis.from_scale(Vector3.ONE * float(fit.size)), fit.offset)


func clips() -> PackedStringArray:
	var out := PackedStringArray()
	if _anim:
		for clip in _anim.get_animation_list():
			if clip != "RESET":
				out.append(clip)
	return out


## Plays a clip by name; the looping ones (see assets/creatures/ANIMATIONS.md) loop.
func play(clip: StringName, blend := 0.2) -> void:
	_clip = clip
	if _anim == null or not _anim.has_animation(clip):
		return
	# in the saddle a cheer is arms and chest only: the standing legs went through it
	if clip == &"cheer" and _mounted:
		clip = _seated_cheer()
	if clip in [&"ride", &"idle", &"sprint_crouch", &"stand", &"walk"]:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_anim.play(clip, blend)


## The cheer with hips and legs held as the ride clip has them, made once per body.
func _seated_cheer() -> StringName:
	const NAME := &"seated/cheer"
	if _anim.has_animation(NAME):
		return NAME
	if not _anim.has_animation(&"ride"):
		return &"cheer"
	var cheer := _anim.get_animation(&"cheer").duplicate() as Animation
	var ride := _anim.get_animation(&"ride")
	for i in cheer.get_track_count():
		var path := cheer.track_get_path(i)
		var bone := String(path).get_slice(":", 1)
		if not (bone == "Hips" or "Leg" in bone or bone.begins_with("Foot")):
			continue
		var from := ride.find_track(path, cheer.track_get_type(i))
		if from < 0:
			continue
		while cheer.track_get_key_count(i) > 0:
			cheer.track_remove_key(i, 0)
		cheer.track_insert_key(i, 0.0, ride.track_get_key_value(from, 0))
	var lib := AnimationLibrary.new()
	lib.add_animation(&"cheer", cheer)
	_anim.add_animation_library(&"seated", lib)
	return NAME


## true: the origin is the hips (sit it on a saddle); false: the feet.
func mount(on: bool) -> void:
	_mounted = on
	_seat()


func triangles() -> int:
	var total := 0
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			var points: int = index.size() if index != null and index.size() > 0 \
					else arrays[Mesh.ARRAY_VERTEX].size()
			total += points / 3
	return total


func draws() -> int:
	var total := 0
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.is_visible_in_tree() and mi.mesh:
			total += mi.mesh.get_surface_count()
	return total


## The head bone's origin in the avatar's space, at rest (for framing a face).
func head_height() -> float:
	if _skel == null:
		return 1.5
	var bone := _skel.find_bone(HEAD_BONE)
	if bone < 0:
		return 1.5
	return (_relative(_skel) * _skel.get_bone_global_rest(bone)).origin.y


func _hang(slot: RiderPart.Slot) -> void:
	if _head_space == null:
		return
	var part := RiderCatalog.find(look.part(slot))
	if part == null:
		return
	if slot == RiderPart.Slot.HAIR:
		var hat := RiderCatalog.find(look.headgear)
		if hat and hat.hides_hair:
			return
	var node := part.model.instantiate() as Node3D
	_head_space.add_child(node)
	_worn[slot] = node
	_paint(node, part)
	refit(slot)
	if slot != RiderPart.Slot.HEADGEAR:
		_reshape(node)


## Tints the skin under the hair and beard, so gaps in them do not show bare.
func _fill_hair() -> void:
	var head := _meshes_in_head_space(_worn.get(RiderPart.Slot.HEAD))
	var part := RiderCatalog.find(look.head)
	if head.is_empty() or part == null:
		return
	var covers: Array = []
	var tint := Color(0, 0, 0, 0)
	var key := String(look.head)
	for slot: RiderPart.Slot in [RiderPart.Slot.HAIR, RiderPart.Slot.BEARD]:
		var worn := _meshes_in_head_space(_worn.get(slot))
		for pair: Array in worn:
			covers.append([pair[0], pair[1], slot == RiderPart.Slot.BEARD])
			key += "|%s%s" % [look.part(slot), pair[1]]
			var mat := (pair[0] as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
			if mat and tint.a == 0.0:
				var dye: Color = mat.get_shader_parameter("hair_tint")
				tint = dye if dye.a > 0.0 else HairFill.average(mat.get_shader_parameter("albedo_map"))
				tint.a = 1.0
	for k in RiderLook.FACE_KEYS:
		key += "|%.2f" % look.get(k)
	for pair: Array in head:
		var mi: MeshInstance3D = pair[0]
		if covers.is_empty():
			continue
		HairFill.apply(pair, covers, part.marks, key)
		for surface in mi.mesh.get_surface_count():
			var mat := mi.get_surface_override_material(surface) as ShaderMaterial
			if mat:
				mat.set_shader_parameter("under_tint", tint)


## [mesh instance, its transform into head space] for everything in a worn part.
func _meshes_in_head_space(node: Node3D) -> Array:
	var out: Array = []
	if node == null:
		return out
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for mi: MeshInstance3D in meshes:
		var to_head := Transform3D()
		var at: Node = mi
		while at != _head_space:
			to_head = (at as Node3D).transform * to_head
			at = at.get_parent()
		out.append([mi, to_head])
	return out


## The face's changes, on the head and on what grows on it.
func _reshape(node: Node3D) -> void:
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for mi: MeshInstance3D in meshes:
		# from the mesh up to head space, the part's fit included
		var to_head := Transform3D()
		var at: Node = mi
		while at != _head_space:
			to_head = (at as Node3D).transform * to_head
			at = at.get_parent()
		FaceShaper.apply(mi, to_head, look)


## Gear: its meshes move onto the body's skeleton, which they were skinned to a copy of.
func _don(slot: RiderPart.Slot) -> void:
	if _skel == null:
		return
	var part := RiderCatalog.find(look.part(slot))
	if part == null:
		return
	var loose := part.model.instantiate() as Node3D
	_paint(loose, part)
	for mi: MeshInstance3D in loose.find_children("*", "MeshInstance3D", true, false):
		var keep := mi.transform
		mi.owner = null
		mi.get_parent().remove_child(mi)
		_skel.add_child(mi)
		mi.owner = _body
		mi.transform = keep
		mi.skeleton = NodePath("..")
		mi.set_meta("gear", true)
		BodyShaper.apply(mi, _skel, look, _body_fields)
	loose.free()


## A node that follows the Head bone but keeps the avatar's axes and metres, so a fit
## reads the same whatever the skeleton's own bone orientation and scale are.
func _make_head_space() -> Node3D:
	if _skel == null:
		return null
	var bone := _skel.find_bone(HEAD_BONE)
	if bone < 0:
		push_error("rider body %s has no '%s' bone" % [look.body, HEAD_BONE])
		return null
	var socket := BoneAttachment3D.new()
	socket.name = "HeadSocket"
	_skel.add_child(socket)
	socket.bone_name = HEAD_BONE
	var skel := _relative(_skel)
	var rest := _skel.get_bone_global_rest(bone)
	var space := Node3D.new()
	space.name = "HeadSpace"
	space.transform = (skel * rest).affine_inverse() * Transform3D(Basis(), (skel * rest).origin)
	socket.add_child(space)
	return space


## A descendant's transform in the avatar's space (works before entering the tree).
func _relative(node: Node3D) -> Transform3D:
	var out := Transform3D()
	var at: Node = node
	while at != self and at != null:
		if at is Node3D:
			out = (at as Node3D).transform * out
		at = at.get_parent()
	return out


func _seat() -> void:
	if _body == null:
		return
	_body.position = Vector3(0.0, BodyShaper.standing_lift(_skel, look) * _body.scale.y, 0.0)
	if not _mounted or _skel == null:
		return
	var bone := _skel.find_bone(HIP_BONE)
	if bone < 0:
		return
	var hips := _relative(_skel) * _seated_hips(bone)
	_body.position = Vector3.UP * SEAT_LIFT * _body.scale.y - hips


## How far the body is shifted from the avatar's origin (nothing on foot).
func seat_offset() -> Vector3:
	return _body.position if _body else Vector3.ZERO


## Where the hips are, in skeleton space, as the ride clip starts. Read from the clip and
## not the pose of the moment, so a jump rises off the saddle and a blend from standing
## cannot seat the rider wrong. Hips is the root bone.
func _seated_hips(bone: int) -> Vector3:
	if _anim and _anim.has_animation(&"ride"):
		var ride := _anim.get_animation(&"ride")
		for track in ride.get_track_count():
			if ride.track_get_type(track) == Animation.TYPE_POSITION_3D 					and String(ride.track_get_path(track)).ends_with(":" + HIP_BONE):
				return ride.position_track_interpolate(track, 0.0)
	return _skel.get_bone_global_rest(bone).origin


static var _hair_shader: Shader


## The rider shader drawing both faces, so a lock seen from behind is not a hole.
static func _two_sided() -> Shader:
	if _hair_shader == null:
		_hair_shader = Shader.new()
		_hair_shader.code = SHADER.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;")
	return _hair_shader


func _paint(root: Node3D, part: RiderPart) -> void:
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mi: MeshInstance3D in meshes:
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var m := ShaderMaterial.new()
			var strands := part.slot == RiderPart.Slot.HAIR or part.slot == RiderPart.Slot.BEARD
			m.shader = _two_sided() if strands else SHADER
			if src:
				m.set_shader_parameter("albedo_map", src.albedo_texture)
				m.set_shader_parameter("base_color", src.albedo_color)
			m.set_shader_parameter("mask_map", part.mask)
			m.set_shader_parameter("use_mask", part.mask != null)
			m.set_shader_parameter("whole_zone", Vector3(
					float(part.whole == RiderPart.Zone.SKIN),
					float(part.whole == RiderPart.Zone.HAIR),
					float(part.whole == RiderPart.Zone.CLOTH)))
			m.set_shader_parameter("zone_light", part.zone_light)
			# gear's mask reads leather and fur where a body's reads skin and hair
			var gear := part.is_gear()
			m.set_shader_parameter("skin_tint", look.leather_color if gear else look.skin)
			var hair := look.hair_color
			if part.slot == RiderPart.Slot.BEARD and look.beard_color.a > 0.0:
				hair = look.beard_color
			m.set_shader_parameter("hair_tint", look.fur_color if gear else hair)
			m.set_shader_parameter("cloth_tint", look.cloth_color)
			mi.set_surface_override_material(s, m)
