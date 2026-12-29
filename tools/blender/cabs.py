# Furgone, motrice e ambulanza MDSC LAB (Blender). Fronte verso +Y (nel gioco -Z), larghezza X, origine a terra al centro.
# Uso: VARIANT=van|truck|ambulance blender -b --python cabs.py -- <uscita.glb>
import os, sys
_D = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(_D, "_mdsc_head.py")).read(), "head", "exec"), globals())
VAR = os.environ.get("VARIANT", "van")
SZ = 1024
OBJNAME = {"van": "FurgoneMDSC", "truck": "MotriceMDSC", "ambulance": "AmbulanzaMDSC"}[VAR]
MATS["orange"] = newmat("Arancio", (0.8, 0.3, 0.05), 0.0, 0.6)
MATS["yellow"] = newmat("Giallo", (0.8, 0.6, 0.05), 0.0, 0.5)
PAINT = {"van": ((0.55, 0.58, 0.62), (0.45, 0.45, 0.42)),
         "truck": ((0.3, 0.38, 0.3), (0.5, 0.5, 0.45)),
         "ambulance": ((0.88, 0.88, 0.86), (0.5, 0.48, 0.44))}[VAR]
EXTRA_KIND = {"Vernice": (PAINT[0], PAINT[1], 0.5, 0.0),
              "Arancio": ((0.8, 0.3, 0.05), (0.5, 0.4, 0.3), 0.6, 0.0),
              "Giallo": ((0.8, 0.6, 0.05), (0.5, 0.4, 0.2), 0.5, 0.0)}
MATS["paint"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*PAINT[0], 1)

def prism(prof, hw, key, bevel=0.05, seg=2):
    vs = [(-hw, p[0], p[1]) for p in prof] + [(hw, p[0], p[1]) for p in prof]
    n = len(prof)
    fs = [list(range(n))[::-1], [n + i for i in range(n)]]
    for i in range(n):
        j = (i + 1) % n
        fs.append([i, j, n + j, n + i])
    me = bpy.data.meshes.new("pr")
    me.from_pydata(vs, [], fs)
    me.update()
    o = bpy.data.objects.new("pr", me)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return fin(o, key, bevel, seg)

# le ruote sono modelli a parte (wheels_mdsc.py), piazzate nel gioco da scripts/level/wheels.gd
def arch(body, cx, cy, r):
    cut(body, raw_cyl((cx, cy, r), r * 1.18, 0.6, "X", 28))

def hlamp(x, y, z, w=0.3, h=0.16):
    box((x, y, z), (w, 0.05, h), "trim", 0.02)
    box((x, y + 0.02, z), (w - 0.07, 0.03, h - 0.06), "lamp", 0.008)

def tail(x, y, z, w=0.14, h=0.3):
    box((x, y, z), (w, 0.05, h), "red", 0.01)

def mirror(sx, y, z):
    box((sx * 0.0 + sx * 1.0, y, z), (0.1, 0.18, 0.26), "trim", 0.03)

def decal(sx, y, z, size):
    rows = ((0, 0, 1), (1, 0, 0), (0, 1, 0)) if sx > 0 else ((0, 0, -1), (-1, 0, 0), (0, 1, 0))
    return rows

def label(w, y, z, size, key="mdsc", off=0.006):
    if key == "mdsc":      # fascia blu verniciata + scritta bianca a contrasto
        for sx in (1, -1):
            box((sx * (w / 2 + 0.006), y, z), (0.012, size * 4.3, size * 1.5), "blue", 0)
        key, off = "decal", 0.018
    for sx in (1, -1):
        rows = ((0, 0, 1), (1, 0, 0), (0, 1, 0)) if sx > 0 else ((0, 0, -1), (-1, 0, 0), (0, 1, 0))
        text("MDSC LAB", size, Vector((sx * (w / 2 + off), y, z)), rows, key)

# ---- particolari comuni (tergicristalli, targa, battute delle porte, scritte di servizio)
ROWS = {1: ((0, 0, 1), (1, 0, 0), (0, 1, 0)), -1: ((0, 0, -1), (-1, 0, 0), (0, 1, 0))}

def stencil(body, size, x, y, z, key="decal"):
    """scritta sulle due fiancate a distanza x dall'asse"""
    for sx in (1, -1):
        text(body, size, Vector((sx * x, y, z)), ROWS[sx], key)

def plate(y, z, front, code):
    box((0, y, z), (0.56, 0.02, 0.15), "decal", 0, seg=1)
    text(code, 0.1, Vector((0, y + (0.012 if front else -0.012), z)), ((-1, 0, 0), (0, 0, 1), (0, 1, 0)) if front else ((1, 0, 0), (0, 0, 1), (0, -1, 0)), "trim")

