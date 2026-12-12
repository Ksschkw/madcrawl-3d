extends SceneTree
## Checks every definition (docs/plan/01 §9). Run after any content change:
##   godot --headless --path . --script res://tools/test_data.gd
## The checks live in tools/checks/data.gd: autoload names only resolve in scripts loaded
## after the tree has started.

func _initialize() -> void:
	await process_frame
	root.add_child(load("res://tools/checks/data.gd").new())
