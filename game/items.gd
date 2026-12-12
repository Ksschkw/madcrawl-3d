class_name Items
## Names, one-line descriptions and models for every item. The numbers live in game/data/
## (read through Defs), so the player, the loot on the floor and the HUD all agree.

enum Rarity { COMMON, GOOD, GREAT, MYTHIC }
const RARITY_COLOR := [Color("d8d2c4"), Color("5ab8ff"), Color("ffc83c"), Color("c77dff")]

## what each floor drops, by depth (index = depth - 1): [weapon ids, armour ids]
const POOLS := [
	[[&"dagger", &"sword"], [&"leather"]],
	[[&"sword", &"axe"], [&"leather", &"mail"]],
	[[&"axe", &"spear", &"sword"], [&"mail"]],
	[[&"spear", &"axe", &"maul"], [&"mail", &"plate"]],
	[[&"maul", &"axe"], [&"plate"]],
]


## True if the game can actually do this use of this item today (the card and the menus only
## offer these; throwing weapons and armour decoys arrive with their tasks).
static func usable(def: Dictionary, use: StringName) -> bool:
	match use:
		&"wield": return def.get("cat") == &"weapon" and def.id != &"fists"
		&"wear": return def.get("cat") == &"armour"
		&"offer": return def.has("on_offer") or def.get("cat") == &"charm"
		&"decoy": return def.get("cat") == &"armour" and def.id != &"rags"
		&"carry": return false
		&"throw": return def.has("on_throw") or def.get("cat") == &"weapon"
		&"drink", &"pour", &"read", &"burn", &"zap", &"snap", &"eat", &"plant", &"coat", &"hold", &"place", &"thrust", &"trap":
			return def.has("on_" + String(use))
	return false


static func weapon(id: StringName) -> Dictionary:
	var d := Defs.item(id)
	return d if d.get("cat") == &"weapon" else Defs.item(&"club")


static func rarity_of(_kind: StringName, id: StringName) -> int:
	return Defs.item(id).get("rarity", Rarity.COMMON)


static func title(_kind: StringName, id: StringName) -> String:
	return Defs.item(id).get("name", String(id).capitalize())


## One line of numbers, compared with what you hold now.
static func describe(kind: StringName, id: StringName, have_weapon: StringName, have_armor: StringName) -> String:
	match kind:
		&"weapon":
			var w := weapon(id)
			var h := weapon(have_weapon)
			var dps := float(w.dmg) / float(w.cd)
			var hdps := float(h.dmg) / float(h.cd)
			var verdict := "better" if dps > hdps * 1.05 else ("worse" if dps < hdps * 0.95 else "same")
			return "%s   damage %.1f   %.1f hits/s   reach %.1f m   (%s than yours)
%s" % [w.name, w.dmg, 1.0 / float(w.cd), w.reach, verdict, w.note]
		&"armor":
			var a := Defs.item(id)
			var d: float = a.def - float(Defs.item(have_armor).def)
			return "%s   blocks %.1f per hit   (%s than yours)
%s" % [a.name, a.def, "better" if d > 0.0 else ("worse" if d < 0.0 else "same"), a.note]
		_:
			var c := Defs.item(id)
			return "%s
%s" % [c.get("name", String(id)), c.get("note", "")]


# --- models -------------------------------------------------------------------------------------

