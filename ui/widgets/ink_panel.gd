class_name InkPanel
extends PanelContainer
## The base panel (docs/plan/02 §2): paper, ink border, comic drop, set a little askew.
## Every panel pops in and falls away; nothing snaps. Motion uses offset_transform, which
## containers do not undo.

const RIVET_BRASS := Color("b08d4c")
const RIVET_SHINE := Color("f0d594")

var badge_icon: StringName = &""
var badge_color := GameTheme.TORCH
var _tween: Tween
var _syncing := false


func _init(askew := true) -> void:
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	set_meta(&"askew", askew)


func _ready() -> void:
	if get_meta(&"askew"):
		# the same every time for the same panel
		offset_transform_rotation = deg_to_rad(float(String(name).hash() % 241) / 100.0 - 1.2)
	_sync_style()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready() and not _syncing:
		_sync_style()


func set_badge(icon_id: StringName, color := GameTheme.TORCH) -> void:
	badge_icon = icon_id
	badge_color = color
	queue_redraw()


func _sync_style() -> void:
	_syncing = true
	if theme == GameTheme.spell():
		if has_theme_stylebox_override(&"panel"):
			remove_theme_stylebox_override(&"panel")
	elif not has_theme_stylebox_override(&"panel"):
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 22
		empty.content_margin_right = 22
		empty.content_margin_top = 16
		empty.content_margin_bottom = 16
		add_theme_stylebox_override(&"panel", empty)
	_syncing = false
	queue_redraw()


func _draw() -> void:
	if size.x < 10.0 or size.y < 10.0:
		return
	if theme == GameTheme.spell():
		if badge_icon != &"":
			_draw_badge()
		return

	var outer := _wobbly_rect(Rect2(Vector2.ZERO, size), 1.5)
	var shadow := PackedVector2Array()
	shadow.resize(outer.size())
	var drop := Vector2(6, 6)
	for i in outer.size():
		shadow[i] = outer[i] + drop
	draw_colored_polygon(shadow, Color(GameTheme.INK, 0.58))
	draw_colored_polygon(outer, GameTheme.PAPER)

	# warm inner bevel/strip along the paper edge
	var inner := _wobbly_rect(Rect2(Vector2(5, 5), size - Vector2(10, 10)), 0.8)
	var inner_loop := inner.duplicate()
	inner_loop.append(inner_loop[0])
	draw_polyline(inner_loop, Color(GameTheme.PAPER_SHADE, 0.9), 4.0, true)

	# subtle halftone corner dots
	_draw_halftone(Vector2(size.x - 16.0, 16.0), Vector2(-1, 1))
	_draw_halftone(Vector2(16.0, size.y - 16.0), Vector2(1, -1))

	var closed := outer.duplicate()
	closed.append(closed[0])
	draw_polyline(closed, GameTheme.INK, 3.8, true)

	# 4 brass rivets at the corners
	for c: Vector2 in [Vector2(11, 11), Vector2(size.x - 11, 11), Vector2(size.x - 11, size.y - 11), Vector2(11, size.y - 11)]:
		if badge_icon != &"" and c.x < 24.0 and c.y < 24.0:
			continue
		draw_circle(c, 4.3, GameTheme.INK)
		draw_circle(c, 2.8, RIVET_BRASS)
		draw_circle(c + Vector2(-0.8, -0.8), 1.0, RIVET_SHINE)

	if badge_icon != &"":
		_draw_badge()


func _draw_badge() -> void:
	var at := Vector2(6, 6)
	draw_circle(at + Vector2(3, 3), 18.0, Color(GameTheme.INK, 0.5))
	draw_circle(at, 18.0, GameTheme.INK)
	draw_circle(at, 14.5, badge_color)
	draw_texture_rect(GameTheme.icon(badge_icon), Rect2(at - Vector2(10, 10), Vector2(20, 20)), false, GameTheme.INK)


func _draw_halftone(origin: Vector2, dir: Vector2) -> void:
	var dot_col := Color(GameTheme.INK, 0.13)
	for row in 4:
		for col in 4 - row:
			var p := origin + Vector2(dir.x * col * 8.5, dir.y * row * 8.5)
			var r := lerpf(2.7, 1.3, float(row + col) / 4.0)
			draw_circle(p, r, dot_col)


func _wobbly_rect(rect: Rect2, jitter: float) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(name)) + int(rect.size.x * 13.0)
	var corners := [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	]
	var pts := PackedVector2Array()
	for side_i in 4:
		var a: Vector2 = corners[side_i]
		var b: Vector2 = corners[(side_i + 1) % 4]
		var span := a.distance_to(b)
		var steps := clampi(int(span / 34.0), 2, 16)
		var n := (b - a).normalized().orthogonal()
		pts.append(a + Vector2(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.9, 0.9)))
		for k in range(1, steps):
			var t := float(k) / float(steps)
			pts.append(a.lerp(b, t) + n * rng.randf_range(-jitter, jitter))
	return pts


func pop_in() -> void:
	visible = true
	modulate.a = 0.0
	offset_transform_scale = Vector2.ONE * 0.85
	offset_transform_position = Vector2.ZERO
	var tw := _fresh()
	tw.set_parallel()
	tw.tween_property(self, ^"modulate:a", 1.0, 0.12)
	tw.tween_property(self, ^"offset_transform_scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func pop_out(free_after := false) -> void:
	var tw := _fresh()
	tw.set_parallel()
	tw.tween_property(self, ^"modulate:a", 0.0, 0.12)
	tw.tween_property(self, ^"offset_transform_position", Vector2(0, 12), 0.12)
	tw.chain().tween_callback(queue_free if free_after else hide)


func wiggle() -> void:
	var rest := offset_transform_rotation
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(self, ^"offset_transform_rotation", rest + deg_to_rad(1.5), 0.07)
	tw.tween_property(self, ^"offset_transform_rotation", rest, 0.08)


func _fresh() -> Tween:
	if _tween:
		_tween.kill()
	# menus slow the world; their own motion keeps its pace
	_tween = create_tween().set_ignore_time_scale(true)
	return _tween
