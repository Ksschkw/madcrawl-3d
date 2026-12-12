extends SceneTree
## Rules and world simulation interaction tests (docs/plan/04-world-sim.md §13).
##   godot --headless --path . --script res://tools/test_rules.gd

func _initialize() -> void:
	await process_frame
	root.add_child(load("res://tools/checks/rules.gd").new())
