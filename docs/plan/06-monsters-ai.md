# 06. Monsters, perception, patrols, allies

Skills to invoke first: `godot-prompter:ai-navigation`, `godot-prompter:state-machine`,
`godot-prompter:component-system`. Combat behaviour is in `12-combat.md` (jobs, tells,
reactions); this file is who they are, how they notice you and how they move.

Today: `creatures/creature.gd` has states `SLEEP, IDLE, WANDER, HUNT, FLEE, PANIC, FLYING,
STUNNED, DEAD, FOLLOW`, sight and hearing (`_spot_foe`, `hear`), grudges, A* paths on the
cell grid. `creatures/monster.gd` builds 8 kinds in a `match` with stats inline. Keep the
class structure; move stats and abilities into data.

## 1. Monsters as data — task D2

`game/data/monsters.gd`:

```gdscript
&"goblin": {
    "name": "Goblin", "faction": &"goblin", "job": &"fodder",
    "hp": 7.0, "speed": 2.9, "dmg": 1.8, "reach": 1.6, "poise": 10.0,
    "windup": 0.5, "recover": 0.75, "flee_below": 0.5, "sight": 12.0,
    "acts": [1, 2], "min_depth": 1,
    "abilities": [],                 # ids in abilities.gd
    "attacks": [&"stab", &"overhead"],   # moves with tells (12-combat.md §6)
    "resist": {},                    # damage kind -> multiplier, e.g. {&"fire": 0.5}
    "armour": [],                    # Look parts tagged armour (pop off on armour break)
    "nemesis": true,                 # can become a named individual (07-nemesis.md)
    "model": &"goblin",              # builder function in monster.gd
    "voice": ["kid", 1.35],
    "lore": "Small, green and certain the dungeon is theirs. They might be right.",
}
```

`Monster.setup_monster` reads this table and calls the builder named by `model` (the
existing `_goblin()`, `_rat()` ...). New monsters get a new 3-8 part builder in the same
style: body ball, head ball, eyes from `_eyes()`, a feature or two (horns: cones; shells:
squashed balls; tentacles: thin cylinders). **No time on looks.**

## 2. Perception and stealth — task D1

Each monster has `awareness` 0..1 of the player (and of each enemy creature, for
monster-vs-monster). It rises from what it senses and falls slowly when it senses nothing.

| Sense | Rule |
|---|---|
| Sight | in a 120° cone (sleeping: none), within `sight` m, line of sight (`main.line_of_sight`). Rate per second = 1.2 x light factor x stealth factor. Light factor: player holding a lit torch 1.0, in a lit room 0.8, in darkness 0.3, `darkened` 0.15, `invisible` 0 beyond 2 m. Stealth factor: crouch-walking (hold Shift? no: Shift is sprint; **walking slowly is automatic when not sprinting**) 1.0, sprinting 1.6, leather armour x0.8, stealth charm x(1 - 0.25 power) |
| Hearing | every `world.noise(at, loudness)` (exists) adds `0.6 x (1 - dist / loudness)`; footsteps make noise: walking 3 m, sprinting 8 m, + armour noise (`03-items.md` §4) |
| Smell (beasts only: rats, jackals, wolves) | they follow the player's trail of the last 20 cells if they ever reached awareness 0.5 |
| Allies' alarm | a monster that reaches 1.0 shouts: every friend within 12 m gets +0.5 |

Thresholds: 0.3 the monster turns to look and shows a "?" over its head (the existing
`_show_alert` marker; make it a small paper speech balloon with "?" in Bangers); 0.6 it
**investigates** (walks to the last thing it sensed); 1.0 it **hunts** ("!" balloon, bark).
Decays 0.1 per second without input. Sleeping monsters gain awareness from noise only, at
half rate; at 0.5 they wake.

Show the player how noticed they are: the "?" balloon fills from bottom to top as awareness
rises. That is the whole stealth UI. Backstabs (`12-combat.md` §2) need awareness < 0.6.

## 3. States, including patrols — task D1

Add `PATROL`, `INVESTIGATE`, `SEARCH` and `GUARD` to `Creature.S`. Keep the others.

