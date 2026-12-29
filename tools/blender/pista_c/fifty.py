"""Grossa pistola semiautomatica .50 generica (nessun marchio), dev FQ. blender -b --python fifty.py -- part=body|slide|mag|box q=alta|media|all [out=DIR].
Canna lungo +X, Z su, destra = -Y. L'impugnatura sta dove sta quella della .44 (magnum.py): le mani sono le stesse (arms_magnum).
body: fusto, guardamano, grilletto, cane, canna fissa a sezione triangolare con slitta per ottiche, mirino, guancette in gomma.
slide: carrello posteriore con zigrinature, tacca di mira e le due aste laterali (arretra allo sparo).
mag: caricatore con cartuccia in cima (modellato al suo posto; in ricarica scorre lungo l'impugnatura). box: scatola di cartucce .50."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_card(c): return _mat_out(c, (0.025, 0.05, 0.022), (0.3, 0.24, 0.12), 0.8, 0.0, 0.0, 1, 0.8, 0.3, dirt_a=0.4)
def mat_lead(c): return _mat_out(c, (0.45, 0.2, 0.08), (0.7, 0.4, 0.2), 0.35, 1.0, 0.0, 1, 0.3, 0.05, dirt_a=0.4)      # palla blindata (rame)
MATLIB.update({"card": mat_card, "copper": mat_lead})
part = run_args().get("part", "body")
reset()
BZ = 0.022                      # asse della canna

def body():
    K = Kit("fifty_pc", ["steel_dull", "black", "bore", "rubber", "steel", "brass"])
    # canna fissa a sezione triangolare, piu' alta del carrello
    sec = [(-0.0145, 0.006), (0.0145, 0.006), (0.0145, 0.0225), (0.0068, 0.0405), (-0.0068, 0.0405), (-0.0145, 0.0225)]
    K.slab(sec, 0.143, (0.1135, 0, 0), "steel_dull", plane="YZ", bev=0.0012)
    K.lathe((0.1855, 0, BZ), [(0.0, 0), (0.0, 0.0074), (-0.010, 0.0066), (-0.010, 0.0)], "bore", "X", 24)
    K.torus((0.1853, 0, BZ), 0.0082, 0.0009, "steel", "X", 28, 6)                                     # corona
    K.box((0.112, 0, 0.0420), (0.136, 0.0118, 0.0034), "black", bev=0.0006)                          # slitta
    for k in range(10):
        K.box((0.054 + k * 0.0128, 0, 0.0444), (0.0062, 0.0130, 0.0022), "black", bev=0.0004)
    K.slab([(0.164, 0.0440), (0.183, 0.0440), (0.181, 0.0545), (0.173, 0.0545)], 0.0042, (0, 0, 0), "black", bev=0.0005)      # mirino
    K.box((0.1738, 0, 0.0522), (0.0012, 0.0034, 0.0040), "brass", bev=0.0002)
    for sy in (-1, 1):
        K.box((0.112, sy * 0.0147, 0.0170), (0.112, 0.0012, 0.0050), "black", bev=0.0003)             # scanalatura sul fianco
    # fusto con castello sotto il carrello e sottocanna squadrato
    K.slab([(-0.064, -0.020), (0.052, -0.020), (0.060, -0.012), (0.158, -0.010), (0.168, 0.006), (-0.070, 0.006)], 0.0270, (0, 0, 0), "steel_dull", rad=0.0016, bev=0.0012)
    for k in range(4):
        K.box((0.098 + k * 0.014, 0, -0.0108), (0.0050, 0.0200, 0.0024), "black", bev=0.0004)        # tacche del sottocanna
    # ponticello squadrato, grilletto, cane, sicura, pulsante del caricatore, viti
    K.slab(strip([(0.024, -0.018), (0.022, -0.048), (0.010, -0.064), (-0.028, -0.062), (-0.042, -0.040)], 0.0048, 5), 0.0150, (0, 0, 0), "steel_dull", bev=0.0009)
    K.slab(strip([(-0.011, -0.018), (-0.014, -0.034), (-0.020, -0.048)], 0.0062, 4), 0.0068, (0, 0, 0), "black", bev=0.0008)
    K.slab(strip([(-0.064, 0.002), (-0.076, 0.020), (-0.090, 0.030)], 0.0100, 4), 0.0085, (0, 0, 0), "steel", bev=0.0008)
    for k in range(4):
        K.box((-0.0895 - k * 0.0018, 0, 0.0342 - k * 0.0014), (0.0011, 0.0095, 0.0017), "black", bev=0.0002)
    for sy in (-1, 1):
        K.cyl((-0.052, sy * 0.0142, -0.006), 0.0052, 0.0030, "black", "Y", 20, bev=0.0005)
        K.box((-0.043, sy * 0.0156, -0.006), (0.018, 0.0028, 0.0064), "black", bev=0.0008)            # leva della sicura
        K.screw((0.034, sy * 0.0136, -0.009), (0, sy, 0), 0.0030, "steel", rot=40)
        K.screw((-0.012, sy * 0.0136, -0.008), (0, sy, 0), 0.0022, "steel", rot=110)
    K.cyl((-0.026, -0.0152, -0.030), 0.0046, 0.0036, "black", "Y", 18, bev=0.0006)
    # impugnatura massiccia e guancette in gomma puntinata
    GRIP = [(-0.066, 0.004), (-0.044, -0.016), (-0.040, -0.032), (-0.048, -0.070), (-0.058, -0.105), (-0.062, -0.122),
            (-0.112, -0.124), (-0.116, -0.112), (-0.101, -0.070), (-0.092, -0.035), (-0.082, -0.008)]
    K.slab(GRIP, 0.0210, (0, 0, 0), "steel_dull", rad=0.006, bev=0.0012, seg=3, n=4)
    PAN = [(-0.066, -0.010), (-0.047, -0.022), (-0.0445, -0.034), (-0.0525, -0.070), (-0.0620, -0.105), (-0.066, -0.117),
           (-0.108, -0.119), (-0.111, -0.110), (-0.097, -0.070), (-0.088, -0.036), (-0.078, -0.012)]
    for sy in (-1, 1):
        K.slab(PAN, 0.0085, (0, sy * 0.0130, 0), "rubber", rad=0.008, bev=0.0030, seg=3, n=4)
        K.screw((-0.079, sy * 0.0174, -0.062), (0, sy, 0), 0.0044, "steel")
    return K

def slide():
    K = Kit("fifty_slide_pc", ["steel_dull", "black", "steel", "bore"])
    sec = [(-0.0148, 0.0062), (0.0148, 0.0062), (0.0148, 0.0250), (0.0095, 0.0385), (-0.0095, 0.0385), (-0.0148, 0.0250)]
    K.slab(sec, 0.108, (-0.0125, 0, 0), "steel_dull", plane="YZ", bev=0.0012)                        # da -0.0665 a 0.0415
    for sy in (-1, 1):
        for k in range(6):
            K.box((-0.058 + k * 0.0062, sy * 0.0150, 0.0170), (0.0024, 0.0016, 0.0200), "black", rot=(0, 0.28, 0), bev=0.0003)
        K.slab([(0.040, 0.0064), (0.100, 0.0064), (0.094, 0.0120), (0.040, 0.0150)], 0.0022, (0, sy * 0.0156, 0), "steel", bev=0.0005)   # aste laterali
        K.box((-0.060, sy * 0.0052, 0.0435), (0.011, 0.0042, 0.0100), "black", bev=0.0005)            # tacca di mira
    K.box((-0.060, 0, 0.0400), (0.016, 0.0160, 0.0034), "black", bev=0.0004)
    K.box((-0.006, -0.0150, 0.0240), (0.034, 0.0014, 0.0130), "bore", bev=0.0003)                    # finestra di espulsione
    K.box((-0.012, -0.0160, 0.0250), (0.012, 0.0010, 0.0030), "steel", bev=0.0002)                   # estrattore
    return K

def _round(K, x, y, z, axis="X"):
    K.lathe((x, y, z), [(0, 0), (0, 0.0068), (0.0016, 0.0068), (0.0022, 0.0056), (0.0034, 0.0068), (0.0300, 0.0068), (0.0300, 0.0)], "brass", axis, 16)
    off = {"X": (0.029, 0, 0), "Z": (0, 0, 0.029)}[axis]
    K.lathe((x + off[0], y + off[1], z + off[2]), [(0, 0), (0, 0.0063), (0.005, 0.0062), (0.0095, 0.0046), (0.0115, 0.0024), (0.0115, 0.0)], "copper", axis, 16)

def mag():
    K = Kit("fifty_mag_pc", ["black", "steel", "brass", "copper"])
    K.slab([(-0.052, -0.012), (-0.074, -0.012), (-0.104, -0.122), (-0.064, -0.120)], 0.0165, (0, 0, 0), "steel", bev=0.0012)
    K.slab([(-0.058, -0.121), (-0.110, -0.124), (-0.113, -0.135), (-0.060, -0.132)], 0.0290, (0, 0, 0), "black", bev=0.0016)     # fondello
    for sy in (-1, 1):
        for k in range(4):
            K.cyl((-0.068 - k * 0.0062, sy * 0.0083, -0.040 - k * 0.022), 0.0028, 0.0010, "black", "Y", 12, bev=0.0)          # fori di controllo
    _round(K, -0.084, 0, -0.008)
    return K

def box_():
    K = Kit("fifty_box_pc", ["card", "brass", "copper", "black"])
    L_, W_, H_ = 0.120, 0.090, 0.040
    K.box((0, 0, 0.002), (L_, W_, 0.004), "card", bev=0.0008)
    for sy in (-1, 1):
        K.box((0, sy * (W_ / 2 - 0.0015), H_ / 2), (L_, 0.003, H_), "card", bev=0.0008)
    for sx in (-1, 1):
        K.box((sx * (L_ / 2 - 0.0015), 0, H_ / 2), (0.003, W_, H_), "card", bev=0.0008)
    K.box((0, 0, H_ * 0.55), (L_ - 0.008, W_ - 0.008, 0.004), "black", bev=0.0005)
    for i in range(5):
        for j in range(4):
            _round(K, -0.042 + i * 0.021, -0.030 + j * 0.020, H_ * 0.55 + 0.004, "Z")
    K.box((0, -W_ / 2 - 0.022, H_ + 0.004), (L_, 0.050, 0.003), "card", rot=(-0.25, 0, 0), bev=0.0006)
    return K

go({"body": body, "slide": slide, "mag": mag, "box": box_}[part](), {"body": "fifty_pc", "slide": "fifty_slide_pc", "mag": "fifty_mag_pc", "box": "fifty_box_pc"}[part])
