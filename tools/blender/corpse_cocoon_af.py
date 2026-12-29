"""Vittime nei bozzoli del nido (voce 60, dev AQ): categoria C della mappa dei cadaveri. Modelli e texture NOSTRI, nessun asset di terzi.
Stesso look del nido scuro (tools/blender/nest_eggs.py, ne usa texture della membrana, materiali e funzioni): nero, bruno, verde spento, rosso scuro, membrana venata.
Crea in assets/models/bodies:
  cad_bozzolo_disteso   persona avvolta, sdraiata a terra (lunga 1,9 m, testa verso -Z in Godot), un piede in stivale e una mano che escono dalla tela
  cad_bozzolo_parete    persona avvolta in piedi, appoggiata a una parete: la parete sta dietro (+Z in Godot), fili di tela fissati al muro
  cad_bozzolo_appeso    persona avvolta appesa al soffitto con fili (alto 3,3 m: per soffitti di 3,4 m), piedi a 0,45 m da terra
  cad_bozzolo_vuoto     bozzolo squarciato e vuoto in piedi, lembi aperti verso l'esterno (resti: pezzi di stoffa blu/arancio della spedizione)
Nessuna luce, nessuna fisica. z=0 e' il pavimento (Y in Godot).
blender -b --python tools/blender/corpse_cocoon_af.py -- <cartella_uscita>"""
import bpy, bmesh, math, os, random, sys, tempfile
import numpy as np
from mathutils import Vector, noise

_here = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(_here, "nest_eggs.py")).read().split("# ------------------------------------------------------------------ uovo intatto")[0]
exec(compile(_src, "nest_eggs_head", "exec"))
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
BASE = args[0] if args else os.path.normpath(os.path.join(_here, "..", "..", "assets", "models", "bodies"))


def wrap_mats():
    alb, nrm = make_membrane_tex(seed=11)
    M = {}
    M["mem"] = mat("bozzolo_membrana", (0.8, 0.82, 0.7), 0.42, emit=(0.025, 0.04, 0.015), es=0.2, img=alb, nimg=nrm, spec=0.6)
    M["vein"] = mat("bozzolo_vena", (0.14, 0.015, 0.02), 0.3, emit=(0.25, 0.01, 0.02), es=0.15)
    M["web"] = mat("bozzolo_tela", (0.11, 0.105, 0.09), 0.6, alpha=0.9)
    M["muc"] = mat("bozzolo_muco", (0.07, 0.1, 0.04), 0.05, emit=(0.04, 0.08, 0.015), es=0.12, alpha=0.92, spec=1.0)
    M["blue"] = mat("bozzolo_giacca", (0.04, 0.07, 0.12), 0.85)
    M["orange"] = mat("bozzolo_pannello", (0.32, 0.12, 0.02), 0.85)
    M["skin"] = mat("bozzolo_pelle", (0.2, 0.15, 0.12), 0.7)
    M["boot"] = mat("bozzolo_stivale", (0.03, 0.026, 0.024), 0.6)
    M["dark"] = mat("bozzolo_interno", (0.03, 0.025, 0.018), 0.8)
    order = ["mem", "vein", "web", "muc", "blue", "orange", "skin", "boot", "dark"]
    return M, [M[k] for k in order], {k: i for i, k in enumerate(order)}


# profilo della persona avvolta, da piedi a testa: (quota lungo il corpo [m], raggio [m])
PROFILE = [(0.0, 0.07), (0.12, 0.12), (0.3, 0.125), (0.5, 0.135), (0.7, 0.17), (0.86, 0.2), (1.0, 0.21), (1.12, 0.195), (1.28, 0.215), (1.44, 0.2), (1.56, 0.15), (1.64, 0.13), (1.76, 0.155), (1.88, 0.14), (1.97, 0.08), (2.01, 0.02)]


