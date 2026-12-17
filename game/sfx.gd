extends Node
## All the sound that is not a voice. Autoload "Sfx":
##   Sfx.play(&"ui_pick")                      flat, in your ears
##   Sfx.at(&"crate", where, 1.0, 1.0)         in the room, quieter the further you are
## Files live in res://assets/sfx/ as name.ogg or name_1.ogg, name_2.ogg: a random take plays.
## (Sounds from beast-gen's set.)

const DIR := "res://assets/sfx/"
## name -> takes, volume db, random pitch +-, least seconds between two
const SOUNDS := {
	&"bump": [1, -4.0, 0.12, 0.08], &"burst": [1, 0.0, 0.1, 0.3], &"crate": [1, -2.0, 0.12, 0.06],
	&"creak": [1, -4.0, 0.1, 0.5], &"jump": [1, -8.0, 0.1, 0.1], &"land": [1, -6.0, 0.1, 0.1],
	&"punch": [1, -2.0, 0.1, 0.06], &"roar": [3, 0.0, 0.08, 0.6], &"rumble": [1, 0.0, 0.1, 0.8],
	&"screech": [1, -4.0, 0.15, 0.4], &"shatter": [1, -3.0, 0.12, 0.06], &"slam": [1, 0.0, 0.08, 0.2],
	&"snarl": [3, -3.0, 0.14, 0.3], &"splash": [1, -4.0, 0.1, 0.15], &"step": [3, -12.0, 0.14, 0.05],
	&"stomp": [2, -3.0, 0.1, 0.15], &"stone": [1, -2.0, 0.12, 0.08], &"thunder": [1, 0.0, 0.08, 0.5],
	&"ui_pick": [1, -4.0, 0.0, 0.05], &"ui_praise": [1, -4.0, 0.0, 0.3], &"unlock": [1, -3.0, 0.0, 0.5],
	&"zap": [1, -4.0, 0.12, 0.1], &"knockout": [1, -2.0, 0.08, 0.2], &"grunt": [2, -3.0, 0.14, 0.2],
	&"perk": [1, -4.0, 0.0, 0.2], &"out": [1, -2.0, 0.0, 1.0], &"aww": [1, -2.0, 0.0, 1.0],
}

static var inst: Node

var _cache := {}
var _flat: Array[AudioStreamPlayer] = []
var _spatial: Array[AudioStreamPlayer3D] = []
var _next_flat := 0
var _next_spatial := 0
var _last := {}
var _ambience: AudioStreamPlayer


func _ready() -> void:
	inst = self
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS    # menus freeze the world, not their own clicks
		add_child(p)
		_flat.append(p)
	for i in 14:
		var q := AudioStreamPlayer3D.new()
		q.unit_size = 7.0
		q.max_distance = 45.0
		add_child(q)
		_spatial.append(q)


func _stream(id: StringName) -> AudioStream:
	var spec: Array = SOUNDS.get(id, [])
	if spec.is_empty():
		return null
	var n: int = spec[0]
	var file := DIR + String(id) + (".ogg" if n == 1 else "_%d.ogg" % (randi() % n + 1))
	if not _cache.has(file):
		_cache[file] = load(file) if ResourceLoader.exists(file) else null
	return _cache[file]


func _ready_to_play(id: StringName) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var gap: float = SOUNDS[id][3]
	if now - float(_last.get(id, -9.0)) < gap:
		return false
	_last[id] = now
	return true


static func play(id: StringName, gain_db := 0.0, pitch := 1.0) -> void:
	if inst == null or not SOUNDS.has(id) or not inst._ready_to_play(id):
		return
	var s: AudioStream = inst._stream(id)
	if s == null:
		return
	var p: AudioStreamPlayer = inst._flat[inst._next_flat]
	inst._next_flat = (inst._next_flat + 1) % inst._flat.size()
	var spec: Array = SOUNDS[id]
	p.stream = s
	p.volume_db = float(spec[1]) + gain_db
	p.pitch_scale = pitch * randf_range(1.0 - float(spec[2]), 1.0 + float(spec[2]))
	p.play()


static func at(id: StringName, where: Vector3, gain_db := 0.0, pitch := 1.0) -> void:
	if inst == null or not SOUNDS.has(id) or not inst._ready_to_play(id):
		return
	var s: AudioStream = inst._stream(id)
	if s == null:
		return
	var p: AudioStreamPlayer3D = inst._spatial[inst._next_spatial]
	inst._next_spatial = (inst._next_spatial + 1) % inst._spatial.size()
	var spec: Array = SOUNDS[id]
	p.stream = s
	p.volume_db = float(spec[1]) + gain_db
	p.pitch_scale = pitch * randf_range(1.0 - float(spec[2]), 1.0 + float(spec[2]))
	p.global_position = where
	p.play()


## The cave air's loudness, 0 (off) to 1 (as made).
func set_ambience_level(level: float) -> void:
	if _ambience:
		_ambience.volume_db = -14.0 + linear_to_db(maxf(level, 0.0001))


## A low bed of cave air, started once.
func start_ambience() -> void:
	if _ambience:
		return
	var s := load(DIR + "amb_night.ogg") as AudioStreamOggVorbis
	if s == null:
		return
	s.loop = true
	_ambience = AudioStreamPlayer.new()
	_ambience.stream = s
	_ambience.volume_db = -14.0
	set_ambience_level(Options.ambience)
	_ambience.process_mode = Node.PROCESS_MODE_ALWAYS   # the cave keeps breathing while you read
	add_child(_ambience)
	_ambience.play()
