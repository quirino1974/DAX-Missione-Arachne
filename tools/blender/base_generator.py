"""Grande generatore della base (sala 1 laboratorio, angolo in fondo a sinistra): corpo verde oliva su basamento, cappello scuro, marmitta con collari e flange, tre pannelli di servizio con bulloni e maniglie,
quadro comandi grigio con due quadranti, quattro spie, pulsante di avviamento rosso e targhetta gialla, nervature di raffreddamento sul fianco. Origine al centro del basamento a terra; fronte (quadro) verso -Y (+Z Godot).
Ricostruisce 1:1 le primitive di convoy.gd (gp/gd). blender --background --python tools/blender/base_generator.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.32, 0.34, 0.35), 0.55, 0.3); mat("lgrey", (0.62, 0.64, 0.64), 0.5, 0.2)
mat("white", (0.82, 0.83, 0.82), 0.4, 0.1)
def Z(z): return -z      # offset Godot z -> Blender y
box((0, 0, 0.95), (3.0, 1.4, 1.7), "olive", 0.04)
box((0, 0, 0.12), (3.2, 1.6, 0.24), "dark", 0.02)
box((0.5, 0, 1.85), (1.6, 1.0, 0.2), "dark", 0.03)
cyl((-1.0, 0.2, 3.3), 0.16, 3.0, "grey", 'Z', 12)
cyl((-1.0, 0.2, 4.85), 0.22, 0.3, "dark", 'Z', 12)
for gz in (2.2, 3.4): cyl((-1.0, 0.2, gz), 0.2, 0.06, "steel", 'Z', 12)
for ex in (-0.6, 0.0, 0.6): box((ex + 0.4, Z(0.71), 0.95), (0.45, 0.03, 1.3), "dark")
box((-0.9, Z(0.76), 1.2), (0.9, 0.1, 1.1), "grey", 0.01)
for gx in (-1.15, -0.8): cyl((gx, Z(0.82), 1.55), 0.09, 0.03, "white", 'Y', 14)
for lx in (-1.15, -0.95, -0.75, -0.55):
    box((lx + 0.05, Z(0.82), 1.2), (0.05, 0.04, 0.22), "dark")
    cyl((lx + 0.05, Z(0.85), 1.33), 0.03, 0.04, "red", 'Y', 8)
cyl((-0.95, Z(0.83), 0.88), 0.09, 0.05, "red", 'Y', 14)
box((-0.6, Z(0.82), 0.88), (0.18, 0.03, 0.1), "yellow")
box((0.55, Z(0.715), 1.45), (1.7, 0.02, 0.36), "dark")
box((0.55, Z(0.727), 1.45), (1.64, 0.01, 0.3), "yellow")
box((0.55, Z(0.735), 1.45), (1.58, 0.01, 0.26), "dark")
for ex in (-0.9, -0.3, 0.3):
    box((ex + 1.0, Z(0.715), 0.75), (0.5, 0.015, 0.55), "grey")
    for bx in (-0.2, 0.2):
        for by in (-0.22, 0.22): cyl((ex + 1.0 + bx, Z(0.728), 0.75 + by), 0.018, 0.014, "steel", 'Y', 6)
for k in range(8): box((1.52, 0, 0.4 + k * 0.18), (0.04, 1.2, 0.05), "dark")
for k in range(3): box((0.55 + (k - 1) * 0.6, Z(0.735), 1.05), (0.14, 0.03, 0.03), "steel")
export("base_generator")
