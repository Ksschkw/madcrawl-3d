class_name BodyShaper
## Makes a body, or the gear on it, thinner or heavier, softer or more muscled, flatter
## or rounder in the belly, and longer or shorter in the arms and legs. It moves the
## rest-pose points relative to the bones they follow, so the skeleton and clips are
## untouched and gear stays on top of the body. The result is remembered per mesh and shape.

## metres at a full step, per bone: [build, muscle]. Head, neck, hands and feet stay put,
## so the head still meets the neck.
const GROW := {
	"Hips": [0.022, 0.004], "Spine": [0.030, 0.004], "Chest": [0.022, 0.022],
	"Shoulder": [0.012, 0.024], "UpperArm": [0.015, 0.021], "LowerArm": [0.010, 0.013],
	"UpperLeg": [0.022, 0.014], "LowerLeg": [0.012, 0.009],
}
const ARM_GROW := {"Shoulder": 0.012, "UpperArm": 0.022, "LowerArm": 0.015}
const LEG_GROW := {"UpperLeg": 0.024, "LowerLeg": 0.015}
## the bone each one points at, which with its own origin makes its axis
const ALONG := {
	"Hips": "Spine", "Spine": "Chest", "Chest": "Neck", "Shoulder": "UpperArm",
	"UpperArm": "LowerArm", "LowerArm": "Hand", "UpperLeg": "LowerLeg", "LowerLeg": "Foot",
}
const BELLY := 0.075
## thinning goes less far than thickening, before limbs start to fold in on themselves
const THINNING := 0.7
## how far a full step of arm_length or leg_length stretches/shrinks those limbs
const LENGTH_RANGE := 0.14

static var _made := {}
## cell size of the body's growth field that gear reads
const FIELD_CELL := 0.03


static func wanted(look: RiderLook) -> bool:
	return not (is_zero_approx(look.build) and is_zero_approx(look.muscle) and is_zero_approx(look.belly)
		and is_zero_approx(look.arm_shape) and is_zero_approx(look.arm_length)
		and is_zero_approx(look.leg_shape) and is_zero_approx(look.leg_length))


## Gives `mi` (skinned to `skel`) its shape for this look. Must be called before
## `stretch_skeleton` so `skel` is still in its original rest pose.
## A body returns its growth field (pass the bodies' fields as `follow` for gear, so
## gear grows exactly as much as the skin under it); gear returns null.
static func apply(mi: MeshInstance3D, skel: Skeleton3D, look: RiderLook, follow: Array = []) -> Variant:
	if not wanted(look) or mi.mesh == null or mi.skin == null:
		return null
	var ids := ""
	for f: Dictionary in follow:
		ids += "|%d" % f.id
	var key := "%d|%d|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f%s" % [
		mi.mesh.get_instance_id(), mi.skin.get_instance_id(),
		look.build, look.muscle, look.belly, look.arm_shape, look.arm_length, look.leg_shape, look.leg_length, ids]
	if not _made.has(key):
		var built := _shaped(mi, skel, look, follow)
		_made[key] = [mi.mesh, mi.skin, built[0], built[1], built[2]]
	mi.mesh = _made[key][2]
	if _made[key][3] != null:
		mi.skin = _made[key][3]
	var field: Variant = _made[key][4]
	if field != null:
		(field as Dictionary).to_parent = mi.transform
	return field


## How much the body grew near `p` (in the field's mesh space), from its cells.
static func _grow_at(field: Dictionary, p: Vector3) -> Array:
	var cells: Dictionary = field.cells
	var c := Vector3i((p / FIELD_CELL).floor())
	for ring in [1, 2, 3]:
		var sum := Vector3.ZERO
		var wsum := 0.0
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				for z in range(-ring, ring + 1):
					var cell: Variant = cells.get(c + Vector3i(x, y, z))
					if cell == null:
						continue
					var d := p.distance_to(cell[1])
					var w := 1.0 / ((d + 0.01) * (d + 0.01))
					sum += (cell[0] as Vector3) * w
					wsum += w
		if wsum > 0.0:
			return [sum / wsum, true]
	return [Vector3.ZERO, false]


