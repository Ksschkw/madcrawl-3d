# Build plan: from prototype to the full game

Written 2026-12-07 for a model that will implement it. Read this file first, then only the
file for the task you are on. Every task has a file, a list of steps and a test. Do the
tasks in the order of the table below.

The game: a first-person, real-time roguelike in Godot 4.7 (GL Compatibility, web export).
Brogue's rules (machines, terrain that reacts, items you learn by using them), MadCrawl's
effects (potions that boil, puddles that turn into gas, charms that work from the bag), a
nemesis system for goblins and clones, and a clone story told in short pieces.

## Read in this order

| File | What it covers |
|---|---|
| `01-architecture.md` | The core every other system plugs into: definitions as data, **effects**, **statuses**, the **rules table**, the event bus, shuffle bags, run and profile saves |
| `02-ui-inventory-radial.md` | Real inventory, the **radial menu as a diegetic spell circle that slows time**, the **projected magic health bar**, item cards, every screen, the theme. UI is final quality, never placeholder |
| `03-items.md` | Every item with numbers, **two or more uses**, item text, identification, **enchanting, runics, wand affixes**, charms, boons |
| `04-world-sim.md` | Cells and substances: fire, several gases, puddles, water, ice, electricity, **chasms**, webs, plants, runes, doors, traps |
| `05-floors-and-machines.md` | **Levels** (8 floors in 3 acts), generator changes, **puzzle rooms** (vestibule, key holder, reward), flavor rooms, floor modifiers |
| `06-monsters-ai.md` | Monster roster, **patrols**, perception, abilities, mutations, allies and captives |
| `07-nemesis.md` | Named goblins and Hollows: traits, ranks, learned counters, looting, hunters, power struggles |
| `08-story-hub-meta.md` | The clone story, the hub, bones, Hollows, 90 lore fragments, meta-progression, the resource exchange, **late-game build variety** |
| `09-auto-explore.md` | **Auto explore** and travel |
| `10-assets-meshy.md` | Placeholder rules now; the Meshy pipeline later (modular humans in armour, goblins with faces and scars) |
| `11-balance.md` | Every number in one place: health, damage, spawn budgets, drop rates, prices |
| `12-combat.md` | **Combat**: context movesets, the off hand, Breath, poise and **enemy reactions**, tells, enemy jobs and encounter cards. Few buttons, deep play (refs: KCD2, Cyberpunk 2077, Avowed) |
| `13-art-direction.md` | **Art style**: steampunk fantasy, painted and inked, headgear on everyone, **faces with eyes only** (an expression rig); **moods** that change the shader (low health, berserk, darkness coming...). References in `docs/references/` |
| `14-levels-skills.md` | **XP, levels and the skill tree** ("the Knight's Memory"): 6 branches, levelable skills, actives on the quick slots, a constellation spell UI |
| `15-bosses.md` | **Bosses**: War-Boiler or Great Cube (floor 3), **the Lich** or the Drowned Horror (floor 6), mini-bosses on every floor, the First Hollow and the Sun-Engine (floor 8), and more danger everywhere |
| `16-bestiary.md` | **The real bestiary**: 12 factions with territory and wars, ~120 kinds in families, swarms of hundreds as sim fields, room-sized colossi, Guild constructs, rival adventurer parties, enemies that use items, a dungeon that changes while you are in it |
| `QUESTIONS.md` | Assumptions, the owner's answers, and the implementer's questions |

## Rules for the implementer

1. **Before writing Godot code for a system, invoke the matching `godot-prompter:*` skill**
   (the table at the top of each file names it). Report the pattern you chose and the
   alternative you rejected in one line in your progress note.
2. **Do not redesign.** If something is ambiguous, pick the simplest reading, write it in
   `docs/plan/QUESTIONS.md` (one line: file, question, what you chose) and carry on.
3. **Data, not code, for content.** A new potion, monster trait or room is a new entry in a
   data table plus, at most, one new effect verb. If you are writing a `match id:` with item
   names in it, stop: the item should be described by effects in its definition (see
   `01-architecture.md`).
4. **Placeholders stay simple.** Monsters, props and items are built from `Look.part` boxes,
   balls, cones and cylinders as they are now. Do not spend time on models. 3 to 8 parts each.
5. **UI is never placeholder.** Every screen follows `02-ui-inventory-radial.md`: the theme,
   fonts, spacing, animation and states. No raw `ColorRect` plus `Label` stacks for new UI.
6. **Web performance is a hard limit.** 45 fps at 1080p on integrated graphics, under 50 MB
   download. Grid rules run at 5 Hz in `GridSim`, never per frame. No new per-frame loops over
   the whole map. At most 4 dynamic lights from the sim plus the torch.
7. **Seeded everything.** All generation uses `Run.sub_seed(purpose, n)`. Never call
   `randi()` or `randf()` without an RNG you seeded. Loot and reward picks use shuffle bags
   (`01-architecture.md` §8), not plain random.
8. **Every item and every machine has at least two uses.** `tools/test_data.gd` (task A6)
   fails the build if an item definition lists fewer than two `uses`.
9. **Test after every task.** Each task ends with a command to run. Paste its output line
   into your progress note. If it fails, fix it before the next task.
10. Keep `docs/design.md` and `docs/decisions/` in step when a decision changes.

Godot binary: `C:/Users/hmmm/Godot_v4.7-stable_win64_console.exe` (written `godot` below).
Run a test script: `godot --headless --path . --script res://tools/<name>.gd`.
Run the game with a flag: `godot --path . -- --<flag>` (see `game/main.gd` `_build_floor`).

## The deadline, and the order that respects it