## A weapon to hold or to lie on the floor: origin at the grip, the business end up +Y.
static func weapon_model(id: StringName) -> Node3D:
	if id == &"club":
		return Props.club()
	var n := Node3D.new()
	n.name = "Weapon_" + String(id)
	var steel := Color("c9ccd2")
	match id:
		&"dagger":
			Look.part(n, Look.box(Vector3(0.04, 0.32, 0.012)), steel, Vector3(0, 0.25, 0))
			Look.part(n, Look.box(Vector3(0.14, 0.03, 0.03)), Props.BRASS, Vector3(0, 0.08, 0))
			Look.part(n, Look.cyl(0.02, 0.02, 0.1, 6), Props.WOOD_DARK, Vector3(0, 0.02, 0))
		&"sword":
			Look.part(n, Look.box(Vector3(0.07, 0.72, 0.016)), steel, Vector3(0, 0.46, 0))
			Look.part(n, Look.cone(0.035, 0.1), steel, Vector3(0, 0.87, 0), Vector3(PI, 0, 0))
			Look.part(n, Look.box(Vector3(0.26, 0.04, 0.05)), Props.BRASS, Vector3(0, 0.1, 0))
			Look.part(n, Look.cyl(0.022, 0.022, 0.16, 6), Props.WOOD_DARK, Vector3(0, 0.0, 0))
			Look.part(n, Look.ball(0.035), Props.BRASS, Vector3(0, -0.1, 0))
		&"axe":
			Look.part(n, Look.cyl(0.03, 0.03, 0.95, 6), Props.WOOD, Vector3(0, 0.3, 0))
			Look.part(n, Look.box(Vector3(0.34, 0.26, 0.05)), Color("7a8087"), Vector3(0.17, 0.72, 0))
			Look.part(n, Look.box(Vector3(0.06, 0.36, 0.06)), steel, Vector3(0.34, 0.72, 0))
			Look.part(n, Look.box(Vector3(0.1, 0.1, 0.1)), Props.IRON, Vector3(0.02, 0.72, 0))
		&"spear":
			Look.part(n, Look.cyl(0.025, 0.025, 1.9, 6), Props.WOOD, Vector3(0, 0.55, 0))
			Look.part(n, Look.cone(0.055, 0.34), steel, Vector3(0, 1.67, 0))
			Look.part(n, Look.cyl(0.04, 0.04, 0.06, 6), Props.BRASS, Vector3(0, 1.48, 0))
		&"maul":
			Look.part(n, Look.cyl(0.04, 0.04, 1.1, 6), Props.WOOD_DARK, Vector3(0, 0.35, 0))
			Look.part(n, Look.box(Vector3(0.46, 0.3, 0.3)), Color("6d6a64"), Vector3(0, 0.98, 0))
			Look.part(n, Look.box(Vector3(0.5, 0.06, 0.34)), Props.IRON, Vector3(0, 0.84, 0))
			Look.part(n, Look.box(Vector3(0.5, 0.06, 0.34)), Props.IRON, Vector3(0, 1.12, 0))
		&"fists":
			Look.part(n, Look.ball(0.08), Color("8a5a3c"), Vector3(0, 0.05, 0))
		&"rapier":
			Look.part(n, Look.box(Vector3(0.028, 0.86, 0.012)), steel, Vector3(0, 0.55, 0))
			Look.part(n, Look.ball(0.075, 0.09), Props.BRASS, Vector3(0, 0.11, 0))
			Look.part(n, Look.cyl(0.018, 0.018, 0.14, 6), Props.WOOD_DARK, Vector3(0, 0.01, 0))
		&"whip":
			Look.part(n, Look.cyl(0.028, 0.034, 0.24, 6), Props.WOOD_DARK, Vector3(0, 0.02, 0))
			Look.part(n, Look.cyl(0.016, 0.022, 0.5, 6), Color("6a3d24"), Vector3(0.05, 0.38, 0), Vector3(0, 0, -0.25))
			Look.part(n, Look.cyl(0.008, 0.014, 0.5, 5), Color("6a3d24"), Vector3(0.22, 0.78, 0), Vector3(0, 0, -0.7))
		&"flail":
			Look.part(n, Look.cyl(0.03, 0.03, 0.5, 6), Props.WOOD, Vector3(0, 0.12, 0))
			Look.part(n, Look.cyl(0.012, 0.012, 0.3, 5), Props.IRON, Vector3(0.08, 0.48, 0), Vector3(0, 0, -0.6))
			Look.part(n, Look.ball(0.12), Color("6d6a64"), Vector3(0.19, 0.66, 0))
			Look.part(n, Look.cone(0.04, 0.1), steel, Vector3(0.19, 0.8, 0))
			Look.part(n, Look.cone(0.04, 0.1), steel, Vector3(0.33, 0.66, 0), Vector3(0, 0, -PI / 2))
		&"mace":
			Look.part(n, Look.cyl(0.032, 0.032, 0.7, 6), Props.WOOD_DARK, Vector3(0, 0.22, 0))
			Look.part(n, Look.ball(0.13), Color("7a8087"), Vector3(0, 0.66, 0))
			Look.part(n, Look.box(Vector3(0.34, 0.07, 0.07)), steel, Vector3(0, 0.66, 0))
			Look.part(n, Look.box(Vector3(0.07, 0.07, 0.34)), steel, Vector3(0, 0.66, 0))
		&"broadsword":
			Look.part(n, Look.box(Vector3(0.13, 0.86, 0.02)), steel, Vector3(0, 0.54, 0))
			Look.part(n, Look.cone(0.065, 0.14), steel, Vector3(0, 1.04, 0))
			Look.part(n, Look.box(Vector3(0.34, 0.05, 0.06)), Props.IRON, Vector3(0, 0.1, 0))
			Look.part(n, Look.cyl(0.026, 0.026, 0.2, 6), Props.WOOD_DARK, Vector3(0, -0.02, 0))
			Look.part(n, Look.ball(0.045), Props.BRASS, Vector3(0, -0.14, 0))
		&"war_axe":
			Look.part(n, Look.cyl(0.038, 0.038, 1.2, 6), Props.WOOD_DARK, Vector3(0, 0.38, 0))
			Look.part(n, Look.box(Vector3(0.7, 0.28, 0.05)), Color("7a8087"), Vector3(0, 0.88, 0))
			Look.part(n, Look.box(Vector3(0.06, 0.42, 0.06)), steel, Vector3(-0.36, 0.88, 0))
			Look.part(n, Look.box(Vector3(0.06, 0.42, 0.06)), steel, Vector3(0.36, 0.88, 0))
			Look.part(n, Look.cone(0.05, 0.18), steel, Vector3(0, 1.1, 0))
		_:
			Look.part(n, Look.cyl(0.03, 0.03, 0.5, 6), Props.WOOD, Vector3(0, 0.2, 0))
	Look.bake(n, "weapon_" + String(id), 0.008)
	return n


