# fun-rpg (working title): research and design pitch

Written 2026-12-06. OpenGame Game Jam #1 entries close **18 Dec 2026, 11:59 pm PT** (12 days).
Not for the account on this machine: the other person deploys and enters it from their own account.

## The pitch

A first-person roguelike in the spirit of Brogue: a lantern-lit dungeon that is grim to look at,
full of people and creatures who are funny to be around. Each floor is generated. Fire, gas, water
and creatures follow simple rules that combine into stories the player tells afterwards. Short runs,
permadeath, and a thin thread of story carried by people you keep meeting on the way down.

**Look:** dark places, ridiculous people. The moody light and dust of refs 1 to 5, the cartoon faces
and ink outlines of refs 6 to 7. Torchlight, deep shadow, sharp orange and cold blue accents, and
characters who look like they belong in a comic.

**Updated 2026-12-07:** steampunk fantasy, painted and inked, headgear on everyone, faces with
eyes only (expressions through the eyes), moods that shift the image (low health turns the
world to grey ink). Menus are diegetic spell circles that slow time; health is a projected
magic bar. Full detail in `docs/plan/13-art-direction.md` and
`docs/plan/02-ui-inventory-radial.md`; images in `docs/references/`.

**The build plan** for everything below (items, combat, nemesis, story, hub, machines) is
`docs/plan/README.md`.

## What makes Brogue fun (read from BrogueCE 1.15.1 source)

1. **Machines.** `variants/GlobalsBrogue.c` defines room blueprints the generator slots into floors:
   *"Gauntlet: take key to cause turrets to emerge"*, *"Library: can check one item out at a time"*,
   *"Dungeon: two allies chained up for the taking"*, *"Paralysis trap: hidden pressure plate with vents"*,
   *"Lever and either an exploding wall or a portcullis"*, *"Statue in the doorway bursts to reveal monster"*.
   Every floor has a few small set pieces with a rule, a reward and a cost. **This is the core thing to copy.**
2. **Terrain that reacts.** Grass burns and fire spreads, swamp gas explodes, water puts fire out,
   bridges burn, doors block gas. The player uses the same rules the monsters live under.
3. **Power comes from items, and from a skill tree.** (Changed 2026-12-07: the owner wants XP,
   levels and a levelable skill tree, `docs/plan/14-levels-skills.md`.) Unknown potions and scrolls are learned by using
   them, or by throwing them at a problem. Enchant scrolls make you commit to a build.
4. **Allies.** Captives you free become companions, with their own abilities and their own bad ideas.
5. **Stealth is a choice.** Monsters sleep, wander or hunt. Noise and light wake them.
6. **Every death is readable.** You can always see why you died, so you want to go again.

## Emergent moments to design for

Each one comes from two or three simple systems meeting, never from a script.

- **Gossip travels.** NPCs talk in speech bubbles in babble (from fowl-play's `say()`, babble voice and bubble), with
  one readable icon or word: a skull, a coin, your face. Rob a merchant and the next floor's
  goblins already call you "THIEF" and haggle harder; save a prisoner and her cousin waits on floor 5.
- **Bad allies.** A freed ogre helps you, then eats the potion you threw. A goblin ally flees at low
  health and takes your torch with it.
- **Fire is a tool and a threat.** Throw a lantern onto dry hay in the goblin camp; the camp burns, the smoke
  wakes the ogre next door, and the ogre fights the goblins while you loot the burning room.
- **Gas plus light.** A swamp room full of methane. Torch in hand, you have to choose between darkness
  and an explosion. Monsters with torches can blow themselves up.
- **Flooding.** Pull the lever, the room floods, fire goes out, small creatures drown, eels arrive.
- **Rivals.** Another adventurer party (beast-gen people) works the same floors. They take loot first,
  trigger traps for you, fight monsters you woke, and can be robbed, rescued or betrayed.
- **Polymorph.** Ref 1: a potion turns you, or a boss, into a chicken. Chickens are small enough for vents.
- **Hunger and fear.** Monsters eat corpses, flee fire and fight each other over food. A starving troll
  is a distraction you can feed.
- **Your corpse remembers.** Your last character's bones, gear and ghost appear on later runs
  (stored locally), and tell you in babble how they died.

## Engine: Godot 4.7 (Compatibility renderer), kept honest with a performance gate

- Beast-gen's web build is slow to load because of its content, not because of Godot:
  `index.pck` 191 MB plus a 42 MB `index.side.wasm` from the Terrain3D GDExtension (the dlink build).
- A dungeon game needs neither. It uses no GDExtension and the standard nothreads web template
  (no special headers), indoor rooms only, and only the lights near the player.
  The target is the jam's: under 50 MB before the first frame, under 10 s to play, 45 fps at 1080p.
- **Gate on day 1:** one lit, generated dungeon floor with 20 creatures, exported to web and measured
  in Chrome on integrated graphics. If it misses 45 fps at 1080p or 50 MB, switch to three.js
  before any gameplay is built. Nothing has been measured yet.
- Local tools: `C:/Users/hmmm/Godot_v4.7-stable_win64_console.exe`, 4.7 export templates installed.

## Reuse (check against the jam rules)

- **People:** beast-gen `scripts/rider/` (RiderAvatar, RiderLook, body and face shapers) for NPCs,
  rivals and the player's hands and body. Rules allow reused assets, tools and libraries, but not
  "substantial completed systems" built for another game. The character builder is a tool.
  Gameplay is new.
- **Procgen:** beast-gen `MapGen` makes race tracks on Terrain3D, so its code does not carry over to
  dungeons. Reuse its recipe-and-seed idea, its palettes and `prop_batcher.gd`
  (instanced props), and write a small new room-and-corridor generator plus Brogue-style machines.
- **Babble:** fowl-play's `say()`, babble voice and floating text approach.

## OpenGame facts (from `opengame` CLI 0.13.13 and https://opengame.io/rules)

- Genre track **RPG** covers "dungeon crawlers, roguelikes". Five criteria, equal weight:
  creativity, depth, fun, performance, visual fidelity. It must be a complete game, not a demo.
- Desktop browser, mouse and keyboard; static files, `index.html` at the root. It must render within 30 s,
  draw its first frame offline, and fill these window sizes: 1920x1080, 1366x768, 2560x1440, 3440x1440, 1024x640.
- It may call AI and other APIs at runtime, but keys stay off the client. Sponsor tracks: Meshy, fal, ElevenLabs.
- CLI: `opengame check` (local, safe), then `deploy` and `publish` **from the entrant's account only**.
  API base `https://opengame.io/api/v1`; in-game scores go through the SDK (`opengame-sdk`).