OpenGame Jam #1 closes **18 Dec 2026, 11:59 pm PT** (see `docs/design.md`). The order below
keeps a complete, winnable game at the end of every milestone, so whatever is done by the
deadline can ship. Milestones M1 to M4 are the jam build. M5 to M7 come after.

### M1: the core that everything uses (do first, about 2 days)

| # | Task | File, section |
|---|---|---|
| A1 | `Defs` registry and data folder; move `Items` tables into it | 01 §2 |
| A2 | Effects interpreter (`Effects.apply`) with the first 15 verbs | 01 §3 |
| A3 | Statuses on creatures and the player (`StatusSet`) | 01 §4 |
| A4 | Event bus autoload `Bus` | 01 §6 |
| A5 | Shuffle bags (`Bag`) and the per-run loot bags | 01 §8 |
| A6 | `tools/test_data.gd`: every definition is valid and has two uses | 01 §9 |
| A7 | Profile save (`Profile` autoload) split from `Run` | 01 §7 |

### M2: inventory, radial, items, enchanting, combat (about 4 days)

| # | Task | File, section |
|---|---|---|
| B1 | UI theme, fonts, shared widgets | 02 §1-2 |
| B2 | Inventory model (`Bag` of `ItemStack`), strength and slots | 02 §3 |
| B3 | Inventory screen and item card | 02 §4-5 |
| B4 | `Clock` (tweened slow time) and the radial as a diegetic spell circle | 02 §6 |
| B5 | Projected vitals bar, quick slots and the new HUD | 02 §7 |
| B6 | Potions, scrolls, wands, throwables, food, keys from `03-items.md` | 03 §3-8 |
| B7 | Identification per run | 03 §9 |
| B8 | Enchanting, runics, wand affixes, strength requirements | 03 §10-12 |
| B9 | Charms and shrine boons | 03 §13-14 |
| F1-F8 | Combat: movesets, off hand, Breath, poise and reactions, knock-ons, encounter cards, assists | 12 §10 |
| G4 | Mood shader and director (the spell menus use `spell_open`) | 13 §6 |
| H1-H3 | XP and levels, skill data with passives and actives, the constellation spell | 14 §7 |

### M3: the world reacts, and floors have puzzles (about 3 days)

| # | Task | File, section |
|---|---|---|
| C1 | Gas types, puddles, steam and smoke in `GridSim` | 04 §2-4 |
| C2 | Ice, electricity, webs, plants, runes | 04 §5-9 |
| C3 | Chasms and falling between floors | 04 §10 |
| C4 | Doors, secret doors, levers, plates, traps | 04 §11-12 |
| C5 | 8 floors in 3 acts; new room kinds | 05 §1-3 |
| C6 | Machine framework and the first 12 machines | 05 §4-6 |
| C7 | Floor modifiers | 05 §8 |

### M4: monsters, patrols, nemesis, story, hub (about 3 days; the jam build ends here)

| # | Task | File, section |
|---|---|---|
| D1 | Perception and patrol states | 06 §2-3 |
| D2 | Abilities as data; roster for acts 1 and 2 | 06 §4-5 |
| D3 | Allies and captives | 06 §7 |
| D4 | Nemesis core: named goblins, 10 traits, 3 ranks, looting, flee and return | 07 §1-6 |
| D5 | Hunters, drums, "who's after me" panel | 07 §7-8 |
| D6 | Death screen, bones, Hollows from past clones | 08 §3-4 |
| D7 | Hub with three NPCs and death-aware talk | 08 §5 |
| D8 | Lore fragments (first 40) and the archive | 08 §6 |
| D9 | Auto explore and travel | 09 |
| G1-G3, G5 | Act palettes, steampunk dressing, hats and eyes-only faces with expressions, fire punch-up | 13 §7 |
| H4 | Skill nodes unlocked at the Archivist | 14 §6 |
| J1, J2, J4 | Boss framework, the act I bosses, mini-bosses per floor | 15 §7 |
| J3 | Act II bosses: the Lich (with her phylactery machine) and the Drowned Horror; retire the Ogre King | 15 §3 |
| K1-K5 | Factions and wars, full goblin and ogre families, the rat tide swarm, the first constructs, enemies using items | 16 §8 |
| D10 | Balance pass with the bot and the numbers in `11-balance.md` | 11 |

### M5 to M7: after the jam

| # | Task | File, section |
|---|---|---|
| E1 | Remaining machines (all of 05 §6) | 05 |
| E2 | Act 3 roster, mutations, legendary allies | 06 §5-6 |
| E3 | Power struggles, rivalries, goblins worshipping Hollows | 07 §9-10 |
| E4 | All 90 lore fragments, meta unlocks, the Decay ladder | 08 §6-8 |
| E5 | Meshy models through the slots in `10-assets-meshy.md` | 10 |
| J5 | The final boss: the First Hollow and the Sun-Engine | 15 §5 |
| K6-K10 | Living dungeon, the act II-III families, rival expeditions, colossi, strange things | 16 §8 |

## Owner's answers (2026-12-07; details in `QUESTIONS.md`)

- **Levels:** both. 8 floors in 3 acts, **and** XP, levels and a skill tree (`14-levels-skills.md`).
- **Faces:** eyes only, for everyone; expressions come from the eyes (`13-art-direction.md` §4).
- **Health:** a bar that looks like a projected magic display (`02-ui-inventory-radial.md` §7.1).
- **Menus:** slow time, never pause (Esc's system menu is the only pause).
- **Bosses:** much better and more dangerous, a Lich among them; the Ogre King is retired
  (`15-bosses.md`).
- **Rings and staffs removed**, the **clone story** and **kick on Q** were accepted.
