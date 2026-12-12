class_name CreatureModel
extends Node3D
## A Meshy biped (tools/art/biped.py) in place of the primitive body: painted mesh with the
## ink line, the shared animation library, eyes on the head and a socket in the right hand.
## The model faces +Z in the file, so it is turned to face -Z like everything else.

const DIR := "res://creatures/models/"
const ANIMS := "res://creatures/anims/biped.res"
const SHADER := preload("res://shaders/toon_tex.gdshader")
# fade times are real seconds: Godot counts them in animation time, so they are scaled by speed
const BLEND := 0.32          ## cross-fade between looping states
const SNAPPY := 0.22        ## into a blow, a flinch or a fall: smooth 3D pose tweening

static var _mats := {}
static var _again: AnimationLibrary
static var _again_rigged := {}     ## id -> the second-name library of a rigged static creature
const LOOPS := [&"idle", &"walk", &"run", &"guard", &"stagger"]

var held := false           ## stiff as a board: no clip starts or moves on until let go
var pupils: Array[Node3D] = []
var anims: AnimationPlayer
var hand: Node3D            ## put a held thing under here
var height := 1.0
var meta := {}              ## the biped's measurements (empty for a rigged non-biped)
var head_top := 0.3         ## how far above the head bone the model's highest point is
var _skeleton: Skeleton3D


static func exists(id: StringName) -> bool:
	return ResourceLoader.exists("%s%s.glb" % [DIR, id]) and ResourceLoader.exists("%s%s.json" % [DIR, id]) \
		and ResourceLoader.exists(ANIMS)


## Null if the files are not there: the caller keeps its primitives.
static func make(id: StringName, eye_color := Color("0b0a0a")) -> CreatureModel:
	if not exists(id):
		return null
	var m := CreatureModel.new()
	m._build(id, eye_color)
	return m


func _build(id: StringName, eye_color: Color) -> void:
	name = "Model"
	meta = (load("%s%s.json" % [DIR, id]) as JSON).data
	height = meta.height
	var scene: Node3D = (load("%s%s.glb" % [DIR, id]) as PackedScene).instantiate()
	scene.rotation.y = PI
	add_child(scene)
	_skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	# position tracks are in hip heights, so one library fits every size
	_skeleton.motion_scale = meta.hip
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _material(id, mi)
		mi.material_overlay = Look.ink(0.011)
		# the animations reach outside the rest pose's box
		mi.extra_cull_margin = height
	anims = AnimationPlayer.new()
	scene.add_child(anims)
	anims.add_animation_library(&"", load(ANIMS))
	# the same clips under a second name: a clip can only cross-fade into a different one
	# (a second library object, or Godot refuses it; the Animations in it are shared)
	anims.add_animation_library(&"again", _copy_of(load(ANIMS)))
	anims.playback_default_blend_time = BLEND
	anims.play(&"idle")
	_add_eyes(meta, eye_color)
	hand = socket(&"RightHand")
	head_top = height - float(meta.head[1])


## A creature that is not a biped, rigged by tools/art/rig_static.py: its own skeleton and
## clips (same names as the biped library) come in its file, which is 1 m tall. Null if the
## file has no clips, so the caller keeps it as a still mesh.
static func from_rigged(id: StringName, scene: Node3D, h: float) -> CreatureModel:
	var players := scene.find_children("*", "AnimationPlayer", true, false)
	var skels := scene.find_children("*", "Skeleton3D", true, false)
	if players.is_empty() or skels.is_empty():
		return null
	var m := CreatureModel.new()
	m.name = "Model"
	m.height = h
	m.head_top = h * 0.12
	m.add_child(scene)
	m._skeleton = skels[0]
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _material(StringName("static_" + String(id)), mi)
		mi.material_overlay = Look.ink(0.011)
		mi.extra_cull_margin = h
	m.anims = players[0]
	var lib := m.anims.get_animation_library(&"")
	for clip in LOOPS:
		if lib.has_animation(clip):
			lib.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if not _again_rigged.has(id):
		var again := AnimationLibrary.new()
		for clip in lib.get_animation_list():
			again.add_animation(clip, lib.get_animation(clip))
		_again_rigged[id] = again
	m.anims.add_animation_library(&"again", _again_rigged[id])
	m.anims.playback_default_blend_time = BLEND
	m.anims.play(&"idle")
	m.hand = m.socket(&"RightHand")
	return m


