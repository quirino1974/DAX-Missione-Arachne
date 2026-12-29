"""Tavolino della sala giochi (richiesta 425.19): piano in legno con bordo smussato, quattro gambe di acciaio con piedini in gomma, traversa, tre lattine rosse con linguetta e posacenere. Origine a terra al centro, lungo X 1,6 m.
blender --background --python tools/blender/arcade_table.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
box((0,0,0.395), (1.6,0.8,0.045), "wood", 0.012)
box((0,0,0.36), (1.5,0.7,0.03), "dark", 0.006)
for sx in (-1, 1):
    for sz in (-1, 1):
        cyl((sx * 0.7,sz * 0.32,0.18), 0.022, 0.36, "steel", 'Z', 12)
        cyl((sx * 0.7,sz * 0.32,0.008), 0.032, 0.016, "rubber", 'Z', 12)
box((0,0.32,0.12), (1.4,0.03,0.02), "steel", 0.004)
box((0,-0.32,0.12), (1.4,0.03,0.02), "steel", 0.004)
for k in range(3):
    x = -0.3 + k * 0.3
    cyl((x,0.05 * k - 0.05,0.47), 0.033, 0.12, "red", 'Z', 14, 0.004)
    cyl((x,0.05 * k - 0.05,0.532), 0.029, 0.006, "steel", 'Z', 14)
    box((x,0.05 * k - 0.05,0.537), (0.02,0.012,0.004), "steel")
cyl((0.5,-0.1,0.425), 0.07, 0.02, "steel", 'Z', 20, 0.004)
export("arcade_table")
