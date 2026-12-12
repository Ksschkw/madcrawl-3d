extends Control
## The widgets laid out for tools/art/ui_shot.gd (autoload names resolve only from here on).

var out := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.09, 0.08, 0.11)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 40)
	row.position = Vector2(40, 40)
	add_child(row)

	for look: Theme in [GameTheme.make(), GameTheme.spell()]:
		var panel := InkPanel.new(look == GameTheme.make())
		panel.theme = look
		panel.name = "Card%d" % row.get_child_count()
		row.add_child(panel)
		var col := VBoxContainer.new()
		panel.add_child(col)
		var card := ItemCard.new()
		col.add_child(card)
		var axe := ItemStack.make(&"axe")
		axe.enchant = 2
		axe.known = true
		card.show_item(axe, ItemStack.make(&"club"), [["E", "wield"], ["T", "throw"], ["Q", "drop"]])
		var slots := HBoxContainer.new()
		col.add_child(slots)
		var shown := [[ItemStack.make(&"brew", 3), false], [axe, true], [ItemStack.make(&"firebomb", 2), false], [null, false]]
		for pair: Array in shown:
			var s := ItemSlot.new()
			s.hint_icon = &"shield"
			slots.add_child(s)
			s.show_stack(pair[0], pair[1])
		var button := Button.new()
		button.text = "Drink"
		col.add_child(button)
		var meter := Meter.new()
		col.add_child(meter)
		meter.set_value(0.6)
		var set_of := StatusSet.new()
		add_child(set_of)
		for id: StringName in [&"burning", &"wet", &"poisoned", &"hasted", &"burdened", &"dazed"]:
			set_of.active[id] = {"t": 4.0, "stacks": 1, "source": null, "absorb": 0.0}
		var statuses := StatusRow.new()
		statuses.statuses = set_of
		col.add_child(statuses)
		if look == GameTheme.make():
			panel.pop_in()

	var toasts := VBoxContainer.new()
	toasts.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toasts.position.y = 40
	toasts.offset_right = -24
	add_child(toasts)
	toasts.add_child(Toast.new("Identified: Healing Brew", &"potion", 30.0))
	toasts.add_child(Toast.new("+1 Sunshard", &"sunshard", 30.0))
	var word := BigWord.new()
	add_child(word)
	word.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	word.offset_top = -120
	word.stamp("FLOOR 3", 30.0)

	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("UISHOT saved ", out)
	get_tree().quit()