static func armor_model(id: StringName) -> Node3D:
	var n := Node3D.new()
	n.name = "Armor_" + String(id)
	if id == &"shield":
		var metal := Color("9aa0aa")
		Look.part(n, Look.box(Vector3(0.42, 0.56, 0.04)), Color("365070"), Vector3(0, 0.34, 0))
		Look.part(n, Look.box(Vector3(0.46, 0.05, 0.05)), metal, Vector3(0, 0.6, 0))
		Look.part(n, Look.box(Vector3(0.06, 0.52, 0.05)), Props.BRASS, Vector3(0, 0.34, 0.015))
		Look.part(n, Look.ball(0.07), Props.BRASS, Vector3(0, 0.36, 0.03))
		Look.bake(n, "armor_shield", 0.008)
		return n
	var c := {&"rags": Color("8a7f6a"), &"leather": Color("7b5233"), &"mail": Color("9aa0aa"), &"plate": Color("5a5f6a"),
		&"scale": Color("5f7a66"), &"banded": Color("7d828c"), &"splint": Color("6f6558")}.get(id, Color.GRAY) as Color
	Look.part(n, Look.cyl(0.26, 0.2, 0.5, 10), c, Vector3(0, 0.3, 0))
	Look.part(n, Look.ball(0.1), c.darkened(0.2), Vector3(-0.24, 0.5, 0))
	Look.part(n, Look.ball(0.1), c.darkened(0.2), Vector3(0.24, 0.5, 0))
	Look.part(n, Look.box(Vector3(0.4, 0.05, 0.05)), Props.BRASS, Vector3(0, 0.15, -0.2))
	Look.bake(n, "armor_" + String(id), 0.008)
	return n


