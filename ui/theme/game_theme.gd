class_name GameTheme
## The two looks of the UI (docs/plan/02 §1). PAPER: flat comic panels on the screen. SPELL:
## rune-light on a black disc, conjured in the world. One Theme each, built in code.
## Sizes are for 1080p; project stretch scales them with the window's height.

const PAPER := Color("efe6cf")
const PAPER_SHADE := Color("d9cba6")
const INK := Color("141010")
const TORCH := Color("ffb648")
const BLOOD := Color("d23a2b")
const ARCANE := Color("5ab8ff")
const BILE := Color("8fc23c")
const NIGHT := Color(0.051, 0.043, 0.063, 0.85)
const DISC := Color(0.043, 0.039, 0.051, 0.88)
const RUNE := Color("fff1d6")
## ink on paper cannot carry bright green and red: darker shades for compared numbers
const BETTER := Color("2f6b24")
const WORSE := Color("9c2418")

const TITLE := preload("res://assets/fonts/Bangers-Regular.ttf")
const NUNITO := preload("res://assets/fonts/Nunito.ttf")
const LORE := preload("res://assets/fonts/Alegreya-Italic.ttf")

static var _paper: Theme
static var _spell: Theme
static var _weights := {}
static var _icons := {}


## Kept for good: something drawn in _draw() holds no reference of its own, so an icon
## loaded there would be freed before the frame and show as a solid square.
static func icon(id: StringName) -> Texture2D:
	if not _icons.has(id):
		var path := "res://assets/icons/%s.svg" % id
		if not ResourceLoader.exists(path):
			path = "res://assets/icons/unknown.svg"
		_icons[id] = load(path)
	return _icons[id]


## Nunito at one weight (it is a variable font).
static func body(weight := 600) -> Font:
	if not _weights.has(weight):
		var f := FontVariation.new()
		f.base_font = NUNITO
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_weights[weight] = f
	return _weights[weight]


static func make() -> Theme:
	if _paper == null:
		_paper = _build(INK, PAPER, _box(PAPER, INK, 4, true), _box(PAPER_SHADE, INK, 3, false))
	return _paper


static func spell() -> Theme:
	if _spell == null:
		_spell = _build(RUNE, DISC, _box(DISC, Color(RUNE, 0.65), 2, false), _box(Color(0.1, 0.085, 0.1, 0.9), Color(RUNE, 0.35), 2, false))
	return _spell


static func _box(fill: Color, edge: Color, border: int, drop: bool) -> StyleBox:
	const S := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pad := 4 if drop else 0
	var bw := maxi(border, 2)
	var bnd := S - pad
	var cham := PackedVector2Array([
		Vector2(10, 0), Vector2(bnd - 8, 0), Vector2(bnd - 1, 7), Vector2(bnd - 1, bnd - 11),
		Vector2(bnd - 11, bnd - 1), Vector2(7, bnd - 1), Vector2(0, bnd - 8), Vector2(0, 10),
	])
	for y in S:
		for x in S:
			var p := Vector2(x, y)
			var inside_main := _in_oct(p, 0, 0, bnd - 1, bnd - 1, 9, 7, 10, 7)
			if inside_main >= 0.0:
				if inside_main < float(bw):
					img.set_pixel(x, y, edge)
				elif inside_main < float(bw + 2):
					img.set_pixel(x, y, fill.darkened(0.14) if fill.a > 0.01 else Color(edge, 0.25))
				else:
					img.set_pixel(x, y, fill)
			elif drop:
				var inside_sh := _in_oct(p - Vector2(3.5, 3.5), 0, 0, bnd - 1, bnd - 1, 9, 7, 10, 7)
				if inside_sh >= 0.0:
					img.set_pixel(x, y, Color(INK, 0.58))
	var _unused := cham
	var tex := ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.set_texture_margin_all(14.0)
	sb.set_content_margin_all(14.0)
	return sb


