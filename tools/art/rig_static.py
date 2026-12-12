"""Gives a Meshy creature that is not a biped a skeleton and its clips (headless Blender).

    blender -b --factory-startup -P tools/art/rig_static.py -- <in.glb> <out.glb> <rig> [leg_top]

<in.glb> is a static.py file: 1 m tall, feet on the origin, face toward -Y (the file's +Z).
<rig> is the body plan:
    quad    four legs, head, tail (jackal, hound)
    chub    an upright round body on little feet, head on top, tail, maybe arms (rat, monkey);
            [leg_top] is where the head starts, an optional 5th number how far out the arms hang
    spider  six or eight legs round a body (cave spider, rhino beetle)
    flyer   two wings, head (bat)
    blob    a squashy lump on a three-bone spine (bloat, cube, bog monster, spitter)
    float   a blob that hovers, with eye stalks on top (beholder)
    tendril a four-bone wavy column (tentacle); "wisp" is one that floats (flame)

Every bone points straight up, so its local axes are the model's: x right, y up, z forward.
Weights are worked out from where each vertex sits, not from heat maps: Meshy meshes are
rarely closed, and Blender's automatic weights fail on them.

Clips match the biped library's names, so monster.gd plays them the same way: idle walk run
guard stagger (looping), attack slash heavy (the blow lands at 0.5 s), hit death knockdown.
"""
import math
import sys

import bpy
from mathutils import Vector

FPS = 30
STEP = 2       # a key every other frame; the clips are smooth curves
S = math.sin
C = math.cos
TAU = math.tau


def smooth(a):
    a = max(0.0, min(1.0, a))
    return a * a * (3.0 - 2.0 * a)


def ramp(x, start, width):
    return smooth((x - start) / width)


# --- reading the body ---------------------------------------------------------------------------

class Body:
    def __init__(self, ob, rig, leg_top):
        self.ob = ob
        self.rig = rig
        self.v = [ob.matrix_world @ v.co for v in ob.data.vertices]
        self.xm = max(abs(p.x) for p in self.v)
        self.ym = max(abs(p.y) for p in self.v)
        self.leg = leg_top
        self.bones = {}      # name -> (pivot, parent)
        self.w = []          # per vertex {bone: weight}

    def bone(self, name, at, parent=None):
        self.bones[name] = (Vector(at), parent)


def plan_quad(b):
    L = b.leg or 0.42
    low = [p for p in b.v if p.z < L * 0.5]
    mid_y = (min(p.y for p in low) + max(p.y for p in low)) * 0.5 if low else 0.0
    b.mid_y = mid_y
    b.bone("Root", (0, 0, 0))
    b.bone("Body", (0, 0, L + (1 - L) * 0.3), "Root")
    centres = {}
    for side in ("L", "R"):
        for end in ("F", "B"):
            pts = [p for p in low if (p.x > 0) == (side == "R") and (p.y < mid_y) == (end == "F")]
            if not pts:
                pts = [Vector((0.2 if side == "R" else -0.2, -0.3 if end == "F" else 0.3, 0))]
            c = sum(pts, Vector()) / len(pts)
            centres[end + side] = c
            b.bone("Leg" + end + side, (c.x, c.y, L), "Body")
    b.bone("Head", (0, -b.ym * 0.45, L + (1 - L) * 0.45), "Body")
    b.bone("Tail", (0, b.ym * 0.6, L + (1 - L) * 0.3), "Body")
    for p in b.v:
        u = -p.y
        leg = ramp(L * 0.95 - p.z, 0.0, L * 0.35)
        head = ramp(u, b.ym * 0.32, b.ym * 0.22) * (1 - leg)
        tail = ramp(-u, b.ym * 0.6, b.ym * 0.2) * (1 - leg)
        end = "F" if p.y < mid_y else "B"
        side = "R" if p.x > 0 else "L"
        w = {"Leg" + end + side: leg, "Head": head, "Tail": tail}
        w["Body"] = max(0.0, 1 - leg - head - tail)
        b.w.append(w)


