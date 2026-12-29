"""Pista H (424.10): sedia girevole usurata e canalina portacavi con fasci, per il posto di controllo.
blender -b --python tools/blender/pista_h/post_props.py"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hlib import *
import consoles as _c   # noqa: riusa plain/export (esegue anche i modelli dei monitor: innocuo, stessi file)
from consoles import plain, export
import consoles
rnd = random.Random(5)


def chair():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    vin = pbr_mat("ch_vinyl", (0.16, 0.17, 0.15), 0.45, 0.0, "leather", 256, 41, 0.55, 0.6, 1.4)
    foam = plain("ch_foam", (0.55, 0.45, 0.2), 0.9)
    steel = pbr_mat("ch_steel", (0.45, 0.46, 0.46), 0.45, 0.9, "metal", 128, 42, 0.5, 0.5, 1.0)
    dark = plain("ch_dark", (0.03, 0.03, 0.03), 0.6)
    M = MB("chair", [vin, foam, steel, dark])
    for k in range(5):
        a = k * 2 * math.pi / 5 + 0.2
        dx, dy = math.cos(a), math.sin(a)
        L = 0.27 if k != 2 else 0.22                                       # una razza piegata
        M.cyl((0, 0, 0.09), (dx * L, dy * L, 0.07 if k != 2 else 0.05), 0.018, 0.016, 2, 6)
        M.cyl((dx * (L + 0.02), dy * (L + 0.02), 0.04), (dx * (L + 0.02), dy * (L + 0.02), 0.012), 0.027, 0.027, 3, 8)
    M.cyl((0, 0, 0.09), (0, 0, 0.47), 0.034, 0.034, 2, 10)
    M.cyl((0, 0, 0.30), (0, 0, 0.48), 0.052, 0.045, 3, 10)
    M.box((0.02, 0, 0.485), (0.30, 0.30, 0.03), 3, rot=(0.0, 0.05, 0.1))
    M.box((0.02, -0.01, 0.535), (0.50, 0.48, 0.07), 0, rot=(0.0, 0.05, 0.1), bev=0.02)      # seduta inclinata
    M.box((-0.08, -0.12, 0.566), (0.17, 0.15, 0.012), 1, rot=(0, 0.05, 0.1))           # imbottitura a vista dove il vinile e' strappato
    M.box((0.02, 0.27, 0.74), (0.46, 0.07, 0.40), 0, rot=(-0.28, 0.0, 0.1), bev=0.02)  # schienale reclinato
    M.box((0.1, 0.235, 0.80), (0.12, 0.012, 0.14), 1, rot=(-0.28, 0, 0.1))
    M.box((0.0, 0.24, 0.52), (0.07, 0.16, 0.1), 3, rot=(-0.28, 0, 0))
    M.box((-0.255, 0.0, 0.66), (0.055, 0.28, 0.035), 3)
    M.cyl((-0.255, 0.1, 0.5), (-0.255, 0.1, 0.65), 0.014, 0.014, 2, 6)
    M.cyl((0.255, 0.1, 0.5), (0.30, 0.1, 0.60), 0.014, 0.014, 2, 6)                    # bracciolo destro piegato
    M.box((0.31, 0.0, 0.62), (0.055, 0.26, 0.035), 3, rot=(0, 0.3, 0))
    boxuv(M.bm, 1.5)
    export([M.finish()], "swivel_chair_h")


def tray():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = pbr_mat("tr_steel", (0.40, 0.42, 0.42), 0.5, 0.9, "metal", 256, 51, 0.5, 0.5, 1.2)
    cb = plain("tr_cb", (0.03, 0.03, 0.05), 0.55); cr = plain("tr_cr", (0.45, 0.04, 0.03), 0.55)
    cy = plain("tr_cy", (0.55, 0.42, 0.04), 0.55); cg = plain("tr_cg", (0.05, 0.3, 0.08), 0.55)
    M = MB("tray", [steel, cb, cr, cy, cg])
    L = 5.6
    for sy in (-0.17, 0.17):
        M.box((0, sy, 0), (L, 0.012, 0.07), 0, bev=0.002)
    n = int(L / 0.3)
    for i in range(n + 1):
        M.box((-L / 2 + i * L / n, 0, -0.033), (0.025, 0.36, 0.008), 0)
    for x in (-2.2, 0.0, 2.2):                                                     # tiranti al soffitto
        M.cyl((x, -0.17, 0.0), (x, -0.17, 0.35), 0.006, 0.006, 0, 6); M.cyl((x, 0.17, 0.0), (x, 0.17, 0.35), 0.006, 0.006, 0, 6)
        M.box((x, 0, 0.35), (0.06, 0.4, 0.01), 0)
    cols = [1, 1, 2, 3, 4, 1, 1, 2]
    for j, mi in enumerate(cols):
        y0 = -0.13 + j * 0.037; z0 = -0.005 + (j % 3) * 0.02
        pts = [(-L / 2 - 0.1, y0, z0)]
        for i in range(1, 15):
            t = i / 14
            pts.append((-L / 2 + L * t, y0 + 0.012 * math.sin(j + t * 5), z0 + 0.012 * math.sin(t * 7 + j)))
        pts.append((L / 2 + 0.1, y0, z0 - 0.0))
        M.sweep(pts, 0.014 if mi == 1 else 0.01, mi, seg=6)
    for t in (-2.0, -0.7, 0.9, 2.3):                                                # fascette
        M.box((t, 0, 0.01), (0.015, 0.34, 0.06), 0)
    # una treccia di cavi che pende dal bordo e scende verso la console
    M.sweep([(1.2, 0.1, 0.0), (1.22, 0.3, -0.12), (1.3, 0.34, -0.5), (1.28, 0.3, -0.85)], 0.016, 1, seg=6)
    M.sweep([(1.25, 0.08, 0.0), (1.3, 0.28, -0.15), (1.4, 0.32, -0.55), (1.42, 0.27, -0.8)], 0.01, 2, seg=6)
    boxuv(M.bm, 1.5)
    export([M.finish()], "cable_tray_h")


if "post_props" in os.path.basename(sys.argv[sys.argv.index("--python") + 1]) if "--python" in sys.argv else False:
    chair(); tray()
