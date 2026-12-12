# 12. Combat: deep, fun, easy, few buttons

Skills to invoke first: `godot-prompter:player-controller`, `godot-prompter:state-machine`,
`godot-prompter:animation-system` (tweens on placeholder parts), `godot-prompter:camera-system`
(shake, nudges), `godot-prompter:hud-system`.

References the owner named: **Kingdom Come: Deliverance 2** (the master strike: a well-timed
block turns into a free hit; armour and weapon matter), **Cyberpunk 2077** (where you hit
matters, enemies react to every hit, finishers), **Avowed** (each hand does something; heavy
and light; big physical reactions; enemies stagger, fall and fly). What we take: **moveset
variety from context, not from buttons; enemies that visibly react to every hit; encounters
built from enemies with different jobs.**

What exists now (keep it, build on it): `player.gd` `_attack()` with a 3-swing combo and a
heavy finisher, `_kick()`, `_dodge()` with a perfect-dodge bonus (`_perfect`), Z lock-on, aim
magnet, hitstop; `creature.gd` windup tells (`windup_time`), a punish window after swinging
(`recover_time`), `stagger_at`, `MAX_ATTACKERS := 2` with circling.

## 1. Buttons (the whole list)

| Input | Does |
|---|---|
| **Left click** tap | Light attack. Repeated taps chain the weapon's light combo |
| **Left click** hold 0.35 s, release | Heavy attack (the weapon's special move) |
| **Right click** | Off-hand action. Depends on what the left hand holds (§3) |
| **Ctrl** or **C** | Dodge (as now) |
| **Q** | Kick (moved from right click; the shout moves into the radial menu) |
| Z or middle click | Lock on (as now) |

Keys 1-4 (quick slots) hold items **or active skills** from the skill tree
(`14-levels-skills.md`), so skills add no new buttons.

That is all. Everything else in combat comes from **context**: how you are moving, where you
aim, what state the enemy is in, what you hold in the other hand. The game teaches each
context move once with the coach (`game/coach.gd`) the first time it becomes possible.

## 2. Context moves (the moveset comes from what you are doing)

Every weapon defines the same move slots. The player never chooses a slot; the situation does.

| Slot | Happens when | Feel |
|---|---|---|
| `light_1`, `light_2`, `light_3` | tap, tap, tap within 0.5 s of the last swing ending | alternating directions (right-to-left, left-to-right, then a thrust or overhead) |
| `heavy` | hold and release | slow, big poise damage, the weapon's identity |
| `run` | light attack while sprinting | a charging hit that carries you forward 1.5 m |
| `dodge` | light attack within 0.3 s after a dodge ends | a fast counter in the dodge direction |
| `jump` | light attack in the air | a downward chop; on landing hits everything within 1.5 m |
| `riposte` | light attack within 1.2 s after a **parry** or **perfect dodge** | the master strike: cannot miss, x2.5 damage, always staggers |
| `finisher` | light attack on an enemy that is **down** (§5) | an execution: x3 damage, short camera nudge, enemies nearby check morale |
| `backstab` | light attack on an enemy that is asleep or has not noticed you, from behind | x3 (x5 with a dagger: Brogue's assassination) |

Movement while attacking changes the arc: strafing left or right turns the light swing into a
wide horizontal sweep (cone 0.1, 70% damage, hits up to 3); walking backward turns it into a
quick jab that keeps distance (reach +0.4 m, 60% damage, 50% faster). This doubles the
moveset of every weapon for free and needs no new button.

### Where you hit

The crosshair's height on the target picks the zone. The crosshair shows a small tick at the
zone it will hit when a target is in reach (head, body or legs, drawn as three tiny bars).

| Zone | How | Effect |
|---|---|---|
| Head | crosshair above 75% of the creature's height | x1.4 damage, +50% poise damage; at 0 poise: **dazed** (§5) instead of stagger |
| Body | middle | normal |
| Legs | below 30% of its height | x0.8 damage; 3 leg hits in 4 s: **limping** (speed x0.6 for 6 s); a heavy to the legs **trips** it (knockdown) |

Creature heights come from `head_height`. Flying, tiny (rats) and huge (ogres' heads are out of
reach unless they are down or kneeling) creatures follow the same rule, which makes the
ogre's kneel-after-slam (§7) an opening to go for the head.

## 3. The off hand (right click)

Avowed's idea: what each hand holds decides what it does. The left hand slot (`off_hand`,
already in `player.gd`) holds one of these. Swap through the radial menu
(`02-ui-inventory-radial.md` §6) or by picking something up.

| Off hand | Right click hold | Right click tap at the right time | Notes |
|---|---|---|---|
| Nothing / torch | **Guard**: blocks 60% of a frontal blow (torch: 45%) | **Parry** (window 0.22 s before the blow lands): no damage, attacker staggers, riposte window | The torch guard also sets a parried attacker alight 25% of the time. Your light stays with you |
| Shield (new item) | Guard blocks 85% from the front | Parry window 0.28 s | Heavy: a shield bash (poise 40). Cannot carry a torch, so you need another light (a lantern on the belt with a smaller radius, or light potions) |
| Wand | Aim with the reticle; release to zap | | Costs a charge (03 §5). Replaces quick-slotting a wand |
| Throwable stack (darts, flasks, javelins) | Aim arc shown; release to throw | | Each throw takes one from the stack |
| A chicken, mug, any held thing | Throw it (as `_throw()` does now) | | Keep the current funny behaviour |

Guarding drains Breath (§4) per blow blocked instead of health. Blocks and parries only work
against blows from the front 120°. Some blows cannot be blocked (§6, red tells): dodge those.

## 4. Breath (the one resource bar)

A thin ring around the crosshair, not a separate bar. Full: hidden. It shows only while it is
below full.

| Action | Breath |
|---|---|
| Light attack | -8 |
| Heavy attack | -22 |
| Dodge | -20 |
| Blocking a blow | -(damage blocked x 3) |
| Sprinting | -10 per second |
| Regenerates | +35 per second after 0.6 s without spending |
| Max | 100 (charms and boons change it) |

At 0 Breath: guard breaks (you stagger 0.5 s), attacks are 40% slower, dodges are short hops.
The ring flashes and the screen edge darkens. This is the whole depth tax: it stops mashing
without asking the player to manage anything outside the crosshair.

## 5. Enemy reactions (the most important part of this file)

Every hit must produce a visible reaction. A hit that produces none feels broken.

### Poise

Each creature gets `poise_max` (data, `06-monsters-ai.md`) and `poise`. Each move has
`poise_dmg`. Poise regenerates at 30% of max per second after 1.5 s without being hit.

On every hit, pick the reaction by the hit's poise damage and what is left of poise:

| Reaction | When | What the player sees (placeholder version) | Lasts |
|---|---|---|---|
| **Flinch** | any hit that does not empty poise | body jerks back 6° along the hit direction, white hit flash on all parts (`Look` material emission 1.0 to 0 in 0.12 s), squash 0.9/1.1 for 0.1 s, pupils shrink | 0.15 s; interrupts nothing except an attack still in its first 30% of windup |
| **Stagger** | poise reaches 0 | stumbles 0.8 m back along the hit, arms up, eyes become X for the duration, "oof" bark | 0.7 s; interrupts any attack; poise refills to 100% after |
| **Dazed** | poise reaches 0 from a head hit | spins slowly in place, tweeted stars (3 small yellow cones orbiting the head) | 1.6 s; takes x1.3 damage |
| **Knockdown** | poise reaches 0 from a heavy, a leg heavy, a kick with poise already below 40%, an explosion, or being knocked into a wall at speed above 6 m/s | falls over (rotate the parts 90° about the hit-side axis over 0.2 s), lies, then gets up (0.4 s) | 1.8 s down; open to the **finisher** (crosshair shows a skull) |
| **Launch** | knockback impulse above 9 m/s (maul heavy, kick on a small creature, explosion) | `launch()` already exists: it flies, tumbles, and hits walls and others (damage to both, 2 per 4 m/s) | until it lands |
| **Disarm** | a parry riposte, a whip heavy, or a head hit on a creature that holds a weapon, 25% chance | the held item flies off as a `Pickup` (as `drop()` does for people). The creature then fights with fists (damage x0.5), runs to pick it up, or flees if it is a coward | until it rearms |
| **Armour break** | every 25% of its max health lost, an armoured creature loses one armour piece | the piece (a `Look` part tagged `armour`) pops off with a small impulse and lies on the floor; armour value drops by a share | rest of the fight |
| **Surrender** | a coward (goblins, people) below 20% health with no ally within 8 m, 40% chance per hit | drops weapon, kneels, hands up, begs in babble | until you act: walk away (it remembers: nemesis, `07-nemesis.md`), hit it (dies; witnesses dislike it), or press E "spare" (it flees and may come back as an ally or a grudge) |

Direction: hits from behind (more than 120° from the creature's facing) do x1.5 damage and x2
poise damage. Reactions always play in the direction of the hit.

### Knock-on reactions (this is where it gets emergent)

Reactions push bodies around, and the world reacts to the bodies (all through `04-world-sim.md`):

- Knocked or launched into **fire**: it catches. Into **water**: it is wet (no burning, conducts
  shocks). Into a **chasm**: it falls to the next floor (and is waiting there, hurt). Into
  **gas** while burning: boom.
- Knocked into **another creature**: both take impact damage and the other flinches; a heavy
  creature knocked into a small one knocks it down.
- Knocked into a **breakable** (barrel, crate, pillar): it breaks. Oil barrels spill.
- A **staggered** creature drops a lit torch 30% of the time (the torch lights grass).
- A creature that **sees its leader killed by a finisher** checks morale: cowards flee, the
  brave rage (berserk status, 6 s). Captains' deaths start power struggles (`07-nemesis.md`).

### Feel numbers

| Event | Hitstop | Camera shake | Sound | Other |
|---|---|---|---|---|
| Light hit | 0.04 s | 0.12 | `punch`, pitch by weapon | damage number |
| Heavy hit | 0.09 s | 0.3 | `slam` | short FOV punch +3° over 0.1 s |
| Parry | 0.12 s | 0.2 | metal `clang` (new sfx) | sparks (Look cones, 0.2 s), time scale 0.35 for 0.25 s |
| Riposte / finisher | 0.14 s | 0.35 | `slam` + crowd-free "hup" bark | camera nudges 4° toward the target over 0.15 s |
| Knockdown | 0.06 s | 0.2 | `land`, low pitch | dust puff (motes) |
| Blocked by you | 0.05 s | 0.15 | dull thud | Breath ring flashes |
| Hit taken | 0 | 0.25 | voice "oof" | red edge (exists: `hurt_flash`) |

Hitstop goes through `main.gd` `hitstop()`, which must call the `Clock` autoload
(`02-ui-inventory-radial.md` §6.2) instead of setting `Engine.time_scale` itself; the parry
slow-motion is `Clock.want(&"parry", 0.35)` then `Clock.clear(&"parry", 0.15)`. Never stack
hitstop over 0.15 s. Each of these moments also triggers a mood (`13-art-direction.md` §6):
parry, riposte and finisher flash the `comic_beat` mood.

## 6. Enemy tells (readable, colour-coded)

Every enemy attack has a windup (exists). Add a glint at the start of each windup, on the
weapon or the mouth, as a small emissive quad facing the camera:

| Glint | Means | Answer |
|---|---|---|
| White | normal | block, parry, or dodge |
| Yellow, with a short rising "ting" | parry-able with a bonus (the riposte deals x3, not x2.5) | parry |
| **Red**, with a low "whum" | unblockable (grabs, slams, charges, breath attacks) | dodge, or interrupt it with a heavy/kick before the glint ends |

At most one red attack per enemy kind. Red is never used on depth 1.

## 7. Weapon movesets (data in `game/data/weapons.gd`, numbers in `11-balance.md`)

Each move is a dictionary: `{dmg_mult, poise_dmg, reach, cone, windup, active, recover,
breath, knock, props: []}`. `props` are tags read by the attack code: `sweep` (all in cone),
`pierce` (first two in a line), `launch`, `trip`, `disarm`, `pull`, `unblockable`, `lunge`
(dash forward, never misses), `ground` (hits on landing in a radius).

| Weapon | Light chain | Heavy (identity) | Run | Utility (world) |
|---|---|---|---|---|
| Club | 2 swings | overhead bonk: poise 45, `launch` small creatures | shoulder barge | knocks things into hazards |
| Dagger | 3 fast stabs (cd 0.26) | **backstep stab**: hop back 1 m then lunge 2 m, x2 | slide stab | x5 backstab; picks cage locks (E on a cage, 3 s) |
| Sword | slash, slash, thrust | **spinning cut**: `sweep` 360°, poise 30 | running slash | cuts webs and ropes in one hit |
| Rapier | 2 quick thrusts | **lunge**: dash 3 m, `lunge`, x3, cannot miss | lunge | parry window +0.08 s while held |
| Axe | 2 wide chops (`sweep`) | **cleave**: overhead, poise 50, `disarm` | spinning chop | chops doors, barricades and plants in one hit |
| Spear | thrust, thrust, sweep | **impale**: `pierce`, pins the first target to a wall if within 1 m of one (stuck 1.5 s) | brace charge | reach 4 m; hits through doorways; heavy stops a charging enemy dead |
| Mace | 2 heavy swings (cd 0.8) | **ground slam**: `ground` radius 2.5 m, knocks down | flying swing | smashes statues, cracked walls and ice |
| War hammer / maul | 1 swing (cd 1.05) | **home run**: `launch` everything, poise 90 | none (too heavy to swing running) | as mace, and breaks pillars (exists) |
| Whip | 1 crack at 5 m | **lash**: `pull` the target to you, or yank a held item, a lever or an item from 5 m | crack | pulls levers and items across chasms |
| Flail | 2 swings | **windmill**: hold to spin, hits all around while you walk, Breath -15/s | spinning walk | ignores shields (`unblockable` vs shields) |
| Fists (no weapon) | jab, jab, hook | **grab and throw**: picks up a small creature and throws it (like a chicken) | tackle | the "no weapon" build is real: punches stagger fast |

Strength below the weapon's requirement (`03-items.md` §11) slows every move by 8% per point
and cuts poise damage by 10% per point. The weapon card shows it.

## 8. Enemy variety (jobs, not reskins)

Every monster in `06-monsters-ai.md` has one **job**. Encounters mix jobs. Each job has a
counter the player can learn, and each counter uses a different part of the moveset.

| Job | Example monsters | Problem it poses | What beats it |
|---|---|---|---|
| Swarmer | rats, jackals, spectral blades | many weak bodies, surround you | sweeps, strafe sweeps, corridors, fire |
| Brute | ogre, troll | huge red-tell hits, high poise | dodge then punish the long recovery; legs to trip; kneel after slam = head |
| Shield | goblin shieldbearer | blocks from the front (85%) | kick (breaks guard, poise 40), flail, flank, heavy, fire |
| Reach | goblin spearman, centaur | keeps you at the tip of its weapon | close in after its thrust, dodge-attack, rapier lunge |
| Shooter | goblin archer, spitter, turret | hurts from far, kites | cover, throwables, parry spit back (a parried projectile flies back), charge |
| Skirmisher | stalker, imp, wraith | dodges your swings, counters | parry its counter, lock-on, nets/webs, slow |
| Caster | goblin conjurer, ogre shaman | summons or buffs | rush it, throw something, discord |
| Support | goblin mystic, totem, sentinel | shields or hastes the others | kill or break it first; negation |
| Bomber | bloat, explosive bloat | dies into a hazard | kill at range, or use it on others (kick it into a pack) |
| Ambusher | mimic, bog monster, eel | appears where you did not look | awareness, telepathy, test chests with a thrown item |
| Grappler | bog monster, kraken, spider web | holds you | mash light attack to break free (each press -0.25 s), allies, fire on webs |
| Juggernaut | golem, mutated "juggernaut" elites | no stagger, big health | terrain: chasms, fire, water, being anywhere else |
| Splitter | pink jelly | more enemies the more you hit it | one big hit, fire, corridors |
| Thief | monkey | takes an item and runs | throwables, nets, follow it to its den (where stolen loot lies) |
| Swarm | rat tide, bat cloud, leech bed, vat-spawn | a flowing mass, not bodies to swing at | fire, water, doors, lures (`16-bestiary.md` §3) |
| Builder | goblin engineer, repair drone | makes the fight worse over time (barricades, ballistas, repairs) | kill it first; it flees, so throw or chase |
| Devourer | ghoul, ooze, rats | grows stronger by eating corpses, taking their abilities | burn corpses, kill it before it eats |
| Colossus | Tunnel Wyrm, Behemoth, Iron Walker | the size of a room | terrain, boarding, avoidance (`16-bestiary.md` §4) |
| Rival | expedition parties | the player's own toolkit | the player's own toolkit |

### Encounter recipes

`main.gd` `_encounter()` today places packs by room kind. Replace the pack lists with
**encounter cards** drawn from a shuffle bag per floor (`01-architecture.md` §8). A card is
`{anchor: job, support: [jobs], fodder: job, count: [min, max], min_depth}`. Examples:

| Card | Makes |
|---|---|
| Shield wall | 2 shields in front, 2 shooters behind |
| Ogre and friends | 1 brute asleep, 3 swarmers awake around it |
| Conjurer's guard | 1 caster at the back, 3 fodder in front |
| Ambush hall | 2 ambushers among real chests, 1 skirmisher |
| Bomb run | 2 bombers drifting toward the player, 2 reach enemies behind them |
| Captain's squad | 1 named captain (nemesis), 1 support with its standard, 3 mixed |

Rules: never the same card twice in a row on one floor (the shuffle bag handles it); at most
one brute card per floor before depth 4; every floor from depth 2 has at least one card whose
anchor is a job the player has **not** met yet this run, until all jobs are met.

### How enemies fight together (squad behaviour, cheap)

- `MAX_ATTACKERS := 2` stays. The others **do a job** instead of circling: shooters find a
  spot with line of sight 6 to 10 m away; supports stay behind the anchor; swarmers flank to
  the player's sides or back; spearmen hold a doorway.
- Enemies use the world: goblins throw oil flasks at a player holding a torch near grass,
  kick barrels down slopes, close doors behind them when fleeing, light grass when the player
  is in it and they are not.
- Enemies react to their friends: a swarmer pack loses heart when half its members die
  (morale check); a brute roars and enrages when its pack dies (berserk 8 s).

## 9. Making it easy (assists, on by default)

- Aim magnet and lock-on stay. Swings snap to the target in the crosshair cone (exists).
- Parry and perfect-dodge windows are generous (0.22 s, and dodge i-frames 0.3 s).
- The first time each tell colour appears, time slows to 0.3 for 0.5 s and a one-line hint
  names it ("RED: dodge it").
- Damage numbers and reaction words float up ("STAGGER", "DOWN", "DISARMED") in the comic
  font, one at a time, so the player learns the system by watching it.
- Options (pause menu): parry window +50%, slow-motion on red tells always, hold-to-attack
  repeats light attacks.

## 10. Tasks

| # | Task | Done when |
|---|---|---|
| F1 | Move data: `game/data/weapons.gd` with the slots of §2 and §7; `_attack()` reads the slot, not hard-coded combo maths | `tools/test_data.gd` passes; every weapon has all slots |
| F2 | Context slot selection (run, dodge, jump, strafe, back, riposte, finisher, backstab) | `--combattest` prints each slot firing once from scripted inputs |
| F3 | Off hand: guard, parry, torch guard, shield, wand aim, throw stack | a scripted goblin swing is parried; riposte fires within 1.2 s |
| F4 | Breath ring | the ring shows, drains and refills by the table; 0 Breath breaks guard |
| F5 | Poise and the reaction table on `Creature`; glints and their colours | `--combattest` logs flinch, stagger, dazed, knockdown, launch, disarm, armour break and surrender each at least once |
| F6 | Knock-on reactions into fire, water, chasm, creatures, breakables | test spawns each case and checks the resulting status or fall |
| F7 | Encounter cards and squad jobs | `tools/test_encounters.gd`: 200 floors, no card twice in a row, job coverage rule holds |
| F8 | Assists and options | options save in `Profile` and apply |

Add these to milestone M2 in `README.md` after B5 (they replace the old ad-hoc combat code
step by step; keep the game playable after each).
