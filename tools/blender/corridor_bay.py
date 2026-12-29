"""Campata del corridoio d'accesso al laboratorio (425.19), 3,6 m: portale portante con colonne a doppio T (anima, ali, piastre di base con bulloni), trave superiore con squadrette, e impianti a soffitto lungo la campata: passerella portacavi forata con traversini, due tubi sottili (scuro e ruggine) con flange e fascette, tubo grigio e tubo giallo sul lato opposto con staffe. Larghezza 3,2 m, altezza 3,0 m. Origine al centro della colonna di base a terra (z=0 = portale), la campata si estende da +1,8 a -1,8 (Godot Z).
blender --background --python tools/blender/corridor_bay.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
CW, CH = 3.2, 3.0
for s in (-1, 1):
    x = s * (CW / 2 - 0.1)
    box((x, 0, CH / 2), (0.03, 0.2, CH), "steel", 0.003)                         # anima
    for t in (-1, 1):
        box((x + t * 0.055, 0, CH / 2), (0.014, 0.2, CH), "steel", 0.002)        # ali (viste come lastre sottili)
    box((x, 0, 0.012), (0.24, 0.3, 0.024), "steel", 0.003)                       # piastra di base
    for dx in (-0.08, 0.08):
        for dy in (-0.1, 0.1):
            cyl((x + dx, dy, 0.03), 0.012, 0.012, "rust", 'Z', 6)
    box((x - s * 0.08, 0, CH - 0.18), (0.14, 0.04, 0.2), "steel", 0.002, 0, 0)   # squadretta
box((0, 0, CH - 0.07), (CW, 0.2, 0.14), "steel", 0.004)
box((0, 0, CH - 0.15), (CW - 0.28, 0.2, 0.018), "steel", 0.002)
# passerella portacavi (x +0.95)
zt = CH - 0.3
box((0.95, 0, zt), (0.4, 3.4, 0.04), "steel", 0.003)
for t in (-1, 1):
    box((0.95 + t * 0.19, 0, zt + 0.03), (0.02, 3.4, 0.06), "steel", 0.002)
for k in range(7):
    box((0.95, -1.65 + k * 0.55, zt - 0.015), (0.4, 0.03, 0.015), "dark")
for y in (-1.0, 1.0):                                                             # tiranti
    cyl((0.95, y, zt + (CH - zt - 0.14) / 2 + 0.02), 0.006, CH - zt - 0.14, "steel", 'Z', 6)
# tubi: dark, rust, grey, yellow
for x, z, r, key in ((0.85, CH - 0.22, 0.035, "dark"), (1.0, CH - 0.22, 0.025, "rust"), (-1.1, CH - 0.25, 0.07, "steel"), (-1.3, CH - 0.45, 0.045, "yellow")):
    cyl((x, 0, z), r, 3.62, key, 'Y', 14)
    for y in (-1.8, 0, 1.8):
        cyl((x, y, z), r * 1.35, 0.03, "steel", 'Y', 14)                           # flangia
        for a in range(4):
            cyl((x + r * 1.2 * math.cos(a * 1.57), y, z + r * 1.2 * math.sin(a * 1.57)), 0.005, 0.04, "dark", 'Y', 5)
for y in (-0.9, 0.9):
    box((-1.1, y, CH - 0.17), (0.1, 0.03, 0.17), "steel", 0.002)                  # staffe del tubo grigio
    box((-1.3, y, CH - 0.3), (0.06, 0.03, 0.3), "steel", 0.002)
    box((-1.2, y, CH - 0.2), (0.3, 0.05, 0.04), "dark")
export("corridor_bay")
