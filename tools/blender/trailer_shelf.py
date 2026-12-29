"""Scaffalatura del container campioni (righe 350/351): montanti forati, ripiani con bordo anti-caduta e fermi, 24 contenitori di campioni colorati con coperchio, maniglia ed etichetta.
Lunga 5,7 m; fronte verso -Y di Blender (con yaw PI/2 in Godot guarda +X). blender --background --python tools/blender/trailer_shelf.py"""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.32, 0.34, 0.35), 0.55, 0.4); mat("orange", (0.75, 0.3, 0.04), 0.55, 0.0); mat("blue", (0.08, 0.22, 0.6), 0.55, 0.0)
mat("white", (0.8, 0.8, 0.77), 0.55, 0.0); mat("paper", (0.85, 0.83, 0.74), 0.9, 0.0)
for z in (-2.8, -1.4, 0.0, 1.4, 2.8):
    bx = -z
    for sy in (-0.24, 0.24):
        box((bx, sy, 1.2), (0.05, 0.04, 2.3), "steel", 0.004)                      # montanti a L
    box((bx, 0.0, 0.03), (0.07, 0.52, 0.03), "steel", 0.003)                         # piedini
    for hz in (0.6, 1.2, 1.8):
        cyl((bx, -0.24, hz), 0.012, 0.045, "dark", 'Y', 8)                           # forature
for y in (0.45, 1.05, 1.65, 2.25):
    box((0, 0, y), (5.7, 0.5, 0.035), "grey", 0.004)
    box((0, -0.25, y + 0.03), (5.7, 0.012, 0.06), "grey", 0.003)                     # bordo anti-caduta
    box((0, 0.25, y + 0.07), (5.7, 0.012, 0.14), "grey", 0.003)
    for i in range(6):
        z = -2.5 + i * 1.0 + (y * 3.0 - math.floor(y * 3.0)) * 0.3
        col = ["orange", "yellow", "blue", "white"][(i + int(y * 4.0)) % 4]
        bx = -z
        box((bx, 0.0, y + 0.19), (0.42, 0.36, 0.3), col, 0.02)                       # corpo
        box((bx, 0.0, y + 0.35), (0.44, 0.38, 0.035), col, 0.012)                    # coperchio
        box((bx, -0.186, y + 0.2), (0.2, 0.006, 0.1), "paper")                       # etichetta
        box((bx, -0.19, y + 0.205), (0.15, 0.004, 0.012), "dark")
        box((bx, -0.19, y + 0.17), (0.1, 0.004, 0.01), "dark")
        box((bx, -0.2, y + 0.3), (0.12, 0.03, 0.015), "dark", 0.004)                 # maniglia
export("trailer_shelf")
