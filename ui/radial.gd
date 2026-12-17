class_name RadialMenu
extends Control
## The wheel (docs/plan/02 §6), as the content of a round spell circle. Hold Tab, push the
## mouse toward a thing, let go. The outer ring is the eight kinds; the inner ring is what you
## have of the kind pointed at; the middle says what it is.
##
## The mouse stays captured (a browser will not let it be moved back to the middle): its
## movement steers a pointer of our own, which the tests can set directly.

signal wants_close

const OUTER := [
	["Pack (I)", &"pack", &"pack"], ["Skills (K)", &"skills", &"eye"], ["Drink", &"potions", &"potion"],
	["Food", &"food", &"food"], ["Actions", &"actions", &"eye"], ["Read", &"scrolls", &"scroll"],
	["Wands", &"wands", &"wand"], ["Charms", &"charms", &"charm"], ["Throw", &"throw", &"throwable"],
]
const DEAD := 72.0          ## the middle: nothing chosen
const BORDER := 328.0       ## switch outer categories cleanly outside this radius; stay locked inside
const R_IN := 342.0
const R_OUT := 492.0
const R_ITEM := 262.0

var player: Player
var pointer := Vector2.ZERO  ## from the middle, in content pixels
var segment := -1            ## kind whose things are in the inner ring
var item := -1               ## thing pointed at in the inner ring
var _entries: Array = []     ## the inner ring: {name, icon, color, count, note, uid, use, call}
var _lift := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
var _card: VBoxContainer
var _card_icon: TextureRect
var _card_name: Label
var _card_note: Label
var _on_outer := false
var _opened_ms := 0


func _init(the_player: Player) -> void:
	player = the_player


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = VBoxContainer.new()
	_card.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.position = Vector2(500 - 180, 500 - 130)
	_card.size = Vector2(360, 260)
	_card.custom_minimum_size = Vector2(360, 260)
	add_child(_card)
	_card_icon = TextureRect.new()
	_card_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_card_icon.custom_minimum_size = Vector2(128, 112)
	_card_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_icon)
	_card_name = GameTheme.label("", &"Title40", true)
	_card_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_card_name)
	_card_note = GameTheme.label("", &"Body24", true)
	_card_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_card_note)
	set_process(false)


func opened() -> void:
	pointer = Vector2.ZERO
	segment = -1
	item = -1
	_entries = entries_of(&"actions") if (player.has_method(&"is_polymorphed") and player.is_polymorphed()) else []
	_on_outer = false
	_opened_ms = Time.get_ticks_msec()
	_lift.fill(0.0)
	set_process(true)
	_say()
	queue_redraw()


