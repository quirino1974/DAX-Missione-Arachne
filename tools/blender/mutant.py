# Mutante della spedizione americana: membro infettato dai ragni, interamente nostro (modello, texture PBR, rig, animazioni).
# Uso: blender -b --python mutant.py -- <uscita.glb> [SZ=512]     (SZ = lato delle texture; 512 = qualita' MEDIA)
# Coordinate Blender: fronte +Y (= -Z nel gioco), su +Z, destra +X. Un solo mesh (circa 5000 triangoli), 9 materiali, 21 ossa, 8 clip.
# Equipaggiamento moderno attuale (stesso look dei cadaveri della spedizione): giacca softshell grigio-blu con pannelli arancio, pantaloni grafite,
# zaino oliva, radio al petto, cappellino con lampada LED, cuffia con microfono. Segni dell'infezione: pelle scurita con vene, fili e bozzoli di seta,
# braccio destro ipertrofico, gobba sulla schiena, testa inclinata, occhi che brillano.
import bpy, bmesh, math, os, sys, random
import numpy as np
from mathutils import Vector, Matrix, Euler, Quaternion
from mathutils import noise as mnoise

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[0] if args else os.path.join(os.environ.get("DAX_TMP", "tmp"), "tmp_w/mutant.glb")
SZ = 512
VAR = "exp"
for a in args[1:]:
    if a.startswith("SZ="):
        SZ = int(a[3:])
    if a.startswith("VAR="):
        VAR = a[4:]
ANIM_ONLY = "ANIM=1" in args
# VARIANTI: grotta = tute da lavoro e giacche della spedizione sporche di roccia e polvere; base = camici e tute da base. exp = originale
VARS = {
    "exp":   dict(jacket=(0.13, 0.18, 0.24), panel=(0.72, 0.28, 0.05), pants=(0.11, 0.115, 0.12), gear=(0.2, 0.23, 0.12), jdirt=0.55, skin=(0.30, 0.25, 0.23), pack=1, radio=1, cap=1, headset=1, coat=0, badge=0, silk=1.0, dust=0.12, face=0, seed=0),
    "cave2": dict(jacket=(0.36, 0.28, 0.14), panel=(0.55, 0.17, 0.04), pants=(0.30, 0.24, 0.14), gear=(0.17, 0.15, 0.10), jdirt=0.9, skin=(0.37, 0.28, 0.22), pack=0, radio=0, cap=1, headset=0, coat=0, badge=0, silk=1.5, dust=0.55, face=1, seed=40),
    "cave3": dict(jacket=(0.30, 0.11, 0.09), panel=(0.62, 0.62, 0.6), pants=(0.20, 0.19, 0.16), gear=(0.26, 0.2, 0.12), jdirt=0.85, skin=(0.26, 0.23, 0.2), pack=1, radio=1, cap=0, headset=1, coat=0, badge=0, silk=0.6, dust=0.6, face=2, seed=80),
    "base1": dict(jacket=(0.62, 0.63, 0.61), panel=(0.1, 0.36, 0.5), pants=(0.12, 0.3, 0.4), gear=(0.3, 0.3, 0.3), jdirt=0.3, skin=(0.35, 0.31, 0.29), pack=0, radio=0, cap=0, headset=0, coat=1, badge=1, silk=0.8, dust=0.0, face=3, seed=120),
    "base2": dict(jacket=(0.15, 0.17, 0.2), panel=(0.72, 0.66, 0.08), pants=(0.14, 0.16, 0.19), gear=(0.25, 0.25, 0.27), jdirt=0.4, skin=(0.31, 0.26, 0.24), pack=0, radio=1, cap=0, headset=1, coat=0, badge=1, silk=1.2, dust=0.0, face=4, seed=160),
}
P = VARS[VAR]
bpy.ops.wm.read_factory_settings(use_empty=True)
V = Vector
rnd = random.Random(7)

# ------------------------------------------------------------------ texture procedurali (numpy, tileable)
def _field(n, k0, seed, p=2.0):
    rg = np.random.RandomState(seed)
    f = rg.normal(size=(n, n))
    F = np.fft.fft2(f)
    fx = np.fft.fftfreq(n)[:, None] * n
    fy = np.fft.fftfreq(n)[None, :] * n
    k = np.sqrt(fx * fx + fy * fy)
    F *= 1.0 / (1.0 + (k / k0) ** p)
    F[0, 0] = 0
    r = np.real(np.fft.ifft2(F))
    r = (r - r.min()) / (r.max() - r.min() + 1e-9)
    return r

def fbm(n, seed, k0=4.0, octs=4):
    out = np.zeros((n, n))
    amp = 1.0
    tot = 0.0
    for o in range(octs):
        out += amp * _field(n, k0 * (2 ** o), seed + o * 17)
        tot += amp
        amp *= 0.5
    out /= tot
    return (out - out.min()) / (out.max() - out.min() + 1e-9)

