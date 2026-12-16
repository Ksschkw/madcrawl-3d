class_name DungeonMap
extends RefCounted
## One floor of the dungeon. What you SEE is continuous: a field of columns (how far from
## rock, floor height, ceiling height) that CaveMesher sculpts into one surface. What the
## RULES see is a hidden 1 m grid of cells read off that field (fire, gas, water, paths).
## Chambers are lobed caverns, island caves, crevasses and built ruins, joined by
## wandering tunnels.

const CELL := 1.0
const SIZE := 112           ## metres (and cells) across
const VOX := 0.6            ## column / voxel spacing of the sculpted field
const WALL_H := 23.0        ## nothing flies higher than this
const HATCH_HEIGHT := 16.0  ## floor to roof in the room you wake in
const WATER_Y := -0.22
const LAST_FLOOR := 8
const ARCHETYPES := [&"grand_atrium", &"tiered_gorge", &"sunken_plaza", &"open_warren"]

enum T {
	WALL, FLOOR, DOOR, GRASS, WATER, HAY, ASH, RUBBLE,
	DEEP_WATER, CHASM, MUD, LAVA, CRACKED, LICHEN, SECRET_DOOR, BRIDGE
}

## what fire can eat, and for how many sim ticks
const FUEL := {T.GRASS: 14, T.HAY: 30, T.DOOR: 50}

## kind -> [shape, radius, ceiling height, rock colour]. The kind is the look (and what lives
## there); the ROLE (start, stairs, rest, vault, hall...) is what the room is for.
const KINDS := {
	&"start": [&"ruin", 5.5, 5.0, Color(0.46, 0.40, 0.36)],
	&"rest": [&"ruin", 5.0, 5.5, Color(0.50, 0.42, 0.34)],
	&"vault": [&"ruin", 3.6, 4.4, Color(0.55, 0.48, 0.30)],
	&"larder": [&"ruin", 5.5, 4.4, Color(0.36, 0.32, 0.34)],
	&"shrine": [&"ruin", 7.0, 8.0, Color(0.55, 0.50, 0.44)],
	&"hall": [&"hall", 15.0, 13.0, Color(0.50, 0.46, 0.42)],
	&"throne": [&"hall", 17.0, 15.0, Color(0.38, 0.28, 0.32)],
	&"idyll": [&"lobed", 11.5, 10.5, Color(0.30, 0.38, 0.28)],
	&"nest": [&"atoll", 10.0, 7.5, Color(0.34, 0.22, 0.40)],
	&"camp": [&"lobed", 9.0, 6.5, Color(0.48, 0.30, 0.19)],
	&"swamp": [&"cluster", 9.0, 5.5, Color(0.19, 0.34, 0.33)],
	&"crevasse": [&"crevasse", 10.0, 11.0, Color(0.22, 0.27, 0.45)],
	&"grotto": [&"cluster", 7.5, 6.0, Color(0.40, 0.23, 0.30)],
	&"exit": [&"lobed", 8.0, 9.0, Color(0.20, 0.30, 0.46)],
	&"warren": [&"cluster", 9.0, 6.0, Color(0.48, 0.35, 0.22)],
	&"barracks": [&"ruin", 6.4, 5.4, Color(0.44, 0.38, 0.32)],
	&"lake": [&"lobed", 11.5, 10.0, Color(0.22, 0.36, 0.44)],
	&"bog": [&"cluster", 9.5, 6.0, Color(0.22, 0.34, 0.28)],
	&"fungus": [&"lobed", 9.5, 8.5, Color(0.26, 0.28, 0.44)],
	&"chasm": [&"lobed", 10.5, 12.0, Color(0.22, 0.26, 0.38)],
	&"catwalk": [&"crevasse", 10.5, 12.0, Color(0.24, 0.28, 0.42)],
	&"under_chasm": [&"lobed", 8.0, 8.0, Color(0.28, 0.30, 0.36)],
	&"flooded_hall": [&"hall", 13.5, 12.0, Color(0.22, 0.34, 0.42)],
	&"vat_hall": [&"hall", 13.5, 12.0, Color(0.22, 0.36, 0.34)],
	&"furnace": [&"hall", 14.0, 13.0, Color(0.28, 0.19, 0.17)],
	&"gallery": [&"ruin", 7.0, 8.5, Color(0.38, 0.34, 0.28)],
	&"archive_ruin": [&"ruin", 6.6, 7.5, Color(0.32, 0.30, 0.34)],
	&"merchant": [&"ruin", 6.0, 5.6, Color(0.60, 0.46, 0.30)],
	&"library": [&"ruin", 3.8, 4.6, Color(0.42, 0.38, 0.30)],
	&"apothecary": [&"ruin", 3.8, 4.6, Color(0.30, 0.40, 0.36)],
	&"pedestal": [&"ruin", 3.7, 4.6, Color(0.50, 0.44, 0.28)],
	&"captives": [&"ruin", 4.0, 4.6, Color(0.34, 0.34, 0.38)],
	&"lore_altar": [&"ruin", 4.0, 5.0, Color(0.38, 0.34, 0.46)],
	&"blood_altar": [&"ruin", 4.6, 5.2, Color(0.42, 0.22, 0.24)],
	&"gamble_chest": [&"ruin", 4.4, 4.8, Color(0.46, 0.38, 0.26)],
	&"bones": [&"lobed", 5.4, 5.4, Color(0.34, 0.30, 0.32)],
	&"secret_stash": [&"ruin", 3.1, 4.0, Color(0.44, 0.38, 0.28)],
}
const ACT_ROCK := {
	1: Color(0.54, 0.43, 0.28),
	2: Color(0.22, 0.36, 0.43),
	3: Color(0.20, 0.18, 0.21),
}
const ACT_TUNNEL := {
	1: Color(0.38, 0.30, 0.22),
	2: Color(0.19, 0.27, 0.34),
	3: Color(0.17, 0.15, 0.18),
}
const TUNNEL_COL := Color(0.31, 0.27, 0.30)

var w := SIZE
var h := SIZE
var cells := PackedByteArray()
var room_id := PackedByteArray()      ## per cell: room index + 1, 0 = tunnel
var rooms: Array[Dictionary] = []     ## {kind, shape, pos: Vector2, r, height, color, cells, centre: Vector2i, base_y}
var tunnels: Array[PackedVector2Array] = []
var tunnel_built: Array[bool] = []
var tunnel_ends: Array[Vector2i] = []   ## room indices each tunnel joins
var tunnel_rads: Array[float] = []
var tunnel_arch: Array[bool] = []
var doors: Array[Dictionary] = []     ## {pos: Vector2, dir: Vector2, cells: Array[Vector2i]}
var pools: Array[Vector3] = []        ## x, z, radius
var pillars: Array[Vector3] = []      ## x, z, radius
var terraces: Array[Dictionary] = []  ## {pos: Vector2, r: float, y: float, ramp_angle: float, has_ramp: bool}
var archetype: StringName = &"warren"
var start := Vector2i.ZERO
var exit := Vector2i.ZERO
var gas_seeds: Array[Vector2i] = []
var rng := RandomNumberGenerator.new()
var depth := 1
var attempts := 1
var critical: Array[int] = []         ## room indices from the start to the stairs
var vault_locked := false
var key_room := -1                    ## where the first vault's key is kept
var vaults: Array[int] = []           ## all vault room indices on this floor
var key_rooms: Array[int] = []        ## key holder room index per vault
var secret_rooms: Array[int] = []     ## hidden stash / secret-door room indices
var secret_doors: Array[Dictionary] = []
var cracked_walls: Array[Dictionary] = []
var patrols: Array = []               ## Array[Array[Vector2i]] closed patrol loops (depth >= 2)
var chasm_cells: Array[Vector2i] = [] ## all T.CHASM cells on this floor
var chasm_landings: Dictionary = {}   ## Vector2i chasm cell -> walkable fallback landing cell
var _chasm_above: Array = []          ## chasm cells from floor depth - 1
var _chasm_above_center := Vector2(-999, -999)
var props: Array[Dictionary] = []     ## things to stand about: {kind, pos: Vector2, ...}

# the column field, nc x nc
var nc := 0
var sdf := PackedFloat32Array()       ## metres: negative is open air, positive is rock
var floor_f := PackedFloat32Array()
var ceil_f := PackedFloat32Array()
var rough := PackedFloat32Array()     ## 1 natural cave, 0 built stone
var tint := PackedColorArray()
var _fh_sum := PackedFloat32Array()
var _fh_w := PackedFloat32Array()

var _warp := FastNoiseLite.new()
var _bump := FastNoiseLite.new()


static func act_of(d: int) -> int:
	if d <= 2:
		return 1
	if d <= 5:
		return 2
	return 3


## Builds a floor, and builds it again (next sub-seed) until it passes the checks: the stairs
## are reachable from the start, and so is every room.
static func make(seed_value: int, the_depth := 1, chasm_above: Array = []) -> DungeonMap:
	var m: DungeonMap
	for attempt in 14:
		m = _build(seed_value + attempt * 7919, the_depth, chasm_above)
		m.attempts = attempt + 1
		if m.is_valid():
			break
	return m


static func _build(seed_value: int, the_depth: int, chasm_above: Array = []) -> DungeonMap:
	var m := DungeonMap.new()
	m.depth = the_depth
	m._chasm_above = chasm_above.duplicate()
	if not m._chasm_above.is_empty():
		var sum := Vector2.ZERO
		for c: Vector2i in m._chasm_above:
			sum += Vector2(c.x + 0.5, c.y + 0.5)
		m._chasm_above_center = sum / float(m._chasm_above.size())
	m.rng.seed = seed_value
	if the_depth == 1:
		m.archetype = &"grand_atrium"
	else:
		m.archetype = ARCHETYPES[absi(m.rng.randi() + the_depth) % ARCHETYPES.size()]
	m._warp.seed = seed_value
	m._warp.frequency = 0.11
	m._warp.fractal_octaves = 3
	m._bump.seed = seed_value + 9
	m._bump.frequency = 0.07
	m._init_fields()
	m._place_rooms()
	m._plan_tunnels()
	for r in m.rooms:
		m._carve_room(r)
	for i in m.tunnels.size():
		m._carve_tunnel(m.tunnels[i], m.tunnel_built[i], m.tunnel_ends[i], m.tunnel_rads[i], m.tunnel_arch[i])
	m._features()
	m._shape_heights()
	m._apply_under_chasm()
	if m.depth == 1:
		m._raise_hatchery()
	m._read_cells()
	m._plan_doors()
	m._dress()
	m._plan_patrols()
	return m


