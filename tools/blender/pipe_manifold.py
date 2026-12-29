"""Collettore a parete della sala quadri (pipe_manifold): due tubi paralleli lungo X (acciaio grosso a 0,55 m, ruggine a 1,10 m), lunghi 5,8 m, con flange, staffe a piastra sulla parete, tre valvole con stelo, volantino rosso a raggi e targhetta.
Origine: centro dei tubi (x centro, y a terra, z asse dei tubi); la parete e' a z = -0,12. Coordinate scritte come in Godot, convertite (x,-z,y).  blender --background --python tools/blender/pipe_manifold.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
def gb(c, s, key, bev=0.0): return box((c[0], -c[2], c[1]), (s[0], s[2], s[1]), key, bev)
def gcx(c, rad, ln, key, seg=16): return cyl((c[0], -c[2], c[1]), rad, ln, key, 'X', seg)
def gcf(c, rad, ln, key, seg=16): return cyl((c[0], -c[2], c[1]), rad, ln, key, 'Y', seg)
L = 5.8
gcx((0, 0.55, 0), 0.1, L, "steel", 18)
gcx((0, 1.10, 0), 0.07, L, "rust", 16)
for x in (-L / 2 + 0.05, L / 2 - 0.05):
    gcx((x, 0.55, 0), 0.135, 0.1, "dark", 18); gcx((x, 1.10, 0), 0.1, 0.08, "dark", 16)
for x in (-1.9, -0.95, 0.0, 0.95, 1.9):
    gcx((x, 0.55, 0), 0.13, 0.05, "dark", 18); gcx((x, 1.10, 0), 0.095, 0.05, "dark", 16)
for x in (-2.4, 0.0, 2.4):
    for y, r in ((0.55, 0.1), (1.10, 0.07)):
        gb((x, y, -0.06), (0.1, 0.1, 0.12), "dark", 0.01)
        gb((x, y, -0.115), (0.16, 0.2, 0.01), "steel")
for x in (-1.6, 0.0, 1.6):
    gcf((x, 0.85, 0.0), 0.03, 0.6, "steel", 8).rotation_euler = (0, 0, 0)
    gcf((x, 1.2, 0.05), 0.02, 0.1, "steel", 8)
    gcf((x, 1.2, 0.09), 0.12, 0.03, "red", 20)
    gcf((x, 1.2, 0.1), 0.03, 0.05, "dark", 10)
    for k in range(3):
        a = k * math.pi / 3
        o = gb((x, 1.2, 0.09), (0.24, 0.02, 0.02), "red")
        o.rotation_euler = (0, a, 0)
gb((0.5, 0.75, 0.105), (0.18, 0.06, 0.01), "yellow")
export("pipe_manifold")
