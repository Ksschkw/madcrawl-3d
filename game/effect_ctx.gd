class_name EffectCtx
extends RefCounted
## Where and to whom an effect list happens (docs/plan/01 §3).

var world: Node          ## main.gd (or a test world): map, sim, creatures, player, noise()
var source: Node3D       ## who caused it (player, creature, trap), or null
var target: Node3D       ## creature or player hit, or null
var cell := Vector2i.ZERO
var pos := Vector3.ZERO
var power := 1.0         ## enchant level, wand grade, potion grade, status stacks
var item := {}           ## the definition that caused it, if any
var stack: ItemStack = null  ## the specific stack targeted or used, if any
var quiet := false       ## damage over time: no flinch, no hit sound, no grudge
var hits := 0            ## how many effects in the list found something to act on
var why := ""            ## what to tell the player when none did


static func make(w: Node, by: Node3D, on: Node3D, at: Vector3) -> EffectCtx:
	var c := EffectCtx.new()
	c.world = w
	c.source = by
	c.target = on
	c.pos = at
	if w and w.get(&"map"):
		c.cell = w.map.cell_of(at)
	return c
