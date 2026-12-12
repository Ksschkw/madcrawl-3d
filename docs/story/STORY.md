# The Sun-Engine & The Lucid

## Premise
Three hundred fathoms below the surface turns the **Sun-Engine**—a pre-Guild brass flywheel whose beat keeps the subterranean works warm and alive. When the Guild vanished, the cloning vats below kept pouring out copies of **Sir Alaric**, a pragmatic, square-shouldered Knight whose clay remembers how to swing, parry, and take the stairs down.

Most freshly poured clones charge straight down the shaft until the dungeon kills them or wears down their mind until only a weapon-swinging **Hollow** remains. A rare few wake gently inside the **Vat Room** and hold onto who they are. They call themselves **the Lucid**.

## The player
You are the latest clone poured from Vat Four: unarmed in everything except instinct, carrying your predecessor's muscle memory in a constellation inside your skull (**K**), waking on Floor 1 with a wooden club, damp vat rags, and a torch.

## The people you meet
- **Mother Brass**: First clone to pry off her copper batch collar. Keeps an older-than-the-vats kettle boiling, trades **Sunshards** for new starting kits, and remembers which batches came out crooked.
- **The Archivist**: Keeps ink-and-linen ledgers so paper remembers what clay forgets—cataloguing potion pairs, enemy weaknesses, fallen clones, and **Lore Fragments**.
- **Chaplain Wick**: Listens to the Engine's four-beat thrum through the pipes, offers quiet blessings, and keeps tally of the **Nemeses** stalking the shafts below.
- **Captive Lucid & Scoundrels**: Chained allies down in the works, merchants who remember theft across floors, and goblins who brag when they break a Knight.

## The bosses
- **The War-Boiler** (Act I, Floor 2): An iron ore-stove given three piston legs and a screaming goblin stoker; vents scalding steam and drops ember rings.
- **The Great Cube** (Act II, Floor 3): A vat-cleaner ooze fed too many reagents; engulfs whatever comes close and splits slimes off its flank.
- **The Lich** (Act II, Floor 5): Hid her pulse inside a cold-water phylactery jar; cannot fall for good until the jar is shattered.
- **The Drowned Horror** (Act III, Floor 6): Floods the slate chambers around it and conducts lightning through the rising water.
- **The First Hollow** (Act III, Floor 8): Sir Alaric's first ruined shadow at the Engine door—fights with habits stolen from your own most-played builds.

## What the player slowly finds out
The Sun-Engine does not need a conqueror; it needs someone to keep turning the valve—or someone brave enough to shut down the vats so no more brothers wake in the dark. Every clone who died taught the ones waiting upstairs a little more of the truth.

## Endings
Defeating **The First Hollow** on Floor 8 opens the **Sun-Engine Core**: mend the main valve to keep the shafts warm for another age, or unseal the vats in peace and return to Mother Brass's kettle without another batch behind you.

## Tone: what is funny, what is not
The dungeon is dry, physical, and practical: chickens can be thrown as distractions, goblins brag and run away when their warchief dies, ogre cooks swing ladles of hot stew, and an ally ogre might eat the potion you tossed. Meanwhile, the vats, Hollows, and Archivist's shelf of empty helmets are quiet, understated, and sincere.

## Where story text lives in the game

| Text | File | State |
|---|---|---|
| Item lore (2-3 lines each) | `game/data/weapons.gd`, `armour.gd`, `potions.gd`, `scrolls.gd`, `wands.gd`, `throwables.gd`, `food.gd`, `charms.gd` | Implemented |
| Lore fragments & Meta unlocks | `game/data/lore.gd` (`LoreData`) | Implemented |
| Hub NPC reactive lines (60+) | `game/data/hub_lines.gd` (`HubLines`) | Implemented |
| Nemesis epithets & traits | `game/data/traits.gd` (`TraitsData`) | Implemented |
