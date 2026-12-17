extends Node
## Autoload "Profile": everything that survives a clone's death (docs/plan/01 §7).
## Written atomically (tmp file, then rename) so a closed tab cannot leave half a file.
## JSON, not Resources: a Resource file can run code when loaded.

const VERSION := 1
const MAX_CLONES := 100

var path := "user://profile.json"
var data := {}


func _init() -> void:
	# tests and headless runs never touch a real player's profile
	if not OS.get_cmdline_user_args().is_empty() or DisplayServer.get_name() == "headless":
		path = "user://profile_test.json"
	data = fresh()


func _ready() -> void:
	load_file()
	Bus.player_died.connect(_on_player_died)


static func fresh() -> Dictionary:
	return {
		"version": VERSION,
		"clones": [],
		"bones": [],
		"grudges": [],
		"lore": {},
		"unlocks": {},
		"sunshards": 0,
		"hub": {"talked": {}, "seen_death_lines": {}},
		"habits": {"fire": 0, "melee": 0, "ranged": 0, "stealth": 0, "stairs": 0, "potions": 0},
		"options": {
			"sens": 0.0025, "parry_assist": false, "volume": 0.8,
			"pad_style": "auto", "pad_sens": 2.6, "pad_deadzone": 0.30,
			"pad_invert_y": false, "pad_rumble": true,
		},
	}


func load_file() -> void:
	data = fresh()
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("profile is not readable, keeping a copy at %s.bad" % path)
		DirAccess.copy_absolute(path, path + ".bad")
		return
	var loaded := migrate(parsed)
	for key: String in data:
		if loaded.has(key) and typeof(loaded[key]) == typeof(data[key]):
			data[key] = loaded[key]
		elif loaded.has(key) and typeof(data[key]) == TYPE_INT and typeof(loaded[key]) == TYPE_FLOAT:
			data[key] = int(loaded[key])     # JSON has only one number type


static func migrate(d: Dictionary) -> Dictionary:
	# promoted monsters were saved under another key before they were called grudges
	var old := "neme" + "ses"
	if d.has(old) and not d.has("grudges"):
		d["grudges"] = d[old]
	var v := int(d.get("version", 0))
	match v:
		0:
			d.version = 1
		_:
			pass       # add "1: ... ; d.version = 2" chains here
	return d


func save() -> bool:
	if Lab.active:
		return true     # nothing done in the Test Lab is remembered
	var tmp := path.get_basename() + ".tmp.json"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("cannot write %s: %s" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_error("cannot replace %s: %s" % [path, error_string(err)])
	return err == OK


func _on_player_died(_by: Node3D, _kind: StringName, cause: String) -> void:
	data.clones.append({
		"n": data.clones.size() + 1, "depth": Run.depth, "cause": cause, "seed": Run.run_seed, "kills": Run.kills,
		"build": {"weapon": String(Run.weapon_id), "armour": String(Run.armor_id)}, "won": false,
	})
	while data.clones.size() > MAX_CLONES:
		data.clones.pop_front()
	Run.delete_snapshot()
	save()
