"""Mani e avambracci del viewmodel - pista C. blender -b --python arms.py -- w=rifle|shotgun|pistol|double|dagger|m60|flame|smg q=alta|media [size=512]
Stesso riferimento dell'arma (canna +X, Z su, destra = -Y): si caricano come figli del modello arma, quindi non la spostano.
Stile dell'eroe pista H: guanto da lavoro pelle grafite, polsino a strappo largo 7,5 cm in tessuto nero con fibbia, nocche rilevate,
tre falangi per dito, manica di giacca verde oliva scuro con polsino rinforzato che copre quello del guanto."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_gloves(c): return _mat_out(c, (0.07, 0.07, 0.075), (0.17, 0.17, 0.18), 0.6, 0.0, 0.0, 1, 0.45, 0.2, dirt=(0.02, 0.018, 0.015), dirt_a=0.35)
def mat_webbing(c):
    r = _mat_out(c, (0.05, 0.055, 0.05), (0.14, 0.14, 0.13), 0.8, 0.0, 0.0, 1, 0.6, 0.35, dirt_a=0.3)
    v = c.voro(900, (1, 8, 1)); r["height"] = c.addv(r["height"], c.rng(v, 0.0, 0.7, 0.0, 1.0), clamp=False); r["bump"] = 0.6
    return r
def mat_jacket(c):
    r = _mat_out(c, (0.17, 0.20, 0.14), (0.2, 0.23, 0.16), 0.88, 0.0, 0.0, 1, 0.7, 0.4, dirt=(0.05, 0.05, 0.03), dirt_a=0.45)
    v = c.voro(650, (1, 1, 1)); r["height"] = c.addv(r["height"], c.rng(v, 0.0, 0.7, 0.0, 1.0), clamp=False); r["bump"] = 0.25
    return r
def mat_gear(c): return _mat_out(c, (0.40, 0.41, 0.42), (0.62, 0.62, 0.64), 0.38, 1.0, 0.0, 1, 0.3, 0.06, dirt=(0.06, 0.055, 0.05), dirt_a=0.5, scr=0.3)
MATLIB.update({"gloves": mat_gloves, "webbing": mat_webbing, "jacket": mat_jacket, "gear_metal": mat_gear})

def V(*a): return Vector(a)
def unit(v): return Vector(v).normalized()
def rotv(v, axis, ang): return Matrix.Rotation(ang, 3, axis) @ Vector(v)

def finger(K, base, d0, axis, lens, angs, r=0.0095, taper=0.0006):
    """Tre falangi: cilindri con articolazioni sferiche (cilindri corti smussati). axis = asse vettoriale di curvatura (Vector)."""
    p = Vector(base); d = Vector(d0).normalized(); pts = [p.copy()]
    for ln, an in zip(lens, angs):
        d = rotv(d, axis, an)
        q = p + d * ln
        rr = r - taper * len(pts)
        K.rod(p, q, rr, "gloves", 10, rr - taper, 0.0015)
        K.rod(q - d * 0.0035, q + d * 0.0035, rr + 0.0004, "gloves", 10, rr + 0.0004, 0.002)   # giunto
        p = q; pts.append(p.copy())
    return pts

def cuff_sleeve(K, wrist, fd, side):
    """Polsino a strappo largo 7,5 cm (+ fibbia e fascetta), manica con polsino rinforzato e cuciture, che finisce sopra il polsino del guanto."""
    fd = -unit(fd); w = Vector(wrist)      # fd passato = verso il gomito (indietro); qui serve il verso delle dita
    a = w - fd * 0.005; b = a - fd * 0.075
    K.rod(b, a, 0.0325, "webbing", 28, 0.03, 0.0)                       # polsino guanto
    mid = a - fd * 0.035
    side_v = unit(fd.cross(V(0, 0, 1)))
    up = unit(side_v.cross(fd))
    K.box(mid + up * 0.0365, (0.05, 0.034, 0.006), "webbing", rot=Euler(fd.to_track_quat("X", "Z").to_euler()), bev=0.0012) if False else None
    K.rod(mid + up * 0.0345 - fd * 0.01, mid + up * 0.0345 + fd * 0.01, 0.0095, "gear_metal", 4, 0.0095, 0.0015) if False else None
    for sx in (-0.012, 0.012):
        K.rod(mid + up * 0.0338 + fd * sx - side_v * 0.011, mid + up * 0.0338 + fd * sx + side_v * 0.011, 0.0021, "gear_metal", 6, 0.0021, 0.0004)   # fibbia
    K.rod(a - fd * 0.045, a - fd * 0.052, 0.034, "webbing", 28, 0.034, 0.0)                                   # fascetta di chiusura
    c0 = a - fd * 0.052
    K.rod(c0, c0 - fd * 0.06, 0.039, "jacket", 32, 0.04, 0.0)                                               # polsino giacca rinforzato (sopra il guanto)
    K.rod(c0 - fd * 0.06, c0 - fd * 0.066, 0.041, "jacket", 32, 0.041, 0.0)                                  # bordo cucito
    K.rod(c0 - fd * 0.066, c0 - fd * 0.95, 0.0405, "jacket", 32, 0.062, 0.0)                                   # manica

def hand_grip(K, G, hx, hy, gz, s, lens=(0.044, 0.030, 0.024), angs=(0.0, 1.35, 0.9), fd=(-1, 0.25, -0.3), spread=0.0215, thumb=True, nf=4, trigger=False, palm=0.085):
    """Mano che impugna un'impugnatura verticale. G=(x del dorso/nocche, y centro) ; s=-1 mano destra (dita sul lato -Y), +1 sinistra.
    hx: profondita' impugnatura (fra nocche e fronte), hy: mezzo spessore, gz: z della prima nocca (indice)."""
    gx, gy = G
    ky = s * (hy + 0.0085)                           # filo delle dita sul fianco
    ax = V(0, 0, -s)                                 # rotazione che porta +X verso il lato opposto (avvolgimento)
    for i in range(nf):
        z = gz - i * spread
        ln = tuple(l * (0.9 if i == 3 else 1.0) for l in lens)
        a2 = angs
        if trigger and i == 0: a2 = (0.0, 0.25, 0.15)   # indice teso sul grilletto
        pts = finger(K, V(gx, ky, z), V(1, 0, 0), ax, ln, a2, 0.0095 - 0.0004 * i)
        K.box((gx - 0.001, ky + s * 0.006, z), (0.014, 0.013, 0.021), "gloves", bev=0.004, seg=3)      # nocca rilevata
    # palmo e dorso con imbottitura sulle nocche
    pc = V(gx + 0.0025 - palm / 2, s * (hy + 0.0135), gz - spread * (nf - 1) / 2)
    K.box(pc, (palm, 0.026, spread * nf + 0.008), "gloves", bev=0.007 if palm >= 0.085 else 0.012, seg=3)
    K.box(pc + V(palm / 2 - 0.0245, s * 0.012, 0.0), (0.03, 0.006, spread * nf - 0.004), "gloves", bev=0.0025)       # protezione nocche
    wrist = V(gx + 0.002 - palm, s * (hy + 0.0135), gz - spread * (nf - 1) / 2)
    if thumb:
        tb = V(gx - 0.02, -s * (hy + 0.004), gz + 0.002)
        tp = tb; d = unit(V(1, 0, 0.55))
        for ln, r in ((0.036, 0.0112), (0.03, 0.0102), (0.024, 0.0095)):
            q = tp + d * ln; K.rod(tp, q, r, "gloves", 10, r - 0.0007, 0.0015); K.rod(q - d * 0.003, q + d * 0.003, r + 0.0004, "gloves", 10, r + 0.0004, 0.002)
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
    pc = V(X0, ky + s * 0.040, z - 0.002)
    K.box(pc, (0.092, 0.082, 0.026), "gloves", bev=0.007, seg=3)
    wrist = V(X0, ky + s * 0.083, z - 0.004)
    # pollice lungo il lato interno e sopra
    tp = V(X0 + 0.04, s * (hy + 0.012), zb + 0.0); d = unit(V(0.2, -s * 0.2, 1))
    for ln, r in ((0.034, 0.0112), (0.028, 0.0102), (0.022, 0.0095)):
        q = tp + d * ln; K.rod(tp, q, r, "gloves", 10, r - 0.0007, 0.0015); K.rod(q - d * 0.003, q + d * 0.003, r + 0.0004, "gloves", 10, r + 0.0004, 0.002); tp = q; d = unit(d + V(0.3, -s * 0.4, 0.1))
    cuff_sleeve(K, wrist, fd, s)

