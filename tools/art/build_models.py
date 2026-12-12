"""Runs tools/art/biped.py over every rigged download in raw/meshy.

    python tools/art/build_models.py [name ...]        (no names: all that are downloaded)

Sizes are in metres. eye_up, eye_gap, eye_r: shares of the height (eye_up from the floor, read
off raw/concepts/creatures/cut). Look at the result with tools/art/view_all.gd and tune here.
"""
import os
import subprocess
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
BLENDER = r"C:\Program Files\Blender Foundation\Blender 4.5\blender.exe"
DONOR = "raw/meshy/goblin_grunt.glb"

#            name                 height  tex   eye_up eye_gap eye_r
BIPEDS = {
    "goblin_grunt":        (1.30, 1024, 0.790, 0.065, 0.036),
    "goblin_shieldbearer": (1.32, 1024, 0.850, 0.040, 0.030),
    "goblin_archer":       (1.28, 1024, 0.710, 0.055, 0.034),
    "goblin_pyromaniac":   (1.28, 1024, 0.750, 0.055, 0.034),
    "goblin_mystic":       (1.38, 1024, 0.620, 0.055, 0.032),
    "goblin_engineer":     (1.28, 1024, 0.675, 0.055, 0.034),
    "goblin_berserker":    (1.38, 1024, 0.632, 0.055, 0.032),
    "goblin_warchief":     (1.62, 1024, 0.695, 0.050, 0.028),
    "ogre":                (2.60, 1024, 0.900, 0.033, 0.024),
    "ogre_cook":           (2.55, 1024, 0.830, 0.036, 0.024),
    "ogre_shaman":         (2.75, 1024, 0.750, 0.034, 0.023),
    "ogreling":            (1.70, 1024, 0.720, 0.050, 0.030),
    # Madcrawl set (2026-12-11): eyes are painted on, so the live dots are made vanishingly small
    "lich":                (2.30, 1024, 0.850, 0.030, 0.001),
    "stalker":             (2.40, 1024, 0.900, 0.030, 0.001),
    "skeleton":            (1.90, 1024, 0.850, 0.030, 0.001),
    "drowned_zombie":      (1.75, 1024, 0.800, 0.030, 0.001),
    "brass_sentry":        (2.20, 1024, 0.850, 0.030, 0.001),
    "knight":              (1.80, 1024, 0.900, 0.030, 0.001),
}


def main():
    names = sys.argv[1:] or [n for n in BIPEDS if os.path.exists(os.path.join(ROOT, "raw", "meshy", n + ".glb"))]
    out_dir = os.path.join(ROOT, "creatures", "models")
    os.makedirs(out_dir, exist_ok=True)
    for name in names:
        h, tex, up, gap, r = BIPEDS[name]
        out = os.path.join(out_dir, name + ".glb").replace("\\", "/")
        res = subprocess.run([BLENDER, "-b", "--factory-startup", "-P", "tools/art/biped.py", "--", "model", DONOR,
                              "raw/meshy/%s.glb" % name, out, str(h), str(tex), str(up), str(gap), str(r)],
                             cwd=ROOT, capture_output=True, text=True, errors="replace")
        lines = [x for x in res.stdout.splitlines() + res.stderr.splitlines()
                 if x.startswith("MODEL") or "Error" in x or "Traceback" in x]
        ok = any(x.startswith("MODEL") for x in lines)
        print(("ok   " if ok else "FAIL ") + name + ("" if ok else "\n" + "\n".join(lines[-8:])))


if __name__ == "__main__":
    main()
