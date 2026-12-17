class_name Coach
extends Node
## Teaches by doing: each lesson appears the first time the moment for it arrives (first enemy,
## first red "!" tell, first glowing gear...) and never again. Which lessons were shown lives in
## Run.coached, so a lesson is not repeated on the next floor. It also keeps the objective line at
## the top of the screen telling you what to do next.

var world: Node
var _cool := 3.0
var _obj_t := 0.0
var _start_pos := Vector3.ZERO
var _slips := 0
var _wait_keys: Array = []
var _wait_mouse: int = 0
var _wait_slow := false
var _active_key: StringName = &""


func setup(w: Node) -> void:
	world = w
	_start_pos = world.player.global_position
	world.player.said.connect(func(t: String) -> void:
		if t.begins_with("SLIPPED"):
			_slips += 1)


func _input(event: InputEvent) -> void:
	if not _wait_slow:
		return
	var matched := false
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if _wait_keys.is_empty() or k in _wait_keys or k == KEY_ESCAPE:
			matched = true
	elif event is InputEventMouseButton and event.pressed and _wait_mouse > 0:
		if (event as InputEventMouseButton).button_index == _wait_mouse:
			matched = true
	elif event is InputEventJoypadButton and event.pressed:
		matched = true
	if matched:
		_release_slow()


func _release_slow() -> void:
	if not _wait_slow:
		return
	_wait_slow = false
	_wait_keys.clear()
	_wait_mouse = 0
	_active_key = &""
	if world and world.hud:
		world.hud.set_tutorial_slow(false)


func _teach(key: StringName, text: String, seconds := 7.0, keys: Array = [], mouse_btn := 0) -> bool:
	if Run.coached.has(key) or _cool > 0.0 or _wait_slow:
		return false
	Run.coached[key] = true
	_active_key = key
	world.hud.hint(Options.adapt_text(text), seconds)
	_cool = 2.0 if Run.tutorial else (seconds + 1.5)
	if Run.tutorial and (not keys.is_empty() or mouse_btn > 0):
		_wait_keys = keys
		_wait_mouse = mouse_btn
		_wait_slow = true
		world.hud.set_tutorial_slow(true)
	return true


