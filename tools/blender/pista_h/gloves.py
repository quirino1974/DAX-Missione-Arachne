"""Pista H (voce 129): MANO CON GUANTO tattico (tessuto + pelle, cuciture, nocche rinforzate, polsino a strappo), senza manica ne' avambraccio. Derivato da pista_c/arms.py.
Originale: Mani e avambracci del viewmodel - pista C. blender -b --python arms.py -- w=rifle|shotgun|pistol|double|dagger|m60|flame q=alta|media [size=512]
Stesso riferimento dell'arma (canna +X, Z su, destra = -Y): si caricano come figli del modello arma, quindi non la spostano.
Stile dell'eroe pista H: guanto da lavoro pelle grafite, polsino a strappo largo 7,5 cm in tessuto nero con fibbia, nocche rilevate,
tre falangi per dito, manica di giacca verde oliva scuro con polsino rinforzato che copre quello del guanto."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "pista_c", "lib.py")).read())

def mat_gloves(c): return _mat_out(c, (0.026, 0.025, 0.024), (0.06, 0.058, 0.055), 0.86, 0.0, 0.0, 1, 0.45, 0.2, dirt=(0.02, 0.018, 0.015), dirt_a=0.35)
def mat_webbing(c):
    r = _mat_out(c, (0.028, 0.03, 0.028), (0.08, 0.08, 0.075), 0.8, 0.0, 0.0, 1, 0.6, 0.35, dirt_a=0.3)
    v = c.voro(900, (1, 8, 1)); r["height"] = c.addv(r["height"], c.rng(v, 0.0, 0.7, 0.0, 1.0), clamp=False); r["bump"] = 0.6
    return r
def mat_jacket(c):
    r = _mat_out(c, (0.17, 0.20, 0.14), (0.2, 0.23, 0.16), 0.88, 0.0, 0.0, 1, 0.7, 0.4, dirt=(0.05, 0.05, 0.03), dirt_a=0.45)
    v = c.voro(650, (1, 1, 1)); r["height"] = c.addv(r["height"], c.rng(v, 0.0, 0.7, 0.0, 1.0), clamp=False); r["bump"] = 0.25
    return r
def mat_gear(c): return _mat_out(c, (0.40, 0.41, 0.42), (0.62, 0.62, 0.64), 0.38, 1.0, 0.0, 1, 0.3, 0.06, dirt=(0.06, 0.055, 0.05), dirt_a=0.5, scr=0.3)
def mat_leather(c): return _mat_out(c, (0.13, 0.072, 0.034), (0.24, 0.15, 0.08), 0.68, 0.0, 0.0, 1, 0.6, 0.35, dirt=(0.03, 0.02, 0.015), dirt_a=0.4)
def mat_thread(c): return _mat_out(c, (0.62, 0.56, 0.42), (0.7, 0.65, 0.5), 0.8, 0.0, 0.0, 1, 0.2, 0.1, dirt=(0.3, 0.27, 0.2), dirt_a=0.2)
MATLIB.update({"leather": mat_leather, "thread": mat_thread, "gloves": mat_gloves, "webbing": mat_webbing, "jacket": mat_jacket, "gear_metal": mat_gear})

FIRE = run_args().get("fire", "0") == "1"
def V(*a): return Vector(a)
def unit(v): return Vector(v).normalized()
def rotv(v, axis, ang): return Matrix.Rotation(ang, 3, axis) @ Vector(v)

def orod(K, p0, p1, r, m, axis, r2=None, flat=0.78, seg=12):
    """Falange a sezione ovale: cono fra due punti, schiacciato di `flat` lungo la direzione nel piano di flessione (spessore del dito); axis = asse di flessione."""
    a, b = Vector(p0), Vector(p1); d = b - a
    if d.length < 1e-6: return
    dn = d.normalized(); thick = Vector(axis).cross(dn)
    if thick.length < 1e-6: thick = Vector((0, 0, 1))
    thick.normalize(); wide = dn.cross(thick).normalized()
    rr = bmesh.ops.create_cone(K.bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=d.length)
    Bm = Matrix(((wide.x, thick.x, dn.x), (wide.y, thick.y, dn.y), (wide.z, thick.z, dn.z)))
    for v in rr["verts"]:
        v.co = Bm @ Vector((v.co.x, v.co.y * flat, v.co.z)) + (a + b) / 2
    K._fin(rr["verts"], m, 0.0015, 1)

def blob(K, c, sc, m, rot=(0, 0, 0), seg=18, rings=10):
    """Ellisoide (sfera scalata) per palmo, nocche, tallone della mano: forme morbide al posto dei blocchi."""
    r = bmesh.ops.create_uvsphere(K.bm, u_segments=seg, v_segments=rings, radius=1.0)
    R = Euler(rot, "XYZ").to_matrix().to_4x4()
    for v in r["verts"]: v.co = R @ Vector((v.co.x * sc[0], v.co.y * sc[1], v.co.z * sc[2])) + Vector(c)
    fs = set(f for v in r["verts"] for f in v.link_faces)
    for f in fs: f.material_index = K.K[m]

def ball(K, p, r):
    """Sfera a raggio r: giunti e punte tonde, senza anelli a vista."""
    blob(K, p, (r, r, r), "gloves", seg=10, rings=8)

def finger(K, base, d0, axis, lens, angs, r=0.0095, taper=0.0006):
    """Tre falangi: cilindri con articolazioni sferiche (cilindri corti smussati). axis = asse vettoriale di curvatura (Vector)."""
    p = Vector(base); d = Vector(d0).normalized(); pts = [p.copy()]
    for ln, an in zip(lens, angs):
        d = rotv(d, axis, an)
        q = p + d * ln
        rr = r - taper * 0.5 * len(pts)
        orod(K, p, q, rr, "gloves", axis, rr - taper * 0.5, flat=0.9)
        ball(K, p, rr * 0.93); ball(K, q, (rr - taper * 0.5) * 0.97)
        p = q; pts.append(p.copy())
    return pts

def cuff_sleeve(K, wrist, fd, side):
    """Polsino a strappo largo 7,5 cm (+ fibbia e fascetta), manica con polsino rinforzato e cuciture, che finisce sopra il polsino del guanto."""
    fd = -unit(fd); w = Vector(wrist)      # fd passato = verso il gomito (indietro); qui serve il verso delle dita
    a = w - fd * 0.005; b = a - fd * 0.05
    K.rod(b, a, 0.027, "webbing", 28, 0.025, 0.0)                       # polsino guanto
    mid = a - fd * 0.035
    side_v = unit(fd.cross(V(0, 0, 1)))
    up = unit(side_v.cross(fd))
    K.box(mid + up * 0.0365, (0.05, 0.034, 0.006), "webbing", rot=Euler(fd.to_track_quat("X", "Z").to_euler()), bev=0.0012) if False else None
    K.rod(mid + up * 0.0345 - fd * 0.01, mid + up * 0.0345 + fd * 0.01, 0.0095, "gear_metal", 4, 0.0095, 0.0015) if False else None
    for sx in (-0.012, 0.012):
        K.rod(mid + up * 0.0268 + fd * sx - side_v * 0.009, mid + up * 0.0268 + fd * sx + side_v * 0.009, 0.0021, "gear_metal", 6, 0.0021, 0.0004)   # fibbia
    K.rod(a - fd * 0.03, a - fd * 0.036, 0.0285, "webbing", 28, 0.0285, 0.0)                                   # fascetta di chiusura
    K.rod(b, b - fd * 0.012, 0.0272, "gloves", 28, 0.0282, 0.0)                                                # bordo elastico del polsino
    K.rod(b - fd * 0.012, b - fd * 0.026, 0.0282, "gloves", 28, 0.0165, 0.0)                                    # chiusura arrotondata del polsino (il braccio resta fuori vista)
    K.rod(b - fd * 0.026, b - fd * 0.033, 0.0165, "gloves", 24, 0.003, 0.0)
    for k in range(6):                                                                                          # cuciture verticali del polsino
        ang = k * math.pi / 3
        q = (side_v * math.cos(ang) + up * math.sin(ang)) * 0.0275
        K.rod(a + q - fd * 0.02, a + q - fd * 0.055, 0.0011, "thread", 5, 0.0011, 0.0)

def hand_grip(K, G, hx, hy, gz, s, lens=(0.044, 0.030, 0.024), angs=(0.0, 1.35, 0.9), fd=(-1, 0.25, -0.3), spread=0.0215, thumb=True, nf=4, trigger=False):
    """Mano che impugna un'impugnatura verticale. G=(x del dorso/nocche, y centro) ; s=-1 mano destra (dita sul lato -Y), +1 sinistra.
    hx: profondita' impugnatura (fra nocche e fronte), hy: mezzo spessore, gz: z della prima nocca (indice)."""
    gx, gy = G
    ky = s * (hy + 0.0085)                           # filo delle dita sul fianco
    ax = V(0, 0, -s)                                 # rotazione che porta +X verso il lato opposto (avvolgimento)
    for i in range(nf):
        z = gz - i * spread
        ln = tuple(l * (0.9 if i == 3 else 1.0) for l in lens)
        a2 = angs
        if trigger and i == 0: a2 = (0.0, 0.62, 0.85) if FIRE else (0.0, -0.06, -0.04)   # indice: sul grilletto (fire=1) o fuori dal ponticello, teso lungo il fianco
        pts = finger(K, V(gx, ky, z), V(1, 0, 0), ax, ln, a2, 0.0100 - 0.0004 * i)
        blob(K, (gx + 0.001, ky + s * 0.0065, z), (0.0095, 0.0078, 0.0108), "gloves", seg=12, rings=8)      # nocca rilevata
        leather_zone(pts[-1], (0.022, 0.022, 0.022))      # polpastrello
    # palmo e dorso con imbottitura sulle nocche
    pc = V(gx - 0.040, s * (hy + 0.0135), gz - spread * (nf - 1) / 2)
    hh = (spread * nf + 0.008) / 2
    blob(K, pc, (0.046, 0.0135, hh * 1.04), "gloves")                                                       # palmo
    blob(K, pc + V(-0.020, s * 0.001, -hh * 0.40), (0.030, 0.0148, hh * 0.62), "gloves")                    # tallone della mano (eminenza ipotenar)
    blob(K, pc + V(0.004, -s * 0.006, hh * 0.55), (0.030, 0.0125, hh * 0.34), "gloves")                     # base del pollice (eminenza tenar)
    K.box(pc + V(0.018, s * 0.0105, 0.0), (0.03, 0.007, spread * nf - 0.004), "leather", bev=0.0034)       # protezione nocche in pelle
    leather_zone(pc + V(0.018, s * 0.012, 0.0), (0.034, 0.018, spread * nf))
    for dz in (-1, 1):                                                                                      # cuciture a vista del rinforzo
        zz = pc.z + dz * (spread * nf - 0.004) / 2
        K.rod(V(pc.x + 0.004, pc.y + s * 0.0125, zz), V(pc.x + 0.032, pc.y + s * 0.0125, zz), 0.0008, "thread", 5, 0.0008, 0.0)
    K.box(pc + V(-0.028, s * 0.0, 0.0), (0.03, 0.028, spread * nf + 0.002), "leather", bev=0.004) if False else None
    for i in range(nf):                                                                                     # cucitura sul dorso di ogni dito
        zi = gz - i * spread
        K.rod(V(gx + 0.004, ky + s * 0.0098, zi), V(gx + 0.045, ky + s * 0.0098, zi), 0.0006, "thread", 4, 0.0006, 0.0)
    blob(K, V(gx - 0.076, s * (hy + 0.0135), gz - spread * (nf - 1) / 2), (0.011, 0.0155, hh * 0.98), "webbing", seg=16, rings=8)   # fascia elastica del polso
    wrist = V(gx - 0.083, s * (hy + 0.0135), gz - spread * (nf - 1) / 2)
    K.rod(pc + V(-0.018, 0, 0), wrist + V(-0.006, 0, 0), min(0.022, hh * 0.8), "gloves", 16, 0.022, 0.0)      # raccordo palmo-polsino
    if thumb:
        tb = V(gx - 0.02, -s * (hy + 0.004), gz + 0.002)
        tp = tb; d = unit(V(1, 0, 0.55))
        for ln, r in ((0.036, 0.0112), (0.03, 0.0102), (0.024, 0.0095)):
            q = tp + d * ln; K.rod(tp, q, r, "gloves", 10, r - 0.0007, 0.0); ball(K, tp, r); ball(K, q, r - 0.0007)
            tp = q; d = unit(d + V(0.1, s * 0.2, -0.25))
        K.rod(tb - V(0.03, 0, 0.0), tb, 0.0125, "gloves", 10, 0.0118, 0.003)      # base del pollice
    cuff_sleeve(K, wrist, fd, s)

