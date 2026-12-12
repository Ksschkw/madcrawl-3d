# 04. The world that reacts: cells, substances and their rules

Skills to invoke first: `godot-prompter:procedural-generation`, `godot-prompter:particles-vfx`
(MultiMesh puffs, not GPU particles, for web), `godot-prompter:godot-optimization`,
`godot-prompter:shader-basics` (gas, ice, void).

Today `sim/grid_sim.gd` runs fire and one gas (methane) on the hidden 1 m grid at 5 Hz.
`DungeonMap.T` has `WALL, FLOOR, DOOR, GRASS, WATER, HAY, ASH, RUBBLE`. This file grows that
into the full set, keeping three performance rules:

1. **Rules run at 5 Hz in `GridSim._tick()`**, never per frame.
2. **Only active cells are stepped.** Keep a dirty rectangle (min/max x and y of cells with
   gas, fire or a timed surface) and step only inside it plus 1 cell. A quiet floor costs
   nothing.
3. **Everything drawn by the sim is a MultiMesh** (as flames and puffs are now), with a cap.

## 1. Layers

Each cell has four layers. Each is a packed array of size `w * h` in `GridSim` (or
`DungeonMap` for terrain).

| Layer | Array | Values |
|---|---|---|
| Terrain | `map.cells` (exists) | `T` enum, extended below |
| Surface | `surface: PackedByteArray`, `surface_t: PackedFloat32Array` (seconds left), `surface_item: Dictionary` (cell -> potion id for potion puddles) | `S` enum: NONE, WATER, OIL, BLOOD, POTION, LICHEN, WEB, RUNE_TELEPORT, RUNE_SANCTUARY, RUNE_ALARM, GLYPH, EMBERS |
| Gas | `gas_kind: PackedByteArray`, `gas: PackedFloat32Array` (0..1) | `G` enum: NONE, METHANE, CAUSTIC, CONFUSION, PARALYSIS, STEAM, SMOKE, DARKNESS, HEALING_MIST, MIST (any other potion: `gas_item[cell]`) |
| Fire | `fire: PackedByteArray` (exists) | ticks left |

Extended terrain enum (append; never reorder existing values, saves and tests depend on
them):

```gdscript
enum T { WALL, FLOOR, DOOR, GRASS, WATER, HAY, ASH, RUBBLE,
         DEEP_WATER, ICE, CHASM, CHASM_EDGE, BRIDGE, LAVA, MUD,
         CRYSTAL, DOOR_LOCKED, PORTCULLIS, SECRET_DOOR, BARRICADE, STATUE, PLATE, LEVER, ALTAR, CAGE }
```

`walkable()` adds: ICE, CHASM_EDGE, BRIDGE, MUD, PLATE, ALTAR (and CHASM, DEEP_WATER, LAVA are
"walkable but dangerous": creatures path around them; the player can step in). `AStarGrid2D`
weights: MUD 3, DEEP_WATER 4, FIRE cells 6, gas cells 2 (for monsters that mind them).

