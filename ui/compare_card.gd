class_name CompareCard
extends CanvasLayer
## Picking up a weapon or armour: the game eases to a stop, the view closes in on the item,
## and two round dials bloom either side of it, what you hold and what you found, each with
## its numbers in smaller circles round the rim. E takes it, Q or Esc leaves it (on a controller
## the use button or A / Cross takes it, B / Circle leaves it).

const ZOOM := 26.0
const EASE_TIME := 0.28

static var open_now := false

var loot: Loot
var player: Player
var _root: Control
var _pops: Array[Control] = []    ## the circles, in the order they bloom
var _closing := false
var _tween: Tween
var _opened_ms := 0


static func show_for(the_loot: Loot, p: Player) -> void:
	if open_now:
		return
	var card := CompareCard.new()
	card.loot = the_loot
	card.player = p
	p.world.add_child(card)


func _ready() -> void:
	open_now = true
	_opened_ms = Time.get_ticks_msec()
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_clear_view(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play(&"ui_pick", -4.0, 0.8)
	Clock.want(&"compare", 0.02, EASE_TIME)
	# turn to the item, a little below centre so it sits above the card
	var to := loot.global_position + Vector3.UP * 0.9 - player.head.global_position
	var yaw := player.rotation.y + wrapf(atan2(-to.x, -to.z) - player.rotation.y, -PI, PI)
	var pitch := clampf(atan2(to.y, maxf(Vector2(to.x, to.z).length(), 0.5)) - 0.04, -0.9, 0.5)
	_root.modulate.a = 0.0
	_tween = create_tween().set_ignore_time_scale(true).set_parallel() \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_zoom, 0.0, ZOOM, EASE_TIME)
	_tween.tween_property(player, ^"rotation:y", yaw, EASE_TIME)
	_tween.tween_property(player.head, ^"rotation:x", pitch, EASE_TIME)
	_tween.tween_property(_root, ^"modulate:a", 1.0, EASE_TIME)
	for i in _pops.size():
		var c := _pops[i]
		c.scale = Vector2.ONE * 0.2
		c.modulate.a = 0.0
		_tween.tween_property(c, ^"scale", Vector2.ONE, 0.3).set_delay(i * 0.035).set_trans(Tween.TRANS_BACK)
		_tween.tween_property(c, ^"modulate:a", 1.0, 0.18).set_delay(i * 0.035)
	_tween.chain().tween_callback(func() -> void: get_tree().paused = true)


## The HUD and your own back both get out of the way while you weigh the thing up.
func _clear_view(on: bool) -> void:
	var hud: Variant = player.world.get(&"hud")
	if hud:
		(hud as CanvasLayer).visible = not on
	if player._body_model:
		player._body_model.visible = not on
	if is_instance_valid(loot):
		for l: Label3D in loot.find_children("*", "Label3D", true, false):
			l.visible = not on


func _zoom(v: float) -> void:
	player.zoom = v
	player.cam.fov = 80.0 - maxf(v, player.peer)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		# the press that opened this is not read again as an answer
		if Time.get_ticks_msec() - _opened_ms < 150:
			get_viewport().set_input_as_handled()
			return
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A, JOY_BUTTON_X:
				_choose(true)
			JOY_BUTTON_B, JOY_BUTTON_START:
				_choose(false)
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).physical_keycode:
		KEY_E, KEY_ENTER:
			_choose(true)
		KEY_Q, KEY_ESCAPE:
			_choose(false)
	get_viewport().set_input_as_handled()


func _choose(take: bool) -> void:
	if _closing:
		return
	_closing = true
	if _tween:
		_tween.kill()
	if take and is_instance_valid(loot):
		loot.take(player)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var tw := create_tween().set_ignore_time_scale(true).set_parallel()
	tw.tween_method(_zoom, player.zoom, 0.0, 0.2)
	tw.tween_property(_root, ^"modulate:a", 0.0, 0.18)
	# unpause late, so the E that closed this is not read again as a second pick-up
	tw.chain().tween_callback(func() -> void:
		get_tree().paused = false
		_clear_view(false)
		Clock.clear(&"compare", 0.2)
		open_now = false
		queue_free())


