extends SceneTree
## Several creature models side by side, all at one scale, standing idle.
##   godot --path . --resolution 1600x900 --script res://tools/art/view_all.gd -- out.png id [id ...]
## With "heads" among the ids: a close-up row of faces, to check where the eyes sit.

const COLS := 6


func _init() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var ids := Array(args.slice(1))
	var heads := ids.has("heads")
	ids.erase("heads")
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.36, 0.38, 0.42)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.65, 0.65, 0.7)
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.4, 0)
	stage.add_child(sun)
	var made: Array[CreatureModel] = []
	var tall := 1.0
	for id: String in ids:
		var m := CreatureModel.make(StringName(id))
		if m == null:
			print("VIEW no model ", id)
			continue
		made.append(m)
		tall = maxf(tall, m.height)
	var rows := ceili(made.size() / float(COLS))
	var cell := Vector2(tall * 0.95, tall * 1.15)
	for i in made.size():
		var m := made[i]
		stage.add_child(m)
		m.rotation.y = PI + 0.25
		m.position = Vector3((i % COLS - (COLS - 1) * 0.5) * cell.x, (rows - 1 - i / COLS) * cell.y, 0)
	await process_frame
	for m in made:
		m.anims.play(&"idle", 0.0)
		m.anims.seek(0.5, true)
		m.anims.pause()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = cell.x * COLS
	cam.position = Vector3(0, rows * cell.y * 0.5 - tall * 0.06, 20)
	stage.add_child(cam)
	cam.make_current()
	if heads:
		# one head per column, each model sunk so that its eyes are at height 0
		var wide := 1.1
		for i in made.size():
			var meta: Dictionary = (load("res://creatures/models/%s.json" % ids[i]) as JSON).data
			made[i].position = Vector3((i - (made.size() - 1) * 0.5) * wide, -float(meta.eyes[0][1]), 0)
		cam.size = wide * made.size()
		cam.position = Vector3(0, 0, 20)
		# straight on and unposed, to judge the placement itself
		for m in made:
			m.rotation.y = PI
			m.anims.stop()
			(m.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).reset_bone_poses()
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("VIEW saved ", out, " models=", made.size())
	quit()
