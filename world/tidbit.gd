class_name Tidbit
extends Node3D
## A small thing left in an ordinary room: a boot, a note, a cold meal. Walk close and it tells you
## its story once, and some of them leave you something (or something leaves them).

const KINDS := [&"coin_boot", &"scratching", &"lantern", &"meal", &"note", &"shrine", &"skeleton_hand", &"bedroll"]

const NOTES := [
	"A note, in a shaky hand: \"Day 4. The goblins sing when they are hungry. They are singing.\"",
	"A note: \"Do not trust the third pedestal. Or the second. Or me.\"",
	"A torn map, all in red ink. Every room is marked with the same word: NO.",
	"A shopping list: rope, more rope, a better sword, an apology for Merra.",
	"A note: \"If the floor clicks, run. If it hisses, hold your breath. If it sings, I have no advice.\"",
	"A page of tally marks. The last mark is only half drawn.",
	"A letter, never sent: \"I found the gold. I could not find the way out.\"",
]

var world: Node
var kind: StringName = &"note"
var room_index := -1
var _done := false
var _rng := RandomNumberGenerator.new()


static func make(w: Node, at: Vector3, the_kind: StringName, room: int, seed_n: int) -> Tidbit:
	var t := Tidbit.new()
	t.world = w
	t.kind = the_kind
	t.room_index = room
	t.position = at
	t._rng.seed = seed_n
	t.rotation.y = t._rng.randf() * TAU
	t.add_to_group(&"tidbits")
	return t


func _ready() -> void:
	var n := Node3D.new()
	add_child(n)
	match kind:
		&"coin_boot":
			Look.part(n, Look.box(Vector3(0.22, 0.34, 0.2)), Color("4a3020"), Vector3(0, 0.17, 0))
			Look.part(n, Look.box(Vector3(0.22, 0.12, 0.38)), Color("4a3020"), Vector3(0, 0.06, 0.1))
			for i in 4:
				Look.part(n, Look.cyl(0.06, 0.06, 0.02, 8), Color("ffd24a"), Vector3(_rng.randf_range(-0.25, 0.3), 0.01, _rng.randf_range(0.2, 0.45)), Vector3.ZERO, 0.4)
		&"scratching":
			Look.part(n, Look.box(Vector3(0.9, 0.05, 0.7)), Color("6e645c"), Vector3(0, 0.025, 0))
			for i in 5:
				Look.part(n, Look.box(Vector3(0.03, 0.02, 0.5)), Color("e8dcc0"), Vector3(-0.3 + i * 0.14, 0.06, 0), Vector3(0, 0.2 if i == 4 else 0.0, 0))
			Look.part(n, Look.box(Vector3(0.7, 0.02, 0.03)), Color("e8dcc0"), Vector3(0, 0.06, 0.05), Vector3(0, 0.5, 0))
		&"lantern":
			Look.part(n, Look.cyl(0.1, 0.12, 0.28, 8), Color("2c2a30"), Vector3(0, 0.12, 0), Vector3(1.3, 0, 0))
			Look.part(n, Look.ball(0.08), Color("ffb44a"), Vector3(0.05, 0.1, 0), Vector3.ZERO, 0.8)
			Look.part(n, Look.cyl(0.5, 0.5, 0.01, 14), Color("2a2214"), Vector3(0.3, 0.005, 0.1))
		&"meal":
			Look.part(n, Look.cyl(0.18, 0.12, 0.1, 10), Color("6b4a2a"), Vector3(0, 0.05, 0))
			Look.part(n, Look.cyl(0.15, 0.15, 0.02, 10), Color("a8642a"), Vector3(0, 0.09, 0), Vector3.ZERO, 0.2)
			Look.part(n, Look.ball(0.12, 0.6), Color("c89a5a"), Vector3(0.3, 0.06, 0.1))
			Look.part(n, Look.box(Vector3(0.03, 0.02, 0.22)), Color("b0b0b8"), Vector3(-0.2, 0.02, 0.15), Vector3(0, 0.6, 0))
		&"note":
			Look.part(n, Look.box(Vector3(0.3, 0.01, 0.4)), Color("e8dcc0"), Vector3(0, 0.01, 0), Vector3(0, 0.3, 0), 0.25)
			Look.part(n, Look.cyl(0.07, 0.07, 0.04, 8), Color("8a2a2a"), Vector3(0.1, 0.02, 0.14))
		&"shrine":
			Look.part(n, Look.box(Vector3(0.4, 0.5, 0.3)), Color("8a8078"), Vector3(0, 0.25, 0))
			Look.part(n, Look.cone(0.3, 0.25), Color("6e645c"), Vector3(0, 0.62, 0), Vector3(0, PI * 0.25, 0))
			Look.part(n, Look.cyl(0.05, 0.05, 0.015, 10), Color("ffd24a"), Vector3(0, 0.51, 0.08), Vector3.ZERO, 0.6)
			Look.part(n, Look.cyl(0.03, 0.03, 0.12, 6), Color("f0e8d0"), Vector3(0.12, 0.56, 0.05), Vector3.ZERO, 1.2)
		&"skeleton_hand":
			Look.part(n, Look.ball(0.14, 0.9), Color("e8e0cc"), Vector3(0, 0.1, 0))
			for i in 4:
				Look.part(n, Look.box(Vector3(0.03, 0.03, 0.22)), Color("e8e0cc"), Vector3(-0.1 + i * 0.07, 0.03, 0.2), Vector3(0, -0.2 + i * 0.12, 0))
			Look.part(n, Look.cyl(0.05, 0.05, 0.02, 8), Color("b8c8ff"), Vector3(0.0, 0.03, 0.42), Vector3.ZERO, 0.5)
		&"bedroll":
			Look.part(n, Look.box(Vector3(0.7, 0.08, 1.4)), Color("5a4a6a"), Vector3(0, 0.04, 0))
			Look.part(n, Look.cyl(0.14, 0.14, 0.7, 10), Color("6a5a7a"), Vector3(0, 0.14, -0.6), Vector3(0, 0, PI * 0.5))
			Look.part(n, Look.cyl(0.25, 0.3, 0.06, 10), Color("2a2420"), Vector3(0.8, 0.03, 0.3))
	Look.bake(n, "", 0.01)


