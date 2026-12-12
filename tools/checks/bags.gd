extends Node


func _ready() -> void:
	var source := {}
	for i in 50:
		source[i] = 1
	var a := Bag.new(source, 99, 0, 10)
	var b := Bag.new(source, 99, 0, 10)
	var seen := {}
	var longest := 0
	var same := true
	for i in 1000:
		var x: int = a.draw()
		same = same and x == b.draw()
		if seen.has(x):
			longest = maxi(longest, seen.size())
			seen = {}
		seen[x] = true
	longest = maxi(longest, seen.size())
	var c := Bag.new({&"common": 6, &"rare": 1}, 5)
	var counts := {&"common": 0, &"rare": 0}
	for i in 70:
		counts[c.draw()] += 1
	var only_rare: Variant = c.draw_where(func(id: StringName) -> bool: return id == &"rare")
	var nothing: Variant = c.draw_where(func(_id: StringName) -> bool: return false)
	c.remove_all(&"rare")
	var gone := true
	for i in 30:
		gone = gone and c.draw() == &"common"
	c.put_back(&"back", 2)
	var back := false
	for i in 12:
		back = back or c.draw() == &"back"
	var ok: bool = same and longest >= 10 and counts[&"common"] == 60 and counts[&"rare"] == 10 \
		and only_rare == &"rare" and nothing == null and gone and back
	print("BAGTEST longest_run_without_repeat=%d deterministic=%s weights=%s ok=%s" % [longest, same, counts, ok])
	get_tree().quit(0 if ok else 1)
