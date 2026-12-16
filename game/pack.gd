class_name Pack
extends RefCounted
## What you carry (docs/plan/02 §3). Capacity is in slots: a stack costs its item's weight,
## however many are in it. A full pack takes nothing new off the floor or a shelf (the caller
## asks can_take first); only lost strength can leave you over, and then you are burdened.

signal changed

var stacks: Array[ItemStack] = []
var slots := 24
var next_uid := 1


func used() -> int:
	var n := 0
	for s in stacks:
		n += s.weight()
	return n


func over() -> bool:
	return used() > slots


func full() -> bool:
	return used() >= slots


## Fits: it stacks on a like thing, or there is a slot for it.
func can_take(s: ItemStack) -> bool:
	return _match(s) != null or used() + s.weight() <= slots


## Adds a stack, merging it into a like one. Returns the stack that now holds it.
func add(s: ItemStack) -> ItemStack:
	var into := _match(s)
	if into:
		into.count += s.count
	else:
		if s.uid <= 0 or get_uid(s.uid) != null:
			s.uid = next_uid
		next_uid = maxi(next_uid, s.uid + 1)
		stacks.append(s)
		into = s
	changed.emit()
	return into


## Takes up to `n` of the stack with this uid out of the pack; null if there is none.
func take(uid: int, n := 1) -> ItemStack:
	var s := get_uid(uid)
	if s == null or n <= 0:
		return null
	var out: ItemStack
	if n >= s.count:
		stacks.erase(s)
		out = s
	else:
		s.count -= n
		out = ItemStack.from_dict(s.to_dict())
		out.count = n
		out.uid = 0
	changed.emit()
	return out


func get_uid(uid: int) -> ItemStack:
	for s in stacks:
		if s.uid == uid:
			return s
	return null


func find(id: StringName) -> ItemStack:
	for s in stacks:
		if s.id == id:
			return s
	return null


## How many of one item, across stacks.
func count(id: StringName) -> int:
	var n := 0
	for s in stacks:
		if s.id == id:
			n += s.count
	return n


func to_array() -> Array:
	return stacks.map(func(s: ItemStack) -> Dictionary: return s.to_dict())


func load_array(a: Array, uid_from := 1) -> void:
	stacks.clear()
	next_uid = uid_from
	for d: Dictionary in a:
		var s := ItemStack.from_dict(d)
		if Defs.items.has(s.id):
			stacks.append(s)
			next_uid = maxi(next_uid, s.uid + 1)
	changed.emit()


func _match(s: ItemStack) -> ItemStack:
	for o in stacks:
		if o.same_as(s):
			return o
	return null