## Scales the skeleton's arm and leg bone rest lengths to match `_shaped`. Call once
## per rider after all `apply()` calls.
static func stretch_skeleton(skel: Skeleton3D, look: RiderLook) -> void:
	if skel == null:
		return
	var arm_k := 1.0 + LENGTH_RANGE * look.arm_length
	var leg_k := 1.0 + LENGTH_RANGE * look.leg_length
	if not is_equal_approx(arm_k, 1.0):
		for bname: String in ["LowerArmL", "LowerArmR", "HandL", "HandR"]:
			var idx := skel.find_bone(bname)
			if idx >= 0:
				var rest := skel.get_bone_rest(idx)
				rest.origin *= arm_k
				skel.set_bone_rest(idx, rest)
				skel.set_bone_pose_position(idx, rest.origin)
	if not is_equal_approx(leg_k, 1.0):
		for bname: String in ["LowerLegL", "LowerLegR", "FootL", "FootR"]:
			var idx := skel.find_bone(bname)
			if idx >= 0:
				var rest := skel.get_bone_rest(idx)
				rest.origin *= leg_k
				skel.set_bone_rest(idx, rest)
				skel.set_bone_pose_position(idx, rest.origin)


## How much to lift a standing rider so feet stay at y = 0 when `leg_length` changes.
static func standing_lift(skel: Skeleton3D, look: RiderLook) -> float:
	if skel == null or is_zero_approx(look.leg_length):
		return 0.0
	var upper := skel.find_bone("UpperLegL")
	var foot := skel.find_bone("FootL")
	if upper < 0 or foot < 0:
		return 0.0
	var dy := skel.get_bone_global_rest(foot).origin.y - skel.get_bone_global_rest(upper).origin.y
	var d := LENGTH_RANGE * look.leg_length
	return -dy * d / (1.0 + d)


static func _limb_plan(skel: Skeleton3D, look: RiderLook) -> Dictionary:
	# bone_idx -> [start_shift, end_shift, seg_origin, seg_vec_inv_len2]
	var plan := {}
	for spec: Array in [
		["UpperArm", "LowerArm", "Hand", LENGTH_RANGE * look.arm_length],
		["UpperLeg", "LowerLeg", "Foot", LENGTH_RANGE * look.leg_length],
	]:
		var scale_d: float = spec[3]
		if is_zero_approx(scale_d):
			continue
		for side: String in ["L", "R"]:
			var b0 := skel.find_bone(String(spec[0]) + side)
			var b1 := skel.find_bone(String(spec[1]) + side)
			var b2 := skel.find_bone(String(spec[2]) + side)
			if b0 < 0 or b1 < 0 or b2 < 0:
				continue
			var p0 := skel.get_bone_global_rest(b0).origin
			var p1 := skel.get_bone_global_rest(b1).origin
			var p2 := skel.get_bone_global_rest(b2).origin
			var v0 := p1 - p0
			var v1 := p2 - p1
			var d1 := v0 * scale_d
			var d2 := v1 * scale_d
			plan[b0] = [Vector3.ZERO, d1, p0, v0 / maxf(v0.length_squared(), 1e-6)]
			plan[b1] = [d1, d1 + d2, p1, v1 / maxf(v1.length_squared(), 1e-6)]
			plan[b2] = [d1 + d2, d1 + d2, p2, Vector3.ZERO]
			for bi in skel.get_bone_count():
				if _is_descendant(skel, bi, b2):
					plan[bi] = [d1 + d2, d1 + d2, p2, Vector3.ZERO]
	return plan


static func _is_descendant(skel: Skeleton3D, bone: int, ancestor: int) -> bool:
	var p := skel.get_bone_parent(bone)
	while p >= 0:
		if p == ancestor:
			return true
		p = skel.get_bone_parent(p)
	return false


