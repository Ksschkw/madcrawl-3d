# 10. Assets: simple placeholders now, Meshy models later

Skills to invoke first: `godot-prompter:assets-pipeline`, `godot-prompter:animation-system`,
`godot-prompter:3d-essentials`.

## 1. Placeholder rules (now)

- Every monster, prop and item is built in code from `Look.part` primitives (box, ball, cone,
  cylinder), as `monster.gd`, `items.gd` and `props.gd` do. **3 to 8 parts.** Then
  `Look.bake` (exists) merges them.
- Each definition names its builder in a `model` field (`01-architecture.md` §2). The builder
  is a function keyed by that name. When a Meshy model arrives, the builder loads the `.glb`
  instead; nothing else changes.
- Parts that gameplay needs are tagged with metadata, so models can replace them later:
  `set_meta(&"slot", &"head")`, `&"armour"` (pops off on armour break, `12-combat.md` §5),
  `&"held_r"`, `&"held_l"`, `&"eyes"` (pupils track you, exists), `&"scar"`.
- Follow the art direction (`13-art-direction.md`): chunky, slightly wonky, one hot accent,
  headgear on every human.
- Do **not** spend time on placeholder looks beyond this.

## 2. The slot system (shared by humans, Hollows, goblins)

The project already has a modular character system from beast-gen: `people/rider_avatar.gd`,
`rider_look.gd`, `rider_part.gd`, `rider_catalog.gd`, with parts in `people/parts/*.tres` and
models in `people/models/` (outfits, heads, hair, beards, hats, and gear pieces: belt, boot,
bracer, greave, mantle, plates, tassets, vambrace; each with a mask PNG: red skin, green hair,
blue dyeable cloth). Reuse it for every humanoid: the Knight's hands, the Lucid, Hollows,
people, and the First Hollow.

Slots (extend `RiderPart` slot names if one is missing):

| Slot | Humans / clones | Goblins |
|---|---|---|
| `body` | outfit (rigged) | goblin body (rigged) |
| `head` | head (eyes only, `13` §4) | goblin head (eyes only; shape variant) |
| `headgear` | helmets, hoods, hats (many) | helmet (captain), bone crown (warchief), rag caps |
| `torso` | plates, mail | scrap plates |
| `shoulders` | mantle, pauldrons | pauldron (one side) |
| `arms` | bracers, vambraces | bracers |
| `legs` | greaves, tassets | — |
| `feet` | boots | wraps |
| `belt` | belt (pouches) | belt with trophies |
| `eyes` | eye parts with lids (the expression rig, `13` §4); not part of the head mesh | same |
| `back` | cape, standard | standard (captains), cape (warchief) |
| `held_r`, `held_l` | weapon, torch, shield, wand | same |
| `overlay` | scars, warpaint, dirt (shader layers, not meshes) | same |

Armour items (`03-items.md` §4) list which slots they fill, so wearing plate shows plate on
Hollows and on your bones, and goblins that loot you **wear your armour** (`07-nemesis.md`).

## 3. Goblin faces and scars (for the nemesis system)

Owner: "goblins that can change faces and have scars".

- **Face variants:** faces have eyes only (`13-art-direction.md` §4), so variety comes from
  shape: 8 goblin head models (round, long, flat, lumpy; different ears, horns, a torn ear),
  picked by `face_seed % 8`, with **no** nose, mouth or brows in the mesh. The eyes are
  separate parts (the `eyes` slot) placed on two head bones so the expression rig works on
  every model. Continuous variation: skin hue ±0.08 in the shader, ear scale and eye spacing
  via bone scale by `face_seed`.
- **Scars and warpaint as overlay layers** in one shader (extend `shaders/rider.gdshader` or
  write `shaders/goblin_skin.gdshader`): a scar atlas texture with 8 scars painted in the head's
  UV space (1024 px, black strokes on transparent), selected by a uniform bitmask
  `scars` (bit per scar); a warpaint atlas with 4 patterns tinted by the banner colour. A
  nemesis with 2 scars sets 2 bits. No new meshes per individual.
- Until Meshy heads exist, the placeholder goblin does the same with `Look.part`: thin dark
  boxes for scars, a coloured box for warpaint (`07-nemesis.md` §2).

## 4. Meshy pipeline (task E5; credits are the entrant's: confirm the account first)

`docs/decisions/2026-12-06-core.md` says Meshy credits are the entrant's. **Before generating
anything, ask the owner which account pays and how many credits may be spent.**

Model choice (from the Meshy server's guidance):

| Asset | Geometry | Texture | Then |
|---|---|---|---|
| Rigged characters (human base bodies, goblin body, ogre, Hollow armour set) | `meshy-t2.5`, `target_polycount` 4,000-6,000, `pose_mode` t-pose | `meshy-n1` from a reference picture (make one with `text_to_image` in the art style if none) | `check_rigging`, `rig_model`, `animate_model` |
| Heads, headgear, armour pieces, held items | `meshy-t2`, 1,500-3,000 faces | `meshy-n1` | fit in Blender to the slot's bone |
| Props (pipes, valves, vats, barrels, statues) | `meshy-t2`, 500-2,500 faces | `meshy-n1` | |

Prompt style (append to every prompt): "stylised hand-painted fantasy steampunk, chunky
proportions, slightly wonky shapes, painted gradients, no text, game-ready". Characters add
"oversized headgear, smooth face with no nose, no mouth, no eyes (eyes are added separately)"
(humans) or "goblin, big ears, smooth face with no nose, no mouth, no eyes, comic" (goblins).

Steps per asset:
1. Generate (preview), check the picture, refine/texture.
2. `download_model` to `raw/meshy/<name>.glb` (outside the Godot import: add `raw/.gdignore`).
3. Headless Blender (the beast-gen scripts pattern: `r04_build.py`, `r05_clips.py`,
   `r08_parts.py` are referenced in `people/models/README.md`): scale to metres, origin at the
   feet (or the slot bone), apply transforms, rename to `<species>_<slot>_<variant>`, decimate
   to the face budget, bake a mask PNG (red skin, green hair, blue dye) where needed, export
   `.glb` to `creatures/models/` or `people/models/`.
4. Write the `.tres` part file (same as `people/parts/`).
5. Point the definition's `model` builder at it. Keep the placeholder builder as a fallback
   if the file is missing.

Animations needed (Meshy library or text-to-motion): humans and Hollows: idle, walk, run,
attack light (3), heavy, block, parry, hit (front, back), stagger, knockdown and get up,
dazed, death, kneel (surrender), cheer, talk. Goblins: the same plus cower, beg, throw,
drum. Quadrupeds (jackals, rats): idle, walk, run, bite, hit, death.

## 5. Web budget

Total download must stay under 50 MB (`docs/design.md`). Budget: models 20 MB, textures
inside them at 1024 px max (512 for small parts), WebP compressed; audio 10 MB (Ogg);
fonts 1 MB; code and the rest 5 MB. A Meshy model that does not fit its face and texture
budget is decimated and resized before export, not shipped as is. Check after each import
batch with the export size printed by `opengame check` (local only; never deploy from this
machine: `docs/decisions/2026-12-06-core.md`).
