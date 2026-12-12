extends Node
## The dungeon's language. Everyone speaks nonsense (fowl-play's voice bank: babble, huh,
## shout, oof), and one word per line is readable, in CAPS, so you always get the gist:
## "Blorp gnaa THIEF! hrrm". Lines are made from moods and keywords, so gossip about the
## player can travel from mouth to mouth without anyone writing it.

const VOICE_DIR := "res://assets/sounds/voice/%s_%s_%02d.ogg"
const COUNTS := {
	"male_babble": 14, "female_babble": 14, "elder_babble": 14, "kid_babble": 14,
	"male_huh": 13, "female_huh": 12, "elder_huh": 10, "kid_huh": 14,
	"male_shout": 16, "female_shout": 14, "elder_shout": 14, "kid_shout": 14,
	"male_oof": 27, "female_oof": 3, "kid_laugh": 3,
}
const SYLLABLES := ["blor", "gna", "pff", "wub", "hrm", "ka", "zee", "oop", "glo", "mup",
	"bah", "nu", "tch", "dree", "ploo", "gub", "fen", "ska", "wo", "rrk", "mee", "dop"]

## what people say about things, by topic; the CAPS word is the readable bit
const TOPICS := {
	&"greet": ["OI", "HELLO", "YOU", "NEW ONE"],
	&"thief": ["THIEF", "MY GOLD", "ROBBER"],
	&"fire": ["FIRE", "HOT HOT", "BURNING", "WATER"],
	&"hero": ["HERO", "THANKS", "FRIEND"],
	&"scared": ["RUN", "MONSTER", "HELP", "NOPE"],
	&"angry": ["OI", "FIGHT", "YOU", "GET OUT"],
	&"drunk": ["MORE ALE", "HIC", "SONG", "BEST FRIEND"],
	&"gossip": ["THEY SAY", "DID YOU HEAR", "SECRET"],
	&"chicken": ["CHICKEN", "MY CHICKEN", "BUK BUK"],
	&"boom": ["BOOM", "MY EYEBROWS", "AGAIN"],
	&"kicked": ["RUDE", "OW", "WHY"],
	&"sleep": ["zzz", "ZZZ", "mmh zzz"],
	&"gold": ["GOLD", "SHINY", "MINE"],
	&"exit": ["DOWN", "STAIRS", "THIS WAY"],
}

var rng := RandomNumberGenerator.new()
var _streams := {}
var _players: Array[AudioStreamPlayer3D] = []
var _next := 0


func _ready() -> void:
	rng.randomize()
	for i in 10:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 6.0
		p.max_distance = 30.0
		p.bus = &"Master"
		add_child(p)
		_players.append(p)


func word() -> String:
	var w := ""
	for i in rng.randi_range(1, 2):
		w += SYLLABLES[rng.randi() % SYLLABLES.size()]
	return w


## A line about `topic`: nonsense with one readable keyword.
func line(topic: StringName) -> String:
	var words: Array[String] = []
	for i in rng.randi_range(1, 3):
		words.append(word())
	var keys: Array = TOPICS.get(topic, ["HM"])
	var key: String = keys[rng.randi() % keys.size()]
	words.insert(rng.randi_range(0, words.size()), key)
	var s := " ".join(words)
	s = s[0].to_upper() + s.substr(1)
	var ends := ["!", "!", "?", "...", "!!"]
	return s + ends[rng.randi() % ends.size()]


## Plays a voice sound at a point. kind: babble, huh, shout, oof, laugh.
func voice(voice_kind: String, kind: String, at: Vector3, pitch := 1.0, volume_db := 0.0) -> void:
	var key := "%s_%s" % [voice_kind, kind]
	if not COUNTS.has(key):
		key = "male_%s" % kind
		if not COUNTS.has(key):
			return
	var n: int = COUNTS[key]
	var file := VOICE_DIR % [key.get_slice("_", 0), key.get_slice("_", 1), rng.randi_range(1, n)]
	if not _streams.has(file):
		_streams[file] = load(file)
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[file]
	p.pitch_scale = pitch * rng.randf_range(0.95, 1.05)
	p.volume_db = volume_db
	p.global_position = at
	p.play()


## Someone says something. Sound only: their voice, never written words. The mood is in the
## sound (a shout for danger, a rising "huh?" for a question, babble for the rest).
func say(speaker: Node3D, topic: StringName, _seconds := 2.4) -> void:
	if not is_instance_valid(speaker) or not speaker.is_inside_tree():
		return
	var shout := topic in [&"fire", &"boom", &"scared", &"thief", &"angry"]
	var question := topic in [&"greet", &"gossip", &"chicken", &"exit"]
	var vk: String = speaker.get(&"voice_kind") if speaker.get(&"voice_kind") != null else "male"
	var vp: float = speaker.get(&"voice_pitch") if speaker.get(&"voice_pitch") != null else 1.0
	var kind := "shout" if shout else ("huh" if question else "babble")
	voice(vk, kind, speaker.global_position + Vector3.UP * 1.6, vp, 0.0 if shout else -4.0)
