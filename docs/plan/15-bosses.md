# 15. Bosses and the dangerous stuff

Skills to invoke first: `godot-prompter:state-machine`, `godot-prompter:ai-navigation`,
`godot-prompter:animation-system`, `godot-prompter:particles-vfx`.

Owner (2026-12-07): "The bosses should be way better. A lich. Way more dangerous stuff."
**The Ogre King is retired as a boss.** Its code (`monster.gd` `&"ogreking"`, `_shockwave`,
`_summon`, `boss_died`) is reused as building blocks below; delete the `ogreking` kind once
the act II boss exists.

## 1. Rules every boss follows

- **2-3 phases**, each adding a new threat; phase changes at health thresholds with a short
  scripted beat (time slows via `Clock`, the `comic_beat` mood, a roar, the arena changes).
- **The arena changes** during the fight: flooding, collapsing, burning, opening. Bosses are
  where the world sim (`04-world-sim.md`) is loudest.
- **Uses the systems, and can be beaten by them.** Every boss has at least 3 counters from
  different builds (fire, chasm, lightning, allies, stealth, parry). A boss with no answer
  for some build breaks `08-story-hub-meta.md` §9.
- **Readable:** every big attack has a tell from `12-combat.md` §6 (white, yellow, red).
  Boss red tells are longer (0.9-1.2 s) and louder.
- **Boss bar:** a projected rune bar across the top of the view (the Spell family, like the
  health bar, `02-ui-inventory-radial.md` §7.1) with the boss's name in Bangers and phase
  notches.
- **Variety:** each act-boss slot draws from a **boss bag of 2** (`01-architecture.md` §8),
  so the same act can end differently. The profile remembers which you have beaten; the bag
  prefers the one you have not.
- **Arena:** a hall room (`shape: hall`) with its role set to `boss`; stairs locked until the
  boss dies (exists: `boss_died()`); doors seal when the fight starts and open at its end.

## 2. Act I boss (floor 3), bag of 2

### The Warchief's War-Boiler

The act I warchief from the nemesis roster (`07-nemesis.md`) rides a goblin-built **steam
walker**: a riveted boiler on two stilt legs, a flamethrower nozzle, a battering ram, drummer
goblins on platforms at the arena edges. Placeholder: a big cylinder (boiler) with a glowing
grate, two long legs (thin cylinders), a cone nozzle, three glowing valve wheels on its back,
the warchief on top.

| Phase | Health | What it does | Tells |
|---|---|---|---|
| 1 Machine | 160 (armoured: x0.4 damage except on the 3 valves) | flamethrower sweep (fire cone 6 m, ignites hay); ram charge across the hall (red tell; if it hits a pillar it is stunned 3 s and its valves are open); oil spray (OIL puddles); drummers haste it while drumming | flame: white glint + hiss; charge: red, 1.2 s |
| 2 Boiler breach (valves broken or health below 40%) | | the boiler bursts: STEAM fills half the hall for 15 s, the warchief jumps down | |
| 3 The Warchief | 120 + scars | fights on foot with the gear it looted from your clones, its traits, and 2 named captains joining from the side doors | from its weapon's moveset |

Counters: lightning or water on the boiler (steam pressure drops: x2 damage to valves), bait
the charge into pillars (it smashes them: the existing pillars and `breakable.gd`), kill the
drummers first (archer or thrower), fire does nothing to the machine but burns the goblins,
chasm traps if the hall has an edge, steal its looted potions.

### The Great Cube (MadCrawl's large gelatinous cube)

A 3 m translucent cube (a box with the water shader's look, tinted green, items visible
inside it) that slides around the arena **engulfing** what it passes over: items, goblins,
barrels, you.

| Phase | Health | What it does |
|---|---|---|
| 1 Large | 200 | slides toward you; anything it overlaps is pulled inside (stuck, 2 acid damage per second, a random pack item corrodes -1 enchant every 3 s; mash attack to break out, 5 presses); it spits engulfed things out as projectiles every 6 s (parry-able: yellow) |
| 2 Split (below 50%, or hit by fire 3 times) | 2 cubes of 60 | faster, smaller, engulf only small things |
| 3 Split again | 4 cubes of 25 | fast, jumpy; when two touch, they merge back (and heal 20%) |

