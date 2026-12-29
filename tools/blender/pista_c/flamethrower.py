"""Lanciafiamme generico - pista C. blender -b --python flamethrower.py -- q=alta|media|all [out=DIR]. Canna lungo +X, Z su; serbatoio a sinistra (-Y come il modello precedente)."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())
reset()
K = Kit("flame_pc", ["olive", "blued", "brass", "rubber", "wood", "steel", "black", "bore"])
Z0 = 0.03
# canna interna, manica termica forata con anelli, ugello, tubicino pilota (con ugello d'ottone)
K.lathe((-0.05, 0, Z0), [(0, 0), (0, 0.017), (0.94, 0.017), (0.94, 0)], "blued", "X", 28)
K.lathe((-0.05, 0, Z0), [(0, 0), (0, 0.034), (0.56, 0.034), (0.56, 0)], "steel", "X", 32) if False else None
K.lathe((-0.02, 0, Z0), [(0, 0.0345), (0.55, 0.0345), (0.55, 0.031), (0.0, 0.031)], "steel", "X", 32) if False else None
K.cyl((0.24, 0, Z0), 0.0345, 0.56, "steel", "X", 32, bev=0.0008)
for k in range(12): K.cyl((-0.03 + k * 0.05, 0, Z0), 0.0392, 0.012, "olive", "X", 32, bev=0.0012)
for k in range(9):
    for q in range(8):
        a = q * math.pi / 4
        K.box((0.0 + k * 0.058 + 0.02, math.cos(a) * 0.0355, Z0 + math.sin(a) * 0.0355), (0.016, 0.0055, 0.0055), "bore", rot=(a, 0, 0), bev=0.0003)
K.lathe((0.6, 0, Z0), [(0, 0), (0, 0.03), (0.02, 0.03), (0.1, 0.0145), (0.1, 0.012), (0.12, 0.012), (0.12, 0.0165), (0.132, 0.0165), (0.132, 0.0)], "blued", "X", 32)
K.lathe((0.732, 0, Z0), [(0, 0), (0, 0.0082), (0.004, 0.0082), (0.004, 0)], "bore", "X", 24)
K.cyl((0.66, 0, Z0 + 0.036), 0.0035, 0.13, "brass", "X", 12, bev=0.0004)
K.lathe((0.72, 0, Z0 + 0.036), [(0, 0), (0, 0.0042), (0.014, 0.0035), (0.014, 0)], "brass", "X", 12)
# corpo valvola e impugnature
K.slab([(-0.15, 0.05), (0.05, 0.05), (0.052, -0.05), (-0.15, -0.05)], 0.072, (0, 0, 0), "olive", rad=0.006, bev=0.0035, seg=3)
K.box((0.0, 0, 0.0), (0.12, 0.076, 0.05), "blued", bev=0.003)
for sy in (-1, 1):
    for (x, z) in ((-0.12, 0.03), (0.02, 0.03), (-0.12, -0.03), (0.02, -0.03)): K.screw((x, sy * 0.0365, z), (0, sy, 0), 0.0038, "steel", rot=x * 40 + sy, cross=sy > 0) if False else K.screw((x, sy * 0.0365 if False else sy * 0.0385, z), (0, sy, 0), 0.0038, "steel", rot=x * 40)
K.slab([(0.0, 0.0), (0.05, 0.0), (0.038, -0.14), (-0.01, -0.145), (-0.03, -0.12)], 0.04, (-0.1, 0, -0.04), "wood", rad=0.004, bev=0.0075, seg=4)
K.screw((-0.07, 0.0215, -0.11), (0, 1, 0), 0.0036, "brass")
K.slab(strip([(-0.06, -0.045), (-0.04, -0.075), (0.0, -0.08), (0.03, -0.045)], 0.005, 4), 0.006, (0, 0, 0), "blued", bev=0.0007)
K.slab(strip([(0.0, -0.047), (-0.008, -0.062), (-0.003, -0.07)], 0.0055, 3), 0.004, (0, 0, 0), "steel", bev=0.0006)
K.slab([(0.0, 0.0), (0.05, 0.0), (0.044, -0.13), (-0.004, -0.135)], 0.04, (0.3, 0, -0.045), "wood", rad=0.004, bev=0.0075, seg=4)     # impugnatura anteriore
K.box((0.32, 0, -0.04), (0.012, 0.044, 0.005), "olive", bev=0.001) if False else None
# serbatoio: piu' piccolo, sul fianco sinistro (quello che si vede in prima persona) fra le due impugnature, senza coprire le mani;
# fondello bombato, cinghie con fibbie, bocchettone di carico, raccordo e tubo corrugato fino al corpo valvola
TY, TZ, TR = 0.08, -0.028, 0.04
TX = -0.085      # arretramento: la mano anteriore resta visibile davanti al serbatoio
K.lathe((TX - 0.035, TY, TZ), [(0, 0), (0, 0.019), (0.005, 0.032), (0.016, TR), (0.174, TR), (0.185, 0.032), (0.19, 0.019), (0.19, 0)], "olive", "X", 36)
for x in (TX + 0.008, TX + 0.11):
    K.cyl((x, TY, TZ), TR + 0.003, 0.02, "rubber", "X", 36, bev=0.001)
    K.box((x, TY, TZ + TR + 0.004), (0.014, 0.016, 0.006), "steel", bev=0.001)       # fibbie
    K.screw((x, TY + 0.004, TZ + TR + 0.007), (0, 0, 1), 0.0034, "steel", rot=x * 30)
    K.box((x, 0.044, 0.012), (0.016, 0.056, 0.008), "blued", bev=0.001)              # staffe verso la canna
K.lathe((TX + 0.06, TY, TZ + TR - 0.004), [(0, 0), (0, 0.016), (0.01, 0.016), (0.013, 0.013), (0.022, 0.013), (0.022, 0)], "brass", "Z", 24)
K.lathe((TX + 0.06, TY, TZ + TR + 0.018), [(0, 0), (0, 0.017), (0.004, 0.017), (0.004, 0)], "blued", "Z", 24)
K.cyl((TX - 0.043, TY, TZ), 0.01, 0.022, "brass", "X", 16, bev=0.0006)                    # uscita posteriore
K.rod((TX - 0.052, TY, TZ), (TX - 0.06, 0.06, 0.0), 0.0085, "rubber", 12)
K.rod((TX - 0.06, 0.06, 0.0), (-0.135, 0.032, 0.012), 0.0085, "rubber", 12)
for t in range(1, 6):
    a, b = Vector((TX - 0.052, TY, TZ)), Vector((TX - 0.06, 0.06, 0.0)); d = (b - a).normalized()
    K.rod(a.lerp(b, t / 6) - d * 0.0016, a.lerp(b, t / 6) + d * 0.0016, 0.0103, "rubber", 12)
# manometro con quadrante e volantino rosso (valvola) a destra (+Y)
K.cyl((-0.06, -0.0475, 0.02), 0.021, 0.014, "steel", "Y", 28, bev=0.0012)
K.cyl((-0.06, -0.0558, 0.02), 0.0165, 0.003, "black", "Y", 28, bev=0.0003)
for i in range(11):
    a = math.radians(-210 + i * 24)
    K.box((-0.06 + math.cos(a) * 0.0135, -0.0575, 0.02 + math.sin(a) * 0.0135), (0.0016, 0.0008, 0.0045), "steel", rot=(0, a + PI / 2, 0), bev=0) if False else None
K.box((-0.06 + 0.005, -0.0578, 0.02 + 0.006), (0.014, 0.0008, 0.0014), "brass", rot=(0, 0.7, 0), bev=0.0001)
K.cyl((0.0, -0.0445, -0.012), 0.0065, 0.016, "steel", "Y", 14, bev=0.0006)
K.knurl((0.0, -0.056, -0.012), 0.016, 0.014, "olive", "Y", 14, 0.0014) if False else None
K.cyl((0.0, -0.056, -0.012), 0.016, 0.012, "brass", "Y", 24, bev=0.001)
for q in range(6):
    a = q * PI / 3
    K.box((0.0 + math.cos(a) * 0.0105, -0.064, -0.012 + math.sin(a) * 0.0105), (0.006, 0.01, 0.006), "brass", bev=0.0007)
go(K, "flame_pc")
