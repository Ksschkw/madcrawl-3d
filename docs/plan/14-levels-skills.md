# 14. XP, levels and the skill tree ("the Knight's Memory")

Skills to invoke first: `godot-prompter:ability-system`, `godot-prompter:godot-ui`,
`godot-prompter:tween-animation`, `godot-prompter:save-load`.

Owner's answer (2026-12-07): "there should be a level system and XP. Nice skills to choose
for a good skill tree, that can be levelled up." This replaces the earlier "no XP" rule in
`docs/design.md`. Items still matter as much as before (enchanting, runics, charms); the tree
is a second axis of build identity.

**Fiction:** every clone carries fragments of the Knight's skill. Killing, exploring and
solving bring them back. XP is "Recall", levels are "Memories", the tree is the Knight's
Memory. XP and levels belong to the **clone**: they reset on death (roguelike rule). Meta
unlocks can add new nodes to the tree (§6), which is what persists.

## 1. XP sources (`game/xp.gd`, listening to `Bus`)

| Source | XP |
|---|---|
| Kill | threat points of the monster (`11-balance.md` §3) x 8 |
| Named nemesis kill | +80 (captain +150, warchief/boss as boss) |
| Mini-boss / act boss | 200 / 500 |
| Floor reached (first time this run) | 50 |
| Room discovered | 8 |
| Machine solved (`Bus.machine_solved`) | 60 |
| Item kind identified | 10 |
| Lore fragment found | 15 |
| Monster left **unaware** (you passed within 6 m of a monster that never reached awareness 0.6, counted once per monster) | 4 |
| Captive freed | 25 |

Stealth and exploration players level too (rooms, machines, unaware passes), not only killers.

## 2. Levels

`xp_to_next(L) = 60 + 40 * L` (level 1 to 2: 100; 9 to 10: 420). Cap level 20. Expected:
level 4-5 after act I, 8-9 after act II, 12-14 at the final boss.

Each level: **+2 max health** and **1 skill point**. That is the only flat growth. Levelling
up: the `level_up` mood (a gold flash and a comic-beat frame, `13-art-direction.md` §6),
`BigWord` "MEMORY RETURNS", a chime, and the skill tree's sigil appears over the reticle
until the point is spent. Points can be spent any time: open the tree with **K** or from the
radial's Actions segment (a Spell menu: time slows, `02-ui-inventory-radial.md` §6.2).

## 3. The tree: 6 branches, 7 nodes each

Each node has 1-3 ranks (one point per rank). **Capstones** need 6 points spent in their
branch. **Actives** (marked ⚡) are bound to quick slots 1-4 like items (no new buttons); they
cost Breath and have a cooldown shown on the slot. Nodes read like effects and modifiers: the
implementation uses `StatusSet` mods, `Effects` lists and move-slot data
(`12-combat.md` §7), never special code paths.

### Steel (heavy melee)

| Node | Ranks | Per rank |
|---|---|---|
| Heavy Hand | 3 | heavy attacks +15% damage and poise |
| Iron Wind | 3 | sweeping heavies hit +1 target and spin 120° further; rank 3: they launch small creatures |
| Master Strike | 3 | riposte window +0.3 s, riposte damage +0.5x |
| Bulwark | 3 | guard blocks +8%, blocking costs 20% less Breath |
| Momentum | 3 | each hit in a combo +5% damage, stacking to 3, +3 stacks per rank |
| ⚡ Ground Breaker | 3 | slam: knockdown radius 3/4/5 m, 20 s cooldown, 30 Breath; on a cracked floor it opens a chasm |
| **Capstone: Unbroken** | 1 | while above 50% Breath you cannot be staggered or knocked down |

### Shadow (finesse, stealth, theft)

| Node | Ranks | Per rank |
|---|---|---|
| Soft Step | 3 | footstep noise -25% |
| Assassin | 3 | backstab multiplier +1 |
| Pickpocket | 3 | E behind an unaware creature steals an item; rank 2 works on named; rank 3 on dazed or downed enemies too |
| ⚡ Vanish | 3 | `darkened` and `invisible` for 3/4/5 s, 40 s cooldown |
| Shadow Dance | 3 | a perfect dodge makes you invisible 1 s per rank |
| Light Fingers | 3 | lockpicking 40% faster; rank 3: monkeys never steal from you |
| **Capstone: Death From Nowhere** | 1 | a kill while unseen resets Vanish and refills Breath |

### Ember (fire)