func _exit_tree() -> void:
	open_now = false


func _build() -> void:
	var def := Defs.item(loot.id)
	var cat := StringName(def.get("cat", &""))
	var slot := &"weapon" if loot.kind == &"weapon" else (&"offhand" if bool(def.get("off_hand", false)) else &"armour")
	var bare: StringName = &"fists" if slot == &"weapon" else &"rags"
	var held: ItemStack = player.pack.get_uid(player.equipped.get(slot, 0))
	var old_def: Dictionary = held.def() if held else Defs.item(bare)

	_root = Control.new()
	_root.theme = GameTheme.make()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.01, 0.03, 0.3)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)

	var view := Vector2(get_viewport().get_visible_rect().size)
	var mid := view.y * 0.5 - 30.0
	var found_at := Vector2(view.x * 0.5 + 400.0, mid)
	var held_at := Vector2(view.x * 0.5 - 430.0, mid + 26.0)

	var mine := _dial(held_at, 172.0, "YOU HOLD", Run.display_name(held) if held else String(old_def.get("name", bare)), GameTheme.PAPER)
	mine.notes = _features(old_def, held)
	var mark := &"weapon" if slot == &"weapon" else (&"shield" if slot == &"offhand" else &"armour")
	mine.icon_id = mark
	var theirs := _dial(found_at, 218.0, "FOUND", loot.title(), loot._rarity_colour().lightened(0.25))
	theirs.notes = _features(def, loot.stack)
	theirs.glow = loot._rarity_colour()
	theirs.icon_id = mark
	var short := int(def.get("str", 0)) - player.strength
	if short > 0:
		theirs.warning = "Too heavy for you: needs strength %d" % int(def.str)

	var found_stats := _stats(def, cat, loot.stack)
	var held_stats := _stats(old_def, StringName(old_def.get("cat", &"")), held)
	for i in found_stats.size():
		var row: Array = found_stats[i]
		var before := 0.0
		var had := false
		for o: Array in held_stats:
			if o[0] == row[0]:
				before = o[2]
				had = true
				var old_bead := _bead(held_at, 172.0, -40.0 + i * 40.0, 50.0, o[0], o[1], o[3])
				old_bead.verdict = 0
		var better := 0
		if had and not is_equal_approx(float(row[2]), before):
			better = 1 if float(row[2]) > before else -1
			if row[0] == "noise":
				better = -better
		var bead := _bead(found_at, 218.0, 221.0 - i * 41.0, 62.0, row[0], row[1], row[3])
		bead.verdict = better

	var take := DeathFlow.Medal.new()
	take.text = "TAKE"
	take.key = "%s / %s" % [Options.btn_short(&"use"), Options.btn_short(&"confirm")] if Options.using_controller() else "E"
	take.colour = Color("8a5c14")
	_place(take, found_at + Vector2(-58.0, 280.0), 62.0)
	take.pressed.connect(_choose.bind(true))
	var leave := DeathFlow.Medal.new()
	leave.text = "LEAVE"
	leave.key = Options.btn_short(&"back") if Options.using_controller() else "Q / Esc"
	leave.colour = Color("41364f")
	_place(leave, found_at + Vector2(82.0, 288.0), 50.0)
	leave.pressed.connect(_choose.bind(false))


func _place(c: Control, centre: Vector2, radius: float) -> void:
	c.size = Vector2.ONE * radius * 2.0
	c.pivot_offset = c.size * 0.5
	c.position = centre - c.size * 0.5
	_root.add_child(c)
	_pops.append(c)


func _dial(at: Vector2, radius: float, head: String, title: String, tint: Color) -> Dial:
	var d := Dial.new()
	d.head = head
	d.title = title
	d.tint = tint
	_place(d, at, radius)
	return d


## A small circle on a big one's rim, at `degrees` round it.
func _bead(of: Vector2, ring: float, degrees: float, radius: float, label: String, value: String, fill: float) -> Bead:
	var b := Bead.new()
	b.label = label
	b.value = value
	b.fill = fill
	_place(b, of + Vector2.from_angle(deg_to_rad(degrees)) * (ring + radius * 0.55), radius)
	return b


