"""Tavolo pieghevole da campo (camp_table): piano in laminato con bordo in alluminio, telaio a croce di tubi d'acciaio con piedini in gomma, cerniere e fermi. 1,5 x 0,75 x 0,75 m, origine a terra, centro del piano. Niente oggetti sopra (laptop, radio, mappa restano in modern.gd).
blender --background --python tools/blender/camp_table.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.36, 0.38, 0.37), 0.6, 0.25)
def gb(c, s, key, bev=0.0): return box((c[0], -c[2], c[1]), (s[0], s[2], s[1]), key, bev)
def gcx(c, rad, ln, key, seg=10): return cyl((c[0], -c[2], c[1]), rad, ln, key, 'X', seg)
def gcz(c, rad, ln, key, seg=10): return cyl((c[0], -c[2], c[1]), rad, ln, key, 'Y', seg)
gb((0, 0.745, 0), (1.5, 0.03, 0.75), "grey", 0.008)             # piano
gb((0, 0.725, 0.36), (1.48, 0.03, 0.03), "steel", 0.004)       # bordo in alluminio fronte e retro
gb((0, 0.725, -0.36), (1.48, 0.03, 0.03), "steel", 0.004)
for sx in (-1, 1): gb((sx * 0.72, 0.725, 0), (0.03, 0.03, 0.69), "steel", 0.004)
for sx in (-1, 1):                                              # coppie di gambe incrociate sui lati corti
    for sz in (-1, 1):
        g = gb((sx * 0.66, 0.36, sz * 0.27), (0.035, 0.72, 0.035), "steel", 0.004)
        g.rotation_euler = (0, 0, 0)
        gb((sx * 0.66, 0.015, sz * 0.27), (0.06, 0.03, 0.06), "rubber", 0.006)
    gcz((sx * 0.66, 0.38, 0), 0.014, 0.6, "steel", 8)           # traversa di collegamento delle gambe (asse Z godot)
    gb((sx * 0.66, 0.66, 0), (0.05, 0.05, 0.1), "dark", 0.006)  # cerniera centrale
gcx((0, 0.2, 0.27), 0.012, 1.32, "steel", 8)                    # traverse basse lungo il tavolo
gcx((0, 0.2, -0.27), 0.012, 1.32, "steel", 8)
for sx in (-1, 1):
    for sz in (-1, 1): gb((sx * 0.48, 0.7, sz * 0.3), (0.05, 0.04, 0.05), "dark", 0.005)   # fermi del piano
export("camp_table")
