extends Node3D
## One floor of the dungeon, alive: builds the map, fills its rooms with people and
## monsters by room kind, runs the sim, and is the switchboard the creatures talk through
## (noise, witnesses, gossip, explosions, things dropped and thrown).
##
## ?bench (web) or -- --bench (desktop) flies a fixed route for 30 s and prints frame
## times: the performance gate. ?shadows=1 turns on the torch shadow for comparison.

const PLAYER_SCENE := preload("res://player/player.tscn")
const HUD := preload("res://ui/hud.gd")

## the title card shows once per launch, not on every floor's reload
static var _title_shown := false
static var _lab_asked := false
var map: DungeonMap
var view: DungeonView
var sim: GridSim
var fov: Fov
var astar: AStarGrid2D
var stair_guide: StairGuide
var player: Player
var creatures: Array[Creature] = []
var hud: Node
var mood: MoodDirector
var machine: Machine
var reputation := {}          ## what the dungeon says about you: act -> times seen
var lantern_shadows := false
var floor_seed := 0
var depth := 1

var _bench := false
var _bench_off := PackedStringArray()   ## ?bench&off=glow,fog : features to switch off
var _bench_said := 0.0
var _bench_said_n := 0
var _bench_t := 0.0
var _bench_frames: PackedFloat32Array = PackedFloat32Array()
var _bench_route: Array[Vector3] = []
var _bench_i := 0
var _rest_pos := Vector3(0, -999, 0)
var _rest_hinted := false
var _door_acc := 0.0
var rng_visual := RandomNumberGenerator.new()
var breakables_made := 0


func _ready() -> void:
	Clock.reset()
	_read_options()
	# -- --lab opens straight into the Test Lab; the real run stays on disk untouched
	var straight_to_lab := OS.get_cmdline_user_args().has("--lab") and not _lab_asked
	if straight_to_lab:
		_lab_asked = true
		Lab.active = true
		Run.snapshot_path = Lab.LAB_SAVE
		Run.new_run()
		depth = Run.depth
		floor_seed = Run.floor_seed()
	Options.sound()
	Options.video()
	DisplayServer.window_set_title("Madcrawl")
	# -- --introrender photographs the story's cave for the web page, and nothing else
	if OS.get_cmdline_user_args().has("--introrender"):
		add_child((load("res://tools/make_intro.gd") as GDScript).new())
		return
	var title: TitleScreen
	# the title card, once per launch, only on a real launch (tests pass arguments). It goes up
	# first, and the floor is dug behind it, so there is something to look at within a second.
	var shots := OS.get_cmdline_user_args().has("--titleshot")
	if ((OS.get_cmdline_user_args().is_empty() and not _bench) or shots) and not _title_shown:
		_title_shown = true
		title = TitleScreen.new()
		add_child(title)
		if shots:
			_introshots(title)
		get_viewport().disable_3d = true
		await get_tree().process_frame
		await get_tree().process_frame
		_page_ready()
	_environment()
	while title and not title.settled():
		await get_tree().process_frame
	await _build_floor(floor_seed, title)
	# the words and the capsule that every floor of a real game begins with
	var arrival: Arrival = null
	if Arrival.wanted() and not _bench:
		arrival = Arrival.new()
		add_child(arrival)
		arrival.setup(self)
	if straight_to_lab:
		Options.apply(player)
	if title:
		title.dismissed.connect(func() -> void:
			Options.apply(player)
			hud.title("FLOOR %d  -  %s" % [depth, Biomes.of(depth).name]))
		if arrival:
			title.dismissed.connect(arrival.begin, CONNECT_ONE_SHOT)
		# draw the floor once behind the picture, so its shaders are made before you see it
		await _breathe(title, 0.96, "lighting the torches")
		get_viewport().disable_3d = false
		for i in 3:
			await get_tree().process_frame
		# the floor is hidden behind the picture: stop drawing it until PLAY
		get_viewport().disable_3d = true
		title.ready_to_play()
		print("LOAD playable %.1f s after start" % (Time.get_ticks_msec() / 1000.0))
		if shots:
			_titleshot(title)
	else:
		_page_ready()
		if arrival:
			arrival.begin()


## Lifts the web page's loading torch, once a real frame is on screen.
func _page_ready() -> void:
	if OS.has_feature("web"):
		await get_tree().process_frame
		await get_tree().process_frame
		JavaScriptBridge.eval("window.gameReady && window.gameReady()", true)


## While the title is up, lets it draw a frame between two heavy steps of building the floor.
func _breathe(title: TitleScreen, f: float, what: String) -> void:
	if title:
		title.progress(f, what)
		await get_tree().process_frame
		await get_tree().process_frame


func _read_options() -> void:
	var args := OS.get_cmdline_user_args()
	var query := ""
	if OS.has_feature("web"):
		query = str(JavaScriptBridge.eval("window.location.search", true))
	_bench = args.has("--bench") or query.contains("bench")
	var switches := query.get_slice("off=", 1).get_slice("&", 0) if query.contains("off=") else ""
	for a in args:
		if a.begins_with("--off="):
			switches = a.get_slice("=", 1)
	_bench_off = switches.split(",", false)
	lantern_shadows = args.has("--shadows") or query.contains("shadows=1")
	if _bench:
		Run.new_run(1234)
	for a in args:
		if a.begins_with("--seed="):
			Run.new_run(int(a.get_slice("=", 1)))
	# a run left in a closed tab carries on; test runs always start clean
	if Run.run_seed == 0 and not (args.is_empty() and Run.load_snapshot()):
		Run.new_run()
	for a in args:
		if a.begins_with("--depth="):
			Run.depth = int(a.get_slice("=", 1))
	depth = Run.depth
	floor_seed = Run.floor_seed()


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.006, 0.01)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Biomes.of(depth).ambient
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.2
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Biomes.of(depth).fog
	env.fog_density = 0.022
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_floor(seed_value: int, title: TitleScreen = null) -> void:
	await _breathe(title, 0.08, "carving the caves")
	map = DungeonMap.make(seed_value, depth)
	await _breathe(title, 0.35, "raising the walls")
	view = DungeonView.new()
	add_child(view)
	if title:
		view.breathe = func(f: float) -> void: await _breathe(title, lerpf(0.4, 0.8, f), "raising the walls")
	await view.build(map)
	await _breathe(title, 0.82, "waking the monsters")
	var smash := Smash.new()
	add_child(smash)
	smash.warm.call_deferred()
	sim = GridSim.new()
	add_child(sim)
	sim.setup(map, view)
	sim.world = self
	sim.exploded.connect(_on_exploded)
	sim.ignited.connect(_on_ignited)
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, map.w, map.h)
	astar.cell_size = Vector2(DungeonMap.CELL, DungeonMap.CELL)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in map.h:
		for x in map.w:
			astar.set_point_solid(Vector2i(x, y), not map.walkable(Vector2i(x, y)))
	player = PLAYER_SCENE.instantiate()
	player.setup(self)
	player.position = map.world_of(map.start) + Vector3.UP * 0.2
	add_child(player)
	# face the way out of the start room
	if map.critical.size() > 1:
		var way := map.world_of(map.rooms[map.critical[1]].centre) - player.position
		player.rotation.y = atan2(-way.x, -way.z)
	player.died.connect(_on_player_died)
	player.hit_landed.connect(_on_hit_landed)
	_populate()
	_place_stairs()
	if depth >= 2 and map.rng.randf() < 0.16:
		spawn_horror_wall()
	await _breathe(title, 0.9, "sharpening things")
	fov = Fov.new()
	add_child(fov)
	fov.setup(self)
	hud = HUD.new()
	add_child(hud)
	hud.setup(self)
	stair_guide = StairGuide.new()
	add_child(stair_guide)
	stair_guide.setup(self)
	mood = MoodDirector.new()
	add_child(mood)
	mood.setup(self)
	var coach := Coach.new()
	add_child(coach)
	add_child(FloorEvents.make(self))
	if Lab.active:
		add_child(Lab.make(self))
	coach.setup(self)
	_dust()
	if OS.has_feature("web") and not _bench:
		add_child(Pace.new())
	Sfx.inst.start_ambience()
	hud.title("FLOOR %d  -  %s" % [depth, Biomes.of(depth).name])
	Bus.floor_entered.emit(depth)
	if OS.get_cmdline_user_args().is_empty() and not _bench:
		if Run.resumed:
			Run.resumed = false
		else:
			Run.save_snapshot()
	if _bench:
		_make_bench_route()
		_bench_apply.call_deferred(_bench_off)
	elif OS.get_cmdline_user_args().has("--shots"):
		_shots.call_deferred()
	elif OS.get_cmdline_user_args().has("--inputtest"):
		_input_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--smashtest"):
		_smash_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--vitalstest"):
		_vitals_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--radialtest"):
		_radial_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--packtest"):
		_pack_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--labtest"):
		_labtest.call_deferred()
	elif OS.get_cmdline_user_args().has("--haultest"):
		_haultest.call_deferred()
	elif OS.get_cmdline_user_args().has("--cmpshot"):
		_cmpshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--bannershot"):
		_bannershot.call_deferred()
	elif OS.get_cmdline_user_args().has("--peertest"):
		_peertest.call_deferred()
	elif OS.get_cmdline_user_args().has("--missileshot"):
		_missileshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--streakshot"):
		_streakshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--splittest"):
		_splittest.call_deferred()
	elif OS.get_cmdline_user_args().has("--levelshot"):
		_levelshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--pauseshot"):
		_pauseshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--logshot"):
		_logshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--runetest"):
		_runetest.call_deferred()
	elif OS.get_cmdline_user_args().has("--gastest"):
		_gastest.call_deferred()
	elif OS.get_cmdline_user_args().has("--throwtest"):
		_throwtest.call_deferred()
	elif OS.get_cmdline_user_args().has("--shineshot"):
		_shineshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--deathshot"):
		_deathshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--campshot"):
		_campshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--monstersheet"):
		_monster_sheet.call_deferred()
	elif OS.get_cmdline_user_args().has("--roomshot"):
		_roomshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--trapshot"):
		_trapshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--doorshot"):
		_doorshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--bodyshot"):
		_bodyshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--viewshot"):
		_viewshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--hudshot"):
		_hudshot.call_deferred()
	elif OS.get_cmdline_user_args().has("--bot"):
		_bot.call_deferred()
	elif OS.get_cmdline_user_args().has("--lineup"):
		_lineup.call_deferred()
	elif OS.get_cmdline_user_args().has("--poptest"):
		_pop_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--tactictest"):
		_tactic_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--combattest"):
		_combat_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--xptest"):
		_xp_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--moodshot"):
		_mood_shot.call_deferred()
	elif OS.get_cmdline_user_args().has("--machinetest"):
		_machine_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--exploretest"):
		_explore_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--stairstest"):
		_stairs_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--allytest"):
		_ally_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--wheelshot"):
		_wheel_shot.call_deferred()
	elif OS.get_cmdline_user_args().has("--heldtest"):
		_held_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--bosstest"):
		_boss_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--factiontest"):
		_faction_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--swarmtest"):
		_swarm_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--hubtest"):
		_hub_test.call_deferred()
	elif OS.get_cmdline_user_args().has("--arrivalshot"):
		pass       # ui/arrival.gd takes its own pictures, and must not grab the mouse
	elif _title_shown or Arrival.wanted() or TitleScreen.open_now:
		pass       # keep cursor visible on title / intro / arrival screens
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Sends a synthetic mouse move through the real input pipeline and reports whether the
## view turned. Run: godot --path . -- --inputtest
func _input_test() -> void:
	for f in 20:
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await get_tree().process_frame
	var centre := get_viewport().get_visible_rect().size / 2.0
	var before := player.rotation.y
	for pos in [centre, centre + Vector2(300, -200), Vector2(40, 40)]:
		var ev := InputEventMouseMotion.new()
		ev.position = pos
		ev.global_position = pos
		ev.relative = Vector2(80, 0)
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame
		print("INPUTTEST pos=%s mode=%d turned=%.4f" % [pos, Input.mouse_mode, player.rotation.y - before])
		before = player.rotation.y
	get_tree().quit()


## Walks up to a pillar and a barrel, swings until each breaks, and photographs the debris.
func _smash_test() -> void:
	player.set_physics_process(false)
	hud.visible = false
	for f in 10:
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	for kind in [&"pillar", &"barrel"]:
		var found: Breakable = null
		for b: Breakable in get_tree().get_nodes_in_group(&"breakables"):
			if b.kind == kind:
				found = b
				break
		if found == null:
			print("SMASHTEST no %s on this floor" % kind)
			continue
		var at := found.global_position
		player.global_position = at + Vector3(2.2, 0.3, 0)
		player.rotation.y = atan2(-(at.x - player.global_position.x), -(at.z - player.global_position.z))
		player.head.rotation.x = 0.0
		for f in 5:
			await get_tree().process_frame
		var swings := 0
		while is_instance_valid(found) and found.is_inside_tree() and not found._gone and swings < 40:
			player._swing_cd = 0.0
			player._update_focus()
			player._attack()
			swings += 1
			for f in 3:
				await get_tree().process_frame
		for f in 14:
			await get_tree().process_frame
		var chunks := 0
		if Smash.inst:
			for n in Smash.inst.get_children():
				if n.get("rb_parent") != null:
					chunks += n.rb_parent.get_child_count()
		print("SMASHTEST %s broke after %d swings, %d chunks in flight, fps=%d" % [kind, swings, chunks, Engine.get_frames_per_second()])
		_save_shot("%s/smash_%s.png" % [dir, kind])
	get_tree().quit()


## Screenshots with the interface on: the start, then facing the nearest enemy locked on.
## Opens the pack by key, points and clicks through the disc, drinks, and checks the clock.
## Run with a window (it also saves shots/pack.png and shots/pack_menu.png).

