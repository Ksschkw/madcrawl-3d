class_name Smash
extends Node3D
## Smashing things into solid chunks. Adapted from beast-gen's scripts/world/smash.gd, which
## uses the Smash The Mesh addon (cloudofoz, MIT). The chunk caches are baked ahead of time
## by tools/build_smash.gd, so nothing is fractured while you play: a break loads a cached
## scene, throws the pieces about with physics, lets them lie a few seconds, then shrinks
## them away.

const STM := preload("res://addons/smash_the_mesh/stm_cached_instance.gd")
const CHUNK_LAYER := 2           ## pieces touch the world but block nobody
const CHUNK_LIFE := 4.0
const MAX_BURSTS := 6
## each piece shrinks about its own centre by this (they fly apart, so the gaps never show)
const SHRINK := 0.66

static var inst: Smash

var _bursts: Array = []          ## [STM instance, seconds left]
var _mats := {}                  ## colour -> material


func _enter_tree() -> void:
	inst = self


func _exit_tree() -> void:
	if inst == self:
		inst = null


func _physics_process(dt: float) -> void:
	for i in range(_bursts.size() - 1, -1, -1):
		_bursts[i][1] -= dt
		if _bursts[i][1] <= 0.0:
			_fade(_bursts[i][0])
			_bursts.remove_at(i)


## Breaks one of each far below the world, so the first real break does not hitch.
func warm() -> void:
	for k: StringName in [&"pillar", &"crate", &"barrel", &"urn"]:
		burst(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.2), Vector3(0, -60, 0)), Vector3.ZERO, 0.0)
	for b in _bursts:
		b[1] = 0.4


func _tint(c: Color) -> StandardMaterial3D:
	c = c.darkened(0.12)
	var key := c.to_html(false)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.95
		m.vertex_color_use_as_albedo = true
		_mats[key] = m
	return _mats[key]


## Breaks the cached mesh `kind` at `xf` (its scale sizes the pieces) and throws the pieces
## along `vel`, `spread` m/s outward.
func burst(kind: StringName, xf: Transform3D, vel: Vector3, spread: float, tint := Color(0.5, 0.45, 0.4)) -> void:
	while _bursts.size() >= MAX_BURSTS:
		_drop(_bursts.pop_front()[0])
	var s = STM.new()
	s.chunk_opt_preload = false
	# naming the cache while cache_write is on skips the addon's metadata reload (it would try
	# to load the bake's source mesh by an empty path); then turn writing off
	s.cache_write = true
	s.cache_name = String(kind)
	s.cache_write = false
	s.cache_baked_physics = false
	s.phys_collision_layer = CHUNK_LAYER
	s.phys_mask_layer = 1
	s.phys_total_mass = 3.0
	add_child(s)
	s.global_transform = xf
	s.smash_the_mesh()
	_shrink(s, xf.basis.get_scale())
	if s.rb_parent:
		var mat := _tint(tint)
		for rb: Node in s.rb_parent.get_children():
			var mi := _piece_mesh(rb)
			if mi:
				mi.material_override = mat
	_bursts.append([s, CHUNK_LIFE])
	await get_tree().physics_frame      # the chunks must be in the physics space first
	if not is_instance_valid(s):
		return
	var centre := xf.origin
	s.chunks_iterate(func(rb: RigidBody3D, _from) -> void:
		var out := rb.global_position - centre
		out = (out.normalized() if out.length_squared() > 1e-4 else Vector3.UP) + Vector3.UP * 0.6
		rb.linear_velocity = vel * randf_range(0.45, 0.9) + out.normalized() * spread * randf_range(0.6, 1.2)
		rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (3.0 + spread)
	)


## Shrinks each piece about its own centre. Each is RigidBody > CollisionShape (at the piece's
## centre) > Mesh, so scaling the shape node scales both about the centre.
func _shrink(s, _scale: Vector3) -> void:
	if s.rb_parent == null:
		return
	for rb: Node in s.rb_parent.get_children():
		var cs := rb.get_child(0) as Node3D
		cs.transform = cs.transform.scaled_local(Vector3.ONE * SHRINK)


func _piece_mesh(rb: Node) -> MeshInstance3D:
	var c := rb.get_child(0)
	return c as MeshInstance3D if c is MeshInstance3D else c.get_child(0) as MeshInstance3D


## Shrinks the pieces away, then frees them.
func _fade(n: Node) -> void:
	if not is_instance_valid(n):
		return
	if not (n is STMInstance3D) or n.rb_parent == null:
		_drop(n)
		return
	var meshes: Array[Node3D] = []
	for rb in n.rb_parent.get_children():
		if rb is RigidBody3D:
			(rb as RigidBody3D).freeze = true          # bodies must not be scaled: shrink the mesh
		meshes.append((rb as Node).get_child(0))
	var tw := create_tween().set_parallel()
	for m in meshes:
		tw.tween_property(m, "scale", m.scale * 0.01, 0.45).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(_drop.bind(n))


func _drop(n: Node) -> void:
	if is_instance_valid(n):
		n.queue_free()
