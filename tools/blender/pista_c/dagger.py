"""Pugnale da combattimento - pista C. blender -b --python dagger.py -- q=alta|media|all [out=DIR]. Lama lungo +X, Z su, origine all'elsa."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())
reset()
K = Kit("dagger_pc", ["steel", "steel_dull", "leather", "blued", "brass", "black"])
# lama a doppio filo: profilo con punta, spessore reale; sgusci (fuller) e filo come piani smussati
blade = [(0.0, 0.0125), (0.03, 0.0125), (0.15, 0.0115), (0.2, 0.009), (0.235, 0.0), (0.2, -0.009), (0.15, -0.0115), (0.03, -0.0125), (0.0, -0.0125)]
K.slab(blade, 0.0034, (0, 0, 0), "steel", plane="XY", bev=0.0007, seg=2)
for sz in (-1, 1):                                          # filo affilato: due liste inclinate per lato
    K.slab([(0.035, 0.0125), (0.15, 0.0115), (0.2, 0.009), (0.232, 0.0007), (0.2, 0.0072), (0.15, 0.0098), (0.035, 0.0108)], 0.0012, (0, 0, sz * 0.0014), "steel_dull", plane="XY", bev=0.0002, seg=1) if False else None
K.slab([(0.03, 0.0035), (0.17, 0.0033), (0.19, 0.0), (0.17, -0.0033), (0.03, -0.0035)], 0.0043, (0, 0, 0), "steel_dull", plane="XY", bev=0.0006)    # scanalatura centrale (sgusciata scura)
K.slab([(-0.0, 0.015), (0.03, 0.015), (0.03, -0.015), (0.0, -0.015)], 0.0047, (0.0, 0, 0), "steel", plane="XY", bev=0.001) if False else None
# ricasso con marchio, guardia a croce con rigonfi, fornimento
K.box((0.014, 0, 0), (0.028, 0.026, 0.0056), "blued", bev=0.0012)
K.slab([(-0.006, 0.0), (0.0, 0.0), (0.0, 0.0)], 0.001, (0, 0, 0), "steel", plane="XY", bev=0) if False else None
K.slab([(-0.0, 0.048), (-0.012, 0.045), (-0.014, 0.0), (-0.012, -0.045), (0.0, -0.048), (0.008, -0.042), (0.008, 0.042)], 0.012, (0, 0, 0), "blued", plane="XY", rad=0.002, bev=0.0016, seg=3)
for sy in (-1, 1):
    K.lathe((-0.006, sy * 0.048, 0), [(0, 0), (0, 0.0055), (0.005, 0.0055), (0.005, 0)], "blued", "Y", 14) if False else None
    K.cyl((-0.002, sy * 0.049, 0), 0.0048, 0.006, "blued", "Y", 16, bev=0.0008)
K.screw((-0.008, 0.0, 0.0062), (0, 0, 1), 0.0042, "brass") if False else None
# impugnatura in cuoio a dischi con anelli metallici
x0 = -0.012
for i in range(9):
    K.lathe((x0 - i * 0.0105, 0, 0), [(0, 0), (0, 0.0105), (0.0016, 0.0125), (0.0084, 0.0125), (0.0098, 0.0105), (0.0098, 0)], "leather", "X", 24) if False else None
K.lathe((x0, 0, 0), [(0, 0), (0, 0.0108), (-0.09, 0.0108), (-0.09, 0)], "leather", "X", 28) if False else None
for i in range(9):
    xs = x0 - 0.0105 * (i + 1)
    K.lathe((xs, 0, 0), [(0, 0), (0, 0.0098), (0.0016, 0.0118), (0.0089, 0.0118), (0.0105, 0.0098), (0.0105, 0)], "leather", "X", 24)
for i in (0, 4, 8) if False else (-1,):
    pass
K.lathe((x0 - 0.0105 * 9, 0, 0), [(0, 0), (0, 0.0105), (-0.004, 0.0105), (-0.004, 0)], "blued", "X", 24)
# pomolo con vite passante e testa a tappo
K.lathe((x0 - 0.0105 * 9 - 0.004, 0, 0), [(0, 0), (0, 0.0128), (-0.004, 0.0132), (-0.016, 0.012), (-0.022, 0.008), (-0.024, 0)], "blued", "X", 28)
K.screw((x0 - 0.0105 * 9 - 0.0285, 0, 0), (-1, 0, 0), 0.0045, "brass", rot=0.5)
# anelli ottone fra dischi (giunti) e foro per cordino
for xs in (x0 - 0.0105 * 3, x0 - 0.0105 * 6):
    K.cyl((xs, 0, 0), 0.0126, 0.0014, "brass", "X", 24, bev=0.0003)
go(K, "dagger_pc")
