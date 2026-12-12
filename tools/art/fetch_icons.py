"""Downloads the game-icons.net SVGs the UI uses into assets/icons, under our own names
(docs/plan/02 §2). CC BY 3.0: authors are listed in assets/icons/CREDITS.md and the game's
credits must say "Icons by game-icons.net contributors (CC BY 3.0)".

    python -I tools/art/fetch_icons.py          (only fetches what is missing)

Each SVG is turned into a white shape with no background, so the theme can tint it.
"""
import json
import os
import re
import urllib.request

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "icons")
TREE = "https://api.github.com/repos/game-icons/icons/git/trees/master?recursive=1"
RAW = "https://raw.githubusercontent.com/game-icons/icons/master/"

# our name: icon names to try, first that exists wins
WANT = {
    # general
    "health": ["health-normal"], "breath": ["lungs"], "gold": ["two-coins"], "key": ["key"],
    "sunshard": ["crystal-shine"], "potion": ["round-bottom-flask"], "scroll": ["scroll-unfurled"],
    "wand": ["crystal-wand"], "charm": ["gem-pendant"], "food": ["meat"], "seed": ["sprout"],
    "weapon": ["broadsword"], "armour": ["leather-vest"], "shield": ["round-shield"], "torch": ["torch"],
    "throwable": ["molotov", "fire-bomb", "unlit-bomb"], "unknown": ["uncertainty", "help"],
    "eye": ["eyeball"], "skull": ["death-skull"], "flame": ["flame"], "droplet": ["drop"],
    "snowflake": ["snowflake-2"], "bolt": ["lightning-arc"], "gas": ["poison-gas"], "web": ["spider-web"],
    "rune": ["rune-stone"], "chasm": ["falling", "fall-down"], "execution": ["drop-weapon"],
    "captain": ["crown"], "warchief": ["flying-flag"], "hunter": ["drum"], "patrol": ["footprint"],
    "pack": ["knapsack", "backpack"], "mouse": ["mouse"],
    # statuses (03-items.md §2), named by their id
    "burning": ["fire-silhouette", "small-fire"], "wet": ["water-splash"], "poisoned": ["poison-bottle", "skull-crossed-bones"],
    "caustic": ["acid-blob", "acid"], "confused": ["misdirection"], "paralysed": ["stoned-skull", "static", "frozen-body"],
    "nauseous": ["vomiting"], "blind": ["sight-disabled"], "darkened": ["night-sleep", "moon"],
    "hallucinating": ["star-swirl", "psychic-waves"], "hasted": ["sprint"], "slowed": ["snail"],
    "levitating": ["feather"], "fire_immune": ["fire-shield"], "telepathic": ["brain"],
    "invisible": ["invisible"], "shielded": ["magic-shield"], "regenerating": ["healing", "regeneration"],
    "strong": ["biceps"], "weakened": ["broken-bone"], "frozen": ["frozen-block", "ice-cube"],
    "petrified": ["stone-block"], "stuck": ["cobweb", "sticky-boot"], "discordant": ["crossed-swords"],
    "afraid": ["terror"], "entranced": ["spiral-bloom", "hypnotize", "vortex"], "berserk": ["enrage"],
    "focused": ["on-target"], "limping": ["crutch", "foot-trip", "broken-bone"], "dazed": ["knocked-out-stars"],
    "burdened": ["weight"], "sanctified": ["holy-symbol", "angel-wings"], "marked": ["crosshair", "target-arrows"],
}


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "icon-fetch"}), timeout=60) as r:
        return r.read()


def clean(svg):
    """White shape on nothing: drop the black square game-icons draws behind it."""
    text = svg.decode("utf-8")
    text = re.sub(r'<path d="M0 0h512v512H0z"[^>]*/>', "", text)
    return text


def main():
    os.makedirs(OUT, exist_ok=True)
    paths = {}
    for x in json.loads(get(TREE))["tree"]:
        p = x["path"]
        if p.endswith(".svg") and ".." not in p:
            paths.setdefault(p.rsplit("/", 1)[-1][:-4], p)
    credits, missing, got = [], [], 0
    for name, tries in sorted(WANT.items()):
        src = next((paths[t] for t in tries if t in paths), None)
        if src is None:
            missing.append(name)
            continue
        credits.append("| %s | %s | %s |" % (name, src[:-4], src.split("/")[0]))
        dest = os.path.join(OUT, name + ".svg")
        if os.path.exists(dest):
            continue
        text = clean(get(RAW + src))
        if not text.lstrip().startswith("<svg") or "<script" in text:
            missing.append(name + " (not a plain svg)")
            continue
        with open(dest, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        got += 1
    with open(os.path.join(OUT, "CREDITS.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write("# Icons\n\nIcons by game-icons.net contributors (CC BY 3.0, "
                "https://creativecommons.org/licenses/by/3.0/). Source: https://github.com/game-icons/icons\n"
                "Changed: the background square is removed and they are tinted in game.\n\n"
                "| our name | icon | author folder |\n|---|---|---|\n" + "\n".join(credits) + "\n")
    print("fetched", got, "of", len(WANT), "missing:", missing)


if __name__ == "__main__":
    main()
