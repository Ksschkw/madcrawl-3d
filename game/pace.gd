class_name Pace
extends Node
## Keeps a weak graphics chip playable in the browser: when frames are slow the 3D picture is
## drawn a little smaller (the HUD stays sharp), and given back when there is room again.
## A step that buys nothing (the machine is busy elsewhere) is undone.

const LOW := 0.45
const HIGH := 0.75            ## the project's own setting
const STEP := 0.1
const WINDOW := 2.0           ## seconds judged at a time

var _t := 0.0
var _frames := 0
var _before := 0.0            ## the rate before the last step down, 0 when there is none to judge
var _hold := 4.0              ## the first seconds are shader making, not the true rate


func _process(delta: float) -> void:
	# real seconds; the map and wheel menus slow the world and set their own sharpness
	var real := delta / maxf(Engine.time_scale, 0.01)
	if SpellCircle.showing() or get_viewport().disable_3d or real > 0.5:
		_t = 0.0
		_frames = 0
		return
	_hold -= real
	if _hold > 0.0:
		return
	_t += real
	_frames += 1
	if _t < WINDOW:
		return
	var rate := _frames / _t
	_t = 0.0
	_frames = 0
	var view := get_viewport()
	var scale := view.scaling_3d_scale
	if _before > 0.0:
		# did the last step down help?
		if rate < _before * 1.08:
			view.scaling_3d_scale = minf(HIGH, scale + STEP)
			_hold = 20.0
		_before = 0.0
	elif rate < 36.0 and scale > LOW + 0.01:
		_before = rate
		view.scaling_3d_scale = maxf(LOW, scale - STEP)
		_hold = 0.5
	elif rate > 55.0 and scale < HIGH - 0.01:
		view.scaling_3d_scale = minf(HIGH, scale + STEP * 0.5)
		_hold = 6.0
