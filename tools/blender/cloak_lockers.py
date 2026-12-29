"""Armadietti del guardaroba (righe 350/351): sette posti, passo 0,45 m, quelli 1, 3, 4 e 6 aperti con camice o giacca appesi alla stanga, cappello sul ripiano e scarpe sul fondo; gli altri
chiusi con feritoie, maniglia e serratura. Fila lungo +X, fronte verso -Y. Origine a terra al centro del primo posto. blender --background --python tools/blender/cloak_lockers.py"""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("olive", (0.2, 0.26, 0.17), 0.45, 0.3); mat("inside", (0.1, 0.12, 0.09), 0.8, 0.1); mat("white", (0.8, 0.8, 0.76), 0.85, 0.0); mat("khaki", (0.45, 0.4, 0.26), 0.9, 0.0)
OPEN = (1, 3, 4, 6)
cols = ["white", "dark", "khaki", "white"]
for k in range(7):
    x = k * 0.45
    box((x, 0.0, 0.95), (0.43, 0.4, 1.9), "olive", 0.006)
    box((x, 0.0, 1.9), (0.44, 0.41, 0.025), "dark", 0.003)
    if k in OPEN:
        box((x, -0.19, 0.95), (0.36, 0.012, 1.8), "inside")
        box((x, -0.1, 1.72), (0.3, 0.02, 0.02), "steel")                                      # stanga
        g = cols[OPEN.index(k)]
        box((x, -0.1, 1.2), (0.26, 0.1, 0.9), g, 0.04)                                        # camice o giacca
        for sx in (-1, 1): box((x + sx * 0.15, -0.1, 1.18), (0.06, 0.09, 0.8), g, 0.025)       # maniche
        box((x, -0.1, 0.1), (0.26, 0.2, 0.12), "dark", 0.03)                                  # scarpe
        if k in (1, 4): box((x, -0.1, 1.82), (0.24, 0.2, 0.07), "olive", 0.03)                # cappello sul ripiano
        box((x - 0.21 - 0.0, -0.4, 0.95), (0.02, 0.36, 1.78), "olive", 0.004)                  # anta spalancata
    else:
        box((x, -0.205, 0.95), (0.39, 0.02, 1.8), "olive", 0.004)
        box((x + 0.14, -0.225, 1.0), (0.03, 0.02, 0.14), "steel", 0.003)
        for vv in range(4): box((x, -0.22, 1.7 - vv * 0.03), (0.22, 0.012, 0.012), "dark")
export("cloak_lockers")
