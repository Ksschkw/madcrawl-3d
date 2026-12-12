# 13. Art direction: steampunk fantasy, painted and inked, with moods

Skills to invoke first: `godot-prompter:shader-basics`, `godot-prompter:3d-essentials`,
`godot-prompter:tween-animation`, `godot-prompter:godot-optimization`. The project-level
`opengame-look` and `opengame-lighting` skills are also useful for the web look.

All references live in `docs/references/` (ignored by Godot through `.gdignore`, so they do
not go into the web build). Look at them before changing anything visual.

| File | What to take from it |
|---|---|
| `art_01_painterly_fantasy_rooster.png` | hand-painted stylised fantasy: chunky props, saturated teal night against warm ochre ground, glowing green glass, a big moon rim light. The base look of the world |
| `art_02_stylized_props_and_terrain.png` | the prop language: rounded, chunky, slightly wonky shapes, painted gradients (light top, dark bottom), cracked plates of rock, bulbous trees |
| `art_03_ink_monochrome_state_shift.png` | grey ink-wash comic with hatching and rain: **what the world becomes in bad moments** (low health, darkness coming, death). Used by the mood system (§6), not as the base look |
| `art_04_inked_2d_comic_tails_of_iron.png` | thick ink outlines, flat shadow shapes, muted greens and browns with one hot accent (orange-red); creatures in armour pieces strapped on. The outline and accent rule |
| `art_05_chunky_stylized_3d_characters.png` | chunky 3D characters: big hands, big gear, big headgear, small bodies; moonlit blue night with warm torches. Character proportions |
| `art_06_bright_chaotic_action.png` | loud action moments: fire trails, bright explosions, saturated colour. How fire, explosions and big hits should read |
| `art_07_fantasy_cast_headgear_furs.png` | the cast: fur collars, horned and crowned headgear, layered cloth and armour. Costume language |
| `ui_01_circular_item_wheel.png`, `ui_02_spell_sphere_menu.png` | the diegetic spell menus (`02-ui-inventory-radial.md` §0-1) |

## 1. The theme in one paragraph

