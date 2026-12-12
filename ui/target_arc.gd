class_name TargetArc
extends Node3D
## A thin rune arc over the head of what you are fighting: its name and health
## (docs/plan/02 §0). Poise joins it with the combat tasks.

const PX := Vector2i(780, 160)


class Face extends Control:
	var title := ""
	var share := 1.0
	var locked := false
	var has_poise := false
	var poise_share := 1.0
	var state_tag := ""

	func _draw() -> void:
		var cx := 390.0
		var c := Vector2(cx, 260)
		var half := 0.62
		var color := GameTheme.TORCH if locked else GameTheme.BLOOD.lightened(0.1)
		draw_arc(c, 170, -PI / 2 - half, -PI / 2 + half, 48, Color(0.02, 0.01, 0.01, 0.85), 16.0, true)
		if share > 0.0:
			draw_arc(c, 170, -PI / 2 - half, -PI / 2 - half + half * 2.0 * share, 48, color, 10.0, true)
		for end: float in [-half, half]:
			var d := Vector2.from_angle(-PI / 2 + end)
			draw_line(c + d * 158, c + d * 182, GameTheme.RUNE, 3.0, true)
		if has_poise:
			draw_arc(c, 152, -PI / 2 - half, -PI / 2 + half, 48, Color(0.02, 0.01, 0.01, 0.8), 8.0, true)
			if poise_share > 0.0:
				draw_arc(c, 152, -PI / 2 - half, -PI / 2 - half + half * 2.0 * poise_share, 48, Color("ffd24a"), 5.0, true)
		var font := GameTheme.TITLE
		var tag_font := GameTheme.body(800)
		var title_sz := 34
		var tag_sz := 22
		var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz).x
		var tag_w := tag_font.get_string_size(state_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_sz).x if state_tag != "" else 0.0
		var gap := 12.0 if state_tag != "" else 0.0
		if w + gap + tag_w > 720.0:
			var sc := 720.0 / maxf(w + gap + tag_w, 1.0)
			title_sz = maxi(20, int(float(title_sz) * sc))
			tag_sz = maxi(16, int(float(tag_sz) * sc))
			w = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz).x
			tag_w = tag_font.get_string_size(state_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_sz).x if state_tag != "" else 0.0
		var at := Vector2(cx - (w + gap + tag_w) * 0.5, 62)
		draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, 10, Color.BLACK)
		draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, GameTheme.TORCH if locked else GameTheme.RUNE)
		if state_tag != "":
			var tag_at := Vector2(at.x + w + gap, 60)
			var tag_color := Color("ff6a28") if state_tag == "DOWN" else Color("ffe06a")
			draw_string_outline(tag_font, tag_at, state_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_sz, 8, Color.BLACK)
			draw_string(tag_font, tag_at, state_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_sz, tag_color)


var _view: SubViewport
var _face: Face
var _sprite: Sprite3D
var _was := ""


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view = SubViewport.new()
	_view.size = PX
	_view.transparent_bg = true
	_view.disable_3d = true
	add_child(_view)
	_face = Face.new()
	_face.size = Vector2(PX)
	_view.add_child(_face)
	_sprite = Sprite3D.new()
	_sprite.texture = _view.get_texture()
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.no_depth_test = true
	_sprite.shaded = false
	_sprite.fixed_size = true
	_sprite.pixel_size = 0.0014
	_sprite.render_priority = 60
	add_child(_sprite)
	visible = false


## null hides it.
func follow(c: Creature, locked: bool) -> void:
	visible = c != null and is_instance_valid(c) and c.alive()
	if not visible:
		return
	global_position = c.global_position + Vector3.UP * (c.head_height + 0.3)
	var share := clampf(c.hp / maxf(c.max_hp, 1.0), 0.0, 1.0)
	var pmax_v: Variant = c.get(&"poise_max")
	var has_poise := pmax_v != null and float(pmax_v) > 0.0
	var poise_share := clampf(float(c.get(&"poise")) / float(pmax_v), 0.0, 1.0) if has_poise and c.get(&"poise") != null else 1.0
	var tag := ""
	var state_tag_v: Variant = c.get(&"state_tag")
	if state_tag_v != null and String(state_tag_v) != "":
		tag = String(state_tag_v)
	elif c.state == Creature.S.SURRENDER:
		tag = "MERCY"
	elif c.state == Creature.S.DOWN or c.get(&"downed") == true or (c.get(&"knockdown_t") != null and float(c.get(&"knockdown_t")) > 0.0) or (c.get(&"_down_t") != null and float(c.get(&"_down_t")) > 0.0) or c.statuses.has(&"downed") or c.statuses.has(&"knockdown"):
		tag = "DOWN"
	elif c.statuses.has(&"dazed"):
		tag = "DAZED"
	elif c.state == Creature.S.STUNNED or c.get(&"staggered") == true:
		tag = "STAGGER"
	var key := "%s %.3f %s %s %.3f %s" % [c.display_name, share, locked, has_poise, poise_share, tag]
	if key != _was:
		_was = key
		_face.title = c.display_name.to_upper()
		_face.share = share
		_face.locked = locked
		_face.has_poise = has_poise
		_face.poise_share = poise_share
		_face.state_tag = tag
		_face.queue_redraw()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
