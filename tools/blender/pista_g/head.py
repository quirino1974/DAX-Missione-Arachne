"""PISTA G - testa procedurale: mesh deformata da sfera, fessure occhi e bocca, texture pelle, capelli, occhiali, ecc.
Coordinate testa-locali (m): centro testa = origine, volto verso -Y."""
from gcommon import *

# parametri dei tre personaggi inventati (stesso rig, stessa topologia)
CHARS = {
    "sci": dict(fem=0.0, age=0.85, skin=(0.80, 0.60, 0.50), hair=(0.62, 0.61, 0.58), hstyle="horseshoe", mus=True, beard=0.0,
                stubble=0.15, glasses="square", iris=(0.30, 0.38, 0.45), jaw=1.0, brow=(0.5, 0.49, 0.47), lip=(0.58, 0.36, 0.33)),
    "tech": dict(fem=0.0, age=0.35, skin=(0.78, 0.56, 0.44), hair=(0.13, 0.095, 0.07), hstyle="short", mus=False, beard=0.0,
                 stubble=0.75, glasses=None, iris=(0.25, 0.15, 0.07), jaw=1.12, brow=(0.12, 0.085, 0.06), lip=(0.55, 0.30, 0.27)),
    "doc": dict(fem=1.0, age=0.5, skin=(0.88, 0.69, 0.60), hair=(0.30, 0.13, 0.07), hstyle="bun", mus=False, beard=0.0,
                stubble=0.0, glasses="round", iris=(0.28, 0.40, 0.32), jaw=0.88, brow=(0.2, 0.09, 0.05), lip=(0.66, 0.30, 0.31)),
}
HX, HY, HZ = 0.074, 0.095, 0.115      # semiassi testa
EYE = 0.031                           # |x| centro occhio
EYE_Z = 0.006
EYE_Y = -0.069                        # centro bulbo
MZ = -0.0632                          # altezza fessura bocca


def zm_at(x):
    return MZ + 6.0 * x * x


