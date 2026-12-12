class_name Cage
extends Node3D
## Iron cage / sealed shrine container that holds a key, captive, or prize until opened via
## machine lever, small key, dagger lockpick, or 3 heavy blows.

signal opened(by: Node3D)

var world: Node
var locked := true
var blurb := ""
var interact_reach := 2.6
var _hits := 0
var _bars: Node3D


static func make(w: Node, at: Vector3) -> Cage:
	var c := Cage.new()
	c.world = w
	c.position = at
	c.add_to_group(&"interact")
	c.add_to_group(&"cages")
	c._build()
	return c


func _build() -> void:
	_bars = Node3D.new()
	add_child(_bars)
	var bar_col := Props.IRON
	for s in [-0.75, 0.0, 0.75]:
		for z in [-0.75, 0.75]:
			Look.part(_bars, Look.cyl(0.045, 0.045, 2.2, 6), bar_col, Vector3(s, 1.1, z))
	for z in [-0.35, 0.35]:
		for x in [-0.75, 0.75]:
			Look.part(_bars, Look.cyl(0.045, 0.045, 2.2, 6), bar_col, Vector3(x, 1.1, z))
	Look.part(_bars, Look.box(Vector3(1.65, 0.12, 1.65)), bar_col, Vector3(0, 2.2, 0))
	Look.bake(_bars, "", 0.01)


func unlock(by: Node3D = null) -> void:
	if not locked:
		return
	locked = false
	Sfx.at(&"unlock", global_position, 0.0, 1.0)
	remove_from_group(&"interact")
	var tw := create_tween()
	tw.tween_property(_bars, ^"position:y", 2.4, 0.35).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_bars, ^"scale", Vector3(1.0, 0.1, 1.0), 0.35)
	tw.tween_callback(_bars.hide)
	opened.emit(by)


func prompt(p: Player) -> String:
	if not locked:
		return ""
	if p.weapon_id == &"dagger":
		return "[E] Pick cage lock (dagger)"
	if p.keys > 0:
		return "[E] Unlock cage (1 key)"
	if blurb != "":
		return blurb
	return "Locked cage\nFind a key or lever."


func interact(p: Player) -> void:
	if not locked:
		return
	if p.weapon_id == &"dagger":
		p.said.emit("picked the lock")
		unlock(p)
		return
	if p.keys > 0:
		p.keys -= 1
		p.said.emit("unlocked the cage")
		unlock(p)
		return
	p.said.emit("locked — need a key, lever, or dagger")


func bash(by: Node3D) -> void:
	if not locked:
		return
	_hits += 1
	Sfx.at(&"crate", global_position, 0.0, 0.75 + _hits * 0.15)
	if _hits >= 3:
		unlock(by)
