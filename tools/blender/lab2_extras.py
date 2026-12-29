"""Arredi minori del laboratorio 2 (convoy.gd _lab2): lavagna con vaschetta e cancellino, sedia girevole a cinque razze, gancio del camice, tre mensole con barattoli (tappo, etichetta),
fogli a terra, sgabello rovesciato, becher rotto con schegge, due neon a soffitto con staffe. Origine al centro stanza (cx, 0, zm): Godot (x,y,z) -> Blender (x,-z,y).
blender --background --python tools/blender/lab2_extras.py"""
import os, random
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("white", (0.82, 0.83, 0.82), 0.4, 0.1); mat("paper", (0.72, 0.69, 0.6), 0.95, 0.0); mat("green", (0.1, 0.4, 0.2), 0.3, 0.0)
mat("glass", (0.6, 0.75, 0.8), 0.1, 0.0)
def P(x, y, z): return (x, -z, y)
def S(x, y, z): return (x, z, y)
def B(c, s, key, bev=0.0, yaw=0.0): return box(P(*c), S(*s), key, bev, 0.0, yaw)
def C(c, r, ln, key, ax='Z', seg=12, bev=0.0): return cyl(P(*c), r, ln, key, ax, seg, bev)
# lavagna
B((2.2, 1.7, -4.44), (1.7, 1.0, 0.04), "white", 0.004)
for sx in (-1, 1): B((2.2 + sx * 0.86, 1.7, -4.44), (0.03, 1.04, 0.05), "steel", 0.003)
B((2.2, 2.21, -4.44), (1.76, 0.03, 0.05), "steel", 0.003)
B((2.2, 1.18, -4.42), (1.7, 0.04, 0.06), "steel", 0.003)
B((2.0, 1.215, -4.4), (0.12, 0.03, 0.05), "dark", 0.005)
C((2.5, 1.205, -4.4), 0.007, 0.1, "red", 'X', 6)
# sedia girevole: razze, ruote, colonna, sedile, schienale (yaw 0.6)
sx0, sz0 = 0.2, 3.1
for k in range(5):
    a = k * 1.2566 + 0.6
    B((sx0 + 0.12 * math.cos(a), 0.1, sz0 + 0.12 * math.sin(a)), (0.26, 0.025, 0.035), "dark", 0.004, -a)
    C((sx0 + 0.24 * math.cos(a), 0.04, sz0 + 0.24 * math.sin(a)), 0.03, 0.03, "rubber", 'Z', 8)
C((sx0, 0.22, sz0), 0.03, 0.28, "steel", 'Z', 8)
B((sx0, 0.3, sz0), (0.4, 0.06, 0.4), "dark", 0.02, 0.6)
B((sx0 + 0.18 * math.sin(0.6) * -1.0 * 0.0 + 0.0, 0.62, sz0 + 0.18), (0.4, 0.5, 0.05), "dark", 0.02, 0.6)
B((sx0, 0.45, sz0 + 0.17), (0.04, 0.2, 0.04), "steel", 0.003, 0.6)
# gancio del camice
C((-3.47, 1.92, 2.0), 0.02, 0.1, "steel", 'X', 6)
B((-3.49, 1.92, 2.0), (0.02, 0.1, 0.1), "steel", 0.003)
# mensole con barattoli
cols = ["glass", "green", "paper", "glass", "yellow", "glass", "green"]
for sh in (1.3, 1.8, 2.3):
    B((3.0, sh, 4.45), (1.9, 0.03, 0.3), "steel", 0.004)
    for bx in (2.1, 3.9): B((bx, sh - 0.06, 4.45), (0.03, 0.1, 0.28), "steel", 0.003)
    for k in range(7):
        x = 2.2 + k * 0.26
        C((x, sh + 0.1, 4.45), 0.05, 0.16, cols[k], 'Z', 12, 0.004)
        C((x, sh + 0.19, 4.45), 0.052, 0.025, "dark", 'Z', 12)
        B((x, sh + 0.09, 4.4), (0.06, 0.05, 0.004), "paper")
# fogli a terra
rnd = random.Random(295)
for k in range(12):
    B((rnd.uniform(-3, 3), 0.011, rnd.uniform(-4, 4)), (0.21, 0.005, 0.3), "paper", 0.0, rnd.random() * 6.28)
# sgabello rovesciato
C((-2.3, 0.2, 1.2), 0.17, 0.04, "dark", 'Z', 14, 0.006)
for a in range(3):
    ang = a * 2.094 + 0.4
    B((-2.3 + 0.1 * math.cos(ang), 0.36, 1.2 + 0.1 * math.sin(ang)), (0.025, 0.3, 0.025), "steel", 0.003, 0.0)
C((-2.3, 0.12, 1.2), 0.02, 0.4, "steel", 'Z', 6)
C((-2.3, 0.3, 1.2), 0.15, 0.015, "steel", 'Z', 14)
# becher rotto con schegge
C((-1.5, 0.05, 0.5), 0.04, 0.1, "glass", 'Z', 10)
for k in range(5):
    B((-1.5 + 0.06 * math.cos(k * 1.3), 0.004, 0.5 + 0.06 * math.sin(k * 1.3)), (0.03, 0.003, 0.02), "glass", 0.0, k * 1.1)
# neon a soffitto con staffe
for k in range(2):
    z = -1.8 + k * 3.6
    B((0, 2.93, z), (0.1, 0.05, 1.8), "led", 0.006)
    B((0, 2.96, z), (0.14, 0.02, 1.84), "steel", 0.003)
    for dz in (-0.7, 0.7): B((0, 2.98, z + dz), (0.05, 0.04, 0.05), "steel")
export("lab2_extras")