Counters: freeze it (it becomes brittle: x2 blunt damage, cannot move 4 s), fire shrinks it
(-5% max health per burn tick), a bomb inside it (throw a powder keg in: it swallows it and
bursts), allies as bait, fight in a corridor so the small cubes cannot merge. When the last
cube dies, **everything it swallowed this fight drops**: a loot piñata (items from the arena,
the goblins' gear, things you threw).

## 3. Act II boss (floor 6), bag of 2

### The Lich of the Drowned Archive (the owner's request)

The Guild's last master (`fr_guild_11`: the Engine refused to grow her, so she found another
way). She floats over a flooded archive hall: shallow WATER everywhere, four bookcase alcoves,
a reading dais. Placeholder: a tall robed cone with a tall gear-crown, a skull ball, two thin
hands, a floating book, pale violet eye glints (eyes only, `13-art-direction.md` §4), a
ring of slowly orbiting bone spears.

**The phylactery.** While her phylactery exists, she **re-forms 10 s after dying** at the dais,
at full health, and learns one more spell each time. The phylactery (a glowing reliquary item)
is hidden **elsewhere on floor 6** in a key-holder machine of its own (`05-floors-and-machines.md`
§6: any key holder, with the phylactery in place of the key). A cold hum (3D sound) points to
it from anywhere on the floor; a lore note in the arena names the room kind. Smashing it
(E, or any hit) breaks the bond: her max health drops 30% and she cannot re-form. A player can
skip it and kill her three times instead (she is weaker each time she re-forms, -20% health,
but nastier).

| Phase | Health | Spells (cooldowns staggered) | Tells |
|---|---|---|---|
| 1 Lecture | 260 | **Bone Volley**: 5 bone spears (3 damage each), parry-able (yellow): parried spears fly back at her; **Raise**: raises up to 3 corpses on the floor as skeletons, and, if any of your past clones' bones are on this floor, their Hollows; **Frost Nova**: freezes all WATER in the hall: anyone standing in it is `frozen` 3 s (jump, levitate, or stand on the dais steps) | Nova: red, 1.2 s, the water frosts at the edges first |
| 2 Revision (below 60%) | | adds **Negation Wave** (strips your statuses, your wands cannot be zapped for 8 s; red); **Swap**: teleports to swap places with one of her minions; **Curse of the Wrong Bottle**: marks you: the next potion you drink becomes a random malevolent one (shown as a violet sigil on your health bar) | |
| 3 Final Exam (below 25%) | | reads a Scroll of Shattering: the alcove walls turn to crystal and the arena opens into the archive stacks; **Soul Siphon**: channels a beam that pulls you toward her (beckoning, every 6 s) and heals her by the damage it does; break the channel with any stagger (kick, heavy, lightning, a thrown item) | Siphon: red, the beam starts thin |

Counters: break the phylactery first (the real puzzle of the floor); lightning into the water
fries her skeletons in one shot; negation stops her re-forming for 20 s (time a negation wand or
scroll right at her death); fire burns the books (the arena catches, the smoke hides you from her
volleys); levitation beats Frost Nova; allies take the skeletons; stealth: she loses you in smoke
and darkness. Drop: a great wand of the player's most-used kind, a Potion of Life, her crown
(a charm: Charm of the Lich: kills raise a skeleton ally for 20 s).

### The Drowned Horror (tentacle horror and kraken)

A flooded hall with DEEP_WATER in the middle where the Horror lives; six tentacles rise from
the water and the edges; two levers on the walls flood or drain the hall.

| Phase | Health | What it does |
|---|---|---|
| 1 Tentacles | 6 tentacles x 30 | each tentacle slams (red) or grabs (red; grabbed: dragged toward the deep water; in deep water your torch goes out and pack items float away, `04-world-sim.md` §7); the body stays under the water |
| 2 The Body (after 4 tentacles are cut, or lightning hits the deep water) | 300 | the Horror surfaces: ink cloud (DARKNESS gas, whole hall), bite (huge red), summons 3 eels; it submerges every 20 s to heal 10% unless the hall is drained |
| 3 Drained (pull both levers) | | the water drains: the Horror flops, stranded, takes x1.5 damage, but every eel is now on land and furious, and the drained floor is MUD |

Counters: lightning in the water (it convulses: stunned 3 s, surfaces), freeze the deep water
(it cannot submerge), drain the hall, fire in the drained mud (methane seeps out of the bog
floor: one explosion stuns it), levitation keeps you out of grabs, cutting weapons sever
tentacles twice as fast.

## 4. Mini-bosses: one on every floor from floor 2

Owner: "way more dangerous stuff". Every floor from 2 has one **mini-boss** drawn from a bag
for its act, guarding the vault key or a reward room (the `boss_key` key holder,
`05-floors-and-machines.md` §6). Mini-bosses use the boss bar in a smaller form.

