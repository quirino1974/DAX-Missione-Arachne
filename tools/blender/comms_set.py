"""Arredo della sala controllo / radio (ordine del titolare 24/12): modulo di console, monitor CRT, monitor a parete, sedia girevole, tastiera, telefono a disco,
cuffie, tazza, fogli, fascio di cavi, cornice da parete e cornice della finestra. Fronte = -Y di Blender (+Z Godot). Origine: appoggio a terra (o sul piano per gli oggetti da scrivania).
blender --background --python tools/blender/comms_set.py"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
def mat(n, c, r=0.6, m=0.0, em=None, es=0.0, alpha=None):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if em:
        b.inputs["Emission Color"].default_value = (*em, 1); b.inputs["Emission Strength"].default_value = es
    return x
SP = [("olive", (0.17, 0.2, 0.12), 0.55, 0.3), ("olive_worn", (0.3, 0.3, 0.2), 0.75, 0.2), ("top", (0.045, 0.05, 0.05), 0.35, 0.0), ("dark", (0.02, 0.022, 0.025), 0.6, 0.3),
      ("steel", (0.5, 0.5, 0.52), 0.3, 0.9), ("beige", (0.6, 0.57, 0.47), 0.55, 0.0), ("beige_dk", (0.42, 0.4, 0.33), 0.6, 0.0), ("glass", (0.01, 0.015, 0.012), 0.08, 0.0),
      ("key", (0.7, 0.68, 0.6), 0.5, 0.0), ("keydk", (0.15, 0.15, 0.15), 0.5, 0.0), ("red", (0.5, 0.06, 0.04), 0.5, 0.0), ("yellow", (0.75, 0.6, 0.06), 0.5, 0.0),
      ("white", (0.82, 0.82, 0.78), 0.5, 0.0), ("paper", (0.78, 0.75, 0.62), 0.9, 0.0), ("vinyl", (0.02, 0.018, 0.016), 0.45, 0.0), ("vinyl_w", (0.045, 0.038, 0.03), 0.7, 0.0),
      ("coffee", (0.05, 0.025, 0.01), 0.2, 0.0), ("wood", (0.22, 0.12, 0.06), 0.6, 0.0), ("cable_b", (0.02, 0.02, 0.02), 0.5, 0.0), ("cable_r", (0.4, 0.05, 0.03), 0.5, 0.0),
      ("cable_y", (0.55, 0.45, 0.05), 0.5, 0.0), ("cable_g", (0.05, 0.25, 0.08), 0.5, 0.0), ("lg", (0, 0, 0), 0.5, 0.0, (0.2, 1.0, 0.3), 3.0), ("lr", (0, 0, 0), 0.5, 0.0, (1.0, 0.1, 0.05), 3.0),
      ("la", (0, 0, 0), 0.5, 0.0, (1.0, 0.6, 0.05), 3.0), ("label", (0.85, 0.82, 0.7), 0.9, 0.0)]
K = {s[0]: i for i, s in enumerate(SP)}
class M:
    def __init__(s): s.bm = bmesh.new()
    def box(s, c, sz, k, bev=0.0, rot=0.0, rx=0.0):
        before = set(s.bm.faces)
        r = bmesh.ops.create_cube(s.bm, size=1.0)
        for v in r["verts"]: v.co = Vector((v.co.x*sz[0], v.co.y*sz[1], v.co.z*sz[2]))
        if bev > 0:
            es = list(set(e for v in r["verts"] for e in v.link_edges))
            bmesh.ops.bevel(s.bm, geom=es, offset=min(bev, min(sz)*0.45), segments=2, affect='EDGES')
        nf = [f for f in s.bm.faces if f not in before]
        vs = set(v for f in nf for v in f.verts)
        rm = Matrix.Rotation(rot, 4, 'Z') @ Matrix.Rotation(rx, 4, 'X')
        for v in vs: v.co = rm @ v.co + Vector(c)
        for f in nf: f.material_index = K[k]
    def cyl(s, c, rad, ln, k, axis="Z", seg=16, rad2=None):
        r = bmesh.ops.create_cone(s.bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad if rad2 is None else rad2, depth=ln)
        rm = {"Z": Matrix.Identity(4), "X": Matrix.Rotation(math.pi/2, 4, 'Y'), "Y": Matrix.Rotation(math.pi/2, 4, 'X')}[axis]
        for v in r["verts"]: v.co = rm @ v.co + Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
    def tube(s, pts, rad, k, seg=6):
        for a, b in zip(pts[:-1], pts[1:]):
            a = Vector(a); b = Vector(b); d = b - a; L = d.length
            if L < 1e-5: continue
            r = bmesh.ops.create_cone(s.bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=L)
            q = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
            for v in r["verts"]: v.co = q @ v.co + (a + b) / 2
            for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
    def out(s, name):
        me = bpy.data.meshes.new(name); s.bm.to_mesh(me); s.bm.free()
        for sp in SP: me.materials.append(mat(*sp))
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
        for ob in bpy.data.objects: ob.select_set(ob is o)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True, use_selection=True)
        bpy.data.objects.remove(o); print("OK", name)
rnd = random.Random(11)

# ---- modulo di console 0.84 x 0.66 x 0.8, fronte -Y
m = M()
m.box((0, 0.0, 0.025), (0.80, 0.60, 0.05), "dark")                       # zoccolo
m.box((0, 0.0, 0.40), (0.80, 0.60, 0.70), "olive")                        # cassa
m.box((0, -0.302, 0.40), (0.74, 0.012, 0.60), "olive_worn")               # pannello frontale usurato
for k, zc in enumerate((0.58, 0.30)):                                   # due cassetti con maniglia e targhetta
    m.box((0, -0.312, zc), (0.66, 0.012, 0.22), "olive")
    m.box((0, -0.322, zc + 0.05), (0.2, 0.014, 0.025), "steel")
    m.box((0.22, -0.32, zc - 0.05), (0.1, 0.006, 0.03), "label")
for i in range(8):                                                     # feritoie di raffreddamento sulla fiancata
    m.box((0.403, 0.0, 0.15 + i * 0.07), (0.006, 0.34, 0.02), "dark")
    m.box((-0.403, 0.0, 0.15 + i * 0.07), (0.006, 0.34, 0.02), "dark")
m.box((0, 0.0, 0.79), (0.86, 0.70, 0.04), "top")                         # piano in laminato scuro
m.box((0, -0.35, 0.79), (0.86, 0.022, 0.045), "steel")                    # bordo in alluminio
for sx in (-1, 1): m.box((sx*0.43, 0.0, 0.79), (0.012, 0.70, 0.045), "steel")
m.box((0, 0.285, 0.83), (0.80, 0.09, 0.05), "olive")                      # fascia posteriore alzata con strumenti
m.box((0, 0.2395, 0.838), (0.76, 0.002, 0.036), "dark")
for i in range(9):
    x = -0.34 + i * 0.085
    r = i % 3
    if r == 0: m.cyl((x, 0.238, 0.838), 0.014, 0.012, rnd.choice(["red", "yellow", "keydk"]), "Y", 10)
    elif r == 1: m.box((x, 0.238, 0.838), (0.02, 0.012, 0.02), rnd.choice(["lg", "la", "lr", "lg"]))
    else:
        m.cyl((x, 0.236, 0.838), 0.004, 0.03, "steel", "Y", 6); m.cyl((x, 0.22, 0.838), 0.008, 0.01, "steel", "Y", 6)
m.box((0, 0.335, 0.70), (0.30, 0.03, 0.09), "dark")                       # passacavi posteriore
m.cyl((-0.26, 0.345, 0.45), 0.03, 0.06, "dark", "Y", 10)
m.out("ctl_desk_seg")

# ---- monitor CRT
m = M()
m.box((0, 0.0, 0.02), (0.30, 0.30, 0.04), "dark", )                      # piastra
m.cyl((0, 0.0, 0.05), 0.09, 0.03, "dark", "Z", 14)
m.box((0, -0.12, 0.24), (0.52, 0.17, 0.40), "beige")                      # fronte
m.box((0, 0.03, 0.235), (0.46, 0.14, 0.36), "beige_dk")
m.box((0, 0.19, 0.23), (0.32, 0.18, 0.26), "beige_dk")
m.box((0, 0.26, 0.23), (0.22, 0.06, 0.18), "dark")                        # fondo tubo
m.box((0, -0.2, 0.22), (0.40, 0.012, 0.30), "glass")                      # vetro (lo schermo animato e' aggiunto dal gioco)
for sd in (-1, 1):
    m.box((sd*0.215, -0.2, 0.22), (0.07, 0.012, 0.32), "beige")
m.box((0, -0.2, 0.395), (0.40, 0.012, 0.03), "beige"); m.box((0, -0.2, 0.055), (0.40, 0.012, 0.03), "beige")
for i in range(9): m.box((0, 0.0 + 0.0, 0.443), (0.30, 0.012, 0.008), "dark", rot=0) if False else m.box((0, -0.05 + i * 0.03, 0.442), (0.34, 0.012, 0.006), "dark")
m.cyl((0.225, -0.205, 0.30), 0.014, 0.014, "keydk", "Y", 10); m.cyl((0.225, -0.205, 0.26), 0.014, 0.014, "keydk", "Y", 10)
m.box((0.225, -0.205, 0.12), (0.02, 0.008, 0.02), "lg")
m.box((-0.2, -0.205, 0.06), (0.09, 0.006, 0.02), "label")
m.tube([(0, 0.3, 0.2), (0, 0.42, 0.12), (0.05, 0.5, 0.01)], 0.01, "cable_b", 6)
m.out("crt_monitor")

# ---- monitor grande a parete 1.72 x 0.16 x 1.2 (schermo 1.54 x 1.02 aggiunto dal gioco), fronte -Y
m = M()
m.box((0, 0.0, 0.0), (1.72, 0.16, 1.2), "dark")
m.box((0, -0.0825, 0.55), (1.72, 0.005, 0.1), "beige_dk"); m.box((0, -0.0825, -0.55), (1.72, 0.005, 0.1), "beige_dk")
for sd in (-1, 1): m.box((sd*0.81, -0.0825, 0.0), (0.1, 0.005, 1.2), "beige_dk")
m.box((0, -0.0775, 0.0), (1.55, 0.005, 1.03), "glass")
m.box((0.5, -0.086, -0.56), (0.5, 0.004, 0.04), "label")
for i in range(12): m.box((-0.78 + i * 0.03, -0.087, -0.565), (0.012, 0.004, 0.05), "dark")           # griglia altoparlante
for i, k in enumerate(("lg", "la", "lr")): m.box((0.72 - i * 0.05, -0.087, -0.56), (0.025, 0.004, 0.025), k)
m.cyl((0.65, -0.088, 0.565), 0.018, 0.008, "keydk", "Y", 10); m.cyl((0.72, -0.088, 0.565), 0.018, 0.008, "keydk", "Y", 10)
for i in range(14): m.box((-0.65 + i * 0.1, 0.0, 0.602), (0.06, 0.1, 0.006), "dark")                  # feritoie
m.box((0, 0.0, -0.66), (1.5, 0.12, 0.04), "steel")                         # staffa a mensola
for sd in (-1, 1): m.box((sd*0.7, 0.03, -0.62), (0.04, 0.2, 0.06), "steel")
m.tube([(0.5, 0.08, 0.6), (0.5, 0.1, 0.8), (0.4, 0.1, 1.0)], 0.012, "cable_b", 6)
m.tube([(0.55, 0.08, 0.6), (0.57, 0.1, 0.78), (0.5, 0.1, 1.0)], 0.01, "cable_r", 6)
m.out("wall_monitor")

# ---- sedia girevole d'ufficio, fronte -Y, origine a terra
m = M()
for k in range(5):
    a = k * 2 * math.pi / 5
    dx, dy = math.cos(a), math.sin(a)
    m.tube([(0, 0, 0.09), (dx * 0.27, dy * 0.27, 0.07)], 0.018, "dark", 6)
    m.cyl((dx * 0.29, dy * 0.29, 0.035), 0.028, 0.05, "keydk", "Z", 8)
    m.cyl((dx * 0.29, dy * 0.29, 0.012), 0.018, 0.012, "steel", "Z", 8)
m.cyl((0, 0, 0.28), 0.035, 0.38, "steel", "Z", 10); m.cyl((0, 0, 0.22), 0.05, 0.28, "dark", "Z", 10)
m.box((0, 0.0, 0.48), (0.30, 0.30, 0.04), "dark")
m.box((0, -0.01, 0.53), (0.50, 0.48, 0.08), "vinyl_w")                      # seduta imbottita
m.box((0, -0.01, 0.575), (0.46, 0.44, 0.015), "vinyl")
m.box((0, 0.255, 0.73), (0.46, 0.07, 0.38), "vinyl_w", rx=-0.12)               # schienale
m.box((0, 0.225, 0.74), (0.40, 0.02, 0.30), "vinyl", rx=-0.12)
m.box((0, 0.2, 0.52), (0.07, 0.14, 0.1), "dark")
for sd in (-1, 1):
    m.tube([(sd*0.255, 0.1, 0.5), (sd*0.265, 0.1, 0.68)], 0.014, "dark", 6)
    m.box((sd*0.265, 0.0, 0.69), (0.06, 0.28, 0.03), "vinyl_w")
m.out("swivel_chair")

# ---- tastiera 0.45 x 0.17 con tasti uno a uno
m = M()
m.box((0, 0.0, 0.012), (0.46, 0.18, 0.024), "beige_dk", rx=0.0)
for r in range(4):
    n = 14 if r != 3 else 1
    for i in range(n):
        if r == 3: m.box((0, -0.06, 0.03), (0.22, 0.03, 0.012), "key"); continue
        x = -0.2 + i * (0.4 / 13.0) + (0.01 if r % 2 else 0)
        m.box((x, 0.03 - r * 0.033 + (0.0), 0.027), (0.024, 0.026, 0.013), "keydk" if i in (0, 13) else "key")
m.tube([(0, 0.09, 0.015), (0.0, 0.2, 0.0), (0.1, 0.3, 0.0)], 0.005, "cable_b", 5)
m.out("kit_keyboard")

# ---- telefono a disco
m = M()
m.box((0, 0.0, 0.03), (0.24, 0.26, 0.06), "red", bev=0.02)
m.box((0, 0.02, 0.07), (0.2, 0.2, 0.03), "red")
m.cyl((0, 0.03, 0.09), 0.075, 0.012, "steel", "Z", 20)
for i in range(10):
    a = math.radians(40 + i * 28)
    m.cyl((math.cos(a) * 0.055, 0.03 + math.sin(a) * 0.055, 0.098), 0.011, 0.006, "dark", "Z", 8)
m.cyl((0, 0.03, 0.1), 0.02, 0.006, "white", "Z", 10)
m.box((0, -0.065, 0.11), (0.24, 0.05, 0.035), "red", bev=0.01)             # cornetta
for sd in (-1, 1): m.cyl((sd*0.105, -0.065, 0.12), 0.034, 0.05, "red", "Z", 12)
m.tube([(0.12, 0.1, 0.03), (0.2, 0.18, 0.015), (0.35, 0.15, 0.0)], 0.006, "cable_b", 5)
m.out("kit_phone")

# ---- cuffie con microfono
m = M()
for i in range(12):
    a = math.radians(i * 15); b = math.radians((i + 1) * 15)
    m.tube([(math.cos(a) * 0.09, 0.0, 0.01 + math.sin(a) * 0.1), (math.cos(b) * 0.09, 0.0, 0.01 + math.sin(b) * 0.1)], 0.008, "dark", 6)
for sd in (-1, 1): m.cyl((sd*0.095, 0.0, 0.03), 0.04, 0.035, "dark", "X", 12)
m.tube([(-0.095, 0.0, 0.03), (-0.12, -0.08, 0.04), (-0.08, -0.15, 0.03)], 0.004, "steel", 5)
m.cyl((-0.08, -0.155, 0.03), 0.013, 0.025, "dark", "Y", 8)
m.out("kit_headset")

# ---- tazza smaltata con caffe'
m = M()
m.cyl((0, 0, 0.045), 0.04, 0.09, "white", "Z", 16)
m.cyl((0, 0, 0.088), 0.034, 0.004, "coffee", "Z", 16)
m.tube([(0.04, 0, 0.075), (0.065, 0, 0.07), (0.068, 0, 0.04), (0.04, 0, 0.02)], 0.006, "white", 6)
m.cyl((0, 0, 0.002), 0.025, 0.004, "dark", "Z", 12)
m.out("kit_mug")

# ---- fogli, cartellina e matita
m = M()
for i in range(4): m.box((0.0 + i * 0.004, 0.0, 0.003 + i * 0.004), (0.21, 0.29, 0.003), "paper", rot=math.radians(rnd.uniform(-9, 9)))
m.box((0.12, 0.02, 0.012), (0.24, 0.32, 0.01), "yellow", rot=math.radians(-6))
m.cyl((0.02, -0.05, 0.03), 0.004, 0.17, "wood", "X", 6)
m.box((-0.2, 0.05, 0.004), (0.20, 0.28, 0.004), "paper", rot=math.radians(14))
m.out("kit_papers")

# ---- fascio di cavi a vista lungo 3.0 m con cedimento, lungo X
m = M()
cols = ["cable_b", "cable_r", "cable_y", "cable_g", "cable_b", "cable_b"]
for j, col in enumerate(cols):
    pts = []
    for i in range(0, 21):
        t = i / 20.0
        pts.append((-1.5 + 3.0 * t, 0.012 * math.sin(j * 2.1 + t * 6) + 0.02 * (j % 3), -0.12 * math.sin(math.pi * t) + 0.014 * (j // 3) + 0.007 * math.sin(t * 9 + j)))
    m.tube(pts, 0.011 if col != "cable_b" else 0.014, col, 6)
for t in (0.2, 0.5, 0.8):                                                  # fascette
    x = -1.5 + 3.0 * t
    m.box((x, 0.02, -0.12 * math.sin(math.pi * t) + 0.01), (0.02, 0.07, 0.07), "steel")
m.out("cable_bundle")

# ---- cornice da parete 1 x 1 (apertura 0.92) con listello e vetro sporco
m = M()
m.box((0, 0, 0.485), (1.0, 0.04, 0.03), "wood"); m.box((0, 0, -0.485), (1.0, 0.04, 0.03), "wood")
m.box((0.485, 0, 0), (0.03, 0.04, 1.0), "wood"); m.box((-0.485, 0, 0), (0.03, 0.04, 1.0), "wood")
m.box((0, 0.015, 0.0), (0.96, 0.01, 0.96), "dark")
for sx in (-1, 1): m.cyl((sx*0.46, -0.022, 0.46), 0.008, 0.01, "steel", "Y", 6)
m.out("wall_frame")

# ---- finestra di osservazione: telaio in acciaio con montante, davanzale e tapparella a meta'
m = M()
m.box((0, 0, 0.72), (2.16, 0.12, 0.08), "steel"); m.box((0, 0, -0.72), (2.16, 0.12, 0.08), "steel")
for sd in (-1, 1): m.box((sd*1.04, 0, 0.0), (0.08, 0.12, 1.5), "steel")
m.box((0, 0, 0.0), (0.04, 0.04, 1.4), "steel")
m.box((0, -0.05, -0.78), (2.3, 0.14, 0.04), "olive_worn")
for k in range(6): m.box((0, -0.04, 0.68 - k * 0.07), (1.96, 0.03, 0.04), "beige", rx=0.25)
m.box((0, -0.04, 0.72 - 0.34), (1.96, 0.02, 0.02), "dark")
m.out("window_frame")
