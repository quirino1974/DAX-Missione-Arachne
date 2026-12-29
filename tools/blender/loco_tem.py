"""Motrice diesel da manovra: cofano lungo verde con sportelli, feritoie e
grande griglia, cabina arretrata percorribile, fascia gialla con V sul muso, stella con medaglione (ingranaggio nostro), fari, passerelle con
ringhiere, traversa e cacciapietre rossi, carrelli con molle e serbatoi. Una mesh, un atlante cotto (usura, ruggine, AO) con _mdsc_tail.py.
Coordinate di gioco (nodo Treno, z relativa a lz): x lungo il treno, y su, z verso la banchina. Blender: (x, -z, y). Ruote: scripts/level/wheels.gd.
Cabina x 62.0..64.8 (pavimento a y 0.9), cofano 64.8..69.45, muso dei ganci 70.65. Collisioni: convoy.gd _train_build.
Uso: blender -b --python tools/blender/loco_tem.py -- assets/models/props/loco_tem.glb"""
import os, math
import bpy, bmesh
from mathutils import Vector
_D = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(_D, "_mdsc_head.py")).read(), "head", "exec"), globals())
SZ = 2048
OBJNAME = "MotriceTEM"

for k, n in [("green", "Verde"), ("yellow", "Giallo"), ("red", "Rosso"), ("black", "Nero"), ("iron", "Ferro"), ("inner", "Interno"),
             ("floor", "Lamiera"), ("lens", "Fanali"), ("steel", "Acciaio"), ("gold", "Ottone"), ("hose", "Gomma")]:
    if k not in MATS or MATS[k].name != n:
        MATS[k] = bpy.data.materials.get(n) or newmat(n, (0.5, 0.5, 0.5), 0.0, 0.5)
# nome: (colore, colore sui bordi consumati, ruvidita', metallo)
EXTRA_KIND = {
    "Verde": ((0.016, 0.105, 0.062), (0.09, 0.12, 0.085), 0.5, 0.1),
    "Giallo": ((0.6, 0.37, 0.015), (0.3, 0.19, 0.06), 0.55, 0.05),
    "Rosso": ((0.42, 0.028, 0.014), (0.2, 0.07, 0.035), 0.55, 0.05),
    "Nero": ((0.012, 0.012, 0.013), (0.1, 0.065, 0.045), 0.55, 0.35),
    "Ferro": ((0.028, 0.022, 0.019), (0.2, 0.095, 0.04), 0.65, 0.5),
    "Interno": ((0.19, 0.22, 0.14), (0.3, 0.27, 0.18), 0.75, 0.0),
    "Lamiera": ((0.09, 0.085, 0.078), (0.28, 0.27, 0.25), 0.55, 0.6),
    "Fanali": ((0.62, 0.6, 0.48), (0.4, 0.34, 0.22), 0.15, 0.0),
    "Ottone": ((0.55, 0.37, 0.09), (0.3, 0.2, 0.08), 0.4, 0.85),
}
CHIPC = (0.13, 0.055, 0.022)      # sotto la vernice scrostata: ruggine
CHIP = (0.645, 0.70)

def put(o, key, bev=0.0):
    for ob in bpy.context.selected_objects:
        ob.select_set(False)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if bev > 0 and min(o.dimensions) > bev * 3.0:
        md = o.modifiers.new("b", "BEVEL"); md.width = bev; md.segments = 1; md.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier="b")
    o.data.materials.clear(); o.data.materials.append(MATS[key])
    parts.append(o); o.select_set(False)
    return o

def bx(x0, x1, y0, y1, z0, z1, key, bev=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=((x0 + x1) / 2, -(z0 + z1) / 2, (y0 + y1) / 2))
    o = bpy.context.active_object
    o.scale = (abs(x1 - x0), abs(z1 - z0), abs(y1 - y0))
    return put(o, key, bev)

