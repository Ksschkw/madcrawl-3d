# 16. The bestiary: factions, scale, swarms and a living dungeon

Skills to invoke first: `godot-prompter:ai-navigation`, `godot-prompter:state-machine`,
`godot-prompter:godot-optimization` (crowds on the web), `godot-prompter:particles-vfx`.

Owner (2026-12-07): "you are thinking small with the enemies." `06-monsters-ai.md` lists
monsters one by one, each with a stat line. That is the floor, not the ceiling. This file is
the real bestiary, and it **supersedes the roster table in `06-monsters-ai.md` §5** (keep
06 for perception, states, abilities as data, mutations and allies).

Six ideas make the enemies big:

1. **Factions, not monsters.** Each enemy belongs to a society with territory, needs, ranks,
   crafts and enemies of its own. Floors are where factions collide; you arrive in the middle.
2. **Scale.** Some enemies are the size of rooms. Some are hundreds strong. Some move through
   floors.
3. **Enemies use the same toys as you.** Potions, wands, bombs, scrolls, traps, fire, chasms:
   from the same data tables, with the same rules.
4. **The dungeon lives without you.** Nests grow, corpses rise, factions raid each other,
   devourers eat and get stronger, the longer you stay the worse it gets.
5. **Families with depth.** Every family has a base kind, class variants, elites, named
   champions (nemesis) and a sovereign (a mini-boss). About 120 kinds in total, built from about
   30 families of parts and behaviours.
6. **Every enemy is a puzzle with several answers.** Each kind lists what it is weak to, what
   it does to the world, and what it does to the other factions.

## 1. Factions

`game/data/factions.gd`: `{id, name, acts, territory_rooms, relations, needs, crafts,
sovereign}`. Relations decide who fights whom on sight (`Creature.hostile_to`, exists).

| Faction | Acts | Lives in | Wants | Hates | Craft (what they build and use) |
|---|---|---|---|---|---|
| **Goblin Hordes** | I-II | warrens, camps, barracks | food, shiny things, captives, glory | ogres (and fears them), constructs, the Inquisition | traps, bombs, oil, siege engines, rope bridges, drums, stolen potions and wands |
| **Ogre Clans** | I-II | larders, cave halls, cookfire rooms | meat, a full pot | goblins who stopped serving them | cauldrons, nets, bone clubs, goblin servants |
| **Vermin** | I-III | nests, larders, sewers | anything edible | nothing; they eat everyone | nests, tunnels |
| **Beasts** | I-II | idylls, lakes, bogs | prey, territory | whatever is smaller | dens |
| **Guild Constructs** | II-III | works halls, archives, galleries | to keep doing their last order | anything "unauthorised" (everyone) | repairs, wards, alarms, cleaning, rebuilding walls |
| **The Drowned** | II | lakes, flooded halls, bogs | to pull things under | anything that floats | nets of weed, sunken shrines |
| **The Fungal Colony** | II | fungus groves, then anywhere it spreads | to spread | fire, everything alive (to infect it) | mycelium floors, spore pods, infected hosts |
| **The Dead** | II-III | crypts, the Lich's archive, battlefields | to be left alone, or to serve the Lich | the living, light | bone walls, grave traps |
| **The Hollow Court** | II-III | vat halls, the court | to keep the Engine running | the Lucid, the Inquisition, you | vats, mirrors, rites |
| **The Engine's Fire** | III | furnaces, lava works | heat | water, cold | slag, lava channels |
| **Rival Expeditions** | all | anywhere, moving down | loot, glory, to kill clones (the Inquisition) | depends on the party | the player's own items, classes and skills |
| **Strange Things** | any (rare) | anywhere | their own reasons | | mimicry, collecting, trading |

**Faction wars.** When two hostile groups meet, they fight (exists in spirit: goblins already
hate `people`). The player can start these wars on purpose: lure a goblin patrol into the ogre
larder, kick a construct into the goblin camp, drop a rat tide on the Inquisition. A floor's
**territory map** (each room tagged with its owning faction at generation) decides where
patrols walk and where fights start; it shows on the automap once seen (faction icons).