**Steampunk fantasy.** The dungeon is a fallen fantasy kingdom's underworks built around the
Sun-Engine: brass pipes and gauges in carved stone, valves venting steam, riveted iron doors,
glass vats glowing green, gears in the walls, copper lanterns, leather and fur. Magic and
machinery are one craft here (the Wizards' Guild ran the Engine). The look is **painted and
chunky** like refs 01, 02 and 05, with **ink outlines** like ref 04, lit by torches and glowing
glass in the dark. The people are ridiculous and wear far too much on their heads.

What it is not: grimy brown realism; thin sci-fi holograms; anime faces.

## 2. Palette

| Act | Base | Accent | Light |
|---|---|---|---|
| I Warrens | warm ochre, rust, hay gold (ref 01 ground) | teal night shadows (ref 01 sky) | torch orange `#ffb648`, goblin fire |
| II Drowned Works | teal, blue-green, wet slate | brass `#b08d4c`, verdigris, fungus glow (cyan, violet) | cold blue-white, green vats |
| III Hollow Court | white-gold stone, polished brass, glass | furnace orange, Engine white | white-gold from the Engine, lava orange |

Rule from ref 04: in any view, **one hot accent** (torch, fire, the Engine) against a cooler
base. The existing `main.gd` `_environment()` (cool ambient, filmic tonemap, glow, fog) already
leans this way; set the ambient colour per act from this table.

## 3. Shapes, materials and outlines

- **Chunky and slightly wonky** (ref 02): props are built from `Look.part` primitives today;
  keep them, but scale parts unevenly (1.0 to 1.15 on one axis) and tilt them 2-6° so nothing
  is perfectly straight. Rounded bevels where a mesh allows (`Look.ball` squashed instead of
  boxes for organic things).
- **Painted, not textured:** vertex colour plus the toon shaders that exist
  (`shaders/toon_vc.gdshader`, `toon_prop.gdshader`). Add to the cave shader
  (`shaders/cave.gdshader`) a world-space "brush" noise that shifts the albedo ±8% in soft
  blotches (1-2 m scale), and a top-light gradient (surfaces facing up 10% lighter): this is
  the hand-painted feel of refs 01 and 02.
- **Ink outlines** (`shaders/ink_outline.gdshader`, inverted hull, exists) on characters,
  creatures, items and props; **not** on cave walls (too noisy). Outline width 0.008-0.012 as
  now; thicker (0.02) on the player's current target and named nemeses.
- **Steampunk dressing** (new `Props` builders, all primitives): pipe runs (cylinders with
  flange rings along walls), valve wheels (torus from a lathe), pressure gauges (flat
  cylinder, white face, red needle), riveted plates (box with small ball rivets), gear wheels
  on walls (flat cylinder with box teeth, slowly turning), copper lanterns (a cage of thin
  boxes around an emissive ball), steam vents (a grate that puffs STEAM gas in the sim now
  and then: decoration that is also a hazard). Add these to `Flora._dress_room` per act: act I
  a few, act II many (the works), act III everywhere and polished.

## 4. Characters: headgear on everyone, faces without features

Owner's direction: "a lot of headgear, and faces would lack features", then "only eyes, so
expression can be changed".

- **Proportions** (ref 05): heads and hands 1.3x, bodies compact, legs short. Weapons and
  gauntlets oversized.
- **Headgear on every human and Hollow** (ref 07): diving helmets with round glass ports, tall
  hats with gears, horned helms, crowned hoods, fur-collared hoods, plague-doctor masks, welding
  goggles over cloth wraps. The existing models in `people/models/` (`hat_barbute`,
  `hat_eaglehelm`, `hat_goggles`, `hat_greathelm`, `hat_visor`, `hat_visorhelm`,
  `bone_helmet`) are the first set; the Meshy pipeline (`10-assets-meshy.md`) adds more.
- **Faces have eyes and nothing else** (owner, 2026-12-07: "add eyes to features, only eyes, so
  expression can be changed"). This holds for **everyone**: humans, the Knight's clones, the
  Lucid, Hollows, goblins. No mouths, noses or brows. The face is a smooth skin-coloured shape,
  often in shadow under the headgear, and the **eyes carry all the expression**.
  - **Eyes are plain dark dots, no whites** (owner, 2026-12-07, after seeing the goblins).
    "Pupil" below means the dot itself.
  - Eye parts (built as now with `Look.part` in `monster.gd` `_eyes()` and
    `creature_model.gd`; humans get the same pair on the head): each eye also gets an **upper lid**
    and a **lower lid** (flat half-discs in skin colour) that rotate to shape the eye.
  - **Expressions** are lid and pupil poses, tweened 0.12 s (`creatures/eye_rig.gd`, one per
    creature, driven by state and events):

    | Expression | Upper lid | Lower lid | Pupil | When |
    |---|---|---|---|---|
    | neutral | 15% closed | 0% | normal, tracks the player (exists) | idle |
    | angry | 40% closed, tilted 20° down toward the nose | 10% | small | HUNT, attacking |
    | scared | 0% (wide) | 0% | tiny, shaking | FLEE, PANIC, surrender |
    | sly | 55% closed, flat | 25% | to one side | thieves, sneaking, a nemesis that learned a counter |
    | happy | 10% | 45% (curved up) | normal | allies pleased, festival, the Lucid talking |
    | pained | 50%, tilted up toward the nose | 20% | normal | hit, low health |
    | dazed | random each eye | | spinning (exists as stars) | dazed, stagger |
    | asleep | 100% | | hidden | SLEEP |
    | dead | X shape (two crossed thin boxes replace the eye) | | | dead |

  - Hollows' eyes are pale violet glints with no pupils (they cannot look at you properly);
    the Lucid's eyes are warm and have big pupils; the First Hollow has none, only light.
  - For the existing rider heads (`head_m`, `head_f` and the others in `people/parts/`),
    flatten the face texture to the skin tone through `shaders/rider.gdshader` (mask red
    channel = skin: flatten to the average skin colour, darken the upper face 30% as if shaded
    by the hat brim), then add the eye parts on the `Head` bone.
- **Goblins stay recognisable without noses or mouths:** head shape, ear size and angle,
  skin tint, eye size and spacing, scars across the face, warpaint stripes and headgear carry
  each nemesis's identity (`07-nemesis.md` §2). Their eyes are the most expressive in the game.
- **Armour as strapped-on pieces** (ref 04): plates, pauldrons and helmets are separate parts,
  so armour break (`12-combat.md` §5) can pop them off.

## 5. Fire, explosions and big moments (ref 06)

Fire, explosions, parries and finishers are the loudest things on screen: saturated orange
and yellow, chunky flame cards (the existing `shaders/flame.gdshader`), big smoke puffs, sparks
as small stretched emissive boxes, a white flash frame on explosions (the existing `_flash`
light plus a 1-frame white overlay at 30% alpha). The rest of the image stays dark and cool so
these pop.

## 6. Moods: moments that change the art style (`ui/mood.gd`)

Owner's direction: "some moments or effects should be able to change the art style or shader,
like health low, berserk, darkness coming". Ref 03 is the target for the dark moods.

### How it works

One full-screen post pass: a `ColorRect` in a `CanvasLayer` (layer 1, under the Paper UI,
over the world) with `shaders/mood.gdshader`, a `canvas_item` shader that reads
`hint_screen_texture` (supported by the GL Compatibility renderer). It has one uniform per
"knob", all 0 by default (0 = no change):

| Knob | Does |
|---|---|
| `desat` | mixes toward greyscale |
| `ink` | ink-wash: posterise the luminance into 4 levels, tint to blue-grey paper and ink (ref 03) |
| `hatch` | screen-space diagonal hatching lines in the dark areas (density by luminance) |
| `edge_ink` | black ink creeping in from the screen edges, its border broken by noise, animated |
| `tint` + `tint_amount` | multiply toward a colour |
| `posterize` | colour levels (comic flat colour) |
| `halftone` | dot pattern in mid-tones (comic print) |
| `speed_lines` | radial streaks from the edges toward the centre |
| `wobble` | slow sine warp of the UVs |
| `hue_shift` | rotates hue over time |
| `frost` | white crystalline crust at the edges |
| `heat` | heat shimmer at the bottom third |
| `paper` | paper grain overlay |
| `vignette` | (replaces the vignette shader already in `hud.gd`) |

A **mood** is a named set of knob targets in `game/data/moods.gd`, with a priority and
in/out tween times:

| Mood | Trigger | Knobs | In / out |
|---|---|---|---|
| `low_health` | health below 30% (strength scales to 1 at 10%) | desat 0.6, ink 0.5, hatch 0.6, edge_ink 0.35, paper 0.3; a heartbeat pulse on `edge_ink` (±0.08 at 70 bpm, faster below 15%) | 0.6 s / 1.0 s |
| `berserk` | `berserk` or `strong` status, or Hephaestus' Heat while burning | tint red `#d23a2b` 0.35, posterize 6 levels, speed_lines 0.4, ink outline width x2 (a global shader uniform the outline shader reads) | 0.2 s / 0.6 s |
| `darkness_coming` | a hunter's drums begin, the `forsaken` modifier's spawns begin, a DARKNESS cloud is within 4 m, or `death_veil` | edge_ink 0.6 slowly pulsing inward, desat 0.4, tint violet-black 0.25, hatch 0.3 | 2.0 s / 1.5 s |
| `darkened` | `darkened` status (you are the darkness) | desat 0.3, tint violet 0.2, vignette 0.5 | 0.5 s / 0.5 s |
| `hasted` | `hasted` | speed_lines 0.35, tint cool `#9fd8ff` 0.1 | 0.15 s / 0.4 s |
| `poisoned` | `poisoned` or `caustic` | tint bile `#8fc23c` 0.2, halftone 0.4, wobble 0.15 | 0.4 s / 0.8 s |
| `hallucinating` | `hallucinating` | hue_shift 1.0 (cycling), wobble 0.35, posterize 5 | 1.0 s / 1.0 s |
| `burning` | `burning` on you | heat 0.6, tint orange 0.12 | 0.2 s / 0.5 s |
| `frozen` | `frozen`, `slowed` | frost 0.7 (`slowed` 0.3), tint ice blue 0.15 | 0.2 s / 0.8 s |
| `telepathic` | `telepathic` | desat 0.5 (creatures draw bright through walls with their own pass) | 0.5 s / 0.5 s |
| `spell_open` | any Spell menu open (`02` §6.2) | desat 0.4, vignette 0.6, wobble 0.05 | 0.3 s / 0.2 s, ignores time scale |
| `comic_beat` | parry, riposte, finisher, perfect dodge | posterize 4, halftone 0.6, ink 0.3, plus a black comic-panel border that snaps in and out | 0.03 s / 0.18 s, ignores time scale |
| `death` | the player dies | ink 1.0, hatch 0.8, paper 0.8, desat 1.0: the world freezes as a grey ink comic panel (ref 03) before the death screen | 0.8 s, holds |
| `act_arrival` | arriving on the first floor of an act | paper 0.4 fading out, a brief storybook frame | 0.0 s / 2.0 s |

**Blending:** `MoodDirector` keeps the set of active moods. Each frame, the target for each
knob is the maximum over active moods (multiplied by each mood's strength 0..1), and the
current value tweens toward the target at the mood's in or out rate (use
`move_toward(current, target, delta / time)` in unscaled delta from
`Time.get_ticks_usec()`, so slow motion does not slow moods). Moods turn on and off from
`Bus` signals and `StatusSet` changes; nothing else writes the shader.

**Performance:** reading the screen texture costs one copy of the frame. At 1080p on
integrated graphics budget 1.5 ms for this pass. When every knob is near 0, set the
`ColorRect` invisible (no cost). Options: "Mood effects: full / reduced (no hatch, no halftone,
no wobble) / off", and "Reduce flashes" disables `comic_beat`'s border and the explosion white
frame.

**Test:** `--moodshot` flag: triggers each mood in turn on the bench seed and saves a
screenshot of each to `build/shots/mood_<name>.png`; compare by eye with ref 03 for the dark
moods.

## 7. Tasks

| # | Task | Done when |
|---|---|---|
| G1 | Per-act palette and environment; brush noise and top light in the cave shader | `--shots` (exists) shows the three acts with their palettes |
| G2 | Steampunk prop builders and room dressing per act | props appear in `--shots`; frame time unchanged within 1 ms on `?bench` |
| G3 | Eyes-only faces with the expression rig for everyone; headgear on every human | `--lineup` (exists) shows the cast, all hatted, eyes only, cycling through every expression |
| G4 | Mood shader, `MoodDirector`, the mood table | `--moodshot` produces every mood; the pass costs under 1.5 ms |
| G5 | Fire and explosion punch-up (§5) | explosions read from across a hall in `--shots` |

Put G4 in milestone M2 (the diegetic UI depends on `spell_open`), G1-G3 and G5 in M4.