## The floor passes if the stairs, every main room, and every key holder are reachable from start
## with vault vestibules blocked, vaults are reachable when unlocked, secrets are reachable when
## opened, and patrols/chasm landings are valid.
func is_valid() -> bool:
	if rooms.size() < 8 or start == exit:
		return false
	if start.distance_to(exit) <= 40.0:
		return false
	var seen := _flood(start, true)
	if not seen.has(exit):
		return false
	for i in rooms.size():
		var room := rooms[i]
		if room.cells.is_empty() or not walkable(room.centre):
			return false
		if room.get("is_vault", false) or room.get("is_secret", false):
			continue
		if not seen.has(room.centre):
			return false
	if vaults.is_empty():
		return false
	if depth >= 2 and vaults.size() < 2:
		return false
	if not vault_locked or key_rooms.size() < vaults.size():
		return false
	for kr in key_rooms:
		if kr < 0 or kr >= rooms.size() or not seen.has(rooms[kr].centre):
			return false
	var seen_unsealed := _flood(start, false, false)
	for v_idx in vaults:
		if not seen_unsealed.has(rooms[v_idx].centre):
			return false
	var seen_secrets := _flood(start, false, true)
	for sec_idx in secret_rooms:
		if seen.has(rooms[sec_idx].centre):
			return false
		if not seen_secrets.has(rooms[sec_idx].centre):
			return false
	if depth >= 2:
		if patrols.size() < 2:
			return false
		for loop in patrols:
			if loop.size() < 4:
				return false
			for c: Vector2i in loop:
				if not walkable(c) or not seen.has(c):
					return false
	for c: Vector2i in _chasm_above:
		if not walkable(c) or not seen.has(c):
			return false
	return true


func _flood(from: Vector2i, block_vaults := false, allow_secrets := false) -> Dictionary:
	var blocked := {}
	if block_vaults:
		for d in doors:
			if bool(d.get("locked", false)):
				for dc: Vector2i in d.cells:
					blocked[dc] = true
		for v_idx in vaults:
			for vc: Vector2i in rooms[v_idx].cells:
				blocked[vc] = true
	var seen := {}
	if not walkable(from) or blocked.has(from):
		return seen
	seen[from] = true
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n := c + d
			if seen.has(n) or blocked.has(n):
				continue
			var t := at(n)
			var ok := walkable(n) or (allow_secrets and (t == T.CRACKED or t == T.SECRET_DOOR))
			if ok:
				seen[n] = true
				todo.append(n)
	return seen


# --- grid helpers -------------------------------------------------------------

func idx(c: Vector2i) -> int:
	return c.y * w + c.x


func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h


func at(c: Vector2i) -> int:
	return cells[idx(c)] if inside(c) else T.WALL


func put(c: Vector2i, t: int) -> void:
	if inside(c):
		cells[idx(c)] = t


func walkable(c: Vector2i) -> bool:
	var t := at(c)
	return t != T.WALL and t != T.CHASM and t != T.LAVA and t != T.CRACKED and t != T.SECRET_DOOR


func world_of(c: Vector2i) -> Vector3:
	var x := (c.x + 0.5) * CELL
	var z := (c.y + 0.5) * CELL
	return Vector3(x, sample(floor_f, x, z), z)


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func height_at(p: Vector3) -> float:
	return sample(floor_f, p.x, p.z)


func ceil_at(p: Vector3) -> float:
	return sample(ceil_f, p.x, p.z)


func room_at(c: Vector2i) -> Dictionary:
	if not inside(c) or room_id[idx(c)] == 0:
		return {}
	return rooms[room_id[idx(c)] - 1]


## Bilinear read of a column field at a world position.
func sample(f: PackedFloat32Array, x: float, z: float) -> float:
	var gx := clampf(x / VOX, 0.0, nc - 1.001)
	var gz := clampf(z / VOX, 0.0, nc - 1.001)
	var ix := int(gx)
	var iz := int(gz)
	var fx := gx - ix
	var fz := gz - iz
	var i := iz * nc + ix
	return lerpf(lerpf(f[i], f[i + 1], fx), lerpf(f[i + nc], f[i + nc + 1], fx), fz)


# --- layout ---------------------------------------------------------------------

func _init_fields() -> void:
	nc = ceili(SIZE / VOX) + 1
	for f in [sdf, floor_f, ceil_f, rough, _fh_sum, _fh_w]:
		f.resize(nc * nc)
	sdf.fill(6.0)
	rough.fill(1.0)
	ceil_f.fill(3.8)
	_fh_sum.fill(0.0)
	_fh_w.fill(0.0)
	tint.resize(nc * nc)
	tint.fill(Biomes.of(depth).tunnel)
	cells.resize(w * h)
	room_id.resize(w * h)


func _shuffle_strings(arr: Array) -> Array:
	var out := arr.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


func _plan_kinds() -> Array[Dictionary]:
	var act := act_of(depth)
	var plan: Array[Dictionary] = []
	var add := func(kind: StringName, is_cp := false, is_vault := false, is_secret := false, secret_type := &"") -> void:
		plan.append({"kind": kind, "cp": is_cp, "is_vault": is_vault, "is_secret": is_secret, "secret_type": secret_type})

	if depth >= LAST_FLOOR:
		add.call(&"throne", true)
	elif archetype == &"tiered_gorge":
		add.call(&"crevasse", true)
	elif act == 3:
		add.call(&"furnace" if depth % 2 == 0 else &"vat_hall", true)
	elif act == 2:
		add.call(&"flooded_hall" if depth % 2 == 0 else &"hall", true)
	else:
		add.call(&"hall", true)

	if archetype != &"tiered_gorge":
		if act == 2:
			add.call(&"vat_hall" if depth % 2 == 0 else &"flooded_hall")
		elif act == 3:
			add.call(&"vat_hall" if (depth % 2 == 0 and depth < LAST_FLOOR) else &"furnace")

	match act:
		1:
			if depth == 1:
				for k: StringName in [&"larder", &"camp"]:
					add.call(k)
			else:
				var bag := _shuffle_strings([&"warren", &"barracks", &"idyll", &"camp", &"grotto", &"nest", &"larder"])
				add.call(bag[0])
				var has_goblin: bool = bag[0] in [&"warren", &"barracks"]
				var added := 1
				for k: StringName in bag.slice(1):
					if added >= 4:
						break
					if not has_goblin and added == 3:
						add.call(&"warren" if rng.randf() < 0.5 else &"barracks")
						has_goblin = true
					else:
						add.call(k)
					added += 1
				add.call(&"shrine")
				var flv := _shuffle_strings([&"blood_altar", &"gamble_chest", &"bones"])
				add.call(flv[0])
		2:
			var bag2 := _shuffle_strings([&"lake", &"bog", &"fungus", &"swamp", &"grotto", &"crevasse"])
			add.call(&"chasm" if rng.randf() < 0.55 else &"catwalk")
			for i in 3:
				add.call(bag2[i])
			if depth in [3, 4]:
				add.call(&"merchant")
			add.call(&"shrine")
			var flv2 := _shuffle_strings([&"blood_altar", &"gamble_chest", &"bones", &"lore_altar"])
			add.call(flv2[0])
		_:
			var bag3 := _shuffle_strings([&"gallery", &"archive_ruin", &"crevasse", &"fungus", &"flooded_hall"])
			add.call(&"chasm" if rng.randf() < 0.5 else &"catwalk")
			for i in 3:
				add.call(bag3[i])
			add.call(&"shrine")
			var flv3 := _shuffle_strings([&"blood_altar", &"gamble_chest", &"bones"])
			add.call(flv3[0])

	if archetype == &"tiered_gorge":
		add.call(&"catwalk" if act >= 2 else &"crevasse")

	add.call(&"exit")
	add.call(&"rest")
	add.call(&"start")
	add.call(&"vault", false, true, false)
	if depth >= 2:
		var rewards := _shuffle_strings([&"library", &"apothecary", &"pedestal", &"captives", &"lore_altar"])
		add.call(rewards[0], false, true, false)
	add.call(&"secret_stash", false, false, true, &"cracked")
	return plan


func _room_spec(item: Dictionary, size_tier: int) -> Dictionary:
	var kind: StringName = item.kind
	var is_centerpiece: bool = item.cp
	var is_vault: bool = item.is_vault
	var is_secret: bool = item.is_secret
	var k: Array = KINDS[kind]
	var shape: StringName = k[0]
	var r: float = k[1]
	var h_val: float = k[2]
	var angle := rng.randf() * PI
	var hx := 0.0
	var hy := 0.0
	if is_centerpiece and depth == 1:
		r = rng.randf_range(8.5, 10.0)
		h_val = rng.randf_range(7.5, 9.5)
		angle = (0.0 if rng.randi() % 2 == 0 else PI * 0.5)
		hx = r
		hy = r * 0.70
	elif is_centerpiece:
		match archetype:
			&"grand_atrium":
				r = rng.randf_range(21.5, 24.5)
				h_val = rng.randf_range(18.0, 20.0)
				angle = (0.0 if rng.randi() % 2 == 0 else PI * 0.5) + rng.randf_range(-0.22, 0.22)
				hx = r
				hy = r * rng.randf_range(0.68, 0.82)
			&"tiered_gorge":
				r = rng.randf_range(22.0, 25.5)
				h_val = rng.randf_range(18.0, 19.5)
			&"sunken_plaza":
				r = rng.randf_range(20.0, 23.5)
				h_val = rng.randf_range(16.5, 18.5)
				angle = (0.0 if rng.randi() % 2 == 0 else PI * 0.5) + rng.randf_range(-0.2, 0.2)
				hx = r
				hy = r * rng.randf_range(0.74, 0.88)
			&"open_warren":
				r = rng.randf_range(16.5, 20.5)
				h_val = rng.randf_range(14.5, 17.5)
				angle = (0.0 if rng.randi() % 2 == 0 else PI * 0.5) + rng.randf_range(-0.18, 0.18)
				hx = r
				hy = r * rng.randf_range(0.54, 0.72)
	elif is_vault:
		r = rng.randf_range(3.4, 3.9)
		h_val = rng.randf_range(4.3, 5.0)
	elif is_secret:
		r = 3.1
		h_val = 4.0
	elif kind in [&"start", &"rest"]:
		var vary := rng.randf_range(0.88, 1.06)
		r *= vary
		h_val *= rng.randf_range(0.95, 1.15)
	elif kind == &"exit":
		r = rng.randf_range(7.2, 9.6)
		h_val = rng.randf_range(8.5, 11.5)
	elif shape == &"hall":
		r = rng.randf_range(12.2, 15.0)
		h_val = rng.randf_range(12.5, 15.5)
		angle = (0.0 if rng.randi() % 2 == 0 else PI * 0.5) + rng.randf_range(-0.15, 0.15)
		hx = r
		hy = r * rng.randf_range(0.48, 0.62)
	else:
		# varied room scales: 0 = tight alcove, 1 = medium chamber, 2 = sweeping cavern
		match size_tier:
			0:
				r = rng.randf_range(4.2, 5.6)
				h_val = rng.randf_range(4.4, 5.8)
			1:
				r = rng.randf_range(7.6, 10.8)
				h_val = rng.randf_range(6.8, 10.0)
			_:
				var scale := 1.2 if archetype == &"open_warren" else 1.0
				r = clampf(rng.randf_range(11.0, 13.6) * scale, 11.0, 16.5)
				h_val = rng.randf_range(11.0, 14.8)
	var act := act_of(depth)
	var base_col: Color = k[3]
	var act_col: Color = Biomes.of(depth).rock
	var col_blend := 0.35 if kind == &"furnace" else (0.55 if act >= 2 else 0.45)
	var room_col := base_col.lerp(act_col, col_blend)
	return {
		"kind": kind, "shape": shape, "pos": Vector2.ZERO, "r": r, "height": h_val,
		"color": room_col, "cells": [] as Array[Vector2i], "centre": Vector2i.ZERO,
		"role": &"", "angle": angle, "hx": hx, "hy": hy, "base_y": 0.0,
		"centerpiece": is_centerpiece, "is_vault": is_vault, "is_secret": is_secret,
		"secret_type": item.secret_type,
	}


