"""Turns the Meshy capsule frame into the game's file (headless Blender).

    blender -b --factory-startup -P tools/art/capsule.py -- <in.glb> <out.glb>

Scaled, stood on its base ring's axis, turned so the spine is at the back, and the open middle
stretched until a body fits between the base and the cap. Prints the sizes world/capsule_row.gd
needs for its glass.
"""
import math
import sys

import bpy
from mathutils import Matrix, Vector

RAW_HEIGHT = 3.0   # before stretching
OPENING = 1.8      # between base and cap, after
TEX = 1024
FACES = 5000
LOW_FACES = 800    # the capsules that are only ever looked at from a distance
LOW_TEX = 256


def main():
    src, out = sys.argv[sys.argv.index("--") + 1:][:2]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.parent = None
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(ob.data.polygons) > FACES:
        dec = ob.modifiers.new("Thin", "DECIMATE")
        dec.ratio = FACES / len(ob.data.polygons)
        bpy.ops.object.modifier_apply(modifier=dec.name)
    verts = ob.data.vertices

    lo = min(v.co.z for v in verts)
    k = RAW_HEIGHT / (max(v.co.z for v in verts) - lo)
    for v in verts:
        v.co = Vector((v.co.x * k, v.co.y * k, (v.co.z - lo) * k))

    base = [v.co for v in verts if v.co.z < 0.3]
    centre = Vector(((min(p.x for p in base) + max(p.x for p in base)) * 0.5,
                     (min(p.y for p in base) + max(p.y for p in base)) * 0.5, 0.0))
    for v in verts:
        v.co -= centre
    mid = [v.co for v in verts if 1.3 < v.co.z < 1.7]
    spine = Vector((sum(p.x for p in mid) / len(mid), sum(p.y for p in mid) / len(mid)))
    # the back is -Y here, which the export makes +Z: the capsule then faces -Z in the game
    turn = Matrix.Rotation(-math.pi / 2 - math.atan2(spine.y, spine.x), 4, "Z")
    for v in verts:
        v.co = turn @ v.co

    # the opening: the tallest stretch of height with nothing at the front, sampled over faces
    levels = []
    for f in ob.data.polygons:
        pts = [verts[i].co for i in f.vertices]
        if sum(p.y for p in pts) / len(pts) > 0.05:
            zs = [p.z for p in pts]
            levels.append((min(zs), max(zs)))
    levels.sort()
    top, gap = 0.0, (0.0, 0.0)
    for a, b in levels:
        if a > top and a - top > gap[1] - gap[0]:
            gap = (top, a)
        top = max(top, b)
    a, b = gap
    stretch = OPENING / (b - a)
    for v in verts:
        z = v.co.z
        if z >= b - 0.01:
            v.co.z = z + OPENING - (b - a)
        elif z > a + 0.01:
            v.co.z = a + (z - a) * stretch

    def ring(level):
        r = sorted(math.hypot(v.co.x, v.co.y) for v in verts if abs(v.co.z - level) < 0.08 and v.co.y > 0.0)
        return (r[len(r) // 20], r[len(r) // 2], r[-1]) if r else (0, 0, 0)

    ob.name = "Body"
    for im in bpy.data.images:
        if im.size[0] > TEX:
            im.scale(TEX, TEX)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True,
                              export_animations=False, export_image_format="JPEG",
                              export_jpeg_quality=85, export_yup=True)
    print("CAPSULE low=%.3f high=%.3f height=%.3f faces=%d" % (a, a + OPENING, max(v.co.z for v in verts), len(ob.data.polygons)))
    print("CAPSULE base ring (in, mid, out) %s" % (ring(a),))
    print("CAPSULE cap ring (in, mid, out) %s" % (ring(a + OPENING),))
    print("CAPSULE reach x %.3f..%.3f" % (min(v.co.x for v in verts), max(v.co.x for v in verts)))

    dec = ob.modifiers.new("Far", "DECIMATE")
    dec.ratio = LOW_FACES / len(ob.data.polygons)
    bpy.ops.object.modifier_apply(modifier=dec.name)
    for im in bpy.data.images:
        if im.size[0] > LOW_TEX:
            im.scale(LOW_TEX, LOW_TEX)
    bpy.ops.export_scene.gltf(filepath=out.replace(".glb", "_low.glb"), export_format="GLB", use_selection=True,
                              export_animations=False, export_image_format="JPEG",
                              export_jpeg_quality=80, export_yup=True)
    print("CAPSULE low model faces=%d" % len(ob.data.polygons))


main()