def plan_chub(b, head_z, arm_x=0.0):
    """Upright round body: Root, Body (belly), Chest, Head on top, two feet, tail, maybe arms."""
    b.bone("Root", (0, 0, 0))
    b.bone("Body", (0, 0, 0.12), "Root")
    b.bone("Chest", (0, 0, head_z * 0.6), "Body")
    b.bone("Head", (0, 0, head_z), "Chest")
    feet = [p for p in b.v if p.z < 0.1 and p.y < b.ym * 0.3 and (not arm_x or abs(p.x) < arm_x)]
    for side, sx in (("R", 1), ("L", -1)):
        pts = [p for p in feet if p.x * sx > 0] or [Vector((sx * 0.15, 0, 0))]
        c = sum(pts, Vector()) / len(pts)
        b.bone("Foot" + side, (c.x, c.y, 0.08), "Root")
        if arm_x:
            b.bone("Arm" + side, (sx * arm_x * 0.9, 0, head_z * 0.85), "Chest")
    back = [p for p in b.v if p.y > b.ym * 0.45]
    tc = (sum(back, Vector()) / len(back)) if back else Vector((0, b.ym * 0.6, 0.2))
    b.bone("Tail", (0, b.ym * 0.35, min(tc.z, head_z * 0.5)), "Body")
    b.arms = bool(arm_x)
    for p in b.v:
        tail = ramp(p.y, b.ym * 0.4, b.ym * 0.15) * (1 - ramp(p.z, head_z * 0.8, 0.1))
        arm = 0.0
        if arm_x:
            arm = ramp(abs(p.x), arm_x, 0.06) * (1 - ramp(p.z, head_z * 0.9, 0.08)) * (1 - tail)
        foot = (1 - ramp(p.z, 0.06, 0.08)) * (1 - tail) * (1 - arm)
        head = ramp(p.z, head_z - 0.05, 0.12) * (1 - arm) * (1 - tail)
        chest = ramp(p.z, head_z * 0.45, 0.15) * (1 - head - arm - tail - foot) if head + arm + tail + foot < 1 else 0.0
        side = "R" if p.x > 0 else "L"
        w = {"Foot" + side: foot, "Head": head, "Tail": tail, "Chest": max(0.0, chest)}
        if arm_x:
            w["Arm" + side] = arm
        w["Body"] = max(0.0, 1 - foot - head - tail - arm - max(0.0, chest))
        b.w.append(w)


def plan_spider(b, n_per_side):
    b.bone("Root", (0, 0, 0))
    b.bone("Body", (0, 0, 0.45), "Root")
    angles = [math.radians(-50 + 100 * i / max(1, n_per_side - 1)) for i in range(n_per_side)]
    legs = []
    for side, sx in (("R", 1), ("L", -1)):
        for i, a in enumerate(angles):
            name = "Leg%s%d" % (side, i)
            # a leg's root sits at the body's edge, on the leg's own line out from the centre
            d = Vector((sx * C(a), -S(a), 0))
            b.bone(name, (d.x * b.xm * 0.32, d.y * b.ym * 0.32, 0.45), "Body")
            legs.append((name, sx, a))
    b.bone("Head", (0, -b.ym * 0.4, 0.5), "Body")
    for p in b.v:
        if b.leg:
            reach = 1 - ramp(p.z, b.leg - 0.06, 0.12)
        else:
            reach = ramp(abs(p.x), b.xm * 0.3, b.xm * 0.25) * (1 - ramp(p.z, 0.55, 0.2))
        ang = math.atan2(-p.y, abs(p.x))
        side = "R" if p.x > 0 else "L"
        best = min((l for l in legs if l[0][3] == side), key=lambda l: abs(l[2] - ang))
        head = ramp(-p.y, b.ym * 0.45, b.ym * 0.2) * (1 - reach)
        w = {best[0]: reach, "Head": head}
        w["Body"] = max(0.0, 1 - reach - head)
        b.w.append(w)
    b.legs = legs


def plan_flyer(b):
    b.bone("Root", (0, 0, 0))
    b.bone("Body", (0, 0, 0.5), "Root")
    b.bone("WingR", (b.xm * 0.25, 0, 0.6), "Body")
    b.bone("WingL", (-b.xm * 0.25, 0, 0.6), "Body")
    b.bone("Head", (0, 0, 0.72), "Body")
    for p in b.v:
        wing = ramp(abs(p.x), b.xm * 0.3, b.xm * 0.15)
        head = ramp(p.z, 0.72, 0.1) * (1 - wing)
        w = {"WingR" if p.x > 0 else "WingL": wing, "Head": head}
        w["Body"] = max(0.0, 1 - wing - head)
        b.w.append(w)


def plan_column(b, n):
    """A stack of n bones, each the parent of the one above (blobs and tendrils)."""
    b.bone("Root", (0, 0, 0))
    names = ["Seg%d" % i for i in range(n)]
    for i, name in enumerate(names):
        b.bone(name, (0, 0, i / n), "Root" if i == 0 else names[i - 1])
    for p in b.v:
        w = {}
        for i, name in enumerate(names):
            mid = (i + 0.5) / n
            w[name] = max(0.0, 1 - abs(p.z - mid) * n)
        w[names[0]] += 1e-3
        b.w.append(w)
    b.segs = names


def plan_float(b):
    plan_column(b, 3)
    b.bone("Stalks", (0, 0, 0.78), "Seg2")
    for p, w in zip(b.v, b.w):
        st = ramp(p.z, 0.8, 0.1)
        for k in w:
            w[k] *= 1 - st
        w["Stalks"] = st


# --- the clips -------------------------------------------------------------------------------------
# A clip is (seconds, looping, pose(t)); pose returns {bone: (loc, rot_degrees, scale)}.