def hand_cup(K, X0, ybot, zb, s, fd=(-1, 0.5, -0.2), lens=(0.042, 0.030, 0.024), angs=(-0.1, -1.25, -0.9), spread=0.0215, hy=0.022, tx=0.0):
    """Mano che sostiene da sotto un astina/guardamano (palmo in su). X0=centro lungo la canna, zb=quota inferiore, hy=mezza larghezza dell'astina.
    s=+1 mano sinistra (arriva da +Y); dita lungo -Y poi su lungo il fianco destro."""
    y0 = -s * 0.0  # centro
    ky = s * (hy - 0.004)
    z = zb - 0.011
    ax = V(-s, 0, 0)                                  # curva da -s*Y verso +Z
    for i in range(4):
        x = X0 + 0.0215 * 1.5 - i * 0.0215
        ln = tuple(l * (0.9 if i == 3 else 1.0) for l in lens)
        d0 = V(0, -s, 0)
        finger(K, V(x, ky, z), d0, V(-s, 0, 0) * -1 if False else V(1, 0, 0) * (s), ln, angs, 0.0095 - 0.0004 * i)
        K.box((x, ky - s * 0.002, z - 0.0085), (0.021, 0.013, 0.013), "gloves", bev=0.004, seg=3)
        leather_zone((x, ky - s * 0.002, z - 0.008), (0.021, 0.02, 0.022))
    pc = V(X0, ky + s * 0.028, z - 0.002)
    blob(K, pc, (0.044, 0.031, 0.0145), "gloves", rot=(0, 0, 0))                                            # palmo
    blob(K, pc + V(-0.018, s * 0.014, -0.004), (0.028, 0.022, 0.015), "gloves")                             # tallone della mano
    blob(K, pc + V(0.020, -s * 0.018, 0.002), (0.026, 0.018, 0.013), "gloves")                              # base del pollice
    wrist = V(X0 - 0.012, ky + s * 0.050, z - 0.008)
    # pollice lungo il lato interno e sopra
    tp = V(X0 + 0.04, s * (hy + 0.012), zb + 0.0); d = unit(V(0.2, -s * 0.2, 1))
    for ln, r in ((0.024, 0.0118), (0.019, 0.0108), (0.015, 0.0102)):      # pollice corto, richiuso sull'astina
        q = tp + d * ln; K.rod(tp, q, r, "gloves", 10, r - 0.0007, 0.0); ball(K, tp, r); ball(K, q, r - 0.0007); tp = q; d = unit(d + V(0.35, -s * 0.75, -0.15))
    # polso piegato indietro e in basso con il polsino a strappo: si legge come la fine di un guanto, non come un tubo sospeso
    wd = V(-1.0, s * 0.3, -0.75)
    K.rod(pc + V(-0.01, 0, -0.002), wrist + unit(wd) * 0.012, 0.021, 'gloves', 16, 0.022, 0.0)
    cuff_sleeve(K, wrist + unit(wd) * 0.012, wd, s)

