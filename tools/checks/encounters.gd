extends Node
const MainScript := preload("res://game/main.gd")

func _ready() -> void:
	var failures := 0
	var deck := {}
	for cid: StringName in MainScript.ENCOUNTER_CARDS:
		deck[cid] = 2
		var card: Dictionary = MainScript.ENCOUNTER_CARDS[cid]
		if not (card.has("anchor") and card.has("ranged") and card.has("support") and card.has("swarmer")):
			failures += 1
	var last: StringName = &""
	for floor_i in 200:
		var bag := Bag.new(deck, 9000 + floor_i * 17)
		for room_i in 4:
			var card := MainScript.draw_encounter_card(bag, last)
			if card == last:
				failures += 1
				print("ENCOUNTER FAIL duplicate card %s on floor %d" % [card, floor_i])
			last = card
	print("ENCOUNTERSTEST floors=200 cards=%d failed=%d" % [MainScript.ENCOUNTER_CARDS.size(), failures])
	get_tree().quit(1 if failures > 0 else 0)
