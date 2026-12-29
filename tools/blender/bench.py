"""Modulo di banco da laboratorio (riga 350): 1.0 m lungo (asse X) x 0.9 m profondo, alto 0.9 m, scocca bianca con due cassetti e anta, maniglie in acciaio, zoccolo scuro, piano nero in resina
con bordo rialzato. Si affianca lungo X. Fronte verso -Y di Blender (+Z Godot). blender --background --python tools/blender/bench.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, c, r, m):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
SP = [("white", (0.78, 0.8, 0.78), 0.45, 0.1), ("top", (0.02, 0.022, 0.025), 0.25, 0.1), ("steel", (0.55, 0.56, 0.58), 0.3, 0.9), ("base", (0.05, 0.05, 0.055), 0.6, 0.2), ("gap", (0.01, 0.01, 0.012), 0.8, 0.1), ("label", (0.85, 0.8, 0.6), 0.9, 0.0)]
K = {s[0]: i for i, s in enumerate(SP)}
bm = bmesh.new()
def box(c, s, k, bev=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    for v in r["verts"]: v.co = Vector((v.co.x*s[0]+c[0], v.co.y*s[1]+c[1], v.co.z*s[2]+c[2]))
    fs = set(f for v in r["verts"] for f in v.link_faces)
    for f in fs: f.material_index = K[k]
    if bev > 0: bmesh.ops.bevel(bm, geom=list(set(e for f in fs for e in f.edges)), offset=bev, segments=1, affect='EDGES')
L, D, H = 1.0, 0.9, 0.9
box((0, 0, 0.05), (L, D-0.06, 0.1), "base")                       # zoccolo arretrato
box((0, 0, 0.5), (L-0.004, D-0.04, 0.8), "white")                  # scocca
box((0, 0, 0.91), (L, D+0.1, 0.04), "top", 0.006)                  # piano
box((0, -D/2-0.045, 0.945), (L, 0.02, 0.03), "top")                # bordo anteriore rialzato
box((0, D/2+0.04, 0.945), (L, 0.02, 0.03), "top")                  # alzatina posteriore
# fronti: due cassetti in alto, anta in basso, con fughe scure
fy = -D/2 + 0.012
for i, z in enumerate((0.78, 0.6)):
    box((0, fy-0.002, z), (L-0.05, 0.012, 0.15), "white", 0.003)
    box((0, fy-0.012, z+0.035), (0.34, 0.016, 0.018), "steel")
    box((0, fy+0.002, z-0.082), (L-0.04, 0.01, 0.006), "gap")
box((0, fy-0.002, 0.28), (L-0.05, 0.012, 0.44), "white", 0.003)
box((-0.38, fy-0.012, 0.42), (0.018, 0.016, 0.22), "steel")        # maniglia verticale anta
box((0.0, fy-0.003, 0.52), (0.1, 0.004, 0.04), "label")            # targhetta
box((0, fy+0.002, 0.505), (L-0.04, 0.01, 0.006), "gap")
me = bpy.data.meshes.new("bench"); bm.to_mesh(me); bm.free()
for s in SP: me.materials.append(mat(*s))
o = bpy.data.objects.new("bench", me); bpy.context.scene.collection.objects.link(o)
for ob in bpy.data.objects: ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "bench_module.glb"), export_format='GLB', export_apply=True)
print("BENCH ok")
