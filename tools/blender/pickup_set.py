"""Oggetti raccoglibili (pickup.gd): ammo_can (cassetta munizioni militare a coste con maniglia e fermi), battery_cell (pila a stilo grossa con polo e fascia),
filter_can (filtro respiratore con coste, fascia verde emissiva e raccordo a baionetta), shells_box (scatola cartucce a forma di bossolo), wallet (portafoglio di pelle con banconote e fermaglio).
Z su = su in Godot. Origine al centro. blender --background --python tools/blender/pickup_set.py"""
import bpy, bmesh, math, os
from mathutils import Vector
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
def mat(n, c, r, m, em=0.0):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if em > 0:
        b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = em
    return x
MATS = {"olive": (0.2, 0.25, 0.13, 0.55, 0.35), "brass": (0.7, 0.52, 0.16, 0.3, 0.9), "steel": (0.62, 0.63, 0.65, 0.35, 0.9), "paper": (0.88, 0.8, 0.5, 0.7, 0.0),
        "yellow": (0.9, 0.72, 0.1, 0.35, 0.4), "dark": (0.08, 0.08, 0.09, 0.6, 0.2), "grey": (0.33, 0.35, 0.33, 0.5, 0.6), "green": (0.25, 0.95, 0.35, 0.4, 0.0),
        "red": (0.72, 0.08, 0.06, 0.45, 0.0), "cream": (0.9, 0.86, 0.7, 0.6, 0.0), "leather": (0.22, 0.12, 0.07, 0.75, 0.0), "money": (0.55, 0.68, 0.5, 0.8, 0.0),
        "white": (0.92, 0.92, 0.9, 0.5, 0.0), "rubber": (0.05, 0.05, 0.05, 0.9, 0.0)}
KEYS = list(MATS)
bpy.ops.wm.read_factory_settings(use_empty=True)
def build(name, fn):
    bm = bmesh.new()
    def box(c, sz, k, bev=0.0):
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r["verts"]: v.co = Vector((v.co.x*sz[0], v.co.y*sz[1], v.co.z*sz[2])) + Vector(c)
        fs = set(f for v in r["verts"] for f in v.link_faces)
        for f in fs: f.material_index = KEYS.index(k)
        if bev > 0:
            es = set(e for f in fs for e in f.edges)
            bmesh.ops.bevel(bm, geom=list(es), offset=bev, segments=2, affect='EDGES')
    def cyl(c, r0, r1, h, k, seg=20):
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r0, radius2=r1, depth=h)
        for v in r["verts"]: v.co += Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = KEYS.index(k)
    fn(box, cyl)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for k in KEYS:
        x = MATS[k]; me.materials.append(mat(k, x[:3], x[3], x[4], 0.9 if k == "green" else 0.0))
    for p in me.polygons: p.use_smooth = False
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for ob in bpy.data.objects: ob.select_set(ob is o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True, use_selection=True)
    bpy.data.objects.remove(o); print("OK", name)

def ammo_can(box, cyl):    # 0.28 x 0.18 (y) x 0.16 (z) alt
    box((0, 0, 0), (0.28, 0.18, 0.15), "olive", 0.006)
    box((0, 0, 0.083), (0.29, 0.19, 0.022), "olive", 0.006)        # coperchio sporgente
    for i in range(5):                                              # coste di irrigidimento sulle fiancate
        x = -0.1 + i * 0.05
        box((x, 0.0925, -0.005), (0.014, 0.006, 0.11), "olive", 0.002); box((x, -0.0925, -0.005), (0.014, 0.006, 0.11), "olive", 0.002)
    box((0, 0, 0.105), (0.1, 0.022, 0.012), "steel", 0.003)         # maniglia (traversa)
    for x in (-0.05, 0.05): box((x, 0, 0.096), (0.012, 0.02, 0.016), "steel", 0.002)
    for x in (-0.09, 0.09):                                         # fermi a leva
        box((x, 0.0975, 0.045), (0.032, 0.008, 0.05), "steel", 0.002); box((x, 0.1, 0.075), (0.036, 0.012, 0.014), "steel", 0.002)
    box((0, 0.0955, -0.01), (0.1, 0.004, 0.06), "yellow", 0.001)    # targa gialla
    for x in (-0.14,0.14): box((x, 0, -0.082), (0.02, 0.16, 0.01), "dark", 0.002)  # pattini