func _dir_radius(room: Dictionary, dir: Vector2) -> float:
	if room.shape == &"hall":
		var u := dir.rotated(-room.angle).abs()
		var box_r := minf(room.hx / maxf(u.x, 0.001), room.hy / maxf(u.y, 0.001))
		var cut_r := 1.55 / maxf(u.x / maxf(room.hx, 1.0) + u.y / maxf(room.hy, 1.0), 0.001)
		return minf(box_r, cut_r)
	if room.shape == &"crevasse" and room.r >= 16.0:
		var u := dir.rotated(-room.angle).abs()
		return minf(room.r * 1.05 / maxf(u.x, 0.001), room.r * 0.58 / maxf(u.y, 0.001))
	return room.r


func _fits(p: Vector2, spec: Dictionary, placed: Array[Dictionary], gap := 0.9, pad := 2.0) -> bool:
	if (spec.is_vault or spec.is_secret) and not _chasm_above.is_empty():
		for c: Vector2i in _chasm_above:
			if p.distance_to(Vector2(c.x + 0.5, c.y + 0.5)) < spec.r + 3.8:
				return false
	for o in placed:
		var delta := p - (o.pos as Vector2)
		var dist := delta.length()
		if dist < 0.01:
			return false
		var dir := delta / dist
		var o_rad := _dir_radius(o, dir)
		var s_rad := _dir_radius(spec, -dir)
		var min_d := maxf((s_rad + o_rad) * gap + pad, o_rad + 3.6)
		if dist < min_d:
			return false
	return true


func _place_rooms() -> void:
	var order := _plan_kinds()
	# order placement: centerpiece -> start/exit -> rest/vault -> remaining caverns & halls -> secret
	var ordered: Array[Dictionary] = []
	var tier_bag := 0
	for item in order:
		var k: StringName = item.kind
		var is_cp: bool = item.cp
		var tier := 1
		if not is_cp and not item.is_vault and not item.is_secret and k not in [&"start", &"exit", &"rest", &"hall", &"throne", &"flooded_hall", &"vat_hall", &"furnace"]:
			tier = [0, 2, 1, 0, 2][tier_bag % 5]
			tier_bag += 1
		var prio := 0 if is_cp else (1 if k in [&"start", &"exit"] else (2 if (k == &"rest" or item.is_vault) else (4 if item.is_secret else 3)))
		ordered.append({"kind": k, "cp": is_cp, "is_vault": item.is_vault, "is_secret": item.is_secret, "secret_type": item.secret_type, "tier": tier, "prio": prio})
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.prio < b.prio)

	var flip := rng.randi() % 2 == 0
	var lo := 0.24 if depth == 1 else 0.16
	var hi := 0.76 if depth == 1 else 0.84
	var corner_a := Vector2(SIZE * lo, SIZE * (lo + 0.02 if flip else hi - 0.02))
	var corner_b := Vector2(SIZE * hi, SIZE * (hi - 0.02 if flip else lo + 0.02))
	if rng.randi() % 2 == 0:
		var swap := corner_a
		corner_a = corner_b
		corner_b = swap

	var linear_slots := [Vector2.ZERO]
	var linear_idx := 0
	if depth == 1:
		linear_slots.clear()
		var dir_ab := (corner_b - corner_a)
		var perp_ab := dir_ab.orthogonal().normalized()
		for step_f: float in [0.50, 0.28, 0.72, 0.40, 0.62]:
			linear_slots.append(corner_a + dir_ab * step_f + perp_ab * rng.randf_range(-2.5, 2.5))
	var best: Array[Dictionary] = []
	for attempt in 4:
		var out: Array[Dictionary] = []
		var hug_left := 2 if (archetype == &"grand_atrium" and depth >= 2) else 0
		linear_idx = 0
		for item in ordered:
			var kind: StringName = item.kind
			var spec := _room_spec(item, item.tier)
			var base_r: float = spec.r
			var base_hx: float = spec.hx
			var base_hy: float = spec.hy
			var placed_ok := false
			for t in 160:
				var r: float = spec.r
				if t > 85 and not item.cp and not item.is_vault and not item.is_secret and kind not in [&"start", &"exit", &"rest", &"hall", &"throne"]:
					r = maxf(3.8, base_r * 0.76)
					spec.r = r
					if spec.shape == &"hall":
						spec.hx = base_hx * 0.8
						spec.hy = base_hy * 0.8
				var p: Vector2
				if depth == 1 and not item.is_vault and not item.is_secret and kind not in [&"start", &"exit"]:
					var base_pt: Vector2 = linear_slots[mini(linear_idx, linear_slots.size() - 1)]
					p = base_pt + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0)) if t < 60 else Vector2(rng.randf_range(r + 4.0, SIZE - r - 4.0), rng.randf_range(r + 4.0, SIZE - r - 4.0))
				elif item.cp:
					p = Vector2(SIZE * 0.5, SIZE * 0.5) + Vector2(rng.randf_range(-5.5, 5.5), rng.randf_range(-5.5, 5.5))
				elif kind == &"start":
					p = corner_a + Vector2(rng.randf_range(-5.0, 5.0), rng.randf_range(-7.0, 7.0))
				elif kind == &"exit":
					p = corner_b + Vector2(rng.randf_range(-5.0, 5.0), rng.randf_range(-7.0, 7.0))
				elif hug_left > 0 and t < 60 and not out.is_empty():
					var ang := rng.randf() * TAU
					var hub := out[0]
					var hr := _dir_radius(hub, Vector2.from_angle(ang))
					p = (hub.pos as Vector2) + Vector2.from_angle(ang) * (hr + r * 0.76 + 1.5)
				else:
					p = Vector2(rng.randf_range(r + 4.0, SIZE - r - 4.0), rng.randf_range(r + 4.0, SIZE - r - 4.0))
				var bound_x := maxf(spec.hx, r) if spec.shape == &"hall" else r
				var bound_y := maxf(spec.hy, r) if spec.shape == &"hall" else r
				p = p.clamp(Vector2(bound_x + 4.0, bound_y + 4.0), Vector2(SIZE - bound_x - 4.0, SIZE - bound_y - 4.0))
				var gap := 0.75 if (hug_left > 0 and t < 60 and not item.is_vault and not item.is_secret) else (0.98 if (item.is_vault or item.is_secret) else 0.88)
				var pad := 1.0 if (hug_left > 0 and t < 60 and not item.is_vault and not item.is_secret) else (3.2 if (item.is_vault or item.is_secret) else 1.8)
				if _fits(p, spec, out, gap, pad):
					spec.pos = p
					spec.centre = Vector2i(p)
					out.append(spec)
					if depth == 1 and not item.is_vault and not item.is_secret and kind not in [&"start", &"exit"]:
						linear_idx += 1
					if hug_left > 0 and t < 60 and not item.cp and not item.is_vault and not item.is_secret and kind not in [&"start", &"exit", &"rest"]:
						hug_left -= 1
					placed_ok = true
					break
			if not placed_ok and (item.is_vault or kind in [&"start", &"exit", &"rest"]):
				break
		if out.size() > best.size():
			best = out
		if best.size() == ordered.size():
			break
	rooms = best


func _index_of(kind: StringName) -> int:
	for i in rooms.size():
		if rooms[i].kind == kind:
			return i
	return -1