def build_head(P, q="alta", holes=True):
    """Ritorna (bm, uvfun) della testa deformata; fori occhi e bocca ricavati. Vertici in metri testa-locali."""
    us, vs = (136, 100) if q == "alta" else (104, 78)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=us, v_segments=vs, radius=1.0)
    fem, age, jaw = P["fem"], P["age"], P["jaw"]
    co = np.array([v.co[:] for v in bm.verts], np.float64)
    nn = 2.6
    sf = 1.0 / (np.abs(co[:, 0]) ** nn + np.abs(co[:, 1]) ** nn + np.abs(co[:, 2]) ** nn + 1e-12) ** (1.0 / nn)
    co = co * sf[:, None]
    x = co[:, 0] * HX * (1.0 - 0.04 * fem); y = co[:, 1] * HY; z = co[:, 2] * HZ
    # mascella: restringe in basso, mento in avanti
    t = np.clip((-z - 0.02) / 0.095, 0, 1)
    x = x * (1 - (0.42 - 0.08 * (jaw - 1) * 1.0 + 0.05 * fem) * t ** 1.6 / max(jaw, 0.5) * 1.0)
    x = x * (0.97 + 0.03 * jaw)
    y = y - 0.006 * smooth(-0.07, -0.115, z) * (y < 0) * (1.0 - 0.3 * fem)
    # squadra un po' la mascella (angolo mandibola)
    ang = G(np.abs(x), z, 0.052, -0.058, 0.02, 0.02) * (y > -0.02)
    x = x + np.sign(x) * 0.004 * ang * jaw
    # nuca piu' piena, fronte inclinata
    y = y + 0.004 * smooth(0.0, 0.1, z) * (y > 0)
    fw = smooth(0.0, 0.035, -y)       # peso lato frontale
    ax = np.abs(x)
    dy = np.zeros_like(y)
    # naso
    dy -= 0.0105 * G(x, z, 0, -0.015, 0.0085, 0.03) * (1 - 0.15 * fem)
    dy -= 0.0150 * G(x, z, 0, -0.040, 0.011, 0.008) * (1 - 0.2 * fem)
    dy -= 0.0080 * G(ax, z, 0.016, -0.040, 0.0085, 0.0075)
    dy += 0.0040 * G(ax, z, 0.009, -0.047, 0.005, 0.0035)
    dy += 0.0040 * G(x, z, 0, -0.052, 0.014, 0.0035)
    # orbite, arcate, zigomi, guance
    dy += (0.0075 + 0.0020 * age) * G(ax, z, EYE, EYE_Z, 0.0165, 0.0115)
    dy -= (0.0100 - 0.003 * fem) * G(ax, z, 0.030, 0.026, 0.026, 0.0075)
    dy -= 0.0040 * G(ax, z, 0.052, -0.02, 0.018, 0.018)
    dy += (0.0035 + 0.003 * age) * G(ax, z, 0.040, -0.052, 0.014, 0.014)
    dy -= 0.0040 * G(x, z, 0, 0.010, 0.010, 0.008)
    # labbra e mento
    dy -= (0.0080 + 0.0020 * fem) * G(x, z, 0, -0.0575, 0.020, 0.0055)
    dy -= (0.0085 + 0.0025 * fem) * G(x, z, 0, -0.0695, 0.019, 0.0060)
    dy += 0.0035 * G(ax, z, 0.027, -0.063, 0.006, 0.006)
    dy += 0.0030 * G(x, z, 0, -0.0795, 0.018, 0.0035)
    dy -= 0.0090 * G(x, z, 0, -0.095, 0.017, 0.012) * jaw
    dy -= 0.0030 * G(x, z, 0, -0.108, 0.010, 0.008)
    # pieghe naso-labiali e borse (eta)
    dy += 0.0022 * age * G(ax, z, 0.026, -0.052, 0.0045, 0.014)
    dy += 0.0015 * age * G(ax, z, 0.030, -0.006, 0.014, 0.004)
    y = y + dy * fw
    # angoli dell'occhio / palpebre: leggero rialzo osso
    co2 = np.stack([x, y, z], 1)
    for v, p in zip(bm.verts, co2): v.co = p
    bm.verts.index_update(); bm.faces.ensure_lookup_table()
    # fori: occhi e bocca
    kill = []
    for f in bm.faces:
        c = f.calc_center_median()
        if c.y > -0.03: continue
        for sgn in (-1, 1):
            e = ((c.x - sgn * EYE) / 0.0120) ** 2 + ((c.z - (EYE_Z - 0.0006)) / 0.0062) ** 2
            if e < 1.0: kill.append(f)
        if abs(c.x) < 0.0235 and abs(c.z - zm_at(c.x)) < 0.0019 and c.y < -0.05: kill.append(f)
    if not holes:
        kill = []
    bmesh.ops.delete(bm, geom=list(set(kill)), context="FACES")
    for v in [v for v in bm.verts if not v.link_faces]: bm.verts.remove(v)
    bm.verts.index_update(); bm.normal_update()
    return bm


def head_uv(bm, mirror=False):
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for l in f.loops:
            c = l.vert.co
            l[uv].uv = ((c.x + 0.09) / 0.18, (c.z + 0.13) / 0.26)