| Act | Mini-boss | What makes it dangerous | Counters |
|---|---|---|---|
| I | **Goblin War-Band** (a captain with 2 named grunts, a shaman and a totem) | a coordinated squad with traits | kill the totem, the standard, power struggles |
| I | **Battle Statue** (MadCrawl) | a stone guardian that wakes in its gallery and never staggers; its glyph floor teleports it | shatter scrolls, maces, lure it off its glyphs |
| I | **Monkey King** | a big monkey that steals your weapon first, then everything; its den holds the loot of many runs | nets, food, chase |
| II | **Ogre Warband** (an ogre shaman, 2 ogres, a goblin drummer; reuses the old Ogre King's shockwave and summon) | lightning and shockwaves on water | separate them, water + lightning back at them |
| II | **Black Jelly** (Brogue) | splits on every hit into black jellies that poison | fire, one huge hit, corridors |
| II | **Vampire** | turns into a bat swarm when hurt, drains, charms your allies | light potions, fire, sanctity |
| II | **Juggernaut Beetle** (MadCrawl) | charges through walls (breaks pillars), no stagger | dodge into chasms or water it cannot cross |
| III | **Dragon** (in a furnace hall) | fire breath cones, flight between perches, sets the hall alight | fire immunity, ice, its perches collapse to the bomb |
| III | **Beholder** (MadCrawl) | one big eye and 6 eye stalks, each stalk a wand beam (firebolt, slow, teleport other, negation, polymorph, discord); parried beams reflect | the reflection runic, parries, cut stalks one by one, darkness (it cannot target what it cannot see) |
| III | **Vampire Lord** | as the vampire, plus mist form (immune until light hits it) | light, fire, negation |
| III | **Engine Golem** | 300 health, never staggers; weak only while it vents steam (every 15 s, 3 s window) | patience, steam-vent timing, chasms |

## 5. The final boss (floor 8): the First Hollow and the Sun-Engine

Rewrite of `08-story-hub-meta.md` §2. Arena: the Engine chamber, a ring of vats around a
brass core, lava channels under grates, steam vents, three valve stations on the walls.

| Phase | Health | What happens |
|---|---|---|
| 1 The First Hollow | 300 | a duel: it fights with your three most-used builds (one per phase, as before) and your most-used active skill; every 25% one vat cracks and releases a Hollow of one of your past clones |
| 2 The Engine wakes | the Engine: 3 valves x 80 | the First Hollow fuses into the core; brass crane-arms sweep the floor (red), lava grates open in a rotating pattern, steam vents cycle; you must break the 3 valves while the arms hunt you; the vats keep releasing Hollows every 30 s |
| 3 The Core | 250 | the core opens with the First Hollow inside, burning and berserk; **the arena collapses**: every 10 s a ring of floor cells falls into chasm from the outside in, until only the core platform is left |

Counters: fire-immune builds can stand on the lava grates; levitation ignores the collapse for
a while; lightning on the valves (they are copper: x2); allies tank the Hollows; stealth is weak
here by design (the Engine sees everything) but darkness still breaks the arms' targeting.
Win: the ending (`08-story-hub-meta.md` §1).

## 6. Dangerous stuff everywhere else

| Change | Value |
|---|---|
| Out-of-depth spawns (Brogue) | 5% of spawns come from up to 2 floors deeper |
| Elites (mutations, `06-monsters-ai.md` §6) | from floor 2 at 5%, act II 8%, act III 12% |
| Red tells | from floor 2 (none on floor 1) |
| Hunters | as `07-nemesis.md` §7 |
| Act III hazards | lava, collapsing floors and turret galleries are common, not rare |
| Ambushes | 1 in 4 floors from floor 3 has an ambush room: monsters hidden in grass, water or statues that all wake on one trigger |

## 7. Tasks

| # | Task | Done when |
|---|---|---|
| J1 | Boss framework: phases, arena changes, boss bar, boss bag, doors that seal | a test boss with 3 phases runs in `--bosstest` |
| J2 | Act I bosses: War-Boiler, Great Cube | both beatable by the bot with 3 different builds (`11-balance.md` §9) |
| J3 | Act II bosses: the Lich (with the phylactery machine), the Drowned Horror; retire the Ogre King | both beatable by 3 builds; the phylactery is always reachable (generator test) |
| J4 | Mini-boss bags per act | one mini-boss per floor from 2 in `tools/test_gen.gd` output |
| J5 | Final boss | the full fight runs; the arena collapse never strands the player without a path to the core |

J1, J2 and J4 (acts I-II) go in milestone M4; J3 is needed before the run can end on floor 6,
so it moves to the end of M4 and replaces the Ogre King. J5 belongs with act III (M5).