def hand_fist(K, xc, zc, r_h, fd=(-1, 0.2, -0.45), lens=(0.04, 0.026, 0.02), angs=(0.0, -1.2, -1.0)):
    """Mano destra che impugna un manico lungo X (pugnale): palmo sul lato destro/sotto, dita che avvolgono il manico dall'alto."""
    ax = V(1, 0, 0)
    for i in range(4):
        x = xc + 0.0215 * 1.5 - i * 0.0215
        finger(K, V(x, -(r_h + 0.0095), zc - r_h * 0.6), V(0, 0, 1), ax, lens, angs, 0.0095 - 0.0004 * i)
        K.box((x, -(r_h + 0.0165), zc - r_h * 0.2), (0.02, 0.012, 0.014), "gloves", bev=0.004, seg=3)
    K.box(V(xc, -(r_h + 0.0155), zc - r_h - 0.017), (0.092, 0.032, 0.044), "gloves", bev=0.008, seg=3)
    tp = V(xc + 0.04, r_h + 0.007, zc + r_h * 0.3); d = unit(V(1, 0.1, 0.35))
    for ln, r in ((0.034, 0.0112), (0.028, 0.0102), (0.022, 0.0095)):
        q = tp + d * ln; K.rod(tp, q, r, "gloves", 10, r - 0.0007, 0.0015); K.rod(q - d * 0.003, q + d * 0.003, r + 0.0004, "gloves", 10, r + 0.0004, 0.002); tp = q
        d = unit(d + V(0.1, -0.3, 0.2))
    wrist = V(xc - 0.05, -(r_h + 0.0155), zc - r_h - 0.02)
    cuff_sleeve(K, wrist, fd, -1)

