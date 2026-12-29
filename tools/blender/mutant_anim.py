# Animazioni di movimento del mutante: eseguito da mutant.py (exec), usa setrot/hipsloc/keyall/arm/obj/BONES.
# Gambe e braccia con cinematica inversa: il piede d'appoggio arretra esattamente alla velocita' del clip (niente pattinamento),
# colpo con caricamento, peso e torsione, contatto al fotogramma ATK_CONTACT, recupero; morti con il corpo afflosciato a terra.
# Coordinate: fronte +Y, destra +X, su +Z. Rotazione X negativa = busto in avanti; Z positiva = si volta a sinistra.
FPS = 30
bpy.context.scene.render.fps = FPS
ATK_CONTACT = 12                       # fotogramma del contatto (0,4 s): in gioco coincide col danno (Enemy.MUT_CONTACT)
WALK_V, WALK_N = 1.7, 24               # velocita' (m/s) e fotogrammi del ciclo: Enemy.MUT_WALK_V / MUT_RUN_V
RUN_V, RUN_N = 2.5, 18

HEAD0 = {b[0]: V(b[2]) for b in BONES}
TAIL0 = {b[0]: V(b[3]) for b in BONES}
PAR = {b[0]: b[1] for b in BONES}

def eul(e):
    return Euler((math.radians(e[0]), math.radians(e[1]), math.radians(e[2])), "XYZ").to_matrix()

def frame3(d, pole):
    x = d.normalized()
    y = pole - x * pole.dot(x)
    if y.length < 1e-5:
        y = V((0, 0, 1)) - x * x.z
    y.normalize()
    return Matrix((x, y, x.cross(y))).transposed()

class Solver:
    """cinematica diretta/inversa in spazio del modello; ogni rotazione passa da setrot (quindi entra in REC)"""
    def __init__(self):
        self.D = {}
        self.H = {}
    def place(self, nm, R, loc=None):
        par = PAR[nm]
        if par is None:
            self.D[nm] = R
            self.H[nm] = HEAD0[nm].copy()
        else:
            off = HEAD0[nm] - HEAD0[par] + (V(loc) if loc is not None else V((0, 0, 0)))
            self.H[nm] = self.H[par] + self.D[par] @ off
            self.D[nm] = self.D[par] @ R
        e = R.to_euler("XYZ")
        setrot(nm, math.degrees(e.x), math.degrees(e.y), math.degrees(e.z))
    def limb(self, up, lo, end, target, pole, rest_pole, end_world=None, max_ext=0.985):
        par = PAR[up]
        S0 = self.H[par] + self.D[par] @ (HEAD0[up] - HEAD0[par])
        a = HEAD0[lo] - HEAD0[up]
        b = HEAD0[end] - HEAD0[lo]
        la, lb = a.length, b.length
        d = V(target) - S0
        dist = max(abs(la - lb) + 0.02, min(d.length, (la + lb) * max_ext))
        d.normalize()
        pole = V(pole)
        side = pole - d * pole.dot(d)
        if side.length < 1e-5:
            side = V((0, 0, 1)) - d * d.z
        side.normalize()
        ca = (la * la + dist * dist - lb * lb) / (2 * la * dist)
        mid = S0 + d * (la * ca) + side * (la * math.sqrt(max(0.0, 1 - ca * ca)))
        tip = S0 + d * dist
        rp = V(rest_pole)
        Dup = frame3(mid - S0, side) @ frame3(a, rp).transposed()
        Dlo = frame3(tip - mid, side) @ frame3(b, rp).transposed()
        self.place(up, self.D[par].inverted() @ Dup)
        self.place(lo, self.D[up].inverted() @ Dlo)
        if end_world == "flat":                      # mano appoggiata: dita orizzontali lungo l'avambraccio
            v = tip - mid
            flat = V((v.x, v.y, 0.0))
            if flat.length < 0.05:
                flat = V((1.0 if up.endswith(".R") else -1.0, 0.0, 0.0))
            Dh = (TAIL0[end] - HEAD0[end]).rotation_difference(flat.normalized()).to_matrix()
            self.place(end, Dlo.inverted() @ Dh)
        elif end_world is None:
            self.place(end, Matrix.Identity(3))
        else:
            self.place(end, Dlo.inverted() @ end_world)

