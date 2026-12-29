"""Cabina del posto di controllo (424.10, img 38): pedana a lamiera, fiancate con montanti e bulloni, tetto con travi e canalina, vetrata frontale con cornici e montanti,
fascia con targa, banco olive con pannelli, zoccolo, cassetti e maniglie, mensola. 8,0 x 2,3 m, origine al centro a terra, fronte vetrato verso +Y blender (-Z Godot).
blender --background --python tools/blender/control_post.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.3, 0.32, 0.31), 0.5, 0.5); mat("hazard", (0.85, 0.65, 0.05), 0.5, 0.2); mat("panel", (0.17, 0.21, 0.14), 0.5, 0.3)
W, D = 8.0, 2.3
# pedana con bordo, lamiera striata e fascia di sicurezza davanti
box((0, 0, 0.07), (W, D, 0.14), "dark", 0.02)
box((0, 0, 0.152), (W - 0.1, D - 0.1, 0.012), "grey")
for k in range(int(W / 0.25)): box((-W / 2 + 0.2 + k * 0.25, 0, 0.162), (0.03, D - 0.2, 0.008), "steel")
box((0, D / 2 - 0.12, 0.158), (W - 0.2, 0.18, 0.01), "hazard")
for k in range(int(W / 0.3)): box((-W / 2 + 0.2 + k * 0.3, D / 2 - 0.12, 0.164), (0.1, 0.18, 0.006), "dark", ry=0, rz=0.6)
# fiancate: lamiera, montanti, correnti e bulloni
for sx in (-1, 1):
    box((sx * (W / 2 - 0.05), 0, 1.5), (0.1, D, 2.7), "grey", 0.01)
    for yy in (-0.9, -0.3, 0.3, 0.9): box((sx * (W / 2 + 0.01), yy, 1.5), (0.04, 0.07, 2.6), "steel", 0.008)
    for zz in (0.4, 1.4, 2.4): box((sx * (W / 2 + 0.01), 0, zz), (0.04, D, 0.07), "steel", 0.008)
    for yy in (-0.9, -0.3, 0.3, 0.9):
        for zz in (0.4, 1.0, 1.7, 2.4): cyl((sx * (W / 2 + 0.04), yy, zz), 0.014, 0.02, "dark", 'X', 6)
# tetto: lastra, travi, canalina portacavi, sede della lampada
box((0, 0, 2.85), (W + 0.2, D + 0.1, 0.1), "grey", 0.015)
for k in range(9): box((-W / 2 + 0.3 + k * 0.92, 0, 2.78), (0.08, D, 0.06), "steel", 0.008)
box((0, -0.3, 2.74), (W - 0.4, 0.3, 0.05), "dark", 0.01)
for k in range(24): box((-W / 2 + 0.35 + k * 0.33, -0.3, 2.745), (0.012, 0.3, 0.05), "steel")
box((0, 0, 2.7), (0.5, 0.25, 0.06), "steel", 0.02)
# fronte: zoccoli pieni, cornici di vetrata, trave alta
for sgn in (-1, 1):
    x0 = sgn * (W / 2 - 1.35)
    box((x0, D / 2, 0.55), (2.55, 0.06, 1.0), "grey", 0.01)
    for k in range(3): box((x0 - 0.8 + k * 0.8, D / 2 + 0.035, 0.55), (0.03, 0.02, 0.9), "dark")
    for k in range(5):
        for zz in (0.15, 0.95): cyl((x0 - 1.0 + k * 0.5, D / 2 + 0.04, zz + 0.05), 0.012, 0.02, "steel", 'Y', 6)
    box((x0, D / 2, 1.07), (2.6, 0.08, 0.07), "steel", 0.01); box((x0, D / 2, 2.07), (2.6, 0.08, 0.07), "steel", 0.01)
    for dx in (-1.3, 0, 1.3): box((x0 + dx, D / 2, 1.57), (0.07, 0.08, 1.0), "steel", 0.01)
box((0, D / 2, 2.47), (W - 0.1, 0.07, 0.7), "grey", 0.015)
box((0, D / 2 + 0.04, 2.16), (W - 0.1, 0.05, 0.06), "steel", 0.01)
for dx in (-1.45, 1.45): box((dx, D / 2, 1.55), (0.1, 0.1, 1.5), "steel", 0.01)
# banco: corpo olive a pannelli, zoccolo, piano a bordo, cassetti con maniglie
cy = -D / 2 + 0.55
box((0, cy, 0.6), (5.6, 0.8, 0.96), "olive", 0.015)
box((0, cy + 0.38, 0.09), (5.55, 0.06, 0.12), "dark")
box((0, cy, 1.14), (5.74, 0.88, 0.05), "dark", 0.015)
box((0, cy + 0.44, 1.15), (5.7, 0.02, 0.06), "steel")
for k in range(7):
    px = -2.4 + k * 0.8
    box((px, cy + 0.405, 0.62), (0.74, 0.02, 0.8), "panel", 0.01)
    if k % 2 == 0:
        box((px, cy + 0.42, 0.85), (0.5, 0.02, 0.012), "steel"); box((px, cy + 0.425, 0.8), (0.12, 0.03, 0.02), "steel", 0.005)
    else:
        for h in (0.35, 0.65): box((px, cy + 0.42, h), (0.3, 0.02, 0.2), "dark", 0.005)
    box((px - 0.4, cy + 0.41, 0.62), (0.02, 0.02, 0.8), "dark")
for sx in (-1, 1):
    box((sx * 2.9, cy, 0.6), (0.04, 0.82, 0.96), "dark", 0.01)
# mensola con barattoli di cavi alle spalle e fascio sul retro
box((0, -D / 2 + 0.08, 1.6), (6.0, 0.14, 0.04), "steel", 0.008)
for k in range(6): box((-2.75 + k * 1.1, -D / 2 + 0.08, 1.45), (0.04, 0.12, 0.28), "steel")
export("control_post")