## [label, shown, number to compare by, how full its gauge is]
static func _stats(def: Dictionary, cat: StringName, st: ItemStack) -> Array:
	var plus := float(st.enchant) if st and st.known else 0.0
	match cat:
		&"weapon":
			var dmg := float(def.dmg) + plus * 1.2
			var rate := 1.0 / float(def.cd)
			return [["damage", "%.1f" % dmg, dmg, dmg / 12.0], ["speed", "%.1f" % rate, rate, rate / 4.0],
				["reach", "%.1f" % def.reach, float(def.reach), float(def.reach) / 5.0]]
		&"armour":
			var block := float(def.def) + plus * 0.5
			return [["blocks", "%.1f" % block, block, block / 5.0], ["noise", "%d" % int(def.noise), float(def.noise), float(def.noise) / 6.0],
				["walking", "%d%%" % roundi(float(def.speed) * 100.0), float(def.speed), float(def.speed)]]
	return []


## What makes this one more than its numbers, a line each.
static func _features(def: Dictionary, st: ItemStack) -> PackedStringArray:
	var out := PackedStringArray()
	var weapon := StringName(def.get("cat", &"")) == &"weapon"
	var id: StringName = st.id if st else &""
	if st and st.runic != &"":
		if st.runic_known:
			var rune: Dictionary = CharmData.runic_def(st.runic, weapon)
			out.append("%s: %s" % [String(rune.get("name", st.runic)).to_upper(), rune.get("note", "")])
		else:
			out.append("A rune is cut into it. Use it to learn what it does.")
	if st and st.enchant != 0:
		if st.known:
			out.append("%+d enchantment: %+.1f %s" % [st.enchant, st.enchant * (1.2 if weapon else 0.5), "damage" if weapon else "blocking"])
		elif st.runic == &"":
			out.append("It hums faintly. Something is in it.")
	if weapon:
		var over: Dictionary = WeaponsData.SLOT_OVERRIDES.get(id, {})
		if over.has(&"backstab"):
			out.append("Deadly from behind: x%.1f" % float(over[&"backstab"].dmg))
		if bool(def.get("sweep", false)):
			out.append("Sweeps everything in front")
		if float(def.get("smash", 0.0)) >= 1.5:
			out.append("Smashes barricades and crates")
	else:
		if bool(def.get("metal", false)):
			out.append("Metal: lightning finds it")
		if def.has("guard"):
			out.append("Stops %d%% of a blow while raised" % roundi(float(def.guard) * 100.0))
	if String(def.get("note", "")) != "" and def.get("note") != "Nothing.":
		out.append(String(def.note))
	return out