static func _shaped(mi: MeshInstance3D, skel: Skeleton3D, look: RiderLook, follow: Array = []) -> Array:
	var skin := mi.skin
	var binds := skin.get_bind_count()
	var from := PackedVector3Array()
	var way := PackedVector3Array()
	var amount := PackedFloat32Array()
	var trunk := PackedFloat32Array()      ## how much of the belly each bone carries
	var bind_bone := PackedInt32Array()
	from.resize(binds)
	way.resize(binds)
	amount.resize(binds)
	trunk.resize(binds)
	bind_bone.resize(binds)
	var build := look.build * (1.0 if look.build > 0.0 else THINNING)
	var muscle := look.muscle * (1.0 if look.muscle > 0.0 else THINNING)
	var arm_shape := look.arm_shape * (1.0 if look.arm_shape > 0.0 else THINNING)
	var leg_shape := look.leg_shape * (1.0 if look.leg_shape > 0.0 else THINNING)
	var plan := _limb_plan(skel, look)
	var new_skin: Skin = null
	if not plan.is_empty():
		new_skin = skin.duplicate() as Skin
	for i in binds:
		var bone_name := String(skin.get_bind_name(i))
		var b_idx := skel.find_bone(bone_name) if bone_name != "" else skin.get_bind_bone(i)
		if bone_name == "":
			bone_name = skel.get_bone_name(b_idx)
		bind_bone[i] = b_idx
		if new_skin != null and plan.has(b_idx):
			var shift: Vector3 = plan[b_idx][0]
			if shift != Vector3.ZERO:
				var orig_rest := skel.get_bone_global_rest(b_idx)
				var shifted_rest := Transform3D(orig_rest.basis, orig_rest.origin + shift)
				new_skin.set_bind_pose(i, skin.get_bind_pose(i) * orig_rest * shifted_rest.affine_inverse())
		var plain := bone_name.trim_suffix("L").trim_suffix("R")
		trunk[i] = 1.0 if plain == "Spine" or plain == "Hips" else (0.4 if plain == "Chest" else 0.0)
		if not GROW.has(plain):
			continue
		var side := bone_name.substr(plain.length())
		var bone := skel.find_bone(bone_name)
		var tip := skel.find_bone(ALONG[plain] + (side if skel.find_bone(ALONG[plain]) < 0 else ""))
		if bone < 0 or tip < 0:
			continue
		from[i] = skel.get_bone_global_rest(bone).origin
		way[i] = (skel.get_bone_global_rest(tip).origin - from[i]).normalized()
		amount[i] = GROW[plain][0] * build + GROW[plain][1] * muscle \
			+ float(ARM_GROW.get(plain, 0.0)) * arm_shape + float(LEG_GROW.get(plain, 0.0)) * leg_shape
	var waist := skel.find_bone("Spine")
	var navel := skel.get_bone_global_rest(waist).origin.y + 0.03 if waist >= 0 else 1.05

	var source := mi.mesh
	var out := ArrayMesh.new()
	var cells := {}                        # a body's growth, cell -> [mean growth, mean point]
	var counts := {}
	var gear := not follow.is_empty()
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / points.size()
		for v in points.size():
			var p := points[v]
			var move := Vector3.ZERO
			var grow := Vector3.ZERO
			var middle := 0.0
			for j in per:
				var w := weights[v * per + j]
				if w <= 0.001:
					continue
				var b := bones[v * per + j]
				middle += trunk[b] * w
				if amount[b] != 0.0:
					var off := p - from[b]
					off -= way[b] * off.dot(way[b])
					var r := off.length()
					if r > 0.0005:
						grow += off / r * (amount[b] * w * minf(r / 0.04, 1.0))
				var b_idx := bind_bone[b]
				if plan.has(b_idx):
					var entry: Array = plan[b_idx]
					var s0: Vector3 = entry[0]
					var s1: Vector3 = entry[1]
					if s0 == s1:
						move += s0 * w
					else:
						var seg_v: Vector3 = entry[3]
						var t := clampf((p - (entry[2] as Vector3)).dot(seg_v), 0.0, 1.0)
						move += s0.lerp(s1, t) * w
			if look.belly != 0.0 and middle > 0.0 and p.z < 0.02:      # riders face -Z
				var high := (p.y - navel) / 0.13
				var wide := p.x / 0.17
				var bulge := exp(-high * high - wide * wide) * clampf((0.02 - p.z) / 0.08, 0.0, 1.0)
				var k := look.belly * (1.0 if look.belly > 0.0 else 0.35)
				grow.z -= BELLY * k * bulge * minf(middle, 1.0)
			if gear:
				# the skin under it: take the growth of the nearest body, else keep its own
				var best: Array = []
				for f: Dictionary in follow:
					var at: Vector3 = (f.to_parent as Transform3D).affine_inverse() * (mi.transform * p)
					var got := _grow_at(f, at)
					if got[1]:
						best = [(f.to_parent as Transform3D).basis * (got[0] as Vector3)]
						break
				if not best.is_empty():
					grow = mi.transform.basis.inverse() * (best[0] as Vector3)
			else:
				var key := Vector3i((p / FIELD_CELL).floor())
				if not cells.has(key):
					cells[key] = [Vector3.ZERO, Vector3.ZERO]
					counts[key] = 0
				cells[key][0] += grow
				cells[key][1] += p
				counts[key] += 1
			points[v] = p + move + grow
		arrays[Mesh.ARRAY_VERTEX] = points
		var flags := (source as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		out.surface_set_material(s, source.surface_get_material(s))
	var field: Variant = null
	if not gear:
		for key: Vector3i in cells:
			cells[key][0] /= float(counts[key])
			cells[key][1] /= float(counts[key])
		field = {"cells": cells, "id": out.get_instance_id(), "to_parent": mi.transform}
	return [out, new_skin, field]