## 2. The families

★ = in the jam build. "Gimmick" is the one thing that makes it memorable. Numbers follow the
threat-point scale of `11-balance.md` §3 (write each kind's row there when building it).

### Goblin Hordes (★ core of act I)

| Kind | Job | Gimmick |
|---|---|---|
| ★ grunt | fodder | cowardly, carries a torch 35% (exists) |
| ★ shieldbearer | shield | locks shields with neighbours: two side by side block 95% |
| ★ spearman | reach | holds doorways; braces vs charges |
| ★ archer | shooter | dips arrows in fire from a brazier when one is near |
| ★ pyromaniac (MadCrawl class) | caster | throws fire flasks; immune to burning; laughs while things burn |
| ★ bomber (MadCrawl class) | bomber | throws powder kegs with 3 s fuses (kick them back); blows itself up when cornered |
| ★ conjurer | caster | spectral blades (exists in plan) |
| ★ mystic | support | shields allies |
| ★ scout (MadCrawl class) | skirmisher | fast, runs to raise the alarm at the drum post |
| ★ berserker (MadCrawl class) | brute (small) | never flees, x1.5 damage below half health |
| zapper (MadCrawl class) | caster | carries a real wand from the wand table (it can be looted) |
| scribe (MadCrawl class) | caster | reads scrolls from the scroll table at you: aggravate, summon, teleportation |
| ★ **engineer** | support | builds during the fight: a barricade (25 s), a ballista (40 s, then a goblin mans it), a spike trap; repairs broken stuff |
| **rat rider** | skirmisher | a goblin on a giant rat: fast charges; kill the rat and the goblin is on foot and furious |
| **boar rider** | brute | charges in a line, tramples, knockdown |
| ★ totem | support | hastes goblins near it |
| drummer | support | war drums: goblins in earshot `strong`; the drum is a breakable object |
| **ballista crew** | shooter | a 2-goblin siege bolt thrower: 12 damage, pierces, knocks over barricades; turn it around and use it yourself (E) |
| **War-Boiler** | sovereign | the act I boss (`15-bosses.md` §2), also a rarer mini-boss on floors 4-5 |
| warchief, captains | champions | the nemesis ranks (`07-nemesis.md`) |

### Ogre Clans (★ act I-II)

| Kind | Job | Gimmick |
|---|---|---|
| ★ ogre | brute | exists |
| ★ ogre cook | brute + caster | stands by a cauldron: throws creatures into it (including goblins, rats, you: 4 damage/s until you climb out); the soup heals ogres who drink it; tip the cauldron over: scalding water flood |
| ogre hunter | grappler | throws nets (stuck), carries a spear; hunts beasts across the floor |
| ogre mother | brute + support | protects ogrelings: hit an ogreling and she berserks |
| ogrelings | fodder | small, clumsy, steal food; grow into ogres if the floor lasts long enough (§5) |
| ★ ogre shaman | caster | lightning, summons ogres |
| **Ogre Warband** | sovereign | mini-boss (`15-bosses.md` §4) |

### Vermin and swarms (★ act I-III)

| Kind | Job | Gimmick |
|---|---|---|
| ★ rat | swarmer | exists; eats dropped food and corpses |
| ★ **rat tide** | swarm | not a creature: a **swarm field** (§3) of hundreds of rats flowing through corridors toward food and warmth. Fire stops it, water drowns its edge, a door holds it 10 s, a thrown ration turns it |
| **rat king** | sovereign | a knot of rats tied by their tails: rolls, bites, splits into a tide when killed |
| roach swarm | swarm | a field that eats items lying on the floor (scrolls first) |
| ★ vampire bat | skirmisher | erratic flight, drains |
| bat cloud | swarm | a field of bats in the air: blinds (`blind` while inside), put out torches |
| leech bed | swarm | a field in water: `poisoned`, drains health |
| giant snail | brute (slow) | leaves a slime trail (slippery surface); shell immune from the front |
| ★ centipede | fodder | weakens |
| rhino beetle | brute | charges, flips you (knockdown) |

### Beasts (★ act I-II)

| Kind | Job | Gimmick |
|---|---|---|
| ★ jackal | swarmer | packs of 3-5; they circle and bite from behind |
| wolf | skirmisher | a pack leader howls: other packs on the floor come |
| boar | brute | charge; goblins ride them |
| bear | brute | hibernates in dens; huge, slow to wake, loot in its den |
| cave lizard | ambusher | clings to ceilings, drops on you |
| ★ monkey | thief | steals and runs to its den |
| raccoon (MadCrawl) | thief | steals food, opens unlocked chests before you do |
| snapping turtle (MadCrawl) | shield | shell immune from the front; flip it with a kick from the side |
| elephant / mega elephant (MadCrawl) | brute / sovereign | the drowned caverns' giants: stampede through rooms, trumpet stuns |
| juggernaut beetle (MadCrawl) | sovereign | charges through walls (mini-boss) |
| chicken, rooster | none | exists; the rooster attacks anything that touches a hen |

### Guild Constructs (★ act II-III: the steampunk heart of the bestiary)

Constructs are brass, steam and rune-work, still following the Guild's last orders. Rules for
the whole family: immune to poison, gas and fear; **lightning overloads them** (stunned 2 s and
x2 damage); water rusts them (`slowed` while wet); they run down: each has a **wind-up key**
on its back, a hit there (from behind) stuns it 4 s; **repair drones** fix them.

| Kind | Job | Gimmick |
|---|---|---|
| ★ brass sentry | shooter | patrols a fixed loop with a lantern eye; on sight it rings an alarm bell and fires a steam bolt |
| ★ clockwork hound | swarmer | packs of 2-3; fast; follow the sound of your armour |
| ★ gear spider | grappler | strings tripwires across corridors (an alarm or a falling cage); climbs walls |
| ★ repair drone | support | small hovering thing that fixes constructs (+10%/s); kill it first; it flees from you |
| ★ lamplighter | support | lights the room's lamps (more light: you are easier to see); kill it to keep the dark |
| sweeper | thief | cleans the floor: picks up every item lying around and carries it to the bin room; follow it to the bin (lots of loot) |
| automaton knight | skirmisher | fights with the Knight's moveset (yours): parries, ripostes; its tells are yours |
| steam golem | juggernaut | vents scalding STEAM every 10 s; only vulnerable while venting |
| ward pylon | support | a shield dome over constructs near it; lightning or a hammer breaks it |
| bell tower | support | a static alarm: when rung, every construct on the floor hunts the ringer's target |
| battle statue (MadCrawl) | sovereign | mini-boss (`15-bosses.md` §4) |
| sentinel | support | invulnerable crystal buffing constructs (06 roster) |
| Engine Golem | sovereign | mini-boss |

### The Drowned (★ act II)

| Kind | Job | Gimmick |
|---|---|---|
| ★ eel | ambusher | submerges to heal |
| ★ bog monster | grappler | hides in mud |
| ★ drowned diver | brute | a dead Engine worker in a brass diving suit, walking on the lake bed; grabs and walks you into deep water; the helmet cracks (fire inside: it boils) |
| frog-folk acolyte | caster | a toad cult (`art_04` reference has them): croaking chant buffs the drowned; leaps 6 m |
| frog-folk spearman | reach | leaps in, stabs, leaps out |
| naga | skirmisher | fast in water, slow on land |
| jellyfish light | ambusher | floating glow in dark water: touch shocks (and it lights the water: lightning conducts) |
| kraken | grappler | deep water only; tentacles |
| **Drowned Horror** | sovereign | act II boss |

### The Fungal Colony (act II, spreads)

The colony is a living terrain. A `fungus` surface (`04-world-sim.md` §3, add `S.FUNGUS`)
spreads 1 cell every 6 s from **mycelium nodes**; creatures standing on it slowly get the
`infected` status (hallucinating spores; at full infection a monster becomes a colony host).

| Kind | Job | Gimmick |
|---|---|---|
| ★ shroom trooper (MadCrawl) | fodder | marches in lines; bursts into spores when killed |
| puffball | bomber | confusion gas when touched |
| mycelium node | support | spawns troopers every 30 s; burn it |
| **infected host** | any | any creature (goblin, ogre, jackal) fully infected: mushrooms on its head, purple eyes, fights for the colony with its old moves |
| spore walker | caster | throws spore pods (infection splash) |
| **Colony Heart** | sovereign | a pulsing mass in the deepest grove; kill it and every node on the floor dies |

### The Dead (act II-III)

| Kind | Job | Gimmick |
|---|---|---|
| ★ skeleton | fodder | reassembles 8 s after "death" unless smashed with a blunt weapon or burned |
| ★ zombie | brute | nausea aura (06) |
| ghoul | devourer | eats corpses to heal and grow (§5) |
| ★ wraith | skirmisher | flees and returns (06) |
| phantom | skirmisher | invisible |
| bone pile | trap | rises as a skeleton when you walk past |
| crypt keeper | support | rings a bell that raises every corpse in the room |
| **the Lich** | sovereign | act II boss (`15-bosses.md` §3) |
| vampire, vampire lord | sovereign | mini-bosses |

### The Hollow Court (act II-III)

| Kind | Job | Gimmick |
|---|---|---|
| ★ Hollow | any | your past clones (`07-nemesis.md` §4) |
| **vat-spawn** | swarmer | half-grown clones crawling out of broken vats: fast, fragile, horrifying; they come in tens |
| Hollow knight | shield | the Court's guard in the Knight's ceremonial armour; fights in pairs |
| Hollow choir | support | sings: Hollows in earshot regenerate; their song lowers your light radius |
| mirror Hollow | skirmisher | copies the last 5 things you did, a second later (it parries if you parried, throws what you threw) |
| **the Abortive** | sovereign | a giant fused mass of many failed Knights: many arms, many helmets, many weapons; each limb is one of your past clones' weapons; cut limbs off one by one |
| the First Hollow | sovereign | final boss |

### The Engine's Fire (act III)

| Kind | Job | Gimmick |
|---|---|---|
| salamander | brute | lives in lava (06) |
| flamedancer | caster | (06) |
| furnace imp | thief | steals and dives into lava with it (it comes back out when it cools) |
| cinder bat | swarm | a field of burning bats: lights what it passes |
| slag golem | juggernaut | made of cooling slag: hit it with water or cold to make it brittle |
| magma eel (gBrogue) | ambusher | in lava channels |
| ifrit | sovereign | a fire genie, bound; free it (legendary ally) or fight it |
| dragon | sovereign | mini-boss |

### Rival Expeditions (all acts) — the player's systems, turned on you

Parties of 2-4 humans (people built with `RiderAvatar`, hatted, eyes only) descending through
the same floors. **They use the player's rules:** a class kit (the Brute, Sneak, Hedge-Wizard,
Gardener kits of `08-story-hub-meta.md` §7), real items from the item tables (they drink
healing potions, throw fire, zap wands, read scrolls), skills from the tree
(`14-levels-skills.md`), and they solve machines (they may have taken the vault before you
arrive, or triggered its trap and died in it: their bones and loot are yours).

