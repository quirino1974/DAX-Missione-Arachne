"""Armadietto metallico a due posti (sostituisce props/locker2.glb, stesse misure 0,82 x 0,47 x 1,815) - pista C.
blender -b --python locker_pc.py -- q=alta|media [size=512]. Fronte verso -Y (Godot +Z), origine a terra al centro."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_paint(c): return _mat_out(c, (0.27, 0.40, 0.29), (0.45, 0.43, 0.40), 0.58, (0.0, 0.85), 0.0, 1, 0.8, 0.25, dirt=(0.05, 0.05, 0.03), dirt_a=0.55, scr=0.45)
def mat_paint_dk(c): return _mat_out(c, (0.12, 0.18, 0.13), (0.32, 0.30, 0.27), 0.7, (0.0, 0.7), 0.0, 1, 0.8, 0.3, dirt=(0.03, 0.03, 0.02), dirt_a=0.6, scr=0.3)
def mat_card(c): return {"color": (0.78, 0.76, 0.68), "rough": 0.9, "metal": 0.0, "height": 0.0, "bump": 0.0}
MATLIB.update({"paint": mat_paint, "paint_dk": mat_paint_dk, "card": mat_card})
reset()
K = Kit("locker2_pc", ["paint", "paint_dk", "steel", "black", "brass", "card"])
W, D, H = 0.82, 0.47, 1.815
t = 0.012
K.box((0, 0, 0.035), (W, D, 0.07), "paint_dk", bev=0.003)                                   # zoccolo
for sx in (-1, 1): K.box((sx * (W / 2 - t / 2), 0, 0.07 + (H - 0.09) / 2), (t, D, H - 0.09), "paint", bev=0.002)   # fianchi
K.box((0, D / 2 - t / 2, 0.07 + (H - 0.09) / 2), (W, t, H - 0.09), "paint", bev=0.002)      # schiena
K.box((0, 0, H - 0.01), (W + 0.012, D + 0.012, 0.02), "paint", bev=0.004, seg=2)            # tetto
K.box((0, -D / 2 + 0.01, H - 0.03), (W - 0.02, 0.02, 0.03), "paint_dk", bev=0.002)          # traversa alta
K.box((0, 0, 0.9), (0.012, D - 0.02, H - 0.2), "paint", bev=0.002)                          # montante centrale
for sx in (-1, 1): K.box((sx * (W / 2 - 0.015), -D / 2 + 0.008, 0.9), (0.03, 0.016, H - 0.2), "paint", bev=0.002)   # montanti frontali
fy = -D / 2 - 0.006
for i in range(2):
    x = -W / 4 + i * W / 2
    dw, dh, dz = W / 2 - 0.028, H - 0.2, 0.9
    K.box((x, fy, dz), (dw, 0.012, dh), "paint", bev=0.003, seg=2)                          # anta
    for z0, hh in ((0.45, 0.5), (1.18, 0.42)):                                              # pannelli stampati rilevati
        K.box((x, fy - 0.0075, z0 + hh / 2 - 0.1), (dw - 0.07, 0.004, hh - 0.18 if z0 > 1 else hh - 0.18), "paint", bev=0.0015) if False else None
    # feritoie inclinate (alta 7, bassa 4)
    for k in range(7): K.box((x, fy - 0.001, 1.46 + k * 0.032), (dw - 0.1, 0.007, 0.016), "black", rot=(0.45, 0, 0), bev=0.0008)
    for k in range(7): K.box((x, fy - 0.007, 1.46 + k * 0.032 + 0.004), (dw - 0.1, 0.004, 0.012), "paint", rot=(0.45, 0, 0), bev=0.0008)
    for k in range(4): K.box((x, fy - 0.001, 0.3 + k * 0.032), (dw - 0.1, 0.007, 0.016), "black", rot=(0.45, 0, 0), bev=0.0008)
    for k in range(4): K.box((x, fy - 0.007, 0.3 + k * 0.032 + 0.004), (dw - 0.1, 0.004, 0.012), "paint", rot=(0.45, 0, 0), bev=0.0008)
    # cornice sporgente intorno all'anta (bordo ripiegato)
    K.box((x, fy - 0.007, dz + dh / 2 - 0.01), (dw, 0.006, 0.02), "paint", bev=0.0015)
    K.box((x, fy - 0.007, dz - dh / 2 + 0.01), (dw, 0.006, 0.02), "paint", bev=0.0015)
    for sx in (-1, 1): K.box((x + sx * (dw / 2 - 0.01), fy - 0.007, dz), (0.02, 0.006, dh), "paint", bev=0.0015)
    # cerniere sul lato esterno (3), perno e nocche
    hx = x + (-1 if i == 0 else 1) * (dw / 2 + 0.002)
    for hz in (0.35, 0.9, 1.5):
        K.cyl((hx, fy - 0.004, hz), 0.0085, 0.07, "steel", "Z", 12, bev=0.001)
        K.cyl((hx, fy - 0.004, hz + 0.039), 0.005, 0.012, "steel", "Z", 10, bev=0.0008)
    # maniglia con leva e occhiello per lucchetto
    px = x + (0.1 if i == 0 else -0.1)
    K.box((px, fy - 0.011, 0.98), (0.04, 0.008, 0.14), "steel", bev=0.003)
    K.box((px, fy - 0.022, 0.98), (0.022, 0.016, 0.095), "steel", bev=0.004)
    K.box((px, fy - 0.011, 0.88), (0.03, 0.008, 0.05), "steel", bev=0.002)
    K.torus((px, fy - 0.02, 0.88), 0.012, 0.0032, "steel", "Y", 16, 8)
    for dz2 in (-0.06, 0.06): K.screw((px, fy - 0.0150, 0.98 + dz2), (0, -1, 0), 0.0045, "steel")
    if i == 1:                                                                              # lucchetto d'ottone appeso
        K.box((px, fy - 0.034, 0.835), (0.036, 0.016, 0.044), "brass", bev=0.004)
        K.torus((px, fy - 0.034, 0.865), 0.01, 0.0024, "steel", "Y", 14, 8)
    # targhetta numero in ottone con due viti e cartellino
    K.box((x, fy - 0.0105, 1.68), (0.075, 0.003, 0.034), "brass", bev=0.0008)
    for sx in (-1, 1): K.screw((x + sx * 0.032, fy - 0.0125, 1.68), (0, -1, 0), 0.0035, "steel")
    K.box((x, fy - 0.0125, 1.39), (0.085, 0.002, 0.04), "card", bev=0.0006)
    K.box((x, fy - 0.0105, 1.39), (0.1, 0.003, 0.054), "steel", bev=0.0008)                # portacartellino
    # bulloni di giunzione
    for sx in (-1, 1):
        for zz in (0.2, 1.65): K.rivet((x + sx * (dw / 2 - 0.018), fy - 0.01, zz), (0, -1, 0), 0.004, "steel")
for sx in (-1, 1):                                                                          # piedini
    for sy in (-1, 1): K.box((sx * (W / 2 - 0.03), sy * (D / 2 - 0.03), 0.006), (0.04, 0.04, 0.012), "black", bev=0.002)
go(K, "locker2_pc")
