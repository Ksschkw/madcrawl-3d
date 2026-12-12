# 02. UI, inventory and the pause radial menu

Skills to invoke first: `godot-prompter:godot-ui`, `godot-prompter:hud-system`,
`godot-prompter:responsive-ui`, `godot-prompter:tween-animation`,
`godot-prompter:inventory-system`, `godot-prompter:input-handling`.

**UI is never placeholder.** Everything here is shipped quality from its first commit:
themed, animated, readable at every jam window size (1920x1080, 1366x768, 2560x1440,
3440x1440, 1024x640). Every element **tweens in and out**; nothing pops or snaps.

References (in `docs/references/`): `ui_01_circular_item_wheel.png` (a black and white disc
wheel with the item in the middle), `ui_02_spell_sphere_menu.png` (a sphere of glowing lines
and stars hanging in the world). Art direction for the whole game: `13-art-direction.md`.

## 0. Diegetic first (owner's direction: "like Dead Space, but less sci-fi, more a spell")

The game's menus are **not drawn on the screen**. They are **spells the Knight conjures in
front of himself**: a circle of rune-light that opens about 1.1 m in front of the camera,
in the world, lit and fogged like the world. Opening one **slows time down with a tween**
(it does not pause). Vitals are a **projected magic display**: a bar of rune-light hanging in
the air low in your view, part of the world, not painted on the screen (owner, 2026-12-07:
"health should be a bar, should look like a projected magic display"). Only a few things stay
flat on the screen (§1 "Paper" family).

| What | Where it lives | Family |
|---|---|---|
| Radial menu, inventory, map, "who's after me", archive, shop and altar choices, hub talk options | a conjured **spell circle** in front of you (§6) | Spell |
| Health | a **projected rune bar** floating low in view, in the world (§7.1) | Spell (diegetic) |
| Breath | the reticle ring (`12-combat.md` §4), drawn as a thin rune ring | Spell |
| Quick slots | four small projected rune plates at the right end of the health bar, each showing its item or skill icon; also echoed as a small arc under the reticle for 1.5 s whenever a quick slot is used | Spell |
| Statuses | glowing sigils floating just above the health bar (one per status, the time left as a draining ring) | Spell |
| Enemy health and poise | a thin rune arc that floats over the target's head (a `Sprite3D` with the meter drawn in a `SubViewport`) only while it is your target | Spell |
| Prompts ("[E] Take axe") | a small rune label floating at the object, facing the camera (`Label3D`, no depth test) | Spell |
| Title, death, victory, options, credits, message log, toasts, big words | flat on screen as comic panels | Paper |

The torch, the projected bar and the spells all give light (the bar casts a faint red glow on
the floor in front of you, the spell circle lights the walls around you in amber). This is
what makes it feel diegetic.

## 1. Look: two families, "Spell" and "Paper"

**Spell** (diegetic, in the world): a black disc backing (from the wheel reference) edged
with a warm white ring of rune-light, amber and arcane-cyan accents, slowly rotating outer
rings of runes, a sparse field of light motes inside like the sphere reference. Text in
Nunito, warm white, with a soft glow. Used for everything the Knight conjures.

**Paper** (flat, on screen): the comic. Off-white paper panels with thick black ink
borders, slightly rotated, bold lettering. Used for the title, the death comic panel, options,
credits, the message log and the floating big words. The tokens below are for Paper; Spell
reuses Ink, Torch, Blood, Arcane and the fonts.

| Spell token | Value |
|---|---|
| Disc backing | `#0b0a0d` at 88% |
| Rune light | `#fff1d6` (warm white), emission 2.0 |
| Accent | Torch `#ffb648` for selection, Arcane `#5ab8ff` for magic, Blood `#d23a2b` for danger |
| Ring rotation | outer ring 6°/s, inner ring -10°/s (in unscaled time) |
| Open tween | scale 0.3 to 1.0 and alpha 0 to 1, 0.28 s, `TRANS_BACK` `EASE_OUT`; rings draw on (an arc sweeping 0 to 360° over 0.35 s) |
| Close tween | rings unwind 360 to 0° and scale to 0.6, 0.18 s, `EASE_IN` |

Paper tokens:

