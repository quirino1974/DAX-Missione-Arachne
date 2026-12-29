"""Cartello invecchiato sopra il quadro delle luci di emergenza della grotta (ordine del titolare, 28/12).
Lamiera smaltata con bordo piegato, ammaccature, un angolo storto, rivetti e due staffe; texture nostre (albedo, ORM, normale) composte qui con numpy:
scritte rese da Blender con i font gia' nel gioco, poi smalto sbiadito e scheggiato, ruggine che cola dai rivetti e dalle scheggiature, graffi e sporco.
Fronte verso -Y Blender (= +Z Godot), origine al centro della lamiera. Atlante unico 1024x672: fronte in alto (1024x592), ferro arrugginito in basso.
Uso:  blender -b --python tools/blender/cave_sign.py
Uscita: assets/models/props/cave_sign.glb
"""
import bpy, bmesh, math, os, random, tempfile
import numpy as np
from mathutils import Vector

_DIR = os.path.dirname(os.path.abspath(__file__))
# utilita' dei cartelli della galleria (Face, Geo, emat, font), senza eseguirne il main
exec(open(os.path.join(_DIR, "gallery_signs.py")).read().replace("\nmain()\n", "\n"))

W, H = 1.90, 1.10
T, LIP = 0.004, 0.022
AW, AH, FH = 1024, 672, 592                 # atlante finale; FH = altezza della zona del fronte
SW, SH, SF = AW * 2, AH * 2, FH * 2         # composizione a risoluzione doppia
PX = SW / W                                 # pixel per metro in composizione
OUT_GLB = os.path.join(ROOT, "assets", "models", "props", "cave_sign.glb")
RNG = np.random.default_rng(1974)
random.seed(1974)

# rivetti (metri dall'angolo in basso a sinistra)
RIVETS = [(x, y) for y in (0.033, H - 0.033) for x in (0.035, 0.405, 0.95, 1.495, W - 0.035)] + [(x, H / 2) for x in (0.035, W - 0.035)]

# ====================================================================== grafica
def text_x(f, s, x, y, size, col, maxw):
    """testo centrato, stretto solo in orizzontale fino a maxw (lettere alte = leggibili da lontano)"""
    o = f.text(s, x, y, size, col, "bold", None)
    w = o.dimensions.x
    if w > maxw:
        o.scale = (maxw / w, 1.0, 1.0)
    return o

