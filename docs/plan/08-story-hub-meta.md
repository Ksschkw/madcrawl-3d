# 08. Story, bones, the hub, lore, meta-progression, the economy

Skills to invoke first: `godot-prompter:dialogue-system`, `godot-prompter:save-load`,
`godot-prompter:scene-organization`, the project skill `roguelike` (meta-progression rules:
new options before flat boosts).

## 1. The story, told in pieces

**What happened.** The Wizards' Guild built the **Sun-Engine** deep under the kingdom to keep
its greatest hero, **the Knight**, alive forever: when he fell, the Engine grew him again in a
glass vat. It worked once. Then the Engine kept going. It grew him again and again, each copy
a little more wrong. Copies that woke wrong became **Hollows**: they wander the works with the
habits of whoever they were and no one inside. Copies that woke clear call themselves **the
Lucid**; a handful live in the vat room at the top of the shaft. The Guild fell silent long
ago. Goblins moved into the upper works and made it theirs. Down at the bottom, the **First
Hollow**, the first copy that woke wrong, sits in the Hollow Court and keeps the Engine
running, because it is the only thing it remembers how to want.

**Who you are.** Clone number N. Each death is the end of one clone; the Engine grows the
next and the Lucid wake it. The dead clone's corpse, gear and failures stay in the dungeon
(bones and Hollows). Nobody explains this at the start: the first death does, through the hub.

