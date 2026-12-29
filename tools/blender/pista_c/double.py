"""Doppietta (fucile a due canne affiancate, generico) - pista C. blender -b --python double.py -- q=alta|media|all [out=DIR]. Canna lungo +X, Z su."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())
reset()
K = Kit("double_pc", ["blued", "parker", "wood", "rubber", "steel", "brass", "bore", "black"])
ZB = 0.012
for sy in (-1, 1):                                    # due canne con bocca incassata
    y = sy * 0.0128
    K.lathe((0.02, y, ZB), [(0, 0), (0, 0.0128), (0.66, 0.0128), (0.7, 0.0124), (0.7, 0.0098), (0.692, 0.0095), (0.692, 0)], "blued", "X", 36)
    K.lathe((0.7, y, ZB), [(-0.007, 0), (-0.007, 0.0095), (0.0, 0.0095), (0.0, 0)], "bore", "X", 28) if False else None
    K.cyl((0.7, y, ZB), 0.0125, 0.01, "blued", "X", 36, bev=0.0006)
    K.cyl((0.6965, y, ZB), 0.0095, 0.002, "bore", "X", 28, bev=0)
# bindella superiore tra le canne, perlina e fascette
K.slab([(0.02, 0.0), (0.69, 0.0), (0.69, 0.004), (0.02, 0.006)], 0.011, (0, 0, ZB + 0.0178), "blued", bev=0.0007)
for i in range(30): K.box((0.04 + i * 0.021, 0, ZB + 0.0222), (0.0035, 0.01, 0.0009), "black", bev=0.0002)
K.lathe((0.68, 0, ZB + 0.0225), [(0, 0), (0, 0.0022), (0.007, 0.0017), (0.007, 0)], "brass", "Z", 14)
for x in (0.2, 0.55): K.box((x, 0, ZB), (0.012, 0.0132 * 2 + 0.002, 0.02), "parker", bev=0.0012)
K.cyl((0.24, 0, ZB - 0.0142), 0.0045, 0.03, "steel", "Y", 12, bev=0.0004)       # perno di tenuta dell'asta
# bascula (movimento) con fianchi incisi, perno e leva superiore
K.slab([(-0.09, 0.03), (0.04, 0.03), (0.06, 0.022), (0.06, -0.034), (-0.09, -0.036)], 0.036, (0, 0, 0), "parker", rad=0.006, bev=0.0022, seg=3)
for sy in (-1, 1):
    K.slab([(-0.08, 0.022), (0.03, 0.022), (0.048, 0.017), (0.048, -0.025), (-0.08, -0.027)], 0.0024, (0, sy * 0.018, 0.0), "steel", rad=0.005, bev=0.0006)      # piastra del cane
    K.screw((-0.055, sy * 0.0186, 0.0), (0, sy, 0), 0.0036, "brass", rot=sy)
    K.screw((0.035, sy * 0.0186, -0.013), (0, sy, 0), 0.0036, "brass", rot=2 * sy, cross=True)
K.cyl((0.047, 0, -0.026), 0.0056, 0.046, "steel", "Y", 18, bev=0.0006)                    # cerniera
K.slab([(-0.09, 0.0), (-0.004, 0.0), (-0.004, 0.005), (-0.09, 0.007)], 0.011, (0.0, 0, 0.0315), "steel", bev=0.0008)       # coda superiore
K.slab(strip([(-0.07, 0.036), (-0.03, 0.04), (-0.004, 0.036)], 0.007, 4), 0.0036, (0, 0, 0), "steel", bev=0.0006)        # leva di apertura
K.slab([(0.04, 0.0), (0.06, 0.0), (0.06, -0.0085), (0.04, -0.0085)], 0.011, (0.0, 0, 0.0316), "black", bev=0.0003) if False else None
K.cyl((-0.095, 0.0, 0.026), 0.0042, 0.006, "steel", "Z", 12, bev=0.0004)                  # sicura sul collo
# ponticello e due grilletti
K.slab(strip([(-0.045, -0.034), (-0.04, -0.06), (-0.015, -0.076), (0.03, -0.07), (0.04, -0.034)], 0.0048, 5), 0.01, (0, 0, 0), "parker", bev=0.0008)
for x in (-0.003, 0.021): K.slab(strip([(x, -0.036), (x - 0.007, -0.056), (x - 0.002, -0.064)], 0.005, 3), 0.0032, (0, 0, 0), "steel", bev=0.0005)
# asta in legno con nervature e fermo metallico
K.slab([(0.065, 0.001), (0.34, 0.001), (0.345, -0.006), (0.345, -0.024), (0.33, -0.032), (0.075, -0.032), (0.065, -0.025)], 0.048, (0, 0, 0), "wood", rad=0.005, bev=0.011, seg=4)
for i in range(7): K.box((0.15 + i * 0.012, 0, -0.016), (0.0045, 0.051, 0.031), "wood", bev=0.0014)
K.box((0.346, 0, -0.014), (0.007, 0.048, 0.03), "steel", bev=0.0012)
K.box((0.07, 0, -0.01), (0.007, 0.048, 0.04), "parker", bev=0.0012)
# calcio con guancia e calciolo in gomma, piastre a vite
K.slab([(-0.09, 0.029), (-0.2, 0.026), (-0.32, 0.034), (-0.44, 0.045), (-0.445, -0.07), (-0.34, -0.05), (-0.2, -0.045), (-0.09, -0.034)], 0.036, (0, 0, 0), "wood", rad=0.004, bev=0.0085, seg=4)
K.slab([(-0.447, 0.047), (-0.457, 0.047), (-0.465, -0.074), (-0.443, -0.072)], 0.04, (0, 0, 0), "rubber", rad=0.002, bev=0.0025)
for z in (0.036, -0.062): K.screw((-0.461, 0, z), (-1, 0, 0), 0.0037, "steel", rot=z * 20)
K.slab([(-0.19, 0.0), (-0.1, 0.0), (-0.1, 0.005), (-0.19, 0.0035)], 0.011, (0, 0, 0.0285), "steel", bev=0.0006) if False else None
K.lathe((-0.33, 0, -0.045), [(0, 0), (0, 0.0038), (0.003, 0.0038), (0.003, 0)], "steel", "Y", 12)
go(K, "double_pc")
