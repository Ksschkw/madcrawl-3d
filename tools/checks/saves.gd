extends Node

var failed := 0


func _ready() -> void:
	var real_profile := Profile.path
	var real_run := Run.snapshot_path
	Profile.path = "user://savetest_profile.json"
	Run.snapshot_path = "user://savetest_run.json"

	Profile.data = Profile.fresh()
	Profile.data.sunshards = 40
	Profile.data.lore["fr_001"] = true
	_check("profile saves", Profile.save() and FileAccess.file_exists(Profile.path))
	_check("no tmp file left", not FileAccess.file_exists("user://savetest_profile.tmp.json"))
	Profile.data = {}
	Profile.load_file()
	_check("profile loads", Profile.data.sunshards == 40 and typeof(Profile.data.sunshards) == TYPE_INT and Profile.data.lore.fr_001)
	Run.new_run(7)
	Run.depth = 3
	Bus.player_died.emit(null, &"fire", "fire")
	Profile.load_file()
	_check("death is recorded", Profile.data.clones.size() == 1 and int(Profile.data.clones[0].depth) == 3)
	var f := FileAccess.open(Profile.path, FileAccess.WRITE)
	f.store_string("{ half a fi")
	f.close()
	print("(the next error is expected)")
	Profile.load_file()
	_check("damaged profile starts fresh and keeps a copy", Profile.data.sunshards == 0 and FileAccess.file_exists(Profile.path + ".bad"))

	Run.new_run(7)
	Run.depth = 4
	Run.weapon_id = &"axe"
	Run.carried = [ItemStack.make(&"brew", 2).to_dict(), ItemStack.make(&"firebomb", 3).to_dict()]
	Run.statuses = {&"hasted": {"t": 4.0, "stacks": 1}}
	Run.save_snapshot()
	Run.new_run(1)
	_check("snapshot loads", Run.load_snapshot())
	_check("snapshot keeps types", Run.run_seed == 7 and Run.depth == 4 and Run.weapon_id == &"axe" and Run.carried[1].id == &"firebomb" and Run.carried[1].count == 3)
	_check("snapshot is deleted once read", not FileAccess.file_exists(Run.snapshot_path) and not Run.load_snapshot())

	for p: String in [Profile.path, Profile.path + ".bad", Run.snapshot_path]:
		DirAccess.remove_absolute(p)
	Profile.path = real_profile
	Run.snapshot_path = real_run
	print("SAVETEST failed=%d" % failed)
	get_tree().quit(1 if failed > 0 else 0)


func _check(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
	print("SAVE %s %s" % [what, "ok" if ok else "FAILED"])
