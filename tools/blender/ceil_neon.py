"""Plafoniera al neon a soffitto della stazione dell'energia e del pozzo (voci 59/90, dev CR): fondo in lamiera con fianchi inclinati, tubo (mesh separata 'tube', materiale dato dal codice), portalampade, tappi, staffe a clip sotto il tubo, viti. Origine al centro del tubo; lungo Y blender (Z Godot), 1,6 m; il dorso sta 0,08 m sopra l'origine.
blender --background --python tools/blender/ceil_neon.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("tube", (0.7, 0.72, 0.75), 0.3, 0.0)
L = 1.6
box((0, 0, 0.072), (0.11, L, 0.016), "steel", 0.003)                              # dorso a soffitto
for s in (-1, 1):
    box((s * 0.066, 0, 0.048), (0.008, L - 0.02, 0.05), "steel", 0.002, -s * 0.6)  # alette riflettenti
    y = s * (L / 2 - 0.035)
    box((0, s * (L / 2 - 0.012), 0.03), (0.15, 0.024, 0.09), "dark", 0.006)       # tappo
    box((0, y, 0.022), (0.05, 0.03, 0.075), "dark", 0.004)                        # portalampade
    yc = s * L * 0.22                                                              # staffa a clip attorno al tubo
    for sx in (-1, 1):
        box((sx * 0.027, yc, 0.02), (0.005, 0.018, 0.085), "steel", 0.001)
    box((0, yc, -0.023), (0.059, 0.018, 0.005), "steel", 0.001)
    for sx in (-1, 1):
        cyl((sx * 0.035, s * L * 0.38, 0.062), 0.008, 0.008, "dark", 'Z', 8)      # viti
cyl((0, 0, 0), 0.019, L - 0.09, "tube", 'Y', 12)
export("ceil_neon")