| Party | Wants | Toward you |
|---|---|---|
| **The Inquisition of the Sun** | to burn the Engine and every clone | hunts you; immune to fear; carries holy water (water potions that hurt Hollows); fire everywhere |
| **Treasure hunters** | loot | neutral if you leave them alone; race you to the vaults; can be paid, robbed or hired (an ally party for 1 floor, 60 gold) |
| **Rogue Lucid** | a clone who ran away from the hub | trades knowledge (identifies an item for gold), or wants your gear |
| **Guild remnant** | the Guild's secrets | wants scrolls; will buy them; casts like a scribe |

Named rival adventurers are nemesis records with `species: "adventurer"`: they remember
you, gain levels and items across runs, and can become friends or enemies for good.

### Strange Things (rare, any act)

| Kind | Gimmick |
|---|---|
| ★ mimic | a chest (exists); also **item mimics** (a potion on the floor that bites when picked up) and **door mimics** |
| the Collector | a tall, polite thing in a top hat that walks the floor taking one item from each room; it trades (any item for any of its collection, once); attack it and it takes something of yours and teleports |
| the Wanderer | sells cursed items at good prices, buys your bad ones |
| phase spider | blinks through walls |
| gelatinous cube | engulfs (the Great Cube boss's small cousins) |
| beholder | mini-boss (wand-beam eyes) |
| the Watcher | a floor modifier: the walls have eyes; while any eye sees you, monsters on the floor know where you are; put the eyes out (darts) |

## 3. Swarms: hundreds of creatures, cheaply

A swarm is not hundreds of `Creature`s. It is a **field** on the sim grid, like gas
(`04-world-sim.md` §2): `swarm_kind: PackedByteArray`, `swarm: PackedFloat32Array` (density
0..1). It is stepped in `GridSim._tick()` at 5 Hz:

- it flows toward its **attractor** (food, warmth, light, or the player when hungry), moving a
  share of each cell's density to the neighbour with the best attractor value (a Dijkstra map
  toward the attractor, recomputed every 2 s, only inside the dirty rectangle);
