"""Mitragliatrice a nastro (M60 di fantasia, nessun marchio) per l'eroe (riga 425.17): canna lungo +X, Z su (Blender), origine al centro del castello.
Parti: castello con coperchio di alimentazione aperto, canna lunga con tubo del gas, spegnifiamma, maniglia di trasporto, bipiede ripiegato, mirino, calcio di legno, impugnatura,
guardamano, scatola munizioni oliva con nastro di cartucce di ottone che sale nel vassoio. blender --background --python tools/blender/m60.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "weapons", "m60_mdsc.glb"))
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, c, r, m):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
MATS = [("gun", (0.06, 0.06, 0.065), 0.42, 0.9), ("black", (0.015, 0.015, 0.017), 0.55, 0.6), ("wood", (0.27, 0.15, 0.065), 0.55, 0.0), ("brass", (0.75, 0.52, 0.16), 0.3, 1.0),
        ("olive", (0.17, 0.2, 0.09), 0.6, 0.3), ("steel", (0.45, 0.45, 0.47), 0.35, 0.9)]
K = {m[0]: i for i, m in enumerate(MATS)}
bm = bmesh.new()
def box(c, s, k, rot=(0, 0, 0), bev=0.003):
    r = bmesh.ops.create_cube(bm, size=1.0)
    R = Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')
    for v in r["verts"]: v.co = R @ Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
    fs = set(f for v in r["verts"] for f in v.link_faces)
    for f in fs: f.material_index = K[k]
    if bev > 0: bmesh.ops.bevel(bm, geom=list(set(e for f in fs for e in f.edges)), offset=bev, segments=1, affect='EDGES')
def cyl(c, rad, ln, k, axis="X", seg=20, rad2=None):
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad if rad2 is None else rad2, depth=ln)
    R = {"X": Matrix.Rotation(math.pi / 2, 4, 'Y'), "Y": Matrix.Rotation(math.pi / 2, 4, 'X'), "Z": Matrix.Identity(4)}[axis]
    for v in r["verts"]: v.co = R @ v.co + Vector(c)
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
# castello e coperchio
box((0, 0, 0), (0.46, 0.085, 0.1), "gun")
box((0.02, 0, 0.065), (0.4, 0.075, 0.03), "black")                        # coperchio
box((-0.05, 0.0, 0.085), (0.18, 0.05, 0.012), "gun", (0, 0, 0))           # vassoio alimentazione
box((0.06, 0.047, 0.04), (0.12, 0.008, 0.06), "black")                    # finestra di espulsione
box((-0.12, 0, 0.1), (0.04, 0.04, 0.02), "steel")
# canna, tubo del gas e manicotto forato
cyl((0.62, 0, 0.012), 0.013, 0.78, "gun", "X", 24)
cyl((0.5, 0, -0.018), 0.01, 0.52, "steel", "X", 16)
cyl((0.34, 0, 0.012), 0.023, 0.26, "black", "X", 24)
for i in range(7): box((0.25 + i * 0.027, 0.0, 0.034), (0.008, 0.03, 0.01), "gun", bev=0.001)   # feritoie
cyl((1.03, 0, 0.012), 0.02, 0.07, "black", "X", 20, 0.016)                 # spegnifiamma
for i in range(4): box((1.03, 0, 0.012), (0.045, 0.002, 0.004), "gun", (i * math.pi / 4, 0, 0), 0)
box((0.86, 0, 0.044), (0.016, 0.012, 0.035), "steel")                      # mirino
box((0.86, 0, 0.066), (0.004, 0.004, 0.012), "brass")
box((-0.14, 0, 0.1), (0.02, 0.05, 0.012), "steel")                         # tacca di mira
# maniglia di trasporto sulla canna
cyl((0.46, 0, 0.065), 0.008, 0.12, "steel", "Y", 10)
box((0.46, 0.055, 0.04), (0.02, 0.012, 0.05), "steel")
box((0.46, -0.055, 0.04), (0.02, 0.012, 0.05), "steel")
# bipiede ripiegato sotto la canna
for sy in (-0.022, 0.022):
    cyl((0.72, sy, -0.05), 0.005, 0.2, "steel", "X", 8)
box((0.62, 0, -0.025), (0.04, 0.06, 0.022), "gun")
# calcio, impugnatura, guardamano
box((-0.42, 0, -0.025), (0.32, 0.055, 0.1), "wood", (0, 0.1, 0), 0.01)
box((-0.6, 0, -0.045), (0.04, 0.06, 0.13), "black", (0, 0.1, 0), 0.006)      # calciolo in gomma
box((-0.07, 0, -0.1), (0.045, 0.05, 0.12), "black", (0, -0.35, 0), 0.008)     # impugnatura
box((0.0, 0, -0.07), (0.1, 0.012, 0.012), "gun", bev=0.002)                   # guardia del grilletto
box((0.05, 0, -0.095), (0.012, 0.012, 0.055), "gun", bev=0.002)
box((0.02, 0, -0.055), (0.008, 0.01, 0.03), "steel", bev=0.001)               # grilletto
box((0.3, 0, -0.04), (0.2, 0.05, 0.055), "wood", bev=0.008)                   # guardamano
# scatola munizioni appesa a sinistra con il nastro
box((-0.02, 0.095, -0.07), (0.16, 0.075, 0.13), "olive", bev=0.006)
box((-0.02, 0.095, 0.0), (0.12, 0.05, 0.012), "steel")                         # coperchio
box((-0.02, 0.138, -0.07), (0.1, 0.004, 0.06), "steel")                        # targhetta
rounds = 14
for i in range(rounds):
    t = i / (rounds - 1)
    x = -0.02 + 0.02 * math.sin(t * 3.0)
    y = 0.095 - 0.07 * t + 0.01 * math.sin(t * 6)
    z = 0.0 + 0.085 * t
    cyl((x, y, z), 0.0065, 0.04, "brass", "Y", 8, 0.0055)
    box((x, y - 0.002, z), (0.014, 0.012, 0.014), "steel", bev=0)
me = bpy.data.meshes.new("m60"); bm.to_mesh(me); bm.free()
for n, c, r, m in MATS: me.materials.append(mat(n, c, r, m))
o = bpy.data.objects.new("m60", me); bpy.context.scene.collection.objects.link(o)
for ob in bpy.data.objects: ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True)
print("M60", OUT, os.path.getsize(OUT))