| State | Does | Leaves to |
|---|---|---|
| SLEEP | nothing; snores (`say(&"sleep")`, exists) | awareness 0.5: IDLE then INVESTIGATE |
| IDLE / WANDER (exist) | wanders its home room | patrol assigned: PATROL |
| **PATROL** | walks its loop (`map.patrols`, `05-floors-and-machines.md` §3) at 70% speed; at each waypoint pauses 1.5-3 s and looks left and right (turns ±60°); patrols of 2-3 walk in file 1.5 m apart; the leader carries a lantern (a light that the player can see coming round corners); chats (babble) when two patrols cross | awareness 0.6: INVESTIGATE; 1.0: HUNT; sees a corpse or a broken door on its route: SEARCH and shouts |
| **INVESTIGATE** | walks to the last sensed spot, looks around 4 s | 1.0: HUNT; nothing: back to its patrol or home |
| HUNT (exists) | chases and fights (`12-combat.md`) | target lost out of sight 3 s: SEARCH |
| **SEARCH** | goes to the last seen spot, then checks 3 random cells within 8 m, 8 s total; grumbles | finds: HUNT; gives up: INVESTIGATE then patrol/home |
| **GUARD** | stands at a post (a machine's altar, a captain's tent, a doorway), turns every 4 s | as PATROL |
| FLEE (exists) | runs; cowards look for friends and bring them back (`07-nemesis.md` §5) | |
| PANIC (exists) | on fire: runs to water | |
| FOLLOW (exists) | allies | |

Who patrols: from depth 2, 1-2 groups per floor drawn from the act's patrol kinds (act I:
goblin patrol of 2-3 with a lantern; act II: an ogre and 2 goblins, or a wraith alone; act III:
Hollow sentries). Patrols are where nemesis **hunters** come from (`07-nemesis.md` §7).

**Wandering spawns (Brogue):** every 120-180 s, if the floor has fewer than its budget
(`11-balance.md`), one wandering group spawns out of the player's sight near the stairs and
WANDERs between rooms. This is why resting forever does not work.

**Test:** `--patroltest`: builds floor 3, prints each patrol's route length and checks that
after 60 s of simulated time each patrol has visited every waypoint.

## 4. Abilities as data — task D2

`game/data/abilities.gd`. An ability is `{trigger, cooldown, range, chance, tell, effects}`.
Triggers: `on_attack` (replaces the normal blow), `on_hit` (when it lands a hit), `on_hurt`
(when hit), `on_death`, `periodic` (every cooldown while hunting), `when_low` (below 30%),
`aura` (every tick to things within range). Effects are effect lists (`01-architecture.md`
§3), so abilities use the same verbs as items. Existing behaviours move here:

