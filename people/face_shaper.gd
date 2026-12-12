class_name FaceShaper
## Changes a face: jaw, chin, brows, eyes, nose, mouth and ears. It nudges the points of
## the head, and of the hair and beard so they stay on it, around the spots marked on the
## head part (RiderPart.marks). Nothing moves below the "floor" mark, so the head still
## meets the neck. The result is remembered per mesh and face.

static var _made := {}


static func wanted(look: RiderLook) -> bool:
	for key in RiderLook.FACE_KEYS:
		if not is_zero_approx(look.get(key)):
			return true
	return false


## Reshapes `mi`. `to_head` takes its points into head space (the Head bone's origin, the
## avatar's axes and metres), where the marks are.
static func apply(mi: MeshInstance3D, to_head: Transform3D, look: RiderLook) -> void:
	var head := RiderCatalog.find(look.head)
	if head == null or head.marks.is_empty() or mi.mesh == null or not wanted(look):
		return
	var key := "%d|%s|%s" % [mi.mesh.get_instance_id(), look.head, to_head]
	for k in RiderLook.FACE_KEYS:
		key += "|%.2f" % look.get(k)
	if not _made.has(key):
		_made[key] = [mi.mesh, _shaped(mi.mesh, to_head, head.marks, look)]   # holding the source keeps its id its own
	mi.mesh = _made[key][1]


static func _shaped(source: Mesh, to_head: Transform3D, marks: Dictionary, look: RiderLook) -> ArrayMesh:
	var back := to_head.affine_inverse()
	var out := ArrayMesh.new()
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in points.size():
			points[v] = back * moved(to_head * points[v], marks, look)
		arrays[Mesh.ARRAY_VERTEX] = points
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(s, source.surface_get_material(s))
	return out


## Where a point of the face goes.
static func moved(p: Vector3, marks: Dictionary, look: RiderLook) -> Vector3:
	var floor_y: float = marks.floor
	var keep := smoothstep(floor_y, floor_y + 0.025, p.y)
	if keep <= 0.0:
		return p
	var mirror := Vector3(-1.0 if p.x < 0.0 else 1.0, 1.0, 1.0)
	var move := Vector3.ZERO

	var jaw: Vector3 = marks.jaw
	var w := _near(Vector3(0.0, p.y - jaw.y, p.z - jaw.z), Vector3(1.0, 0.072, 0.095))
	move.x += p.x * 0.12 * look.jaw * w

	w = _near(p - (marks.chin as Vector3), Vector3(0.055, 0.035, 0.05))
	move += Vector3(0.0, -0.012, -0.006) * (look.chin * w)

	var brow: Vector3 = (marks.brow as Vector3) * mirror
	w = _near(p - brow, Vector3(0.045, 0.02, 0.045))
	move.y += 0.007 * look.brow * w

	var eye: Vector3 = (marks.eye as Vector3) * mirror
	w = _near(p - eye, Vector3(0.033, 0.024, 0.045))
	move += Vector3(p.x - eye.x, p.y - eye.y, 0.0) * (0.22 * look.eyes * w)

	var tip: Vector3 = marks.nose
	var root := tip + Vector3(0.0, 0.008, 0.026)
	w = _near(p - tip, Vector3(0.04, 0.042, 0.04))
	move += (p - root) * (0.3 * look.nose * w)

	var mouth: Vector3 = marks.mouth
	w = _near(p - mouth, Vector3(0.062, 0.026, 0.05))
	move.x += p.x * 0.22 * look.mouth * w

	var ear: Vector3 = (marks.ear as Vector3) * mirror
	w = _near(p - ear, Vector3(0.04, 0.055, 0.045))
	move += (p - Vector3(ear.x * 0.84, ear.y, ear.z)) * (0.28 * look.ears * w)

	return p + move * keep


## 1 at the spot, easing to 0 at `reach` away.
static func _near(off: Vector3, reach: Vector3) -> float:
	var d := (off / reach).length_squared()
	return (1.0 - d) * (1.0 - d) if d < 1.0 else 0.0
