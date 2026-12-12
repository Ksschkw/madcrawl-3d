"""Ask Gemini (agy) for creature template sheets, four creatures to a picture, to spend as
few image generations as possible. The owner approves them before anything goes to Meshy.

    python tools/art/concepts.py                 every sheet that is still missing
    python tools/art/concepts.py goblins ogres   only these (made again even if present)
"""
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "raw", "concepts", "creatures")
REFS = {
    "style_chunky.png": os.path.join(ROOT, "docs", "references", "art_05_chunky_stylized_3d_characters.png"),
    "style_ink.png": os.path.join(ROOT, "docs", "references", "art_04_inked_2d_comic_tails_of_iron.png"),
}

LAYOUT = (
    "A game character model sheet. Exactly FOUR separate full-body creatures in a 2x2 grid: top-left, "
    "top-right, bottom-left, bottom-right. Each one sits alone in the middle of its own quarter with a wide "
    "empty margin; nothing touches, overlaps or crosses into another quarter. No dividing lines, no frames. "
    "The CAPITAL names below only tell you which creature is which: never write them, a caption or any "
    "other letters anywhere in the picture."
)
STYLE = (
    "Style: stylised hand-painted fantasy steampunk 3D game asset. Chunky exaggerated proportions: big head, "
    "big hands and feet, compact body, short legs, oversized headgear and gear. Slightly wonky rounded shapes, "
    "painted gradients (light on top, dark below), soft baked shading, muted greens, browns and slate with ONE "
    "hot orange-red accent on each creature, brass and copper details. The attached pictures show style only: "
    "never copy their characters, logos or text. Plain flat light grey background, even soft lighting, no "
    "ground shadow, no ink outlines, no motion effects, no text, no labels, no watermark."
)
HUMANOID = (
    "Each is shown straight from the front, orthographic look, in a T-pose: arms straight out to the sides, "
    "legs apart, hands empty with separated fingers, no weapon, nothing held. The face is a completely smooth "
    "blank surface: NO eyes, NO nose, NO mouth, NO eyebrows (animated eyes are added later in the engine). "
    "Identity comes from head shape, ears, horns, headgear, skin colour, scars and warpaint."
)
BEAST = (
    "Each is shown in a three-quarter front view, standing neutrally on all its legs, legs clearly separated "
    "from each other and from the body so it can be rigged. NO eyes painted: leave two smooth shallow eye "
    "sockets (animated eyes are added later in the engine)."
)