| Node | Ranks | Per rank |
|---|---|---|
| Kindling | 3 | fires you start burn 30% longer |
| Heat Skin | 3 | fire damage to you -20%; rank 3: burning never damages you (it still counts as burning for synergies) |
| ⚡ Flame Blast | 3 | cone of fire 4 m (MadCrawl's flameblast), cooldown 15/12/9 s, 25 Breath |
| Pyre | 3 | burning enemies take +10% damage from everything |
| Smoke Eyes | 2 | rank 1: you see through smoke; rank 2: burning makes thick smoke you can hide in |
| Firewalker | 1 | on burning cells: speed x1.3 (the hot feet charm's effect, stacks with it) |
| **Capstone: Phoenix Spark** | 1 | once per floor, a killing blow while you burn leaves you at 1 health and explodes around you (power 6) |

### Galvanics (wands, lightning, steam-magic)

| Node | Ranks | Per rank |
|---|---|---|
| Capacitor | 3 | +1 max charge on every wand at ranks 1 and 3; rank 2: +10% wand power |
| Quick Recharge | 3 | wands recharge 15% faster |
| Arc Conduit | 3 | shocks reach +2 m through water and jump to 1 more nearby creature |
| ⚡ Overload | 3 | your next zap within 5 s has power x2 (x2.4, x2.8), 30 s cooldown |
| Tinkerer | 3 | bad wand affixes trigger 50% less; rank 3: never; affixes known on sight |
| Wand Savant | 1 | wands are identified when picked up |
| **Capstone: Storm Engine** | 1 | while you stand in water, 30% of zaps cost no charge, and lightning never hurts you |

### Alchemy (potions, gas, throwing)

| Node | Ranks | Per rank |
|---|---|---|
| Steady Arm | 3 | throw range +20%; rank 3: thrown weapons and darts +30% damage |
| Brewer's Nose | 3 | rank 1: potions show good or bad on pickup; rank 2: "either X or Y"; rank 3: a potion carried 60 s identifies itself |
| Iron Lungs | 3 | gas effects on you -30%; rank 3: immune |
| Coatsmith | 3 | coats last +5 hits; rank 3: coating takes no potion if you have 2 of it (it uses one dose for 10) |
| Potent Mix | 3 | splash radius +25%, durations +15% |
| Distiller | 1 | new item use: combine 2 identical potions into 1 of power 2 (x1.6 effect) |
| **Capstone: Chain Reaction** | 1 | a shattering potion shatters the potions lying within 3 m and its cloud is 50% bigger |

### Kinship (allies, beasts, captives)

| Node | Ranks | Per rank |
|---|---|---|
| Leader | 3 | allies +15% health and damage; rank 3: +1 ally limit |
| Beast Tongue | 3 | rank 1: rats and jackals ignore you unless hit; rank 2: E on a beast below 30% health tames it; rank 3: tamed beasts gain +10% per your level |
| ⚡ Rally | 3 | allies within 10 m healed 20/30/40% and `strong` 8 s, 40 s cooldown |
| Shared Pain | 3 | 15% of damage to you is shared among allies (mutuality) per rank |
| Gratitude | 3 | freed captives start with +20 loyalty |
| Whistle | 1 | allies come to you instantly when you shout (radial: Shout) |
| **Capstone: Banner of the Lucid** | 1 | allies near you never flee and are immune to `afraid` and `discordant` |

## 4. How the tree fits the rest

- **Builds:** each branch supports one or two archetypes of `08-story-hub-meta.md` §9 and its
  late-game scaler. Hybrid builds (Ember + Alchemy: fire bombs; Shadow + Kinship: a thief with
  monkeys) are the fun ones; nothing stops a player spreading points.
- **Shrine boons stay** (`03-items.md` §14): boons are run modifiers found in the world; the
  tree is chosen. Shrines now appear on every other floor (not every floor), since the tree
  gives a choice every level.
- **Respec:** at a shrine, "Forget" refunds all points for 40 gold x level, once per floor.
- **Hollows** (`07-nemesis.md` §4) get the actives of the clone they were (a Hollow from a
  Flame Blast clone uses Flame Blast).

## 5. UI: the constellation spell (`ui/skill_tree.gd`)

Following the sphere reference (`docs/references/ui_02_spell_sphere_menu.png`): **K** conjures a
large Spell circle (`02-ui-inventory-radial.md` §6.1) holding a slowly turning sphere of stars.
Each branch is a constellation in one direction (six around the sphere); nodes are stars, lines
connect them. Drag with the mouse to turn the sphere (tweened inertia), click a star to see its
card (name, rank, what the next rank does), click "Learn" (or double-click) to spend a point.
Learned stars burn torch-gold; available ones pulse warm white; locked ones are faint. A
capstone lights its whole constellation's lines when learned. Unspent points show as loose
motes orbiting the sphere.

Build it as 3D inside the spell (not a 2D drawing): stars are small emissive quads on a sphere
of radius 0.45 m, lines are thin stretched quads, the sphere's rotation is tweened in unscaled
time. Hover and click use a ray from the camera through the mouse, tested against each star's
position (distance to ray under 0.03 m).

## 6. Meta: unlocking nodes

In a new profile, 4 nodes per branch are open (the first four listed). The rest are
**forgotten memories**: shown as dark stars with a "?" and unlocked at the Archivist for
Sunshards (3 each; capstones 6) or by specific fragments (each capstone also unlocks when you
find its branch's matching lore fragment). This is the "new build enablers" meta of
`08-story-hub-meta.md` §7.

## 7. Data and tasks

`game/data/skills.gd`: `{id, branch, ranks, cost, needs (capstone: points in branch), active:
{cooldown, breath, effects}, passive: {mods, flags, move_mods}, unlock: {sunshards, fragment}}`.
`StatusSet` gets a permanent status per learned passive so the existing `mod()` reads work.

| # | Task | Done when |
|---|---|---|
| H1 | XP sources and levels | `--xptest`: scripted kills, rooms and machines give the right totals; level 5 reached at the right XP |
| H2 | Skill data, passives through `StatusSet`, actives on quick slots | `tools/test_data.gd` validates skills; each active fires from a quick slot in `--combattest` |
| H3 | Constellation spell UI | `--hudshot` renders it; points spend; respec refunds |
| H4 | Meta unlocks of nodes | locked stars unlock from the Archivist and persist in `Profile` |

H1-H3 go in milestone M2 after B9; H4 in M4 with the hub.