static func potion_model(id: StringName) -> Node3D:
	var n := Node3D.new()
	n.name = "Potion_" + String(id)
	var c: Color = Defs.item(id).get("color", Color("e0363c"))
	Look.part(n, Look.ball(0.13, 0.24), c, Vector3(0, 0.14, 0), Vector3.ZERO, 0.8)
	Look.part(n, Look.cyl(0.04, 0.05, 0.12, 8), Color("d8e8ee"), Vector3(0, 0.3, 0))
	Look.part(n, Look.cyl(0.045, 0.045, 0.04, 8), Props.WOOD, Vector3(0, 0.38, 0))
	Look.bake(n, "potion_" + String(id), 0.006)
	return n


static func scroll_model(id: StringName) -> Node3D:
	var n := Node3D.new()
	n.name = "Scroll_" + String(id)
	var c: Color = Defs.item(id).get("color", Color("e8dfc8"))
	Look.part(n, Look.cyl(0.065, 0.065, 0.38, 10), Color("e6dcc4"), Vector3(0, 0.18, 0), Vector3(0, 0, PI * 0.35))
	Look.part(n, Look.cyl(0.072, 0.072, 0.06, 10), c, Vector3(0, 0.18, 0), Vector3(0, 0, PI * 0.35), 0.5)
	Look.part(n, Look.cyl(0.025, 0.025, 0.44, 6), Props.WOOD_DARK, Vector3(0, 0.18, 0), Vector3(0, 0, PI * 0.35))
	Look.bake(n, "scroll_" + String(id), 0.006)
	return n


static func wand_model(id: StringName) -> Node3D:
	var n := Node3D.new()
	n.name = "Wand_" + String(id)
	var c: Color = Defs.item(id).get("color", Color("9fd8ff"))
	Look.part(n, Look.cyl(0.018, 0.026, 0.56, 8), Props.WOOD, Vector3(0, 0.26, 0))
	Look.part(n, Look.cyl(0.028, 0.028, 0.05, 8), Props.BRASS, Vector3(0, 0.52, 0))
	Look.part(n, Look.ball(0.045, 0.11), c, Vector3(0, 0.59, 0), Vector3.ZERO, 1.2)
	Look.bake(n, "wand_" + String(id), 0.006)
	return n


static func charm_model(id: StringName) -> Node3D:
	var n := Node3D.new()
	n.name = "Charm_" + String(id)
	var c: Color = Defs.item(id).get("color", Color("ffd24a"))
	Look.part(n, Look.cyl(0.11, 0.11, 0.03, 12), Props.BRASS, Vector3(0, 0.2, 0), Vector3(PI * 0.35, 0, 0))
	Look.part(n, Look.ball(0.065, 0.09), c, Vector3(0, 0.2, 0.02), Vector3.ZERO, 1.0)
	Look.bake(n, "charm_" + String(id), 0.006)
	return n


static func food_model(id: StringName) -> Node3D:
	var n := Node3D.new()
	n.name = "Food_" + String(id)
	var c: Color = Defs.item(id).get("color", Color("c49a5a"))
	var cat: StringName = Defs.item(id).get("cat", &"food")
	if cat == &"seed":
		Look.part(n, Look.ball(0.08, 0.16), c, Vector3(0, 0.12, 0), Vector3.ZERO, 0.6)
		Look.part(n, Look.cone(0.04, 0.08), Color("68b848"), Vector3(0, 0.22, 0))
	elif id == &"mushroom":
		Look.part(n, Look.cyl(0.04, 0.05, 0.16, 8), Color("e6e0d4"), Vector3(0, 0.1, 0))
		Look.part(n, Look.cone(0.14, 0.11), c, Vector3(0, 0.22, 0), Vector3.ZERO, 0.9)
	elif id == &"ration":
		Look.part(n, Look.box(Vector3(0.24, 0.12, 0.16)), c, Vector3(0, 0.1, 0))
		Look.part(n, Look.box(Vector3(0.26, 0.03, 0.18)), Props.ROPE, Vector3(0, 0.1, 0))
	else:
		Look.part(n, Look.ball(0.11, 0.18), c, Vector3(0, 0.14, 0))
	Look.bake(n, "food_" + String(id), 0.006)
	return n