POLE_LEG = {"R": (0.12, 1.0, 0.0), "L": (-0.12, 1.0, 0.0)}
POLE_ARM = {"R": (0.55, -1.0, -0.1), "L": (-0.55, -1.0, -0.1)}
BASE = dict(hips=(0, 0, -0.07), hr=(0, 0, 0), spine=(-12, 0, 0), chest=(-8, 0, 0), neck=(-12, 8, 0), head=(-2, 6, 0), jaw=8,
            sh_r=(0, 0, 0), sh_l=(0, 0, 0),
            hR=(0.12, 0.08, -0.60), hL=(-0.04, 0.20, -0.30), rel=True, flat=False,
            fR=(0.14, 0.0, 0.10), fL=(-0.14, 0.02, 0.10), frr=(0, 0, -6), flr=(0, 0, 10),
            pR=POLE_LEG["R"], pL=POLE_LEG["L"], aR=POLE_ARM["R"], aL=POLE_ARM["L"])

def P(**kw):
    d = dict(BASE)
    d.update(kw)
    return d

def apply(p):
    s = Solver()
    s.place("root", Matrix.Identity(3))
    s.place("hips", eul(p["hr"]), p["hips"])
    hipsloc(*p["hips"])
    for nm in ("spine", "chest", "neck", "head"):
        s.place(nm, eul(p[nm]))
    s.place("jaw", eul((p["jaw"], 0, 0)))
    for sd, k in (("R", "sh_r"), ("L", "sh_l")):
        s.place("shoulder." + sd, eul(p[k]))
    for sd in "RL":
        t = V(p["h" + sd])
        if p["rel"]:
            sh = "shoulder." + sd
            t = t + s.H[sh] + s.D[sh] @ (HEAD0["upper_arm." + sd] - HEAD0[sh])
        s.limb("upper_arm." + sd, "forearm." + sd, "hand." + sd, t, p["a" + sd], (0.55 if sd == "R" else -0.55, -1.0, -0.1),
               "flat" if p["flat"] else None, 0.97)
    for sd in "RL":
        rot = p["frr"] if sd == "R" else p["flr"]
        s.limb("thigh." + sd, "shin." + sd, "foot." + sd, p["f" + sd], p["p" + sd], (0.0, 1.0, 0.0), eul(rot), 0.995)

def blend(a, b, t):
    out = {}
    for k, va in a.items():
        vb = b[k]
        if k in ("rel", "flat"):
            out[k] = va if t < 0.5 else vb
        elif isinstance(va, (int, float)):
            out[k] = va + (vb - va) * t
        else:
            out[k] = tuple(va[i] + (vb[i] - va[i]) * t for i in range(3))
    return out

def keys_at(keys, f):
    """keys = [(fotogramma, posa, curva)]: curva "s" morbida, "in" accelera (colpo, caduta), "out" rallenta"""
    if f <= keys[0][0]:
        return keys[0][1]
    for i in range(1, len(keys)):
        f1, p1, c = keys[i]
        if f <= f1:
            f0, p0, _ = keys[i - 1]
            t = (f - f0) / (f1 - f0)
            t = t * t if c == "in" else (1 - (1 - t) ** 2 if c == "out" else sm(t))
            return blend(p0, p1, t)
    return keys[-1][1]

# ------------------------------------------------------------------ passo
def foot_cycle(u, v, T, beta, y0, lift, x, yaw, drag=0.0):
    """u = fase del piede (0 = appoggio del tallone). In appoggio il piede arretra a velocita' v costante."""
    L = v * beta * T
    if u < beta:
        k = u / beta
        y = y0 + L * 0.5 - L * k
        pitch = 14 * max(0.0, 1 - k / 0.18) - (26 - drag * 14) * max(0.0, (k - 0.72) / 0.28)
        lift_z = 0.0
    else:
        k = (u - beta) / (1 - beta)
        m = -v * (1 - beta) * T          # stessa velocita' dell'appoggio agli estremi: niente scatto allo stacco e all'atterraggio
        a, b = y0 - L * 0.5, y0 + L * 0.5
        k2, k3 = k * k, k * k * k
        y = (2 * k3 - 3 * k2 + 1) * a + (k3 - 2 * k2 + k) * m * 0.6 + (-2 * k3 + 3 * k2) * b + (k3 - k2) * m * 0.6
        pitch = -(26 - drag * 14) * max(0.0, 1 - k / 0.4) + 14 * sm(clamp01((k - 0.6) / 0.4))
        lift_z = lift * math.sin(math.pi * k ** 0.8)
    z = 0.10 + lift_z + max(0.0, -math.sin(math.radians(pitch))) * 0.17 + max(0.0, math.sin(math.radians(pitch))) * 0.07
    return (x, y, z), (pitch, 0, yaw)

