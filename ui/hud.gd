extends CanvasLayer
## What stays flat on the screen (docs/plan/02 §0, §7.2): comic paper panels. Nothing here ever
## takes the mouse (every control ignores it), so looking and swinging always reach the player.
## Health and the quick slots are not here: they hang in the world, top left (VitalsProjection), as do
## the prompt over the thing E acts on and the arc over what you are fighting.
##   centre       reticle; under it, the quick slot just used
##   top          what you are after; lines of teaching
##   top right    (in the world too) the minimap dial with floor, gold and keys: always there
##   right edge   what you picked up
##   bottom left  the last three things that happened (L: all of them)
## F3 shows frame times. M conjures the map. H hides the keys.


const VIGNETTE := """
shader_type canvas_item;
uniform float hurt = 0.0;
uniform vec2 clear_at = vec2(-1.0);     // where the health ring hangs
uniform vec2 clear_size = vec2(0.1);
uniform vec2 map_at = vec2(-1.0);       // and the minimap
uniform vec2 map_size = vec2(0.1);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float v = smoothstep(0.55, 1.45, length(p * vec2(0.9, 1.1)));
	COLOR = vec4(mix(vec3(0.0), vec3(0.5, 0.0, 0.0), hurt), clamp(v * 0.85 + hurt * 0.35 * v + hurt * 0.12, 0.0, 1.0));
	// that corner would be shaded darkest: leave the light alone
	COLOR.a *= mix(0.12, 1.0, smoothstep(0.8, 1.35, length((UV - clear_at) / clear_size)));
	COLOR.a *= mix(0.12, 1.0, smoothstep(0.8, 1.35, length((UV - map_at) / map_size)));
}
"""

const CONTROLS := [["WASD", "walk (Shift runs, Space jumps)"], ["Left click", "swing (hold for heavy)"],
	["Right click", "guard / parry / off-hand"], ["Q", "kick (foes, crates, doors)"], ["Ctrl / C", "dodge roll + counter"],
	["Z / MMB", "lock on (flick switches)"], ["E", "take, buy, talk, use, stairs"], ["R", "steal from shop pedestal"],
	["1-4", "quick slots"], ["Tab", "radial item/action wheel"], ["X", "auto-explore floor"], ["G", "walk to the stairs once found"],
	["I", "your pack"], ["K", "Memories (skill tree)"], ["F", "throw torch / off-hand"],
	["M", "full dungeon map"], ["L", "full adventure log"], ["H", "hide / show controls"], ["Esc", "pause menu & map"],
	["F5 / P", "first / third person"]]
## what the small card at the start shows; H opens the whole list
const CONTROLS_SHORT := ["WASD", "Left click", "Right click", "Ctrl / C", "E", "H"]
var _controls_rows: Array[Control] = []
var _controls_full := false
var _controls_pad_tag := ""


## The reticle: grey, red when a swing would land, gold when E can do something, Breath ring around it,
## hit-zone ticks, finisher/riposte tag, and quick slot / skill cooldown echo underneath.
class Reticle extends Control:
	var color := Color.WHITE
	var player: Player
	var echo := -1
	var echo_t := 0.0
	var slot_tag := ""

	func _draw() -> void:
		for r: Rect2 in [Rect2(-1.5, -14, 3, 8), Rect2(-1.5, 6, 3, 8), Rect2(-14, -1.5, 8, 3), Rect2(6, -1.5, 8, 3), Rect2(-1.5, -1.5, 3, 3)]:
			draw_rect(r, color)
		if player == null:
			return
		# Breath arc (shows when < 99% or guarding)
		var b_ratio := clampf(player.breath / maxf(player.max_breath, 1.0), 0.0, 1.0)
		if b_ratio < 0.99 or player.guarding:
			var col_b := Color(1.0, 0.35, 0.25, 0.9) if b_ratio < 0.2 else Color(0.55, 0.88, 1.0, 0.82)
			draw_arc(Vector2.ZERO, 22.0, -PI * 0.5, -PI * 0.5 + TAU * b_ratio, 32, col_b, 2.8, true)
		# Hit-zone tick (head up, legs down) when a target is aimed or locked
		var tgt := player.lock if player.lock else player.target
		if tgt and is_instance_valid(tgt):
			var z := player._pick_hit_zone(tgt)
			var zy := -28.0 if z == &"head" else (28.0 if z == &"legs" else 0.0)
			if zy != 0.0:
				draw_line(Vector2(-7, zy), Vector2(7, zy), Color(1.0, 0.86, 0.35, 0.9), 2.5)
			if player.riposte_t > 0.0:
				draw_string(GameTheme.body(800), Vector2(-36, -34), "RIPOSTE!", HORIZONTAL_ALIGNMENT_CENTER, 72, 16, Color("ffd45a"))
			elif tgt.state in [Creature.S.DOWN, Creature.S.STUNNED, Creature.S.SURRENDER]:
				draw_string(GameTheme.body(800), Vector2(-36, -34), "FINISH", HORIZONTAL_ALIGNMENT_CENTER, 72, 16, Color("ff5c48"))
		if echo_t <= 0.0:
			return
		var a := clampf(echo_t * 2.0, 0.0, 1.0)
		for i in 4:
			var at := Vector2.from_angle(PI / 2 - (i - 1.5) * 0.42) * 96.0
			var hot := i == echo
			var r := 22.0 if hot else 17.0
			draw_circle(at, r, Color(0.03, 0.02, 0.03, 0.75 * a))
			draw_arc(at, r, 0, TAU, 24, Color(GameTheme.TORCH if hot else GameTheme.RUNE, a * (1.0 if hot else 0.4)), 2.5, true)
			var id := player.quick[i]
			if id != &"":
				if SkillData.ALL.has(id):
					var sd: Dictionary = SkillData.ALL[id]
					var bdict: Dictionary = SkillData.BRANCH_INFO.get(sd.get("branch", &"steel"), {})
					var bcol: Color = bdict.get("color", GameTheme.RUNE)
					draw_texture_rect(GameTheme.icon(sd.get("icon", "spark")), Rect2(at - Vector2(r, r) * 0.65, Vector2(r, r) * 1.3), false, Color(bcol, a))
					if player.xp_sys and player.xp_sys.cooldown_left(id) > 0.0:
						draw_string(GameTheme.body(700), at + Vector2(-14, 6), "%.0fs" % ceilf(player.xp_sys.cooldown_left(id)), HORIZONTAL_ALIGNMENT_CENTER, 28, 13, Color(1.0, 1.0, 1.0, a))
				else:
					var tint: Color = Defs.item(id).get("color", GameTheme.RUNE)
					draw_texture_rect(GameTheme.icon(ItemSlot.icon_for(id)), Rect2(at - Vector2(r, r) * 0.65, Vector2(r, r) * 1.3), false,
						Color(tint, a * (1.0 if player.pack.count(id) > 0 else 0.3)))


