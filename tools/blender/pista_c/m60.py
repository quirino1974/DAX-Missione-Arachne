"""Mitragliatrice a nastro (fantasia, nessun marchio) - pista C. blender -b --python m60.py -- q=alta|media|all [out=DIR]. Canna lungo +X, Z su, origine al castello."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())
reset()
K = Kit("m60_pc", ["parker", "blued", "wood", "black", "steel", "brass", "bore", "olive"])
ZB = 0.012
# castello (scatola stampata) + coperchio di alimentazione aperto con vassoio
K.slab([(-0.26, 0.05), (0.2, 0.05), (0.23, 0.04), (0.23, -0.055), (-0.26, -0.055)], 0.085, (0, 0, 0), "parker", rad=0.006, bev=0.0022, seg=3)
K.slab([(-0.2, 0.0), (0.18, 0.0), (0.2, -0.008), (0.2, -0.018), (-0.2, -0.018)], 0.082, (0, 0, 0.068), "parker", rad=0.004, bev=0.002, seg=3)      # coperchio
K.slab([(-0.12, 0.0), (0.1, 0.0), (0.1, 0.01), (-0.12, 0.01)], 0.07, (-0.0, 0, 0.0845), "black", bev=0.0015)                                      # vassoio
for i in range(8): K.box((-0.1 + i * 0.027, 0, 0.0912), (0.006, 0.07, 0.0022), "steel", bev=0.0006)
K.slab([(-0.2, 0.0), (0.08, 0.0), (0.08, 0.006), (-0.2, 0.009)], 0.04, (0.0, 0.0, 0.0805), "steel", bev=0.0008) if False else None
for sy in (-1, 1):
    K.box((0.0, sy * 0.043, 0.0), (0.4, 0.002, 0.016), "steel", bev=0.0007)
    for (x, z) in ((-0.2, 0.032), (0.15, 0.032), (-0.2, -0.036), (0.15, -0.038), (0.0, 0.0)): K.rivet((x, sy * 0.0432, z), (0, sy, 0), 0.0032, "steel")
K.box((0.06, -0.0433, 0.035), (0.14, 0.0016, 0.045), "black", bev=0.0004)           # finestra di espulsione
K.box((0.06, -0.047, 0.031), (0.08, 0.008, 0.014), "steel", bev=0.001)
K.lathe((-0.02, -0.0478, 0.03), [(0, 0), (0, 0.0075), (-0.006, 0.0075), (-0.006, 0)], "steel", "Y", 18) if False else None
K.cyl((-0.06, -0.049, 0.018), 0.0065, 0.014, "steel", "Y", 18, bev=0.001)             # maniglia di armamento
# canna con feritoie, manicotto, spegnifiamma a 4 fessure
K.lathe((0.22, 0, ZB), [(0, 0), (0, 0.0145), (0.12, 0.0145), (0.12, 0.0105), (0.77, 0.0105), (0.77, 0)], "blued", "X", 36)
K.lathe((0.08, 0, ZB), [(0, 0), (0, 0.0235), (0.26, 0.0235), (0.27, 0.021), (0.27, 0)], "black", "X", 36)
for i in range(8):
    for ang in (0, 90, 180, 270): K.box((0.14 + i * 0.027, 0.0, ZB), (0.009, 0.0495, 0.0036), "bore", rot=(math.radians(ang), 0, 0), bev=0.0002) if False else None
for i in range(8):
    for sy in (-1, 1): K.box((0.14 + i * 0.026, sy * 0.0232, ZB + 0.005), (0.0075, 0.0022, 0.016), "bore", bev=0.0003)
K.lathe((0.99, 0, ZB), [(0, 0), (0, 0.0175), (0.012, 0.0175), (0.012, 0.0155), (0.07, 0.0155), (0.07, 0.0125), (0.0, 0.0125)], "black", "X", 32)
for ang in (0, 45, 90, 135): K.box((1.0, 0, ZB), (0.05, 0.0026, 0.037), "blued", rot=(math.radians(ang), 0, 0), bev=0.0004) if False else None
for sz in (-1, 1): K.box((1.02, 0, ZB + sz * 0.0165), (0.045, 0.036, 0.0022), "bore", bev=0.0002)
K.lathe((1.058, 0, ZB), [(0, 0), (0, 0.0072), (0.003, 0.0072), (0.003, 0)], "bore", "X", 24)
# tubo del gas sotto, mirino, tacca di mira, maniglia di trasporto
K.cyl((0.46, 0, ZB - 0.0225), 0.0085, 0.5, "blued", "X", 24, bev=0.0006)
K.cyl((0.46, 0, ZB - 0.0225), 0.0072, 0.52, "steel", "X", 24, bev=0.0004)
K.box((0.86, 0, ZB + 0.0245), (0.018, 0.012, 0.038), "blued", bev=0.0015); K.box((0.86, 0, ZB + 0.0495), (0.004, 0.004, 0.014), "steel", bev=0.0006)
K.box((0.2, 0, 0.0645), (0.05, 0.03, 0.014), "blued", bev=0.0014); K.box((0.2, 0, 0.0765), (0.01, 0.01, 0.01), "black", bev=0.0006)
K.cyl((0.46, 0, 0.055), 0.009, 0.14, "steel", "Y", 12, bev=0.0006) if False else None
K.slab(strip([(0.4, 0.0), (0.4, 0.025), (0.5, 0.025), (0.5, 0.0)], 0.01, 3), 0.012, (0, 0, ZB + 0.0085), "steel", bev=0.001)     # maniglia di trasporto
# bipiede ripiegato sotto la canna (giunti a cerniera)
for sy in (-1, 1):
    K.cyl((0.74, sy * 0.025, ZB - 0.0265), 0.0045, 0.19, "steel", "X", 12, bev=0.0006, rot=(0, 0.03, 0))
    K.cyl((0.74, sy * 0.025, ZB - 0.027), 0.0058, 0.004, "brass", "Y", 14, bev=0.0004) if False else None
K.box((0.64, 0, ZB - 0.0285), (0.05, 0.075, 0.02), "parker", bev=0.0015); K.cyl((0.64, 0, ZB - 0.0285), 0.0046, 0.08, "steel", "Y", 14, bev=0.0005)
# guardamano, impugnatura a pistola, ponticello e grilletto
K.slab([(0.22, -0.0235), (0.5, -0.0235), (0.5, -0.0075), (0.22, 0.0)], 0.052, (0, 0, 0.0), "wood", rad=0.003, bev=0.0095, seg=4) if False else None
K.slab([(0.23, -0.05), (0.43, -0.05), (0.435, -0.032), (0.435, -0.005), (0.23, -0.005)], 0.056, (0, 0, 0), "wood", rad=0.004, bev=0.011, seg=4)
for i in range(6): K.box((0.25 + i * 0.027, 0, -0.03), (0.005, 0.058, 0.048), "wood", bev=0.0015)
K.slab([(0.0, 0.0), (0.045, 0.0), (0.032, -0.108), (-0.012, -0.112), (-0.03, -0.1)], 0.036, (-0.03, 0, -0.054), "black", rad=0.004, bev=0.0068, seg=4)
for (x, z) in ((-0.02, -0.12), (0.008, -0.12)): pass
K.screw((-0.03, 0.0, -0.166), (0, 0, -1), 0.0045, "steel")
K.slab(strip([(-0.045, -0.055), (-0.045, -0.095), (0.0, -0.104), (0.045, -0.095), (0.05, -0.055)], 0.005, 5), 0.007, (0, 0, 0), "blued", bev=0.0008)
K.slab(strip([(0.008, -0.055), (-0.002, -0.08), (0.006, -0.092)], 0.0058, 3), 0.004, (0, 0, 0), "steel", bev=0.0006)
# calcio in legno con gomma e piastra posteriore
K.slab([(-0.26, 0.04), (-0.4, 0.043), (-0.56, 0.05), (-0.64, 0.058), (-0.645, -0.075), (-0.56, -0.06), (-0.4, -0.05), (-0.26, -0.045)], 0.045, (0, 0, 0), "wood", rad=0.004, bev=0.0095, seg=4)
K.slab([(-0.647, 0.06), (-0.66, 0.06), (-0.668, -0.078), (-0.642, -0.076)], 0.05, (0, 0, 0), "black", rad=0.002, bev=0.0028)
for z in (0.045, -0.06): K.screw((-0.664, 0, z), (-1, 0, 0), 0.0042, "steel", rot=z * 20)
# scatola munizioni appesa (a sinistra = +Y) con nastro di cartucce
K.box((-0.02, 0.1, -0.085), (0.17, 0.082, 0.135), "olive", bev=0.0065, seg=3)
K.box((-0.02, 0.1, -0.0155), (0.13, 0.058, 0.013), "olive", bev=0.003)
K.box((-0.02, 0.1431, -0.085), (0.1, 0.0035, 0.06), "steel", bev=0.0008)                                # targhetta
K.slab(strip([(-0.02, 0.055), (-0.02, 0.1)], 0.012, 2), 0.014, (0, 0, -0.0), "steel", bev=0.001) if False else None
for x in (-0.09, 0.05): K.box((x, 0.1, -0.015), (0.01, 0.062, 0.012), "steel", bev=0.001)          # cerniere
for z in (-0.045, -0.12): K.box((-0.02, 0.1433, z), (0.15, 0.0016, 0.006), "olive", bev=0.0004) if False else None
rounds = 16
for i in range(rounds):
    t = i / (rounds - 1)
    x = -0.02 + 0.012 * math.sin(t * 3.0); y = 0.1 - 0.06 * t + 0.008 * math.sin(t * 6); z = -0.01 + 0.096 * t
    K.lathe((x, y - 0.02, z), [(0, 0), (0, 0.0066), (0.036, 0.0058), (0.04, 0.0045), (0.052, 0.0036), (0.056, 0)], "brass", "Y", 12) if False else None
    K.cyl((x, y, z), 0.0066, 0.044, "brass", "Y", 12, rad2=0.0058, bev=0.0004)
    K.cyl((x, y - 0.026, z), 0.0042, 0.012, "steel", "Y", 10, rad2=0.0018, bev=0.0002)
    K.box((x, y + 0.004, z), (0.016, 0.01, 0.013), "steel", bev=0.0004)                               # maglia del nastro
go(K, "m60_pc")