def pose_walk(f, n):
    u = f / n
    p = 2 * math.pi * u
    T = n / FPS
    fR, rR = foot_cycle(u % 1.0, WALK_V, T, 0.60, 0.04, 0.13, 0.13, -6)
    fL, rL = foot_cycle((u + 0.53) % 1.0, WALK_V, T, 0.64, -0.02, 0.055, -0.15, 16, 0.7)     # gamba sinistra che striscia
    on_l = max(0.0, math.cos(p - 2 * math.pi * 0.80))
    apply(P(hips=(0.035 * math.cos(p - 1.9), 0.0, -0.11 + 0.028 * abs(math.sin(p - 0.3)) - 0.028 * on_l),
            hr=(0, 4 * math.cos(p - 1.9), 8 * math.cos(p) + 2),
            spine=(-15 + 3 * math.cos(2 * p - 0.6), -3 * math.cos(p - 1.9), -7 * math.cos(p)),
            chest=(-9 + 2 * math.cos(2 * p - 1.2), -3 * on_l, -7 * math.cos(p - 0.35)),
            neck=(-10, 10 + 4 * math.sin(p - 0.8), 2 * math.cos(p)),
            head=(-4 - 4 * math.cos(2 * p - 1.6), 14 + 5 * math.sin(p * 2 - 1.0), 5 * math.sin(p - 0.7)),
            jaw=12 + 6 * math.sin(2 * p),
            sh_r=(0, 4 * on_l, -6 * math.cos(p - 0.5)),
            hR=(0.11, 0.05 - 0.22 * math.cos(p - 0.55), -0.62 + 0.05 * abs(math.cos(p - 0.55))),
            hL=(-0.03 + 0.02 * math.sin(3 * p), 0.20 + 0.05 * math.cos(p - 0.4), -0.30 + 0.025 * math.sin(2 * p - 0.5)),
            fR=fR, frr=rR, fL=fL, flr=rL))

def _run(f, n, rush):
    u = f / n
    p = 2 * math.pi * u
    T = n / FPS
    fR, rR = foot_cycle(u % 1.0, RUN_V, T, 0.46, 0.06, 0.26, 0.13, -4)
    fL, rL = foot_cycle((u + 0.52) % 1.0, RUN_V, T, 0.50, 0.0, 0.13, -0.15, 14, 0.5)
    hR = (0.16, 0.12 - 0.36 * math.cos(p - 0.5), -0.46 + 0.10 * abs(math.sin(p - 0.5)))
    hL = (-0.06, 0.24 + 0.10 * math.cos(p - 0.5), -0.24 + 0.04 * math.sin(2 * p))
    if rush:        # carica: artigli aperti e protesi verso la preda, busto ancora piu' basso
        hR = (0.24 + 0.04 * math.sin(p), 0.46 - 0.10 * math.cos(p - 0.6), -0.16 + 0.07 * math.sin(2 * p))
        hL = (-0.16 - 0.03 * math.sin(p), 0.36 + 0.07 * math.cos(p - 0.6), -0.08 + 0.05 * math.sin(2 * p - 1.0))
    k = 1.0 if rush else 0.0
    apply(P(hips=(0.03 * math.cos(p - 1.4), 0.02, -0.14 - 0.035 * math.cos(2 * p - 1.3) - 0.03 * k),
            hr=(-4, 3 * math.cos(p - 1.4), 11 * math.cos(p)),
            spine=(-22 - 5 * k + 4 * math.cos(2 * p - 2.0), -3 * math.cos(p - 1.4), -10 * math.cos(p)),
            chest=(-12 - 3 * k, 0, -9 * math.cos(p - 0.4)),
            neck=(6 * k, 10, 0),
            head=(8 + 6 * k - 4 * math.cos(2 * p - 2.4), 14 + 5 * math.sin(2 * p - 1.0), 7 * math.sin(p - 0.6)),
            jaw=26 + 14 * k + 8 * math.sin(2 * p),
            sh_r=(8 * k, 0, -9 * math.cos(p - 0.5)), sh_l=(5 * k, 0, -5 * math.cos(p - 0.5)),
            hR=hR, hL=hL, fR=fR, frr=rR, fL=fL, flr=rL))

