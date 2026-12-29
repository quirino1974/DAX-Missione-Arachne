"""PISTA G - ambiente dietro la persona (scrivania con registratore + fondale per personaggio), glTF statico.
Uso: blender -b --python set.py -- out=DIR   (esporta set_sci.glb, set_tech.glb, set_doc.glb)"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gcommon import *

DZ = 0.10


def tex_wall(c, seed, S=512, panel=False):
    n = vnoise(S, S, 6, 6, seed, 4)
    img = np.array(c, np.float32)[None, None, :] * (0.86 + 0.22 * n[..., None])
    img *= (0.97 + 0.06 * vnoise(S, S, 120, 120, seed + 1))[..., None]
    return img


def chart_tex(S=512, seed=2):
    img = np.ones((S, S, 3), np.float32) * np.array([0.86, 0.84, 0.76], np.float32)
    for k in range(0, S, 32):
        img[k:k + 1, :, :] *= 0.55; img[:, k:k + 1, :] *= 0.55
    rng = np.random.default_rng(seed)
    x = np.arange(S); y = (S * 0.5 + np.cumsum(rng.normal(0, 3, S))).clip(20, S - 20).astype(int)
    for xi, yi in zip(x, y): img[max(yi - 1, 0):yi + 2, xi, :] = np.array([0.55, 0.1, 0.1])
    return img


def build(kind):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    wall_c = {"sci": (0.66, 0.74, 0.66), "tech": (0.45, 0.45, 0.42), "doc": (0.80, 0.76, 0.64)}[kind]
    m_wall = mat("wall", tex=make_image("wall_" + kind, tex_wall(wall_c, 4)), rough=0.9)
    m_dado = mat("dado", tex=make_image("dado_" + kind, tex_wall({"sci": (0.22, 0.36, 0.28), "tech": (0.18, 0.2, 0.2), "doc": (0.35, 0.28, 0.2)}[kind], 5)), rough=0.8)
    m_wood = mat("wood", tex=make_image("wood_" + kind, tex_wall((0.42, 0.28, 0.16), 6)), rough=0.55)
    m_felt = mat("felt", color=(0.10, 0.30, 0.17), rough=0.95)
    m_metal = mat("metal", color=(0.5, 0.52, 0.54), rough=0.35, metal=1.0)
    m_dark = mat("dark", color=(0.07, 0.07, 0.08), rough=0.6)
    m_paper = mat("paper", color=(0.85, 0.83, 0.75), rough=0.9)
    m_beige = mat("beige", color=(0.62, 0.58, 0.46), rough=0.5)
    m_glass = mat("glass", color=(0.7, 0.85, 0.8), rough=0.05, alpha=0.25, double=True)
    m_red = mat("red", color=(0.55, 0.12, 0.10), rough=0.5)
    m_blue = mat("blue", color=(0.15, 0.25, 0.5), rough=0.5)
    m_green = mat("green", color=(0.20, 0.40, 0.18), rough=0.7)
    m_screen = mat("screen", color=(0.1, 0.3, 0.2), rough=0.2, emit=(0.15, 0.55, 0.35, 1.5))
    m_chart = mat("chart", tex=make_image("chart", chart_tex()), rough=0.9)
    m_chair = mat("chair", color=(0.12, 0.10, 0.09), rough=0.7)
    m_lamp = mat("lamp", color=(1.0, 0.92, 0.7), rough=0.4, emit=(1.0, 0.9, 0.6, 3.0))
    mats = [m_wall, m_dado, m_wood, m_felt, m_metal, m_dark, m_paper, m_beige, m_glass, m_red, m_blue, m_green, m_screen, m_chart, m_chair, m_lamp]
    I = {m.name: i for i, m in enumerate(mats)}
    B = MB("set_" + kind, mats)
    # parete di fondo + zoccolo
    B.box((0, 0.90, 0.9), (3.4, 0.05, 2.4), I["wall"], bev=0.0)
    B.box((0, 0.87, 0.30), (3.4, 0.04, 0.70), I["dado"], bev=0.004)
    B.box((0, 0.86, 0.66), (3.4, 0.05, 0.03), I["wood"], bev=0.004)
    # pavimento
    B.box((0, 0, -0.35), (3.4, 3.0, 0.05), I["dark"])
    # sedia dietro la persona
    B.box((0, 0.16, 0.18), (0.40, 0.04, 0.40), I["chair"], bev=0.015)
    B.box((0, -0.02, -0.04), (0.44, 0.46, 0.05), I["chair"], bev=0.012)
    # scrivania
    B.box((0, -0.52, DZ - 0.02), (1.7, 0.78, 0.04), I["wood"], bev=0.005)
    B.box((0, -0.55, DZ + 0.0015), (0.9, 0.5, 0.003), I["felt"])
    for sx in (-0.78, 0.78): B.box((sx, -0.55, -0.20), (0.05, 0.70, 0.62), I["wood"], bev=0.006)
    # registratore a bobine sulla scrivania
    rx, ry = 0.30, -0.64
    modern = kind == "tech"
    if not modern:
        B.box((rx, ry, DZ + 0.027), (0.25, 0.16, 0.050), I["beige"], rot=(0, 0, 0.10), bev=0.006)
        B.box((rx, ry - 0.006, DZ + 0.055), (0.23, 0.14, 0.006), I["dark"], rot=(0, 0, 0.10), bev=0.002)
        for dx in (-0.055, 0.055):
            B.cyl((rx + dx, ry - 0.01, DZ + 0.060), (rx + dx, ry - 0.01, DZ + 0.066), 0.035, 0.035, I["metal"], seg=24)
            B.cyl((rx + dx, ry - 0.01, DZ + 0.066), (rx + dx, ry - 0.01, DZ + 0.074), 0.009, 0.009, I["dark"], seg=12)
        for k in range(4): B.box((rx - 0.08 + k * 0.045, ry - 0.075, DZ + 0.052), (0.028, 0.012, 0.008), I["dark"], bev=0.002)
    else:      # registratore digitale tascabile e smartphone
        B.box((rx, ry, DZ + 0.011), (0.052, 0.115, 0.020), I["dark"], rot=(0, 0, 0.15), bev=0.006)
        B.box((rx, ry - 0.012, DZ + 0.0225), (0.036, 0.040, 0.002), I["screen"], rot=(0, 0, 0.15), bev=0.001)
        B.cyl((rx + 0.01, ry + 0.035, DZ + 0.022), (rx + 0.01, ry + 0.035, DZ + 0.0235), 0.010, 0.010, I["metal"], seg=16)
        B.box((rx + 0.16, ry + 0.03, DZ + 0.004), (0.072, 0.145, 0.008), I["dark"], rot=(0, 0, -0.25), bev=0.004)
        B.box((rx + 0.16, ry + 0.03, DZ + 0.0085), (0.064, 0.130, 0.001), I["screen"], rot=(0, 0, -0.25))
    # microfono
    B.cyl((0.12, -0.62, DZ + 0.00), (0.12, -0.62, DZ + 0.03), 0.04, 0.03, I["metal"], seg=16)
    B.cyl((0.12, -0.62, DZ + 0.03), (0.12, -0.62, DZ + 0.12), 0.006, 0.006, I["metal"], seg=8)
    B.ell((0.12, -0.62, DZ + 0.15), (0.022, 0.022, 0.034), I["dark"], us=16, vs=10)
    # fogli, penna, bicchiere con portabicchiere
    for k in range(3): B.box((-0.20 + 0.01 * k, -0.62 + 0.005 * k, DZ + 0.006 + 0.002 * k), (0.21, 0.30, 0.002), I["paper"], rot=(0, 0, 0.2 - 0.12 * k))
    B.cyl((-0.46, -0.50, DZ), (-0.46, -0.50, DZ + 0.08), 0.032, 0.034, I["metal"], seg=16)
    B.cyl((-0.46, -0.50, DZ + 0.01), (-0.46, -0.50, DZ + 0.075), 0.027, 0.029, I["glass"], seg=16)
    # lampada da scrivania (moderna: lanterna LED da campo per la squadra di oggi)
    if kind != "tech":
        B.cyl((-0.62, -0.30, DZ), (-0.62, -0.30, DZ + 0.02), 0.07, 0.065, I["dark"], seg=20)
        B.cyl((-0.62, -0.30, DZ + 0.02), (-0.55, -0.34, DZ + 0.30), 0.007, 0.007, I["metal"], seg=8)
        B.cyl((-0.55, -0.34, DZ + 0.30), (-0.46, -0.42, DZ + 0.36), 0.007, 0.007, I["metal"], seg=8)
        B.cyl((-0.46, -0.42, DZ + 0.36), (-0.43, -0.46, DZ + 0.31), 0.012, 0.06, I["dark"], seg=20)
        B.ell((-0.44, -0.45, DZ + 0.32), (0.025, 0.025, 0.012), I["lamp"], us=12, vs=8)
    else:
        B.cyl((-0.58, -0.36, DZ), (-0.58, -0.36, DZ + 0.03), 0.055, 0.055, I["dark"], seg=24)
        B.cyl((-0.58, -0.36, DZ + 0.03), (-0.58, -0.36, DZ + 0.19), 0.05, 0.05, I["lamp"], seg=24)
        B.cyl((-0.58, -0.36, DZ + 0.19), (-0.58, -0.36, DZ + 0.215), 0.055, 0.055, I["dark"], seg=24)
        B.sweep([(-0.62, -0.36, DZ + 0.215), (-0.58, -0.36, DZ + 0.26), (-0.54, -0.36, DZ + 0.215)], 0.005, I["dark"], seg=6)
    kinds = {}
    if kind == "sci":
        for z in (0.82, 1.18):
            B.box((-0.95, 0.80, z), (1.1, 0.16, 0.03), I["wood"], bev=0.004)
        for i in range(8):
            B.box((-1.35 + i * 0.075, 0.80, 0.82 + 0.13), (0.055, 0.12, 0.24 + 0.02 * (i % 3)), (I["red"], I["blue"], I["green"], I["beige"])[i % 4], bev=0.003)
        for i in range(6):
            x = -1.30 + i * 0.12
            B.cyl((x, 0.80, 1.19), (x, 0.80, 1.31), 0.032, 0.032, I["glass"], seg=16)
            B.cyl((x, 0.80, 1.31), (x, 0.80, 1.38), 0.032, 0.010, I["glass"], seg=16)
            B.cyl((x, 0.80, 1.19), (x, 0.80, 1.19 + 0.05 * (1 + i % 3)), 0.027, 0.027, I["green"] if i % 2 else I["blue"], seg=16)
        B.box((0.9, 0.84, 1.0), (0.55, 0.02, 0.70), I["chart"], bev=0.003)
        B.box((0.9, 0.84, 1.0), (0.60, 0.015, 0.75), I["dark"], bev=0.004)
        B.box((0.0, 0.83, 1.9), (1.2, 0.05, 0.12), I["lamp"])
    elif kind == "tech":
        for z in (1.1, 1.38):
            B.cyl((-1.7, 0.80, z), (1.7, 0.80, z), 0.055, 0.055, I["metal"], seg=16)
            for x in (-1.0, 0.1, 1.2): B.cyl((x, 0.80, z - 0.05), (x, 0.80, z + 0.05), 0.075, 0.075, I["dark"], seg=16)
        for x in (-0.75, 0.55):
            B.cyl((x, 0.72, 1.1), (x, 0.70, 1.1), 0.07, 0.07, I["red"], seg=16)
            B.cyl((x, 0.72, 1.1), (x, 0.72, 1.28), 0.012, 0.012, I["metal"], seg=8)
        B.box((1.05, 0.62, 0.80), (0.55, 0.40, 1.60), I["red"], bev=0.01)
        for k in range(4): B.box((1.05, 0.415, 0.30 + 0.35 * k), (0.48, 0.01, 0.01), I["dark"])
        B.box((-1.05, 0.83, 1.00), (0.80, 0.03, 0.80), I["wood"], bev=0.004)
        for i in range(7):
            B.box((-1.35 + i * 0.1, 0.80, 1.08 + 0.12 * (i % 3)), (0.028, 0.02, 0.20 - 0.02 * (i % 3)), I["metal"], bev=0.002)
        B.box((0.0, 0.83, 1.9), (1.0, 0.05, 0.10), I["lamp"])
    else:
        B.box((1.00, 0.70, 0.55), (0.55, 0.45, 1.10), I["metal"], bev=0.008)
        for k in range(4):
            B.box((1.00, 0.468, 0.15 + 0.26 * k), (0.50, 0.01, 0.23), I["beige"], bev=0.004)
            B.box((1.00, 0.46, 0.20 + 0.26 * k), (0.12, 0.012, 0.018), I["dark"])
        B.box((-0.90, 0.84, 1.05), (0.80, 0.02, 0.60), I["chart"], bev=0.003)
        B.box((-0.90, 0.835, 1.05), (0.86, 0.015, 0.66), I["wood"], bev=0.005)
        B.cyl((-1.55, 0.70, 0.0), (-1.55, 0.70, 0.30), 0.12, 0.15, I["red"], seg=16)
        for k in range(6):
            a = k * 1.05
            B.ell((-1.55 + 0.09 * math.cos(a), 0.70 + 0.09 * math.sin(a), 0.52 + 0.04 * (k % 2)), (0.07, 0.07, 0.15), I["green"], rot=(0.3 * math.cos(a), 0.3 * math.sin(a), 0), us=10, vs=8)
        B.box((0.0, 0.83, 1.9), (1.2, 0.05, 0.12), I["lamp"])
    # CRT sulla scrivania, a sinistra e dietro
    if kind != "tech":
        B.box((-0.30, -0.80, DZ + 0.17), (0.34, 0.30, 0.30), I["beige"], bev=0.012)
        B.box((-0.30, -0.953, DZ + 0.17), (0.27, 0.01, 0.22), I["screen"], bev=0.004)
    else:      # tablet rinforzato appoggiato e computer portatile
        B.box((-0.30, -0.80, DZ + 0.008), (0.34, 0.24, 0.016), I["dark"], bev=0.004)
        B.box((-0.30, -0.915, DZ + 0.135), (0.34, 0.012, 0.23), I["dark"], rot=(-0.12, 0, 0), bev=0.004)
        B.box((-0.30, -0.925, DZ + 0.135), (0.31, 0.004, 0.20), I["screen"], rot=(-0.12, 0, 0))
    ob = B.finish(smooth_all=True)
    return ob


def main():
    kv = args(); out = kv.get("out", ".")
    os.makedirs(out, exist_ok=True)
    for kind in ("sci", "tech", "doc"):
        ob = build(kind)
        bpy.ops.object.select_all(action="SELECT")
        path = os.path.join(out, f"set_{kind}.glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=False, export_image_format="JPEG", export_jpeg_quality=80, export_animations=False)
        print("PISTA_G esportato", path, os.path.getsize(path), "byte")


main()
