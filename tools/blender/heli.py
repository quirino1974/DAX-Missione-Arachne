"""Elicottero di recupero (riga 362), sagoma scura vista da lontano ma con geometria vera: cabina vetrata, trave di coda con deriva, pattini, rotore principale (oggetto 'Rotor') e di coda.
Fronte verso -Y di Blender (+Z Godot). blender --background --python tools/blender/heli.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, c, r, m):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
body_m = mat("body", (0.08, 0.1, 0.08), 0.6, 0.4); glass_m = mat("glass", (0.05, 0.08, 0.1), 0.1, 0.8); dark_m = mat("dark", (0.02, 0.02, 0.022), 0.7, 0.3)
def mk(name, bm, mats):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    for p in me.polygons: p.use_smooth = False
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
def ell(bm, c, s, mi, seg=20, rings=12):
    r = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    for v in r["verts"]: v.co = Vector((v.co.x*s[0]+c[0], v.co.y*s[1]+c[1], v.co.z*s[2]+c[2]))
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = mi
def box(bm, c, s, mi, rz=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    R = Matrix.Rotation(rz, 3, 'Z')
    for v in r["verts"]:
        p = R @ Vector((v.co.x*s[0], v.co.y*s[1], v.co.z*s[2])); v.co = p + Vector(c)
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = mi
bm = bmesh.new()
ell(bm, (0, 0, 0), (0.9, 1.7, 0.85), 0)                       # cabina
ell(bm, (0, -0.95, 0.12), (0.7, 0.8, 0.55), 1)                # vetro anteriore
box(bm, (0, 2.9, 0.25), (0.22, 2.6, 0.26), 0)                 # trave di coda
box(bm, (0, 4.2, 0.65), (0.06, 0.55, 0.8), 0)                 # deriva
box(bm, (0, 4.1, 0.28), (1.0, 0.35, 0.05), 0)                 # stabilizzatore
box(bm, (0, 0.2, 0.95), (0.35, 0.6, 0.35), 2)                 # carenatura motore
for sx in (-1, 1):
    box(bm, (sx*0.72, -0.1, -0.95), (0.06, 2.6, 0.06), 2)     # pattini
    box(bm, (sx*0.6, -0.8, -0.65), (0.05, 0.05, 0.55), 2, 0.0)
    box(bm, (sx*0.6, 0.6, -0.65), (0.05, 0.05, 0.55), 2, 0.0)
body = mk("Body", bm, [body_m, glass_m, dark_m])
bm2 = bmesh.new()
box(bm2, (0, 0, 0), (0.22, 0.22, 0.2), 0)
box(bm2, (0, 0, 0.02), (9.0, 0.22, 0.03), 0)                  # pale (due, lunghe 9 m in totale)
box(bm2, (0, 0, 0.02), (0.22, 9.0, 0.03), 0)
rotor = mk("Rotor", bm2, [dark_m]); rotor.location = (0, 0.2, 1.25)
bm3 = bmesh.new()
box(bm3, (0, 0, 0), (0.03, 1.2, 0.1), 0)
tail = mk("TailRotor", bm3, [dark_m]); tail.location = (0.12, 4.2, 0.7)
bpy.context.view_layer.update()
for ob in bpy.data.objects: ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "heli.glb"), export_format='GLB', export_apply=True)
print("HELI ok")
