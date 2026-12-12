# 01. Architecture: the core everything plugs into

Skills to invoke first: `godot-prompter:resource-pattern` (we choose plain GDScript dictionaries
instead, see §1), `godot-prompter:event-bus`, `godot-prompter:component-system`,
`godot-prompter:save-load`, `godot-prompter:gdscript-patterns`.

The goal of this file: **content is data, behaviour is a small set of verbs, and every
system talks to every other system through the same three things**: effects (§3),
statuses (§4) and the rules table (§5). That is what makes the game emergent. A potion, a
wand bolt, a trap, a plant, a weapon runic, a charm and a monster ability all describe what
they do with the same effect list. When a new interaction is added to the rules table, every
item that makes that substance gets it for free.

## 1. Decision: dictionaries in GDScript files, not `.tres` resources

| Option | Why not / why |
|---|---|
| Custom `Resource` classes in `.tres` files | Needs the editor to author well; harder to grep and diff; a weaker model edits them badly |
| **Const dictionaries in `game/data/*.gd`** (chosen) | The code already does this (`game/items.gd`); greppable; one file per category; validated by a test |

## 2. The definitions registry (`Defs`) — task A1

Create `game/data/` with one file per category. Each file is a script with one `const`:

```
game/data/weapons.gd     const ALL := { &"dagger": {...}, ... }
game/data/armour.gd
game/data/potions.gd
game/data/scrolls.gd
game/data/wands.gd
game/data/throwables.gd
game/data/food.gd        (food, seeds, keys, misc)
game/data/charms.gd
game/data/boons.gd
game/data/statuses.gd
game/data/substances.gd  (gas, puddle, terrain kinds)
game/data/monsters.gd
game/data/abilities.gd
game/data/traits.gd      (nemesis traits)
game/data/machines.gd
game/data/rooms.gd
game/data/lore.gd
game/data/encounters.gd
```

Create `game/defs.gd` as autoload `Defs` (add to `project.godot` `[autoload]` after `Run`):

```gdscript
extends Node
## Every definition in the game, by id. Read-only at runtime.
var items := {}      # id -> def (weapons, armour, potions, scrolls, wands, throwables, food, charms)
var statuses := {}
var monsters := {}
# ... one dictionary per category

func _ready() -> void:
    for cat in [WeaponsData, ArmourData, PotionsData, ...]:
        for id in cat.ALL:
            var d: Dictionary = cat.ALL[id].duplicate(true)
            d.id = id
            items[id] = d

func item(id: StringName) -> Dictionary:
    return items.get(id, {})
```

Every item definition has these common fields (more per category in `03-items.md`):

| Field | Type | Meaning |
|---|---|---|
| `name` | String | true name, shown once known |
| `cat` | StringName | weapon, armour, potion, scroll, wand, throwable, food, seed, key, charm |
| `lore` | String | 2-3 lines, Dark Souls style (`03-items.md` gives every one) |
| `uses` | Array[StringName] | at least 2: e.g. `[&"drink", &"throw"]` |
| `on_drink` / `on_throw` / `on_read` / `on_zap` / `on_eat` / `on_hit` / `on_plant` / `on_burn` | Array[Dictionary] | effect lists (§3), one per use |
| `weight` | int | inventory slots (1 for most; armour 2, war hammer 2) |
| `stack` | int | max per stack (potions 5, darts 15, gold not an item) |
| `rarity` | int | 0 common, 1 good, 2 great, 3 mythic; drives bag weights |
| `min_depth` | int | first floor it can appear on |
| `value` | int | gold price (`11-balance.md`) |
| `unknown` | StringName | identification group: `&"potion"`, `&"scroll"`, `&"wand"`, or empty when always known |
| `model` | Dictionary | placeholder recipe: `{shape: &"flask", color: ...}` read by `Items.model_for` |

Move the existing tables in `game/items.gd` into `game/data/weapons.gd` and
`game/data/armour.gd`. Keep `Items` as the class with model and description helpers, reading
from `Defs`. Replace `Items.WEAPONS[...]` reads everywhere (`player.gd`, `loot.gd`, `hud.gd`,
`main.gd`) with `Defs.item(id)`.

**Test:** the game runs; `--combattest` still passes; `grep -r "Items.WEAPONS"` finds nothing.

## 3. Effects (`game/effects.gd`, class `Effects`) — task A2

An **effect** is a dictionary with a verb `do` and parameters. An effect list is applied to a
**context**:

