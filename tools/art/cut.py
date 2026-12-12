"""Cuts the approved 2x2 creature sheets into one reference picture per creature.

    python tools/art/cut.py        -> raw/concepts/creatures/cut/<name>.png
"""
import os
from PIL import Image

SRC = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", "..", "raw", "concepts", "creatures"))

NAMES = {
    "01_goblins_core": ("goblin_grunt", "goblin_shieldbearer", "goblin_archer", "goblin_pyromaniac"),
    "02_goblins_craft": ("goblin_mystic", "goblin_engineer", "goblin_berserker", "goblin_warchief"),
    "03_ogres": ("ogre", "ogre_cook", "ogre_shaman", "ogreling"),
    "04_beasts": ("rat", "jackal", "spitter", "cave_spider"),
    "05_constructs": ("brass_sentry", "clockwork_hound", "gear_spider", "repair_drone"),
    "06_dead_and_odd": ("skeleton", "drowned_zombie", "stalker", "monkey"),
    "07_oddities": ("bloat", "mimic", "bog_monster", "bat"),
    "08_bosses": ("war_boiler", "lich", "drowned_horror", "battle_statue"),
}
# sheet 1 has name captions under each creature: stop above them
CAPTIONED = {"01_goblins_core": ((0.0, 0.465), (0.515, 0.953))}


def main():
    out = os.path.join(SRC, "cut")
    os.makedirs(out, exist_ok=True)
    for sheet, names in NAMES.items():
        path = os.path.join(SRC, "sheet_%s.png" % sheet)
        if not os.path.exists(path):
            print("no", path)
            continue
        im = Image.open(path).convert("RGB")
        w, h = im.size
        rows = CAPTIONED.get(sheet, ((0.0, 0.5), (0.5, 1.0)))
        for i, name in enumerate(names):
            col, row = i % 2, i // 2
            top, bottom = rows[row]
            # a few pixels in from the middle, so dividing lines are left out
            box = (col * w // 2 + 4, int(top * h) + 4, (col + 1) * w // 2 - 4, int(bottom * h) - 4)
            im.crop(box).save(os.path.join(out, name + ".png"))
        print(sheet, "->", ", ".join(names))


if __name__ == "__main__":
    main()