def hand_fist(K, xc, zc, r_h, fd=(-1, 0.2, -0.45), lens=None, angs=None, fz=None):
    """Pugno a martello su un manico lungo X: 4 dita che AVVOLGONO il manico (archi di falangi ovali dal basso, lato destro -Y, sopra, fino al lato sinistro),
    nocche sul lato destro, palmo sotto, pollice disteso sopra le dita. Vista di lato si leggono le dita come anelli."""
    R = r_h + 0.0098
    ax = V(1, 0, 0)
    n = 9
    for i in range(4):
        x = xc + 0.0215 * 1.5 - i * 0.0215
        rr = 0.0095 - 0.0004 * i
        th0, th1 = 0.35, 3.75
        pts = [V(x, -R * math.sin(th0 + (th1 - th0) * k / n), zc - R * math.cos(th0 + (th1 - th0) * k / n)) for k in range(n + 1)]
        for k in range(n):
            t = k / n
            orod(K, pts[k], pts[k + 1], rr * (1.0 - 0.18 * t), "gloves", ax, rr * (1.0 - 0.18 * (t + 1.0 / n)), flat=0.8, seg=10)
            K.rod(pts[k + 1] - (pts[k + 1] - pts[k]).normalized() * 0.003, pts[k + 1] + (pts[k + 1] - pts[k]).normalized() * 0.003, rr * (1.0 - 0.18 * t) + 0.0004, "gloves", 10, rr * (1.0 - 0.18 * t) + 0.0004, 0.002) if k in (3, 6) else None
        K.box(V(x, -(R + 0.004), zc - 0.2 * R), (0.019, 0.012, 0.015), "leather", bev=0.004, seg=3)      # nocca rinforzata
        leather_zone((x, -(R + 0.004), zc - 0.2 * R), (0.019, 0.016, 0.018))
        K.rod(V(x - 0.008, -(R + 0.0095), zc - 0.2 * R), V(x + 0.008, -(R + 0.0095), zc - 0.2 * R), 0.0007, "thread", 4, 0.0007, 0.0)
    K.box(V(xc, -(r_h + 0.0155), zc - r_h - 0.017), (0.092, 0.032, 0.044), "gloves", bev=0.008, seg=3)       # palmo sotto il manico
    K.box(V(xc, -(r_h + 0.003), zc - r_h - 0.0045), (0.088, 0.03, 0.012), "leather", bev=0.003)             # rinforzo di pelle sul palmo
    leather_zone(V(xc, -(r_h + 0.003), zc - r_h - 0.0045), (0.09, 0.034, 0.016))
    tp = V(xc + 0.012, -0.004, zc + R * 0.98); d = unit(V(1, 0.0, -0.05))      # pollice sopra
    for ln, r in ((0.024, 0.0118), (0.02, 0.0108), (0.016, 0.0102)):
        q = tp + d * ln; orod(K, tp, q, r, "gloves", V(0, 1, 0), r - 0.0007, flat=0.85, seg=10); ball(K, tp, r * 0.9); ball(K, q, (r - 0.0007) * 0.9)
        tp = q; d = unit(d + V(0.05, 0.0, -0.18))
    wrist = V(xc - 0.05, -(r_h + 0.0155), zc - r_h - 0.02)
    cuff_sleeve(K, wrist, fd, -1)