## Minimum spanning tree over every main room, a few loops, then vaults and secret rooms hung
## off their nearest main neighbour by a single way in.
func _plan_tunnels() -> void:
	vaults.clear()
	secret_rooms.clear()
	var main: Array[int] = []
	for i in rooms.size():
		if rooms[i].get("is_vault", false):
			vaults.append(i)
		elif rooms[i].get("is_secret", false):
			secret_rooms.append(i)
		else:
			main.append(i)
	if main.is_empty():
		return
	var edges := {}
	var tree: Array[int] = [main[0]]
	while tree.size() < main.size():
		var best := Vector2i(-1, -1)
		var bd := INF
		for a in tree:
			for b in main:
				if tree.has(b):
					continue
				var d: float = rooms[a].pos.distance_to(rooms[b].pos)
				if d < bd:
					bd = d
					best = Vector2i(a, b)
		tree.append(best.y)
		edges[best] = true
	var loops := 0
	if depth >= 2:
		for t in 80:
			var a := main[rng.randi() % main.size()]
			var b := main[rng.randi() % main.size()]
			if a == b or loops >= 3 or edges.has(Vector2i(a, b)) or edges.has(Vector2i(b, a)):
				continue
			if rooms[a].pos.distance_to(rooms[b].pos) < 36.0:
				edges[Vector2i(a, b)] = true
				loops += 1
	var hosts_used := {}
	for v_idx in vaults:
		var near := -1
		var nd := INF
		for i in main:
			if rooms[i].kind in [&"start", &"exit"]:
				continue
			var penalty := 18.0 if hosts_used.has(i) else 0.0
			var d: float = rooms[i].pos.distance_to(rooms[v_idx].pos) + penalty
			if d < nd:
				nd = d
				near = i
		if near < 0:
			near = main[0]
		hosts_used[near] = true
		edges[Vector2i(near, v_idx)] = true
	for sec_idx in secret_rooms:
		var near := -1
		var nd := INF
		for i in main:
			if rooms[i].kind in [&"start", &"exit"]:
				continue
			var penalty := 22.0 if hosts_used.has(i) else 0.0
			var d: float = rooms[i].pos.distance_to(rooms[sec_idx].pos) + penalty
			if d < nd:
				nd = d
				near = i
		if near < 0:
			near = main[0]
		hosts_used[near] = true
		edges[Vector2i(near, sec_idx)] = true
	if archetype == &"grand_atrium" and depth >= 2 and not rooms.is_empty():
		var hub_pos: Vector2 = rooms[0].pos
		for i in main:
			if i == 0 or edges.has(Vector2i(0, i)) or edges.has(Vector2i(i, 0)):
				continue
			var dir := (rooms[i].pos as Vector2 - hub_pos).normalized()
			var gap_d: float = rooms[i].pos.distance_to(hub_pos) - _dir_radius(rooms[0], dir) - _dir_radius(rooms[i], -dir)
			if gap_d < 8.5:
				edges[Vector2i(0, i)] = true
	_assign_roles(edges, main)
	_assign_elevations(edges)
	for e: Vector2i in edges:
		var ra := rooms[e.x]
		var rb := rooms[e.y]
		var a: Vector2 = ra.pos
		var b: Vector2 = rb.pos
		var is_vault := bool(ra.get("is_vault", false) or rb.get("is_vault", false))
		var is_secret := bool(ra.get("is_secret", false) or rb.get("is_secret", false))
		var built: bool = (ra.shape != &"lobed" and rb.shape != &"lobed") or is_vault or is_secret
		for r_idx: int in [e.x, e.y]:
			if not is_vault and not is_secret and rooms[r_idx].shape in [&"cluster", &"atoll", &"crevasse", &"lobed"]:
				built = false
		var dist_edge := maxf(a.distance_to(b) - _dir_radius(ra, (b - a).normalized()) - _dir_radius(rb, (a - b).normalized()), 0.0)
		var is_arch := archetype == &"grand_atrium" and (e.x == 0 or e.y == 0) and not is_vault and not is_secret and dist_edge < 9.0
		var rad := 2.35
		if is_secret:
			rad = rng.randf_range(1.4, 1.65)
		elif is_vault:
			rad = rng.randf_range(1.85, 2.1)
		elif is_arch:
			rad = rng.randf_range(3.4, 4.3)
		elif minf(ra.r, rb.r) < 5.6 and rng.randf() < 0.65:
			rad = rng.randf_range(1.5, 1.85)
		elif archetype == &"open_warren":
			rad = rng.randf_range(2.5, 3.4)
		else:
			rad = rng.randf_range(2.15, 2.95)
		var side := (b - a).orthogonal().normalized()
		var bend := rng.randf_range(-7.0, 7.0) if (not built and not is_arch) else 0.0
		var wig := rng.randf_range(0.6, 2.2) if (not built and not is_arch) else 0.0
		var ph := rng.randf() * TAU
		var steps := maxi(4, int(a.distance_to(b) / 2.5))
		var line := PackedVector2Array()
		for i in steps + 1:
			var f := i / float(steps)
			var p := a.lerp(b, f) + side * (sin(f * PI) * bend + sin(f * TAU * 1.7 + ph) * wig * sin(f * PI))
			line.append(p.clamp(Vector2.ONE * 3.5, Vector2.ONE * (SIZE - 3.5)))
		tunnels.append(line)
		tunnel_built.append(built)
		tunnel_ends.append(e)
		tunnel_rads.append(rad)
		tunnel_arch.append(is_arch)


func _assign_elevations(edges: Dictionary) -> void:
	if depth == 1:
		for r in rooms:
			r.base_y = 0.25 if r.kind in [&"start", &"rest", &"exit"] else rng.randf_range(0.25, 0.7)
		return
	var flip_hi := rng.randi() % 2 == 0
	for i in rooms.size():
		var r := rooms[i]
		var k: StringName = r.kind
		if r.centerpiece:
			match archetype:
				&"sunken_plaza":
					r.base_y = 0.25
				&"tiered_gorge":
					r.base_y = rng.randf_range(0.25, 0.55)
				&"grand_atrium":
					r.base_y = rng.randf_range(0.5, 1.1)
				_:
					r.base_y = rng.randf_range(0.6, 1.8)
		elif k in [&"swamp", &"idyll", &"lake", &"bog", &"flooded_hall"]:
			r.base_y = rng.randf_range(0.0, 0.28)
		elif k in [&"camp", &"warren"]:
			r.base_y = rng.randf_range(0.1, 1.1)
		elif k == &"start":
			r.base_y = rng.randf_range(0.2, 0.9) if flip_hi else rng.randf_range(2.6, 3.8)
		elif k == &"exit":
			r.base_y = rng.randf_range(2.8, 4.0) if flip_hi else rng.randf_range(0.2, 0.9)
		else:
			var band := rng.randi() % 3
			r.base_y = [rng.randf_range(0.1, 0.9), rng.randf_range(1.4, 2.4), rng.randf_range(2.8, 4.0)][band]
	# match vault/secret rooms to their host room elevation for clean doorway thresholds
	for e: Vector2i in edges:
		var ra := rooms[e.x]
		var rb := rooms[e.y]
		if rb.get("is_vault", false) or rb.get("is_secret", false):
			rb.base_y = ra.base_y
		elif ra.get("is_vault", false) or ra.get("is_secret", false):
			ra.base_y = rb.base_y
	# relax elevation deltas so connecting tunnels stay smoothly walkable
	for pass_i in 3:
		for e: Vector2i in edges:
			var ra := rooms[e.x]
			var rb := rooms[e.y]
			if ra.get("is_vault", false) or rb.get("is_vault", false) or ra.get("is_secret", false) or rb.get("is_secret", false):
				continue
			var span := maxf((ra.pos as Vector2).distance_to(rb.pos as Vector2) - (ra.r * 0.5 + rb.r * 0.5), 4.5)
			var max_dy := span * 0.44
			var dy: float = rb.base_y - ra.base_y
			if absf(dy) > max_dy:
				var excess := absf(dy) - max_dy
				var fix_a: bool = not ra.centerpiece and ra.kind not in [&"swamp", &"idyll", &"lake", &"bog", &"flooded_hall"]
				var fix_b: bool = not rb.centerpiece and rb.kind not in [&"swamp", &"idyll", &"lake", &"bog", &"flooded_hall"]
				if fix_a and fix_b:
					ra.base_y += signf(dy) * excess * 0.5
					rb.base_y -= signf(dy) * excess * 0.5
				elif fix_b:
					rb.base_y = clampf(ra.base_y + signf(dy) * max_dy, 0.0, 4.2)
				elif fix_a:
					ra.base_y = clampf(rb.base_y - signf(dy) * max_dy, 0.0, 4.2)


## Which room is for what: the way from start to stairs, the rest camp, key holders for each
## vault, and optional secret-door side rooms.
func _assign_roles(edges: Dictionary, main: Array[int]) -> void:
	key_rooms.clear()
	key_room = -1
	var s := _index_of(&"start")
	var x := _index_of(&"exit")
	for r in rooms:
		r.role = r.kind
	if s < 0 or x < 0:
		return
	var adj := {}
	var deg := {}
	for e: Vector2i in edges:
		deg[e.x] = int(deg.get(e.x, 0)) + 1
		deg[e.y] = int(deg.get(e.y, 0)) + 1
		if rooms[e.x].get("is_vault", false) or rooms[e.y].get("is_vault", false):
			continue
		if rooms[e.x].get("is_secret", false) or rooms[e.y].get("is_secret", false):
			continue
		adj[e.x] = adj.get(e.x, []) + [e.y]
		adj[e.y] = adj.get(e.y, []) + [e.x]
	var prev := {s: -1}
	var q: Array[int] = [s]
	while not q.is_empty():
		var c: int = q.pop_front()
		for n: int in adj.get(c, []):
			if not prev.has(n):
				prev[n] = c
				q.append(n)
	critical.clear()
	var cur := x
	while cur != -1 and prev.has(cur):
		critical.push_front(cur)
		cur = prev[cur]
	rooms[s].role = &"start"
	rooms[x].role = &"stairs"
	var rest := _index_of(&"rest")
	if rest >= 0:
		rooms[rest].role = &"rest"
	for i in critical.size():
		if rooms[critical[i]].shape == &"hall" or rooms[critical[i]].kind == &"throne":
			rooms[critical[i]].role = &"hall"
	for v_idx in vaults:
		rooms[v_idx].role = &"vault"
		var far := -1
		var fd := -1.0
		# prefer caverns not already holding a key
		for pass_i in 2:
			for i in main:
				if i == s or i == x or i == rest or rooms[i].kind == &"merchant":
					continue
				if key_rooms.has(i):
					continue
				if pass_i == 0 and rooms[i].shape in [&"ruin", &"hall"]:
					continue
				var d: float = rooms[i].pos.distance_to(rooms[v_idx].pos)
				if d > fd:
					fd = d
					far = i
			if far >= 0:
				break
		if far >= 0:
			key_rooms.append(far)
	if not key_rooms.is_empty():
		key_room = key_rooms[0]
	# turn at most one dead-end side ruin room (never start/exit/rest/shrine/merchant/key) into a secret_door room
	for i in main:
		if int(deg.get(i, 0)) != 1:
			continue
		var r := rooms[i]
		if i == s or i == x or i == rest or key_rooms.has(i) or critical.has(i):
			continue
		if r.shape != &"ruin" or r.kind in [&"shrine", &"merchant", &"larder"]:
			continue
		r.is_secret = true
		r.secret_type = &"secret_door"
		secret_rooms.append(i)
		break


# --- carving -----------------------------------------------------------------------

func _span(lo: float, hi: float) -> Vector2i:
	return Vector2i(maxi(0, floori(lo / VOX)), mini(nc - 1, ceili(hi / VOX)))


func _smin(a: float, b: float, k: float) -> float:
	var t := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, t) - k * t * (1.0 - t)


func _seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


