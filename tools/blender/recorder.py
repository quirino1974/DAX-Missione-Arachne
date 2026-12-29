"""Registratore da campo MDSC LAB (riga 338): videoregistratore portatile anni '90 (stile camcorder VHS-C) usato dal capo squadra.
Corpo smussato in plastica grigia consumata, mirino, schermo LCD ribaltabile con bordo, sportello cassetta con finestrella e bobine visibili, obiettivo e microfono,
maniglia a cinghia, pulsanti REC/PLAY/STOP, spia rossa (oggetto "RecLed", emissiva, lampeggia in gioco), targhetta, graffi e nastro isolante.
Lunghezza 0,26 m. Origine al centro della base. Assi Blender: fronte -Y.
blender --background --python tools/blender/recorder.py"""
import bpy, bmesh, math, os
from mathutils import Vector
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props", "recorder.glb"))
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, col, rough=0.6, metal=0.0, emit=None, strength=3.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = strength
    return m

GREY = mat("plastic_grey", (0.42, 0.43, 0.42), 0.55)
DARK = mat("plastic_dark", (0.04, 0.04, 0.045), 0.5)
METAL = mat("metal", (0.55, 0.56, 0.58), 0.35, 1.0)
LCD = mat("lcd", (0.15, 0.3, 0.2), 0.2, 0.0, (0.15, 0.6, 0.35), 1.5)
GLASS = mat("window", (0.1, 0.12, 0.12), 0.1)
RED = mat("rec_red", (0.9, 0.05, 0.03), 0.3, 0.0, (1.0, 0.08, 0.04), 6.0)
YEL = mat("tape_yellow", (0.8, 0.65, 0.1), 0.7)
LABEL = mat("label", (0.85, 0.83, 0.75), 0.8)
TAPE = mat("tape_black", (0.01, 0.01, 0.012), 0.9)
MATS = [GREY, DARK, METAL, LCD, GLASS, RED, YEL, LABEL, TAPE]

def new_obj(name, bm, mats):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for m in mats: me.materials.append(m)
    return o

def box(bm, c, s, mi=0, bev=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    for v in r["verts"]:
        v.co = Vector((v.co.x * s[0] + c[0], v.co.y * s[1] + c[1], v.co.z * s[2] + c[2]))
    faces = set(f for v in r["verts"] for f in v.link_faces)
    for f in faces: f.material_index = mi
    if bev > 0:
        edges = set(e for f in faces for e in f.edges)
        bmesh.ops.bevel(bm, geom=list(edges), offset=bev, segments=2, affect='EDGES')
    return r["verts"]

def cyl(bm, c, r, h, mi=0, axis='Z', seg=16):
    m = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=h)
    from mathutils import Matrix
    rot = {'Z': Matrix.Identity(4), 'X': Matrix.Rotation(math.pi / 2, 4, 'Y'), 'Y': Matrix.Rotation(math.pi / 2, 4, 'X')}[axis]
    for v in m["verts"]:
        v.co = rot @ v.co + Vector(c)
    for f in set(f for v in m["verts"] for f in v.link_faces): f.material_index = mi

bm = bmesh.new()
# corpo principale e gobba del mirino
box(bm, (0, 0, 0.075), (0.26, 0.10, 0.11), 0, 0.012)
box(bm, (-0.05, 0.01, 0.145), (0.12, 0.07, 0.04), 0, 0.01)           # gobba superiore
box(bm, (0.065, -0.03, 0.12), (0.07, 0.06, 0.05), 1, 0.008)          # blocco comandi
# obiettivo e microfono sul fronte (-Y)
cyl(bm, (0.085, -0.075, 0.09), 0.035, 0.07, 1, 'Y')
cyl(bm, (0.085, -0.115, 0.09), 0.03, 0.01, 4, 'Y')
cyl(bm, (0.085, -0.12, 0.09), 0.02, 0.004, 2, 'Y')
box(bm, (-0.03, -0.065, 0.13), (0.1, 0.02, 0.016), 1)                # microfono a griglia
for k in range(7):
    box(bm, (-0.07 + k * 0.0145, -0.0765, 0.13), (0.004, 0.004, 0.012), 8)
# sportello cassetta sul lato +X... qui sul retro (+Y) con finestrella e bobine
box(bm, (-0.02, 0.05, 0.07), (0.14, 0.012, 0.07), 1, 0.004)
box(bm, (-0.02, 0.0575, 0.07), (0.1, 0.004, 0.04), 4)
for rx in (-0.055, 0.015):
    cyl(bm, (rx, 0.0625, 0.07), 0.016, 0.004, 2, 'Y')
    cyl(bm, (rx, 0.0645, 0.07), 0.006, 0.004, 1, 'Y')
# schermo LCD ribaltabile sul lato +X
box(bm, (0.14, 0.0, 0.085), (0.012, 0.09, 0.075), 1, 0.004)
box(bm, (0.1465, 0.0, 0.085), (0.004, 0.075, 0.058), 3)
cyl(bm, (0.135, 0.0, 0.123), 0.006, 0.09, 2, 'Y', 10)               # cerniera
# pulsanti REC/PLAY/STOP
for i, c in enumerate((6, 0, 1)):
    box(bm, (0.045 + i * 0.022, -0.0575, 0.145), (0.016, 0.006, 0.01), 1 if c == 1 else 0)
# targhetta, striscia di nastro isolante e nastro giallo
box(bm, (-0.085, -0.0505, 0.08), (0.07, 0.002, 0.03), 7)
box(bm, (-0.085, -0.0515, 0.095), (0.06, 0.001, 0.003), 8)
box(bm, (0.0, -0.0504, 0.045), (0.2, 0.002, 0.012), 6)
# maniglia a cinghia (arco) sopra
for sx in (-0.1, 0.06):
    box(bm, (sx, 0.0, 0.147), (0.012, 0.012, 0.04), 8)
box(bm, (-0.02, 0.0, 0.17), (0.17, 0.014, 0.012), 8)
# piedini in gomma
for sx in (-0.1, 0.1):
    for sy in (-0.035, 0.035):
        box(bm, (sx, sy, 0.007), (0.025, 0.02, 0.014), 8)
body = new_obj("Recorder", bm, MATS)
# spia rossa (oggetto separato, per farla lampeggiare)
bm = bmesh.new()
cyl(bm, (0.085, -0.0505, 0.14), 0.006, 0.004, 5, 'Y', 10)
cyl(bm, (-0.115, 0.0, 0.1315), 0.0045, 0.004, 5, 'Z', 10)
led = new_obj("RecLed", bm, MATS)
for o in bpy.data.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True)
print("REC", OUT, os.path.getsize(OUT))