static func throwable_model(id: StringName) -> Node3D:
	var n := Node3D.new()
	n.name = "Throwable_" + String(id)
	var c: Color = Defs.item(id).get("color", Color("ff8a2a"))
	match id:
		&"darts", &"fire_darts":
			Look.part(n, Look.cyl(0.012, 0.012, 0.36, 6), Props.WOOD, Vector3(0, 0.2, 0))
			Look.part(n, Look.cone(0.025, 0.09), c, Vector3(0, 0.4, 0), Vector3.ZERO, 0.6 if id == &"fire_darts" else 0.0)
			Look.part(n, Look.box(Vector3(0.07, 0.07, 0.01)), Color("d8d2c4"), Vector3(0, 0.05, 0))
		&"javelin":
			Look.part(n, Look.cyl(0.02, 0.02, 1.35, 6), Props.WOOD, Vector3(0, 0.45, 0))
			Look.part(n, Look.cone(0.045, 0.24), c, Vector3(0, 1.22, 0))
		&"net":
			Look.part(n, Look.ball(0.14, 0.16), c, Vector3(0, 0.14, 0))
			Look.part(n, Look.cyl(0.16, 0.16, 0.04, 8), Props.IRON, Vector3(0, 0.08, 0))
		&"bomb":
			Look.part(n, Look.cyl(0.16, 0.16, 0.34, 10), Props.WOOD_DARK, Vector3(0, 0.18, 0))
			Look.part(n, Look.cyl(0.17, 0.17, 0.05, 10), Props.IRON, Vector3(0, 0.1, 0))
			Look.part(n, Look.cyl(0.17, 0.17, 0.05, 10), Props.IRON, Vector3(0, 0.28, 0))
			Look.part(n, Look.ball(0.035), Color("ff8a2a"), Vector3(0, 0.38, 0), Vector3.ZERO, 1.2)
		_:
			Look.part(n, Look.ball(0.12, 0.22), c, Vector3(0, 0.14, 0), Vector3.ZERO, 0.6)
			Look.part(n, Look.cyl(0.04, 0.05, 0.1, 8), Props.WOOD_DARK, Vector3(0, 0.28, 0))
	Look.bake(n, "throwable_" + String(id), 0.006)
	return n


static func model_for(kind: StringName, id: StringName) -> Node3D:
	var cat: StringName = Defs.item(id).get("cat", &"")
	if kind == &"weapon" or cat == &"weapon":
		return weapon_model(id)
	if kind == &"armor" or kind == &"armour" or cat == &"armour":
		return armor_model(id)
	if kind == &"key":
		var k := Node3D.new()
		Look.part(k, Look.cyl(0.09, 0.09, 0.03, 10), Props.BRASS, Vector3(0, 0.3, 0), Vector3(PI / 2, 0, 0), 0.4)
		Look.part(k, Look.box(Vector3(0.04, 0.34, 0.03)), Props.BRASS, Vector3(0, 0.1, 0), Vector3.ZERO, 0.4)
		Look.part(k, Look.box(Vector3(0.12, 0.05, 0.03)), Props.BRASS, Vector3(0.06, 0.0, 0), Vector3.ZERO, 0.4)
		Look.bake(k, "key", 0.006)
		return k
	match cat:
		&"scroll":
			return scroll_model(id)
		&"wand":
			return wand_model(id)
		&"charm":
			return charm_model(id)
		&"food", &"seed":
			return food_model(id)
		&"throwable":
			return throwable_model(id)
		&"misc":
			return Props.torch(false) if id == &"torch" else potion_model(id)
		_:
			return potion_model(id)
