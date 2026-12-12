# 03. Items: every item, its uses, its numbers, its words

Skills to invoke first: `godot-prompter:inventory-system`, `godot-prompter:ability-system`
(for statuses and modifiers), `godot-prompter:resource-pattern` (we use dictionaries, see
`01-architecture.md` §1).

Simplification decided by the owner: **no rings, no staffs.** Wands recharge over time, as
Brogue's staffs did. What rings did is now done by charms (§13), which work while they sit in
your pack and take a slot (so carrying them is a choice).

**The two-uses rule.** Every item has at least two uses, listed in `uses` and in the tables
below. Generic second uses are allowed only where the table says so:

| Category | First use | Built-in second use (every item of the category) |
|---|---|---|
| Potion | DRINK (effect on you) | THROW (shatters: the effect on where it lands, as a splash, puddle or cloud) |
| Malevolent potion | THROW | DRINK (it goes off at your feet: a bomb if you are immune) and COAT (5 darts or your weapon's next 5 hits carry it) |
| Scroll | READ (effect around you) | BURN (it goes off where it burns: throw it onto fire, or set it alight where it lies) |
| Wand | ZAP | SNAP (break it: every charge left goes off around you at once, x1.5 power) |
| Weapon | WIELD | THROW (spins, damage x1.2, you must pick it up), and its world utility (`12-combat.md` §7) |
| Armour | WEAR | DECOY (stand it on the floor: monsters that see it attack it for 4 s once) |
| Food | EAT | THROW (lure: creatures that eat go to it and eat for 6 s; feeding a captive raises loyalty) |
| Seed | PLANT | EAT (a small version of the plant's effect on you) |
| Charm | CARRY (passive) | OFFER (at a shrine, destroy it for a boon choice of one rarity higher) |
| Key | UNLOCK | TRADE (bribe a goblin, open a gamble chest, pay a shrine) |

Many items also have **hidden** uses, written in the tables in italics and found by playing.
Hidden uses come from the rules table (`04-world-sim.md` §13), not from special code.

All durations are in seconds. One sim tick is 0.2 s. "Power" is the grade: potions and
scrolls 1, wands 1 + enchant/2, charms 1 + enchant.

## 1. Lore voice

Item text is 2-3 short lines, Dark Souls style: it says what the thing is by saying who made
it or used it, and it hints at the story (`08-story-hub-meta.md`). Never more than 240
characters. Unknown items show the text too, so the text must never name the effect plainly.
The world in one breath: *the Sun-Engine at the bottom of the dungeon grows copies of the
Knight; most wake wrong (the Hollows), a few wake clear (the Lucid); goblins moved into the
upper works; the Wizards' Guild ran the place before it fell silent.*

## 2. Statuses (`game/data/statuses.gd`)

| Id | Good | Effect (mods / tick) | Default | Ends on |
|---|---|---|---|---|
| `burning` | no | 0.8 fire damage per tick; lights the cell you stand on | 6 s | entering water, `wet` |
| `wet` | - | blocks `burning`; shock damage x2 | 10 s | `burning` dries it (both end) |
| `poisoned` | no | 0.4 damage per tick per stack; no natural healing | 8 s, stacks intensity | |
| `caustic` | no | as poisoned, from gas | while in gas + 4 s | |
| `confused` | no | movement and swing direction randomised ±60° | 6 s | |
| `paralysed` | no | cannot move or act | 5 s | |
| `nauseous` | no | 30% of attacks fail (retching) | 6 s | |
| `blind` | no | sight 2 m (player: screen dark beyond 2 m) | 8 s | |
| `darkened` | yes | you are 70% harder to notice; your light radius halves | 30 s | |
| `hallucinating` | no | creatures and items show random appearances | 30 s | |
| `hasted` | yes | speed x1.5, attack speed x1.3 | 12 s | |
| `slowed` | no | speed x0.5, attack speed x0.6 | 8 s | |
| `levitating` | yes | floats 0.8 m: crosses chasms, deep water, lava, plates; cannot pick up | 15 s | |
| `fire_immune` | yes | no fire damage, cannot burn | 25 s | |
| `telepathic` | yes | see all creatures through walls (outlines) | 40 s | |
| `invisible` | yes | monsters more than 2 m away cannot see you; attacking reveals you for 1 s | 20 s | |
| `shielded` | yes | absorbs the next N damage (N = 10 x power) | 10 s | when used up |
| `regenerating` | yes | heal 0.3 per tick | 10 s | |
| `strong` (might) | yes | damage x1.4, poise damage x1.5 | 15 s | |
| `weakened` | no | damage x0.7; strength -1 for item requirements | 20 s, stacks | |
| `frozen` | no | cannot move; takes x1.5 blunt damage; a blunt hit shatters it free (+5 damage) | 4 s | `burning`, blunt hit |
| `petrified` | no | stone: immune to damage, cannot act | 6 s | |
| `stuck` | no | cannot move (webs, mud, grabs); attacking breaks free faster | until 3 breaks | |
| `discordant` | - | its allies are its enemies and it theirs | 8 s | |
| `afraid` | - | flees from the source | 8 s | |
| `entranced` | - | mirrors your movement (Brogue entrancement) | 10 s | |
| `berserk` | - | damage x1.5, takes x1.25, never flees | 8 s | |
| `focused` (perfect dodge) | yes | next hit x1.75 | 2.5 s | attacking |
| `limping` | no | speed x0.6 | 6 s | |
| `dazed` | no | cannot act, takes x1.3 | 1.6 s | |
| `burdened` | no | speed x0.7, no dodge | while over capacity | |
| `sanctified` | yes | monsters cannot enter your cell (from a sanctuary rune) | while on the rune | |
| `marked` | no | named nemesis hunters know where you are | 30 s | |

## 3. Weapons (`game/data/weapons.gd`)

Movesets are in `12-combat.md` §7. Here: base numbers, strength need, lore.

| Id | Name | Dmg | Swing cd | Reach | Str | Weight | Min depth | Lore |
|---|---|---|---|---|---|---|---|---|
| `fists` | Fists | 1.5 | 0.3 | 1.8 | 0 | 0 | - | *Every clone wakes with these. Most never learn what they are for.* |
| `club` | Wooden Club | 4.0 | 0.5 | 2.5 | 2 | 1 | 1 | *Table leg, goblin-made. Still has the varnish on one side.* |
| `dagger` | Rusty Dagger | 2.5 | 0.26 | 2.1 | 1 | 1 | 1 | *Guild apprentices carried these for cutting herbs. Then for other things.* |
| `rapier` | Duelling Rapier | 4.0 | 0.36 | 2.9 | 2 | 1 | 2 | *The Knight fenced with the Master of Coin every Sunday and let him win. He never knew.* |
| `sword` | Soldier's Sword | 5.5 | 0.4 | 2.8 | 3 | 1 | 1 | *Standard issue for the Engine's guard. The guard is gone. The swords were not hard to find.* |
| `whip` | Drover's Whip | 3.0 | 0.55 | 5.0 | 2 | 1 | 2 | *Used to move the vat-oxen. Cracks louder than it hurts, until it doesn't.* |
| `spear` | Long Spear | 4.5 | 0.5 | 4.0 | 3 | 1 | 2 | *Goblins hold them by the wrong end. It works better than it should.* |
| `axe` | Goblin Axe | 6.5 | 0.62 | 2.5 | 4 | 1 | 2 | *Notched forty times. Goblins notch for kills and for birthdays.* |
| `flail` | Chain Flail | 6.0 | 0.7 | 2.9 | 4 | 1 | 3 | *A censer once, swung in the Engine chapel. Someone added spikes. Prayer changed.* |
| `mace` | Iron Mace | 8.5 | 0.8 | 2.6 | 5 | 1 | 3 | *Built to dent armour without cutting the man inside. Courtesy, of a kind.* |
| `broadsword` | Broadsword | 9.0 | 0.7 | 3.0 | 6 | 2 | 4 | *The Knight's own pattern. Each clone reaches for it as if it remembers the weight.* |
| `war_axe` | War Axe | 9.0 | 0.85 | 2.7 | 6 | 2 | 4 | *Ogre-made for an ogre. A Knight can lift it. Barely, and only angry.* |
| `maul` | Ogre Maul | 12.0 | 1.05 | 2.7 | 7 | 2 | 4 | *Not a weapon. A decision.* |

Enchant: each +1 gives damage x1.1, poise damage +5, swing speed x0.97 (cap +10). Negative
enchant reverses it.

## 4. Armour (`game/data/armour.gd`)

Armour removes a flat amount from each hit (as now: `def`). Heavier armour is louder (adds
to the noise you make when moving, in metres of hearing) and slower.

| Id | Name | Def | Str | Noise | Speed | Weight | Min depth | Lore |
|---|---|---|---|---|---|---|---|---|
| `rags` | Vat Rags | 0 | 0 | 0 | 1.0 | 0 | - | *Still damp from the vat. Every clone's first clothes, and some clones' last.* |
| `leather` | Leather Vest | 1.0 | 2 | 0 | 1.0 | 1 | 1 | *Silent. The Guild's thieves swore by it, then at it.* |
| `scale` | Scale Coat | 1.5 | 3 | 1 | 1.0 | 2 | 2 | *Fish scales over goblin hide. Smells exactly how you fear.* |
| `mail` | Chain Shirt | 2.0 | 4 | 2 | 0.97 | 2 | 2 | *Engine guard issue. Rings stamped with a sun. Some stamped with a name.* |
| `banded` | Banded Mail | 2.5 | 5 | 3 | 0.95 | 2 | 3 | *Riveted by a smith who hated rivets. Every one is a small complaint.* |
| `splint` | Splint Armour | 3.0 | 6 | 4 | 0.93 | 3 | 4 | *Made for the Knight's first copy. It fit. That was the problem.* |
| `plate` | Ogre Plate | 3.5 | 7 | 5 | 0.9 | 3 | 4 | *Cut down from an ogre's breastplate. Still dented where the ogre lost.* |
| `shield` | Kite Shield (off hand) | guard 85% | 3 | 1 | 1.0 | 2 | 2 | *Painted with the Engine sun. The sun is scratched out on the inside.* |

Each +1 enchant: def +0.5. Strength short by N: def -0.5 per point and speed x(1 - 0.04N).
Metal armour (mail and heavier) **conducts**: shock damage x1.5 (hidden use: lightning is
worse for armoured goblins too). Leather is silent: stealth +20%.

## 5. Wands (`game/data/wands.gd`) — rechargeable

Appearance (unknown) names come from woods and metals: "ashwood wand", "copper wand"...
Charges recharge one at a time: `recharge_s / (1 + 0.25 * enchant)`. Zap aims with the
off-hand reticle (`12-combat.md` §3). Zapping identifies the wand if the effect is seen.

| Id | Name | Charges | Recharge s | Zap effect | Hidden / second uses | Min d | Lore |
|---|---|---|---|---|---|---|---|
| `firebolt` | Wand of Firebolt | 3 | 30 | bolt, 6 x power fire damage, ignites | lights braziers and fuses from range; *burns webs and barricades in machines* | 1 | *Guild practice wand. The practice was "do not point it at the library".* |
| `lightning` | Wand of Lightning | 3 | 30 | line through all creatures, 5 x power shock | *chains through water and metal armour; lights electric crystals* | 2 | *Captured from a storm in a jar. The jar is in the wand. The storm is upset.* |
| `poison` | Wand of Poison | 3 | 35 | bolt, poisoned x3 stacks | *poisons a water cell: creatures that wade get poisoned* | 2 | *A failed healing wand. The Guild kept failing at it on purpose.* |
| `tunneling` | Wand of Tunneling | 2 | 60 | digs 6 m of wall | *cuts through statues, vault walls and crystal: skips machines* | 2 | *Made for the Engine miners. Never point at the ceiling.* |
| `blinking` | Wand of Blinking | 2 | 45 | you teleport up to 6 m along the aim | *crosses chasms and lava; escapes grabs* | 2 | *Thieves paid in gold for these. Guards paid in blood to take them back.* |
| `entrancement` | Wand of Entrancement | 2 | 90 | target `entranced` 10 x power s | *walk an entranced monster into lava, a chasm or a trap* | 4 | *The Knight's confessor carried it. Nobody confessed anything twice.* |
| `obstruction` | Wand of Obstruction | 3 | 40 | crystal wall (radius 1.5) for 20 s | *blocks gas and fire; a crystal over a chasm is walkable* | 2 | *Grows a room's worth of quartz in a breath. Guild students built forts.* |
| `discord` | Wand of Discord | 3 | 40 | target `discordant` 8 x power s | | 3 | *Whispered rumours, bottled. Tap twice to start a war.* |
| `conjuration` | Wand of Conjuration | 3 | 50 | 2 + power spectral blades for 15 s | *blades trigger pressure plates and set off traps for you* | 2 | *Summons the ghosts of swords. The swords are not sure whose side they were on.* |
| `slowness` | Wand of Slowness | 3 | 30 | target `slowed` 10 s | *slowed falling creatures land softly (no fall damage)* | 1 | *Treacle, ground glass and a bad week, condensed.* |
| `teleport_other` | Wand of Teleport Other | 3 | 40 | target to a random spot on the floor | *teleport the key thief back to you; get rid of a guardian* | 2 | *For guests who stay too long. The Guild had many.* |
| `beckoning` | Wand of Beckoning | 3 | 30 | pulls target to you | *pull an enemy over a chasm, into fire, onto a plate; pull an item* | 2 | *Lovers' toy, then jailers' tool. Both learned it pulls both ways.* |
| `polymorph` | Wand of Polymorph | 2 | 60 | target becomes a random monster (same % health) | *a boss into a chicken; a chicken into a boss* | 3 | *Its maker turned himself into a toad to test it. He is still testing.* |
| `negation` | Wand of Negation | 3 | 45 | strips magic statuses; kills spectral and conjured things; makes a captain drop its standard's buff | *negates a Hollow's stolen powers (07 §4)* | 3 | *Silence, in a stick. Mages hate it. Mages also bought every one.* |
| `plenty` | Wand of Plenty | 2 | 60 | copies the target (half health) | *on an ally: two allies* | 3 | *A merchant's dream: twice the goods. A soldier's nightmare: twice the enemy.* |
| `invisibility` | Wand of Invisibility | 3 | 40 | target `invisible` 20 s | *on an ally: an unseen bodyguard* | 2 | *Makes a thing unseen. The Guild lost several of these. Ironic, they said.* |
| `healing` | Wand of Healing | 3 | 45 | heals target 15 x power | *heal a captive to free it with full health; heal yourself via a mirror crystal* | 2 | *The Guild's success, after a hundred poison wands. Nobody remembers the success.* |
| `haste_other` | Wand of Haste Other | 2 | 50 | target `hasted` 15 s | *on a plant: it grows at once* | 3 | *Quicksilver tip. Do not lick.* |
| `protection` | Wand of Protection | 3 | 40 | target `shielded` | | 3 | *Hums a lullaby while it works. Nobody knows the words.* |
| `webbing` | Wand of Webbing | 3 | 30 | web cells radius 1.5 | *bridges a 1-cell gap; burns into a fire trail* | 1 | *There is a spider inside. It is paid. Do not ask how.* |
| `freezing` | Wand of Freezing | 3 | 35 | freezes radius 1.5: water to ice, creatures `frozen` | *ice bridge over water; puts out fire* | 2 | *Winter, apologised for. The frost on it says "sorry" if you breathe on it.* |
| `water` | Wand of Water | 4 | 25 | water jet: knock 8, douses, `wet` | *pushes enemies into chasms; puddles conduct lightning* | 1 | *A fountain that forgot its basin. It is looking.* |

### Wand affixes (MadCrawl's modifiers; shown in the name, visible on pickup)

One wand in three has an affix (affix bag, `01-architecture.md` §8). Affixes make wands a
trade-off, never a plain upgrade.

| Affix | Effect | Weight |
|---|---|---|
| `overcharged` | power +2, each zap costs 2 charges | 10 |
| `unstable` | power +1, 60% chance a zap fizzles (no charge spent) | 3 |
| `rusty` | 30% fizzle, power -0 (cheaper in shops: value x0.5) | 8 |
| `volcanic` | power +1, 29% chance to set you on fire | 7 |
| `hungry` | power +1, each zap costs 2 health | 7 |
| `mad` | each zap is a random wand's effect | 1 |
| `recoiling` | each zap knocks you back 4 m (hidden: a jump over a chasm) | 9 |
| `volatile` | power +1, 29% chance to shock you (in water: worse) | 9 |
| `haunted` | 53% chance a zap also summons a hostile wisp | 4 |
| `keen` | +1 max charge | 8 |
| `swift` | recharge x0.7 | 8 |

## 6. Potions (`game/data/potions.gd`)

Appearance: per-run colour ("swirling teal potion"). The **water** potion is always "clear".
Benevolent and malevolent mix in one pool; detect magic tells them apart.

**Heat rule (MadCrawl):** a potion lying on a burning cell, or carried by someone burning for
3 s (chance 25% per second), **boils**: it bursts into its **mist**, a gas cloud carrying its
drink effect (`04-world-sim.md` §3). A healing potion thrown into a fire makes a healing
cloud. A methane potion in a fire is a bomb.

**Cold rule:** a potion hit by freezing does not boil for 60 s and is thrown 30% farther
(ice-slick bottle). Puddles of a potion freeze into slick ice of that potion.

| Id | Name | Kind | DRINK | THROW (splash 2 m, puddle 10 s) | Hidden | Rarity | Min d | Lore |
|---|---|---|---|---|---|---|---|---|
| `healing` | Potion of Healing | good | heal 50% max, cure poison | healing puddle: heals all in it (enemies too) | boiled: a healing cloud for a whole room | 0 | 1 | *Brewed in the vats from the same broth as the clones. Tastes like waking up.* |
| `life` | Potion of Life | good | +6 max health, full heal | on a corpse: it rises as your ally with full health | on a dead captive: saves them | 3 | 4 | *The Engine's own blood. There were twelve bottles. There are fewer.* |
| `strength` | Potion of Strength | good | +1 strength (+1 slot) | on an ally: +25% max health and damage, permanent | | 2 | 1 | *Iron filings, bull sweat, a prayer. Only the prayer is optional.* |
| `telepathy` | Potion of Telepathy | good | `telepathic` 40 s | splashed creatures are marked and seen through walls 60 s | reveals nemesis traits of those marked | 0 | 1 | *Drink and hear the dungeon think. It thinks mostly about lunch.* |
| `levitation` | Potion of Levitation | good | `levitating` 15 s | splashed creatures float 8 s, drift, cannot attack in melee; over a chasm they fall when it ends | floating over plates does not press them | 1 | 2 | *Air elementals, alchemy, apple cider for flavour.* |
| `detect` | Potion of Detect Magic | good | all items on the floor glow blue (good) or red (bad) for the floor; your unknown items get rims | splashed items are identified | shows which statues in a machine are living | 1 | 1 | *Smells of struck matches. Things that are more than they seem start to itch.* |
| `haste` | Potion of Haste | good | `hasted` 12 s | splash: hastes all in it; plants grow to full | | 0 | 1 | *Quicksilver and goat sweat. The goat was very fast.* |
| `fire_immunity` | Potion of Fire Immunity | good | `fire_immune` 25 s | puddle is a firebreak: fire cannot enter it for 20 s | drink and walk through the burning goblin camp | 1 | 2 | *Salamander tears. Salamanders cry when they are bored.* |
| `descent` | Potion of Descent | good | you sink to the next floor | chasm radius 1.5 under the splash | drop a boss through the floor (it waits for you) | 1 | 2 | *The floor forgets it is a floor for a moment. So do you.* |
| `water` | Potion of Water (clear) | good | cures burning and poison a little, `wet` | puddle: puts out fire, `wet`, conducts lightning | a fire elemental's bane | 0 | 1 | *Clear. Just water. Probably. Clones have been fooled by less.* |
| `light` | Potion of Light | good | you glow (light radius x2) 60 s | bright light at splash 60 s (a lantern you can throw) | phantoms show in its light | 0 | 1 | *Bottled noon. The Engine makes it by accident and sells it on purpose.* |
| `hallucination` | Potion of Hallucination | bad | `hallucinating` 30 s | splash: creatures `confused` 4 s | while hallucinating, mimics look like mimics | 0 | 1 | *Mushroom liquor. The goblins call it "church".* |
| `incineration` | Potion of Incineration | bad | fire bursts around you radius 2.5 | fire radius 3 | drink while fire-immune: walking fire | 0 | 1 | *Catches the moment it smells air. Keep the cork in. Keep the cork in.* |
| `darkness` | Potion of Darkness | bad/neutral | `darkened` 30 s: stealthy | dark cloud radius 4 for 20 s: lights inside go out, monsters lose track | escape a hunter | 0 | 2 | *Ink of a cave squid that lived in the dark so long it learned to make more.* |
| `creeping_death` | Potion of Creeping Death | bad | lichen around you | lichen patch radius 2 (lichen poisons on touch, spreads slowly, burns) | a lichen wall seals a corridor | 1 | 3 | *Green that eats. A gardener's curse in a gardener's bottle.* |
| `caustic` | Potion of Caustic Gas | bad | caustic cloud at your feet | caustic cloud | COAT: 5 hits poison | 0 | 1 | *Goblin brewery runoff. They drink it on holidays. You should not.* |
| `confusion` | Potion of Confusion | bad | confusion cloud at your feet | confusion cloud | | 1 | 2 | *Distilled arguments. Smells faintly of the other person being wrong.* |
| `paralysis` | Potion of Paralysis | bad | paralysis cloud at your feet (you too, unless respiration) | paralysis cloud radius 3 | COAT: 5 hits paralyse 1.5 s | 2 | 3 | *Spider venom, very old. It does not hurry. Neither will you.* |
| `methane` | Potion of Swamp Gas | bad | methane cloud at your feet | methane cloud (explodes with fire) | throw, then firebolt | 1 | 2 | *Bottled bog. Unstopper near a torch and you will learn a lot quickly.* |
| `frost` | Potion of Frost | neutral | you are cold-proof 30 s and freeze water you step on (walk on water) | freeze radius 3 | bridge a lake | 1 | 2 | *Snow from a mountain nobody down here has seen. Still cold out of spite.* |
| `polymorph` | Potion of Polymorph | neutral | you become a random creature 20 s (its body, its attacks, your mind) | splash: polymorphs the creature hit | turn into a rat to fit through a vent; a chicken for the ogre | 2 | 3 | *Its brewer was last seen as a pig. A happy pig, by all accounts.* |

## 7. Scrolls (`game/data/scrolls.gd`)

Appearance: per-run nonsense titles from syllables ("ZUN KLAATA", "BLORF MEX") using the
existing `Babble.word()`. READ affects around you. BURN does the same where the scroll burns
(throw it onto fire, firebolt it on the floor, drop it into a burning cell): a ranged version.

| Id | Name | READ | BURN (radius 3 at the fire) | Rarity | Min d | Lore |
|---|---|---|---|---|---|---|
| `enchanting` | Scroll of Enchanting | +1 to one item (pick) | +1 to every item lying within 2 m (one item usually); *or read while targeting an ally: the ally gets +1 level (health and damage +20%)* | 0 (common: the main way to grow) | 1 | *The Guild's only honest product. The rest were marketing.* |
| `identify` | Scroll of Identify | identify one item (pick) | identify every item lying within 3 m | 0 | 1 | *Lists what a thing is. Lists it twice if the thing lies.* |
| `teleportation` | Scroll of Teleportation | you to a random spot away from enemies | everything within 3 m of the fire teleports at random | 0 | 1 | *Paper and chaos, in that order.* |
| `negation` | Scroll of Negation | negates magic within 6 m: statuses, spectral things, bad runics on your gear become known and harmless | same, at the fire | 1 | 2 | *Takes the magic out of a room like air out of a bellows.* |
| `recharging` | Scroll of Recharging | all your wands full | wands lying within 3 m recharged; electric crystals light | 1 | 2 | *Smells of a thunderstorm. Crackles when you sit on it.* |
| `protect_armour` | Scroll of Protect Armour | armour immune to acid for good | | 2 | 2 | *Lacquer and a blessing. The blessing is mostly lacquer.* |
| `sanctity` | Scroll of Sanctity | sanctuary rune circle radius 2 on you: monsters cannot step in for 30 s | the circle forms at the fire | 2 | 3 | *Written by the Engine chaplain. Monsters can read. They choose not to enter.* |
| `magic_mapping` | Scroll of Magic Mapping | the floor's layout, secret doors and machines appear on the automap | reveals within 15 m of the fire | 1 | 1 | *Guild surveyors used these. Then got lost anyway, out of habit.* |
| `aggravate` | Scroll of Aggravate Monsters | every monster on the floor hunts you | every monster on the floor goes to the fire (a lure) | 0 | 1 | *A list of every insult the goblins have. It is a long list.* |
| `summon` | Scroll of Summon Monsters | 2-3 monsters appear next to you | they appear at the fire (feed a fire build, start a fight elsewhere) | 0 | 2 | *An invitation, printed in a language everything understands.* |
| `discord` | Scroll of Discord | everything within 8 m `discordant` 10 s | at the fire | 1 | 2 | *Gossip, condensed. Read it aloud and watch friends remember old debts.* |
| `shattering` | Scroll of Shattering | walls within 4 m become crystal: see through, then walk through (8 s later) | at the fire | 1 | 3 | *Turns stone to glass with a word. The word is rude.* |
| `vegetation` | Scroll of Vegetation | grass and 3 random plants spring up within 6 m | at the fire (it burns straight away: a fire bomb) | 1 | 1 | *The words remind the soil what it used to do. The soil gets carried away.* |
| `collection` | Scroll of Collection | every item in sight flies to you | items around the fire fly to it | 2 | 3 | *Miners' tool. Thieves' favourite. The Guild said "inventory management".* |
| `fear` | Scroll of Fear | everything within 8 m `afraid` 8 s | at the fire | 1 | 2 | *Banned in three kingdoms. Read it and you look like what they fear most.* |

## 8. Throwables, food, seeds, keys, misc

| Id | Name | Uses | Numbers | Lore |
|---|---|---|---|---|
| `darts` | Darts (stack 15) | THROW (2.5 damage), COAT (with a malevolent potion: 5 darts carry it) | range 20 m | *Goblin hunting darts. Fletched with what looks like your hair.* |
| `fire_darts` | Incendiary Darts (stack 8) | THROW (ignite on hit), *light a fuse or a brazier from range* | | *Tipped with goblin fire-paste. Do not keep them in your mouth.* |
| `javelin` | Javelin (stack 4) | THROW (8 damage, knock 6), *pin a creature to a wall within 1 m (stuck 2 s)* | Str 3 | *Ogres throw these at goblins for sport. The goblins keep them.* |
| `net` | Weighted Net (stack 3) | THROW (`stuck`, breaks after 3 struggles), *catch the monkey thief* | | *A fisherman's net. Not many fish down here. Plenty of other things.* |
| `oil` | Oil Flask (stack 5) | THROW (oil puddle: slippery, burns for 30 s), *pour on a door to burn it fast* | | *Lamp oil. The Engine ran on it before it ran on clones.* |
| `bomb` | Powder Keg (stack 3, weight 2) | THROW or PLACE (fuse 3 s, explosion power 6), *opens cracked walls and secret rooms* | | *Goblin mining powder. The goblins mine mostly by accident.* |
| `torch` | Torch | HOLD (light, guard), THROW (lights where it lands), *light gas from a distance* | light radius 9 | *Pitch and rag. The only friend that never asks what you are.* |
| `ration` | Ration | EAT (heal 6, cure weakened), THROW (lure) | | *Vat-bread. Grown in the next tank over from you. Try not to think about it.* |
| `mango` | Mango | EAT (heal 4, `regenerating` 10 s), THROW (lure; rats and monkeys love it) | | *Nobody knows where these come from. The Lucid have theories. None are good.* |
| `meat` | Raw Meat | EAT (heal 3, 30% nauseous), COOK (hold in fire 2 s: heal 8), THROW (lure; feeds a captive beast to 100% loyalty) | dropped by beasts 40% | *Recently somebody. Cook it and stop thinking about who.* |
| `mushroom` | Glowcap | EAT (light 60 s or hallucinate, 50/50), PLANT (glowing light plant) | | *Grows on Hollows. Tastes like a memory that isn't yours.* |
| `seed_bloodwort` | Bloodwort Seed | PLANT (bloodwort: 3 healing pods, 6 heal each), EAT (heal 3) | | *The Engine's gardeners grew these on every landing. Now they grow on whatever fell.* |
| `seed_flamesprout` | Flamesprout Seed | PLANT (bursts into flame when anything touches it), EAT (fire breath: ignite 3 m ahead) | | *Hot to hold. Hotter to swallow. Worth it once.* |
| `seed_fadeleaf` | Fadeleaf Seed | PLANT (thicket: anything inside is `invisible`), EAT (`invisible` 6 s) | | *Leaves you cannot quite look at. Neither can anything else.* |
| `seed_watersprout` | Watersprout Seed | PLANT (spring: water radius 2, puts out fire), EAT (`wet` and cured of burning) | | *A fountain in a husk. Plant it and step back.* |
| `seed_poisonleaf` | Poisonleaf Seed | PLANT (caustic bush: poisons whoever brushes it), EAT (`poisoned` but immune to caustic 30 s) | | *The gardeners grew these on the border. To keep things out. Or in.* |
| `seed_frostflower` | Frostflower Seed | PLANT (freezes water within 3 m, ice slows), EAT (`frost` drink effect 10 s) | | *Blooms only when everything near it is dying of cold. Patient flower.* |
| `key_vault` | Vault Key (floor-bound) | UNLOCK this floor's vault door, TRADE (give it to a goblin captain: he lets you pass) | vanishes off its floor | *Cut for one door. Useless anywhere else, and the door knows it.* |
| `key_small` | Small Key (counter) | UNLOCK a cage or a locked chest, TRADE (shop, gamble chest, bribe) | | *Fits most small locks. The Engine's locksmiths were lazy, then dead.* |
| `standard` | Goblin Standard (from captains) | HOLD (goblins within 10 m that see it are `afraid` or join you if their captain is dead), PLANT (rally point: allies buffed `strong` within 6 m) | | *A captain's pole and a captain's pride. Taking it takes both.* |

## 9. Identification — task B7

Per run, `Run.new_run` shuffles appearances: potion colours (the 21 colours from MadCrawl:
tan, turquoise, white, red, yellow, orange, blue, cyan, purple, green, grey, brown, pink,
lime, violet, bronze, gold, fuchsia, magenta, emerald, crimson), scroll titles (syllables),
wand materials (ash, oak, yew, bone, copper, iron, silver, glass, coral, obsidian, ivory,
brass, jade, ebony, rowan, elm, slate, amber, horn, pewter, gold, teak). The water potion is
always "clear". Store the mapping in `Run.appearance` (`id -> name`) and `Run.known` (`id ->
true`).

Ways to know a kind:
1. Use it and see the effect (drink, read, zap a visible target, throw and see the splash).
   An effect is "seen" if the player is within 15 m with line of sight of the result.
2. Scroll of Identify, burned identify, a detect-magic splash.
3. Elimination: when all but one kind of a category are known, the last is known.
4. The shop: bought items are known.
5. **Archivist's notes** (meta unlock, `08-story-hub-meta.md` §7): each unknown potion shows
   "either X or Y" on its card (MadCrawl's related-pairs hint). Pairs are drawn at run start.
6. The Profile remembers nothing about appearances (they reshuffle each run). The Archive
   remembers what each kind does once you have ever known it, so you only learn the effect
   once in your life.

Enchant level and runics of a specific item: known after wearing armour 60 s, after 15 hits
with a weapon, after 3 zaps of a wand, on identify, or on a runic's first trigger (the runic
is named in a toast).

## 10. Enchanting — task B8

The Scroll of Enchanting is the main growth of items in a run (the skill tree,
`14-levels-skills.md`, is the other axis). +1 to: weapon (§3), armour (§4),
wand (+1 max charge every 2 levels, power +0.5, recharge faster), charm (power +1), shield
(guard % +3). Enchanting an item with a known bad runic: 50% chance the runic is removed and
becomes a good one of the same family. Enchanting a negative item toward 0 also makes it
known. Enchant cap +10.

Strength potions and enchant scrolls are the two growth currencies. With `11-balance.md`
drop rates a run sees about 10 enchant scrolls and 3-4 strength potions. **Committing** them
to one item is how a run gets its identity.

## 11. Strength requirements

Player strength starts at 4. Each point short of an item's need: weapons swing 8% slower and
deal 10% less poise; armour gives 0.5 less def and 4% less speed. Each point **above** a
weapon's need: +3% damage (cap +15%). The item card shows "STR 6 (you: 4) -16% speed" in red.

## 12. Runics (weapons and armour)

Rolled on weapons and armour found at depth 3+: 15% of weapons and armour have a runic; a
third of those are bad. Unknown until identified or triggered. Chance numbers scale with
enchant: `chance = base + 3% x enchant`.

Weapon runics:

| Id | Name | Effect | Base chance |
|---|---|---|---|
| `speed` | of Speed | hits have a chance to make the next swing instant | 15% |
| `quietus` | of Quietus | chance to kill outright (not bosses: they take x3 instead) | 6% |
| `paralysis` | of Paralysis | target `paralysed` 1.5 s | 10% |
| `multiplicity` | of Multiplicity | spawns 2 spectral blades for 6 s | 8% |
| `slowing` | of Slowing | target `slowed` 4 s | 15% |
| `confusion` | of Confusion | target `confused` 3 s | 12% |
| `force` | of Force | knock x3 (launch) | 15% |
| `slaying` | of Slaying (one monster family, rolled) | x3 damage to that family | always |
| `mercy` (bad) | of Mercy | 50% of hits heal the target 30% | 50% |
| `plenty` (bad) | of Plenty | 10% of hits clone the target | 10% |

Armour runics:

| Id | Name | Effect | Base chance |
|---|---|---|---|
| `multiplicity` | of Multiplicity | when hit, 2 spectral images of you fight for 5 s | 15% |
| `mutuality` | of Mutuality | damage to you is shared with allies within 6 m | always |
| `absorption` | of Absorption | -1 more damage per hit per 2 enchant | always |
| `reprisal` | of Reprisal | attackers take 50% of the damage they deal in melee | always |
| `reflection` | of Reflection | bolts and spit bounce back | 30% |
| `respiration` | of Respiration | immune to all gases | always |
| `dampening` | of Dampening | immune to explosions | always |
| `burden` (bad) | of Burden | strength need +1 every 60 s worn (until 10) | timed |
| `vulnerability` (bad) | of Vulnerability | backstabs on you deal x3 | always |
| `immolation` (bad) | of Immolation | 10% of hits taken set you on fire | 10% |

## 13. Charms (carried passives, MadCrawl style) — task B9

A charm works while it is in your pack. It takes 1 slot. Several stack their power. Power =
1 + enchant. These are the "wait, these would be insane together" pieces.

| Id | Name | While carried | Lore |
|---|---|---|---|
| `combustion` | Charm of Combustion | while `burning`: damage x(1.3 + 0.1 power) | *A coal that never goes out. It wants company.* |
| `hotfeet` | Charm of Hot Feet | on a burning cell: speed x1.4 | *Goblin dancers wore them at the fire festival. They still wear them. They are still dancing.* |
| `immolation` | Charm of Immolation | kills: 20% x power chance the body bursts into flame | *Smells of pyres. Warm at night.* |
| `sun` | Charm of the Sun | all burning (everyone's) does +50% damage | *A sliver of the Engine's core. It hates shade.* |
| `respiration` | Charm of Respiration | gases cannot hurt you (as the armour runic) | *A clam shell that breathes for you. Polite. Damp.* |
| `wisps` | Charm of Wisps | every 60 s, a friendly will-o-wisp follows you 30 s (sets fires on enemies) | *Dead lights from the marsh, given a job.* |
| `thieving` | Charm of Thieving | 10% x power of hits steal an item from the target | *A monkey's paw. The monkey wants it back.* |
| `rodents` | Charm of Rodents | rats are your allies; every floor, 2 rats join you | *Squeaks when you are sad. The rats come to check.* |
| `impact` | Charm of Impact | thrown items: 15% x power chance to explode (power 3) | *Makes every pebble a promise.* |
| `reaction` | Charm of Reaction | hits: 5% x power chance the target explodes (power 2) | *Unstable, unstoppable, unwise.* |
| `vampirism` | Charm of Vampirism | kills heal 2 x power | *A fang on a string. It drinks first.* |
| `regeneration` | Charm of Regeneration | heal 0.2 per second, always | *A newt's heart that keeps beating, and keeps you beating.* |
| `stealth` | Charm of Stealth | you are 25% x power harder to notice | *A cat's whisker. The cat is still looking for it.* |
| `light` | Charm of Light | light radius +2 x power | *A firefly in amber. It forgives you.* |
| `awareness` | Charm of Awareness | traps and secret doors within 4 + 2 power m are revealed | *An eye that never closes. It does get tired.* |
| `wisdom` | Charm of Wisdom | wands recharge x(1 + 0.3 power) | *A Guild master's thumb bone. Still clever.* |
| `hunger` | Charm of Hunger | damage x1.4 while below 50% health | *Gnaws. On what, nobody can tell.* |
| `brewing` | Charm of Brewing | every floor, one random potion in your pack is copied | *Alchemist's ring of keys. Every key opens a bottle.* |
| `carnivore` | Charm of the Carnivore | raw meat gives `strong` 15 s and never nauseates | *Bone teeth. They are hungry for you.* |
| `shuffling` | Charm of Shuffling | when below 25% health, once per floor, everything in sight teleports at random | *Two dice in a bag. They are never still.* |

## 14. Shrine boons (pick 1 of 3 per shrine; MadCrawl's war traits) — task B9

Each floor has one shrine flavor room (`05-floors-and-machines.md`). Pray (E) to see 3 boons
from the `boons` bag; take one. Boons last the run. Charms can be OFFERED here for a fourth,
rarer option.

| Id | Name | Effect |
|---|---|---|
| `quickhands` | Quick Hands | throwing is instant and 30% farther |
| `quickstep` | Quickstep | speed x1.1, dodge Breath -40% |
| `bulk` | Bulk | +8 max health |
| `vampirism` | Vampirism | kills: 30% chance to heal 4 |
| `bloodlust` | Bloodlust | kill: `hasted` 3 s |
| `ghost` | Ghost | kill: `invisible` 3 s |
| `stress` | Stress | damage x1.3 below 30% health |
| `hothead` | Hothead | hits: 15% chance to ignite the target |
| `firepunch` | Fire Punch | kills heal 3 while you are burning |
| `fireforce` | Fire Force | killed enemies burst into flame |
| `flaming_feet` | Flaming Feet | speed x1.15 while burning |
| `hephaestus` | Hephaestus' Heat | damage x1.3 while burning |
| `thunderstep` | Thunderstep | after any teleport or blink, shock everything within 3 m (5 damage) |
| `tactical_retreat` | Tactical Retreat | kill: blink 4 m away from the nearest other enemy |
| `teleheal` | Teleheal | after any teleport, heal 5 |
| `sturdy` | Sturdy | cannot be knocked back or launched |
| `joykill` | Joykill | 10% of kills: +1 strength (max 3 per run) |
| `bombsquad` | Bomb Squad | explosions do not hurt you; bombs carry 2 more |
| `allmight` | All-Might | first 20 s of each floor: `strong` and `hasted` |
| `dragon_orb` | Dragon Orb | kill: one random good status for 6 s |
| `riposte` | Master Strike | ripostes deal x4 and refill Breath |
| `packleader` | Pack Leader | allies deal +30% and follow faster |

## 15. Synergies to make sure exist (test them by hand on the bot seed)

These are the "this is broken, I love it" combinations. Each must work by the rules alone.

| Build | Pieces | Why it feels broken |
|---|---|---|
| Walking inferno | Combustion + Hot Feet + Fire Immunity + Incineration drunk + Fire Force | you set yourself alight on purpose and win |
| Gas bomber | Respiration (charm or armour) + caustic/paralysis/confusion drunk at your feet | you are the grenade |
| Storm caller | Water wand + Lightning wand + leather armour (no conduct) + goblins in mail | everyone in the puddle fries but you |
| Rat king | Rodents + Plenty on rats + Pack Leader + Mutuality | an army that shares your pain |
| Chasm thrower | Beckoning + Descent potions + levitation splash + whip | enemies fall to the next floor... and wait for you there, hurt |
| Thief | Thieving + dagger backstabs + Stealth + Darkness | you leave every fight richer |
| Glass cannon | Hunger + Stress + a +6 maul | you play at one hit from death |
| Gardener | Vegetation + seeds + Haste splash + firebolt | you grow the fuel, then light it |