| Token | Value |
|---|---|
| Paper | `#efe6cf` (panels), `#d9cba6` (panel shade, inner border) |
| Ink | `#141010` (borders 4 px at 1080p, text) |
| Torch | `#ffb648` (highlight, selected, gold) |
| Blood | `#d23a2b` (health, danger, malevolent) |
| Arcane | `#5ab8ff` (magic, wands, benevolent) |
| Bile | `#8fc23c` (poison, gas) |
| Night | `#0d0b10` at 85% (dim behind screens) |
| Rarity | common `#d8d2c4`, good `#5ab8ff`, great `#ffc83c`, mythic `#e05cff` (exists in `Items.RARITY_COLOR`; add mythic) |
| Panel rotation | random -1.2° to 1.2° per panel, fixed per panel (seeded by its name) |
| Panel shadow | ink at 60%, offset (6, 6) px, no blur (comic drop) |
| Corner radius | 6 px |
| Spacing unit | 8 px; all margins are multiples |

Fonts (all SIL Open Font License; download from Google Fonts into `assets/fonts/`, keep the
`OFL.txt` next to them, and list them in the credits screen):

| Use | Font | Sizes at 1080p |
|---|---|---|
| Titles, big words ("DOWN", "FLOOR 3", item names) | **Bangers** | 54, 40, 30 |
| Body, numbers, prompts | **Nunito** (Bold and Regular) | 24, 20, 17 |
| Item lore text, notes, lore fragments | **Alegreya Italic** | 21 |

Scale: one `Theme` resource built in code (`ui/theme/game_theme.gd`, `static func make() ->
Theme`), applied to the root `Control` of every screen. Use project setting
`display/window/stretch/mode = canvas_items` and `aspect = expand` so the UI scales with
height; anchor to the edges, never to fixed pixel positions (the current HUD uses fixed
offsets from anchors: keep that pattern, it already works across sizes).

Icons: one icon set, drawn in the same ink style. Use **game-icons.net** SVGs (CC BY 3.0:
credit "Icons by game-icons.net contributors (CC BY 3.0)" in the credits screen) recoloured
to ink on paper. Needed icons are listed in §2. Store as `assets/icons/<name>.svg`, imported
at 128 px.

Motion: every panel opens with a pop (scale 0.85 to 1.0, `TRANS_BACK`, `EASE_OUT`, 0.18 s)
and closes with a fade-and-drop (alpha to 0, y +12 px, 0.12 s). Selection moves with a 0.1 s
tween. Hover wiggles the hovered panel 1.5° and back (0.15 s). Nothing snaps.

Sound: `ui_pick` on select, `ui_open` / `ui_close` (new, paper rustle), `ui_praise` exists.

## 2. Shared widgets (`ui/widgets/`) — task B1

| Widget | Is | Used by |
|---|---|---|
| `InkPanel` (`PanelContainer` + `StyleBoxFlat` paper/ink + rotation + drop) | the base panel | everything |
| `ItemSlot` (64 px square, icon, stack count bottom right, rarity rim, unknown "?" stamp, enchant "+2" top left, equipped tick) | one inventory cell | inventory, quick bar, radial, shop, altars |
| `ItemCard` (§5) | the full description of one item | inventory, radial, shop, pickups |
| `StatusRow` (icons with a thin draining ring for time left) | statuses on you | HUD |
| `Meter` (ink-bordered bar with a "ghost" segment that drains 0.4 s after the real one) | health, enemy health, poise | HUD, target box |
| `KeyHint` (a key cap drawn as a small ink box with the key letter: `[E]`, `[Tab]`, mouse icons) | input prompts | everywhere |
| `Toast` (small panel sliding from the right, 3 s) | "Identified: Potion of Haste", "+1 Sunshard", "Lore found" | HUD |
| `BigWord` (Bangers, 54, rotated, stamps in with scale 1.6 to 1.0) | "FLOOR 3", "DOWN", "PARRY", "YOU DIED" | HUD, death |

Icons needed: health, breath, gold, key, sunshard, potion, scroll, wand, charm, food, seed,
weapon, armour, shield, torch, eye, skull, flame, droplet, snowflake, bolt, gas, web, rune,
chasm, sword-down (execution), crown (captain), banner (warchief), drum (hunter),
footprints (patrol), plus one per status in `03-items.md` §2.

## 3. The inventory model — task B2

Today `Player.items` is a `{id: count}` dictionary with two hard-coded keys. Replace it with
a real bag of stacks, like Brogue's pack, where the player can carry many different things.

