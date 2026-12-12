# Riders

First set (2026-11-29): a male and a female jockey, one face and one hair style each, and
a helmet. Meshy `image_to_3d` (`meshy-t2.5` + `meshy-n1`) from concept images, then split,
rigged, animated and fitted in headless Blender.

| File | Slot | Notes |
| :--- | :--- | :--- |
| `jockey_m.glb`, `jockey_f.glb` | Outfit | 1.80 m and 1.70 m with head; skeleton and clips |
| `head_m.glb`, `head_f.glb` | Head | origin on the `Head` bone |
| `quiff.glb`, `ponytail.glb` | Hair | includes a scalp cap that fills the gaps |
| `bone_helmet.glb` | Headgear | fitted to the male head; the female fit is in its `.tres` |
| `*_mask.png` | - | red skin, green hair, blue dyeable cloth (the helmet shell dyes with the outfit) |

Clips: `stand`, `ride`, `idle`, `sprint_crouch`, `lean_left`, `lean_right`, `jump`,
`brace`, `hit`, `bash` (to the right), `bash_l`, `cheer`.

Editable file: `raw/riders.blend`. The scripts in `beast-rig\riders\` rebuild everything:
`r04_build.py`, then `r05_clips.py` on the blend, then `r08_parts.py` (system Python;
it rewrites `riders/parts/*.tres`, so it overwrites fits saved from the lab).