def skin_tex(P, size=1024):
    S = size
    u = (np.arange(S) + 0.5) / S
    X = (-0.09 + u * 0.18)[None, :].repeat(S, 0)
    Z = (-0.13 + u * 0.26)[:, None].repeat(S, 1)
    AX = np.abs(X)
    fem, age = P["fem"], P["age"]
    base = np.array(P["skin"], np.float32)
    img = np.ones((S, S, 3), np.float32) * base
    n1 = vnoise(S, S, 5, 5, 1, 3); n2 = vnoise(S, S, 60, 60, 2, 2)
    img *= (0.95 + 0.10 * n1)[..., None]
    img += ((vnoise(S, S, 5, 5, 11, 2) - 0.5) * np.array([0.05, 0.0, -0.02]))[:, :, :] if False else 0
    red = np.array([0.10, -0.03, -0.02], np.float32)
    img += (G(AX, Z, 0.045, -0.032, 0.020, 0.018) * (0.5 + 0.4 * fem))[..., None] * red
    img += (G(X, Z, 0, -0.036, 0.012, 0.010) * 0.7)[..., None] * red          # punta naso
    img += (G(AX, Z, 0.024, 0.065, 0.05, 0.02) * 0.2 * age)[..., None] * red
    # ombre occhi, borse
    img *= (1 - 0.18 * G(AX, Z, EYE, EYE_Z + 0.004, 0.019, 0.013))[..., None]
    img *= (1 - (0.10 + 0.12 * age) * G(AX, Z, EYE, -0.003, 0.016, 0.004))[..., None] * np.array([1, 0.97, 1.0], np.float32)
    # bordo fessura (ciglia/rima)
    for sgn in (-1, 1):
        e = np.sqrt(((X - sgn * EYE) / 0.0120) ** 2 + ((Z - (EYE_Z - 0.0006)) / 0.0062) ** 2)
        rim = np.exp(-((e - 1.25) / 0.42) ** 2)
        up = smooth(-0.002, 0.003, Z - EYE_Z)
        img *= (1 - rim * (0.80 + 0.15 * up))[..., None]
    # narici, sotto naso
    img *= (1 - 0.55 * G(AX, Z, 0.0085, -0.0475, 0.0035, 0.0025))[..., None]
    img *= (1 - 0.20 * G(X, Z, 0, -0.052, 0.012, 0.004))[..., None]
    # labbra
    zm = MZ + 6.0 * X * X
    w = np.clip(1 - (AX / 0.0245) ** 2, 0, 1) ** 0.5
    up_l = (Z > zm) & (Z < zm + 0.0105 * w); lo_l = (Z <= zm) & (Z > zm - 0.0125 * w)
    lipc = np.array(P["lip"], np.float32)
    lm = np.clip((up_l | lo_l).astype(np.float32), 0, 1)
    lm = lm * (0.55 + 0.35 * fem)
    img = img * (1 - lm[..., None]) + lipc * lm[..., None] * (0.92 + 0.12 * n2[..., None])
    line = np.exp(-((Z - zm) / 0.0012) ** 2) * (AX < 0.0255)
    img *= (1 - 0.75 * line)[..., None]
    img *= (1 - 0.18 * G(AX, Z, 0.026, -0.063, 0.004, 0.005))[..., None]
    img *= (1 - 0.10 * G(X, Z, 0, -0.0795, 0.016, 0.003))[..., None]
    # rughe
    wr = age * 0.55
    for k, zz in enumerate((0.052, 0.061, 0.070, 0.079)):
        wav = 0.0015 * np.sin(X * 140 + k * 1.3)
        line = np.exp(-((Z - zz - wav) / 0.0012) ** 2) * smooth(0.055, 0.03, AX) * smooth(0.04, 0.05, Z)
        img *= (1 - wr * 0.30 * line)[..., None]
    img *= (1 - wr * 0.25 * np.exp(-(((AX - 0.007) / 0.0015) ** 2 + ((Z - 0.026) / 0.010) ** 2)))[..., None]
    for sg in (-1, 1):
        ang = (X * sg - 0.048)
        for k in range(3):
            d = np.abs((Z - (0.008 - 0.007 * k)) - (ang * (0.5 - 0.5 * k) * 1.0))
            img *= (1 - wr * 0.22 * np.exp(-(d / 0.0010) ** 2) * smooth(0.043, 0.050, X * sg) * smooth(0.074, 0.062, X * sg))[..., None]
        # solco naso-labiale
        d = np.abs((X * sg) - (0.017 + (-0.049 - Z) * 0.45))
        img *= (1 - (0.10 + 0.4 * wr) * np.exp(-(d / 0.0015) ** 2) * ((Z < -0.040) & (Z > -0.075)))[..., None]
    # barba/stoppia
    st = P["stubble"]
    if st > 0:
        mask = smooth(-0.044, -0.056, Z) * smooth(0.06, 0.045, AX) * (1 - lm)
        mask = np.maximum(mask, smooth(-0.04, -0.05, Z) * smooth(0.032, 0.02, AX) * (Z > -0.060) * (Z < -0.045))   # sopra labbro
        mask = np.maximum(mask, smooth(0.030, 0.045, AX) * smooth(-0.025, -0.045, Z) * smooth(0.075, 0.06, AX) * 0.8)
        mask = mask * (1 - smooth(-0.10, -0.125, Z) * 0.0)
        sp = (np.random.default_rng(5).random((S, S)) < (0.55 * st * mask)).astype(np.float32)
        sp = sp * 0.75 + 0.1 * (vnoise(S, S, 200, 200, 3) > 0.5)
        dark = np.array(P["hair"], np.float32) * 0.8 + 0.05
        img = img * (1 - 0.85 * sp[..., None] * mask[..., None]) + dark * 0.85 * sp[..., None] * mask[..., None]
        img *= (1 - 0.10 * st * mask)[..., None]
    img *= (0.985 + 0.03 * vnoise(S, S, 500, 500, 7))[..., None]    # pori
    return img


