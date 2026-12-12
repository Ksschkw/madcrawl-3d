extends SceneTree
func _initialize() -> void:
	await process_frame
	root.add_child(load("res://tools/checks/nemesis.gd").new())
