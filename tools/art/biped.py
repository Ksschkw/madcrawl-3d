"""Turns Meshy's rigged bipeds and clips into game files (headless Blender).

    blender -b --factory-startup -P tools/art/biped.py -- anims <donor.glb> <clip_dir> <out.json>
    blender -b --factory-startup -P tools/art/biped.py -- model <donor.glb> <rigged.glb> <out.glb> \
        <height_m> <tex_px> <eye_up> <eye_gap> <eye_r>

Every biped ends up with the donor's limb directions at rest and every bone pointing straight
up (identity rotation in Godot), so one animation library drives all of them. Clips are saved
as world rotations from the donor's rest; tools/art/build_anims.gd turns them into tracks.

eye_up, eye_gap, eye_r: height of the eyes above the floor, half the distance between them and
their radius, all as shares of the finished height. Read eye_up off the concept art (hats and
horns make the skeleton's head top useless for it).
"""
import json
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

LOOPS = {"idle", "walk", "run", "guard", "cheer", "walk_back", "run_fl", "run_fr", "run_bl",
         "run_br", "combat_idle", "fall", "zombie_walk", "orc_walk"}
FALLS = {"death", "knockdown", "getup"}     # these may carry the body off its spot
SWINGS = {"attack", "slash", "heavy", "throw", "slash_l", "kick", "cast"}
# bone -> the child that says which way it points
AIM = {
    "Spine": "Spine1", "Spine1": "Spine2", "Spine2": "Neck", "Neck": "Head", "Head": "HeadTop_End",
    "LeftShoulder": "LeftArm", "LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "LeftHand": "LeftHandMiddle4",
    "RightShoulder": "RightArm", "RightArm": "RightForeArm", "RightForeArm": "RightHand", "RightHand": "RightHandMiddle4",
    "LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "LeftFoot": "LeftToeBase", "LeftToeBase": "LeftToe_End",
    "RightUpLeg": "RightLeg", "RightLeg": "RightFoot", "RightFoot": "RightToeBase", "RightToeBase": "RightToe_End",
}
PRE = "mixamorig:"


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    mesh = None
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            continue
        if o.parent == arm:
            mesh = o
        else:
            bpy.data.objects.remove(o)      # the importer's bone-shape ball
    return arm, mesh


def short(name):
    return name[len(PRE):] if name.startswith(PRE) else name


def bone(arm, name):
    return arm.data.bones.get(PRE + name) or arm.data.bones.get(name)


def g_vec(v):
    return [round(v.x, 5), round(v.z, 5), round(-v.y, 5)]


def g_quat(q):
    q = q.normalized()
    return [round(q.x, 5), round(q.z, 5), round(-q.y, 5), round(q.w, 5)]


def directions(arm):
    out = {}
    for name, child in AIM.items():
        b, c = bone(arm, name), bone(arm, child)
        if b and c:
            out[name] = (c.head_local - b.head_local).normalized()
    return out


# --- clips -------------------------------------------------------------------------------------

def do_anims(donor, clip_dir, out):
    arm, _ = load(donor)
    names = [b.name for b in arm.data.bones]
    parents = {b.name: (b.parent.name if b.parent else "") for b in arm.data.bones}
    hips = bone(arm, "Hips").name
    hip_rest = bone(arm, "Hips").head_local.copy()
    h = hip_rest.z
    data = {"bones": [n.replace(":", "_") for n in names],
            "parents": [parents[n].replace(":", "_") for n in names],
            "hips": hips.replace(":", "_"), "fps": 24, "clips": {},
            # where each bone sits at rest, in hip heights: what retargeting aims by
            "rest": {b.name.replace(":", "_"): g_vec(b.head_local / h) for b in arm.data.bones}}
    for file in sorted(os.listdir(clip_dir)):
        if not file.endswith(".glb"):
            continue
        clip = file[:-4]
        arm, _ = load(os.path.join(clip_dir, file))
        action = bpy.data.actions[0]
        arm.animation_data_create()
        arm.animation_data.action = action
        if hasattr(arm.animation_data, "action_slot") and action.slots:
            arm.animation_data.action_slot = action.slots[0]
        first, last = (int(round(v)) for v in action.frame_range)
        rest = {b.name: b.matrix_local.to_quaternion() for b in arm.data.bones}
        rot = [[] for _ in names]
        pos = []
        hands = []
        for f in range(first, last + 1):
            bpy.context.scene.frame_set(f)
            for i, n in enumerate(names):
                q = arm.pose.bones[n].matrix.to_quaternion() @ rest[n].inverted()
                rot[i].append(q)
            pos.append(arm.pose.bones[hips].head.copy())
            hands.append([arm.pose.bones[PRE + side + "Hand"].head.copy() for side in ("Left", "Right")] if clip != "kick" else
                         [arm.pose.bones[PRE + side + "Foot"].head.copy() for side in ("Left", "Right")])
        # walking on the spot: take out any steady drift of the hips
        drift = Vector((pos[-1].x - pos[0].x, pos[-1].y - pos[0].y, 0.0))
        if clip not in FALLS:
            n = max(1, len(pos) - 1)
            pos = [p - drift * (i / n) for i, p in enumerate(pos)]
        data["clips"][clip] = {
            "loop": clip in LOOPS,
            "rot": [[g_quat(q) for q in track] for track in rot],
            "pos": [g_vec(p / h) for p in pos],
        }
        if clip in SWINGS:
            # the blow lands where a hand moves fastest
            speed = [max((hands[i][k] - hands[i - 1][k]).length for k in (0, 1)) for i in range(1, len(hands))]
            data["clips"][clip]["hit_at"] = round((speed.index(max(speed)) + 1) / 24.0, 3)
            print("SWING", clip, "lands at", data["clips"][clip]["hit_at"])
        print("CLIP", clip, "frames", len(pos), "drift", round(drift.length / h, 3))
    with open(out, "w") as f:
        json.dump(data, f, separators=(",", ":"))
    print("WROTE", out)