def eye_tex(P, size=256):
    S = size
    u = (np.arange(S) + 0.5) / S
    X = (u - 0.5)[None, :].repeat(S, 0) * 2; Z = (u - 0.5)[:, None].repeat(S, 1) * 2
    r = np.sqrt(X * X + Z * Z); ang = np.arctan2(Z, X)
    img = np.ones((S, S, 3), np.float32) * np.array([0.92, 0.89, 0.87], np.float32)
    img *= (1 - 0.25 * smooth(0.55, 1.0, r))[..., None]
    veins = (vnoise(S, S, 8, 40, 4) > 0.82).astype(np.float32) * smooth(0.3, 0.8, r) * 0.25
    img[..., 1] -= veins * 0.5; img[..., 2] -= veins * 0.5
    ir = 0.50; pu = 0.17
    ic = np.array(P["iris"], np.float32)
    streak = 0.75 + 0.5 * vnoise(S, S, 2, 64, 6)
    iris = np.clip(1 - smooth(ir - 0.03, ir, r), 0, 1)
    col = ic[None, None, :] * (0.55 + 0.9 * smooth(pu, ir, r))[..., None] * streak[..., None]
    col *= (1 - 0.55 * smooth(ir - 0.10, ir, r))[..., None]
    img = img * (1 - iris[..., None]) + col * iris[..., None]
    pup = 1 - smooth(pu - 0.02, pu + 0.02, r)
    img = img * (1 - pup[..., None]) + 0.01 * pup[..., None]
    cl = np.exp(-(((X + 0.18) ** 2 + (Z - 0.22) ** 2) / 0.006))
    img = img + cl[..., None] * 0.9
    return img


def hair_tex(P, size=512, cyl=True):
    S = size
    h = np.array(P["hair"], np.float32)
    n = vnoise(S, S, 4, 160, 8, 2)            # strisce verticali
    n2 = vnoise(S, S, 16, 60, 9, 2)
    img = h[None, None, :] * (0.55 + 0.9 * n[..., None]) * (0.85 + 0.3 * n2[..., None])
    if h.mean() > 0.4:   # grigi: striature chiare
        img = np.clip(img + 0.06 * (n2[..., None] - 0.5), 0, 1)
    return img


def cloth_tex(color, size=512, weave=0.06, seed=3, stripe=None):
    S = size
    c = np.array(color, np.float32)
    n = vnoise(S, S, 8, 8, seed, 3)
    yy, xx = np.mgrid[0:S, 0:S]
    w = (np.sin(xx * 2 * PI / 4) * np.sin(yy * 2 * PI / 4)) * weave
    img = c[None, None, :] * (0.88 + 0.24 * n[..., None] + w[..., None])
    return img


def uv_planar(bm, fx):
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for l in f.loops: l[uv].uv = fx(l.vert.co)


def uv_cyl(bm, scale_v=1.0, zc=0.0):
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for l in f.loops:
            c = l.vert.co; l[uv].uv = ((math.atan2(c.y, c.x) / (2 * PI)) % 1.0, 0.5 + (c.z - zc) * 4.0 * scale_v)


def shell_from(bm_head, mask_fn, thick_fn, name, mat_, uvmode="cyl", noise_amp=0.0025, seed=1):
    """Duplica le facce della testa dove mask_fn(co)>0 (bordo rifinito con una suddivisione) e le gonfia di thick_fn."""
    B = bmesh.new(); mp = {}
    for f in bm_head.faces:
        ms = [mask_fn(v.co) for v in f.verts]
        if max(ms) <= -0.004: continue
        vs = []
        for v, m in zip(f.verts, ms):
            if v.index not in mp:
                t = thick_fn(v.co, max(m, 0.0) + 0.002)
                mp[v.index] = B.verts.new(v.co + v.normal * t)
            vs.append(mp[v.index])
        try: B.faces.new(vs)
        except ValueError: pass
    bmesh.ops.subdivide_edges(B, edges=B.edges[:], cuts=1, use_grid_fill=True)
    kill = [f for f in B.faces if min(mask_fn(v.co) for v in f.verts) <= 0.0]
    bmesh.ops.delete(B, geom=kill, context="FACES")
    for v in [v for v in B.verts if not v.link_faces]: B.verts.remove(v)
    for f in B.faces: f.smooth = True
    B.verts.index_update(); B.normal_update()
    return B
