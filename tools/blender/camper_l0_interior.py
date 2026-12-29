"""Interno del camper del campo (livello 0, gear.gd camper_level0): pavimento con passatoia, cofani dei passaruota rivestiti, cuccetta a castello con tenda e cuscini, cucinino con lavello, fornelli e pensili,
tavolino ribaltabile con due sgabelli, banco lungo il lato sinistro con due monitor e due armadietti, cassetta ruggine, stivali, luci LED a soffitto. Origine al centro del camper a terra, porta sul lato +X, fronte
(cucinino) verso +Z Godot. Coordinate Godot (x, y, z) -> Blender (x, -z, y). blender --background --python tools/blender/camper_l0_interior.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
for n, c, r, m, em, es in [("grey", (0.32, 0.34, 0.35), 0.55, 0.3, None, 0.0), ("lining", (0.17, 0.18, 0.17), 0.85, 0.0, None, 0.0), ("wood", (0.4, 0.28, 0.16), 0.8, 0.0, None, 0.0),
        ("blue", (0.08, 0.2, 0.5), 0.8, 0.0, None, 0.0), ("khaki", (0.42, 0.4, 0.26), 0.85, 0.0, None, 0.0), ("rust", (0.42, 0.2, 0.1), 0.8, 0.2, None, 0.0),
        ("led", (0.9, 0.9, 0.85), 0.3, 0.0, (1.0, 0.95, 0.85), 2.0), ("screen", (0.0, 0.0, 0.0), 0.4, 0.0, (0.2, 0.55, 1.0), 1.6), ("screen_g", (0.0, 0.0, 0.0), 0.4, 0.0, (0.2, 1.0, 0.4), 1.6),
        ("lgrey", (0.62, 0.64, 0.64), 0.5, 0.2, None, 0.0), ("white", (0.82, 0.83, 0.82), 0.4, 0.1, None, 0.0)]:
    if n not in MATS:
        mat(n, c, r, m, em, es) if em else mat(n, c, r, m)
def gb(c, s, key, bev=0.0, yaw=0.0): box((c[0], -c[2], c[1]), (s[0], s[2], s[1]), key, bev, 0.0, yaw)
def gc(c, r, l, key, seg=10): cyl((c[0], -c[2], c[1]), r, l, key, 'Z', seg)
gb((0, 0.07, 0), (2.56, 0.05, 6.9), "dark")
gb((0, 0.1, 0), (0.7, 0.01, 6.4), "rubber")
for sx in (-1.0, 1.0):
    gb((sx * 1.14, 0.5, -1.78), (0.22, 1.0, 1.95), "lining")
    gb((sx * 1.14, 1.01, -1.78), (0.24, 0.03, 1.97), "dark")
for y, k in ((0.52, "olive"), (1.42, "khaki")):
    gb((0.62, y - 0.07, -3.0), (0.95, 0.06, 0.55), "steel")
    gb((0.62, y, -3.0), (0.9, 0.1, 0.5), k, 0.03)
    gb((0.62, y + 0.08, -3.22), (0.5, 0.08, 0.16), "white", 0.03)
for pz in (-3.3, -2.7):
    for px in (0.2, 1.05): gb((px, 0.9, pz), (0.04, 1.8, 0.04), "steel")
gb((0.62, 1.9, -3.0), (0.9, 0.03, 0.62), "steel")
gb((0.6, 1.1, -2.35), (0.9, 1.7, 0.03), "blue")
gb((0.7, 0.45, 3.0), (1.0, 0.9, 0.55), "wood")
gb((0.7, 0.92, 3.0), (1.04, 0.05, 0.58), "steel")
gb((0.45, 0.945, 3.0), (0.35, 0.02, 0.38), "dark")
cyl((0.45, -3.2, 1.08), 0.012, 0.28, "steel", 'Z', 6)
gc((0.95, 0.955, 2.9), 0.06, 0.02, "dark"); 
cyl((0.95, -2.9, 0.955), 0.06, 0.02, "dark", 'Z', 10); cyl((0.95, -3.1, 0.955), 0.06, 0.02, "dark", 'Z', 10)
gb((0.7, 1.9, 3.1), (1.0, 0.55, 0.35), "grey")
for k in range(2):
    gb((0.45 + k * 0.5, 0.45, 2.72), (0.42, 0.7, 0.02), "olive")
    gb((0.45 + k * 0.5, 1.9, 2.92), (0.42, 0.5, 0.02), "olive")
gb((1.1, 0.78, -0.3), (0.45, 0.04, 0.8), "wood")
gb((1.15, 0.38, -0.3), (0.04, 0.78, 0.04), "steel")
for sz in (-0.9, 0.3):
    cyl((0.55, -sz, 0.22), 0.15, 0.04, "dark", 'Z', 10)
    cyl((0.55, -sz, 0.1), 0.025, 0.22, "steel", 'Z', 6)
gb((0, 2.92, -1.0), (0.12, 0.04, 1.4), "led")
gb((0, 2.92, 1.8), (0.12, 0.04, 1.4), "led")
gb((0.9, 0.17, 1.9), (0.45, 0.28, 0.35), "rust")
gb((-0.2, 0.15, 2.0), (0.12, 0.2, 0.28), "dark", 0.03, 0.4)
gb((-0.95, 0.45, -0.3), (0.7, 0.9, 5.6), "lgrey", 0.02)
gb((-0.95, 0.93, -0.3), (0.74, 0.05, 5.64), "dark", 0.01)
for z in (-2.4, -1.3):
    gb((-1.15, 1.35, z), (0.04, 0.4, 0.62), "dark", 0.015)
    gb((-1.12, 1.35, z), (0.012, 0.35, 0.56), "screen_g" if z < -2.0 else "screen", 0.005)
for z in (1.8, 2.7): gb((-1.05, 1.0, z), (0.3, 2.0, 0.8), "grey", 0.02)
export("camper_l0_interior")
