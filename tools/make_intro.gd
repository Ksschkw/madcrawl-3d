extends Node
## Photographs the IntroCave for the web page's opening, and writes the pictures and the story's
## words into web/shell.html. Run again after changing either:
##   godot --path . --position -20000,-20000 --audio-driver Dummy -- --introrender

const SHELL := "res://web/shell.html"
const BEGIN := "/*INTRO_DATA_BEGIN*/"
const END := "/*INTRO_DATA_END*/"


func _ready() -> void:
	var port := SubViewport.new()
	port.own_world_3d = true
	port.size = Vector2i(1120, 630)
	port.msaa_3d = Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(port)
	var cave := IntroCave.new()
	port.add_child(cave)
	DirAccess.make_dir_recursive_absolute("user://shots")
	var stills: Array[String] = []
	var total := 0
	for i in IntroCave.STATIONS:
		cave.jump(i)
		for f in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := port.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png("user://shots/story_%d.png" % i)
		var webp := img.save_webp_to_buffer(true, 0.76)
		total += webp.size()
		stills.append(Marshalls.raw_to_base64(webp))
	var data := JSON.stringify({
		"lines": Story.INTRO,
		"stills": stills,
		"sound": Marshalls.raw_to_base64(FileAccess.get_file_as_bytes("res://assets/sfx/amb_night.ogg")),
	})
	var page := FileAccess.get_file_as_string(SHELL)
	var from := page.find(BEGIN)
	var to := page.find(END)
	if from < 0 or to < 0:
		push_error("INTRO: the markers are gone from " + SHELL)
	else:
		var out := FileAccess.open(SHELL, FileAccess.WRITE)
		out.store_string(page.substr(0, from + BEGIN.length()) + data + page.substr(to))
		out.close()
		print("INTRO wrote %d stills, %d KB of pictures" % [stills.size(), total / 1024])
	get_tree().quit()
