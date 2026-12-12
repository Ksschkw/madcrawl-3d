# Roadmap Execution (M2 -> M3 -> M4)

## Milestone 2 — Wave 1 (Disjoint Parallel)
- [ ] Worker 1 (`B6-B9`): Potions, scrolls, wands + affixes, throwables, food/seeds, charms, boons, runics, identification, strength reqs, new effect verbs.
- [ ] Worker 2 (`G4`): `MoodData`, `shaders/mood.gdshader`, `ui/mood.gd` (`MoodDirector`).
- [ ] Worker 3 (`H1-H3`): `SkillData` (6 branches x 7 nodes), `game/xp.gd`, `ui/skill_tree.gd` (constellation 3D sphere UI).

## Milestone 2 — Wave 2 (Integration)
- [ ] Combat depth (`F1-F8`): Breath ring, off-hand guard/parry/wand/throw, Q kick, heavy hold, context moves, hit zones, enemy poise & reactions + tells, encounter cards.
- [ ] Wire `B6-B9` (identification, enchanting, runics, charms, boons), `G4` (`MoodDirector`), `H1-H3` (`XpSystem`, `K` skill tree, actives on quick slots) into `player.gd`, `hud.gd`, `inventory.gd`, `radial.gd`, `main.gd`.
- [ ] Verify M2: `test_data`, `test_effects`, `test_bags`, `test_saves`, `test_pack`, `test_blend`, `test_gen`, `--combattest`, `--packtest`, `--radialtest`, `--vitalstest`, `--moodshot`, `--xptest`, `--bot`.

## Milestone 3 — Reactive World, 8 Floors in 3 Acts, Machines
- [ ] Read `04-world-sim.md` and `05-floors-and-machines.md`, implement `C1-C7` + verify.

## Milestone 4 — AI/Patrols, Nemesis, Story/Hub/Archive, Bosses, Factions, Web/45fps
- [ ] Read `07`, `08`, `09`, `11`, `15`, `16`; implement `D1-D10`, `G1-G3/G5`, `H4`, `J1-J4`, `K1-K5`, `docs/story/STORY.md`, creature pipeline & web/perf check.
