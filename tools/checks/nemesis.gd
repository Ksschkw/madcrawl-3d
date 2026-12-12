extends Node

func _ready() -> void:
	Profile.data = Profile.fresh()
	var fails := 0
	var world_mock := Node3D.new()
	add_child(world_mock)
	var m := Monster.new()
	m.kind = &"goblin"
	m.faction = &"goblin"
	m.display_name = "Goblin"
	m.max_hp = 20.0
	m.hp = 20.0
	m.poise_max = 20.0
	m.poise = 20.0
	m.damage = 4.0
	m.set_physics_process(false)
	add_child(m)

	var named_n := 0
	var promotions := 0
	for run_i in 10:
		var e := Nemesis.record_killer(m, 1 + (run_i % 6), &"sword")
		if e.is_empty() or not e.has("id") or not e.has("traits"):
			fails += 1
		else:
			named_n += 1
			var old_r := int(e.get("rank", 0))
			Nemesis.promote(e)
			if int(e.get("rank", 0)) > old_r:
				promotions += 1
	# Test cap 40
	for extra in 45:
		Nemesis.record_killer(m, 3, &"axe")
	if Nemesis.roster().size() > Nemesis.MAX_ROSTER:
		fails += 1
	# Test hunter cap and save roundtrip
	var saved := Profile.save()
	if not saved:
		fails += 1
	Profile.load_file()
	if Nemesis.roster().size() != Nemesis.MAX_ROSTER:
		fails += 1
	var h := Nemesis.hunter_cap(5)
	if h <= 0:
		fails += 1
	# no nemesis ever stalks floor 1, and bosses are never recorded
	var rng := RandomNumberGenerator.new()
	for t in 20:
		if not Nemesis.pick_for_floor(1, rng).is_empty():
			fails += 1
			break
	var boss := Monster.new()
	boss.kind = &"first_hollow"
	boss.display_name = "First Hollow"
	boss.set_physics_process(false)
	add_child(boss)
	if not Nemesis.record_killer(boss, 3, &"sword").is_empty():
		fails += 1
	print("NEMESISTEST floor1_none=%s boss_skipped=%s" % [Nemesis.pick_for_floor(1, rng).is_empty(), Nemesis.record_killer(boss, 3, &"sword").is_empty()])
	print("NEMESISTEST runs=10 named=%d promotions=%d hunters=%d roster=%d errors=%d" % [named_n, promotions, h, Nemesis.roster().size(), fails])
	get_tree().quit(1 if fails > 0 else 0)
