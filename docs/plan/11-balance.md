# 11. Balance: every number in one place

Skills to invoke first: `godot-prompter:godot-testing` (the bot runs), the project skill
`roguelike` (spawn budgets, first death timing).

These are **starting numbers**. Change them only through this file and the data tables, and
only after a bot run (§9) says why. Numbers already in the code are marked (exists); keep
them unless a row here says otherwise.

## 1. The player

| Stat | Value |
|---|---|
| Health | 30 (exists). +2 per level (`14-levels-skills.md`). Potion of Life +6. Bulk boon +8. Expected by floor 8: 60-70 |
| Strength | 4; +1 per strength potion (about 4 per run) |
| Slots | 10 + strength |
| Walk / sprint | 4.9 / x1.55 (exists) |
| Breath | 100, regen 35/s after 0.6 s (`12-combat.md` §4) |
| Light radius (torch) | 9 m |
| Healing potion | 50% of max health |
| Natural healing | none while hunted; 0.15/s otherwise (death_veil: none) |
| Rest camp | 2.2/s (exists) |

**Armour rule:** armour subtracts `def` from each hit (exists), but a hit always deals at
least 25% of its raw damage. Otherwise plate makes act I immune and act III trivial.

## 2. Weapon moves (multipliers on the weapon's base damage)

Base damage and speeds are in `03-items.md` §3. Poise damage of a light hit = 2 x damage.

| Slot | Damage | Poise | Speed (x swing cd) | Breath |
|---|---|---|---|---|
| light 1-2 | x1.0 | x1.0 | x1.0 | 8 |
| light 3 (finisher, exists as x1.6) | x1.6 | x1.8 | x1.4 | 10 |
| heavy | x2.2 | x2.5 | x2.0 (plus 0.35 s hold) | 22 |
| run | x1.3 | x1.5 | x1.2 | 12 |
| dodge attack | x1.2 | x1.2 | x0.9 | 8 |
| jump attack | x1.5 | x2.0 | x1.3 | 12 |
| riposte | x2.5 (x3 after a yellow tell) | x3 | x1.0 | 0 |
| finisher (on a downed enemy) | x3.0 | - | x1.5 | 0 |
| backstab | x3.0 (dagger x5) (exists: x3 / x2) | x3 | x1.0 | 8 |
| strafe sweep | x0.7, up to 3 targets | x0.8 | x1.0 | 8 |
| back jab | x0.6 | x0.6 | x0.5 | 6 |
| kick (exists) | 1 + knock 15 | 40 | cd 0.7 | 10 |
| head zone | x1.4 | x1.5 | | |
| leg zone | x0.8 | x1.0 (heavy to legs: trip) | | |
| from behind | x1.5 | x2.0 | | |

Parry window 0.22 s (shield 0.28, rapier held +0.08). Guard blocks 60% (torch 45%, shield 85%).
Dodge i-frames 0.3 s of 0.38 (exists: `DODGE_TIME`, `is_dodging`).

## 3. Monsters

Health / damage per hit / poise / speed (m/s). Damage is before armour. (exists) = keep.

### Act I (floors 1-3)

| Monster | HP | Dmg | Poise | Speed | Threat pts |
|---|---|---|---|---|---|
| rat (exists) | 6 | 1.6 | 4 | 3.7 | 1 |
| kobold | 5 | 1.4 | 4 | 3.2 | 1 |
| jackal | 6 | 1.8 | 5 | 5.0 | 1.5 |
| monkey | 6 | 1.0 | 4 | 4.6 | 1 |
| goblin (exists) | 7 | 1.8 | 10 | 2.9 | 2 |
| goblin shieldbearer | 10 | 2.0 | 30 | 2.6 | 3 |
| goblin spearman | 8 | 2.2 | 12 | 2.8 | 2.5 |
| goblin archer | 6 | 3.0 (arrow) | 8 | 2.9 | 2.5 |
| goblin conjurer | 8 | 1.2 (blades 1.0 each) | 8 | 2.6 | 4 |
| goblin mystic | 8 | 1.2 | 8 | 2.6 | 3 |
| goblin totem | 15 | 0 | no stagger | 0 | 2 |
| spitter (exists) | 8 | 2.5 | 10 | 2.6 | 2.5 |
| bloat (exists) | 5 | gas | no stagger | 1.5 | 1.5 |
| mimic (exists) | 20 | 4.5 | 25 | 4.2 | 4 |
| ogre (exists) | 36 | 7 | 60 | 1.8 | 7 |
| named grunt | x1.5 HP | x1.2 | x1.5 | | +2 |
| captain | x2.5 HP | x1.4 | x2 | | +5 |
| Warchief on foot (War-Boiler phase 3, `15-bosses.md` §2) | 120 + scars | 6 | 80 | 3.0 | boss |

