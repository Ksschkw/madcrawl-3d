class_name ItemSlot
extends Button
signal right_clicked
## another slot's stack was dragged onto this one
signal dropped_on(uid: int)

## One inventory cell (docs/plan/02 §2): icon, count bottom right, enchant top left, equipped
## tick top right, a rim in the rarity's colour and a "?" stamp on what you have not
## identified. Drawn by hand so it is the same in the pack, the quick bar and the wheel.

const SIZE := 88.0
const GLYPH := 20
const GLYPH_OUTLINE := 4

var stack: ItemStack
var skill_id: StringName = &""
var equipped := false
var selected := false:
	set(v):
		selected = v
		queue_redraw()
## shown faintly when the slot is empty
var hint_icon: StringName = &""


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	focus_mode = Control.FOCUS_ALL
	flat = true
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	mouse_entered.connect(_grow.bind(1.08))
	mouse_exited.connect(_grow.bind(1.0))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func show_stack(s: ItemStack, is_equipped := false) -> void:
	skill_id = &""
	stack = s
	equipped = is_equipped
	queue_redraw()


func show_skill(id: StringName) -> void:
	stack = null
	equipped = false
	skill_id = id
	queue_redraw()


static func icon_for(id: StringName) -> StringName:
	if SkillData.ALL.has(id):
		var sdef: Dictionary = SkillData.ALL[id]
		var act: Dictionary = sdef.get("active", {})
		return StringName(act.get("icon", sdef.get("icon", &"weapon")))
	match StringName(Defs.item(id).get("cat", &"")):
		&"weapon": return &"weapon"
		&"armour": return &"armour"
		&"potion": return &"potion"
		&"scroll": return &"scroll"
		&"throwable": return &"throwable"
		&"wand": return &"wand"
		&"charm": return &"charm"
		&"food": return &"food"
		&"seed": return &"seed"
	return &"unknown"


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		right_clicked.emit()
		accept_event()


func _get_drag_data(_at: Vector2) -> Variant:
	if stack == null:
		return null
	var pic := TextureRect.new()
	pic.texture = GameTheme.icon(icon_for(stack.id))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = Vector2(48, 48)
	pic.modulate = stack.def().get("color", GameTheme.RUNE)
	set_drag_preview(pic)
	return {"uid": stack.uid}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("uid") and dropped_on.get_connections().size() > 0


func _drop_data(_at: Vector2, data: Variant) -> void:
	dropped_on.emit(data.uid)


func _grow(to: float) -> void:
	create_tween().set_ignore_time_scale(true).tween_property(self, ^"offset_transform_scale", Vector2.ONE * to, 0.1)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var ink := get_theme_color(&"font_color", &"Label")
	var rim := Color(ink, 0.35)
	if stack:
		rim = Items.RARITY_COLOR[int(stack.def().get("rarity", 0))]
	elif skill_id != &"" and SkillData.ALL.has(skill_id):
		var branch: StringName = SkillData.ALL[skill_id].get("branch", &"")
		rim = SkillData.BRANCH_INFO.get(branch, {}).get("color", GameTheme.ARCANE)
	r = Rect2(Vector2(2, 2), size - Vector2(4, 4))
	var k := 10.0
	var poly := PackedVector2Array([
		Vector2(r.position.x + k, r.position.y),
		Vector2(r.end.x - 6.0, r.position.y),
		Vector2(r.end.x, r.position.y + 6.0),
		Vector2(r.end.x, r.end.y - k),
		Vector2(r.end.x - k, r.end.y),
		Vector2(r.position.x + 6.0, r.end.y),
		Vector2(r.position.x, r.end.y - 6.0),
		Vector2(r.position.x, r.position.y + k),
	])
	var sh := PackedVector2Array()
	sh.resize(poly.size())
	for pi in poly.size():
		sh[pi] = poly[pi] + Vector2(3, 3)
	draw_colored_polygon(sh, Color(GameTheme.INK, 0.48))
	draw_colored_polygon(poly, Color(ink, 0.1))
	var hot := selected or has_focus() or is_hovered()
	if hot:
		draw_colored_polygon(poly, Color(GameTheme.TORCH, 0.3))
	var closed := poly.duplicate()
	closed.append(closed[0])
	draw_polyline(closed, GameTheme.TORCH if hot else rim, 3.0, true)
	if stack:
		var qidx := Run.quick.find(stack.id)
		if qidx >= 0:
			var qat := Vector2(size.x * 0.5, 12.0)
			draw_circle(qat, 11.0, GameTheme.INK)
			draw_circle(qat, 9.0, GameTheme.TORCH)
			draw_string(GameTheme.body(800), qat + Vector2(-5.0, 5.5), str(qidx + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GameTheme.INK)
	if stack == null:
		if skill_id != &"" and SkillData.ALL.has(skill_id):
			draw_texture_rect(GameTheme.icon(icon_for(skill_id)), r.grow(-12), false, rim)
			_text(GameTheme.body(800), "SK", Vector2(6, 18), HORIZONTAL_ALIGNMENT_LEFT, rim)
		elif hint_icon != &"":
			draw_texture_rect(GameTheme.icon(hint_icon), r.grow(-18), false, Color(ink, 0.18))
		return
	var tint: Color = stack.def().get("color", ink)
	draw_texture_rect(GameTheme.icon(icon_for(stack.id)), r.grow(-12), false, tint)
	var font := GameTheme.body(800)
	var cat: StringName = StringName(stack.def().get("cat", &""))
	if cat == &"wand":
		_text(font, "%d" % stack.charges, Vector2(size.x - 6, size.y - 7), HORIZONTAL_ALIGNMENT_RIGHT, GameTheme.ARCANE)
	elif stack.count > 1:
		_text(font, "x%d" % stack.count, Vector2(size.x - 6, size.y - 7), HORIZONTAL_ALIGNMENT_RIGHT, ink)
	if stack.known and stack.enchant != 0:
		_text(font, "%+d" % stack.enchant, Vector2(6, 18), HORIZONTAL_ALIGNMENT_LEFT,
			GameTheme.ARCANE if stack.enchant > 0 else GameTheme.BLOOD)
	var unknown_kind := (cat in [&"potion", &"scroll", &"wand", &"charm"]) and not Run.is_known(stack.id)
	var unknown_gear := (cat in [&"weapon", &"armour"]) and not stack.known and (stack.enchant != 0 or stack.runic != &"" or stack.affix != &"")
	if unknown_kind or unknown_gear:
		_text(font, "?", Vector2(6, size.y - 7), HORIZONTAL_ALIGNMENT_LEFT, GameTheme.TORCH)
	if equipped:
		var at := Vector2(size.x - 18, 8)
		draw_polyline(PackedVector2Array([at, at + Vector2(4, 6), at + Vector2(12, -3)]), GameTheme.TORCH, 3.5)


## Text with a rim in the panel's own colour, so it reads over the icon.
func _text(font: Font, s: String, at: Vector2, align: HorizontalAlignment, color: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, GLYPH).x
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x -= w
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, GLYPH, GLYPH_OUTLINE, color.inverted())
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, GLYPH, color)
