"""Interno del camper laboratorio (convoy.gd _camper, ordine di Jerry 25/12): monitor di parete con righe di dati, armadietti con serratura e cerniere, tre bombole con valvola e cinghie,
tavolo di lavoro e sgabello, cavi e ciabatta, estintore con manichetta, centrifuga con coperchio, portaprovette, lavagna con appunti, kit di pronto soccorso, casse, LED a soffitto.
Origine = radice del camper (coordinate Godot x,y,z -> Blender x,-z,y).
blender --background --python tools/blender/camper_interior.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("white", (0.82, 0.83, 0.82), 0.4, 0.1); mat("grey", (0.32, 0.34, 0.35), 0.55, 0.3); mat("lgrey", (0.62, 0.64, 0.64), 0.5, 0.2)
mat("blue", (0.1, 0.25, 0.6), 0.5, 0.1); mat("green", (0.1, 0.45, 0.2), 0.5, 0.1); mat("orange", (0.9, 0.38, 0.05), 0.5, 0.0)
mat("paper", (0.72, 0.69, 0.6), 0.95, 0.0); mat("tube", (0.75, 0.9, 0.8), 0.15, 0.1)
mat("screen", (0.0, 0.0, 0.0), 0.4, 0.0, (0.35, 0.75, 1.0), 1.4); mat("screen_g", (0.0, 0.0, 0.0), 0.4, 0.0, (0.3, 1.0, 0.5), 1.4)
def P(x, y, z): return (x, -z, y)
def S(x, y, z): return (x, z, y)
def B(c, s, key, bev=0.0, ry=0.0, rz=0.0): return box(P(*c), S(*s), key, bev, ry, rz)
def C(c, r, ln, key, ax='Y', seg=14, bev=0.0):
    a = {'Y': 'Z', 'Z': 'Y', 'X': 'X'}[ax]
    return cyl(P(*c), r, ln, key, a, seg, bev)

# monitor a parete con righe di dati, base e tastiere (x=-1.15)
for z in (-2.4, -1.3):
    B((-1.15, 1.35, z), (0.04, 0.4, 0.62), "dark", 0.012)
    B((-1.12, 1.35, z), (0.012, 0.35, 0.56), "screen_g" if z < -2.0 else "screen", 0.004)
    for r in range(5):
        B((-1.105, 1.22 + r * 0.07, z - 0.1 + (r % 2) * 0.05), (0.004, 0.012, 0.3 - (r % 3) * 0.06), "white")
    B((-1.1, 1.0, z), (0.1, 0.1, 0.1), "dark", 0.01)
    B((-0.78, 0.96, z), (0.18, 0.015, 0.42), "grey", 0.004)
    for k in range(5):
        B((-0.78, 0.972, z - 0.17 + k * 0.085), (0.15, 0.008, 0.06), "dark")
    C((-1.13, 1.15, z), 0.012, 0.06, "steel", 'Y', 8)
# armadietti sul lato porta con serratura, cerniere, feritoie
for z in (-3.1, -2.5):
    B((1.0, 0.95, z), (0.55, 1.9, 0.6), "olive", 0.015)
    B((0.725, 0.95, z), (0.01, 1.84, 0.54), "dark")
    B((0.718, 0.95, z), (0.012, 1.78, 0.5), "olive", 0.006)
    for k in range(5):
        B((0.711, 1.62 + k * 0.035, z), (0.006, 0.014, 0.3), "dark")
    B((0.712, 1.1, z + 0.18), (0.02, 0.1, 0.05), "steel", 0.004)
    C((0.7, 1.1, z + 0.18), 0.012, 0.03, "brass", 'X', 8)
    for hy in (0.35, 1.5):
        C((0.716, hy, z - 0.26), 0.01, 0.12, "steel", 'Y', 6)
    B((1.0, 1.91, z), (0.57, 0.02, 0.62), "dark", 0.006)
# bombole di gas con valvola, volantino, cinghie e staffa
for k in range(3):
    colk = ["green", "blue", "red"][k]
    gx = 0.45 + k * 0.28
    C((gx, 0.55, -3.28), 0.115, 1.1, colk, 'Z', 20, 0.01)
    C((gx, 1.2, -3.28), 0.075, 0.16, colk, 'Z', 16)
    C((gx, 1.31, -3.28), 0.03, 0.12, "steel", 'Z', 10)
    B((gx, 1.36, -3.28), (0.1, 0.04, 0.03), "steel", 0.004)
    C((gx + 0.05, 1.31, -3.28), 0.015, 0.06, "brass", 'X', 8)
    C((gx, 0.03, -3.28), 0.13, 0.06, "dark", 'Z', 18)
B((0.73, 0.95, -3.28), (0.9, 0.05, 0.26), "dark", 0.012)
for y in (0.5, 0.95):
    B((0.73, y, -3.28), (0.9, 0.04, 0.27), "rubber", 0.008)
    B((0.73, y, -3.41), (0.9, 0.05, 0.02), "steel", 0.004)
# tavolo di lavoro con ripiano, gambe e traversa, sgabello
B((0.3, 0.72, 3.0), (0.9, 0.05, 0.55), "wood", 0.01)
B((0.3, 0.66, 3.0), (0.84, 0.05, 0.5), "dark", 0.006)
for sx in (-0.4, 0.4):
    for sz in (-0.22, 0.22):
        C((0.3 + sx, 0.35, 3.0 + sz), 0.025, 0.7, "steel", 'Z', 8)
B((0.3, 0.2, 3.22), (0.8, 0.025, 0.03), "steel", 0.003); B((0.3, 0.2, 2.78), (0.8, 0.025, 0.03), "steel", 0.003)
C((0.3, 0.38, 2.3), 0.17, 0.04, "dark", 'Z', 18, 0.008)
for a in range(3):
    ang = a * 2.094
    C((0.3 + 0.12 * math.cos(ang), 0.18, 2.3 + 0.12 * math.sin(ang)), 0.015, 0.36, "steel", 'Z', 6)
C((0.3, 0.2, 2.3), 0.05, 0.36, "steel", 'Z', 8)
C((0.3, 0.41, 2.3), 0.15, 0.04, "leather", 'Z', 18, 0.01)
# cavi a terra, ciabatta con spie
C((-0.2, 0.025, 0.3), 0.018, 5.0, "dark", 'Z', 6)
C((0.1, 0.025, -0.6), 0.015, 4.0, "dark", 'Z', 6)
B((-0.35, 0.03, 3.2), (0.3, 0.05, 0.08), "white", 0.01)
for k in range(3):
    B((-0.45 + k * 0.1, 0.057, 3.2), (0.03, 0.006, 0.03), "dark")
B((-0.27, 0.057, 3.2), (0.025, 0.006, 0.025), "sr")
for zz in (-1.5, 0.2, 1.8):
    B((-0.2 + (zz == 0.2) * 0.0, 0.03, zz), (0.05, 0.03, 0.05), "dark", 0.004)
# estintore con manichetta e supporto
C((1.05, 0.28, 1.2), 0.08, 0.56, "red", 'Z', 16, 0.012)
C((1.05, 0.58, 1.2), 0.035, 0.06, "steel", 'Z', 10)
B((1.05, 0.62, 1.2), (0.08, 0.04, 0.1), "dark", 0.008)
C((1.1, 0.5, 1.2), 0.012, 0.18, "dark", 'Z', 6)
B((1.19, 0.4, 1.2), (0.02, 0.05, 0.18), "steel", 0.004)
C((1.05, 0.46, 1.2), 0.09, 0.03, "dark", 'Z', 16)
# centrifuga con coperchio e display
C((-0.85, 0.99, 2.05), 0.19, 0.06, "lgrey", 'Z', 24, 0.006)
C((-0.85, 1.1, 2.05), 0.185, 0.22, "lgrey", 'Z', 24, 0.01)
C((-0.85, 1.235, 2.05), 0.16, 0.04, "dark", 'Z', 24, 0.008)
C((-0.85, 1.26, 2.05), 0.025, 0.03, "steel", 'Z', 8)
B((-0.68, 1.0, 2.05), (0.03, 0.06, 0.1), "screen_g", 0.004)
B((-0.67, 1.1, 2.05), (0.02, 0.03, 0.03), "sr")
# portaprovette
B((-0.9, 0.975, -0.95), (0.3, 0.04, 0.12), "dark", 0.006)
cols = ["red", "blue", "yellow", "green", "orange", "white"]
for i in range(6):
    C((-0.92, 1.03, -1.06 + i * 0.045), 0.012, 0.1, "tube", 'Z', 8)
    C((-0.92, 1.085, -1.06 + i * 0.045), 0.013, 0.02, cols[i], 'Z', 8)
# lavagnetta con appunti, mensola e pennarello
B((-1.2, 1.75, 0.4), (0.03, 0.62, 0.95), "white", 0.006)
B((-1.18, 1.75, 0.4), (0.01, 0.58, 0.9), "paper", 0.003)
for i in range(4):
    B((-1.17, 1.9 - i * 0.12, 0.25 + (i % 2) * 0.12), (0.005, 0.015, 0.4 - (i % 3) * 0.08), "blue" if i % 2 == 0 else "dark")
B((-1.16, 1.4, 0.4), (0.04, 0.02, 0.9), "steel", 0.004)
C((-1.15, 1.425, 0.1), 0.007, 0.12, "red", 'Y', 6)
# kit di primo soccorso con croce verde
B((1.19, 1.5, -1.0), (0.06, 0.26, 0.34), "white", 0.01)
B((1.16, 1.5, -1.0), (0.01, 0.16, 0.05), "green"); B((1.16, 1.5, -1.0), (0.01, 0.05, 0.16), "green")
B((1.19, 1.64, -1.0), (0.04, 0.03, 0.12), "steel", 0.004)
# casse di campioni
B((1.0, 0.18, -1.7), (0.6, 0.36, 0.45), "olive", 0.02)
B((1.0, 0.5, -1.7), (0.5, 0.26, 0.4), "orange", 0.02)
for dz in (-0.14, 0.14):
    B((1.0, 0.33, -1.7 + dz), (0.62, 0.025, 0.03), "steel", 0.003)
B((0.69, 0.3, -1.7), (0.02, 0.05, 0.12), "steel", 0.004)
B((0.8, 0.5, -1.7), (0.02, 0.05, 0.1), "dark", 0.004)
# rivestimento interno caldo e pavimento in gomma
B((-1.225, 1.45, 0), (0.02, 2.8, 6.76), "inner")
B((0, 2.92, 0), (2.5, 0.02, 6.76), "inner")
B((0, 1.45, -3.32), (2.5, 2.8, 0.02), "inner"); B((0, 1.45, 3.32), (2.5, 2.8, 0.02), "inner")
B((1.225, 1.45, -1.75), (0.02, 2.8, 3.0), "inner"); B((1.225, 1.45, 2.6), (0.02, 2.8, 1.6), "inner")
B((0, 0.055, 0), (2.4, 0.02, 6.7), "rubber")
for z in (-2.2, 0.0, 2.2):
    B((0, 2.82, z), (0.12, 0.04, 1.2), "led", 0.008)
    B((0, 2.84, z), (0.2, 0.02, 1.3), "dark")
export("camper_interior")