func _carve_room(room: Dictionary) -> void:
	var c: Vector2 = room.pos
	var r: float = room.r
	var shape: StringName = room.shape
	var built := shape == &"ruin" or shape == &"hall"
	var k1 := rng.randi_range(2, 3)
	var k2 := rng.randi_range(5, 7)
	var ph1 := rng.randf() * TAU
	var ph2 := rng.randf() * TAU
	var angle: float = room.angle
	var blobs: Array[Vector3] = []
	if shape == &"cluster":
		blobs.append(Vector3(c.x, c.y, r * 0.55))
		for i in 6:
			var a := ph1 + TAU * i / 6.0 + rng.randf_range(-0.4, 0.4)
			var d := r * rng.randf_range(0.45, 0.75)
			blobs.append(Vector3(c.x + cos(a) * d, c.y + sin(a) * d, r * rng.randf_range(0.22, 0.42)))
	var spine := PackedVector2Array()
	var lo_b := c - Vector2.ONE * ((maxf(room.hx, room.hy) if shape == &"hall" else r) * 1.45 + 3.5)
	var hi_b := c + Vector2.ONE * ((maxf(room.hx, room.hy) if shape == &"hall" else r) * 1.45 + 3.5)
	if shape == &"crevasse":
		var dir := Vector2.from_angle(angle)
		var sway := 3.5 if r >= 16.0 else 2.5
		lo_b = Vector2(INF, INF)
		hi_b = Vector2(-INF, -INF)
		var pad_b := (12.0 if r >= 16.0 else 7.0)
		for i in 5:
			var f := i / 4.0 - 0.5
			var sp := c + dir * f * r * 1.9 + dir.orthogonal() * rng.randf_range(-sway, sway)
			spine.append(sp)
			lo_b = lo_b.min(sp - Vector2.ONE * pad_b)
			hi_b = hi_b.max(sp + Vector2.ONE * pad_b)
	var ca := cos(-angle)
	var sa := sin(-angle)
	var xs := _span(lo_b.x, hi_b.x)
	var zs := _span(lo_b.y, hi_b.y)
	for iz in range(zs.x, zs.y + 1):
		for ix in range(xs.x, xs.y + 1):
			var p := Vector2(ix * VOX, iz * VOX)
			if not built:
				p += Vector2(_warp.get_noise_2d(p.x, p.y), _warp.get_noise_2d(p.x + 71.0, p.y - 33.0)) * 3.2
			var q := p - c
			var len := q.length()
			var d := 99.0
			match shape:
				&"lobed", &"atoll":
					var th := q.angle()
					var rr := r * (0.92 + 0.22 * sin(th * k1 + ph1) + 0.13 * sin(th * k2 + ph2))
					d = len - rr
					if shape == &"atoll":
						# a rock heart left standing in the middle, with a way round it
						d = maxf(d, r * 0.24 * (1.0 + 0.3 * sin(th * 3.0 + ph2)) - len)
				&"cluster":
					for b in blobs:
						d = _smin(d, p.distance_to(Vector2(b.x, b.y)) - b.z, 1.4)
				&"crevasse":
					var base_w := 8.5 if r >= 16.0 else 3.4
					var taper := 1.4 if r >= 16.0 else 0.7
					for i in spine.size() - 1:
						var width := base_w - absf(i - 1.5) * taper
						d = _smin(d, _seg(p, spine[i], spine[i + 1]) - width, 1.4 if r >= 16.0 else 1.0)
				&"ruin":
					# an eight-sided hall, turned at whatever angle it was built
					var ux := absf(q.x * ca - q.y * sa)
					var uy := absf(q.x * sa + q.y * ca)
					d = maxf(maxf(ux, uy) - r * 0.82, (ux + uy) * 0.7071 - r * 0.95)
				&"hall":
					# a grand rectangular hall with cut corners, long side first
					var ux2 := absf(q.x * ca - q.y * sa)
					var uy2 := absf(q.x * sa + q.y * ca)
					var hx: float = room.hx * 0.95
					var hy: float = room.hy
					d = maxf(maxf(ux2 - hx, uy2 - hy), (ux2 / hx + uy2 / hy - 1.55) * minf(hx, hy) * 0.7)
			var i := iz * nc + ix
			if d < sdf[i]:
				sdf[i] = _smin(sdf[i], d, 0.8)
			if d < 3.0:
				var fw := clampf(2.4 - d * 0.6, 0.02, 2.4)
				_fh_sum[i] += room.base_y * fw
				_fh_w[i] += fw
			# height and colour: the dome rises away from the walls above room.base_y
			var dome := clampf(-d / (r * 0.55), 0.0, 1.0)
			ceil_f[i] = maxf(ceil_f[i], minf(room.base_y + lerpf(3.5, room.height, sin(dome * PI * 0.5)), WALL_H))
			var near := clampf(1.0 - (d - 0.5) / 3.0, 0.0, 1.0)
			if near > 0.0:
				tint[i] = tint[i].lerp(room.color, near)
				if built:
					var built_rough := clampf((d - 1.1) * 0.45, 0.0, 1.0)
					rough[i] = minf(rough[i], minf(1.0 - near, built_rough))


func _carve_tunnel(line: PackedVector2Array, built: bool, ends: Vector2i, base_rad: float, is_arch: bool) -> void:
	var ph := rng.randf() * TAU
	var a_y: float = rooms[ends.x].base_y
	var b_y: float = rooms[ends.y].base_y
	var ceil_h := rng.randf_range(6.8, 9.2) if is_arch else (rng.randf_range(4.5, 6.5) if archetype == &"open_warren" else rng.randf_range(3.8, 5.2))
	if base_rad < 1.9:
		ceil_h = rng.randf_range(3.4, 4.2)
	for s in line.size() - 1:
		var a := line[s]
		var b := line[s + 1]
		var f := (s + 0.5) / float(line.size() - 1)
		var ty := lerpf(a_y, b_y, smoothstep(0.16, 0.84, f))
		var rad := base_rad + sin(s * 1.3 + ph) * (0.45 if (not built and base_rad > 1.95) else 0.0)
		var xs := _span(minf(a.x, b.x) - rad - 3.0, maxf(a.x, b.x) + rad + 3.0)
		var zs := _span(minf(a.y, b.y) - rad - 3.0, maxf(a.y, b.y) + rad + 3.0)
		for iz in range(zs.x, zs.y + 1):
			for ix in range(xs.x, xs.y + 1):
				var p := Vector2(ix * VOX, iz * VOX)
				var i := iz * nc + ix
				var warp := _warp.get_noise_2d(p.x * 1.4, p.y * 1.4) * 0.8 * rough[i]
				var d := _seg(p, a, b) - rad - (warp if not built else 0.0)
				if d < sdf[i]:
					sdf[i] = _smin(sdf[i], d, 0.7) if is_arch else d
				if d < 2.2:
					var wt := clampf(1.6 - d * 0.5, 0.02, 1.6) * (0.2 + 0.8 * sin(f * PI))
					_fh_sum[i] += ty * wt
					_fh_w[i] += wt
					var dome := clampf(-d / maxf(rad, 0.5), 0.0, 1.0)
					ceil_f[i] = maxf(ceil_f[i], minf(ty + lerpf(3.4, ceil_h, sin(dome * PI * 0.5)), WALL_H))
				if built and d < 2.0:
					# laid stone: flat floor, ashlar walls, Act-tinted
					rough[i] = minf(rough[i], clampf(d * 0.5, 0.0, 1.0))
					var built_col: Color = Biomes.of(depth).rock.darkened(0.18)
					tint[i] = tint[i].lerp(built_col, clampf(1.0 - d * 0.5, 0.0, 1.0))


func _add_terrace(pos: Vector2, r: float, y: float, ramp_angle: float, has_ramp: bool, rx := -1.0, ry := -1.0, box := false, built := false, layer := 1) -> void:
	terraces.append({
		"pos": pos, "r": r, "y": y, "ramp_angle": ramp_angle, "has_ramp": has_ramp,
		"rx": r if rx < 0.0 else rx, "ry": r if ry < 0.0 else ry,
		"box": box, "built": built, "layer": layer,
	})


func _near_protected(p: Vector2, margin := 4.0) -> bool:
	for room in rooms:
		if (room.kind in [&"start", &"exit", &"rest"] or room.get("is_vault", false) or room.get("is_secret", false)) and p.distance_to(room.pos) < room.r + margin:
			return true
	return false


