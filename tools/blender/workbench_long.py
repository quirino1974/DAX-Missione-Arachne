"""Banco da lavoro lungo 5,2 m dell'officina (425.19): piano a tavole con bordo metallico, tre telai di acciaio con piedini regolabili e traverse, ripiano basso, pannello forato con cornice e fori, due mensole con staffe, nove barattoli con coperchio, cassetta attrezzi con maniglia e cerniere, rotolo di filo. Origine: centro del banco a terra; lungo Y blender (Z Godot, invertito).
blender --background --python tools/blender/workbench_long.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("lining", (0.2, 0.19, 0.17), 0.8, 0.1); mat("white", (0.8, 0.8, 0.76), 0.5, 0.0); mat("glass", (0.55, 0.65, 0.6), 0.2, 0.0)
L = 5.2
for i in range(6):                                              # piano a tavole
    box((0, -L / 2 + (i + 0.5) * L / 6, 0.9), (0.75, L / 6 - 0.006, 0.07), "wood", 0.004)
for s in (-1, 1):
    box((s * 0.375, 0, 0.9), (0.02, L, 0.075), "steel", 0.004)  # bordo
box((0, 0, 0.3), (0.6, 5.0, 0.04), "steel", 0.004)               # ripiano basso
for y in (-2.4, 0, 2.4):
    for s in (-1, 1):
        box((s * 0.3, y, 0.45), (0.05, 0.06, 0.9), "steel", 0.004)  # gambe
        cyl((s * 0.3, y, 0.01), 0.035, 0.02, "rubber", 'Z', 10)
    box((0, y, 0.86), (0.6, 0.05, 0.04), "steel", 0.003)          # traversa alta
    box((0, y, 0.3), (0.6, 0.05, 0.03), "steel", 0.003)
box((-0.3, 0, 0.6), (0.03, L - 0.2, 0.05), "steel", 0.003)       # traversa posteriore
# pannello forato a parete (x -0.45)
box((-0.45, 0, 1.9), (0.06, L, 1.1), "lining", 0.003)
box((-0.41, 0, 1.36), (0.03, L, 0.04), "steel", 0.002); box((-0.41, 0, 2.44), (0.03, L, 0.04), "steel", 0.002)
for k in range(20):
    for r in range(5):
        cyl((-0.415, -L / 2 + 0.15 + k * 0.26, 1.5 + r * 0.18), 0.008, 0.01, "dark", 'X', 6)
# mensole
for sh in (2.5, 2.95):
    box((-0.3, 0, sh), (0.3, 5.0, 0.03), "steel", 0.003)
    for y in (-2.3, -0.8, 0.8, 2.3):
        box((-0.4, y, sh - 0.07), (0.03, 0.03, 0.14), "steel", 0.002)
        box((-0.3, y, sh - 0.04), (0.28, 0.02, 0.012), "steel", 0.002, math.radians(0))
cols = ["rust", "olive", "red", "white", "yellow"]
for k in range(9):
    y = 2.4 - k * 0.55
    cyl((-0.3, y, 2.5 + 0.095), 0.06, 0.16, cols[k % 5], 'Z', 12, 0.004)
    cyl((-0.3, y, 2.5 + 0.185), 0.055, 0.02, "steel", 'Z', 12)
    cyl((-0.3, y, 2.5 + 0.2), 0.02, 0.012, "dark", 'Z', 8)
# cassetta attrezzi
box((0.1, -1.4, 0.98), (0.3, 0.5, 0.1), "olive", 0.01)
box((0.1, -1.4, 1.06), (0.3, 0.5, 0.04), "dark", 0.006)
box((0.1, -1.4, 1.1), (0.16, 0.06, 0.02), "steel", 0.003)
for y in (-1.6, -1.2): box((0.255, y, 0.99), (0.02, 0.05, 0.06), "steel", 0.002)
for y in (-1.62, -1.18): box((-0.05, y, 0.99), (0.012, 0.03, 0.05), "steel", 0.002)
# rotolo di filo
cyl((0.2, 0.7, 0.935), 0.14, 0.05, "steel", 'Z', 18, 0.004)
cyl((0.2, 0.7, 0.935), 0.11, 0.055, "dark", 'Z', 18)
cyl((0.2, 0.7, 0.935), 0.03, 0.07, "steel", 'Z', 10)
export("workbench_long")