def body_rings(b, mi, origin, axis_fn, seed, sides=14, cut=None, lump=0.1):
    """involucro avvolto: anelli lungo il profilo; axis_fn(s) -> (centro, vettore u, vettore w) per i punti della sagoma; cut(s, ang) True = faccia assente (squarcio)"""
    rings = []
    for s, r in PROFILE:
        cen, u, w = axis_fn(s)
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            n = noise.noise(Vector((math.cos(a) * 1.7 + seed, math.sin(a) * 1.7 + s * 2.1, seed * 0.4)))
            rr = r * (1.0 + lump * n)
            ring.append(b.bm.verts.new(Vector(cen) + (Vector(u) * math.cos(a) + Vector(w) * math.sin(a)) * rr))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(sides):
            if cut is not None and cut(PROFILE[i][0], 2 * math.pi * k / sides):
                continue
            f = b.bm.faces.new((rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]))
            f.material_index = mi
    return rings


def add_bands(b, mi_web, axis_fn, count, seed, ang_cut=None):
    """fasce di tela che stringono il corpo (anelli un po' irregolari) e qualche spirale"""
    rr = random.Random(seed)
    for k in range(count):
        s = 0.1 + 1.8 * (k + rr.uniform(-0.2, 0.2)) / max(1, count - 1)
        s = min(1.95, max(0.08, s))
        rad = 0.03
        for ps, pr in zip(PROFILE, PROFILE[1:]):
            if ps[0] <= s <= pr[0]:
                rad = ps[1] + (pr[1] - ps[1]) * (s - ps[0]) / (pr[0] - ps[0])
        cen, u, w = axis_fn(s)
        pts = []
        for a in range(0, 15):
            ang = a / 14.0 * 2 * math.pi * 1.08 + rr.uniform(-0.04, 0.04)
            pts.append(Vector(cen) + (Vector(u) * math.cos(ang) + Vector(w) * math.sin(ang)) * rad * 1.035 + Vector(axis_fn(s + 0.05 * math.sin(ang))[0]) * 0.0)
        b.tube(pts, 0.0085, mi_web, 3, False)


def add_veins(b, mi, axis_fn, seed, n=13, rscale=1.03):
    rr = random.Random(seed)
    for k in range(n):
        th = rr.uniform(0, 2 * math.pi)
        s0 = rr.uniform(0.05, 0.9)
        pts = []
        s = s0
        for i in range(8):
            s += rr.uniform(0.04, 0.12)
            th += rr.uniform(-0.35, 0.35)
            s = min(1.93, s)
            rad = 0.03
            for ps, pr in zip(PROFILE, PROFILE[1:]):
                if ps[0] <= s <= pr[0]:
                    rad = ps[1] + (pr[1] - ps[1]) * (s - ps[0]) / (pr[0] - ps[0])
            cen, u, w = axis_fn(s)
            pts.append(Vector(cen) + (Vector(u) * math.cos(th) + Vector(w) * math.sin(th)) * rad * rscale)
        b.tube(pts, [0.011 - 0.005 * i / 7 for i in range(8)], mi, 4)


