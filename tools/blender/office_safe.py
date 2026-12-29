"""Cassaforte dell'ufficio 2 (office_safe): cassa d'acciaio 0,7 x 1,2 x 0,7 con zoccolo, sportello con cerniere, ruota a manopola, quadrante, maniglia, targhetta e piedini. Origine a terra, fronte verso +Z Godot (-Y Blender).
blender --background --python tools/blender/office_safe.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.32, 0.34, 0.35), 0.55, 0.3)
def gb(c, s, key, bev=0.0): return box((c[0], -c[2], c[1]), (s[0], s[2], s[1]), key, bev)
def gcf(c, rad, ln, key, seg=16): return cyl((c[0], -c[2], c[1]), rad, ln, key, 'Y', seg)      # asse lungo Z (verso chi guarda)
gb((0, 0.04, 0), (0.72, 0.08, 0.72), "dark", 0.01)
gb((0, 0.64, 0), (0.7, 1.16, 0.68), "olive", 0.025)
gb((0, 1.23, 0), (0.74, 0.06, 0.72), "steel", 0.015)
gb((0, 0.64, 0.345), (0.58, 1.02, 0.03), "grey", 0.012)       # sportello
for hy in (0.25, 1.0): gcf((-0.3, hy, 0.35), 0.025, 0.06, "dark", 10)
gcf((0.04, 0.7, 0.375), 0.11, 0.03, "dark", 24)
gcf((0.04, 0.7, 0.395), 0.085, 0.02, "steel", 24)
for k in range(3):
    a = k * math.tau / 3
    gb((0.04 + math.sin(a) * 0.065, 0.7 + math.cos(a) * 0.065, 0.415), (0.025, 0.14, 0.02), "steel", 0.003).rotation_euler = (0, 0, 0)
gcf((0.04, 0.7, 0.42), 0.02, 0.02, "dark", 12)
gb((0.18, 0.42, 0.37), (0.12, 0.05, 0.04), "steel", 0.008)    # maniglia
gcf((-0.16, 0.9, 0.37), 0.05, 0.015, "dial", 20)             # quadrante
gb((0, 0.2, 0.362), (0.3, 0.07, 0.006), "yellow")            # targhetta
for sx in (-1, 1):
    for sz in (-1, 1): gb((sx * 0.3, 0.015, sz * 0.3), (0.06, 0.03, 0.06), "rubber")
export("office_safe")