def render_art_cave(path):
    clean_scene()
    _emat.clear()
    load_fonts()
    art_collection()
    f = Face.__new__(Face)
    f.sid, f.w, f.h, f.ox, f.oy, f.z = "cave", W, H, 0.0, 0.0, 0.0
    f.rect(0, 0, W, H, hexc("e3ab16"))
    f.rrect(0.062, 0.062, W - 0.124, H - 0.124, 0.035, "black")
    f.rrect(0.080, 0.080, W - 0.160, H - 0.160, 0.022, hexc("e8b41c"))
    f.rect(0.080, 0.085, W - 0.160, 0.600, hexc("7e1610"))
    f.rect(0.080, 0.697, W - 0.160, 0.018, "black")
    text_x(f, "EMERGENCY LIGHTS", W / 2, 0.862, 0.335, "black", 1.69)
    text_x(f, "АВАРИЙНОЕ", W / 2, 0.522, 0.300, hexc("f2ead2"), 1.62)
    text_x(f, "ОСВЕЩЕНИЕ", W / 2, 0.245, 0.300, hexc("f2ead2"), 1.62)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 16
    sc.cycles.use_denoising = False
    sc.cycles.filter_width = 1.2
    sc.render.resolution_x, sc.render.resolution_y = SW, SF
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    cam.ortho_scale = W
    co = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(co)
    co.location = (W / 2, H / 2, 5.0)
    sc.camera = co
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(path)
    a = np.empty(SW * SF * 4, np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(SF, SW, 4)[::-1, :, :3].copy()          # = alto

# ====================================================================== usura (tutto in sRGB, = alto)
def noise(h, w, cell, ch=1.0):
    """rumore a valori interpolati; cell = lato in pixel, ch = allungamento verticale"""
    gh, gw = int(h / (cell * ch)) + 3, int(w / cell) + 3
    g = RNG.random((gh, gw)).astype(np.float32)
    y = np.arange(h, dtype=np.float32) / (cell * ch)
    x = np.arange(w, dtype=np.float32) / cell
    yi, xi = y.astype(int), x.astype(int)
    fy, fx = y - yi, x - xi
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a = g[yi][:, xi] * (1 - fx) + g[yi][:, xi + 1] * fx
    b = g[yi + 1][:, xi] * (1 - fx) + g[yi + 1][:, xi + 1] * fx
    return a * (1 - fy[:, None]) + b * fy[:, None]

def fbm(h, w, cell, oct=5, ch=1.0):
    s, k, tot = 0.0, 1.0, 0.0
    for i in range(oct):
        s = s + k * noise(h, w, max(1.5, cell / 2 ** i), ch)
        tot += k
        k *= 0.55
    return s / tot

def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def mix(a, b, t):
    return a + (np.asarray(b, np.float32) - a) * t[..., None]

def rgb(h):
    return np.array(hexc(h), np.float32)

def rust_colour(h, w):
    c = np.ones((h, w, 3), np.float32) * rgb("6b3214")
    c = mix(c, rgb("3a1a0c"), sstep(0.42, 0.62, fbm(h, w, 40)))
    c = mix(c, rgb("a4521a"), sstep(0.55, 0.72, fbm(h, w, 22)))
    c = mix(c, rgb("241008"), sstep(0.62, 0.74, fbm(h, w, 7, 3)))
    return c

def compose(art):
    h, w = SF, SW
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    big, mid, fine = fbm(h, w, 420), fbm(h, w, 90), fbm(h, w, 9, 3)
    rust = rust_colour(h, w)
    # smalto: sbiadito a chiazze, ingiallito, grana
    lum = art @ np.array((0.3, 0.59, 0.11), np.float32)
    col = mix(art, (0.55, 0.50, 0.40), sstep(0.45, 0.72, big) * 0.30 * sstep(0.05, 0.2, lum))
    col = col * (0.90 + 0.18 * mid + 0.06 * (fine - 0.5))[..., None]
    letters = sstep(0.55, 0.75, lum) * (art[..., 2] > 0.5) + (lum < 0.12)          # zone delle scritte: meno scrostature
    letters = np.clip(letters, 0, 1)
    # distanza dal bordo e dai rivetti (metri)
    edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)) / PX
    rdist = np.full((h, w), 9.0, np.float32)
    for (rx, ry) in RIVETS:
        rdist = np.minimum(rdist, np.hypot(xx / PX - rx, (h - yy) / PX - ry))
    # scheggiature: ai bordi, agli angoli, attorno ai rivetti, e qualche colpo in mezzo
    warp = fbm(h, w, 46, 5) + 0.35 * (fbm(h, w, 12, 3) - 0.5)
    drive = warp + 0.36 * np.exp(-edge / 0.034) + 0.20 * np.exp(-np.maximum(rdist - 0.016, 0) / 0.016)
    for _ in range(16):
        cx, cy, r = RNG.uniform(0.1, w - 0.1), RNG.uniform(0.05 * h, 0.95 * h), RNG.uniform(0.010, 0.038) * PX
        d = np.hypot((xx - cx) / RNG.uniform(0.8, 1.6), yy - cy)
        drive = drive + 0.33 * np.exp(-(d / r) ** 2)
    for (cx, cy, r) in ((0.0, 0.0, 0.17), (W, H, 0.12), (W, 0.05, 0.09)):            # angoli consumati
        drive = drive + 0.34 * np.exp(-(np.hypot(xx / PX - cx, (h - yy) / PX - cy) / r) ** 2)
    drive = drive - 0.11 * letters * sstep(0.03, 0.09, edge)
    chip = sstep(0.775, 0.790, drive)
    halo = sstep(0.715, 0.780, drive) * (1 - chip)                                   # alone di ruggine sotto lo smalto
    primer = sstep(0.750, 0.775, drive) * (1 - chip)                                 # fondo nero scoperto attorno alla scheggia
    col = mix(col, rgb("8a4a18"), halo * 0.55)
    col = mix(col, rgb("17120e"), primer * 0.9)
    # colature di ruggine
    drip = np.zeros((h, w), np.float32)
    def add_drip(x0, y0, length, width, a):
        n = int(length * PX)
        y1 = int(y0)
        if n < 8 or y1 >= h - 2:
            return
        n = min(n, h - 1 - y1)
        t = np.arange(n, dtype=np.float32) / n
        wob = np.cumsum(RNG.normal(0, 0.22, n)).astype(np.float32)
        wd = width * PX * (1.0 - 0.6 * t)
        x_lo, x_hi = max(0, int(x0 - 40)), min(w, int(x0 + 40))
        xs = np.arange(x_lo, x_hi, dtype=np.float32)[None, :]
        prof = np.exp(-((xs - (x0 + wob)[:, None]) / np.maximum(wd, 1.0)[:, None]) ** 2)
        al = (a * (1 - t) ** 0.7)[:, None] * prof
        al[-6:] *= 1.0
        drip[y1:y1 + n, x_lo:x_hi] = 1 - (1 - drip[y1:y1 + n, x_lo:x_hi]) * (1 - al)
    for (rx, ry) in RIVETS:
        x0, y0 = rx * PX, h - ry * PX
        top = ry > H * 0.8
        add_drip(x0, y0, RNG.uniform(0.26, 0.62) if top else RNG.uniform(0.04, 0.2), 0.013, 0.92)
        for _ in range(3):
            add_drip(x0 + RNG.uniform(-12, 12), y0, RNG.uniform(0.04, 0.22), 0.004, 0.75)
    cand = np.argwhere(chip[::6, ::6] > 0.9) * 6
    for i in RNG.choice(len(cand), size=min(70, len(cand)), replace=False):
        add_drip(float(cand[i][1]), float(cand[i][0]), RNG.uniform(0.03, 0.17), RNG.uniform(0.0025, 0.007), 0.65)
    for _ in range(16):                                                             # dal bordo superiore
        add_drip(RNG.uniform(0, w), 0.0, RNG.uniform(0.06, 0.30), RNG.uniform(0.004, 0.016), 0.7)
    for y in (0.092, 0.708):                                                        # dal filo delle cornici interne
        for _ in range(14):
            add_drip(RNG.uniform(0.08, 0.92) * w, h - y * PX, RNG.uniform(0.05, 0.22), RNG.uniform(0.003, 0.009), 0.8)
    for _ in range(9):                                                              # colate lunghe dal bordo superiore
        add_drip(RNG.uniform(0.04, 0.96) * w, 0.03 * PX, RNG.uniform(0.3, 0.75), RNG.uniform(0.005, 0.010), 0.85)
    drip = drip * (0.55 + 0.9 * fbm(h, w, 14, 4, 6.0))
    drip = np.clip(drip * (1 - 0.30 * letters), 0, 0.92)
    col = mix(col, rgb("7a3410"), drip)
    col = mix(col, rgb("3c1806"), sstep(0.55, 0.9, drip) * 0.6)
    # ruggine nelle scheggiature e sul filo del bordo
    rim = sstep(0.5, 0.62, fbm(h, w, 26, 4) + 0.55 * np.exp(-edge / 0.009) - 0.25)
    bare = np.clip(np.maximum(chip, rim), 0, 1)
    col = mix(col, rust, bare)
    ring = np.exp(-((rdist - 0.019) / 0.006) ** 2) * (0.5 + fine)
    col = mix(col, rgb("4a200c"), np.clip(ring, 0, 0.9))
    head = sstep(0.0165, 0.0145, rdist)                                              # testa del rivetto: ferro arrugginito
    hl = np.zeros((h, w), np.float32)                                                 # riflesso consumato in alto a sinistra
    for (rx, ry) in RIVETS:
        hl = np.maximum(hl, np.exp(-((np.hypot(xx / PX - rx + 0.005, (h - yy) / PX - ry - 0.005)) / 0.007) ** 2))
    col = mix(col, rust * 0.55 + rgb("4a4640") * 0.6, head)
    col = mix(col, rgb("a89a84"), hl * head * 0.75)
    # graffi
    scr = np.zeros((h, w), np.float32)
    def scratch(x0, y0, ang, ln, a, th):
        n = int(ln)
        t = np.arange(n, dtype=np.float32)
        curve = RNG.uniform(-0.0006, 0.0006)
        xs = x0 + t * math.cos(ang) - curve * t * t * math.sin(ang)
        ys = y0 + t * math.sin(ang) + curve * t * t * math.cos(ang)
        al = a * np.sin(np.linspace(0.15, 3.0, n)).astype(np.float32)
        for dx, dy in ((0, 0), (0, 1), (1, 0))[:th]:
            xi, yi = xs.astype(int) + dx, ys.astype(int) + dy
            m = (xi >= 0) & (xi < w) & (yi >= 0) & (yi < h)
            np.maximum.at(scr, (yi[m], xi[m]), al[m])
    for _ in range(130):
        scratch(RNG.uniform(0, w), RNG.uniform(0, h), RNG.uniform(-0.6, 0.6), RNG.uniform(20, 180), RNG.uniform(0.25, 0.7), 1)
    for _ in range(7):
        x0, y0, ang = RNG.uniform(0, w), RNG.uniform(0, h), RNG.uniform(-0.9, -0.3)
        for k in range(3):
            scratch(x0 + 9 * k, y0 + 5 * k, ang, RNG.uniform(120, 340), 0.8, 3)
    col = mix(col, rgb("b9ab8c"), scr * (1 - bare) * 0.8)
    # sporco: in basso, lungo il bordo, schizzi
    grime = 0.5 * sstep(0.55, 1.0, yy / h) * sstep(0.35, 0.65, mid) + 0.35 * np.exp(-edge / 0.06) * mid + 0.28 * sstep(0.56, 0.76, fbm(h, w, 160))
    col = mix(col, (0.10, 0.08, 0.05), np.clip(grime * (1 - 0.35 * letters), 0, 0.75))
    speck = sstep(0.79, 0.86, fbm(h, w, 5, 2)) * sstep(0.45, 0.7, mid)
    col = mix(col, (0.09, 0.06, 0.03), speck * 0.7)
    col = np.clip(col, 0, 1)
    # altezza -> normale; rugosita' e metallo
    rusty = np.clip(bare + drip * 0.4 + ring, 0, 1)
    height = 1.6 * (1 - bare) + 1.1 * (fine - 0.5) * bare + 0.6 * (fbm(h, w, 5, 2) - 0.5) * bare - 0.5 * scr + 0.5 * fbm(h, w, 60, 3)
    rough = np.clip(0.48 + 0.14 * mid + 0.42 * rusty + 0.25 * grime, 0, 0.95)
    metal = np.clip(0.30 * bare * sstep(0.5, 0.7, mid) + 0.22 * scr, 0, 0.35)
    return col, height, rough, metal

