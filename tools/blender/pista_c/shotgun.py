"""Fucile a pompa (generico, nessun marchio) - pista C. blender -b --python shotgun.py -- q=alta|media|all [out=DIR]
Canna lungo +X, Z su, origine al centro del castello. Parti: canna con bocca incassata e mirino a perlina, tubo serbatoio con tappo a vite, fascette,
castello con finestra di espulsione e otturatore visibile, slitta a pompa in legno con nervature e barre di scorrimento, calcio con calciolo in gomma zigrinato."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())
reset()
K = Kit("shotgun_pc", ["blued", "parker", "wood", "rubber", "steel", "black", "brass", "bore"])
Z_B = 0.022; Z_T = 0.0008
# ---- canna (profilo con bocca incassata) + anima nera
K.lathe((0.03, 0, Z_B), [(0, 0), (0, 0.0094), (0.70, 0.0094), (0.73, 0.0092), (0.75, 0.0095), (0.75, 0.0074), (0.742, 0.0072), (0.742, 0)], "blued", "X", 40)
K.cyl((0.774, 0, Z_B), 0.0071, 0.002, "bore", "X", 32, bev=0)
K.cyl((0.766, 0, Z_B), 0.0098, 0.012, "blued", "X", 40, bev=0.0006)         # volata ingrossata
# mirino a perlina: basetta + stelo + perla d'ottone
K.box((0.715, 0, Z_B + 0.0108), (0.022, 0.0075, 0.005), "blued", bev=0.0012)
K.lathe((0.715, 0, Z_B + 0.0128), [(0, 0), (0, 0.0016), (0.006, 0.0013), (0.007, 0)], "brass", "Z", 14)
# ---- tubo serbatoio e tappo
K.lathe((0.05, 0, Z_T), [(0, 0), (0, 0.0105), (0.55, 0.0105), (0.55, 0.0)], "blued", "X", 36)
K.lathe((0.595, 0, Z_T), [(0, 0), (0, 0.0098), (0.004, 0.0112), (0.018, 0.0112), (0.021, 0.0098), (0.021, 0)], "parker", "X", 36)
K.screw((0.6165, 0, Z_T), (1, 0, 0), 0.0048, "steel", rot=0.6)
# fascette canna-tubo
for xb in (0.38, 0.70):
    K.box((xb, 0, (Z_B + Z_T) / 2), (0.012, 0.0125, 0.021), "parker", bev=0.0012)
K.cyl((0.38, 0, Z_B), 0.0113, 0.012, "parker", "X", 28, bev=0.0008)
K.cyl((0.38, 0, Z_T), 0.0120, 0.012, "parker", "X", 28, bev=0.0008)
K.screw((0.38, 0.0063, (Z_B + Z_T) / 2), (0, 1, 0), 0.0033, "steel")
K.screw((0.38, -0.0063, (Z_B + Z_T) / 2), (0, -1, 0), 0.0033, "steel", rot=1.1)
# ---- castello: nucleo, piastre laterali con finestra, fondello
rec = [(-0.125, 0.036), (0.095, 0.036), (0.108, 0.03), (0.108, -0.034), (0.07, -0.038), (-0.125, -0.038)]
K.slab(rec, 0.027, (0, 0, 0), "black", rad=0.004, bev=0.001)
for sgn in (1, -1):
    y = sgn * 0.0155
    if sgn == 1:
        K.slab(rec, 0.0045, (0, y, 0), "parker", rad=0.004, bev=0.0014, seg=3)
    else:   # lato destro con finestra di espulsione (cornice di 4 piastre)
        K.box((-0.108, y, 0.0), (0.034, 0.0045, 0.074), "parker", bev=0.0014)
        K.box((0.087, y, 0.0), (0.042, 0.0045, 0.074), "parker", bev=0.0014)
        K.box((-0.0105, y, 0.0285), (0.1, 0.0045, 0.0175), "parker", bev=0.0014)
        K.box((-0.0105, y, -0.0245), (0.1, 0.0045, 0.0265), "parker", bev=0.0014)
# otturatore visibile nella finestra + estrattore
K.box((-0.022, -0.0105, 0.0105), (0.085, 0.012, 0.016), "steel", bev=0.0015)
K.box((-0.022, -0.0168, 0.0105), (0.07, 0.0012, 0.004), "black", bev=0.0003)
K.box((0.014, -0.0125, 0.0165), (0.012, 0.004, 0.0035), "brass", bev=0.0006)
# bindella sul castello + feritoie antiriflesso
K.slab([(-0.12, 0.0), (0.09, 0.0), (0.09, 0.0045), (-0.12, 0.0045)], 0.014, (0, 0, 0.0385), "parker", bev=0.0008)
for i in range(14): K.box((-0.115 + i * 0.0145, 0, 0.0412), (0.0035, 0.012, 0.001), "black", bev=0.0002)
# viti dei fianchi
for (x, z) in ((-0.1, 0.027), (0.075, 0.025), (-0.1, -0.028), (0.08, -0.03)):
    K.screw((x, 0.0178, z), (0, 1, 0), 0.0038, "steel", rot=x * 30)
    K.screw((x, -0.0178, z), (0, -1, 0), 0.0038, "steel", cross=True, rot=z * 40)
# perno del grilletto e del cane (giunti)
for (x, z) in ((-0.03, -0.045), (-0.07, -0.043)):
    K.cyl((x, 0, z), 0.0034, 0.04, "steel", "Y", 14, bev=0.0006)
# ---- gruppo scatto, ponticello, grilletto, sicura
K.slab([(-0.08, -0.034), (0.065, -0.034), (0.07, -0.058), (-0.075, -0.058)], 0.023, (0, 0, 0), "blued", rad=0.003, bev=0.0012)
guard = strip([(-0.075, -0.056), (-0.07, -0.075), (-0.05, -0.088), (-0.01, -0.09), (0.02, -0.082), (0.03, -0.058)], 0.005, 6)
K.slab(guard, 0.0046, (0, 0, 0), "blued", bev=0.0008, seg=2)
K.slab(strip([(-0.003, -0.055), (-0.008, -0.07), (-0.0025, -0.079)], 0.005), 0.0032, (0, 0, 0), "steel", bev=0.0006)    # grilletto
K.cyl((-0.067, 0.0, -0.036), 0.0045, 0.03, "black", "Y", 18, bev=0.0006)                                                  # sicura a pulsante
K.cyl((-0.067, 0.016, -0.036), 0.0046, 0.003, "steel", "Y", 18, bev=0.0006)
K.cyl((-0.067, -0.016, -0.036), 0.0046, 0.003, "brass", "Y", 18, bev=0.0006)
# sportello di caricamento sotto + leva di sgancio
K.slab([(0.0, -0.052), (0.05, -0.052), (0.054, -0.062), (-0.004, -0.062)], 0.018, (0, 0, -0.0), "steel", bev=0.0008)
K.box((0.062, -0.0, -0.052), (0.012, 0.01, 0.006), "parker", bev=0.0008)
# ---- slitta a pompa in legno con nervature e barre
fore = [(0.17, 0.0075), (0.43, 0.0075), (0.44, -0.0), (0.44, -0.021), (0.425, -0.027), (0.185, -0.027), (0.17, -0.02)]
K.slab(fore, 0.046, (0, 0, 0), "wood", rad=0.006, bev=0.011, seg=4)
for i in range(9):
    K.slab([(0.0, 0.004), (0.0045, 0.004), (0.0045, -0.026), (0.0, -0.026)], 0.0485, (0.31 + i * 0.0085, 0, 0), "wood", bev=0.0016, seg=2) if False else None
for i in range(8):
    K.box((0.27 + i * 0.0105, 0, -0.012), (0.0045, 0.0485, 0.032), "wood", bev=0.0013)
K.box((0.425, 0, -0.012), (0.009, 0.0475, 0.034), "parker", bev=0.0014)      # fascia anteriore in metallo
K.box((0.175, 0, -0.011), (0.01, 0.0475, 0.034), "parker", bev=0.0014)       # fascia posteriore
for sy in (-1, 1):
    K.cyl((0.14, sy * 0.016, -0.003), 0.0028, 0.07, "steel", "X", 12, bev=0.0004)      # barre di scorrimento
    K.cyl((0.14, sy * 0.016, -0.003), 0.0028, 0.07, "steel", "X", 12, bev=0.0004)
# ---- calcio in legno con collo, piastra posteriore e calciolo in gomma
stock = [(-0.12, 0.032), (-0.22, 0.03), (-0.3, 0.028), (-0.44, 0.04), (-0.565, 0.052), (-0.572, 0.0), (-0.568, -0.062),
         (-0.45, -0.044), (-0.32, -0.043), (-0.2, -0.045), (-0.125, -0.037)]
K.slab(stock, 0.036, (0, 0, 0), "wood", rad=0.004, bev=0.0085, seg=4)
K.slab([(-0.575, 0.054), (-0.585, 0.054), (-0.592, -0.066), (-0.57, -0.066)], 0.04, (0, 0, 0), "rubber", rad=0.003, bev=0.003, seg=2)
for i in range(7):                                                              # zigrinatura del calciolo
    K.box((-0.589 + 0.0, 0, 0.044 - i * 0.0155), (0.0014, 0.041, 0.0035), "rubber", bev=0.0006)
K.screw((-0.581, 0.0, 0.042), (-1, 0, 0), 0.0042, "steel")
K.screw((-0.575, 0.0, -0.052), (-1, 0, 0), 0.0042, "steel", rot=0.8)
# anello di sicurezza fra legno e castello + vite passante del calcio
K.slab([(-0.135, 0.039), (-0.125, 0.039), (-0.125, -0.04), (-0.135, -0.04)], 0.031, (0, 0, 0), "parker", bev=0.001)
K.slab([(-0.285, 0.0), (-0.12, 0.0), (-0.12, 0.003), (-0.285, 0.002)], 0.014, (0, 0, 0.0285), "parker", bev=0.0006) if False else None
K.cyl((-0.268, 0, 0.0285), 0.0034, 0.045, "steel", "Z", 12, bev=0.0004)
# attacchi cinghia: anello sul tappo del tubo e perno sul calcio
K.lathe((-0.3, 0.0, -0.043), [(0, 0), (0, 0.0035), (0.0035, 0.0035), (0.0035, 0)], "steel", "Y", 12)
K.lathe((0.0, -0.0, 0.0), [(0, 0), (0, 0.0001)], "steel", "Y", 6) if False else None
go(K, "shotgun_pc")