# --------------------------------------------------------------- guanto "a pelle unica"
LEATHER_BOXES = []      # (min, max) delle zone in pelle (nocche, palmo, polpastrelli), assegnate dopo la fusione

def leather_zone(c, s):
    c = Vector(c); h = Vector(s) / 2
    LEATHER_BOXES.append((c - h, c + h))

def organic(K, T, target=5000):
    """T: Kit provvisorio con una mano. Guanto e pelle si fondono in una superficie unica (remesh a voxel, levigata e decimata): niente piu' dita a tubi
    e giunti a vista. Polsino e fibbia restano pezzi a parte; le cuciture a filo (sparirebbero nella superficie levigata) si scartano."""
    soft = {T.K["gloves"], T.K["leather"]}
    hard = {T.K["webbing"], T.K["gear_metal"], T.K["jacket"]}
    bm = T.bm
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    vm = {}
    out = bmesh.new()
    for f in bm.faces:
        if f.material_index not in soft: continue
        vs = []
        for v in f.verts:
            if v not in vm: vm[v] = out.verts.new(v.co)
            vs.append(vm[v])
        if out.faces.get(vs) is None: out.faces.new(vs)
    me = bpy.data.meshes.new("_soft"); out.to_mesh(me); out.free()
    o = bpy.data.objects.new("_soft", me); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    md = o.modifiers.new("r", "REMESH"); md.mode = "VOXEL"; md.voxel_size = 0.0014
    bpy.ops.object.modifier_apply(modifier="r")
    sm = o.modifiers.new("s", "SMOOTH"); sm.factor = 0.6; sm.iterations = 7
    bpy.ops.object.modifier_apply(modifier="s")
    # zone in pelle assegnate PRIMA di decimare (bordi netti, la decimazione rispetta il confine fra materiali)
    for nm in ("g", "l"): o.data.materials.append(bpy.data.materials.new("_" + nm))
    for p in o.data.polygons:
        c = p.center
        p.material_index = 1 if any(all(lo[i] <= c[i] <= hi[i] for i in range(3)) for lo, hi in LEATHER_BOXES) else 0
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    dc = o.modifiers.new("d", "DECIMATE"); dc.ratio = min(1.0, target / max(n, 1)); dc.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="d")
    res = bmesh.new(); res.from_mesh(o.data)
    bpy.data.objects.remove(o)
    for f in res.faces: f.material_index = K.K["leather" if f.material_index == 1 else "gloves"]
    sv = {}
    for f in res.faces:      # non copy_in: la decimazione puo' lasciare facce doppie
        vs = []
        for v in f.verts:
            if v not in sv: sv[v] = K.bm.verts.new(v.co)
            vs.append(sv[v])
        if K.bm.faces.get(vs) is None: K.bm.faces.new(vs).material_index = f.material_index
    res.free()
    mp = {}
    for f in bm.faces:
        if f.material_index not in hard: continue
        vs = []
        for v in f.verts:
            if v not in mp: mp[v] = K.bm.verts.new(v.co)
            vs.append(mp[v])
        if K.bm.faces.get(vs) is None: K.bm.faces.new(vs).material_index = f.material_index
    LEATHER_BOXES.clear()

