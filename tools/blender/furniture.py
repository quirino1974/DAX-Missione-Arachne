"""Libreria di arredi propri per sala giochi, bar e salotti (righe 352, 357, 359, 351): sgabello (3 varianti), banco bar con retrobanco, biliardo con 16 palle, divano a 3 posti,
divano a 2 posti e poltrona (2 rivestimenti), tavolino con posacenere, lampada da terra, carrello con televisore a tubo e videoregistratore.
Tutti con smussi, cuciture, bottoni, giunzioni e usura di colore; nessuna primitiva di gioco. Origine al centro della base. Fronte verso +Y di Blender (-Z in Godot ruotato dal glTF: vedi nota nel codice).
blender --background --python tools/blender/furniture.py"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix
random.seed(5)
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))

def mat(name, col, rough=0.7, metal=0.0, emit=None, strength=2.0):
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

M = {
 "wood": mat("wood_dark", (0.17, 0.08, 0.04), 0.55),
 "wood2": mat("wood_light", (0.35, 0.2, 0.1), 0.6),
 "steel": mat("steel", (0.6, 0.6, 0.62), 0.3, 1.0),
 "brass": mat("brass", (0.7, 0.5, 0.15), 0.3, 1.0),
 "black": mat("black", (0.03, 0.03, 0.035), 0.5),
 "red": mat("vinyl_red", (0.42, 0.04, 0.04), 0.45),
 "brown": mat("vinyl_brown", (0.22, 0.1, 0.05), 0.45),
 "ochre": mat("fabric_ochre", (0.42, 0.3, 0.1), 0.95),
 "green_c": mat("fabric_green", (0.16, 0.28, 0.12), 0.95),
 "cloth": mat("billiard_cloth", (0.04, 0.3, 0.14), 0.98),
 "leather": mat("leather", (0.12, 0.06, 0.03), 0.6),
 "glass": mat("glass_clear", (0.65, 0.75, 0.7), 0.1),
 "bot_g": mat("bottle_green", (0.05, 0.3, 0.1), 0.15),
 "bot_b": mat("bottle_brown", (0.25, 0.1, 0.03), 0.15),
 "bot_w": mat("bottle_clear", (0.75, 0.8, 0.8), 0.1),
 "label": mat("label_paper", (0.85, 0.8, 0.65), 0.8),
 "mirror": mat("mirror", (0.7, 0.75, 0.78), 0.05, 1.0),
 "white": mat("white", (0.8, 0.8, 0.78), 0.5),
 "screen": mat("crt_screen", (0.02, 0.03, 0.03), 0.1),
 "lamp": mat("lamp_shade", (0.1, 0.3, 0.12), 0.5, 0.0, (0.5, 0.9, 0.5), 0.8),
 "bulb": mat("bulb", (1, 0.9, 0.6), 0.3, 0.0, (1.0, 0.85, 0.5), 4.0),
 "chalk": mat("chalk_blue", (0.1, 0.3, 0.8), 0.9),
}
KEYS = list(M.keys())

class B:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
    def _mi(self, key):
        return KEYS.index(key)
    def box(self, c, s, key, bev=0.0, seg=2, rot=0.0):
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        cs, sn = math.cos(rot), math.sin(rot)
        for v in r["verts"]:
            x, y, z = v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]
            v.co = Vector((x * cs - y * sn + c[0], x * sn + y * cs + c[1], z + c[2]))
        faces = set(f for v in r["verts"] for f in v.link_faces)
        for f in faces:
            f.material_index = self._mi(key)
        if bev > 0:
            edges = set(e for f in faces for e in f.edges)
            bmesh.ops.bevel(self.bm, geom=list(edges), offset=bev, segments=seg, affect='EDGES')
    def cyl(self, c, r, h, key, axis='Z', seg=16, r2=None):
        m = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=seg, radius1=r, radius2=(r if r2 is None else r2), depth=h)
        rot = {'Z': Matrix.Identity(4), 'X': Matrix.Rotation(math.pi / 2, 4, 'Y'), 'Y': Matrix.Rotation(math.pi / 2, 4, 'X')}[axis]
        for v in m["verts"]:
            v.co = rot @ v.co + Vector(c)
        for f in set(f for v in m["verts"] for f in v.link_faces):
            f.material_index = self._mi(key)
    def sph(self, c, r, key, seg=14):
        m = bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=max(6, seg // 2), radius=r)
        for v in m["verts"]:
            v.co += Vector(c)
        for f in set(f for v in m["verts"] for f in v.link_faces):
            f.material_index = self._mi(key)
    def finish(self):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        for k in KEYS:
            me.materials.append(M[k])
        return o

def export(fn):
    for o in bpy.data.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, fn), export_format='GLB', export_apply=True)
    print("FURN", fn, os.path.getsize(os.path.join(BASE, fn)))
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
# ricrea i materiali dopo read_factory_settings
M = {
 "wood": mat("wood_dark", (0.17, 0.08, 0.04), 0.55), "wood2": mat("wood_light", (0.35, 0.2, 0.1), 0.6),
 "steel": mat("steel", (0.6, 0.6, 0.62), 0.3, 1.0), "brass": mat("brass", (0.7, 0.5, 0.15), 0.3, 1.0),
 "black": mat("black", (0.03, 0.03, 0.035), 0.5), "red": mat("vinyl_red", (0.42, 0.04, 0.04), 0.45),
 "brown": mat("vinyl_brown", (0.22, 0.1, 0.05), 0.45), "ochre": mat("fabric_ochre", (0.42, 0.3, 0.1), 0.95),
 "green_c": mat("fabric_green", (0.16, 0.28, 0.12), 0.95), "cloth": mat("billiard_cloth", (0.04, 0.3, 0.14), 0.98),
 "leather": mat("leather", (0.12, 0.06, 0.03), 0.6), "glass": mat("glass_clear", (0.65, 0.75, 0.7), 0.1),
 "bot_g": mat("bottle_green", (0.05, 0.3, 0.1), 0.15), "bot_b": mat("bottle_brown", (0.25, 0.1, 0.03), 0.15),
 "bot_w": mat("bottle_clear", (0.75, 0.8, 0.8), 0.1), "label": mat("label_paper", (0.85, 0.8, 0.65), 0.8),
 "mirror": mat("mirror", (0.7, 0.75, 0.78), 0.05, 1.0), "white": mat("white", (0.8, 0.8, 0.78), 0.5),
 "screen": mat("crt_screen", (0.02, 0.03, 0.03), 0.1), "lamp": mat("lamp_shade", (0.1, 0.3, 0.12), 0.5, 0.0, (0.5, 0.9, 0.5), 0.8),
 "bulb": mat("bulb", (1, 0.9, 0.6), 0.3, 0.0, (1.0, 0.85, 0.5), 4.0), "chalk": mat("chalk_blue", (0.1, 0.3, 0.8), 0.9),
}

# ---------------- sgabelli (3 varianti di sedile) ----------------
for vi, seatkey in enumerate(("red", "brown", "green_c")):
    b = B("Stool")
    b.cyl((0, 0, 0.62), 0.19, 0.07, seatkey, 'Z', 24, 0.2)               # sedile imbottito
    b.cyl((0, 0, 0.665), 0.17, 0.03, seatkey, 'Z', 24, 0.14)             # bombatura
    b.cyl((0, 0, 0.575), 0.2, 0.02, "steel", 'Z', 24)                     # bordo
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        b.cyl((math.cos(a) * 0.14, math.sin(a) * 0.14, 0.3), 0.012, 0.6, "steel", 'Z', 8, 0.016)
    b.cyl((0, 0, 0.22), 0.145, 0.014, "steel", 'Z', 24, 0.145)           # anello poggiapiedi
    b.cyl((0, 0, 0.01), 0.18, 0.02, "black", 'Z', 24)
    b.finish()
    export("stool_%d.glb" % vi)

# ---------------- banco bar con retrobanco ----------------
b = B("Bar")
L = 4.0
b.box((0, 0, 0.52), (L, 0.62, 1.04), "wood", 0.015)                      # corpo del banco
for k in range(int(L / 0.25)):                                           # doghe verticali sul fronte
    b.box((-L / 2 + 0.125 + k * 0.25, -0.318, 0.5), (0.012, 0.012, 0.9), "wood2")
b.box((0, 0, 1.075), (L + 0.1, 0.78, 0.05), "wood2", 0.012)              # piano consumato con sporgenza
b.box((0, -0.41, 1.08), (L + 0.1, 0.025, 0.05), "brass", 0.008)           # profilo ottone
b.cyl((0, -0.4, 0.2), 0.03, L - 0.1, "brass", 'X', 14)                    # poggiapiedi
for sx in (-L / 2 + 0.2, 0.0, L / 2 - 0.2):
    b.box((sx, -0.38, 0.2), (0.04, 0.04, 0.025), "brass")
# retrobanco: parete con mensole, specchio, bottiglie e bicchieri
b.box((0, 1.1, 1.1), (L, 0.1, 2.2), "wood", 0.01)
b.box((0, 1.04, 1.5), (L - 0.4, 0.02, 1.0), "mirror")
for z, zz in enumerate((1.0, 1.4, 1.8)):
    b.box((0, 0.95, zz), (L - 0.3, 0.28, 0.035), "wood2", 0.006)
cols = ["bot_g", "bot_b", "bot_w"]
x = -L / 2 + 0.3
for zi, zz in enumerate((1.02, 1.42, 1.82)):
    x = -L / 2 + 0.35
    while x < L / 2 - 0.3:
        k = random.choice(cols)
        h = random.uniform(0.22, 0.32)
        b.cyl((x, 0.93, zz + 0.02 + h / 2), 0.034, h * 0.65, k, 'Z', 10)
        b.cyl((x, 0.93, zz + 0.02 + h * 0.65 + h * 0.18), 0.014, h * 0.35, k, 'Z', 8)
        b.cyl((x, 0.8935, zz + 0.02 + h * 0.3), 0.0355, 0.07, "label", 'Z', 10)
        x += random.uniform(0.14, 0.22)
# bicchieri sul banco, macchina del caffe, registratore di cassa, spillatore
for k in range(6):
    b.cyl((-1.6 + k * 0.09, -0.05, 1.135), 0.028, 0.08, "glass", 'Z', 10, 0.034)
b.box((1.4, 0.1, 1.28), (0.5, 0.35, 0.36), "steel", 0.02)                 # macchina del caffe
b.box((1.4, -0.05, 1.12), (0.4, 0.1, 0.03), "black")
for sx in (-0.1, 0.1):
    b.cyl((1.4 + sx, -0.03, 1.22), 0.018, 0.1, "steel", 'Z', 8)
b.box((1.4, 0.1, 1.5), (0.4, 0.28, 0.02), "black")
b.box((-0.2, 0.1, 1.2), (0.38, 0.3, 0.2), "black", 0.02)                  # registratore di cassa
b.box((-0.2, 0.0, 1.35), (0.3, 0.12, 0.1), "screen")
b.box((-0.2, -0.06, 1.17), (0.32, 0.12, 0.02), "white")
b.cyl((0.6, 0.0, 1.2), 0.025, 0.25, "steel", 'Z', 10)                      # colonna dello spillatore
b.box((0.6, -0.03, 1.36), (0.03, 0.04, 0.09), "red", 0.005)
b.box((0.6, -0.02, 1.3), (0.12, 0.06, 0.05), "brass", 0.008)
# frigorifero a vetro sotto il retrobanco
b.box((-1.2, 0.75, 0.45), (0.8, 0.5, 0.9), "white", 0.015)
b.box((-1.2, 0.495, 0.5), (0.7, 0.02, 0.7), "glass")
# orologio a muro
b.cyl((1.4, 1.04, 2.0), 0.14, 0.04, "white", 'Y', 24)
b.cyl((1.4, 1.015, 2.0), 0.15, 0.03, "black", 'Y', 24)
b.box((1.4, 1.0, 2.04), (0.012, 0.01, 0.1), "black")
b.box((1.43, 1.0, 2.0), (0.09, 0.01, 0.012), "black")
b.finish()
export("bar.glb")

# ---------------- biliardo ----------------
b = B("Billiard")
W, D = 2.3, 1.3
b.box((0, 0, 0.8), (W, D, 0.14), "wood", 0.02)                           # telaio
b.box((0, 0, 0.88), (W - 0.28, D - 0.28, 0.03), "cloth")                  # panno
for sx in (-1, 1):
    b.box((sx * (W / 2 - 0.07), 0, 0.915), (0.14, D, 0.07), "wood2", 0.012)   # sponde lunghe
for sy in (-1, 1):
    b.box((0, sy * (D / 2 - 0.07), 0.915), (W - 0.28, 0.14, 0.07), "wood2", 0.012)
    b.box((0, sy * (D / 2 - 0.15), 0.9), (W - 0.45, 0.03, 0.04), "cloth", 0.008)     # gomma/cuscino
for sx in (-1, 1):
    b.box((sx * (W / 2 - 0.15), 0, 0.9), (0.03, D - 0.45, 0.04), "cloth", 0.008)
for px in (-1, 0, 1):
    for py in (-1, 1):
        if px == 0 or True:
            x = px * (W / 2 - 0.09) if px != 0 else 0.0
            y = py * (D / 2 - 0.09)
            b.cyl((x, y, 0.93), 0.065, 0.02, "black", 'Z', 14)
            b.cyl((x, y, 0.82), 0.05, 0.1, "leather", 'Z', 12, 0.03)              # borsa in cuoio
for sx in (-1, 1):
    for sy in (-1, 1):                                                   # gambe tornite
        gx, gy = sx * (W / 2 - 0.2), sy * (D / 2 - 0.2)
        b.box((gx, gy, 0.37), (0.16, 0.16, 0.7), "wood", 0.02)
        b.cyl((gx, gy, 0.55), 0.1, 0.1, "wood2", 'Z', 12, 0.075)
        b.cyl((gx, gy, 0.06), 0.1, 0.12, "wood2", 'Z', 12, 0.07)
b.box((0, 0, 0.5), (W - 0.6, 0.1, 0.12), "wood", 0.01)                   # traversa
# palle: 15 colorate + bianca
palette = [(0.9, 0.85, 0.1), (0.1, 0.2, 0.7), (0.8, 0.1, 0.1), (0.4, 0.1, 0.5), (0.9, 0.4, 0.05), (0.1, 0.5, 0.2), (0.45, 0.1, 0.1), (0.02, 0.02, 0.02)]
for i in range(16):
    key = "bb%d" % i
    col = (0.9, 0.9, 0.88) if i == 15 else palette[i % 8]
    M[key] = mat("ball_%d" % i, col, 0.12)
    KEYS = list(M.keys())
cnt = 0
for row in range(5):
    for k in range(row + 1):
        x = 0.45 + row * 0.058
        y = (k - row / 2.0) * 0.0585
        B_idx = cnt
        cnt += 1
        r = bmesh.ops.create_uvsphere(b.bm, u_segments=14, v_segments=8, radius=0.0286)
        for v in r["verts"]:
            v.co += Vector((x, y, 0.9 + 0.0286))
        for f in set(f for v in r["verts"] for f in v.link_faces):
            f.material_index = list(M.keys()).index("bb%d" % (B_idx % 15))
r = bmesh.ops.create_uvsphere(b.bm, u_segments=14, v_segments=8, radius=0.0286)
for v in r["verts"]:
    v.co += Vector((-0.5, 0.0, 0.9286))
for f in set(f for v in r["verts"] for f in v.link_faces):
    f.material_index = list(M.keys()).index("bb15")
# gesso sul bordo e triangolo
b.box((-0.9, -D / 2 + 0.02, 0.97), (0.04, 0.04, 0.03), "chalk", 0.006)
KEYS = list(M.keys())
me = bpy.data.meshes.new("Billiard")
b.bm.to_mesh(me)
b.bm.free()
o = bpy.data.objects.new("Billiard", me)
bpy.context.scene.collection.objects.link(o)
for k in KEYS:
    me.materials.append(M[k])
export("billiard.glb")

# ---------------- divani e poltrone ----------------
def seat(name, width, key, arms=True):
    b = B(name)
    KEYS_local = list(M.keys())
    b.box((0, 0, 0.17), (width, 0.85, 0.2), "wood", 0.02)                  # telaio basso
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.cyl((sx * (width / 2 - 0.06), sy * 0.35, 0.05), 0.03, 0.1, "wood2", 'Z', 8, 0.02)
    n = max(1, int(round(width / 0.72)))
    cw = (width - (0.3 if arms else 0.0)) / n
    x0 = -(width - (0.3 if arms else 0.0)) / 2 + cw / 2
    for i in range(n):
        cx = x0 + i * cw
        b.box((cx, 0.04, 0.34), (cw - 0.015, 0.68, 0.16), key, 0.05, 3)    # cuscino del sedile
        b.box((cx, -0.4, 0.62), (cw - 0.015, 0.2, 0.52), key, 0.07, 3)     # schienale
        for bx in (-0.09, 0.09):
            b.cyl((cx + bx, -0.298, 0.64 + (0.0 if bx < 0 else 0.0)), 0.012, 0.012, "black", 'Y', 8)   # bottoni
    if arms:
        for sx in (-1, 1):
            b.box((sx * (width / 2 - 0.075), 0.0, 0.42), (0.15, 0.85, 0.5), key, 0.06, 3)   # braccioli
            b.cyl((sx * (width / 2 - 0.075), 0.0, 0.67), 0.075, 0.85, key, 'Y', 14)          # rotolo
    b.box((0, -0.45, 0.55), (width - 0.02, 0.06, 0.7), key, 0.04, 2)       # dorso
    return b

for nm, wd, nmfile in (("Sofa3", 2.1, "sofa3"), ("Sofa2", 1.55, "sofa2"), ("Armchair", 0.95, "armchair")):
    for vi, key in enumerate(("brown", "ochre")):
        s = seat(nm, wd, key)
        s.finish()
        export("%s_%d.glb" % (nmfile, vi))

# ---------------- tavolino, lampada da terra, TV con videoregistratore ----------------
b = B("CoffeeTable")
b.box((0, 0, 0.4), (1.0, 0.55, 0.04), "wood2", 0.01)
b.box((0, 0, 0.42), (0.8, 0.4, 0.015), "glass")
for sx in (-1, 1):
    for sy in (-1, 1):
        b.cyl((sx * 0.44, sy * 0.22, 0.19), 0.025, 0.38, "wood", 'Z', 8, 0.018)
b.cyl((0.25, 0.05, 0.44), 0.07, 0.025, "glass", 'Z', 14)                  # posacenere
b.box((-0.2, 0.05, 0.425), (0.28, 0.2, 0.012), "white", 0.002, 1, 0.2)   # rivista
b.box((-0.18, 0.04, 0.438), (0.26, 0.19, 0.012), "red", 0.002, 1, -0.1)
b.cyl((-0.35, -0.12, 0.465), 0.04, 0.08, "white", 'Z', 12, 0.035)         # tazza
b.finish()
export("coffee_table.glb")

b = B("FloorLamp")
b.cyl((0, 0, 0.02), 0.16, 0.04, "black", 'Z', 20)
b.cyl((0, 0, 0.85), 0.012, 1.7, "brass", 'Z', 8)
b.cyl((0, 0, 1.62), 0.17, 0.26, "lamp", 'Z', 20, 0.11)
b.sph((0, 0, 1.6), 0.04, "bulb", 10)
b.finish()
export("floor_lamp.glb")

b = B("TVCart")
b.box((0, 0, 0.5), (0.8, 0.5, 0.03), "black", 0.006)                      # ripiano
b.box((0, 0, 0.9), (0.78, 0.5, 0.03), "black", 0.006)
for sx in (-1, 1):
    for sy in (-1, 1):
        b.cyl((sx * 0.38, sy * 0.22, 0.45), 0.014, 0.9, "steel", 'Z', 8)
        b.cyl((sx * 0.38, sy * 0.22, 0.03), 0.03, 0.04, "black", 'Z', 10)
b.box((0, 0, 1.15), (0.66, 0.5, 0.5), "black", 0.03)                      # televisore a tubo
b.box((-0.03, 0.2, 1.15), (0.5, 0.06, 0.38), "screen", 0.02)               # schermo bombato
b.box((0.27, 0.22, 1.0), (0.05, 0.03, 0.14), "steel")
b.box((0.0, 0.0, 0.64), (0.55, 0.38, 0.1), "black", 0.012)                # videoregistratore
b.box((-0.1, 0.19, 0.655), (0.26, 0.012, 0.035), "steel")
b.box((0.12, 0.19, 0.655), (0.06, 0.012, 0.03), "red")
b.finish()
export("tv_cart.glb")