def seam(x, y0, y1, z0, z1, t=0.014):
    """battuta di una porta laterale: quattro fessure scure sulle due fiancate"""
    for sx in (1, -1):
        for y in (y0, y1): box((sx * x, y, (z0 + z1) / 2), (0.008, t, z1 - z0), "trim", 0, seg=1)
        for z in (z0, z1): box((sx * x, (y0 + y1) / 2, z), (0.008, y1 - y0, t), "trim", 0, seg=1)

def handle(x, y, z):
    for sx in (1, -1):
        box((sx * (x + 0.006), y, z), (0.012, 0.22, 0.09), "trim", 0.004)
        box((sx * (x + 0.026), y, z), (0.025, 0.17, 0.028), "steel", 0.004)

def wipers(y, z, w, tilt):
    for x in (-w, w * 0.25):
        box((x + 0.2, y, z), (0.42, 0.012, 0.016), "trim", 0, rot=(tilt, 0, 0), seg=1)
        box((x, y - 0.004, z - 0.03), (0.04, 0.03, 0.04), "trim", 0, rot=(tilt, 0, 0), seg=1)

def side_lights(x, ys, z):
    for sx in (1, -1):
        for y in ys:
            box((sx * x, y, z), (0.02, 0.12, 0.06), "trim", 0.006)
            box((sx * (x + 0.012), y, z), (0.012, 0.085, 0.035), "yellow", 0.004)

def flaps(x, ys, z, w=0.3):
    for sx in (1, -1):
        for y in ys:
            box((sx * x, y, z), (w, 0.025, 0.34), "rubber", 0.006)

if VAR == "van":
    L, W, H = 4.4, 2.0, 2.3
    low = raw_box((0, 0, 0.72), (W, L, 0.8))
    fin(low, "paint", 0.1, 3)
    for sx in (1, -1):
        for wy in (1.4, -1.3):
            cut(low, raw_cyl((sx * (W / 2 - 0.05), wy, 0.4), 0.52, 0.5, "X", 28))
    # abitacolo e vano di carico: parabrezza inclinato, tetto lungo
    prism([(2.2, 1.1), (1.45, 2.05), (-2.2, 2.2), (-2.2, 1.1)], W / 2 - 0.05, "paint", 0.1, 3)
    # parabrezza
    box((0, 1.82, 1.58), (1.7, 0.012, 0.7), "glass", 0, rot=(math.radians(-52), 0, 0), seg=1)
    for sx in (1, -1):
        box((sx * (W / 2 - 0.05 + 0.006), 1.1, 1.6), (0.012, 0.95, 0.55), "glass", 0, seg=1)
        box((sx * (W / 2 - 0.05 + 0.004), 1.1, 1.6), (0.014, 1.0, 0.6), "trim", 0, seg=1)
        mirror(sx, 1.35, 1.55)
        box((sx * W * 0.5, 0.05, 0.42), (0.08, 1.6, 0.05), "trim", 0.01)   # predellino
        hlamp(sx * 0.7, L / 2 + 0.01, 0.95)
        tail(sx * 0.82, -L / 2 + 0.01, 1.3, 0.12, 0.45)
    box((0, L / 2 - 0.02, 0.8), (1.2, 0.06, 0.3), "trim", 0.02)
    for k in range(4):
        box((0, L / 2 + 0.02, 0.72 + k * 0.07), (1.1, 0.02, 0.03), "steel", 0, seg=1)
    box((0, L / 2 + 0.07, 0.45), (W - 0.05, 0.18, 0.24), "trim", 0.05, seg=2)
    box((0, -L / 2 - 0.07, 0.45), (W - 0.05, 0.18, 0.24), "trim", 0.05, seg=2)
    box((0, -L / 2 + 0.0, 1.5), (0.02, 0.03, 1.3), "trim", 0)      # battuta porte posteriori
    box((0, -L / 2 + 0.02, 0.9), (0.14, 0.03, 0.06), "steel", 0.004)
    box((0, 0.0, 2.22), (1.5, 1.0, 0.1), "trim", 0.03)            # condizionatore sul tetto
    box((0, 0.0, 2.29), (1.3, 0.8, 0.04), "steel", 0.01)
    cyl((0.7, -1.8, 2.5), 0.012, 0.6, "steel", "Z", 6, 0)
    box((0, -0.9, 2.28), (1.2, 0.04, 0.06), "trim", 0)
    for sx in (1, -1):                           # fascia blu verniciata sul tratto piatto della fiancata (sotto il finestrino, tra i passaruota) + scritta bianca
        box((sx * (W / 2 + 0.006), 0.05, 0.86), (0.012, 1.62, 0.34), "blue", 0)
    label(W, 0.05, 0.86, 0.3, "decal", 0.018)
    seam(W / 2 + 0.002, 0.75, 1.85, 0.56, 1.1)                       # porta di guida (parte bassa)
    seam(W / 2 + 0.002, -0.68, 0.7, 0.56, 1.1)                       # portellone di carico
    handle(W / 2, 0.86, 1.04); handle(W / 2, -0.55, 1.1)
    for sx in (1, -1):
        box((sx * (W / 2 + 0.008), -1.25, 1.1), (0.016, 1.5, 0.03), "steel", 0)      # guida del portellone
        cyl((sx * (W / 2 + 0.01), -1.95, 0.95), 0.085, 0.03, "trim", "X", 18, 0.004)  # sportello del carburante
    stencil("MDSC-03  MAX 3.5 T", 0.075, W / 2 + 0.008, -1.7, 1.18, "trim")
    wipers(1.93, 1.36, 0.42, math.radians(-52))
    side_lights(W / 2 + 0.004, (1.95, -2.0), 0.7)
    flaps(W / 2 - 0.2, (0.82, -1.9), 0.34)
    plate(L / 2 + 0.17, 0.45, True, "MD 0324"); plate(-L / 2 - 0.17, 0.45, False, "MD 0324")
    for x in (-0.82, 0.82): box((x, -0.55, 2.3), (0.05, 2.7, 0.05), "steel", 0.008)   # portapacchi
    for y in (-1.8, -0.55, 0.7): box((0, y, 2.33), (1.7, 0.05, 0.04), "steel", 0.006)
    box((-0.45, -1.45, 2.47), (0.55, 0.8, 0.24), "olive" if "olive" in MATS else "orange", 0.05)
    cyl((0.45, -1.45, 2.45), 0.14, 0.8, "trim", "Y", 14, 0.02)
    for x in (0.2, 0.42, 0.64): box((x, 0.55, 2.42), (0.17, 0.34, 0.17), "red", 0.03)   # taniche
