"""Cruscotto della cabina di guida del treno (_train_dashboard): pannello strumenti verticale con bordo in acciaio, piano della scrivania verde oliva, sei targhette, chiave di avviamento, clacson, fungo di emergenza
rosso su base gialla e tre guide per le leve. Origine a x=70,0 m e z del cruscotto (lz), a terra; il pilota sta verso -X Godot (+X Blender). Quadranti, spie e leve mobili restano in codice.
blender --background --python tools/blender/train_dash.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
def G(dx, y, dz): return (dx, -dz, y)
box(G(0.1, 0.98, 0), (0.1, 2.3, 0.4), "dark", 0.004)
box(G(0.1, 1.19, 0), (0.14, 2.34, 0.04), "steel", 0.004)
box(G(-0.18, 1.12, 0), (0.7, 2.1, 0.03), "olive", 0.006)
for o in (-0.9, -0.55, -0.2, 0.15, 0.5, 0.85): box(G(-0.5, 0.9, o), (0.03, 0.3, 0.12), "dark", 0.003)
cyl(G(-0.38, 1.145, -0.9), 0.07, 0.03, "steel", 'Z', 14)
box(G(-0.38, 1.18, -0.9), (0.03, 0.015, 0.05), "yellow")
cyl(G(-0.38, 1.145, -0.55), 0.06, 0.04, "yellow", 'Z', 14)
cyl(G(-0.38, 1.17, 0.85), 0.07, 0.09, "red", 'Z', 16)
cyl(G(-0.38, 1.125, 0.85), 0.11, 0.02, "yellow", 'Z', 16)
for o in (-0.2, 0.15, 0.5): box(G(-0.28, 1.13, o), (0.03, 0.25, 0.01), "dark")
export("train_dash")
