class_name ExploreBanner
extends Control
## Shown while the Knight walks on their own: a brass compass turning, a torn red pennant saying
## where to, and the key that stops it. It bobs, so it reads as something happening. `asking`
## is the same pennant waiting for a second X before it sets off for the stairs.

var heading := "EXPLORING"
var pace := 1.8
var asking := false
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(440, 92)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta / maxf(Engine.time_scale, 0.01)
	queue_redraw()


func _draw() -> void:
	var mid := size * 0.5 + Vector2(0, sin(_t * 3.0) * 2.0)
	var font := GameTheme.TITLE
	var wide := maxf(290.0, font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 110.0)
	var left := mid.x - wide * 0.5
	var right := mid.x + wide * 0.5
	var wave := sin(_t * 5.0) * 3.0
	var flag := PackedVector2Array([Vector2(left, mid.y - 24), Vector2(right, mid.y - 24 + wave),
		Vector2(right - 22, mid.y + wave * 0.5), Vector2(right, mid.y + 24 + wave), Vector2(left, mid.y + 24)])
	var shadow := PackedVector2Array()
	for p in flag:
		shadow.append(p + Vector2(3, 5))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.4))
	draw_colored_polygon(flag, Color("8a1f24"))
	flag.append(flag[0])
	draw_polyline(flag, MapArt.BRASS, 2.5, true)
	draw_string_outline(font, Vector2(left + 52, mid.y + 3), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 6, Color("3a0a0e"))
	draw_string(font, Vector2(left + 52, mid.y + 3), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("fff1d6"))
	# boot prints of pace: chevrons running forward under the words
	for i in 0 if asking else 6:
		var x := left + 54 + i * 17.0
		var lit := clampf(1.0 - absf(fmod(_t * 7.0, 8.0) - i) * 0.6, 0.2, 1.0)
		draw_polyline(PackedVector2Array([Vector2(x, mid.y + 9), Vector2(x + 7, mid.y + 14), Vector2(x, mid.y + 19)]), Color(1, 0.86, 0.5, lit), 2.5, true)
	var note := "nowhere left to explore" if asking else "%sx speed" % pace
	draw_string(GameTheme.body(800), Vector2(left + (54 if asking else 164), mid.y + 19), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("f0c9a0"))
	# the compass, sat on the pennant's left end
	var c := Vector2(left + 4, mid.y)
	draw_circle(c + Vector2(3, 5), 40.0, Color(0, 0, 0, 0.4), true, -1.0, true)
	draw_circle(c, 40.0, Color("17121d"), true, -1.0, true)
	draw_arc(c, 38.0, 0, TAU, 64, MapArt.BRASS, 5.0, true)
	for i in 12:
		var d := Vector2.from_angle(TAU * i / 12.0)
		draw_line(c + d * 28.0, c + d * (33.0 if i % 3 == 0 else 31.0), Color(MapArt.BRASS, 0.8), 2.0, true)
	var aim := sin(_t * 2.3) * 0.7 + sin(_t * 5.1) * 0.2 - PI * 0.5
	var tip := Vector2.from_angle(aim) * 27.0
	var side := Vector2.from_angle(aim + PI * 0.5) * 7.0
	draw_colored_polygon(PackedVector2Array([c + tip, c + side, c - side]), Color("e8483a"))
	draw_colored_polygon(PackedVector2Array([c - tip, c + side, c - side]), Color("d8dce6"))
	draw_circle(c, 4.0, MapArt.BRASS, true, -1.0, true)
	# the key that stops it
	var key := Rect2(right - 6, mid.y + 12 + wave, 34, 34)
	if asking:
		var beat := 0.5 + 0.5 * sin(_t * 7.0)
		key = key.grow(beat * 3.0)
		draw_rect(key.grow(5.0), Color(MapArt.EXIT, 0.35 + 0.5 * beat), false, 3.0)
	draw_rect(Rect2(key.position + Vector2(2, 4), key.size), Color(0, 0, 0, 0.45))
	draw_rect(key, Color("e8dcc0"))
	draw_rect(key, Color("3a2a1a"), false, 2.5)
	draw_string(font, key.position + Vector2(11, 26), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("2a1a10"))
	var verb := "go" if asking else "stop"
	var by := key.position + Vector2(key.size.x + 6, 24)
	draw_string_outline(GameTheme.body(900), by, verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0, 0, 0, 0.85))
	draw_string(GameTheme.body(900), by, verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("fff1d6"))
