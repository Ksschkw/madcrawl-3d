extends SceneTree
## Applies every effect verb in a small live world and checks the statuses (docs/plan/01 §3-4):
##   godot --headless --path . --script res://tools/test_effects.gd

func _initialize() -> void:
	await process_frame
	root.add_child(load("res://tools/checks/effects.gd").new())
