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
	["1-4", "quick slots"], ["Tab", "radial item/action wheel"], ["X / G", "auto-explore floor"],
	["I", "your pack"], ["K", "Memories (skill tree)"], ["F", "throw torch / off-hand"],
	["M", "full dungeon map"], ["L", "full adventure log"], ["H", "hide / show controls"], ["Esc", "pause menu & map"],
	["F5 / P", "first / third person"]]
## what the small card at the start shows; H opens the whole list
const CONTROLS_SHORT := ["WASD", "Left click", "Right click", "Ctrl / C", "E", "H"]
var _controls_rows: Array[Control] = []
var _controls_full := false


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
				var kw := kf.get_string_size("E", HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
				draw_string(kf, kr.position + Vector2((kr.size.x - kw) * 0.5, 21.0), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GameTheme.INK)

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
		var sig := "%d|%s" % [focus.get_instance_id() if focus else 0, focus_text]
		if sig == _was:
			return
		_was = sig
		var has_key := focus_text.begins_with("[E] ")
		var body := (focus_text.substr(4) if has_key else focus_text).strip_edges()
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
var _cross: Reticle
var _prompt: PromptPlaque
var _named: Loot               ## whose name the prompt has taken over from
var _arc: TargetArc
var _objective_banner: ObjectiveBanner
var _objective: Label
var _hint: InkPanel
var _hint_text: Label
var _hint_t := 0.0
var _title: BigWord
var _shout: BigWord
var _toasts: VBoxContainer
var _log_box: VBoxContainer
var _log: Array[String] = []
var _full_log: InkPanel
var _full_list: VBoxContainer
var _controls: InkPanel
var _controls_t := 14.0
var _banner: InkPanel
var _card: InkPanel
var _card_title: Label
var _card_text: Label
var _card_stats: GridContainer
var _perf: Label
var _bench_label: Label
var _fade: ColorRect
var _explore_btn: Button
var _explore_banner: PanelContainer
var _explore_lbl: Label


func setup(w: Node) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = w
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

	_cross = Reticle.new()
	_cross.player = world.player
	_cross.set_anchors_preset(Control.PRESET_CENTER)
	_ignore(_cross)
	root.add_child(_cross)

	_objective_banner = ObjectiveBanner.new()
	_objective_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_objective_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_objective_banner.offset_top = 12
	root.add_child(_objective_banner)
	_objective = _objective_banner._label

	# a line of teaching
	_hint = InkPanel.new()
	_hint.set_badge(&"eye", GameTheme.TORCH)
	_ignore(_hint)
	_top_centre(_hint, 68)
	root.add_child(_hint)
	_hint_text = GameTheme.label("", &"Body24", true)
	_hint_text.custom_minimum_size = Vector2(540, 0)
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

	_log_box = VBoxContainer.new()
	_log_box.add_theme_constant_override(&"separation", 5)
	_log_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_log_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_log_box.offset_top = 60
	_ignore(_log_box)
	root.add_child(_log_box)

	_explore_banner = PanelContainer.new()
	var eb_sb := StyleBoxFlat.new()
	eb_sb.bg_color = Color(0.05, 0.04, 0.06, 0.56)
	eb_sb.border_color = Color(GameTheme.RUNE, 0.45)
	eb_sb.set_border_width_all(1)
	eb_sb.set_corner_radius_all(8)
	eb_sb.set_content_margin_all(8)
	eb_sb.content_margin_left = 18
	eb_sb.content_margin_right = 18
	_explore_banner.add_theme_stylebox_override(&"panel", eb_sb)
	_ignore(_explore_banner)
	_explore_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_explore_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_explore_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_explore_banner.offset_bottom = -92
	_explore_lbl = GameTheme.label("AUTO-EXPLORING (%sx)  —  Press [X] or [Esc] to stop" % AutoExplore.SPEED, &"Bold")
	_explore_lbl.add_theme_color_override(&"font_color", Color(GameTheme.TORCH, 0.92))
	_explore_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_explore_banner.add_child(_explore_lbl)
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

	_card = _centre_panel(760)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 16)
	_card.add_child(col)
	_card_title = GameTheme.label("", &"Title54")
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_card_title)
	_card_text = GameTheme.label("", &"Body24", true)
	_card_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_card_text)
	_card_stats = GridContainer.new()
	_card_stats.columns = 3
	_card_stats.add_theme_constant_override(&"h_separation", 12)
	_card_stats.add_theme_constant_override(&"v_separation", 12)
	_card_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_card_stats)
	var replay_row := HBoxContainer.new()
	replay_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_ignore(replay_row)
	replay_row.add_child(KeyHint.new("R", "play again"))
	replay_row.add_child(KeyHint.new("B", "Vat Room Hub"))
	col.add_child(replay_row)

	_full_log = _centre_panel(820)
	_full_log.set_badge(&"scroll", GameTheme.TORCH)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", 12)
	_full_log.add_child(lines)
	lines.add_child(GameTheme.label("WHAT HAPPENED", &"Title40"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 480)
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
func _show_controls(full: bool) -> void:
	_controls_full = full
	for kh in _controls_rows:
		kh.visible = full or bool(kh.get_meta(&"short", false))
	var grid := _controls_rows[0].get_parent() as GridContainer if not _controls_rows.is_empty() else null
	if grid:
		grid.columns = 2 if full else 1
	# shrink to nothing at its own corner; it grows back up and to the right as far as it
	# needs (setting `size` would hold the top still and push the rest off the screen)
	_controls.offset_top = _controls.offset_bottom
	_controls.offset_right = _controls.offset_left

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
		pause_spell.setup(pm, Vector2i(920, 820), false, 0.08)
		pause_spell.pause_world = true
		pause_spell.fill = 0.72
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
	_log_box.add_child(strip)
	strip.modulate.a = 0.0
	strip.offset_transform_position = Vector2(0, -18)
	var tw := strip.create_tween().set_ignore_time_scale(true)
	tw.set_parallel()
	tw.tween_property(strip, ^"modulate:a", 1.0, 0.14)
	tw.tween_property(strip, ^"offset_transform_position", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(6.0)
	tw.tween_property(strip, ^"modulate:a", 0.0, 0.8)
	tw.tween_callback(strip.queue_free)
	var live := _log_box.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
	for i in live.size() - 3:
		_log_box.remove_child(live[i])
		live[i].queue_free()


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
	_hint_text.text = text
	_hint.size = Vector2.ZERO
	_hint_t = seconds
	_hint.pop_in()
	_remember(text)


func fade_out(seconds: float) -> void:
	create_tween().tween_property(_fade, ^"color:a", 1.0, seconds)


func title(text: String) -> void:
	_title.stamp(text, 2.6)


func objective(text: String) -> void:
	_objective_banner.set_text(text)


func show_death() -> void:
	_card.set_badge(&"skull", GameTheme.BLOOD)
	_card_title.add_theme_color_override(&"font_color", GameTheme.BLOOD)
	_populate_stats()
	var cause := Run.cause if Run.cause != "" else "the dungeon"
	var body := "Killed by %s." % cause
	if not Nemesis.last_promotion.is_empty():
		var lp := Nemesis.last_promotion
		if bool(lp.get("new", false)):
			body += "\n\nNEMESIS PROMOTED: %s became %s (Rank 1)!" % [String(lp.get("name", "")), String(lp.get("rank_name", "Named"))]
		else:
			body += "\n\nPROMOTED: %s rose to %s (Rank %d)!" % [String(lp.get("name", "")), String(lp.get("rank_name", "Captain")), int(lp.get("rank", 1)) + 1]
	_show_card("YOU DIED", body)


func show_victory() -> void:
	_card.set_badge(&"sunshard", GameTheme.TORCH)
	_card_title.add_theme_color_override(&"font_color", GameTheme.BETTER)
	_populate_stats()
	_show_card("YOU ESCAPED", "You made it out of the depths alive.")


func _populate_stats() -> void:
	for c in _card_stats.get_children():
		c.queue_free()
	var s := int(Run.seconds)
	var rows := [
		[&"torch", "Floor", "%d / %d" % [Run.depth, Run.MAX_DEPTH], GameTheme.ARCANE],
		[&"gold", "Gold", "%d" % world.player.gold, Color("b08d4c")],
		[&"skull", "Kills", "%d" % Run.kills, GameTheme.BLOOD],
		[&"weapon", "Smashed", "%d" % Run.smashed, GameTheme.INK],
		[&"hasted", "Time", "%d:%02d" % [s / 60, s % 60], GameTheme.BETTER],
		[&"seed", "Seed", "%d" % Run.run_seed, Color("6b563c")],
	]
	for entry: Array in rows:
		_card_stats.add_child(_stat_tile(entry[0], entry[1], entry[2], entry[3]))


func _stat_tile(icon_id: StringName, label_txt: String, value_txt: String, accent: Color) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.theme_type_variation = &"Inner"
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ignore(tile)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	_ignore(row)
	tile.add_child(row)
	var pic := TextureRect.new()
	pic.texture = GameTheme.icon(icon_id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.custom_minimum_size = Vector2(28, 28)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pic.modulate = accent
	_ignore(pic)
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 0)
	_ignore(col)
	row.add_child(col)
	var k := GameTheme.label(label_txt, &"Small")
	k.add_theme_color_override(&"font_color", Color(GameTheme.INK, 0.72))
	col.add_child(k)
	var v := GameTheme.label(value_txt, &"Bold")
	v.add_theme_font_size_override(&"font_size", 22)
	col.add_child(v)
	return tile


func _show_card(heading: String, text: String) -> void:
	_card_title.text = heading
	_card_text.text = text
	_hint.visible = false
	_hint_t = 0.0
	_card.pop_in()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func toggle_perf() -> void:
	_perf.visible = not _perf.visible


func bench_result(line: String) -> void:
	_bench_label = _outlined(root, 22, Color(0.6, 1.0, 0.6))
	_bench_label.text = line.replace(" ", "\n")
	_bench_label.position = Vector2(40, 390)


func _toggle_log() -> void:
	if _full_log.visible and _full_log.modulate.a > 0.5:
		_full_log.pop_out()
		Clock.clear(&"log", 0.2)
		return
	for c in _full_list.get_children():
		c.queue_free()
	var row_i := 0
	for i in range(_log.size() - 1, -1, -1):
		var row_panel := PanelContainer.new()
		_ignore(row_panel)
		row_panel.theme_type_variation = &"Inner"
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_panel.modulate = Color(1.0, 0.96, 0.88) if row_i == 0 else Color(0.95, 0.92, 0.85, 0.92 if row_i % 2 == 0 else 0.78)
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
	Clock.want(&"log", 0.05, 0.3)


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
			elif pause_spell and world.player_alive() and not SpellCircle.any_open():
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
	if _explore_btn and p.auto_explore:
		var walking := p.auto_explore.active
		var label := "Stop (X)" if walking else "Explore (X)"
		if _explore_btn.text != label:
			_explore_btn.text = label
		if _explore_banner:
			_explore_banner.visible = walking and not SpellCircle.showing() and p.hp > 0.0
			if _explore_banner.visible:
				if _explore_lbl:
					var want_txt := ("HEADING TO STAIRS" if p.auto_explore.going_to_stairs else "AUTO-EXPLORING") + " (%sx)  —  Press [X] or [Esc] to stop" % AutoExplore.SPEED
					if _explore_lbl.text != want_txt:
						_explore_lbl.text = want_txt
				_explore_banner.modulate.a = 0.72 + 0.16 * sin(Time.get_ticks_msec() * 0.005)
	# a conjured menu is in the world: the flat screen gets out of its way
	root.modulate.a = move_toward(root.modulate.a, 0.0 if SpellCircle.showing() else 1.0, real * 6.0)
	_vig.set_shader_parameter(&"hurt", p.hurt_flash() * 2.5 + (0.25 if p.hp < p.max_hp * 0.3 else 0.0))

	var view := get_viewport().get_visible_rect().size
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
		and not SpellCircle.any_open() and not _full_log.visible and not _prompt.visible and not _card.visible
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
		and p.hp > 0.0 and not SpellCircle.showing() and not _card.visible and not CompareCard.open_now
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
