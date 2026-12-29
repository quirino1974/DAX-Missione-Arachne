# Libreria cadaveri MDSC (Blender, modelli propri riusabili): corpo disteso con viso (occhi, sopracciglia, naso, orecchie, bocca), capelli, mani con dita,
# indumenti (camice / tuta / divisa), scarpe e sangue. Origine al centro del bacino, a terra; testa verso +Y Blender (= -Z in Godot dopo l'export).
# Uso: BODY=<camice|tuta|divisa> POSE=<prono|supino> [HAIR=brown|grey|black|blond] [SKIN=0..2] blender -b --python bodies.py -- <uscita.glb>
import bpy, math, os, sys
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1]
BODY = os.environ.get("BODY", "camice")
POSE = os.environ.get("POSE", "prono")
HAIR = os.environ.get("HAIR", "brown")
SKIN = int(os.environ.get("SKIN", "0"))
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, col, rough=0.7, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m

SK = [(0.74, 0.56, 0.46), (0.62, 0.45, 0.36), (0.8, 0.66, 0.56)][SKIN % 3]
HC = {"brown": (0.16, 0.1, 0.07), "grey": (0.5, 0.5, 0.48), "black": (0.03, 0.03, 0.035), "blond": (0.55, 0.42, 0.2)}[HAIR]
M = {
    "skin": mat("Pelle", SK, 0.55), "skin_d": mat("PelleScura", tuple(c * 0.7 for c in SK), 0.6),
    "lip": mat("Labbra", (0.5, 0.25, 0.22), 0.5), "hair": mat("Capelli", HC, 0.8), "dark": mat("Nero", (0.02, 0.02, 0.02), 0.6),
    "white": mat("CamiceBianco", (0.78, 0.77, 0.72), 0.9), "dirty": mat("CamiceSporco", (0.55, 0.53, 0.47), 0.95),
    "trou": mat("Pantaloni", (0.11, 0.11, 0.13), 0.85), "shirt": mat("Camicia", (0.5, 0.6, 0.7), 0.85), "tie": mat("Cravatta", (0.35, 0.05, 0.06), 0.7),
    "overall": mat("Tuta", (0.17, 0.23, 0.3), 0.9), "overall_d": mat("TutaScura", (0.1, 0.14, 0.19), 0.9),
    "uni": mat("Divisa", (0.2, 0.24, 0.14), 0.9), "uni_d": mat("DivisaScura", (0.12, 0.15, 0.09), 0.9),
    "boot": mat("Stivali", (0.04, 0.035, 0.03), 0.5), "shoe": mat("Scarpe", (0.07, 0.045, 0.03), 0.5), "steel": mat("Acciaio", (0.5, 0.5, 0.5), 0.35, 0.9),
    "yellow": mat("Giallo", (0.8, 0.6, 0.05), 0.6), "badge": mat("Badge", (0.85, 0.85, 0.8), 0.5), "sock": mat("Calze", (0.8, 0.8, 0.78), 0.9),
    "blood": mat("Sangue", (0.22, 0.015, 0.015), 0.25), "blood_d": mat("SangueSecco", (0.09, 0.01, 0.01), 0.5),
}

TWIST = False

def _tw(o):
    if TWIST and o.location.y > 0.0:
        k = min(1.0, o.location.y / 0.45)
        a = tw * k
        x, y = o.location.x, o.location.y
        o.location.x = x * math.cos(a) - y * math.sin(a)
        o.location.y = x * math.sin(a) + y * math.cos(a)
        o.rotation_euler.z += a
    return o

def fin(o, m, smooth=True):
    o.data.materials.clear()
    o.data.materials.append(M[m])
    if smooth:
        bpy.ops.object.shade_smooth()
    return _tw(o)

