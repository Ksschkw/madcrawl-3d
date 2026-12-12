class_name Options
## The settings from the title screen, put to work.


static func sound() -> void:
	var v := float(Profile.data.options.get("volume", 0.8))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v / 0.8, 0.0001)))


static func apply(player: Player) -> void:
	var o: Dictionary = Profile.data.options
	player.mouse_sens = float(o.get("sens", 0.0025))
	player.assists["parry_bonus"] = bool(o.get("parry_assist", false))
	player.assists["hold_repeat"] = bool(o.get("hold_repeat", false))
	var first := bool(o.get("first_person", false))
	player.third_person = not first
	player._tp_blend = 0.0 if first else 1.0
	sound()