def pose_run(f, n):
    _run(f, n, False)

def pose_rush(f, n):
    _run(f, n, True)

# ------------------------------------------------------------------ fermo e guardia
def pose_idle(f, n):
    p = 2 * math.pi * f / n
    br = math.sin(2 * p)
    tw = max(0.0, math.sin(3 * p - 1.0)) ** 8          # scatto nervoso della testa, una volta per giro
    apply(P(hips=(0.035 * math.sin(p), 0.0, -0.06 - 0.008 * br), hr=(0, 3 * math.sin(p), 3 * math.sin(p - 0.8)),
            spine=(-11 + 2 * br, -2 * math.sin(p), 4 * math.sin(p - 1.2)), chest=(-8 + 1.5 * br, 0, -3 * math.sin(p - 1.6)),
            neck=(-11, 8 + 8 * tw, 0), head=(-4 + 6 * tw, 6 + 12 * math.sin(p + 1.0), 4 + 16 * tw), jaw=6 + 5 * br + 14 * tw,
            sh_r=(0, 0, 2 * br), hR=(0.10, 0.06 + 0.03 * math.sin(p - 0.5), -0.64), hL=(-0.03, 0.18 + 0.04 * tw, -0.31 + 0.02 * br)))

GUARD = P(hips=(0.0, -0.02, -0.13), hr=(0, 0, -8), spine=(-17, 0, -4), chest=(-9, 0, -3), neck=(-2, 10, 0), head=(6, 8, 6), jaw=18,
          hR=(0.22, 0.22, -0.40), hL=(-0.10, 0.30, -0.18), fL=(-0.15, 0.24, 0.10), fR=(0.17, -0.17, 0.10), frr=(0, 0, -18), flr=(0, 0, 6))

def pose_guard(f, n):
    p = 2 * math.pi * f / n
    g = dict(GUARD)
    g["hips"] = (0.025 * math.sin(p), -0.02 + 0.02 * math.sin(2 * p), -0.13 - 0.012 * math.sin(2 * p))
    g["chest"] = (-9 + 2.5 * math.sin(2 * p), 0, -3 + 3 * math.sin(p))
    g["head"] = (6 - 3 * math.sin(2 * p - 1), 8 + 6 * math.sin(p), 6)
    g["jaw"] = 16 + 9 * math.sin(2 * p)
    g["hR"] = (0.22, 0.22 + 0.04 * math.sin(p), -0.40 + 0.02 * math.sin(2 * p))
    g["hL"] = (-0.10, 0.30 + 0.03 * math.sin(2 * p + 1), -0.18)
    apply(g)

# ------------------------------------------------------------------ colpi (contatto al fotogramma ATK_CONTACT)
def G(**kw):
    d = dict(GUARD)
    d.update(kw)
    return d

# A: artigliata col braccio destro ipertrofico, dall'alto-dietro in diagonale
ATK_A = [(0, GUARD, "s"),
    (8, G(hips=(0.06, -0.12, -0.15), hr=(2, -4, -20), spine=(-2, 0, -20), chest=(4, -6, -20), neck=(-4, 12, 14), head=(4, 8, 16), jaw=30,
          sh_r=(0, -18, -10), hR=(0.46, -0.30, 0.10), aR=(0.8, -0.5, -0.5), hL=(0.02, 0.42, -0.10), fL=(-0.17, 0.30, 0.13)), "out"),
    (12, G(hips=(-0.03, 0.18, -0.17), hr=(-6, 4, 16), spine=(-24, 0, 18), chest=(-14, 8, 20), neck=(6, 6, -16), head=(16, 4, -10), jaw=46,
          sh_r=(0, 10, 16), hR=(-0.12, 0.66, -0.06), aR=(1.0, -0.2, 0.3), hL=(-0.28, -0.04, -0.34), aL=(-1.0, -0.4, 0), fL=(-0.16, 0.50, 0.10),
          frr=(-22, 0, -18), fR=(0.17, -0.17, 0.14)), "in"),
    (17, G(hips=(-0.07, 0.20, -0.21), hr=(-8, 6, 24), spine=(-32, 0, 26), chest=(-14, 10, 24), neck=(10, 4, -18), head=(20, 2, -12), jaw=26,
          sh_r=(0, 14, 22), hR=(-0.48, 0.30, -0.50), aR=(0.8, -0.3, 0.4), hL=(-0.30, -0.12, -0.32), aL=(-1.0, -0.4, 0), fL=(-0.16, 0.50, 0.10),
          frr=(-28, 0, -18), fR=(0.17, -0.14, 0.15)), "out"),
    (26, G(hips=(-0.02, 0.08, -0.15), hr=(-2, 2, 6), spine=(-22, 0, 8), chest=(-12, 3, 7), hR=(-0.02, 0.32, -0.50), hL=(-0.14, 0.18, -0.24),
          fL=(-0.16, 0.38, 0.14)), "s"),
    (36, GUARD, "s")]
