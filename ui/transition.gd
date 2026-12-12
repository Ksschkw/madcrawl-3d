class_name Transition
extends CanvasLayer
## Closes a burnt iris over the screen, does something behind it, and opens it again.
## Lives on the tree's root, so it carries across a scene reload.
##
##   Transition.run(get_tree(), func(): get_tree().reload_current_scene())

const SHADER := preload("res://shaders/iris.gdshader")

static var _live: Transition

var _mat: ShaderMaterial
var _rect: ColorRect


static func busy() -> bool:
	return is_instance_valid(_live)


## `behind` runs while the screen is black. `word` is shown there (a floor number, say).
static func run(tree: SceneTree, behind: Callable, word := "", close_time := 0.45, open_time := 0.6) -> void:
	if busy():
		return
	var t := Transition.new()
	_live = t
	t.layer = 100
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(t)
	t._play(behind, word, close_time, open_time)


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_rect)


func _open(v: float) -> void:
	_mat.set_shader_parameter(&"open", v)
	var s := _rect.get_viewport_rect().size
	_mat.set_shader_parameter(&"aspect", s.x / maxf(s.y, 1.0))


func _play(behind: Callable, word: String, close_time: float, open_time: float) -> void:
	_open(1.0)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_method(_open, 1.0, 0.0, close_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw.finished
	var label: Control = null
	if word != "":
		label = Control.new()
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.draw.connect(func() -> void:
			Scrawl.draw(label, word, label.size * 0.5, label.size.y * 0.075, GameTheme.TORCH, 0, 0.1))
		add_child(label)
	if behind.is_valid():
		behind.call()
	# let what was built behind draw before showing it
	for i in 3:
		await get_tree().process_frame
	if label:
		var fade := create_tween().set_ignore_time_scale(true)
		fade.tween_interval(0.35)
		fade.tween_property(label, ^"modulate:a", 0.0, 0.25)
		await fade.finished
		label.queue_free()
	var out := create_tween().set_ignore_time_scale(true)
	out.tween_method(_open, 0.0, 1.0, open_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await out.finished
	queue_free()
