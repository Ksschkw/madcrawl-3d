# Handoff, 2026-12-07

For the next agent. Deadline: **18 Dec 2026, 11:59pm PT** (jam build = end of M4).

## The job (owner's words)

"Proceed with the implmentation of plan. The story...need a story. Give me space to do later but for
now gameplay. Use Meshy MCP to make stuff n art style, for creatures use gemini to generate how the
templates first and for me to aprve, try and maximize prompts. Use blender to rig and animate new
anmations and non human models. Use meshy or mixamo aimations if possible"

Plan: `docs/plan/README.md` (read order and rules). Departures: `docs/plan/QUESTIONS.md`.
Decisions: `docs/decisions/`. Story is the owner's to write: `docs/story/STORY.md`.

## Owner's feedback and rulings so far

| Said | State |
|---|---|
| Eyes are dots, no whites | Done |
| Animations flow into each other | Done (`creature_model.gd`, `tools/test_blend.gd`) |
| Menu circles "a lil too big" | Done (wheel and map `fill = 0.61`) |
| Health is a circle in a top corner, items under it, still floating in the world | Done, owner has not commented yet |
| **Minimap always shows** | Done (`ui/minimap.gd`), owner has not commented yet |
| **"UI should not be borign or plain ever"** | **NOT done: do this first** (below) |
| Burn: player takes x0.7, monsters as planned, water/wet gets you out | Done; real player total is about 17, not the 12 quoted to the owner |
| Creatures: approve everything; goblins and ogres first, check in game, then the rest | In progress (below) |
| Add a GodotPrompter section to CLAUDE.md | Owner said no; don't ask again |

## Done

- **M1 (A1-A7):** complete and tested.
- **M2:** B1 theme/widgets/fonts/icons, B2 inventory model, B3 inventory screen, B4 `Clock` and
  radial spell circle, B5 health ring, quick slots and new HUD.
- Goblin and ogre models (see Enemies), animation blending, minimap.

## Left, in order

### 1. UI is never plain (owner, 2026-12-07)

Still flat or default. Suggested treatment:

- `ui/widgets/ink_panel.gd`: it backs the teaching hint, "click to look" banner, controls card,
  toasts, death/victory card and full log, so one `_draw()` fixes them all: wobbly inked edge, hard
  drop shadow, halftone corner, brass rivets, optional round icon badge. `ItemCard` does not use it.
- Objective line (top centre, bare text): a ribbon banner with an icon.
- Message log lines (bare text): slanted caption strips that slide in.
- Pickup prompt (`_prompt` Label3D in `ui/hud.gd`): a drawn plaque (SubViewport + Sprite3D, like
  `ui/target_arc.gd`) with a key cap, item icon, name and description. Tests read `_prompt.visible`.
- `KeyHint`: caps that look like keys.
- Death/victory: stat tiles with icons instead of a paragraph.
- World `Label3D`s use the default font: loot names, STAIRS DOWN, LOCKED, "!" alert, lock-on "V",
  damage numbers. Use `GameTheme.TITLE`.

Seen in screenshots: the "click to look" banner covers the pickup prompt; a loot name shows through
behind the map circle; floor/gold/keys under the minimap are small because of the tilt.

### 2. Enemies (as last told to the owner, who pasted it into this handoff request)

No new enemy types yet. Some enemies look different; who you fight and how they behave is unchanged.

- **New looks:** 12 goblin and ogre models with blended animations and dot eyes, in
  `creatures/models/`. Only `goblin_grunt` and `ogre` are used (`creatures/monster.gd`).
- **Built but not in play:** the other goblin roles (archer, berserker, engineer, mystic,
  pyromaniac, shieldbearer, warchief), `ogre_cook`, `ogre_shaman`, `ogreling`. Connecting them is the
  quickest way to more to fight.
- **Not made (20, all approved):** rat, jackal, spitter, cave_spider, brass_sentry,
  clockwork_hound, gear_spider, repair_drone, skeleton, drowned_zombie, stalker, monkey, bloat,
  mimic, bog_monster, bat, war_boiler, lich, drowned_horror, battle_statue. Templates:
  `raw/concepts/creatures/cut/`. Non-humanoids need quadruped or Blender rigging.
- Pipeline: Meshy t2.5 + mixamo rig, `tools/art/build_models.py`, `tools/art/biped.py`,
  check with `view_all.gd` / `-- --lineup`.

### 3. Plan tasks

- **M2:** B6 potions, scrolls, wands, throwables, food, keys; B7 identification; B8 enchanting;
  B9 charms and boons; F1-F8 combat (`12-combat.md`); G4 mood shader; H1-H3 levels and skills.
- **M3:** C1-C7. **M4:** D1-D10, G1-G3, G5, H4, J1-J4, K1-K5.
- Meshy props and items.
- Not read yet: plan files 05, 07, 09, 14.
- Not checked recently: web export (45 fps, under 50 MB).
- Credits screen must say "Icons by game-icons.net contributors (CC BY 3.0)" and list the fonts.

## How to work here

- Godot 4.7, GL Compatibility, web. `G=/c/Users/hmmm/Godot_v4.7-stable_win64_console.exe`
  (window: `C:\Users\hmmm\Godot_v4.7-stable_win64.exe`). Blender 4.5 under Program Files.
- New `class_name`: run `"$G" --headless --path . --import` first.
- Headless tests: `"$G" --headless --path . --script res://tools/test_<data|effects|bags|saves|pack|blend>.gd`
- Combat and bots: `"$G" --headless --path . -- --combattest --seed=1234`;
  `-- --bot --seed=9 --depth=2` (also 31/3, 77/4, 5/5).
- UI (needs a window): `"$G" --path . --resolution 1370x749 -- --<pack|radial|vitals>test --seed=1234`;
  also `--hudshot`. Shots: `%APPDATA%\Godot\app_userdata\fun-rpg\shots\`. Look at them.
- This screen clamps windows to about 1370x749. For ultrawide use 1376x576; 1024x640 for small.
- Last run: all six headless tests, combattest, bots 9/2 and 31/3, and the pack, radial and vitals
  UI tests passed. Bots 77/4 and 5/5 were not run.
- A launch with no `--` arguments writes the real run save. `profile.json` is the owner's: keep it.
- Not a git repo. Early backup: `C:\Users\hmmm\fun-rpg-backup-2026-12-07`. Many files are CRLF.
- Meshy credits: 1794 at last check. The godot-ai MCP server fails to connect.
- Invoke the matching `godot-prompter:*` skill before building a system, and say which pattern you
  picked and rejected.
- Owner's global rule: before stopping because you need them, use `notify-when-blocked` +
  AskUserQuestion.
- **Never deploy or enter the jam from this machine's OpenGame account.** Local `opengame check`
  only (`docs/decisions/2026-12-06-core.md`); someone else enters it.
- **Disk C: is nearly full** (245 MB to 1.7 GB free today, swinging). Largest temp item:
  `%LOCALAPPDATA%\Temp\snapshot-83KDC9` (2.1 GB, dated 06 Dec, not known to be ours: ask first).

## New UI files

`ui/floating_view.gd` (corner projections), `ui/minimap.gd`, `ui/explored.gd`, `ui/map_art.gd`
(shared by minimap and `ui/automap.gd`), `player/vitals_projection.gd` (health ring).