```gdscript
class_name EffectCtx
extends RefCounted
var world: Node          # main.gd
var source: Node3D       # who caused it (player, creature, trap, null)
var target: Node3D       # creature hit, or null
var cell: Vector2i       # where it happens
var pos: Vector3
var power := 1.0         # multiplier: enchant level, wand grade, potion grade
var item: Dictionary     # the definition that caused it, if any
```

`Effects.apply(list: Array, ctx: EffectCtx)` runs each effect in order. Each verb is one
static function `_v_<verb>(e: Dictionary, ctx: EffectCtx)`. Unknown verbs `push_error` and
are skipped. Every verb emits `Bus.effect_applied(verb, ctx)` so achievements, lore triggers
and the nemesis habit tracker can listen.

Verbs (implement the first 15 in A2, the rest when an item needs them):

| Verb | Params | Does |
|---|---|---|
| `damage` | `amount`, `kind` (blunt, cut, fire, cold, shock, poison, holy) | `take_hit` with a damage kind; armour and resistances apply |
| `heal` | `amount`, `pct` | heal by amount or % of max |
| `status` | `id`, `secs`, `stacks` | add a status (§4) to target |
| `cure` | `ids` | remove statuses |
| `ignite` | `radius` | `sim.ignite` on cells in radius |
| `douse` | `radius` | put out fire, make cells wet (puddle of water) |
| `gas` | `type`, `volume` | add gas of a type at the cell (`04-world-sim.md` §2) |
| `puddle` | `type`, `radius` | lay a puddle that applies its status to whoever stands in it |
| `explode` | `power`, `radius` | the existing `main._on_exploded` path |
| `freeze` | `radius`, `secs` | water to ice; creatures in it get `frozen` |
| `shock` | `amount`, `chain` | damage; spreads through water and metal (`04-world-sim.md` §6) |
| `knock` | `force`, `up` | impulse away from source (`launch`) |
| `pull` | `force` | impulse toward source (beckoning) |
| `teleport` | `mode` (random, blink to aim, swap) | moves target |
| `light` | `radius`, `secs`, `color` | a temporary `OmniLight3D` |
| `noise` | `loud` | `world.noise` |
| `summon` | `kind`, `count`, `team` | spawn monsters or spectral blades |
| `polymorph` | `pool` | replace target with another kind, same health %, keeps grudges |
| `reveal` | `what` (map, items, monsters, secrets, magic) | marks cells or items known |
| `identify` | `count` | opens the pick screen (`02-ui-inventory-radial.md` §5) |
| `enchant` | `count` | opens the pick screen; +1 to the chosen item |
| `negate` | `radius` | removes magic statuses, kills spectral things, strips runics' unknown state |
| `discord` | `secs` | target fights its friends |
| `dominate` | `chance_by_hp` | turns target into an ally |
| `clone` | | copies target (plenty) with half health |
| `chasm` | `radius` | turns floor cells into chasm (`04-world-sim.md` §10) |
| `tunnel` | `length` | turns wall cells into floor along the aim |
| `wall` | `radius`, `secs` | crystal wall (obstruction) |
| `web` | `radius` | web cells |
| `plant` | `kind` | grows a plant at the cell |
| `rune` | `kind` | places a rune (teleport, sanctuary, alarm) |
| `steal` | | take a random item from target |
| `grow` | `amount` | plants grow instantly; grass spreads |
| `meat` | | turn the target item into meat (charm of meat) |
| `lore` | `id` | unlock a lore fragment |

Example (potion of incineration):

```gdscript
&"incineration": {
    "name": "Potion of Incineration", "cat": &"potion", "unknown": &"potion",
    "uses": [&"drink", &"throw"],
    "on_drink": [{"do": &"ignite", "radius": 2.5}],          # centred on you
    "on_throw": [{"do": &"ignite", "radius": 3.0}, {"do": &"noise", "loud": 10}],
    ...
}
```

No item has code of its own. If an item needs something no verb does, add a verb.

**Test (A2):** `tools/test_effects.gd` builds a tiny world (a `DungeonMap.make(1, 1)`, a
`GridSim`, two goblins), applies each implemented verb and prints `EFFECT <verb> ok` or the
failure.

## 4. Statuses (`game/status_set.gd`) — task A3

A **status** is a timed state on a creature or the player: burning, wet, poisoned, hasted,
levitating... One `StatusSet` node is a child of every `Creature` and of the `Player`.

Status definition (`game/data/statuses.gd`):

