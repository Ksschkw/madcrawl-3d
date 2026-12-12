extends SceneTree
## Shuffle bags: variety, refill and determinism (docs/plan/01 §8):
##   godot --headless --path . --script res://tools/test_bags.gd

func _initialize() -> void:
	await process_frame
	root.add_child(load("res://tools/checks/bags.gd").new())