func _process(delta: float) -> void:
	var p: Player = world.player
	if not is_instance_valid(p) or p.hp <= 0.0:
		return
	_cool -= delta
	_obj_t -= delta
	if _obj_t <= 0.0:
		_obj_t = 0.5
		world.hud.objective(_objective(p))
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	# 1: moving and looking
	if not Run.coached.has(&"move"):
		if not captured:
			_teach(&"capture", "Click to grab the mouse. WASD walks, mouse looks.", 6.0)
			Run.coached.erase(&"capture")
		elif p.global_position.distance_to(_start_pos) > 3.0:
			Run.coached[&"move"] = true
		else:
			_teach(&"movehint", "WASD to walk, mouse to look, Shift to run, Space to jump.", 6.0)
			Run.coached.erase(&"movehint")
	# 2: where to go
	if Run.coached.has(&"move") and p.global_position.distance_to(_start_pos) > 3.0:
		_teach(&"goal", "Find the teal beam: the stairs down.", 8.0)
	if Run.tutorial and Run.coached.has(&"goal"):
		_teach(&"help_key", "Press [H] anytime for Help & Controls.", 6.0, [KEY_H])
	# 3: first enemy in sight
	var near_foe: Monster = null
	var winding: Monster = null
	for c in world.creatures:
		if not (c is Monster) or not c.alive() or c.disguised:
			continue
		var d: float = c._flat_dist(p.global_position)
		if d < 13.0 and near_foe == null and world.line_of_sight(c.cell(), world.map.cell_of(p.global_position)):
			near_foe = c
		if c._windup > 0.0 and d < 9.0:
			winding = c
	if near_foe:
		_teach(&"fight", "LEFT CLICK swings. Z locks on. RIGHT CLICK blocks.", 8.0, [KEY_Z], MOUSE_BUTTON_LEFT)
	if _active_key == &"fire_roll" and not p.statuses.has(&"burning"):
		_release_slow()
		world.hud.hint("", 0.0)
		_active_key = &""
	if p.statuses.has(&"burning"):
		_teach(&"fire_roll", "On fire! Roll [CTRL/C] or jump [SPACE] to put it out faster.", 7.0, [KEY_CTRL, KEY_C, KEY_SPACE])
	if Run.tutorial and p.hp < p.max_hp * 0.5:
		_teach(&"flee", "Low health! Hold SHIFT to sprint away or drink a brew [1-4].", 7.0, [KEY_SHIFT, KEY_1, KEY_2, KEY_3, KEY_4])
	if Run.tutorial and Run.coached.has(&"loot") and p.pack.stacks.size() > 2:
		_teach(&"radial", "Hold TAB for items & abilities. Press 1-4 over any to bind to hotkeys.", 8.0, [KEY_TAB])
	if Run.tutorial and near_foe and p.pack.count(&"firebomb") + p.pack.count(&"darts") > 0:
		_teach(&"throw", "Press T or use TAB -> Throw to hurl bombs & darts at enemies.", 8.0, [KEY_T, KEY_TAB])
	if Time.get_ticks_msec() / 1000.0 - float(p.get_meta(&"ranged_hit_t", -99.0)) < 3.0:
		_teach(&"ranged_throw", "Hit from afar! Try throwing a dart or bomb [T / TAB] or rolling.", 8.0, [KEY_T, KEY_TAB, KEY_CTRL])
	if winding:
		_teach(&"tell", "Red ! means a strike. CTRL or C rolls.", 8.0, [KEY_CTRL, KEY_C])
	if _slips > 0:
		_teach(&"slip", "Slipped it! Your next swing hits hard.", 8.0)
	if p.target and p.target._recover > 0.0:
		_teach(&"open", "It is winded. Hit it now.", 6.0)
	# 4: gear and things
	if is_instance_valid(p.focus) and p.focus is Loot:
		_teach(&"loot", "Glowing things are gear. E takes them.", 7.0)
	if is_instance_valid(p.focus) and p.focus is VaultDoor:
		_teach(&"vault", "Barred vault. Find its switch, or use a key.", 7.0)
	for b: Breakable in get_tree().get_nodes_in_group(&"breakables"):
		if b.global_position.distance_to(p.global_position) < 4.0:
			_teach(&"smash", "E carries barrels. Oil ones explode.", 7.0)
			break
	if p.hp < p.max_hp * 0.5:
		_teach(&"heal", "Low health! Press 1 to drink.", 7.0)
	if Run.depth >= 2:
		for c in world.creatures:
			if c is Monster and c.kind == &"stalker" and c.alive() and c._flat_dist(p.global_position) < 14.0:
				_teach(&"stalker", "The pale one moves when you look away.", 8.0)
			if c is Monster and c.kind == &"bloat" and c.alive() and c._flat_dist(p.global_position) < 12.0:
				_teach(&"bloat", "Bloats burst into gas. Keep flame away.", 8.0)
			if c is Monster and c.kind == &"spitter" and c.alive() and c._flat_dist(p.global_position) < 14.0:
				_teach(&"spitter", "Spitters lob acid. Sidestep or charge.", 8.0)


func _objective(p: Player) -> String:
	var d: int = Run.depth
	if d >= Run.MAX_DEPTH and not Run.boss_dead:
		for c in world.creatures:
			if c is Monster and c.kind == &"ogreking" and c.alive():
				var to: Vector3 = c.global_position - p.global_position
				var names := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
				var dir_name: String = names[posmod(roundi(atan2(to.z, to.x) / (PI / 4.0)), 8)]
				return "FLOOR %d: slay the OGRE KING (%s, %d m) to open the way out" % [d, dir_name, int(Vector2(to.x, to.z).length())]
		return "FLOOR %d: slay the OGRE KING to open the way out" % d
	if d >= Run.MAX_DEPTH:
		return "FLOOR %d: the way out is open: reach the gold gate" % d
	if p.keys > 0:
		return "FLOOR %d: use your key on a vault, or go down" % d
	if world.stair_guide and world.stair_guide.found:
		return "FLOOR %d: stairs found: follow the light (G walks there)" % d
	return "FLOOR %d: find the STAIRS DOWN (teal beam)" % d
