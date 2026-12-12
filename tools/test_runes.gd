extends SceneTree
## Rune rolls and names:
##   godot --headless --path . --script res://tools/test_runes.gd

func _initialize() -> void:
	await process_frame
	root.add_child(load("res://tools/checks/runes.gd").new())
