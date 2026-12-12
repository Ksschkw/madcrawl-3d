extends SceneTree
## Tests encounter cards shuffle bag & job coverage across 200 simulated floors (12-combat.md F7).

func _initialize() -> void:
	await process_frame
	root.add_child(load("res://tools/checks/encounters.gd").new())