def pose(loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    return (loc, rot, scale)


def squash(k):
    # volume kept: taller is thinner
    return (1 / math.sqrt(k), k, 1 / math.sqrt(k))


def ease_hit(t, at=0.5, back=0.25):
    """0 at rest, -1 wound back just before `at`, +1 at the blow, then home."""
    if t < at - back:
        return -smooth(t / (at - back))
    if t < at:
        return -1 + 2 * smooth((t - (at - back)) / back)
    return 1 - smooth((t - at) / 0.35)


def jig(t, f=24.0, d=7.0):
    """A damped wobble: 0 at t=0, rings and dies away (the jelly after a blow)."""
    if t <= 0:
        return 0.0
    return math.exp(-d * t) * S(f * t)


def fade(t, d=6.0):
    return math.exp(-d * max(0.0, t))


def clips_chub(b):
    arms = b.arms
    feet = ["FootR", "FootL"]

    def base():
        return {}

    def idle(t):
        p = TAU * t / 4.8
        out = {"Body": pose(scale=squash(1 + 0.035 * S(2 * p))),
               "Chest": pose(rot=(3 * S(2 * p - 0.6), 0, 0)),
               "Head": pose(rot=(6 * S(2 * p - 1.2) + 4 * S(3 * p), 22 * S(p), 7 * S(2 * p + 1))),
               "Tail": pose(rot=(0, 28 * S(4 * p), 6 * S(2 * p)))}
        if arms:
            out["ArmR"] = pose(rot=(6 * S(2 * p - 0.8), 0, 4 * S(2 * p)))
            out["ArmL"] = pose(rot=(6 * S(2 * p - 1.1), 0, -4 * S(2 * p)))
        return out

    def waddle(t, T, sway, lift, stride, bob, lean, flail):
        p = TAU * t / T
        up = abs(S(p))
        out = {"Root": pose(loc=(0, bob * up, 0), rot=(lean, 0, sway * S(p))),
               "Body": pose(scale=squash(1 + 0.07 * up - 0.06 * (1 - up) ** 4)),
               "Chest": pose(rot=(3 * S(2 * p - 0.9), 0, -0.45 * sway * S(p - 0.7))),
               "Head": pose(rot=(-5 * S(2 * p - 1.4), 5 * S(p - 1.0), -0.6 * sway * S(p - 1.3))),
               "Tail": pose(rot=(8 * S(2 * p - 1.0), 30 * S(p - 1.6), 0))}
        for i, f in enumerate(feet):
            ph = p + math.pi * i
            out[f] = pose(loc=(0, lift * max(0.0, S(ph)), stride * C(ph)), rot=(-18 * S(ph) * (stride > 0), 0, 0))
        if arms:
            out["ArmR"] = pose(rot=(-flail * S(p + math.pi), 0, 12 + 8 * S(2 * p)))
            out["ArmL"] = pose(rot=(-flail * S(p), 0, -12 - 8 * S(2 * p)))
        return out

    def guard(t):
        p = TAU * t / 0.8
        out = {"Root": pose(loc=(0, -0.02, 0)),
               "Body": pose(scale=squash(0.9 + 0.025 * S(2 * p))),
               "Chest": pose(rot=(10 + 2 * S(2 * p), 0, 0)),
               "Head": pose(rot=(-8 + 3 * S(4 * p), 8 * S(p), 0)),
               "Tail": pose(rot=(-25, 35 * S(2 * p), 0))}
        if arms:
            out["ArmR"] = pose(rot=(-55 + 6 * S(2 * p), 0, 15))
            out["ArmL"] = pose(rot=(-55 + 6 * S(2 * p + 1), 0, -15))
        return out

    def strike(t, kind):
        k = ease_hit(t)
        wind = max(0.0, -k)
        blow = max(0.0, k)
        after = t - 0.5
        big = 1.5 if kind == "heavy" else 1.0
        out = {"Root": pose(loc=(0, 0.12 * wind * (big - 0.5), 0.2 * blow * big),
                            rot=(-14 * wind * big + 15 * blow * big, -25 * k if kind == "slash" else 0, 0)),
               "Body": pose(scale=squash(1 + 0.14 * wind * big - 0.18 * blow * big + 0.08 * jig(after))),
               "Chest": pose(rot=(-8 * wind + 6 * blow, 0, 0)),
               "Head": pose(rot=(-16 * wind + 10 * blow + 8 * jig(after, 20, 6), 0, 0)),
               "Tail": pose(rot=(-30 * wind + 20 * blow, 20 * jig(after, 16, 4), 0))}
        if arms:
            if kind == "slash":
                out["ArmR"] = pose(rot=(55 * wind - 100 * blow, -30 * blow, 20))
                out["ArmL"] = pose(rot=(10 * wind, 0, -15))
            else:
                out["ArmR"] = pose(rot=(45 * wind - 85 * blow, 0, 15))
                out["ArmL"] = pose(rot=(45 * wind - 85 * blow, 0, -15))
        return out

    def hit(t):
        e = fade(t, 7)
        j = jig(t, 26, 8)
        out = {"Root": pose(loc=(0, 0, -0.07 * e), rot=(-16 * e + 6 * j, 0, 8 * j)),
               "Body": pose(scale=squash(1 - 0.18 * e + 0.08 * j)),
               "Head": pose(rot=(-22 * e + 12 * j, 10 * j, 0)),
               "Tail": pose(rot=(30 * e, 25 * j, 0))}
        if arms:
            out["ArmR"] = pose(rot=(20 * e, 0, 40 * e))
            out["ArmL"] = pose(rot=(20 * e, 0, -40 * e))
        return out

    def death(t):
        # topples onto its back, belly wobbling, little feet kicking at the air, then still
        k = smooth(t / 0.5)
        hop = 0.08 * S(math.pi * min(1.0, t / 0.3))
        after = t - 0.5
        kick = 0.0 if after < 0 else 45 * S(16 * after) * fade(after, 3.2)
        out = {"Root": pose(loc=(0, b.ym * 0.55 * k + hop, 0), rot=(-92 * k, 0, 12 * k)),
               "Body": pose(scale=squash(1 + 0.16 * jig(after, 22, 5))),
               "Head": pose(rot=(-25 * k + 8 * jig(after, 18, 5), 25 * k, 0)),
               "Tail": pose(rot=(35 * k, 30 * jig(after, 14, 4), 0)),
               "FootR": pose(rot=(-30 * k + kick, 0, 0)),
               "FootL": pose(rot=(-30 * k - kick * 0.8, 0, 0))}
        if arms:
            out["ArmR"] = pose(rot=(-60 * k + kick * 0.6, 0, 50 * k))
            out["ArmL"] = pose(rot=(-60 * k - kick * 0.5, 0, -50 * k))
        return out

    def stagger(t):
        p = TAU * t / 1.2
        out = {"Root": pose(rot=(6 * C(p), 0, 11 * S(p))),
               "Chest": pose(rot=(0, 0, -6 * S(p - 0.8))),
               "Head": pose(rot=(8 * C(p - 1.2), 12 * S(p - 1.0), -10 * S(p - 1.3))),
               "Tail": pose(rot=(0, 25 * S(p - 1.5), 0))}
        if arms:
            out["ArmR"] = pose(rot=(15 * S(p + 1), 0, 25 + 15 * S(p)))
            out["ArmL"] = pose(rot=(15 * S(p), 0, -25 - 15 * S(p)))
        return out

    def knockdown(t):
        # plops down in a heap: asleep, or knocked silly
        k = smooth(t / 0.45)
        j = jig(t - 0.45, 20, 6)
        out = {"Root": pose(loc=(0, -0.02 * k, 0)),
               "Body": pose(scale=squash(1 - 0.2 * k + 0.08 * j)),
               "Chest": pose(rot=(16 * k, 0, 0)),
               "Head": pose(rot=(24 * k, 0, 14 * k)),
               "Tail": pose(rot=(10 * k, 40 * k, 0)),
               "FootR": pose(rot=(-40 * k, 0, 0)), "FootL": pose(rot=(-40 * k, 0, 0))}
        if arms:
            out["ArmR"] = pose(rot=(10 * k, 0, 10 * k))
            out["ArmL"] = pose(rot=(10 * k, 0, -10 * k))
        return out

    return {
        "idle": (4.8, True, idle),
        "walk": (0.7, True, lambda t: waddle(t, 0.7, 9, 0.06, 0.05, 0.035, 4, 22)),
        "run": (0.42, True, lambda t: waddle(t, 0.42, 7, 0.09, 0.08, 0.1, 13, 45)),
        "guard": (0.8, True, guard),
        "stagger": (1.2, True, stagger),
        "attack": (1.0, False, lambda t: strike(t, "attack")),
        "slash": (1.0, False, lambda t: strike(t, "slash")),
        "heavy": (1.2, False, lambda t: strike(t, "heavy")),
        "hit": (0.5, False, hit),
        "death": (1.5, False, death),
        "knockdown": (0.9, False, knockdown),
    }


def clips_quad(b):
    legs = ["LegFL", "LegFR", "LegBL", "LegBR"]

    def gait(t, T, A, pairs, bob, lean=0.0):
        p = TAU * t / T
        out = {}
        for leg in legs:
            ph = pairs[leg]
            out[leg] = pose(rot=(A * S(p + ph), 0, 0))
        out["Body"] = pose(loc=(0, bob * abs(C(p)), 0), rot=(lean + 3 * S(2 * p), 0, 4 * S(p)),
                           scale=squash(1 + 0.045 * C(2 * p)))
        # the head and tail lag the body: they follow, they don't lead
        out["Head"] = pose(rot=(-5 * S(2 * p - 0.9) - lean * 0.6, 7 * S(p - 0.7), -3 * S(p - 0.9)))
        out["Tail"] = pose(rot=(-8 * S(2 * p - 1.3) - lean, 32 * S(p * 2 - 1.5), 0))
        return out

    walk_pairs = {"LegFL": 0, "LegBR": 0, "LegFR": math.pi, "LegBL": math.pi}
    run_pairs = {"LegFL": 0, "LegFR": 0.5, "LegBL": math.pi, "LegBR": math.pi + 0.5}

    def idle(t):
        p = TAU * t / 4.8
        return {"Body": pose(scale=squash(1 + 0.03 * S(2 * p))),
                "Head": pose(rot=(5 * S(2 * p - 1) + 3 * S(3 * p), 22 * S(p), 5 * S(2 * p + 1))),
                "Tail": pose(rot=(0, 22 * S(p * 4), 5 * S(2 * p)))}

    def guard(t):
        p = TAU * t / 0.8
        lo = -0.06
        return {"Body": pose(loc=(0, lo + 0.006 * S(p * 3), 0), rot=(6, 0, 0)),
                "Head": pose(rot=(10 + 3 * S(p * 4), 0, 0)),
                "Tail": pose(rot=(-20, 0, 0)),
                "LegFL": pose(rot=(-12, 0, 0)), "LegFR": pose(rot=(-12, 0, 0)),
                "LegBL": pose(rot=(14, 0, 0)), "LegBR": pose(rot=(14, 0, 0))}

    def bite(t, big=1.0):
        k = ease_hit(t)
        return {"Body": pose(loc=(0, 0, 0.12 * k * big), rot=(6 * k * big, 0, 0)),
                "Head": pose(rot=(-25 * min(0, k) * big + 30 * max(0, k) * big, 0, 0)),
                "LegBL": pose(rot=(15 * max(0, k), 0, 0)), "LegBR": pose(rot=(15 * max(0, k), 0, 0)),
                "Tail": pose(rot=(-30 * abs(k), 0, 0))}

    def slash(t):
        k = ease_hit(t)
        return {"Body": pose(loc=(0, 0, 0.06 * k), rot=(0, -20 * k, 0)),
                "Head": pose(rot=(10 * max(0, k), -35 * k, 0)),
                "LegFR": pose(rot=(-45 * max(0, -k) + 30 * max(0, k), 0, 0))}

    def heavy(t):
        # rears up on the back legs, then crashes down on the blow
        k = ease_hit(t, 0.5, 0.35)
        up = max(0, -k)
        return {"Body": pose(loc=(0, 0.12 * up, 0.1 * max(0, k)), rot=(-35 * up + 12 * max(0, k), 0, 0)),
                "LegFL": pose(rot=(-50 * up, 0, 0)), "LegFR": pose(rot=(-55 * up, 0, 0)),
                "Head": pose(rot=(-15 * up + 20 * max(0, k), 0, 0)),
                "Tail": pose(rot=(-25 * up, 0, 0))}

    def hit(t):
        e = fade(t, 7)
        j = jig(t, 26, 8)
        return {"Body": pose(loc=(0, 0, -0.08 * e), rot=(-12 * e + 5 * j, 0, 8 * e + 6 * j),
                             scale=squash(1 - 0.14 * e + 0.07 * j)),
                "Head": pose(rot=(-25 * e + 10 * j, 10 * e + 8 * j, 0)),
                "Tail": pose(rot=(-20 * e, 30 * j, 0))}

    def death(t):
        # keels over sideways, legs paddling at nothing for a moment, then still
        k = smooth(t / 0.55)
        after = t - 0.55
        out = {"Root": pose(loc=(0, (b.xm * 0.6) * k + 0.06 * S(math.pi * min(1.0, t / 0.3)), 0),
                            rot=(0, 0, 92 * k)),
               "Body": pose(scale=squash(1 + 0.1 * jig(after, 22, 6))),
               "Head": pose(rot=(20 * k + 10 * jig(after, 16, 5), 0, 0)),
               "Tail": pose(rot=(30 * k, 25 * jig(after, 12, 3), 0))}
        for i, l in enumerate(legs):
            kick = 0.0 if after < 0 else 30 * S(17 * after + i * 1.7) * fade(after, 3.5)
            out[l] = pose(rot=((-35 if "F" in l else 35) * k + kick, 0, 0))
        return out

    def stagger(t):
        p = TAU * t / 1.2
        return {"Body": pose(rot=(4 * S(p * 2), 0, 12 * S(p))), "Head": pose(rot=(0, 15 * S(p), 10 * S(p)))}

    def knockdown(t):
        k = smooth(t / 0.6)
        return {"Body": pose(loc=(0, -b.leg * 0.65 * k, 0)),
                "LegFL": pose(rot=(-75 * k, 0, 0)), "LegFR": pose(rot=(-75 * k, 0, 0)),
                "LegBL": pose(rot=(75 * k, 0, 0)), "LegBR": pose(rot=(75 * k, 0, 0)),
                "Head": pose(rot=(18 * k, 0, 0)), "Tail": pose(rot=(10 * k, 30 * k, 0))}

    return {
        "idle": (4.8, True, idle),
        "walk": (0.9, True, lambda t: gait(t, 0.9, 26, walk_pairs, 0.025)),
        "run": (0.5, True, lambda t: gait(t, 0.5, 42, run_pairs, 0.06, lean=5)),
        "guard": (0.8, True, guard),
        "stagger": (1.2, True, stagger),
        "attack": (1.0, False, bite),
        "slash": (1.0, False, slash),
        "heavy": (1.2, False, heavy),
        "hit": (0.4, False, hit),
        "death": (1.4, False, death),
        "knockdown": (0.6, False, knockdown),
    }


def clips_spider(b):
    def leg_pose(t, T, lift, swing):
        out = {}
        p = TAU * t / T
        for i, (name, sx, a) in enumerate(b.legs):
            # alternating tripods: neighbours on a side, and opposite legs, are out of step
            ph = math.pi * ((i + (0 if sx > 0 else 1)) % 2)
            up = max(0.0, S(p + ph)) * lift
            out[name] = pose(rot=(0, swing * C(p + ph) * sx, up * sx))
        return out

    def walk(t, T=0.6, lift=22, swing=18, bob=0.02):
        out = leg_pose(t, T, lift, swing)
        p = TAU * t / T
        out["Body"] = pose(loc=(0, bob * abs(S(p)), 0), rot=(2 * S(2 * p - 0.5), 4 * S(p - 0.4), 3 * S(p)),
                           scale=squash(1 + 0.03 * C(2 * p)))
        out["Head"] = pose(rot=(3 * S(2 * p - 1.1), -5 * S(p - 1.0), 0))
        return out

    def idle(t):
        p = TAU * t / 2.0
        out = {n: pose(rot=(0, 3 * S(p + i), 2 * S(p * 2 + i) * sx)) for i, (n, sx, a) in enumerate(b.legs)}
        out["Body"] = pose(loc=(0, 0.01 * S(p), 0), scale=squash(1 + 0.02 * S(p)))
        out["Head"] = pose(rot=(3 * S(p), 6 * S(p * 0.5), 0))
        return out

    def guard(t):
        p = TAU * t / 0.6
        out = {n: pose(rot=(0, 0, -10 * sx)) for n, sx, a in b.legs}
        front = [l for l in b.legs if l[2] > 0.3]
        for n, sx, a in front:
            # front legs raised and waving: a threat display
            out[n] = pose(rot=(0, 10 * sx * S(p), (35 + 8 * S(p * 2)) * sx))
        out["Body"] = pose(loc=(0, -0.05, 0), rot=(-10, 0, 0))
        return out

    def strike(t, kind):
        k = ease_hit(t)
        out = {}
        front = [l for l in b.legs if l[2] > 0.3]
        for n, sx, a in front:
            if kind == "slash" and sx < 0:
                continue
            out[n] = pose(rot=(0, -25 * k * sx, (40 * max(0, -k) - 15 * max(0, k)) * sx))
        big = 1.6 if kind == "heavy" else 1.0
        out["Body"] = pose(loc=(0, 0.06 * max(0, -k) * big, 0.15 * max(0, k) * big),
                           rot=(-15 * max(0, -k) * big + 15 * max(0, k) * big, 0, 0))
        out["Head"] = pose(rot=(25 * max(0, k), 0, 0))
        return out

    def hit(t):
        e = fade(t, 7)
        j = jig(t, 26, 8)
        out = {n: pose(rot=(0, 10 * j * sx, 20 * e * sx)) for n, sx, a in b.legs}
        out["Body"] = pose(loc=(0, 0, -0.08 * e), rot=(-8 * e, 0, 7 * j), scale=squash(1 - 0.15 * e + 0.07 * j))
        return out

    def death(t):
        # flips onto its back, legs twitching, then curling up into the air
        k = smooth(t / 0.6)
        after = t - 0.6
        out = {}
        for i, (n, sx, a) in enumerate(b.legs):
            tw = 0.0 if after < 0 else 25 * S(19 * after + i * 1.3) * fade(after, 3.0)
            out[n] = pose(rot=(0, 0, (-50 * k + tw) * sx))
        out["Root"] = pose(loc=(0, 0.55 * k + 0.1 * S(math.pi * min(1.0, t / 0.4)), 0), rot=(0, 0, 180 * k))
        out["Body"] = pose(scale=squash(1 + 0.1 * jig(after, 20, 5)))
        return out

    def knockdown(t):
        k = smooth(t / 0.6)
        out = {n: pose(rot=(0, 0, 25 * k * sx)) for n, sx, a in b.legs}
        out["Body"] = pose(loc=(0, -0.25 * k, 0))
        return out

    def stagger(t):
        out = walk(t, 1.2, 14, 25, 0.0)
        out["Body"] = pose(rot=(0, 0, 10 * S(TAU * t / 1.2)))
        return out

    return {
        "idle": (2.0, True, idle),
        "walk": (0.6, True, walk),
        "run": (0.36, True, lambda t: walk(t, 0.36, 30, 24, 0.03)),
        "guard": (0.6, True, guard),
        "stagger": (1.2, True, stagger),
        "attack": (1.0, False, lambda t: strike(t, "attack")),
        "slash": (1.0, False, lambda t: strike(t, "slash")),
        "heavy": (1.2, False, lambda t: strike(t, "heavy")),
        "hit": (0.4, False, hit),
        "death": (1.5, False, death),
        "knockdown": (0.6, False, knockdown),
    }


def clips_flyer(b):
    def fly(t, T, A, hover, lean):
        p = TAU * t / T
        sweep = 0.3 * A * C(p)
        return {"WingR": pose(rot=(0, sweep, A * S(p))), "WingL": pose(rot=(0, -sweep, -A * S(p))),
                "Body": pose(loc=(0, hover + 0.05 * S(p + 1.2), 0), rot=(lean + 4 * S(p + 0.5), 0, 0),
                             scale=squash(1 + 0.06 * S(p + 0.8))),
                "Head": pose(rot=(6 * S(p - 1.0), 0, 3 * S(p * 0.5 - 1.2) if False else 0))}

    def strike(t, big):
        k = ease_hit(t)
        out = fly(t, 0.25, 55, 0.1, 0)
        out["Body"] = pose(loc=(0, 0.1 + 0.12 * max(0, -k), 0.3 * max(0, k) * big),
                           rot=(-20 * max(0, -k) + 35 * max(0, k) * big, 0, 0))
        out["Head"] = pose(rot=(30 * max(0, k), 0, 0))
        return out

    def hit(t):
        e = fade(t, 7)
        j = jig(t, 26, 8)
        return {"WingR": pose(rot=(0, 0, -40 * e + 20 * j)), "WingL": pose(rot=(0, 0, 40 * e - 20 * j)),
                "Body": pose(loc=(0, -0.08 * e, -0.1 * e), rot=(-25 * e, 0, 10 * j),
                             scale=squash(1 - 0.15 * e + 0.08 * j))}

    def death(t):
        # wings flail, it tumbles over onto its back, a last twitch, wings crumple
        k = smooth(t / 0.6)
        after = t - 0.6
        flap = 50 * S(30 * t) * fade(t, 4)
        tw = 0.0 if after < 0 else 25 * S(18 * after) * fade(after, 4)
        return {"WingR": pose(rot=(0, 0, -70 * k + flap + tw)), "WingL": pose(rot=(0, 0, 70 * k - flap - tw)),
                "Root": pose(loc=(0, 0.3 * k, 0), rot=(20 * S(math.pi * k), 0, 175 * k)),
                "Body": pose(scale=squash(1 + 0.1 * jig(after, 20, 5)))}

    def knockdown(t):
        # hanging folded up, asleep
        k = smooth(t / 0.6)
        return {"WingR": pose(rot=(0, 0, -75 * k)), "WingL": pose(rot=(0, 0, 75 * k)),
                "Body": pose(scale=squash(1 - 0.1 * k))}

    return {
        "idle": (0.4, True, lambda t: fly(t, 0.4, 45, 0.1, 0)),
        "walk": (0.32, True, lambda t: fly(t, 0.32, 50, 0.1, 12)),
        "run": (0.24, True, lambda t: fly(t, 0.24, 60, 0.12, 22)),
        "guard": (0.3, True, lambda t: fly(t, 0.3, 50, 0.16, -8)),
        "stagger": (0.6, True, lambda t: {**fly(t, 0.6, 30, 0.0, 0),
                                          "Root": pose(rot=(0, 0, 20 * S(TAU * t / 0.6)))}),
        "attack": (1.0, False, lambda t: strike(t, 1.0)),
        "slash": (1.0, False, lambda t: strike(t, 0.8)),
        "heavy": (1.0, False, lambda t: strike(t, 1.4)),
        "hit": (0.4, False, hit),
        "death": (1.3, False, death),
        "knockdown": (0.6, False, knockdown),
    }


def clips_column(b, floating=False, wavy=False):
    segs = b.segs
    n = len(segs)
    lift = 0.12 if floating else 0.0

    def stack(t, T, sway, squ, hop=0.0, lean=0.0):
        p = TAU * t / T
        out = {}
        for i, s in enumerate(segs):
            ph = p - i * (0.9 if wavy else 0.4)
            out[s] = pose(rot=(lean / n + sway * 0.5 * S(ph * (1 if wavy else 2)), 0, sway * S(ph)),
                          scale=squash(1 + squ * S(p * 2 - i * 0.5)) if i == 0 or not wavy else (1, 1, 1))
        out["Root"] = pose(loc=(0, lift + 0.03 * S(p) * (1 if floating else 0) + hop * abs(S(p)), 0))
        if "Stalks" in b.bones:
            out["Stalks"] = pose(rot=(12 * S(p * 3), 15 * S(p * 2), 10 * S(p * 2.5)))
        return out

    def strike(t, kind):
        k = ease_hit(t)
        big = 1.5 if kind == "heavy" else 1.0
        out = {}
        for i, s in enumerate(segs):
            f = (i + 1) / n
            if kind == "slash":
                out[s] = pose(rot=(10 * max(0, k) * f, -30 * k * f, 0))
            else:
                out[s] = pose(rot=((-14 * max(0, -k) + 28 * max(0, k)) * f * big, 0, 0),
                              scale=squash(1 + 0.18 * max(0, -k) * big - 0.1 * max(0, k)) if i == 0 else (1, 1, 1))
        out["Root"] = pose(loc=(0, lift, 0.18 * max(0, k) * big))
        if "Stalks" in b.bones:
            out["Stalks"] = pose(rot=(-30 * max(0, -k) + 25 * max(0, k), 0, 0))
        return out

    def hit(t):
        k = 1 - smooth(t / 0.4)
        out = {s: pose(rot=(-10 * k * (i + 1) / n, 0, 6 * k)) for i, s in enumerate(segs)}
        out[segs[0]] = pose(scale=squash(1 - 0.2 * k))
        out["Root"] = pose(loc=(0, lift, -0.1 * k))
        return out

    def death(t):
        # slumps and spreads into a puddle
        k = smooth(t / 0.9)
        out = {s: pose(rot=(25 * k * (i + 1) / n, 0, 10 * k)) for i, s in enumerate(segs)}
        out[segs[0]] = pose(scale=(1 + 0.5 * k, 1 - 0.75 * k, 1 + 0.5 * k))
        out["Root"] = pose(loc=(0, lift * (1 - k), 0))
        return out

    def knockdown(t):
        k = smooth(t / 0.6)
        out = {s: pose(rot=(12 * k * (i + 1) / n, 0, 0)) for i, s in enumerate(segs)}
        out[segs[0]] = pose(scale=squash(1 - 0.3 * k))
        out["Root"] = pose(loc=(0, lift * (1 - k), 0))
        return out

    walk_hop = 0.0 if floating or wavy else 0.06
    return {
        "idle": (2.0, True, lambda t: stack(t, 2.0, 4 if not wavy else 9, 0.04)),
        "walk": (0.8, True, lambda t: stack(t, 0.8, 8 if not wavy else 14, 0.08, walk_hop, 6)),
        "run": (0.5, True, lambda t: stack(t, 0.5, 10 if not wavy else 18, 0.12, walk_hop * 1.6, 14)),
        "guard": (0.8, True, lambda t: stack(t, 0.8, 5 if not wavy else 12, 0.06, 0, 10)),
        "stagger": (1.2, True, lambda t: stack(t, 1.2, 16, 0.05)),
        "attack": (1.0, False, lambda t: strike(t, "attack")),
        "slash": (1.0, False, lambda t: strike(t, "slash")),
        "heavy": (1.2, False, lambda t: strike(t, "heavy")),
        "hit": (0.4, False, hit),
        "death": (1.0, False, death),
        "knockdown": (0.6, False, knockdown),
    }


# --- building and exporting -------------------------------------------------------------------------

def build_armature(b):
    arm_data = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (at, parent) in b.bones.items():
        eb = arm_data.edit_bones.new(name)
        eb.head = at
        eb.tail = at + Vector((0, 0, 0.1))
        eb.roll = 0.0
    for name, (at, parent) in b.bones.items():
        if parent:
            arm_data.edit_bones[name].parent = arm_data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    ob = b.ob
    groups = {name: ob.vertex_groups.new(name=name) for name in b.bones}
    for i, w in enumerate(b.w):
        tot = sum(w.values()) or 1.0
        for name, x in w.items():
            if x / tot > 1e-3:
                groups[name].add([i], x / tot, "REPLACE")
    ob.parent = arm
    mod = ob.modifiers.new("Rig", "ARMATURE")
    mod.object = arm
    return arm


def bake_clips(arm, clips):
    arm.animation_data_create()
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
    for name, (length, loop, fn) in clips.items():
        act = bpy.data.actions.new(name)
        arm.animation_data.action = act
        frames = int(round(length * FPS))
        for f in list(range(0, frames, STEP)) + [frames]:
            t = f / FPS
            if loop and f == frames:
                t = 0.0     # the last key is the first, so the loop is seamless
            got = fn(t)
            for pb in arm.pose.bones:
                loc, rot, scale = got.get(pb.name, pose())
                pb.location = loc
                pb.rotation_euler = [math.radians(r) for r in rot]
                pb.scale = scale
                pb.keyframe_insert("location", frame=f)
                pb.keyframe_insert("rotation_euler", frame=f)
                pb.keyframe_insert("scale", frame=f)
        track = arm.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, act)
        arm.animation_data.action = None
    # the rest pose is the bind pose
    for pb in arm.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_euler = (0, 0, 0)
        pb.scale = (1, 1, 1)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    src, out, rig = args[:3]
    leg_top = float(args[3]) if len(args) > 3 else 0.0
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    ob = [o for o in bpy.data.objects if o.type == "MESH"][0]
    for o in list(bpy.data.objects):
        if o != ob:
            bpy.data.objects.remove(o)
    ob.parent = None
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    b = Body(ob, rig, leg_top)
    if rig == "quad":
        plan_quad(b)
        clips = clips_quad(b)
    elif rig == "chub":
        plan_chub(b, leg_top or 0.6, float(args[4]) if len(args) > 4 else 0.0)
        clips = clips_chub(b)
    elif rig in ("spider", "spider8"):
        plan_spider(b, 4 if rig == "spider8" else 3)
        clips = clips_spider(b)
    elif rig == "flyer":
        plan_flyer(b)
        clips = clips_flyer(b)
    elif rig == "blob":
        plan_column(b, 3)
        clips = clips_column(b)
    elif rig == "float":
        plan_float(b)
        clips = clips_column(b, floating=True)
    elif rig in ("tendril", "wisp"):
        plan_column(b, 4)
        clips = clips_column(b, floating=rig == "wisp", wavy=True)
    else:
        raise SystemExit("unknown rig " + rig)
    arm = build_armature(b)
    bake_clips(arm, clips)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True,
                              export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_image_format="JPEG", export_jpeg_quality=85, export_yup=True,
                              export_def_bones=False, export_optimize_animation_size=True)
    print("RIGGED %s %s bones=%d clips=%d" % (out, rig, len(b.bones), len(clips)))


main()