| Ability | Trigger | Effects | Used by |
|---|---|---|---|
| `spit` (exists as `_decide_spitter`) | on_attack, range 6.5 | projectile: caustic puddle 1 m + 2.5 damage | spitter |
| `shockwave` (exists) | on_attack, red tell | knock 10 + 6 damage in 4 m | ogres at act II, the Ogre Warband mini-boss |
| `summon_goblins` (exists as `_summon`) | when_low | summon 3 goblins | goblin captains, the War-Boiler |
| `burst_gas` (exists as `_release_gas`) | on_death | CAUSTIC 1.0 | bloat |
| `burst_pit` | on_death | chasm radius 1.5 | pit bloat |
| `burst_boom` | on_death | explode power 4 | explosive bloat |
| `split` | on_hurt | spawn a copy with the damage taken as its health (min 2) | pink jelly |
| `steal` | on_hit | take 1 item, then FLEE to its den | monkey, goblin thief |
| `web_shot` | periodic 6 s, range 8 | web radius 1 at target | spider |
| `poison_bite` | on_hit | poisoned 2 stacks | spider, centipede |
| `weaken` | on_hit | weakened | centipede |
| `corrode` | on_hit | your weapon -1 enchant (if not protected) | acid mound |
| `submerge` | periodic | hides in deep water; heals 10%/s; surfaces under you | eel, kraken |
| `grab` | on_attack, red tell | stuck 3 struggles, 2 damage/s | bog monster, kraken |
| `blink` | periodic 5 s | teleport next to target | dar blademaster, imp |
| `shield_ally` | periodic 6 s, range 10 | shielded on an ally | goblin mystic |
| `haste_allies` | aura 6 m | hasted on allies | goblin totem |
| `conjure_blades` | periodic 8 s | 3 spectral blades 10 s | goblin conjurer |
| `heal_ally` | periodic 8 s | heal ally 30% | dar priestess, unicorn |
| `firebolt` | on_attack, range 10 | the firebolt wand effect | goblin pyromaniac, flamedancer |
| `lightning` | on_attack, range 10 | lightning line 5 | ogre shaman |
| `fire_aura` | aura 1 m | ignite | flamedancer, salamander |
| `sets_fires` | periodic 4 s | ignite own cell | will-o-wisp |
| `drain` | on_hit | heal self by damage dealt | vampire bat, vampire |
| `erratic_flight` | movement | random sidesteps, flies over chasms and water | bats, wisps, furies |
| `invisible` | always | invisible (gas, smoke, light reveal it) | phantom |
| `regenerate` | aura | heal 1%/s | troll |
| `nausea_aura` | aura 2 m | nauseous | zombie |
| `burrow` | periodic | hides in a wall, bursts out near target | underworm |
| `phylactery` | on_death | revives at its phylactery (an item somewhere on the floor) unless the phylactery was broken | lich |
| `fire_breath` | on_attack, red tell, range 8 | cone of fire | dragon (act III mini-boss) |
| `buff_near` | aura 6 m | strong on monsters near it; it is invulnerable | sentinel |
| `move_when_you_move` | movement | moves only while the player moves | stone guardian |
| `throw_oil` | periodic 10 s, when the player holds a torch near grass or oil | throws an oil flask | goblin (smart) |
| `shoot` | on_attack, range 12 | arrow 3 damage; parry-able, can be blocked | goblin archer, centaur, turret |

## 5. The roster (numbers in `11-balance.md` §3)

**Superseded by `16-bestiary.md`** (factions, families, swarms, colossi, rivals). The table
below is the minimum set of individual kinds; build families from 16, and use this table only
for the abilities each kind needs.

Jobs are from `12-combat.md` §8. ★ = in the jam build (acts I and II).

| Monster | Act | Job | Abilities | Notes |
|---|---|---|---|---|
| ★ rat (exists) | I | swarmer | | eats dropped food |
| ★ kobold | I | fodder | | weak, comes in 3s |
| ★ jackal | I | swarmer | | fast, packs of 3-4, hard to outrun |
| ★ monkey | I | thief | steal | runs to a den with its stash |
| ★ goblin (exists) | I | fodder | throw_oil (smart ones) | nemesis-capable |
| ★ goblin shieldbearer | I | shield | | nemesis-capable |
| ★ goblin spearman | I | reach | | |
| ★ goblin archer | I | shooter | shoot | |
| ★ goblin conjurer | I | caster | conjure_blades | kill first |
| ★ goblin mystic | I | support | shield_ally | |
| ★ goblin totem | I | support | haste_allies | a pole with a skull; breakable |
| ★ spitter (exists) | I-II | shooter | spit | |
| ★ bloat (exists) | I-II | bomber | burst_gas | |
| ★ pit bloat | II | bomber | burst_pit | a free way down, for you or for things under it |
| ★ mimic (exists) | I-II | ambusher | | |
| ★ stalker (exists) | II | skirmisher | | |
| ★ ogre (exists) | I-II | brute | shockwave from act II | |
| ★ eel | II | ambusher | submerge | in DEEP_WATER only |
| ★ pink jelly | II | splitter | split | |
| ★ spider | II | grappler/shooter | web_shot, poison_bite | |
| ★ acid mound | II | brute (weak) | corrode | take your weapon off (fight with fists) |
| ★ centipede | II | fodder | weaken | slow |
| ★ bog monster | II | grappler | grab | hides in MUD |
| ★ ogre shaman | II | caster | lightning | with 2 ogres |
| ★ vampire bat | II | skirmisher | drain, erratic_flight | |
| ★ will-o-wisp | II | caster | sets_fires, erratic_flight | |
| ★ wraith | II | skirmisher | | flees when hurt, comes back |
| ★ zombie | II | brute | nausea_aura | big health, slow, burns well |
| ~~ogre king~~ | retired | | | its code is reused by the Ogre Warband and the War-Boiler (`15-bosses.md`) |
| ★ Bosses and mini-bosses | all | | | `15-bosses.md`: War-Boiler, Great Cube, the Lich, the Drowned Horror, mini-bosses per act, the First Hollow |
| ★ Hollow (past clone) | II-III | any (its build) | from its build (`07-nemesis.md` §4) | |
| troll | III | brute | regenerate | fire stops regeneration 5 s |
| underworm | III | ambusher | burrow | |
| sentinel | III | support | buff_near | invulnerable; negation destroys |
| stone guardian | machines | special | move_when_you_move | |
| golem | III | juggernaut | | huge health, no stagger |
| salamander | III | brute | fire_aura | lives in lava |
| flamedancer | III | caster | firebolt, fire_aura | |
| phantom | III | skirmisher | invisible | |
| imp | III | skirmisher | blink, steal | |
| fury | III | swarmer | erratic_flight | packs of 3 |
| skeleton | II-III | fodder | | raised by the Lich; holy and blunt x2 |
| vampire, vampire lord | II-III mini-boss | skirmisher | drain, bat form | `15-bosses.md` §4 |
| dragon, beholder, engine golem | III mini-bosses | | fire_breath; eye beams | `15-bosses.md` §4 |
| First Hollow | III boss | all | the abilities of the three most-used builds in `Profile.clones` | `15-bosses.md` §5 |