def protrusions(b, I, axis_fn, seed, boot="giu"):
    """un piede in stivale che sporge dal fondo (boot="giu": in linea col corpo; "avanti": punta in avanti, per il bozzolo in piedi sul pavimento) e una mano che esce da uno strappo della tela, tessuto della giacca (blu e arancio) dove la tela e' lacerata"""
    cen, u, w = axis_fn(0.02)
    d = (Vector(axis_fn(0.3)[0]) - Vector(cen)).normalized()
    if boot == "avanti":
        c0 = Vector(cen) + Vector((0.0, 0.0, 0.0))
        b.blob(c0 + Vector((0.0, 0.12, 0.0)), 0.06, I["boot"], (0.9, 1.7, 0.85), 0.05, 2.0, 2, seed)
        b.blob(c0 + Vector((0.0, -0.01, 0.0)), 0.06, I["boot"], (1.0, 1.0, 0.9), 0.05, 2.0, 2, seed + 1)
    else:
        b.blob(Vector(cen) - d * 0.03, 0.075, I["boot"], (1.0, 1.0, 1.0), 0.08, 2.0, 2, seed)
        b.tube([Vector(cen) - d * 0.03 + Vector(w) * 0.0, Vector(cen) - d * 0.14, Vector(cen) - d * 0.2 + Vector(u) * 0.01], [0.06, 0.075, 0.07], I["boot"], 6)
    # mano e avambraccio fuori da uno strappo a meta' corpo
    c1, u1, w1 = axis_fn(1.08)
    side = Vector(u1)
    p0 = Vector(c1) + side * 0.17 + Vector(w1) * 0.05
    ax_down = (Vector(axis_fn(0.8)[0]) - Vector(axis_fn(1.08)[0])).normalized()      # verso i piedi
    # Il braccio non sporge a mezz'aria, pende lungo il bozzolo (in piedi e appeso) o giace a terra (disteso), trattenuto dai fili
    if abs(ax_down.z) > 0.7:
        p1 = p0 + ax_down * 0.27 + side * 0.035
        p2 = p1 + ax_down * 0.24 - side * 0.01
    else:
        p1 = p0 + ax_down * 0.2 + side * 0.08
        p1.z = 0.05
        p2 = p1 + ax_down * 0.23 + side * 0.01
        p2.z = 0.038
    dd = (p2 - p1).normalized() * 0.155
    for k, t in enumerate((0.35, 0.8)):      # due fili di tela che stringono l'avambraccio al bozzolo
        q = p1.lerp(p2, t)
        r = Vector(c1) + ax_down * (0.2 + 0.25 * t) + side * 0.1
        b.tube([r + Vector(w1) * 0.1, q + Vector(w1) * 0.04 + side * 0.03, q - Vector(w1) * 0.04 + side * 0.03, r - Vector(w1) * 0.1], 0.0035, I["web"], 3, False)
    b.tube([p0, p1, p2], [0.045, 0.04, 0.034], I["blue"], 6)
    b.blob(p2 + dd * 0.35, 0.05, I["skin"], (1.0, 0.7, 1.0), 0.1, 2.0, 2, seed + 3)
    for f in range(4):
        pf = p2 + dd * 0.55 + side * 0.012 * (f - 1.5)
        b.tube([p2 + dd * 0.35 + side * 0.014 * (f - 1.5), pf, pf + dd * 0.22 + Vector(w1) * 0.02 * (f % 2)], [0.011, 0.01, 0.007], I["skin"], 4)
    # lembo di giacca che spunta dallo strappo del petto (blu con striscia arancio)
    c2, u2, w2 = axis_fn(1.34)
    b.blob(Vector(c2) - side * 0.12 + Vector(w2) * 0.12, 0.09, I["blue"], (1.0, 0.45, 0.8), 0.15, 2.0, 2, seed + 7)
    b.blob(Vector(c2) - side * 0.12 + Vector(w2) * 0.2, 0.05, I["orange"], (1.0, 0.35, 0.5), 0.12, 2.0, 1, seed + 8)


def finish(fn, b, mats):
    o = to_obj(b.bm, "Bozzolo", mats, uv=True)
    export(fn)


def build_lying(fn, seed=3):
    clear()
    random.seed(seed)
    M, mats, I = wrap_mats()
    b = B()
    zc = 0.17
    # sdraiato lungo Y (piedi a -Y, testa a +Y: il corpo e' centrato sul bacino, a 0,95 m dai piedi), appoggiato al suolo, un po' piu' largo che alto
    def ax(s):
        return ((0.0, s - 0.95 + 0.012 * math.sin(s * 3.1 + seed), 0.16 + 0.02 * math.sin(s * 2.0)), (1.0, 0.0, 0.0), (0.0, 0.0, 0.82))
    body_rings(b, I["mem"], None, ax, seed)
    add_bands(b, I["web"], ax, 8, seed)
    add_veins(b, I["vein"], ax, seed)
    protrusions_lying(b, I, ax, seed)
    # filamenti dal corpo al suolo, chiazza di muco, tela tesa a terra
    for k in range(10):
        a = random.uniform(0, 2 * math.pi)
        s = random.uniform(0.1, 1.9)
        x = 0.2 * math.cos(a)
        b.tube([(x, s - 0.95, 0.12), (x * 2.2, s - 0.95 + random.uniform(-0.08, 0.08), 0.03), (x * 3.0, s - 0.95 + random.uniform(-0.1, 0.1), 0.004)], 0.0032, I["web"], 3, False)
    b.blob((0.0, 0.0, 0.004), 0.55, I["muc"], (0.8, 1.9, 0.025), 0.2, 1.4, 2, seed)
    for k in range(5):
        b.blob((random.uniform(-0.35, 0.35), random.uniform(-0.9, 0.9), 0.006), random.uniform(0.07, 0.15), I["muc"], (1.0, 1.0, 0.03), 0.2, 2.5, 1, k)
    finish(fn, b, mats)