## Pools, sunken basins, raised terraces, bridges, and pillars.
func _features() -> void:
	for room in rooms:
		var c: Vector2 = room.pos
		var r: float = room.r
		var by: float = room.base_y
		var along := Vector2.from_angle(room.angle)
		var across := along.orthogonal()
		match room.kind:
			&"swamp":
				if by <= 0.4:
					for i in 6:
						var p := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * r * 0.72
						pools.append(Vector3(p.x, p.y, rng.randf_range(1.4, minf(3.2, r * 0.35))))
			&"lake":
				if by <= 0.45:
					pools.append(Vector3(c.x, c.y, clampf(r * 0.45, 3.2, 5.4)))
					for i in 2:
						var p := c + Vector2.from_angle(rng.randf() * TAU) * r * 0.42
						pools.append(Vector3(p.x, p.y, rng.randf_range(1.8, 2.8)))
			&"bog":
				if by <= 0.45:
					for i in 4:
						var p := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * r * 0.65
						pools.append(Vector3(p.x, p.y, rng.randf_range(1.3, 2.3)))
			&"idyll":
				if by <= 0.4:
					var p := c + Vector2.from_angle(rng.randf() * TAU) * r * 0.35
					pools.append(Vector3(p.x, p.y, clampf(r * 0.32, 1.5, 4.2)))
					pools.append(Vector3(p.x + 2.5, p.y + 1.5, clampf(r * 0.2, 1.2, 3.0)))
			&"grotto", &"fungus":
				if by <= 0.4 and r >= 6.5:
					pools.append(Vector3(c.x, c.y, clampf(r * 0.28, 1.4, 3.5)))
		if room.kind in [&"idyll", &"camp", &"grotto", &"fungus", &"warren"] and r >= 7.0:
			for i in 3:
				var p := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(r * 0.45, r * 0.78)
				pillars.append(Vector3(p.x, p.y, rng.randf_range(0.5, 1.15)))
		elif room.kind in [&"merchant", &"shrine", &"barracks"] and r >= 5.2:
			for pi in 4:
				var ang: float = float(room.angle) + PI * 0.25 + PI * 0.5 * float(pi)
				var pr: float = r * 0.68
				var pp: Vector2 = c + Vector2.from_angle(ang) * pr
				if room.kind == &"merchant" and pp.distance_to(c) < 3.6:
					continue
				pillars.append(Vector3(pp.x, pp.y, 0.55))

		# archetype centerpieces and multi-tiered verticality
		if room.centerpiece:
			match archetype:
				&"grand_atrium":
					var hx: float = room.hx
					var hy: float = room.hy
					# raised side balconies overlooking the atrium floor
					for s: float in [-1.0, 1.0]:
						var bp := c + across * s * hy * 0.6
						_add_terrace(bp, hy * 0.34, by + rng.randf_range(1.9, 2.7), room.angle + (0.0 if s > 0 else PI), true, hx * 0.48, hy * 0.24, true, true, 1)
					# central dais or dry sunken pit
					if by >= 1.0 and rng.randf() < 0.5:
						_add_terrace(c, minf(hx, hy) * 0.36, by - 1.05, room.angle, false, hx * 0.38, hy * 0.32, true, true, 0)
					else:
						_add_terrace(c, minf(hx, hy) * 0.32, by + 1.65, room.angle, true, hx * 0.32, hy * 0.26, true, true, 1)
					# high overlook ledges in outer corners
					for s: float in [-1.0, 1.0]:
						var lp := c + along * s * hx * 0.56 - across * s * hy * 0.56
						if not near_tunnel(lp, 3.0) and not _near_protected(lp, 3.5):
							_add_terrace(lp, 2.6, by + 3.2, room.angle + PI, false, 2.6, 2.2, true, true, 2)
				&"tiered_gorge":
					# deep water/rubble channel down the middle of the gorge
					_add_terrace(c, r * 0.9, -0.72, room.angle, false, r * 0.92, 2.5, true, false, 0)
					# dry stone bridges crossing the gorge channel
					for f: float in [-0.36, 0.36]:
						_add_terrace(c + along * r * f, 3.6, by + 0.35, room.angle + PI * 0.5, true, 2.4, 4.2, true, true, 1)
					# stepped stone terraces along both gorge walls
					for s: float in [-1.0, 1.0]:
						var t1 := c + across * s * 6.2
						_add_terrace(t1, r * 0.72, by + 1.8, room.angle + (0.0 if s > 0 else PI), true, r * 0.68, 2.8, true, false, 1)
						var t2 := c + across * s * 9.2
						_add_terrace(t2, r * 0.45, by + 3.5, room.angle + (PI if s > 0 else 0.0), true, r * 0.42, 2.2, true, false, 2)
				&"sunken_plaza":
					var hx: float = room.hx
					var hy: float = room.hy
					# shallow flooded basin across the plaza
					_add_terrace(c, r * 0.85, -0.62, room.angle, false, hx * 0.82, hy * 0.82, true, true, 0)
					# dry stone causeways along the main axes
					_add_terrace(c, hx * 0.88, 0.35, room.angle, true, hx * 0.88, 2.1, true, true, 1)
					_add_terrace(c, hy * 0.88, 0.35, room.angle + PI * 0.5, true, hy * 0.88, 2.1, true, true, 1)
					# raised stone islands / dais platforms rising out of the water
					_add_terrace(c, 4.2, 1.75, room.angle, true, 4.2, 4.2, false, true, 2)
					for s: float in [-1.0, 1.0]:
						var ip := c + along * s * hx * 0.48 + across * s * hy * 0.44
						_add_terrace(ip, 3.4, rng.randf_range(2.2, 3.0), (c - ip).angle(), true, 3.5, 3.0, true, true, 2)
						pillars.append(Vector3(ip.x - across.x * s * 2.2, ip.y - across.y * s * 2.2, 0.9))
				&"open_warren":
					var hx: float = room.hx
					var hy: float = room.hy
					for s: float in [-1.0, 1.0]:
						var bp := c + across * s * hy * 0.54
						_add_terrace(bp, 3.8, by + rng.randf_range(1.7, 2.5), (c - bp).angle(), true, hx * 0.45, hy * 0.25, true, true, 1)
		elif r >= 9.5 and room.kind not in [&"start", &"exit", &"rest", &"vault", &"chasm", &"catwalk", &"furnace"]:
			# secondary large rooms also get terraces or sunken pits
			if room.shape == &"hall":
				var hx: float = room.hx
				var hy: float = room.hy
				var s := 1.0 if rng.randi() % 2 == 0 else -1.0
				_add_terrace(c + across * s * hy * 0.5, hy * 0.45, by + 1.8, (c - (c + across * s * hy * 0.5)).angle(), true, hx * 0.55, hy * 0.28, true, true, 1)
			elif rng.randf() < 0.72:
				var off := Vector2.from_angle(rng.randf() * TAU) * r * 0.32
				var tp := c + off
				if by >= 1.25 and rng.randf() < 0.45 and not near_tunnel(tp, 2.8) and not _near_protected(tp, 4.0):
					_add_terrace(tp, r * 0.38, by - 1.15, rng.randf() * TAU, false, -1.0, -1.0, false, false, 0)
				else:
					_add_terrace(tp, r * 0.36, by + rng.randf_range(1.6, 2.6), (c - tp).angle(), true, -1.0, -1.0, false, false, 1)

	# pillars never stand in a tunnel's way
	pillars = pillars.filter(func(q: Vector3) -> bool:
		for line in tunnels:
			for s in line.size() - 1:
				if _seg(Vector2(q.x, q.y), line[s], line[s + 1]) < q.z + 1.8:
					return false
		return true)
	for q in pillars:
		var xs := _span(q.x - q.z - 2.0, q.x + q.z + 2.0)
		var zs := _span(q.y - q.z - 2.0, q.y + q.z + 2.0)
		for iz in range(zs.x, zs.y + 1):
			for ix in range(xs.x, xs.y + 1):
				var i := iz * nc + ix
				var p := Vector2(ix * VOX, iz * VOX)
				var d := q.z - p.distance_to(Vector2(q.x, q.y)) + _warp.get_noise_2d(p.x * 3.0, p.y * 3.0) * 0.35
				sdf[i] = maxf(sdf[i], d)


func _shape_heights() -> void:
	for iz in nc:
		for ix in nc:
			var i := iz * nc + ix
			var x := ix * VOX
			var z := iz * VOX
			var base := (_fh_sum[i] / _fh_w[i]) if _fh_w[i] > 0.001 else 0.0
			floor_f[i] = base + _bump.get_noise_2d(x, z) * 0.28 * rough[i]
			ceil_f[i] += _bump.get_noise_2d(x * 2.3 + 40.0, z * 2.3) * 1.3 * rough[i]
			# the rim of the world is always rock
			var edge := minf(minf(x, z), minf(SIZE - x, SIZE - z))
			sdf[i] = maxf(sdf[i], 2.4 - edge)
	for q in pools:
		var xs := _span(q.x - q.z - 2.0, q.x + q.z + 2.0)
		var zs := _span(q.y - q.z - 2.0, q.y + q.z + 2.0)
		for iz in range(zs.x, zs.y + 1):
			for ix in range(xs.x, xs.y + 1):
				var i := iz * nc + ix
				var x := ix * VOX
				var z := iz * VOX
				var d := Vector2(x, z).distance_to(Vector2(q.x, q.y)) + _warp.get_noise_2d(x * 2.0, z * 2.0) * 0.9
				if d < q.z:
					var dip := -0.64 * smoothstep(0.0, 0.55, 1.0 - d / q.z) - 0.08
					floor_f[i] = minf(floor_f[i], dip)
	for layer in [0, 1, 2]:
		for t in terraces:
			if t.layer != layer:
				continue
			var pos: Vector2 = t.pos
			var rx: float = t.rx
			var ry: float = t.ry
			var ramp_pad := 9.0 if t.has_ramp else 3.2
			var reach := maxf(rx, ry) + ramp_pad
			var ca := cos(-float(t.ramp_angle))
			var sa := sin(-float(t.ramp_angle))
			var xs := _span(pos.x - reach, pos.x + reach)
			var zs := _span(pos.y - reach, pos.y + reach)
			for iz in range(zs.x, zs.y + 1):
				for ix in range(xs.x, xs.y + 1):
					var i := iz * nc + ix
					var x := ix * VOX
					var z := iz * VOX
					var qx := x - pos.x
					var qz := z - pos.y
					var ux := qx * ca - qz * sa
					var uy := qx * sa + qz * ca
					var d: float
					if t.box:
						var ax := absf(ux) - rx
						var ay := absf(uy) - ry
						d = Vector2(maxf(ax, 0.0), maxf(ay, 0.0)).length() + minf(maxf(ax, ay), 0.0)
					else:
						var mr := minf(rx, ry)
						d = Vector2(ux / maxf(rx, 0.5), uy / maxf(ry, 0.5)).length() * mr - mr
					if d > ramp_pad:
						continue
					var base_h := floor_f[i]
					if layer == 0:
						var w := 1.0 - smoothstep(0.0, 2.5, d)
						if w > 0.001:
							var target := (t.y as float) + _bump.get_noise_2d(x, z) * 0.14 * rough[i]
							floor_f[i] = minf(base_h, lerpf(base_h, target, w))
					else:
						var dy := maxf((t.y as float) - base_h, 0.5)
						var skirt := 0.9
						if t.has_ramp:
							var qlen := maxf(sqrt(qx * qx + qz * qz), 0.001)
							var ramp_dir := clampf(ux / qlen, 0.0, 1.0)
							var ramp_len := clampf(dy * 2.5, 3.6, 7.2)
							var side_bevel := clampf(dy * 1.65, 2.4, 4.6)
							skirt = lerpf(side_bevel, ramp_len, smoothstep(0.25, 0.85, ramp_dir))
						var w := 1.0 - smoothstep(0.0, skirt, d)
						if w > 0.001:
							var target := (t.y as float) + (0.0 if t.built else _bump.get_noise_2d(x, z) * 0.14 * rough[i])
							floor_f[i] = maxf(base_h, lerpf(base_h, target, w))
							if t.built and w > 0.35:
								rough[i] = minf(rough[i], 1.0 - w * 0.85)
	for i in nc * nc:
		if sdf[i] < 1.5:
			ceil_f[i] = clampf(maxf(ceil_f[i], floor_f[i] + 3.6), 3.6, WALL_H)


