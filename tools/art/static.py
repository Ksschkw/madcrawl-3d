"""Turns a Meshy model that is not a biped (bloat, rat, cube...) into a game file (headless Blender).

    blender -b --factory-startup -P tools/art/static.py -- <in.glb> <out.glb> <height_m> <tex_px>

One mesh, no rig: scaled so it stands `height_m` tall, feet on the origin, centred, textures
shrunk to tex_px and saved as JPEG inside the GLB. It faces +Z in the file, like the bipeds;
the game turns it round. Monster code animates it (bob, squash, tilt) as it did the primitives.
"""
import sys

import bpy
from mathutils import Vector


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    src, out, height, tex_px = args[:4]
    max_faces = int(args[4]) if len(args) > 4 else 0  # 0 keeps every face
    height = float(height)
    tex_px = int(tex_px)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in list(bpy.data.objects):
        if o.type not in ("MESH",):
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
    pts = [ob.matrix_world @ v.co for v in ob.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    k = height / max(hi.z - lo.z, 1e-6)
    shift = Vector((-(lo.x + hi.x) * 0.5, -(lo.y + hi.y) * 0.5, -lo.z))
    for v in ob.data.vertices:
        v.co = (v.co + shift) * k
    if max_faces and len(ob.data.polygons) > max_faces:
        # every monster is drawn twice (body + ink shell), so faces cost double on the web build
        dec = ob.modifiers.new("Thin", "DECIMATE")
        dec.ratio = max_faces / len(ob.data.polygons)
        bpy.ops.object.modifier_apply(modifier=dec.name)
    ob.name = "Body"
    for im in bpy.data.images:
        if im.size[0] > tex_px:
            im.scale(tex_px, tex_px)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True,
                              export_animations=False, export_image_format="JPEG",
                              export_jpeg_quality=85, export_yup=True)
    size = (hi - lo) * k
    print("STATIC %s %.2fx%.2fx%.2f faces=%d" % (out, size.x, size.y, size.z, len(ob.data.polygons)))


main()