- it does its effect to anything standing in it (rats bite 0.3/tick per 0.5 density; bats
  blind; leeches drain; roaches eat items lying in it);
- fire and explosions **kill density** (fire cells set it to 0; explosions clear their radius
  and fling burning rat instances for show); water kills rat density at its edge; doors block
  it (closed doors) but it pushes through a wooden door in 10 s; cold slows it.

**Drawing:** a `MultiMesh` of up to 300 little rat models (`Look.bake` of 4 parts), placed in
cells by density with jitter and wobble, facing the flow. Far cells draw fewer. That is one
draw call for a tide of rats.

Swarms are where "wait, this would be insane" moments come from: lure a rat tide into the
goblin camp with a ration, burn the tide in the methane room, freeze the leech bed.

## 4. Scale: things the size of rooms

| Colossus | Where | What it is | How to deal with it |
|---|---|---|---|
| **The Sleeping Behemoth** | act II lake cavern | a cave turtle so big its shell is a hill in the room (grass and a shrine on top). Walk on it. Wake it (noise, fire) and the room's hill stands up and walks, shaking the floor | let it sleep; ride it across the lake; or wake it into the goblin camp next door |
| **The Tunnel Wyrm** | crosses acts I-II | an underworm the length of a train. Every 90 s on its floor it bursts through walls in a straight line, **carving a new tunnel** (map cells become floor, rubble falls) and dives through the floor to the next level, leaving a chasm | stay out of its line (the ground shakes and dust falls first); use its tunnels as shortcuts; lure monsters into its path |
| **The Iron Walker** | act I-II long hall | the goblins' walking fortress: a War-Boiler the size of a house with goblins on its decks, ballistas and a cookfire; it walks up and down a long hall | climb aboard (ladders on its legs) and sabotage the boiler from inside; or stay out of the hall |
| **The Abortive** | act III | (above) a sovereign of fused clones | |

