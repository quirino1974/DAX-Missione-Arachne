"""Scrivania doppia del laboratorio 1 (righe 350/351): piano in legno con bordo, fianchi a pannello, cassettiera, due monitor CRT con tastiera, pila di fogli, sedia girevole a cinque razze con
rotelle. Larghezza 2,0 m lungo X di Blender, profondita' 0,8; operatore verso -Y (con yaw -PI/2 in Godot guarda -X). Origine a terra al centro del piano.
blender --background --python tools/blender/lab_desk2.py"""
import os, math, random
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("beige", (0.6, 0.56, 0.45), 0.6, 0.0); mat("grey", (0.3, 0.32, 0.31), 0.55, 0.3); mat("olive", (0.2, 0.26, 0.17), 0.45, 0.3); mat("paper", (0.8, 0.78, 0.7), 0.9, 0.0)
mat("glass", (0.01, 0.015, 0.012), 0.15, 0.0)
box((0, 0, 0.745), (2.0, 0.8, 0.045), "wood", 0.008)
box((0, -0.4, 0.78), (2.0, 0.02, 0.03), "wood", 0.004)
for sx in (-0.95, 0.95): box((sx, 0, 0.36), (0.05, 0.72, 0.72), "grey", 0.005)
box((0, 0.34, 0.45), (1.86, 0.03, 0.5), "grey", 0.004)                                  # pannello posteriore
box((0.0, 0.05, 0.5), (0.7, 0.9 * 0.0 + 0.7, 0.3), "olive", 0.008)                       # cassettiera sotto il piano
for k in range(3):
    box((0.0, -0.31, 0.38 + k * 0.1), (0.6, 0.01, 0.08), "olive", 0.003)
    box((0.0, -0.32, 0.38 + k * 0.1), (0.14, 0.012, 0.015), "steel")
for mz in (-0.4, 0.45):
    box((mz, 0.12, 0.985), (0.42, 0.42, 0.38), "beige", 0.02)                           # corpo CRT
    box((mz, -0.1, 0.985), (0.4, 0.04, 0.36), "beige", 0.012)                           # cornice
    box((mz, -0.121, 0.985), (0.32, 0.004, 0.28), "glass")                              # vetro
    box((mz, 0.3, 0.985), (0.28, 0.15, 0.26), "beige", 0.015)
    cyl((mz, 0.05, 0.80), 0.1, 0.02, "beige", 'Z', 16)
    box((mz + 0.15, -0.123, 0.86), (0.02, 0.006, 0.012), "sg")
    box((mz, -0.25, 0.775), (0.42, 0.16, 0.025), "beige", 0.005)                          # tastiera
    for r in range(3):
        for k in range(10): box((mz - 0.18 + k * 0.04, -0.3 + r * 0.04, 0.79), (0.03, 0.03, 0.008), "dark")
random.seed(5)
for k in range(4): box((0.05 + 0.005 * k, 0.1, 0.77 + 0.004 * k), (0.22, 0.3, 0.004), "paper", 0.0, 0.0, random.uniform(-0.35, 0.35))
# sedia girevole davanti alla scrivania (operatore a -Y)
cx, cy = 0.0, -0.95
box((cx, cy, 0.5), (0.44, 0.42, 0.06), "dark", 0.02)                                       # seduta
box((cx, cy - 0.22, 0.8), (0.42, 0.05, 0.5), "dark", 0.02)                                 # schienale
box((cx, cy - 0.17, 0.62), (0.05, 0.06, 0.2), "grey")                                       # montante dello schienale
cyl((cx, cy, 0.3), 0.025, 0.36, "steel", 'Z', 8)                                            # colonna
for a in range(5):
    ang = a * 2 * math.pi / 5
    bx, by = cx + math.cos(ang) * 0.12, cy + math.sin(ang) * 0.12
    box((bx, by, 0.1), (0.26, 0.04, 0.03), "grey", 0.004, 0.0, ang)                        # razza
    cyl((cx + math.cos(ang) * 0.25, cy + math.sin(ang) * 0.25, 0.04), 0.025, 0.04, "rubber", 'Z', 8)  # rotella
export("lab_desk2")
