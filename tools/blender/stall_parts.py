"""Cabine WC (425.19): stall_divider = divisorio grigio 1,6 m x 1,7 m con telaio, bordino di testa, piedini cromati e bulloni; stall_door = porta oliva 1,22 x 1,7 m con feritoie di aerazione, tre cerniere, chiavistello con indicatore rosso e maniglietta, bordo di rinforzo. Origine al centro a terra (divisorio) / al centro della porta a mezza altezza.
blender --background --python tools/blender/stall_parts.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.28, 0.3, 0.31), 0.5, 0.2); mat("olive2", (0.2, 0.27, 0.17), 0.5, 0.1); mat("indic", (0.5, 0.03, 0.03), 0.5, 0.0)
# divisorio: lungo Y blender (Godot Z), centro a terra, pannello alto da 0,25 a 1,95
box((0, 0, 1.1), (0.04, 1.6, 1.7), "grey", 0.004)
box((0, 0, 1.96), (0.06, 1.6, 0.03), "steel", 0.003)                           # bordo superiore
box((0, 0, 0.26), (0.06, 1.6, 0.03), "steel", 0.003)                           # bordo inferiore
for y in (-0.79, 0.79):
    box((0, y, 1.1), (0.06, 0.03, 1.72), "steel", 0.003)                       # montanti
for y in (-0.7, 0.0, 0.7):
    cyl((0, y, 0.13), 0.02, 0.26, "steel", 'Z', 10)                            # piedini
    cyl((0, y, 0.01), 0.04, 0.02, "steel", 'Z', 10)
for y in (-0.7, 0.0, 0.7):
    for z in (0.5, 1.7):
        cyl((0.025, y, z), 0.008, 0.01, "steel", 'X', 6)
export("stall_divider")
# porta: spessore lungo Y (Godot Z), larghezza lungo X
bpy.ops.wm.read_factory_settings(use_empty=True); OBJS.clear(); MATS.clear()
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read().split("OBJS = []")[0].split("bpy.ops.wm.read_factory_settings(use_empty=True)")[1]) if False else None