def ball(c, r, m, sc=(1, 1, 1), seg=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=max(6, seg // 2), radius=r, location=c)
    o = bpy.context.object
    o.scale = sc
    return fin(o, m)

def box(c, s, m, rot=(0, 0, 0), bevel=0.004):
    bpy.ops.mesh.primitive_cube_add(location=c, rotation=rot)
    o = bpy.context.object
    o.scale = (s[0] / 2, s[1] / 2, s[2] / 2)
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        md = o.modifiers.new("b", "BEVEL")
        md.width = bevel
        md.segments = 2
        bpy.ops.object.modifier_apply(modifier="b")
    return fin(o, m)

def limb(a, b, r1, r2, m, seg=14):
    a = Vector(a); b = Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r1, radius2=r2, depth=d.length, location=(a + b) / 2)
    o = bpy.context.object
    o.rotation_euler = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_euler()
    fin(o, m)
    ball(a, r1, m, seg=seg)
    ball(b, r2, m, seg=seg)
    return o

s = 1.0 if POSE == "supino" else -1.0       # lato del petto: +Z se supino, -Z se prono
FZ = Vector((0, 0, s))
TZ = 0.12                                    # quota dell'asse del tronco da terra

# ---------------------------------------------------------------- pose: giunti principali (x, y, z); pose spezzate e asimmetriche, busto ruotato (tw)
if POSE == "prono":
    tw = -0.32
    arm = {1: [(0.21, 0.46, 0.09), (0.36, 0.78, 0.06), (0.34, 1.08, 0.035)],            # destra: tesa in avanti
           -1: [(-0.2, 0.46, 0.09), (-0.4, 0.5, 0.12), (-0.2, 0.68, 0.1)]}               # sinistra: piegata sotto la testa
    leg = {1: [(0.1, -0.02, 0.1), (0.36, -0.22, 0.12), (0.2, -0.5, 0.07)],                # destra: ginocchio piegato in fuori
           -1: [(-0.1, -0.02, 0.1), (-0.12, -0.46, 0.07), (-0.3, -0.9, 0.05)]}            # sinistra: tesa, piede girato
    turn = 1.2
else:
    tw = 0.4
    arm = {1: [(0.2, 0.46, 0.09), (0.34, 0.56, 0.2), (0.1, 0.68, 0.22)],                  # destra: avambraccio sollevato sul volto
           -1: [(-0.2, 0.46, 0.09), (-0.5, 0.4, 0.05), (-0.78, 0.3, 0.04)]}               # sinistra: scagliato di lato
    leg = {1: [(0.1, -0.02, 0.1), (0.34, -0.4, 0.07), (0.46, -0.82, 0.05)],               # destra: tesa e aperta
           -1: [(-0.1, -0.02, 0.1), (-0.3, -0.3, 0.3), (-0.05, -0.5, 0.07)]}               # sinistra: ginocchio alzato, piede a terra
    turn = -0.7

def twp(x, y, z, k=1.0):
    a = tw * k
    return (x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a), z)

# ---------------------------------------------------------------- materiali per indumento
if BODY == "camice":
    top, topd, bot, under = "white", "dirty", "trou", "shirt"
elif BODY == "tuta":
    top, topd, bot, under = "overall", "overall_d", "overall", "overall"
else:
    top, topd, bot, under = "uni", "uni_d", "uni", "uni"
shoe = "shoe" if BODY == "camice" else "boot"

# tronco e bacino
def rz(o, a):
    o.rotation_euler = (0, 0, a)
    return o
rz(ball(twp(0, 0.26, TZ, 0.6), 0.19, under if BODY == "camice" else top, (1.0, 1.55, 0.62)), tw * 0.6)   # torace
ball((0, -0.02, TZ - 0.01), 0.17, bot, (1.0, 0.8, 0.6))                                   # bacino
rz(ball(twp(0, 0.36, TZ, 1.0), 0.2, top, (1.05, 1.0, 0.62), 18), tw)                      # spalle
# collo
limb(twp(0, 0.52, TZ, 1.0), twp(0, 0.6, TZ + 0.01, 1.0), 0.05, 0.045, "skin")

