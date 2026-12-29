"""Plancia di controllo del reattore (riga 350): sovrapposizione di dettagli lunga 7.2 m (asse X di Blender = asse lungo), fronte operatore verso -Y di Blender (+Z Godot).
Sei monitor a cornice con schermi emissivi, fila di manometri, fascia strumenti con pulsanti e spie, interruttori a levetta, targhette.
Origine al centro della plancia, a terra. blender --background --python tools/blender/console.py"""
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
SP = [("bezel", (0.03, 0.03, 0.035), 0.5, 0.5), ("steel", (0.5, 0.5, 0.52), 0.3, 0.9), ("black", (0.01, 0.01, 0.012), 0.6, 0.2), ("strip", (0.06, 0.07, 0.065), 0.5, 0.5),
      ("sg", (0, 0, 0), 0.4, 0.0, (0.1, 0.9, 0.35), 1.6), ("sr", (0, 0, 0), 0.4, 0.0, (1.0, 0.15, 0.1), 1.6), ("sw", (0, 0, 0), 0.4, 0.0, (0.7, 0.9, 1.0), 1.4),
      ("lg", (0, 0, 0), 0.5, 0.0, (0.2, 1.0, 0.3), 3.0), ("la", (0, 0, 0), 0.5, 0.0, (1.0, 0.6, 0.05), 3.0), ("lr", (0, 0, 0), 0.5, 0.0, (1.0, 0.1, 0.05), 3.0),
      ("btn_y", (0.7, 0.55, 0.05), 0.5, 0.2), ("btn_w", (0.75, 0.75, 0.72), 0.5, 0.1), ("dial", (0.8, 0.8, 0.75), 0.4, 0.0), ("label", (0.85, 0.82, 0.7), 0.9, 0.0)]
K = {s[0]: i for i, s in enumerate(SP)}
bm = bmesh.new()
def box(c, s, k):
    r = bmesh.ops.create_cube(bm, size=1.0)
    for v in r["verts"]: v.co = Vector((v.co.x*s[0]+c[0], v.co.y*s[1]+c[1], v.co.z*s[2]+c[2]))
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
def cyl(c, rad, ln, k, seg=14):
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=ln)
    rot = Matrix.Rotation(math.pi/2, 4, 'X')
    for v in r["verts"]: v.co = rot @ v.co + Vector(c)
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
rnd = random.Random(7)
scr = ["sg", "sr", "sw", "sg", "sr", "sw"]
for i in range(6):
    x = -3.0 + i * 1.2
    box((x, -0.325, 1.55), (0.96, 0.05, 0.6), "bezel")               # cornice
    box((x, -0.352, 1.55), (0.84, 0.01, 0.48), scr[i])                 # schermo
    for k in range(5):                                                  # righe di testo sul monitor
        box((x - 0.1, -0.358, 1.7 - k * 0.09), (0.5 - 0.06 * (k % 3), 0.004, 0.018), "black")
    cyl((x, -0.33, 1.2), 0.045, 0.04, "dial")                          # manometro sotto ogni monitor
    cyl((x, -0.352, 1.2), 0.028, 0.01, "black", 10)
    box((x + 0.35, -0.335, 1.2), (0.1, 0.02, 0.05), "label")
    for k in range(3):
        box((x - 0.35 + k * 0.07, -0.34, 1.2), (0.04, 0.03, 0.04), rnd.choice(["lg", "la", "lr", "lg"]))
# fascia strumenti con pulsanti e interruttori (salta i punti delle valvole e della leva)
box((0, -0.5, 1.16), (7.0, 0.2, 0.05), "strip")
skip = [-2.2, -0.7, 1.0]
n = 0
for i in range(46):
    x = -3.4 + i * 0.155
    if any(abs(x - s) < 0.4 for s in skip): continue
    r = i % 4
    if r == 0:
        cyl((x, -0.5, 1.2), 0.025, 0.04, "btn_y" if n % 2 == 0 else "btn_w", 10)
    elif r == 1:
        box((x, -0.5, 1.2), (0.035, 0.035, 0.03), rnd.choice(["lg", "la", "lr"]))
    elif r == 2:
        cyl((x, -0.5, 1.21), 0.008, 0.06, "steel", 6); box((x, -0.5, 1.245), (0.02, 0.02, 0.03), "steel")   # levetta
    else:
        cyl((x, -0.5, 1.2), 0.022, 0.035, "black", 10)
    n += 1
# targhette di zona
for i, x in enumerate((-3.0, -1.6, 0.2, 2.2)):
    box((x, -0.605, 1.135), (0.5, 0.01, 0.035), "label")
me = bpy.data.meshes.new("console"); bm.to_mesh(me); bm.free()
for s in SP: me.materials.append(mat(*s))
o = bpy.data.objects.new("console", me); bpy.context.scene.collection.objects.link(o)
for ob in bpy.data.objects: ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "console_reactor.glb"), export_format='GLB', export_apply=True)
print("CONSOLE ok")
