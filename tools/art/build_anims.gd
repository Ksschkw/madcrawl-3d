extends SceneTree
## Builds creatures/anims/biped.res from the rotations tools/art/biped.py saved.
##   godot --headless --path . --script res://tools/art/build_anims.gd

const SRC := "res://raw/meshy/biped_anims.json"
const OUT := "res://creatures/anims/biped.res"
const SKEL := "Armature/Skeleton3D"
const STEP := 2        # 24 fps in, 12 fps keys: rotations are interpolated anyway


func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SRC))
	var bones: Array = data.bones
	var parents: Array = data.parents
	var fps: float = data.fps
	var lib := AnimationLibrary.new()
	for clip: String in data.clips:
		var c: Dictionary = data.clips[clip]
		var frames: int = c.pos.size()
		var a := Animation.new()
		a.length = (frames - 1) / fps
		a.loop_mode = Animation.LOOP_LINEAR if c.loop else Animation.LOOP_NONE
		if c.has("hit_at"):
			a.set_meta(&"hit_at", float(c.hit_at))
		var keys: Array[int] = []
		for f in range(0, frames, STEP):
			keys.append(f)
		if keys[-1] != frames - 1:
			keys.append(frames - 1)
		var hips := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(hips, "%s:%s" % [SKEL, data.hips])
		for f in keys:
			var p: Array = c.pos[f]
			a.position_track_insert_key(hips, f / fps, Vector3(p[0], p[1], p[2]))
		for i in bones.size():
			var bone: String = bones[i]
			# bones at the tips move no skin
			if bone.ends_with("_End") or bone == "headfront" or bone.ends_with("Middle4"):
				continue
			var up := bones.find(parents[i])
			var t := a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(t, "%s:%s" % [SKEL, bone])
			for f in keys:
				var q := _quat(c.rot[i][f])
				if up >= 0:
					q = _quat(c.rot[up][f]).inverse() * q
				a.rotation_track_insert_key(t, f / fps, q.normalized())
		lib.add_animation(clip, a)
	DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
	var err := ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	print("ANIMS clips=%d err=%d bytes=%d" % [lib.get_animation_list().size(), err,
		FileAccess.get_file_as_bytes(OUT).size()])
	_rider(data)
	quit()


## The same clips on the people's skeleton (beast-gen riders: their own bone names, faces -Z,
## arms hanging at an angle). Each rider bone is first turned to point the way the donor's
## bone does at rest, then given the donor's world turn for the frame.
const RIDER_OUT := "res://creatures/anims/rider.res"
const RIDER_BODY := "res://people/models/jockey_m.glb"
## rider bone -> [donor bone, donor child (aim), rider child (aim)]
const MAP := {
	"Hips": ["Hips", "Spine", "Spine"], "Spine": ["Spine", "Spine1", "Chest"],
	"Chest": ["Spine2", "Neck", "Neck"], "Neck": ["Neck", "Head", "Head"], "Head": ["Head", "", ""],
	"ShoulderL": ["LeftShoulder", "LeftArm", "UpperArmL"], "UpperArmL": ["LeftArm", "LeftForeArm", "LowerArmL"],
	"LowerArmL": ["LeftForeArm", "LeftHand", "HandL"], "HandL": ["LeftHand", "", ""],
	"ShoulderR": ["RightShoulder", "RightArm", "UpperArmR"], "UpperArmR": ["RightArm", "RightForeArm", "LowerArmR"],
	"LowerArmR": ["RightForeArm", "RightHand", "HandR"], "HandR": ["RightHand", "", ""],
	"UpperLegL": ["LeftUpLeg", "LeftLeg", "LowerLegL"], "LowerLegL": ["LeftLeg", "LeftFoot", "FootL"],
	"FootL": ["LeftFoot", "", ""],
	"UpperLegR": ["RightUpLeg", "RightLeg", "LowerLegR"], "LowerLegR": ["RightLeg", "RightFoot", "FootR"],
	"FootR": ["RightFoot", "", ""],
}
## bones that carry on from their parent's aim (no child to point at)
const FOLLOW := {"HandL": "LowerArmL", "HandR": "LowerArmR"}


