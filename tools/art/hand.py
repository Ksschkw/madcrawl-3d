"""Your first-person hands: the title screen's gauntlet with its sword cut off (headless Blender).

    blender -b --factory-startup -P tools/art/hand.py -- ui/models/fist_sword.glb player/models

Writes hand_r.glb and hand_l.glb. In the game's axes the fist is closed round the origin on a
handle along +Y, and the forearm runs back along +Z, a little outward.
"""
import math
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

# the fist in the source: where it is along the old sword, and the middle of its grip
FIST = (0.150, 0.350)
GRIP = Vector((0.249, 0.0, 0.222))
SCALE = 0.82
SPLAY = math.radians(14.0)
FACES = 5000
TEX = 1024
LONGER = 1.5       # the forearm, drawn out so its cut end stays off the screen


def main():
    src, out = sys.argv[sys.argv.index("--") + 1:][:2]
    for side, name in ((1.0, "hand_r"), (-1.0, "hand_l")):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=src)
        ob = next(o for o in bpy.data.objects if o.type == "MESH")
        for o in list(bpy.data.objects):
            if o is not ob:
                bpy.data.objects.remove(o)
        ob.parent = None
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

        bm = bmesh.new()
        bm.from_mesh(ob.data)
        gone = [v for v in bm.verts if v.co.x < FIST[0] or v.co.x > FIST[1]]
        bmesh.ops.delete(bm, geom=gone, context="VERTS")
        bm.to_mesh(ob.data)
        bm.free()
        if len(ob.data.polygons) > FACES:
            dec = ob.modifiers.new("Thin", "DECIMATE")
            dec.ratio = FACES / len(ob.data.polygons)
            bpy.ops.object.modifier_apply(modifier=dec.name)

        # game x = -y, game y = -x, game z = -z of the source; the export turns Blender (x, y, z)
        # into (x, z, -y), so in Blender that is (-y, z, -x)
        for v in ob.data.vertices:
            p = v.co - GRIP
            v.co = Vector((-p.y, p.z, -p.x)) * SCALE
        for v in ob.data.vertices:
            if v.co.y < -0.12:
                v.co.y = -0.12 + (v.co.y + 0.12) * LONGER
        # the forearm (Blender -Y ... +Y is game -Z) angled away from the middle of the view
        turn = Matrix.Rotation(-SPLAY, 4, "Z")
        for v in ob.data.vertices:
            q = turn @ v.co
            v.co = Vector((q.x * side, q.y, q.z))
        if side < 0.0:
            ob.data.flip_normals()
        ob.name = "Hand"
        for im in bpy.data.images:
            if im.size[0] > TEX:
                im.scale(TEX, TEX)
        bpy.ops.export_scene.gltf(filepath="%s/%s.glb" % (out, name), export_format="GLB", use_selection=True,
                                  export_animations=False, export_image_format="JPEG",
                                  export_jpeg_quality=85, export_yup=True)
        pts = [v.co for v in ob.data.vertices]
        lo = [min(p[i] for p in pts) for i in range(3)]
        hi = [max(p[i] for p in pts) for i in range(3)]
        print("HAND %s faces=%d game x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f" % (
            name, len(ob.data.polygons), lo[0], hi[0], lo[2], hi[2], -hi[1], -lo[1]))


main()
