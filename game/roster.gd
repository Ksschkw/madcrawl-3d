class_name Roster
## Who lives in this run's dungeon, and how deep they start. A run leaves some of each family
## at home, so not every monster turns up in one game; and nothing turns up before its floor,
## so the dungeon gets worse a step at a time.

## family: [how many of them a run keeps, members from mildest to worst]
const FAMILIES := [
	[3, [&"rat", &"bat", &"jackal", &"monkey"]],
	[4, [&"goblin_archer", &"goblin_pyromaniac", &"goblin_shieldbearer", &"goblin_berserker", &"goblin_mystic", &"goblin_engineer"]],
	[3, [&"ogreling", &"ogre", &"ogre_cook", &"ogre_shaman"]],
	[3, [&"spitter", &"cave_spider", &"acid_mound", &"centipede", &"drowned_zombie", &"bloat", &"bog_monster"]],
	[3, [&"brass_sentry", &"clockwork_hound", &"gear_spider", &"repair_drone", &"lamplighter"]],
]
const FROM_FLOOR := {
	&"jackal": 1, &"monkey": 2, &"goblin": 2, &"goblin_archer": 2, &"spitter": 2, &"cave_spider": 2,
	&"acid_mound": 2, &"centipede": 2, &"soldier_ant": 2, &"killer_bee": 2,
	&"ogreling": 2, &"goblin_shieldbearer": 2, &"bloat": 2, &"goblin_pyromaniac": 3, &"skeleton": 3, &"drowned_zombie": 3,
	&"goblin_berserker": 3, &"goblin_mystic": 3, &"goblin_engineer": 3, &"ogre": 3, &"brass_sentry": 3, &"bog_monster": 4,
	&"cockatrice": 4, &"goblin_warchief": 4, &"ogre_cook": 4, &"ogre_shaman": 4, &"stalker": 4, &"clockwork_hound": 4,
	&"gear_spider": 5, &"repair_drone": 5, &"lamplighter": 6,
}
const ALWAYS := [&"rat", &"bat"]


## Which of each family this run has.
static func kept(run_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed * 40503 + 17
	var out := {}
	for family: Array in FAMILIES:
		var members: Array = (family[1] as Array).duplicate()
		var want: int = family[0]
		for k: StringName in ALWAYS:
			if members.has(k):
				members.erase(k)
				out[k] = true
				want -= 1
		while want > 0 and not members.is_empty():
			var k: StringName = members.pop_at(rng.randi() % members.size())
			out[k] = true
			want -= 1
	return out


## The monster to really put there when the floor plan asks for `kind`. Empty: nobody.
static func stand_in(kind: StringName, depth: int, run_seed: int) -> StringName:
	var have := kept(run_seed)
	for family: Array in FAMILIES:
		var members: Array = family[1]
		var at := members.find(kind)
		if at < 0:
			continue
		if have.has(kind) and depth >= int(FROM_FLOOR.get(kind, 1)):
			return kind
		# the worst of its own family that is milder, around this run and old enough to be here
		for i in range(at - 1, -1, -1):
			if have.has(members[i]) and depth >= int(FROM_FLOOR.get(members[i], 1)):
				return members[i]
		for k: StringName in members:
			if have.has(k) and depth >= int(FROM_FLOOR.get(k, 1)):
				return k
		return &"goblin" if depth >= 2 else &"rat"
	if depth < int(FROM_FLOOR.get(kind, 1)):
		return &"goblin" if depth >= 2 else &"rat"
	return kind