func _rider(data: Dictionary) -> void:
	var scene: Node = (load(RIDER_BODY) as PackedScene).instantiate()
	var skel: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var bones: Array = data.bones
	var rest: Dictionary = data.rest
	var half := Quaternion(Vector3.UP, PI)     # the donor faces +Z, riders face -Z
	var pre := "mixamorig_"
	var donor_at := func(n: String) -> Vector3:
		var key := pre + n if rest.has(pre + n) else n
		var p: Array = rest[key]
		return half * Vector3(p[0], p[1], p[2])
	var align := {}
	for r: String in MAP:
		var m: Array = MAP[r]
		var i := skel.find_bone(r)
		if m[1] == "" or i < 0:
			align[r] = Quaternion.IDENTITY
			continue
		var mine := (skel.get_bone_global_rest(skel.find_bone(m[2])).origin - skel.get_bone_global_rest(i).origin).normalized()
		var theirs := ((donor_at.call(m[1]) as Vector3) - (donor_at.call(m[0]) as Vector3)).normalized()
		align[r] = Quaternion(mine, theirs)
	for r: String in FOLLOW:
		align[r] = align[FOLLOW[r]]
	var hip_h := skel.get_bone_global_rest(skel.find_bone("Hips")).origin.y
	var lib := AnimationLibrary.new()
	for clip: String in data.clips:
		var c: Dictionary = data.clips[clip]
		var frames: int = c.pos.size()
		var a := Animation.new()
		a.length = (frames - 1) / float(data.fps)
		a.loop_mode = Animation.LOOP_LINEAR if c.loop else Animation.LOOP_NONE
		if c.has("hit_at"):
			a.set_meta(&"hit_at", float(c.hit_at))
		var keys: Array[int] = []
		for f in range(0, frames, STEP):
			keys.append(f)
		if keys[-1] != frames - 1:
			keys.append(frames - 1)
		var hips := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(hips, "%s:Hips" % SKEL)
		for f in keys:
			var p: Array = c.pos[f]
			var x: float = p[0]
			var y: float = p[1]
			var z: float = p[2]
			# the game moves the body: a clip may only shift it where it falls down on purpose
			if not (clip in ["death", "knockdown", "getup"]):
				x -= float(c.pos[0][0])
				z -= float(c.pos[0][2])
			if clip == "roll":
				x = 0.0
				z = 0.0
			elif clip in ["jump", "land"]:
				y = minf(y, 1.04)
			elif clip == "fall":
				y = 1.0
			a.position_track_insert_key(hips, f / float(data.fps), half * Vector3(x, y, z) * hip_h)
		var tracks := {}
		for r: String in MAP:
			tracks[r] = a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(tracks[r], "%s:%s" % [SKEL, r])
		for f in keys:
			var world := {}
			for b in skel.get_bone_count():
				var name := skel.get_bone_name(b)
				var parent := skel.get_bone_parent(b)
				var up_q: Quaternion = world.get(skel.get_bone_name(parent), Quaternion.IDENTITY) if parent >= 0 else Quaternion.IDENTITY
				var q: Quaternion
				if MAP.has(name):
					var donor: String = MAP[name][0]
					var di := bones.find(pre + donor)
					var delta := half * _quat(c.rot[di][f]) * half.inverse()
					q = delta * (align[name] as Quaternion) * skel.get_bone_global_rest(b).basis.get_rotation_quaternion()
					a.rotation_track_insert_key(tracks[name], f / float(data.fps), (up_q.inverse() * q).normalized())
				else:
					q = up_q * skel.get_bone_rest(b).basis.get_rotation_quaternion()
				world[name] = q
		lib.add_animation(clip, a)
	var err := ResourceSaver.save(lib, RIDER_OUT, ResourceSaver.FLAG_COMPRESS)
	print("RIDER clips=%d err=%d bytes=%d" % [lib.get_animation_list().size(), err,
		FileAccess.get_file_as_bytes(RIDER_OUT).size()])
	scene.free()


func _quat(v: Array) -> Quaternion:
	return Quaternion(v[0], v[1], v[2], v[3]).normalized()