```gdscript
class_name ItemStack
extends RefCounted
var id: StringName
var count := 1
var enchant := 0              # -3..+10
var runic: StringName = &""   # weapon or armour runic id
var runic_known := false
var affix: StringName = &""   # wand affix
var charges := 0              # wands
var known := false            # this stack's enchant and runic are known (not the kind)
var uid := 0                  # unique per run, for nemesis looting and bones
```

```gdscript
class_name Pack
extends RefCounted
signal changed
var stacks: Array[ItemStack] = []
var slots := 14               # capacity in slots (§ strength)
func used() -> int            # sum of defs' weight for each stack (a stack of 5 potions = 1 slot)
func can_take(s: ItemStack) -> bool
func add(s: ItemStack) -> bool          # merges into an existing stack when id, enchant and known match
func take(uid: int, n := 1) -> ItemStack
func find(id: StringName) -> ItemStack
```

Equipped items are references to stacks in the pack (`equipped := {weapon: uid, armour: uid,
off_hand: uid}`); they still take slots. The torch is an item (`&"torch"`) like any other.

Capacity: `slots = 10 + strength` (strength starts at 4 for the Knight: 14 slots).
Potion of strength gives +1 strength, so +1 slot (MadCrawl's rule). Over capacity: you can
still pick up, but you are **burdened** (status: speed x0.7, dodge disabled) until you drop
something. Gold, keys and Sunshards are counters, not items.

`Run` stores the pack between floors (`take_from` / `give_to` copy the stacks).

**Test:** `tools/test_pack.gd`: add, merge, take, capacity, burdened, round trip through
`Run`.

## 4. Inventory screen (`ui/inventory.gd`) — task B3

Open with **I** or from the radial menu. It is a **spell circle** (§6.1): the layout below is
the 2D content drawn into the spell's `SubViewport`. Time slows exactly as for the radial
(§6.2) but further: to 0.05. The world keeps moving, very slowly: a goblin mid-swing is a
reason to close it.

Content layout (the `SubViewport` is 1600 x 1000; the disc frame is drawn around it):

```
+------------------------------------------------------------------------------------+
|  [disc-dark panel, left 55%]                    |  [ItemCard of the hovered item]  |
|  PACK  9 / 14 slots    STR 4   gold 120  keys 1 |                                  |
|  tabs: ALL  WEAPONS  ARMOUR  POTIONS  SCROLLS   |   Potion of Haste (known)        |
|        WANDS  CHARMS  OTHER                     |   "Quicksilver and goat sweat..."|
|  +--+ +--+ +--+ +--+ +--+ +--+ +--+             |                                  |
|  |  | |  | |  | |  | |  | |  | |  |  6 columns  |   DRINK  you move 50% faster 12s |
|  +--+ +--+ +--+ +--+ +--+ +--+ +--+  of slots   |   THROW  hastes what it splashes,|
|  ...                                            |          grows plants            |
|  EQUIPPED: [weapon] [armour] [off hand]         |                                  |
|  QUICK:    [1] [2] [3] [4]                       |  [E] use  [T] throw  [Q] drop   |
+------------------------------------------------------------------------------------+
```

- Mouse hover shows the card; click selects; right click opens a small context panel listing
  the item's **uses** as buttons (Drink, Throw, Read, Zap, Eat, Plant, Equip, Drop, Put in
  quick slot 1-4).
- Drag a slot onto a quick slot to bind it. Drag outside the panel to drop.
- Keyboard: arrows move, E uses the primary use, T throws, 1-4 binds to a quick slot,
  Esc or I closes.
- Unknown items show their appearance name ("murky teal potion") with a "?" stamp; known
  malevolent items get a red ink rim; benevolent known by detect magic get a blue rim.
- When a use needs a target item (enchant, identify), the screen switches to **pick mode**:
  title "CHOOSE AN ITEM TO ENCHANT", invalid items greyed, Esc cancels and refunds.

## 5. Item card (`ui/widgets/item_card.gd`)

The same card everywhere (inventory, radial, pickups, shop, altars). Order:

1. Name in Bangers 30, rarity colour, with enchant (`+2 Axe`) and runic once known
   (`+2 Axe of Quietus`). Unknown: appearance name and "(unknown)".
2. A one-line summary of numbers compared with what you hold: weapons show damage, speed,
   reach, strength need; armour shows armour and strength need and noise; wands show charges
   `3/4` with a recharge timer; better numbers in green ink, worse in red ink.