## 6. Mutations (elites) — task E2

From depth 4, 8% of non-boss monsters (12% in act III) get one mutation. Name prefix, an ink
outline in the mutation's colour (the existing `ink_outline` shader with a colour uniform),
and a line in the target box.

| Mutation | Effect | Colour |
|---|---|---|
| Explosive | explodes on death (power 4) | orange |
| Infested | 4 rats or spiders burst out on death | brown |
| Agile | speed x2, can blink every 6 s | cyan |
| Juggernaut | health x3, damage x2, speed and attack speed x0.5, no stagger | grey |
| Grappling | its hits `stuck` you | purple |
| Vampiric | heals by damage dealt | red |
| Toxic | hits poison 2 stacks | green |
| Reflective | bolts bounce off it | white |
| Skeletal (kBrogue) | immune to poison and bleeding, x2 blunt damage taken | bone |
| Telepathic (kBrogue) | always knows where you are | violet |

## 7. Allies and captives — task D3

**Captives** (Brogue's shackled monsters; here also the Lucid clones in stasis pods): a
captive is a `Monster` or `Person` in state `CAPTIVE` (add it), chained (a ring of small dark
cylinders around it) or inside a vat (glass cylinder). E: "Free" (2 s; a cage or vat needs a
small key, a dagger pick or 3 blunt hits). Freed, it becomes an ally (`team = &"player"`,
state FOLLOW).

**Loyalty** 0..100 (start 60; a spared former nemesis starts 40; a Lucid starts 80):

| Up | Down |
|---|---|
| you heal it (+15), feed it (+10, meat for beasts +25), give it an item (+10, E on it with an item) | you hit it (-20, even by a sweep), you leave it below 25% health in a fight (-10) |
| you kill its sworn enemy (nemesis rivalry, +25) | you kill a surrendering creature of its kind (-30) |
| | you flee a fight it is in (-5) |

At 0 it leaves (wanders off) or, if it is a goblin or a Hollow, turns on you. At 100 it gets
`strong` permanently. Allies **talk**: babble lines on events (`ui/babble.gd` topics: add
`ally_happy`, `ally_angry`, `ally_hungry`, `ally_scared`), using the opinion system to be
funny (design: "a freed ogre helps you, then eats the potion you threw").

**Commands** (radial menu, Actions): Follow (default), Wait here, Go get them (attack your
lock-on target). Max 3 allies at once (a fourth captive refuses: "you have enough friends").

Allies carry over between floors if within 8 m when you take the stairs (as Brogue).

**Test:** `--allytest`: frees a captive goblin, hits it twice, checks loyalty, feeds it,
checks it follows down the stairs.