One cell holds one gas kind. When a second kind arrives, the larger volume wins and the
smaller is lost (Brogue's rule). This keeps one array and makes "push gas out with steam" a
tactic.

## 2. Gas kinds (`game/data/substances.gd`, `GAS` table)

| Kind | Colour | Per tick to creatures inside (volume > 0.15) | Spreads | Decays per tick | Flammable | Blocks sight |
|---|---|---|---|---|---|---|
| METHANE | pale green | nothing | 0.25 | 0.002 (seeds refill) | **explodes** | no |
| CAUSTIC | yellow-green | `caustic` (poison 0.4/tick) | 0.25 | 0.01 | no | no |
| CONFUSION | pink | `confused` 2 s | 0.3 | 0.02 | no | no |
| PARALYSIS | lilac | `paralysed` 1 s (refreshes) | 0.3 | 0.025 | no | no |
| STEAM | white | 0.5 fire damage, `wet` | 0.35 | 0.05 | no | yes |
| SMOKE | grey | nothing; invisible creatures show as outlines | 0.3 | 0.03 | no | yes |
| DARKNESS | black-violet | lights within go out; creatures inside are `darkened` | 0.2 | 0.015 | no | yes |
| HEALING_MIST | red-pink | heal 0.6 | 0.3 | 0.03 | no | no |
| MIST (any potion) | the potion's colour | the potion's DRINK statuses at 30% duration, once per second | 0.3 | 0.03 | if the potion is incineration or methane: yes | no |

Diffusion (keep the current shape in `_gas_step`): `out[i] = (gas[i] * (1 - s) + avg * s) *
(1 - decay)`, where `s` is the spread. Doors and walls block. Wind: none.

Gas rendering: the existing `_puffs` MultiMesh; set per-instance custom data to the kind's
colour. Cap 400 puffs; when over, draw only cells within 25 m of the player.

## 3. Surfaces and puddles

| Surface | Made by | Does | Ends |
|---|---|---|---|
| WATER (puddle) | water potion, watersprout, melting ice, douse | `wet` to whoever stands; conducts shock | 30 s, or fire (to steam) |
| OIL | oil flask, smashed oil barrel (exists as `oilbarrel`) | slippery (player accel x0.3, creatures 20% stumble), burns 30 s when lit | 120 s, or burnt (to EMBERS) |
| BLOOD | heavy hits (cosmetic), bloodwort | nothing (look only); bloodhounds follow it | 60 s |
| POTION | a thrown potion (splash 2 m) | the potion's DRINK statuses on whoever stands in it, once per second at 50% duration | 10 s; **fire turns it into MIST gas** of that potion; cold freezes it to ICE carrying the potion |
| LICHEN | creeping death | touching it: `poisoned` 1 stack; spreads 1 cell every 8 s to FLOOR/GRASS (cap 60 cells per floor) | burnt |
| WEB | spiders, webbing wand | `stuck` (3 struggles; a cut weapon frees in 1) | burnt (fire passes along webs fast), cut |
| RUNE_TELEPORT | teleport potion thrown on empty floor, charm | whoever steps on it teleports to a random spot (once, then fades) | once |
| RUNE_SANCTUARY | scroll of sanctity | monsters cannot enter | 30 s |
| RUNE_ALARM | goblin trappers (nemesis trait) | makes noise 30 m when stepped on | once |
| GLYPH | machines (guardian puzzles) | guardians teleport between glyphs | never |
| EMBERS | burnt oil, burnt hay | ignites whoever stands on it 20% per second | 8 s |

Rendering: one MultiMesh of flat quads lying on the floor (`QuadMesh` rotated, y = floor
height + 0.02), coloured per kind, with a simple splat texture (generate 4 blob shapes with
`Image` noise at startup; no files). Cap 800.

## 4. Fire (extend what exists)

Keep `ignite()`, `douse()`, the spread table and fuel. Add:

- Fuel for new things: OIL 30 ticks, WEB 3 (spreads to webs with chance 0.9), LICHEN 10,
  BRIDGE 40 (then the bridge cell becomes CHASM: **bridges burn**), BARRICADE 25 (then FLOOR).
- Burning cells make SMOKE (volume 0.15 per tick) when the fuel is GRASS, HAY, LICHEN, WEB.
- Fire on a WATER surface or terrain: STEAM 0.5, fire out.
- Fire on a POTION surface: replace the surface with MIST of that potion, volume 0.8.
- Fire next to a dropped potion `Pickup` for 3 s: it boils (`03-items.md` §6).
- Creatures standing in fire: `burning`, unless `wet` (wet is removed instead).

## 5. Ice

`T.ICE`: walkable, slippery (as OIL), blunt hits on a `frozen` creature shatter it. Made by
freezing water (frost potion, freezing wand, frostflower). **Melts** back to WATER after 90 s,
or at once when fire touches it (makes STEAM 0.3). Creatures in water when it freezes:
`frozen` 4 s. DEEP_WATER that freezes is walkable ice (a bridge across a lake).

Rendering: a MultiMesh of pale blue, slightly glossy quads at water height, one per ice
cell (cap 600). The water shader stays under it.

## 6. Electricity

`Effects._v_shock` does damage to its target, then calls `GridSim.conduct(cell, amount)`:
breadth-first through 4-neighbours that are WATER, DEEP_WATER, WATER or POTION surface,
up to 6 m from the start. Every creature standing on a conducting cell takes the amount
(x2 if `wet`, x1.5 in metal armour). Draw a bolt between random points of each conducting
cell for 0.3 s (reuse a thin stretched `Look.box`, emissive blue; cap 30 bolts). Electric
crystals (machines) light when any shock reaches their cell.

## 7. Deep water and swimming

`T.DEEP_WATER` (the middle of pools, made in `DungeonMap._features`: cells of a pool farther
than 2 m from its edge). In deep water:

- speed x0.5, cannot attack with two-handed weapons (weight 2);
- **the torch goes out** and is dropped (it floats to the nearest shore cell as a `Pickup`);
- every 4 s, 30% chance one unequipped item floats away (to the nearest shore within 10 m;
  Brogue's rule, softened: you can go and get it);
- `burning` ends, `wet` refreshes;
- eels and krakens live here (`06-monsters-ai.md`).

## 8. Plants (`world/plant.gd`)

A plant is a small `Node3D` on a cell with a `kind` and a definition in `substances.gd`
(`PLANTS`). Built from `Look.part` (stem cylinder + 1-3 balls/cones). Planted by seeds,
vegetation scrolls, floor dressing. Growth: 0 to 1 over 20 s (haste: instant).

| Plant | Touch / trigger | Two uses |
|---|---|---|
| Bloodwort | 3 pods; walk into a pod: heal 6, pod gone | heal now, or lure a hurt ally there |
| Flamesprout | anything touching it: fire radius 1.5 | trap for chasers; fire starter |
| Fadeleaf | thicket radius 1.5: inside is `invisible` | hide, or ambush |
| Watersprout | spring: WATER surface radius 2, refreshed every 10 s | firebreak; puddle for lightning |
| Poisonleaf | brushing it: `poisoned` | wall-off; coat source (E on it with darts: coat 5) |
| Frostflower | freezes WATER within 3 m every 10 s | ice bridges; slow pursuers |
| Glowcap | light radius 4 | lamp; food |
| Grass (terrain) | burns, hides creatures lying in it (sleeping monsters in tall grass are hidden) | fuel; stealth |

## 9. Runes

See the surface table. Teleport runes are made by teleport effects thrown at empty floor;
sanctuary by the scroll; alarm by goblin trappers; glyphs by machines. Draw as a flat ring
decal with a glowing emissive line, slowly rotating.

## 10. Chasms — task C3

A **chasm** is a hole to the floor below. Falling is not death: it is a fast, risky way down.
Things that fall arrive on the next floor at the same x, z.

### Generated chasms (in `DungeonMap`)

- New room kinds use them (`05-floors-and-machines.md`): `chasm` (a cavern with a hole in the
  middle and a catwalk ring), `catwalk` (a narrow bridge over a long chasm), collapsing-floor
  machines.
- Carve: set `floor_f` to -40 m for chasm columns so `CaveMesher` builds real walls going
  down; mark cells `T.CHASM`; cells next to a chasm become `T.CHASM_EDGE` (walkable).
- Under the map, add one large horizontal `MeshInstance3D` plane at y = -12 with an unshaded
  shader that fades from fog colour to black with depth. This is the "void" you see below.
- A floor may have at most one chasm room; the **next** floor's generator receives the chasm
  footprint (`Run.chasm_above: Array[Vector2i]`) and keeps those cells open floor (a "landing
  zone" room kind `under_chasm` with rubble) so things that fall have somewhere to land.

### Dynamic chasms (descent potion, pit bloat, collapsing floor, explosions on cracked floor)

Rebuilding the cave mesh at runtime is too slow for web. Instead:

1. Mark the cells `T.CHASM` in the map (pathing updates: `astar.set_point_solid`).
2. Play a crack: 3 stages of a dark decal growing over 0.3 s (MadCrawl's `drawCrack`), then
   rubble bursts (`Smash.burst`) and a **void decal**: a flat disc slightly above the floor,
   black centre fading to transparent edge, rendered with `depth_draw_never` and a high
   render priority so the floor reads as gone.
3. Disable floor support logically: anything over a CHASM cell that is not `levitating`
   falls (§ falling below). Physics collision of the cave floor stays; falling is scripted.

### Falling (`world/fall.gd`)

- **Player**: when the player's cell is CHASM (or CHASM via a dynamic hole) and not levitating:
  freeze input, slide the camera down 3 m over 0.4 s with a scream (`Babble.voice` "fall"),
  fade to black, `Run.take_from(player)`, `Run.arrival = {"how": &"fell", "pos": Vector2(x, z)}`,
  `Run.depth += 1`, reload the scene (as `descend()` does). On the new floor: place at the
  nearest walkable cell to `pos`, take 3 + depth damage (unless levitating or `slowed`), land
  with shake 0.6, dust, `BigWord` "FELL!".
- **Creatures and items**: when they fall, remove them and append to `Run.fallen` a record
  `{kind, name_id (nemesis), hp, statuses, pos, items}`. When the next floor is built,
  `main._populate()` spawns them near `pos`, hurt by the same fall damage and `dazed` 3 s.
  A boss you drop is waiting for you, hurt. A nemesis that falls remembers it.
- Items thrown into a chasm do the same: they lie on the next floor at that spot.
- On the last floor, chasms lead nowhere: they do not exist there.

Kicking, knockback and beckoning near a CHASM_EDGE are the common way to use chasms in a
fight (`12-combat.md` §5 knock-ons).

## 11. Doors and walls — task C4

| Thing | Made | Opens | Two uses / notes |
|---|---|---|---|
| Wooden door (DOOR, exists) | generator | walk into, kick (exists in `dungeon_view.update_doors`), burn | closes behind you to stop gas; burns |
| Locked door (DOOR_LOCKED) | vault vestibules | the floor's vault key; tunneling; a bomb destroys it 50% | |
| Portcullis | lever and plate machines | its lever or plate; levitation does not press plates | blocks creatures, not gas or bolts |
| Secret door (SECRET_DOOR) | generator, machines | **search** (stand still 3 s within 6 m, or the radial's Search), awareness charm, magic mapping, an explosion within 2 m | looks like wall with a faint crack; kicking a secret door also finds it |
| Barricade | machines (fun with fire) | fire, axe (one hit), bomb | |
| Crystal wall | obstruction wand, shattering | timed; mace shatters | see-through |
| Statue (STATUE) | machines, dressing | shattering, tunneling, mace/maul (8 hits), bomb | some burst into monsters |
| Cracked wall (a WALL cell flagged `cracked` in `map.cracked: Dictionary`) | generator (secret rooms) | a bomb, explosion, maul heavy | looks like wall with an ink crack drawn on the cave mesh vertex colour |

Levers (`world/lever.gd`, like `VaultDoor`: `prompt()` and `interact()`), pressure plates
(`world/plate.gd`, triggers when a creature or a heavy item (weight 2, or a creature) is on
it, not while levitating), cages (`world/cage.gd`: a small key, a dagger pick (3 s), a lever,
or 3 blunt hits break it).

## 12. Traps — task C4

A trap is a PLATE hidden or shown, plus an effect list. Hidden traps are revealed by search,
the awareness charm, magic mapping, or by a creature triggering them in view.

| Trap | Effect | Two uses |
|---|---|---|
| Paralysis vent | PARALYSIS gas from 2 vents near the plate | lure monsters onto it |
| Fire vent | fire radius 2 | |
| Caustic vent | CAUSTIC gas | |
| Net drop | `stuck` the one on it | |
| Alarm | noise 40 m; every monster hunts the plate | a lure |
| Pit | dynamic chasm radius 1 | a shortcut down |
| Flood | the room fills with WATER over 10 s (Brogue flood room) | puts out fire; eels |
| Arrow turret | a wall turret wakes and fires (4 damage / 1.5 s) for 20 s | monsters walking past trigger it too |

## 13. The rules table (`sim/rules.gd`)

Every pair that can meet, in one place. Implement as `const PAIRS` (see
`01-architecture.md` §5) and route every sim interaction through `Rules.react`.

| A | B | Result |
|---|---|---|
| fire | METHANE gas | explosion (exists) |
| fire | WATER / DEEP_WATER / puddle | fire out; STEAM 0.5 |
| fire | ICE | ICE to WATER; STEAM 0.3 |
| fire | WEB | web gone; fire runs along connected webs |
| fire | OIL | burns 30 ticks, then EMBERS |
| fire | POTION puddle | MIST gas of that potion |
| fire | potion item lying there 3 s | boils into MIST |
| fire | LICHEN | burns away |
| fire | BRIDGE | burns, then CHASM |
| fire | BARRICADE, DOOR | burns, then FLOOR |
| fire | creature `wet` | `wet` removed instead of burning |
| fire | creature | `burning` |
| fire | scroll item lying there | BURN effect of that scroll (`03-items.md` §7) |
| cold | WATER / DEEP_WATER / puddle | ICE (puddle: ICE carrying the potion) |
| cold | any gas | condenses: becomes a puddle of the same substance (MadCrawl) |
| cold | creature in water | `frozen` |
| cold | fire | out |
| shock | water, puddles | conducts (§6) |
| shock | metal armour | x1.5 |
| shock | electric crystal | lights |
| shock | `wet` creature | x2 |
| explosion | cracked wall, secret door, statue | opens or breaks |
| explosion | creatures | knock and damage (exists) |
| explosion | potions lying within radius | they shatter (THROW effect where they lie) |
| explosion | chasm edge cells | 30% each becomes CHASM |
| water (puddle or splash) | `burning` | cured; `wet` |
| water | LICHEN | nothing (lichen likes it) |
| STEAM | invisible creature | outline shows |
| SMOKE | invisible creature | outline shows |
| DARKNESS | lights, torch | dimmed to 20% inside |
| light (potion, charm) | phantom | visible |
| levitating | PLATE | not pressed |
| levitating | CHASM, DEEP_WATER, LAVA, MUD, WEB | unaffected |
| levitating ends | over CHASM | falls |
| heavy item (weight 2) or creature | PLATE | pressed |
| creature | OIL, ICE | slips (stumble) |
| creature | WEB | `stuck` |
| creature | MUD | speed x0.5 |
| creature | LAVA | dies unless `fire_immune` or levitating |
| creature | RUNE_TELEPORT | teleport |
| grass | creature lying asleep | hidden until 4 m |
| HEALING_MIST / healing puddle | any creature | heals (enemies too) |
| `burning` creature | GRASS, HAY, OIL it walks over | ignites the cell (exists) |
| `burning` creature | potion in its pack | boils after 3 s (25% per second) |
| meat or food | rats, monkeys, beasts within 10 m | they go to eat it |
| corpse | Potion of Life thrown | rises as an ally |

**Test (C1, C2):** `tools/test_rules.gd` sets up each row on a small map and checks the
result. Print one line per row: `RULE fire+ICE ok`.

## 14. Performance budget for the sim

Measured with `?bench` (exists): the sim's `_tick` must stay under 2 ms on desktop and the
whole frame under 22 ms on the integrated-graphics web target. If the tick grows, shrink the
dirty rectangle first, then lower caps, never the tick rate below 4 Hz.