3. **Uses**, one line each, in the order of `uses`: a verb in caps and what it does. Unknown
   items show only the verbs ("DRINK ???", "THROW ???") until known.
4. **Lore** text (Alegreya Italic), 2-3 lines. Shown for unknown items too (it is the bottle's
   label, so it never names the effect directly; see `03-items.md` for each text).
5. Key hints for the uses available now.

## 6. The radial spell (`ui/radial.gd`) — task B4

The owner asked for "pause to open a circular menu", then refined it: the menu is a **spell
circle conjured in front of the player**, like the wheel and sphere references, and opening it
**slows the game down with a tween**. Hold **Tab** (or press it to toggle; option in settings).
Release Tab over a segment to use it, or click it.

### 6.1 How a spell circle is built (shared by every Spell menu)

`ui/spell_circle.gd` (`class_name SpellCircle extends Node3D`), a child of the player's
`Camera` (so it moves with your view):

1. A `SubViewport` (transparent background, `render_target_update_mode = ALWAYS` only while
   open, `DISABLED` while closed) holds the menu's ordinary `Control` content, themed with the
   Spell family. All layout uses containers and the theme, exactly as a flat UI would.
2. A `MeshInstance3D` with a `QuadMesh` 1.0 x 1.0 m at `position = Vector3(0, -0.05, -1.1)`
   shows the viewport texture through `shaders/spell_ui.gdshader`: `unshaded`, alpha blend,
   `depth_test_disabled` (so walls never cut it), the texture times a soft circular mask, a
   faint rune noise scrolling in the dark parts, and a flicker on open (alpha noise for 0.2 s).
   On wide screens (aspect above 2.0) and narrow ones (below 1.5) scale the quad so the disc
   fills 70% of the screen height; compute from the camera FOV each time it opens.