## A big round plate: brass rim with notches, a heading, the name and its special lines.
class Dial extends Control:
	var head := ""
	var icon_id := &"weapon"
	var title := ""
	var tint := Color.WHITE
	var glow := Color(0, 0, 0, 0)
	var notes := PackedStringArray()
	var warning := ""
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta / maxf(Engine.time_scale, 0.02)
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5 - 6.0
		draw_circle(c + Vector2(6, 10), r, Color(0, 0, 0, 0.45), true, -1.0, true)
		if glow.a > 0.0:
			for i in 4:
				draw_circle(c, r + 6.0 + i * 5.0, Color(glow, 0.07 + 0.02 * sin(_t * 3.0)), true, -1.0, true)
		draw_circle(c, r, Color("0e0b12", 0.94), true, -1.0, true)
		draw_arc(c, r, 0, TAU, 96, MapArt.BRASS, 4.0, true)
		draw_arc(c, r - 9.0, 0, TAU, 96, Color(MapArt.BRASS, 0.4), 1.5, true)
		for i in 60:
			var dir := Vector2.from_angle(TAU * i / 60.0 + _t * 0.06)
			draw_line(c + dir * (r - 9.0), c + dir * (r - (16.0 if i % 5 == 0 else 13.0)), Color(MapArt.BRASS, 0.55), 1.5, true)
		var y := c.y - r * 0.56
		_line(GameTheme.TITLE, head, y, int(r * 0.11), Color("c8a868"), r * 1.1)
		y += r * 0.2
		for part in _wrap(GameTheme.TITLE, title, int(r * 0.17), r * 1.4):
			_line(GameTheme.TITLE, part, y, int(r * 0.17), tint, r * 1.5)
			y += r * 0.165
		draw_line(Vector2(c.x - r * 0.4, y - r * 0.08), Vector2(c.x + r * 0.4, y - r * 0.08), Color(MapArt.BRASS, 0.5), 1.5, true)
		y += r * 0.04
		var fs := maxi(14, int(r * 0.072))
		for note in notes:
			# the circle narrows toward the bottom: each line takes what width there is
			var off := absf(y - c.y) / r
			var wide := r * 2.0 * sqrt(maxf(0.1, 1.0 - off * off)) - r * 0.36
			var strong := note.begins_with("+") or note.begins_with("OF ") or note.begins_with("A rune") or note.begins_with("It hums")
			for part in _wrap(GameTheme.body(700), note, fs, wide):
				if y > c.y + r * 0.66:
					break
				_line(GameTheme.body(700), part, y, fs, Color("8fd8ff") if strong else Color("e8dcc0", 0.85), wide)
				y += fs * 1.25
			y += fs * 0.3
		# the kind of thing it is, stamped faintly in whatever room is left below
		var room := c.y + r * 0.72 - y
		if room > r * 0.3:
			var s := minf(r * 0.55, room * 0.85)
			draw_texture_rect(GameTheme.icon(icon_id), Rect2(Vector2(c.x - s * 0.5, y + (room - s) * 0.5), Vector2(s, s)), false, Color(MapArt.BRASS, 0.28))
		if warning != "":
			_line(GameTheme.body(800), warning, c.y + r * 0.78, fs, Color("ff6a55"), r * 1.2)

	func _wrap(font: Font, text: String, fs: int, wide: float) -> PackedStringArray:
		var out := PackedStringArray()
		var line := ""
		for word in text.split(" "):
			var trial := word if line == "" else line + " " + word
			if line != "" and font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > wide:
				out.append(line)
				line = word
			else:
				line = trial
		if line != "":
			out.append(line)
		return out

	func _line(font: Font, text: String, y: float, fs: int, col: Color, wide: float) -> void:
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		while width > wide and fs > 12:
			fs -= 1
			width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2((size.x - width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## One number in its own circle, with a gauge round it: green when the find is better.
class Bead extends Control:
	var label := ""
	var value := ""
	var fill := 0.0
	var verdict := 0

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5 - 4.0
		var col := Color("7ee06a") if verdict > 0 else (Color("ff6a55") if verdict < 0 else Color("e8c878"))
		draw_circle(c + Vector2(3, 6), r, Color(0, 0, 0, 0.45), true, -1.0, true)
		draw_circle(c, r, Color("17121d", 0.97), true, -1.0, true)
		draw_arc(c, r - 3.0, PI * 0.75, PI * 2.25, 40, Color(1, 1, 1, 0.13), 6.0, true)
		draw_arc(c, r - 3.0, PI * 0.75, PI * 0.75 + PI * 1.5 * clampf(fill, 0.04, 1.0), 40, col, 6.0, true)
		var fs := int(r * 0.62)
		var width := GameTheme.TITLE.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(GameTheme.TITLE, Vector2(c.x - width * 0.5, c.y + fs * 0.3), value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col if verdict != 0 else Color("fff1d6"))
		draw_string(GameTheme.body(800), Vector2(0, c.y + r * 0.66), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, int(r * 0.24), Color("fff1d6", 0.7))
		if verdict != 0:
			var tip := Vector2(c.x, c.y - r * (0.64 if verdict > 0 else 0.4))
			var h := r * 0.2 * (1.0 if verdict > 0 else -1.0)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-r * 0.15, h), tip + Vector2(r * 0.15, h)]), col)
