# Decal di sangue per i cadaveri: pozza fresca (corpo di 7 giorni), pozza rappresa e screpolata (base del 1992), schizzi e scia di trascinamento.
# Uso: blender -b --python blood_decals.py -- <cartella_uscita>   -> blood_wet.png, blood_dry.png, blood_dry_n.png, blood_splat.png, blood_drag.png (RGBA 256x256, nostre)
import bpy, math, os, sys
import numpy as np
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUTD = args[0] if args else os.path.join(os.environ.get("DAX_TMP", "tmp"), "tmp_ab/bl")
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
    base = col((0.82, 0.8, 0.72), (n, n)) * (0.7 + 0.35 * fib[..., None]) * (0.75 + 0.3 * f[..., None])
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

N = 256
def save(name, rgba):
    im = bpy.data.images.new(name, N, N, alpha=True)
    im.colorspace_settings.name = "sRGB" if not name.endswith("_n") else "Non-Color"
    im.pixels.foreach_set(np.clip(rgba, 0, 1).astype(np.float32).ravel())
    im.filepath_raw = os.path.join(OUTD, name + ".png")
    im.file_format = "PNG"
    im.save()
    print("DECAL", name)

yy, xx = np.mgrid[0:N, 0:N]
cx, cy = N / 2.0, N / 2.0

def blob_mask(seed, r0, wob, lobes=1.0):
    ang = np.arctan2(yy - cy, xx - cx)
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    f1 = fbm(N, seed, 5, 3)
    f2 = fbm(N, seed + 7, 14, 2)
    edge = r0 * (1.0 + wob * (np.sin(ang * 3 + seed) * 0.35 * lobes + (f1 - 0.5) * 1.6 + (f2 - 0.5) * 0.5))
    return np.clip((edge - d) / 5.0, 0, 1), d, edge

# --- pozza fresca: massa scura lucida, bordo piu' chiaro e traslucido, gocce staccate
m, d, edge = blob_mask(5, 78, 0.55)
f = fbm(N, 21, 8, 3)
depth = np.clip(1.0 - d / np.maximum(edge, 1), 0, 1)
c = np.zeros((N, N, 3))
c[...] = np.array((0.30, 0.025, 0.02)) * (1 - depth[..., None]) + np.array((0.09, 0.004, 0.004)) * depth[..., None]
c = c * (0.85 + 0.3 * f[..., None])
a = m * (0.55 + 0.4 * depth)
rg = np.random.RandomState(3)
for i in range(14):
    ang = rg.uniform(0, 2 * math.pi); rr = rg.uniform(90, 122); px = cx + rr * math.cos(ang); py = cy + rr * math.sin(ang); pr = rg.uniform(1.5, 5)
    dd = np.sqrt((xx - px) ** 2 + (yy - py) ** 2)
    g = np.clip((pr - dd) / 1.5, 0, 1)
    a = np.maximum(a, g * 0.9); c = c * (1 - g[..., None]) + np.array((0.12, 0.01, 0.01)) * g[..., None]
save("blood_wet", np.dstack([c, a]))

# --- pozza rappresa: crosta bruno-nera screpolata, bordo sollevato, polvere
m, d, edge = blob_mask(9, 80, 0.6)
f = fbm(N, 31, 6, 4)
crack = np.clip(1.0 - np.abs(fbm(N, 41, 9, 3) - 0.5) * 22.0, 0, 1) ** 1.4
crack2 = np.clip(1.0 - np.abs(fbm(N, 47, 22, 2) - 0.5) * 34.0, 0, 1)
depth = np.clip(1.0 - d / np.maximum(edge, 1), 0, 1)
base = np.array((0.16, 0.045, 0.03)) * (0.55 + 0.9 * f[..., None])
base = base * (1 - 0.7 * crack[..., None]) * (1 - 0.35 * crack2[..., None])
rim = np.clip((0.22 - depth) * 5.0, 0, 1)[..., None]
base = base * (1 - rim * 0.4) + np.array((0.32, 0.18, 0.1)) * rim * 0.4
dust = np.clip((fbm(N, 51, 6, 3) - 0.45) * 2.2, 0, 1)[..., None] * 0.45
base = base * (1 - dust) + np.array((0.42, 0.38, 0.33)) * dust
a = m * (0.88 - 0.2 * crack)
save("blood_dry", np.dstack([base, a]))
h = 0.55 + 0.25 * f - 0.5 * crack - 0.2 * crack2 + 0.3 * rim[..., 0]
save("blood_dry_n", np.dstack([normal_from_height(h, 3.0)[..., :3], np.ones((N, N))]))

