extends SceneTree
func _initialize() -> void:
	var m := DungeonMap.make(1001, 1)
	var r: Dictionary = m.rooms[0]
	var ax := Vector2.from_angle(r.angle)
	for t in [-14.0, -10.0, -6.0, 0.0, 6.0, 10.0, 14.0]:
		var p: Vector2 = r.pos + ax * t
		print("ROOM along %.0f sdf=%.2f cell=%d" % [t, m.sample(m.sdf, p.x, p.y), m.at(Vector2i(p))])
	var ac: Vector2 = ax.orthogonal()
	for t in [-8.0, -5.0, 0.0, 5.0, 8.0]:
		var p: Vector2 = r.pos + ac * t
		print("ROOM across %.0f sdf=%.2f cell=%d" % [t, m.sample(m.sdf, p.x, p.y), m.at(Vector2i(p))])
	quit()