def iron():
    h, w = SH - SF, SW
    col = rust_colour(h, w)
    col = mix(col, rgb("3b3a37"), sstep(0.5, 0.64, fbm(h, w, 120)) * 0.8)
    height = 1.5 * fbm(h, w, 8, 3)
    rough = 0.72 + 0.2 * fbm(h, w, 40)
    metal = 0.15 + 0.2 * sstep(0.5, 0.7, fbm(h, w, 120))
    return col, height, rough, metal

def half(a):
    return (a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]) / 4.0

def save_img(name, arr, noncol, tmp):
    h, w = arr.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=False)
    if noncol:
        im.colorspace_settings.name = "Non-Color"
    rgba = np.ones((h, w, 4), np.float32)
    rgba[..., :3] = arr[::-1]
    im.pixels.foreach_set(rgba.reshape(-1))
    im.update()
    bpy.context.scene.render.image_settings.file_format = "JPEG"
    bpy.context.scene.render.image_settings.quality = 90
    im.file_format = "JPEG"
    im.filepath_raw = os.path.join(tmp, name + ".jpg")
    im.save()
    bpy.data.images.remove(im)
    im = bpy.data.images.load(os.path.join(tmp, name + ".jpg"))
    im.name = name
    if noncol:
        im.colorspace_settings.name = "Non-Color"
    im.pack()
    return im