class ObjectiveBanner extends PanelContainer:
	var _icon: TextureRect
	var _label: Label
	var _tw: Tween

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		offset_transform_enabled = true
		offset_transform_pivot_ratio = Vector2(0.5, 0.5)
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 34
		empty.content_margin_right = 34
		empty.content_margin_top = 8
		empty.content_margin_bottom = 10
		add_theme_stylebox_override(&"panel", empty)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		_icon = TextureRect.new()
		_icon.texture = GameTheme.icon(&"weapon")
		_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon.custom_minimum_size = Vector2(22, 22)
		_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_icon.modulate = GameTheme.TORCH
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_icon)
		_label = Label.new()
		_label.add_theme_font_override(&"font", GameTheme.body(800))
		_label.add_theme_font_size_override(&"font_size", 21)
		_label.add_theme_color_override(&"font_color", GameTheme.PAPER)
		_label.add_theme_color_override(&"font_outline_color", GameTheme.INK)
		_label.add_theme_constant_override(&"outline_size", 6)
		_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_label)
		visible = false

	func small(yes: bool) -> void:
		var want := 16 if yes else 21
		if _label.get_theme_font_size(&"font_size") != want:
			_label.add_theme_font_size_override(&"font_size", want)
			reset_size.call_deferred()

	func text_now() -> String:
		return _label.text

	func set_text(text: String) -> void:
		if text == "":
			visible = false
			_label.text = ""
			return
		visible = true
		if text == _label.text:
			return
		_label.text = text
		if "OGRE KING" in text:
			_icon.texture = GameTheme.icon(&"skull")
		elif "key" in text or "vault" in text:
			_icon.texture = GameTheme.icon(&"key")
		elif "way out" in text or "gold gate" in text:
			_icon.texture = GameTheme.icon(&"sunshard")
		else:
			_icon.texture = GameTheme.icon(&"weapon")
		if _tw:
			_tw.kill()
		offset_transform_scale = Vector2(1.08, 1.08)
		_tw = create_tween().set_ignore_time_scale(true)
		_tw.tween_property(self, ^"offset_transform_scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0 or h < 16.0:
			return
		var notch := 15.0
		var poly := PackedVector2Array([
			Vector2(0, 2), Vector2(w, 2), Vector2(w - notch, h * 0.5),
			Vector2(w, h - 2), Vector2(0, h - 2), Vector2(notch, h * 0.5),
		])
		var shadow := PackedVector2Array()
		shadow.resize(poly.size())
		for i in poly.size():
			shadow[i] = poly[i] + Vector2(4, 4)
		draw_colored_polygon(shadow, Color(GameTheme.INK, 0.55))
		draw_colored_polygon(poly, Color(0.18, 0.07, 0.06, 0.94))
		draw_line(Vector2(notch + 4, 6), Vector2(w - notch - 4, 6), Color(MapArt.BRASS, 0.78), 2.0, true)
		draw_line(Vector2(notch + 4, h - 6), Vector2(w - notch - 4, h - 6), Color(MapArt.BRASS, 0.78), 2.0, true)
		var closed := poly.duplicate()
		closed.append(closed[0])
		draw_polyline(closed, GameTheme.INK, 3.5, true)


class CaptionStrip extends PanelContainer:
	const SKEW := 9.0
	var _accent := GameTheme.TORCH

	func _init(text: String, accent := GameTheme.TORCH) -> void:
		_accent = accent
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		offset_transform_enabled = true
		offset_transform_pivot_ratio = Vector2(0.0, 0.5)
		offset_transform_rotation = deg_to_rad(float(abs(text.hash()) % 17) / 10.0 - 0.8)
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 22
		empty.content_margin_right = 18
		empty.content_margin_top = 6
		empty.content_margin_bottom = 7
		add_theme_stylebox_override(&"panel", empty)
		var l := Label.new()
		l.text = text
		l.add_theme_font_override(&"font", GameTheme.body(800))
		l.add_theme_font_size_override(&"font_size", 19)
		l.add_theme_color_override(&"font_color", GameTheme.INK)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if GameTheme.body(800).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x > 460.0:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 460.0
		add_child(l)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 24.0 or h < 12.0:
			return
		var poly := PackedVector2Array([Vector2(SKEW, 0), Vector2(w, 0), Vector2(w - SKEW, h), Vector2(0, h)])
		var shadow := PackedVector2Array()
		shadow.resize(poly.size())
		for i in poly.size():
			shadow[i] = poly[i] + Vector2(4, 4)
		draw_colored_polygon(shadow, Color(GameTheme.INK, 0.55))
		draw_colored_polygon(poly, GameTheme.PAPER)
		draw_colored_polygon(PackedVector2Array([Vector2(SKEW, 0), Vector2(SKEW + 8, 0), Vector2(8, h), Vector2(0, h)]), _accent)
		var closed := poly.duplicate()
		closed.append(closed[0])
		draw_polyline(closed, GameTheme.INK, 3.0, true)


class PromptPlaque extends Node3D:
	const PX := Vector2i(620, 190)

	class Face extends Control:
		var has_key := false
		var icon_id: StringName = &"eye"
		var accent := GameTheme.TORCH
		var title := ""
		var subtitle := ""

		func _draw() -> void:
			if title == "" and subtitle == "":
				return
			var title_font := GameTheme.TITLE
			var sub_font := GameTheme.body(700)
			var left_pad := 18.0
			var badge_x := left_pad + (40.0 if has_key else 0.0)
			var text_x := badge_x + 50.0
			var max_text_w := float(PX.x) - 34.0 - text_x
			var lines := _wrap_lines(sub_font, subtitle, 19, max_text_w)
			var title_size := 30
			var heads := _wrap_lines(title_font, title, title_size, max_text_w)
			if heads.size() > 1:
				title_size = 24
				heads = _wrap_lines(title_font, title, title_size, max_text_w)
			var title_extra := float(maxi(0, heads.size() - 1)) * float(title_size + 2)
			var title_w := 0.0
			for ln: String in heads:
				title_w = maxf(title_w, title_font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x)
			var sub_w := 0.0
			for ln: String in lines:
				sub_w = maxf(sub_w, sub_font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x)
			var box_w := clampf(text_x + maxf(title_w, sub_w) + 24.0, 280.0, float(PX.x) - 14.0)
			var line_h := 23.0
			var box_h := clampf(56.0 + title_extra + float(lines.size()) * line_h + (10.0 if lines.is_empty() else 14.0), 82.0, float(PX.y) - 6.0)
			var origin := Vector2((float(PX.x) - box_w) * 0.5, (float(PX.y) - box_h) * 0.5)

			var cham := PackedVector2Array([
				origin + Vector2(14, 0), origin + Vector2(box_w - 8, 0),
				origin + Vector2(box_w, 8), origin + Vector2(box_w, box_h - 14),
				origin + Vector2(box_w - 14, box_h), origin + Vector2(8, box_h),
				origin + Vector2(0, box_h - 8), origin + Vector2(0, 14),
			])
			var sh_p := PackedVector2Array()
			sh_p.resize(cham.size())
			for ci in cham.size():
				sh_p[ci] = cham[ci] + Vector2(5, 5)
			draw_colored_polygon(sh_p, Color(0.0, 0.0, 0.0, 0.65))
			draw_colored_polygon(cham, Color(0.043, 0.039, 0.055, 0.96))
			var cham_in := PackedVector2Array([
				origin + Vector2(16, 4), origin + Vector2(box_w - 10, 4),
				origin + Vector2(box_w - 4, 10), origin + Vector2(box_w - 4, box_h - 16),
				origin + Vector2(box_w - 16, box_h - 4), origin + Vector2(10, box_h - 4),
				origin + Vector2(4, box_h - 10), origin + Vector2(4, 16),
			])
			cham_in.append(cham_in[0])
			draw_polyline(cham_in, Color(accent, 0.85), 2.0, true)
			cham.append(cham[0])
			draw_polyline(cham, GameTheme.INK, 4.0, true)

			for corner: Vector2 in [origin + Vector2(10, 10), origin + Vector2(box_w - 10, 10),
					origin + Vector2(box_w - 10, box_h - 10), origin + Vector2(10, box_h - 10)]:
				draw_circle(corner, 2.2, MapArt.BRASS)

			var cy := origin.y + 34.0
			if has_key:
				var kr := Rect2(origin.x + left_pad, cy - 17.0, 32.0, 34.0)
				var lip := StyleBoxFlat.new()
				lip.bg_color = Color("9e8c68")
				lip.border_color = GameTheme.INK
				lip.set_border_width_all(2)
				lip.set_corner_radius_all(5)
				draw_style_box(lip, Rect2(kr.position + Vector2(0, 2), kr.size - Vector2(0, 2)))
				var face := StyleBoxFlat.new()
				face.bg_color = Color("faf3e0")
				face.border_color = GameTheme.INK
				face.set_border_width_all(2)
				face.set_corner_radius_all(5)
				draw_style_box(face, Rect2(kr.position, kr.size - Vector2(0, 4)))
				var kf := GameTheme.body(800)
				var cap := Options.btn_short(&"use_cap")
				var kw := kf.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
				draw_string(kf, kr.position + Vector2((kr.size.x - kw) * 0.5, 21.0), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GameTheme.INK)

			var bc := Vector2(origin.x + badge_x + 20.0, cy)
			draw_circle(bc, 20.0, Color(0.08, 0.06, 0.08, 0.96))
			draw_arc(bc, 20.0, 0, TAU, 24, accent, 2.5, true)
			draw_texture_rect(GameTheme.icon(icon_id), Rect2(bc - Vector2(12, 12), Vector2(24, 24)), false, accent)

			var tx := origin.x + text_x
			var ty := origin.y + 40.0
			var hy := ty
			for ln: String in heads:
				draw_string_outline(title_font, Vector2(tx, hy), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, 8, Color.BLACK)
				draw_string(title_font, Vector2(tx, hy), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, accent.lightened(0.18))
				hy += float(title_size + 2)

			var sy := ty + 25.0 + title_extra
			for ln: String in lines:
				draw_string_outline(sub_font, Vector2(tx, sy), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 5, Color.BLACK)
				draw_string(sub_font, Vector2(tx, sy), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, GameTheme.RUNE)
				sy += line_h

		func _wrap_lines(font: Font, text: String, font_size: int, max_w: float) -> PackedStringArray:
			var out := PackedStringArray()
			if text.strip_edges() == "":
				return out
			for para: String in text.split("\n"):
				var words := para.strip_edges().split(" ", false)
				var cur := ""
				for w: String in words:
					var test := w if cur == "" else (cur + " " + w)
					if cur != "" and font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_w:
						out.append(cur)
						cur = w
					else:
						cur = test
				if cur != "":
					out.append(cur)
				if out.size() >= 3:
					break
			return out.slice(0, 3)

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
		_sprite.pixel_size = 0.00135
		_sprite.render_priority = 70
		add_child(_sprite)
		visible = false

	func show_prompt(focus: Node3D, focus_text: String) -> void:
		var pad_tag := "%s|%s" % [Options.using_controller(), Options.pad_style_resolved()]
		var sig := "%d|%s|%s" % [focus.get_instance_id() if focus else 0, focus_text, pad_tag]
		if sig == _was:
			return
		_was = sig
		var has_key := focus_text.begins_with("[E] ")
		var raw_body := (focus_text.substr(4) if has_key else focus_text).strip_edges()
		var body := Options.adapt_text(raw_body)
		if focus is Loot:
			var loot := focus as Loot
			_face.icon_id = &"key" if loot.kind == &"key" else ItemSlot.icon_for(loot.id)
			_face.accent = loot._rarity_colour()
			_face.title = loot.title().to_upper()
			var sub := body
			if sub.begins_with("take"):
				sub = sub.substr(4).strip_edges()
			var parts := sub.split("\n")
			if parts.size() > 0:
				var line0 := parts[0].strip_edges()
				var name_prefix := loot.title()
				if line0.begins_with(name_prefix):
					line0 = line0.substr(name_prefix.length()).strip_edges()
				line0 = line0.replace("   ", " · ")
				if parts.size() > 1:
					_face.subtitle = (line0 + "\n" + parts[1].strip_edges()).strip_edges()
				else:
					_face.subtitle = line0
			else:
				_face.subtitle = sub
		elif focus is Stairs:
			var st := focus as Stairs
			_face.icon_id = &"key" if st.locked else &"sunshard"
			_face.accent = GameTheme.BLOOD if st.locked else (MapArt.EXIT if st.down else GameTheme.TORCH)
			_face.title = "STAIRS LOCKED" if st.locked else ("STAIRS DOWN" if st.down else "THE WAY OUT")
			_face.subtitle = body
		elif focus is VaultDoor:
			_face.icon_id = &"key"
			_face.accent = GameTheme.TORCH if has_key else GameTheme.BLOOD
			_face.title = "UNLOCK VAULT" if has_key else "VAULT LOCKED"
			_face.subtitle = body
		else:
			_face.icon_id = &"eye"
			_face.accent = GameTheme.TORCH
			var lines := body.split("\n", false, 1)
			_face.title = lines[0].to_upper() if lines.size() > 0 else ""
			_face.subtitle = lines[1] if lines.size() > 1 else ""
		_face.has_key = has_key
		_face.queue_redraw()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


var world: Node
var root: Control
var map_spell: SpellCircle
var pause_spell: SpellCircle
var explored: Explored
var minimap: Minimap
var _vig: ShaderMaterial
var _blaze: ColorRect          ## flames round the screen while you burn
var _status_fx: ColorRect
var _status_mat: ShaderMaterial
var _cross: Reticle
var _prompt: PromptPlaque
var _named: Loot               ## whose name the prompt has taken over from
var _arc: TargetArc
var _objective_banner: ObjectiveBanner
var _objective: Label
var _hint: InkPanel
var _hint_text: Label
var _hint_t := 0.0
var _grey_fx: ColorRect
var _grey_mat: ShaderMaterial
var _grey_tw: Tween
var _title: BigWord
var _shout: BigWord
var _toasts: VBoxContainer
var _log_box: VBoxContainer
const LOG_FLOOR := 162.0                        ## the newest line's bottom edge
const LOG_DIM: Array[float] = [1.0, 0.72, 0.48, 0.28]
var _log: Array[String] = []
var _log_tab: Button
var _full_scroll: ScrollContainer
var _log_paused := false
var _objective_seen := ""
var _objective_t := 0.0
var _full_log: InkPanel
var _full_list: VBoxContainer
var _controls: InkPanel
var _controls_t := 14.0
var _banner: InkPanel
var _perf: Label
var _bench_label: Label
var _fade: ColorRect
var _upgrade_pulse: Control
var _upgrade_cd := {}
var _upgrade_frozen := {}
var _explore_btn: Button
var _explore_banner: ExploreBanner
var _pad_help: InkPanel
var _pad_pic: TextureRect
var _pad_list: VBoxContainer
var _pad_style_shown := ""


func setup(w: Node) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = w
	_grey_fx = ColorRect.new()
	_grey_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grey_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grey_fx.visible = false
	var gsh := Shader.new()
	gsh.code = "shader_type canvas_item;\nuniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;\nuniform float amount : hint_range(0.0, 1.0) = 0.0;\nvoid fragment() {\n\tvec4 c = texture(screen_tex, SCREEN_UV);\n\tfloat l = dot(c.rgb, vec3(0.299, 0.587, 0.114));\n\tCOLOR = vec4(mix(c.rgb, vec3(l * 0.82), amount), 1.0);\n}"
	_grey_mat = ShaderMaterial.new()
	_grey_mat.shader = gsh
	_grey_mat.set_shader_parameter(&"amount", 0.0)
	_grey_fx.material = _grey_mat
	add_child(_grey_fx)

	root = Control.new()
	root.theme = GameTheme.make()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ignore(vig)
	_vig = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = VIGNETTE
	_vig.shader = sh
	vig.material = _vig
	root.add_child(vig)

	_blaze = ColorRect.new()
	_blaze.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ignore(_blaze)
	var blaze := ShaderMaterial.new()
	blaze.shader = preload("res://shaders/screen_fire.gdshader")
	blaze.set_shader_parameter(&"amount", 0.0)
	_blaze.material = blaze
	_blaze.visible = false
	root.add_child(_blaze)

	_status_fx = ColorRect.new()
	_status_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ignore(_status_fx)
	_status_mat = ShaderMaterial.new()
	var ssh := Shader.new()
	ssh.code = """shader_type canvas_item;
uniform float t = 0.0;
uniform float poison : hint_range(0.0, 1.0) = 0.0;
uniform float caustic : hint_range(0.0, 1.0) = 0.0;
uniform float paralysed : hint_range(0.0, 1.0) = 0.0;
uniform float frozen : hint_range(0.0, 1.0) = 0.0;
uniform float confused : hint_range(0.0, 1.0) = 0.0;
uniform float petrified : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float r = length(uv * vec2(1.15, 1.0));
	float ang = atan(uv.y, uv.x);
	float pulse = 0.8 + 0.2 * sin(t * 5.0 + sin(ang * 7.0 + t * 2.5));
	float edge = smoothstep(0.28, 0.72, r);
	float veins = smoothstep(0.32, 0.72, r + 0.08 * sin(ang * 12.0 + t * 4.0) * sin(r * 18.0 - t * 3.0));
	vec3 col = vec3(0.0);
	float alpha = 0.0;
	if (poison > 0.01) {
		float a = veins * poison * 0.58 * pulse;
		col += vec3(0.25, 0.88, 0.16) * a;
		alpha = max(alpha, a);
	}
	if (caustic > 0.01) {
		float a = veins * caustic * 0.62 * pulse;
		col += vec3(0.75, 0.92, 0.14) * a;
		alpha = max(alpha, a);
	}
	if (paralysed > 0.01) {
		float crack = smoothstep(0.36, 0.70, r + 0.06 * sin(ang * 19.0 - t * 14.0));
		float a = crack * paralysed * 0.64;
		col += vec3(0.66, 0.48, 1.0) * a;
		alpha = max(alpha, a);
	}
	if (frozen > 0.01) {
		float a = edge * frozen * 0.58;
		col += vec3(0.55, 0.86, 1.0) * a;
		alpha = max(alpha, a);
	}
	if (confused > 0.01) {
		float wave = 0.5 + 0.5 * sin(t * 7.0 + r * 14.0 + ang * 3.0);
		float a = edge * confused * 0.45 * wave;
		col += vec3(1.0, 0.45, 0.85) * a;
		alpha = max(alpha, a);
	}
	if (petrified > 0.01) {
		float a = edge * petrified * 0.7;
		col += vec3(0.42, 0.44, 0.46) * a;
		alpha = max(alpha, a);
	}
	COLOR = vec4(col, clamp(alpha, 0.0, 0.8));
}"""
	_status_mat.shader = ssh
	_status_fx.material = _status_mat
	_status_fx.visible = false
	root.add_child(_status_fx)

	_cross = Reticle.new()
	_cross.player = world.player
	_cross.set_anchors_preset(Control.PRESET_CENTER)
	_ignore(_cross)
	root.add_child(_cross)

	_objective_banner = ObjectiveBanner.new()
	root.add_child(_objective_banner)
	_objective = _objective_banner._label

	# a line of teaching
	_hint = InkPanel.new()
	_hint.set_badge(&"eye", GameTheme.TORCH)
	_ignore(_hint)
	_top_centre(_hint, 192)
	root.add_child(_hint)
	_hint_text = GameTheme.label("", &"Body24", true)
	_hint_text.custom_minimum_size = Vector2(540, 0)
	_hint_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_child(_hint_text)
	_hint.visible = false

	_title = BigWord.new()
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.anchor_bottom = 0.52
	root.add_child(_title)
	_shout = BigWord.new()
	_shout.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shout.anchor_top = 0.2
	_shout.anchor_bottom = 0.66
	root.add_child(_shout)

	_toasts = VBoxContainer.new()
	_toasts.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toasts.offset_right = -20
	_toasts.offset_top = -160
	_ignore(_toasts)
	root.add_child(_toasts)

	# what just happened, along the top: the newest lowest and brightest, older ones pushed up
	_log_box = VBoxContainer.new()
	_log_box.add_theme_constant_override(&"separation", 4)
	_log_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_log_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_log_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_log_box.offset_top = LOG_FLOOR
	_log_box.offset_bottom = LOG_FLOOR
	_ignore(_log_box)
	root.add_child(_log_box)
	_log_tab = Button.new()
	_log_tab.flat = true
	_log_tab.text = "▾ log"
	_log_tab.focus_mode = Control.FOCUS_NONE
	_log_tab.add_theme_font_override(&"font", GameTheme.body(800))
	_log_tab.add_theme_font_size_override(&"font_size", 14)
	_log_tab.add_theme_color_override(&"font_color", Color(GameTheme.PAPER, 0.55))
	_log_tab.add_theme_color_override(&"font_outline_color", GameTheme.INK)
	_log_tab.add_theme_constant_override(&"outline_size", 5)
	_top_centre(_log_tab, LOG_FLOOR + 2)
	_log_tab.pressed.connect(_toggle_log)
	_log_tab.visible = false
	root.add_child(_log_tab)

	_explore_banner = ExploreBanner.new()
	_explore_banner.pace = AutoExplore.SPEED
	_explore_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_explore_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_explore_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_explore_banner.offset_bottom = -168
	_explore_banner.visible = false
	root.add_child(_explore_banner)

	_controls = _controls_card()
	_show_controls(false)
	_explore_btn = _explore_button()

	_banner = InkPanel.new()
	_banner.set_badge(&"mouse", GameTheme.TORCH)
	_ignore(_banner)
	_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_banner.offset_bottom = -32
	root.add_child(_banner)
	var words := VBoxContainer.new()
	_banner.add_child(words)
	for line: Array in [["CLICK TO LOOK AND FIGHT", &"Title30"], ["Mouse stuck? J / L turn the view. Esc pauses & opens Menu.", &"Small"]]:
		var l := GameTheme.label(line[0], line[1])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(l)
	_banner.visible = false

	_full_log = _centre_panel(760)
	_top_centre(_full_log, 26)
	_full_log.grow_vertical = Control.GROW_DIRECTION_END
	_full_log.offset_bottom = 26
	_full_log.set_badge(&"scroll", GameTheme.TORCH)
	_full_log.mouse_filter = Control.MOUSE_FILTER_STOP
	_full_log.gui_input.connect(_on_log_click)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", 12)
	_full_log.add_child(lines)
	lines.add_child(GameTheme.label("WHAT HAPPENED", &"Title40"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 460)
	_full_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lines.add_child(scroll)
	_full_list = VBoxContainer.new()
	_full_list.add_theme_constant_override(&"separation", 6)
	_full_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_full_list)

	_perf = _outlined(root, 15, Color.WHITE)
	_perf.position = Vector2(16, 300)
	_perf.visible = false

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ignore(_fade)
	add_child(_fade)
	create_tween().tween_property(_fade, ^"color:a", 0.0, 0.8)

	_upgrade_pulse = UpgradePulse.new()
	_upgrade_pulse.visible = false
	_ignore(_upgrade_pulse)
	root.add_child(_upgrade_pulse)

	_build_pad_help()

	# in the world, not on the screen
	_prompt = PromptPlaque.new()
	world.add_child(_prompt)
	_arc = TargetArc.new()
	world.add_child(_arc)

	world.player.said.connect(_on_said)
	world.player.quick_used.connect(_on_quick_used)
	if world.player.get(&"xp_sys") != null:
		world.player.xp_sys.leveled_up.connect(func(lvl: int) -> void:
			title("MEMORY RETURNS")
			hint("Level %d — press K for the constellation" % lvl, 5.0))
	Bus.item_picked.connect(_on_item_picked)


func _ignore(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _top_centre(c: Control, top: float) -> void:
	c.set_anchors_preset(Control.PRESET_CENTER_TOP)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.offset_top = top


func _centre_panel(width: float) -> InkPanel:
	var p := InkPanel.new()
	_ignore(p)
	p.custom_minimum_size = Vector2(width, 0)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.visible = false
	root.add_child(p)
	return p


## Words straight on the picture, with an ink rim so they read on anything.
func _outlined(parent: Control, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override(&"font", GameTheme.body(800))
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", GameTheme.INK)
	l.add_theme_constant_override(&"outline_size", maxi(5, size / 4))
	_ignore(l)
	parent.add_child(l)
	return l



## The small card (the few keys you need first) or the whole list in two columns.
func _build_pad_help() -> void:
	_pad_help = InkPanel.new()
	_pad_help.set_badge(&"rune", GameTheme.TORCH)
	_ignore(_pad_help)
	_pad_help.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_pad_help.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_pad_help.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pad_help.offset_right = -24.0
	_pad_help.visible = false
	add_child(_pad_help)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	_ignore(box)
	_pad_help.add_child(box)
	_pad_pic = TextureRect.new()
	_pad_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pad_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pad_pic.custom_minimum_size = Vector2(260, 175)
	_ignore(_pad_pic)
	box.add_child(_pad_pic)
	_pad_list = VBoxContainer.new()
	_pad_list.add_theme_constant_override(&"separation", 3)
	_ignore(_pad_list)
	box.add_child(_pad_list)


func _refresh_pad_help() -> void:
	if _pad_help == null:
		return
	var style := Options.pad_style_resolved()
	# only beside the full controls card the player asked for: over the pause menu it hid the
	# choices (the pause menu has its own controller help page)
	var want_show := Options.using_controller() and not (pause_spell != null and pause_spell.is_open) \
		and _controls_full and _controls != null and _controls.modulate.a > 0.5
	_pad_help.visible = want_show
	if not want_show or style == _pad_style_shown:
		return
	_pad_style_shown = style
	var path := "res://assets/ui/controller_%s.png" % style
	if ResourceLoader.exists(path):
		_pad_pic.texture = load(path)
	for ch in _pad_list.get_children():
		ch.queue_free()
	var rows: Array = Options.pad_rows(style == "dualshock")
	for r: Array in rows:
		# the card is paper: dark ink reads, the old pale words did not
		_pad_list.add_child(KeyHint.new(String(r[0]), String(r[1])).tint(GameTheme.INK))


func _show_controls(full: bool) -> void:
	_controls_full = full
	_refresh_controls_rows()
	var grid := _controls_rows[0].get_parent() as GridContainer if not _controls_rows.is_empty() else null
	if grid:
		grid.columns = 2 if full else 1
	_controls.offset_top = _controls.offset_bottom
	_controls.offset_right = _controls.offset_left


## The rows of the controls card: keys and mouse, or the controller in hand (its own names).
func _refresh_controls_rows() -> void:
	if _controls_rows.is_empty():
		return
	var grid := _controls_rows[0].get_parent() as GridContainer
	if grid == null:
		return
	_controls_pad_tag = "%s|%s" % [Options.using_controller(), Options.pad_style_resolved()]
	for kh in _controls_rows:
		grid.remove_child(kh)
		kh.queue_free()
	_controls_rows.clear()
	if Options.using_controller():
		var rows := Options.pad_rows(Options.pad_style_resolved() == "dualshock")
		for i in rows.size():
			var kh := KeyHint.new(String(rows[i][0]), String(rows[i][1]))
			kh.visible = _controls_full or i < 5
			grid.add_child(kh)
			_controls_rows.append(kh)
		return
	for row: Array in CONTROLS:
		var kh := KeyHint.new(row[0], row[1] if row[0] != "H" else "all controls")
		kh.visible = _controls_full or row[0] in CONTROLS_SHORT
		grid.add_child(kh)
		_controls_rows.append(kh)

func _controls_card() -> InkPanel:
	var p := InkPanel.new()
	p.set_badge(&"scroll", GameTheme.TORCH)
	_ignore(p)
	# low on the left: health hangs above it, what happened is written under it
	p.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_left = 24
	p.offset_top = -24
	p.offset_bottom = -24
	root.add_child(p)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 18)
	grid.add_theme_constant_override(&"v_separation", 4)
	p.add_child(grid)
	for row: Array in CONTROLS:
		var kh := KeyHint.new(row[0], row[1] if row[0] != "H" else "all controls")
		kh.set_meta(&"short", row[0] in CONTROLS_SHORT)
		grid.add_child(kh)
		_controls_rows.append(kh)
	grid.columns = 1
	if world and world.get(&"player") and world.player.get(&"cam"):
		var pm := preload("res://ui/pause_menu.gd").new()
		pm.setup(world, self)
		pause_spell = SpellCircle.new()
		pause_spell.setup(pm, Vector2i(1000, 1000), true, 0.08)
		pause_spell.pause_world = true
		pause_spell.fill = 0.82
		world.player.cam.add_child(pause_spell)
	return p


func _explore_button() -> Button:
	var b := Button.new()
	b.text = "Explore (X)"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(188, 52)
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.grow_vertical = Control.GROW_DIRECTION_BEGIN
	b.offset_right = -24
	b.offset_bottom = -24
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.pressed.connect(_on_explore_pressed)
	root.add_child(b)
	return b


func _on_explore_pressed() -> void:
	var p: Player = world.player
	if p and p.hp > 0.0:
		p.toggle_explore()


func _on_said(text: String) -> void:
	text = Options.adapt_text(text)
	# shouted things are stamped on the screen; all things go in the log
	if text.ends_with("!") and text == text.to_upper():
		_shout.stamp(text, 1.0, GameTheme.TORCH)
	_note(text)


func _remember(text: String) -> void:
	_log.append(text)
	if _log.size() > 60:
		_log.pop_front()


func _note(text: String) -> void:
	_remember(text)
	var accent := GameTheme.BLOOD if (text.ends_with("!") and text == text.to_upper()) else GameTheme.TORCH
	var strip := CaptionStrip.new(text, accent)
	strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	strip.mouse_filter = Control.MOUSE_FILTER_STOP
	strip.gui_input.connect(_on_log_click)
	strip.set_meta(&"born", Time.get_ticks_msec())
	# the ones already up are shoved a line higher, and slide there
	for old: Control in _log_box.get_children():
		old.offset_transform_position.y += 36.0
	_log_box.add_child(strip)
	strip.modulate.a = 0.0
	strip.offset_transform_position = Vector2(0, 16)
	while _log_box.get_child_count() > LOG_DIM.size():
		var first := _log_box.get_child(0)
		_log_box.remove_child(first)
		first.queue_free()


func _on_item_picked(id: StringName) -> void:
	var def := Defs.item(id)
	_toasts.add_child(Toast.new(def.get("name", String(id).capitalize()), ItemSlot.icon_for(id)))
	while _toasts.get_child_count() > 4:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()


func _on_quick_used(slot: int) -> void:
	_cross.echo = slot
	_cross.echo_t = 1.5
	_cross.queue_redraw()


## A line of teaching or news that stays for a few seconds.
func hint(text: String, seconds := 6.0) -> void:
	if seconds <= 0.0 or text == "":
		_hint_t = 0.0
		_hint.pop_out()
		return
	_hint_text.custom_minimum_size.x = minf(540.0, get_viewport().get_visible_rect().size.x * 0.82)
	_hint_text.text = text
	_hint.size = Vector2.ZERO
	_hint_t = seconds
	_hint.pop_in()
	_remember(text)


func trigger_upgrade(id: StringName, label_text: String, col: Color = GameTheme.TORCH) -> void:
	if _upgrade_pulse == null or not is_instance_valid(_upgrade_pulse):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < float(_upgrade_cd.get(id, 0.0)):
		return
	_upgrade_cd[id] = now + 5.5
	var do_freeze := not _upgrade_frozen.has(id)
	if do_freeze:
		_upgrade_frozen[id] = true
		Clock.hitstop(0.16)
	(_upgrade_pulse as UpgradePulse).play(label_text, col)


class UpgradePulse extends Control:
	var _title := ""
	var _col := GameTheme.TORCH
	var _tw: Tween

	func _init() -> void:
		size = Vector2(300, 300)
		pivot_offset = Vector2(150, 150)
		set_anchors_preset(Control.PRESET_CENTER)
		offset_left = -150
		offset_top = -150
		offset_right = 150
		offset_bottom = 150

	func play(title_text: String, col: Color) -> void:
		_title = title_text.to_upper()
		_col = col
		queue_redraw()
		if _tw:
			_tw.kill()
		visible = true
		scale = Vector2(2.3, 2.3)
		modulate.a = 0.0
		_tw = create_tween().set_ignore_time_scale(true)
		_tw.set_parallel(true)
		_tw.tween_property(self, ^"scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tw.tween_property(self, ^"modulate:a", 1.0, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tw.set_parallel(false)
		_tw.tween_interval(0.18)
		_tw.set_parallel(true)
		_tw.tween_property(self, ^"scale", Vector2(2.3, 2.3), 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tw.tween_property(self, ^"modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tw.set_parallel(false)
		_tw.tween_callback(func() -> void: visible = false)

	func _draw() -> void:
		var c := Vector2(150, 150)
		draw_circle(c, 114.0, Color(0.03, 0.02, 0.04, 0.52))
		draw_arc(c, 114.0, 0.0, TAU, 48, _col, 5.0, true)
		draw_arc(c, 102.0, 0.0, TAU, 48, Color(_col, 0.45), 2.0, true)
		var f := GameTheme.TITLE
		var tw := f.get_string_size(_title, HORIZONTAL_ALIGNMENT_CENTER, -1, 24).x
		draw_string_outline(f, Vector2(c.x - tw * 0.5, c.y + 8.0), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color.BLACK)
		draw_string(f, Vector2(c.x - tw * 0.5, c.y + 8.0), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, _col.lightened(0.2))


func set_tutorial_slow(on: bool) -> void:
	if _grey_tw:
		_grey_tw.kill()
		_grey_tw = null
	# asked before the grey screen exists (the HUD not built yet): nothing to fade
	if _grey_mat == null or _grey_fx == null or not is_inside_tree():
		return
	if on:
		_grey_fx.visible = true
		_grey_tw = create_tween().set_ignore_time_scale(true)
		_grey_tw.tween_method(_set_grey, _grey_amount(), 0.78, 0.25).set_trans(Tween.TRANS_SINE)
		Clock.want(&"tell_tutorial", 0.08, 0.25)
	else:
		_grey_tw = create_tween().set_ignore_time_scale(true)
		_grey_tw.tween_method(_set_grey, _grey_amount(), 0.0, 0.22).set_trans(Tween.TRANS_SINE)
		_grey_tw.tween_callback(func() -> void: _grey_fx.visible = false)
		Clock.clear(&"tell_tutorial", 0.22)


## The grey is a shader uniform: set it by call, because a shader built in code may not list its
## uniforms as properties yet, and a tween of "shader_parameter/amount" then fails.
func _set_grey(v: float) -> void:
	if _grey_mat:
		_grey_mat.set_shader_parameter(&"amount", v)


func _grey_amount() -> float:
	var v: Variant = _grey_mat.get_shader_parameter(&"amount") if _grey_mat else 0.0
	return float(v) if v != null else 0.0


func fade_out(seconds: float) -> void:
	create_tween().tween_property(_fade, ^"color:a", 1.0, seconds)


func title(text: String) -> void:
	_title.stamp(text, 2.6)


func objective(text: String) -> void:
	_objective_banner.set_text(text)


func show_death() -> void:
	_hint.visible = false
	DeathFlow.start(world, false)


func show_victory() -> void:
	_hint.visible = false
	DeathFlow.start(world, true)


func toggle_perf() -> void:
	_perf.visible = not _perf.visible


func bench_result(line: String) -> void:
	_bench_label = _outlined(root, 22, Color(0.6, 1.0, 0.6))
	_bench_label.text = line.replace(" ", "\n")
	_bench_label.position = Vector2(40, 390)


## Slides the top lines into place and dims them by age; they leave after a while.
func _age_log(real: float) -> void:
	var now := Time.get_ticks_msec()
	var count := _log_box.get_child_count()
	for i in count:
		var strip := _log_box.get_child(i) as Control
		var age := count - 1 - i
		var old := (now - int(strip.get_meta(&"born", now))) / 1000.0
		var alpha: float = LOG_DIM[mini(age, LOG_DIM.size() - 1)] * (1.0 - clampf((old - 8.0) / 1.0, 0.0, 1.0))
		strip.modulate.a = move_toward(strip.modulate.a, alpha, real * 6.0)
		strip.offset_transform_position.y = move_toward(strip.offset_transform_position.y, 0.0, real * 260.0)
		if old > 9.0:
			strip.queue_free()
	_log_box.visible = not _full_log.visible
	_log_tab.visible = not _log.is_empty() and not _full_log.visible and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED


## The floor line announces itself under the log, then settles in the bottom left.
func _place_objective(real: float) -> void:
	var banner := _objective_banner
	if not banner.visible:
		return
	if banner.text_now() != _objective_seen:
		_objective_seen = banner.text_now()
		_objective_t = 4.5
		banner.small(false)
		banner.position = Vector2((root.size.x - banner.size.x) * 0.5, LOG_FLOOR + 24.0)
	_objective_t -= real
	if _objective_t > 0.0:
		banner.position.x = (root.size.x - banner.size.x) * 0.5
		return
	banner.small(true)
	var floor_y := root.size.y - 30.0 - banner.size.y
	if _controls.modulate.a > 0.05:
		floor_y = _controls.position.y - banner.size.y - 6.0
	banner.position = banner.position.lerp(Vector2(18.0, floor_y), 1.0 - exp(-real * 7.0))


func _on_log_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_toggle_log()
		get_viewport().set_input_as_handled()


func _toggle_log() -> void:
	if _full_log.visible and _full_log.modulate.a > 0.5:
		_full_log.pop_out()
		if _log_paused:
			_log_paused = false
			get_tree().paused = false
		Clock.clear(&"log", 0.2)
		return
	for c in _full_list.get_children():
		c.queue_free()
	var row_i := 0
	for i in _log.size():
		var row_panel := PanelContainer.new()
		_ignore(row_panel)
		row_panel.theme_type_variation = &"Inner"
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# oldest at the top and faintest, newest at the bottom and solid
		row_panel.modulate = Color(1.0, 0.96, 0.88, clampf(1.0 - (_log.size() - 1 - i) * 0.07, 0.42, 1.0))
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override(&"separation", 10)
		_ignore(hbox)
		row_panel.add_child(hbox)
		var bullet := TextureRect.new()
		bullet.texture = GameTheme.icon(&"rune")
		bullet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bullet.custom_minimum_size = Vector2(18, 18)
		bullet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bullet.modulate = Color(GameTheme.INK, 0.75)
		_ignore(bullet)
		hbox.add_child(bullet)
		hbox.add_child(GameTheme.label(_log[i], &"Body24", true))
		_full_list.add_child(row_panel)
		row_i += 1
	_full_log.pop_in()
	Clock.want(&"log", 0.02, 0.3)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_interval(0.05)
	tw.tween_callback(func() -> void: _full_scroll.scroll_vertical = 100000)
	tw.tween_interval(0.25)
	tw.tween_callback(func() -> void:
		if _full_log.visible and not get_tree().paused:
			_log_paused = true
			get_tree().paused = true)


## Something else is up and has the screen (a pick-up card, the level-up medals, a body being
## examined, a conjured menu): Esc / B is for that, never the pause menu on top of it.
func _other_menu_open() -> bool:
	return SpellCircle.any_open() or CompareCard.open_now or LevelUpCard.open_now or get_tree().paused


func _unhandled_input(event: InputEvent) -> void:
	Options.note_input(event)
	if event is InputEventJoypadButton and event.pressed:
		var jb := (event as InputEventJoypadButton).button_index
		if jb in [JOY_BUTTON_START, JOY_BUTTON_B]:
			if _full_log.visible:
				_toggle_log()
				get_viewport().set_input_as_handled()
			elif world.player and world.player.auto_explore and world.player.auto_explore.active:
				world.player.auto_explore.stop("paused")
				get_viewport().set_input_as_handled()
			elif pause_spell and world.player_alive() and not _other_menu_open():
				pause_spell.open()
				get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).physical_keycode:
		KEY_H:
			# H: open the whole list; H again puts it away
			var open := not (_controls_full and _controls.modulate.a > 0.5)
			_show_controls(open)
			_controls_t = 3600.0 if open else 0.0
			_controls.modulate.a = 1.0 if open else 0.0
		KEY_M:
			if map_spell and world.player.hp > 0.0 and not SpellCircle.any_open():
				map_spell.open()
		KEY_L:
			# with the mouse stuck, L turns the view instead
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _full_log.visible:
				_toggle_log()
		KEY_ESCAPE:
			if _full_log.visible:
				_toggle_log()
			elif world.player and world.player.auto_explore and world.player.auto_explore.active:
				world.player.auto_explore.stop("paused")
				get_viewport().set_input_as_handled()
			elif pause_spell and world.player_alive() and not _other_menu_open():
				pause_spell.open()
				get_viewport().set_input_as_handled()


## Both maps, once the floor's field of view exists.
func _make_map() -> void:
	explored = Explored.new()
	explored.setup(world)
	add_child(explored)
	minimap = Minimap.new(world.player, explored)
	world.player.cam.add_child(minimap)
	var map := Automap.new()
	map_spell = SpellCircle.new()
	map_spell.setup(map, Vector2i(1000, 1000), true, 0.12)
	map_spell.free_mouse = false
	map_spell.fill = 0.61          # the same size as the wheel
	world.player.cam.add_child(map_spell)
	map.setup(world, explored)


func _process(delta: float) -> void:
	if map_spell == null and world.get(&"fov") != null:
		_make_map()
	var p: Player = world.player
	var real := delta / maxf(Engine.time_scale, 0.01)
	_age_log(real)
	_place_objective(real)
	if _explore_btn and p.auto_explore:
		var walking := p.auto_explore.active
		var asking := p.auto_explore.asking()
		var exp_key := Options.btn_short(&"explore")
		var label := "Stop (%s)" % exp_key if walking else ("To stairs (%s)" % exp_key if asking else "Explore (%s)" % exp_key)
		if _explore_btn.text != label:
			_explore_btn.text = label
		if _explore_banner:
			_explore_banner.visible = (walking or asking) and not SpellCircle.showing() and p.hp > 0.0
			_explore_banner.asking = asking
			if asking:
				_explore_banner.heading = "%s AGAIN: THE STAIRS" % exp_key.to_upper()
			else:
				_explore_banner.heading = "TO THE STAIRS" if p.auto_explore.going_to_stairs else "EXPLORING"
	_refresh_pad_help()
	if _controls != null and _controls_pad_tag != "%s|%s" % [Options.using_controller(), Options.pad_style_resolved()]:
		_show_controls(_controls_full)
	# a conjured menu is in the world: the flat screen gets out of its way
	root.modulate.a = move_toward(root.modulate.a, 0.0 if SpellCircle.showing() else 1.0, real * 6.0)
	_vig.set_shader_parameter(&"hurt", p.hurt_flash() * 2.5 + (0.25 if p.hp < p.max_hp * 0.3 else 0.0))

	var view := get_viewport().get_visible_rect().size
	var mat := _blaze.material as ShaderMaterial
	var lit := 1.0 if p.hp > 0.0 and p.statuses.has(&"burning") else 0.0
	var fire := move_toward(float(mat.get_shader_parameter(&"amount")), lit, real * 3.0)
	mat.set_shader_parameter(&"amount", fire)
	mat.set_shader_parameter(&"aspect", view.x / maxf(view.y, 1.0))
	_blaze.visible = fire > 0.0
	if _status_mat:
		_status_mat.set_shader_parameter(&"t", Time.get_ticks_msec() / 1000.0)
		var any_fx := false
		for pair: Array in [
			[&"poison", 1.0 if p.hp > 0.0 and p.statuses.has(&"poisoned") else 0.0],
			[&"caustic", 1.0 if p.hp > 0.0 and p.statuses.has(&"caustic") else 0.0],
			[&"paralysed", 1.0 if p.hp > 0.0 and p.statuses.has(&"paralysed") else clampf(float(p.get_meta(&"paralysis_charge", 0.0)) * 0.75, 0.0, 0.75)],
			[&"frozen", 1.0 if p.hp > 0.0 and p.statuses.has(&"frozen") else 0.0],
			[&"confused", 1.0 if p.hp > 0.0 and (p.statuses.has(&"confused") or p.statuses.has(&"hallucinating")) else 0.0],
			[&"petrified", 1.0 if p.hp > 0.0 and p.statuses.has(&"petrified") else 0.0],
		]:
			var cur_v: Variant = _status_mat.get_shader_parameter(pair[0])
			var cur := float(cur_v) if cur_v != null else 0.0
			var nxt := move_toward(cur, float(pair[1]), real * 4.0)
			_status_mat.set_shader_parameter(pair[0], nxt)
			if nxt > 0.01:
				any_fx = true
		_status_fx.visible = any_fx
	# (neither can be projected until it has been hung out in front of the eye)
	if p.vitals.position.z < 0.0:
		_vig.set_shader_parameter(&"clear_at", p.cam.unproject_position(p.vitals.global_position) / view)
	_vig.set_shader_parameter(&"clear_size", Vector2(0.17 * view.y / view.x, 0.19))
	if minimap and minimap.position.z < 0.0:
		_vig.set_shader_parameter(&"map_at", p.cam.unproject_position(minimap.global_position) / view)
		_vig.set_shader_parameter(&"map_size", Vector2(0.19 * view.y / view.x, 0.21))

	var col := Color(0.9, 0.88, 0.8, 0.55)
	if p.lock != null:
		col = Color(1.0, 0.45, 0.15, 1.0)
	elif p.target:
		col = Color(1.0, 0.25, 0.18, 0.95)
	elif p.focus:
		col = Color(1.0, 0.82, 0.25, 0.95)
	if col != _cross.color or _cross.echo_t > 0.0 or p.breath < p.max_breath or p.guarding or p.riposte_t > 0.0 or p.target != null or p.lock != null:
		_cross.color = col
		_cross.echo_t = maxf(0.0, _cross.echo_t - real)
		_cross.queue_redraw()

	var shown: Creature = null
	if p.lock != null and is_instance_valid(p.lock):
		shown = p.lock
	elif p.target != null and is_instance_valid(p.target):
		shown = p.target
	_arc.follow(shown if p.hp > 0.0 else null, shown != null and p.lock == shown)
	_place_prompt(p)

	_banner.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and p.hp > 0.0 and not world._bench \
		and not SpellCircle.any_open() and not _full_log.visible and not _prompt.visible and not DeathFlow.active
	if _hint_t > 0.0:
		_hint_t -= delta
		if _hint_t <= 0.0:
			_hint.pop_out()
	if _controls_t > 0.0:
		_controls_t -= delta
		_controls.modulate.a = clampf(_controls_t / 3.0, 0.0, 1.0)
	if _perf.visible:
		_perf.text = "%d fps  %.1f ms\ndraws %d  prims %dk\nlights %d  creatures %d  fire %d" % [
			Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
			get_tree().get_nodes_in_group(&"flicker").size(), world.creatures.size(), world.sim.burning.size()]


## "[E] Take axe", floating at the thing, kept on screen.
func _place_prompt(p: Player) -> void:
	_prompt.visible = visible and p.focus_text != "" and p.focus != null and is_instance_valid(p.focus) \
		and not (p.focus is Monster and (p.focus as Monster).state == Creature.S.DEAD) \
		and p.hp > 0.0 and not SpellCircle.showing() and not DeathFlow.active and not CompareCard.open_now
	var loot: Loot = p.focus as Loot if _prompt.visible else null
	if loot != _named:
		if _named != null and is_instance_valid(_named):
			_named.show_name(true)
		_named = loot
		if loot:
			loot.show_name(false)
	if not _prompt.visible:
		return
	_prompt.show_prompt(p.focus, p.focus_text)
	var cam := p.cam
	var at := p.focus.global_position + Vector3.UP * 0.9
	var view := get_viewport().get_visible_rect().size
	var screen := cam.unproject_position(at)
	if cam.is_position_behind(at) or screen.y > view.y * 0.8 or screen.y < view.y * 0.12 \
			or screen.x < view.x * 0.2 or screen.x > view.x * 0.8:
		screen = Vector2(clampf(screen.x, view.x * 0.3, view.x * 0.7), clampf(screen.y, view.y * 0.3, view.y * 0.74))
		at = cam.project_position(screen, 2.0)
	if p.haul.carrying():
		# hands full: the label sits low, out of the way of the throw and the ring
		at = cam.project_position(Vector2(view.x * 0.5, view.y * 0.84), 2.0)
	_prompt.global_position = at
