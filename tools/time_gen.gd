extends SceneTree
func _initialize() -> void:
	for depth in [1, 3, 5]:
		var t0 := Time.get_ticks_msec()
		var m := DungeonMap.make(1000 + depth, depth)
		print("TIMEGEN depth=%d attempts=%d rooms=%d valid=%s ms=%d" % [depth, m.attempts, m.rooms.size(), m.is_valid(), Time.get_ticks_msec() - t0])
	quit()
