"""Tratto di condotto di servizio in lamiera (riga 346): pannelli ondulati sulle pareti, costole con bulloni, griglia sul pavimento, canalina cavi, tubo, targhetta.
Interno 1.3 x 2.3 m, lungo 3 m (asse Y di Blender, centrato). Origine a terra al centro. blender --background --python tools/blender/duct.py"""
import bpy, bmesh, math, os
from mathutils import Vector
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, c, r, m):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
MS = [mat("panel", (0.32, 0.34, 0.32), 0.55, 0.7), mat("rib", (0.16, 0.17, 0.16), 0.5, 0.8), mat("rust", (0.35, 0.16, 0.07), 0.8, 0.4),
      mat("grate", (0.1, 0.1, 0.11), 0.5, 0.8), mat("cable", (0.02, 0.02, 0.025), 0.6, 0.0), mat("yellow", (0.8, 0.6, 0.05), 0.5, 0.2)]
K = {"panel": 0, "rib": 1, "rust": 2, "grate": 3, "cable": 4, "yellow": 5}
bm = bmesh.new()
def box(c, s, k):
    r = bmesh.ops.create_cube(bm, size=1.0)
    for v in r["verts"]: v.co = Vector((v.co.x*s[0]+c[0], v.co.y*s[1]+c[1], v.co.z*s[2]+c[2]))
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
def cyl(c, rad, ln, k, seg=10):
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=ln)
    from mathutils import Matrix
    rot = Matrix.Rotation(math.pi/2, 4, 'X')
    for v in r["verts"]: v.co = rot @ v.co + Vector(c)
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
W, H, L = 1.3, 2.3, 3.0
# pareti ondulate: 14 nervature verticali per lato
for sx in (-1, 1):
    box((sx*(W/2-0.01), 0, H/2), (0.02, L, H), "panel")
    for i in range(14):
        y = -L/2 + 0.1 + i*(L-0.2)/13
        box((sx*(W/2-0.035), y, H/2), (0.03, 0.09, H-0.1), "panel")
    box((sx*(W/2-0.06), 0, 0.12), (0.04, L, 0.24), "rib")                 # zoccolo
    for k in range(3):                                                       # chiazze di ruggine in basso
        box((sx*(W/2-0.036), -1.0+k*1.0, 0.45), (0.01, 0.5, 0.6), "rust")
# soffitto
box((0, 0, H-0.01), (W, L, 0.02), "panel")
for i in range(8):
    box((0, -L/2+0.2+i*0.37, H-0.04), (W, 0.07, 0.06), "rib")
# costole portanti ad arco quadro, ogni 1.5 m, con bulloni
for y in (-1.45, 0.0, 1.45):
    for sx in (-1, 1):
        box((sx*(W/2-0.05), y, H/2), (0.1, 0.12, H), "rib")
        for z in (0.3, 0.8, 1.3, 1.8, 2.2): cyl((sx*(W/2-0.1), y, z), 0.025, 0.03, "yellow", 6)
    box((0, y, H-0.05), (W, 0.12, 0.1), "rib")
# pavimento con griglia
box((0, 0, 0.02), (W, L, 0.04), "grate")
for i in range(23):
    box((0, -L/2+0.06+i*0.13, 0.05), (W-0.1, 0.03, 0.03), "rib")
# canalina cavi e tubo
box((-W/2+0.2, 0, 1.75), (0.3, L, 0.04), "rib")
for k in range(5): box((-W/2+0.2, -1.2+k*0.6, 1.8), (0.28, 0.02, 0.06), "rib")
for k in range(4): cyl((-W/2+0.12+k*0.05, 0, 1.82), 0.018, L-0.05, "cable", 6)
cyl((W/2-0.2, 0, 2.05), 0.06, L, "rust", 10)
for k in range(3): cyl((W/2-0.2, -1.2+k*1.2, 2.05), 0.075, 0.08, "rib", 10)
# striscia gialla di sicurezza sulla parete
box((W/2-0.045, 0, 1.2), (0.01, L, 0.06), "yellow")
me = bpy.data.meshes.new("duct"); bm.to_mesh(me); bm.free()
for m in MS: me.materials.append(m)
o = bpy.data.objects.new("duct", me); bpy.context.scene.collection.objects.link(o)
for ob in bpy.data.objects: ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "duct_segment.glb"), export_format='GLB', export_apply=True)
print("DUCT ok")