# B: le due mani calate insieme (caricate all'altezza della testa, schiena inarcata, poi il peso crolla in avanti)
ATK_B = [(0, GUARD, "s"),
    (8, G(hips=(0.02, -0.11, -0.05), hr=(6, 0, -6), spine=(6, 0, -8), chest=(12, 0, -6), neck=(-14, 4, 0), head=(-8, 4, 8), jaw=40,
          sh_r=(0, -20, 0), sh_l=(0, 18, 0), hR=(0.30, -0.10, 0.22), aR=(1.0, 0.1, -0.5), hL=(-0.20, 0.12, 0.18), aL=(-1.0, 0.2, -0.5),
          fL=(-0.15, 0.24, 0.10)), "out"),
    (12, G(hips=(0.0, 0.17, -0.20), hr=(-12, 0, 2), spine=(-32, 0, 3), chest=(-18, 0, 4), neck=(12, 6, 0), head=(20, 6, -6), jaw=50,
          sh_r=(0, 8, 8), sh_l=(0, -8, -8), hR=(0.02, 0.62, -0.12), aR=(1.0, -0.4, 0.2), hL=(0.04, 0.46, -0.10), aL=(-1.0, -0.4, 0.2),
          fL=(-0.15, 0.46, 0.10), frr=(-24, 0, -16), fR=(0.17, -0.17, 0.15)), "in"),
    (17, G(hips=(0.0, 0.18, -0.28), hr=(-16, 0, 2), spine=(-42, 0, 4), chest=(-20, 0, 4), neck=(18, 6, 0), head=(26, 8, -8), jaw=22,
          hR=(0.08, 0.40, -0.52), aR=(1.0, -0.4, 0.2), hL=(-0.02, 0.30, -0.36), aL=(-1.0, -0.4, 0.2), fL=(-0.15, 0.46, 0.10),
          frr=(-28, 0, -16), fR=(0.17, -0.16, 0.15)), "out"),
    (27, G(hips=(0.02, 0.07, -0.18), spine=(-26, 0, -2), chest=(-12, 0, -2), hR=(0.20, 0.30, -0.50), hL=(-0.10, 0.24, -0.28),
          fL=(-0.15, 0.36, 0.14)), "s"),
    (36, GUARD, "s")]
# C: aggancio di rovescio col braccio sinistro e morso: la testa arriva insieme alla mano, poi strappa di lato
ATK_C = [(0, GUARD, "s"),
    (8, G(hips=(-0.07, -0.09, -0.15), hr=(0, 5, 16), spine=(-6, 0, 18), chest=(0, 6, 16), neck=(-8, -6, -14), head=(-2, -8, -12), jaw=34,
          sh_l=(0, 16, 14), hL=(-0.40, -0.02, -0.04), aL=(-0.6, -0.8, -0.4), hR=(0.20, 0.36, -0.34), fR=(0.18, -0.14, 0.10)), "out"),
    (12, G(hips=(0.04, 0.22, -0.18), hr=(-8, -4, -14), spine=(-28, 0, -14), chest=(-14, -6, -16), neck=(-6, 8, 8), head=(24, 10, 10), jaw=58,
          sh_l=(0, -10, -20), hL=(0.14, 0.40, 0.02), aL=(-1.0, -0.2, 0.2), hR=(0.30, -0.12, -0.46), aR=(1.0, -0.3, 0), fR=(0.17, 0.30, 0.10),
          fL=(-0.15, 0.24, 0.10), frr=(0, 0, -8)), "in"),
    (17, G(hips=(0.07, 0.20, -0.19), hr=(-8, -6, -20), spine=(-28, 4, -20), chest=(-14, -10, -20), neck=(-10, -10, 4), head=(12, -18, -14), jaw=8,
          sh_l=(0, -10, -20), hL=(0.22, 0.20, -0.22), aL=(-1.0, -0.2, 0.2), hR=(0.34, -0.14, -0.44), aR=(1.0, -0.3, 0), fR=(0.17, 0.30, 0.10),
          fL=(-0.15, 0.24, 0.10), frr=(0, 0, -8)), "out"),
    (27, G(hips=(0.02, 0.07, -0.15), hr=(-2, 0, -10), spine=(-20, 0, -6), head=(4, 6, 6), hR=(0.24, 0.14, -0.44), hL=(-0.08, 0.26, -0.20),
          fR=(0.18, 0.04, 0.15)), "s"),
    (36, GUARD, "s")]

