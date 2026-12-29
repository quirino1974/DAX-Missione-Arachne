"""Torcia a mano (viewmodel e pickup) - pista C. blender -b --python torch.py -- q=alta|media|all [out=DIR].
Fascio lungo +X, Z su, origine al centro dell'impugnatura. Corpo anodizzato con zigrinatura, interruttore laterale in gomma,
coda con pulsante e passante, testa con alette, ghiera dentellata, riflettore, LED e lente."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())
reset()
K = Kit("torch_pc", ["black", "steel", "steel_dull", "rubber", "glass", "brass", "blued"])
# tubo corpo
K.lathe((-0.085, 0, 0), [(0, 0.0125), (0.005, 0.0138), (0.012, 0.0138), (0.12, 0.0138), (0.125, 0.0125)], "black", "X", 36)
# zigrinatura a presa
K.knurl((-0.045, 0, 0), 0.0143, 0.05, "black", "X", ridges=36, depth=0.0006)
K.knurl((0.005, 0, 0), 0.0143, 0.03, "black", "X", ridges=36, depth=0.0006)
# giunti ad anello fra le sezioni
for x in (-0.07, 0.022):
    K.cyl((x, 0, 0), 0.0147, 0.0025, "steel_dull", "X", 36, bev=0.0004)
# coda: tappo, pulsante in gomma, passante
K.cyl((-0.094, 0, 0), 0.0148, 0.012, "steel_dull", "X", 36, bev=0.0015)
K.cyl((-0.102, 0, 0), 0.0075, 0.008, "rubber", "X", 24, rad2=0.0068, bev=0.0012)
K.torus((-0.094, 0, -0.0175), 0.0055, 0.0011, "steel", "Y", 18, 8)
K.cyl((-0.094, 0, -0.0125), 0.0028, 0.004, "steel_dull", "X", 12, bev=0.0004)
for a in range(3):
    ang = a * 2.0944 + 0.4
    K.screw((-0.1005, 0.0112 * math.cos(ang), 0.0112 * math.sin(ang)), (-1, 0, 0), 0.0012, "steel", rot=ang)
# interruttore laterale (destra=-Y quando impugnata): cornice, pulsante e anello
K.box((-0.03, 0, 0.0135), (0.028, 0.016, 0.004), "steel_dull", bev=0.0008)
K.box((-0.03, 0, 0.0158), (0.018, 0.011, 0.0035), "rubber", bev=0.0012)
for sx in (-1, 1):
    K.screw((-0.03 + sx * 0.0115, 0, 0.0152), (0, 0, 1), 0.0014, "steel", rot=0.6 * sx)
# testa: cono, alette di raffreddamento, ghiera dentellata
K.lathe((0.032, 0, 0), [(0, 0.0148), (0.006, 0.0165), (0.02, 0.0255), (0.044, 0.0275)], "steel_dull", "X", 40)
for i in range(5):
    K.cyl((0.043 + i * 0.0045, 0, 0), 0.0262 + 0.0002 * i, 0.0022, "steel_dull", "X", 40, bev=0.0004)
K.cyl((0.0775, 0, 0), 0.0295, 0.013, "blued", "X", 40, bev=0.0012)
for i in range(14):
    a = i * 2 * PI / 14
    K.box((0.0855, 0.0295 * math.sin(a), 0.0295 * math.cos(a)), (0.007, 0.0045, 0.0045), "blued", rot=(-a, 0, 0), bev=0.0007)
# riflettore a coppa cromato, LED, lente
K.lathe((0.0755, 0, 0), [(0, 0.0245), (-0.006, 0.0215), (-0.012, 0.0155), (-0.017, 0.0085), (-0.0195, 0.003)], "steel", "X", 40)
K.cyl((0.0575, 0, 0), 0.0035, 0.004, "brass", "X", 16, bev=0.0005)
K.cyl((0.0575 + 0.0028, 0, 0), 0.0022, 0.002, "glass", "X", 16, bev=0.0002)
K.cyl((0.0845, 0, 0), 0.0265, 0.0035, "glass", "X", 40, bev=0.0006)
K.torus((0.0824, 0, 0), 0.0268, 0.0014, "rubber", "X", 40, 8)
# cordino da polso (passante e nodo)
K.rod((-0.094, 0, -0.0215), (-0.12, 0, -0.04), 0.0012, "black", 6)
go(K, "torch_pc")
