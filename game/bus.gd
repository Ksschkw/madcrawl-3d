extends Node
## Autoload "Bus": typed signals for things several systems care about (docs/plan/01 §6).
## Systems emit; lore, nemesis, coach, achievements and the HUD listen.

@warning_ignore_start("unused_signal")
signal effect_applied(verb: StringName, ctx: EffectCtx)
signal creature_hit(c: Creature, by: Node3D, amount: float, kind: StringName, zone: StringName)
signal creature_died(c: Creature, by: Node3D, kind: StringName)
signal player_hit(by: Node3D, amount: float, kind: StringName)
signal player_died(by: Node3D, kind: StringName, cause: String)
signal item_used(id: StringName, use: StringName, by: Node3D)
signal item_identified(id: StringName)
signal item_picked(id: StringName)
signal floor_entered(depth: int)
signal machine_solved(machine_id: StringName, depth: int)
signal machine_failed(machine_id: StringName, depth: int)
signal room_entered(room_index: int, kind: StringName)
signal stairs_taken(depth: int, how: StringName)    ## stairs, chasm, descent potion
signal nemesis_event(id: int, what: StringName)     ## promoted, fled, returned, killed
signal lore_found(id: StringName)
@warning_ignore_restore("unused_signal")
