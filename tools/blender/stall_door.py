"""Porta di cabina WC (425.19): oliva 1,22 x 1,7 m, feritoie di aerazione, tre cerniere, chiavistello con indicatore rosso, maniglietta e bordo di rinforzo. Origine al centro a terra, spessore lungo Y blender (Z Godot).
blender --background --python tools/blender/stall_door.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("indic", (0.5, 0.03, 0.03), 0.5, 0.0)
box((0, 0, 1.05), (1.22, 0.04, 1.7), "olive", 0.004)
box((0, 0, 0.21), (1.22, 0.05, 0.03), "steel", 0.003); box((0, 0, 1.9), (1.22, 0.05, 0.03), "steel", 0.003)
for k in range(6):
    box((0, 0.022, 1.45 + k * 0.05), (0.5, 0.008, 0.02), "dark")
for z in (0.45, 1.05, 1.65):
    cyl((-0.61, -0.025, z), 0.012, 0.1, "steel", 'Z', 8)
    box((-0.58, -0.025, z), (0.06, 0.012, 0.09), "steel", 0.002)
box((0.45, 0.03, 1.0), (0.08, 0.02, 0.04), "steel", 0.003)
box((0.45, 0.03, 1.0), (0.025, 0.026, 0.018), "indic")
cyl((0.38, 0.04, 1.0), 0.012, 0.03, "steel", 'Y', 8)
export("stall_door")