SHEETS = {
    "01_goblins_core": (HUMANOID, [
        "GOBLIN GRUNT: small, green, huge ears, dented cooking-pot helmet, sack-cloth tunic, rope belt with junk",
        "GOBLIN SHIELDBEARER: stocky olive goblin, riveted bucket helm with a slit, a round barrel-lid shield "
        "strapped on its back, one big scrap pauldron",
        "GOBLIN ARCHER: lanky yellow-green goblin, pointed leather hood with a feather, quiver of crooked arrows "
        "on the back, arm bracer",
        "GOBLIN PYROMANIAC: sooty dark-green goblin, brass welding goggles pushed up on a leather cap, belt of "
        "corked orange fire flasks, scorched apron",
    ]),
    "02_goblins_craft": (HUMANOID, [
        "GOBLIN MYSTIC: pale mint goblin, tall crooked hat with gears and a candle, ragged robe, bone necklaces",
        "GOBLIN ENGINEER: teal-green goblin, brass diving-style cap with a lamp, tool harness, wrench holsters, "
        "backpack with pipes and a pressure gauge",
        "GOBLIN BERSERKER: red-brown goblin, horned skull helmet, bare scarred chest, warpaint stripes, spiked "
        "leather wraps",
        "GOBLIN WARCHIEF: big broad goblin, crowned iron-and-bone helm, fur-collared cape, trophy belt, plate "
        "pauldrons",
    ]),
    "03_ogres": (HUMANOID, [
        "OGRE: huge round-bellied grey-tan ogre, tiny head, tusk-shaped chin guard, loincloth, strapped iron "
        "knee plate",
        "OGRE COOK: huge ogre with a stained apron, a dented pot on its head, ladle-and-cleaver belt, rolled "
        "sleeves",
        "OGRE SHAMAN: huge ogre with an antlered fur hood, copper lightning rods strapped to its back, painted "
        "rune stripes, glowing blue-orange charms",
        "OGRELING: a baby ogre, pudgy and clumsy, oversized adult helmet slipping over its head, a bib",
    ]),
    "04_beasts": (BEAST, [
        "GIANT DUNGEON RAT: fat bristly brown rat, huge pink ears and tail, a tiny scrap-metal cap",
        "CAVE JACKAL: lean ochre jackal, tall ears, ragged mane, a leather strap with a brass tag",
        "SPITTER LIZARD: squat acid-green lizard-toad on four splayed legs, a glowing yellow acid sac on its "
        "back, thick tail",
        "CAVE SPIDER: big round dark-slate spider, eight clearly separated jointed legs, orange markings",
    ]),
    "05_constructs": (HUMANOID.replace("The face is", "Machines have no face: the head is") + " The constructs "
                      "with four legs or no legs are shown in a three-quarter front view instead.", [
        "BRASS SENTRY: a walking brass automaton with a barrel chest, a single round lantern for a head, a "
        "steam-bolt vent, a big wind-up key on its back",
        "CLOCKWORK HOUND: four-legged brass and iron hound, visible gears in the shoulders, wind-up key on its "
        "back, hinged jaw plate",
        "GEAR SPIDER: four-to-six legged copper spider machine, a flat cog body, a spool of wire on its back",
        "REPAIR DRONE: small round hovering copper pot with two tiny propellers, two little tool arms, a green "
        "glass bulb",
    ]),
    "06_dead_and_odd": (HUMANOID, [
        "SKELETON GUARD: chunky yellowed skeleton, rusted kettle helmet, one shoulder plate, tattered tabard",
        "DROWNED ZOMBIE WORKER: bloated blue-grey dead engine worker, cracked brass diving helmet with a round "
        "window, torn overalls, weeds",
        "STALKER: very tall, very thin bone-white figure, long arms to the knees ending in blade-like claws, "
        "smooth long head, hooded rag",
        "MONKEY THIEF: small brown monkey with a long tail, a stolen top hat far too big, a satchel full of loot",
    ]),
    "07_oddities": (BEAST, [
        "BLOAT: a floating yellow-brown gas bag creature, lumpy with glowing green pustules, short dangling "
        "tendrils, two big empty eye sockets",
        "MIMIC: an open treasure chest monster, rows of crooked ivory teeth, brass bands, a long red tongue, "
        "four stubby legs",
        "BOG MONSTER: hunched mound of mud, weed and roots with two long heavy arms and a half-buried lantern",
        "CAVE BAT: round furry bat with huge outspread wings fully visible and open, big ears, tiny feet",
    ]),
    "08_bosses": ("Each is shown straight from the front, whole body visible, imposing and huge. The humanlike "
                  "ones have no nose or mouth and no painted eyes.", [
        "WAR-BOILER: a goblin-built steam walker, a huge riveted boiler with a glowing furnace grate on two long "
        "stilt legs, a flame nozzle, three brass valve wheels",
        "THE LICH: tall floating robed sorceress, towering gear-and-iron crown, smooth skull, thin long hands, "
        "layered violet and slate robes",
        "DROWNED HORROR: a mass of dark teal tentacles around a barnacled diving bell with a broken porthole",
        "BATTLE STATUE: a colossal carved stone knight with brass joints, a huge helm and enormous gauntlets",
    ]),
}


def image_prompt(name):
    kind, creatures = SHEETS[name]
    spots = ("Top-left", "Top-right", "Bottom-left", "Bottom-right")
    cast = " ".join("%s: %s." % (spot, what) for spot, what in zip(spots, creatures))
    return " ".join((LAYOUT, cast, kind, STYLE))


def make(name):
    target = "sheet_%s.png" % name
    prompt = (
        "Use your image generation tool to make ONE square image at the highest resolution you can, then save a "
        "copy of it as %s in this workspace folder. Do not edit or overwrite anything else. Make only that one "
        "image; do not retry or make variations.\n\nStyle references (style only): style_chunky.png, "
        "style_ink.png.\n\nImage prompt: %s" % (target, image_prompt(name))
    )
    done = subprocess.run(
        ["agy", "--add-dir", OUT, "--mode", "accept-edits", "--model", "gemini-4-hydrogen-low",
         "--print-timeout", "5m", "-p", prompt],
        cwd=OUT, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=360)
    made = os.path.exists(os.path.join(OUT, target))
    print(name, "saved" if made else "MISSING: " + (done.stdout + done.stderr)[-800:], flush=True)
    return made


def main():
    if sys.argv[1:] == ["--print"]:
        # The bare prompts, for Gemini web or for a Meshy nano-banana picture.
        for name in SHEETS:
            print("## %s\n%s\n" % (name, image_prompt(name).replace(
                "The attached pictures show style only: never copy their characters, logos or text. ", "")))
        return
    os.makedirs(OUT, exist_ok=True)
    # Keep concept art and raw model downloads out of the Godot import and the web build.
    open(os.path.join(ROOT, "raw", ".gdignore"), "a").close()
    for name, src in REFS.items():
        if not os.path.exists(os.path.join(OUT, name)):
            shutil.copyfile(src, os.path.join(OUT, name))
    asked = sys.argv[1:]
    names = [n for n in SHEETS if not asked or any(a in n for a in asked)]
    for name in names:
        if not asked and os.path.exists(os.path.join(OUT, "sheet_%s.png" % name)):
            print(name, "already there", flush=True)
            continue
        if not make(name):
            break  # a quota or sign-in problem would hit the rest too


if __name__ == "__main__":
    main()