def textures(tmp):
    front = compose(render_art_cave(os.path.join(tmp, "art.png")))
    back = iron()
    col, height, rough, metal = (np.concatenate([a, b], 0) for a, b in zip(front, back))
    col, height, rough, metal = half(col), half(height), half(rough), half(metal)
    gy, gx = np.gradient(height)
    n = np.stack([-gx * 0.9, gy * 0.9, np.ones_like(gx)], -1)          # normale OpenGL (verde = alto)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    orm = np.stack([np.ones_like(rough), rough, metal], -1)
    clean_scene()
    return save_img("cave_sign_albedo", col * 0.76, False, tmp), save_img("cave_sign_orm", orm, True, tmp), save_img("cave_sign_normal", n * 0.5 + 0.5, True, tmp)

# ====================================================================== geometria
def bend(x, z):
    """y del fronte (negativo = verso chi guarda): ammaccature, angolo alto destro piegato, spigolo basso sinistro rientrato"""
    u, v = x / (W / 2), z / (H / 2)
    y = -T
    y += 0.006 * math.exp(-(((x + 0.55) / 0.16) ** 2 + ((z - 0.12) / 0.12) ** 2))
    y += 0.005 * math.exp(-(((x - 0.62) / 0.11) ** 2 + ((z + 0.22) / 0.10) ** 2))
    y -= 0.003 * math.sin(u * 4.1 + 0.6) * math.sin(v * 2.3 + 1.1)
    y -= 0.042 * max(0.0, (u + v - 1.62) / 0.38) ** 2
    y += 0.010 * max(0.0, (-u - v - 1.70) / 0.30) ** 2
    return y