## A node that rides a bone. Its axes are the model's: +Y up, +Z out of the face.
## A rigged non-biped has no hands or spine: the nearest bone it has stands in.
func socket(bone: StringName) -> Node3D:
	var on := BoneAttachment3D.new()
	on.bone_name = "mixamorig_%s" % bone
	if _skeleton.find_bone(on.bone_name) < 0:
		for other: String in [String(bone), "Head", "Seg2", "Stalks", "Body", "Seg1", "Root"]:
			if _skeleton.find_bone(other) >= 0:
				on.bone_name = other
				break
	_skeleton.add_child(on)
	var at := Node3D.new()
	on.add_child(at)
	return at


static func _copy_of(from: AnimationLibrary) -> AnimationLibrary:
	if _again == null:
		_again = AnimationLibrary.new()
		for clip in from.get_animation_list():
			_again.add_animation(clip, from.get_animation(clip))
	return _again


static func _material(id: StringName, mi: MeshInstance3D) -> ShaderMaterial:
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		var from := mi.mesh.surface_get_material(0) as BaseMaterial3D
		if from:
			m.set_shader_parameter(&"albedo", from.albedo_texture)
		_mats[id] = m
	return _mats[id]


## Faces are painted without eyes: these are the live ones, plain dark dots with no whites
## (owner, 2026-12-07; docs/plan/13 §4).
func _add_eyes(meta: Dictionary, color: Color) -> void:
	var on_head := BoneAttachment3D.new()
	on_head.bone_name = "mixamorig_Head"
	_skeleton.add_child(on_head)
	var head := Vector3(meta.head[0], meta.head[1], meta.head[2])
	var r: float = meta.eye_r
	for at: Array in meta.eyes:
		var eye := Look.part(on_head, Look.ball(r * 0.68), color, Vector3(at[0], at[1], at[2]) - head)
		eye.scale = Vector3(1.0, 1.25, 0.6)
		pupils.append(eye)


## Plays `clip` unless it is already playing. `speed` can change every frame.
## Stops dead where it is, mid-step or mid-swing; letting go carries on from there.
func hold(on: bool) -> void:
	if held == on:
		return
	held = on
	if on:
		anims.pause()
	else:
		anims.play()


func play(clip: StringName, speed := 1.0, blend := BLEND) -> void:
	if held:
		return
	if current() != clip or not anims.is_playing():
		anims.play(clip, blend * maxf(speed, 1.0))
	anims.speed_scale = speed


## The clip showing, whichever of its two names it is under.
func current() -> StringName:
	return StringName(String(anims.current_animation).trim_prefix("again/"))


## Starts a one-shot from the beginning even if it is the current clip.
## No stop() here: that throws away the pose the cross-fade starts from.
func restart(clip: StringName, speed := 1.0, from := 0.0, blend := SNAPPY) -> void:
	if held:
		return
	var as_name := clip
	if anims.assigned_animation == String(clip):
		as_name = StringName("again/%s" % clip)
	anims.play(as_name, maxf(blend, 0.18) * maxf(speed, 1.0))
	anims.speed_scale = speed
	if from > 0.0:
		anims.seek(from, true)


## Plays a swing so that its blow lands exactly `seconds` from now.
func swing(clip: StringName, seconds: float) -> void:
	var hit_at: float = anims.get_animation(clip).get_meta(&"hit_at", 0.5)
	var speed := clampf(hit_at / maxf(seconds, 0.05), 0.7, 2.6)
	restart(clip, speed, maxf(0.0, hit_at - seconds * speed))


## Holds the last frame of a clip (lying asleep, fallen).
func pose_end(clip: StringName) -> void:
	if held:
		return
	anims.play(clip, 0.0)
	anims.seek(anims.get_animation(clip).length, true)
	anims.pause()