**Your goal.** Reach the Sun-Engine (floor 8), get past the First Hollow, and decide what to
do with the Engine. **One ending in the jam build** ("Bank the fire": the Engine stops; no
more clones; you are the last). A second ending when all 90 fragments are found ("Wake the
Knight": the original's memory, pieced from fragments, lets you finish what he started) is
task E4.

**Tone.** The place is grim; the people are ridiculous. The Lucid bicker about the kettle.
The goblins have a festival calendar. The Hollows are sad and dangerous. Item text and lore
fragments carry the history; nothing is told in cutscenes (owner: "bite-sized clues tied to
biomes, bosses, items, or death conditions").

## 2. The First Hollow (floor 8 boss)

It wears the Knight's original armour (a big, ornate placeholder: plate parts, a crown-helm,
a fur mantle). It fights with **the three most-used builds of your past clones** from
`Profile.clones` (top habits): phase 1 uses the most common (e.g. melee with your favourite
weapon's moveset), phase 2 at 66% adds the second (e.g. firebolts), phase 3 at 33% the third
(e.g. summoned rats) and calls 2 Hollows of your past clones. If you have fewer than 3 past
clones, fill with melee, fire, gas. On death it says one line built from your history ("You
died forty times to learn this. So did I.").

The full fight is now three phases with the Sun-Engine itself and a collapsing arena:
**`15-bosses.md` §5 is the spec**; this section only describes who the First Hollow is.

## 3. Death, bones and the death screen — task D6

**When the player dies:**

1. The `death` mood (`13-art-direction.md` §6) freezes the world into a grey ink comic panel.
2. Record the clone in `Profile.clones` (`01-architecture.md` §7): number, depth, cause in
   words ("burned by Grik the Ankle-Biter's firebolt"), killer nemesis id or kind, position,
   build (weapon, armour, top 3 items used, habit counts), time, seed.
3. Nemesis updates (`07-nemesis.md` §5): looting, promotion, epithet.
4. **Bones:** store `{depth, pos, items (60% of your pack, one random item cursed: -1 enchant
   and a bad runic), note}` in `Profile.bones` (keep the last 5). In a later run, when a floor
   of that depth is built, 50% chance per stored bones (max one per floor): place the corpse in
   a room of the same act at the nearest walkable spot to `pos`, as a `bones` flavor room
   (`05-floors-and-machines.md` §8): a skeleton in your armour (placeholder: your armour model
   on a heap of bone balls), your items lying around it, and **your Hollow** guarding it
   (`07-nemesis.md` §4) if that clone has a Hollow record. Taking the items removes those bones.
5. **The note** (owner: "some runs, the previous you left a message"): 40% of bones have a
   `lore_note` item with last words built from the death:

   | Cause | Note template |
   |---|---|
   | fire | "Do not trust the {potion colour} one. It burns." |
   | named killer | "{name} has my {item}. Watch his left side." |
   | fall | "The floor gives near the {room kind}. I found out." |
   | gas | "Hold your breath in the {room kind}. I didn't." |
   | ally | "{ally name} was not my friend." |
   | starvation of health (bleed, poison) | "Pack more red bottles than you think." |
   | other | "{depth} floors. Tell the Lucid I tried." |

   `{potion colour}` uses the **current** run's appearance of the potion that killed the old
   clone, if it is known to the profile (so the note is a real, if odd, hint).

**Death screen** (Paper family, `02-ui-inventory-radial.md` §8), as a comic page of 3-4 panels
that slide in one after the other (0.25 s each):

1. "CLONE #N" in Bangers, the cause in words, depth and time, the seed (small).
2. **What it changed:** "Grik took your axe. He is a captain now." / "The goblins learned
   Fireproof." / "Your Hollow walks floor 3."
3. **What you kept:** lore fragments found this run, Sunshards earned, unlocks.
4. Buttons: **Wake the next clone** (to the hub), Archive, Title.

## 4. Hollows

Defined in `07-nemesis.md` §4. Placement: from floor 4, 1-2 Hollows per floor drawn from
`Profile.nemeses` with `species: hollow` (prefer the most recent clones and those with high
grudge), plus the bones guardian. Killing a Hollow: one of its items, a memory fragment
(category Hollows in §6, in order), +1 Sunshard.

## 5. The hub: the vat room — task D7

A small hand-built scene `hub/hub.tscn`, reached after death and from the title. It is the
first place you see as each new clone: you wake in a vat (camera starts low inside a glass
cylinder, the glass slides down, a Lucid says the line for this death).

Layout (built from `Look.part` and the steampunk prop builders of `13-art-direction.md` §3):
a round brass chamber, 16 m across, warm light; a ring of vats (one cracked open: yours);
three NPC stations; a **banner wall** with the standards of dead warchiefs and the names of
killed nemeses (`07-nemesis.md` §9); the **archive desk**; the **lift** down to floor 1 (walk
in and pull the lever: a new run starts).

### The three Lucid (people built with `RiderAvatar` as `Person`s, hatted, faces with eyes only)

| NPC | Station | Does |
|---|---|---|
| **Mother Brass**, quartermaster, a Lucid in a welding mask who has been awake longest and runs the place on spite and tea | the stores | spends Sunshards on unlocks (§7); comments on your gear and your deaths by item |
| **The Archivist**, a nervous Lucid in a tall gear-hat buried in paper | the archive desk | opens the Archive (lore, bestiary, items, clones), the "who's after me" board, and **Archivist's notes** (§7) |
| **Chaplain Wick**, keeper of the little Engine shrine, a Lucid in a candle-crowned hood who is sure the Engine is a god and is cheerful about it | the shrine | the Decay ladder after the first win; one starting blessing per run (a weak boon, unlocked); reacts to how you died |

Later NPCs (task E4, unlocked by fragments): **the Cook** (food unlocks), **a freed goblin**
(if you spare and free a named goblin three times: it moves in and gossips about the nemesis
roster), **a Lucid you freed from a pod** (each freed captive Lucid may appear in the hub).

### Hub talk (Hades-style: every death unlocks a short scene)

`game/data/hub_lines.gd`: a list of lines, each with conditions and a priority. On entering
the hub, each NPC picks its highest-priority line whose conditions hold and which has not
been seen (`Profile.hub.seen`). Lines are 1-3 sentences. Conditions read the last clone's
record and the profile:

| Condition keys | Examples |
|---|---|
| `deaths` (>=, ==), `first_death` | total clones |
| `cause_kind` | fire, fall, gas, melee, named, ally, boss, trap, explosion |
| `killer_kind`, `killer_named` | goblin, ogre, a specific nemesis rank |
| `depth` (==, >=), `best_depth` | |
| `streak_same_cause` | died to fire 3 times in a row |
| `freed_lucid`, `killed_lucid`, `spared` counts | what you did to their friends |
| `won` | |
| `fragment` | a fragment id is found |

Write at least 60 lines for the jam build (20 per NPC), 150 later. Examples to set the voice:

| NPC | Condition | Line |
|---|---|---|
| Mother Brass | first_death | "There you are. Don't touch the kettle, it's older than you. Everything is older than you." |
| Mother Brass | cause fire, streak 2 | "You smell like the last one. And the one before. Try the wet cloak, love. Or don't, I'm not your mother. I'm everyone's mother. It's complicated." |
| Mother Brass | killer_named, rank captain | "{killer} came by the lift shaft last night shouting your number. He's wearing your boots. They look better on him." |
| Archivist | depth >= 4, first time | "The Drowned Works! I have eleven pages on the Drowned Works. Ten are water damage." |
| Archivist | cause gas | "Clinically: you breathed. I've written it down as 'breathed'." |
| Archivist | fragment fr_engine_12 | "You found the founding plate. Do you know what this means? Neither do I. Isn't it wonderful?" |
| Chaplain Wick | deaths == 10 | "Ten! The Engine loves you very much. It keeps making more of you, see." |
| Chaplain Wick | killed_lucid >= 1 | "One of ours didn't come back up. The Engine forgives. I'm still deciding." |
| Chaplain Wick | cause fall | "Down is the holy direction. You were just early." |
| any | won | the post-win scene (3 lines per NPC) |

Talk UI: hub talk options appear in a Spell circle (`02-ui-inventory-radial.md` §0), the NPC
speaks in a babble balloon with the text and the babble voice (exists: `ui/babble.gd`).

## 6. Lore fragments: 90 pieces — tasks D8 (first 40) and E4 (the rest)

The **fragment tracker** (owner: "progress is visible even when a run goes badly") is the
Archive's Fragments tab: 90 slots in 9 categories, found ones show title and text, unfound
show their trigger as a hint once you are close ("Found on floor 5 or deeper").

Delivery: lore notes on the floor (read), **lore altars** (`05` §7: the choice between this
fragment and a power item), Hollow kills (memories), bosses, nemesis events, deaths,
identifying items, solving machines, hub milestones. Each fragment is data in
`game/data/lore.gd`: `{id, cat, title, trigger: {kind, value}, text}`. Triggers fire from `Bus`
signals; a found fragment shows a toast and +1 Sunshard. Jam build: the first 40 (marked ★).

### The Engine (12)

| Id | Trigger | Title | Text |
|---|---|---|---|
| ★ fr_engine_01 | first floor entered | The Shaft | "Every floor down is warmer. The Lucid say the Engine breathes. The goblins say it snores." |
| ★ fr_engine_02 | first vat seen (act III) or hub first visit | Vat Glass | "The glass is thick enough to stop a sword and thin enough to watch through. Someone wanted to watch." |
| ★ fr_engine_03 | depth 4 | Pressure Notes | "Gauge 7 reads 'too much'. Gauge 8 reads 'still too much'. Gauge 9 has been removed by request." |
| ★ fr_engine_04 | lore note, act II | Maintenance Log | "Day 3,112: fed the Engine. Day 3,113: the Engine fed itself. Day 3,114: we stopped writing days." |
| fr_engine_05 | first steam vent burns you | The Breath | "The vents exhale every forty heartbeats. The old engineers timed their prayers to it." |
| fr_engine_06 | depth 7 | The Court | "The First Hollow holds court in the furnace hall. Its subjects are its own reflections." |
| ★ fr_engine_07 | first Hollow killed | Rendering | "When a copy fails, the Engine does not waste it. It sends it walking." |
| fr_engine_08 | lore altar, act III | The Sun | "It is not a sun. It is a furnace the Guild named after a sun because furnaces do not get funding." |
| fr_engine_09 | win | Banked | "The fire sinks. The vats go dark one by one, like a town at night." |
| fr_engine_10 | 20 deaths | Throughput | "The Engine has made you {deaths} times this year. It has never asked if you wanted it to." |
| fr_engine_11 | scroll of recharging identified | Spark Theory | "The Guild powered the Engine with lightning, then with oil, then with clones. Each worked. Each cost more." |
| fr_engine_12 | lore altar, floor 8 | The Founding Plate | "'For the Knight, who must not be lost.' Beneath, scratched later: 'He has been lost. Many times.'" |

### The Knight (12)

| Id | Trigger | Title | Text |
|---|---|---|---|
| ★ fr_knight_01 | first death | Clone #1 | "You were not the first. You will not be the last. That is the first thing every clone learns, usually lying down." |
| ★ fr_knight_02 | broadsword found | His Pattern | "The Knight's sword was a broadsword, plain, nicked. Every clone's hand closes around one like it remembers." |
| ★ fr_knight_03 | rapier found | Sunday Fencing | "He let the Master of Coin win every Sunday. Kindness or politics. The Lucid argue about it." |
| fr_knight_04 | depth 6 | The Last Charge | "He fell at the Bridge of Teeth holding it alone for a night. The Guild had the Engine ready by morning." |
| ★ fr_knight_05 | 5 deaths | A Familiar Ache | "Your left knee aches before rain. There is no rain down here. It is his knee." |
| fr_knight_06 | lore altar, act II | The Oath | "'I will not leave while anyone needs me.' The Engine took him at his word." |
| fr_knight_07 | plate armour worn | His Armour | "Too big in the shoulders. He was broader. Or proud. The smiths never said which." |
| fr_knight_08 | win | Who Remembers | "The Knight is a song in the kingdom above. Down here he is a queue." |
| fr_knight_09 | First Hollow seen | Face to Face | "It has your stance. It has his crown. It has nobody's eyes." |
| fr_knight_10 | 50 deaths | Practice | "Fifty lives. He only had the one, and he spent it well." |
| fr_knight_11 | all 4 hub lines of a Lucid seen | The Lucid's Guess | "Mother Brass thinks the Knight would have smashed the Engine on day one. 'He was like that. Rude to machines.'" |
| fr_knight_12 | all other Knight fragments | His Name | "The Lucid never say it. It is carved inside every helmet in the vat room, and worn smooth by thumbs." |

### The Wizards' Guild (12)

| Id | Trigger | Title | Text |
|---|---|---|---|
| ★ fr_guild_01 | first wand identified | Practice Wand | "Guild students learned on firebolt wands. The library was rebuilt four times." |
| ★ fr_guild_02 | first scroll read | Paper Work | "The Guild wrote its magic down so anyone could use it. Then it was surprised when anyone did." |
| ★ fr_guild_03 | first potion identified | The Brewery | "Potions were brewed in the vats' runoff. The Guild called this efficiency. The brewers called it something else." |
| fr_guild_04 | wand of healing identified | A Hundred Failures | "Ninety-nine poison wands, then one healing wand. They kept the poison ones. Waste not." |
| ★ fr_guild_05 | archive_ruin room entered | The Stacks | "Shelves to the ceiling, ladders to the shelves, and a note: 'Do NOT read aloud.'" |
| fr_guild_06 | polymorph identified | The Toad Master | "Master Ribbet tested the polymorph wand on himself. He is still in the Guild's records as 'on leave'." |
| fr_guild_07 | lore note, act II | Minutes | "Motion to stop the Engine: defeated, 4 to 3. Motion to stop asking: carried, 7 to 0." |
| fr_guild_08 | scroll of fear read | Banned | "Three kingdoms banned the fear scroll. The Guild sold it to the fourth." |
| fr_guild_09 | depth 7 | The Silence | "The Guild did not die. It stopped answering. The Lucid are not sure which is worse." |
| fr_guild_10 | wand affix 'mad' found | Experimental | "Mad wands were sold at a discount. The discount was the experiment." |
| fr_guild_11 | lore altar, act III | The Last Master | "The last Guild master asked the Engine to grow her too. It said no. It only knows one shape." |
| fr_guild_12 | all wands identified ever | Catalogue | "Twenty-two wands. The Guild planned forty. The other eighteen are why there is no Guild." |

### The goblins (12)

| Id | Trigger | Title | Text |
|---|---|---|---|
| ★ fr_gob_01 | first goblin killed | Squatters | "The goblins came for the warmth and stayed for the screaming. They mean their own." |
| ★ fr_gob_02 | first goblin camp entered | Calendar | "A wall painted with days. Forty are holidays. The rest are 'small holidays'." |
| ★ fr_gob_03 | first named goblin met | Names | "A goblin earns a name by doing one thing well. Usually that thing is you." |
| ★ fr_gob_04 | first captain killed | The Standard | "A captain without a standard is a goblin. A goblin with a standard is a problem." |
| ★ fr_gob_05 | warchief killed | Drums | "The war drums are vat lids. The goblins think the Engine likes the beat. It might." |
| fr_gob_06 | festival entered | Feast Day | "They roast what they catch and sing what they can't. Tonight they sing about you." |
| ★ fr_gob_07 | a goblin surrenders | Begging | "Goblins beg loudly and in detail. This one lists its children. It has none. It lists them anyway." |
| fr_gob_08 | spare 3 goblins | Debts | "A spared goblin owes a life. Goblins are very bad at debts and very good at remembering them." |
| ★ fr_gob_09 | a nemesis learns a counter | They Watch | "They copy what works. You are what works." |
| fr_gob_10 | goblin worshipping a Hollow seen | New Gods | "They found a Hollow that would not die and built it a hat. Now it is a god. The hat helped." |
| fr_gob_11 | power struggle seen | Succession | "Goblin law of succession: whoever is standing." |
| fr_gob_12 | all goblin fragments | Their Song | "'Down where it's warm, where the big pot hums, we'll eat the shiny man when he comes.' You are the shiny man." |

### The Hollows (10)

| Id | Trigger | Title | Text |
|---|---|---|---|
| ★ fr_hol_01 | first Hollow killed | Memory: Clone #{n} | "A memory, not yours: the taste of {their cause of death}." |
| ★ fr_hol_02 | second Hollow killed | Memory: Habit | "It still {their top habit}. It does not know why. Neither did you." |
| ★ fr_hol_03 | your own Hollow killed | Memory: Yourself | "You killed the last you. It was easier than it should have been." |
| fr_hol_04 | Hollow captain killed | Memory: Command | "Even hollow, he led. The goblins followed something in him. So do you." |
| fr_hol_05 | 10 Hollows killed | Memory: Queue | "Behind each Hollow, another. The Engine does not run out of mistakes." |
| fr_hol_06 | depth 8 | Memory: The First | "The first copy woke and asked for its mother. There was no answer. It never asked again." |
| fr_hol_07 | Hollow negated | Memory: Quiet | "For a moment it stood still and looked at its hands." |
| ★ fr_hol_08 | bones looted | Memory: Your Things | "Your old boots. Still warm. Don't think about it." |
| fr_hol_09 | Hollow spared (surrender) | Memory: Mercy | "It knelt. Hollows do not kneel. This one remembered how." |
| fr_hol_10 | First Hollow killed | Memory: The Court | "The court had no courtiers. Only mirrors and the hum." |

### The Lucid (10)

| Id | Trigger | Title | Text |
|---|---|---|---|
| ★ fr_luc_01 | first hub visit | Waking | "The Lucid wake each clone gently. They remember being woken badly." |
| ★ fr_luc_02 | first captive Lucid freed | Pods | "Some Lucid sleep in pods down in the works, waiting. Most are waiting for nothing. Not this one." |
| ★ fr_luc_03 | Mother Brass 5 lines seen | The Kettle | "The kettle is older than the vats. It is the only thing down here nobody made twice." |
| ★ fr_luc_04 | Archivist 5 lines seen | Notes | "The Archivist writes everything down so that when they forget, the paper won't." |
| ★ fr_luc_05 | Chaplain 5 lines seen | Faith | "Wick believes the Engine is a god. It does answer prayers. That is the problem." |
| fr_luc_06 | a freed Lucid dies | The Ones Who Don't Come Back | "There is a shelf in the vat room with helmets on it. Today it has one more." |
| fr_luc_07 | 3 Lucid freed | Company | "The vat room is louder now. Mother Brass complains. She is smiling." |
| fr_luc_08 | killed_lucid >= 1 | Silence at Supper | "Nobody says anything about it. Everyone says nothing very loudly." |
| fr_luc_09 | win | After | "The Lucid stand at the dark vats. No more brothers. No more mistakes. No more company." |
| fr_luc_10 | all Lucid fragments | Clear | "Being Lucid is not being him. It is being someone. They decided that was enough." |

### Creatures (10)

| Id | Trigger | Title | Text |
|---|---|---|---|
| ★ fr_cre_01 | first ogre killed | Ogres | "Ogres came for the goblins. Then the goblins came for the ogres. Nobody won. Everyone ate well." |
| ★ fr_cre_02 | first mimic revealed | Mimics | "A chest that bites. The Guild made them to guard treasure. They ate the treasure." |
| ★ fr_cre_03 | first bloat popped | Bloats | "They drift toward warmth. You are warm. You are about to be warmer." |
| ★ fr_cre_04 | first monkey steals | Monkeys | "Nobody brought monkeys down here. They brought themselves. With your things." |
| fr_cre_05 | first eel | Eels | "The flooded works grew eels the length of a cart. The water was not always this deep." |
| fr_cre_06 | first jelly split | Jellies | "Hit it and it multiplies. It is not angry. It is enthusiastic." |
| ★ fr_cre_07 | the Lich killed (or her phylactery broken) | The Lich | "She asked the Engine for forever and it said no. So she wrote her own, in a jar, and hid it where the water is coldest." |
| fr_cre_08 | first wraith | Wraiths | "What is left when a Hollow is left too long. Fast, and very tired." |
| fr_cre_09 | first sentinel | Sentinels | "Guild guards, crystal, invulnerable, still on duty. Nobody told them the Guild is gone." |
| ★ fr_cre_10 | first chicken thrown | Chickens | "There are chickens down here. Nobody can explain the chickens. The chickens will not explain themselves." |

### Death (6)

| Id | Trigger | Title | Text |
|---|---|---|---|
| ★ fr_dth_01 | die to fire | Ash | "Fire is honest. It tells you exactly what it wants." |
| ★ fr_dth_02 | die by falling | Down | "There is always a floor eventually." |
| ★ fr_dth_03 | die to a named nemesis | Known | "It knew your name. It knew your number, too." |
| fr_dth_04 | die to your own Hollow | Again | "You were killed by the last you. It did not apologise. You wouldn't have." |
| fr_dth_05 | die to gas | Breath | "You held it as long as you could. Which was not long." |
| fr_dth_06 | die on floor 8 | So Close | "The hum was right there. The Lucid will hear about this." |

### Items (6)

| Id | Trigger | Title | Text |
|---|---|---|---|
| ★ fr_itm_01 | first enchant | Commitment | "Enchanting is a promise to one object. Choose a good one. They remember." |
| ★ fr_itm_02 | first charm carried | Pocket Gods | "Charms are small luck with large opinions." |
| fr_itm_03 | first runic revealed | Words in Steel | "The smiths wrote on blades so the blades would remember what they were for." |
| fr_itm_04 | first bad runic revealed | Spite | "Some smiths wrote other things." |
| fr_itm_05 | potion boiled | Kitchen Science | "Heat a potion and it tells everyone in the room what it is." |
| fr_itm_06 | 10 synergies (the §15 builds in 03) triggered | Broken | "The Guild called it 'unintended interaction'. Then they called it a career." |

That is 12 + 12 + 12 + 12 + 10 + 10 + 10 + 6 + 6 = 90. ★ count: 40.

## 7. Meta-progression: new options, not bigger numbers — task E4 (shop basics in D7)

Owner: "build enablers, starting choices, altered risk/reward tools", not "+5% damage".

**Sunshards** are the meta currency, kept after death: +1 per new deepest floor, +1 per lore
fragment, +1 per Hollow killed, +2 per captain, +5 per boss, +3 for breaking a spare vat.
Mother Brass sells unlocks:

| Unlock | Cost | What it enables |
|---|---|---|
| Kit: The Brute | 4 | start with an axe, leather and a strength potion |
| Kit: The Sneak | 4 | start with a dagger, a darkness potion, the stealth charm |
| Kit: The Hedge-Wizard | 6 | start with a firebolt wand and 2 unknown potions |
| Kit: The Gardener | 6 | start with 3 seeds and a vegetation scroll |
| Kit: The Pack Rat | 8 | +3 slots, a small key, no weapon |
| Archivist's notes | 5 | unknown potions show "either X or Y" (`03-items.md` §9) |
| Seed pouch | 3 | seeds join the loot bags |
| New charms in the pool (one unlock per 3 charms) | 4 each | adds charms to the bag |
| New boons in the pool | 4 each | adds boons to the shrine bag |
| Merchant on floor 2 | 5 | an earlier shop |
| Spare vats | 8 | the spare-vat reward room enters the machine bag |
| Chaplain's blessing | 6 | choose one weak boon at the start of each run |
| Daily clone | 2 | a daily seed run with one attempt and a shared result |
| The Decay ladder | first win | 10 steps of risk the player turns up for more Sunshards: more named, hunters from floor 1, fewer potions, Hollows earlier, elites x2, no rest camp... (Hades' Heat) |

There are **no** flat damage or health upgrades.

## 8. The economy: resources that trade for each other (Isaac style)

Owner: "things really sing when resources can be exchanged for each other (though not in a
100% reliable way)". Resources: **health, gold, small keys, bombs (powder kegs), items,
Sunshards** (meta). Every resource has at least two ways to be spent, and the exchanges below
are the menu of gambles. Prices in `11-balance.md` §6.

| You pay | You get | Reliability |
|---|---|---|
| gold | items at the merchant (known), a small key, a bomb, a healing potion | sure |
| an item | 40% of its value in gold from the merchant | sure |
| 1 small key | a gamble chest: a random item (weighted good), 15% a mimic | gamble |
| 1 small key | a cage: an ally | sure |
| 1 small key | a captain lets you pass, or tells you where the vault key is | sure, once per captain |
| 1 bomb | opens a cracked wall: a secret room (70% loot, 30% a monster den) | gamble |
| 1 bomb | breaks a locked door 50% | gamble |
| 25% max health | blood altar: a sealed room (70% a great item, 30% a monster) | gamble |
| a charm | OFFER at a shrine: a boon choice of a higher rarity | sure |
| 2 items | commutation altar: swap their enchants | sure |
| a spare vat | 3 Sunshards (or keep it as an extra life) | choice |
| a lore altar's power item | the fragment (story) | choice |
| health (fall damage) | the next floor now (chasm), skipping the rest of this floor | sure |
| raw meat + a fire | a better heal | sure |
| killing a monkey | everything it stole, from its den | sure if you catch it |
| robbing the merchant | everything in the shop | gamble: he fights, prices double after |

Mixed in with the pity rules of `01-architecture.md` §8, a player who learns these odds can
turn a bad run around: that skill, more than combat skill, is what makes every run winnable.

## 9. Build variety must survive into the late game

Owner: "nothing saps the joy out of replaying a game like being pigeonholed into a particular
play style." Every build archetype must be **viable on floors 7-8**, not just fun on floor 2.

**Rules for content and numbers:**

1. **No full immunities on ordinary monsters.** Regular monsters resist at most 50% of any
   damage kind. Full immunity is allowed only on 1-2 monster kinds per act, and each of
   those has a weakness another part of the same build can use (the fire-immune salamander
   lives in lava: knock it out of the lava and it is slow and brittle; a fire build carries
   knockback through the flamesprout or Fire Force explosions).
2. **Every archetype has a scaler that keeps paying late.** Enchant scrolls must have a
   good target in every build (table below). The scaler must grow at least as fast as
   monster health does by act (`11-balance.md` §3: act III monsters have about 3x act I
   health; ten enchants give about 2.6x weapon damage and wand and charm power scales
   linearly with enchant).
3. **The loot bags lean toward what you committed to (but never only that).** When the player
   has put 3+ enchants into one item, or carries 2+ charms of one family (fire, gas, allies,
   theft, storm), the relevant bags get +2 copies of that family's supporting items for the
   rest of the run (shuffle bags, `01-architecture.md` §8, `put_back`). Other items stay in,
   so a pivot is always possible.
4. **Pivots exist.** Commutation altars move enchants to a new item; shrines take charms for
   boons; the merchant buys. A build that is not working on floor 5 can become another.
5. **Late encounter cards test archetypes without blanking them.** An act III card may contain
   one counter to your top habit (the nemesis counters) but never two in one fight.

The skill tree (`14-levels-skills.md`) gives each archetype a second scaler: Steel for heavy
melee, Shadow for finesse and thief, Ember for fire, Galvanics for storm and wands, Alchemy
for gas and thrower, Kinship for allies. Control builds draw from Galvanics and Alchemy.

| Archetype | Core pieces | Late-game scaler (where enchants go) | Late-game problem | What keeps it viable |
|---|---|---|---|---|
| Heavy melee | maul, war axe, broadsword; plate | weapon enchants; strength potions | golems (no stagger), sentinels | heavies still do full damage; terrain knock-ons; Master Strike boon |
| Finesse | dagger, rapier, whip | weapon enchants (speed runic); stealth charm | turrets, crowds | backstab x5 scales with enchant; darkness and invisibility reset fights |
| Fire | firebolt, incineration, combustion, hot feet | wand of firebolt enchants; charm power | fire-resistant act III monsters (salamanders, flamedancers) | they resist 50%, not 100%; the Sun charm (+50% all burning); fire as area denial still works on everything else |
| Gas | malevolent potions, respiration | respiration armour enchant (absorption); brewing charm copies potions | golems and Hollows with gasmask | gas still controls the crowd around them; coat darts with paralysis |
| Storm | lightning, water wand, leather | wand enchants (charges, power) | levitating and flying monsters (no water contact) | lightning hits its line directly; freezing grounds fliers (frozen falls) |
| Wand caster | any 3 wands, wisdom charm | wand enchants; recharging scrolls | negation-carrying Hollows (`null`) | half-duration, not immune; wands of tunneling and blinking stay useful |
| Allies | rodents, captives, plenty, pack leader, mutuality | enchanting allies (scroll read on an ally); strength splash | area damage, explosions | mutuality shares damage; spare vats; legendary allies arrive in act III |
| Thrower | darts, javelins, quick hands, impact | coating; impact and reaction charms | reflective mutation | reflective is 8-12% of monsters, and parry-able throwables come back as ammo |
| Control | beckoning, descent, entrancement, chasms | wand enchants; descent potions | the floor 8 boss room (no chasms) | entrancement and beckoning into the boss room's furnace lava |
| Thief | thieving charm, monkeys, dagger | thieving charm enchant | merchants' guards | stealing works on bosses too: steal their potions |

**Test (part of D10):** the bot (`--bot`, exists) gets 6 scripted builds (heavy melee, fire,
storm, allies, thrower, gas). Run each for 20 seeds with `--depth=7`. Print clear rate and
average time per floor per build. No build may be below half the best build's clear rate on
floors 7-8. If one is, buff its scaler (table) before nerfing the best.
