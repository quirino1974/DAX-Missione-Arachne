"""Armadio di manovra elettrico (righe 350/351): 0,7 x 1,0 x 2,2 m, zoccolo, doppia anta con feritoie di aerazione, maniglia a leva con lucchetto, finestra con strumenti, tre spie,
selettore rosso, targa di pericolo, pressacavi alla base, tetto con grondaia. Origine al centro della base, fronte verso -Y (+Z Godot).
blender --background --python tools/blender/switch_cabinet.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("lgrey", (0.58, 0.6, 0.6), 0.5, 0.3); mat("grey", (0.3, 0.32, 0.33), 0.55, 0.3); mat("glass", (0.12, 0.18, 0.2), 0.1, 0.0)
W, D, H = 1.0, 0.7, 2.2
box((0, 0, 0.06), (W, D, 0.12), "dark", 0.01)                                           # zoccolo
box((0, 0, 1.16), (W, D, 2.08), "lgrey", 0.015)                                         # corpo
box((0, 0, H - 0.01), (W + 0.04, D + 0.04, 0.03), "grey", 0.008)                        # tetto
box((0, -D / 2 - 0.003, 1.16), (W - 0.06, 0.012, 1.98), "lgrey", 0.008)               # fronte ante
box((0, -D / 2 - 0.01, 1.16), (0.012, 0.012, 1.98), "dark")                             # fessura fra le ante
for sx in (-1, 1):
    for k in range(8):
        box((sx * 0.25, -D / 2 - 0.012, 0.35 + k * 0.045), (0.34, 0.012, 0.014), "dark")   # feritoie in basso
        box((sx * 0.25, -D / 2 - 0.012, 1.95 + k * 0.0), (0.34, 0.012, 0.0), "dark") if False else None
    for z in (0.3, 1.1, 1.9):
        cyl((sx * (W / 2 - 0.02), -D / 2 - 0.01, z), 0.018, 0.03, "steel", 'Y', 8)    # cerniere
box((0.12, -D / 2 - 0.02, 1.1), (0.04, 0.025, 0.28), "steel", 0.006)                    # maniglia a leva
box((0.12, -D / 2 - 0.035, 0.98), (0.03, 0.03, 0.04), "brass", 0.004)                   # lucchetto
box((-0.15, -D / 2 - 0.015, 1.45), (0.5, 0.012, 0.5), "dark", 0.006)                   # cornice finestra
box((-0.15, -D / 2 - 0.022, 1.45), (0.44, 0.006, 0.44), "glass")
cyl((-0.25, -D / 2 - 0.03, 1.5), 0.08, 0.02, "dial", 'Y', 18)                            # strumento
box((-0.25, -D / 2 - 0.042, 1.5), (0.005, 0.004, 0.06), "dark")
cyl((-0.05, -D / 2 - 0.03, 1.5), 0.08, 0.02, "dial", 'Y', 18)
box((-0.05, -D / 2 - 0.042, 1.52), (0.04, 0.004, 0.005), "dark")
for j, k in enumerate(("sg", "sa", "sr")):
    cyl((-0.3 + j * 0.15, -D / 2 - 0.03, 1.3), 0.022, 0.02, k, 'Y', 10)               # spie
cyl((0.3, -D / 2 - 0.035, 1.55), 0.06, 0.04, "red", 'Y', 16)                             # selettore
box((0.3, -D / 2 - 0.058, 1.55), (0.012, 0.012, 0.09), "dark")
box((0.3, -D / 2 - 0.012, 1.9), (0.22, 0.01, 0.16), "yellow")                            # targa pericolo
box((0.3, -D / 2 - 0.018, 1.9), (0.14, 0.006, 0.02), "dark")
for k in range(3):
    cyl((-0.3 + k * 0.3, 0.0, 0.0 + 0.13), 0.03, 0.04, "dark", 'Z', 8)                  # pressacavi alla base
export("switch_cabinet")
