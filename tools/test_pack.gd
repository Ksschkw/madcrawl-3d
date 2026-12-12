extends SceneTree
## The pack: add, merge, take, capacity, burdened, and the trip through Run (docs/plan/02 §3).
##   godot --headless --path . --script res://tools/test_pack.gd
## The checks live in tools/checks/pack.gd: autoload names only resolve in scripts loaded
## after the tree has started.

func _initialize() -> void:
	await process_frame
	root.add_child(load("res://tools/checks/pack.gd").new())