# --- one character -----------------------------------------------------------------------------

def match_rest(arm, mesh, want):
    """Poses the limbs along the donor's directions and makes that the rest pose."""
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="POSE")
    order = []

    def walk(pb):
        order.append(pb)
        for c in pb.children:
            walk(c)

    for pb in arm.pose.bones:
        if pb.parent is None:
            walk(pb)
    for pb in order:
        name = short(pb.name)
        if name not in want:
            continue
        child = arm.pose.bones.get(PRE + AIM[name]) or arm.pose.bones.get(AIM[name])
        if child is None:
            continue
        bpy.context.view_layer.update()
        have = (child.head - pb.head).normalized()
        turn = have.rotation_difference(want[name]).to_matrix().to_4x4()
        at = Matrix.Translation(pb.head)
        pb.matrix = at @ turn @ at.inverted() @ pb.matrix
    bpy.context.view_layer.update()
    bpy.ops.object.mode_set(mode="OBJECT")
    mod = next(m for m in mesh.modifiers if m.type == "ARMATURE")
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.armature_apply()
    bpy.ops.object.mode_set(mode="OBJECT")
    new = mesh.modifiers.new("Armature", "ARMATURE")
    new.object = arm


def do_model(donor, rigged, out, height, tex_px, eye_up, eye_gap, eye_r):
    arm, _ = load(donor)
    want = directions(arm)
    arm, mesh = load(rigged)
    arm.animation_data_clear()
    match_rest(arm, mesh, want)

    zs = [v.co.z for v in mesh.data.vertices]
    s = height / (max(zs) - min(zs))
    lift = -min(zs)
    for v in mesh.data.vertices:
        v.co = Vector((v.co.x, v.co.y, v.co.z + lift)) * s

    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    heads = {e.name: Vector((e.head.x, e.head.y, e.head.z + lift)) * s for e in arm.data.edit_bones}
    for e in arm.data.edit_bones:
        e.use_connect = False
    for e in arm.data.edit_bones:
        e.head = heads[e.name]
        e.tail = heads[e.name] + Vector((0, 0, 0.06 * height))
        e.roll = 0.0
    bpy.ops.object.mode_set(mode="OBJECT")

    # eyes are added in the engine: find where the face is
    head = bone(arm, "Head").head_local
    z = height * eye_up
    eyes = []
    for side in (-1.0, 1.0):
        x = head.x + side * eye_gap * height
        hit, at, _n, _i = mesh.ray_cast(Vector((x, -10.0, z)), Vector((0, 1, 0)))
        if not hit:
            at = Vector((x, head.y - 0.1 * height, z))
        eyes.append(g_vec(at))

    for im in bpy.data.images:
        if im.size[0] > tex_px:
            im.scale(tex_px, tex_px)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    mesh.select_set(True)
    arm.name = "Armature"
    mesh.name = "Body"
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True,
                              export_animations=False, export_image_format="JPEG",
                              export_jpeg_quality=85, export_yup=True)
    hips = bone(arm, "Hips").head_local
    meta = {"height": height, "hip": round(hips.z, 4), "head": g_vec(head),
            "eyes": eyes, "eye_r": round(eye_r * height, 4)}
    with open(out[:-4] + ".json", "w") as f:
        json.dump(meta, f)
    print("MODEL", out, meta, "faces", len(mesh.data.polygons))


def main():
    a = sys.argv[sys.argv.index("--") + 1:]
    if a[0] == "anims":
        do_anims(a[1], a[2], a[3])
    else:
        do_model(a[1], a[2], a[3], float(a[4]), int(a[5]), float(a[6]), float(a[7]), float(a[8]))


main()
