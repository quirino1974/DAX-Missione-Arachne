"""Porta scorrevole a vetri della sala controllo del reattore (voce 101, 25/12): telaio (montanti gialli con strisce di pericolo, traversa con carter motore, carrucole, soglia con guida a pavimento, fotocellule, pulsante di emergenza)
e anta (cornice di alluminio, vetro come mesh separata 'glass', zoccolo di lamiera, fascia di pericolo ad altezza occhi, maniglione in acciaio, guarnizioni di gomma, carrelli di scorrimento).
Origine = centro dell'apertura sul pavimento. Apertura 5,6 m lungo Y di Blender (= asse Z del gioco), alta 3,1 m, spessore lungo X. L'anta e' larga 2,8 m centrata sull'origine, il maniglione sta sul bordo +Y.
blender --background --python tools/blender/reactor_door.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("glass", (0.6, 0.8, 0.85), 0.05, 0.0)
mat("alu", (0.62, 0.64, 0.66), 0.38, 0.9)
mat("stripe", (0.02, 0.02, 0.02), 0.6, 0.0)
H = 3.1
W = 5.6
# ---------------- telaio
for s in (-1, 1):
    y = s * (W / 2 + 0.075)
    box((0, y, H / 2), (0.3, 0.15, H), "yellow", 0.006)
    box((0.152, y, H / 2), (0.01, 0.12, H - 0.1), "dark", 0.002)
    for k in range(10):
        box((-0.152, y, 0.3 + k * 0.28), (0.01, 0.13, 0.11), "stripe", 0.001, 0.0, 0.5)
    box((0, y, 0.05), (0.34, 0.2, 0.1), "steel", 0.004)
    for bz in (0.3, H - 0.3):
        cyl((0.15, y, bz), 0.012, 0.02, "steel", 'X', 6)
    box((0.17, s * (W / 2 - 0.02), 1.15), (0.06, 0.1, 0.1), "dark", 0.004)
    cyl((0.205, s * (W / 2 - 0.02), 1.15), 0.02, 0.02, "led" if s > 0 else "red", 'X', 10)
    box((0.17, s * (W / 2 - 0.02), 2.05), (0.06, 0.1, 0.1), "dark", 0.004)
    cyl((0.205, s * (W / 2 - 0.02), 2.05), 0.02, 0.02, "led" if s > 0 else "red", 'X', 10)
box((0, 0, H + 0.12), (0.34, W + 0.3, 0.24), "yellow", 0.008)
box((0.175, 0, H + 0.12), (0.012, W + 0.2, 0.18), "dark", 0.002)
for k in range(14):
    box((-0.172, -W / 2 - 0.05 + k * (W + 0.1) / 13.0, H + 0.12), (0.012, 0.14, 0.2), "stripe", 0.001, 0.0, 0.5)
for s in (-1, 1):
    box((0.0, s * (W / 2 + 0.55), H + 0.12), (0.4, 0.7, 0.26), "dark", 0.01)
    cyl((0.0, s * (W / 2 + 0.55), H + 0.12), 0.07, 0.42, "steel", 'X', 12)
    box((0.0, s * (W / 2 + 0.55), H + 0.3), (0.2, 0.5, 0.04), "steel", 0.003)
box((0.0, 0, H + 0.34), (0.1, W + 1.2, 0.05), "steel", 0.002)
box((0, 0, 0.012), (0.34, W, 0.024), "steel", 0.002)
box((0, 0, 0.028), (0.06, W - 0.1, 0.012), "dark", 0.001)
for k in range(24):
    box((0.0, -W / 2 + 0.12 + k * (W - 0.24) / 23.0, 0.03), (0.34, 0.012, 0.008), "steel", 0.0005)
box((0.17, W / 2 + 0.075, 1.3), (0.06, 0.1, 0.2), "dark", 0.004)
cyl((0.215, W / 2 + 0.075, 1.35), 0.03, 0.03, "red", 'X', 14)
box((0.2, W / 2 + 0.075, 1.2), (0.01, 0.07, 0.03), "yellow", 0.001)
export("reactor_door_frame")
# ---------------- anta
OBJS.clear()
LW = 2.8
LH = 3.0
box((0, 0, LH - 0.045), (0.05, LW, 0.09), "alu", 0.004)
box((0, 0, 0.12), (0.05, LW, 0.24), "steel", 0.004)
box((0, 0, 0.2), (0.06, LW - 0.1, 0.03), "alu", 0.003)
for s in (-1, 1):
    box((0, s * (LW / 2 - 0.045), LH / 2), (0.05, 0.09, LH), "alu", 0.004)
    box((0, s * (LW / 2 - 0.007), LH / 2 - 0.1), (0.03, 0.014, LH - 0.4), "rubber", 0.002)
box((0, 0, 1.45), (0.05, LW - 0.18, 0.07), "alu", 0.003)
box((0, 0, 1.45), (0.052, LW - 0.2, 0.03), "yellow", 0.002)
box((0, 0, 1.06), (0.056, LW - 0.2, 0.18), "dark", 0.003)
box((0, 0, 1.06), (0.06, LW - 0.22, 0.012), "yellow", 0.001)
box((0, 0, 2.28), (0.012, LW - 0.18, 1.3), "glass", 0.0)
box((0, 0, 0.7), (0.012, LW - 0.18, 0.7), "glass", 0.0)
for k in range(int((LW - 0.2) / 0.16)):
    y0 = -(LW - 0.2) / 2 + 0.08 + k * 0.16
    box((0.0, y0, 1.7), (0.058, 0.07, 0.06), "yellow", 0.001, 0.0, 0.0)
cyl((0.075, LW / 2 - 0.12, 1.15), 0.018, 1.1, "steel", 'Z', 10)
for hz in (0.65, 1.65):
    box((0.05, LW / 2 - 0.12, hz), (0.05, 0.03, 0.04), "steel", 0.003)
for ty in (-LW / 2 + 0.35, LW / 2 - 0.35):
    box((0.0, ty, LH + 0.06), (0.06, 0.26, 0.12), "dark", 0.006)
    cyl((0.0, ty - 0.08, LH + 0.15), 0.045, 0.04, "steel", 'X', 12)
    cyl((0.0, ty + 0.08, LH + 0.15), 0.045, 0.04, "steel", 'X', 12)
for ty in (-LW / 2 + 0.3, LW / 2 - 0.3):
    box((0.0, ty, 0.04), (0.03, 0.08, 0.08), "steel", 0.002)
export("reactor_door_leaf")
