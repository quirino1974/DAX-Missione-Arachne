"""Gabbia da laboratorio aperta e vuota (riga 336/350): vaschetta di plastica scura 0.55 x 0.6 x 0.36, telaio a barre d'acciaio sopra, sportello laterale aperto, beverino e lettiera.
Fronte con lo sportello verso +X di Blender (la gabbia sta sulla parete sinistra e guarda verso +X Godot). Origine al centro sul piano d'appoggio.
blender --background --python tools/blender/cage.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, c, r, m, a=1.0):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
SP = [("tub", (0.07, 0.08, 0.09), 0.5, 0.0), ("steel", (0.55, 0.56, 0.58), 0.3, 0.9), ("litter", (0.45, 0.38, 0.25), 0.95, 0.0), ("bottle", (0.55, 0.65, 0.7), 0.2, 0.0), ("tag", (0.85, 0.8, 0.6), 0.9, 0.0)]
K = {s[0]: i for i, s in enumerate(SP)}
bm = bmesh.new()
def box(c, s, k, rot=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    R = Matrix.Rotation(rot, 4, 'Z')
    for v in r["verts"]: v.co = R @ Vector((v.co.x*s[0], v.co.y*s[1], v.co.z*s[2])) + Vector(c)
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
W, D, H = 0.55, 0.6, 0.36
t = 0.02
# vaschetta
box((0, 0, 0.01), (W, D, 0.02), "tub")
box((0, -D/2+t/2, 0.13), (W, t, 0.24), "tub"); box((0, D/2-t/2, 0.13), (W, t, 0.24), "tub")
box((-W/2+t/2, 0, 0.13), (t, D, 0.24), "tub")
box((W/2-t/2, 0, 0.07), (t, D, 0.12), "tub")                       # lato aperto: solo la soglia bassa
box((0, 0, 0.035), (W-0.05, D-0.05, 0.03), "litter")
# telaio superiore a barre
for sx in (-W/2+0.01, W/2-0.01):
    for sy in (-D/2+0.01, D/2-0.01):
        box((sx, sy, 0.245+0.06), (0.012, 0.012, 0.12), "steel")
for k in range(9):
    y = -D/2+0.03 + k * (D-0.06)/8
    box((-W/2+0.01, y, 0.33), (0.008, 0.008, 0.06), "steel")
box((0, 0, 0.36), (W, D, 0.012), "steel")
# sportello aperto, ruotato verso l'esterno
box((W/2+0.18, -D/2+0.03, 0.2), (0.34, 0.01, 0.2), "steel", 0.5)
# beverino e targhetta
box((-W/2+0.04, 0.0, 0.28), (0.03, 0.03, 0.12), "bottle")
box((W/2-0.002, 0.0, 0.2), (0.004, 0.12, 0.06), "tag")
me = bpy.data.meshes.new("cage"); bm.to_mesh(me); bm.free()
for s in SP: me.materials.append(mat(*s))
o = bpy.data.objects.new("cage", me); bpy.context.scene.collection.objects.link(o)
for ob in bpy.data.objects: ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "lab_cage.glb"), export_format='GLB', export_apply=True)
print("CAGE ok")
