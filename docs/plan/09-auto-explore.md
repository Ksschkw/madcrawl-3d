# 09. Auto explore and travel

Skills to invoke first: `godot-prompter:ai-navigation`, `godot-prompter:player-controller`,
`godot-prompter:input-handling`.

Brogue's `x` (explore) and `>` (travel to stairs), in first person. The player presses a key;
the Knight walks on his own until something interesting happens, and the camera turns
smoothly to where he walks. Any input takes control back at once.

## 1. Controls

| Key | Does |
|---|---|
| **X** (also in the radial's Actions) | auto explore |
| **G** (also in the radial) | travel to the stairs (or the nearest known down-way: stairs, a known chasm edge if you choose it from the map) |
| Click on the map spell (M) | travel to that spot, if it is known and reachable |
| Any movement key, mouse look past 40 px, attack, dodge, Tab, E | stops it |

## 2. What "explored" means

Add `explored: PackedByteArray` to `Fov` (`world/fov.gd`): a cell becomes explored once it has
been `seen` (the existing per-frame array) at any time on this floor. The automap already
draws what you have seen; make it read `explored`. Magic mapping marks cells explored-by-map
(value 2: drawn fainter, and explore still visits them).

## 3. The explore algorithm (`player/auto_explore.gd`, a child node of `Player`)

Every 0.5 s while active (not every frame):

1. **Targets**, in this order of preference:
   a. a known item lying on an explored cell that the player has not yet stepped near
      (skip items you dropped, items in machines' cages, and items marked "leave");
   b. the nearest **frontier** cell: an explored, walkable cell with at least one unexplored
      walkable neighbour;
   c. nothing left: say "Explored." (toast) and, if the stairs are known, offer "[G] travel to
      the stairs".
2. Path with the floor's `AStarGrid2D` (`main.astar`), with extra weight on cells the player
   should avoid: known traps (solid), fire (solid), gas over 0.15 (weight 8), deep water (4),
   chasm and chasm edge (solid/weight 4), lava (solid), webs (6). Never path through an
   unrevealed secret door, a locked door or a portcullis.
3. Walk: set the player's movement input to the direction of the next path cell (feed the
   same velocity code the keyboard uses, at walking speed, never sprinting). Turn the body
   toward the path with `rotate_toward` at 4 rad/s; tilt the head pitch back toward level
   at 2 rad/s. Open doors by walking into them (exists). Pick up items on arrival if there is
   room (as E does).
4. On arrival at a frontier, look around: turn 90° left, then 180° right over 1 s, so the FOV
   reveals the room (the first-person version of Brogue's instant room reveal).

## 4. When it stops (Brogue's interruptions)

Stop and show the reason as a one-line hint:

| Reason | Hint |
|---|---|
| a hostile creature comes into view (sees or is seen) | "A goblin!" (its name) |
| you take damage | "Ouch." |
| health falls below 50% | "You're hurt." |
| a new feature comes into view: altar, cage, lever, plate (revealed), shrine, merchant, stairs, machine | "An altar." |
| an item you cannot pick up (full pack) | "Your pack is full." |
| a status starts (burning, poisoned...) | the status name |
| a hunter's drums start | "Drums..." |
| you step on a revealed plate on the path (should not happen: it is avoided) | |

Travel to stairs stops for the same reasons except new features. Auto explore never starts
while any hostile is hunting you ("Not with enemies near.").

## 5. Searching and resting while exploring

When the frontier is empty but the floor has fewer rooms explored than `map.rooms.size()`,
the remaining rooms are behind secret doors: explore walks to the dead end nearest an
unexplored room and **searches** 3 s (the Search action, `04-world-sim.md` §11) before giving
up with "Explored. Something feels hidden."

## 6. Test

`--exploretest`: builds floor 2 with no monsters (`_populate` skipped), starts auto explore,
runs 300 s of game time at time scale 4, and prints the share of walkable cells explored
(must be ≥ 95% of reachable cells outside secret rooms), the number of stops, and whether it
ever walked into fire or a known trap (must be 0).
