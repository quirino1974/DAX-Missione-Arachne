"""Pista D - props Quaternius rifatti in Blender, PBR procedurale cotto (1K), decimati.
Uso: blender -b --python props_d.py -- prop=Stool|all [out=DIR] [size=1024] [ratio=0.6]
Convenzione: Z su, base a z=0, fronte verso -Y (come il vecchio +Z glTF). Output: <out>/<Nome>.glb"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib_d.py")).read())

def sq_legs(K, xs, ys, h, w, m, bev=0.004):
    for x in xs:
        for y in ys:
            K.box((x, y, h / 2), (w, w, h), m, bev=bev, seg=2)

def screws_grid(K, pts, nrm, r, m, cross=False):
    for i, p in enumerate(pts):
        K.screw(p, nrm, r, m, cross=cross, rot=0.6 * i)

# ---------------------------------------------------------------- Stool
def stool():
    K = Kit("Stool", ["wood", "wood_z", "wood_dark", "wood_pale", "iron"])
    K.cyl((0, 0, 0.55), 0.24, 0.055, "wood", "Z", 40, bev=0.006, bseg=2)
    K.cyl((0, 0, 0.515), 0.225, 0.02, "wood_dark", "Z", 40, bev=0.003)       # fascia sotto
    for sx in (-1, 1):
        for sy in (-1, 1):
            top = (sx * 0.12, sy * 0.12, 0.52); foot = (sx * 0.175, sy * 0.175, 0.0)
            rod(K, foot, top, 0.026, "wood_z", 16, bev=0.002, r2=0.021)
            K.cyl((sx * 0.12, sy * 0.12, 0.579), 0.0185, 0.004, "wood_pale", "Z", 16, bev=0.001)   # tenone passante
            K.cyl((foot[0], foot[1], 0.004), 0.027, 0.008, "iron", "Z", 16, bev=0.0015)              # puntale
    for z in (0.2,):
        f = z / 0.52
        pts = [((sx * (0.175 - 0.055 * f)), (sy * (0.175 - 0.055 * f)), z) for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
        for a, b in zip(pts, pts[1:] + pts[:1]):
            rod(K, a, b, 0.014, "wood_dark", 10, bev=0.001)
    return K

# ---------------------------------------------------------------- Bucket_Metal
def bucket_metal():
    K = Kit("Bucket_Metal", ["iron", "steel_dull", "rust"])
    h = 0.35; rb, rt = 0.19, 0.236
    def r_at(z): return rb + (rt - rb) * z / h
    out = [(0.0, 0.0), (0.0, rb - 0.012), (0.008, rb), (0.012, rb)]
    for z in (0.06, 0.12, 0.17, 0.22, 0.28, 0.33):
        out.append((z, r_at(z) + (0.0055 if abs(z - 0.17) < 0.001 else 0)))
    for t in (0.15, 0.17, 0.19):
        pass
    rim = [(0.345, r_at(0.345) + 0.004), (0.352, rt + 0.009), (0.359, rt + 0.009), (0.364, rt + 0.003), (0.362, rt - 0.005), (0.355, rt - 0.008)]
    inn = [(0.34, r_at(0.34) - 0.003), (0.2, r_at(0.2) - 0.0035), (0.03, rb - 0.0035), (0.016, rb - 0.012), (0.016, 0.0)]
    K.lathe((0, 0, 0), out + rim + inn, "iron", "Z", 48)
    K.cyl((0, 0, 0.0), rb + 0.006, 0.016, "steel_dull", "Z", 48, bev=0.003)              # cerchio di fondo
    # costole di rinforzo in rilievo
    for z in (0.11, 0.24):
        K.lathe((0, 0, 0), [(z - 0.008, r_at(z - 0.008) - 0.001), (z - 0.004, r_at(z) + 0.0045), (z + 0.004, r_at(z) + 0.0045), (z + 0.008, r_at(z + 0.008) - 0.001)], "iron", "Z", 48)
    # orecchie del manico ribattute
    for sx in (-1, 1):
        x = sx * (rt + 0.002)
        K.box((x, 0, 0.315), (0.012, 0.05, 0.05), "steel_dull", bev=0.003)
        K.rivet((x + sx * 0.006, 0.014, 0.322), (sx, 0, 0), 0.0045, "steel_dull")
        K.rivet((x + sx * 0.006, -0.014, 0.322), (sx, 0, 0), 0.0045, "steel_dull")
        K.cyl((x + sx * 0.012, 0, 0.32), 0.0085, 0.028, "steel_dull", "Y", 12, bev=0.001)
    arc_ = [((rt + 0.012) * math.cos(a), 0, 0.322 + 0.17 * math.sin(a)) for a in [PI * i / 24 for i in range(25)]]
    tube(K, arc_, 0.0042, "steel_dull", seg=8, cap=True)
    K.cyl((0, 0, 0.322 + 0.17), 0.011, 0.07, "rust", "Y", 12, bev=0.002)                    # impugnatura
    return K

# ---------------------------------------------------------------- Bucket_Wooden_1
def bucket_wood():
    K = Kit("Bucket_Wooden_1", ["wood", "wood_dark", "wood_pale", "iron", "rope"])
    n = 18; h = 0.29; rb, rt = 0.182, 0.215; tilt = math.atan2(rt - rb, h)
    for i in range(n):
        a = 2 * PI * i / n; rm = (rb + rt) / 2 + 0.008
        wd = 2 * PI * rm / n * 0.985
        K.box((rm * math.cos(a), rm * math.sin(a), h / 2 + 0.005), (0.016, wd, h + 0.004 + 0.004 * (i % 3)), "wood" if i % 2 else "wood_dark", rot=(0, tilt, a), bev=0.0018)
    K.cyl((0, 0, 0.026), rb - 0.004, 0.018, "wood_pale", "Z", 36, bev=0.002)              # fondo interno
    K.cyl((0, 0, 0.012), rb + 0.002, 0.012, "wood_dark", "Z", 36, bev=0.002)
    for z, w in ((0.055, 0.026), (0.225, 0.026)):
        ro = rb + (rt - rb) * z / h + 0.019
        K.lathe((0, 0, 0), [(z - w / 2, ro - 0.006), (z - w / 2, ro), (z + w / 2, ro), (z + w / 2, ro - 0.006), (z - w / 2, ro - 0.006)], "iron", "Z", 48)
        for k in range(2):
            a = 0.4 + k * 2.5
            K.rivet((ro * math.cos(a), ro * math.sin(a), z), (math.cos(a), math.sin(a), 0), 0.0045, "iron")
    # manico di corda passante in due fori
    for sx in (-1, 1):
        K.cyl((sx * (rt + 0.002), 0, 0.255), 0.012, 0.012, "wood_dark", "X", 12, bev=0.002, rot=(0, 0, 0)) if False else None
    arc_ = [((rt + 0.005) * math.cos(a), 0, 0.265 + 0.1 * math.sin(a)) for a in [PI * i / 30 for i in range(31)]]
    tube(K, arc_, 0.0075, "rope", lobes=3, seg=9, twist=0.9, lobe_amp=0.22)
    return K

# ---------------------------------------------------------------- Rope_1
def rope():
    K = Kit("Rope_1", ["rope", "wood_pale"])
    pts = spiral(0, 0, 0.022, 0.085, 0.265, 3.7, 0.0085, n_per=80)
    last = Vector(pts[-1]); ang = 2 * PI * 3.7
    tail = [tuple(last + Vector((math.cos(ang + 0.3) * s * 0.0 + (-math.sin(ang)) * s * 0.35, math.cos(ang) * s * 0.35, 0.0)) + Vector((0, 0, 0.0))) for s in [i / 14 for i in range(1, 15)]]
    tail = [(p[0], p[1], 0.022 + 0.006 * math.sin(i * 0.4)) for i, p in enumerate(tail)]
    pts = pts + tail
    tube(K, pts, lambda t: 0.0205, "rope", lobes=3, seg=12, twist=0.62, lobe_amp=0.16)
    # fasciatura dell'estremita'
    e = Vector(pts[-1]); d = (Vector(pts[-1]) - Vector(pts[-3])).normalized()
    rod(K, tuple(e - d * 0.03), tuple(e + d * 0.0), 0.0235, "wood_pale", 10, bev=0.0008)
    return K

# ---------------------------------------------------------------- Shelf_Simple
def shelf():
    K = Kit("Shelf_Simple", ["wood", "wood_y", "wood_dark", "iron", "steel_dull"])
    yb = -0.02
    K.box((0, yb - 0.15, 0.092), (1.18, 0.30, 0.036), "wood", bev=0.0035)
    K.box((0, yb - 0.0125, 0.135), (1.14, 0.025, 0.07), "wood_dark", bev=0.003)         # alzatina
    K.box((0, yb - 0.288, 0.082), (1.12, 0.022, 0.044), "wood_dark", bev=0.003)         # cornice anteriore sotto il ripiano
    for sx in (-1, 1):
        x = sx * 0.43
        K.box((x, yb - 0.005, -0.06), (0.05, 0.010, 0.29), "iron", bev=0.002)
        K.slab([(0.0, 0.074), (-0.27, 0.074), (-0.27, 0.058), (-0.04, -0.17), (0.0, -0.17)], 0.012, (x, yb, 0), "iron", plane="YZ", bev=0.0016, rad=0.004)
        for z in (-0.16, 0.0):
            K.screw((x, yb - 0.010, z), (0, -1, 0), 0.0085, "steel_dull", cross=(z < -0.1), rot=0.7 * z)
        for y in (-0.08, -0.22):
            K.screw((x, yb + y, 0.0745 + 0.0), (0, 0, 1), 0.0065, "steel_dull", rot=y * 7)
    return K

# ---------------------------------------------------------------- Torch_Metal
def torch():
    K = Kit("Torch_Metal", ["iron", "wood_z", "cloth_dark", "tar", "steel_dull", "rust"])
    K.box((0, -0.007, 0.0), (0.12, 0.012, 0.24), "iron", bev=0.003, seg=2)
    for sx in (-1, 1):
        for sz in (-1, 1):
            K.rivet((sx * 0.04, -0.013, sz * 0.09), (0, -1, 0), 0.0075, "steel_dull")
    # braccio piegato + anello di sostegno
    arm = [(0, -0.012, -0.03), (0, -0.07, -0.05), (0, -0.14, -0.1), (0, -0.19, -0.13)]
    tube(K, arm, 0.011, "iron", seg=10)
    dirv = Vector((0, -0.13, 0.58)).normalized(); q = Vector((0, 0, 1)).rotation_difference(dirv); er = tuple(q.to_euler("XYZ"))
    foot = Vector((0, -0.17, -0.28)); base = lambda s: foot + dirv * s
    rod(K, tuple(base(0.0)), tuple(base(0.62)), 0.026, "wood_z", 16, bev=0.002, r2=0.021)
    K.lathe(tuple(base(0.25)), [(0, 0.032), (0.0, 0.0), ] , "iron", "Z", 20, rot=er) if False else None
    K.lathe(tuple(base(0.27)), [(-0.014, 0.0285), (-0.014, 0.036), (0.014, 0.036), (0.014, 0.0285), (-0.014, 0.0285)], "iron", "Z", 24, rot=er)    # anello
    K.lathe(tuple(base(0.27)), [(-0.003, 0.034), (-0.003, 0.04), (0.003, 0.04), (0.003, 0.034), (-0.003, 0.034)], "steel_dull", "Z", 24, rot=er) if False else None
    K.lathe(tuple(base(0.46)), [(-0.01, 0.0), (-0.01, 0.034), (0.0, 0.039), (0.02, 0.042), (0.06, 0.044), (0.1, 0.038), (0.14, 0.022), (0.16, 0.0)], "cloth_dark", "Z", 20, rot=er)  # testa di stracci
    K.lathe(tuple(base(0.46)), [(0.08, 0.0), (0.08, 0.0456), (0.1, 0.0405), (0.125, 0.0265), (0.14, 0.0235), (0.14, 0.0)], "tar", "Z", 20, rot=er) if False else None
    for s in (0.47, 0.5, 0.53, 0.56):                                                      # legature di cordino
        K.lathe(tuple(base(s)), [(-0.004, 0.038), (-0.004, 0.0455), (0.004, 0.0455), (0.004, 0.038), (-0.004, 0.038)], "tar", "Z", 20, rot=er)
    K.lathe(tuple(base(0.62)), [(0.0, 0.0), (0.0, 0.032), (0.06, 0.022), (0.075, 0.0)], "tar", "Z", 20, rot=er)  # punta carbonizzata
    return K

# ---------------------------------------------------------------- Table_Large
def table():
    K = Kit("Table_Large", ["wood", "wood_y", "wood_z", "wood_dark", "wood_pale", "iron", "steel_dull"])
    L_, W, Ht, T = 2.84, 1.09, 0.81, 0.062
    nb = 6; bw = (W - 0.0) / nb
    for i in range(nb):
        y = -W / 2 + bw * (i + 0.5)
        K.box((0, y, Ht - T / 2), (L_ - 0.2, bw - 0.004, T), "wood" if i % 2 else "wood_dark", bev=0.003)
    for sx in (-1, 1):
        K.box((sx * (L_ / 2 - 0.05), 0, Ht - T / 2), (0.1, W, T + 0.004), "wood_y", bev=0.004)             # testate
    lx, ly = L_ / 2 - 0.2, W / 2 - 0.13
    sq_legs(K, (-lx, lx), (-ly, ly), Ht - T, 0.11, "wood_z")
    for sy in (-1, 1):
        K.box((0, sy * ly, Ht - T - 0.075), (2 * lx - 0.11, 0.045, 0.15), "wood_dark", bev=0.003)           # traversi lunghi
        K.box((0, sy * ly, 0.23), (2 * lx - 0.11, 0.045, 0.1), "wood", bev=0.003)
    for sx in (-1, 1):
        K.box((sx * lx, 0, Ht - T - 0.075), (0.045, 2 * ly - 0.11, 0.15), "wood_dark", bev=0.003)
        K.box((sx * lx, 0, 0.23), (0.045, 2 * ly - 0.11, 0.1), "wood", bev=0.003)
    K.box((0, 0, 0.23), (2 * lx - 0.11, 0.08, 0.06), "wood_dark", bev=0.003)                              # trave centrale
    # cavicchi passanti e staffe d'angolo
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * lx, sy * ly
            K.cyl((x, y - sy * 0.0, Ht - 0.0 - T - 0.075 + 0.02), 0.011, 0.012, "wood_pale", "Y", 12, bev=0.001, rot=(0, 0, 0)).__class__ if False else None
            K.slab([(0, 0), (0.14, 0), (0.14, 0.03), (0.03, 0.03), (0.03, 0.14), (0, 0.14)], 0.006, (x - sx * 0.055 - (0.0), y - sy * 0.055, Ht - T - 0.003), "iron", plane="XY", bev=0.0012, rot=(0, 0, 0)) if False else None
            K.box((x, y, Ht - T - 0.004), (0.2, 0.025, 0.008), "iron", bev=0.0015, rot=(0, 0, PI / 4 * (1 if sx * sy > 0 else -1)))
            for k in (-1, 1):
                K.screw((x + k * 0.05 * (0.7), y + sx * sy * k * 0.05 * 0.7, Ht - T - 0.008), (0, 0, -1), 0.007, "steel_dull", rot=k)
    # piedini consumati
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.box((sx * lx, sy * ly, 0.012), (0.118, 0.118, 0.024), "wood_dark", bev=0.004)
    return K

# ---------------------------------------------------------------- Workbench
def workbench():
    K = Kit("Workbench", ["wood", "wood_y", "wood_z", "wood_dark", "iron", "steel_dull", "rust"])
    L_, W, Ht, T = 2.0, 0.98, 0.89, 0.075
    nb = 5; bw = W / nb
    for i in range(nb):
        K.box((0, -W / 2 + bw * (i + 0.5), Ht - T / 2), (L_, bw - 0.003, T), "wood" if i % 2 else "wood_dark", bev=0.0035)
    for sx in (-1, 1):
        K.box((sx * (L_ / 2 - 0.2), 0, Ht - T - 0.035), (0.09, W - 0.16, 0.07), "wood_dark", bev=0.003)
    lx, ly = L_ / 2 - 0.16, W / 2 - 0.1
    sq_legs(K, (-lx, lx), (-ly, ly), Ht - T, 0.1, "wood_z")
    for sy in (-1, 1):
        K.box((0, sy * ly, Ht - T - 0.07), (2 * lx - 0.1, 0.04, 0.13), "wood_dark", bev=0.003)
        K.box((0, sy * ly, 0.2), (2 * lx - 0.1, 0.04, 0.09), "wood", bev=0.003)
    for sx in (-1, 1):
        K.box((sx * lx, 0, Ht - T - 0.07), (0.04, 2 * ly - 0.1, 0.13), "wood_dark", bev=0.003)
        K.box((sx * lx, 0, 0.2), (0.04, 2 * ly - 0.1, 0.09), "wood", bev=0.003)
    for i in range(4):                                                                                      # ripiano basso
        K.box((0, -ly + 0.07 + i * (2 * ly - 0.14) / 3, 0.235), (2 * lx - 0.08, (2 * ly - 0.14) / 3 - 0.004, 0.032), "wood" if i % 2 else "wood_dark", bev=0.003)
    # cassetto a destra con maniglia
    dx = 0.5
    K.box((dx, -ly - 0.002, Ht - T - 0.1), (0.5, 0.025, 0.14), "wood", bev=0.003)
    K.box((dx, -ly - 0.016, Ht - T - 0.1), (0.46, 0.006, 0.1), "wood_dark", bev=0.002)
    K.cyl((dx, -ly - 0.03, Ht - T - 0.1), 0.012, 0.03, "iron", "Y", 12, bev=0.002)
    tube(K, [(dx + 0.05 * math.cos(a), -ly - 0.045, Ht - T - 0.1 - 0.05 * math.sin(a) * 0.8) for a in [PI * i / 14 for i in range(15)]], 0.0055, "iron", seg=8)
    # morsa in ferro sul bordo anteriore sinistro
    vx = -0.6; vy = -W / 2 - 0.04
    K.box((vx, vy + 0.02, Ht - T / 2 + 0.0), (0.2, 0.11, 0.11), "iron", bev=0.004)
    K.box((vx, vy - 0.065, Ht - T + 0.03), (0.2, 0.04, 0.09), "iron", bev=0.003)
    K.box((vx, vy + 0.075, Ht - T + 0.03), (0.2, 0.04, 0.09), "iron", bev=0.003) if False else None
    rod(K, (vx, vy - 0.085, Ht - T + 0.0), (vx, vy - 0.22, Ht - T + 0.0), 0.014, "steel_dull", 14)
    rod(K, (vx - 0.065, vy - 0.22, Ht - T + 0.0), (vx + 0.065, vy - 0.22, Ht - T + 0.0), 0.007, "steel_dull", 10)
    K.cyl((vx - 0.065, vy - 0.22, Ht - T + 0.0), 0.0135, 0.012, "iron", "X", 12, bev=0.0015, rot=(0, 0, 0)).__class__ if False else None
    for sx in (-1, 1):
        K.cyl((vx + sx * 0.068, vy - 0.22, Ht - T), 0.012, 0.016, "iron", "X", 12, bev=0.002)
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.screw((vx + sx * 0.07, vy + 0.02 + sy * 0.03, Ht - T / 2 + 0.056), (0, 0, 1), 0.01, "steel_dull", rot=sx + sy)
    # morsetto di ferro (barra) e segni di taglio sul piano: tacche
    return K

# ---------------------------------------------------------------- Bag (sacco di iuta legato)
def bag():
    K = Kit("Bag", ["burlap", "rope"])
    prof = [(0, 0), (0, 0.17), (0.02, 0.255), (0.07, 0.30), (0.18, 0.325), (0.33, 0.335), (0.47, 0.30), (0.56, 0.23), (0.62, 0.14), (0.655, 0.085),
            (0.675, 0.062), (0.69, 0.075), (0.72, 0.13), (0.765, 0.16), (0.8, 0.145), (0.795, 0.11), (0.76, 0.06), (0.74, 0.0)]
    n0 = len(K.bm.verts)
    blob_lathe(K, (0, 0, 0), prof, "burlap", seg=80, wob=0.05, wob_f=(3, 5, 2), seed=0.4)
    for v in list(K.bm.verts)[n0:]:
        v.co.y *= 0.84; v.co.x *= 1.0
    tie = [(0.072 * math.cos(a) * 1.0, 0.072 * 0.84 * math.sin(a), 0.676) for a in [2 * PI * i / 24 for i in range(24)]]
    tube(K, tie, 0.011, "rope", lobes=3, seg=9, twist=0.9, lobe_amp=0.2, close=True)
    tube(K, [(0.07, -0.01, 0.676), (0.14, -0.06, 0.62), (0.17, -0.1, 0.56), (0.15, -0.12, 0.5)], 0.0085, "rope", lobes=3, seg=8, twist=0.9)
    tube(K, [(0.07, 0.01, 0.676), (0.15, 0.05, 0.64), (0.2, 0.04, 0.58)], 0.008, "rope", lobes=3, seg=8, twist=0.9)
    return K

# ---------------------------------------------------------------- Pouch_Large
def pouch():
    K = Kit("Pouch_Large", ["leather", "rope", "iron"])
    prof = [(0, 0), (0, 0.055), (0.012, 0.085), (0.04, 0.105), (0.075, 0.108), (0.105, 0.088), (0.125, 0.06), (0.138, 0.04), (0.146, 0.034), (0.16, 0.05), (0.175, 0.062), (0.172, 0.04), (0.155, 0.02), (0.15, 0.0)]
    n0 = len(K.bm.verts)
    blob_lathe(K, (0, 0, 0), prof, "leather", seg=40, wob=0.06, wob_f=(4, 7, 3), seed=1.3)
    for v in list(K.bm.verts)[n0:]:
        v.co.y *= 0.62
    cord = [(0.045 * math.cos(a), 0.045 * 0.62 * math.sin(a), 0.141) for a in [2 * PI * i / 20 for i in range(20)]]
    tube(K, cord, 0.0036, "rope", lobes=3, seg=6, twist=0.8, close=True)
    tube(K, [(0.045, 0.0, 0.141), (0.07, -0.02, 0.115), (0.08, -0.03, 0.09)], 0.0034, "rope", lobes=3, seg=6)
    tube(K, [(0.045, 0.0, 0.141), (0.075, 0.015, 0.12), (0.095, 0.01, 0.095)], 0.0034, "rope", lobes=3, seg=6)
    for dx in (-0.01, 0.0):
        K.cyl((0.08 + dx, -0.03 + dx, 0.082), 0.007, 0.012, "iron", "Z", 10, bev=0.001)
    # cucitura frontale: puntini
    for i in range(14):
        z = 0.02 + i * 0.0085
        K.box((0, -0.067 * 0.62 / 0.62 * 0.0 - 0.0675 * 0.0 - 0.066, z), (0.003, 0.003, 0.004), "rope", bev=0.0005, seg=1) if False else None
    return K

# ---------------------------------------------------------------- Chain_Coil
def chain():
    K = Kit("Chain_Coil", ["iron"])
    link_len, link_w, wire = 0.062, 0.034, 0.0068
    def link_pts(n=14):
        pts = []; a = link_len / 2 - link_w / 2; r = link_w / 2 - wire * 0.0
        for i in range(n):                               # stadio: due semicirconferenze + rettilinei
            t = 2 * PI * i / n; c, s = math.cos(t), math.sin(t)
            x = r * c + (a if c >= 0 else -a) * 1.0
            y = r * s
            pts.append((x, y))
        return pts
    base = link_pts(16)
    # percorso a spirale morbido sul pavimento
    path = spiral(-0.04, 0.02, 0.0, 0.14, 0.4, 2.35, 0.0, n_per=60)
    path = [(p[0] + 0.08 * math.sin(i * 0.13), p[1], 0.0) for i, p in enumerate(path)]
    # lunghezza cumulata -> maglie a passo costante
    pitch = link_len - 2 * wire * 1.15
    acc = [0.0]
    for a, b in zip(path[:-1], path[1:]): acc.append(acc[-1] + (Vector(b) - Vector(a)).length)
    total = acc[-1]; count = int(total / pitch)
    for k in range(count):
        s = k * pitch; j = max(i for i in range(len(acc)) if acc[i] <= s); j = min(j, len(path) - 2)
        f = (s - acc[j]) / max(acc[j + 1] - acc[j], 1e-9)
        p = Vector(path[j]).lerp(Vector(path[j + 1]), f)
        tdir = (Vector(path[j + 1]) - Vector(path[j])).normalized()
        nrm = Vector((0, 0, 1)); side = nrm.cross(tdir).normalized()
        flat = (k % 2 == 0)
        # maglia piatta: giace nel piano (tdir, side); maglia in piedi: piano (tdir, nrm)
        ax2 = side if flat else nrm
        z0 = wire + 0.001 if flat else wire * 2 + 0.006
        pts3 = [p + tdir * x + ax2 * y for x, y in base]
        pts3 = [Vector((q.x, q.y, q.z + (z0 if flat else z0))) for q in pts3]
        if not flat:
            pts3 = [Vector((q.x, q.y, max(q.z - (z0 - wire * 2 - 0.006) , wire))) for q in pts3]
        tube(K, [tuple(q) for q in pts3], wire, "iron", seg=6, close=True, cap=False)
    # capo libero
    return K

# ---------------------------------------------------------------- Pickaxe_Bronze
def pickaxe():
    K = Kit("Pickaxe_Bronze", ["wood_z", "wood_dark", "bronze", "iron", "leather", "wood_pale"])
    zt = 0.64
    hp = [(0.0, 0.0, -0.49 + 1.19 * i / 20) for i in range(21)]
    hp = [(0.012 * math.sin(p[2] * 3.1), 0.0, p[2]) for p in hp]
    tube(K, hp, lambda t: 0.0225 - 0.0035 * math.sin(PI * t) + (0.006 if t < 0.04 else 0.0), "wood_z", seg=14)
    # fasciatura in cuoio e puntale
    for z in [-0.4 + 0.015 * i for i in range(10)]:
        K.lathe((0, 0, z), [(-0.007, 0.0), (-0.007, 0.0255), (0.0, 0.0285), (0.007, 0.0255), (0.007, 0.0)], "leather", "Z", 16) if False else None
    K.lathe((0.012 * math.sin(-0.4 * 3.1), 0, -0.405), [(0, 0.0215), (0, 0.0275), (0.14, 0.0275), (0.14, 0.0215), (0, 0.0215)], "leather", "Z", 20)
    for i in range(7):
        z = -0.4 + 0.02 * i
        K.lathe((0.012 * math.sin(z * 3.1), 0, z), [(-0.004, 0.0268), (-0.004, 0.0295), (0.004, 0.0295), (0.004, 0.0268), (-0.004, 0.0268)], "iron", "Z", 20) if False else None
    # testa: due bracci curvi che si assottigliano, collare con occhio
    def arm(sign):
        pts = []
        for i in range(0, 25):
            u = i / 24; x = sign * (0.04 + 0.36 * u)
            pts.append((x, 0.0, zt - 0.14 * (u ** 1.8) + 0.0))
        return pts
    for sg in (-1, 1):
        tube(K, arm(sg), lambda t: 0.0305 * (1 - t ** 1.7) + 0.0009 if t < 0.985 else 0.0, "bronze", seg=8, twist=0.0, up=(0, 1, 0))
    K.box((0, 0, zt), (0.11, 0.066, 0.115), "bronze", bev=0.006, seg=2)
    K.box((0, 0, zt + 0.062), (0.082, 0.05, 0.016), "bronze", bev=0.004, seg=2)
    K.box((0, 0, zt - 0.062), (0.082, 0.05, 0.016), "bronze", bev=0.004, seg=2)
    K.cyl((0.012 * math.sin(zt * 3.1), 0, zt + 0.062), 0.019, 0.022, "wood_pale", "Z", 14, bev=0.002)           # cima del manico che sporge
    rod(K, (0.0, -0.03, zt + 0.07), (0.0, 0.03, zt + 0.05), 0.004, "iron", 8) if False else None
    for sg in (-1, 1):
        K.rivet((sg * 0.055, -0.033, zt), (0, -1, 0), 0.0075, "iron")
    return K

PROPS = {"Stool": stool, "Bucket_Metal": bucket_metal, "Bucket_Wooden_1": bucket_wood, "Rope_1": rope, "Shelf_Simple": shelf, "Torch_Metal": torch,
         "Table_Large": table, "Workbench": workbench, "Bag": bag, "Pouch_Large": pouch, "Chain_Coil": chain, "Pickaxe_Bronze": pickaxe}

if __name__ == "__main__" or True:
    kv = run_args()
    which = kv.get("prop", "all"); names = list(PROPS) if which == "all" else which.split(",")
    root = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "assets", "models", "pista_d"))
    out_dir = kv.get("out", root)
    size = int(kv.get("size", 1024)); ratio = float(kv.get("ratio", 0.0)) or None
    for nm in names:
        reset()
        K = PROPS[nm]()
        export_prop(K, nm, out_dir, size=size, ratio=ratio, samples=int(kv.get("samples", 24)))