def one(fn, *a, **kw):
    def run(K):
        T = Kit("_t", K.slots)
        fn(T, *a, **kw)
        organic(K, T)
        T.bm.free()
    return run

def both(*hands):
    return lambda K: [h(K) for h in hands]

# configurazioni per arma
CFG = {
 "rifle":   both(one(hand_grip, (-0.123, 0), 0.0, 0.013, -0.05, -1, lens=(0.04, 0.028, 0.022), trigger=True, nf=4, spread=0.0215),
                 one(hand_cup, 0.31, 0, -0.0245, 1, hy=0.02)),
 "shotgun": both(one(hand_grip, (-0.14, 0), 0.0, 0.016, -0.025, -1, lens=(0.045, 0.03, 0.024)),
                 one(hand_cup, 0.31, 0, -0.027, 1, hy=0.023)),
 "pistol":  both(one(hand_grip, (-0.115, 0), 0.0, 0.0125, -0.03, -1, lens=(0.05, 0.03, 0.024), trigger=True, nf=4),
                 one(hand_grip, (-0.115, 0), 0.0, 0.0125, -0.05, 1, lens=(0.05, 0.03, 0.024), nf=3, thumb=False, fd=(-1, 0.55, -0.35))),
 "double":  both(one(hand_grip, (-0.12, 0), 0.0, 0.018, -0.03, -1, lens=(0.045, 0.03, 0.024)),
                 one(hand_cup, 0.2, 0, -0.032, 1, hy=0.024)),
 "m60":     both(one(hand_grip, (-0.05, 0), 0.0, 0.018, -0.07, -1, lens=(0.04, 0.028, 0.022), trigger=True),
                 one(hand_cup, 0.33, 0, -0.05, 1, hy=0.028)),
 "flame":   both(one(hand_grip, (-0.1, 0), 0.0, 0.02, -0.065, -1, lens=(0.04, 0.028, 0.022)),
                 one(hand_grip, (0.285, 0), 0.0, 0.02, -0.07, 1, lens=(0.04, 0.028, 0.022), fd=(-1, 0.45, -0.1))),
 "dagger":  one(hand_fist, -0.055, 0.0, 0.012),
 "torch":   one(hand_fist, -0.012, 0.0, 0.0145, fd=(-1, 0.1, -0.35)),      # torcia: presa a pugno attorno al corpo, fascio +X
 # SMG, una sola mano destra (la sinistra e' specchiata in Godot), indice teso sul grilletto
 "smg":     one(hand_grip, (-0.016, 0), 0.0, 0.019, -0.061, -1, lens=(0.066, 0.030, 0.024), trigger=True, nf=4, spread=0.0215, fd=(-1, 0.3, -0.35)),
}

kv = run_args(); w = kv.get("w", "rifle")
reset()
K = Kit("arms_%s_pc%s" % (w, "_fire" if FIRE else ""), ["gloves", "webbing", "jacket", "gear_metal", "leather", "thread"])
CFG[w](K)
go(K, "arms_%s_pc%s" % (w, "_fire" if FIRE else ""))
