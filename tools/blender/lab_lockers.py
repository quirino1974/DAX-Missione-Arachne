"""Fila di 9 armadietti metallici del laboratorio 1 (righe 350/351): corpo con cornice, tetto, ante a feritoie con maniglia e serratura, ogni quarto armadietto con anta aperta (cerniera, interno con ripiano
e gancio). Passo 0,62 m lungo +X di Blender; fronte verso -Y. Origine al centro del primo armadietto, a terra. blender --background --python tools/blender/lab_lockers.py"""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("olive", (0.2, 0.26, 0.17), 0.45, 0.3); mat("inside", (0.1, 0.12, 0.09), 0.8, 0.1)
for k in range(9):
    x = k * 0.62
    box((x, 0.0, 0.97), (0.6, 0.52, 1.94), "olive", 0.008)
    box((x, 0.0, 1.96), (0.62, 0.54, 0.03), "dark", 0.004)
    box((x, 0.0, 0.04), (0.58, 0.5, 0.08), "dark")
    if k % 4 == 1:                                                                    # anta aperta
        box((x, -0.255, 0.97), (0.5, 0.012, 1.8), "inside")                           # fondo interno visibile
        box((x, -0.2, 1.3), (0.5, 0.3, 0.02), "steel", 0.003)                         # ripiano
        cyl((x, -0.2, 1.86), 0.012, 0.3, "steel", 'X', 8)                              # asta
        box((x - 0.31 + 0.0, -0.26 - 0.26, 0.97), (0.02, 0.5, 1.8), "olive", 0.004, 0.0)  # anta spalancata contro il fianco
        box((x - 0.28, -0.52, 0.97), (0.012, 0.03, 0.14), "steel")
    else:
        box((x, -0.265, 0.97), (0.54, 0.025, 1.84), "olive", 0.005)
        for vy in (1.6, 1.68, 1.76):
            box((x, -0.28, vy), (0.3, 0.01, 0.02), "dark")                             # feritoie
        box((x + 0.2, -0.285, 1.0), (0.03, 0.02, 0.12), "steel", 0.003)               # maniglia
        box((x + 0.2, -0.282, 1.1), (0.025, 0.012, 0.025), "brass")                   # serratura
        for z in (0.3, 0.97, 1.65):
            cyl((x - 0.28, -0.265, z), 0.01, 0.06, "steel", 'Z', 6)                   # cerniere
export("lab_lockers")
