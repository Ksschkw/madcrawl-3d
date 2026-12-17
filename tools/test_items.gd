extends SceneTree
## Uses every potion, scroll, wand, food, charm and throwable every way it can be used, and checks
## that each one either does something or says why it did nothing:
##   godot --headless --path . --script res://tools/test_items.gd

func _initialize() -> void:
	await process_frame
	root.add_child(load("res://tools/checks/items.gd").new())