Colossi are built from the boss framework (`15-bosses.md` J1) and the map cell edits that
dynamic chasms already use (`04-world-sim.md` §10). The wyrm's tunnel carving uses the same
"cells change, view patches" path as burning doors: mark cells FLOOR, spawn rubble, and lay a
dark decal strip; the cave mesh does not need rebuilding (the tunnel reads as a rough cut with
rubble walls made of instanced rock props).

## 5. The living dungeon

The dungeon changes while you are in it. A floor has a **clock** (`main.floor_time`); these
run on it, at 1 Hz or slower, never per frame:

| Process | Rule |
|---|---|
| **Nests grow** | spider egg sacs hatch at 3 min (5-8 spiderlings); rat nests add a little tide density every 30 s; mycelium spreads; ogrelings become ogres at 6 min |
| **Corpses rise** | in act II-III, an unburned corpse has 20% chance to rise as a skeleton or ghoul at 2 min; on the Lich's floor, 60% |
| **Devourers grow** | ghouls, oozes and rats eat corpses: each meal +20% health and size, and **they take one ability of what they ate** (a ghoul that eats a goblin pyromaniac throws fire). Brogue's ally absorption, given to the monsters |
| **Raids** | once per floor in act I-II, a war party (6-10) of one faction marches on another faction's rooms; the fight happens whether you watch or not; the winners hold the room and the loot |
| **Migrations** | a herd (boars, jackals, beasts of act II) stampedes through the floor along a corridor route at 4 min |
| **Hunts** | ogre hunters chase a beast across the floor; the beast runs through rooms, dragging the hunt with it |
| **Escalation** | the longer the floor clock runs, the bigger the wandering spawns (`06-monsters-ai.md` §3) |
| **Following you down** | monsters hunting you within 8 m of the stairs when you take them come down after you (Brogue) |