3. Frame: two `MeshInstance3D` rings (a flat annulus made with `ArrayMesh`, 64 segments)
   around the quad, emissive rune-light, rotating (Spell tokens). A third ring of 24 tiny
   rune glyphs (`Label3D` with runic letters from Nunito's extended set, or small quads).
4. Motes: a `MultiMeshInstance3D` of 60 small additive quads drifting inside a 0.6 m sphere
   behind the disc (the sphere reference), animated in unscaled time.
5. A warm `OmniLight3D` (range 3, energy 0.8, amber) at the disc so it lights your hands and
   the nearby walls. It counts against the light budget: the torch light dims 30% while a
   spell is open.
6. Input: the mouse becomes visible and confined. Clicks and hovers are passed into the
   `SubViewport` by projecting the mouse ray onto the quad's plane and converting the hit to
   viewport pixels, then `sub_viewport.push_input(event_copy)`. For the radial, selection uses
   the mouse direction from the screen centre instead (simpler and works without projection).
7. Every tween on a spell circle uses `tween.set_ignore_time_scale(true)`, so menus animate at
   full speed while the world is slow.

### 6.2 Slow time, tweened (`game/clock.gd`, autoload `Clock`) — part of B4

`Engine.time_scale` is written today by `main.gd` (hitstop sets it to 0.08 or back to 1.0).
With menus also slowing time, two writers would fight. Replace both with one owner:

```gdscript
extends Node
## The only place that sets Engine.time_scale. Each source asks for a factor; the product wins.
var _factors := {}     # source name -> current factor (tweened)
func want(source: StringName, factor: float, seconds := 0.0) -> void   # tween to factor
func clear(source: StringName, seconds := 0.0) -> void                 # tween back to 1, then erase
func _process(_d: float) -> void:
    var t := 1.0
    for f in _factors.values(): t *= f
    Engine.time_scale = clampf(t, 0.02, 1.0)
```

`Clock`'s own tweens ignore time scale. Hitstop becomes `Clock.want(&"hitstop", 0.08)` then
`Clock.clear(&"hitstop")` after its unscaled duration. Sources: `hitstop`, `menu`, `parry`
(`12-combat.md` §5), `tell_tutorial` (§9 there).

Opening a spell: `Clock.want(&"menu", 0.12, 0.3)` (ease out); inventory and archive 0.05.
Closing: `Clock.clear(&"menu", 0.2)` (ease in). Menus **always slow, never pause** (owner's
answer). One option: "Slow amount" (0.05 to 0.25).

While a spell is open the player can still walk (slowly, as the world is slow) but the mouse
drives the menu, not the camera; attacks are disabled; the screen gets the `spell_open` mood
(`13-art-direction.md` §6): the world desaturates 40% and the edges darken.

### 6.3 The radial's segments

```
                 [ Quick 1 ]
      [ Throw ]               [ Quick 2 ]
   [ Wands ]       (centre)        [ Potions ]
      [ Scrolls ]             [ Food & seeds ]
                 [ Actions ]
```

- **Outer ring**: 8 segments drawn with `_draw()` inside the spell's `SubViewport` as
  rune-light arcs on the black disc (the wheel reference). Segments: Quick 1, Quick 2,
  Potions, Food & seeds, Actions, Scrolls, Wands, Throw. Empty categories are drawn dim and
  cannot be chosen.
- **Choosing a category** (hover 0.15 s or click) opens the **inner ring** of that
  category's stacks (up to 8; a ninth "more..." opens the inventory filtered to it).
- **The centre** shows the `ItemCard` (compact form) of whatever is hovered.
- **Using**: release or click on an item does its primary use; right click on it shows its
  other uses as a third small ring (Drink / Throw / Drop...). Throw uses enter aim mode on
  close: the arc preview from `12-combat.md` §3 shows, left click throws, right click cancels.
- **Actions** segment: Shout (the old Q), Rest (wait 10 s if nothing is hunting you, heals at
  rest camps), Search (stand still 3 s: finds secret doors and traps within 6 m), Auto explore,
  Travel to stairs, Swap off hand.
- Mouse direction picks the segment: angle of the mouse offset from the centre; dead zone 40
  px. The mouse is made visible and warped to the centre on open, captured again on close.
- Visuals: the hovered segment lifts outward, fills with Torch-coloured rune-light, and its
  icon scales 1.15 (tweened, 0.1 s); segment label in Bangers under the icon; stack count on
  each item. The centre of the disc shows the hovered item large, like the wheel reference.
- Open and close follow the Spell tweens (§1). Sound `ui_open` (a soft chime and a whoosh of
  air; no paper rustle for Spell menus).

Implementation notes: the radial content is one `Control` inside the `SpellCircle`'s
`SubViewport`; `_draw()` arcs with `draw_arc` for the borders and `draw_colored_polygon` for
the fills (16 points per segment). The player script ignores look and attack input while any
spell is open (`if SpellCircle.any_open: ...`).

**Test:** `--radialtest` flag in `main.gd`: opens the radial by script, checks
`Engine.time_scale` reaches 0.12 within 0.35 s of real time, selects Potions, picks the first
potion, asserts the potion count dropped by one and the time scale returns to 1.0 within
0.25 s after closing.

## 7. Quick slots and HUD — task B5

Replace the text lines in `hud.gd` (`_gear`, `_items`) and the flat health bar with the
diegetic pieces of §0. Keep everything else `hud.gd` already does (vignette, crosshair,
hints, title, death and victory cards, perf), restyled.

### 7.1 The projected vitals bar (`player/vitals_projection.gd`)

> **Changed by the owner, 2026-12-07 (this wins over the layout below):** health is a **ring**,
> not a row, hanging in the **top left** of the view, still floating in the world. The quick
> slots are **under** it; status sigils stand beside it; the numbers are inside it.

A bar of magic light projected into the air in front of the Knight, as if cast by the runes
on his gauntlet. It is in the world (a child of the camera, like the spell circles), so it is
lit, fogged a little and glows on nearby surfaces, but it is always readable.

- **Where:** 0.9 m in front of the camera, 0.38 m below eye level, tilted 25° toward the
  viewer, width 0.42 m (scale with FOV so it spans about 30% of the screen width at every
  aspect ratio). Rendered `depth_test_disabled`, so walls never cut it.
- **What it is made of** (all unshaded, additive, using `shaders/spell_ui.gdshader`):
  1. the **health bar**: a row of 20 rune cells (thin rounded quads) that fill left to right in
     Blood red rune-light; the fill edge flickers like a flame; damage taken first shows as a
     white "ghost" segment that drains 0.4 s later (as the `Meter` widget); healing fills with
     a bright sweep;
  2. a **frame**: two thin brass-gold rune lines above and below, with small glyphs at each end
     that slowly turn; the numbers (`24 / 30`) in small warm-white Nunito at the right end;
  3. **status sigils** floating just above the bar (one per status, an icon in a ring whose
     arc drains with the time left);
  4. the **quick slots**: four small rune plates at the right of the bar with item or skill
     icons, charge pips for wands, cooldown sweeps for skills (`14-levels-skills.md`);
  5. a faint **XP thread** under the bar (gold, 1 px tall), filling toward the next level.
- **Motion:** the whole projection sways with head-bob at 30% (it is light hanging in the
  air), lags 0.08 s behind fast mouse turns, and shimmers (scanning rune noise, 0.15 alpha).
  On a hit: the bar shakes 4 px and flashes. Below 30% health: the rune cells crack (a
  jagged dark line through the bar), the bar pulses with the heartbeat of the `low_health`
  mood (`13-art-direction.md` §6), and the red light on the floor grows.
- **Build:** draw the bar in a `SubViewport` (1024 x 160, transparent) as `Control`s with the
  Spell theme, update it only when a value changes or during a tween, and show it on a
  `QuadMesh` with `spell_ui.gdshader`. Sigils and slots live in the same viewport.
- **Dims** to 40% after 4 s with no change and full health; returns at once on any change or
  when Tab is held.

### 7.2 The rest

| Where | What |
|---|---|
| Reticle | Breath ring (`12-combat.md` §4), zone tick, and the quick-slot arc echo |
| Target | rune arc over the target's head: health, **poise**, nemesis name and rank badge if named |
| Objects | `Label3D` rune prompts at the object |
| Top right (Paper) | floor and act ("FLOOR 4 · THE DROWNED WORKS") shown for 4 s on arrival and when Tab is held; gold and keys shown next to it while Tab is held; the hunter drum icon stays while a nemesis hunter is on the floor (`07-nemesis.md` §7) |
| Right edge (Paper) | toasts |
| Bottom, above the prompt (Paper) | message log: last 3 lines, fading after 6 s; L opens the full log |
| Map | **M** conjures the automap (`ui/automap.gd`) as a Spell circle: the map drawn in rune-light on the black disc, your position a torch-coloured dot |

Keys 1-4 use the quick slots (they replace the hard-coded brew and firebomb keys). On a new
run, quick slots are pre-bound to the starting kit.

## 8. Other screens (each its own scene script under `ui/`)

| Screen | Opens | Contents |
|---|---|---|
| **Pause** | Esc, and automatically when the browser tab loses focus | Resume, Options, Who's after me, Archive (lore + bestiary), Controls, Abandon run. Big title "PAUSED" in Bangers on a rotated panel. This system menu is the only true pause; every game menu slows time instead (§6.2) |
| **Options** | pause | mouse sensitivity, invert Y, FOV 70-100, master/sfx/music volume, radial hold or toggle, menu slow amount, combat assists (`12-combat.md` §9), show damage numbers, reduce flashes, erase profile (two-step confirm) |
| **Who's after me** | pause, or hold Tab and hover the drum icon | `07-nemesis.md` §8 |
| **Archive** | pause, and the archivist in the hub | tabs: Fragments (found / total per category, text of found ones), Bestiary (each monster met: job, counter, kills, deaths to it), Items (every identified item ever, with its lore), Clones (each past clone: number, depth, cause, killer) |
| **Death** | on death | `08-story-hub-meta.md` §3 |
| **Victory** | on win | the ending panel sequence, run stats, unlocks |
| **Shop / altar / pedestal** | E on a merchant, altar, cage | the offered items as large slots with cards; price in gold or cost (HP, keys); one-line consequence ("The others will vanish.") |
| **Hub talk** | E on a hub NPC | `08-story-hub-meta.md` §5: portrait panel (the NPC's face rendered by a `SubViewport` camera aimed at its head), name in Bangers, line in Nunito 24, 2-4 reply options as buttons |
| **Credits** | title, pause | fonts, icons, sounds, models, tools |
| **Title** | game start | logo in Bangers over a slow camera drift through the hub; Continue (if a run save exists), New clone, Options, Credits |

## 9. Tests for the UI

- `--hudshot` (exists) produces screenshots; extend it to render the inventory, radial,
  item card, pause, death and archive at 1920x1080 and 1024x640 into `build/shots/`.
- Check by eye in those screenshots: no text clipped, nothing outside the screen, panels
  readable on the darkest floor.
