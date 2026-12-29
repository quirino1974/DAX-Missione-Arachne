"""Semaforo ferroviario da banchina (425.19): palo tubolare con piastra di base e quattro bulloni, scatola lampade con cerniere e sportello, tre fari (rosso acceso, spento, verde) con visiera e anello, cavo che sale lungo il palo e fascette. Fronte verso -Z Godot (+Y blender). Origine al piede del palo.
blender --background --python tools/blender/signal_post.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("lens_r", (0.0, 0.0, 0.0), 0.3, 0.0, (1.0, 0.08, 0.05), 3.0); mat("lens_g", (0.0, 0.0, 0.0), 0.3, 0.0, (0.1, 1.0, 0.2), 1.0); mat("lens_o", (0.05, 0.03, 0.02), 0.2, 0.2)
cyl((0, 0, 1.2), 0.04, 2.4, "steel", 'Z', 12)
box((0, 0, 0.015), (0.22, 0.22, 0.03), "steel", 0.004)
for sx in (-1, 1):
    for sy in (-1, 1):
        cyl((sx * 0.08, sy * 0.08, 0.036), 0.012, 0.012, "rust", 'Z', 6)
box((0, 0, 2.5), (0.22, 0.18, 0.6), "dark", 0.012)
box((0, 0.093, 2.5), (0.19, 0.01, 0.56), "dark", 0.004)
for z in (2.7, 2.3):
    box((-0.1, -0.0, z), (0.02, 0.04, 0.04), "steel", 0.002)
for z, key in ((2.68, "lens_r"), (2.5, "lens_o"), (2.32, "lens_g")):
    cyl((0, 0.1, z), 0.065, 0.02, "steel", 'Y', 20)                                   # anello
    cyl((0, 0.108, z), 0.052, 0.012, key, 'Y', 20)                                    # lente
    box((0, 0.13, z + 0.07), (0.15, 0.1, 0.012), "dark", 0.003)                       # visiera
cyl((0.03, -0.06, 1.35), 0.006, 2.3, "dark", 'Z', 6)                                  # cavo
for z in (0.5, 1.2, 1.9):
    box((0.0, -0.045, z), (0.06, 0.012, 0.025), "steel", 0.002)
export("signal_post")
