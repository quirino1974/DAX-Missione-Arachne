"""Pilastro di banchina (425.19): colonna di cemento 0,45 m alta 5 m con spigoli smussati, zoccolo, capitello, fasce giallo-nero di sicurezza in basso, due piastre gialle con cornice e bulloni sul lato banchina (+Z Godot), piastre di fissaggio a soffitto. Origine al centro a terra.
blender --background --python tools/blender/station_pillar.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("conc", (0.4, 0.4, 0.39), 0.95, 0.0)
H = 5.0
box((0, 0, H / 2), (0.45, 0.45, H), "conc", 0.025)
box((0, 0, 0.09), (0.55, 0.55, 0.18), "conc", 0.02)
box((0, 0, H - 0.1), (0.56, 0.56, 0.2), "conc", 0.02)
box((0, 0, 0.19), (0.5, 0.5, 0.02), "steel", 0.004)
for k in range(8):                                    # fasce giallo-nero a 4 lati (alte 0,1)
    z = 0.25 + k * 0.125
    key = "yellow" if k % 2 == 0 else "dark"
    for s in (-1, 1):
        box((s * 0.2265, 0, z), (0.006, 0.45, 0.12), key)
        box((0, s * 0.2265, z), (0.45, 0.006, 0.12), key)
# piastra gialla in basso (segnale) e in alto
for zc, h in ((0.5 + 0.6, 1.0), (1.55 + 1.0, 0.5)):
    pass
box((0, -0.235, 1.7), (0.52, 0.03, 1.0), "yellow", 0.006)
box((0, -0.255, 1.7), (0.44, 0.012, 0.92), "dark", 0.003)
box((0, -0.262, 1.7), (0.4, 0.008, 0.88), "yellow", 0.002)
box((0, -0.235, 3.0), (0.52, 0.03, 0.5), "yellow", 0.006)
box((0, -0.255, 3.0), (0.44, 0.012, 0.42), "dark", 0.003)
for z0, h in ((1.7, 1.0), (3.0, 0.5)):
    for sx in (-1, 1):
        for sz in (-1, 1):
            cyl((sx * 0.22, -0.253, z0 + sz * (h / 2 - 0.04)), 0.012, 0.012, "steel", 'Y', 6)
for sx in (-1, 1):
    for sy in (-1, 1):
        box((sx * 0.25, sy * 0.25, H - 0.21), (0.05, 0.05, 0.04), "steel", 0.003)
export("station_pillar")
