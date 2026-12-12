extends SceneTree
## Profile and run snapshot round trips (docs/plan/01 §7):
##   godot --headless --path . --script res://tools/test_saves.gd

func _initialize() -> void:
	await process_frame
	root.add_child(load("res://tools/checks/saves.gd").new())
