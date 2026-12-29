"""Armadio per nastri magnetici da sala calcolo (riga 350): 1.2 m largo (X) x 0.7 profondo (Y) x 2.0 alto, scocca verde oliva con zoccolo, vano superiore incassato per le due bobine
(che il gioco aggiunge come nodi che girano, a y 1.5 e x +-0.25, sporgenti dal fronte), sotto pannello comandi con tasti, contagiri e spie, feritoie di raffreddamento, maniglia, targhetta, rivetti.
Fronte verso -Y di Blender (+Z Godot). blender --background --python tools/blender/tape_cabinet.py"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, c, r, m, em=None, es=0.0):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if em:
        b.inputs["Emission Color"].default_value = (*em, 1); b.inputs["Emission Strength"].default_value = es
    return x
SP = [("olive", (0.2, 0.24, 0.12), 0.55, 0.3), ("dark", (0.02, 0.02, 0.025), 0.7, 0.2), ("steel", (0.55, 0.56, 0.58), 0.3, 0.9), ("panel", (0.09, 0.1, 0.09), 0.6, 0.3),
      ("lg", (0, 0, 0), 0.5, 0.0, (0.2, 1.0, 0.3), 3.0), ("lr", (0, 0, 0), 0.5, 0.0, (1.0, 0.1, 0.05), 3.0), ("la", (0, 0, 0), 0.5, 0.0, (1.0, 0.6, 0.05), 3.0),
      ("label", (0.85, 0.82, 0.65), 0.9, 0.0), ("dial", (0.8, 0.8, 0.75), 0.4, 0.0), ("yellow", (0.75, 0.55, 0.05), 0.5, 0.2)]
K = {s[0]: i for i, s in enumerate(SP)}
bm = bmesh.new()
def box(c, s, k, bev=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    for v in r["verts"]: v.co = Vector((v.co.x*s[0]+c[0], v.co.y*s[1]+c[1], v.co.z*s[2]+c[2]))
    fs = set(f for v in r["verts"] for f in v.link_faces)
    for f in fs: f.material_index = K[k]
    if bev > 0: bmesh.ops.bevel(bm, geom=list(set(e for f in fs for e in f.edges)), offset=bev, segments=1, affect='EDGES')
def cyl(c, rad, ln, k, seg=14):
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=ln)
    rot = Matrix.Rotation(math.pi/2, 4, 'X')
    for v in r["verts"]: v.co = rot @ v.co + Vector(c)
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
W, D, H = 1.2, 0.7, 2.0
F = -D/2          # piano frontale
box((0, 0, 0.05), (W, D, 0.1), "dark")                              # zoccolo
box((0, 0, 1.05), (W-0.02, D-0.02, 1.9), "olive", 0.006)            # scocca
box((0, 0, 1.99), (W+0.02, D+0.02, 0.03), "steel")                  # cappello
# vano superiore incassato (y 1.15..1.85)
box((0, F+0.03, 1.5), (1.0, 0.04, 0.72), "dark")
box((0, F-0.002, 1.88), (1.04, 0.02, 0.04), "steel"); box((0, F-0.002, 1.12), (1.04, 0.02, 0.04), "steel")
box((-0.52, F-0.002, 1.5), (0.04, 0.02, 0.76), "steel"); box((0.52, F-0.002, 1.5), (0.04, 0.02, 0.76), "steel")
for x in (-0.25, 0.25):                                             # piastre dietro le bobine con guidanastro
    box((x, F+0.015, 1.5), (0.4, 0.01, 0.4), "panel")
    cyl((x, F+0.0, 1.5), 0.03, 0.03, "steel", 10)
cyl((-0.0, F+0.0, 1.78), 0.025, 0.03, "steel", 10); cyl((0.0, F+0.0, 1.24), 0.025, 0.03, "steel", 10)
# pannello comandi (y 0.7..1.08)
box((0, F-0.005, 0.9), (1.04, 0.015, 0.4), "panel", 0.004)
for i in range(6):
    box((-0.4 + i*0.075, F-0.016, 1.0), (0.05, 0.015, 0.03), "steel")
    box((-0.4 + i*0.075, F-0.016, 0.94), (0.025, 0.012, 0.025), ["lg", "lr", "la", "lg", "lg", "lr"][i])
for i, x in enumerate((0.18, 0.36)):                                # contagiri
    cyl((x, F-0.013, 0.93), 0.065, 0.02, "dial", 18); cyl((x, F-0.024, 0.93), 0.05, 0.005, "dark", 18)
    box((x, F-0.028, 0.95), (0.006, 0.004, 0.04), "lr")
box((0, F-0.014, 0.8), (0.9, 0.01, 0.03), "label")
# feritoie di raffreddamento (y 0.15..0.65) e maniglia
for i in range(10):
    box((0, F-0.004, 0.18 + i*0.045), (0.7, 0.012, 0.015), "dark")
box((0.48, F-0.025, 0.4), (0.025, 0.03, 0.3), "steel")
box((-0.4, F-0.01, 0.18), (0.14, 0.006, 0.04), "yellow")
# rivetti sul bordo frontale
for z in (0.15, 1.1, 1.95):
    for x in (-0.57, 0.57): cyl((x, F-0.006, z), 0.008, 0.01, "steel", 6)
me = bpy.data.meshes.new("tape"); bm.to_mesh(me); bm.free()
for s in SP: me.materials.append(mat(*s))
o = bpy.data.objects.new("tape", me); bpy.context.scene.collection.objects.link(o)
for ob in bpy.data.objects: ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "tape_cabinet.glb"), export_format='GLB', export_apply=True)
print("TAPE ok")
