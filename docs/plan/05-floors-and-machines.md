# 05. Floors, acts and machines (puzzle rooms)

Skills to invoke first: `godot-prompter:procedural-generation`, the project skill `roguelike`
(`.claude/skills/roguelike/SKILL.md`: acceptance checks, sub-seeds, spawn budgets),
`godot-prompter:scene-organization`.

## 1. The run: 8 floors in 3 acts — task C5

Today: 5 floors (`Run.MAX_DEPTH`, `DungeonMap.LAST_FLOOR`), the Ogre King on the last.
Change both constants to read from one place: `Run.MAX_DEPTH := 8`, and
`DungeonMap.LAST_FLOOR` returns `Run.MAX_DEPTH`. Keep the game shippable: build acts in
order, and while act 3 is unfinished, set `MAX_DEPTH := 6` and end the run at the act II boss.
**The Ogre King is retired** (owner's answer); bosses are in `15-bosses.md`.

| Act | Floors | Name | Look | Who lives there | Boss (last floor of the act) |
|---|---|---|---|---|---|
| I | 1-3 | **The Warrens** | the upper works, dug out by goblins: warm rock, hay, camps, torches | goblins (and their nemesis ranks), rats, kobolds, jackals, monkeys, bloats, mimics | floor 3, one of: **the Warchief's War-Boiler** (the nemesis warchief on a steam walker) or **the Great Cube** (`15-bosses.md` §2) |
| II | 4-6 | **The Drowned Works** | flooded machine halls, fungus, bogs, chasms, blue cold light | eels, bog monsters, ogres and shamans, spiders, acid mounds, wraiths, pink jellies, centipedes, Hollows begin | floor 6, one of: **the Lich of the Drowned Archive** (with her phylactery hidden on the floor) or **the Drowned Horror** (`15-bosses.md` §3) |
| III | 7-8 | **The Hollow Court** | the Sun-Engine's halls: brass, glass vats, lava furnaces, white-gold light | Hollows (past clones), sentinels, golems, flamedancers, salamanders, vampires, the Lucid in pods | floor 8: **the First Hollow and the Sun-Engine**, three phases (`15-bosses.md` §5) |

Every floor from 2 also has a **mini-boss** guarding a key or a reward (`15-bosses.md` §4).

Boss floors lock the stairs until the boss dies (exists in `boss_died()`). The last floor has
the Sun-Engine room instead of stairs: the ending.

Pacing target (from the roguelike skill): a new player's first death around 5-15 minutes; a
winning run 35-50 minutes; a choice of path or reward at least every 2-3 minutes (machines,
shrines, side rooms do this).

## 2. Room kinds per act

`DungeonMap.KINDS` keeps the look of each kind; `CAVERNS` lists which cavern kinds a floor
draws. Replace `CAVERNS` (indexed by depth) with a table per act plus per-floor extras:

| Act | Cavern kinds drawn (from a bag, `01-architecture.md` §8) | Always present |
|---|---|---|
| I | idyll, camp, nest, larder, grotto, warren, barracks | start, rest, stairs/exit, shrine, 1 vault |
| II | swamp, grotto, crevasse, lake, bog, fungus, chasm, catwalk, flooded_hall | as above + merchant from floor 4 |
| III | vat_hall, furnace (lava), gallery (statues), archive_ruin, chasm, crevasse | as above |

New kinds to add to `KINDS` (shape, radius, height, colour) and to `Flora._dress_room`:

| Kind | Shape | Dressing (placeholder props) | What it is for |
|---|---|---|---|
| `warren` | cluster | low tunnels, hay, goblin bunks (boxes), drums | goblin den: a nemesis captain lives here |
| `barracks` | ruin | racks of spears, a standard, tables | a goblin squad with a captain |
| `lake` | lobed | big pool with DEEP_WATER middle, shore grass | eels, swimming risk, freeze tactics |
| `bog` | cluster | MUD cells, methane seeds, dead trees (tubes) | bog monsters, gas |
| `fungus` | lobed | glowcaps, giant mushrooms (exists: `Flora.mushroom`) | light, food, spores |
| `chasm` | lobed | a hole in the middle, CHASM_EDGE ring, a rope bridge | falling, kicking things in |
| `catwalk` | crevasse | a 2-cell-wide BRIDGE over a long chasm | flavor + fights on a bridge |
| `under_chasm` | lobed | rubble where things fell from above | landing zone (see `04-world-sim.md` §10) |
| `flooded_hall` | hall | shallow WATER everywhere, pillars | lightning tactics |
| `vat_hall` | hall | rows of glass vats (cylinders, emissive green), some broken | captives (Lucid in pods), Hollow spawns |
| `furnace` | hall | LAVA channels, brass pipes, braziers | fire, lava, salamanders |
| `gallery` | ruin | rows of statues (some living) | statuary machines |
| `archive_ruin` | ruin | shelves (boxes), paper (scroll dressing), lore notes | lore fragments, libraries |
| `merchant` | ruin | a counter, lanterns, a Person with role `merchant` (exists) | shop |
| `shrine` (exists) | ruin | altar, candles | boons (`03-items.md` §14) |

## 3. Generator changes — task C5

1. **More vaults:** allow up to 2 reward rooms per floor from depth 3 (1 before). Each has a
   vestibule and a key holder (§4). The current single `vault_locked` / `key_room` become
   arrays: `vaults: Array[int]`, `key_rooms: Array[int]`.
2. **Secret rooms:** 1 in 2 floors has a small secret room (radius 3) attached by a tunnel
   whose room-side end is a SECRET_DOOR or a cracked wall. Contents: a reward from a small
   bag (gold 40-80, a potion and a scroll, or a charm), or a lore altar.
3. **Chasm link:** if floor N has a `chasm` room, store its cells in `Run.chasm_above` before
   descending; floor N+1 places an `under_chasm` room covering those cells (move the nearest
   planned room there, or add one). Test: falling anywhere in a chasm lands on walkable floor.
4. **Patrol routes:** after doors are planned, compute `map.patrols: Array[PackedVector2Array]`
   (2-3 loops per floor through 3-5 room centres and the doors between them, using A* on the
   cell grid). Used by `06-monsters-ai.md` §3.
5. **Deep water:** in `_features`, pool cells farther than 2 m from the pool edge become
   DEEP_WATER.
6. Keep `is_valid()` and extend it with the checks in §9.

## 4. Machines: the framework — task C6

A Brogue machine is three parts: a **reward room** (behind a vestibule), a **vestibule** (the
door and what blocks it), and a **key holder** (the puzzle that gives you what opens it).
Sometimes the key holder holds a reward instead of a key ("outsourced item"). Flavor rooms
are single-part machines with no lock.

Data (`game/data/machines.gd`):

```gdscript
const ALL := {
    &"flood_room": {
        "part": &"key_holder",       # vestibule, key_holder, reward, flavor
        "min_depth": 2, "max_depth": 8, "weight": 3,
        "shapes": [&"lobed", &"cluster", &"ruin"],   # room shapes it fits
        "min_cells": 50,
        "needs": [],                 # e.g. [&"levitation_on_floor"]: generator must place this
        "script": "res://world/machines/flood_room.gd",
        "hint": "The altar sits between still pools. Something moves under the water.",
    },
}
```

Code: `world/machines/machine.gd` (base class `Machine extends Node3D`) with:

```gdscript
var world: Node
var room: Dictionary
var rng: RandomNumberGenerator
var gives: StringName          # &"key", or a reward kind when outsourced
func build() -> void           # place props, plates, levers, monsters, the key or reward
func on_solved() -> void       # Bus.machine_solved.emit(...)
```

Each machine is one small script under `world/machines/`. They build only with existing
pieces: `main._loot`, `main._monster`, `main._breakable`, `Plate`, `Lever`, `Cage`,
`VaultDoor`, map cell changes through `map.put` + `view.cell_changed`, `sim.ignite`, gas
seeds, `Effects.apply`. If a machine needs something new, add it as a generic piece (a new
cell type, a new prop), never as machine-only code inside another system.

Floor assembly (`main._populate`): for each vault, draw a reward from the `machines` bag
(`part == reward`, fitting depth and room shape), a vestibule, and a key holder for one of
the `key_rooms`; then draw 2-4 flavor machines for other rooms. Each machine records itself in
`world.machines` so the automap and magic mapping can mark it.

**Every machine has two solutions.** The table says how. The second solution usually uses a
different system (fire, chasm, an ally, a wand, a skip like tunneling).

## 5. Vestibules (how the reward door is blocked)

★ = in the jam build (task C6). The rest are task E1.

| Id | Setup | Solution 1 | Solution 2 |
|---|---|---|---|
| ★ `locked_door` | DOOR_LOCKED (exists as `VaultDoor`) | the vault key from the key holder | tunneling wand; a bomb (50% to break) |
| ★ `secret_door` | the vault's entrance is a SECRET_DOOR | search, awareness | magic mapping; an explosion nearby |
| ★ `lever_gate` | PORTCULLIS; a lever somewhere else on the floor (the key holder holds the lever, not a key) | pull the lever | whip or beckoning pulls the lever from across a gap; conjured blades cannot pull levers |
| ★ `barricade` | a wooden BARRICADE; a fire source exists on the floor (brazier, oil, fire flask) | burn it | axe, maul, bomb |
| `statue_door` | a STATUE fills the doorway | scroll of shattering, tunneling | mace/maul (8 hits, noisy), bomb |
| `living_statue` | the statue bursts into a monster when you get close | kill it | entrance it away; levitate past while it wakes |
| ★ `throw_plate` | PORTCULLIS opened by a PLATE across a gap or behind bars | throw any weight-2 item or a creature onto it | conjured blades walking on it; beckoning a monster onto it |
| `pit_approach` | hidden pits on the approach | search first, walk round | levitate |
| `guardian_corridor` | 2 stone guardians (move only while you move, 6 damage hit) | move in short steps when they are far | haste through; invisibility does not work (they see movement) |
| `beckoning_totem` | a totem pulls you toward it every 3 s (into a trap) | break it from range | levitation, heavy armour (cannot be pulled) |

## 6. Key holders (the real puzzles)

| Id | Setup | Solution 1 | Solution 2 | Failure |
|---|---|---|---|---|
| ★ `altar_cage` | key on an altar in a cage; 2 other cages hold items; opening one locks the rest | take the key | take an item instead and open the vault another way (tunneling) | none (a choice) |
| ★ `secret_altar` | key on an altar behind a secret door | search | explosion, magic mapping | |
| ★ `throw_cage` | key in a cage; a plate across a chasm or water opens it | throw something onto the plate | beckoning a monster onto it; levitate across | |
| ★ `rat_trap` | key on an altar; lifting it opens the walls: 6-10 rats pour out | fight in the doorway | burn the room first (hay dressing); rodents charm makes them friends | |
| ★ `fun_with_fire` | key behind a wooden barricade; no flame in the room | bring fire: torch, flask, oil trail from a brazier | axe or bomb the barricade | the room burns with you in it |
| ★ `flood_room` | key on an altar between 2-3 pools with eels; lifting it floods the room (shallow WATER rises over 10 s; eels can reach you) | kill the eels first | freeze the pools; lightning into the water before lifting | |
| ★ `collapsing_floor` | key on an altar; lifting it collapses the floor around it into CHASM over 4 s | run | levitate; fall on purpose (a quick way down, with the key... which vanishes off its floor: the vault is lost) | you fall a floor |
| ★ `levitation_challenge` | key on a ledge across a chasm; a levitation potion is placed elsewhere on the floor (`needs`) | drink levitation and float over | blink wand; webbing bridge; obstruction crystal bridge; whip the key over | you fall |
| ★ `monkey_thief` | a monkey holds the key and runs when it sees you, to its den | catch it: net, throw, slow, corner it | follow it to the den (with stolen loot from other monkeys); food lure | |
| ★ `statuary` | key on an altar among 4-6 statues; taking it wakes 2-3 of them (living statues) | fight | detect magic shows which are alive; shatter them before taking it | |
| ★ `explosive_situation` | METHANE vents in the room and a pilot light (brazier) that a pressure plate near the altar knocks over | avoid the plate (search shows it) | set it off on purpose from outside, then walk in | boom |
| ★ `captain_key` | a nemesis captain carries the key (see `07-nemesis.md`) | kill him | steal it (thieving charm, monkey ally); bribe with a small key (TRADE) | |
| `burning_grass` | key in a grass room with a pilot light that ignites it when the key lifts | run | burn it first; fire immunity | |
| `poison_gas` | caustic vents when the key lifts; doors slam | hold your breath (respiration) | open the doors first and wedge them (drop an item in the doorway) | |
| `web_climb` | spider at the altar; webs everywhere; lifting the key makes a BRIDGE appear over a chasm | fight on the webs | burn the webs (and the spider) first | |
| `lava_moat` (act III) | key on an island in lava; fire immunity or levitation potion elsewhere | drink and cross | freeze? no: lava ignores cold. blink wand | death |
| `guardian_gauntlet` | a corridor of glyphs with guardians that strike on your moves | short moves | haste | |
| `guardian_water` | a guardian carries the key; a flood lever and a pit plate | drown it (flood) | drop it down the pit (it lands next floor with the key: the key is lost but a guardian is waiting) | |
| `worms_in_walls` | lifting the key: 2 underworms burst from the walls | fight in the open | tunnel away | |
| `mud_pit` | key in MUD; bog monsters hide in it | probe with thrown items | freeze the mud (frost) | grabbed |
| `electric_crystals` | 4 crystals; the cage opens when all are lit by lightning at once | lightning wand through them | water puddles linking them + one shock; recharging scroll burned | |
| `zombie_crypt` | key in a coffin with a zombie; nausea gas | fight | burn the crypt first | |
| `haunted_room` | lifting the key: lights die, phantoms appear | fight in your light | potion of light, smoke shows them | |
| `turret_gauntlet` | turrets in the walls wake when the key lifts | run zig-zag | obstruction walls; shield guard | |
| `sacrifice_altar` | a marked monster on the floor; kill it on the altar to open the cage | lure it (beckon, food) | dominate it and walk it there | |
| `skeleton_rise` (MadCrawl) | graves around the altar; skeletons rise when the key lifts | fight | holy damage, negation | |
| `ogre_key` (MadCrawl) | a sleeping ogre wears the key on a chain | backstab while it sleeps | whip yanks the key off; theft | |
| `boss_key` | a mini-boss with minions carries the key | kill it | as captain_key | |

## 7. Reward rooms

| Id | Contents | The choice (two uses) |
|---|---|---|
| ★ `library` | 3 items on altars (mixed categories, from the bags, one rarity higher than the floor); take one, the others vanish (exists: `altar_mates`) | which one |
| ★ `apothecary` | 4 unknown potions or scrolls (may include bad ones); take 2 | gamble on unknowns, or skip |
| ★ `pedestal` | 1-2 guaranteed good items (a +2 weapon or armour with a known good runic, or a wand) | take |
| ★ `captives` | 2 chained allies (a Lucid clone and a monster) (`06-monsters-ai.md` §7) | free one, both (2 small keys) or neither; a freed captive can be a former nemesis |
| ★ `lore_altar` | the owner's ask: an altar offering **either** a lore fragment **or** a power item (shown side by side) | story or power (`08-story-hub-meta.md` §6) |
| `single_library` | 3 items of one category (all wands, all charms) | which one |
| `rare_consumables` | a scroll of enchanting and a potion of life on two pedestals; take both | take |
| `commutation` | two altars: put two items on them, their enchants swap | move power from an old item to a new one |
| `spare_vat` | a vat with a sleeping clone: an extra life this run (you wake here if you die on this floor or deeper, once) | take now, or break the vat for 3 Sunshards |
| `kennel` | 3 caged beasts (allies); a small key opens one | pick |
| `vampire_lair` | captives guarded by a vampire (act II+) | fight for them |
| `legendary_ally` | one of: unicorn (heals allies), ifrit (fast flyer), phoenix (rises once when killed), dryad (roots enemies) — act III | free it (a machine solution of its own) |
| `goblin_warren` | a whole goblin den with its captain and its hoard | raid it, or sneak to the hoard |
| `statuary_amulet` | (the last floor only) the way to the Sun-Engine | the ending (`08-story-hub-meta.md`) |

## 8. Flavor rooms and floor features (no lock)

★ in the jam build.

| Id | What | Two uses |
|---|---|---|
| ★ `shrine` | boons (`03-items.md` §14); OFFER charms | power now; trade a charm for a better boon |
| ★ `merchant` | a merchant Person sells 5 items (known), buys at 40% value; haggles worse if your reputation says THIEF (exists: `main.reputation`) | buy; sell; rob him (he fights, guards arrive, prices double on the next floors) |
| ★ `bloodwort` | a bloodwort plant with 3 pods | heal now; save it for later |
| ★ `rest` (exists) | the campfire heals while nothing hunts you | heal; burn things |
| ★ `blood_altar` | pay 25% of max health: a sealed room opens (holds a great item 70%, a monster 30%) | gamble health |
| ★ `gamble_chest` | locked chest: a small key gives a random item (weighted good), 15% a mimic | gamble a key |
| ★ `bones` | your previous clone's corpse (`08-story-hub-meta.md` §3) | loot it; fight its Hollow |
| `adventurer_camp` | dead adventurers (rivals) with a bit of gear and a note | loot; read |
| `idyll`, `swamp` (exist) | | |
| `remnant` | the ruins of a Guild room: furniture, a lore note | lore |
| `chasm_catwalk`, `lake_walk` | narrow paths | fights on the edge |
| `paralysis_trap` | a plate and vents, hidden or revealed | avoid, or lure monsters in |
| `statue_alive` | a statue that wakes when you pass | |
| `sentinels` | crystal sentinels (invulnerable, buff monsters near them) | fight elsewhere; negation kills them |
| `festival` | goblins feasting: drunk (slow, `confused`), lots of food and a keg (oil barrel) | sneak past, crash the party, or blow up the keg |

## 9. Floor modifiers (MadCrawl) — task C7

From depth 2, one floor in three has one modifier, drawn from the `modifiers` bag, announced
with a `BigWord` and a line in the log on arrival.

| Id | Log line | Effect |
|---|---|---|
| `sniffles` | "The dungeon has the sniffles." | everyone sneezes now and then (noise 8 m): stealth is harder, but you hear where monsters are |
| `death_veil` | "The barrier between life and death thins." | no natural healing; light radius -25%; Hollows +1 |
| `stingy` | "This floor seems stingy..." | half the loot, but each item is +1 and known |
| `battle` | "The sense of battle lingers..." | 2-3 goblin squads with classes (warrior, scout, berserker, pyromaniac, bomber, archer) are fighting each other and the beasts |
| `silence` | "It is very quiet." | no sound: you cannot hear monsters, they cannot hear you |
| `dark` | "This place is forsaken by light." | light radius halved; torches burn 2x longer |
| `forsaken` | "The forsaking begins..." | after 4 minutes on the floor, a monster arrives every 40 s from the stairs: keep moving |
| `wisps` | "Lights move in the dark." | 3-6 will-o-wisps (they set fires) |
| `monkeys` | "Something giggles." | 5-10 monkeys (thieves) |
| `gods_watching` | "The gods are watching..." | 2-4 statues: angel statues bless (a good status 60 s) if you pray at them; cursed statues curse (a bad status) if you damage near them |
| `dead_present` | "It feels like the dead are present." | graves (some rise as skeletons) and webs |
| `flooded` | "Water drips everywhere." | every room's floor has shallow water puddles: fire is weak, lightning strong |
| `festival` | "Drums and laughter echo." | two festival rooms |

## 10. Acceptance tests — extend `tools/test_gen.gd`

For depths 1..8, 500 seeds each (`-- 500`), print:

- invalid floors and retries (as now);
- every key holder's key (or lever) is reachable from the start **without** passing its own
  vault (flood-fill with the vault's vestibule blocked);
- every `needs` item (levitation for the challenge) is placed and reachable;
- no machine blocks the route from start to stairs;
- a floor below a chasm has walkable cells under every chasm cell;
- patrols exist on every floor from depth 2 and each loop is reachable;
- determinism: same seed twice, identical cells, machines and placements;
- the slowest floor build in ms (must stay under 1,500 ms on desktop, the web loading screen
  covers it).

Output format: `GENTEST depth=3 floors=500 invalid=0 machines=1840 keys_ok=500 ...`.
