class_name VitalsProjection
extends FloatingView
## Health as a ring of rune-light hanging in the top left of the view, with the statuses beside
## it and the quick slots under it (docs/plan/02 §7.1, as changed by the owner 2026-12-07).
## It is in the world, a child of the player's camera, not painted on the screen. Drawn into a
## small viewport that is only redrawn when something changes.

const PX := Vector2i(420, 376)


class Face extends Control:
	const CENTRE := Vector2(180, 136)
	const R := 98.0               ## middle of the health ring
	const CELLS := 20
	const PLATE := 72.0

	var player: Player
	var shown := 1.0        ## share of the ring lit
	var ghost := 1.0        ## what was just lost, still white
	var sweep := 0.0        ## brightness of the healing sweep
	var poison_t := 0.0     ## smoothly blends health ring toward emerald green when poisoned
	var low := false
	var beat := 0.0
	var t := 0.0

	func _draw() -> void:
		if player == null:
			return
		var gold := Color("d6a84a")
		draw_circle(CENTRE, R + 24, Color(0.03, 0.015, 0.02, 0.6))
		# two thin brass rings, and small glyphs that slowly turn between them
		draw_arc(CENTRE, R + 24, 0, TAU, 72, gold, 2.5, true)
		draw_arc(CENTRE, R - 24, 0, TAU, 56, Color(gold, 0.8), 2.0, true)
		for k in 8:
			var a := t * 0.35 + TAU * k / 8.0
			var out := Vector2.from_angle(a)
			var side := out.orthogonal()
			var at := CENTRE + out * (R + 31)
			draw_line(at - side * 5, at + side * 5, gold, 2.0, true)
			draw_line(at - out * 4 - side * 2, at + out * 3 + side * 3, gold, 2.0, true)
		var red := GameTheme.BLOOD.lightened(0.1 + (beat * 0.25 if low else 0.0))
		var tox := Color("64d23c").lightened(0.08 * (0.5 + 0.5 * sin(t * 5.0)))
		var ring_col := red.lerp(tox, poison_t)
		var rim_col := Color(1, 0.55, 0.4, 0.6).lerp(Color(0.55, 1.0, 0.35, 0.72), poison_t)
		for i in CELLS:
			var from := float(i) / CELLS
			_cell(from, 1.0, Color(1, 0.85, 0.75, 0.12), R, 26.0)
			var lit := clampf((shown - from) * CELLS, 0.0, 1.0)
			var gone := clampf((ghost - from) * CELLS, 0.0, 1.0)
			if gone > lit:
				_cell(from, gone, Color(1, 0.96, 0.92, 0.95), R, 26.0, lit)
			if lit > 0.0:
				_cell(from, lit, ring_col, R, 26.0)
				_cell(from, lit, rim_col, R + 8, 8.0)
		# the leading edge licks like a flame
		if shown > 0.0 and shown < 0.999:
			var a := _angle(shown)
			var along := Vector2.from_angle(a + PI / 2)
			var lick_col := Color(1, 0.62, 0.3, 0.9).lerp(Color(0.62, 1.0, 0.38, 0.92), poison_t)
			for k in 4:
				var at := CENTRE + Vector2.from_angle(a) * (R - 10 + k * 7.0)
				draw_line(at, at + along * (3.0 + 7.0 * absf(sin(t * 11.0 + k * 1.9))), lick_col, 6.0, true)
		if sweep > 0.0:
			var a := _angle(shown * (1.0 - sweep))
			draw_arc(CENTRE, R, a - 0.18, a + 0.18, 12, Color(1, 0.95, 0.8, 0.75 * minf(1.0, sweep * 3.0)), 34.0, true)
		if low:
			# cracked
			for k in 3:
				var pts := PackedVector2Array()
				var a := 0.6 + k * 2.2
				for i in 6:
					pts.append(CENTRE + Vector2.from_angle(a + sin(i * 12.9898 + k) * 0.14) * (R - 28 + i * 11.0))
				draw_polyline(pts, Color(0.02, 0.0, 0.0, 0.9), 3.5, true)
		var para := float(player.get_meta(&"paralysis_charge", 0.0))
		if para > 0.01:
			draw_arc(CENTRE, R + 22.0, -PI / 2, -PI / 2 + TAU * clampf(para, 0.0, 1.0), 36, Color("b888ff"), 9.0, true)
		var big := str(ceili(player.hp))
		var small := "/ %d" % int(player.max_hp)
		_centred(GameTheme.TITLE, big, CENTRE + Vector2(0, 16), 78, Color("fff1dc"))
		_centred(GameTheme.body(800), small, CENTRE + Vector2(0, 52), 32, Color(1.0, 0.86, 0.7))
		_sigils()
		_slots()

	## Clockwise from the top.
	func _angle(share: float) -> float:
		return -PI / 2 + TAU * share

	## The part of one cell's arc up to `upto` of it, starting at `since` of it.
	func _cell(from: float, upto: float, color: Color, radius: float, width: float, since := 0.0) -> void:
		var step := TAU / CELLS
		var a := _angle(from) + 0.025
		var span := step - 0.05
		draw_arc(CENTRE, radius, a + span * since, a + span * upto, 6, color, width, true)

	func _centred(font: Font, text: String, at: Vector2, size_px: int, color: Color) -> void:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		draw_string_outline(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 12, Color(0, 0, 0, 0.9))
		draw_string(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

	## one per status beside the ring, its own ring draining with the time left
	func _sigils() -> void:
		var n := 0
		for id: StringName in player.statuses.active:
			var def: Dictionary = Defs.statuses[id]
			var st: Dictionary = player.statuses.active[id]
			var c := Vector2(402 + 54 * (n / 4), 44 + 62 * (n % 4))
			var color: Color = def.color
			st["full"] = maxf(float(st.t), float(st.get("full", 0.0)))
			var share: float = 1.0 if def.secs > 9000.0 else clampf(float(st.t) / maxf(float(st.full), 0.01), 0.0, 1.0)
			draw_circle(c, 26.0, Color(0.03, 0.02, 0.03, 0.85))
			draw_arc(c, 24.0, -PI / 2, -PI / 2 + TAU * share, 32, color, 5.0, true)
			draw_texture_rect(GameTheme.icon(def.icon), Rect2(c - Vector2(16, 16), Vector2(32, 32)), false, color)
			n += 1

	func _slots() -> void:
		var font := GameTheme.body(800)
		for i in 4:
			var r := Rect2(20 + i * (PLATE + 8), 284, PLATE, PLATE)
			var box := StyleBoxFlat.new()
			box.bg_color = Color(0.03, 0.015, 0.02, 0.7)
			box.set_corner_radius_all(50)
			box.set_border_width_all(4)
			var id := player.quick[i]
			var is_skill := id != &"" and SkillData.ALL.has(id)
			var n := player.pack.count(id) if (id != &"" and not is_skill) else 0
			var usable := n > 0
			if is_skill and player.xp_sys and player.xp_sys.rank(id) > 0:
				usable = not player.xp_sys.cooldowns.has(id) and player.breath >= player.xp_sys.active_breath(id)
			var skill_col := Color.WHITE
			if is_skill:
				var branch: StringName = SkillData.ALL[id].get("branch", &"")
				skill_col = SkillData.BRANCH_INFO.get(branch, {}).get("color", GameTheme.ARCANE)
			box.border_color = (skill_col if is_skill else Color("d6a84a")) if usable else Color(0.84, 0.66, 0.29, 0.35)
			draw_style_box(box, r)
			if id != &"":
				var tint: Color = skill_col if is_skill else Defs.item(id).get("color", GameTheme.RUNE)
				draw_texture_rect(GameTheme.icon(ItemSlot.icon_for(id)), r.grow(-15), false, Color(tint, 1.0 if usable else 0.25))
				if n > 1:
					draw_string_outline(font, r.end - Vector2(22, 4), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 9, Color.BLACK)
					draw_string(font, r.end - Vector2(22, 4), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
			if Options.using_controller():
				_dpad_mark(r.position + Vector2(10, 10), i)
			else:
				draw_string_outline(font, r.position + Vector2(2, 18), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 8, Color.BLACK)
				draw_string(font, r.position + Vector2(2, 18), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GameTheme.RUNE)

	## The D-pad direction that uses a slot (up, right, down, left for 1-4): a small cross with
	## that arm lit.
	func _dpad_mark(at: Vector2, i: int) -> void:
		var dirs := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
		draw_circle(at, 13.0, Color.BLACK)
		for k in 4:
			var d: Vector2 = dirs[k]
			var lit := k == i
			draw_rect(Rect2(at + d * 7.0 - Vector2(3.5, 3.5), Vector2(7, 7)), GameTheme.RUNE if lit else Color(GameTheme.RUNE, 0.3))
			if lit:
				var tip := at + d * 13.0
				var side := d.orthogonal() * 4.0
				draw_colored_polygon(PackedVector2Array([tip, at + d * 9.0 + side, at + d * 9.0 - side]), GameTheme.RUNE)
		draw_rect(Rect2(at - Vector2(3.5, 3.5), Vector2(7, 7)), Color(GameTheme.RUNE, 0.3))


var face: Face
var opacity := 1.0
var _light: OmniLight3D
var _quiet := 0.0
var _hold := 0.0          ## before the white ghost starts to drain
var _shake := 0.0
var _flash := 0.0
var _signature := ""
var _redraw := 0.0
var _dirty := false
var _web := OS.has_feature("web")


func _init(the_player: Player) -> void:
	player = the_player


func _ready() -> void:
	face = Face.new()
	face.player = player
	hang(face, PX)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.2, 0.15)
	_light.omni_range = 2.2
	_light.light_energy = 0.12
	_light.position = Vector3(0.1, -0.15, -0.1)
	add_child(_light)

	player.hp_changed.connect(_on_hp)
	face.shown = player.hp / player.max_hp
	face.ghost = face.shown


func _on_hp(hp: float, max_hp: float) -> void:
	var share := clampf(hp / max_hp, 0.0, 1.0)
	if share < face.shown - 0.001:
		_hold = 0.4
		# a small tick of burning should not rattle it or wash it white
		if face.shown - share > 0.02:
			_flash = 0.5
			_shake = 0.25
	elif share > face.shown + 0.001:
		face.sweep = 1.0
		# mending a little must not wipe away the sight of what was just lost
		face.ghost = maxf(face.ghost, share)
	face.shown = share
	_quiet = 0.0
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	visible = shown_now()
	if not visible:
		return
	face.t += real
	_quiet += real
	var changing := false
	if face.ghost > face.shown:
		_hold -= real
		if _hold <= 0.0:
			face.ghost = maxf(face.shown, face.ghost - real * 1.15)
		changing = true
	if face.sweep > 0.0:
		face.sweep = maxf(0.0, face.sweep - real * 2.2)
		changing = true
	var want_poison := 1.0 if (player.statuses.has(&"poisoned") or player.statuses.has(&"caustic")) else 0.0
	if not is_equal_approx(face.poison_t, want_poison):
		face.poison_t = move_toward(face.poison_t, want_poison, real * 3.2)
		changing = true
	elif want_poison > 0.0:
		changing = true
	face.low = player.hp > 0.0 and player.hp < player.max_hp * 0.3
	if face.low:
		# lub-dub
		var beat := fmod(face.t * 1.25, 1.0)
		face.beat = maxf(0.0, 1.0 - absf(beat - 0.1) * 12.0) + maxf(0.0, 0.7 - absf(beat - 0.3) * 12.0)
		changing = true
	var cd_sig := str(player.xp_sys.cooldowns.keys()) if player.xp_sys else ""
	var sig := "%s %s %d/%d %d %s %s" % [str(player.quick), str(player.statuses.active.keys()), ceili(player.hp), int(player.max_hp), int(player.breath), cd_sig, Options.using_controller()]
	for id in player.quick:
		sig += " %d" % (player.pack.count(id) if id != &"" else 0)
	if sig != _signature:
		_signature = sig
		_quiet = 0.0
		changing = true
	# sigils drain, glyphs turn and the flame licks at a modest rate
	_redraw -= real
	var para_now := float(player.get_meta(&"paralysis_charge", 0.0))
	_dirty = _dirty or changing or para_now > 0.01
	if (_dirty and (_redraw <= 0.0 or not _web)) or (_redraw <= 0.0 and opacity > 0.5):
		_redraw = 0.066 if _dirty else 0.1
		_dirty = false
		redraw(face)

	var resting := _quiet > 4.0 and player.hp >= player.max_hp and player.statuses.active.is_empty() \
		and not SpellCircle.showing()
	opacity = move_toward(opacity, 0.4 if resting else 1.0, real * (1.5 if resting else 8.0))
	_flash = maxf(0.0, _flash - real * 2.5)
	_mat.set_shader_parameter(&"opacity", opacity if player.hp > 0.0 else 0.0)
	_mat.set_shader_parameter(&"flash", _flash)
	_light.light_color = Color(1.0, 0.2, 0.15).lerp(Color("64d23c"), face.poison_t)
	_light.light_energy = 0.0 if player.hp <= 0.0 else (0.45 + face.beat * 0.5 if face.low else 0.12 * opacity)
	_shake = maxf(0.0, _shake - real)
	place(real, 4.0 * _shake / 0.25)