def cyl(x, y, z, r, ln, key, ax="x", seg=14, bev=0.0):
    """ax: x lungo il treno, y verticale, z di traverso"""
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=ln, location=(x, -z, y))
    o = bpy.context.active_object
    o.rotation_euler = {"x": (0, math.pi / 2, 0), "y": (0, 0, 0), "z": (math.pi / 2, 0, 0)}[ax]
    return put(o, key, bev)

def rod(a, b, r, key, seg=8):
    """tondino fra due punti in coordinate di gioco"""
    A, B = Vector((a[0], -a[2], a[1])), Vector((b[0], -b[2], b[1]))
    d = B - A
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=d.length, location=(A + B) / 2)
    o = bpy.context.active_object
    o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y")
    return put(o, key)

def path(pts, r, key, seg=8):
    for a, b in zip(pts[:-1], pts[1:]):
        rod(a, b, r, key, seg)

def poly(pts, x0, x1, key):
    """estrusione lungo x di un profilo (z, y)"""
    bm = bmesh.new()
    vs = [bm.verts.new((x0, -z, y)) for z, y in pts]
    r = bmesh.ops.extrude_face_region(bm, geom=[bm.faces.new(vs)])
    bmesh.ops.translate(bm, vec=(x1 - x0, 0, 0), verts=[v for v in r["geom"] if isinstance(v, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("p", me); bpy.context.scene.collection.objects.link(o)
    return put(o, key, 0.012)

W = 1.27
# ---------------------------------------------------------------- telaio e passerelle
bx(62.02, 69.78, 0.78, 0.885, -1.24, 1.24, "black", 0.01)
for s in (-1, 1):
    bx(62.0, 69.8, 0.775, 0.895, s * 1.235, s * 1.27, "yellow", 0.008)        # fascia gialla sul telaio
    x = 62.25
    while x < 69.7:                                                               # bulloni
        cyl(x, 0.835, s * 1.275, 0.018, 0.015, "iron", "z", 6)
        x += 0.45
bx(64.8, 69.78, 0.885, 0.9, -1.23, 1.23, "floor")
for k in range(22):                                                               # bugne della lamiera di passerella
    for s in (-1, 1):
        bx(64.95 + k * 0.215, 65.05 + k * 0.215, 0.9, 0.905, s * 0.88, s * 1.12, "floor")
# ---------------------------------------------------------------- cabina (percorribile)
def wall_side(z0, z1, holes, key_out):
    """parete longitudinale x 62.0..64.8 a fasce, con i vani (x0, x1, y0, y1)"""
    xs = sorted(set([62.0, 64.8] + [v for h in holes for v in h[:2]]))
    for a, b in zip(xs[:-1], xs[1:]):
        cuts = sorted((h[2], h[3]) for h in holes if h[0] <= a + 1e-4 and h[1] >= b - 1e-4)
        y = 0.82
        for c0, c1 in cuts + [(3.0, 3.0)]:
            if c0 - y > 0.001:
                bx(a, b, y, c0, z0, z1, key_out)
            y = max(y, c1)

def frame_side(x0, x1, y0, y1, z, s):
    for a, b, c, d in [(x0 - 0.04, x1 + 0.04, y0 - 0.04, y0), (x0 - 0.04, x1 + 0.04, y1, y1 + 0.04), (x0 - 0.04, x0, y0, y1), (x1, x1 + 0.04, y0, y1)]:
        bx(a, b, c, d, z, z + s * 0.022, "black")

HOLES = {1: [(62.32, 63.46, 0.9, 2.85), (63.68, 64.62, 2.08, 2.72)], -1: [(62.24, 63.28, 2.08, 2.72), (63.52, 64.6, 2.08, 2.72)]}
for s in (-1, 1):
    wall_side(s * (W - 0.035), s * W, HOLES[s], "green")
    wall_side(s * (W - 0.07), s * (W - 0.035), HOLES[s], "inner")
    for h in HOLES[s]:
        frame_side(h[0], h[1], h[2], h[3], s * W, s)
    # fascia gialla sulla cabina (interrotta dalla porta)
    for a, b in ([(62.0, 62.26), (63.52, 64.8)] if s > 0 else [(62.0, 64.8)]):
        bx(a, b, 1.86, 1.99, s * W, s * (W + 0.012), "yellow")
    # nervatura bassa e targa vuota per la matricola
    for a, b in ([(63.52, 64.8)] if s > 0 else [(62.0, 64.8)]):
        bx(a, b, 1.1, 1.15, s * W, s * (W + 0.018), "green", 0.006)
# parete di fondo (verso il vagone) e parete anteriore (sopra il cofano), a fasce
for x0, x1, wins in [(62.0, 62.07, [(-0.95, -0.2), (0.2, 0.95)]), (64.73, 64.8, [(-1.12, -0.44), (-0.34, 0.34), (0.44, 1.12)])]:
    y0w = 2.25 if x0 > 63 else 2.08
    bx(x0, x1, 0.82, y0w, -(W - 0.035), W - 0.035, "green")
    bx(x0, x1, 2.74, 3.0, -(W - 0.035), W - 0.035, "green")
    z = -(W - 0.035)
    for a, b in wins + [(W - 0.035, W - 0.035)]:
        bx(x0, x1, y0w, 2.74, z, a, "green")
        z = b
    xf = x1 if x0 > 63 else x0 - 0.018
    xi = x0 - 0.004 if x0 > 63 else x1
    for a, b in wins:
        for za, zb, ya, yb in [(a - 0.035, b + 0.035, y0w - 0.035, y0w), (a - 0.035, b + 0.035, 2.74, 2.775), (a - 0.035, a, y0w, 2.74), (b, b + 0.035, y0w, 2.74)]:
            bx(xf, xf + 0.018, ya, yb, za, zb, "black")
    bx(xi, xi + 0.004, 0.9, y0w, -1.19, 1.19, "inner")
# tetto bombato con gronda
poly([(-1.3, 2.99), (1.3, 2.99), (1.3, 3.03), (1.0, 3.11), (0.45, 3.15), (-0.45, 3.15), (-1.0, 3.11), (-1.3, 3.03)], 61.96, 64.92, "green")
for s in (-1, 1):
    bx(61.96, 64.92, 2.965, 3.0, s * 1.27, s * 1.31, "black")
cyl(62.55, 3.15, -0.5, 0.11, 0.06, "iron", "y", 12)
cyl(63.9, 3.16, 0.4, 0.07, 0.05, "black", "y", 10)
# pavimento in lamiera striata, interni
bx(62.0, 64.8, 0.82, 0.9, -(W - 0.04), W - 0.04, "floor")
for k in range(9):
    bx(62.3 + k * 0.27, 62.33 + k * 0.27, 0.9, 0.906, -1.1, 1.1, "floor")
# banco di guida (il cruscotto train_dash.glb gli sta sopra)
bx(63.92, 64.6, 0.9, 1.6, -1.02, 1.02, "green", 0.02)      # basso: sopra restano in vista quadranti e targhette di train_dash
for s in (-1, 1):                                             # fianchi che reggono il piano degli strumenti
    bx(63.96, 64.66, 1.6, 1.96, s * 1.03, s * 1.1, "green", 0.01)
bx(63.9, 63.94, 1.58, 1.62, -1.02, 1.02, "steel")
bx(64.51, 64.58, 1.9, 2.4, -0.82, 1.08, "black", 0.02)        # alzata del quadro: quadranti e spie sopra il piano
for zc in (-0.62, 0.0, 0.62):
    bx(63.905, 63.92, 1.0, 1.5, zc - 0.26, zc + 0.26, "green", 0.006)
    bx(63.89, 63.905, 1.28, 1.31, zc - 0.09, zc + 0.09, "steel")
# sedile del macchinista (angolo di fondo, lato opposto alla porta)
cyl(62.36, 1.12, -0.86, 0.04, 0.44, "steel", "y", 8)
cyl(62.36, 0.915, -0.86, 0.19, 0.03, "iron", "y", 12)
bx(62.14, 62.58, 1.34, 1.43, -1.1, -0.64, "black", 0.03)
bx(62.09, 62.17, 1.45, 2.0, -1.08, -0.66, "black", 0.03)
# armadio elettrico, estintore e plafoniera
bx(62.07, 62.2, 1.3, 2.0, -0.2, 0.4, "iron", 0.02)
for k in range(4):
    cyl(62.21, 1.45 + k * 0.14, 0.1, 0.022, 0.02, "steel", "x", 8)
cyl(62.18, 1.2, -0.42, 0.075, 0.46, "red", "y", 10)
cyl(62.18, 1.47, -0.42, 0.025, 0.09, "black", "y", 8)
bx(63.2, 63.6, 2.93, 2.99, -0.12, 0.12, "lens", 0.01)
# scaletta e corrimani della porta
for y in (0.34, 0.6):
    bx(62.38, 63.4, y, y + 0.035, 1.19, 1.43, "floor")
for x in (62.36, 63.42):
    rod((x, 0.3, 1.4), (x, 0.82, 1.27), 0.02, "black")
    path([(x, 1.05, W), (x, 1.05, W + 0.05), (x, 2.3, W + 0.05), (x, 2.3, W)], 0.018, "yellow", 6)
# ---------------------------------------------------------------- cofano
HW = 0.74
poly([(-HW, 0.9), (HW, 0.9), (HW, 2.06), (0.58, 2.18), (-0.58, 2.18), (-HW, 2.06)], 64.8, 69.45, "green")
for s in (-1, 1):
    z = s * HW
    bx(64.8, 69.46, 1.92, 2.045, z, z + s * 0.012, "yellow")                       # fascia lungo il tetto
    bx(64.8, 69.45, 0.9, 0.98, z, z + s * 0.025, "black")
    # sportelli con cerniere, maniglie e feritoie
    for k in range(5):
        a = 64.88 + k * 0.56
        b = a + 0.5
        bx(a, b, 1.0, 1.88, z, z + s * 0.02, "green", 0.008)
        for y in (1.1, 1.72):
            bx(a - 0.015, a + 0.03, y, y + 0.09, z + s * 0.02, z + s * 0.035, "black")
        rod((b - 0.07, 1.3, z + s * 0.05), (b - 0.07, 1.48, z + s * 0.05), 0.012, "steel", 6)
        rows = [(1.56, 6)] + ([(1.08, 5)] if k in (1, 3) else [])
        for y, nr in rows:
            bx(a + 0.09, b - 0.11, y - 0.015, y + nr * 0.045 + 0.005, z + s * 0.02, z + s * 0.024, "black")
            for j in range(nr):
                bx(a + 0.09, b - 0.11, y + j * 0.045, y + j * 0.045 + 0.022, z + s * 0.022, z + s * 0.045, "green")
    # grande griglia del radiatore, a lamelle verticali in cornice
    bx(67.74, 69.28, 1.02, 1.86, z, z + s * 0.012, "black")
    for x in [67.74 + k * 0.11 for k in range(15)]:
        bx(x - 0.016, x + 0.016, 1.04, 1.84, z + s * 0.01, z + s * 0.045, "green")
    for y in (0.99, 1.85):
        bx(67.68, 69.34, y, y + 0.06, z, z + s * 0.06, "green", 0.01)
    for x in (67.68, 69.28, 68.48):
        bx(x, x + 0.06, 0.99, 1.91, z, z + s * 0.055, "green", 0.01)
    # corrimano lungo il tetto del cofano
    rod((65.0, 2.1, s * 0.76), (69.2, 2.1, s * 0.76), 0.014, "black", 6)
    for x in (65.0, 66.4, 67.8, 69.2):
        rod((x, 2.1, s * 0.76), (x, 2.05, s * 0.7), 0.012, "black", 6)
# tetto del cofano: portelli, bocchettoni, scarico, ventola
for k in range(4):
    bx(65.0 + k * 0.62, 65.52 + k * 0.62, 2.175, 2.205, -0.45, 0.45, "green", 0.008)
    for s in (-1, 1):
        cyl(65.06 + k * 0.62, 2.21, s * 0.38, 0.022, 0.02, "steel", "y", 6)
cyl(67.6, 2.3, 0.0, 0.16, 0.26, "iron", "y", 14)
cyl(67.6, 2.45, 0.0, 0.2, 0.05, "black", "y", 14)
cyl(68.55, 2.2, 0.0, 0.5, 0.07, "green", "y", 20, 0.012)
cyl(68.55, 2.24, 0.0, 0.42, 0.02, "black", "y", 20)
for k in range(6):
    a = k * math.pi / 6
    rod((68.55 - 0.43 * math.cos(a), 2.262, -0.43 * math.sin(a)), (68.55 + 0.43 * math.cos(a), 2.262, 0.43 * math.sin(a)), 0.01, "steel", 6)
cyl(65.6, 2.23, 0.0, 0.13, 0.09, "green", "y", 12)
# ---------------------------------------------------------------- muso: V gialla, stella, faro
xn = 69.45
for s in (-1, 1):
    # braccio della V: dallo spigolo alto verso il centro
    poly([(s * 0.0, 1.27), (s * 0.0, 1.47), (s * 0.58, 2.06), (s * 0.74, 2.06), (s * 0.74, 2.02)] if s > 0 else
         [(0.0, 1.27), (-0.74, 2.02), (-0.74, 2.06), (-0.58, 2.06), (0.0, 1.47)], xn, xn + 0.014, "yellow")
    bx(xn, xn + 0.02, 0.96, 1.2, s * 0.12, s * 0.66, "green", 0.008)               # sportelli bassi del muso
    path([(xn + 0.02, 1.34, s * 0.5), (xn + 0.07, 1.34, s * 0.5), (xn + 0.07, 1.34, s * 0.66), (xn + 0.02, 1.34, s * 0.66)], 0.012, "steel", 6)
# faro centrale
cyl(xn + 0.05, 1.85, 0.0, 0.215, 0.1, "green", "x", 24, 0.012)
cyl(xn + 0.105, 1.85, 0.0, 0.18, 0.02, "steel", "x", 24)
cyl(xn + 0.115, 1.85, 0.0, 0.15, 0.02, "lens", "x", 24)
for k in range(10):
    a = k * math.tau / 10
    cyl(xn + 0.115, 1.85 + 0.19 * math.sin(a), 0.19 * math.cos(a), 0.012, 0.015, "iron", "x", 6)

def star(x0, x1, yc, R, r, key):
    pts = []
    for k in range(10):
        rr = R if k % 2 == 0 else r
        a = math.pi / 2 + k * math.pi / 5
        pts.append((rr * math.cos(a), yc + rr * math.sin(a)))
    poly(pts, x0, x1, key)

bx(xn - 0.07, xn - 0.03, 2.1, 2.3, -0.035, 0.035, "iron")
star(xn - 0.03, xn + 0.025, 2.38, 0.25, 0.105, "red")
cyl(xn + 0.038, 2.38, 0.0, 0.105, 0.025, "gold", "x", 20, 0.004)
# emblema nostro nel medaglione: ingranaggio con perno
cyl(xn + 0.056, 2.38, 0.0, 0.052, 0.012, "iron", "x", 16)
for k in range(8):
    a = k * math.tau / 8
    cyl(xn + 0.056, 2.38 + 0.064 * math.sin(a), 0.064 * math.cos(a), 0.014, 0.012, "iron", "x", 6)
cyl(xn + 0.064, 2.38, 0.0, 0.022, 0.014, "gold", "x", 10)
# ---------------------------------------------------------------- ringhiere nere
for s in (-1, 1):
    z = s * 1.22
    path([(64.9, 0.9, z), (64.9, 1.95, z), (69.15, 1.95, z), (69.15, 0.9, z)], 0.028, "black")
    rod((64.9, 1.45, z), (69.15, 1.45, z), 0.016, "black", 6)
    for x in (65.95, 67.0, 68.05):
        rod((x, 0.9, z), (x, 1.95, z), 0.024, "black")
        cyl(x, 0.92, z, 0.05, 0.04, "iron", "y", 8)
    # archi frontali
    path([(69.5, 0.9, s * 1.22), (69.55, 1.82, s * 1.22), (69.72, 2.02, s * 1.18), (69.9, 2.0, s * 0.62), (69.9, 1.82, s * 0.4), (69.9, 0.9, s * 0.4)], 0.028, "black")
    rod((69.54, 1.45, s * 1.22), (69.9, 1.45, s * 0.4), 0.016, "black", 6)
    # fari bassi su staffa
    bx(69.8, 69.92, 0.9, 1.12, s * 0.86, s * 0.94, "black")
    cyl(69.87, 1.25, s * 0.9, 0.135, 0.13, "black", "x", 18, 0.01)
    cyl(69.94, 1.25, s * 0.9, 0.12, 0.02, "yellow", "x", 18)
    cyl(69.955, 1.25, s * 0.9, 0.095, 0.015, "lens", "x", 18)
# ---------------------------------------------------------------- traversa e cacciapietre rossi, gancio, tubi del freno
bx(69.75, 70.03, 0.36, 0.9, -1.25, 1.25, "red", 0.02)
bx(70.03, 70.045, 0.86, 0.9, -1.25, 1.25, "black")
for s in (-1, 1):
    for y in (0.45, 0.8):
        for zz in (0.5, 0.75, 1.0, 1.16):
            cyl(70.04, y, s * zz, 0.022, 0.02, "iron", "x", 6)
    bx(69.8, 70.2, 0.18, 0.4, s * 1.06, s * 1.14, "red", 0.008)                   # montanti del cacciapietre
    rod((69.9, 0.55, s * 0.55), (70.38, 0.22, s * 0.55), 0.035, "red")
    bx(70.04, 70.09, 0.55, 0.6, s * 0.3, s * 0.95, "red")
bx(70.3, 70.45, 0.18, 0.28, -1.14, 1.14, "red", 0.012)
bx(70.0, 70.3, 0.2, 0.25, -1.14, -1.06, "red")
bx(70.0, 70.3, 0.2, 0.25, 1.06, 1.14, "red")
bx(70.03, 70.3, 0.54, 0.78, -0.2, 0.2, "black", 0.025)                            # testa del gancio
bx(70.3, 70.55, 0.58, 0.74, -0.14, 0.14, "iron", 0.03)
bx(70.52, 70.65, 0.56, 0.76, -0.17, -0.05, "iron", 0.025)
bx(70.52, 70.62, 0.56, 0.76, 0.08, 0.16, "iron", 0.025)
for zz in (-0.62, -0.42, 0.42, 0.62):
    cyl(70.08, 0.76, zz, 0.035, 0.1, "steel", "x", 8)
    path([(70.12, 0.76, zz), (70.26, 0.72, zz), (70.3, 0.52, zz * 0.97), (70.24, 0.38, zz * 0.9), (70.16, 0.42, zz * 0.86)], 0.032, "hose", 8)
    cyl(70.16, 0.43, zz * 0.86, 0.04, 0.07, "red" if abs(zz) > 0.5 else "steel", "x", 8)
# traversa posteriore e aggancio al vagone
bx(61.98, 62.1, 0.5, 0.84, -1.2, 1.2, "black", 0.012)
bx(61.62, 61.98, 0.6, 0.76, -0.12, 0.12, "iron", 0.02)
for s in (-1, 1):
    path([(61.98, 0.72, s * 0.5), (61.86, 0.55, s * 0.5), (61.72, 0.68, s * 0.5)], 0.03, "hose")
# ---------------------------------------------------------------- carrelli (ruote: wheels.gd), molle, serbatoi
for xc in (63.4, 68.3):
    for s in (-1, 1):
        zf = s * 0.99
        bx(xc - 0.86, xc + 0.86, 0.64, 0.72, zf - 0.035, zf + 0.035, "iron", 0.012)    # longherina alta: sotto restano in vista le ruote
        for xx in (-0.86, 0.8):
            bx(xc + xx, xc + xx + 0.06, 0.45, 0.66, zf - 0.035, zf + 0.035, "iron", 0.008)
        bx(xc - 0.2, xc + 0.2, 0.27, 0.34, zf - 0.04, zf + 0.04, "iron", 0.012)        # balestra bassa fra le ruote
        for dx in (-0.1, 0.1):                                                           # molle a spirale
            for j in range(6):
                cyl(xc + dx, 0.37 + j * 0.048, s * 1.03, 0.072, 0.024, "black", "y", 12)
            cyl(xc + dx, 0.49, s * 1.03, 0.035, 0.3, "iron", "y", 8)
        for dx in (-0.52, 0.52):                                                         # guide delle boccole
            bx(xc + dx - 0.16, xc + dx - 0.12, 0.4, 0.66, zf + s * 0.04, zf + s * 0.09, "iron")
            bx(xc + dx + 0.12, xc + dx + 0.16, 0.4, 0.66, zf + s * 0.04, zf + s * 0.09, "iron")
        cyl(xc, 0.73, s * 1.1, 0.085, 0.3, "black", "x", 12, 0.01)                       # cilindro del freno
        rod((xc - 0.15, 0.73, s * 1.1), (xc - 0.48, 0.66, s * 1.04), 0.014, "steel", 6)
    bx(xc - 0.14, xc + 0.14, 0.6, 0.78, -0.95, 0.95, "iron", 0.02)                        # trave oscillante e perno
    cyl(xc, 0.76, 0.0, 0.3, 0.1, "black", "y", 16)
# serbatoio del gasolio fra i carrelli, con fasce, tappo e livello
poly([(-0.95, 0.34), (-0.72, 0.21), (0.72, 0.21), (0.95, 0.34), (0.95, 0.66), (0.78, 0.76), (-0.78, 0.76), (-0.95, 0.66)], 64.75, 66.95, "black")
for x in (65.1, 65.85, 66.6):
    poly([(-0.975, 0.33), (-0.73, 0.19), (0.73, 0.19), (0.975, 0.33), (0.975, 0.67), (0.8, 0.775), (-0.8, 0.775), (-0.975, 0.67)], x, x + 0.06, "iron")
for s in (-1, 1):
    cyl(65.45, 0.55, s * 0.98, 0.07, 0.05, "steel", "z", 10)
    bx(66.2, 66.24, 0.3, 0.68, s * 0.95, s * 0.975, "gold")
    cyl(65.85, 0.62, s * 1.1, 0.12, 1.3, "iron", "x", 14, 0.015)                          # serbatoi dell'aria
    for x in (65.4, 66.3):
        bx(x - 0.03, x + 0.03, 0.5, 0.79, s * 0.95, s * 1.235, "black")
    path([(64.6, 0.74, s * 1.14), (65.2, 0.62, s * 1.1), (66.5, 0.62, s * 1.1), (67.3, 0.76, s * 1.14), (69.7, 0.74, s * 1.14)], 0.02, "hose", 6)
# cassa batterie sotto la coda del cofano
for s in (-1, 1):
    bx(67.0, 67.34, 0.45, 0.77, s * 0.75, s * 1.18, "black", 0.02)

exec(compile(open(os.path.join(_D, "_mdsc_tail.py")).read(), "tail", "exec"), globals())