def protrusions_lying(b, I, ax, seed):
    protrusions(b, I, ax, seed)


def build_wall(fn, seed=5):
    clear()
    random.seed(seed)
    M, mats, I = wrap_mats()
    b = B()
    tilt = math.radians(9.0)       # appoggiato alla parete: inclinato all'indietro (la parete e' a -Y Blender = +Z in Godot)

    def ax(s):
        # il corpo sale lungo z inclinato indietro; origine a terra sotto il baricentro
        yy = -math.sin(tilt) * s
        zz = 0.06 + math.cos(tilt) * s
        return ((0.0, yy + 0.015 * math.sin(s * 3.0 + seed), zz), (1.0, 0.0, 0.0), (0.0, math.cos(tilt), math.sin(tilt)))
    body_rings(b, I["mem"], None, ax, seed)
    add_bands(b, I["web"], ax, 9, seed)
    add_veins(b, I["vein"], ax, seed)
    protrusions_upright(b, I, ax, seed)
    # fili di tela fissati alla parete (piano y = -0.32) e un grumo di tela alla base
    wy = -0.34
    for k in range(18):
        s = random.uniform(0.15, 1.95)
        c, u, w = ax(s)
        x = random.uniform(-0.2, 0.2)
        b.tube([(x, c[1] - 0.12, c[2]), (x * 1.6, (c[1] + wy) / 2 - 0.02, c[2] + random.uniform(-0.05, 0.05)), (x * 2.4 + random.uniform(-0.2, 0.2), wy, c[2] + random.uniform(-0.2, 0.2))], 0.0032, I["web"], 3, False)
    b.blob((0.0, -0.04, 0.004), 0.5, I["muc"], (1.0, 0.8, 0.025), 0.2, 1.4, 2, seed)
    finish(fn, b, mats)


def protrusions_upright(b, I, ax, seed):
    protrusions(b, I, ax, seed, "avanti")


def build_hanging(fn, seed=7):
    clear()
    random.seed(seed)
    M, mats, I = wrap_mats()
    b = B()
    z0 = 0.45       # piedi a 0,45 m da terra
    sway = math.radians(5.0)

    def ax(s):
        return ((math.sin(sway) * s * 0.4, 0.012 * math.sin(s * 3.0 + seed), z0 + s), (1.0, 0.0, 0.0), (0.0, 1.0, 0.0))
    body_rings(b, I["mem"], None, ax, seed)
    add_bands(b, I["web"], ax, 9, seed)
    add_veins(b, I["vein"], ax, seed)
    protrusions(b, I, ax, seed)
    # corde di tela dal capo al soffitto (3,3 m): un fascio che si apre in alto, e fili laterali; gocce di muco sotto i piedi
    top = ax(2.0)[0]
    for k in range(7):
        a = k * 2 * math.pi / 7
        px = top[0] + 0.06 * math.cos(a)
        py = top[1] + 0.06 * math.sin(a)
        b.tube([(px, py, top[2] - 0.04), (px * 0.8 + math.cos(a) * 0.05, py * 0.8 + math.sin(a) * 0.05, (top[2] + 3.3) / 2), (math.cos(a) * 0.22, math.sin(a) * 0.22, 3.3)], [0.012, 0.01, 0.01], I["web"], 4, False)
    b.tube([(top[0], top[1], top[2]), (top[0], top[1], 3.3)], 0.02, I["web"], 5, False)
    for k in range(8):
        s = random.uniform(0.3, 1.8)
        c, u, w = ax(s)
        a = random.uniform(0, 2 * math.pi)
        b.tube([(c[0] + 0.15 * math.cos(a), c[1] + 0.15 * math.sin(a), c[2]), (c[0] + 0.3 * math.cos(a), c[1] + 0.3 * math.sin(a), c[2] + 0.5), (c[0] + 0.4 * math.cos(a), c[1] + 0.4 * math.sin(a), 3.3)], 0.003, I["web"], 3, False)
    c0 = ax(0.0)[0]
    b.tube([(c0[0], c0[1], c0[2] - 0.05), (c0[0], c0[1] + 0.01, c0[2] - 0.25), (c0[0], c0[1], c0[2] - 0.4)], [0.012, 0.009, 0.006], I["muc"], 4)
    b.blob((c0[0], c0[1], 0.006), 0.28, I["muc"], (1.0, 1.0, 0.04), 0.25, 1.8, 2, seed)
    finish(fn, b, mats)


