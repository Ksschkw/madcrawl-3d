extends Node

var failed := 0


func _ready() -> void:
	var p := Pack.new()
	p.slots = 3
	var brew := p.add(ItemStack.make(&"brew", 2))
	p.add(ItemStack.make(&"brew"))
	_check("like potions merge", p.stacks.size() == 1 and brew.count == 3 and p.used() == 1)
	var a := p.add(ItemStack.make(&"sword"))
	var b := p.add(ItemStack.make(&"sword"))
	_check("weapons never merge", a != b and a.uid != b.uid and p.used() == 3)
	_check("full pack still takes a matching potion", p.can_take(ItemStack.make(&"brew")))
	_check("full pack warns about a new thing", not p.can_take(ItemStack.make(&"firebomb")))
	p.add(ItemStack.make(&"firebomb"))
	_check("adding past it still holds the thing", p.over() and p.count(&"firebomb") == 1)
	var one := p.take(brew.uid)
	_check("taking one splits the stack", one.count == 1 and one != brew and brew.count == 2)
	var rest := p.take(brew.uid, 99)
	_check("taking all removes the stack", rest == brew and p.find(&"brew") == null)
	_check("taking what is not there gives nothing", p.take(brew.uid) == null)

	var changes := [0]
	p.changed.connect(func() -> void: changes[0] += 1)
	p.add(ItemStack.make(&"brew"))
	_check("one change signal per operation", changes[0] == 1)

	Run.new_run(7)
	_check("a new clone has a club, rags and a brew", Run.carried.size() == 3 and Run.weapon_id == &"club"
		and Run.armor_id == &"rags")
	var player: Player = load("res://player/player.tscn").instantiate()
	Run.give_to(player)
	_check("the player is given the pack", player.weapon_id == &"club" and player.armor_id == &"rags"
		and player.pack.count(&"brew") == 1 and player.pack.slots == 24)
	var axe := ItemStack.make(&"axe")
	axe.enchant = 2
	var old := player.swap_equipped(&"weapon", axe)
	_check("swapping hands back the old weapon", old.id == &"club" and player.weapon_id == &"axe"
		and player.pack.find(&"club") == null)
	for i in 26:
		player.pack.add(ItemStack.make(&"dagger"))
	_check("over capacity burdens", player.statuses.has(&"burdened"))
	while player.pack.find(&"dagger"):
		player.pack.take(player.pack.find(&"dagger").uid)
	_check("dropping things lifts it", not player.statuses.has(&"burdened"))
	Run.take_from(player)
	var twin: Player = load("res://player/player.tscn").instantiate()
	Run.give_to(twin)
	_check("the pack survives the stairs", twin.weapon_id == &"axe" and twin.pack.get_uid(axe.uid).enchant == 2
		and twin.pack.count(&"brew") == 1)
	var kept := Run.snapshot_path
	Run.snapshot_path = "user://packtest_run.json"
	Run.save_snapshot()
	Run.new_run(1)
	Run.load_snapshot()
	var third: Player = load("res://player/player.tscn").instantiate()
	Run.give_to(third)
	_check("and a closed tab", third.weapon_id == &"axe" and third.pack.get_uid(axe.uid) != null
		and third.pack.get_uid(axe.uid).enchant == 2)
	Run.snapshot_path = kept
	for n in [player, twin, third]:
		n.free()
	print("PACKTEST failed=%d" % failed)
	get_tree().quit(1 if failed > 0 else 0)


func _check(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
	print("PACK %s %s" % [what, "ok" if ok else "FAILED"])
