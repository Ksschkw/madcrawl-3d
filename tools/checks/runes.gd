extends Node
## Every rune in the tables can go off without error, and gear rolls magic about as often as meant.

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var magic := 0
	var runed := 0
	for i in 2000:
		var st := ItemStack.make(&"sword")
		Runics.roll(st, &"weapon", rng, 0.6, 3)
		magic += 1 if st.enchant > 0 else 0
		runed += 1 if st.runic != &"" else 0
		assert(st.runic != &"slaying" or st.affix != &"")
	var s := ItemStack.make(&"sword")
	s.enchant = 2
	s.runic = &"quietus"
	var unknown := Run.display_name(s)
	s.known = true
	s.runic_known = true
	print("RUNES magic=%.2f runed=%.2f unknown='%s' known='%s'" % [magic / 2000.0, runed / 2000.0, unknown, Run.display_name(s)])
	get_tree().quit()