| Field | Meaning |
|---|---|
| `name`, `icon` (one of the icon names in `02-ui-inventory-radial.md` §2), `color`, `good` (bool) | display |
| `stack` | `refresh` (take the longer time), `add` (times add), `intensity` (stacks add power) |
| `tick` | effect list run every sim tick (0.2 s) while active, e.g. poison `[{do: damage, amount: 0.4, kind: poison}]` |
| `on_start`, `on_end` | effect lists |
| `mods` | multipliers and flags read by movement and combat: `{speed: 1.5, dmg_out: 1.0, dmg_in: 1.0, armour: 0, flags: [&"levitating"]}` |
| `blocks` | statuses this prevents (wet blocks burning) |
| `ends_on` | events that end it: `[&"hit_taken", &"enter_water", &"attack"]` |

`StatusSet` API:

```gdscript
func add(id: StringName, secs: float, stacks := 1, source: Node3D = null) -> void
func has(id: StringName) -> bool
func flag(f: StringName) -> bool          # any active status has this flag
func mod(key: StringName) -> float         # product of all `mods[key]`, default 1.0
func remove(id: StringName) -> void
func tick() -> void                        # called by GridSim every tick for nearby actors
```

Move existing ad-hoc states into statuses: `Creature.set_burning` becomes
`statuses.add(&"burning", ...)`; the player's `_perfect` becomes a `focused` status. Keep the
public function names as thin wrappers so nothing breaks.

The full status list is in `03-items.md` §2. Movement reads `statuses.mod(&"speed")`,
combat reads `dmg_out`, `dmg_in`, `armour`; AI reads flags like `confused`, `afraid`,
`discordant`, `paralysed`, `entranced`.

**Test:** `tools/test_effects.gd` adds burning to a goblin, then walks it into water and
checks burning is gone and wet is set.

## 5. The rules table (`sim/rules.gd`) — part of C1

One file lists every interaction between substances, terrain and statuses. `GridSim` and
`StatusSet` call `Rules.react(a, b, ctx)` instead of hard-coding pairs. The table:

```gdscript
const PAIRS := {
    [&"fire", &"methane"]: [{"do": &"explode"}],
    [&"fire", &"water"]: [{"do": &"gas", "type": &"steam", "volume": 0.6}],
    [&"fire", &"ice"]: [{"do": &"terrain", "to": &"water"}],
    [&"fire", &"web"]: [{"do": &"terrain", "to": &"floor"}, {"do": &"ignite", "radius": 0.5}],
    [&"fire", &"puddle_any"]: [{"do": &"evaporate"}],            # puddle becomes its gas
    [&"cold", &"water"]: [{"do": &"terrain", "to": &"ice"}],
    [&"cold", &"gas_any"]: [{"do": &"condense"}],                # gas becomes its puddle
    [&"shock", &"water"]: [{"do": &"conduct"}],
    [&"burning", &"wet"]: [{"do": &"cure", "ids": [&"burning"]}],
    ...
}
```

The complete table is in `04-world-sim.md` §13. The rule: **if two things can meet, there is a
line for them, or a comment saying why nothing happens.**

## 6. Event bus (`game/bus.gd`, autoload `Bus`) — task A4

Typed signals for things many systems care about. Systems emit; listeners (lore, nemesis,
habits, coach, achievements, HUD) subscribe. Nothing else should hold references across
systems.

```gdscript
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
signal stairs_taken(depth: int, how: StringName)    # stairs, chasm, descent potion
signal nemesis_event(id: int, what: StringName)      # promoted, fled, returned, killed
signal lore_found(id: StringName)
```

