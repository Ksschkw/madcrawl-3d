class_name HubRoom
extends Node3D
## The Lucid Hub / Vat Room (docs/plan/08-story-hub-meta.md §4).
## Walkable 3D shelter with Mother Brass (Sunshards shop), The Archivist (Lore Archive),
## Chaplain Wick (starting blessing), Nemesis Bounty Board, and the Stairwell into Depth 1.

var panel: Control
var _selected_npc: StringName = &"mother"
var _dialog_lbl: Label
var _stats_lbl: Label
var _list_box: VBoxContainer
var _mode := &"unlocks"


func _ready() -> void:
	_build_3d_room()
	_build_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	LoreData.unlock_fragment(&"fr_luc_01")
	_refresh()


func _build_3d_room() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 3.2, 6.5), Vector3(0, 1.4, -2.0))
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("0c0a0e")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("524238")
	e.ambient_light_energy = 1.2
	env.environment = e
	add_child(env)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 4.0, 0)
	light.light_color = Color("ffb864")
	light.light_energy = 2.6
	light.omni_range = 16.0
	add_child(light)
	Look.part(self, Look.box(Vector3(14, 0.4, 14)), Color("36302e"), Vector3(0, -0.2, 0))
	# Vat cylinders + 3 Lucid figures
	for i in 3:
		var x := -3.5 + i * 3.5
		Look.part(self, Look.cyl(0.6, 0.65, 2.6, 12), Color("284852"), Vector3(x, 1.3, -4.5), Vector3.ZERO, 0.5)
		var col := Color("d4a040") if i == 0 else (Color("6898c8") if i == 1 else Color("c85038"))
		Look.part(self, Look.cyl(0.28, 0.34, 1.35, 8), col, Vector3(x * 0.75, 0.68, -1.5))
		Look.part(self, Look.ball(0.24), Color("d6c6b0"), Vector3(x * 0.75, 1.55, -1.5))


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	panel = PanelContainer.new()
	panel.theme = GameTheme.make()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 40
	panel.offset_right = -40
	panel.offset_top = 30
	panel.offset_bottom = -30
	layer.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	head.add_child(GameTheme.label("THE VAT ROOM — LUCID SANCTUARY", &"Title30", true))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_stats_lbl = GameTheme.label("", &"Body20")
	head.add_child(_stats_lbl)

	var npc_row := HBoxContainer.new()
	npc_row.add_theme_constant_override(&"separation", 10)
	col.add_child(npc_row)
	for entry in [[&"mother", "Mother Brass (Unlocks)"], [&"archivist", "The Archivist (Lore)"], [&"wick", "Chaplain Wick (Bounties & Faith)"]]:
		var b := Button.new()
		b.text = entry[1]
		b.pressed.connect(func() -> void:
			_selected_npc = entry[0]
			_mode = &"unlocks" if entry[0] == &"mother" else (&"lore" if entry[0] == &"archivist" else &"bounties")
			_refresh())
		npc_row.add_child(b)

	_dialog_lbl = GameTheme.label("", &"Body18")
	_dialog_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_dialog_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override(&"separation", 8)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list_box)

	var bot := HBoxContainer.new()
	col.add_child(bot)
	var go := Button.new()
	go.text = "[ENTER] Descend to Floor 1"
	go.pressed.connect(_descend)
	bot.add_child(go)
	var cr_sp := Control.new()
	cr_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot.add_child(cr_sp)
	bot.add_child(GameTheme.label("Icons by game-icons.net contributors (CC BY 3.0)", &"Body14"))


func _refresh() -> void:
	var shards := int(Profile.data.get("sunshards", 0))
	var clones := (Profile.data.get("clones", []) as Array).size()
	var lore_count := (Profile.data.get("lore", {}) as Dictionary).size()
	_stats_lbl.text = "Sunshards: %d  |  Clones: %d  |  Lore: %d/%d  |  Nemeses: %d" % [
		shards, clones, lore_count, LoreData.FRAGMENTS.size(), Nemesis.active_list().size()]
	_dialog_lbl.text = "\"%s\"" % HubLines.line_for(_selected_npc, clones, Run.depth)
	for c in _list_box.get_children():
		_list_box.remove_child(c)
		c.queue_free()
	if _mode == &"unlocks":
		var unlocks: Dictionary = Profile.data.get("unlocks", {})
		var active_kit := String(Profile.data.get("active_kit", ""))
		for uid: StringName in LoreData.META_UNLOCKS:
			var u: Dictionary = LoreData.META_UNLOCKS[uid]
			var key := String(uid)
			var owned := bool(unlocks.get(key, false))
			var cost := int(u.get("cost", 0))
			var is_kit := key.begins_with("kit_")
			var b := Button.new()
			if not owned:
				b.text = "%s (%d Sunshards) — %s" % [u.name, cost, u.note]
				b.disabled = cost > shards or uid == &"decay_ladder"
			elif is_kit:
				var sel := active_kit == key
				b.text = "%s [%s] — %s" % [u.name, "ACTIVE KIT" if sel else "OWNED — Click to equip", u.note]
				b.disabled = false
			else:
				b.text = "%s [OWNED] — %s" % [u.name, u.note]
				b.disabled = true
			b.pressed.connect(func() -> void:
				var cur_unlocks: Dictionary = Profile.data.get("unlocks", {})
				if bool(cur_unlocks.get(key, false)) and is_kit:
					Profile.data["active_kit"] = "" if String(Profile.data.get("active_kit", "")) == key else key
					Profile.save()
					_refresh()
					return
				if int(Profile.data.get("sunshards", 0)) >= cost:
					Profile.data["sunshards"] = int(Profile.data["sunshards"]) - cost
					cur_unlocks[key] = true
					Profile.data["unlocks"] = cur_unlocks
					if is_kit:
						Profile.data["active_kit"] = key
					Profile.save()
					_refresh())
			_list_box.add_child(b)
	elif _mode == &"lore":
		var unlocked_lore: Dictionary = Profile.data.get("lore", {})
		for fid: StringName in LoreData.FRAGMENTS:
			var f: Dictionary = LoreData.FRAGMENTS[fid]
			var known := bool(unlocked_lore.get(String(fid), false))
			var lbl := GameTheme.label(
				("[%s] %s: %s" % [f.cat, f.title, f.text]) if known else ("[%s] ??? (undiscovered)" % f.cat), &"Body16")
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.modulate = GameTheme.PAPER if known else Color(0.45, 0.45, 0.45)
			_list_box.add_child(lbl)
	else:
		var nem_list := Nemesis.active_list()
		if nem_list.is_empty():
			_list_box.add_child(GameTheme.label("No active Nemeses stalking the shafts yet.", &"Body18"))
		for e: Dictionary in nem_list:
			var r_name: String = TraitsData.RANKS[mini(int(e.get("rank", 0)), 2)]
			var txt := "[%s] %s (%s) — Kills: %d  |  Traits: %s  |  Counters: %s" % [
				r_name, e.get("name", "?"), e.get("species", "?"), int(e.get("kills", 1)),
				", ".join(e.get("traits", [])), ", ".join(e.get("counters", []))]
			_list_box.add_child(GameTheme.label(txt, &"Body18"))


func _descend() -> void:
	Run.new_run()
	get_tree().change_scene_to_file("res://game/main.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_descend()
