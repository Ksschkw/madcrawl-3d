class_name FloatingView
extends Node3D
## A drawing hung in the air in a top corner of the view (docs/plan/02 §7): a child of the
## player's camera, drawn into a small viewport that is redrawn only when asked. It leans in
## toward the eye, never sits quite still and trails the head's movements.

const DISTANCE := 0.9

var player: Player
var side := -1.0                      ## -1 top left, +1 top right
var lean := Vector2(12.0, 20.0)       ## degrees: tipped back, turned in
var tall_share := 0.25                ## of the screen's height; a little more in a small window
var _px := Vector2i(256, 256)
var _view: SubViewport
var _quad: MeshInstance3D
var _mat: ShaderMaterial
var _lag := Vector2.ZERO
var _facing := Vector2.INF
var _age := 0.0


## Call from _ready with the Control that draws it.
func hang(face: Control, size_px: Vector2i) -> void:
	_px = size_px
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view = SubViewport.new()
	_view.size = size_px
	_view.transparent_bg = true
	_view.disable_3d = true
	add_child(_view)
	face.size = Vector2(size_px)
	_view.add_child(face)

	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/rune_bar.gdshader")
	_mat.set_shader_parameter(&"content", _view.get_texture())
	_mat.render_priority = 80       # under the conjured menus
	_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(float(size_px.x) / size_px.y, 1.0)
	_quad.mesh = q
	_quad.material_override = _mat
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.rotation = Vector3(deg_to_rad(lean.x), deg_to_rad(-side * lean.y), 0)
	add_child(_quad)


func redraw(face: Control) -> void:
	face.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Hidden when the whole screen furniture is (photo shots, bench).
func shown_now() -> bool:
	var hud: CanvasLayer = player.world.get(&"hud") if player.world else null
	return hud == null or hud.visible


func place(real: float, jolt_px := 0.0) -> void:
	_age += real
	var cam := player.cam
	var view := get_viewport().get_visible_rect().size
	var tall := 2.0 * DISTANCE * tan(deg_to_rad(cam.fov) * 0.5)
	var wide := tall * view.x / maxf(view.y, 1.0)
	var share := clampf(740.0 * tall_share / maxf(DisplayServer.window_get_size().y, 1.0), tall_share, tall_share * 1.24)
	var aspect := float(_px.x) / maxf(float(_px.y), 1.0)
	var height := minf(tall * share, (wide * 0.36) / aspect)
	var half := Vector2(height * aspect, height) * 0.5

	var facing := Vector2(player.rotation.y, cam.rotation.x + player.head.rotation.x)
	if _facing == Vector2.INF:
		_facing = facing
	var turned := Vector2(angle_difference(_facing.x, facing.x), facing.y - _facing.y)
	_facing = facing
	_lag = (_lag + Vector2(turned.x, -turned.y) * 0.12).limit_length(0.04)
	_lag *= exp(-real / 0.08)

	var jolt := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * jolt_px * tall / maxf(view.y, 1.0)
	# the edges that lean toward the eye look bigger: keep them on the screen
	var yaw := deg_to_rad(lean.y)
	var pitch := deg_to_rad(lean.x)
	var near := (DISTANCE - half.x * sin(yaw) - half.y * sin(pitch)) / DISTANCE
	var margin := tall * 0.02
	var drift := Vector2(cos(_age * 0.9 + side), sin(_age * 1.3 + side)) * tall * 0.0025
	# only the walking bob sways it: in third person the camera sits well off to one side,
	# and following that would carry it off the screen
	var sway := Vector2(clampf(cam.position.x * 0.3, -0.006, 0.006), clampf(cam.position.y * 0.3, -0.006, 0.006))
	var x := side * (wide * 0.5 * near - margin - half.x * cos(yaw))
	var y := tall * 0.5 * near - margin - half.y * cos(pitch)
	position = Vector3(x + _lag.x * DISTANCE + sway.x + jolt.x + drift.x,
		y + _lag.y * DISTANCE + sway.y + jolt.y + drift.y, -DISTANCE)
	_quad.scale = Vector3.ONE * height
