"""Cassetta di primo soccorso a muro (righe 350/351): cassa bianca con cerniere, croce rossa a rilievo, chiusura, maniglia e targhetta. Origine sul muro (y=0), fronte verso -Y (+Z Godot).
blender --background --python tools/blender/first_aid_box.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("white", (0.82, 0.83, 0.8), 0.45, 0.05); mat("cross", (0.6, 0.03, 0.03), 0.5, 0.0)
W, H, D = 0.4, 0.35, 0.11
box((0, -D / 2, 0), (W, D, H), "white", 0.015)
box((0, -D - 0.004, 0), (W - 0.03, 0.01, H - 0.03), "white", 0.01)                   # anta
box((0, -D - 0.012, 0), (0.24, 0.012, 0.07), "cross", 0.003)
box((0, -D - 0.012, 0), (0.07, 0.012, 0.24), "cross", 0.003)
box((0.17, -D - 0.014, 0.03), (0.02, 0.016, 0.08), "steel", 0.004)                   # maniglia
for z in (-0.12, 0.12): box((-W / 2 + 0.01, -D - 0.006, z), (0.014, 0.014, 0.05), "steel", 0.003)   # cerniere
box((0, -D - 0.011, -0.15), (0.14, 0.006, 0.025), "dark")                             # targhetta
export("first_aid_box")
