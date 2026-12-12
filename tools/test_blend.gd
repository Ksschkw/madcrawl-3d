extends SceneTree
## Clips must flow into each other: the biggest bone turn in one frame right after each switch,
## and across each loop's seam. Run after any change to clips or to creature_model.gd:
##   godot --headless --path . --script res://tools/test_blend.gd

func _initialize() -> void:
	await process_frame
	root.add_child(load("res://tools/checks/blend.gd").new())