func _apply_under_chasm() -> void:
	if _chasm_above.is_empty():
		return
	var host := -1
	var best_d := INF
	for i in rooms.size():
		var r := rooms[i]
		if r.get("is_vault", false) or r.get("is_secret", false):
			continue
		var d := (r.pos as Vector2).distance_to(_chasm_above_center)
		if d < best_d:
			best_d = d
			host = i
	if host < 0:
		return
	var host_pos: Vector2 = rooms[host].pos
	var host_y: float = rooms[host].base_y
	var centers: Array[Vector2] = []
	for c: Vector2i in _chasm_above:
		if c.x < 1 or c.y < 1 or c.x >= w - 1 or c.y >= h - 1:
			continue
		var p := Vector2(c.x + 0.5, c.y + 0.5)
		var matched := false
		for cp in centers:
			if cp.distance_to(p) < 7.0:
				matched = true
				break
		if not matched:
			centers.append(p)
		var xs := _span(p.x - 2.2, p.x + 2.2)
		var zs := _span(p.y - 2.2, p.y + 2.2)
		for iz in range(zs.x, zs.y + 1):
			for ix in range(xs.x, xs.y + 1):
				var q := Vector2(ix * VOX, iz * VOX)
				var d := q.distance_to(p) - 1.65
				var idx_c := iz * nc + ix
				if d < sdf[idx_c]:
					sdf[idx_c] = d
					floor_f[idx_c] = lerpf(floor_f[idx_c], host_y, 0.7) if _fh_w[idx_c] > 0.0 else host_y
					ceil_f[idx_c] = maxf(ceil_f[idx_c], floor_f[idx_c] + 4.0)
	# connect every chasm landing cluster to its nearest main room so every landing cell is reachable
	for center_pt in centers:
		var nearest_pos := host_pos
		var nearest_y := host_y
		var bd2 := INF
		for i in rooms.size():
			var r := rooms[i]
			if r.get("is_vault", false) or r.get("is_secret", false):
				continue
			var d2 := (r.pos as Vector2).distance_to(center_pt)
			if d2 < bd2:
				bd2 = d2
				nearest_pos = r.pos
				nearest_y = r.base_y
		var seg_len := nearest_pos.distance_to(center_pt)
		if seg_len > 1.0:
			var xs := _span(minf(nearest_pos.x, center_pt.x) - 3.0, maxf(nearest_pos.x, center_pt.x) + 3.0)
			var zs := _span(minf(nearest_pos.y, center_pt.y) - 3.0, maxf(nearest_pos.y, center_pt.y) + 3.0)
			for iz in range(zs.x, zs.y + 1):
				for ix in range(xs.x, xs.y + 1):
					var q := Vector2(ix * VOX, iz * VOX)
					var d := _seg(q, nearest_pos, center_pt) - 1.9
					var idx_c := iz * nc + ix
					if d < sdf[idx_c]:
						sdf[idx_c] = d
						var f := clampf(q.distance_to(nearest_pos) / seg_len, 0.0, 1.0)
						floor_f[idx_c] = lerpf(nearest_y, floor_f[idx_c], f * 0.3)
						ceil_f[idx_c] = maxf(ceil_f[idx_c], floor_f[idx_c] + 3.8)


## The start room is a tall shaft: the growing capsules line it high up (world/capsule_row.gd).
func _raise_hatchery() -> void:
	for room in rooms:
		if room.kind != &"start":
			continue
		var c: Vector2 = room.pos
		var reach: float = float(room.r) * 1.15 + 0.6
		var xs := _span(c.x - reach, c.x + reach)
		var zs := _span(c.y - reach, c.y + reach)
		for iz in range(zs.x, zs.y + 1):
			for ix in range(xs.x, xs.y + 1):
				var i := iz * nc + ix
				if sdf[i] < 1.0 and Vector2(ix * VOX, iz * VOX).distance_to(c) < reach:
					ceil_f[i] = minf(floor_f[i] + HATCH_HEIGHT, WALL_H)


## The hidden rules grid, read off the field; only what can be reached from the start
## counts as floor.
func _read_cells() -> void:
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			var open := sample(sdf, x + 0.5, y + 0.5) < -0.45
			cells[idx(c)] = T.FLOOR if open else T.WALL
	var first: Dictionary = rooms.filter(func(r: Dictionary) -> bool: return r.kind == &"start")[0]
	start = _nearest_open(Vector2i(first.pos))
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if walkable(c + d) and not seen.has(c + d):
				seen[c + d] = true
				todo.append(c + d)
	for c_ca: Vector2i in _chasm_above:
		if c_ca.x < 1 or c_ca.y < 1 or c_ca.x >= w - 1 or c_ca.y >= h - 1:
			continue
		if not seen.has(c_ca):
			var nearest := start
			var bd := INF
			for s_c: Vector2i in seen:
				var d := Vector2(s_c).distance_squared_to(Vector2(c_ca))
				if d < bd:
					bd = d
					nearest = s_c
			var step_c := c_ca
			while step_c != nearest:
				put(step_c, T.FLOOR)
				seen[step_c] = true
				if absi(nearest.x - step_c.x) >= absi(nearest.y - step_c.y):
					step_c.x += signi(nearest.x - step_c.x)
				else:
					step_c.y += signi(nearest.y - step_c.y)
				put(step_c, T.FLOOR)
				seen[step_c] = true
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			if not seen.has(c):
				cells[idx(c)] = T.WALL
				continue
			if sample(floor_f, x + 0.5, y + 0.5) < WATER_Y - 0.04:
				cells[idx(c)] = T.WATER
	# pool cells farther than 2m from the pool edge become DEEP_WATER
	var deep_cells: Array[Vector2i] = []
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			var c := Vector2i(x, y)
			if at(c) != T.WATER or c == start:
				continue
			var all_wet := true
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					if dx * dx + dy * dy > 4:
						continue
					var nt := at(Vector2i(x + dx, y + dy))
					if nt != T.WATER and nt != T.DEEP_WATER:
						all_wet = false
						break
				if not all_wet:
					break
			if all_wet:
				deep_cells.append(c)
	for c: Vector2i in deep_cells:
		put(c, T.DEEP_WATER)
		_set_col_floor(c, -0.95, true)
	for i in rooms.size():
		var room := rooms[i]
		var p: Vector2 = room.pos
		var reach: float = (maxf(room.hx, room.hy) + 2.0) if room.shape == &"hall" else room.r * 1.15
		for y in range(maxi(0, int(p.y - reach)), mini(h, int(p.y + reach) + 1)):
			for x in range(maxi(0, int(p.x - reach)), mini(w, int(p.x + reach) + 1)):
				var c := Vector2i(x, y)
				if walkable(c) and room_id[idx(c)] == 0 and in_room(room, Vector2(x + 0.5, y + 0.5)):
					room_id[idx(c)] = i + 1
					room.cells.append(c)
		room.centre = _nearest_open(Vector2i(p))
		if room.role == &"stairs":
			exit = room.centre
			if at(exit) == T.DEEP_WATER:
				put(exit, T.FLOOR)
	if at(start) == T.DEEP_WATER:
		put(start, T.FLOOR)


func _set_col_floor(c: Vector2i, y_val: float, only_min := false) -> void:
	var xs := _span(c.x * CELL, (c.x + 1) * CELL)
	var zs := _span(c.y * CELL, (c.y + 1) * CELL)
	for iz in range(zs.x, zs.y + 1):
		for ix in range(xs.x, xs.y + 1):
			var i := iz * nc + ix
			floor_f[i] = minf(floor_f[i], y_val) if only_min else y_val


## Is the point inside this room's footprint (plus a margin)?
func in_room(room: Dictionary, p: Vector2, margin := 0.0) -> bool:
	if room.shape == &"hall":
		var u: Vector2 = (p - room.pos).rotated(-room.angle).abs()
		return u.x <= room.hx + margin and u.y <= room.hy + margin
	if room.shape == &"crevasse" and room.r >= 16.0:
		var u: Vector2 = (p - room.pos).rotated(-room.angle).abs()
		return u.x <= room.r * 1.05 + margin and u.y <= room.r * 0.58 + margin
	return p.distance_to(room.pos) <= room.r * 1.15 + margin


## Is the point within `margin` metres of any tunnel's centre line?
func near_tunnel(p: Vector2, margin: float) -> bool:
	for line in tunnels:
		for s in line.size() - 1:
			if _seg(p, line[s], line[s + 1]) < margin:
				return true
	return false


func _nearest_open(from: Vector2i) -> Vector2i:
	for r in 20:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var c := from + Vector2i(x, y)
				if walkable(c):
					return c
	return from


## Wooden doors where a tunnel breaks into a built room, locked doors on vaults,
## and CRACKED / SECRET_DOOR barriers on secret rooms.
func _plan_doors() -> void:
	vault_locked = false
	for v_idx in vaults:
		if _seal_room_throat(v_idx, T.DOOR, doors, true, true):
			doors[doors.size() - 1].locked = true
			doors[doors.size() - 1].vault_idx = v_idx
			vault_locked = true
	var sec_ok_list: Array[int] = []
	for sec_idx in secret_rooms:
		var stype: StringName = rooms[sec_idx].get("secret_type", &"cracked")
		var ctype := T.SECRET_DOOR if stype == &"secret_door" else T.CRACKED
		var target_list := secret_doors if ctype == T.SECRET_DOOR else cracked_walls
		if _seal_room_throat(sec_idx, ctype, target_list, false, true):
			sec_ok_list.append(sec_idx)
		else:
			rooms[sec_idx].is_secret = false
	if not sec_ok_list.is_empty():
		var seen_base := _flood(start, false, false)
		var kept: Array[int] = []
		for sec_idx in sec_ok_list:
			if not seen_base.has(rooms[sec_idx].centre):
				kept.append(sec_idx)
			else:
				rooms[sec_idx].is_secret = false
		secret_rooms = kept
	for i in rooms.size():
		var room := rooms[i]
		if room.get("is_vault", false) or room.get("is_secret", false):
			continue
		if room.shape not in [&"ruin", &"hall"] or room.kind == &"start":
			continue
		_seal_room_throat(i, T.DOOR, doors, false, false)


func _seal_room_throat(room_idx: int, cell_type: int, out_list: Array[Dictionary], mark_locked := false, herm_seal := false) -> bool:
	var room := rooms[room_idx]
	var placed_any := false
	for line in tunnels:
		var from_here := line[0].distance_to(room.pos) < 0.1
		if not from_here and line[line.size() - 1].distance_to(room.pos) > 0.1:
			continue
		var walk := line.duplicate()
		if not from_here:
			walk.reverse()
		var made := false
		for s in walk.size() - 1:
			var a: Vector2 = walk[s]
			var b: Vector2 = walk[s + 1]
			var seg_dir := (b - a).normalized()
			var sub_steps := [0.5, 0.25, 0.75] if herm_seal else [0.5]
			for frac: float in sub_steps:
				var mid := a.lerp(b, frac)
				if in_room(room, mid, 0.6 if herm_seal else 1.2):
					continue
				if _try_door(mid, seg_dir, cell_type, out_list, mark_locked, herm_seal):
					made = true
					placed_any = true
					break
			if made:
				break
			if not herm_seal and not in_room(room, a.lerp(b, 0.5), 6.0):
				break
	return placed_any