elif VAR == "truck":
    L, W, H = 4.6, 2.4, 3.1
    # telaio con due longheroni, serbatoi e ralla
    for sx in (1, -1):
        box((sx * 0.55, -0.2, 0.85), (0.22, 4.4, 0.3), "trim", 0.02)
        cyl((sx * 1.12, -0.7, 0.62), 0.3, 1.1, "steel", "Y", 18, 0.03)        # serbatoi
        box((sx * 1.12, 0.0, 0.45), (0.04, 0.04, 0.05), "trim", 0)
    cyl((0, -1.7, 1.05), 0.55, 0.08, "steel", "Z", 24, 0.01)                   # ralla
    box((0, -1.7, 1.0), (0.9, 0.9, 0.06), "trim", 0.02)
    # cabina avanzata con parabrezza verticale e paraurti largo
    cab = raw_box((0, 1.15, 1.95), (W, 2.0, 1.9))
    fin(cab, "paint", 0.14, 3)
    box((0, 1.15, 3.0), (W - 0.2, 1.7, 0.22), "paint", 0.1, seg=2)             # deflettore tetto
    box((0, 2.12, 2.18), (2.1, 0.012, 0.85), "glass", 0, seg=1)
    box((0, 2.115, 2.18), (2.2, 0.014, 0.95), "trim", 0, seg=1)
    for sx in (1, -1):
        box((sx * (W / 2 + 0.006), 1.35, 2.2), (0.012, 1.0, 0.8), "glass", 0, seg=1)
        box((sx * (W / 2 + 0.004), 1.35, 2.2), (0.014, 1.1, 0.9), "trim", 0, seg=1)
        mirror(sx * 1.2, 1.8, 2.5)
        box((sx * 1.2, 1.7, 2.5), (0.04, 0.04, 0.6), "steel", 0)
        box((sx * (W / 2 - 0.05), 1.8, 0.78), (0.18, 0.5, 0.06), "steel", 0.01)  # gradini
        box((sx * (W / 2 - 0.05), 1.8, 0.5), (0.18, 0.5, 0.06), "steel", 0.01)
        hlamp(sx * 0.8, 2.16, 1.3, 0.38, 0.2)
        cyl((sx * 1.15, -2.0, 1.6), 0.07, 2.0, "steel", "Z", 10, 0.005)       # tubi di scarico verticali
        cyl((sx * 1.15, -2.0, 2.65), 0.09, 0.08, "trim", "Z", 10, 0.01)
    box((0, 2.18, 0.78), (W - 0.1, 0.2, 0.4), "trim", 0.05, seg=2)             # paraurti
    for k in range(5):
        box((0, 2.14, 1.0 + k * 0.1), (1.4, 0.02, 0.04), "steel", 0, seg=1)
    box((0, 2.12, 1.3), (1.5, 0.05, 0.6), "trim", 0.03)
    box((0, 2.08, 2.95), (1.6, 0.05, 0.1), "lamp", 0.01)                       # fanalini sul tetto
    for x in (-0.6, -0.2, 0.2, 0.6):
        box((x, 2.1, 3.1), (0.14, 0.04, 0.08), "yellow", 0.01)
    for sx in (1, -1):                         # parafanghi
        box((sx * 1.15, 1.4, 1.1), (0.45, 1.1, 0.06), "paint", 0.03)
        box((sx * 1.15, -1.2, 1.15), (0.5, 2.0, 0.06), "paint", 0.03)
    label(W, 1.25, 1.4, 0.27)      # Scritta sulla porta, sotto il finestrino (prima copriva vetro e battute)
    seam(W / 2 + 0.002, 0.45, 2.02, 1.08, 2.76)
    handle(W / 2, 0.62, 1.66)
    for sx in (1, -1):
        box((sx * (W / 2 + 0.006), 1.35, 2.2), (0.02, 0.025, 0.8), "trim", 0, seg=1)            # montante del finestrino
        cyl((sx * 1.12, -0.7, 0.62), 0.315, 0.06, "trim", "Y", 18, 0.006)                        # fasce dei serbatoi
        cyl((sx * 1.12, -0.35, 0.95), 0.06, 0.05, "trim", "Z", 12, 0.006)
        box((sx * 0.75, -2.32, 0.82), (0.34, 0.05, 0.14), "red", 0.01)                          # fanali del telaio
    stencil("MDSC-05", 0.09, W / 2 + 0.008, 0.8, 1.13, "trim")
    stencil("GVW 18 T  AIR 8 BAR", 0.055, W / 2 + 0.008, 1.55, 1.13, "trim")
    wipers(2.14, 1.82, 0.55, 0.0)
    side_lights(W / 2 + 0.004, (0.3, 1.9), 1.1)
    flaps(W / 2 - 0.15, (-2.28,), 0.55, 0.55)
    plate(2.29, 0.7, True, "MD 0509"); plate(-2.36, 0.82, False, "MD 0509")
    box((0, -2.3, 0.82), (1.9, 0.1, 0.18), "trim", 0.02)
    box((0, 0.14, 1.75), (1.6, 0.04, 0.55), "trim", 0.01)                                        # lunotto
    box((0, 0.115, 1.75 + 0.55), (1.3, 0.012, 0.45), "glass", 0, seg=1)
    box((0.0, -0.55, 1.16), (1.5, 0.55, 0.32), "olive" if "olive" in MATS else "trim", 0.04)       # cassa attrezzi dietro la cabina
    box((0.0, -0.83, 1.18), (0.2, 0.02, 0.08), "steel", 0.004)