## The things of one kind, as the inner ring shows them.
func entries_of(kind: StringName) -> Array:
	var out := []
	if player.has_method(&"is_polymorphed") and player.is_polymorphed():
		var abs_list: Array = player.poly_abilities()
		for i in abs_list.size():
			var ab: Dictionary = abs_list[i]
			out.append({"name": String(ab.name), "icon": ab.get("icon", &"eye"), "color": ab.get("color", GameTheme.ARCANE),
				"count": 0, "note": String(ab.get("note", "")), "call": Callable(player, &"use_poly_ability").bind(i)})
		out.append({"name": "Revert Form", "icon": &"unknown", "color": GameTheme.PAPER, "count": 0,
			"note": "Shift back into your human body (%.0fs left)." % maxf(0.0, player._poly_t), "call": Callable(player, &"end_polymorph")})
		return out
	match kind:
		&"pack":
			out.append({"name": "Open Pack (I)", "icon": &"pack", "color": GameTheme.RUNE, "count": 0,
				"note": "Look through everything in your pack.", "call": player.open_pack})
		&"skills":
			if player.xp_sys:
				for sid: StringName in player.xp_sys.ranks:
					if int(player.xp_sys.ranks[sid]) > 0 and SkillData.is_active(sid):
						out.append(_skill_entry(sid, -1))
		&"quick0", &"quick1":
			var slot := 0 if kind == &"quick0" else 1
			var id := player.quick[slot]
			if id != &"" and SkillData.ALL.has(id):
				out.append(_skill_entry(id, slot))
			else:
				var s := player.pack.find(id) if id != &"" else null
				if s and player.primary_use(s) != &"":
					out.append(_entry(s, player.primary_use(s)))
		&"potions", &"scrolls":
			# everything you can drink, and everything you can read
			var verb: StringName = &"drink" if kind == &"potions" else &"read"
			for s in player.pack.stacks:
				if player.primary_use(s) == verb:
					out.append(_entry(s, verb))
		&"wands", &"food", &"charms":
			var cats: Array = {&"wands": [&"wand"], &"food": [&"food", &"seed"], &"charms": [&"charm"]}[kind]
			for s in player.pack.stacks:
				if s.def().cat in cats and player.primary_use(s) != &"":
					var e := _entry(s, player.primary_use(s))
					if kind == &"charms":
						var cd_left := int(Run.charm_cooldowns.get(s.id, 0))
						e["note"] = ("Cooldown: %d floor%s left." % [cd_left, "" if cd_left == 1 else "s"]) if cd_left > 0 else String(e.get("note", ""))
						e["use"] = &"use"
					out.append(e)
		&"throw":
			for s in player.pack.stacks:
				if player.can_do(s, &"throw"):
					out.append(_entry(s, &"throw"))
		&"actions":
			if player.xp_sys:
				for sid: StringName in player.xp_sys.ranks:
					if int(player.xp_sys.ranks[sid]) > 0 and SkillData.is_active(sid):
						out.append(_skill_entry(sid, -1))
			out.append({"name": "Explore (X)", "icon": &"eye", "color": GameTheme.TORCH, "count": 0,
				"note": "Walk until you see a monster or an item.", "call": Callable(player, &"toggle_explore")})
			out.append({"name": "Shout", "icon": &"warchief", "color": GameTheme.RUNE, "count": 0,
				"note": "Bring them all to you.", "call": player.shout})
			if player.off_hand:
				out.append({"name": "Throw what you hold", "icon": &"torch", "color": GameTheme.TORCH, "count": 0,
					"note": "Off hand, with force.", "call": player.throw_off_hand})
			out.append({"name": "The pack", "icon": &"pack", "color": GameTheme.RUNE, "count": 0,
				"note": "Look through everything.", "call": player.open_pack})
			if player.has_method(&"open_skills"):
				out.append({"name": "Memories (K)", "icon": &"eye", "color": GameTheme.ARCANE, "count": 0,
					"note": "Open the Knight's Memory.", "call": Callable(player, &"open_skills")})
	return out.slice(0, 8)


func _entry(s: ItemStack, use: StringName) -> Dictionary:
	var def := s.def()
	var note: String = def.get("note", "") if Run.is_known(s.id) else "Unidentified."
	return {"id": s.id, "name": Run.display_name(s), "icon": ItemSlot.icon_for(s.id), "color": def.get("color", GameTheme.RUNE),
		"count": s.count, "note": note, "uid": s.uid, "use": use}


func _skill_entry(id: StringName, slot: int) -> Dictionary:
	var sdef: Dictionary = SkillData.ALL[id]
	var branch: StringName = sdef.get("branch", &"")
	var col: Color = SkillData.BRANCH_INFO.get(branch, {}).get("color", GameTheme.ARCANE)
	var act: Dictionary = sdef.get("active", {})
	var cb: Callable = Callable(player, &"use_skill").bind(id) if player.has_method(&"use_skill") else player.use_quick.bind(slot)
	return {"id": id, "name": String(sdef.get("name", String(id).capitalize())), "icon": ItemSlot.icon_for(id), "color": col,
		"count": 0, "note": String(act.get("note", sdef.get("desc", ""))), "call": cb}


static func angle_of(i: int, of: int) -> float:
	return -PI / 2 + TAU * i / maxi(of, 1)


static func _sector(direction: Vector2, of: int) -> int:
	return posmod(roundi((direction.angle() + PI / 2) / (TAU / of)), of)


## Points somewhere: from the middle, in content pixels.
func point(at: Vector2) -> void:
	pointer = at.limit_length(R_OUT)
	var far := pointer.length()
	var was_segment := segment
	var was_item := item
	_on_outer = far >= BORDER
	# Hysteresis lock: stay inside the active segment's inner ring until you push past BORDER (or had none yet)
	if _on_outer or (segment < 0 and far >= DEAD):
		segment = _sector(pointer, OUTER.size())
		if segment != was_segment:
			_entries = entries_of(OUTER[segment][1])
		item = -1
	elif far >= DEAD and not _entries.is_empty():
		item = _sector(pointer, _entries.size())
	else:
		item = -1
	if segment != was_segment or item != was_item:
		if segment >= 0:
			Options.ui_tick(-10.0, 1.5)
		_say()
	queue_redraw()


