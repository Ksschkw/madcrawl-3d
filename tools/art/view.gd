extends SceneTree
## Contact sheet of one creature model in several poses.
##   godot --path . --resolution 1600x900 --script res://tools/art/view.gd -- <id> [out.png]

const POSES := [["idle", 0.5], ["walk", 0.4], ["run", 0.2], ["guard", 0.5], ["attack", -1.0],
	["slash", -1.0], ["heavy", -1.0], ["throw", -1.0], ["hit", 0.3], ["stagger", 0.9],
	["block", 1.0], ["cheer", 2.0], ["knockdown", -2.0], ["death", -2.0], ["getup", 1.0], ["idle", 2.0]]
const COLS := 8


func _init() -> void:
	_run()


## A biped, or a rigged static creature (tools/art/rig_static.py) shown 1.4 m tall.
func _make(id: StringName) -> CreatureModel:
	var m := CreatureModel.make(id)
	var path := "res://creatures/models/static/%s.glb" % id
	if m == null and ResourceLoader.exists(path):
		var scene: Node3D = (load(path) as PackedScene).instantiate()
		scene.rotation.y = PI
		m = CreatureModel.from_rigged(id, scene, 1.4)
		if m:
			m.scale = Vector3.ONE * 1.4
	return m


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var id := StringName(args[0])
	var out: String = args[1] if args.size() > 1 else "user://view.png"
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.34, 0.38)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.6)
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.5, 0)
	stage.add_child(sun)
	var h := 1.0
	var models: Array = []
	for i in POSES.size():
		var m := _make(id)
		if m == null:
			print("VIEW no model ", id)
			quit(1)
			return
		h = m.height
		stage.add_child(m)
		# facing the camera, a touch turned
		m.rotation.y = PI + 0.35
		m.position = Vector3((i % COLS - (COLS - 1) * 0.5) * h * 1.15, (1 - i / COLS) * h * 1.45, 0)
		models.append(m)
	await process_frame
	for i in POSES.size():
		var m: CreatureModel = models[i]
		var clip: String = POSES[i][0]
		var at: float = POSES[i][1]
		if not m.anims.has_animation(clip):
			clip = "idle"
		var a := m.anims.get_animation(clip)
		if at == -1.0:
			at = a.get_meta(&"hit_at", a.length * 0.5)
		elif at < 0.0:
			at = a.length
		m.anims.play(clip, 0.0)
		m.anims.seek(minf(at, a.length), true)
		m.anims.pause()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = h * 3.4
	cam.position = Vector3(0, h * 1.35, 20)
	stage.add_child(cam)
	cam.make_current()
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("VIEW saved ", out)
	quit()