### Act II (floors 4-6)

| Monster | HP | Dmg | Poise | Speed | Threat pts |
|---|---|---|---|---|---|
| stalker (exists) | 16 | 5 | 20 | 4.6 | 4 |
| pit bloat | 5 | chasm | - | 1.5 | 1.5 |
| eel | 18 | 5 | 20 | swim 4 | 4 |
| pink jelly | 30 (splits) | 2 | 6 | 2.6 | 5 |
| spider | 14 | 2.5 + poison | 12 | 3.0 | 4 |
| acid mound | 15 | 1.5 + corrode | 15 | 2.0 | 3 |
| centipede | 20 | 2 + weaken | 15 | 1.6 | 3 |
| bog monster | 30 | 3/s while grabbing | 30 | 2.0 | 5 |
| ogre (act II) | 45 | 9 | 70 | 1.9 | 8 |
| ogre shaman | 30 | 3 (lightning 5) | 30 | 2.0 | 7 |
| vampire bat | 10 | 2 + drain | 5 | 5.5 | 3 |
| will-o-wisp | 8 | fire | 5 | 3.5 | 3 |
| wraith | 30 | 5 | 25 | 4.8 | 6 |
| zombie | 60 | 6 | 50 | 1.4 | 6 |
| Hollow | 30 + 4 x depth | by its weapon | 30 | 4.0 | 8 |
| Act I and II bosses and all mini-bosses | see `15-bosses.md` | | | | boss |

### Act III (floors 7-8)

| Monster | HP | Dmg | Poise | Speed | Threat pts |
|---|---|---|---|---|---|
| troll | 70 | 12 | 60 | 3.2 | 10 |
| underworm | 80 | 18 | 70 | 1.2 | 10 |
| sentinel | invulnerable | 0 | - | 0 | 4 |
| golem | 160 | 16 | no stagger | 1.8 | 14 |
| salamander | 50 | 10 + fire | 40 | 2.6 | 9 |
| flamedancer | 40 | 8 (firebolt 7) | 30 | 3.5 | 9 |
| phantom | 30 | 8 | 20 | 4.0 | 7 |
| imp | 25 | 5 + steal | 15 | 5.5 | 6 |
| fury | 20 | 5 | 10 | 6.0 | 4 |
| dragon (mini-boss) | 300 | 20 (breath 12/s) | 150 | 3.0 | 30 |
| First Hollow + Sun-Engine (boss) | 300 + 3 x 80 + 250 | 14 | 120 | 4.0 | boss |

### Bosses (full specs in `15-bosses.md`)

| Boss | Health | Notes |
|---|---|---|
| War-Boiler (floor 3) | machine 160 (x0.4 except valves), then Warchief 120 | |
| Great Cube (floor 3) | 200, splits 2 x 60, then 4 x 25 | |
| The Lich (floor 6) | 260; re-forms at -20% while the phylactery stands | phylactery breaks: max health -30%, no re-forming |
| Drowned Horror (floor 6) | 6 tentacles x 30, body 300 | |
| Mini-bosses | act I 60-90, act II 120-180, act III 200-300 | threat points 15 / 25 / 35 |

## 3b. XP and levels

