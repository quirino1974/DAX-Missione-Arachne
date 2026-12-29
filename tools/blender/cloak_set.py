"""Arredi del guardaroba (convoy.gd _cloakroom): asta appendiabiti con staffe e grucce, panca a doghe con ripiano, stivali, camice accartocciato, secchio con manico, cassetta con chiusure,
elmetto, fogli sparsi, due borse. Origine = angolo ovest della stanza (x1) alla quota zc: Godot (x-x1, y, z-zc) -> Blender (x,-z,y).
blender --background --python tools/blender/cloak_set.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("white", (0.82, 0.83, 0.82), 0.6, 0.0); mat("paper", (0.72, 0.69, 0.6), 0.95, 0.0)
def P(x, y, z): return (x, -z, y)
def S(x, y, z): return (x, z, y)
def B(c, s, key, bev=0.0, yaw=0.0): return box(P(*c), S(*s), key, bev, 0.0, yaw)
def C(c, r, ln, key, ax='Z', seg=14, bev=0.0):
    return cyl(P(*c), r, ln, key, {'Y': 'Z', 'Z': 'Y', 'X': 'X'}[ax] if False else ax, seg, bev)
# asta appendiabiti a x=0.25, z da -0.6 a 1.6, quota 1.85, con staffe al muro e tappi
cyl(P(0.25, 1.85, 0.5), 0.025, 2.2, "steel", 'Y', 10)
for z in (-0.5, 0.5, 1.5):
    B((0.12, 1.85, z), (0.28, 0.05, 0.05), "steel", 0.004)
    B((0.0, 1.85, z), (0.03, 0.12, 0.1), "steel", 0.004)
for z in (-0.6, 1.6):
    cyl(P(0.25, 1.85, z), 0.032, 0.03, "dark", 'Y', 10)
# panca: due doghe, quattro gambe a U, ripiano inferiore
for dz in (-0.1, 0.1):
    B((2.2, 0.25, 1.55 + dz), (2.2, 0.05, 0.17), "wood", 0.008)
for bx in (-0.9, 0.9):
    B((2.2 + bx, 0.12, 1.55 - 0.15), (0.05, 0.24, 0.04), "dark", 0.004)
    B((2.2 + bx, 0.12, 1.55 + 0.15), (0.05, 0.24, 0.04), "dark", 0.004)
    B((2.2 + bx, 0.22, 1.55), (0.05, 0.04, 0.34), "dark", 0.004)
B((2.2, 0.08, 1.55), (1.9, 0.025, 0.32), "wood", 0.004)
# stivali: suola, tomaia, gambale
for sk in range(3):
    bx, bz, yw = 0.95 + 0.13 * sk, -0.3 + 0.3 * sk, 0.4 * sk
    B((bx, 0.02, bz), (0.12, 0.04, 0.3), "rubber", 0.01, yw)
    B((bx, 0.07, bz - 0.03), (0.11, 0.07, 0.22), "dark", 0.02, yw)
    B((bx, 0.15, bz - 0.07), (0.1, 0.16, 0.1), "dark", 0.015, yw)
for (bx, bz, yw) in ((1.5, -1.1, 0.6), (1.68, -1.0, -0.2)):
    B((bx, 0.02, bz), (0.12, 0.04, 0.3), "rubber", 0.01, yw)
    B((bx, 0.07, bz - 0.03), (0.11, 0.07, 0.22), "dark", 0.02, yw)
    B((bx, 0.15, bz - 0.07), (0.1, 0.16, 0.1), "dark", 0.015, yw)
# camice accartocciato: lembi sovrapposti
for (dx, dz, sx, sz, h, yw) in ((2.2, -0.6, 0.7, 0.5, 0.035, 0.5), (2.35, -0.5, 0.4, 0.3, 0.07, -0.3), (2.05, -0.75, 0.3, 0.25, 0.05, 1.0), (2.5, -0.72, 0.25, 0.2, 0.04, 0.2)):
    B((dx, h / 2, dz), (sx, h, sz), "white", 0.02, yw)
# secchio con orlo e manico
cyl(P(3.3, 0.15, -1.2), 0.15, 0.3, "steel", 'Z', 18, 0.008)
cyl(P(3.3, 0.3, -1.2), 0.16, 0.02, "steel", 'Z', 18)
cyl(P(3.3, 0.02, -1.2), 0.14, 0.03, "dark", 'Z', 18)
for a in range(10):
    ang = -1.3 + a * 0.29
    B((3.3 + 0.16 * math.sin(ang) * 0.0 + 0.17 * math.cos(ang), 0.3 + 0.17 * math.sin(ang) * 0.0 + 0.13 * math.sin(ang) + 0.1, -1.2), (0.012, 0.012, 0.012), "steel")
# cassetta degli attrezzi gialla con coperchio e chiusure
B((3.2, 0.1, 0.5), (0.45, 0.2, 0.3), "yellow", 0.02, 0.3)
B((3.2, 0.21, 0.5), (0.47, 0.025, 0.32), "yellow", 0.01, 0.3)
for sg in (-0.12, 0.12):
    B((3.2 + sg * math.cos(0.3) + 0.0, 0.14, 0.5 - sg * math.sin(0.3) + 0.155), (0.03, 0.05, 0.015), "steel", 0.003, 0.3)
B((3.2, 0.235, 0.5), (0.2, 0.025, 0.04), "dark", 0.006, 0.3)
# elmetto: calotta, tesa, nervatura
cyl(P(3.55, 0.08, 1.2), 0.12, 0.16, "khaki", 'Z', 20, 0.03)
cyl(P(3.55, 0.17, 1.2), 0.085, 0.04, "khaki", 'Z', 16, 0.015)
cyl(P(3.55, 0.025, 1.2), 0.15, 0.015, "khaki", 'Z', 20)
B((3.55, 0.2, 1.2), (0.02, 0.03, 0.2), "khaki", 0.004)
# fogli sparsi
for (dx, dz, sx, sz, yw) in ((0.7, 0.9, 0.3, 0.4, 0.4), (0.9, 1.2, 0.28, 0.36, -0.5), (3.0, 1.0, 0.26, 0.34, 0.9), (1.2, 0.2, 0.22, 0.3, 1.9)):
    B((dx, 0.012, dz), (sx, 0.004, sz), "paper", 0.0, yw)
export("cloak_set")