# configurazioni per arma: posizioni ricavate dagli script d'arma (stessa origine e assi)
CFG = {
 "rifle":   lambda K: (hand_grip(K, (-0.123, 0), 0.0, 0.013, -0.05, -1, lens=(0.04, 0.028, 0.022), trigger=True, nf=4, spread=0.0215),
                       hand_cup(K, 0.31, 0, -0.0245, 1, hy=0.02)),
 "shotgun": lambda K: (hand_grip(K, (-0.14, 0), 0.0, 0.016, -0.025, -1, lens=(0.045, 0.03, 0.024)),
                       hand_cup(K, 0.31, 0, -0.027, 1, hy=0.023)),
 "pistol":  lambda K: (hand_grip(K, (-0.115, 0), 0.0, 0.0125, -0.03, -1, lens=(0.05, 0.03, 0.024), trigger=True, nf=4),
                       hand_grip(K, (-0.115, 0), 0.0, 0.0125, -0.05, 1, lens=(0.05, 0.03, 0.024), nf=3, thumb=False, fd=(-1, 0.55, -0.35))),
 "double":  lambda K: (hand_grip(K, (-0.12, 0), 0.0, 0.018, -0.03, -1, lens=(0.045, 0.03, 0.024)),
                       hand_cup(K, 0.2, 0, -0.032, 1, hy=0.024)),
 "m60":     lambda K: (hand_grip(K, (-0.05, 0), 0.0, 0.018, -0.07, -1, lens=(0.04, 0.028, 0.022), trigger=True),
                       hand_cup(K, 0.33, 0, -0.05, 1, hy=0.028)),
 "flame":   lambda K: (hand_grip(K, (-0.1, 0), 0.0, 0.02, -0.065, -1, lens=(0.04, 0.028, 0.022)),
                       hand_grip(K, (0.285, 0), 0.0, 0.02, -0.07, 1, lens=(0.04, 0.028, 0.022), fd=(-1, 0.45, -0.1))),
 "dagger":  lambda K: hand_fist(K, -0.055, 0.0, 0.012),
 # Revolver .44 (magnum.py), una mano per arma, indice sul grilletto
 # Lanciagranate (launcher.py): destra sulla pistola, sinistra sull'impugnatura anteriore
 "launcher": lambda K: (hand_grip(K, (-0.135, 0), 0.0, 0.015, -0.055, -1, lens=(0.046, 0.030, 0.024), trigger=True, nf=4, fd=(-1, 0.3, -0.35), palm=0.052),
                        hand_grip(K, (0.140, 0), 0.0, 0.018, -0.045, 1, lens=(0.046, 0.030, 0.024), nf=4, fd=(-1, 0.55, -0.35), palm=0.052)),
 "magnum":  lambda K: hand_grip(K, (-0.092, 0), 0.0, 0.0165, -0.040, -1, lens=(0.050, 0.030, 0.024), trigger=True, nf=4, spread=0.0212, fd=(-1, 0.3, -0.4), palm=0.048),
 # SMG (smg.py), una sola mano destra sull'impugnatura-serbatoio (la sinistra e' la stessa mano e la stessa arma specchiate in Godot); indice teso sul grilletto
 "smg":     lambda K: hand_grip(K, (-0.016, 0), 0.0, 0.019, -0.061, -1, lens=(0.066, 0.030, 0.024), trigger=True, nf=4, spread=0.0215, fd=(-1, 0.3, -0.35)),
}

kv = run_args(); w = kv.get("w", "rifle")
reset()
K = Kit("arms_%s_pc" % w, ["gloves", "webbing", "jacket", "gear_metal"])
CFG[w](K)
go(K, "arms_%s_pc" % w)
