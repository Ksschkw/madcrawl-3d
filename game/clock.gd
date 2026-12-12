extends Node
## Autoload "Clock": the only place that sets Engine.time_scale (docs/plan/02 §6.2). Each
## source asks for a factor; the product wins. Sources: hitstop, menu, parry, tell_tutorial.
## All its own timing is in real seconds.

const MAX_SCALE := 4.0      ## only auto-explore asks for more than real time

var _factors := {}      ## source -> current factor
var _tweens := {}
var _holds := {}        ## source -> msec at which it lets go by itself


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Tween `source` to `factor` over `seconds` (0: now).
func want(source: StringName, factor: float, seconds := 0.0) -> void:
	_holds.erase(source)
	_go(source, factor, seconds, Tween.EASE_OUT)


## Tween `source` back to full speed, then forget it.
func clear(source: StringName, seconds := 0.0) -> void:
	_holds.erase(source)
	if not _factors.has(source):
		return
	var tw := _go(source, 1.0, seconds, Tween.EASE_IN)
	if tw:
		tw.tween_callback(func() -> void: _factors.erase(source))
	else:
		_factors.erase(source)


## Slow for a moment and let go. A longer one already running is not cut short.
func hold(source: StringName, factor: float, seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	until = maxi(until, _holds.get(source, 0))
	want(source, factor)
	_holds[source] = until
	_apply()


func reset() -> void:
	for t: Tween in _tweens.values():
		t.kill()
	_tweens.clear()
	_factors.clear()
	_holds.clear()
	Engine.time_scale = 1.0


func _go(source: StringName, factor: float, seconds: float, easing: Tween.EaseType) -> Tween:
	if _tweens.has(source):
		(_tweens[source] as Tween).kill()
		_tweens.erase(source)
	if seconds <= 0.0:
		_factors[source] = factor
		_apply()
		return null
	var from: float = _factors.get(source, 1.0)
	_factors[source] = from
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_method(func(f: float) -> void: _factors[source] = f, from, factor, seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(easing)
	_tweens[source] = tw
	return tw


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for source: StringName in _holds.keys():
		if now >= _holds[source]:
			_holds.erase(source)
			_factors.erase(source)
	_apply()


func _apply() -> void:
	var t := 1.0
	for f: float in _factors.values():
		t *= f
	Engine.time_scale = clampf(t, 0.02, MAX_SCALE)