# gambe e scarpe
for k in (1, -1):
    h, kn, an = [Vector(p) for p in leg[k]]
    limb(h, kn, 0.085, 0.062, bot)
    limb(kn, an, 0.062, 0.05, bot)
    fdir = (an - kn).normalized()
    sole_c = an + fdir * 0.09 + Vector((0, 0, -0.01))
    ball(an + fdir * 0.02, 0.055, "sock", seg=10)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=0.06, location=sole_c + Vector((0, 0, 0.005)))
    sh = bpy.context.object
    sh.scale = (0.95, 2.0, 0.85)
    sh.rotation_euler = Vector((0, 1, 0)).rotation_difference(Vector((fdir.x, fdir.y, 0)).normalized()).to_euler()
    fin(sh, shoe)
    box(sole_c + Vector((0, 0, -0.04)), (0.09, 0.2, 0.02), "dark", rot=sh.rotation_euler, bevel=0.006)
    if BODY != "camice":
        ball(kn + Vector((0, 0, 0.012)), 0.066, bot, (1.1, 1.0, 1.0), 10)             # ginocchio rinforzato

# braccia, maniche e mani
def hand(wrist, forearm_dir, side):
    d = Vector(forearm_dir).normalized()
    palm = wrist + d * 0.055
    ball(palm, 0.04, "skin", (1.15, 1.3, 0.55), 12)
    perp = Vector((0, 0, 1)).cross(d).normalized()
    if perp.length < 0.1:
        perp = Vector((1, 0, 0))
    spread = [-1.5, -0.5, 0.5, 1.5]
    for i, sp in enumerate(spread):
        base = palm + d * 0.04 + perp * sp * 0.017
        ln = [0.055, 0.066, 0.06, 0.046][i]
        curl = 0.012 * (1 + (i % 2))
        tip = base + (d + perp * sp * 0.12).normalized() * ln + Vector((0, 0, -curl * 0.3))
        limb(base, tip, 0.0087, 0.0072, "skin", 8)
        ball(tip, 0.0072, "skin_d", (1, 1, 0.8), 6)
    th = palm + perp * (0.034 * (-1 if side > 0 else 1)) + d * 0.0
    thtip = th + (d * 0.7 + perp * 0.5 * (-1 if side > 0 else 1)).normalized() * 0.05
    limb(th, thtip, 0.0105, 0.0085, "skin", 8)

for k in (1, -1):
    sh, el, wr = [Vector(p) for p in arm[k]]
    limb(sh, el, 0.058, 0.05, top)
    limb(el, wr, 0.05, 0.04, top)
    cuff = wr - (wr - el).normalized() * 0.02
    limb(cuff, wr + (wr - el).normalized() * 0.005, 0.043, 0.043, "dirty" if BODY == "camice" else topd, 12)
    hand(wr, wr - el, k)
    if BODY == "camice":
        pass
# orologio al polso destro
w0 = Vector(arm[1][2])
box(w0 + Vector((0, 0, 0.03 * s * -1 if False else 0.03)), (0.05, 0.035, 0.012), "steel")
box(w0 + Vector((0, 0, 0.037)), (0.036, 0.024, 0.006), "dark")

