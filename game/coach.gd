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


func setup(w: Node) -> void:
	world = w
	_start_pos = world.player.global_position
	world.player.said.connect(func(t: String) -> void:
		if t.begins_with("SLIPPED"):
			_slips += 1)


func _teach(key: StringName, text: String, seconds := 7.0) -> bool:
	if Run.coached.has(key) or _cool > 0.0:
		return false
	Run.coached[key] = true
	world.hud.hint(text, seconds)
	_cool = seconds + 1.5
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
		_teach(&"fight", "LEFT CLICK swings. Z locks on.", 8.0)
	if winding:
		_teach(&"tell", "Red ! means a strike. CTRL or C rolls.", 8.0)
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