Every one of these makes noise and shows on the automap as it happens (a faction icon moving
on the map spell), so the player can watch, avoid or exploit it.

## 6. Enemies use items

Every humanoid faction (goblins, ogres, rivals, Hollows, the Inquisition) can carry items from
the same tables as the player, drawn from the floor's loot bags when they spawn (a goblin
pyromaniac gets fire flasks; a zapper gets a real wand). They **use** them with simple rules:

| Item | When they use it |
|---|---|
| healing potion | below 40% health, out of melee |
| malevolent potion | thrown at the player when at range and the splash would not hit friends |
| unknown potion | drunk when desperate (below 25%): its real effect applies, which can be wonderful for you |
| wand | zapped at the player when in sight, until out of charges |
| scroll | read when hunting (aggravate, summon, teleportation are the useful ones for them) |
| bomb | thrown at groups of 2+ enemies (including other factions) |
| food | eaten when hurt and safe; thrown at beasts to distract them |

Everything they carry drops when they die. Enemies that used an unknown item in your view
identify it for you.

## 7. Performance on the web

- **Active AI budget:** at most 40 creatures think at full rate (those within 35 m or hunting).
  Others think at 1 Hz and do not animate when not visible (`Fov.near_visible`, exists).
- Swarms are fields (§3), never creatures. Colossi are one creature each.
- Creature count per floor: about 30-50 plus swarms. Faction processes (§5) run at 1 Hz.
- Every new kind is a data row plus, if needed, one ability (`06-monsters-ai.md` §4). Placeholder
  looks stay 3-8 `Look.part`s (eyes only on faces, `13-art-direction.md` §4).

## 8. Tasks

| # | Task | Done when |
|---|---|---|
| K1 | Factions, relations, territory per room, faction wars | `--factiontest`: a goblin patrol and an ogre meet and fight; territories show on the automap |
| K2 | Goblin Hordes full family incl. engineer, riders, ballista crew; Ogre Clans with the cook's cauldron | each kind spawns from encounter cards and does its gimmick in `--lineup` |
| K3 | Swarm fields (rat tide first), drawing, fire and water interactions | `tools/test_rules.gd` rows for swarms; a tide of 200 rats keeps `?bench` within 1 ms |
| K4 | Guild Constructs family (sentry, hound, gear spider, repair drone, lamplighter first) | lightning overload and the wind-up key work |
| K5 | Enemies use items | a goblin drinks a healing potion and zaps a wand in `--combattest` |
| K6 | The living dungeon processes (nests, corpses rising, devourers, raids, following down) | `--livingtest`: a floor left alone for 8 minutes changes as the table says |
| K7 | The Drowned, the Fungal Colony, the Dead, the Hollow Court families | per act, with `test_gen` counting each family |
| K8 | Rival expeditions | a party descends, loots a vault and fights goblins on its own |
| K9 | Colossi: Tunnel Wyrm, Sleeping Behemoth, Iron Walker | each runs in its own test flag |
| K10 | Strange Things | each appears via its floor modifier or rare spawn |

Jam build (M4): K1, K2, K3 (rat tide), K4 (first five constructs), K5. After the jam: K6-K10.