## The next (or last) kind on the outer ring.
func step_kind(by: int) -> void:
	var n := OUTER.size()
	var to := posmod((segment if segment >= 0 else (-1 if by > 0 else 0)) + by, n)
	point(Vector2.from_angle(angle_of(to, n)) * (R_OUT - 32.0))


## The next (or last) thing of the kind chosen; with no kind yet, the first kind.
func step_thing(by: int) -> void:
	if segment < 0:
		step_kind(1)
	if _entries.is_empty():
		return
	var n := _entries.size()
	var to := posmod((item if item >= 0 else (-1 if by > 0 else 0)) + by, n)
	point(Vector2.from_angle(angle_of(to, n)) * R_ITEM)


## What letting go now would use: the thing pointed at, or the only thing of a quick key.
func chosen() -> Dictionary:
	if item >= 0 and item < _entries.size():
		return _entries[item]
	if _on_outer and segment >= 0 and OUTER[segment][1] in [&"pack", &"skills"] and not _entries.is_empty():
		return _entries[0]
	if _on_outer and segment >= 0 and (OUTER[segment][1] as StringName).begins_with("quick") and not _entries.is_empty():
		return _entries[0]
	return {}


func _say() -> void:
	var e := chosen()
	if e.is_empty() and segment >= 0:
		_card_icon.texture = GameTheme.icon(OUTER[segment][2])
		_card_icon.modulate = GameTheme.RUNE
		_card_name.text = OUTER[segment][0]
		_card_note.text = "nothing of that" if _entries.is_empty() else ("right stick: point at one  ·  [%s] use" % Options.btn_short(&"confirm") if Options.using_controller() else "move in to choose")
	elif e.is_empty():
		_card_icon.texture = null
		_card_name.text = ""
		_card_note.text = "left stick: point at a kind\nright stick: point at a thing  ·  [%s] use" % Options.btn_short(&"confirm") if Options.using_controller() else "move the mouse, then let go"
	else:
		_card_icon.texture = GameTheme.icon(e.icon)
		_card_icon.modulate = e.color
		_card_name.text = e.name
		_card_note.text = e.note
		if e.has("id") and StringName(e.id) != &"":
			var on := player.quick.find(StringName(e.id))
			if Options.using_controller():
				_card_note.text = "%s\n%s" % [e.note, ("On D-Pad %s · [%s] Use" % [["Up", "Right", "Down", "Left"][on], Options.btn_short(&"confirm")]) if on >= 0 else ("[%s] Use · [D-Pad] put it on a slot" % Options.btn_short(&"confirm"))]
			else:
				_card_note.text = "%s\n%s" % [e.note, "On key %d. Press 1-4 to move it." % (on + 1) if on >= 0 else "Press 1-4 to put it on a key."]


## Does the chosen thing and closes. With nothing chosen it just closes.
func release() -> void:
	var e := chosen()
	if e.is_empty() and segment >= 0:
		var seg_id: StringName = OUTER[segment][1]
		if seg_id == &"pack":
			wants_close.emit()
			player.open_pack.call_deferred()
			return
		elif seg_id == &"skills" and player.has_method(&"open_skills"):
			wants_close.emit()
			Callable(player, &"open_skills").call_deferred()
			return
	wants_close.emit()
	if e.is_empty():
		return
	if e.has("call"):
		(e.call as Callable).call_deferred()
	else:
		player.use_stack(e.uid, e.use)


## SpellCircle gives every event here first. True: dealt with.
## Steers its own highlight with the sticks: the circle's shared walking is not wanted here.
func own_pad() -> void:
	pass