func _process(_delta: float) -> void:
	if _done or world == null or world.player == null:
		return
	var p: Player = world.player
	if Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() > 2.2:
		return
	_done = true
	set_process(false)
	_tell(p)


func _tell(p: Player) -> void:
	match kind:
		&"coin_boot":
			var n := _rng.randi_range(6, 14)
			p.gold += n
			p.said.emit("A boot, still laced, with coins rattling in the toe. +%d gold" % n)
			Sfx.play(&"coin", -4.0)
		&"scratching":
			var found := 0
			for t: Node in get_tree().get_nodes_in_group(&"traps"):
				var tr := t as Trap
				if tr and not tr.revealed and _room_of(tr.global_position) == room_index:
					tr.reveal()
					found += 1
			if found > 0:
				p.said.emit("Marks scratched into a flagstone: a warning, and a map of where not to step.")
			else:
				p.said.emit("Marks scratched into a flagstone. Someone counted the days here.")
		&"lantern":
			var c: Vector2i = world.map.cell_of(global_position)
			if world.sim:
				for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)]:
					world.sim.add_surface(c + d, &"oil", 60.0)
			p.said.emit("A cracked lantern has leaked oil across the floor. Mind the sparks.")
		&"meal":
			p.said.emit("A half-eaten meal, still warm. Whoever was eating it left in a hurry.")
		&"note":
			p.said.emit(String(NOTES[_rng.randi() % NOTES.size()]))
		&"shrine":
			p.gold += 3
			p.said.emit("A tiny shrine with a coin on it. You take the coin. Something stirs nearby.")
			if world.has_method(&"noise"):
				world.noise(global_position, 9.0)
		&"skeleton_hand":
			p.said.emit("A bony hand reaches out of the dust, as if for the next room. You do not take the hint.")
		&"bedroll":
			p.said.emit("A bedroll beside a dead fire. Someone camped here and never packed up.")


func _room_of(at: Vector3) -> int:
	var map: DungeonMap = world.map
	var c := map.cell_of(at)
	if not map.inside(c):
		return -2
	return map.room_id[map.idx(c)] - 1
