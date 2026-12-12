# Open questions

The implementer adds one line per ambiguity: file, question, what was chosen. The owner
answers here or overrules in the plan file. Seeded with the assumptions made while writing
the plan (2026-12-07):

| File | Question | Assumed |
|---|---|---|
| README | Does "Levels" mean dungeon floors or character levels? | Floors (8 in 3 acts). No XP, as `docs/design.md` decides; shrine boons are the "level-up" moment |
Ans: Yes floors, but thinking about it there should be a level system yeah and XP. Nice skills to choose for a good skill tree, that can be levelsd up.
→ Done: `14-levels-skills.md` (XP, levels, 6-branch skill tree with ranks, actives on quick slots, constellation UI).


| 13 §4 | "Faces would lack features": does this include goblins? | No: humans, clones, the Lucid and Hollows are featureless; goblins keep simple expressive faces because nemesis goblins need recognisable faces and scars.  |
Answeres: Well add eyes to features only eyes. So expression can be changed
→ Done: `13-art-direction.md` §4 (eyes only for everyone, with lids and an expression rig), `07-nemesis.md` §2, `10-assets-meshy.md` §3.

| 02 §7.1 | Health on the wrist only, or also a bar? | Wrist gauge plus low-health mood; a "classic health bar" option for players who want it |
ANswer: Health should be a bar, should look like a projected magic display
→ Done: `02-ui-inventory-radial.md` §7.1 (the wrist gauge is gone; a projected rune bar hangs low in view).


| 02 §6.2 | Do menus pause or slow? | Slow, tweened (0.12 for the radial, 0.05 for the inventory); an accessibility option makes them pause |
Answer: Slow
→ Done: the pause option is removed; only Esc's system menu pauses (`02` §6.2, §8).

| 12 §1 | Kick moves from right click to Q (right click becomes the off-hand: guard, parry, zap, throw) | Yes; shout moves into the radial |


| 03 | Rings and staffs removed | Yes; wands recharge like staffs; ring effects became charms |

| 08 §1 | Story frame: the clone story replaces the generic recurring cast | Yes; the funny tone moves to the Lucid, goblins and allies |



| 10 §4 | Which Meshy account pays for credits? | The entrant's, per `docs/decisions/2026-12-06-core.md`. Ask before generating anything |
| README | Run length grows from 5 floors to 8 | Build acts in order; while act III is unfinished, `MAX_DEPTH := 6` and the run ends at the Ogre King |
Aswer: THe bosses should be way better. A lich. Way more dangerous stuff. THe fuck is a Ogre King?? Did u see all other mobsters
→ Done: `15-bosses.md`. Ogre King retired. Floor 3: War-Boiler or Great Cube; floor 6: the Lich (phylactery hidden on the floor) or the Drowned Horror; a mini-boss on every floor from 2 (Battle Statue, Monkey King, Black Jelly, Vampire, Juggernaut Beetle, Dragon, Beholder, Vampire Lord, Engine Golem...); a 3-phase final with the Sun-Engine and a collapsing arena; out-of-depth spawns, earlier elites, ambush rooms.

Still open: the Meshy account question (10 §4).

## Added while building M1 (2026-12-07)

| File | Question | Assumed |
|---|---|---|
| 03 §2 / 11 | Burning is 0.8 per 0.2 s tick for 6 s = 24 damage, and the player has 30 health. The autoplay bot died to it once. Intended? | Owner (2026-12-07): x0.7 for the player (about 17), monsters as the plan; water or wet is the way out |
| 04 §4 | Does the player catch fire from burning cells, as creatures do? | Yes (the old code never burned the player) |
| 10 / 03 §8 | Does a thrown fire flask hurt the thrower? | Yes, anyone in its radius, the player included |
| 01 §3 | Which targets does an effect hit? | With `radius`: every actor in it. Without: the context's target only |
| 01 §4 / 04 §13 | Fire meeting a wet creature | Only dries it (both end); it does not catch |
| 04 §3 | Web: "3 struggles" | For now the web is used up and holds for 3 s; struggling comes with combat |
| 04 §5 | Freezing water terrain | Ice is a surface until the new terrain kinds are added (task C1) |
| 01 §7 | Is run.json written again after it was loaded? | Not until the next floor, so reloading a tab cannot replay a floor |
| 01 §7 | Test and headless runs | Use `profile_test.json`, never the real profile |
| 01 §8 | Bag positions after resuming a tab | Bags are rebuilt from the run seed; draw positions are not saved |
| 02 §4 | I opens the pack, but J L I K were the stuck-mouse look keys | Look up moved to U (J L U K) |
| 02 §6.1 | Disc at 70% of screen height | The pack takes 86%: at 70% its text is too small in a 1024x640 window |
| 02 §6.1 | Menus under 3/4-size 3D rendering | The world renders at full size while a spell is open, so its text is sharp |
| 02 §6.3 | Warp the mouse to the centre | A browser does not allow it: the mouse stays captured and steers the wheel's own pointer |
| 02 §6.3 | Actions: rest, search, auto explore, travel | Only shout, throw the off hand and open the pack until those exist |
| 02 §6.3 | Third ring of other uses, throw aim arc | Other uses are in the pack for now; the aim arc comes with 12 §3 |
| 02 §7.1 | Bar drawn with spell_ui.gdshader, additive | Its own small shader (rune_bar), not additive, so it reads on bright walls |
| 02 §7.1 | XP thread, wand charge pips, skill cooldown sweeps | Come with the XP, wand and skill tasks |
| 02 §7.2 | No corner minimap; map only as a spell circle (owner changed it: always shown) | Round dial floating top right, turns with you, floor/gold/keys under it; M still conjures the big map |
| 02 §7.1 | Bar low in the centre (owner changed it: ring, top left, items under it) | A quarter of the screen high, a little more in small windows; edge shading is cleared around it |
| 02 §7.2 | Breath ring, poise on the target arc, act names, hunter drum | Come with their combat, nemesis and act tasks |
| 02 §7.2 | Message log above the prompt | Bottom left, under the controls card |
| 02 §7.2 | L opens the log, but L also turns a stuck view | The log opens on L only while the mouse is captured |
| 02 §5 | Card lists every use | Only uses that work today are listed (throwing weapons, armour decoys come with their tasks) |