# --- schizzi: gocce radiali di dimensioni diverse con code allungate
c = np.zeros((N, N, 3)); a = np.zeros((N, N))
rg = np.random.RandomState(11)
for i in range(70):
    ang = rg.uniform(-0.9, 0.9) + math.pi / 2 * (i % 2) * 0
    rr = abs(rg.normal(0, 70)) + 10
    px = cx + rr * math.cos(ang + rg.uniform(0, 0.2)); py = cy + rr * math.sin(ang) * 1.0 + rg.normal(0, 14)
    pr = max(1.2, 7.5 * math.exp(-rr / 55.0) * rg.uniform(0.4, 1.2))
    dx = xx - px; dy = yy - py
    ln = pr * rg.uniform(1.0, 3.0) * (1 if rr > 25 else 1)
    dd = np.sqrt((dx / ln) ** 2 + (dy / pr) ** 2) * pr
    g = np.clip((pr - dd) / 1.2, 0, 1)
    a = np.maximum(a, g); col_ = np.array((0.16, 0.012, 0.01)) * (0.7 + 0.6 * rg.rand())
    c = c * (1 - g[..., None]) + col_ * g[..., None]
save("blood_splat", np.dstack([c, a * 0.92]))

# --- scia di trascinamento: striscia larga, ondulata, che si assottiglia con righe di dita
t = (xx / N)
cy_ = cy + 18 * np.sin(t * 6.0) + 10 * (fbm(N, 61, 3, 2) - 0.5)
wd = 34 * (1.0 - 0.75 * t) + 4
dist = np.abs(yy - cy_)
m = np.clip((wd - dist) / 4.0, 0, 1) * np.clip(t * 12, 0, 1)
streak = 0.7 + 0.3 * np.sin(yy * 1.7 + fbm(N, 63, 8, 2) * 9)
c = np.array((0.14, 0.012, 0.01)) * streak[..., None] * (0.8 + 0.4 * fbm(N, 65, 6, 2)[..., None])
save("blood_drag", np.dstack([c, m * 0.85 * (0.55 + 0.45 * streak)]))
print("FINE DECAL")

# --impronte: suole di scarpa insanguinate che si allontanano dalla pozza, sempre piu' sbiadite
def _sole(px, py):
    g = np.zeros((N, N))
    for dx, rx, ry in ((10.0, 17.0, 10.0), (-18.0, 10.0, 8.0)):      # pianta e tacco
        dd = np.sqrt(((xx - px - dx) / rx) ** 2 + ((yy - py) / ry) ** 2)
        g = np.maximum(g, np.clip((1.0 - dd) * 5.0, 0, 1))
    return g * (1.0 - 0.45 * ((np.sin((xx - px) * 1.1) > 0.5) & (np.abs(yy - py) < 7)))      # rilievo della suola
a = np.zeros((N, N))
for i in range(4):
    a = np.maximum(a, _sole(34 + i * 62, cy + (20 if i % 2 else -20)) * (0.95 - 0.2 * i))
a *= 0.65 + 0.35 * fbm(N, 81, 14, 3)
c = np.array((0.13, 0.012, 0.01)) * (0.8 + 0.4 * fbm(N, 83, 8, 2)[..., None])
save("blood_prints", np.dstack([c, a]))
print("FINE IMPRONTE")
