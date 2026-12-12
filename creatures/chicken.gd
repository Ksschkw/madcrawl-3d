class_name Chicken
extends Creature
## A loose chicken. Runs from everyone, clucks, can be picked up (E) and thrown (F).
## Its owner wants it back, and will say so to everyone.

var owner_person: Person
var _model: Node3D
var _flap := 0.0


func setup_chicken(w: Node, at_pos: Vector3, owner_p: Person) -> void:
	world = w
	owner_person = owner_p
	faction = &"chicken"
	display_name = "chicken"
	hp = 3.0
	max_hp = 3.0
	speed = 3.8
	head_height = 0.5
	voice_kind = "kid"
	voice_pitch = 2.2
	sight = 5.0
	home = w.map.cell_of(at_pos)
	position = at_pos
	position.y = w.map.height_at(at_pos)
	rng.randomize()
	_model = Props.chicken()
	add_child(_model)
	body = _model
	state = S.WANDER


func _decide() -> void:
	# a chicken's whole plan: get away from whoever is nearest
	var nearest: Node3D = null
	var nd := 3.5
	var p: Node3D = world.player
	if _flat_dist(p.global_position) < nd:
		nearest = p
		nd = _flat_dist(p.global_position)
	for c: Creature in world.creatures:
		if c != self and c.alive() and c.faction != &"chicken" and _flat_dist(c.global_position) < nd:
			nearest = c
			nd = _flat_dist(c.global_position)
	if nearest:
		var away := global_position - nearest.global_position
		away.y = 0
		var t: Vector2i = world.map.cell_of(global_position + away.normalized() * 4.0)
		if world.map.walkable(t):
			go_to(t)
		else:
			go_to(cell() + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3)))
		state = S.FLEE
		if rng.randf() < 0.2:
			Babble.voice("kid", "laugh", global_position, 2.4, -6.0)
	elif _path_i >= _path.size() and rng.randf() < 0.3:
		go_to(cell() + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2)))
		state = S.WANDER


func remember(_from: Node3D) -> void:
	pass


func _animate(delta: float) -> void:
	_flap += delta * (18.0 if _moving else 3.0)
	_model.position.y = absf(sin(_flap)) * (0.08 if _moving else 0.01)
	_model.rotation.x = -0.25 if _moving else 0.0
