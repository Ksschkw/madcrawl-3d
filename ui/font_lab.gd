class_name FontLab
extends CanvasLayer
## Interactive typeface tester opened from Test Lab: cycle or shuffle fonts for Title, Heading,
## and Body, and preview them live on game-styled panels and HUD labels.

const FONTS := [
	["Bangers", "res://assets/fonts/Bangers-Regular.ttf"],
	["Cabin Sketch", "res://assets/fonts/CabinSketch.ttf"],
	["Alegreya Italic", "res://assets/fonts/Alegreya-Italic.ttf"],
	["Nunito", "res://assets/fonts/Nunito.ttf"],
]
const ROLES := ["Title", "Heading", "Body"]
const SAMPLES := [
	"MADCRAWL",
	"Floor 3  —  The Drowned Works",
	"An ogre blocks the stairwell. Hold Shift to sprint, or drink a brew [1-4].",
]

var _picks := [0, 1, 3]
var _loaded: Array[Font] = []
var _role_labels: Array[Label] = []
var _preview_labels: Array[Label] = []
var _outline := 6


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	for entry: Array in FONTS:
		_loaded.append(load(entry[1]))

	var root := PanelContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.035, 0.04, 0.97)
	root.add_theme_stylebox_override(&"panel", bg)
	root.theme = GameTheme.make()
	add_child(root)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 18)
	margin.add_child(col)

	var top := HBoxContainer.new()
	col.add_child(top)
	var title := GameTheme.label("FONT LAB", &"Title30")
	title.add_theme_color_override(&"font_color", GameTheme.TORCH)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var shuffle_all := _btn("Shuffle All [Space]", _shuffle_all)
	top.add_child(shuffle_all)
	var outline_btn := _btn("Outline: %d px" % _outline, func() -> void: pass)
	outline_btn.pressed.connect(func() -> void:
		_outline = {0: 4, 4: 6, 6: 10, 10: 0}[_outline]
		outline_btn.text = "Outline: %d px" % _outline
		_refresh())
	top.add_child(outline_btn)
	top.add_child(_btn("Close [Esc]", queue_free))

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override(&"separation", 16)
	col.add_child(controls)
	for r in ROLES.size():
		var card := VBoxContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		controls.add_child(card)
		var head := GameTheme.label(ROLES[r].to_upper(), &"Bold")
		head.add_theme_color_override(&"font_color", GameTheme.RUNE)
		card.add_child(head)
		var row := HBoxContainer.new()
		card.add_child(row)
		row.add_child(_btn("<", _step.bind(r, -1)))
		var name_lbl := GameTheme.label("", &"Body")
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(name_lbl)
		_role_labels.append(name_lbl)
		row.add_child(_btn(">", _step.bind(r, 1)))

	var stage := PanelContainer.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage_box := StyleBoxFlat.new()
	stage_box.bg_color = Color(0.09, 0.065, 0.06, 0.98)
	stage_box.border_color = MapArt.BRASS
	stage_box.set_border_width_all(3)
	stage_box.set_corner_radius_all(10)
	stage_box.set_content_margin_all(28)
	stage.add_theme_stylebox_override(&"panel", stage_box)
	col.add_child(stage)

	var preview := VBoxContainer.new()
	preview.alignment = BoxContainer.ALIGNMENT_CENTER
	preview.add_theme_constant_override(&"separation", 20)
	stage.add_child(preview)

	var sizes := [68, 36, 22]
	var colors := [GameTheme.TORCH, GameTheme.RUNE, GameTheme.PAPER]
	for r in 3:
		var lbl := Label.new()
		lbl.text = SAMPLES[r]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override(&"font_size", sizes[r])
		lbl.add_theme_color_override(&"font_color", colors[r])
		lbl.add_theme_color_override(&"font_outline_color", Color.BLACK)
		preview.add_child(lbl)
		_preview_labels.append(lbl)

	_refresh()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k := (event as InputEventKey).physical_keycode
	if k == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
	elif k == KEY_SPACE:
		_shuffle_all()
		get_viewport().set_input_as_handled()


func _step(role: int, delta: int) -> void:
	_picks[role] = posmod(_picks[role] + delta, FONTS.size())
	_refresh()


func _shuffle_all() -> void:
	for r in 3:
		_picks[r] = randi() % FONTS.size()
	_refresh()


func _refresh() -> void:
	for r in 3:
		var idx: int = _picks[r]
		_role_labels[r].text = FONTS[idx][0]
		_preview_labels[r].add_theme_font_override(&"font", _loaded[idx])
		_preview_labels[r].add_theme_constant_override(&"outline_size", _outline)


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void:
		Sfx.play(&"ui_pick", -8.0)
		cb.call())
	return b