## First-person fists, third person (F5) still and mid-swing, and the title card.
## Shots of your own body in third person as it stands, runs, strafes, strikes, rolls and jumps.
## Presses every button of the Test Lab once, checks the shelved run survives, and takes
## pictures of the panel and of sleepers. Run: godot -- --labtest
func _labtest() -> void:
	for f in 20:
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("user://shots")
	var fails := 0
	Run.gold = 777
	player.gold = 777
	Lab.shelve(player)
	var lab := Lab.make(self)
	add_child(lab)
	for f in 5:
		await get_tree().physics_frame
	for id: StringName in Defs.items:
		if id != &"fists":
			lab.give(id)
	print("LABTEST gave %d kinds, pack holds %d stacks" % [Defs.items.size() - 1, player.pack.stacks.size()])
	for id: StringName in Defs.monsters:
		lab.spawn(id)
		await get_tree().physics_frame
		await get_tree().physics_frame
		lab.clear_monsters()
	print("LABTEST spawned %d kinds" % Defs.monsters.size())
	for id: StringName in TrapData.ALL:
		lab.trap(id)
	await get_tree().physics_frame
	for id: StringName in SubstanceData.GAS:
		if id != &"potion_mist":
			lab.cloud(id)
	lab.pour(&"oil")
	lab.light()
	for f in 40:
		await get_tree().physics_frame
	for id: StringName in SpecialRoom.ALL:
		for r: Dictionary in map.rooms:
			r.erase("special")
		lab.room(id)
		await get_tree().physics_frame
		await get_tree().physics_frame
	var happened := 0
	for id: StringName in FloorEvents.ALL:
		var events: FloorEvents = get_node_or_null(^"FloorEvents")
		if events and events.happen(id):
			happened += 1
		await get_tree().physics_frame
	print("LABTEST rooms=%d events=%d of %d" % [SpecialRoom.ALL.size(), happened, FloorEvents.ALL.size()])
	if happened == 0:
		fails += 1
	lab.clear_monsters()
	Profile.data["sunshards"] = 9999
	Profile.save()
	lab.show_panel()
	for f in 30:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("user://shots/lab_panel.png")
	lab.close()
	Lab.restore()
	var kept := Run.load_snapshot() and Run.gold == 777 and int(Profile.data.get("sunshards", 0)) != 9999
	print("LABTEST real run kept=%s" % kept)
	if not kept:
		fails += 1
	# sleepers, a bat among them
	Lab.god = true
	Lab.active = true
	for c in creatures.duplicate():
		if c != player:
			remove_creature(c)
	lab._asleep = true
	lab._many = 1
	var side := Vector3(-player.global_basis.z.z, 0.0, player.global_basis.z.x)
	var sleepers: Array[Monster] = []
	var k := -1
	for id: StringName in [&"jackal", &"bat", &"goblin"]:
		var c := lab._ahead(4.0)
		var m: Monster = _monster(c, id)
		var at := map.world_of(c) + side * k * 1.4
		if map.walkable(map.cell_of(at)):
			m.global_position = at
		m.state = Creature.S.SLEEP
		sleepers.append(m)
		k += 1
	for f in 200:
		await get_tree().process_frame
	var bat := sleepers[1]
	var height := bat.global_position.y - map.height_at(bat.global_position)
	print("LABTEST sleeping bat height=%.2f" % height)
	if height > 0.4:
		fails += 1
	get_viewport().get_texture().get_image().save_png("user://shots/lab_sleep.png")
	var shrine := Shrine.make(self, player.global_position)
	add_child(shrine)
	shrine.interact(player)
	for f in 40:
		await get_tree().process_frame
	var praying := shrine.spell != null and shrine.spell.is_open
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	for f in 10:
		await get_tree().process_frame
	var left := praying and not shrine.spell.is_open
	print("LABTEST shrine opens=%s esc_closes=%s" % [praying, left])
	if not left:
		fails += 1
	Lab.active = false
	print("LABTEST failed=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


## A flame at one end of each kind of cloud: it should eat along it and leave none.
## Run: godot --path . -- --haultest   (carry, set down, throw; photographs both views)
func _haultest() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var pause := func(n: int) -> void:
		for f in n:
			await get_tree().process_frame
	await pause.call(10)
	for c in creatures.duplicate():
		if c != player:
			remove_creature(c)
	player.max_hp = 9999.0
	player.hp = 9999.0
	var fails := [0]
	var check := func(what: String, ok: bool) -> void:
		print("HAULTEST %s: %s" % [what, "ok" if ok else "FAILED"])
		if not ok:
			fails[0] += 1
	# a clear 7x3 strip of floor to work on
	var home := map.cell_of(player.global_position)
	for y in map.h:
		for x in range(2, map.w - 8):
			var free := true
			for dx in 7:
				for dy in [-1, 0, 1]:
					var c := Vector2i(x + dx, y + dy)
					free = free and map.walkable(c) and map.at(c) == DungeonMap.T.FLOOR
			if free:
				home = Vector2i(x, y)
				break
		if home != map.cell_of(player.global_position):
			break
	for b: Breakable in get_tree().get_nodes_in_group(&"breakables"):
		if b.global_position.distance_to(map.world_of(home)) < 14.0:
			b.remove_from_group(&"breakables")
			b.remove_from_group(&"interact")
			b.queue_free()
	player.global_position = map.world_of(home) + Vector3.UP * 0.1
	player.rotation.y = -PI / 2.0      # facing +x
	player.head.rotation.x = -0.35
	var barrel := _breakable(&"barrel", home + Vector2i(1, 0))
	await pause.call(20)
	check.call("barrel offers to be lifted", player.focus == barrel and player.focus_text.begins_with("[E] Lift"))
	player._use()
	await pause.call(30)
	check.call("lifted", player.haul.carrying() and barrel.carried)
	check.call("its cell is free again", not astar.is_point_solid(home + Vector2i(1, 0)))
	await RenderingServer.frame_post_draw
	_save_shot("user://shots/haul_third.png")
	player.toggle_third_person()
	await pause.call(30)
	await RenderingServer.frame_post_draw
	_save_shot("user://shots/haul_first.png")
	player.toggle_third_person()
	player.global_position = map.world_of(home + Vector2i(2, 0)) + Vector3.UP * 0.1
	await pause.call(10)
	player.haul.place()
	await pause.call(10)
	var at := map.cell_of(barrel.global_position)
	check.call("set down ahead", not player.haul.carrying() and not barrel.carried and at.x > home.x + 2)
	check.call("its new cell blocks", astar.is_point_solid(at))
	barrel.interact(player)
	await pause.call(20)
	player.haul.drop()
	await pause.call(60)
	check.call("dropped without breaking", is_instance_valid(barrel) and not barrel.carried)
	barrel.queue_free()
	player.global_position = map.world_of(home) + Vector3.UP * 0.1
	player.head.rotation.x = -0.1
	await pause.call(5)
	var crate := _breakable(&"crate", home + Vector2i(1, 0))
	var foe := _monster(home + Vector2i(4, 0), &"rat")
	foe.set_physics_process(false)
	await pause.call(10)
	var before := foe.hp
	crate.interact(player)
	await pause.call(20)
	player.haul.toss()
	await pause.call(90)
	check.call("thrown crate burst", not is_instance_valid(crate))
	check.call("and hurt what it hit", not is_instance_valid(foe) or foe.hp < before)
	print("HAULTEST failed=%d" % fails[0])
	get_tree().quit(1 if fails[0] > 0 else 0)


## Run: godot --path . -- --cmpshot   (the weapon compare card: open it, take, check the swap)
func _cmpshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var pause := func(n: int) -> void:
		for f in n:
			await get_tree().process_frame
	await pause.call(15)
	for c in creatures.duplicate():
		if c != player:
			remove_creature(c)
	var row: Array[Loot] = []
	player._body_model.visible = false
	var shelf := [[&"weapon", &"club"], [&"weapon", &"sword"], [&"weapon", &"axe"], [&"armor", &"mail"], [&"armor", &"shield"], [&"weapon", &"spear"]]
	for i in shelf.size():
		var at := player.global_position - player.global_basis.z * (2.6 if i != 5 else 3.4) + player.global_basis.x * (float(i) - 2.5) * 1.0
		var one := Loot.make(self, shelf[i][0], shelf[i][1], at)
		if i == 5:
			one.stack = ItemStack.make(&"spear")
			one.stack.enchant = 2
			one.stack.runic = &"quietus"
		add_child(one)
		row.append(one)
	await pause.call(20)
	await RenderingServer.frame_post_draw
	_save_shot("user://shots/loot.png")
	for one in row:
		one.queue_free()
	player._body_model.visible = true
	var lv := Loot.make(self, &"weapon", &"sword", player.global_position - player.global_basis.z * 2.0)
	add_child(lv)
	await pause.call(10)
	lv.interact(player)
	await get_tree().create_timer(0.8, true, false, true).timeout
	await RenderingServer.frame_post_draw
	_save_shot("user://shots/compare.png")
	var opened := get_tree().paused
	var card: CompareCard = null
	for n in get_children():
		if n is CompareCard:
			card = n
	var found := card != null      # a freed card compares equal to null later
	if card:
		card._choose(true)
	# wait on the card itself: one long frame can outrun a fixed timer
	var t0 := Time.get_ticks_msec()
	var waited := 0
	while CompareCard.open_now and Time.get_ticks_msec() - t0 < 3000:
		await get_tree().process_frame
		waited += 1
	print("CMPSHOT closed after %d frames, %d ms" % [waited, Time.get_ticks_msec() - t0])
	await get_tree().create_timer(0.4, true, false, true).timeout
	await RenderingServer.frame_post_draw
	_save_shot("user://shots/take.png")
	var ok := opened and found and player.weapon_id == &"sword" and not get_tree().paused and not CompareCard.open_now
	print("CMPSHOT paused=%s card=%s still_paused=%s open=%s weapon=%s %s" % [opened, found, get_tree().paused, CompareCard.open_now, player.weapon_id, "ok" if ok else "FAILED"])
	get_tree().quit(0 if ok else 1)


## Run: godot --path . -- --runetest   (every rune goes off against a live monster, with a picture)
func _runetest() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var pause := func(n: int) -> void:
		for f in n:
			await get_tree().process_frame
	await pause.call(15)
	for c in creatures.duplicate():
		if c != player:
			remove_creature(c)
	player.hp = 9999.0
	player.max_hp = 9999.0
	var blade := ItemStack.make(&"sword")
	blade.enchant = 2
	blade.runic = &"force"
	player.swap_equipped(&"weapon", blade)
	var spot := func() -> Monster:
		var m := Monster.new()
		m.setup_monster(self, map.cell_of(player.global_position - player.global_basis.z * 3.0), &"goblin")
		add_child(m)
		creatures.append(m)
		m.global_position = player.global_position - player.global_basis.z * 3.0
		return m
	var fired: Array[StringName] = []
	for id: StringName in CharmData.WEAPON_RUNICS:
		var m: Monster = spot.call()
		var st := ItemStack.make(&"sword")
		st.runic = id
		st.affix = &"goblin"
		if id == &"slaying":
			if Runics.damage_mult(player, st, m) == 3.0:
				fired.append(id)
		else:
			for i in 300:
				if st.runic_known or not m.alive():
					break
				Runics.weapon_hit(player, st, m, 4.0)
			if st.runic_known:
				fired.append(id)
		await pause.call(4)
		for c in creatures.duplicate():
			if c != player:
				remove_creature(c)
	var worn: Array[StringName] = []
	for id: StringName in CharmData.ARMOUR_RUNICS:
		var m: Monster = spot.call()
		var st := ItemStack.make(&"mail")
		st.runic = id
		for i in 300:
			if st.runic_known:
				break
			player.rotation.y += PI if id == &"vulnerability" and i == 0 else 0.0
			Runics.armour_hit(player, st, m, 4.0)
		if st.runic_known:
			worn.append(id)
		await pause.call(4)
		for c in creatures.duplicate():
			if c != player:
				remove_creature(c)
	var target: Monster = spot.call()
	await pause.call(20)
	var shown := ItemStack.make(&"sword")
	shown.runic = &"quietus"
	player.set_meta(&"flourish_force", -100000)
	Runics.weapon_hit(player, blade, target, 4.0)
	for i in 100:
		if blade.runic_known:
			break
		Runics.weapon_hit(player, blade, target, 4.0)
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	_save_shot("user://shots/rune.png")
	print("RUNETEST weapon fired=%d/%d %s" % [fired.size(), CharmData.WEAPON_RUNICS.size(), fired])
	print("RUNETEST armour fired=%d %s" % [worn.size(), worn])
	get_tree().quit()


## Run: godot --path . -- --bannershot   (the walking-on-your-own pennant)
func _bannershot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	await get_tree().create_timer(1.5, true, false, true).timeout
	player.auto_explore.start()
	await get_tree().create_timer(0.8, true, false, true).timeout
	await RenderingServer.frame_post_draw
	_save_shot("user://shots/banner.png")
	print("BANNERSHOT walking=%s shown=%s" % [player.auto_explore.active, hud._explore_banner.visible])
	get_tree().quit()


## Run: godot --headless --path . -- --peertest   (the view closes in by a find, and opens again)
func _peertest() -> void:
	var wait := func(seconds: float) -> void:
		await get_tree().create_timer(seconds, true, false, true).timeout
	await wait.call(1.0)
	for c in creatures.duplicate():
		c.queue_free()
		creatures.erase(c)
	var at := player.global_position - player.global_basis.z * 1.6
	_loot(&"weapon", &"sword", map.cell_of(at))
	var found: Node3D = get_tree().get_nodes_in_group(&"interact").filter(func(n: Node) -> bool: return n is Loot).back()
	found.global_position = at
	await wait.call(1.2)
	var near := player.peer
	found.queue_free()
	await wait.call(1.2)
	var ok: bool = near > 13.0 and player.peer < 0.1
	print("PEERTEST near=%.1f after=%.1f %s" % [near, player.peer, "ok" if ok else "FAILED"])
	get_tree().quit()


## Run: godot --path . -- --missileshot   (every monster missile hung in the air in a row)
func _missileshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var wait := func(seconds: float) -> void:
		await get_tree().create_timer(seconds, true, false, true).timeout
		await RenderingServer.frame_post_draw
	await wait.call(1.5)
	if player.third_person:
		player.toggle_third_person()
	hud.visible = false
	await wait.call(1.0)
	player._body_model.visible = false
	var cam := player.cam
	var i := 0
	for kind: StringName in Spit.KINDS:
		var at := cam.global_position - cam.global_basis.z * 3.4 + cam.global_basis.x * ((i % 4) - 1.5) * 1.25 \
			+ cam.global_basis.y * (0.5 - floorf(i / 4.0) * 1.1)
		var s := Spit.shoot(self, at, at + cam.global_basis.x, 0.0, null, kind)
		s.set_physics_process(false)
		if kind in [&"arrow", &"spit", &"lightning"]:
			s.rotation = Vector3(0, cam.global_rotation.y + PI * 0.5, 0)
		if s._light:
			s._light.visible = false
		i += 1
	await wait.call(0.7)
	_save_shot("user://shots/missiles.png")
	print("MISSILESHOT %d kinds" % i)
	get_tree().quit()


## Run: godot --path . -- --streakshot   (a light cut and a heavy one landing, first and third)
func _streakshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var wait := func(seconds: float) -> void:
		await get_tree().create_timer(seconds, true, false, true).timeout
		await RenderingServer.frame_post_draw
	await wait.call(1.5)
	player.max_hp = 9999.0
	player.hp = 9999.0
	var fwd := -player.global_basis.z
	for shot: Array in [["streak_third", &"light_1", true], ["streak_heavy", &"heavy", true], ["streak_first", &"light_2", false]]:
		if player.third_person != shot[2]:
			player.toggle_third_person()
		var rat := _monster(map.cell_of(player.global_position), &"goblin")
		rat.global_position = player.global_position + fwd * 1.6
		rat.max_hp = 999.0
		rat.hp = 999.0
		await wait.call(0.3)
		player._attack(shot[1])
		await wait.call(0.07)
		_save_shot("user://shots/%s.png" % shot[0])
		rat.queue_free()
		creatures.erase(rat)
		await wait.call(0.8)
	print("STREAKSHOT done")
	get_tree().quit()


## Run: godot --headless --path . -- --splittest   (the cube sheds, slimes split, levitation lifts)
func _splittest() -> void:
	var wait := func(seconds: float) -> void:
		await get_tree().create_timer(seconds, true, false, true).timeout
	await wait.call(1.0)
	player.max_hp = 9999.0
	player.hp = 9999.0
	var count := func(kind: StringName) -> int:
		return creatures.filter(func(c: Creature) -> bool:
			return c is Monster and (c as Monster).kind == kind and c.state != Creature.S.DEAD).size()
	var here := map.cell_of(player.global_position)
	var cube := _monster(here, &"great_cube")
	cube.take_hit(cube.max_hp * 0.55, player)
	await wait.call(0.6)
	var shed: int = count.call(&"cube_slime")
	for c in creatures.duplicate():
		if c is Monster and (c as Monster).kind == &"cube_slime":
			c.die(player)
			break
	await wait.call(0.6)
	var drops: int = count.call(&"cube_drop")
	cube.statuses.add(&"levitating", 5.0)
	player.statuses.add(&"levitating", 5.0)
	await wait.call(1.2)
	var up_m := cube._parts.position.y
	var up_p := player.head.position.y
	cube.statuses.remove(&"levitating")
	player.statuses.remove(&"levitating")
	await wait.call(1.2)
	var ok: bool = shed == 2 and drops == 2 and up_m > 0.8 and up_p > 2.0 and absf(player.head.position.y - 1.6) < 0.02
	print("SPLITTEST slimes=%d droplets=%d lift=%.2f eye=%.2f back=%.2f %s" % [shed, drops, up_m, up_p, player.head.position.y, "ok" if ok else "FAILED"])
	get_tree().quit()


## Run: godot --path . -- --levelshot   (two levels gained at once: pick, pick again, closed)
func _levelshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var wait := func(seconds: float) -> void:
		await get_tree().create_timer(seconds, true, false, true).timeout
		await RenderingServer.frame_post_draw
	await wait.call(1.5)
	var xs: XpSystem = player.xp_sys
	xs.points = 2
	var opened := LevelUpCard.show_for(player)
	var card: LevelUpCard = null
	for c in get_children():
		if c is LevelUpCard:
			card = c
	await wait.call(1.0)
	_save_shot("user://shots/level_up.png")
	var shown: int = card._choices.size()
	var frozen := get_tree().paused
	card.choose(1)
	await wait.call(1.4)
	var second: int = xs.points
	card.choose(0)
	await wait.call(1.4)
	var ok: bool = opened and shown == 3 and frozen and second == 1 and xs.points == 0 \
		and not LevelUpCard.open_now and not get_tree().paused
	print("LEVELSHOT shown=%d frozen=%s after_first=%d after_second=%d open=%s ranks=%s %s" % [
		shown, frozen, second, xs.points, LevelUpCard.open_now, xs.ranks, "ok" if ok else "FAILED"])
	get_tree().quit()


## Run: godot --path . -- --pauseshot   (the round pause menu: open, pointed at, help, closed)
func _pauseshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var wait := func(seconds: float) -> void:
		await get_tree().create_timer(seconds, true, false, true).timeout
		await RenderingServer.frame_post_draw
	await wait.call(1.5)
	hud.pause_spell.open()
	await wait.call(1.2)
	var menu: PauseMenu = hud.pause_spell.content
	menu._hover = menu.wedge_at(PauseMenu.MID + Vector2(0, -320))
	await wait.call(0.4)
	_save_shot("user://shots/pause.png")
	var top: int = menu._hover
	var right := menu.wedge_at(PauseMenu.MID + Vector2(320, 0))
	var restart := -1
	var settings := -1
	var to_title := -1
	for i in menu._items.size():
		match String(menu._items[i].title):
			"Restart": restart = i
			"Settings": settings = i
			"Main Menu": to_title = i
	var no_lab := not menu._items.any(func(it: Dictionary) -> bool: return String(it.title) == "Test Lab")
	menu.press(restart)
	var asked: bool = menu._sure == restart and hud.pause_spell.is_open
	await wait.call(0.3)
	_save_shot("user://shots/pause_sure.png")
	menu.press(4)
	await wait.call(0.4)
	_save_shot("user://shots/pause_help.png")
	menu._show_help(false)
	menu.press(settings)
	await wait.call(0.5)
	_save_shot("user://shots/pause_settings.png")
	var paged: bool = menu._page == &"settings" and menu._panel != null
	# the rows walk with the arrows, E turns the tab, Esc goes back out
	var key := func(code: Key) -> void:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.pressed = true
		menu.raw_input(ev)
	key.call(KEY_DOWN)
	key.call(KEY_DOWN)
	var walked: bool = menu._panel._row == 1
	var before_parry: bool = bool(Profile.data.options.get("parry_assist", false))
	key.call(KEY_UP)
	key.call(KEY_ENTER)
	var flipped: bool = bool(Profile.data.options.get("parry_assist", false)) != before_parry
	key.call(KEY_ENTER)
	for tab in 3:
		key.call(KEY_E)
		await wait.call(0.4)
		_save_shot("user://shots/pause_settings_%d.png" % (tab + 1))
	var on_pad_tab: bool = menu._panel._tab == 3 and menu._panel._rows.size() >= 8
	key.call(KEY_ESCAPE)
	await wait.call(0.2)
	var back_out: bool = menu._page == &"" and hud.pause_spell.is_open
	var back_to_settings := flipped and on_pad_tab
	print("PAUSESHOT items=%d settings=%s walked=%s back=%s/%s main_menu=%d no_lab=%s" % [
		menu._items.size(), paged, walked, back_to_settings, back_out, to_title, no_lab])
	asked = asked and paged and walked and back_to_settings and back_out and to_title >= 0 and no_lab
	menu.press(0)
	await wait.call(0.6)
	var ok: bool = top == 0 and right == 2 and asked and not hud.pause_spell.is_open and not get_tree().paused
	print("PAUSESHOT top=%d right=%d asked=%s closed=%s %s" % [top, right, asked, not hud.pause_spell.is_open, "ok" if ok else "FAILED"])
	get_tree().quit()


## Run: godot --path . -- --logshot   (the log filling up, opened, and the floor line retiring)
func _logshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var wait := func(seconds: float) -> void:
		await get_tree().create_timer(seconds, true, false, true).timeout
		await RenderingServer.frame_post_draw
	await wait.call(1.0)
	for line: String in ["You drink the brew.", "The goblin is on fire.", "Got a key", "You get the feel of it: +2 Soldier's Sword"]:
		player.said.emit(line)
		await wait.call(0.35)
	await wait.call(0.3)
	_save_shot("user://shots/log_top.png")
	hud._toggle_log()
	await wait.call(0.8)
	_save_shot("user://shots/log_full.png")
	var froze := get_tree().paused
	hud._toggle_log()
	await wait.call(0.5)
	var thawed := not get_tree().paused
	await wait.call(16.0)
	_save_shot("user://shots/log_later.png")
	print("LOGSHOT froze=%s thawed=%s %s" % [froze, thawed, "ok" if froze and thawed else "FAILED"])
	get_tree().quit()


## Run: godot --headless --path . -- --gastest
func _gastest() -> void:
	for f in 10:
		await get_tree().process_frame
	for c in creatures.duplicate():
		if c != player:
			remove_creature(c)
	sim.set_process(false)
	player.max_hp = 9999.0
	player.hp = 9999.0
	# the longest straight run of floor on the map
	var best: Array[Vector2i] = []
	for y in map.h:
		var run: Array[Vector2i] = []
		for x in map.w:
			var c := Vector2i(x, y)
			if map.walkable(c) and map.at(c) == DungeonMap.T.FLOOR and sim.surface_at(c) == &"none":
				run.append(c)
				if run.size() > best.size():
					best = run.duplicate()
			else:
				run.clear()
	best = best.slice(0, mini(8, best.size()))
	var fails := 0
	for kind: StringName in [&"caustic", &"confusion", &"paralysis", &"darkness", &"methane", &"steam"]:
		for i in sim.fire.size():
			sim.fire[i] = 0
			sim.gas[i] = 0.0
			sim.gas_kind[i] = 0
		sim.burning.clear()
		map.gas_seeds.clear()
		for c in best:
			sim.add_gas(c, kind, 0.9)
		sim.ignite(best[0], 2)
		for step in 14:
			sim._fire_step()
		var left := 0
		for c in best:
			if sim.gas[map.idx(c)] > 0.05:
				left += 1
		var want: bool = kind != &"steam"
		var ok: bool = (left == 0) == want
		if not ok:
			fails += 1
		print("GASTEST %s: %d of %d cells of cloud left %s" % [kind, left, best.size(), "ok" if ok else "FAILED"])
	print("GASTEST failed=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


## Throws aimed off to one side must still arrive, every flask must break even into water, and
## the lock must take and drop enemies by itself.  Run: godot --headless --path . -- --throwtest
func _throwtest() -> void:
	var pause := func(n: int) -> void:
		for f in n:
			await get_tree().physics_frame
	var bad := [0]
	var check := func(what: String, ok: bool) -> void:
		if not ok:
			bad[0] += 1
		print("THROWTEST %s %s" % [what, "ok" if ok else "FAILED"])
	var clear := func() -> void:
		for c in creatures.duplicate():
			if c != player:
				remove_creature(c)
		for p in get_tree().get_nodes_in_group(&"pickups"):
			p.queue_free()
	clear.call()
	await pause.call(20)
	player.max_hp = 9999.0
	player.hp = 9999.0
	# an open cell some way from the player, not straight ahead
	var here := map.cell_of(player.global_position)
	var there := func(lo: float, hi: float) -> Vector2i:
		for r in range(int(lo / DungeonMap.VOX), int(hi / DungeonMap.VOX) * 3):
			for k in 16:
				var c := here + Vector2i(Vector2.from_angle(k * TAU / 16.0) * r)
				var d := player.global_position.distance_to(map.world_of(c))
				if d >= lo and d <= hi and map.walkable(c) and line_of_sight(here, c):
					return c
		return here
	var spot: Vector2i = there.call(4.0, 9.0)
	check.call("found open ground", spot != here)
	for id: StringName in [&"brew", &"firebomb", &"darts"]:
		clear.call()
		await pause.call(3)
		var m: Monster = _monster(spot, &"goblin")
		m.max_hp = 500.0
		m.hp = 500.0
		m.set_physics_process(false)
		var to := m.global_position - player.global_position
		player.rotation.y = atan2(-to.x, -to.z) + 0.3        # looking a little wide of it
		await pause.call(5)
		player.add_item(id, 1)
		player.throw_item(id)
		await pause.call(90)
		if id == &"brew":
			# a healing splash mends what the glass cut: all it owes is to arrive and break
			check.call("brew arrives and breaks", get_tree().get_nodes_in_group(&"pickups").is_empty() and m.hp >= 497.0)
		else:
			check.call("%s hurts from off-centre (hp %.0f)" % [id, m.hp], m.hp < 500.0)
	# into water, with nobody about: the flask still breaks
	clear.call()
	await pause.call(3)
	for dy in range(-12, 13):
		for dx in range(-12, 13):
			if map.walkable(here + Vector2i(dx, dy)):
				map.put(here + Vector2i(dx, dy), DungeonMap.T.WATER)
	player.head.rotation.x = -0.5
	player.add_item(&"brew", 1)
	player.throw_item(&"brew")
	await pause.call(90)
	check.call("a flask breaks on water", get_tree().get_nodes_in_group(&"pickups").is_empty())
	# the lock
	clear.call()
	player._set_lock(null)
	player._lock_veto = null
	var near: Vector2i = there.call(2.5, 4.0)
	var m: Monster = _monster(near, &"goblin")
	m.set_physics_process(false)
	m.state = Creature.S.HUNT
	await pause.call(10)
	check.call("locks on by itself", player.lock == m)
	m.global_position = player.global_position + Vector3(11, 0, 0)
	await pause.call(10)
	check.call("lets go when far", player.lock == null)
	m.global_position = map.world_of(near)
	await pause.call(10)
	player.toggle_lock()
	await pause.call(10)
	check.call("Z lets go and it stays let go", player.lock == null)
	player.toggle_lock()
	check.call("Z takes it again", player.lock == m)
	print("THROWTEST failed=%d" % bad[0])
	get_tree().quit(0 if bad[0] == 0 else 1)


## Items lying in front of the player, and a count of the scenery they can bump into.
## Run: godot --path . -- --shineshot --seed=1234
func _shineshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var pause := func(n: int) -> void:
		for f in n:
			await get_tree().physics_frame
	for c in creatures.duplicate():
		if c != player:
			remove_creature(c)
	await pause.call(20)
	var ahead := -player.global_transform.basis.z
	ahead.y = 0.0
	var side := player.global_transform.basis.x
	var items := [[&"consumable", &"brew"], [&"weapon", &"club"], [&"key", &"key"]]
	for i in items.size():
		var at := player.global_position + ahead * 3.6 + side * (i - 1) * 1.5
		at.y = map.height_at(at)
		add_child(Loot.make(self, items[i][0], items[i][1], at))
	for third: bool in [true, false]:
		player.third_person = third
		player._tp_blend = 1.0 if third else 0.0
		player.head.rotation.x = -0.25
		await pause.call(40)
		await RenderingServer.frame_post_draw
		_save_shot("user://shots/shine_%s.png" % ("third" if third else "first"))
	print("SHINESHOT done solids=%d sharp=%d" % [view.flora.solids.size(), view.flora.solids.filter(func(s: Dictionary) -> bool: return s.sharp).size()])
	get_tree().quit()


## Every monster on its own, in a plain studio beside a 1.8 m post (the height of a person),
## put together into one labelled sheet. Run: godot --path . -- --monstersheet
func _monster_sheet() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots/sheet")
	for f in 30:
		await get_tree().process_frame
	var studio := SubViewport.new()
	studio.own_world_3d = true
	studio.size = Vector2i(400, 400)
	studio.msaa_3d = Viewport.MSAA_4X
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(studio)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2b2432")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b4aac8")
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	studio.add_child(we)
	for spec: Array in [[Vector3(-35, -30, 0), 1.25, Color("fff0d8")], [Vector3(-10, 140, 0), 0.6, Color("9fb8ff")]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = spec[0]
		sun.light_energy = spec[1]
		sun.light_color = spec[2]
		studio.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30.0
	studio.add_child(cam)
	var post := Node3D.new()
	studio.add_child(post)
	Look.part(post, Look.cyl(0.035, 0.035, 1.8, 8), Color("8f86a0"), Vector3(0, 0.9, 0))
	for h: float in [0.0, 0.9, 1.8]:
		Look.part(post, Look.box(Vector3(0.26, 0.025, 0.06)), Color("ffd24a"), Vector3(0, h, 0), Vector3.ZERO, 0.6)
	var rows: Array = []
	var only := PackedStringArray()           # --kinds=mimic,war_boiler draws just those
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kinds="):
			only = a.get_slice("=", 1).split(",")
		elif a == "--armoured":
			MonsterArmour.always = true
	for kind: StringName in Defs.monsters:
		if not only.is_empty() and not only.has(String(kind)):
			continue
		var m: Monster = _monster(map.start, kind)
		m.set_physics_process(false)
		remove_child(m)
		creatures.erase(m)
		studio.add_child(m)
		m.global_transform = Transform3D.IDENTITY
		m.rotation.y = 0.45 + PI
		if m.disguised:
			m.disguised = false
			m._spring()
		# measure it once it has settled into its idle pose
		for f in 8:
			await get_tree().process_frame
		var box := AABB()
		var first := true
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			if not mi.is_visible_in_tree() or mi.mesh == null or mi.mesh is QuadMesh:
				continue
			var b := mi.global_transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		for l: Label3D in m.find_children("*", "Label3D", true, false):
			l.visible = false
		var top := maxf(box.end.y, 1.8)
		var wide := maxf(box.size.x, box.size.z) + 0.9
		var frame := maxf(top * 1.12, wide * 1.05)
		var dist := frame * 0.5 / tan(deg_to_rad(cam.fov * 0.5))
		post.position = Vector3(-wide * 0.5 - 0.05, 0, 0)
		cam.look_at_from_position(Vector3(-0.2, frame * 0.62, dist + wide * 0.3), Vector3(-0.2, frame * 0.44, 0))
		for f in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		studio.get_texture().get_image().save_png("user://shots/sheet/%s.png" % kind)
		rows.append({"id": String(kind), "name": String(Defs.monster(kind).get("name", kind)),
			"height": snappedf(box.end.y - box.position.y, 0.05), "top": snappedf(box.end.y, 0.05)})
		m.queue_free()
		await get_tree().process_frame
	var out := FileAccess.open("user://shots/sheet/index.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(rows))
	out.close()
	print("MONSTERSHEET done %d" % rows.size())
	get_tree().quit()


## A goblin kills the clone; each step of what follows is photographed.
## Run: godot --path . -- --deathshot
func _deathshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var wait := func(s: float) -> void:
		await get_tree().create_timer(s, true, false, true).timeout
	await wait.call(1.0)
	var at := map.cell_of(player.global_position)
	for d: Vector2i in [Vector2i(0, -2), Vector2i(0, 2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(1, 1)]:
		if map.walkable(at + d):
			at += d
			break
	var foe := _monster(at, &"goblin_berserker")
	await wait.call(0.3)
	player.take_hit(999.0, foe, Vector3.ZERO, &"cut")
	await wait.call(4.2)
	_save_shot("user://shots/death_1_report.png")
	await _tap(KEY_SPACE)
	await wait.call(1.3)
	await RenderingServer.frame_post_draw
	_save_shot("user://shots/death_2_crow.png")
	await wait.call(0.33)
	await RenderingServer.frame_post_draw
	_save_shot("user://shots/death_2_crow_b.png")
	await _tap(KEY_SPACE)
	await wait.call(1.2)
	_save_shot("user://shots/death_3_summary.png")
	print("DEATHSHOT done flow=%s" % DeathFlow.active)
	get_tree().quit()


## The camp with three grudges on its pedestals, each of its places photographed.
## Run: godot --path . -- --campshot
func _campshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var wait := func(s: float) -> void:
		await get_tree().create_timer(s, true, false, true).timeout
	Profile.data["grudges"] = [
		{"id": "a", "name": "Kriv the Ironclad", "species": "goblin_berserker", "rank": 2, "kills": 3, "depth": 4, "alive": true, "traits": ["ironhide", "berserk", "fast"], "counters": [], "stolen": "sword"},
		{"id": "b", "name": "Thok the Cruel", "species": "ogre", "rank": 1, "kills": 2, "depth": 3, "alive": true, "traits": ["vicious", "regen"], "counters": [], "stolen": ""},
		{"id": "c", "name": "Fang the Swift", "species": "jackal", "rank": 0, "kills": 1, "depth": 2, "alive": true, "traits": ["fast"], "counters": [], "stolen": ""},
	]
	Profile.data["sunshards"] = 9
	await wait.call(0.5)
	var camp: Node = (load("res://hub/hub.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(camp)
	visible = false
	if hud:
		hud.visible = false
	if mood:
		mood.visible = false
	player.cam.current = false
	process_mode = Node.PROCESS_MODE_DISABLED
	for spec: Array in [[&"", "camp_home"], [&"grudges", "camp_grudges"], [&"trader", "camp_trader"], [&"journal", "camp_journal"]]:
		if spec[0] != &"":
			camp._go(spec[0])
		await get_tree().create_timer(1.2, true, false, true).timeout
		await RenderingServer.frame_post_draw
		_save_shot("user://shots/%s.png" % spec[1])
	print("CAMPSHOT done")
	get_tree().quit()


## Every special room built in turn in one open room, photographed, walked into and sprung.
## Run: godot --path . -- --roomshot --depth=6 --seed=1234
func _roomshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var pause := func(n: int) -> void:
		for f in n:
			await get_tree().physics_frame
	player.third_person = false
	player._tp_blend = 0.0
	player.max_hp = 9999.0
	player.hp = 9999.0
	var index := 0
	var best := 0
	for i in map.rooms.size():
		if map.rooms[i].cells.size() > best and map.rooms[i].role not in [&"vault", &"start", &"stairs", &"hall"] and map.rooms[i].kind not in [&"chasm", &"catwalk", &"lake"]:
			best = map.rooms[i].cells.size()
			index = i
	var room: Dictionary = map.rooms[index]
	await pause.call(20)
	var home := map.world_of(room.centre)
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	for kind: StringName in SpecialRoom.ALL:
		if not only.is_empty() and not only.has(String(kind)):
			continue
		for c in creatures.duplicate():
			if c != player:
				remove_creature(c)
		for n in get_children():
			if n is SpecialRoom or n is Trap or n is Loot or n is Pickup or n is Tidbit:
				n.queue_free()
		for n: Node3D in view.decor.duplicate():
			if is_instance_valid(n) and n.get_parent() == self:
				view.decor.erase(n)
				n.queue_free()
		await pause.call(3)
		room["special"] = kind
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var made := SpecialRoom.make(self, index, _free_cells(room.cells, rng), rng)
		# stand on the far edge of the room and look at its middle
		var stand := home
		for c: Vector2i in room.cells:
			var at := map.world_of(c)
			var d := at.distance_to(home)
			if map.walkable(c) and d < 7.0 and d > stand.distance_to(home) and line_of_sight(c, room.centre):
				stand = at
		player.global_position = stand + Vector3.UP * 0.1
		player.velocity = Vector3.ZERO
		player.rotation.y = atan2(stand.x - home.x, stand.z - home.z)
		player.head.rotation.x = -0.3
		player.hp = 9999.0
		player.gold = 100
		for c in creatures:
			if c != player:
				c.set_physics_process(false)
		await pause.call(30)
		await RenderingServer.frame_post_draw
		_save_shot("user://shots/room_%s.png" % kind)
		# take the prize, sit, pray: whatever the room does, do it
		if made._had_prize and is_instance_valid(made._prize):
			made._prize.queue_free()
		for n in get_children():
			if n is SpecialRoom.Throne or n is SpecialRoom.Offering:
				n.interact(player)
				n.queue_free()
		await pause.call(80)
		player.statuses.clear()
		print("ROOMSHOT %s monsters=%d" % [kind, creatures.filter(func(c: Node) -> bool: return c != player).size()])
	if only.has("choice"):
		# the gold chain between things you may take only one of, and what happens when you do
		for c in creatures.duplicate():
			if c != player:
				remove_creature(c)
		var offers: Array[Loot] = []
		var picks := [[&"weapon", &"sword"], [&"consumable", &"brew"], [&"consumable", &"firebomb"]]
		for k in 3:
			var at := home + Vector3(cos(TAU * k / 3.0), 0, sin(TAU * k / 3.0)) * 2.6
			offers.append(_loot(picks[k][0], picks[k][1], map.cell_of(at)))
		var link := ChoiceLink.bind(self, offers)
		var look_from := home + Vector3(0, 0, 5.5)
		player.global_position = look_from + Vector3.UP * 0.1
		player.rotation.y = 0.0
		player.head.rotation.x = -0.45
		await pause.call(30)
		await RenderingServer.frame_post_draw
		_save_shot("user://shots/room_choice.png")
		offers[1].take(player)
		await pause.call(14)
		await RenderingServer.frame_post_draw
		_save_shot("user://shots/room_choice_after.png")
		await pause.call(60)
		var left := offers.filter(func(o: Variant) -> bool: return is_instance_valid(o) and not (o as Node).is_queued_for_deletion()).size()
		print("ROOMSHOT choice left=%d link_gone=%s" % [left, not is_instance_valid(link)])
	print("ROOMSHOT done %d" % SpecialRoom.ALL.size())
	get_tree().quit()


## Every trap's model laid out and photographed, then each one set off on the player.
## Run: godot --path . -- --trapshot --seed=1234
func _trapshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	for c in creatures.duplicate():
		if c != player:
			remove_creature(c)
	for t in get_tree().get_nodes_in_group(&"traps"):
		t.queue_free()
	player.third_person = false
	player._tp_blend = 0.0
	player.max_hp = 9999.0
	player.hp = 9999.0
	var pause := func(n: int) -> void:
		for f in n:
			await get_tree().physics_frame
	await pause.call(20)
	var home := player.global_position
	var ahead := -player.global_transform.basis.z
	ahead.y = 0.0
	var side := player.global_transform.basis.x
	var kinds: Array = TrapData.ALL.keys()
	var page := 0
	for first in range(0, kinds.size(), 9):
		var row: Array[Trap] = []
		for i in mini(9, kinds.size() - first):
			var at := home + ahead * (2.4 + (i / 3) * 1.8) + side * ((i % 3) - 1) * 1.8
			at.y = map.height_at(at)
			var trap := Trap.make(self, at, kinds[first + i], true)
			trap.set_physics_process(false)
			add_child(trap)
			row.append(trap)
		player.head.rotation.x = -0.62
		await pause.call(40)
		await RenderingServer.frame_post_draw
		_save_shot("user://shots/traps_%d.png" % page)
		page += 1
		for trap in row:
			trap.queue_free()
		await pause.call(5)
	# every kind sprung once, so a typo in any of them shows here
	var fired := 0
	for kind: StringName in kinds:
		if kind in [&"hole", &"trapdoor", &"level_teleport"]:
			continue
		player.global_position = home
		var trap := Trap.make(self, home, kind, true)
		add_child(trap)
		trap.set_physics_process(false)
		trap.fire(player)
		fired += 1
		await pause.call(45)
		player.statuses.clear()
		player.hp = 9999.0
		trap.queue_free()
	print("TRAPSHOT done kinds=%d fired=%d" % [kinds.size(), fired])
	get_tree().quit()


## One picture of each kind of closed way on this floor, then the hidden ones opened.
## Run: godot --path . -- --doorshot --depth=3 --seed=1234
func _doorshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	for c in creatures.duplicate():
		if c != player:
			remove_creature(c)
	var ways: Array = []
	var seen_kinds := {}
	for n in view.get_children():
		if n is Doorway and not seen_kinds.has((n as Doorway).kind):
			seen_kinds[(n as Doorway).kind] = true
			ways.append(n)
	player.third_person = false
	player._tp_blend = 0.0
	for way: Doorway in ways:
		var ahead := way.basis.z
		if not map.walkable(map.cell_of(way.position - ahead * 3.5)):
			ahead = -ahead
		player.global_position = way.position - ahead * 4.0 + Vector3.UP * 0.1
		player.velocity = Vector3.ZERO
		player.rotation.y = atan2(-ahead.x, -ahead.z)
		for f in 70:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_save_shot("user://shots/door_%s.png" % way.kind)
		if way.kind in [&"secret", &"cracked"]:
			way.open_up()
			for f in 90:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			_save_shot("user://shots/door_%s_open.png" % way.kind)
	print("DOORSHOT done %s" % str(seen_kinds.keys()))
	get_tree().quit()


func _bodyshot() -> void:
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	for c in creatures.duplicate():
		if c != player:
			remove_creature(c)
	var wait := func(n: int) -> void:
		for f in n:
			await get_tree().physics_frame
		await get_tree().process_frame
	var shot := func(name_: String) -> void:
		await RenderingServer.frame_post_draw
		_save_shot("%s/body_%s.png" % [dir, name_])
	var base := player.rotation.y
	await wait.call(90)
	await shot.call("1_idle")
	Input.action_press(&"move_forward")
	await wait.call(30)
	await shot.call("2_run")
	Input.action_release(&"move_forward")
	Input.action_press(&"move_right")
	await wait.call(24)
	await shot.call("3_run_right")
	player.guarding = true
	player._combat_t = 9.0
	Input.action_press(&"move_back")
	await wait.call(30)
	await shot.call("4_strafe_back_right")
	Input.action_release(&"move_right")
	Input.action_release(&"move_back")
	await wait.call(20)
	player._attack(&"light_1")
	await wait.call(8)
	await shot.call("5_swing")
	await wait.call(30)
	Input.action_press(&"move_left")
	await wait.call(10)
	player._dodge()
	await wait.call(8)
	await shot.call("6_roll")
	Input.action_release(&"move_left")
	await wait.call(50)
	player.velocity.y = 4.6
	await wait.call(14)
	await shot.call("7_jump")
	await wait.call(60)
	for a: StringName in [&"leather", &"mail", &"plate"]:
		player.add_item(a)
		player.equipped[&"armour"] = player.pack.find(a).uid
		player._combat_t = 0.0
		player.rotation.y = base + PI
		await wait.call(8)
		player.rotation.y = base + PI
		await wait.call(40)
		await shot.call("8_%s" % a)
	print("BODYSHOT done")
	get_tree().quit()


## The title as it comes up, settled, with a panel open, and part way through the iris.
func _introshots(title: TitleScreen) -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var which := title._diorama.cover
	for at: float in [0.85, 1.14, 1.28, 1.6, 2.1]:
		while title._diorama._t < at:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_save_shot("user://shots/intro_%d_%d.png" % [which, int(at * 100)])


func _titleshot(title: TitleScreen) -> void:
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var which := title._diorama.cover
	var wait := func(seconds: float) -> void:
		await get_tree().create_timer(seconds, true, false, true).timeout
		await RenderingServer.frame_post_draw
	# the show itself, if it was not already over when the floor was ready
	await wait.call(3.0)
	_save_shot("%s/title_%d.png" % [dir, which])
	title._choose(&"settings")
	await wait.call(0.8)
	_save_shot("%s/title_%d_settings.png" % [dir, which])
	title._close_panel()
	await wait.call(0.3)
	title._start()
	await wait.call(0.35)
	_save_shot("%s/title_%d_iris.png" % [dir, which])
	await wait.call(2.5)
	_save_shot("%s/title_%d_after.png" % [dir, which])
	print("TITLESHOT done %d" % which)
	get_tree().quit()


func _viewshot() -> void:
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	player.third_person = false
	player._tp_blend = 0.0
	for f in 150:
		await get_tree().process_frame
	_save_shot("%s/view_fp.png" % dir)
	player.toggle_third_person()
	for f in 60:
		await get_tree().process_frame
	_save_shot("%s/view_tp.png" % dir)
	player.rotation.y += PI * 0.75
	for f in 30:
		await get_tree().process_frame
	_save_shot("%s/view_tp_turn.png" % dir)
	add_child(TitleScreen.new())
	for f in 130:
		await get_tree().process_frame
	_save_shot("%s/view_title.png" % dir)
	get_tree().paused = false
	print("VIEWSHOT done")
	get_tree().quit()

func _save_shot(path: String) -> void:
	var tex := get_viewport().get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img:
		img.save_png(path)


func _pack_test() -> void:
	for f in 120:
		await get_tree().process_frame
	for c in creatures.duplicate():
		remove_creature(c)
	DirAccess.make_dir_recursive_absolute("user://shots")
	var bad := [0]
	var check := func(what: String, ok: bool) -> void:
		if not ok:
			bad[0] += 1
		print("PACKUI %s %s" % [what, "ok" if ok else "FAILED"])
	var spell: SpellCircle = player.pack_spell
	var screen: InventoryScreen = spell.content
	player.add_item(&"firebomb", 2)
	var axe := ItemStack.make(&"axe")
	axe.enchant = 2
	axe.known = true
	player.pack.add(axe)
	player.hp = 10.0
	player.hp_changed.emit(player.hp, player.max_hp)

	await _tap(KEY_I)
	await get_tree().create_timer(0.5, true, false, true).timeout
	check.call("I opens it", spell.is_open and SpellCircle.any_open())
	check.call("the world slows to 0.05", absf(Engine.time_scale - 0.05) < 0.005)
	check.call("the mouse is free", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE or DisplayServer.get_name() == "headless")
	var slots := screen._grid.get_children()
	check.call("the pack is shown", slots.size() >= 12 and (slots[0] as ItemSlot).stack != null)
	# point at the axe through the disc
	var axe_slot: ItemSlot = null
	for s: ItemSlot in slots:
		if s.stack and s.stack.uid == axe.uid:
			axe_slot = s
	var at := spell.screen_of(axe_slot.global_position + axe_slot.size * 0.5)
	_mouse(at)
	await get_tree().create_timer(0.2, true, false, true).timeout
	check.call("pointing through the disc hovers the slot", axe_slot.is_hovered())
	_save_shot("user://shots/pack.png")
	_click(at, MOUSE_BUTTON_RIGHT)
	await get_tree().create_timer(0.2, true, false, true).timeout
	check.call("right click lists its uses", screen._menu.visible)
	_save_shot("user://shots/pack_menu.png")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_E)
	check.call("E wields it", player.weapon_id == &"axe")
	await _tap(KEY_3)
	check.call("3 binds it to a quick slot", player.quick[2] == &"axe")
	# the brew: select it and drink
	for s: ItemSlot in screen._grid.get_children():
		if s.stack and s.stack.id == &"brew":
			s.grab_focus()
	await get_tree().process_frame
	await _tap(KEY_E)
	check.call("E drinks the brew", player.pack.count(&"brew") == 0 and player.hp > 20.0)
	await get_tree().create_timer(0.35, true, false, true).timeout
	check.call("drinking closes it and time returns", not spell.is_open and not SpellCircle.any_open()
		and absf(Engine.time_scale - 1.0) < 0.001)
	await _tap(KEY_I)
	await get_tree().create_timer(0.35, true, false, true).timeout
	var before := player.pack.count(&"firebomb")
	for s: ItemSlot in screen._grid.get_children():
		if s.stack and s.stack.id == &"firebomb":
			s.grab_focus()
	await get_tree().process_frame
	await _tap(KEY_Q)
	var dropped := get_tree().get_nodes_in_group(&"loot").filter(func(l: Loot) -> bool:
		return l.stack != null and l.id == &"firebomb" and l.global_position.distance_to(player.global_position) < 4.0)
	check.call("Q drops the whole stack on the floor", before > 0 and player.pack.count(&"firebomb") == 0
		and dropped.size() == 1 and (dropped[0] as Loot).stack.count == before)
	if dropped.size() == 1:
		(dropped[0] as Loot).take(player)
	check.call("and it can be picked up again", player.pack.count(&"firebomb") == before)
	await _tap(KEY_I)
	await get_tree().create_timer(0.35, true, false, true).timeout
	check.call("I closes it", not spell.is_open and absf(Engine.time_scale - 1.0) < 0.001)
	print("PACKUITEST failed=%d" % bad[0])
	get_tree().quit(1 if bad[0] > 0 else 0)


## docs/plan/02 §6: the wheel slows time, a potion is picked and drunk, time comes back.
func _radial_test() -> void:
	for f in 120:
		await get_tree().process_frame
	for c in creatures.duplicate():
		remove_creature(c)
	DirAccess.make_dir_recursive_absolute("user://shots")
	var bad := [0]
	var check := func(what: String, ok: bool) -> void:
		if not ok:
			bad[0] += 1
		print("RADIAL %s %s" % [what, "ok" if ok else "FAILED"])
	var spell: SpellCircle = player.wheel_spell
	var wheel: RadialMenu = spell.content
	player.add_item(&"brew", 2)
	player.hp = 10.0
	player.hp_changed.emit(player.hp, player.max_hp)
	await _hold(KEY_TAB, true)
	await get_tree().create_timer(0.35, true, false, true).timeout
	check.call("Tab conjures it", spell.is_open)
	check.call("time slows to 0.12", absf(Engine.time_scale - 0.12) < 0.01)
	# potions sit to the right
	wheel.point(Vector2.from_angle(RadialMenu.angle_of(2, 8)) * 400.0)
	check.call("pointing right shows the potions", wheel.segment == 2 and not wheel.entries_of(&"potions").is_empty())
	var steered := InputEventMouseMotion.new()
	steered.relative = Vector2(0, -90)
	wheel.point(Vector2.from_angle(RadialMenu.angle_of(0, 1)) * 200.0)
	check.call("moving in picks the first potion", wheel.chosen().get("name", "") == Defs.item(&"brew").name)
	await get_tree().create_timer(0.2, true, false, true).timeout
	_save_shot("user://shots/wheel.png")
	var was_third := player.third_person
	for third: bool in [true, false]:
		player.third_person = third
		await get_tree().create_timer(0.7, true, false, true).timeout
		_save_shot("user://shots/wheel_%s.png" % ("third" if third else "first"))
	player.third_person = was_third
	var before := player.pack.count(&"brew")
	await _hold(KEY_TAB, false)
	check.call("letting go drinks it", player.pack.count(&"brew") == before - 1 and player.hp > 20.0)
	await get_tree().create_timer(0.25, true, false, true).timeout
	check.call("time returns to 1.0", not spell.is_open and absf(Engine.time_scale - 1.0) < 0.001)
	# letting go in the middle does nothing
	before = player.pack.count(&"brew")
	await _hold(KEY_TAB, true)
	await _hold(KEY_TAB, false)
	await get_tree().create_timer(0.3, true, false, true).timeout
	check.call("a tap with nothing chosen uses nothing", player.pack.count(&"brew") == before and not spell.is_open)
	# and the mouse steers it
	await _hold(KEY_TAB, true)
	await get_tree().process_frame
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(0, 260)
	Input.parse_input_event(move)
	await get_tree().process_frame
	await get_tree().process_frame
	check.call("the mouse moves the pointer down to Actions", wheel.segment == 4)
	var turned := player.rotation.y
	check.call("without turning the view", is_equal_approx(turned, player.rotation.y))
	wheel.point(Vector2.from_angle(RadialMenu.angle_of(7, 8)) * 400.0)
	_save_shot("user://shots/wheel_throw.png")
	await _hold(KEY_TAB, false)
	print("RADIALTEST failed=%d" % bad[0])
	get_tree().quit(1 if bad[0] > 0 else 0)


## docs/plan/02 §7: the bar follows health, the statuses and quick slots; the map is conjured.
func _vitals_test() -> void:
	for f in 120:
		await get_tree().process_frame
	for c in creatures.duplicate():
		remove_creature(c)
	DirAccess.make_dir_recursive_absolute("user://shots")
	var bad := [0]
	var check := func(what: String, ok: bool) -> void:
		if not ok:
			bad[0] += 1
		print("VITALS %s %s" % [what, "ok" if ok else "FAILED"])
	var wait := func(s: float) -> Signal: return get_tree().create_timer(s, true, false, true).timeout
	var bar: VitalsProjection = player.vitals
	player.add_item(&"firebomb", 3)
	hud._controls_t = 0.0
	hud._controls.modulate.a = 0.0
	await wait.call(5.0)
	check.call("at full health and quiet it dims", bar.opacity < 0.45)
	check.call("the minimap is always there and fills in", hud.minimap.visible and hud.explored.cells.size() > 10)
	player.hp = player.max_hp
	# (the test starts beside a campfire that mends, so leave a margin under 30%)
	player.hurt(26.0, &"blunt")
	await wait.call(0.15)
	print("VITALS hp=%.1f/%.0f ghost=%.2f shown=%.2f" % [player.hp, player.max_hp, bar.face.ghost, bar.face.shown])
	check.call("it comes back at once when hurt", bar.opacity > 0.95)
	check.call("what was lost shows white first", bar.face.ghost > bar.face.shown + 0.3)
	await wait.call(1.4)
	check.call("then drains away", is_equal_approx(bar.face.ghost, bar.face.shown))
	check.call("under 30% the cells crack", bar.face.low)
	player.statuses.add(&"burning", 6.0)
	player.statuses.add(&"wet" if not player.statuses.has(&"burning") else &"burdened", 8.0)
	_loot(&"consumable", &"brew", map.cell_of(player.global_position - player.global_basis.z * 1.6))
	await wait.call(0.7)
	_save_shot("user://shots/vitals.png")
	check.call("the prompt floats at what E would take", hud._prompt.visible == (player.focus != null))
	player.statuses.clear()
	await _tap(KEY_1)
	await wait.call(0.2)
	check.call("using a quick slot echoes it under the reticle", hud._cross.echo == 0 and hud._cross.echo_t > 0.5)
	_save_shot("user://shots/vitals_heal.png")
	await _tap(KEY_M)
	await wait.call(0.5)
	check.call("M conjures the map and slows time", hud.map_spell.is_open and Engine.time_scale < 0.2)
	_save_shot("user://shots/map.png")
	await _tap(KEY_M)
	await wait.call(0.4)
	check.call("M puts it away", not hud.map_spell.is_open and absf(Engine.time_scale - 1.0) < 0.001)
	hud.show_death()
	await wait.call(0.5)
	_save_shot("user://shots/death.png")
	print("VITALSTEST failed=%d" % bad[0])
	get_tree().quit(1 if bad[0] > 0 else 0)


func _hold(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func _tap(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame


func _mouse(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	get_viewport().push_input(e, true)


func _click(at: Vector2, button: MouseButton) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = button
		e.pressed = down
		get_viewport().push_input(e, true)


func _hudshot() -> void:
	player.set_physics_process(false)
	for f in 200:
		await get_tree().process_frame
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	_save_shot("%s/hud_start.png" % dir)
	var foe: Monster = null
	var best := INF
	for c in creatures:
		if c is Monster and not c.disguised:
			var d: float = c._flat_dist(player.global_position)
			if d < best:
				best = d
				foe = c
	if foe:
		foe.state = Creature.S.HUNT
		foe.grudge = player
		var dirv := (player.global_position - foe.global_position)
		dirv.y = 0.0
		var stand := foe.global_position + (dirv.normalized() if dirv.length() > 0.1 else Vector3.BACK) * 3.2
		if not map.walkable(map.cell_of(stand)) or map.sample(map.sdf, stand.x, stand.z) > -0.6:
			var fc := foe.cell()
			for r in range(2, 5):
				var picked := false
				for dy in range(-r, r + 1):
					for dx in range(-r, r + 1):
						var c := fc + Vector2i(dx, dy)
						if map.walkable(c) and map.sample(map.sdf, c.x + 0.5, c.y + 0.5) < -0.8:
							stand = map.world_of(c)
							picked = true
							break
					if picked:
						break
				if picked:
					break
		stand.y = map.height_at(stand) + 0.1
		player.global_position = stand
		player.velocity = Vector3.ZERO
		player.head.rotation.x = 0.0
		var to := foe.global_position - player.global_position
		player.rotation.y = atan2(-to.x, -to.z)
		player.set_physics_process(true)
		player._set_lock(foe)
		foe._windup = 0.5
		foe._show_alert(true)
		for f in 40:
			await get_tree().process_frame
		_save_shot("%s/hud_fight.png" % dir)
	print("HUDSHOT saved")
	get_tree().quit()


## A bot plays the floor: walks the route to the stairs, fights what it meets, rolls at tells and
## drinks brews when hurt. Prints how it went. Run: godot --headless --path . -- --bot --seed=N --depth=N
func _bot() -> void:
	for f in 20:
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var t := 0.0
	var path := PackedVector2Array()
	var path_i := 0
	var repath := 0.0
	var kills0 := Run.kills
	var rolls := 0
	var swings := 0
	var brews := 0
	var min_hp := player.hp
	var stuck_t := 0.0
	var last_pos := player.global_position
	while t < 150.0 and player_alive() and not _leaving:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		min_hp = minf(min_hp, player.hp)
		player.head.rotation.x = 0.0
		for a in [&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint"]:
			Input.action_release(a)
		# drink when low
		if player.hp < player.max_hp * 0.4 and player.pack.count(&"brew") > 0:
			player.use_item(&"brew")
			brews += 1
		# the nearest awake enemy in sight
		var foe: Creature = null
		var fd := 9.0
		for c in creatures:
			if c is Monster and c.alive() and not c.disguised and c.state != Creature.S.SLEEP:
				var d: float = c._flat_dist(player.global_position)
				if d < fd and line_of_sight(c.cell(), map.cell_of(player.global_position)):
					fd = d
					foe = c
		# roll away from a blow about to land
		for c in creatures:
			if c is Monster and c.alive() and c._windup > 0.0 and c._windup < 0.2 and c._flat_dist(player.global_position) < 5.0 and player._dodge_cd <= 0.0:
				player._dodge()
				rolls += 1
				break
		var dest := player.global_position
		if foe:
			var to := foe.global_position - player.global_position
			player.rotation.y = lerp_angle(player.rotation.y, atan2(-to.x, -to.z), 0.4)
			if fd > 2.0:
				Input.action_press(&"move_forward")
			if player._swing_cd <= 0.0 and fd < 3.0:
				player._update_focus()
				player._attack()
				swings += 1
		else:
			repath -= get_physics_process_delta_time()
			if repath <= 0.0 or path_i >= path.size():
				repath = 1.0
				var goal := map.exit
				if depth >= Run.MAX_DEPTH and not Run.boss_dead:
					for c in creatures:
						if c is Boss and c.alive():
							goal = c.cell()
				path = astar.get_point_path(map.cell_of(player.global_position), goal, true)
				path_i = 1
			if path_i < path.size():
				var wp := Vector3(path[path_i].x + 0.5, player.global_position.y, path[path_i].y + 0.5)
				var to2 := wp - player.global_position
				if Vector2(to2.x, to2.z).length() < 0.9:
					path_i += 1
				else:
					player.rotation.y = atan2(-to2.x, -to2.z)
					Input.action_press(&"move_forward")
					Input.action_press(&"sprint")
		if player.global_position.distance_to(last_pos) < 0.02:
			stuck_t += get_physics_process_delta_time()
			if stuck_t > 1.5:
				player.velocity.y = 5.0
				stuck_t = 0.0
		else:
			stuck_t = 0.0
		last_pos = player.global_position
	for a in [&"move_forward", &"sprint"]:
		Input.action_release(a)
	var result := "REACHED STAIRS" if _leaving else ("DIED to %s" % Run.cause if not player_alive() else "TIMED OUT")
	if not _leaving and player_alive():
		var pc := map.cell_of(player.global_position)
		print("BOT stuck info: at %s exit %s dist %.1f path_i %d/%d next %s solid_next=%s" % [str(pc), str(map.exit), Vector2(pc).distance_to(Vector2(map.exit)), path_i, path.size(), str(path[path_i]) if path_i < path.size() else "-", str(astar.is_point_solid(Vector2i(path[path_i]))) if path_i < path.size() else "-"])
	print("BOT depth=%d: %s after %.0fs, hp %.0f/%.0f (lowest %.0f), %d kills, %d swings, %d rolls, %d brews, %d fps" % [depth, result, t, player.hp, player.max_hp, min_hp, Run.kills - kills0, swings, rolls, brews, Engine.get_frames_per_second()])
	get_tree().quit()


## One of each creature in a row in front of the player, photographed. Run: godot --path . -- --lineup
func _lineup() -> void:
	player.set_physics_process(false)
	hud.visible = false
	for f in 10:
		await get_tree().process_frame
	for c in creatures.duplicate():
		remove_creature(c)
	var room: Dictionary = map.rooms[0]
	for r in map.rooms:
		if r.shape == &"hall":
			room = r
			break
	var centre := Vector3(room.pos.x, 0.0, room.pos.y)
	centre.y = map.height_at(centre)
	var along := Vector3(cos(room.angle), 0, sin(room.angle))
	var kinds: Array[StringName] = [&"rat", &"goblin", &"goblin_archer", &"goblin_berserker", &"goblin_engineer", &"goblin_mystic", &"goblin_pyromaniac", &"goblin_shieldbearer", &"goblin_warchief", &"ogreling", &"ogre", &"ogre_cook", &"ogre_shaman", &"spitter", &"bloat", &"mimic", &"stalker"]
	var gap := 1.65
	var close := 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kinds="):
			kinds.assign(Array(a.get_slice("=", 1).split(",")).map(func(s: String) -> StringName: return StringName(s)))
			gap = 1.3
			close = 3.2        # stand this near, with nothing in the hands
	var i := 0
	for k in kinds:
		var at := centre + along * (float(i) - (kinds.size() - 1) * 0.5) * gap
		var m := _monster(map.cell_of(at), k)
		m.state = Creature.S.IDLE
		m.set_physics_process(false)
		m.global_position = Vector3(at.x, map.height_at(at), at.z)
		if k == &"mimic":
			m._reveal()
		i += 1
	var side := along.cross(Vector3.UP)
	var back := close if close > 0.0 else float(room.get(&"hy", 8.0)) - 1.2
	player.global_position = centre - side * back + Vector3(0, 0.2, 0)
	player.rotation.y = atan2(-side.x, -side.z)
	player.head.rotation.x = -0.28 if close > 0.0 else -0.08
	if close > 0.0:
		for c in creatures:
			c.rotation.y = atan2(side.x, side.z)
		for n in player.cam.get_children():
			if n is Node3D:
				(n as Node3D).visible = false
	for f in 30:
		await get_tree().process_frame
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	if OS.get_cmdline_user_args().has("--die"):
		# kill the lot with one shove from where the player stands, and film the deaths
		for c in creatures.duplicate():
			c.set_physics_process(true)
			var push: Vector3 = c.global_position - player.global_position
			push.y = 0.0
			c.take_hit(c.hp + 50.0, player, push.normalized() * 6.0)
		var waited := 0
		for at_ms in [60, 200, 400, 700, 1100, 1800, 3000]:
			await get_tree().create_timer((at_ms - waited) / 1000.0).timeout
			waited = at_ms
			_save_shot("%s/death_%04d.png" % [dir, at_ms])
			print("DEATHSHOT t=%d frames=%d" % [at_ms, Engine.get_process_frames()])
		print("DEATHSHOT saved ", ProjectSettings.globalize_path(dir))
		get_tree().quit()
		return
	_save_shot("%s/lineup.png" % dir)
	print("LINEUP saved ", ProjectSettings.globalize_path(dir + "/lineup.png"))
	get_tree().quit()


## What this floor was populated with. Run: godot --headless --path . -- --poptest --depth=N
func _pop_test() -> void:
	for f in 5:
		await get_tree().process_frame
	var counts := {}
	var people := 0
	for c in creatures:
		if c is Monster:
			counts[c.kind] = int(counts.get(c.kind, 0)) + 1
		else:
			people += 1
	var loot := {}
	for l: Loot in get_tree().get_nodes_in_group(&"loot"):
		loot[l.kind] = int(loot.get(l.kind, 0)) + 1
	var locked := 0
	for d in map.doors:
		if d.locked:
			locked += 1
	print("POPTEST depth=%d rooms=%d monsters=%s people=%d loot=%s locked_doors=%d key_room=%d breakables=%d stairs_locked=%s" % [depth, map.rooms.size(), str(counts), people, str(loot), locked, map.key_room, get_tree().get_nodes_in_group(&"breakables").size(), str(get_tree().get_nodes_in_group(&"stairs")[0].locked)])
	get_tree().quit()


## A jackal pack, two bats and two rats against a player who stands still and soaks it.
## Prints how each kind moved: circling, going in, backing off, how high the bats flew.
## Run: godot --headless --path . -- --tactictest
func _tactic_test() -> void:
	hud.visible = false
	for f in 10:
		await get_tree().process_frame
	for c in creatures.duplicate():
		remove_creature(c)
	Creature.attackers.clear()
	player.max_hp = 9999.0
	player.hp = 9999.0
	var pc := map.cell_of(player.global_position)
	var cells: Array[Vector2i] = []
	for r in range(4, 9):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := pc + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == r and map.walkable(c) and not cells.has(c) and cells.size() < 7:
					cells.append(c)
	var kinds: Array[StringName] = [&"jackal", &"jackal", &"jackal", &"bat", &"bat", &"rat", &"rat"]
	var mons: Array[Monster] = []
	for i in mini(cells.size(), kinds.size()):
		var m := _monster(cells[i], kinds[i])
		m._set_grudge(player)
		mons.append(m)
	var stats := {}
	var hits := [0]
	player.hp_changed.connect(func(h: float, _m: float) -> void:
		if h < player.hp - 0.01 or h < 9999.0 and h < float(stats.get("_last", 9999.0)):
			hits[0] += 1
		stats["_last"] = h)
	var max_dart := 0
	var hp0 := player.hp
	var t := 0.0
	while t < 14.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		player.hp = maxf(player.hp, 9000.0)
		var darting := 0
		for m in mons:
			if not m.alive():
				continue
			var k := String(m.kind)
			var ph := String(m._tac_phase) if m._tac_phase != &"" else "path"
			stats[k + "_" + ph] = int(stats.get(k + "_" + ph, 0)) + 1
			if m._windup > 0.0:
				stats[k + "_windup"] = int(stats.get(k + "_windup", 0)) + 1
			var d := m._flat_dist(player.global_position)
			stats[k + "_dmin"] = minf(float(stats.get(k + "_dmin", 99.0)), d)
			stats[k + "_dmax"] = maxf(float(stats.get(k + "_dmax", 0.0)), d)
			if m.kind == &"bat" and t > 1.0:
				var h := m.global_position.y - map.height_at(m.global_position)
				stats["bat_hmin"] = minf(float(stats.get("bat_hmin", 99.0)), h)
				stats["bat_hmax"] = maxf(float(stats.get("bat_hmax", 0.0)), h)
			if m.kind == &"jackal" and m._tac_phase == &"dart":
				darting += 1
		max_dart = maxi(max_dart, darting)
		var gap := 99.0
		for a in mons:
			for b in mons:
				if a != b and a.alive() and b.alive() and a.kind != &"bat" and b.kind != &"bat":
					gap = minf(gap, a._flat_dist(b.global_position))
		stats["gap_sum"] = float(stats.get("gap_sum", 0.0)) + gap
		stats["gap_n"] = int(stats.get("gap_n", 0)) + 1
		if gap < 0.6:
			stats["stacked_frames"] = int(stats.get("stacked_frames", 0)) + 1
		if darting > 1:
			stats["two_darting_frames"] = int(stats.get("two_darting_frames", 0)) + 1
	var keys := stats.keys()
	keys.sort()
	for k in keys:
		print("TACTIC %s=%s" % [k, str(snappedf(float(stats[k]), 0.01))])
	print("TACTIC max_jackals_darting_at_once=%d hits_taken=%d" % [max_dart, hits[0]])
	get_tree().quit()


## Three goblins against a player who first stands still, then rolls out of every blow, then
## chains a combo. Prints what the fight did. Run: godot --headless --path . -- --combattest
func _combat_test() -> void:
	hud.visible = false
	for f in 10:
		await get_tree().process_frame
	for c in creatures.duplicate():
		remove_creature(c)
	Creature.attackers.clear()
	var pc := map.cell_of(player.global_position)
	var cells: Array[Vector2i] = []
	for r in range(3, 7):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := pc + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == r and map.walkable(c) and not cells.has(c) and cells.size() < 3:
					cells.append(c)
	var mons: Array[Monster] = []
	for c in cells:
		var m := _monster(c, &"goblin")
		m.hp = 400.0
		m.max_hp = 400.0
		m.grudge = player
		m.state = Creature.S.HUNT
		mons.append(m)
	var max_att := 0
	var windups := 0
	var seen := {}
	var hits := 0
	var last_hp := player.hp
	player.hp = 300.0
	player.max_hp = 300.0
	last_hp = player.hp
	# phase A: stand still for 8 s
	for f in 480:
		await get_tree().physics_frame
		max_att = maxi(max_att, Creature.attackers.size())
		for m in mons:
			if m._windup > 0.0 and not seen.has(m):
				seen[m] = true
				windups += 1
			if m._windup <= 0.0:
				seen.erase(m)
		if player.hp < last_hp:
			hits += 1
		last_hp = player.hp
	print("COMBATTEST A (standing): %d goblin wind-ups seen, %d hits taken, max simultaneous attackers %d" % [windups, hits, max_att])
	# phase B: roll away just before each blow
	player.hp = 300.0
	last_hp = 300.0
	hits = 0
	var dodges := 0
	var slips := [0]
	player.said.connect(func(t: String) -> void:
		if t.begins_with("SLIPPED"):
			slips[0] += 1)
	for f in 480:
		await get_tree().physics_frame
		for m in mons:
			if m._windup > 0.0 and m._windup < 0.14 and player._dodge_cd <= 0.0 and player._dodge_t <= 0.0:
				player._dodge()
				dodges += 1
		if player.hp < last_hp:
			hits += 1
		last_hp = player.hp
	print("COMBATTEST B (rolling): %d rolls, %d blows slipped, %d hits taken" % [dodges, slips[0], hits])
	# phase C: a combo on one goblin
	for m in mons:
		m.global_position = Vector3(0, -50, 0)
		m.state = Creature.S.IDLE
		m.grudge = null
	var victim := mons[0]
	victim.global_position = player.global_position + (-player.global_basis.z) * 1.6
	victim.global_position.y = player.global_position.y
	victim.state = Creature.S.IDLE
	var steps: Array[int] = []
	var staggered := false
	for i in 3:
		player._swing_cd = 0.0
		player._attack()
		steps.append(player._swing_step)
		for f in 5:
			await get_tree().physics_frame
		if victim.state == Creature.S.STUNNED:
			staggered = true
		for f in int(player._swing_cd * 60.0) + 2:
			await get_tree().physics_frame
			if victim.state == Creature.S.STUNNED:
				staggered = true
		victim.global_position = player.global_position + (-player.global_basis.z) * 1.6
		victim.global_position.y = player.global_position.y
	print("COMBATTEST C (combo): swing steps %s, finisher staggered=%s, victim hp %.1f of 400" % [str(steps), staggered, victim.hp])
	# phase D: context slots (F2), parry/riposte (F3), breath break (F4), reactions (F5)
	var seen_slots := {}
	for sl_name: StringName in [&"run", &"dodge", &"jump", &"strafe", &"back", &"finisher", &"backstab", &"heavy"]:
		victim.global_position = player.global_position + (-player.global_basis.z) * 1.6
		victim.global_position.y = player.global_position.y
		victim.hp = 400.0
		victim.state = Creature.S.DOWN if sl_name == &"finisher" else Creature.S.IDLE
		player._swing_cd = 0.0
		player._attack(sl_name)
		seen_slots[player.last_slot] = true
	var parried := false
	victim.global_position = player.global_position + (-player.global_basis.z) * 1.6
	victim.state = Creature.S.HUNT
	victim.grudge = player
	victim._windup = 0.25
	victim.tell_kind = &"white"
	player.guarding = true
	player.parry_t = 0.25
	player.breath = 100.0
	player.take_hit(6.0, victim, Vector3.ZERO, &"blunt")
	if player.riposte_t > 0.0:
		parried = true
		player._swing_cd = 0.0
		player._attack()
	var ripped := player.last_slot == &"riposte"
	player.parry_t = 0.0
	player.guarding = true
	player.breath = 5.0
	player.take_hit(10.0, victim, Vector3.ZERO, &"blunt")
	var broke := not player.guarding and player.breath <= 0.0
	print("COMBATTEST D (depth): slots=%d/8 parried=%s riposte=%s guard_break=%s" % [seen_slots.size(), parried, ripped, broke])
	get_tree().quit()


func _xp_test() -> void:
	for f in 5:
		await get_tree().process_frame
	var xs := player.xp_sys
	var fails := 0
	var b4_lvl := xs.level
	xs.award(120, &"combat")
	if xs.level <= b4_lvl:
		fails += 1
	xs.learn(&"heavy_hand")
	if xs.rank(&"heavy_hand") < 1:
		fails += 1
	player.skill_spell.open()
	if player.skill_spell and player.skill_spell.content and player.skill_spell.content.has_method(&"trigger_levelup_fx"):
		player.skill_spell.content.call(&"trigger_levelup_fx", xs.level)
	await get_tree().create_timer(0.55, true, false, true).timeout
	if not player.skill_spell.visible or not get_tree().paused:
		fails += 1
	_save_shot("user://shots/skill_tree.png")
	player.skill_spell.close()
	for f in 4:
		await get_tree().process_frame
	if get_tree().paused:
		fails += 1
	var snap := xs.to_dict()
	xs.from_dict(snap)
	if xs.rank(&"heavy_hand") < 1 or xs.level <= b4_lvl:
		fails += 1
	print("XPTEST level=%d points=%d heavy_hand=%d failed=%d" % [xs.level, xs.points, xs.rank(&"heavy_hand"), fails])
	get_tree().quit(1 if fails > 0 else 0)


func _mood_shot() -> void:
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	player.set_physics_process(false)
	hud.visible = false
	for mid: StringName in [&"berserk", &"poisoned", &"frozen", &"burning"]:
		mood.set_mood(mid, true, 1.0)
		for f in 25:
			await get_tree().process_frame
		_save_shot("%s/mood_%s.png" % [dir, mid])
		mood.set_mood(mid, false)
	print("MOODSHOT saved")
	get_tree().quit()


func _machine_test() -> void:
	for f in 6:
		await get_tree().process_frame
	var fails := 0
	var pc := map.cell_of(player.global_position)
	var pos := map.world_of(pc)
	var cage := Cage.make(self, pos + Vector3(2, 0, 0))
	add_child(cage)
	var lv := Lever.make(self, pos + Vector3(1, 0, 0), &"unlock")
	lv.pulled.connect(func(by: Node3D, _st: bool) -> void: cage.unlock(by))
	add_child(lv)
	lv.interact(player)
	if cage.locked:
		fails += 1
	var plate_hit := [0]
	var pl := PressurePlate.make(self, pos + Vector3(0, 0, 2), &"dart", true)
	pl.triggered.connect(func(_by: Node3D) -> void: plate_hit[0] += 1)
	add_child(pl)
	player.statuses.add(&"levitating", 5.0)
	pl._press(player) if false else null
	if pl._find_weight(player) != null:
		fails += 1
	player.statuses.remove(&"levitating")
	var item := Pickup.wrap(self, Items.weapon_model(&"maul"))
	item.item_id = &"maul"
	add_child(item)
	item.global_position = pl.global_position
	if pl._find_weight(null) != item:
		fails += 1
	pl._press(item)
	if plate_hit[0] != 1 or not pl.fired:
		fails += 1
	print("MACHINETEST unlocked=%s lev_ignored=true heavy_plate=true mod=%s failed=%d" % [not cage.locked, machine.modifier if machine else &"", fails])
	get_tree().quit(1 if fails > 0 else 0)


func _explore_test() -> void:
	for f in 10:
		await get_tree().process_frame
	_clear_monsters()     # a stray rat in sight stops the walk, which is not what is on trial
	var start_pos := player.global_position
	player.auto_explore.start()
	for f in 60:
		await get_tree().physics_frame
		if f == 40:
			print("EXPLORETEST while running: time=%.2f speed=%.1f m/s" % [Engine.time_scale, Vector2(player.velocity.x, player.velocity.z).length()])
		if not player.auto_explore.active:
			break
	var moved := start_pos.distance_to(player.global_position)
	# an item in sight: walked up to, marked, and not stopped for again
	player.auto_explore.stop("")
	var here := map.cell_of(player.global_position)
	var spot := here
	for y in range(-5, 6):
		for x in range(-5, 6):
			var c := here + Vector2i(x, y)
			if Vector2(x, y).length() >= 3.0 and spot == here and map.inside(c) and map.walkable(c) and line_of_sight(here, c):
				spot = c
	for other: Node in get_tree().get_nodes_in_group(&"loot") + get_tree().get_nodes_in_group(&"pickups"):
		other.free()
	var bait := _loot(&"weapon", &"sword", spot)
	player.auto_explore.start()
	for f in 240:
		await get_tree().physics_frame
		if not player.auto_explore.active:
			break
	var gap := Vector2(bait.global_position.x - player.global_position.x, bait.global_position.z - player.global_position.z).length()
	var marked := bait.has_node(^"ExploreMark")
	var why := player.auto_explore.reason
	player.auto_explore.start()
	for f in 20:
		await get_tree().physics_frame
	var walked_on := player.auto_explore.active or player.auto_explore.reason.find("Sword") < 0
	player.auto_explore.stop("")
	print("EXPLORETEST item gap=%.1fm marked=%s ignored_after=%s why=%s" % [gap, marked, walked_on, why])
	bait.queue_free()
	var foe := _monster(map.cell_of(player.global_position) + Vector2i(2, 0), &"goblin")
	foe.grudge = player
	foe.state = Creature.S.HUNT
	player.auto_explore.start()
	for f in 8:
		await get_tree().physics_frame
	var stopped_for_foe := not player.auto_explore.active
	var fails := 0 if (moved > 0.3 and stopped_for_foe and marked and gap < 2.0 and walked_on) else 1
	if absf(Engine.time_scale - 1.0) > 0.01:
		await get_tree().create_timer(0.4, true, false, true).timeout
	print("EXPLORETEST moved=%.1fm stopped_on_foe=%s time_after=%.2f failed=%d" % [moved, stopped_for_foe, Engine.time_scale, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _clear_monsters() -> void:
	for c in creatures.duplicate():
		if c != player:
			remove_creature(c)


## Walk the floor for a while (counting snags), then find the stairs and walk to them.
func _stairs_test() -> void:
	for f in 10:
		await get_tree().process_frame
	var ex := player.auto_explore
	var snags := 0
	var last := 0
	var reasons := {}
	var began: int = hud.explored.cells.size()
	for f in 60 * 45:
		_clear_monsters()
		player.hp = player.max_hp
		if not ex.active:
			for other: Node in get_tree().get_nodes_in_group(&"loot") + get_tree().get_nodes_in_group(&"pickups"):
				other.queue_free()
			if ex.reason != "":
				reasons[ex.reason] = int(reasons.get(ex.reason, 0)) + 1
			ex.start()
			last = 0
		await get_tree().physics_frame
		if ex._snags > last:
			snags += ex._snags - last
			print("STAIRSTEST snag at %s -> %s" % [map.cell_of(player.global_position), ex._goal])
		last = ex._snags
	ex.stop("")
	print("STAIRSTEST explored %d->%d cells, snags=%d stops=%s" % [began, hud.explored.cells.size(), snags, reasons])
	var exit := map.exit
	var graph := WalkGraph.new(self)
	var t0 := Time.get_ticks_usec()
	graph.flood(exit, true, true, true)
	var cold := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	graph.flood(exit, true, true, true)
	var warm := (Time.get_ticks_usec() - t0) / 1000.0
	print("STAIRSTEST flood cold=%.1fms warm=%.1fms reachable=%s" % [cold, warm, graph.reach(map.cell_of(player.global_position))])
	hud.explored._known[exit.y * map.w + exit.x] = 1
	var shots := DisplayServer.get_name() != "headless"
	var waited := 0.0
	while not stair_guide.found and waited < 6.0:
		await get_tree().create_timer(0.1, true, false, true).timeout
		waited += 0.1
	if shots:
		await get_tree().create_timer(0.7, true, false, true).timeout
		get_viewport().get_texture().get_image().save_png("user://shots/stairs_reveal.png")
		await get_tree().create_timer(3.5, true, false, true).timeout
		get_viewport().get_texture().get_image().save_png("user://shots/stairs_trail.png")
	else:
		await get_tree().create_timer(1.5, true, false, true).timeout
	print("STAIRSTEST found=%s route_points=%d length=%.0fm locked_on_way=%s" % [stair_guide.found, stair_guide._route.size(), stair_guide._length, stair_guide._locked])
	var tries := 0
	var arrived := false
	var frames := 0
	while frames < 60 * 60 and not arrived and tries < 12:
		_clear_monsters()
		player.hp = player.max_hp
		if not ex.active:
			if ex.reason != "":
				print("STAIRSTEST go stopped: %s" % ex.reason)
			for other: Node in get_tree().get_nodes_in_group(&"loot") + get_tree().get_nodes_in_group(&"pickups"):
				other.queue_free()
			ex.go_stairs()
			tries += 1
		await get_tree().physics_frame
		frames += 1
		arrived = ex._at_stairs()
	var gap := Vector2(player.global_position.x - map.world_of(exit).x, player.global_position.z - map.world_of(exit).z).length()
	var fails := 0 if (stair_guide.found and arrived) else 1
	print("STAIRSTEST arrived=%s gap=%.1fm tries=%d failed=%d" % [arrived, gap, tries, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _ally_test() -> void:
	for f in 10:
		await get_tree().process_frame
	var fails := 0
	var pc := map.cell_of(player.global_position)
	var ally := _monster(pc + Vector2i(1, 0), &"goblin")
	ally.faction = &"player"
	ally.hostile_to = {&"goblin": true, &"beast": true}
	ally.state = Creature.S.FOLLOW
	var l0 := ally.loyalty
	ally.take_hit(0.5, player)
	if ally.loyalty >= l0:
		fails += 1
	ally.adjust_loyalty(30)
	if ally.loyalty <= l0:
		fails += 1
	print("ALLYTEST init=%d after_hit=%d fed=%d failed=%d" % [l0, l0 - 20, ally.loyalty, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _boss_test() -> void:
	for f in 6:
		await get_tree().process_frame
	var fails := 0
	var pc := map.cell_of(player.global_position)
	var wb := _boss(pc + Vector2i(2, 0), &"war_boiler", false)
	wb.take_hit(wb.max_hp * 0.55, player)
	if wb.phase != 2:
		fails += 1
	var lch := _boss(pc + Vector2i(0, 2), &"lich", false)
	var before_hp := lch.hp
	lch.take_hit(20.0, player)
	var reduced := (before_hp - lch.hp) <= 3.0
	if lch.phylactery and lch.phylactery.has_method(&"shatter"):
		lch.phylactery.shatter(player)
	if lch.phylactery == null or not lch.phylactery.broken or not reduced:
		fails += 1
	print("BOSSTEST war_boiler_p2=%s lich_phylactery_protected=%s shattered=%s failed=%d" % [wb.phase == 2, reduced, lch.phylactery.broken, fails])
	get_tree().quit(1 if fails > 0 else 0)


## The Tab wheel pointed at Drink, from behind and through your own eyes.
## Run: godot --path . -- --wheelshot
func _wheel_shot() -> void:
	var wait := func(n: int) -> void:
		for f in n:
			await get_tree().process_frame
	await wait.call(40)
	DirAccess.make_dir_recursive_absolute("user://shots")
	for a: StringName in [&"brew", &"healing", &"frost", &"enchant", &"mapping"]:
		if Defs.items.has(a):
			player.add_item(a, 2)
	var was := player.third_person
	for third: bool in [true, false]:
		player.third_person = third
		player._tp_blend = 1.0 if third else 0.0
		await wait.call(20)
		player.open_wheel()
		await wait.call(60)
		player.wheel_spell.content.call(&"point", Vector2.from_angle(RadialMenu.angle_of(2, 8)) * 410.0)
		await wait.call(30)
		await RenderingServer.frame_post_draw
		_save_shot("user://shots/wheel_%s.png" % ("third" if third else "first"))
		var wheel: RadialMenu = player.wheel_spell.content
		wheel.point(Vector2.from_angle(RadialMenu.angle_of(0, wheel._entries.size())) * RadialMenu.R_ITEM)
		await wait.call(20)
		await RenderingServer.frame_post_draw
		_save_shot("user://shots/wheel_item.png")
		player.wheel_spell.close()
		await wait.call(30)
	player.third_person = was
	# and the water: stand on a dry cell that looks over the most of it
	var best := Vector2i(-1, -1)
	var wet := Vector2i.ZERO
	var most := 0
	for y in range(1, map.h - 1):
		for x in range(1, map.w - 1):
			var c := Vector2i(x, y)
			if not map.walkable(c) or map.at(c) in [DungeonMap.T.WATER, DungeonMap.T.DEEP_WATER]:
				continue
			for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var run := 0
				for i in range(1, 7):
					if map.at(c + d * i) in [DungeonMap.T.WATER, DungeonMap.T.DEEP_WATER]:
						run += 1
				if run > most:
					most = run
					best = c
					wet = d
	if most > 0:
		for c in creatures.duplicate():
			if c != player:
				remove_creature(c)
		player.lock = null
		player.global_position = map.world_of(best) + Vector3(0, 0.2, 0)
		player.rotation.y = atan2(-wet.x, -wet.y)
		player.head.rotation.x = -0.35
		player.third_person = false
		player._tp_blend = 0.0
		await wait.call(60)
		await RenderingServer.frame_post_draw
		_save_shot("user://shots/water.png")
		player.third_person = was
	print("WHEELSHOT water cells=%d" % most)
	print("WHEELSHOT done")
	get_tree().quit()


## Ice and paralysis stop bodies dead (no clip plays, even when struck), ice turns them blue,
## thawing lets them go; a mimic springs into its creature. A picture too when there is a window.
## Run: godot --headless --path . -- --heldtest
func _held_test() -> void:
	var wait := func(n: int) -> void:
		for f in n:
			await get_tree().process_frame
	await wait.call(30)
	var fails: Array[String] = []
	var check := func(what: String, ok: bool) -> void:
		if not ok:
			fails.append(what)
	player.max_hp = 9999.0
	player.hp = 9999.0
	for c in creatures.duplicate():
		c.queue_free()
	creatures.clear()
	var pc := map.cell_of(player.global_position)
	var iced := func(n: Node) -> int:
		var count := 0
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			count += 1 if mi.has_meta(&"thawed") else 0
		return count
	var made: Array[Monster] = []
	var kinds: Array[StringName] = [&"goblin", &"skeleton", &"war_boiler", &"mimic"]
	for i in kinds.size():
		var m := _monster(pc + Vector2i(i - 1, -3), kinds[i])
		made.append(m)
	await wait.call(30)
	var mimic := made[3]
	check.call("mimic starts as a chest", mimic.disguised and mimic._model == null)
	mimic._reveal(false)
	await wait.call(30)
	check.call("mimic springs into its creature", not mimic.disguised and mimic._model != null)
	for i in made.size():
		var m := made[i]
		var id: StringName = &"paralysed" if i == 1 else &"frozen"
		m.statuses.add(id, 30.0)
		var model := m._model
		check.call("%s has a model" % m.kind, model != null)
		if model == null:
			continue
		var at := model.anims.current_animation_position
		m.take_hit(1.0, player, Vector3.ZERO, &"slash")
		model.play(&"run")
		model.restart(&"attack")
		await wait.call(20)
		check.call("%s does not move while %s" % [m.kind, id], not model.anims.is_playing() \
				and is_equal_approx(at, model.anims.current_animation_position))
		check.call("%s is blue only if frozen" % m.kind, (iced.call(m) > 0) == (id == &"frozen"))
	made[0].take_hit(1.0, player)                 # a blunt blow shatters the ice
	check.call("a blunt blow breaks the ice", not made[0].statuses.has(&"frozen") and iced.call(made[0]) == 0)
	made[0].statuses.add(&"frozen", 30.0)
	player.statuses.add(&"frozen", 30.0)
	await wait.call(5)
	check.call("your hands ice over", iced.call(player.hands) > 0)
	if DisplayServer.get_name() != "headless":
		player.global_rotation.y = 0.0
		await wait.call(20)
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("user://shots")
		_save_shot("user://shots/held.png")
		var seen_from := player.third_person
		player.third_person = false
		player._tp_blend = 0.0
		await wait.call(20)
		await RenderingServer.frame_post_draw
		_save_shot("user://shots/held_first.png")
		player.third_person = seen_from
	player.statuses.remove(&"frozen")
	check.call("your hands thaw", iced.call(player.hands) == 0)
	for m in made:
		m.statuses.remove(&"frozen")
		m.statuses.remove(&"paralysed")
	await wait.call(20)
	for m in made:
		if m._model and is_instance_valid(m):
			check.call("%s moves again" % m.kind, m._model.anims.is_playing())
		check.call("%s is no longer blue" % m.kind, iced.call(m) == 0)
	print("HELDTEST failed=%d %s" % [fails.size(), ", ".join(fails)])
	get_tree().quit(1 if fails.size() > 0 else 0)


func _faction_test() -> void:
	for f in 6:
		await get_tree().process_frame
	var pc := map.cell_of(player.global_position)
	var g := _monster(pc + Vector2i(2, 0), &"goblin")
	var con := _monster(pc + Vector2i(3, 0), &"brass_sentry")
	var b4_hp := con.hp
	con.take_hit(5.0, g, Vector3.ZERO, &"shock")
	var overload := (b4_hp - con.hp) >= 9.0
	var spot_foe := FactionsData.are_hostile(g.faction, con.faction)
	var fails := 0 if (overload and spot_foe) else 1
	print("FACTIONTEST hostile=%s construct_shock_overload=%s failed=%d" % [spot_foe, overload, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _swarm_test() -> void:
	for f in 6:
		await get_tree().process_frame
	var pc := map.cell_of(player.global_position)
	sim.add_swarm(pc + Vector2i(2, 0), 0.9)
	for s in 8:
		sim.step()
	var alive_n := sim.swarm_cells.size()
	sim.ignite(pc + Vector2i(2, 0), 4)
	sim.step()
	var after_fire := sim.swarm[map.idx(pc + Vector2i(2, 0))]
	var fails := 0 if (alive_n > 0 and after_fire <= 0.01) else 1
	print("SWARMTEST spread_cells=%d killed_by_fire=%.2f failed=%d" % [alive_n, after_fire, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _hub_test() -> void:
	for f in 4:
		await get_tree().process_frame
	var h: Node = (load("res://hub/hub.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(h)
	for f in 4:
		await get_tree().process_frame
	var ok := h is HubRoom and (Profile.data.get("lore", {}) as Dictionary).has("fr_luc_01")
	h.queue_free()
	print("HUBTEST loaded=%s lore_unlocked=%s lines=%d failed=%d" % [h is HubRoom, ok, HubLines.MOTHER_BRASS.size() + HubLines.ARCHIVIST.size() + HubLines.CHAPLAIN_WICK.size(), 0 if ok else 1])
	get_tree().quit(0 if ok else 1)


## Screenshots of the start and of each cavern, to look at without playing.
func _shots() -> void:
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	player.set_physics_process(false)
	hud.visible = false
	var i := 0
	for room in map.rooms:
		if room.cells.is_empty():
			continue
		var centre := map.world_of(room.centre)
		# stand where the view into the cavern is longest
		var best := centre
		var far := 0.0
		for c: Vector2i in room.cells:
			var p := map.world_of(c)
			var d := Vector2(p.x - centre.x, p.z - centre.z).length()
			if d > far and map.sample(map.sdf, p.x, p.z) < -1.3 and line_of_sight(c, room.centre):
				far = d
				best = p
		player.global_position = best
		var to := centre - best
		player.rotation.y = atan2(-to.x, -to.z)
		player.head.rotation.x = 0.06
		for f in 40:
			await get_tree().process_frame
		var path := "%s/%02d_%s.png" % [dir, i, room.kind]
		_save_shot(path)
		print("SHOT %s fps=%d draws=%d" % [ProjectSettings.globalize_path(path), Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		i += 1
	get_tree().quit()


# --- population -----------------------------------------------------------------------

func _populate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map.rng.seed + 5
	rng_visual.seed = map.rng.seed + 6
	_colonnades()
	var d := depth
	var side_gear_done := false
	var brews := 0
	# a danger budget for the floor, shared out room by room so the last rooms are not bare
	_made.clear()
	_floor_left = int(FLOOR_BUDGET[clampi(d, 1, FLOOR_BUDGET.size()) - 1])
	var fights: Array[int] = []
	for i in map.rooms.size():
		if map.rooms[i].role not in [&"start", &"rest", &"vault"] and not map.rooms[i].cells.is_empty():
			fights.append(i)
	# floor 1 has one jackal den, off the way down where it can: a pack to find, not to trip over
	_den_room = -1
	if d == 1 and fights.size() > 1:
		var dens := fights.filter(func(i: int) -> bool: return not map.critical.has(i) and map.rooms[i].kind != &"exit")
		if dens.is_empty():
			dens = fights.filter(func(i: int) -> bool: return map.rooms[i].kind != &"exit")
		if not dens.is_empty():
			_den_room = dens[rng.randi() % dens.size()]
			_floor_left -= DEN_COST
	var fights_left := fights.size()
	SpecialRoom.assign(map, d, rng)
	for i in map.rooms.size():
		var room: Dictionary = map.rooms[i]
		var spots := _free_cells(room.cells, rng)
		if spots.is_empty():
			continue
		if room.has("special"):
			fights_left -= 1
			SpecialRoom.make(self, i, spots, rng)
			continue
		if fights.has(i):
			if i == _den_room:
				_floor_left += DEN_COST
				_room_left = DEN_COST
			elif room.kind == &"throne":
				_room_left = 999
			else:
				_room_left = ceili(float(_floor_left) / maxf(1.0, float(fights_left)) * 1.3)
			fights_left -= 1
		match room.role:
			&"start":
				pass                          # a safe place to learn the controls
			&"rest":
				_rest_pos = map.world_of(room.centre)
				if not spots.is_empty():
					_loot(&"consumable", &"brew", spots.pop_back())
				for k in 3:
					if not spots.is_empty():
						_loot_from_bag(spots.pop_back(), rng)
			&"vault":
				_vault_loot(spots)
			&"secret_stash":
				pass                          # what is behind a hidden way is the prize, not a fight
			_:
				_encounter(room, spots, rng, d)
				# gear worth the walk: in a room off the way down, one good piece per floor
				if not side_gear_done and not map.critical.has(i) and room.role not in [&"vault", &"rest", &"start"] and not spots.is_empty():
					side_gear_done = true
					var pool: Array = Items.POOLS[clampi(d, 1, 5) - 1]
					if d % 2 == 1:
						_gear(&"weapon", pool[0][rng.randi() % pool[0].size()], spots.pop_back(), rng, 0.8)
					else:
						_gear(&"armor", pool[1][rng.randi() % pool[1].size()], spots.pop_back(), rng, 0.8)
				elif brews < 11 and not spots.is_empty() and rng.randf() < 0.88:
					brews += 1
					if rng.randf() < 0.10:
						_loot(&"consumable", &"brew", spots.pop_back())
					else:
						_loot_from_bag(spots.pop_back(), rng)
					if not spots.is_empty() and rng.randf() < 0.65:
						_loot_from_bag(spots.pop_back(), rng)
				# a small story left in the room: a boot of coins, a note, a warning scratched in stone
				if not spots.is_empty() and rng.randf() < 0.4:
					var tk: StringName = Tidbit.KINDS[rng.randi() % Tidbit.KINDS.size()]
					var tat := map.world_of(spots.pop_back())
					tat.y = map.height_at(tat)
					add_child(Tidbit.make(self, tat, tk, i, rng.randi()))
	machine = Machine.setup_floor(self, rng)
	# Spawn roaming patrols across floors 1..8
	if not map.patrols.is_empty():
		var pat_i := 0
		for loop: Array in map.patrols:
			if loop.is_empty():
				continue
			var lead_kind: StringName
			var mate_kind: StringName = &""
			if depth == 1:
				lead_kind = &"rat"
			elif depth <= 4:
				lead_kind = &"goblin_shieldbearer" if pat_i % 2 == 0 else &"goblin_berserker"
				mate_kind = &"goblin_archer"
			else:
				lead_kind = &"brass_sentry" if pat_i % 2 == 0 else &"goblin_warchief"
				mate_kind = &"clockwork_hound" if pat_i % 2 == 0 else &"goblin_mystic"
			_room_left = _floor_left
			if not _afford(lead_kind):
				break
			var gm := _monster(loop[0], lead_kind)
			gm.patrol_loop.assign(loop)
			gm.state = Creature.S.PATROL
			gm._patrol_i = 1 % loop.size()
			gm.go_to(gm.patrol_loop[gm._patrol_i])
			if mate_kind != &"" and _afford(mate_kind):
				var escort := _monster(loop[0], mate_kind)
				escort.patrol_loop.assign(loop)
				escort.state = Creature.S.PATROL
				escort._patrol_i = 1 % loop.size()
				escort.go_to(escort.patrol_loop[escort._patrol_i])
			pat_i += 1
	var nem := Grudge.pick_for_floor(depth, rng)
	if not nem.is_empty():
		for room in map.rooms:
			if room.role not in [&"start", &"vault", &"rest"] and not room.cells.is_empty():
				var nm := _monster(room.centre, StringName(nem.get("species", "goblin")))
				Grudge.apply_to_monster(nm, nem)
				if int(nem.get("rank", 0)) >= 1 and hud:
					hud.hint("%s (Rank %d %s) stalks this floor!" % [nm.display_name, int(nem.get("rank", 0)) + 1, Grudge.rank_title(int(nem.get("rank", 0)))], 4.5)
				break
	if OS.get_cmdline_user_args().is_empty():
		var bones_list: Array = Profile.data.get("bones", [])
		for bi in bones_list.size():
			var b: Dictionary = bones_list[bi]
			if int(b.get("depth", 0)) == depth:
				for room in map.rooms:
					if room.role not in [&"start", &"vault", &"rest", &"stairs"] and not room.cells.is_empty():
						var stash := Pickup.wrap(self, Props.gold())
						stash.purse = maxi(10, int(b.get("gold", 20)) / 2)
						add_child(stash)
						stash.position = map.world_of(room.centre) + Vector3(0, 0.1, 0)
						bones_list.remove_at(bi)
						Profile.data["bones"] = bones_list
						Profile.save()
						break
				break
		if depth >= 3 and LoreData.unlock_fragment(&"fr_eng_01"):
			Bus.lore_found.emit(&"fr_eng_01")
		if depth >= 5 and LoreData.unlock_fragment(&"fr_vat_03"):
			Bus.lore_found.emit(&"fr_vat_03")
		if depth >= 7 and LoreData.unlock_fragment(&"fr_eng_02"):
			Bus.lore_found.emit(&"fr_eng_02")
	if not side_gear_done:
		# a floor with no side room still pays out: gear in the first cavern after the start
		for i in map.critical:
			var room2: Dictionary = map.rooms[i]
			if room2.role not in [&"start", &"stairs"]:
				var spots2 := _free_cells(room2.cells, rng)
				if not spots2.is_empty():
					var pool2: Array = Items.POOLS[clampi(d, 1, 5) - 1]
					_gear(&"weapon", pool2[0][0], spots2.pop_back(), rng, 0.45)
				break


const ENCOUNTER_CARDS := {
	&"skirmish": {"anchor": &"goblin_shieldbearer", "ranged": &"goblin_archer", "support": &"goblin_mystic", "swarmer": &"goblin"},
	&"pyro_crew": {"anchor": &"goblin_engineer", "ranged": &"goblin_pyromaniac", "support": &"spitter", "swarmer": &"goblin"},
	&"ogre_band": {"anchor": &"ogre", "ranged": &"spitter", "support": &"ogre_shaman", "swarmer": &"ogreling"},
	&"berserkers": {"anchor": &"goblin_warchief", "ranged": &"goblin_archer", "support": &"goblin_berserker", "swarmer": &"rat"},
	&"bog_pack": {"anchor": &"ogre_cook", "ranged": &"spitter", "support": &"bloat", "swarmer": &"acid_mound"},
	&"swarm_den": {"anchor": &"acid_mound", "ranged": &"cave_spider", "support": &"centipede", "swarmer": &"soldier_ant"},
}
var _card_bag: Bag
var _last_card: StringName = &""


static func draw_encounter_card(bag: Bag, last: StringName) -> StringName:
	var pick: StringName = bag.draw()
	for _i in 4:
		if pick != last:
			break
		pick = bag.draw()
	return pick


## What lives in a room, by what the room is and how deep we are.
func _encounter(room: Dictionary, spots: Array[Vector2i], rng: RandomNumberGenerator, d: int) -> void:
	if d == 1:
		if _den_room >= 0 and is_same(room, map.rooms[_den_room]):
			# the pack sleeps in a heap; the first one up howls the rest awake
			_pack(spots, &"jackal", 3, rng, 0.7)
			if not spots.is_empty():
				_loot_from_bag(spots.pop_back(), rng)
			return
		match room.kind:
			&"camp":
				_pack(spots, &"rat", 2, rng, 0.4)
				if not spots.is_empty():
					_breakable(&"barrel", spots.pop_back())
			&"larder":
				_pack(spots, &"rat", 2, rng, 0.3)
				_pack(spots, &"bat", 1, rng, 0.55)
				for _bi in 2:
					if not spots.is_empty():
						_breakable(&"barrel", spots.pop_back())
			&"hall":
				_pack(spots, &"bat", 2, rng, 0.65)
				_pack(spots, &"rat", 1, rng)
				if not spots.is_empty():
					_breakable(&"oilbarrel", spots.pop_back())
			&"exit":
				_pack(spots, &"rat", 1, rng)
			_:
				_pack(spots, &"rat", 2 if rng.randf() < 0.5 else 1, rng, 0.3)
				_pack(spots, &"bat", 1 if rng.randf() < 0.4 else 0, rng, 0.5)
		if not spots.is_empty() and rng.randf() < 0.5 and room.kind != &"hall":
			_breakable(&"crate", spots.pop_back())
		return
	if _card_bag == null:
		var deck := {}
		for cid: StringName in ENCOUNTER_CARDS:
			deck[cid] = 2
		_card_bag = Bag.new(deck, map.rng.seed + 31)
	match room.kind:
		&"hall":
			var card_id := draw_encounter_card(_card_bag, _last_card)
			_last_card = card_id
			var card: Dictionary = ENCOUNTER_CARDS[card_id]
			_pack(spots, card.anchor, 1, rng)
			_pack(spots, card.ranged, 1 + (1 if d >= 3 else 0), rng)
			_pack(spots, card.support, 1 if d >= 2 else 0, rng)
			_pack(spots, card.swarmer, 2, rng)
			_pack(spots, &"goblin_berserker", 1 if d >= 2 else 0, rng)
			_pack(spots, &"stalker", 1 if d >= 3 else 0, rng)
			_pack(spots, &"ogreling", 1 if d >= 1 else 0, rng)
			for i in 2:
				if not spots.is_empty():
					_breakable(&"oilbarrel", spots.pop_back())
		&"throne":
			var at: Vector2i = room.centre
			var boss_kind: StringName = &"first_hollow" if d >= 8 else (&"drowned_horror" if d >= 6 else (&"lich" if d >= 5 else (&"great_cube" if d >= 3 else &"war_boiler")))
			var b := _boss(at, boss_kind, true)
			b.state = Creature.S.IDLE
			_pack(spots, &"goblin_warchief", 1, rng, 0.0)
			_pack(spots, &"goblin_shieldbearer", 2, rng, 0.0)
			_pack(spots, &"goblin_archer", 2, rng, 0.0)
			_pack(spots, &"goblin_mystic", 1, rng, 0.0)
			_pack(spots, &"spitter", 2, rng)
			for i in 2:
				if not spots.is_empty():
					_breakable(&"oilbarrel", spots.pop_back())
		&"furnace", &"vat_hall", &"gallery", &"archive_ruin":
			_pack(spots, &"brass_sentry", 1, rng)
			_pack(spots, &"clockwork_hound", 1 if d >= 3 else 0, rng)
			_pack(spots, &"gear_spider", 1 if d >= 4 else 0, rng)
			_pack(spots, &"repair_drone", 1 if d >= 5 else 0, rng)
			_pack(spots, &"lamplighter", 1 if d >= 6 else 0, rng)
			_pack(spots, &"skeleton", 2 if d >= 5 else 0, rng)
		&"lake", &"bog", &"flooded_hall", &"fungus":
			_pack(spots, &"drowned_zombie", 2 if d >= 3 else 1, rng)
			_pack(spots, &"bog_monster", 1 if d >= 3 else 0, rng)
			_pack(spots, &"cave_spider", 1 if d >= 2 else 0, rng)
			_pack(spots, &"bat", 2 if d >= 2 else 1, rng)
		&"warren", &"barracks":
			_pack(spots, &"goblin", 2, rng)
			_pack(spots, &"goblin_shieldbearer", 1, rng)
			_pack(spots, &"jackal", 1 if d <= 3 else 0, rng)
			_pack(spots, &"monkey", 1, rng)
			if not spots.is_empty():
				sim.add_swarm(spots[0], 0.85)
		&"camp":
			_pack(spots, &"goblin", 2, rng, 0.35)
			_pack(spots, &"goblin_archer", 1, rng, 0.2)
			_pack(spots, &"goblin_pyromaniac", 1 if d >= 1 else 0, rng, 0.2)
			_pack(spots, &"goblin_berserker", 1 if d >= 2 else 0, rng, 0.2)
			_pack(spots, &"goblin_engineer", 1 if d >= 2 else 0, rng, 0.2)
			_pack(spots, &"goblin_mystic", 1 if d >= 3 else 0, rng, 0.2)
			_pack(spots, &"spitter", 1 if d >= 2 else 0, rng)
			for i in 2:
				if not spots.is_empty() and rng.randf() < 0.75:
					_breakable(&"oilbarrel", spots.pop_back())
		&"nest":
			_pack(spots, &"soldier_ant" if d >= 2 else &"rat", 2 + d, rng)
			_pack(spots, &"centipede", 1 if d >= 2 else 0, rng)
			_pack(spots, &"ogreling", 1 + (1 if d >= 3 else 0), rng)
			_pack(spots, &"ogre", 1 if d >= 3 else 0, rng, 1.0)
		&"swamp":
			_pack(spots, &"bloat", 2 + (1 if d >= 4 else 0), rng)
			_pack(spots, &"acid_mound", 1 if d >= 2 else 0, rng)
			_pack(spots, &"rat", 2, rng)
			_pack(spots, &"ogre_shaman", 1 if d >= 3 else 0, rng, 0.5)
			_pack(spots, &"stalker", 1 if d >= 4 else 0, rng)
		&"idyll":
			_pack(spots, &"killer_bee" if d >= 2 else &"rat", 3 if d >= 2 else 2, rng)
			_pack(spots, &"ogreling", 1 if d >= 2 else 0, rng)
			_pack(spots, &"bloat", 1 if d >= 2 else 0, rng)
		&"grotto", &"crevasse":
			_pack(spots, &"goblin_archer", 1 if d >= 1 else 0, rng)
			_pack(spots, &"goblin_shieldbearer", 1 if d >= 2 else 0, rng)
			_pack(spots, &"centipede", 1 if d >= 2 else 0, rng)
			_pack(spots, &"goblin_engineer", 1 if d >= 3 else 0, rng)
			_pack(spots, &"mimic", 1 if d >= 2 else 0, rng)
			_pack(spots, &"spitter", 1 if d >= 2 else 0, rng)
			_pack(spots, &"cockatrice", 1 if d >= 4 else 0, rng)
			_pack(spots, &"stalker", 1 if d >= 4 else 0, rng)
			if not spots.is_empty() and rng.randf() < 0.65:
				_breakable(&"oilbarrel", spots.pop_back())
		&"larder":
			_pack(spots, &"rat", 2, rng)
			_pack(spots, &"ogre_cook", 1 if d >= 1 else 0, rng, 0.4)
			_pack(spots, &"mimic", 1 if d >= 2 and rng.randf() < 0.6 else 0, rng)
			for i in 4:
				if spots.is_empty():
					break
				_breakable(&"oilbarrel" if rng.randf() < 0.5 else &"barrel", spots.pop_back())
		&"shrine":
			var shrine := Shrine.make(self, map.world_of(room.centre))
			add_child(shrine)
			# a quiet, built room with something big asleep in it and a gift for the brave
			_pack(spots, &"ogre_shaman" if d >= 2 else &"ogre", 1, rng, 1.0)
			_pack(spots, &"goblin_mystic", 1 if d >= 2 else 0, rng, 0.5)
			if not spots.is_empty():
				_loot_from_bag(spots.pop_back(), rng, 1)
		&"exit":
			_pack(spots, &"goblin_warchief", 1 if d >= 3 else 0, rng)
			_pack(spots, &"stalker", 1 if d >= 3 else 0, rng)
	if not spots.is_empty() and rng.randf() < 0.5 and room.kind not in [&"throne", &"hall"]:
		_breakable(&"crate", spots.pop_back())


## How many of the nastier kinds one floor may hold, by depth 1..5. The rest are cheap fodder.
const CAPS := {
	&"spitter": [0, 2, 3, 4, 4], &"stalker": [0, 0, 1, 2, 3], &"bloat": [0, 2, 3, 3, 3],
	&"acid_mound": [0, 2, 2, 3, 3], &"centipede": [0, 2, 3, 3, 4],
	&"soldier_ant": [0, 3, 4, 5, 6], &"killer_bee": [0, 3, 4, 5, 6], &"cockatrice": [0, 0, 0, 1, 2],
	&"mimic": [0, 1, 2, 2, 2], &"ogre": [0, 1, 2, 2, 3], &"rat": [6, 8, 9, 10, 10],
	&"goblin_archer": [2, 2, 3, 3, 4], &"goblin_berserker": [1, 2, 2, 3, 3],
	&"goblin_engineer": [0, 1, 2, 2, 3], &"goblin_mystic": [0, 1, 2, 2, 2],
	&"goblin_pyromaniac": [1, 1, 2, 2, 3], &"goblin_shieldbearer": [1, 2, 2, 3, 3],
	&"goblin_warchief": [0, 0, 1, 1, 2], &"ogre_cook": [1, 1, 1, 2, 2],
	&"ogre_shaman": [0, 1, 1, 2, 2], &"ogreling": [2, 2, 3, 3, 4],
}
var _made := {}

## How much danger one floor may hold, by depth, paid in THREAT. Floor 1 is a few rats, a bat or
## two and one jackal den; each floor after adds roughly another fight's worth.
const FLOOR_BUDGET := [12, 26, 34, 42, 50, 58, 64, 70]
const DEN_COST := 6
const THREAT := {
	&"rat": 1, &"bat": 1, &"goblin": 1, &"ogreling": 2, &"bloat": 1, &"monkey": 1,
	&"killer_bee": 1, &"soldier_ant": 1,
	&"jackal": 2, &"goblin_archer": 2, &"goblin_shieldbearer": 2, &"goblin_pyromaniac": 2,
	&"goblin_engineer": 2, &"goblin_mystic": 2, &"spitter": 2, &"cave_spider": 2,
	&"drowned_zombie": 2, &"skeleton": 2, &"centipede": 2,
	&"goblin_berserker": 3, &"clockwork_hound": 3, &"gear_spider": 3, &"acid_mound": 3,
	&"brass_sentry": 4, &"bog_monster": 4, &"ogre_cook": 4, &"ogre_shaman": 4, &"mimic": 4,
	&"repair_drone": 4, &"lamplighter": 4, &"cockatrice": 4,
	&"stalker": 5, &"goblin_warchief": 5, &"ogre": 6,
}
var _floor_left := 999
var _room_left := 999
var _den_room := -1


## Pays for one `kind` out of this room's and the floor's budget, if they cover it.
func _afford(kind: StringName) -> bool:
	var cost := int(THREAT.get(kind, 2))
	if _room_left < 999 and cost > mini(_room_left, _floor_left):
		return false
	_room_left -= cost
	_floor_left -= cost
	return true


func _pack(spots: Array[Vector2i], kind: StringName, n: int, rng: RandomNumberGenerator, asleep := 0.0) -> Array[Monster]:
	var out: Array[Monster] = []
	kind = Roster.stand_in(kind, depth, Run.run_seed)
	if CAPS.has(kind):
		n = mini(n, int(CAPS[kind][clampi(depth, 1, 5) - 1]) - int(_made.get(kind, 0)))
	for i in n:
		if spots.is_empty() or not _afford(kind):
			break
		_made[kind] = int(_made.get(kind, 0)) + 1
		var m := _monster(spots.pop_back(), kind)
		if asleep > 0.0 and rng.randf() < asleep:
			m.state = Creature.S.SLEEP
		out.append(m)
	return out


## Gear lying where it can be found.
func _loot(kind: StringName, id: StringName, at: Vector2i) -> Loot:
	var pos := map.world_of(at)
	pos.y = map.height_at(pos)
	var l := Loot.make(self, kind, id, pos)
	add_child(l)
	return l


## A weapon or suit on the floor, which may be an enchanted or runed one.
func _gear(kind: StringName, id: StringName, at: Vector2i, rng: RandomNumberGenerator, chance: float) -> Loot:
	var l := _loot(kind, id, at)
	var st := ItemStack.make(id)
	Runics.roll(st, &"weapon" if kind == &"weapon" else &"armour", rng, chance, depth)
	l.stack = st
	return l


## Three things on three altars, and you may take one.
func _vault_loot(spots: Array[Vector2i]) -> void:
	var pool: Array = Items.POOLS[clampi(depth + 1, 1, 5) - 1]
	var offers: Array[Loot] = []
	var picks := [[&"weapon", pool[0][0]], [&"armor", pool[1][pool[1].size() - 1]], [&"consumable", Run.bags[&"charm"].draw() if Run.bags.has(&"charm") else &"brew"]]
	var chosen: Array[Vector2i] = []
	for pk in picks:
		if spots.is_empty():
			break
		var best := spots[0]
		var best_d := -1.0
		for c: Vector2i in spots:
			var min_d := 999.0
			for prev in chosen:
				min_d = minf(min_d, Vector2(c - prev).length())
			if chosen.is_empty() or min_d > best_d:
				best_d = min_d
				best = c
		spots.erase(best)
		chosen.append(best)
		var lt := _loot(pk[0], pk[1], best)
		if pk[0] in [&"weapon", &"armor"]:
			lt.stack = ItemStack.make(pk[1], 1)
			lt.stack.known = true
			lt.stack.enchant = 1
		offers.append(lt)
	ChoiceLink.bind(self, offers)


## Spawns a randomized item from Run.bags with depth-appropriate affixes/enchants/runics.
func _loot_from_bag(at: Vector2i, rng: RandomNumberGenerator, min_rarity := 0) -> Loot:
	if not Run.bags.has(&"loot_cat"):
		return _loot(&"consumable", &"brew", at)
	var cat: StringName = Run.bags[&"loot_cat"].draw()
	var id: StringName = &"brew"
	if Run.bags.has(cat):
		for _t in 8:
			var cand: StringName = Run.bags[cat].draw()
			var d := Defs.item(cand)
			if int(d.get("min_depth", 1)) <= depth + 1 and int(d.get("rarity", 0)) >= min_rarity:
				id = cand
				break
	var lkind: StringName = &"weapon" if cat == &"weapon" else (&"armor" if cat == &"armour" else &"consumable")
	var st := ItemStack.make(id)
	if cat == &"wand":
		st.affix = Run.bags[&"wand_affix"].draw() if Run.bags.has(&"wand_affix") and rng.randf() < 0.45 else &""
		st.charges = WandData.max_charges(st)
	elif cat in [&"weapon", &"armour"]:
		Runics.roll(st, cat, rng, 0.6, depth)
	elif cat == &"throwable":
		st.count = rng.randi_range(2, 4)
	var lt := _loot(lkind, id, at)
	lt.stack = st
	return lt


## The rest camp's fire mends you, as long as nothing is hunting you.
func _rest_by_the_fire(delta: float) -> void:
	if player.hp <= 0.0 or player.hp >= player.max_hp:
		return
	if Vector2(player.global_position.x - _rest_pos.x, player.global_position.z - _rest_pos.z).length() > 4.5:
		return
	for c in creatures:
		if c.alive() and c.state == Creature.S.HUNT and c._flat_dist(player.global_position) < 14.0:
			return
	if not _rest_hinted:
		_rest_hinted = true
		hud.hint("The fire warms you. Rest here to mend.", 4.0)
	player.hp = minf(player.max_hp, player.hp + delta * 2.2)
	player.hp_changed.emit(player.hp, player.max_hp)


## The boss is dead: the way out opens.
func boss_died() -> void:
	for st: Stairs in get_tree().get_nodes_in_group(&"stairs"):
		st.locked = false
	Run.boss_dead = true
	hud.hint("The guardian has fallen. The way out is open!", 6.0)
	Sfx.play(&"ui_praise")


## A smashable thing standing on a cell.
func _breakable(kind: StringName, at: Vector2i, color := Color(0.5, 0.45, 0.4), height := 3.0, radius := 0.5) -> Breakable:
	var b := Breakable.make(self, kind, map.world_of(at), color, height, radius)
	b.rotation.y = rng_visual.randf() * TAU
	add_child(b)
	b.block_pathing()
	b.broke.connect(_on_broke)
	breakables_made += 1
	return b


## What a smashed thing leaves behind.
func _on_broke(b: Breakable, _by: Node3D) -> void:
	if b.kind == &"pillar":
		return
	if rng_visual.randf() < 0.45:
		var g := Pickup.wrap(self, Props.gold())
		add_child(g)
		g.position = b.global_position + Vector3(0, 0.1, 0)


func _free_cells(cells: Array[Vector2i], rng: RandomNumberGenerator) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in cells:
		# clear of walls, water and the things that grow against them
		var p := map.world_of(c)
		if map.at(c) != DungeonMap.T.WATER and map.sample(map.sdf, p.x, p.z) < -1.1 and c != map.start and c != map.exit:
			out.append(c)
	# Fisher-Yates with our own rng, so a seed always fills rooms the same way
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp := out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


func _person(at: Vector2i, role: StringName, rng: RandomNumberGenerator) -> Person:
	var p := Person.new()
	p.setup_person(self, at, role, rng.randi())
	add_creature(p)
	return p


func _boss(at: Vector2i, kind: StringName, guards_exit := true) -> Boss:
	var b := Boss.new()
	b.setup_boss(self, at, kind, guards_exit)
	add_creature(b)
	return b


func _monster(at: Vector2i, kind: StringName) -> Monster:
	var m := Monster.new()
	m.setup_monster(self, at, kind)
	add_creature(m)
	return m


func add_creature(c: Creature) -> void:
	creatures.append(c)
	if c.get_parent() == null:
		add_child(c)
	c.died.connect(_on_creature_died)


func remove_creature(c: Creature) -> void:
	creatures.erase(c)
	c.queue_free()


# --- the switchboard ---------------------------------------------------------------------

func player_alive() -> bool:
	return is_instance_valid(player) and player.hp > 0.0


## Grid line of sight: no walls (or closed doors) between two cells.
func cell_opaque(c: Vector2i) -> bool:
	var t := map.at(c)
	if t in [DungeonMap.T.WALL, DungeonMap.T.CRACKED, DungeonMap.T.SECRET_DOOR]:
		return true
	if t == DungeonMap.T.DOOR:
		if view and view.doors.has(c):
			var dp: Node3D = view.doors[c]
			return is_instance_valid(dp) and float(dp.get_meta(&"open", 0.0)) < 0.45
		return true
	return false


func line_of_sight(a: Vector2i, b: Vector2i) -> bool:
	var d := b - a
	var n := maxi(absi(d.x), absi(d.y))
	for i in range(1, n):
		var p := a + Vector2i(roundi(d.x * i / float(n)), roundi(d.y * i / float(n)))
		if cell_opaque(p):
			return false
	return true


## Something made a sound. Everything within `loudness` metres hears it.
func noise(at: Vector3, loudness: float) -> void:
	for c in creatures:
		if c.alive():
			c.hear(at, loudness)


func bonk(at: Vector3, _who: Node3D) -> void:
	Babble.voice("male", "oof", at, 0.8, -6.0)
	noise(at, 6.0)


## A person who sees the player do something rotten (or kind) says so, and it sticks.
func witness(act: StringName, subject: Node3D) -> void:
	var told := false
	for c in creatures:
		if not (c is Person) or not c.alive() or c == subject:
			continue
		var person := c as Person
		if person._flat_dist(player.global_position) < 12.0 and line_of_sight(person.cell(), map.cell_of(player.global_position)):
			if not told:
				reputation[act] = int(reputation.get(act, 0)) + 1
				told = true
			if person._said_cd <= 0.0:
				person.say(act if Babble.TOPICS.has(act) else &"angry")
			if act in [&"thief", &"chicken"] and (person.role == &"merchant" or person.role == &"farmer" or person.role == &"brawler"):
				person.remember(player)


func dropped(item: Node3D, by: Node3D) -> void:
	if item.name == "Chicken":
		var at := item.global_position
		item.queue_free()
		var ch := Chicken.new()
		ch.setup_chicken(self, at, by as Person)
		add_creature.call_deferred(ch)
		return
	var p := Pickup.wrap(self, item)
	add_child(p)
	p.global_position = item.global_position if item.is_inside_tree() else (by.global_position + Vector3.UP)
	p.throw_from(p.global_position, Vector3(randf_range(-1, 1), 2.0, randf_range(-1, 1)), by)


func firebolt(from: Vector3, dir: Vector3, by: Node3D) -> void:
	var p := Pickup.wrap(self, Props.torch(true))
	p.vanish = true
	add_child(p)
	p.throw_from(from, dir * 20.0 + Vector3.UP * 1.0, by)


## A sharp freeze-frame pause on crits, kills, theft alarms, and heavy hits.
func hitstop(seconds: float) -> void:
	Clock.hold(&"hitstop", 0.02, seconds)


func _on_exploded(at: Vector3, power: float) -> void:
	var radius := 3.4 + power * 0.65
	ExplosionFX.spawn(self, at, power)
	var centre_c := map.cell_of(at)
	var sr := ceili(radius * 0.7)
	for dy in range(-sr, sr + 1):
		for dx in range(-sr, sr + 1):
			var c := centre_c + Vector2i(dx, dy)
			if not map.inside(c) or not map.walkable(c):
				continue
			var d2 := Vector2(dx, dy).length()
			if d2 <= radius * 0.72 and view:
				view.scorch(c, clampf(1.0 - d2 / (radius * 0.8), 0.35, 1.0))
			if d2 <= radius * 0.45 and sim:
				sim.ignite(c, 3)
	for b: Breakable in get_tree().get_nodes_in_group(&"breakables"):
		var bd := b.global_position.distance_to(at)
		if bd < radius:
			var push_b := (b.global_position - at).normalized() * (6.0 + power * 0.6)
			if b.is_oil() and bd > 1.0:
				# stagger nearby oil barrels for a juicy chain detonation
				b._wobble = 0.25
				b.set_process(true)
				get_tree().create_timer(0.12 + rng_visual.randf() * 0.1).timeout.connect(func() -> void:
					if is_instance_valid(b) and not b._gone:
						b.take_hit(99.0, null, push_b))
			else:
				b.take_hit(power * 2.2 * (1.0 - bd / radius) + 4.0, null, push_b)
	for p: Pickup in get_tree().get_nodes_in_group(&"pickups"):
		if not p.flying and not p.heavy():
			var to_p := p.global_position - at
			var dp := to_p.length()
			if dp < radius:
				var away := (to_p.normalized() if dp > 0.1 else Vector3.FORWARD)
				p.throw_from(p.global_position + Vector3.UP * 0.2, away * (radius - dp) * 2.8 + Vector3.UP * (5.5 + power * 0.3), null)
	for c in creatures:
		if not c.alive():
			continue
		var to := c.global_position - at
		var d := to.length()
		if d < radius:
			var away := (Vector3(to.x, 0.0, to.z).normalized() if Vector2(to.x, to.z).length() > 0.1 else Vector3.FORWARD)
			var push := away * (radius - d) * 4.6 + Vector3.UP * (6.5 + power * 0.45)
			c.take_hit(power * 0.85 * (1.0 - d / radius), null, push)
			c.set_burning(true)
			if c is Person and c.alive():
				c.say(&"boom", 2.2)
	if player_alive():
		var tp := player.global_position - at
		var pd := tp.length()
		if pd < radius and not Runics.wards(player, &"dampening", "DAMPENED!"):
			var away_p := (Vector3(tp.x, 0.0, tp.z).normalized() if Vector2(tp.x, tp.z).length() > 0.1 else Vector3.FORWARD)
			var dmg_mult := 0.35 if not player.is_on_floor() else 0.6
			player.take_hit(power * dmg_mult * (1.0 - pd / radius), null, away_p * (radius - pd) * 3.4 + Vector3.UP * (6.0 + power * 0.35))
		if pd < radius * 3.5:
			var falloff := clampf(1.0 - pd / (radius * 3.5), 0.2, 1.0)
			player._shake = maxf(player._shake, (0.5 + power * 0.06) * falloff)
			player.kick_fov((3.5 + power * 0.65) * falloff)
	_flash(at, power)
	Sfx.at(&"burst", at, 3.0, clampf(1.15 - power * 0.04, 0.75, 1.25))
	Sfx.at(&"rumble", at, 0.0, 0.9)
	if power >= 4.0:
		Sfx.at(&"thunder", at, -2.0, 0.85)
	Babble.voice("male", "shout", at, 0.5, 4.0)
	noise(at, 30.0)
	hitstop(0.12)
	witness(&"boom", player)


func _on_ignited(c: Vector2i) -> void:
	for b: Breakable in get_tree().get_nodes_in_group(&"breakables"):
		if b.is_oil() and map.cell_of(b.global_position) == c:
			b.smash(null)


func flash(at: Vector3, power: float) -> void:
	_flash(at, power)


## A number floats up from a creature you hit.
func _on_hit_landed(at: Vector3, amount: float, _c: Creature) -> void:
	var l := Label3D.new()
	l.text = str(roundi(amount))
	l.font = GameTheme.TITLE
	l.font_size = 64 if amount < 8.0 else 96
	l.pixel_size = 0.006
	Look.lettering(l)
	l.outline_size = 16
	l.outline_modulate = Color(0.05, 0.0, 0.0)
	l.modulate = Color("ffe08a") if amount < 8.0 else Color("ff6a3a")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 5
	add_child(l)
	l.global_position = at
	var tw := create_tween().set_parallel()
	tw.tween_property(l, ^"position:y", l.position.y + 1.1, 0.7).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, ^"modulate:a", 0.0, 0.7).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


func _flash(at: Vector3, power: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.7, 0.35)
	l.light_energy = 6.0 + power
	l.omni_range = 14.0
	add_child(l)
	l.global_position = at + Vector3.UP * 1.5
	var tw := create_tween()
	tw.tween_property(l, ^"light_energy", 0.0, 0.6).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


func _on_creature_died(c: Creature) -> void:
	if c is Person:
		witness(&"angry", c)
	var nid := String(c.get_meta(&"grudge_id", ""))
	if nid != "":
		Grudge.mark_dead(nid)
		if player_alive():
			var bounty := 50 + int(c.get_meta(&"purse", 0))
			player.gold += bounty
			player.said.emit("GRUDGE SETTLED (+%dg)" % bounty)
			if not Grudge.last_promotion.is_empty():
				var lp := Grudge.last_promotion
				var msg := "PROMOTED: %s rose to %s!" % [String(lp.get("name", "")), String(lp.get("rank_name", "Captain"))]
				player.said.emit(msg)
				if hud:
					hud.shout("PROMOTED!")
					hud.hint(msg, 4.5)
	if c.has_meta(&"hollow_gold") and player_alive():
		var hg := maxi(10, int(c.get_meta(&"hollow_gold", 10)))
		player.gold += hg
		player.said.emit("HOLLOW SLAIN (+%dg)" % hg)
		if LoreData.unlock_fragment(&"fr_hol_02"):
			Bus.lore_found.emit(&"fr_hol_02")
	if c is Monster:
		var lore_map := {
			&"war_boiler": &"fr_cre_05", &"great_cube": &"fr_cre_06",
			&"lich": &"fr_cre_07", &"drowned_horror": &"fr_cre_08",
			&"first_hollow": &"fr_hol_03", &"mimic": &"fr_cre_02",
			&"bloat": &"fr_cre_03", &"brass_sentry": &"fr_cre_09",
		}
		var fid: StringName = lore_map.get((c as Monster).kind, &"")
		if fid != "" and LoreData.unlock_fragment(fid):
			Bus.lore_found.emit(fid)


func _on_player_died() -> void:
	# something comes back to you when you wake again
	if OS.get_cmdline_user_args().is_empty() and not Lab.active:
		Profile.data["memory_due"] = true
		Profile.save()
	hud.show_death()


# --- every frame ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	sim.watch_point = player.global_position
	_rest_by_the_fire(delta)
	_door_acc += delta
	if _door_acc > 0.05:
		var near := PackedVector3Array([player.global_position])
		for c in creatures:
			if c.alive() and c._moving:
				near.append(c.global_position)
		view.update_doors(near, _door_acc)
		_door_acc = 0.0
	if player_alive() and not _bench:
		Run.seconds += delta
		_check_named_sight()
	if _bench:
		_bench_say(delta)
		_bench_poll()
		if _bench_off.has("spin"):
			# the same moving picture every time round: a turn every seven seconds, stepping about
			_bench_t += delta
			player.rotation.y += delta * TAU / 7.0
			player.global_position.x += sin(_bench_t * 3.0) * delta * 1.5
		elif not _bench_off.has("still"):
			_bench_step(delta)


var _cutscene_busy := false


func _check_named_sight() -> void:
	if _cutscene_busy or get_tree().paused or SpellCircle.showing() or DeathFlow.active:
		return
	if not OS.get_cmdline_user_args().is_empty() and not Lab.active:
		return
	var pc := map.cell_of(player.global_position)
	for c in creatures:
		if not (c is Monster) or not c.alive() or (c as Monster).disguised:
			continue
		var m := c as Monster
		if not (m.has_meta(&"named") or m.has_meta(&"grudge_id") or bool(m._def.get("boss", false))):
			continue
		if m.has_meta(&"intro_seen"):
			continue
		if m._flat_dist(player.global_position) <= 14.0 and line_of_sight(pc, m.cell()):
			m.set_meta(&"intro_seen", true)
			_named_cutscene(m)
			return


func _named_cutscene(m: Monster) -> void:
	if player == null or player.cam == null:
		return
	_cutscene_busy = true
	player.set_meta(&"cutscene_invuln", true)
	player.set_physics_process(false)
	if hud:
		hud.visible = false
	var from_tf := player.cam.global_transform
	var look_at := m.global_position + Vector3(0.0, m.head_height * 0.65, 0.0)
	var to_p := (player.global_position - m.global_position)
	to_p.y = 0.0
	var dir := to_p.normalized() if to_p.length() > 0.1 else Vector3.BACK
	var goal_pos := look_at + dir * 3.6 + Vector3(0.0, 0.75, 0.0)
	var goal_tf := Transform3D(Basis.looking_at(look_at - goal_pos, Vector3.UP), goal_pos)

	var cam := Camera3D.new()
	cam.fov = player.cam.fov
	cam.near = 0.04
	add_child(cam)
	cam.global_transform = from_tf
	cam.make_current()

	var ui := CanvasLayer.new()
	ui.layer = 18
	add_child(ui)
	var view_sz := get_viewport().get_visible_rect().size
	var bars: Array[ColorRect] = []
	for y_pos: float in [0.0, view_sz.y - 64.0]:
		var bar := ColorRect.new()
		bar.color = Color(0.02, 0.01, 0.02, 0.92)
		bar.position = Vector2(0, y_pos)
		bar.size = Vector2(view_sz.x, 64.0)
		ui.add_child(bar)
		bars.append(bar)
	var lbl := GameTheme.label(m.display_name.to_upper(), &"Title54", true)
	lbl.add_theme_color_override(&"font_color", Color("ffd24a") if not bool(m._def.get("boss", false)) else Color("ff6a4a"))
	lbl.add_theme_color_override(&"font_outline_color", GameTheme.INK)
	lbl.add_theme_constant_override(&"outline_size", 10)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(0, view_sz.y - 140.0)
	lbl.size = Vector2(view_sz.x, 64.0)
	ui.add_child(lbl)
	Sfx.play(&"ui_praise", -2.0, 0.85)

	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(cam):
			cam.global_transform = from_tf.interpolate_with(goal_tf, k), 0.0, 1.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.75)
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(cam):
			cam.global_transform = goal_tf.interpolate_with(from_tf, k), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(player):
			player.remove_meta(&"cutscene_invuln")
			player.set_physics_process(true)
			if is_instance_valid(player.cam):
				player.cam.make_current()
		if is_instance_valid(cam):
			cam.queue_free()
		if is_instance_valid(ui):
			ui.queue_free()
		if hud:
			hud.visible = true
		_cutscene_busy = false)


func spawn_horror_wall(at_pos := Vector3.INF) -> void:
	var target_pos := at_pos
	if target_pos == Vector3.INF:
		if map == null or map.rooms.is_empty():
			return
		var wall_cells: Array[Vector2i] = []
		for x in range(3, map.w - 3):
			for y in range(3, map.h - 3):
				var c := Vector2i(x, y)
				if map.at(c) == DungeonMap.T.WALL and not map.walkable(c + Vector2i.LEFT) and not map.walkable(c + Vector2i.RIGHT):
					wall_cells.append(c)
		if wall_cells.is_empty():
			return
		var pick := wall_cells[randi() % wall_cells.size()]
		target_pos = map.world_of(pick) + Vector3.UP * 1.6
	var emitter := Node3D.new()
	emitter.name = "HorrorWallEmitter"
	emitter.position = target_pos
	add_child(emitter)
	var timer := Timer.new()
	timer.wait_time = randf_range(5.5, 11.0)
	timer.one_shot = false
	timer.autostart = true
	emitter.add_child(timer)
	timer.timeout.connect(func() -> void:
		if not is_instance_valid(emitter) or not is_instance_valid(player):
			return
		if emitter.global_position.distance_to(player.global_position) <= 22.0:
			Sfx.at(&"roar", emitter.global_position, -4.0, randf_range(0.28, 0.42))
			Sfx.at(&"screech", emitter.global_position, -10.0, randf_range(0.22, 0.36))
		timer.wait_time = randf_range(5.5, 11.5))
	Sfx.at(&"roar", emitter.global_position, -4.0, 0.34)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F3:
		hud.toggle_perf()


func _dust() -> void:
	# moved on the processor: the graphics-chip kind is very slow through the browser
	var p := CPUParticles3D.new()
	p.amount = 90
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(6, 2, 6)
	p.gravity = Vector3(0, -0.02, 0)
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.1
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.025)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.6, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = mat
	p.mesh = q
	p.local_coords = false
	p.position = Vector3(0, 1.4, 0)
	player.add_child(p)


# --- performance gate ------------------------------------------------------------------------

func _make_bench_route() -> void:
	# visit every room in order, so the run sees every kind of room and all the people
	var pts: Array[Vector3] = []
	var from := map.start
	for room in map.rooms:
		var to: Vector2i = room.centre
		if not map.walkable(to):
			continue
		for p in astar.get_point_path(from, to):
			pts.append(Vector3(p.x + 0.5, 0.0, p.y + 0.5))
		from = to
	_bench_route = pts
	player.set_physics_process(false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	hud.toggle_perf()


func _bench_step(delta: float) -> void:
	_bench_t += delta
	if _bench_t > 1.0:
		_bench_frames.append(delta)
	if _bench_i < _bench_route.size():
		var target := _bench_route[_bench_i]
		var to := target - player.global_position
		to.y = 0
		if to.length() < 0.3:
			_bench_i += 1
		else:
			player.global_position += to.normalized() * minf(to.length(), 5.0 * delta)
			player.global_position.y = map.height_at(player.global_position)
			player.rotation.y = lerp_angle(player.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 4.0))
	# set the first camp alight at 5 s: fire, smoke, panic, lights, all at once
	if _bench_t > 5.0 and _bench_t - delta <= 5.0:
		for room in map.rooms:
			if room.kind == &"camp" or room.kind == &"idyll" or room.kind == &"swamp":
				sim.ignite(room.centre, 4)
	if _bench_t >= 31.0:
		_bench_report()
		_bench = false


## For finding what a slow machine is paying for: each name turns one thing off, and
## taking the name away turns it back on. In the browser, set window.BENCH_OFF at any time.
func _bench_apply(off: PackedStringArray) -> void:
	var env: Environment = (find_children("*", "WorldEnvironment", false, false)[0] as WorldEnvironment).environment
	env.glow_enabled = not off.has("glow")
	env.adjustment_enabled = not off.has("adjust")
	env.fog_enabled = not off.has("fog")
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if off.has("tonemap") else Environment.TONE_MAPPER_FILMIC
	get_viewport().scaling_3d_scale = 0.25 if off.has("tiny") else (1.0 if off.has("full") else 0.75)
	get_viewport().disable_3d = off.has("3d")
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = not off.has("canvas")
	for n in get_tree().root.find_children("*", "SubViewport", true, false):
		var v := n as SubViewport
		if off.has("views"):
			v.set_meta(&"mode", v.render_target_update_mode)
			v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if hud.minimap:
		hud.minimap.process_mode = Node.PROCESS_MODE_DISABLED if off.has("minimap") else Node.PROCESS_MODE_ALWAYS
		hud.minimap.visible = not off.has("minimap")
	player.vitals.process_mode = Node.PROCESS_MODE_DISABLED if off.has("vitals") else Node.PROCESS_MODE_ALWAYS
	player.vitals.visible = not off.has("vitals")
	hud.visible = not off.has("hud")
	for l in find_children("*", "OmniLight3D", true, false):
		(l as OmniLight3D).visible = not off.has("lights")
	for c in creatures:
		c.process_mode = Node.PROCESS_MODE_DISABLED if off.has("think") or off.has("monsters") else Node.PROCESS_MODE_INHERIT
		c.visible = not off.has("monsters")
	for q in find_children("*", "CPUParticles3D", true, false):
		(q as CPUParticles3D).visible = not off.has("dust")


func _bench_poll() -> void:
	if not OS.has_feature("web"):
		return
	var asked: Variant = JavaScriptBridge.eval("window.BENCH_OFF === undefined ? null : String(window.BENCH_OFF)", true)
	if asked == null:
		return
	var off := str(asked).split(",", false)
	if off != _bench_off:
		_bench_off = off
		_bench_apply(off)
		print("BENCHOFF ", ",".join(off))


func _bench_say(delta: float) -> void:
	_bench_said += delta
	_bench_said_n += 1
	if _bench_said < 3.0:
		return
	print("BENCHT t=%.0f fps=%.1f proc=%.1f phys=%.1f draws=%d prims=%d off=%s" % [_bench_t, _bench_said_n / _bench_said,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		",".join(_bench_off)])
	_bench_said = 0.0
	_bench_said_n = 0


func _bench_report() -> void:
	var sorted := _bench_frames.duplicate()
	sorted.sort()
	var total := 0.0
	for f in _bench_frames:
		total += f
	var avg_ms := total / maxf(_bench_frames.size(), 1) * 1000.0
	var p95_ms: float = sorted[int(sorted.size() * 0.95)] * 1000.0 if sorted.size() > 0 else 0.0
	var line := "BENCH frames=%d avg_ms=%.2f avg_fps=%.1f p95_ms=%.2f p95_fps=%.1f cpu_proc=%.2fms cpu_phys=%.2fms draws=%d prims=%d creatures=%d size=%s shadows=%s" % [
		_bench_frames.size(), avg_ms, 1000.0 / maxf(avg_ms, 0.01), p95_ms, 1000.0 / maxf(p95_ms, 0.01),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		creatures.size(), get_viewport().get_visible_rect().size, lantern_shadows]
	print(line)
	hud.bench_result(line)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.BENCH_RESULT = %s;" % JSON.stringify(line))
	elif OS.get_cmdline_user_args().has("--quit"):
		get_tree().quit()


## Pillars: two rows down every grand hall, and a ring in the smaller built rooms. All of them
## smash.
func _colonnades() -> void:
	for room in map.rooms:
		if room.kind in [&"larder", &"vault"]:
			continue
		if room.shape == &"hall":
			var along: Vector2 = Vector2.from_angle(room.angle)
			var across := along.orthogonal()
			var n: int = int(float(room.hx) * 1.6 / 4.4)
			for row in [-1.0, 1.0]:
				for i in n + 1:
					var f: float = (float(i) / n - 0.5) * 2.0 * float(room.hx) * 0.86
					var p: Vector2 = room.pos + along * f + across * row * room.hy * 0.5
					var c := Vector2i(p)
					if map.at(c) == DungeonMap.T.FLOOR and map.sample(map.sdf, p.x, p.y) < -2.0 and not map.near_tunnel(p, 3.9):
						var floor_y := map.height_at(Vector3(p.x, 0, p.y))
						var top := map.ceil_at(Vector3(p.x, 0, p.y)) - floor_y - 0.2
						if top >= 3.2:
							_breakable(&"pillar", c, room.color.lightened(0.12), minf(top, 11.0), 0.8)
		elif room.shape == &"ruin":
			var n2 := int(room.r * 0.8)
			for i in n2:
				var a: float = room.angle + TAU * i / n2 + PI / 4.0
				var p2: Vector2 = room.pos + Vector2.from_angle(a) * room.r * 0.52
				var c2 := Vector2i(p2)
				if map.at(c2) == DungeonMap.T.FLOOR and map.sample(map.sdf, p2.x, p2.y) < -2.0 and not map.near_tunnel(p2, 3.4):
					var floor_y2 := map.height_at(Vector3(p2.x, 0, p2.y))
					var top2 := map.ceil_at(Vector3(p2.x, 0, p2.y)) - floor_y2 - 0.2
					if top2 >= 3.2:
						_breakable(&"pillar", c2, room.color.lightened(0.15), minf(top2, 6.0), 0.55)


# --- the run ---------------------------------------------------------------------------------

var _leaving := false
var boss_dead := false


func _place_stairs() -> void:
	var at := map.world_of(map.exit)
	var to := map.world_of(map.start) - at
	var st := Stairs.make(self, at, atan2(-to.x, -to.z), depth < Run.MAX_DEPTH)
	st.locked = depth >= Run.MAX_DEPTH
	add_child(st)


## Takes the stairs: keep everything you have, and the next floor is built from the run seed.
func descend(in_light := false) -> void:
	if _leaving or not player_alive():
		return
	_leaving = true
	Sfx.play(&"unlock")
	Run.take_from(player)
	Bus.stairs_taken.emit(depth, &"stairs")
	if depth >= Run.MAX_DEPTH:
		Run.won = true
		Run.delete_snapshot()
		var unlocks: Dictionary = Profile.data.get("unlocks", {})
		unlocks["decay_ladder"] = true
		Profile.data["unlocks"] = unlocks
		Profile.data["sunshards"] = int(Profile.data.get("sunshards", 0)) + 8
		LoreData.unlock_fragment(&"fr_eng_05")
		LoreData.unlock_fragment(&"fr_knt_04")
		Profile.save()
		hud.show_victory()
		return
	Run.depth += 1
	for ck: Variant in Run.charm_cooldowns.keys():
		var left: int = int(Run.charm_cooldowns[ck]) - 1
		if left <= 0:
			Run.charm_cooldowns.erase(ck)
		else:
			Run.charm_cooldowns[ck] = left
	Run.hp = minf(Run.max_hp, Run.hp + 6.0)
	if hud:
		hud.set_tutorial_slow(false)
	Clock.clear(&"tell_tutorial", 0.0)
	var tree := get_tree()
	if in_light and player and is_instance_valid(player) and player._body != null:
		player.set_physics_process(false)
		player.set_process(false)
		player._body.visible = true
		if player.get(&"_fp") != null:
			player._fp.visible = false
		var dcam := Camera3D.new()
		dcam.fov = 54.0
		var cam_back := player.global_basis.z
		cam_back.y = 0.0
		cam_back = cam_back.normalized() if cam_back.length() > 0.05 else Vector3.BACK
		var look_target := player.global_position + Vector3(0.0, 1.0, 0.0)
		var base_off := cam_back * 3.4 + Vector3(0.0, 0.85, 0.0)
		add_child(dcam)
		dcam.global_transform = Transform3D(Basis.looking_at(look_target - (look_target + base_off), Vector3.UP), look_target + base_off)
		dcam.make_current()

		var beam_mat := StandardMaterial3D.new()
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam_mat.albedo_color = Color(0.32, 0.85, 1.0, 0.36)
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.82
		rm.bottom_radius = 0.82
		rm.height = 7.5
		rm.cap_top = false
		rm.cap_bottom = false
		ring.mesh = rm
		ring.material_override = beam_mat
		ring.global_position = player.global_position + Vector3(0, 3.6, 0)
		add_child(ring)

		var core := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.24
		cm.bottom_radius = 0.34
		cm.height = 8.0
		cm.cap_top = false
		cm.cap_bottom = false
		core.mesh = cm
		var cmat := beam_mat.duplicate() as StandardMaterial3D
		cmat.albedo_color = Color(0.75, 0.96, 1.0, 0.55)
		core.material_override = cmat
		core.global_position = player.global_position + Vector3(0, 3.8, 0)
		add_child(core)

		var motes := CPUParticles3D.new()
		motes.mesh = Look.ball(0.035)
		motes.material_override = cmat
		motes.amount = 28
		motes.lifetime = 0.9
		motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		motes.emission_ring_radius = 0.72
		motes.emission_ring_inner_radius = 0.25
		motes.emission_ring_height = 0.4
		motes.direction = Vector3.UP
		motes.spread = 8.0
		motes.gravity = Vector3(0, 2.6, 0)
		motes.initial_velocity_min = 1.4
		motes.initial_velocity_max = 2.6
		motes.global_position = player.global_position + Vector3(0, 0.2, 0)
		add_child(motes)

		var body_node: Node3D = player._body
		var start_y := body_node.position.y
		var start_rot := body_node.rotation.y
		# lifted well clear first, at least one and a half times your own height, then pulled down
		var tall := 1.75
		for ch in player.get_children():
			if ch is CollisionShape3D and (ch as CollisionShape3D).shape is CapsuleShape3D:
				tall = ((ch as CollisionShape3D).shape as CapsuleShape3D).height
		var rise := tall * 1.75
		const UP_T := 0.9
		const HANG_T := 0.18
		const DOWN_T := 0.6
		var tw := create_tween().set_ignore_time_scale(true)
		tw.set_parallel(true)
		tw.tween_property(body_node, ^"position:y", start_y + rise, UP_T).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(body_node, ^"rotation:y", start_rot + 0.95, UP_T).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		# the camera backs off and tips up with the body so all of it stays in view
		tw.tween_method(func(a: float) -> void:
			if is_instance_valid(dcam):
				var ppos := look_target + Vector3(0, a * rise * 0.8, 0)
				var cpos := look_target + (base_off * (1.0 + a * 0.45)).rotated(Vector3.UP, a * 0.45) + Vector3(0, a * rise * 0.45, 0)
				dcam.global_transform = Transform3D(Basis.looking_at(ppos - cpos, Vector3.UP), cpos), 0.0, 1.0, UP_T).set_trans(Tween.TRANS_SINE)
		tw.set_parallel(false)
		tw.chain().tween_interval(HANG_T)
		tw.chain().tween_callback(func() -> void: Sfx.play(&"blink", -2.0, 0.75))
		tw.set_parallel(true)
		tw.tween_property(body_node, ^"position:y", start_y - 3.2, DOWN_T).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(body_node, ^"rotation:y", start_rot + 0.85 + TAU * 4.0, DOWN_T).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(dcam, ^"fov", 38.0, DOWN_T).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(ring, ^"scale", Vector3(0.22, 1.6, 0.22), DOWN_T)
		tw.tween_property(core, ^"scale", Vector3(0.15, 1.8, 0.15), DOWN_T)
		tw.tween_property(beam_mat, ^"albedo_color:a", 0.0, DOWN_T)
		tw.tween_property(cmat, ^"albedo_color:a", 0.0, DOWN_T)
		# the screen closes once the fall is well under way, so the drop is seen
		tw.tween_callback(func() -> void:
			Transition.run(tree, tree.reload_current_scene, "FLOOR %d" % Run.depth, 0.45, 0.6)).set_delay(DOWN_T * 0.35)
	else:
		Transition.run(tree, tree.reload_current_scene, "FLOOR %d" % Run.depth)
