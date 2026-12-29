"""Revolver .44 Magnum generico (nessun marchio), dev FO. blender -b --python magnum.py -- part=body|cyl|rnd|box q=alta|media|all [out=DIR].
Canna lungo +X, Z su, destra = -Y (come le altre armi pista C).
body: telaio a castello con ponte superiore, scudo di culatta, canna lunga con costola ventilata e sottocanna pieno, mire, cane, grilletto, impugnatura in legno.
cyl: tamburo a sei camere con scanalature (origine al centro del telaio, asse del tamburo a CZ). rnd: una cartuccia .44 (origine sul fondello, punta +X).
box: scatola di cartucce aperta (origine sul fondo)."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_card(c): return _mat_out(c, (0.16, 0.02, 0.015), (0.35, 0.2, 0.12), 0.8, 0.0, 0.0, 1, 0.8, 0.3, dirt_a=0.4)
def mat_lead(c): return _mat_out(c, (0.13, 0.13, 0.14), (0.4, 0.4, 0.42), 0.5, 0.9, 0.0, 1, 0.5, 0.1, dirt_a=0.4)
MATLIB.update({"card": mat_card, "lead": mat_lead})
kv0 = run_args(); part = kv0.get("part", "body")
reset()
CZ, CR = 0.006, 0.0225          # asse e raggio del tamburo
CH = 0.0142                     # distanza delle camere dall'asse
BZ = CZ + CH                    # asse della canna = camera in alto

def body():
    K = Kit("magnum_pc", ["blued", "steel", "black", "bore", "wood", "brass"])
    # telaio: ponte superiore, scudo di culatta, ponte anteriore, ponte inferiore
    K.slab([(-0.048, 0.029), (0.040, 0.029), (0.040, 0.037), (0.030, 0.0395), (-0.040, 0.0395), (-0.050, 0.033)], 0.0180, (0, 0, 0), "blued", rad=0.0015, bev=0.0010)
    K.slab([(-0.060, -0.018), (-0.0245, -0.020), (-0.0245, 0.032), (-0.038, 0.037), (-0.050, 0.034), (-0.064, 0.006)], 0.0260, (0, 0, 0), "blued", rad=0.003, bev=0.0016, seg=3)
    K.slab([(0.0245, -0.022), (0.046, -0.014), (0.050, 0.010), (0.040, 0.037), (0.0245, 0.037)], 0.0220, (0, 0, 0), "blued", rad=0.002, bev=0.0012)
    K.slab([(-0.040, -0.0245), (0.035, -0.0235), (0.035, -0.0175), (-0.040, -0.0175)], 0.0170, (0, 0, 0), "blued", bev=0.0008)
    K.cyl((-0.0250, 0, CZ), 0.0190, 0.0016, "blued", "X", 36, bev=0.0004)                          # scudo circolare
    # canna lunga, costola ventilata e sottocanna pieno
    K.lathe((0.040, 0, BZ), [(0, 0), (0, 0.0122), (0.142, 0.0108), (0.146, 0.0100), (0.146, 0.0)], "blued", "X", 36)
    K.lathe((0.1865, 0, BZ), [(0.0, 0), (0.0, 0.0058), (-0.006, 0.0054), (-0.006, 0.0)], "bore", "X", 24)
    K.slab([(0.040, 0.004), (0.176, 0.006), (0.184, 0.011), (0.040, 0.011)], 0.0165, (0, 0, 0), "blued", rad=0.0025, bev=0.0016, seg=3)      # sottocanna
    K.box((0.110, 0, BZ + 0.0172), (0.142, 0.0090, 0.0030), "blued", bev=0.0007)                   # costola
    for k in range(8):
        K.box((0.052 + k * 0.017, 0, BZ + 0.0132), (0.0050, 0.0062, 0.0060), "blued", bev=0.0006)  # ponticelli della costola
    K.slab([(0.160, BZ + 0.018), (0.182, BZ + 0.018), (0.178, BZ + 0.029), (0.170, BZ + 0.029)], 0.0036, (0, 0, 0), "black", bev=0.0005)     # mirino
    K.box((0.1718, 0, BZ + 0.0268), (0.0012, 0.0030, 0.0040), "brass", bev=0.0002)
    for sy in (-1, 1):
        K.box((-0.038, sy * 0.0052, 0.0438), (0.010, 0.0038, 0.0085), "black", bev=0.0005)          # tacca di mira
    K.box((-0.038, 0, 0.0405), (0.014, 0.0150, 0.0030), "black", bev=0.0004)
    K.cyl((0.048, 0, CZ - 0.008), 0.0036, 0.022, "steel", "X", 16, bev=0.0005)                       # asta dell'estrattore
    # cane, grilletto, ponticello, sgancio del tamburo, viti
    K.slab(strip([(-0.052, 0.014), (-0.058, 0.032), (-0.069, 0.043)], 0.0090, 4), 0.0080, (0, 0, 0), "steel", bev=0.0008)
    for k in range(4):
        K.box((-0.0690 - k * 0.0016, 0, 0.0468 - k * 0.0012), (0.0010, 0.0092, 0.0016), "black", bev=0.0002)
    K.slab(strip([(0.012, -0.022), (0.014, -0.048), (0.000, -0.062), (-0.028, -0.060), (-0.040, -0.040)], 0.0042, 6), 0.0130, (0, 0, 0), "blued", bev=0.0009)
    K.slab(strip([(-0.012, -0.022), (-0.015, -0.036), (-0.020, -0.048)], 0.0056, 4), 0.0060, (0, 0, 0), "steel", bev=0.0008)
    K.box((-0.040, 0.0140, 0.010), (0.011, 0.0034, 0.0085), "steel", bev=0.0008)                    # sgancio (lato sinistro)
    for sy in (-1, 1):
        for x, z in ((-0.046, -0.010), (-0.032, -0.012), (0.034, -0.012)):
            K.screw((x, sy * 0.0128, z), (0, sy, 0), 0.0024, "steel", rot=x * 80)
    # impugnatura: telaio e guancette in legno
    GRIP = [(-0.066, 0.004), (-0.044, -0.016), (-0.040, -0.032), (-0.050, -0.070), (-0.060, -0.105), (-0.064, -0.122),
            (-0.112, -0.124), (-0.116, -0.112), (-0.100, -0.070), (-0.090, -0.035), (-0.078, -0.010)]
    K.slab(GRIP, 0.0190, (0, 0, 0), "blued", rad=0.006, bev=0.0012, seg=3, n=4)
    PAN = [(-0.064, -0.010), (-0.047, -0.022), (-0.0445, -0.034), (-0.054, -0.070), (-0.064, -0.105), (-0.068, -0.119),
           (-0.108, -0.121), (-0.111, -0.111), (-0.096, -0.070), (-0.086, -0.036), (-0.076, -0.016)]
    for sy in (-1, 1):
        K.slab(PAN, 0.0085, (0, sy * 0.0128, 0), "wood", rad=0.008, bev=0.0034, seg=3, n=4)
        K.screw((-0.078, sy * 0.0172, -0.062), (0, sy, 0), 0.0042, "brass", cross=False)
    K.torus((-0.090, 0, -0.127), 0.0032, 0.0009, "steel", "Y", 18, 6)
    return K

def cyl():
    K = Kit("magnum_cyl_pc", ["blued", "steel", "black", "bore"])
    K.lathe((-0.0232, 0, CZ), [(0, 0), (0, CR - 0.0015), (0.0015, CR), (0.0445, CR), (0.0462, CR - 0.0018), (0.0462, 0.0)], "blued", "X", 48)
    for i in range(6):
        a = i * PI / 3
        y, z = math.sin(a), math.cos(a)
        K.cyl((0.0231, y * CH, CZ + z * CH), 0.0060, 0.0012, "bore", "X", 18, bev=0.0)              # bocche delle camere
        K.cyl((-0.0233, y * CH, CZ + z * CH), 0.0060, 0.0010, "bore", "X", 18, bev=0.0)
        b = a + PI / 6                                                                              # scanalature fra le camere
        K.rod((0.001, math.sin(b) * (CR - 0.0003), CZ + math.cos(b) * (CR - 0.0003)), (0.0236, math.sin(b) * (CR - 0.0003), CZ + math.cos(b) * (CR - 0.0003)), 0.0046, "black", 10, 0.0046, 0.001)
        K.box((-0.012, math.sin(b) * CR, CZ + math.cos(b) * CR), (0.0060, 0.0030, 0.0030), "black", rot=(-b, 0, 0), bev=0.0004)   # tacche di blocco
    K.cyl((-0.0240, 0, CZ), 0.0058, 0.0022, "steel", "X", 6, bev=0.0004)                            # stella dell'estrattore
    K.rod((0.023, 0, CZ), (0.040, 0, CZ), 0.0032, "steel", 12, 0.0032, 0.0004)                      # perno
    return K

def rnd():
    K = Kit("magnum_rnd_pc", ["brass", "lead", "steel"])
    K.lathe((-0.0020, 0, 0), [(0, 0), (0, 0.0062), (0.0017, 0.0062), (0.0022, 0.0055), (0.0330, 0.0055), (0.0330, 0.0)], "brass", "X", 16)
    K.lathe((0.0310, 0, 0), [(0, 0), (0, 0.0052), (0.006, 0.0052), (0.0105, 0.0040), (0.0135, 0.0018), (0.0135, 0.0)], "lead", "X", 16)
    K.cyl((-0.0021, 0, 0), 0.0022, 0.0004, "steel", "X", 10, bev=0.0)                               # innesco
    return K

def box_():
    K = Kit("magnum_box_pc", ["card", "brass", "lead", "black"])
    L_, W_, H_ = 0.130, 0.085, 0.040
    K.box((0, 0, 0.002), (L_, W_, 0.004), "card", bev=0.0008)
    for sy in (-1, 1):
        K.box((0, sy * (W_ / 2 - 0.0015), H_ / 2), (L_, 0.003, H_), "card", bev=0.0008)
    for sx in (-1, 1):
        K.box((sx * (L_ / 2 - 0.0015), 0, H_ / 2), (0.003, W_, H_), "card", bev=0.0008)
    K.box((0, 0, H_ * 0.55), (L_ - 0.008, W_ - 0.008, 0.004), "black", bev=0.0005)                  # vassoio forato
    for i in range(6):
        for j in range(4):
            x, y = -0.047 + i * 0.0188, -0.027 + j * 0.018
            K.cyl((x, y, H_ * 0.55 + 0.013), 0.0055, 0.024, "brass", "Z", 14, bev=0.0003)
            K.lathe((x, y, H_ * 0.55 + 0.025), [(0, 0), (0, 0.0052), (0.004, 0.0048), (0.0095, 0.0022), (0.0095, 0.0)], "lead", "Z", 12) if False else K.cyl((x, y, H_ * 0.55 + 0.028), 0.0048, 0.006, "lead", "Z", 12, bev=0.0022)
    K.box((0, -W_ / 2 - 0.022, H_ + 0.004), (L_, 0.050, 0.003), "card", rot=(-0.25, 0, 0), bev=0.0006)     # linguetta aperta
    return K

if part == "body":
    go(body(), "magnum_pc")
elif part == "cyl":
    go(cyl(), "magnum_cyl_pc")
elif part == "rnd":
    go(rnd(), "magnum_rnd_pc")
else:
    go(box_(), "magnum_box_pc")