def pose_atk_a(f, n):
    apply(keys_at(ATK_A, f))

def pose_atk_b(f, n):
    apply(keys_at(ATK_B, f))

def pose_atk_c(f, n):
    apply(keys_at(ATK_C, f))

# ------------------------------------------------------------------ morti: il corpo si affloscia, mani e piedi a terra (bersagli assoluti)
def D(**kw):
    d = P(rel=False)
    d.update(kw)
    return d

_STAND = D(hips=(0, 0, -0.08), spine=(-12, 0, 0), hR=(0.34, 0.12, 0.80), hL=(-0.24, 0.24, 1.05))
# A: colpito, le ginocchia cedono, si siede sui talloni e rotola sulla schiena; le braccia pendono sempre sotto le spalle
_BACK = D(hips=(0.03, -0.62, -0.82), hr=(86, 2, 6), spine=(2, 0, -4), chest=(2, 0, 4), neck=(4, 6, 0), head=(4, 36, 8), jaw=26,
          sh_r=(0, 4, 0), sh_l=(0, -4, 0), hR=(0.62, -0.78, 0.06), aR=(0.5, -0.6, -0.2), hL=(-0.42, -0.50, 0.07), aL=(-1.0, 0.0, -0.2),
          fR=(0.20, 0.24, 0.09), frr=(70, 0, -28), pR=(0.3, 0.0, 1.0),
          fL=(-0.34, -0.06, 0.09), flr=(40, 30, 40), pL=(-1.0, 0.2, 0.25), flat=True)
DEATH_A = [(0, _STAND, "s"),
    (4, D(hips=(0.0, -0.08, -0.09), hr=(6, 0, 10), spine=(8, 0, 12), chest=(10, 0, 8), head=(14, 0, 10), jaw=34,
          hR=(0.46, -0.02, 0.86), hL=(-0.34, 0.02, 0.96), fR=(0.14, -0.10, 0.14)), "out"),
    (12, D(hips=(0.05, -0.20, -0.40), hr=(14, 4, 12), spine=(-14, 0, 6), chest=(-8, 0, 4), neck=(-20, 0, 0), head=(-22, 14, 8), jaw=26,
          hR=(0.40, -0.06, 0.34), hL=(-0.34, 0.02, 0.44), fR=(0.18, -0.02, 0.10), fL=(-0.20, 0.10, 0.10), pL=(-0.6, 1.0, 0)), "s"),
    (21, D(hips=(0.05, -0.50, -0.78), hr=(56, 4, 10), spine=(-10, 0, 0), chest=(-8, 0, 2), neck=(-20, 0, 0), head=(-22, 18, 6), jaw=20,
          hR=(0.56, -0.40, 0.12), aR=(0.6, -0.6, -0.3), hL=(-0.50, -0.30, 0.14), aL=(-1.0, -0.2, -0.3),
          fR=(0.20, 0.16, 0.14), frr=(30, 0, -18), fL=(-0.30, -0.02, 0.11), pL=(-0.8, 0.6, 0.3), flat=True), "in"),
    (27, blend(_BACK, D(hips=(0.03, -0.62, -0.79), hr=(88, 2, 6), head=(14, 30, 8), hR=(0.62, -0.76, 0.09), hL=(-0.44, -0.52, 0.09),
          fR=(0.20, 0.24, 0.13), fL=(-0.34, -0.06, 0.11), pL=(-1.0, 0.3, 0.4), flat=True), 0.4), "in"),
    (34, _BACK, "out"), (42, _BACK, "s")]
