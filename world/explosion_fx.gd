class_name ExplosionFX
extends Node3D
## Comic-inked explosion burst (GL Compatibility & web safe): expanding fiery core, dual
## shockwave rings, ember sparks, billowing smoke puffs, and flying debris chunks.

static var _ring_mesh: TorusMesh
static var _core_mesh: SphereMesh
static var _spark_mesh: BoxMesh
static var _puff_mesh: SphereMesh
static var _chunk_mesh: BoxMesh


static func spawn(world: Node, at: Vector3, power := 4.0) -> ExplosionFX:
	if world == null:
		return null
	var fx := ExplosionFX.new()
	fx.position = at + Vector3.UP * 0.25
	fx.set_meta(&"power", power)
	world.add_child(fx)
	return fx


static func _ensure_meshes() -> void:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.78
		_ring_mesh.outer_radius = 1.0
		_ring_mesh.rings = 16
		_ring_mesh.ring_segments = 8
	if _core_mesh == null:
		_core_mesh = SphereMesh.new()
		_core_mesh.radius = 0.55
		_core_mesh.height = 1.1
		_core_mesh.radial_segments = 14
		_core_mesh.rings = 7
	if _spark_mesh == null:
		_spark_mesh = BoxMesh.new()
		_spark_mesh.size = Vector3(0.14, 0.14, 0.26)
	if _puff_mesh == null:
		_puff_mesh = SphereMesh.new()
		_puff_mesh.radius = 0.42
		_puff_mesh.height = 0.84
		_puff_mesh.radial_segments = 10
		_puff_mesh.rings = 5
	if _chunk_mesh == null:
		_chunk_mesh = BoxMesh.new()
		_chunk_mesh.size = Vector3(0.24, 0.18, 0.22)


func _ready() -> void:
	_ensure_meshes()
	var power: float = clampf(float(get_meta(&"power", 4.0)), 1.5, 14.0)
	var scale_r := 1.4 + power * 0.36

	# 1. White-hot inner flash core -> orange -> smoke fade
	var core := MeshInstance3D.new()
	core.mesh = _core_mesh
	var core_mat := _unshaded_mat(Color(1.0, 0.92, 0.55, 0.96), true)
	core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)
	var tw := create_tween().set_parallel()
	tw.tween_property(core, ^"scale", Vector3.ONE * scale_r * 1.35, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(core_mat, ^"albedo_color", Color(1.0, 0.38, 0.08, 0.0), 0.32).set_ease(Tween.EASE_IN)

	# 2. Secondary comic fireball puffs around centre
	for i in 4:
		var lobe := MeshInstance3D.new()
		lobe.mesh = _core_mesh
		var lmat := _unshaded_mat(Color(1.0, 0.58, 0.14, 0.9), true)
		lobe.material_override = lmat
		lobe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * i / 4.0 + randf_range(-0.3, 0.3)
		var off := Vector3(cos(a), randf_range(0.2, 0.8), sin(a)) * (0.45 * scale_r)
		add_child(lobe)
		lobe.scale = Vector3.ONE * 0.4
		tw.tween_property(lobe, ^"position", off, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(lobe, ^"scale", Vector3.ONE * (0.8 + randf() * 0.45) * scale_r * 0.75, 0.34).set_ease(Tween.EASE_OUT)
		tw.tween_property(lmat, ^"albedo_color:a", 0.0, 0.36).set_delay(0.05)

	# 3. Ground shockwave ring (fiery amber) + tilted air blast ring (warm white)
	for spec: Array in [
		[Color(1.0, 0.55, 0.15, 0.85), Vector3(0.25, 0.45, 0.25), Vector3(scale_r * 1.9, 0.35, scale_r * 1.9), Vector3.ZERO, 0.44],
		[Color(1.0, 0.95, 0.78, 0.75), Vector3(0.2, 0.2, 0.2), Vector3(scale_r * 1.45, 0.25, scale_r * 1.45), Vector3(0.55, randf() * TAU, 0.35), 0.34],
	]:
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_mesh
		var rmat := _unshaded_mat(spec[0], true)
		ring.material_override = rmat
		ring.scale = spec[1]
		ring.rotation = spec[3]
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		tw.tween_property(ring, ^"scale", spec[2], spec[4]).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(rmat, ^"albedo_color:a", 0.0, spec[4]).set_ease(Tween.EASE_IN)

	# 4. Flying hot sparks & embers (CPU particles: reliable on GL Compatibility & web)
	var sparks := CPUParticles3D.new()
	sparks.mesh = _spark_mesh
	sparks.material_override = _unshaded_mat(Color(1.0, 0.78, 0.22, 1.0), true)
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = clampi(int(14 + power * 2.5), 14, 40)
	sparks.lifetime = 0.75
	sparks.direction = Vector3.UP
	sparks.spread = 82.0
	sparks.initial_velocity_min = 6.0 + power * 0.5
	sparks.initial_velocity_max = 13.0 + power * 0.9
	sparks.gravity = Vector3(0, -16.0, 0)
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.3
	sparks.scale_amount_curve = _fade_curve()
	sparks.particle_flag_align_y = true
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.emitting = true
	add_child(sparks)

	# 5. Billowing dark smoke cloud
	var smoke := CPUParticles3D.new()
	smoke.mesh = _puff_mesh
	smoke.material_override = _smoke_mat()
	smoke.one_shot = true
	smoke.explosiveness = 0.9
	smoke.amount = clampi(int(10 + power * 1.5), 10, 24)
	smoke.lifetime = 1.25
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.6 * scale_r * 0.5
	smoke.direction = Vector3.UP
	smoke.spread = 65.0
	smoke.initial_velocity_min = 1.8
	smoke.initial_velocity_max = 4.6
	smoke.gravity = Vector3(0, 1.4, 0)
	smoke.damping_min = 1.8
	smoke.damping_max = 3.0
	smoke.scale_amount_min = 0.65
	smoke.scale_amount_max = 1.65
	smoke.scale_amount_curve = _smoke_curve()
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.emitting = true
	add_child(smoke)

	# 6. Inked stone/charcoal debris chunks flying out
	var debris := CPUParticles3D.new()
	debris.mesh = _chunk_mesh
	debris.material_override = Look.toon(Color(0.24, 0.20, 0.18))
	debris.one_shot = true
	debris.explosiveness = 1.0
	debris.amount = clampi(int(8 + power * 1.2), 8, 20)
	debris.lifetime = 0.95
	debris.direction = Vector3.UP
	debris.spread = 70.0
	debris.initial_velocity_min = 5.5
	debris.initial_velocity_max = 11.5 + power * 0.6
	debris.gravity = Vector3(0, -18.0, 0)
	debris.angular_velocity_min = -360.0
	debris.angular_velocity_max = 360.0
	debris.scale_amount_min = 0.55
	debris.scale_amount_max = 1.2
	debris.scale_amount_curve = _fade_curve()
	debris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	debris.emitting = true
	add_child(debris)

	get_tree().create_timer(1.5).timeout.connect(queue_free)


func _unshaded_mat(col: Color, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _smoke_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.14, 0.12, 0.13, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _fade_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0))
	c.add_point(Vector2(0.65, 0.8))
	c.add_point(Vector2(1.0, 0.0))
	return c


func _smoke_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.4))
	c.add_point(Vector2(0.3, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	return c
