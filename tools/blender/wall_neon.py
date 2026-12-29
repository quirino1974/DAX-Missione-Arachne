"""Neon a muro su staffe (convoy.gd _wall_neon, _wall_neon_static): piastra di fondo con bordi piegati, tubo (mesh 'tube', materiale animato dal codice), due staffe a L con viti, tappi alle estremita,
cavo di alimentazione. Lunghezza 1,2 m lungo Z Godot (scalata dal codice), muro dalla parte +X; origine al centro del tubo.
blender --background --python tools/blender/wall_neon.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("tube", (0.7, 0.72, 0.75), 0.3, 0.0)
def P(x, y, z): return (x, -z, y)
def S(x, y, z): return (x, z, y)
def B(c, s, key, bev=0.0, yaw=0.0): return box(P(*c), S(*s), key, bev, 0.0, yaw)
L = 1.2
B((0.05, 0, 0), (0.05, 0.12, L + 0.1), "dark", 0.004)
for sy in (-1, 1): B((0.02, sy * 0.058, 0), (0.025, 0.008, L + 0.1), "dark", 0.002)
cyl(P(0, 0, 0), 0.032, L, "tube", 'Y', 14)
for cs in (-0.4, 0.4):
    B((0.12, 0, cs * L), (0.14, 0.05, 0.05), "steel", 0.004)
    B((0.18, 0, cs * L), (0.03, 0.14, 0.07), "steel", 0.004)
    cyl(P(0.19, 0.05, cs * L), 0.008, 0.02, "steel", 'X', 6); cyl(P(0.19, -0.05, cs * L), 0.008, 0.02, "steel", 'X', 6)
for e in (-1, 1):
    cyl(P(0, 0, e * (L / 2 + 0.015)), 0.036, 0.03, "dark", 'Y', 12)
cyl(P(0.05, 0.0, L / 2 + 0.12), 0.007, 0.2, "dark", 'Y', 6)
export("wall_neon")
