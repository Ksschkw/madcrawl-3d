class_name ItemStack
extends RefCounted
## Some of one item in a pack (docs/plan/02 §3). The kind lives in Defs; a stack only holds
## what makes this one different.

## categories where one stack can hold several
const STACKING := [&"potion", &"scroll", &"throwable", &"food", &"seed"]
const FIELDS := [&"id", &"count", &"enchant", &"runic", &"runic_known", &"affix", &"charges", &"known", &"uid"]

var id: StringName
var count := 1
var enchant := 0              ## -3..+10
var runic: StringName = &""   ## weapon or armour runic id
var runic_known := false
var affix: StringName = &""   ## wand affix
var charges := 0              ## wands
var known := false            ## this stack's enchant and runic are known (not the kind)
var uid := 0                  ## unique per run, for nemesis looting and bones


static func make(the_id: StringName, n := 1) -> ItemStack:
	var s := ItemStack.new()
	s.id = the_id
	s.count = n
	if s.def().get("cat") in [&"potion", &"scroll"]:
		s.known = true
	return s


func def() -> Dictionary:
	return Defs.item(id)


func stacks() -> bool:
	return def().cat in STACKING


## True if the two can be one stack.
func same_as(o: ItemStack) -> bool:
	return id == o.id and stacks() and enchant == o.enchant and known == o.known


func weight() -> int:
	return int(def().get("weight", 1))


func to_dict() -> Dictionary:
	var d := {}
	for f: StringName in FIELDS:
		d[f] = get(f)
	return d


static func from_dict(d: Dictionary) -> ItemStack:
	var s := ItemStack.new()
	for f: StringName in FIELDS:
		if d.has(f):
			s.set(f, d[f])
	return s