# ---------------------------------------------------------------- indumenti: camice / tuta / divisa
TWIST = True
cz = TZ + 0.0
if BODY == "camice":
    ball((0, 0.12, cz + 0.005), 0.2, top, (1.0, 2.4, 0.55), 20)                     # camice lungo fino a meta' coscia
    ball((0, -0.12, cz - 0.01), 0.2, top, (1.1, 1.2, 0.58), 16)
    for sx in (-1, 1):                                                                 # falde del camice aperte sulle gambe
        box((sx * 0.2, -0.28, 0.042), (0.12, 0.28, 0.022), top, rot=(0, 0, sx * 0.2), bevel=0.006)
    # colletto, risvolti, bottoni, tasche, taschino con penna
    box((0.07 * -1, 0.5, cz + 0.07 * s), (0.1, 0.05, 0.018), top, rot=(0, 0, 0.5 * s))
    box((0.07, 0.5, cz + 0.07 * s), (0.1, 0.05, 0.018), top, rot=(0, 0, -0.5 * s))
    for i in range(4):
        ball((0, 0.4 - i * 0.12, cz + 0.135 * s), 0.0105, "badge", (1, 1, 0.5), 8)
    for sx in (-1, 1):
        box((sx * 0.11, -0.1, cz + 0.118 * s), (0.11, 0.015, 0.012), topd)            # tasche basse
        box((sx * 0.11, -0.1 - 0.05, cz + 0.115 * s), (0.11, 0.1, 0.006), topd, bevel=0.002)
    box((0.1, 0.34, cz + 0.152 * s), (0.07, 0.07, 0.01), topd)                         # taschino
    box((0.105, 0.37, cz + 0.16 * s), (0.008, 0.07, 0.008), "yellow")                  # penna
    box((-0.1, 0.34, cz + 0.152 * s), (0.055, 0.04, 0.008), "badge")                   # badge
    box((-0.1, 0.35, cz + 0.158 * s), (0.04, 0.012, 0.004), "dark")
    # cravatta e colletto della camicia
    if POSE == "supino":
        box((0, 0.36, cz + 0.128), (0.032, 0.2, 0.008), "tie", rot=(0.0, 0, 0))
else:
    ball((0, 0.12, cz + 0.005), 0.2, top, (1.08, 2.4, 0.68), 20)
    ball((0, -0.06, cz), 0.185, bot, (1.05, 1.2, 0.58), 16)
    box((0, 0.06, cz + 0.002), (0.41, 0.045, 0.2 * 0.5), "dark" if BODY == "divisa" else "yellow", bevel=0.006) if False else None
    # cintura con fibbia
    bpy.ops.mesh.primitive_torus_add(location=(0, 0.04, cz), major_radius=0.19, minor_radius=0.016, major_segments=24, minor_segments=8)
    bt = bpy.context.object
    bt.scale = (1.0, 0.8, 0.52)
    bt.rotation_euler = (math.pi / 2, 0, 0)
    fin(bt, "dark")
    box((0, 0.04, cz + 0.105 * s), (0.04, 0.03, 0.012), "steel")
    # colletto, cerniera / bottoni, tasche, spalline
    box((0, 0.5, cz + 0.06 * s), (0.16, 0.04, 0.02), topd)
    box((0, 0.2, cz + 0.128 * s), (0.014, 0.58, 0.006), "dark" if BODY == "tuta" else topd)
    for sx in (-1, 1):
        box((sx * 0.1, 0.3, cz + 0.145 * s), (0.08, 0.075, 0.01), topd)                # tasche del petto
        box((sx * 0.1, 0.337, cz + 0.151 * s), (0.08, 0.02, 0.01), topd)               # patte
        box((sx * 0.13, 0.45, cz + 0.1 * s), (0.07, 0.04, 0.012), "yellow" if BODY == "divisa" else topd)   # spalline
    if BODY == "tuta":
        box((0.0, 0.3, cz + 0.152 * s), (0.07, 0.03, 0.006), "badge")                   # targhetta col nome
        box((-0.11, 0.1, cz + 0.13 * s), (0.1, 0.008, 0.01), "yellow")                 # bande rifrangenti
        box((0.11, 0.1, cz + 0.13 * s), (0.1, 0.008, 0.01), "yellow")

# pieghe del tessuto sul lato visibile (+Z): creste oblique sul busto e sulle anche, grinze ai gomiti
TWIST = True
zv = cz + (0.118 if POSE == "supino" else 0.1)
for k in range(7):
    yy = 0.05 + k * 0.075
    ang = (0.5 if k % 2 == 0 else -0.45) + 0.05 * k
    box((0.0 + 0.03 * ((k * 5) % 3 - 1), yy, zv + 0.008), (0.2 - 0.012 * k, 0.014, 0.012), topd if BODY != "camice" else "dirty", rot=(0, 0, ang), bevel=0.004)
for k in range(4):
    box((0.0, -0.1 - k * 0.05, cz + 0.085), (0.17, 0.013, 0.01), topd if BODY != "camice" else "dirty", rot=(0, 0, 0.3 * (-1) ** k), bevel=0.003)