func raw_input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		point(pointer + (event as InputEventMouseMotion).relative * 1.6)
		return true
	if event is InputEventMouseButton and event.pressed:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				release()
			MOUSE_BUTTON_RIGHT:
				wants_close.emit()
		return true
	if event is InputEventJoypadButton:
		var jb := (event as InputEventJoypadButton).button_index
		if not event.pressed:
			# opened by holding L1 / LB: letting go over a thing uses it, as letting go of Tab does
			if jb == JOY_BUTTON_LEFT_SHOULDER and Time.get_ticks_msec() - _opened_ms >= 120 and item >= 0:
				release()
			return true
		match jb:
			JOY_BUTTON_A:
				release()
			JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_LEFT_SHOULDER:
				wants_close.emit()
			JOY_BUTTON_RIGHT_SHOULDER:
				var next_s := posmod((segment if segment >= 0 else -1) + 1, OUTER.size())
				point(Vector2.from_angle(angle_of(next_s, OUTER.size())) * (R_OUT - 32.0))
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT:
				# the D-Pad is the quick slots in play, so here it puts the thing on that slot
				var slot := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT].find(jb)
				var cur := chosen()
				if cur.has("id") and StringName(cur.id) != &"":
					player.bind_quick(slot, StringName(cur.id))
					Sfx.play(&"ui_pick", -4.0, 1.35)
					_say()
					queue_redraw()
		return true
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.physical_keycode == KEY_TAB:
			if not k.pressed:
				var held_ms := Time.get_ticks_msec() - _opened_ms
				if held_ms >= 240 or segment >= 0:
					release()
				return true
			elif not k.echo and Time.get_ticks_msec() - _opened_ms >= 140:
				release()
				return true
		if k.physical_keycode == KEY_ESCAPE and k.pressed:
			wants_close.emit()
			return true
		if k.pressed and not k.echo and ((k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_4) or (k.physical_keycode >= KEY_KP_1 and k.physical_keycode <= KEY_KP_4)):
			var slot := (k.physical_keycode - KEY_1) if k.physical_keycode <= KEY_4 else (k.physical_keycode - KEY_KP_1)
			var cur := chosen()
			if cur.has("id") and StringName(cur.id) != &"":
				player.bind_quick(slot, StringName(cur.id))
				Sfx.play(&"ui_pick", -4.0, 1.35)
				_card_note.text = "Now on key %d. Let go to use it." % (slot + 1)
				queue_redraw()
				return true
		# walking keys go on to the world
		return k.physical_keycode == KEY_TAB
	return false


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	var jid := Options.active_pad()
	if jid >= 0:
		# both sticks point straight at what you want, like the mouse does: the left stick at a kind
		# on the outer ring (any of the nine, from any side), the right stick at a thing of that
		# kind on the inner ring. Letting go of a stick keeps what it last pointed at.
		var ls := Options.stick(jid, false, 0.6)
		if ls != Vector2.ZERO:
			var want_s := _sector(ls, OUTER.size())
			if want_s != segment:
				point(Vector2.from_angle(angle_of(want_s, OUTER.size())) * (R_OUT - 32.0))
		var rs := Options.stick(jid, true, 0.6)
		if rs != Vector2.ZERO:
			if segment < 0:
				point(Vector2.from_angle(angle_of(_sector(rs, OUTER.size()), OUTER.size())) * (R_OUT - 32.0))
			elif not _entries.is_empty():
				var want_i := _sector(rs, _entries.size())
				if want_i != item:
					point(Vector2.from_angle(angle_of(want_i, _entries.size())) * R_ITEM)
	var moving := false
	for i in OUTER.size():
		var want := 1.0 if i == segment else 0.0
		if not is_equal_approx(_lift[i], want):
			_lift[i] = move_toward(_lift[i], want, real * 10.0)
			moving = true
	if moving:
		queue_redraw()
	if not is_visible_in_tree():
		set_process(false)


