"""Voci 49/50 (dev CQ): targhe e unita' criogenica, modelli nostri, nessuna immagine esterna.
  cq_plaque_wells.glb  targa in ottone con l'incipit di The War of the Worlds (1898, pubblico dominio; testo verificato in CREDITS.txt)
  cq_plaque_rur.glb    targa smaltata con il solo titolo R.U.R. (Capek, 1920)
  cq_cryo.glb          unita' di conservazione a freddo a parete con oblo' brinato e targa (sigla inventata LV-09)
Le scritte sono geometria (font LiberationSans-Bold gia' nel gioco). Fronte verso -Y Blender (= +Z Godot); origine sul retro (targhe: centro; unita': piede).
Uso: blender -b --python tools/blender/cq_set.py
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "models", "props")
FONT = os.path.join(ROOT, "assets", "fonts", "LiberationSans-Bold.ttf")

MATS = {  # nome: (colore sRGB, metallo, rugosita', emissione)
    "brass": ((0.50, 0.38, 0.17), 0.2, 0.7, 0.0),
    "ink": ((0.07, 0.05, 0.03), 0.0, 0.8, 0.0),
    "enamel": ((0.62, 0.59, 0.50), 0.0, 0.7, 0.0),
    "red": ((0.55, 0.07, 0.05), 0.0, 0.5, 0.0),
    "steel": ((0.45, 0.47, 0.48), 0.7, 0.4, 0.0),
    "dark": ((0.10, 0.11, 0.12), 0.4, 0.55, 0.0),
    "shell": ((0.62, 0.66, 0.66), 0.25, 0.45, 0.0),
    "frost": ((0.55, 0.78, 0.86), 0.0, 0.15, 0.55),
    "ice": ((0.86, 0.95, 0.98), 0.0, 0.6, 0.25),
    "led": ((0.15, 0.95, 0.35), 0.0, 0.4, 2.0),
    "yellow": ((0.85, 0.66, 0.06), 0.0, 0.55, 0.0),
}

def mat(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    col, met, rough, em = MATS[name]
    lin = tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in col)
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin, 1.0)
    b.inputs["Metallic"].default_value = met
    b.inputs["Roughness"].default_value = rough
    if em > 0.0:
        b.inputs["Emission Color"].default_value = (*lin, 1.0)
        b.inputs["Emission Strength"].default_value = em
    return m

def link(o):
    bpy.context.scene.collection.objects.link(o)
    return o

def obj_from_bm(bm, m, name="p"):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat(m))
    return link(bpy.data.objects.new(name, me))

def box(x, y, z, sx, sy, sz, m, bev=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * sx + x, v.co.y * sy + y, v.co.z * sz + z))
    if bev > 0.0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev, segments=2, affect='EDGES', profile=0.5)
    return obj_from_bm(bm, m)

def cyl(p0, p1, r, m, seg=12):
    a, b = Vector(p0), Vector(p1)
    d = b - a
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=d.length)
    rot = d.to_track_quat('Z', 'Y').to_matrix()
    for v in bm.verts:
        v.co = rot @ v.co + (a + b) / 2.0
    return obj_from_bm(bm, m)

def text(s, x, y, z, h, m, maxw=None, align='CENTER'):
    """testo sul piano XZ rivolto a -Y; (x,z) = centro (o inizio), h = corpo"""
    cu = bpy.data.curves.new("t", 'FONT')
    cu.body = s
    cu.font = bpy.data.fonts.load(FONT, check_existing=True)
    cu.size = h
    cu.align_x = align
    cu.align_y = 'CENTER'
    cu.resolution_u = 3
    cu.space_line = 1.12
    o = link(bpy.data.objects.new("t", cu))
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    bpy.data.objects.remove(o)
    w = max(v.co.x for v in me.vertices) - min(v.co.x for v in me.vertices)
    k = 1.0 if maxw is None or w <= maxw else maxw / w
    for v in me.vertices:
        v.co = Vector((v.co.x * k + x, y, v.co.y * k + z))
    me.materials.clear()
    me.materials.append(mat(m))
    return link(bpy.data.objects.new("t", me))

def screws(w, h, y, m="steel", inset=0.035):
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, cz = sx * (w / 2 - inset), sz * (h / 2 - inset)
            cyl((cx, y, cz), (cx, y - 0.008, cz), 0.014, m, 10)

def export(name):
    objs = [o for o in bpy.context.scene.collection.objects]
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    o.data.name = name
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_apply=True)
    print("CQ", name, "tri", sum(len(p.vertices) - 2 for p in o.data.polygons), os.path.getsize(path))

def clean():
    bpy.ops.wm.read_factory_settings(use_empty=True)

# ---------------------------------------------------------------- targa Wells
clean()
W, H = 2.3, 0.82
box(0, -0.012, 0, W, 0.024, H, "dark", 0.006)
box(0, -0.028, 0, W - 0.07, 0.012, H - 0.07, "brass", 0.004)
screws(W - 0.07, H - 0.07, -0.034)
text("\u201cNo one would have believed in the last years\n"
     "of the nineteenth century that this world was\n"
     "being watched keenly and closely by intelligences\n"
     "greater than man\u2019s...\u201d", 0, -0.0355, 0.09, 0.108, "ink", W - 0.14)
box(0, -0.0345, -0.215, 0.9, 0.002, 0.006, "ink")
text("H. G. WELLS  -  THE WAR OF THE WORLDS, 1898", 0, -0.0355, -0.29, 0.062, "ink", W - 0.22)
export("cq_plaque_wells")

# ---------------------------------------------------------------- targa R.U.R.
clean()
W, H = 1.25, 0.4
box(0, -0.008, 0, W, 0.016, H, "red", 0.005)
box(0, -0.019, 0, W - 0.05, 0.006, H - 0.05, "enamel", 0.002)
screws(W - 0.05, H - 0.05, -0.022, inset=0.03)
text("R.U.R.", 0, -0.0235, 0.055, 0.17, "red", W - 0.2)
text("ROSSUM\u2019S UNIVERSAL ROBOTS", 0, -0.0235, -0.085, 0.062, "ink", W - 0.14)
text("KAREL \u010cAPEK, 1920", 0, -0.0235, -0.15, 0.038, "ink", W - 0.14)
export("cq_plaque_rur")

# ---------------------------------------------------------------- unita' criogenica a parete (0,92 x 0,62 x 2,05 m)
clean()
box(0, -0.31, 0.09, 0.92, 0.62, 0.18, "dark", 0.012)                    # zoccolo
box(0, -0.29, 1.06, 0.86, 0.58, 1.76, "shell", 0.06)                    # cassa
box(0, -0.31, 2.0, 0.90, 0.62, 0.12, "dark", 0.02)                      # cappello
# oblo' alto e stretto con cornice, vetro freddo e brina
box(0, -0.588, 1.37, 0.46, 0.03, 0.80, "steel", 0.012)
box(0, -0.604, 1.37, 0.36, 0.012, 0.70, "frost", 0.004)
for i, (dx, dz, sx, sz) in enumerate(((-0.14, -0.30, 0.08, 0.07), (-0.10, -0.33, 0.14, 0.035), (0.13, -0.31, 0.09, 0.05),
                                       (0.15, 0.30, 0.05, 0.09), (-0.15, 0.32, 0.05, 0.05), (0.02, -0.335, 0.12, 0.025))):
    box(dx, -0.611 - 0.0004 * i, 1.37 + dz, sx, 0.004, sz, "ice", 0.0015)
for dx in (-0.205, 0.205):                                              # viti dell'oblo'
    for dz in (-0.37, -0.12, 0.12, 0.37):
        cyl((dx, -0.600, 1.37 + dz), (dx, -0.612, 1.37 + dz), 0.012, "dark", 8)
cyl((0.30, -0.63, 1.05), (0.30, -0.63, 1.70), 0.018, "steel")           # maniglia
for dz in (1.08, 1.67):
    cyl((0.30, -0.58, dz), (0.30, -0.63, dz), 0.013, "steel", 8)
# targa sopra l'oblo'
box(0, -0.590, 1.855, 0.66, 0.012, 0.15, "yellow", 0.004)
text("CRYO UNIT LV-09", 0, -0.5975, 1.858, 0.075, "ink", 0.60)
# targa bassa
box(0, -0.587, 0.66, 0.66, 0.012, 0.34, "enamel", 0.004)
text("STASIS HOLD", 0, -0.5945, 0.775, 0.072, "red", 0.60)
text("SPECIMEN 9-C  -  -80 \u00b0C\nDO NOT THAW\nOPENING NEEDS TWO SIGNATURES", 0, -0.5945, 0.62, 0.042, "ink", 0.60)
# quadro inferiore: spie e manometro
box(0, -0.587, 0.33, 0.66, 0.016, 0.20, "dark", 0.004)
for i in range(3):
    cyl((-0.24 + 0.07 * i, -0.595, 0.37), (-0.24 + 0.07 * i, -0.606, 0.37), 0.015, "led" if i == 0 else "steel", 10)
text("SEAL   POWER   ALARM", -0.17, -0.5965, 0.30, 0.024, "enamel", 0.28)
cyl((0.19, -0.595, 0.33), (0.19, -0.612, 0.33), 0.072, "steel", 20)
cyl((0.19, -0.612, 0.33), (0.19, -0.615, 0.33), 0.060, "enamel", 20)
box(0.205, -0.617, 0.348, 0.008, 0.003, 0.055, "red")
# tubi laterali e serbatoio
for sx in (-1, 1):
    cyl((sx * 0.455, -0.14, 0.18), (sx * 0.455, -0.14, 1.93), 0.028, "steel")
    for z in (0.45, 1.15, 1.75):
        box(sx * 0.44, -0.14, z, 0.05, 0.09, 0.035, "dark", 0.004)
cyl((-0.455, -0.14, 0.72), (-0.455, -0.45, 0.72), 0.022, "steel")
cyl((-0.455, -0.45, 0.72), (-0.455, -0.45, 0.20), 0.022, "steel")
cyl((-0.455, -0.45, 0.62), (-0.455, -0.45, 0.66), 0.05, "red", 14)
export("cq_cryo")

# ====================================================================== arredo degli uffici: origine sul retro (parete), centro in larghezza e altezza
for _n, _c, _r in (("wood", (0.36, 0.23, 0.12), 0.6), ("green", (0.19, 0.29, 0.22), 0.6), ("blue", (0.13, 0.20, 0.34), 0.6),
                   ("ochre", (0.62, 0.45, 0.14), 0.7), ("black", (0.05, 0.05, 0.05), 0.6)):
    MATS[_n] = (_c, 0.0, _r, 0.0)

# ---- mensola con registri e raccoglitori
clean()
for z in (-0.19,):
    box(0, -0.15, z, 1.50, 0.30, 0.035, "wood", 0.004)
for x in (-0.62, 0.62):
    box(x, -0.015, z - 0.12, 0.04, 0.02, 0.24, "dark")
    cyl((x, -0.02, z - 0.23), (x, -0.27, z - 0.03), 0.012, "dark", 8)
x = -0.71
cols = ("red", "green", "blue", "ochre", "dark", "green", "red", "blue")
for i in range(15):
    w = (0.055, 0.075, 0.065, 0.085)[i % 4]
    h = (0.34, 0.30, 0.36, 0.32, 0.27)[i % 5]
    if i in (6, 12):
        x += 0.06
    box(x + w / 2, -0.14, -0.172 + h / 2, w - 0.006, 0.24, h, cols[(i * 3) % 8], 0.006)
    box(x + w / 2, -0.262, -0.172 + h * 0.68, w - 0.02, 0.003, 0.07, "enamel")
    text(str(1978 + i), x + w / 2, -0.2645, -0.172 + h * 0.68, 0.017, "ink", w - 0.024)
    cyl((x + w / 2, -0.258, -0.172 + h * 0.2), (x + w / 2, -0.264, -0.172 + h * 0.2), 0.011, "steel", 8)
    x += w
export("cq_ledger_shelf")

# ---- armadietto delle chiavi (aperto) con ganci e targhette
clean()
W, H = 0.62, 0.72
box(0, -0.008, 0, W, 0.016, H, "dark")
for x in (-W / 2, W / 2):
    box(x, -0.045, 0, 0.02, 0.09, H + 0.02, "steel", 0.004)
for z in (-H / 2, H / 2):
    box(0, -0.045, z, W, 0.09, 0.02, "steel", 0.004)
box(0, -0.020, H / 2 - 0.085, W - 0.08, 0.008, 0.09, "enamel")
text("KEYS  -  SIGN OUT", 0, -0.0255, H / 2 - 0.085, 0.048, "red", W - 0.12)
n = 0
for r in range(3):
    z = 0.14 - 0.17 * r
    for c in range(5):
        x = -0.22 + 0.11 * c
        n += 1
        cyl((x, -0.016, z), (x, -0.04, z), 0.006, "steel", 6)
        text(str(n), x, -0.0185, z + 0.035, 0.026, "enamel")
        if n in (3, 9, 10, 14):
            continue
        cyl((x, -0.034, z), (x, -0.034, z - 0.045), 0.004, "brass", 6)
        box(x, -0.034, z - 0.062, 0.03, 0.008, 0.038, ("ochre", "red", "blue")[n % 3], 0.004)
export("cq_key_cabinet")

# ---- casellario della posta
clean()
W, H, D = 1.50, 0.90, 0.24
box(0, -0.01, 0, W, 0.02, H, "wood")
for x in [-W / 2 + i * W / 5 for i in range(6)]:
    box(x, -D / 2, 0, 0.022, D, H, "wood", 0.003)
for z in [-H / 2 + i * H / 4 for i in range(5)]:
    box(0, -D / 2, z, W + 0.02, D, 0.022, "wood", 0.003)
names = ("IVANOV", "ORLOVA", "SMIRNOV", "KOZLOV", "PETROV", "SOKOLOV", "VOLKOVA", "MOROZOV", "NOVIKOV", "LEBEDEV",
         "FEDOROV", "POPOVA", "ZAITSEV", "BELOV", "GUSEV", "TITOVA", "ORLOV", "BARANOV", "KUZMIN", "DIRECTOR")
for r in range(4):
    for c in range(5):
        i = r * 5 + c
        x = -W / 2 + (c + 0.5) * W / 5
        zb = H / 2 - (r + 1) * H / 4
        box(x, -D - 0.003, zb, 0.20, 0.004, 0.034, "brass")
        text(names[i], x, -D - 0.0056, zb, 0.026, "ink", 0.18)
        for k in range((i * 7 + 3) % 4):
            box(x - 0.01 * k, -0.12 - 0.006 * k, zb + 0.016 + 0.011 * k, 0.21, 0.17, 0.008, "enamel" if k % 2 == 0 else "ochre")
box(0, -0.03, H / 2 + 0.075, 0.62, 0.02, 0.11, "enamel", 0.004)
text("STAFF MAIL", 0, -0.0415, H / 2 + 0.075, 0.07, "ink", 0.56)
export("cq_pigeonholes")

# ---- orologio marcatempo con portacartellini
clean()
box(-0.36, -0.07, 0.02, 0.32, 0.14, 0.46, "green", 0.025)
cyl((-0.36, -0.14, 0.11), (-0.36, -0.147, 0.11), 0.095, "steel", 24)
cyl((-0.36, -0.147, 0.11), (-0.36, -0.149, 0.11), 0.083, "enamel", 24)
box(-0.36, -0.151, 0.138, 0.008, 0.003, 0.062, "ink")
box(-0.338, -0.151, 0.11, 0.046, 0.003, 0.008, "ink")
box(-0.36, -0.142, -0.07, 0.17, 0.006, 0.022, "black")
text("TIME CLOCK", -0.36, -0.1415, -0.15, 0.036, "enamel", 0.27)
cyl((-0.19, -0.07, 0.04), (-0.13, -0.07, 0.12), 0.011, "steel", 8)
box(-0.13, -0.07, 0.125, 0.035, 0.035, 0.035, "red", 0.012)
box(0.20, -0.008, 0.0, 0.70, 0.016, 0.66, "wood", 0.004)
for r in range(3):
    z = 0.17 - 0.21 * r
    for c in range(6):
        x = -0.07 + 0.108 * c
        if (r * 6 + c) % 7 != 4:
            box(x, -0.024, z + 0.025, 0.078, 0.004, 0.17, "enamel" if (r + c) % 5 else "ochre")
            text("%02d" % (r * 6 + c + 1), x, -0.027, z + 0.085, 0.024, "ink")
            for k in range(3):
                box(x, -0.0265, z + 0.05 - 0.025 * k, 0.056, 0.001, 0.003, "steel")
        box(x, -0.033, z - 0.045, 0.094, 0.03, 0.075, "dark", 0.004)
text("DAY SHIFT CARDS", 0.20, -0.018, 0.29, 0.042, "enamel", 0.6)
export("cq_time_clock")

# ---- calendario a parete, luglio 1992 (mese dell'ordine di chiusura; il 1 luglio 1992 era mercoledi')
clean()
W, H = 0.52, 0.68
box(0, -0.004, 0, W, 0.008, H, "enamel")
box(0, -0.009, 0.245, W - 0.03, 0.002, 0.16, "red")
text("JULY 1992", 0, -0.0105, 0.245, 0.085, "enamel", W - 0.08)
for c, d in enumerate("MTWTFSS"):
    text(d, -0.198 + 0.066 * c, -0.009, 0.125, 0.032, "red" if c > 4 else "ink")
for day in range(1, 32):
    k = day + 1
    x, z = -0.198 + 0.066 * (k % 7), 0.06 - 0.072 * (k // 7)
    text(str(day), x, -0.009, z, 0.033, "red" if k % 7 > 4 else "ink")
    if day < 14:
        for s in (-1, 1):
            cyl((x - 0.022, -0.010, z - 0.022 * s), (x + 0.022, -0.010, z + 0.022 * s), 0.0028, "blue", 4)
cyl((0, -0.006, 0.355), (0, -0.02, 0.355), 0.009, "steel", 8)
export("cq_calendar")

# ---------------------------------------------------------------- targa Frankenstein (1818, pubblico dominio; testo verificato in CREDITS.txt)
clean()
W, H = 1.5, 0.62
box(0, -0.012, 0, W, 0.024, H, "dark", 0.006)
box(0, -0.028, 0, W - 0.06, 0.012, H - 0.06, "brass", 0.004)
screws(W - 0.06, H - 0.06, -0.034, inset=0.03)
text("\u201cBeware, for I am fearless\nand therefore powerful.\u201d", 0, -0.0355, 0.06, 0.125, "ink", W - 0.12)
box(0, -0.0345, -0.12, 0.6, 0.002, 0.006, "ink")
text("MARY SHELLEY  -  FRANKENSTEIN, 1818", 0, -0.0355, -0.19, 0.055, "ink", W - 0.16)
export("cq_plaque_frank")
