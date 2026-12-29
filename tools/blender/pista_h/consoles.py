"""Pista H (voce 424.10): monitor CRT da scrivania, schermo a parete e tastiera, modelli propri con texture PBR cotte.
blender -b --python tools/blender/pista_h/consoles.py -- [out=DIR]
Convenzione come i vecchi crt_monitor / wall_monitor / kit_keyboard (stesse misure e stesso punto di aggancio): Z su, davanti = -Y.
Gli schermi (testo) sono quad separati in convoy.gd (texture assets/tex/pista_h/scr_*.png, vedi screens.py): qui c'e' solo l'involucro, il vuoto scuro dietro il vetro e il vetro bombato trasparente."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hlib import *
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
OUTD = os.path.normpath(os.path.join(HERE, "..", "..", "..", "assets", "models", "pista_h"))
for a in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []:
    if a.startswith("out="): OUTD = a[4:]


def glass_mat(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = [n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
    b.inputs["Base Color"].default_value = (0.55, 0.62, 0.62, 1)
    b.inputs["Roughness"].default_value = 0.03
    b.inputs["Alpha"].default_value = 0.10
    try: b.inputs["Specular IOR Level"].default_value = 1.0
    except KeyError: pass
    try: m.surface_render_method = "BLENDED"
    except Exception: pass
    try: m.blend_method = "BLEND"
    except Exception: pass
    return m


def plain(name, c, r=0.5, metal=0.0, emit=None):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = [n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit[:3], 1); b.inputs["Emission Strength"].default_value = emit[3]
    return m


def bulge(mb, cx, cy, cz, w, h, depth, mi, n=14, m=10):
    """vetro bombato: griglia nel piano XZ a y=cy, spinta verso -Y al centro"""
    bm = mb.bm
    vs = []
    for j in range(m + 1):
        row = []
        for i in range(n + 1):
            u = i / n * 2 - 1; v = j / m * 2 - 1
            row.append(bm.verts.new((cx + u * w / 2, cy - depth * (1 - u * u) * (1 - v * v), cz + v * h / 2)))
        vs.append(row)
    for j in range(m):
        for i in range(n):
            f = bm.faces.new((vs[j][i], vs[j][i + 1], vs[j + 1][i + 1], vs[j + 1][i])); f.material_index = mi; f.smooth = True


def export(ob_list, name):
    os.makedirs(OUTD, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in ob_list: o.select_set(True)
    path = os.path.join(OUTD, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=False, export_image_format="JPEG",
                              export_jpeg_quality=88, export_apply=True, export_yup=True)
    print("PISTA_H", path, os.path.getsize(path), "byte")


def crt():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    TS = 256
    beige = pbr_mat("crt_beige", (0.62, 0.58, 0.47), 0.55, 0.0, "foam", TS, 11, 0.22, 0.3, 0.3)
    beige_dk = pbr_mat("crt_beige_dk", (0.47, 0.43, 0.35), 0.6, 0.0, "foam", TS // 2, 12, 0.22, 0.3, 0.3)
    dark = plain("crt_dark", (0.025, 0.025, 0.028), 0.4)
    black = plain("crt_inner", (0.004, 0.005, 0.005), 0.5)
    led = plain("crt_led", (0.1, 0.9, 0.2), 0.4, 0.0, (0.1, 1.0, 0.2, 3.0))
    label = plain("crt_label", (0.75, 0.72, 0.6), 0.7)
    cable = plain("crt_cable", (0.04, 0.04, 0.04), 0.7)
    glass = glass_mat("crt_glass")
    M = MB("crt", [beige, beige_dk, dark, black, led, label, cable, glass])
    zc = 0.24
    # basamento girevole e piedistallo
    M.box((0, 0.10, 0.012), (0.34, 0.30, 0.024), 1, bev=0.006)
    M.cyl((0, 0.08, 0.02), (0, 0.08, 0.075), 0.075, 0.06, 2, 20)
    M.box((0, 0.08, 0.085), (0.30, 0.26, 0.022), 1, bev=0.005)
    # involucro: fronte, corpo, imbuto posteriore a gradini
    M.box((0, -0.15, zc + 0.19375), (0.52, 0.125, 0.0625), 0, bev=0.008)
    M.box((0, -0.15, zc - 0.1736), (0.52, 0.125, 0.0225), 0, bev=0.006)
    M.box((0.23625, -0.15, zc + 0.02), (0.0475, 0.125, 0.41), 0, bev=0.008)
    M.box((-0.23625, -0.15, zc + 0.02), (0.0475, 0.125, 0.41), 0, bev=0.008)
    M.box((0, -0.02, zc + 0.02), (0.47, 0.19, 0.36), 0, bev=0.012)
    M.box((0, 0.17, zc + 0.02), (0.40, 0.22, 0.30), 0, bev=0.012)
    M.box((0, 0.32, zc + 0.02), (0.30, 0.12, 0.22), 1, bev=0.01)
    M.box((0, 0.44, zc + 0.02), (0.16, 0.10, 0.13), 1, bev=0.008)
    # incavo schermo con bordo e cornice sporgente
    M.box((0, -0.185, zc + 0.0), (0.425, 0.03, 0.325), 3)
    for (cx, cz, sx, sz) in [(0, 0.176, 0.46, 0.022), (0, -0.176, 0.46, 0.022), (0.222, 0, 0.022, 0.37), (-0.222, 0, 0.022, 0.37)]:
        M.box((cx, -0.2185, zc + cz), (sx, 0.012, sz), 0, bev=0.003)
    bulge(M, 0, -0.2095, zc, 0.405, 0.305, 0.013, 7)
    # fascia inferiore con comandi: manopole, pulsante, led, targhetta
    M.box((0, -0.2185, zc - 0.200), (0.50, 0.012, 0.05), 1, bev=0.003)
    for k, x in enumerate((0.14, 0.18)):
        M.cyl((x, -0.222, zc - 0.200), (x, -0.236, zc - 0.200), 0.011, 0.010, 2, 14)
    M.box((0.225, -0.226, zc - 0.200), (0.026, 0.012, 0.016), 2, bev=0.002)
    M.cyl((0.105, -0.224, zc - 0.200), (0.105, -0.228, zc - 0.200), 0.0045, 0.0045, 4, 10)
    M.box((-0.17, -0.2255, zc - 0.200), (0.11, 0.003, 0.020), 5)
    M.box((-0.17, -0.2275, zc - 0.200), (0.09, 0.002, 0.004), 2)
    # feritoie sopra e di lato
    for i in range(9):
        M.box((-0.14 + i * 0.035, 0.13, zc + 0.173), (0.016, 0.16, 0.004), 3)
    for i in range(6):
        M.box((0.236, 0.10 + i * 0.035, zc + 0.02), (0.004, 0.016, 0.20), 3)
    M.box((0.0, 0.50, zc + 0.02), (0.17, 0.008, 0.14), 2)       # piastra posteriore
    # cavi: alimentazione e segnale verso il retro e giu'
    M.sweep([(0.03, 0.50, zc + 0.04), (0.03, 0.60, zc + 0.02), (0.05, 0.66, 0.12), (0.06, 0.72, 0.02)], 0.007, 6, seg=6)
    M.sweep([(-0.04, 0.50, zc + 0.00), (-0.05, 0.58, zc - 0.05), (-0.10, 0.66, 0.05), (-0.16, 0.74, 0.01)], 0.005, 6, seg=6)
    boxuv(M.bm, 2.0)
    ob = M.finish(smooth_all=False)
    export([ob], "crt_monitor_h")


def wall_screen():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    TS = 256
    steel = pbr_mat("ws_steel", (0.30, 0.32, 0.33), 0.5, 0.9, "metal", TS, 21, 0.25, 0.4, 0.4)
    beige_dk = pbr_mat("ws_case", (0.40, 0.38, 0.32), 0.6, 0.0, "foam", TS // 2, 22, 0.25, 0.3, 0.3)
    dark = plain("ws_dark", (0.025, 0.025, 0.028), 0.45)
    black = plain("ws_inner", (0.004, 0.005, 0.005), 0.5)
    lg = plain("ws_led_g", (0.1, 0.9, 0.2), 0.4, 0.0, (0.1, 1.0, 0.2, 3.0))
    lr = plain("ws_led_r", (0.9, 0.1, 0.05), 0.4, 0.0, (1.0, 0.1, 0.05, 3.0))
    label = plain("ws_label", (0.72, 0.68, 0.55), 0.7)
    cable = plain("ws_cable", (0.04, 0.04, 0.04), 0.7)
    glass = glass_mat("ws_glass")
    M = MB("wall_screen", [steel, beige_dk, dark, black, lg, lr, label, cable, glass])
    W, H = 1.55, 1.03
    # incavo e cassa
    M.box((0, 0.05, 0), (W + 0.12, 0.20, H + 0.12), 1, bev=0.012)
    M.box((0, -0.06, 0), (W + 0.01, 0.03, H + 0.01), 3)
    # cornice in acciaio (quattro profili) con viti agli angoli
    t = 0.07
    M.box((0, -0.0935, H / 2 + t / 2 - 0.01), (W + 2 * t - 0.02, 0.012, t), 0, bev=0.003)
    M.box((0, -0.0935, -H / 2 - t / 2 + 0.01), (W + 2 * t - 0.02, 0.012, t), 0, bev=0.003)
    M.box((W / 2 + t / 2 - 0.01, -0.0935, 0), (t, 0.012, H + 0.02), 0, bev=0.003)
    M.box((-W / 2 - t / 2 + 0.01, -0.0935, 0), (t, 0.012, H + 0.02), 0, bev=0.003)
    for sx in (-1, 1):
        for sz in (-1, 1):
            M.cyl((sx * (W / 2 + 0.025), -0.098, sz * (H / 2 + 0.025)), (sx * (W / 2 + 0.025), -0.104, sz * (H / 2 + 0.025)), 0.008, 0.007, 2, 10)
    bulge(M, 0, -0.0885, 0, W - 0.03, H - 0.03, 0.014, 8, n=20, m=14)
    # fascia comandi sotto lo schermo: led, targhetta
    M.box((0.0, -0.0955, -H / 2 - t - 0.012), (W * 0.9, 0.012, 0.03), 0, bev=0.002)
    M.box((-0.55, -0.1035, -H / 2 - t - 0.012), (0.34, 0.003, 0.016), 6)
    for k, mi in enumerate((4, 5, 4)):
        M.cyl((0.60 + k * 0.045, -0.1005, -H / 2 - t - 0.012), (0.60 + k * 0.045, -0.1065, -H / 2 - t - 0.012), 0.008, 0.008, mi, 10)
    # feritoie sul bordo superiore e staffe al soffitto
    for i in range(10):
        M.box((-0.6 + i * 0.13, 0.05, H / 2 + 0.061), (0.07, 0.12, 0.003), 3)
    for sx in (-0.62, 0.62):
        M.box((sx, 0.05, H / 2 + 0.2), (0.05, 0.05, 0.30), 0, bev=0.004)
        M.box((sx, 0.05, 1.0), (0.18, 0.12, 0.012), 0, bev=0.003)
        for dx in (-0.06, 0.06):
            M.cyl((sx + dx, 0.05, 1.012), (sx + dx, 0.05, 1.022), 0.008, 0.006, 2, 8)
    # cavi: dal retro verso il soffitto
    M.sweep([(0.3, 0.16, 0.2), (0.32, 0.20, 0.5), (0.25, 0.22, 0.8), (0.20, 0.20, 1.0)], 0.012, 7, seg=8)
    M.sweep([(0.34, 0.15, 0.1), (0.40, 0.19, 0.5), (0.34, 0.21, 0.85), (0.28, 0.19, 1.0)], 0.007, 7, seg=6)
    boxuv(M.bm, 1.5)
    ob = M.finish()
    export([ob], "wall_screen_h")


def keyboard():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    case = pbr_mat("kb_case", (0.60, 0.56, 0.46), 0.55, 0.0, "foam", 128, 31, 0.25, 0.3, 0.3)
    key = pbr_mat("kb_key", (0.66, 0.62, 0.52), 0.5, 0.0, "foam", 64, 32, 0.22, 0.3, 0.3)
    keydk = pbr_mat("kb_keydk", (0.40, 0.38, 0.33), 0.5, 0.0, "foam", 64, 33, 0.22, 0.3, 0.3)
    led = plain("kb_led", (0.1, 0.9, 0.2), 0.4, 0.0, (0.1, 1.0, 0.2, 3.0))
    cable = plain("kb_cable", (0.05, 0.05, 0.05), 0.7)
    M = MB("keyboard", [case, key, keydk, led, cable])
    # base a cuneo: scocca che sale verso il retro, piano dei tasti inclinato
    for i in range(3):
        M.box((0, -0.01 + i * 0.0, 0.010 + i * 0.0), (0.46, 0.185, 0.020), 0, bev=0.005)
    M.box((0, 0.02, 0.022), (0.455, 0.16, 0.012), 0, rot=(0.10, 0, 0), bev=0.004)
    rows = [(12, 0.0185, 0.062, 0), (13, 0.0155, 0.036, 1), (13, 0.0155, 0.0185, 1), (12, 0.0155, 0.0, 1), (11, 0.0155, -0.0185, 1)]
    xs0 = -0.20
    for r, (n, kw, y, kind) in enumerate(rows):
        z = 0.030 + (0.062 - y) * -0.10 + 0.003
        gap = (0.40 - n * kw) / max(n - 1, 1)
        for i in range(n):
            x = xs0 + i * (kw + gap) + kw / 2
            mi = 2 if (i == 0 or i == n - 1 or r == 0) else 1
            M.box((x, -y + 0.0 if False else y * -1 * 0 + y, z), (kw - 0.002, 0.0155, 0.011), mi, bev=0.0018, rot=(0.10, 0, 0))
    M.box((-0.02, -0.0375, 0.024 + 0.0035 + 0.0 + 0.0), (0.18, 0.0155, 0.011), 1, bev=0.0018, rot=(0.10, 0, 0))     # barra spaziatrice
    # tastierino numerico (colonna destra, tasti piu' scuri)
    for j in range(4):
        for i in range(3):
            M.box((0.165 + i * 0.0185, 0.045 - j * 0.0185, 0.034 + 0.0 - j * 0.002), (0.0165, 0.0165, 0.011), 2, bev=0.0018, rot=(0.10, 0, 0))
    for k, x in enumerate((0.15, 0.17, 0.19)):
        M.cyl((x, 0.085, 0.028), (x, 0.085, 0.031), 0.0035, 0.0035, 3, 8)
    M.sweep([(0.0, 0.09, 0.012), (0.0, 0.14, 0.008), (-0.04, 0.20, 0.004), (0.03, 0.25, 0.004), (0.0, 0.30, 0.006)], 0.0032, 4, seg=6)
    boxuv(M.bm, 2.0)
    ob = M.finish()
    export([ob], "keyboard_h")


if __name__ == "__main__" or "consoles" in os.path.basename(sys.argv[sys.argv.index("--python")+1] if "--python" in sys.argv else ""):
    crt(); wall_screen(); keyboard()