func _try_door(pos: Vector2, dir: Vector2, cell_type := T.DOOR, out_list: Array[Dictionary] = doors, ignore_spacing := false, herm_seal := false) -> bool:
	var side := dir.orthogonal()
	# only a narrow throat takes a door: rock within reach on both sides
	var left := 0.0
	var right := 0.0
	var reach_lim := 6.0 if herm_seal else 4.0
	while left < reach_lim and sample(sdf, pos.x - side.x * left, pos.y - side.y * left) < 0.0:
		left += 0.2
	while right < reach_lim and sample(sdf, pos.x + side.x * right, pos.y + side.y * right) < 0.0:
		right += 0.2
	if left + right > (9.5 if herm_seal else 6.6):
		return false
	pos += side * (right - left) * 0.5
	if not ignore_spacing:
		for d in doors:
			if pos.distance_to(d.pos) < 5.0:
				return false
	var half := (left + right) * 0.5 + 0.45
	# a cave-in fills the whole throat; a door is only so wide, and stone is laid either side
	var opening := left + right
	if cell_type == T.DOOR or cell_type == T.SECRET_DOOR:
		opening = clampf(left + right, 1.4, 3.2 if ignore_spacing else 2.6)
	var list: Array[Vector2i] = []
	var pushes := [-0.45, 0.0, 0.45] if herm_seal else [0.0, 0.45]
	var step_t := 0.25 if herm_seal else 0.35
	var t := -half
	while t <= half:
		for push: float in pushes:
			var c := Vector2i(pos + side * t + dir * push)
			var cur := at(c)
			if cur != T.WALL and cur != T.DOOR and cur != T.CRACKED and cur != T.SECRET_DOOR and not list.has(c):
				if cell_type != T.CRACKED and absf((Vector2(c) + Vector2(0.5, 0.5) - pos).dot(side)) > opening * 0.5 + 0.2:
					put(c, T.WALL)
					continue
				list.append(c)
				put(c, cell_type)
		t += step_t
	if list.is_empty():
		return false
	out_list.append({"pos": pos, "dir": dir, "half": (left + right) * 0.5, "dw": opening, "cells": list, "locked": false})
	return true


# --- what grows and lies on the floor --------------------------------------------

func _dress() -> void:
	var patch := FastNoiseLite.new()
	patch.seed = rng.seed + 3
	patch.frequency = 0.19
	for room in rooms:
		var cs: Array = room.cells.filter(func(c: Vector2i) -> bool: return at(c) == T.FLOOR)
		if cs.is_empty():
			continue
		var along := Vector2.from_angle(room.angle)
		var across := along.orthogonal()
		for c: Vector2i in cs:
			var n := patch.get_noise_2d(c.x, c.y)
			match room.kind:
				&"camp", &"warren":
					if n > 0.02:
						put(c, T.HAY)
				&"swamp":
					if n > -0.15:
						put(c, T.GRASS)
					elif n < -0.35 and act_of(depth) >= 2:
						put(c, T.MUD)
				&"bog":
					if n > -0.12:
						put(c, T.MUD)
				&"idyll", &"lake":
					if n > -0.25:
						put(c, T.GRASS)
				&"grotto":
					if n > 0.15:
						put(c, T.GRASS)
					elif n < -0.28 and act_of(depth) >= 2:
						put(c, T.LICHEN)
				&"fungus":
					if n > -0.05:
						put(c, T.LICHEN)
				&"flooded_hall":
					if n > -0.22 and c != start and c != exit and c != room.centre:
						put(c, T.WATER)
				&"vat_hall":
					if n > 0.22:
						put(c, T.LICHEN)
					elif n < -0.35 and c != room.centre:
						put(c, T.WATER)
				&"larder", &"crevasse", &"barracks", &"archive_ruin", &"under_chasm":
					var h_cell := sample(floor_f, c.x + 0.5, c.y + 0.5)
					if (room.centerpiece and h_cell < room.base_y + 0.25 and rng.randf() < 0.22) or rng.randf() < 0.08:
						put(c, T.RUBBLE)
		if room.kind in [&"swamp", &"bog"]:
			for i in 4:
				gas_seeds.append(cs[rng.randi() % cs.size()])
		if room.kind == &"chasm":
			_carve_chasm_room(room, along, across)
		elif room.kind == &"catwalk":
			_carve_catwalk_room(room, along, across)
		elif room.kind == &"furnace":
			_carve_furnace_room(room, along, across)
		if not walkable(room.centre):
			room.centre = _nearest_room_walkable(room)
			if room.role == &"stairs":
				exit = room.centre

	# under-chasm rubble markers and safe fallback metadata (never block landing cells with chasm/lava)
	for c: Vector2i in _chasm_above:
		if not walkable(c):
			put(c, T.FLOOR)
		if at(c) == T.FLOOR and c != start and c != exit and rng.randf() < 0.45:
			put(c, T.RUBBLE)
	chasm_cells.clear()
	chasm_landings.clear()
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			if at(c) == T.CHASM:
				chasm_cells.append(c)
				_drop_chasm_column(c)
				chasm_landings[c] = _nearest_open(c)


func _carve_chasm_room(room: Dictionary, along: Vector2, across: Vector2) -> void:
	var pit_r := clampf(room.r * 0.42, 2.4, 4.0)
	for c: Vector2i in room.cells:
		if at(c) != T.FLOOR or c == start or c == exit or c.x < 4 or c.y < 4 or c.x >= w - 4 or c.y >= h - 4:
			continue
		var p := Vector2(c.x + 0.5, c.y + 0.5)
		if near_tunnel(p, 2.3):
			continue
		if sample(sdf, p.x, p.y) > -2.2:
			continue
		var rel := p - (room.pos as Vector2)
		if rel.length() > pit_r:
			continue
		var v := absf(rel.dot(across))
		if v <= 1.05:
			put(c, T.BRIDGE)
		else:
			put(c, T.CHASM)


func _carve_catwalk_room(room: Dictionary, _along: Vector2, across: Vector2) -> void:
	for c: Vector2i in room.cells:
		if at(c) != T.FLOOR or c == start or c == exit or c.x < 4 or c.y < 4 or c.x >= w - 4 or c.y >= h - 4:
			continue
		var p := Vector2(c.x + 0.5, c.y + 0.5)
		if near_tunnel(p, 2.2):
			continue
		if sample(sdf, p.x, p.y) > -1.7:
			continue
		var rel := p - (room.pos as Vector2)
		var v := absf(rel.dot(across))
		if v <= 1.05:
			put(c, T.BRIDGE)
		elif v <= 2.9:
			put(c, T.CHASM)


func _carve_furnace_room(room: Dictionary, along: Vector2, across: Vector2) -> void:
	var hx: float = room.hx
	var hy: float = room.hy
	for c: Vector2i in room.cells:
		if at(c) != T.FLOOR or c == start or c == exit or c == room.centre:
			continue
		var p := Vector2(c.x + 0.5, c.y + 0.5)
		if near_tunnel(p, 2.4):
			continue
		if sample(sdf, p.x, p.y) > -1.4:
			continue
		var rel := p - (room.pos as Vector2)
		var u := absf(rel.dot(along))
		var v := absf(rel.dot(across))
		if u < hx * 0.62 and v > hy * 0.44 and v < hy * 0.74:
			put(c, T.LAVA)
			_set_col_floor(c, room.base_y - 0.25, true)


func _drop_chasm_column(c: Vector2i) -> void:
	var xs := _span(c.x * CELL, (c.x + 1) * CELL)
	var zs := _span(c.y * CELL, (c.y + 1) * CELL)
	for iz in range(zs.x, zs.y + 1):
		for ix in range(xs.x, xs.y + 1):
			var wx := ix * VOX
			var wz := iz * VOX
			var cell_near := Vector2i(floori(wx / CELL), floori(wz / CELL))
			if at(cell_near) == T.BRIDGE:
				continue
			var i := iz * nc + ix
			floor_f[i] = -3.5


func _nearest_room_walkable(room: Dictionary) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := INF
	for c: Vector2i in room.cells:
		if not walkable(c):
			continue
		var d := Vector2(c).distance_squared_to(room.pos)
		if d < bd:
			bd = d
			best = c
	return best if best.x >= 0 else _nearest_open(Vector2i(room.pos))


func _plan_patrols() -> void:
	patrols.clear()
	var seen := _flood(start, true)
	var candidates: Array[int] = []
	for i in rooms.size():
		var r := rooms[i]
		if r.get("is_vault", false) or r.get("is_secret", false) or r.role == &"start":
			continue
		if walkable(r.centre) and seen.has(r.centre):
			candidates.append(i)
	if candidates.size() < 3:
		for i in rooms.size():
			if not candidates.has(i) and not rooms[i].get("is_vault", false) and not rooms[i].get("is_secret", false) and seen.has(rooms[i].centre):
				candidates.append(i)
	if candidates.size() < 2:
		return
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, w, h)
	grid.cell_size = Vector2(CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	grid.fill_solid_region(grid.region, true)
	for c: Vector2i in seen:
		if walkable(c):
			grid.set_point_solid(c, false)
	var loop_count := 2 if depth <= 4 else 3
	for l_idx in loop_count:
		var order := candidates.duplicate()
		for i in range(order.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: int = order[i]
			order[i] = order[j]
			order[j] = tmp
		var take := mini(order.size(), 3 + (l_idx % 2))
		var wps: Array[Vector2i] = []
		for k in take:
			wps.append(rooms[order[k]].centre)
		var full_loop: Array[Vector2i] = []
		var ok := true
		for k in wps.size():
			var seg := grid.get_id_path(wps[k], wps[(k + 1) % wps.size()])
			if seg.is_empty():
				ok = false
				break
			for pt: Vector2i in seg:
				if full_loop.is_empty() or full_loop[full_loop.size() - 1] != pt:
					full_loop.append(pt)
		if ok and full_loop.size() >= 4:
			var sampled: Array[Vector2i] = []
			var stride := maxi(1, full_loop.size() / 8)
			for idx in range(0, full_loop.size(), stride):
				sampled.append(full_loop[idx])
			if sampled.size() < 4:
				sampled = full_loop.slice(0, mini(full_loop.size(), 6))
			patrols.append(sampled)
