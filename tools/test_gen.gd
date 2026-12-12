extends SceneTree
## Generates dungeon floors across depths 1..8 and checks reachability, vaults, patrols,
## under-chasm safety, determinism and build speed (docs/plan/05-floors-and-machines.md §10).
##   godot --headless --path . --script res://tools/test_gen.gd [-- N]

func _initialize() -> void:
	var n := 5
	for a: String in OS.get_cmdline_user_args():
		if a.is_valid_int():
			n = int(a)
	var floors := 0
	var invalid := 0
	var retries := 0
	var keys_ok := 0
	var patrols_ok := 0
	var chasms_ok := 0
	var slowest := 0
	var deterministic := true
	var hall_cells := 0
	var hall_n := 0
	var small_cells := 0
	var small_n := 0
	var total_vaults := 0
	var locked := 0
	var min_route := 999

	for i in n:
		var prev_chasms: Array = []
		for d in range(1, 9):
			var seed_val := 1000 + i * 37 + d * 13
			var t0 := Time.get_ticks_msec()
			var m := DungeonMap.make(seed_val, d, prev_chasms)
			var dt := Time.get_ticks_msec() - t0
			slowest = maxi(slowest, dt)
			floors += 1
			retries += m.attempts - 1
			if not m.is_valid():
				invalid += 1
				print("INVALID seed=%d depth=%d" % [seed_val, d])
			else:
				keys_ok += 1
				if d == 1 or m.patrols.size() >= 2:
					patrols_ok += 1
				var uc_ok := true
				for c: Vector2i in prev_chasms:
					if not m.walkable(c):
						uc_ok = false
						break
				if uc_ok:
					chasms_ok += 1
			min_route = mini(min_route, m.critical.size())
			total_vaults += m.vaults.size()
			if m.vault_locked:
				locked += 1
			for r in m.rooms:
				if r.kind == &"hall":
					hall_cells += r.cells.size()
					hall_n += 1
				elif r.role in [&"start", &"rest", &"vault"]:
					small_cells += r.cells.size()
					small_n += 1
			if i == 0 and d <= 3:
				var again := DungeonMap.make(seed_val, d, prev_chasms)
				if again.cells != m.cells or again.start != m.start or again.exit != m.exit or again.patrols.size() != m.patrols.size():
					deterministic = false
			prev_chasms = m.chasm_cells

	print("GENTEST depth=1..8 floors=%d invalid=%d keys_ok=%d patrols_ok=%d chasms_ok=%d retries=%d (%.1f%%) slowest=%dms" % [
		floors, invalid, keys_ok, patrols_ok, chasms_ok, retries, 100.0 * retries / maxi(floors, 1), slowest])
	print("GENTEST hall avg %d cells (%d halls) vs start/rest/vault avg %d cells; shortest route %d rooms" % [
		hall_cells / maxi(hall_n, 1), hall_n, small_cells / maxi(small_n, 1), min_route])
	print("GENTEST vaults %d, locked %d; deterministic=%s" % [total_vaults, locked, deterministic])
	quit(1 if invalid > 0 or not deterministic or keys_ok < floors or patrols_ok < floors or chasms_ok < floors else 0)
