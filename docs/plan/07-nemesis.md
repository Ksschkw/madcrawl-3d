# 07. Nemesis: goblins and Hollows that remember you

Skills to invoke first: `godot-prompter:save-load`, `godot-prompter:state-machine`,
`godot-prompter:godot-ui` (the panel), `godot-prompter:event-bus`.

The idea (Shadow of Mordor's nemesis system, in a Brogue dungeon): some monsters are
**named individuals** stored in the profile. They have traits, ranks and grudges, they learn
counters to how you play, they take your things when they kill you, they run away, heal and
come back scarred. The same system runs the **Hollows** (failed clones of the Knight,
`08-story-hub-meta.md`), so goblins and clones can interact.

Start small (owner's instruction): **ship 10 traits and 3 ranks first** (task D4), grow the
pool later (task E3).

## 1. The record — task D4

`Profile.nemeses: Array[Dictionary]`. One record per named individual:

```json
{
  "id": 17, "species": "goblin", "name": "Grik", "epithet": "the Ankle-Biter",
  "rank": "grunt",                   // grunt, captain, warchief
  "alive": true, "state": "free",    // free, captive, ally, dead
  "traits": ["coward", "fireproof"], "known_traits": ["coward"],
  "scars": 1,                        // each scar: +20% health, a visible mark
  "items": [ {"id": "axe", "enchant": 2, "runic": "", "count": 1} ],
  "grudge": 40,                      // 0..100: how much it wants you
  "kills": 1,                        // clones it has killed
  "met": 3,                          // runs it has appeared in
  "home_depth": 2,
  "rival": 9, "bond": -1,            // other nemesis ids or -1
  "face_seed": 88123, "banner": "#c23b22",
  "history": ["Killed Clone #4 on floor 2 with your own axe.", "Fled from Clone #5."],
  "born_run": 3
}
```

Limits (owner: "limit named individuals to about 30-50"): at most **40 alive**. When over,
the lowest-grudge grunt that was not met in the last 3 runs retires (marked dead, "left for
the deep"). At the first ever run, seed the roster: 6 grunts, 2 captains, 1 warchief, all
goblins, with random traits.

## 2. Names and faces

Names: two syllables from a goblin list (`grik, snot, mubb, gob, nix, rat, skab, ugg, zib,
krag, bol, fen, gutt, mog, pib, drub`) joined, capitalised: "Snotmubb". Epithets come from
deeds (§5) or, at creation, from a trait ("the Coward", "Bleeder").

Face (eyes only, `13-art-direction.md` §4; placeholder, all from `face_seed`, built in
`monster.gd` `_goblin()` with parameters): head squash 0.85-1.15, eye size 0.06-0.1, eye
spacing 0.08-0.13, a resting expression (some goblins look permanently sly or angry), ear
length 0.3-0.5 and angle ±0.3, a notched or torn ear for some, skin hue ±0.08, a warpaint stripe
(thin box across the eyes) in the banner colour, scars (1-3 thin dark boxes on the head, one
per scar), rank gear: captain = a helmet (cone) and a standard on his back; warchief = a bone
crown (5 cones) and a cape (flat box) in the banner colour. A named goblin holds its looted
weapon (`Items.model_for`) so you recognise it by what it carries.

Meshy later (`10-assets-meshy.md`): goblin heads with face variants and scar layers on the
same parameters.

## 3. Ranks

| Rank | Count | Lives | Buffs | Promotion to it |
|---|---|---|---|---|
| Grunt | many | any goblin room of its home depth | health x1.5, one trait | a plain goblin that kills you; or seeded |
| Captain | 2-4 | barracks / warren with a squad of 3-5; carries a **standard** | health x2.5, 2-3 traits; squad within 10 m that sees the standard is `strong` | a grunt that kills you, or that escapes from you twice, or that wins a power struggle (§9) |
| Warchief | 1 | the act I boss throne (floor 3) | health x5 (boss), 3-4 traits, war drums (§7) | a captain that kills you, or succession when the warchief dies |

## 4. Hollows (the clone side)

A Hollow is a nemesis record with `species: "hollow"`, made when a clone dies (`08` §3). Its
traits come from **your build** in that run (`Profile.clones[n].build`): it wields your
weapon, wears your armour, carries 1-2 of your items, and fights with your top habit:

| Your top habit that run | The Hollow |
|---|---|
| fire | casts firebolt (your wand, or the `firebolt` ability), fire_aura |
| melee | your weapon, your heavy move, parries |
| ranged / throwing | throws darts and javelins |
| wands | zaps your wand (with its charges) |
| gas / potions | throws your malevolent potions |
| stealth | invisible until close, backstabs |
| allies | comes with 2 summoned rats |

The owner's line: "the dungeon is full of your earlier mistakes." Hollows appear from floor 4
(and on the floor where that clone died, as its bones, `08` §3). Killing a Hollow returns one
of its items and a memory fragment. A **negation** effect strips its stolen powers for 20 s.
Hollows can rise in rank like goblins ("Hollow Captain" commanding goblins, §10).

## 5. What they learn and take

### Habits (the game watches how you play)

`Profile.habits` counts across the last 3 runs (store per run, sum the last 3):
damage by kind (fire, melee, thrown, wand, shock, poison, explosion), backstab kills, stairs
escapes (taking stairs while a monster hunts you), potions drunk in fights, kills by allies,
kills by falling, kills by gas. Update from `Bus` signals (`creature_died`, `item_used`,
`stairs_taken`).

When a nemesis is created or promoted, it gets one **counter trait** for your top habit with
chance 60%:

| Top habit | Counter trait it gets |
|---|---|
| fire | `fireproof`: wears a wet cloak (resist fire 0.25, immune to burning), avoids grass |
| thrown / ranged | `rusher`: charges with its squad; hides behind corners until you are close |
| stealth (backstabs) | `light_sleeper`: never sleeps, carries a torch, awareness x2 from behind |
| stairs escapes | `stair_camper`: waits at the stairs with 2 friends |
| melee | `parrier`: blocks your light attacks 40% from the front; heavies and kicks break it |
| wands | `null`: wand effects on it last half as long; carries a negation charm |
| potions | `potion_thief`: its hits steal potions first |
| allies | `ally_hunter`: attacks your allies first |
| gas | `gasmask`: immune to gases |
| explosions | `sapper`: immune to explosions, throws bombs back (kick them) |
| falling | `surefooted`: cannot be knocked back |

When it uses the counter the first time in a fight, it barks ("Not this time, torch-boy!") and
a toast explains: "**Grik learned Fireproof**: you burned 14 goblins in your last runs." That
is the "show your work" rule.

### Looting your corpse (NetHack)

When a clone dies to a creature:
- if the killer is named, it takes up to 2 items from your pack (in order: your weapon if
  its damage is higher than its own, your best wand, one unknown potion, else random);
- if the killer is a plain goblin (or any `nemesis: true` monster), it **becomes named**: a
  grunt with a name, a trait, an epithet from the deed, and the items above;
- epithet from the deed: killed with fire "Torch", with your own weapon "<Weapon>-Taker", by
  a fall "the Pusher", by a backstab "Knife-in-the-Dark", while you were fleeing "Back-Biter".

It **uses** what it took: wields the weapon (its damage becomes the weapon's damage x0.6, its
move gets the weapon's heavy), zaps the wand at you when hunting (with the charges it had),
drinks the potion when below 40% health (the potion's real effect: if it was incineration,
it sets itself alight, which is funny and a chance for you). Killing it drops everything it
carries; items it used in view become identified.

### Flee, heal, come back

A named creature below 25% health flees (cowards at 50%). If it gets out of your sight and
more than 20 m away for 6 s, it **escapes**: it leaves the floor. Its record gets +1 scar,
grudge +30, and a history line. It returns with 2 reinforcements on a later floor this run
(40% chance per floor) or the next run. While escaping, a coward may run to the nearest
friends and bring them (`FLEE` state finds the nearest room with goblins and wakes them).

## 6. Traits

★ = the first 10, task D4. The rest, task E3. Each trait is data in `game/data/traits.gd`:
`{name, desc, mods, abilities, behaviour flags}`, read by `Monster` and its AI.

| Trait | Effect |
|---|---|
| ★ `coward` | flees at 50%, runs for help, begs when cornered (surrender chance x2) |
| ★ `duelist` | refuses to fight with others near: waits until you are alone, then challenges you (shouts, its friends step back); +30% damage one-on-one |
| ★ `berserker` | damage x1.5 below 50% health; never flees |
| ★ `trapper` | places 2 hidden alarm runes and a net trap near its lair |
| ★ `hoarder` | guards a pile of loot; ignores you if you leave its room; furious if you touch the pile |
| ★ `prophet` | rallies others (`strong` to friends in 10 m); dies loudly: when killed, friends make a morale check |
| ★ `fearless` | immune to `afraid`; never surrenders |
| ★ `bleeder` | leaves a blood trail; its hits make you bleed (poisoned 1 stack) |
| ★ `poison_proof` | immune to poison and caustic |
| ★ `torch_bearer` | carries a torch (lights grass when hurt, sees well), dangerous near methane |
| `fireproof`, `rusher`, `light_sleeper`, `stair_camper`, `parrier`, `null`, `potion_thief`, `ally_hunter`, `gasmask`, `sapper`, `surefooted` | the counter traits of §5 |
| `scarred` | +20% health per scar (automatic) |
| `usurper` | won a power struggle; its squad is `strong` but 20% of it is disloyal (may turn on it when it is low) |
| `swift` | speed x1.3 |
| `brute` | size x1.3, health x1.5, slower |
| `show_off` | taunts after hitting you (1 s open, takes x1.5 damage while taunting) |
| `glutton` | goes for any dropped food, even mid-fight |
| `worshipper` | worships a Hollow on its floor: `strong` while the Hollow lives; `afraid` when it dies |
| `grudge_keeper` | its grudge never decays; it always hunts if on your floor |
| `beast_master` | comes with 2 jackals |
| `bomber` | throws bombs (fuse 2 s; kick them back) |
| `loyal` | when its captain dies it fights to the death instead of fleeing |

## 7. Hunters and drums — task D5

A **hunter** is a named individual that comes looking for you during a run.

- At most **1 hunter per floor on floors 1-3, 2 from floor 4**. Never on floor 1 during a
  profile's first 3 runs.
- Candidates: alive, free, grudge ≥ 50, `home_depth` within 2 of this floor. Pick the highest
  grudge; ties by most kills.
- **Warning first:** 20 s before it arrives, play drums (a new looping sfx, 3D at the stairs,
  slowly getting louder), log "**You hear goblin drums.**" (Hollows: "**Something walks the way
  you walked.**"), and show the drum icon in the HUD. It arrives at the up-stairs with its
  squad and hunts: it learns your room every 20 s (as if `marked`).
- **Ease off** (owner: "cap the pressure"): if the last 2 clones both died to hunters, the next
  run has no hunters (`Profile.pressure_cooldown = 1`). If the player has died on the same
  floor 3 times in a row, hunters skip that floor.

## 8. "Who's after me" panel — task D5

In the pause menu (and hovering the HUD drum icon with the radial open). An `InkPanel`
(`02-ui-inventory-radial.md`) with one card per named individual you have met, sorted:
hunters on this floor first, then by grudge.

Each card: a portrait (a `SubViewport` rendering its head with the same face parameters),
name and epithet in Bangers, a rank badge (crown/banner icon), known traits as icon chips
with names ("???" for unknown ones: they become known when used in view or revealed by
telepathy splash or an identify scroll read while it is in sight), the items it carries
(item slots; unknown items show their appearance), the grudge meter, "Last seen: floor 2,
two runs ago", and the last 2 history lines. Hollows show which clone they were ("Clone #4:
the axe and fire one").

## 9. Social structure — tasks D4 (succession) and E3 (the rest)

**Succession** (D4): when the warchief dies, the next run's warchief is the captain with the
most kills (ties: grudge). When a captain dies, the highest-grudge grunt of its home depth
becomes captain. A dead warchief leaves its **banner** (the `standard` item, `03-items.md` §8)
and its story: the banner goes on the hub wall (`08` §5) with its name and history.

**Power struggle** (E3): when you kill a captain in front of its squad, roll:

| Roll | Result |
|---|---|
| 50% | **A rival promotes itself**: a squad member becomes a named captain on the spot (`usurper`), and the squad fights on, `strong` |
| 25% | **The lieutenant flees**: a squad member becomes a named `coward` grunt and escapes; the rest panic (`afraid` 6 s) |
| 25% | **The group splinters**: the squad splits into two factions that fight each other (set `hostile_to` between the halves for the floor) |

**Rivalries and bonds** (E3): at creation, 30% of named get a `rival` (another named of the
same species) and 15% a `bond`. Uses:
- **Spare one to weaken another:** sparing a surrendering named (E: "Spare") sets its record
  to `captive` and it may return later as a captive you can free (an ally with a 40 loyalty
  start). Its rival's grudge drops 20 (you embarrassed it... no: the rival is relieved).
- **Turn a captain:** hold its rival's standard or a weapon its rival carried (TRADE use) and
  press E on the captain while it is not hunting you: it reads the gear and goes to fight its
  rival (it leaves you alone for the floor). A bonded pair: killing one makes the other a
  hunter with grudge 100.
- Bonds and rivals show on the "who's after me" cards as a line between portraits.

## 10. Goblins and Hollows together (E3)

The Sun-Engine's **Decay** (a profile counter: +1 per clone death, -3 per win) shifts who
leads:

| Decay | Effect |
|---|---|
| 0-4 | goblins rule act I; Hollows only in acts II-III |
| 5-9 | one goblin camp per floor in act I **worships a Hollow** (a Hollow in the camp; goblins get `worshipper`) |
| 10+ | a **Hollow Captain** commands a goblin squad (a Hollow record with rank captain and goblin followers); the act I warchief may be a Hollow |

## 11. Keeping it fair and cheap

- Named individuals are ordinary `Monster`s with `nemesis_id` set; no extra per-frame cost.
- At most 3 named per floor plus hunters.
- Every behaviour is explained once: by a bark, a toast, or the panel.

## 12. Tests

`tools/test_nemesis.gd` (headless, no scene): fakes 10 runs with scripted deaths and checks:
a plain killer becomes named with the right epithet and items; promotions follow §3; counters
follow the habit table; the roster never exceeds 40; hunters respect §7 caps and the ease-off;
succession picks the right captain; the save round-trips through JSON. Print
`NEMESISTEST runs=10 named=… promotions=… hunters=… errors=0`.
