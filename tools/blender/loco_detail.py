"""Dettagli esterni del vagone (riga 339; la locomotiva e' in loco_tem.py), in coordinate del livello: X lungo il treno (52.8..70.5), Z_blender = su, Y_blender = -Z di Godot.
Si piazza con posizione (0,0,lz) nel nodo Treno. Contiene: tubi flessibili del freno e gancio di coda, scalette alle testate del vagone, canale di gronda, prese d'aria.
blender --background --python tools/blender/loco_detail.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, c, r, m):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
SP = [("steel", (0.28, 0.29, 0.3), 0.45, 0.9), ("dark", (0.03, 0.03, 0.035), 0.6, 0.3), ("yellow", (0.75, 0.55, 0.05), 0.5, 0.3), ("red", (0.5, 0.04, 0.03), 0.5, 0.1),
      ("rust", (0.32, 0.14, 0.06), 0.85, 0.3), ("grey", (0.2, 0.22, 0.2), 0.55, 0.5), ("black", (0.01, 0.01, 0.012), 0.8, 0.1)]
K = {s[0]: i for i, s in enumerate(SP)}
bm = bmesh.new()
def box(c, s, k, ry=0.0, bev=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    R = Matrix.Rotation(ry, 3, 'Y')
    for v in r["verts"]:
        p = R @ Vector((v.co.x*s[0], v.co.y*s[1], v.co.z*s[2]))
        v.co = Vector((p.x + c[0], p.y + c[1], p.z + c[2]))
    fs = set(f for v in r["verts"] for f in v.link_faces)
    for f in fs: f.material_index = K[k]
    if bev > 0: bmesh.ops.bevel(bm, geom=list(set(e for f in fs for e in f.edges)), offset=bev, segments=1, affect='EDGES')
def cyl(c, rad, ln, k, ax='Y', seg=16):
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=ln)
    rot = {'Z': Matrix.Identity(4), 'Y': Matrix.Rotation(math.pi/2, 4, 'X'), 'X': Matrix.Rotation(math.pi/2, 4, 'Y')}[ax]
    for v in r["verts"]: v.co = rot @ v.co + Vector(c)
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
# ruote, boccole e assali: modelli a parte (wheels_mdsc.py), sulle rotaie (scripts/level/wheels.gd)
for sg in (-1, 1):
    # scalette alle testate del vagone
    for xx in (52.95, 61.65):
        for z in (0.45, 0.8, 1.15, 1.5):
            box((xx - 0.02, sg * 0.8, z), (0.04, 0.5, 0.03), "steel")
        for yy in (sg * 0.56, sg * 1.04): box((xx - 0.02, yy, 1.1), (0.03, 0.04, 1.3), "steel")
    # canale di gronda e prese d'aria del vagone
    box((57.3, sg * 1.3, 2.62), (8.6, 0.06, 0.06), "steel")
    for xx in (54.0, 56.0, 58.0, 60.0): box((xx, sg * 1.28, 0.3), (0.4, 0.04, 0.12), "dark")
# tubi flessibili del freno e ganci alle testate
for xx, d in ((52.8, -1),):
    for sy in (-0.45, 0.45):
        cyl((xx + d * 0.12, sy, 0.78), 0.03, 0.3, "black", 'X', 8)
        cyl((xx + d * 0.3, sy, 0.72), 0.04, 0.06, "steel", 'X', 8)
    box((xx + d * 0.15, 0.0, 0.62), (0.3, 0.2, 0.18), "rust", 0.0, 0.01)
me = bpy.data.meshes.new("loco_detail"); bm.to_mesh(me); bm.free()
for s in SP: me.materials.append(mat(*s))
o = bpy.data.objects.new("loco_detail", me); bpy.context.scene.collection.objects.link(o)
for ob in bpy.data.objects: ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "loco_detail.glb"), export_format='GLB', export_apply=True)
print("LOCO ok")