# B: cade sulle ginocchia e poi in avanti, a faccia in giu'
_FRONT = D(hips=(-0.03, 0.34, -0.80), hr=(-88, 0, -6), spine=(0, 0, 4), chest=(2, 0, -4), neck=(14, 14, 0), head=(16, 58, 6), jaw=20,
          hR=(0.56, 1.02, 0.07), aR=(1.0, -0.3, 0.0), hL=(-0.40, 0.42, 0.07), aL=(-1.0, -0.2, 0.0),
          fR=(0.20, -0.50, 0.10), frr=(-76, 0, -24), pR=(0.3, 0.0, -1.0),
          fL=(-0.36, -0.26, 0.09), flr=(-70, -20, 40), pL=(-1.0, 0.1, -0.2), flat=True)
DEATH_B = [(0, _STAND, "s"),
    (4, D(hips=(0, -0.06, -0.09), spine=(6, 0, -10), chest=(8, 0, -8), head=(10, 0, -10), jaw=32, hR=(0.46, -0.04, 0.86), hL=(-0.34, 0.02, 0.96)), "out"),
    (13, D(hips=(0.02, 0.06, -0.48), hr=(-4, 0, -6), spine=(-22, 0, -4), chest=(-14, 0, 0), neck=(-12, 8, 0), head=(-16, 16, 10), jaw=20,
          hR=(0.34, 0.14, 0.24), hL=(-0.28, 0.18, 0.34), fR=(0.18, -0.34, 0.12), frr=(-50, 0, -10), fL=(-0.20, -0.20, 0.12), flr=(-40, 0, 12)), "in"),
    (20, D(hips=(0.0, 0.16, -0.56), hr=(-38, 0, -6), spine=(-14, 0, 0), chest=(-8, 0, -2), neck=(4, 12, 0), head=(6, 30, 8), jaw=22,
          hR=(0.42, 0.62, 0.08), aR=(1.0, -0.6, 0.0), hL=(-0.36, 0.48, 0.10), aL=(-1.0, -0.6, 0.0),
          fR=(0.20, -0.46, 0.11), frr=(-66, 0, -16), fL=(-0.28, -0.24, 0.10), flr=(-60, 0, 30), pR=(0.2, 1.0, -0.3), pL=(-0.6, 0.8, -0.3), flat=True), "s"),
    (28, _FRONT, "in"),
    (32, blend(_FRONT, D(hips=(-0.03, 0.34, -0.75), hr=(-84, 0, -6), head=(2, 40, 6), hR=(0.56, 1.02, 0.07), hL=(-0.40, 0.42, 0.07),
          fR=(0.20, -0.50, 0.15), flat=True), 0.6), "out"),
    (38, _FRONT, "s"), (44, _FRONT, "s")]
# dum dum: scagliato all'indietro, atterra di schiena; le braccia restano basse (trascinate dal busto) e sbattono a terra
_THROWN = D(hips=(-0.04, -1.18, -0.82), hr=(88, -3, -10), spine=(2, 0, 6), chest=(0, 0, 6), neck=(6, -8, 0), head=(6, -40, -10), jaw=48,
          hR=(0.66, -1.50, 0.06), aR=(1.0, 0.0, -0.2), hL=(-0.52, -1.02, 0.06), aL=(-1.0, -0.2, -0.2),
          fR=(0.34, -0.36, 0.09), frr=(55, 0, -36), pR=(1.0, 0.1, 0.35),
          fL=(-0.22, -0.32, 0.09), flr=(72, 0, 30), pL=(-0.3, 0.0, 1.0), flat=True)