static func _in_oct(p: Vector2, x0: float, y0: float, x1: float, y1: float, ctl: float, ctr: float, cbr: float, cbl: float) -> float:
	if p.x < x0 or p.x > x1 or p.y < y0 or p.y > y1:
		return -1.0
	var d := minf(minf(p.x - x0, x1 - p.x), minf(p.y - y0, y1 - p.y))
	var d_tl := ((p.x - x0) + (p.y - y0) - ctl) * 0.7071
	var d_tr := ((x1 - p.x) + (p.y - y0) - ctr) * 0.7071
	var d_br := ((x1 - p.x) + (y1 - p.y) - cbr) * 0.7071
	var d_bl := ((p.x - x0) + (y1 - p.y) - cbl) * 0.7071
	return minf(d, minf(minf(d_tl, d_tr), minf(d_br, d_bl)))


static func _build(text: Color, back: Color, panel: StyleBox, inner: StyleBox) -> Theme:
	var t := Theme.new()
	t.default_font = body()
	t.default_font_size = 22
	t.set_color(&"font_color", &"Label", text)
	t.set_stylebox(&"panel", &"PanelContainer", panel)
	t.set_stylebox(&"panel", &"Panel", panel)
	_variation(t, &"Inner", &"PanelContainer")
	t.set_stylebox(&"panel", &"Inner", inner)

	# labels: Title54 / Title40 / Title30, Bold, Body24, Small, Lore
	for size: int in [54, 40, 32]:
		var v := StringName("Title%d" % (30 if size == 32 else size))
		_variation(t, v, &"Label")
		t.set_font(&"font", v, TITLE)
		t.set_font_size(&"font_size", v, size)
	_variation(t, &"Bold", &"Label")
	t.set_font(&"font", &"Bold", body(800))
	t.set_font_size(&"font_size", &"Bold", 22)
	_variation(t, &"Body24", &"Label")
	t.set_font_size(&"font_size", &"Body24", 25)
	_variation(t, &"Small", &"Label")
	t.set_font_size(&"font_size", &"Small", 20)
	_variation(t, &"Lore", &"Label")
	t.set_font(&"font", &"Lore", LORE)
	t.set_font_size(&"font_size", &"Lore", 23)

	var plain := _box(Color(back, 1.0), text, 3, false)
	plain.set_content_margin_all(8)
	plain.content_margin_left = 16
	plain.content_margin_right = 16
	var hot := _box(TORCH, INK, 3, false)
	hot.set_content_margin_all(8)
	hot.content_margin_left = 16
	hot.content_margin_right = 16
	var off := _box(Color(back, 0.6), Color(text, 0.35), 2, false)
	off.set_content_margin_all(8)
	off.content_margin_left = 16
	off.content_margin_right = 16
	var ring := _box(Color(TORCH, 0.14), TORCH, 3, false)
	ring.set_content_margin_all(8)
	ring.content_margin_left = 16
	ring.content_margin_right = 16
	for pair: Array in [[&"normal", plain], [&"hover", hot], [&"pressed", hot], [&"disabled", off], [&"focus", ring]]:
		t.set_stylebox(pair[0], &"Button", pair[1])
	# sliders show the same ring when a controller or the arrows are on them
	var slide_ring := _box(Color(TORCH, 0.0), TORCH, 2, false)
	slide_ring.set_content_margin_all(2)
	t.set_stylebox(&"focus", &"HSlider", slide_ring)
	t.set_color(&"font_color", &"Button", text)
	for key: StringName in [&"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		t.set_color(key, &"Button", INK if key != &"font_focus_color" else text)
	t.set_color(&"font_disabled_color", &"Button", Color(text, 0.35))
	t.set_font(&"font", &"Button", body(800))

	# two pixels: a hairline breaks up on a panel set askew
	var rule := StyleBoxLine.new()
	rule.color = Color(text, 0.4)
	rule.thickness = 2
	t.set_stylebox(&"separator", &"HSeparator", rule)

	t.set_constant(&"separation", &"VBoxContainer", 8)
	t.set_constant(&"separation", &"HBoxContainer", 8)
	t.set_constant(&"h_separation", &"GridContainer", 8)
	t.set_constant(&"v_separation", &"GridContainer", 8)
	return t


static func _variation(t: Theme, name: StringName, base: StringName) -> void:
	t.set_type_variation(name, base)


## A label in one of the theme's variations.
static func label(text: String, variation: StringName = &"", wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if variation != &"":
		l.theme_type_variation = variation
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