TWIST = False
for k in (1, -1):
    el = Vector(arm[k][1])
    for r in range(3):
        bpy.ops.mesh.primitive_torus_add(location=el + Vector((0, 0.02 * (r - 1), 0)), major_radius=0.05, minor_radius=0.006, major_segments=14, minor_segments=5)
        tt = bpy.context.object
        tt.rotation_euler = Vector((0, 0, 1)).rotation_difference((Vector(arm[k][2]) - el).normalized()).to_euler()
        fin(tt, "dirty" if BODY == "camice" else topd)
# retro: cucitura centrale e tasche posteriori visibili quando prono
b = -s
box((0, 0.22, cz + 0.128 * b), (0.012, 0.62, 0.004), topd)
for sx in (-1, 1):
    box((sx * 0.09, -0.1, cz + 0.11 * b), (0.1, 0.09, 0.005), topd, bevel=0.002)

TWIST = False
# ---------------------------------------------------------------- testa e volto
hc = Vector(twp(0, 0.72, TZ + 0.02, 1.0))
f = Vector((math.sin(turn), 0, s * math.cos(turn))).normalized()      # direzione del viso
u = Vector((0, 1, 0))                                                   # alto della testa
r = f.cross(u).normalized()
def hp(a, b, c):
    return hc + f * a + u * b + r * c
ball(hc, 0.1, "skin", (0.92, 1.18, 0.98), 20)
ball(hp(0.045, -0.075, 0), 0.055, "skin", (1.0, 0.8, 1.2), 14)        # mandibola
ball(hp(0.0, -0.015, 0.0), 0.1, "skin", (0.9, 1.05, 0.95), 16)
# capelli: calotta sul retro e sulla sommita'
ball(hc - f * 0.012 + u * 0.018, 0.106, "hair", (0.9, 1.03, 0.98), 20)
ball(hp(-0.03, 0.065, 0), 0.085, "hair", (1.1, 0.8, 1.1), 14)
for sg in (-1, 1):
    ball(hp(0.0, 0.035, sg * 0.085), 0.046, "hair", (0.75, 1.1, 0.5), 10)        # basette
    ball(hp(-0.005, 0.0, sg * 0.098), 0.026, "skin", (0.35, 1.0, 0.8), 10)       # orecchio
    ball(hp(0.088, 0.015, sg * 0.04), 0.0125, "dark", (0.6, 0.4, 1.3), 8)        # occhio chiuso
    ball(hp(0.086, 0.04, sg * 0.04), 0.014, "hair", (0.5, 0.35, 1.6), 8)         # sopracciglio
    ball(hp(0.076, -0.045, sg * 0.016), 0.012, "skin_d", (0.7, 0.7, 0.8), 8)     # narice
ball(hp(0.098, -0.02, 0), 0.0215, "skin", (1.1, 1.3, 0.85), 10)                  # naso
ball(hp(0.088, -0.065, 0), 0.0165, "lip", (0.5, 0.45, 1.9), 10)                  # bocca
ball(hp(0.085, -0.052, 0), 0.0105, "lip", (0.45, 0.4, 1.8), 8)
ball(hp(0.07, 0.0, 0), 0.01, "skin_d", (0.5, 0.5, 0.5), 6)

# ---------------------------------------------------------------- sangue: la pozza e gli schizzi sono decal in gioco (convoy.gd _corpse); qui solo le macchie sul tessuto
TWIST = False
# macchie sul tessuto (sul lato visibile)
for i, (px, py, rr) in enumerate([(0.06, 0.2, 0.05), (-0.04, 0.1, 0.035), (0.1, -0.05, 0.03)]):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=rr, location=(px, py, cz + 0.138 * -s if POSE == "prono" else cz + 0.138))
    o = bpy.context.object
    o.scale = (1, 1, 0.1)
    fin(o, "blood_d")

bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True)
print("DAXBODY", BODY, POSE, len([o for o in bpy.data.objects]))