def battery_cell(box, cyl):   # pila: asse Z, altezza 0.2
    cyl((0, 0, 0), 0.045, 0.045, 0.2, "yellow", 24)
    cyl((0, 0, 0.115), 0.02, 0.02, 0.03, "steel", 16)               # polo positivo
    cyl((0, 0, 0.0995), 0.044, 0.046, 0.001, "dark", 24)
    cyl((0, 0, -0.098), 0.046, 0.046, 0.006, "steel", 24)           # fondello
    cyl((0, 0, 0.098), 0.047, 0.047, 0.01, "steel", 24)             # ghiera
    cyl((0, 0, 0.0), 0.0462, 0.0462, 0.07, "dark", 24)              # fascia nera
    box((0.0475, 0, 0.0), (0.004, 0.025, 0.045), "white", 0.001)    # etichetta + / -
def filter_can(box, cyl):     # filtro: asse Z, altezza 0.1, raggio 0.075
    cyl((0, 0, 0), 0.075, 0.075, 0.1, "grey", 28)
    for z in (-0.035, 0.035): cyl((0, 0, z), 0.078, 0.078, 0.012, "steel", 28)   # coste
    cyl((0, 0, 0.0), 0.078, 0.078, 0.028, "green", 28)              # fascia
    cyl((0, 0, 0.066), 0.045, 0.045, 0.032, "dark", 20)             # raccordo
    cyl((0, 0, 0.088), 0.052, 0.052, 0.012, "rubber", 20)           # guarnizione
    for a in range(3):
        x, y = math.cos(a*2.094)*0.05, math.sin(a*2.094)*0.05
        box((x, y, 0.07), (0.014, 0.014, 0.02), "steel", 0.002)     # alette baionetta
    cyl((0, 0, -0.052), 0.05, 0.055, 0.006, "steel", 20)
def shells_box(box, cyl):     # grosso bossolo, asse Z, altezza 0.24
    cyl((0, 0, 0.0), 0.07, 0.07, 0.24, "red", 28)
    cyl((0, 0, -0.085), 0.074, 0.074, 0.07, "brass", 28)            # fondello
    cyl((0, 0, -0.123), 0.076, 0.076, 0.008, "brass", 28)
    cyl((0, 0, 0.02), 0.0715, 0.0715, 0.06, "cream", 28)            # fascia etichetta
    cyl((0, 0, 0.13), 0.06, 0.07, 0.025, "red", 28)                 # colletto
    cyl((0, 0, 0.1475), 0.04, 0.05, 0.015, "red", 20)               # bocca
    box((0.0718, 0, 0.02), (0.004, 0.05, 0.035), "dark", 0.001)     # scritta stampata
    cyl((0, 0, -0.1285), 0.02, 0.02, 0.004, "steel", 12)            # innesco
def wallet(box, cyl):         # portafoglio, 0.2 x 0.12 x 0.04
    box((0, 0, 0), (0.2, 0.12, 0.035), "leather", 0.006)
    box((0, 0, 0.0205), (0.196, 0.116, 0.006), "leather", 0.003)    # risvolto
    box((0, -0.0, 0.0), (0.205, 0.003, 0.03), "dark", 0.001)       # cucitura
    box((0.015, 0.005, 0.0185), (0.17, 0.1, 0.004), "money", 0.001) # banconote che spuntano
    box((0.015, 0.0, 0.0215), (0.17, 0.06, 0.004), "money", 0.001)
    box((0.06, 0, 0.0), (0.045, 0.125, 0.04), "brass", 0.004)       # fermaglio
    box((0.06, 0, 0.0235), (0.02, 0.05, 0.004), "dark", 0.001)
for n, f in [("ammo_can", ammo_can), ("battery_cell", battery_cell), ("filter_can", filter_can), ("shells_box", shells_box), ("wallet", wallet)]:
    build(n, f)