def normal_from_height(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    nz = np.ones_like(h)
    ln = np.sqrt(gx * gx + gy * gy + nz * nz)
    return np.stack([-gx / ln * 0.5 + 0.5, gy / ln * 0.5 + 0.5, nz / ln * 0.5 + 0.5, np.ones_like(h)], axis=-1)

def mkimg(name, arr, cs="sRGB"):
    n = arr.shape[0]
    im = bpy.data.images.new(name, n, n, alpha=False)
    im.colorspace_settings.name = cs
    a = np.clip(arr, 0, 1)
    if a.shape[-1] == 3:
        a = np.concatenate([a, np.ones((n, n, 1))], axis=-1)
    im.pixels.foreach_set(a.astype(np.float32).ravel())
    im.pack()
    return im

def col(arr_rgb, shape):
    return np.ones(shape + (3,)) * np.array(arr_rgb)

def tex_skin(n, tint=(0.30, 0.25, 0.23), so=0):
    b1 = fbm(n, 11 + so, 3, 4)
    b2 = fbm(n, 23, 8, 3)
    base = col(tint, (n, n))
    purple = col((0.20, 0.12, 0.17), (n, n))
    base = base * (1 - b1[..., None]) + purple * b1[..., None]
    pale = fbm(n, 31, 2, 3)
    base = base * (0.75 + 0.5 * pale[..., None])
    rid = 1.0 - np.abs(2.0 * fbm(n, 41, 5, 3) - 1.0)
    veins = np.clip((rid - 0.93) * 14.0, 0, 1)
    base = base * (1 - 0.8 * veins[..., None]) + col((0.05, 0.07, 0.12), (n, n)) * 0.8 * veins[..., None]
    sore = np.clip((fbm(n, 53, 10, 2) - 0.78) * 9.0, 0, 1)
    base = base * (1 - sore[..., None]) + col((0.30, 0.04, 0.03), (n, n)) * sore[..., None]
    base *= 0.9 + 0.2 * b2[..., None]
    h = 0.5 + 0.25 * fbm(n, 61, 24, 3) - 0.3 * sore + 0.2 * veins
    rough = np.clip(0.62 - 0.35 * sore + 0.1 * (b2 - 0.5), 0.2, 0.95)
    return base, normal_from_height(h, 3.0 * n / 256), rough

def tex_fabric(n, color, seed, weave=64.0, dirt=0.5, stain=0.0, gloss=0.55):
    yy, xx = np.mgrid[0:n, 0:n] / n
    w = 0.5 + 0.25 * np.sin(xx * weave * 2 * math.pi) * np.sin(yy * weave * 2 * math.pi) + 0.12 * np.sin(xx * weave * 4 * math.pi)
    d = fbm(n, seed, 3, 5)
    base = col(color, (n, n)) * (0.82 + 0.3 * w[..., None])
    dirtc = col((0.07, 0.06, 0.05), (n, n))
    dm = np.clip((d - 0.45) * 2.2, 0, 1) * dirt
    base = base * (1 - dm[..., None]) + dirtc * dm[..., None]
    if stain > 0:
        s = np.clip((fbm(n, seed + 5, 3, 4) - 0.62) * 6.0, 0, 1) * stain
        base = base * (1 - s[..., None]) + col((0.16, 0.025, 0.02), (n, n)) * s[..., None]
        g = np.clip((fbm(n, seed + 9, 5, 3) - 0.7) * 8.0, 0, 1) * stain * 0.6
        base = base * (1 - g[..., None]) + col((0.12, 0.2, 0.05), (n, n)) * g[..., None]
    tear = np.clip(1.0 - np.abs(fbm(n, seed + 13, 6, 2) - 0.5) * 70.0, 0, 1)
    tear *= (fbm(n, seed + 14, 2, 2) > 0.62)
    base = base * (1 - 0.7 * tear[..., None])
    h = w * 0.6 + 0.3 * d - 0.5 * tear
    rough = np.clip(gloss + 0.25 * d + 0.1 * (0.5 - w), 0.2, 1.0)
    return base, normal_from_height(h, 2.2 * n / 256), rough

def tex_silk(n):
    yy, xx = np.mgrid[0:n, 0:n] / n
    f = fbm(n, 71, 3, 3)
    fib = 0.5 + 0.5 * np.sin((xx * 90 + 6 * f) * math.pi) * np.sin((yy * 7 + 2 * f) * math.pi)
    base = col((0.5, 0.47, 0.39), (n, n)) * (0.55 + 0.55 * fib[..., None]) * (0.55 + 0.6 * f[..., None])      # seta sporca: avorio grigio con vuoti scuri (bianca e liscia sembrava una palla di neve)
    h = fib * 0.7 + f * 0.3
    return base, normal_from_height(h, 2.0 * n / 256), np.clip(0.55 + 0.2 * (1 - fib), 0.3, 0.9)

def mk_mat(name, tex, metal=0.0, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    if tex is not None:
        alb, nrm, rgh = tex
        ia = mkimg(name + "_albedo", alb)
        inn = mkimg(name + "_normal", nrm, "Non-Color")
        orm = np.stack([np.ones_like(rgh), rgh, np.ones_like(rgh) * metal], axis=-1)
        io = mkimg(name + "_orm", orm, "Non-Color")
        ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = ia
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = inn
        to = nt.nodes.new("ShaderNodeTexImage"); to.image = io
        nm = nt.nodes.new("ShaderNodeNormalMap")
        sp = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        nt.links.new(to.outputs["Color"], sp.inputs["Color"])
        nt.links.new(sp.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sp.outputs["Blue"], bsdf.inputs["Metallic"])
    if emit:
        bsdf.inputs["Base Color"].default_value = (*[c * 0.3 for c in emit], 1)
        bsdf.inputs["Emission Color"].default_value = (*emit, 1)
        bsdf.inputs["Emission Strength"].default_value = 3.0
        bsdf.inputs["Roughness"].default_value = 0.35
    return m

def flat_mat(name, c, rough, metal):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m

def dusty(t, d, so=0):
    if d <= 0.0:
        return t
    alb, nrm, rgh = t
    n = alb.shape[0]
    f = fbm(n, 301 + so, 6, 4)
    w = np.clip((f - 0.35) * 2.2, 0, 1)[..., None] * d
    alb = alb * (1 - w) + col((0.42, 0.38, 0.33), (n, n)) * w * (0.8 + 0.3 * fbm(n, 307 + so, 20, 2)[..., None])
    return alb, nrm, np.clip(rgh * (1 - w[..., 0]) + 0.95 * w[..., 0], 0.1, 1.0)

MATN = ["skin", "jacket", "panel", "pants", "gear", "silk", "plastic", "led", "eye"]
MATS = [
    mk_mat("Pelle", tex_skin(SZ, P["skin"], P["seed"])),
    mk_mat("Giacca", dusty(tex_fabric(SZ, P["jacket"], 101 + P["seed"], 72, P["jdirt"], 0.7), P["dust"], P["seed"])),
    mk_mat("Pannello", dusty(tex_fabric(SZ // 2, P["panel"], 131 + P["seed"], 64, 0.5, 0.5), P["dust"] * 0.7, P["seed"])),
    mk_mat("Pantaloni", dusty(tex_fabric(SZ, P["pants"], 161 + P["seed"], 80, 0.6, 0.4), P["dust"], P["seed"] + 5)),
    mk_mat("Equip", tex_fabric(SZ // 2, P["gear"], 191 + P["seed"], 48, 0.55, 0.3, 0.7)),
    mk_mat("Seta", tex_silk(SZ // 2)),
    flat_mat("Plastica", (0.025, 0.025, 0.03), 0.45, 0.2),
    mk_mat("LED", None, 0.0, (1.0, 0.97, 0.88)),
    mk_mat("Occhio", None, 0.0, (0.75, 0.95, 0.25)),
]
MI = {n: i for i, n in enumerate(MATN)}

# ------------------------------------------------------------------ scheletro
BONES = [  # nome, genitore, testa, coda
    ("root", None, (0, 0, 0), (0, 0, 0.12)),
    ("hips", "root", (0, 0, 0.94), (0, 0.0, 1.08)),
    ("spine", "hips", (0, 0, 1.08), (0, 0.05, 1.30)),
    ("chest", "spine", (0, 0.05, 1.30), (0, 0.10, 1.50)),
    ("neck", "chest", (0, 0.10, 1.50), (0, 0.19, 1.62)),
    ("head", "neck", (0, 0.19, 1.62), (0.03, 0.22, 1.86)),
    ("jaw", "head", (0.0, 0.22, 1.71), (0.0, 0.33, 1.68)),
    ("shoulder.R", "chest", (0.07, 0.10, 1.47), (0.20, 0.08, 1.45)),
    ("upper_arm.R", "shoulder.R", (0.20, 0.08, 1.45), (0.30, 0.07, 1.14)),
    ("forearm.R", "upper_arm.R", (0.30, 0.07, 1.14), (0.34, 0.15, 0.80)),
    ("hand.R", "forearm.R", (0.34, 0.15, 0.80), (0.34, 0.19, 0.60)),
    ("shoulder.L", "chest", (-0.07, 0.10, 1.46), (-0.19, 0.07, 1.42)),
    ("upper_arm.L", "shoulder.L", (-0.19, 0.07, 1.42), (-0.27, 0.03, 1.17)),
    ("forearm.L", "upper_arm.L", (-0.27, 0.03, 1.17), (-0.20, 0.17, 1.03)),
    ("hand.L", "forearm.L", (-0.20, 0.17, 1.03), (-0.17, 0.27, 0.95)),
    ("thigh.R", "hips", (0.10, 0.0, 0.95), (0.12, 0.03, 0.52)),
    ("shin.R", "thigh.R", (0.12, 0.03, 0.52), (0.12, -0.02, 0.10)),
    ("foot.R", "shin.R", (0.12, -0.02, 0.10), (0.12, 0.17, 0.04)),
    ("thigh.L", "hips", (-0.10, 0.0, 0.95), (-0.12, 0.01, 0.52)),
    ("shin.L", "thigh.L", (-0.12, 0.01, 0.52), (-0.12, -0.03, 0.10)),
    ("foot.L", "shin.L", (-0.12, -0.03, 0.10), (-0.12, 0.16, 0.04)),
]
BI = {b[0]: i for i, b in enumerate(BONES)}

# ------------------------------------------------------------------ geometria
bm = bmesh.new()
dl = bm.verts.layers.deform.verify()
uvl = bm.loops.layers.uv.verify()

def _wv(p, w):
    v = bm.verts.new(p)
    for b, k in w.items():
        if k > 1e-4:
            v[dl][BI[b]] = k
    return v

def _face(vs, mat, smooth=True):
    try:
        f = bm.faces.new(vs)
    except ValueError:
        return None
    f.material_index = MI[mat]
    f.smooth = smooth
    return f

def smooth_step(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)

def chain_w(joints, names, band=0.07):
    """pesi lungo una catena: joints = punti dell'asse (n+1), names = n ossa; sfumatura +-band attorno alle articolazioni"""
    segs = []
    L = 0.0
    for a, b in zip(joints[:-1], joints[1:]):
        d = (V(b) - V(a)).length
        segs.append((L, L + d))
        L += d
    def f(p):
        p = V(p)
        best = None
        for i, (a, b) in enumerate(zip(joints[:-1], joints[1:])):
            a = V(a); b = V(b)
            ab = b - a
            t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
            d = (p - (a + ab * t)).length
            if best is None or d < best[0]:
                best = (d, segs[i][0] + t * ab.length)
        s = best[1]
        w = {}
        for i, nm in enumerate(names):
            lo = segs[i][0]
            hi = segs[i][1]
            a = 1.0 if i == 0 else smooth_step((s - (lo - band)) / (2 * band))
            b = 1.0 if i == len(names) - 1 else 1.0 - smooth_step((s - (hi - band)) / (2 * band))
            w[nm] = a * b
        tot = sum(w.values()) or 1.0
        return {k: v / tot for k, v in w.items()}
    return f

def rigid(b):
    return lambda p: {b: 1.0}

def sweep(pts, rads, mat, wf, sides=8, cap0=True, cap1=True, rot=0.0, lump=0.0, seed=0, up=None):
    """tubo ellittico lungo la spezzata pts; rads = [(rx, ry)] per punto (rx laterale, ry in avanti); lump = rugosita'"""
    pts = [V(p) for p in pts]
    rings = []
    ref = V(up) if up is not None else V((0, 1, 0))
    for i, p in enumerate(pts):
        if i == 0:
            t = pts[1] - pts[0]
        elif i == len(pts) - 1:
            t = pts[-1] - pts[-2]
        else:
            t = pts[i + 1] - pts[i - 1]
        t.normalize()
        side = t.cross(ref)
        if side.length < 1e-3:
            side = t.cross(V((1, 0, 0)))
        side.normalize()
        fw = side.cross(t).normalized()
        ring = []
        rx, ry = rads[i]
        for j in range(sides):
            a = 2 * math.pi * j / sides + rot
            k = 1.0
            if lump:
                k += lump * mnoise.noise(V((math.cos(a) * 2 + seed, math.sin(a) * 2 + i * 0.7, seed * 0.3)))
            q = p + side * (math.cos(a) * rx * k) + fw * (math.sin(a) * ry * k)
            ring.append(_wv(q, wf(q)))
        rings.append(ring)
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for j in range(sides):
            _face([r0[j], r0[(j + 1) % sides], r1[(j + 1) % sides], r1[j]], mat)
    for ring, tip, do in ((rings[0], pts[0], cap0), (rings[-1], pts[-1], cap1)):
        if do:
            c = _wv(tip, wf(tip))
            for j in range(sides):
                if ring is rings[0]:
                    _face([c, ring[(j + 1) % sides], ring[j]], mat)
                else:
                    _face([c, ring[j], ring[(j + 1) % sides]], mat)

def blob(c, r, mat, wf, u=8, v=6, lump=0.0, seed=0, rot=None):
    c = V(c)
    R = Euler(rot).to_matrix() if rot else Matrix.Identity(3)
    top = None
    ring_list = []
    for i in range(1, v):
        th = math.pi * i / v
        ring = []
        for j in range(u):
            ph = 2 * math.pi * j / u
            n = V((math.sin(th) * math.cos(ph), math.sin(th) * math.sin(ph), math.cos(th)))
            k = 1.0 + (lump * mnoise.noise(n * 1.6 + V((seed, seed * 0.5, 0))) if lump else 0.0)
            q = c + R @ V((n.x * r[0] * k, n.y * r[1] * k, n.z * r[2] * k))
            ring.append(_wv(q, wf(q)))
        ring_list.append(ring)
    t = _wv(c + R @ V((0, 0, r[2])), wf(c + R @ V((0, 0, r[2]))))
    b = _wv(c + R @ V((0, 0, -r[2])), wf(c + R @ V((0, 0, -r[2]))))
    for j in range(u):
        _face([t, ring_list[0][(j + 1) % u], ring_list[0][j]], mat)
        _face([b, ring_list[-1][j], ring_list[-1][(j + 1) % u]], mat)
    for r0, r1 in zip(ring_list[:-1], ring_list[1:]):
        for j in range(u):
            _face([r0[j], r0[(j + 1) % u], r1[(j + 1) % u], r1[j]], mat)

def box(c, s, mat, wf, rot=None, bev=0.0):
    c = V(c)
    R = Euler(rot).to_matrix() if rot else Matrix.Identity(3)
    hs = V(s) * 0.5
    vs = {}
    for ix in (-1, 1):
        for iy in (-1, 1):
            for iz in (-1, 1):
                q = c + R @ V((ix * hs.x, iy * hs.y, iz * hs.z))
                vs[(ix, iy, iz)] = _wv(q, wf(q))
    for quad in (((-1, -1, -1), (-1, 1, -1), (1, 1, -1), (1, -1, -1)), ((-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)),
                 ((-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)), ((-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)),
                 ((-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)), ((1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1))):
        _face([vs[k] for k in quad], mat, False)

def strand(p0, p1, r, mat, wf, bow=V((0, 0, 0)), sides=3, n=3):
    pts = []
    for i in range(n + 1):
        t = i / n
        pts.append(V(p0).lerp(V(p1), t) + bow * math.sin(t * math.pi))
    sweep(pts, [(r * (1.0 - 0.6 * i / n), r * (1.0 - 0.6 * i / n)) for i in range(n + 1)], mat, wf, sides, True, True)

wf_chest_early = lambda p: {"chest": 1.0}
# ---- corpo: busto (giacca softshell), bacino e gambe (pantaloni), testa, braccia
spine_pts = [(0, 0.0, 0.92), (0, 0.0, 1.00), (0, 0.0, 1.10), (0, 0.025, 1.20), (0, 0.04, 1.28), (0, 0.06, 1.36), (0, 0.08, 1.43), (0, 0.10, 1.49), (0, 0.11, 1.53)]
wf_torso = chain_w([(0, 0, 0.95), (0, 0.0, 1.10), (0, 0.06, 1.34), (0, 0.12, 1.55)], ["hips", "spine", "chest"], 0.06)
sweep(spine_pts, [(0.185, 0.115), (0.18, 0.115), (0.172, 0.113), (0.176, 0.117), (0.188, 0.126), (0.205, 0.136), (0.218, 0.142), (0.20, 0.13), (0.15, 0.105)], "jacket", wf_torso, 12, True, True, lump=0.02, seed=3)
# pannelli arancio sulle spalle e sulle maniche
for sx in (1, -1):
    sweep([(sx * 0.10, 0.09, 1.50), (sx * 0.17, 0.09, 1.495), (sx * 0.23, 0.08, 1.46)], [(0.07, 0.065), (0.075, 0.07), (0.08, 0.075)], "panel", rigid("chest"), 6, True, True, up=(0, 0, 1))
# gobba sulla schiena (la massa che gonfia la giacca)
blob((0.02, -0.08, 1.46), (0.15, 0.12, 0.13), "jacket", rigid("chest"), 10, 6, 0.25, 4)
# cerniera centrale e tasche con patta sul petto e sui fianchi
box((0.0, 0.134, 1.30), (0.012, 0.01, 0.32), "plastic", wf_torso)
for sx in (1, -1):
    box((sx * 0.105, 0.138, 1.33), (0.08, 0.012, 0.075), "jacket", wf_chest_early)
    box((sx * 0.105, 0.145, 1.355), (0.085, 0.012, 0.02), "panel", wf_chest_early)
    box((sx * 0.14, 0.116, 1.07), (0.08, 0.015, 0.1), "jacket", wf_torso)
# colletto alto
sweep([(0, 0.15, 1.55), (0, 0.17, 1.60), (0, 0.19, 1.65)], [(0.095, 0.085), (0.09, 0.08), (0.085, 0.075)], "jacket", rigid("neck"), 12, False, False)
# bacino / cintura
sweep([(0, 0.0, 0.84), (0, 0.0, 0.93), (0, 0.0, 1.02)], [(0.19, 0.12), (0.2, 0.125), (0.19, 0.12)], "pants", rigid("hips"), 10, True, True)
box((0, 0.0, 0.99), (0.4, 0.26, 0.05), "gear", rigid("hips"), bev=0.0)
box((0.17, 0.08, 0.93), (0.1, 0.07, 0.12), "gear", rigid("hips"))          # tasca da cintura
# gambe: coscia, ginocchio, stinco, stivale
for sx, nm, ys in ((1, "R", 0.0), (-1, "L", -0.02)):
    j = [(sx * 0.10, 0.0, 0.96), (sx * 0.12, 0.03 + ys, 0.52), (sx * 0.12, -0.02 + ys, 0.12)]
    wl = chain_w(j, [f"thigh.{nm}", f"shin.{nm}"], 0.07)
    sweep([(sx * 0.10, 0.0, 0.96), (sx * 0.105, 0.008, 0.85), (sx * 0.11, 0.015, 0.75), (sx * 0.115, 0.022, 0.63), (sx * 0.12, 0.03 + ys, 0.53), (sx * 0.12, 0.02 + ys, 0.43), (sx * 0.12, 0.01 + ys, 0.34), (sx * 0.12, -0.005 + ys, 0.25), (sx * 0.12, -0.02 + ys, 0.16)],
          [(0.105, 0.105), (0.1, 0.1), (0.095, 0.095), (0.085, 0.088), (0.075, 0.08), (0.068, 0.074), (0.065, 0.07), (0.066, 0.07), (0.07, 0.07)], "pants", wl, 10, False, False, lump=0.04, seed=5 + sx)
    box((sx * 0.12, 0.085 + ys, 0.53), (0.12, 0.05, 0.12), "gear", wl)       # ginocchiera
    # stivale: gambale, suola, punta
    sweep([(sx * 0.12, -0.02 + ys, 0.17), (sx * 0.12, -0.02 + ys, 0.08)], [(0.075, 0.078), (0.082, 0.085)], "plastic", rigid(f"shin.{nm}"), 8, True, False)
    sweep([(sx * 0.12, -0.075 + ys, 0.075), (sx * 0.12, 0.0 + ys, 0.062), (sx * 0.12, 0.10 + ys, 0.055), (sx * 0.12, 0.20 + ys, 0.045)],
          [(0.05, 0.05), (0.056, 0.058), (0.058, 0.052), (0.05, 0.04)], "plastic", rigid(f"foot.{nm}"), 10, True, True, up=(0, 0, 1))
    box((sx * 0.12, 0.065 + ys, 0.012), (0.12, 0.30, 0.024), "gear", rigid(f"foot.{nm}"))
# testa
wf_head = lambda p: {"head": 1.0}
blob((0.02, 0.215, 1.77), (0.095, 0.115, 0.125), "skin", wf_head, 16, 11, 0.18, 9, (0, 0.12, 0.0))
blob((0.065, 0.31, 1.77), (0.055, 0.05, 0.05), "skin", wf_head, 8, 5, 0.1, 2)           # zigomo destro gonfio
blob((-0.02, 0.255, 1.835), (0.07, 0.06, 0.05), "skin", wf_head, 8, 5, 0.35, 12)       # bozzo sulla fronte
# collo
sweep([(0, 0.11, 1.50), (0, 0.15, 1.58), (0.01, 0.19, 1.67)], [(0.06, 0.06), (0.055, 0.055), (0.05, 0.05)], "skin", chain_w([(0, 0.1, 1.5), (0, 0.15, 1.58), (0.01, 0.19, 1.67)], ["neck", "head"], 0.03), 8, False, False, lump=0.08, seed=2)
# occhi: destro grande, sinistro piccolo e basso, incavi scuri
FE = {0: (1.0, 0.55, 0.0), 1: (0.6, 1.0, 0.0), 2: (0.55, 0.55, -0.01), 3: (0.8, 0.8, 0.012), 4: (1.25, 0.7, 0.0)}[P["face"]]      # scala occhio destro, sinistro, quota
blob((0.055, 0.316, 1.795 + FE[2]), (0.024 * FE[0], 0.016, 0.024 * FE[0]), "eye", wf_head, 8, 5)
blob((-0.045, 0.322, 1.765 + FE[2]), (0.024 * FE[1], 0.01, 0.024 * FE[1]), "eye", wf_head, 6, 4)
blob((0.055, 0.30, 1.795 + FE[2]), (0.034 * FE[0] ** 0.6, 0.02, 0.034 * FE[0] ** 0.6), "plastic", wf_head, 8, 5)
blob((-0.045, 0.31, 1.765 + FE[2]), (0.034 * FE[1] ** 0.6, 0.012, 0.034 * FE[1] ** 0.6), "plastic", wf_head, 6, 4)
if P["face"] == 1:
    blob((-0.07, 0.30, 1.74), (0.055, 0.05, 0.05), "skin", wf_head, 8, 5, 0.1, 22)      # zigomo sinistro gonfio
elif P["face"] == 2:
    blob((0.0, 0.30, 1.855), (0.09, 0.05, 0.04), "skin", wf_head, 8, 5, 0.35, 23)       # fronte sporgente
    box((0.0, 0.322, 1.70), (0.115, 0.032, 0.036), "plastic", wf_head)                   # bocca larga
elif P["face"] == 3:
    blob((0.0, 0.33, 1.76), (0.03, 0.03, 0.035), "skin", wf_head, 6, 4, 0.2, 24)        # naso gonfio
elif P["face"] == 4:
    blob((0.09, 0.26, 1.76), (0.05, 0.06, 0.06), "skin", wf_head, 8, 5, 0.3, 25)
    blob((-0.09, 0.24, 1.82), (0.04, 0.05, 0.04), "skin", wf_head, 8, 5, 0.3, 26)
# pustole e gonfiori dell'infezione su viso, collo e avambraccio destro
for (px, py, pz, pr) in ((0.075, 0.28, 1.73, 0.018), (-0.07, 0.27, 1.79, 0.014), (0.09, 0.2, 1.70, 0.02), (-0.085, 0.2, 1.73, 0.016), (0.03, 0.30, 1.835, 0.015)):
    blob((px, py, pz), (pr, pr, pr), "skin", wf_head, 7, 5, 0.3, int(px * 100))
for (px, py, pz, pr) in ((0.03, 0.15, 1.58, 0.022), (-0.035, 0.12, 1.55, 0.017)):
    blob((px, py, pz), (pr, pr, pr), "skin", chain_w([(0, 0.1, 1.5), (0, 0.15, 1.58), (0.01, 0.19, 1.67)], ["neck", "head"], 0.03), 7, 5, 0.3, 3)
# naso schiacciato e bocca (cavita' scura, denti, mascella inferiore sul bone jaw)
blob((0.01, 0.325, 1.735), (0.022, 0.02, 0.025), "skin", wf_head, 6, 4)
box((0.0, 0.318, 1.70), (0.09, 0.03, 0.03), "plastic", wf_head)
for i in range(5):
    box((-0.032 + i * 0.016, 0.332, 1.688), (0.008, 0.008, 0.02), "silk", wf_head)
wf_jaw = rigid("jaw")
sweep([(-0.045, 0.225, 1.70), (-0.05, 0.28, 1.675), (0.0, 0.335, 1.665), (0.05, 0.28, 1.675), (0.045, 0.225, 1.70)],
      [(0.012, 0.012), (0.018, 0.016), (0.02, 0.018), (0.018, 0.016), (0.012, 0.012)], "skin", wf_jaw, 6, True, True)
for i in range(4):
    box((-0.026 + i * 0.017, 0.318, 1.685), (0.007, 0.007, 0.018), "silk", wf_jaw)
if P["cap"]:
    # cappellino con lampada LED, tesa, fascia
    blob((0.015, 0.20, 1.835), (0.10, 0.115, 0.07), "gear", wf_head, 10, 5, 0.04, 3, (0, 0.12, 0))
    box((0.015, 0.31, 1.815), (0.15, 0.08, 0.012), "gear", wf_head, rot=(0.25, 0, 0))
    box((0.015, 0.305, 1.857), (0.05, 0.025, 0.025), "plastic", wf_head)
    box((0.015, 0.321, 1.857), (0.036, 0.008, 0.016), "led", wf_head)
if P["headset"]:
    # cuffia con microfono
    for sx in (1, -1):
        sweep([(sx * 0.095, 0.21, 1.77), (sx * 0.12, 0.21, 1.77), (sx * 0.135, 0.21, 1.77)], [(0.045, 0.04), (0.052, 0.046), (0.05, 0.044)], "plastic", wf_head, 8, True, True, up=(0, 0, 1))
    sweep([(-0.12, 0.2, 1.80), (-0.10, 0.2, 1.90), (0.03, 0.19, 1.93), (0.13, 0.2, 1.86), (0.135, 0.2, 1.80)], [(0.007, 0.007)] * 5, "plastic", wf_head, 4, True, True, up=(0, 1, 0))
    strand((-0.125, 0.22, 1.76), (-0.06, 0.32, 1.70), 0.004, "plastic", wf_head, V((0, 0.02, -0.03)), 4, 3)
    blob((-0.055, 0.325, 1.70), (0.011, 0.011, 0.011), "plastic", wf_head, 5, 3)

# braccia
for sx, nm in ((1, "R"), (-1, "L")):
    jn = {b[0]: b for b in BONES}
    s0 = V(jn[f"upper_arm.{nm}"][2]); e0 = V(jn[f"forearm.{nm}"][2]); w0 = V(jn[f"hand.{nm}"][2]); h1 = V(jn[f"hand.{nm}"][3])
    big = (nm == "R")
    wa = chain_w([s0, e0, w0], [f"upper_arm.{nm}", f"forearm.{nm}"], 0.07)
    # manica della giacca (spalla -> gomito -> polso)
    mid1 = s0.lerp(e0, 0.5)
    mid2 = e0.lerp(w0, 0.5)
    k = 1.25 if big else 0.95
    sweep([s0 + V((sx * -0.03, 0, 0.04)), mid1, e0, mid2, w0 - (w0 - e0).normalized() * 0.04],
          [(0.08 * k, 0.08 * k), (0.07 * k, 0.07 * k), (0.062 * k, 0.062 * k), (0.058 * k, 0.058 * k), (0.062 * k, 0.062 * k)], "jacket", wa, 10, True, True, lump=0.05, seed=7 + sx)
    # fascia arancio sulla manica, polsino
    sweep([s0.lerp(e0, 0.18), s0.lerp(e0, 0.30)], [(0.083 * k, 0.083 * k), (0.082 * k, 0.082 * k)], "panel", wa, 10, True, True)
    # avambraccio nudo e sproporzionato oltre il polsino della manica corta (braccio destro: pelle scurita)
    # mano: palmo + dita lunghe
    hd = (h1 - w0)
    hl = hd.length
    hu = hd.normalized()
    wr = rigid(f"hand.{nm}")
    hs = 1.5 if big else 1.0
    sweep([w0 - hu * 0.03, w0 + hu * 0.04, w0 + hu * 0.10], [(0.034 * hs, 0.02 * hs), (0.04 * hs, 0.022 * hs), (0.036 * hs, 0.02 * hs)], "skin", wr, 6, True, True, lump=0.08, seed=4)
    side = V((1, 0, 0)).cross(hu).normalized() if abs(hu.x) < 0.9 else V((0, 1, 0))
    side = hu.cross(V((0, 1, 0))).normalized() if abs(hu.y) < 0.9 else V((1, 0, 0))
    base = w0 + hu * 0.10
    for fi in range(4):
        off = side * ((fi - 1.5) * 0.019 * hs)
        ln = (0.085 + 0.012 * (1 if fi in (1, 2) else 0)) * (1.35 if big else 1.0)
        curl = hu * ln * 0.9 + V((0, 0.04 * ln, 0)) * (3.0 if big else 2.0)
        strand(base + off, base + off + curl, 0.0075 * hs, "skin", wr, V((0, 0.01, 0)), 4, 2)
    strand(w0 + hu * 0.05 + side * 0.03 * hs, w0 + hu * 0.12 + side * 0.065 * hs + V((0, 0.03, 0)), 0.009 * hs, "skin", wr, V((0, 0.0, 0)), 4, 2)

wf_chest = rigid("chest")
if P["pack"]:
    # zaino con patta, tasche e spallacci
    wf_chest = rigid("chest")
    box((0.0, -0.13, 1.32), (0.30, 0.15, 0.40), "gear", wf_chest)
    box((0.0, -0.14, 1.45), (0.28, 0.17, 0.10), "gear", wf_chest, rot=(-0.12, 0, 0))
    box((0.0, -0.215, 1.36), (0.20, 0.03, 0.22), "gear", wf_chest)
    for sx in (1, -1):
        box((sx * 0.17, -0.12, 1.20), (0.07, 0.08, 0.17), "gear", wf_chest)
        sweep([(sx * 0.13, -0.05, 1.50), (sx * 0.14, 0.12, 1.50), (sx * 0.12, 0.14, 1.30), (sx * 0.10, 0.10, 1.12)], [(0.025, 0.012)] * 4, "gear", wf_chest, 6, True, True, up=(0, 0, 1))
if P["radio"]:
    # radio sul petto con antenna e fascia
    box((0.10, 0.155, 1.38), (0.085, 0.045, 0.13), "plastic", wf_chest)
    box((0.10, 0.18, 1.41), (0.05, 0.008, 0.04), "led", wf_chest)
    strand((0.13, 0.155, 1.44), (0.15, 0.13, 1.67), 0.006, "plastic", wf_chest, V((0, 0.02, 0)), 4, 3)
# bande riflettenti sul petto e sui polpacci
for zz in (1.18, 1.23):
    box((0.0, 0.133, zz), (0.37, 0.012, 0.025), "plastic", wf_chest)
for sx in (1, -1):
    box((sx * 0.12, 0.085, 0.30), (0.14, 0.012, 0.025), "plastic", rigid("shin.R" if sx > 0 else "shin.L"))

# seta e bozzoli: fili da spalla a braccio, ciuffi dalla testa, grumi sulla schiena, sul fianco e sull'avambraccio sinistro
wf_s = lambda p: {"chest": 1.0}
for (a, b, bow) in (((0.20, 0.10, 1.48), (0.31, 0.10, 1.04), V((0.03, 0.04, 0))), ((-0.19, 0.08, 1.46), (-0.25, 0.12, 1.00), V((-0.03, 0.05, 0))),
                    ((0.05, 0.16, 1.52), (0.12, 0.20, 1.18), V((0.02, 0.04, 0))), ((-0.06, -0.10, 1.55), (-0.02, -0.19, 1.05), V((0, -0.05, 0)))):
    strand(a, b, 0.006, "silk", wf_s, bow, 3, 3)
for i in range(int(7 * P["silk"])):
    ang = rnd.uniform(-1.4, 1.4)
    strand((0.02, 0.19, 1.86), (0.02 + 0.12 * math.sin(ang), 0.19 + 0.10 * math.cos(ang), 1.72 - rnd.random() * 0.12), 0.004, "silk", wf_head, V((0, 0.02, -0.02)), 3, 2)
blob((0.0, -0.17, 1.40), (0.144, 0.054, 0.176), "silk", wf_s, 10, 6, 0.85, 6)                      # bozzolo sulla schiena
blob((-0.12, -0.12, 1.12), (0.065, 0.036, 0.096), "silk", wf_s, 8, 5, 0.85, 8)
blob((-0.20, 0.12, 1.10), (0.054, 0.045, 0.096), "silk", chain_w([(-0.27, 0.03, 1.17), (-0.20, 0.17, 1.03), (-0.17, 0.27, 0.95)], ["forearm.L", "hand.L"], 0.05), 8, 5, 0.85, 10)
blob((0.32, 0.11, 0.96), (0.043, 0.036, 0.072), "silk", chain_w([(0.20, 0.08, 1.45), (0.30, 0.07, 1.14), (0.34, 0.15, 0.80)], ["upper_arm.R", "forearm.R"], 0.05), 8, 5, 0.85, 14)
blob((0.08, 0.12, 0.95), (0.058, 0.036, 0.056), "silk", rigid("hips"), 8, 5, 0.85, 16)              # grumo sul fianco/ginocchio
blob((0.12, 0.09, 0.50), (0.040, 0.030, 0.064), "silk", chain_w([(0.10, 0.0, 0.95), (0.12, 0.03, 0.52), (0.12, -0.02, 0.1)], ["thigh.R", "shin.R"], 0.05), 7, 4, 0.85, 18)

if P["coat"]:      # camice da laboratorio: falde fino al ginocchio e collo aperto
    sweep([(0, 0.0, 1.02), (0, 0.0, 0.85), (0, 0.0, 0.66), (0, 0.0, 0.52)], [(0.2, 0.13), (0.225, 0.15), (0.24, 0.16), (0.25, 0.165)], "jacket", rigid("hips"), 12, False, False, lump=0.03, seed=9)
    box((0.0, 0.17, 0.78), (0.012, 0.012, 0.5), "plastic", rigid("hips"))
    for sx in (1, -1):
        box((sx * 0.14, 0.152, 0.82), (0.09, 0.012, 0.1), "jacket", rigid("hips"))
if P["badge"]:
    box((0.11, 0.142, 1.40), (0.05, 0.008, 0.07), "panel", wf_chest_early)
    box((0.11, 0.148, 1.41), (0.034, 0.004, 0.03), "silk", wf_chest_early)
# ------------------------------------------------------------------ UV a proiezione a scatola (texture tileable)
UVS = 1.0 / 0.55
for f in bm.faces:
    n = f.normal
    ax = max(range(3), key=lambda i: abs(n[i]))
    for l in f.loops:
        p = l.vert.co
        if ax == 0:
            uv = (p.y, p.z)
        elif ax == 1:
            uv = (p.x, p.z)
        else:
            uv = (p.x, p.y)
        l[uvl].uv = (uv[0] * UVS, uv[1] * UVS)

mesh = bpy.data.meshes.new("Mutante")
bmesh.ops.triangulate(bm, faces=bm.faces[:])
bm.to_mesh(mesh)
bm.free()
for m in MATS:
    mesh.materials.append(m)
obj = bpy.data.objects.new("Mutante", mesh)
bpy.context.scene.collection.objects.link(obj)
for b in BONES:
    obj.vertex_groups.new(name=b[0])
print("TRIANGOLI", len(mesh.polygons))

# ------------------------------------------------------------------ armatura
arm_d = bpy.data.armatures.new("MutanteRig")
arm = bpy.data.objects.new("MutanteRig", arm_d)
bpy.context.scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
for nm, par, h, t in BONES:
    eb = arm_d.edit_bones.new(nm)
    eb.head = V(h)
    eb.tail = V(t)
    if par:
        eb.parent = arm_d.edit_bones[par]
bpy.ops.object.mode_set(mode="OBJECT")
obj.parent = arm
mod = obj.modifiers.new("Armature", "ARMATURE")
mod.object = arm

# ------------------------------------------------------------------ animazioni
def rest3(nm):
    return arm_d.bones[nm].matrix_local.to_3x3()
REST = {b[0]: rest3(b[0]) for b in BONES}
pbs = {b[0]: arm.pose.bones[b[0]] for b in BONES}
for pb in pbs.values():
    pb.rotation_mode = "QUATERNION"

REC = {}
def setrot(nm, rx=0.0, ry=0.0, rz=0.0):
    REC[nm] = (rx, ry, rz)
    Rw = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), "XYZ").to_matrix()
    M = REST[nm]
    pbs[nm].rotation_quaternion = (M.inverted() @ Rw @ M).to_quaternion()

def neutral():
    for nm, pb in pbs.items():
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)

def keyall(f):
    for nm, pb in pbs.items():
        pb.keyframe_insert("rotation_quaternion", frame=f)
        if nm in ("root", "hips"):
            pb.keyframe_insert("location", frame=f)

def hipsloc(x=0.0, y=0.0, z=0.0):
    REC["_h"] = (x, y, z)
    pbs["hips"].location = REST["hips"].inverted() @ V((x, y, z))

def rootloc(x=0.0, y=0.0, z=0.0):
    pbs["root"].location = REST["root"].inverted() @ V((x, y, z))

S = math.sin
C = math.cos
def sm(x):
    return smooth_step(x)
def mix(a, b, t):
    return a + (b - a) * t
def clamp01(x):
    return max(0.0, min(1.0, x))

def pose_idle(f, n):
    p = 2 * math.pi * f / n
    setrot("spine", -10 + 2 * S(p), 0, 3 * S(p))
    setrot("chest", -8, 0, -3 * S(p))
    setrot("neck", -12 + 2 * S(p * 2), 8, 0)
    setrot("head", -4, 6 + 3 * S(p * 3), 4 * S(p * 2))
    setrot("jaw", 6 + 4 * S(p * 2))
    setrot("upper_arm.R", 4 + 3 * S(p), 0, 0); setrot("forearm.R", 10, 0, 0)
    setrot("upper_arm.L", 22 + 2 * S(p), 0, 0); setrot("forearm.L", 70 + 6 * S(p * 2), 0, 0)
    setrot("thigh.R", 3, 0, 0); setrot("shin.R", -4, 0, 0)
    setrot("thigh.L", -2, 0, 0); setrot("shin.L", -3, 0, 0)
    hipsloc(0.01 * S(p), 0, -0.01 * C(p * 2))

def pose_walk(f, n):
    p = 2 * math.pi * f / n
    setrot("hips", 0, 5 * S(p), 6 * S(p))
    setrot("spine", -14 + 2 * C(p * 2), -4 * S(p), -9 * S(p))
    setrot("chest", -10, 0, 6 * S(p))
    setrot("neck", -14, 10 + 4 * S(p), 0)
    setrot("head", -6, 14 + 5 * S(p * 2), 5 * S(p))
    setrot("jaw", 12 + 6 * S(p * 2))
    # gamba destra sana, sinistra rigida che striscia
    setrot("thigh.R", 30 * S(p), 0, 0)
    setrot("shin.R", -(10 + 42 * max(0.0, C(p))), 0, 0)
    setrot("foot.R", 12 * max(0.0, -S(p)) , 0, 0)
    setrot("thigh.L", 20 * S(p + math.pi), 0, 6)
    setrot("shin.L", -(5 + 8 * max(0.0, C(p + math.pi))), 0, 0)
    setrot("foot.L", 25 * max(0.0, S(p)), 0, 0)
    # braccio destro lungo che dondola, sinistro rigido piegato e sussultante
    setrot("upper_arm.R", -24 * S(p) + 8, 6, 0)
    setrot("forearm.R", 14 + 10 * max(0.0, S(p)), 0, 0)
    setrot("upper_arm.L", 36 + 4 * S(p * 2), -8, 0)
    setrot("forearm.L", 85 + 8 * S(p * 3), 0, 0)
    hipsloc(0.05 * S(p), 0, -0.035 * abs(S(p)) - 0.02)

def pose_run(f, n):
    p = 2 * math.pi * f / n
    setrot("hips", 4, 4 * S(p), 10 * S(p))
    setrot("spine", -26, -3 * S(p), -14 * S(p))
    setrot("chest", -12, 0, 10 * S(p))
    setrot("neck", -18, 12, 0)
    setrot("head", -8, 16 + 6 * S(p * 2), 8 * S(p))
    setrot("jaw", 28 + 8 * S(p * 2))
    setrot("thigh.R", 52 * S(p), 0, 0)
    setrot("shin.R", -(18 + 80 * max(0.0, C(p))), 0, 0)
    setrot("foot.R", 14, 0, 0)
    setrot("thigh.L", 44 * S(p + math.pi), 0, 6)
    setrot("shin.L", -(14 + 60 * max(0.0, C(p + math.pi))), 0, 0)
    setrot("foot.L", 14, 0, 0)
    setrot("upper_arm.R", -50 * S(p) + 20, 14, 8)
    setrot("forearm.R", 30 + 24 * max(0.0, S(p)), 0, 0)
    setrot("upper_arm.L", 40 * S(p) + 40, -14, -8)
    setrot("forearm.L", 90 + 20 * S(p * 2), 0, 0)
    hipsloc(0.06 * S(p), 0.0, -0.10 - 0.05 * abs(C(p)))

def pose_attack(f, n):
    t = f / (n - 1)
    # 0-0.35 carica (braccia in alto, mascella spalancata), 0.35-0.55 colpo, poi recupero
    up = sm(t / 0.35) * (1 - sm((t - 0.35) / 0.12))
    hit = sm((t - 0.33) / 0.12) * (1 - sm((t - 0.58) / 0.3))
    setrot("hips", 0, 0, -8 * hit)
    setrot("spine", mix(-10, 14, up) - 40 * hit, 0, 8 * hit)
    setrot("chest", -8 + 6 * up - 14 * hit, 0, 0)
    setrot("neck", -12 + 20 * up - 12 * hit, 8, 0)
    setrot("head", -4 + 14 * up, 6, 0)
    setrot("jaw", 6 + 42 * (up + hit * 0.6))
    setrot("upper_arm.R", mix(4, 165, up) - 110 * hit, 0, 0)
    setrot("forearm.R", 10 + 30 * up + 10 * hit, 0, 0)
    setrot("upper_arm.L", mix(22, 150, up) - 95 * hit, -8, 0)
    setrot("forearm.L", 70 - 20 * up + 10 * hit, 0, 0)
    setrot("thigh.R", -10 * up + 38 * hit, 0, 0)
    setrot("shin.R", -(8 + 30 * hit), 0, 0)
    setrot("thigh.L", 6 - 20 * hit, 0, 0)
    setrot("shin.L", -4, 0, 0)
    hipsloc(0, 0.28 * hit - 0.05 * up, -0.06 * hit)

def pose_emerge(f, n):
    t = f / (n - 1)
    crouch = 1 - sm(t / 0.55)                      # accovacciato dentro il container
    burst = sm((t - 0.35) / 0.2) * (1 - sm((t - 0.7) / 0.3))
    setrot("hips", 0, 0, 0)
    setrot("spine", -18 - 38 * crouch + 8 * burst, 0, 9 * S(t * 40) * crouch)
    setrot("chest", -8 - 14 * crouch, 0, 0)
    setrot("neck", -14 - 10 * crouch + 12 * burst, 10, 0)
    setrot("head", -6, 16 * S(t * 30) * crouch + 8, 6 * S(t * 25))
    setrot("jaw", 8 + 38 * burst + 6 * S(t * 50) * crouch)
    setrot("upper_arm.R", 6 + 40 * crouch + 80 * burst, 4, 0)
    setrot("forearm.R", 14 + 70 * crouch, 0, 0)
    setrot("upper_arm.L", 34 + 20 * crouch + 60 * burst, -8, 0)
    setrot("forearm.L", 85 + 20 * crouch, 0, 0)
    setrot("thigh.R", 58 * crouch + 18 * S(t * 18) * (1 - crouch), 0, 0)
    setrot("shin.R", -(70 * crouch + 18 * max(0.0, C(t * 18)) * (1 - crouch)), 0, 0)
    setrot("thigh.L", 50 * crouch + 12 * S(t * 18 + 3) * (1 - crouch), 0, 6)
    setrot("shin.L", -(60 * crouch), 0, 0)
    hipsloc(0.02 * S(t * 60) * crouch, 0.0, -0.36 * crouch - 0.04)

def pose_death(f, n):
    t = f / (n - 1)
    stag = sm(t / 0.25) * (1 - sm((t - 0.3) / 0.15))     # barcolla
    fall = sm((t - 0.28) / 0.55)                          # cade all'indietro
    rootrot = 88.0 * fall
    setrot("root", rootrot, 0, 0)
    setrot("hips", 0, 6 * stag, 10 * stag)
    setrot("spine", -10 - 12 * stag + 24 * fall, 0, -8 * stag)
    setrot("chest", -8, 0, 0)
    setrot("neck", -12 + 20 * fall, 12 * fall, 0)
    setrot("head", -4, 6 + 20 * fall, 10 * fall)
    setrot("jaw", 6 + 34 * fall)
    setrot("upper_arm.R", 4 + 100 * stag + 40 * fall, 20 * fall, 0)
    setrot("forearm.R", 10 + 20 * fall, 0, 0)
    setrot("upper_arm.L", 22 + 80 * stag - 20 * fall, -30 * fall, 0)
    setrot("forearm.L", 70 - 50 * fall, 0, 0)
    setrot("thigh.R", 3 + 40 * stag - 30 * fall, 8 * fall, 0)
    setrot("shin.R", -(4 + 50 * stag + 20 * fall), 0, 0)
    setrot("thigh.L", -2 + 20 * stag - 10 * fall, -14 * fall, 0)
    setrot("shin.L", -(3 + 40 * stag * (1 - fall) + 12 * fall), 0, 0)
    hipsloc(0, 0, -0.30 * sm((t - 0.15) / 0.3) * (1 - fall))
    rootloc(0, 0, 0.17 * fall)

def pose_death_dd(f, n):
    t = f / (n - 1)
    thrown = sm(t / 0.28)                                  # scagliato all'indietro dal colpo
    settle = sm((t - 0.28) / 0.5)
    setrot("root", 70.0 * thrown + 20.0 * settle, 0, 0)
    setrot("hips", 0, 0, 0)
    setrot("spine", -4 + 40 * thrown - 14 * settle, 0, 0)
    setrot("chest", 14 * thrown, 0, 0)
    setrot("neck", 30 * thrown, 0, 0)
    setrot("head", 20 * thrown, 30 * thrown, 0)
    setrot("jaw", 50 * thrown)
    setrot("upper_arm.R", 4 - 30 * thrown + 90 * settle, 70 * settle, 0)
    setrot("forearm.R", 10 + 30 * thrown, 0, 0)
    setrot("upper_arm.L", 22 - 60 * thrown + 100 * settle, -70 * settle, 0)
    setrot("forearm.L", 70 - 40 * settle, 0, 0)
    setrot("thigh.R", 10 + 30 * thrown, 20 * settle, 0)
    setrot("shin.R", -(20 * thrown), 0, 0)
    setrot("thigh.L", -10 + 40 * thrown, -24 * settle, 0)
    setrot("shin.L", -(30 * thrown), 0, 0)
    rootloc(0, -0.85 * sm(t / 0.4), 0.17 * settle + 0.5 * S(math.pi * clamp01(t / 0.3)) * (1 - settle))

def pose_sit(f, n):      # seduto di spalle sulla sedia: schiena curva, braccia in grembo, respiro lieve
    p = 2 * math.pi * f / n
    setrot("hips", 0, 0, 0)
    setrot("spine", -20 + 1.5 * S(p), 0, 2 * S(p * 0.5))
    setrot("chest", -12 + 2 * S(p), 0, 0)
    setrot("neck", -18, 4, 0)
    setrot("head", -8 + 1 * S(p), 5 + 3 * S(p * 0.5), 6)
    setrot("jaw", 5)
    setrot("upper_arm.R", 28, 0, 0); setrot("forearm.R", 78, 0, 0)
    setrot("upper_arm.L", 30, 0, 0); setrot("forearm.L", 86, 0, 0)
    setrot("thigh.R", 88, 0, -3); setrot("shin.R", -88, 0, 0); setrot("foot.R", 4, 0, 0)
    setrot("thigh.L", 88, 0, 3); setrot("shin.L", -90, 0, 0); setrot("foot.L", 4, 0, 0)
    hipsloc(0, -0.10, -0.43 + 0.006 * S(p))

def capture(fn, f, n):
    REC.clear()
    fn(f, n)
    return dict(REC)

def pose_stand(f, n):      # dal seduto in piedi: si spinge in avanti, poi si raddrizza
    t = f / (n - 1)
    a = capture(pose_sit, 0, 48)
    b = capture(pose_idle, 0, 48)
    k = sm(clamp01((t - 0.15) / 0.75))
    lean = S(math.pi * clamp01(t / 0.7)) * 22
    for nm in a:
        if nm == "_h":
            continue
        va, vb = a[nm], b.get(nm, (0, 0, 0))
        r = [mix(va[i], vb[i], k) for i in range(3)]
        if nm == "spine":
            r[0] -= lean
        if nm == "head":
            r[0] += lean * 0.5
        setrot(nm, r[0], r[1], r[2])
    ha, hb = a["_h"], b["_h"]
    hipsloc(mix(ha[0], hb[0], k), mix(ha[1], hb[1], k) - 0.05 * S(math.pi * k), mix(ha[2], hb[2], k))

# Cammino, corsa, carica, guardia, colpi e morti (cinematica inversa) in mutant_anim.py; restano di qui sit, stand ed emerge
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "mutant_anim.py")).read(), "mutant_anim.py", "exec"))

if ANIM_ONLY:      # solo scheletro e clip (mutant_anim.glb, condivise da tutte le varianti): la mesh diventa un triangolino sull'osso radice
    me = bpy.data.meshes.new("Perno")
    me.from_pydata([(0, 0, 0), (0.001, 0, 0), (0, 0.001, 0)], [], [(0, 1, 2)])
    obj.data = me
    obj.vertex_groups.clear()
    obj.vertex_groups.new(name="root").add([0, 1, 2], 1.0, "REPLACE")

bpy.ops.object.select_all(action="DESELECT")
obj.select_set(True)
arm.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=False, export_animations=True,
                          export_animation_mode="NLA_TRACKS", export_skins=True, export_image_format="AUTO", export_yup=True)
print("EXPORT", OUT)