def build_empty(fn, seed=9):
    clear()
    random.seed(seed)
    M, mats, I = wrap_mats()
    b = B()
    tilt = math.radians(6.0)

    def ax(s):
        return ((0.0, -math.sin(tilt) * s * 0.6, 0.04 + s * math.cos(tilt)), (1.0, 0.0, 0.0), (0.0, 1.0, 0.0))

    def cut(s, ang):      # squarcio frontale (verso +Y Blender = fronte del corpo, -Z in Godot): una striscia larga dal ginocchio alla testa
        d = abs(((ang - 0.5 * math.pi + math.pi) % (2 * math.pi)) - math.pi)
        return 0.3 < s < 1.7 and d < 0.62 + 0.18 * math.sin(s * 5.0)
    body_rings(b, I["mem"], None, ax, seed, 16, cut)
    add_bands(b, I["web"], ax, 6, seed)
    add_veins(b, I["vein"], ax, seed, 9)
    # lembi della tela strappata, ripiegati in fuori
    for sgn in (-1, 1):
        for (s0, s1) in ((0.5, 1.05), (1.1, 1.62)):
            pts = []
            for i in range(5):
                t = i / 4.0
                s = s0 + (s1 - s0) * t
                rad = 0.2
                for ps, pr in zip(PROFILE, PROFILE[1:]):
                    if ps[0] <= s <= pr[0]:
                        rad = ps[1] + (pr[1] - ps[1]) * (s - ps[0]) / (pr[0] - ps[0])
                c, u, w = ax(s)
                ang = 0.5 * math.pi + sgn * (0.66 + 0.5 * t)
                pts.append((c[0] + math.cos(ang) * rad * (1.0 + 0.9 * t), c[1] + math.sin(ang) * rad * (1.0 + 1.2 * t), c[2] - 0.12 * t))
            b.tube(pts, [0.024, 0.02, 0.016, 0.012, 0.008], I["mem"], 5)
    # interno vuoto con muco, stoffa lacera della spedizione e un osso a terra
    b.blob((0.0, 0.0, 0.8), 0.14, I["dark"], (1.0, 0.7, 5.0), 0.15, 1.6, 2, seed)
    b.blob((0.0, 0.2, 0.012), 0.34, I["muc"], (1.0, 1.0, 0.03), 0.2, 1.6, 2, seed)
    b.blob((0.12, 0.3, 0.02), 0.09, I["blue"], (1.0, 0.8, 0.2), 0.3, 2.0, 2, seed)
    b.blob((-0.14, 0.28, 0.02), 0.05, I["orange"], (1.0, 0.7, 0.2), 0.3, 2.0, 1, seed + 2)
    for k in range(9):
        a = random.uniform(0, 2 * math.pi)
        b.tube([(0.2 * math.cos(a), 0.2 * math.sin(a), 0.1 + random.uniform(0, 0.8)), (0.38 * math.cos(a), 0.38 * math.sin(a), 0.03), (0.55 * math.cos(a), 0.55 * math.sin(a), 0.004)], 0.003, I["web"], 3, False)
    finish(fn, b, mats)


os.makedirs(BASE, exist_ok=True)
build_lying("cad_bozzolo_disteso.glb", 3)
build_wall("cad_bozzolo_parete.glb", 5)
build_hanging("cad_bozzolo_appeso.glb", 7)
build_empty("cad_bozzolo_vuoto.glb", 9)
