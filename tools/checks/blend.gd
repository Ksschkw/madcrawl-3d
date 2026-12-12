extends Node

const STEP := 1.0 / 60.0
## degrees a bone may turn in one frame when one clip takes over from another
const LIMIT := 35.0

var failed := 0
var model: CreatureModel
var skeleton: Skeleton3D


func _ready() -> void:
	model = CreatureModel.make(&"goblin_grunt")
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	model.anims.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

	for loop: StringName in [&"idle", &"walk", &"run", &"guard"]:
		var length := model.anims.get_animation(loop).length
		model.anims.play(loop, 0.0)
		model.anims.seek(length - STEP * 0.5, true)
		var before := _pose()
		model.anims.advance(STEP)
		_report("seam of " + loop, _turn(before, _pose()))

	_switch("idle to walk", &"idle", 0.5, func() -> void: model.play(&"walk"))
	_switch("walk to run", &"walk", 0.4, func() -> void: model.play(&"run"))
	_switch("run to a swing", &"run", 0.3, func() -> void: model.swing(&"attack", 0.5))
	_switch("guard to a heavy blow", &"guard", 0.3, func() -> void: model.swing(&"heavy", 0.6))
	_switch("a swing run out, back to guard", &"attack", 9.0, func() -> void: model.play(&"guard"))
	_switch("walking into a hit", &"walk", 0.3, func() -> void: model.restart(&"hit", 2.2))
	_switch("hit again while hit", &"hit", 0.35, func() -> void: model.restart(&"hit", 2.2))
	_switch("a hit run out, back to idle", &"hit", 9.0, func() -> void: model.play(&"idle"))
	_switch("running into death", &"run", 0.3, func() -> void: model.restart(&"death", 1.5))
	_switch("running into a stagger", &"run", 0.3, func() -> void: model.play(&"stagger"))

	# and a repeated clip must really start again, not carry on
	model.anims.stop()
	model.anims.speed_scale = 1.0
	model.restart(&"hit")
	for i in 30:
		model.anims.advance(STEP)
	model.restart(&"hit")
	model.anims.advance(STEP)
	var again := model.anims.current_animation_position < 0.1 and model.current() == &"hit"
	if not again:
		failed += 1
	print("BLEND a repeated clip starts over      %s" % ("ok" if again else "FAILED"))

	_switch("waking up", &"knockdown", 9.0, func() -> void: model.play(&"guard", 1.0, 0.45))

	print("BLENDTEST failed=%d" % failed)
	get_tree().quit(1 if failed > 0 else 0)


## Plays `from` for `seconds`, switches, and watches the next 12 frames.
func _switch(what: String, from: StringName, seconds: float, then: Callable) -> void:
	model.anims.stop()
	model.anims.speed_scale = 1.0
	model.anims.play(from, 0.0)
	var t := 0.0
	while t < minf(seconds, model.anims.get_animation(from).length + 0.1):
		model.anims.advance(STEP)
		t += STEP
	var last := _pose()
	var worst := 0.0
	then.call()
	for i in 12:
		model.anims.advance(STEP)
		var now := _pose()
		worst = maxf(worst, _turn(last, now))
		last = now
	_report(what, worst)
	# what the new clip does on its own at that speed, for comparison
	var own := 0.0
	for i in 12:
		model.anims.advance(STEP)
		var now := _pose()
		own = maxf(own, _turn(last, now))
		last = now
	print("      (the clip's own motion after: %.1f deg a frame)" % own)


func _pose() -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	for i in skeleton.get_bone_count():
		out.append(skeleton.get_bone_pose_rotation(i))
	return out


func _turn(a: Array[Quaternion], b: Array[Quaternion]) -> float:
	var worst := 0.0
	for i in a.size():
		worst = maxf(worst, rad_to_deg(a[i].angle_to(b[i])))
	return worst


func _report(what: String, degrees: float) -> void:
	var ok := degrees <= LIMIT
	if not ok:
		failed += 1
	print("BLEND %-32s %5.1f deg %s" % [what, degrees, "ok" if ok else "FAILED"])