`main.gd` `witness`, `noise`, `dropped` stay as they are (they are the floor's switchboard);
they also emit on the bus where a listener needs it.

## 7. Saves: run and profile — task A7

| File | Holds | Wiped |
|---|---|---|
| `Run` (memory only, autoload `game/run.gd`) | this clone's state: depth, inventory, statuses carried, identified items this run, the floor seeds, allies following, XP, level, learned skills and unspent points (`14-levels-skills.md`) | when the clone dies or wins |
| `user://run.json` | a copy of `Run` written when a floor is entered (so a closed tab can continue) | deleted on death, and on load (strict permadeath: loading it deletes it, the run continues from memory) |
| `Profile` (autoload `game/profile.gd`), `user://profile.json` | everything that survives death: deaths list (each clone's build and cause), bones, nemesis roster, lore found, unlocks, Sunshards, hub flags, lifetime habit counts, options | never, except "erase profile" in options |

`Profile` writes atomically: write `profile.tmp.json`, then rename over the real one. Keep a
`version` field; on load, migrate older versions with a `match version` chain. On web,
`user://` is IndexedDB; call `save()` after every death, every floor and every unlock.

Profile shape (top level):

```json
{
  "version": 1,
  "clones": [ {"n": 1, "depth": 3, "cause": "burned by a goblin pyromaniac",
               "killer": 12, "build": {"weapon": "axe", "armour": "leather",
               "items": ["wand_firebolt"], "habits": {"fire": 14, "melee": 30}},
               "pos": [41.5, 0.0, 77.2], "seed": 123456, "won": false} ],
  "bones": [ {"depth": 3, "seed_floor": 998, "pos": [..], "items": [..], "note": "..."} ],
  "nemeses": [ ... see 07-nemesis.md ... ],
  "lore": {"fr_001": true},
  "unlocks": {"start_dagger": true},
  "sunshards": 40,
  "hub": {"talked": {}, "seen_death_lines": {}},
  "habits": {"fire": 120, "melee": 400, "ranged": 30, "stealth": 12, "stairs": 5, "potions": 40},
  "options": {"sens": 0.0025, "parry_assist": false, "volume": 0.8}
}
```

## 8. Randomness: shuffle bags, not dice — task A5

Pure random picks repeat and starve: three fire flasks in a row, no armour for four floors.
Use a **shuffle bag**: put weighted entries in, draw without putting back, refill when it
runs low. Two players on the same seed draw the same sequence.

```gdscript
class_name Bag
extends RefCounted
## A weighted deck. Draw removes the card. Refill when fewer than `refill_at` remain.
var _source := {}            # id -> copies (weight as an integer number of copies)
var _deck: Array = []
var _rng := RandomNumberGenerator.new()
var refill_at := 0           # 0: refill only when empty
var _drawn_since_refill := 0
var refill_every := 0        # >0: also refill after this many draws

func _init(source: Dictionary, seed_value: int, the_refill_at := 0, the_refill_every := 0) -> void
func draw() -> Variant
func draw_where(pred: Callable) -> Variant   # first matching card; put the rest back in order
func remove_all(id) -> void                  # e.g. a unique item was found elsewhere
func put_back(id, copies := 1) -> void       # e.g. an item you sold goes back in
```

Refill rule (the "do not give all 50 in 50 rounds" point): refill the deck from `_source`
when it is empty, **or** after `refill_every` draws. This keeps variety but still allows a
repeat now and then. Weight by copies: a common potion has 6 copies, a rare one 2, a mythic 1.

Bags used (create them in `Run.new_run`, seeded with `Run.sub_seed("bag_<name>")`, so they
carry over between floors in one run):

| Bag | Holds | Refill |
|---|---|---|
| `loot_cat` | categories: potion 6, scroll 4, throwable 4, food 3, wand 1, weapon 1, armour 1, charm 1 | every 12 draws |
| `potions`, `scrolls`, `wands`, `charms`, `weapons`, `armour` | ids by rarity copies, filtered by `min_depth` with `draw_where` | when empty |
| `encounters` | encounter cards per act (`12-combat.md` §8) | when empty |
| `machines` | machine blueprints (`05-floors-and-machines.md`) | when empty |
| `modifiers` | floor modifiers | when empty |
| `boons` | shrine boons offered (3 per shrine) | every 9 draws |
| `lore_drops` | ambient lore notes | never (each note once per profile) |

**Pity rules** layered on top of bags (simple counters in `Run`):

- No healing potion in the last 2 floors' loot: the next potion draw is forced to healing.
- No weapon or armour for 3 floors: the next floor's side-room gear is guaranteed.
- No wand by the start of act 2: one wand appears on the first floor of act 2.

**Test (A5):** `tools/test_bags.gd` draws 1,000 times from a 50-card bag with `refill_every`
10, prints the longest run without repeats and checks the same seed gives the same sequence.

## 9. Data test — task A6

`tools/test_data.gd` loads `Defs` and checks every definition:

- required fields present and typed;
- `uses.size() >= 2` for every item;
- every use has a matching `on_<use>` list, and every verb in every list exists in `Effects`;
- every status id referenced exists in `statuses.gd`;
- every `lore` text is 2 or 3 lines (count `\n`) and under 240 characters;
- every monster's `abilities` exist; every machine's parts exist.

Prints `DATATEST items=N statuses=N monsters=N errors=0`. Run it after every content change.

## 10. Where new code goes

```
game/        defs.gd effects.gd effect_ctx.gd bus.gd profile.gd run.gd bag.gd status_set.gd
game/data/   the tables above
sim/         grid_sim.gd rules.gd
world/       machines/ (one script per machine kind: machine.gd base, then lever_gate.gd ...)
creatures/   creature.gd monster.gd person.gd ally.gd hollow.gd nemesis.gd
ui/          theme/ widgets/ radial.gd inventory.gd item_card.gd hud.gd pause.gd death.gd archive.gd
hub/         hub.tscn hub.gd npc_talk.gd
tools/       test_*.gd
```