def build_geo():
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    nx, nz = 28, 12
    def front_uv(co):
        u = min(max((co.x + W / 2) / W, 0.001), 0.999)
        t = min(max((H / 2 - co.z) / H, 0.001), 0.999)
        return (u, 1.0 - t * FH / AH)
    def face(vs, iron_=False, smooth=True):
        f = bm.faces.new(vs)
        f.smooth = smooth
        for lp in f.loops:
            co = lp.vert.co
            if iron_:
                u = ((co.x * 0.9 + co.y * 1.7) / 2.2) % 1.0 if False else min(max((co.x + co.y + W / 2) / (W + 0.1), 0.0), 1.0)
                k = min(max((co.z + co.y * 2.0 + 0.55) / 1.1, 0.0), 1.0)
                lp[uvl].uv = (u, (0.08 + 0.84 * k) * (AH - FH) / AH)
            else:
                lp[uvl].uv = front_uv(co)
        return f
    # fronte a griglia (bordi un poco irregolari), poi labbro piegato all'indietro
    xs = [-W / 2 + W * i / nx for i in range(nx + 1)]
    zs = [-H / 2 + H * j / nz for j in range(nz + 1)]
    grid = [[bm.verts.new((x, bend(x, z), z)) for x in xs] for z in zs]
    for j in range(nz):
        for i in range(nx):
            face((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    loop = [grid[0][i] for i in range(nx)] + [grid[j][nx] for j in range(nz)] + [grid[nz][i] for i in range(nx, 0, -1)] + [grid[j][0] for j in range(nz, 0, -1)]
    def out(v, d, y):
        ox = d if v.co.x > W / 2 - 1e-4 else (-d if v.co.x < -W / 2 + 1e-4 else 0.0)
        oz = d if v.co.z > H / 2 - 1e-4 else (-d if v.co.z < -H / 2 + 1e-4 else 0.0)
        return bm.verts.new((v.co.x + ox, y, v.co.z + oz))
    r1 = [out(v, 0.005, v.co.y + 0.005) for v in loop]
    r2 = [out(v, 0.004, v.co.y + LIP) for v in loop]
    n = len(loop)
    for i in range(n):
        j = (i + 1) % n
        face((loop[i], r1[i], r1[j], loop[j]))
        face((r1[i], r2[i], r2[j], r1[j]), False, False)
    face(list(reversed(r2)), True, False)
    # rivetti: rondella e testa bombata
    for (rx, ry) in RIVETS:
        x, z = rx - W / 2, ry - H / 2
        y = bend(x, z)
        rings = []
        for r, hh in ((0.0165, -0.0005), (0.0158, 0.0035), (0.0118, 0.0045), (0.0085, 0.0095)):
            rings.append([bm.verts.new((x + r * math.cos(2 * math.pi * k / 8), y - hh, z + r * math.sin(2 * math.pi * k / 8))) for k in range(8)])
        tip = bm.verts.new((x, y - 0.0115, z))
        for a, b in zip(rings[:-1], rings[1:]):
            for k in range(8):
                face((a[k], a[(k + 1) % 8], b[(k + 1) % 8], b[k]), False, False)
        for k in range(8):
            face((rings[-1][k], rings[-1][(k + 1) % 8], tip), False, False)
    # due montanti di ferro che scendono sul quadro, traversa dietro e bulloni
    def box(c, s):
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r["verts"]:
            v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces):
            for lp in f.loops:
                co = lp.vert.co
                lp[uvl].uv = (min(max((co.x + co.y + W / 2) / (W + 0.1), 0.0), 1.0), (0.08 + 0.84 * ((co.z * 3.0 + co.y * 5.0) % 1.0)) * (AH - FH) / AH)
    for sx in (-0.26, 0.26):
        box((sx, 0.050, -H / 2 - 0.02), (0.055, 0.024, 0.34))
        for z in (-H / 2 - 0.13, -H / 2 - 0.06):
            box((sx, 0.035, z), (0.022, 0.012, 0.022))
    box((0.0, 0.048, -H / 2 + 0.12), (0.66, 0.020, 0.04))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("cave_sign")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("cave_sign", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob

def main_cave():
    tmp = tempfile.mkdtemp(prefix="cave_sign_", dir=os.environ.get("TMPDIR"))
    alb, orm, nrm = textures(tmp)
    ob = build_geo()
    mat = final_material(alb, orm, nrm)
    mat.name = "cave_sign_pbr"
    ob.data.materials.append(mat)
    ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=True, export_apply=True, export_image_format="AUTO", export_jpeg_quality=90)
    print("CAVESIGN", OUT_GLB, os.path.getsize(OUT_GLB), "byte, triangoli:", sum(len(p.vertices) - 2 for p in ob.data.polygons), "tmp", tmp)

main_cave()