else:   # ambulanza
    L, W, H = 5.0, 2.0, 2.7
    low = raw_box((0, 0, 0.82), (W, L, 0.9))
    fin(low, "paint", 0.1, 3)
    for sx in (1, -1):
        for wy in (1.55, -1.45):
            cut(low, raw_cyl((sx * (W / 2 - 0.05), wy, 0.42), 0.55, 0.5, "X", 28))
    prism([(2.5, 1.2), (1.75, 2.1), (1.2, 2.15), (1.2, 1.2)], W / 2 - 0.05, "paint", 0.08, 2)     # cabina
    box((0, -0.55, 1.8 + 0.4), (W - 0.1, 3.3, 1.35), "paint", 0.12, seg=3)                        # vano sanitario
    box((0, 1.55, 1.62), (1.6, 0.012, 0.75), "glass", 0, rot=(math.radians(-48), 0, 0), seg=1)
    for sx in (1, -1):
        box((sx * (W / 2 - 0.05 + 0.006), 1.55, 1.7), (0.012, 0.75, 0.5), "glass", 0, seg=1)
        box((sx * (W / 2 - 0.05 + 0.004), 1.55, 1.7), (0.014, 0.8, 0.55), "trim", 0, seg=1)
        box((sx * (W / 2 - 0.05 + 0.006), -0.6, 2.05), (0.012, 1.2, 0.45), "glass", 0, seg=1)   # finestra vano
        box((sx * (W / 2 - 0.05 + 0.004), -0.6, 2.05), (0.014, 1.25, 0.5), "trim", 0, seg=1)
        for y in (1.0, -1.25):
            box((sx * (W / 2 + 0.0), y, 1.2), (0.014, 0.02, 1.0), "trim", 0)
        box((sx * (W / 2 + 0.012), 0.7, 1.15), (0.03, 0.17, 0.03), "steel", 0.004)
        mirror(sx, 1.95, 1.8)
        box((sx * (W / 2 + 0.003), -0.1, 1.2), (0.01, 4.6, 0.2), "blue", 0)         # fascia laterale
        box((sx * (W / 2 + 0.003), -0.1, 0.95), (0.01, 4.6, 0.06), "yellow", 0)
        box((sx * W * 0.5, 0.05, 0.46), (0.08, 1.8, 0.05), "trim", 0.01)
        hlamp(sx * 0.7, L / 2 + 0.01, 1.05)
        tail(sx * 0.85, -L / 2 + 0.01, 1.4, 0.14, 0.5)
        box((sx * 0.4, L / 2 + 0.01, 0.62), (0.14, 0.04, 0.08), "lamp", 0.01)
    box((0, L / 2 - 0.02, 0.9), (1.2, 0.06, 0.32), "trim", 0.02)
    for k in range(4):
        box((0, L / 2 + 0.02, 0.8 + k * 0.07), (1.1, 0.02, 0.03), "steel", 0, seg=1)
    box((0, L / 2 + 0.07, 0.52), (W - 0.05, 0.18, 0.24), "trim", 0.05, seg=2)
    box((0, -L / 2 - 0.07, 0.52), (W - 0.05, 0.18, 0.24), "trim", 0.05, seg=2)
    box((0, -L / 2 + 0.005, 1.3), (0.02, 0.03, 1.5), "trim", 0)                          # porte posteriori
    for x in (-0.5, 0.5):
        box((x, -L / 2 + 0.01, 1.8), (0.7, 0.012, 0.5), "glass", 0, seg=1)
    box((0, -L / 2 + 0.01, 1.3), (1.9, 0.02, 0.04), "blue", 0)
    # barra lampeggiante sul tetto e luci azzurre
    box((0, 1.1, 2.18), (1.25, 0.3, 0.1), "trim", 0.03)
    for x in (-0.45, 0.45):
        box((x, 1.1, 2.26), (0.4, 0.26, 0.08), "blue", 0.03)
    box((0, 1.1, 2.26), (0.3, 0.26, 0.08), "red", 0.03)
    box((0, -1.2, 2.72), (1.6, 0.5, 0.12), "trim", 0.03)     # condizionatore
    # simbolo di soccorso generico: croce bianca su quadrato blu, senza emblemi protetti
    for sx in (1, -1):
        box((sx * (W / 2 + 0.005), -1.55, 1.95), (0.012, 0.5, 0.5), "blue", 0)
        box((sx * (W / 2 + 0.008), -1.55, 1.95), (0.012, 0.36, 0.09), "decal", 0)
        box((sx * (W / 2 + 0.008), -1.55, 1.95), (0.012, 0.09, 0.36), "decal", 0)
    label(W - 0.1, -0.35, 2.62, 0.23)      # Sulla parete del vano (prima galleggiava nello stacco fra pianale e vano)
    stencil("MEDICAL UNIT", 0.13, W / 2 - 0.038, -0.6, 1.64, "mdsc")
    stencil("MDSC-02", 0.1, W / 2 + 0.01, -2.1, 0.78, "trim")
    seam(W / 2 + 0.002, 1.05, 1.72, 0.62, 1.24)
    handle(W / 2, 1.14, 1.14)
    seam(W / 2 - 0.046, 0.35, 1.0, 1.58, 2.6)                                       # porta laterale del vano
    handle(W / 2 - 0.05, 0.45, 1.9)
    wipers(1.93, 1.36, 0.4, math.radians(-48))
    side_lights(W / 2 - 0.045, (0.9, -2.0), 2.78)
    flaps(W / 2 - 0.2, (0.9, -2.1), 0.36)
    for x in (-0.25, 0.25): box((x, -L / 2 - 0.0, 1.35), (0.035, 0.03, 0.22), "steel", 0.004)
    box((0, -L / 2 - 0.2, 0.36), (1.4, 0.24, 0.05), "steel", 0.008)                  # pedana
    plate(L / 2 + 0.17, 0.52, True, "MD 0217"); plate(-L / 2 - 0.17, 0.62, False, "MD 0217")
exec(compile(open(os.path.join(_D, "_mdsc_tail.py")).read(), "tail", "exec"), globals())