DEATH_DD = [(0, _STAND, "s"),
    (5, D(hips=(0, -0.30, 0.04), hr=(20, 0, -6), spine=(16, 0, -8), chest=(18, 0, -6), neck=(16, 0, 0), head=(20, -14, -8), jaw=56,
          hR=(0.50, -0.02, 0.98), aR=(1.0, -0.3, -0.5), hL=(-0.40, -0.06, 1.04), aL=(-1.0, -0.3, -0.5),
          fR=(0.20, 0.0, 0.24), frr=(24, 0, -8), fL=(-0.18, -0.20, 0.30)), "out"),
    (12, D(hips=(-0.02, -0.90, -0.46), hr=(64, -2, -10), spine=(-4, 0, 0), chest=(-4, 0, 4), neck=(-12, 0, 0), head=(-18, -20, -8), jaw=44,
          hR=(0.60, -0.82, 0.24), aR=(1.0, -0.2, -0.4), hL=(-0.54, -0.66, 0.28), aL=(-1.0, -0.2, -0.4),
          fR=(0.30, -0.14, 0.40), frr=(40, 0, -18), fL=(-0.24, -0.20, 0.30), pR=(0.4, 0.6, 0.6)), "s"),
    (18, blend(_THROWN, D(hips=(-0.04, -1.12, -0.80), hr=(90, -3, -10), hR=(0.66, -1.42, 0.08), hL=(-0.56, -1.00, 0.08), head=(14, -30, -8),
          fR=(0.34, -0.30, 0.20), fL=(-0.22, -0.26, 0.18), flat=True), 0.6), "in"),
    (26, _THROWN, "out"), (32, _THROWN, "s")]

def lowest():
    bpy.context.view_layer.update()
    ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    zs = [v.co.z for v in me.vertices]
    ev.to_mesh_clear()
    return min(zs), max(zs)

def death_pose(keys, contact):
    def fn(f, n):
        p = keys_at(keys, f)
        apply(p)
        w = sm(clamp01((f - contact + 3) / 3.0))          # da quando il corpo tocca terra il punto piu' basso sta a quota zero
        for _ in range(3):          # tutto il corpo (bersagli di mani e piedi compresi) sale o scende
            lo = lowest()[0]
            fix = -lo if lo < 0.0 else -lo * w
            if abs(fix) < 0.004:
                break
            p = dict(p)
            for k in ("hips", "hR", "hL", "fR", "fL"):
                p[k] = (p[k][0], p[k][1], p[k][2] + fix)
            apply(p)
    return fn

# sit, stand ed emerge sono le pose di prima (24 fotogrammi al secondo): si ricampionano per tenere la stessa durata
def _resample(fn, n_old, n_new):
    def g(f, n):
        fn(f * (n_old / n_new), n_old)
    return g

CLIPS = [("sit", _resample(pose_sit, 96, 120), 120, True), ("stand", _resample(pose_stand, 40, 50), 50, False),
         ("idle", pose_idle, 96, True), ("guard", pose_guard, 48, True),
         ("walk", pose_walk, WALK_N, True), ("run", pose_run, RUN_N, True), ("rush", pose_rush, RUN_N, True),
         ("attack", pose_atk_a, 36, False), ("attack_b", pose_atk_b, 36, False), ("attack_c", pose_atk_c, 36, False),
         ("emerge", _resample(pose_emerge, 48, 60), 60, False),
         ("death", death_pose(DEATH_A, 27), 43, False), ("death_b", death_pose(DEATH_B, 28), 45, False),
         ("death_dumdum", death_pose(DEATH_DD, 18), 33, False)]

arm.animation_data_create()
for nm, fn, n, loop in CLIPS:
    arm.animation_data.action = None
    last = n + 1 if (loop or nm.startswith("attack")) else n
    poses = []          # prima si calcolano le pose (senza azione assegnata, o il ricalcolo della scena le sovrascrive)
    for f in range(last):
        neutral()
        fn(f % n if loop else f, n)
        poses.append({b: (pb.rotation_quaternion.copy(), pb.location.copy()) for b, pb in pbs.items()})
    if nm.startswith("death"):
        lo, hi = lowest()
        print("MORTE %s: fine clip, punto piu' basso %.3f, piu' alto %.3f m" % (nm, lo, hi))
    act = bpy.data.actions.new(nm)
    arm.animation_data.action = act
    for f, ps in enumerate(poses):
        for b, pb in pbs.items():
            pb.rotation_quaternion, pb.location = ps[b]
        keyall(f)
    act.use_fake_user = True
    tr = arm.animation_data.nla_tracks.new()
    tr.name = nm + ("_loop" if loop else "")
    st = tr.strips.new(nm + ("_loop" if loop else ""), 0, act)
    arm.animation_data.action = None
    tr.mute = True
for tr in arm.animation_data.nla_tracks:
    tr.mute = False
neutral()
