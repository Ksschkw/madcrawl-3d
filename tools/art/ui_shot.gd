extends SceneTree
## Every widget on one dark screen, in both looks, to check by eye.
##   godot --path . --resolution 1600x900 --script res://tools/art/ui_shot.gd -- out.png

func _initialize() -> void:
	await process_frame
	var board: Node = load("res://tools/art/ui_board.gd").new()
	board.out = OS.get_cmdline_user_args()[0]
	root.add_child(board)