In `14-levels-skills.md` §1-2: XP = threat points x 8 per kill, +50 per floor, +60 per
machine, `xp_to_next(L) = 60 + 40 L`, +2 max health per level. Expected level 12-14 at the
final boss. Recheck the player health rows of §1 after the first bot pass with levels.

Mutations (`06-monsters-ai.md` §6): threat points x1.8.

Monster resistances: ordinary monsters at most 50% to any damage kind (`08` §9).

## 4. Spawn budget per floor

Threat points placed at floor build: `14 + 6 x depth` (floor 1: 20, floor 8: 62). Encounter
cards (`12-combat.md` §8) spend from it; leftover becomes a wandering group later. Wandering
spawns every 150 s add 3-6 points while the floor holds less than 130% of its budget.
Named individuals: 1-3 per floor in act I and II (paid from the budget). The start room has no
monster within 8 m (exists: start role is empty).

Patrols: 0 on floor 1, 1 group on floors 2-3, 2 groups from floor 4.

## 5. Loot per floor

| What | Per floor | Notes |
|---|---|---|
| Floor items (bag draws) | 6 + depth / 2 | categories from the `loot_cat` bag (`01-architecture.md` §8) |
| Vault rewards | 1 (2 from depth 3) | machines |
| Side-room gear | 1 weapon or armour (exists) | pity rule: guaranteed if none for 3 floors |
| Gold | 40-90 + 15 x depth | from smashed things (exists: 45% chance 10 gold), chests, bodies |
| Small keys | 1-2 | |
| Scroll of Enchanting | expected 1.3 per floor (about 10 a run) | 4 copies in the scroll bag of 18 |
| Potion of Strength | expected 0.5 per floor | |
| Potion of Life | 2 per run, guaranteed: one on floors 3-4, one on floors 6-7 (pity) | |
| Healing potions | expected 1.5 per floor | pity: one every 2 floors at least |
| Charms | expected 0.4 per floor | |
| Wands | expected 0.4 per floor | pity: one by the start of act II |

Unknown malevolent share among potions: about 35%.

## 6. Prices

| Item | Buy (gold) | Notes |
|---|---|---|
| Healing potion | 35 | |
| Other potions | 30-60 by rarity | |
| Scroll | 40 (enchanting 120) | |
| Wand | 150 (affix rusty x0.5) | |
| Charm | 120 | |
| Weapon / armour | 60-180 by tier, +30 per enchant | |
| Small key | 30 | |
| Bomb | 35 | |
| Darts (5) | 20 | |
| Sell anything | 40% of buy | THIEF reputation: buy x1.5, sell 25% |

Blood altar: 25% of max health. Gamble chest: 1 small key. Captain bribe: 1 small key.

## 7. Time

| Thing | Value |
|---|---|
| Sim tick | 0.2 s (5 Hz, exists) |
| Target floor time | act I 4-6 min, act II 5-7 min, act III 6-8 min |
| First death for a new player | 5-15 min |
| Winning run | 35-50 min |
| Forsaken modifier | spawns from minute 4 |
| Wand recharge | 25-90 s (per wand) |

## 8. Meta

Sunshard income and unlock prices: `08-story-hub-meta.md` §7. Expected: 8-15 Sunshards per
run for a new player, so the first kit unlock comes after 1 run and all kits by about 6.

## 9. How to balance (task D10)

Use the bot (`main.gd` `_bot()`, exists, `--bot`). Extend it to play with scripted builds
(`08-story-hub-meta.md` §9) and to log, per floor: time, damage taken by source, potions used,
deaths and cause. Run: `godot --path . -- --bot --seed=N --depth=D` for 20 seeds per depth.
Write the summary to `build/balance.csv` and paste the table into your progress note.

Targets:
- bot death rate per floor: act I 5-10%, act II 10-15%, act III 15-25%;
- no single damage source causes more than 30% of bot deaths;
- no build below half the best build's clear rate on floors 7-8;
- frame time on `?bench` unchanged by the new content (within 1 ms).