func _draw() -> void:
	var c := Vector2(500, 500)
	var font := GameTheme.TITLE
	var step := TAU / OUTER.size()
	for i in OUTER.size():
		var a := angle_of(i, OUTER.size())
		var lift := _lift[i]
		var have := not entries_of(OUTER[i][1]).is_empty()
		var poly := PackedVector2Array()
		for k in 17:
			poly.append(c + Vector2.from_angle(a - step * 0.47 + step * 0.94 * k / 16.0) * (R_IN + lift * 6.0))
		for k in 17:
			poly.append(c + Vector2.from_angle(a + step * 0.47 - step * 0.94 * k / 16.0) * (R_OUT - 6.0 + lift * 6.0))
		draw_colored_polygon(poly, Color(GameTheme.TORCH, 0.3 * lift) if lift > 0.0 else Color(1, 1, 1, 0.04))
		poly.append(poly[0])
		draw_polyline(poly, Color(GameTheme.TORCH if i == segment else GameTheme.RUNE, 0.9 if have else 0.2), 3.0, true)
		var mid := c + Vector2.from_angle(a) * ((R_IN + R_OUT) * 0.5 + lift * 6.0)
		var ink := Color(GameTheme.TORCH if i == segment else GameTheme.RUNE, 1.0 if have else 0.25)
		var big := 62.0 * (1.0 + 0.15 * lift)
		var icon_id: StringName = OUTER[i][2]
		var label: String = OUTER[i][0]
		if (OUTER[i][1] as StringName).begins_with("quick"):
			var id := player.quick[0 if OUTER[i][1] == &"quick0" else 1]
			if id != &"":
				icon_id = ItemSlot.icon_for(id)
				if SkillData.ALL.has(id):
					label = String(SkillData.ALL[id].get("name", String(id).capitalize()))
				else:
					var qstack := player.pack.find(id)
					if qstack:
						label = Run.display_name(qstack)
					elif not Run.is_known(id):
						label = String(Run.appearance.get(id, Defs.item(id).get("name", String(id))))
					else:
						label = String(Defs.item(id).get("name", String(id).capitalize()))
		draw_texture_rect(GameTheme.icon(icon_id), Rect2(mid - Vector2(big, big) * 0.5 - Vector2(0, 14), Vector2(big, big)), false, ink)
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		draw_string(font, mid + Vector2(-w * 0.5, big * 0.5 + 16), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, ink)

	# Clear separation ring between inner picks and outer categories
	draw_arc(c, BORDER, 0, TAU, 64, Color(GameTheme.RUNE, 0.22), 2.0, true)
	for i in _entries.size():
		var e: Dictionary = _entries[i]
		var at := c + Vector2.from_angle(angle_of(i, _entries.size())) * R_ITEM
		var key_on := player.quick.find(StringName(e.get("id", &""))) if StringName(e.get("id", &"")) != &"" else -1
		var hot := i == item
		var r := 64.0 if hot else 54.0
		draw_circle(at, r, Color(GameTheme.TORCH, 0.35) if hot else Color(1, 1, 1, 0.08))
		draw_arc(at, r, 0, TAU, 36, GameTheme.TORCH if hot else Color(GameTheme.RUNE, 0.7), 4.0, true)
		var s := r * 1.35
		draw_texture_rect(GameTheme.icon(e.icon), Rect2(at - Vector2(s, s) * 0.5, Vector2(s, s)), false, e.color)
		if int(e.count) > 1:
			var f := GameTheme.body(800)
			draw_string_outline(f, at + Vector2(r * 0.28, r * 0.72), "x%d" % e.count, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 8, Color.BLACK)
			draw_string(f, at + Vector2(r * 0.28, r * 0.72), "x%d" % e.count, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, GameTheme.RUNE)
		if key_on >= 0:
			var badge := at + Vector2(-44.0, -44.0)
			draw_circle(badge, 19.0, GameTheme.INK, true, -1.0, true)
			draw_arc(badge, 19.0, 0, TAU, 24, GameTheme.TORCH, 3.0, true)
			draw_string(GameTheme.TITLE, badge + Vector2(-19.0, 10.0), str(key_on + 1), HORIZONTAL_ALIGNMENT_CENTER, 38.0, 28, GameTheme.PAPER)
		if e.has("id"):
			var qidx := player.quick.find(e.id)
			if qidx >= 0:
				var f2 := GameTheme.body(800)
				var badge := at + Vector2(-r * 0.62, -r * 0.62)
				draw_circle(badge, 16.0, GameTheme.INK)
				draw_circle(badge, 13.0, GameTheme.TORCH)
				draw_string(f2, badge + Vector2(-6.0, 8.0), str(qidx + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, GameTheme.INK)

	if pointer.length() > 8.0:
		draw_circle(c + pointer, 9.0, GameTheme.TORCH)
		draw_arc(c + pointer, 9.0, 0, TAU, 20, Color.BLACK, 2.0, true)
