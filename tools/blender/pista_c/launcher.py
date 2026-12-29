"""Lanciagranate a tamburo da 40 mm generico (nessun marchio), dev FO. blender -b --python launcher.py -- part=body|drum|nade|box q=alta|media [out=DIR].
Canna lungo +X, Z su. body: telaio, canna larga, mirino, impugnatura a pistola e impugnatura anteriore, calcio tubolare.
drum: tamburo a sei camere (asse lungo X all'origine). nade: granata (asse +X, origine al centro). box: cassetta aperta con sei granate (origine sul fondo)."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())
def mat_hi(c): return _mat_out(c, (0.55, 0.38, 0.02), (0.6, 0.5, 0.2), 0.5, 0.3, 0.0, 1, 0.4, 0.1, dirt_a=0.4)
MATLIB.update({"gold": mat_hi})
kv0 = run_args(); part = kv0.get("part", "body")
reset()
BZ, DR = 0.040, 0.066

def body():
    K = Kit("launcher_pc", ["parker", "black", "steel", "rubber", "bore", "olive"])
    K.lathe((0.062, 0, BZ), [(0, 0), (0, 0.0300), (0.020, 0.0300), (0.022, 0.0265), (0.215, 0.0265), (0.217, 0.0300), (0.238, 0.0300), (0.238, 0.0)], "parker", "X", 40)
    K.lathe((0.3005, 0, BZ), [(0.0, 0), (0.0, 0.0215), (-0.008, 0.0208), (-0.008, 0.0)], "bore", "X", 32)
    K.knurl((0.082, 0, BZ), 0.0305, 0.022, "steel", "X", ridges=30, depth=0.0012)
    # telaio: ponte superiore con guida, piastra posteriore, perno del tamburo
    K.box((-0.012, 0, BZ + 0.0400), (0.175, 0.026, 0.014), "parker", bev=0.002)
    for k in range(11):
        K.box((-0.085 + k * 0.0145, 0, BZ + 0.0495), (0.0075, 0.022, 0.0055), "black", bev=0.0006)
    K.slab([(-0.112, -0.030), (-0.072, -0.040), (-0.072, BZ + 0.046), (-0.100, BZ + 0.046), (-0.120, 0.020)], 0.052, (0, 0, 0), "parker", rad=0.006, bev=0.0025, seg=3)
    K.slab([(0.058, -0.012), (0.080, -0.012), (0.080, BZ + 0.046), (0.058, BZ + 0.046)], 0.046, (0, 0, 0), "parker", rad=0.004, bev=0.002)
    K.cyl((-0.006, 0, 0), 0.008, 0.150, "steel", "X", 14, bev=0.0006)
    # mirino a reticolo ribaltato in alto
    K.slab([(0.030, BZ + 0.047), (0.056, BZ + 0.047), (0.050, BZ + 0.088), (0.040, BZ + 0.088)], 0.004, (0, 0.012, 0), "black", bev=0.0006)
    K.slab([(0.030, BZ + 0.047), (0.056, BZ + 0.047), (0.050, BZ + 0.088), (0.040, BZ + 0.088)], 0.004, (0, -0.012, 0), "black", bev=0.0006)
    K.box((0.045, 0, BZ + 0.088), (0.006, 0.028, 0.004), "black", bev=0.0005)
    K.box((-0.080, 0, BZ + 0.060), (0.010, 0.024, 0.018), "black", bev=0.001)
    # impugnatura a pistola, grilletto, ponticello
    K.slab([(-0.116, -0.026), (-0.082, -0.034), (-0.100, -0.150), (-0.144, -0.146)], 0.030, (0, 0, 0), "rubber", rad=0.008, bev=0.004, seg=3)
    K.slab(strip([(-0.072, -0.036), (-0.048, -0.050), (-0.052, -0.074), (-0.092, -0.070)], 0.0045, 6), 0.014, (0, 0, 0), "parker", bev=0.0009)
    K.slab(strip([(-0.078, -0.032), (-0.076, -0.046), (-0.082, -0.058)], 0.0056, 4), 0.006, (0, 0, 0), "steel", bev=0.0008)
    # guardamano sotto la canna e impugnatura anteriore
    K.box((0.165, 0, BZ - 0.033), (0.120, 0.032, 0.016), "parker", bev=0.002)
    K.lathe((0.165, 0, -0.130), [(0, 0), (0, 0.0175), (0.006, 0.019), (0.090, 0.0165), (0.112, 0.017), (0.112, 0.0)], "rubber", "Z", 24)
    for k in range(4):
        K.torus((0.165, 0, -0.110 + k * 0.018), 0.0176, 0.0016, "black", "Z", 24, 6)
    # calcio tubolare con calciolo
    for z in (BZ + 0.020, -0.012):
        K.rod((-0.110, 0, z), (-0.285, 0, z), 0.0075, "steel", 14, 0.0075, 0.001)
    K.slab([(-0.310, -0.050), (-0.282, -0.040), (-0.282, BZ + 0.034), (-0.310, BZ + 0.040)], 0.034, (0, 0, 0), "rubber", rad=0.006, bev=0.003)
    for sy in (-1, 1):
        K.screw((-0.090, sy * 0.027, 0.030), (0, sy, 0), 0.005, "steel")
    return K

def drum():
    K = Kit("launcher_drum_pc", ["parker", "black", "steel", "bore"])
    K.lathe((-0.068, 0, 0), [(0, 0), (0, DR - 0.004), (0.004, DR), (0.118, DR), (0.122, DR - 0.004), (0.122, 0.0)], "parker", "X", 48)
    for i in range(6):
        a = i * PI / 3
        for x in (0.0538, -0.0678):
            K.cyl((x, math.sin(a) * BZ, math.cos(a) * BZ), 0.0215, 0.0016, "bore", "X", 24, bev=0.0)
            K.torus((x, math.sin(a) * BZ, math.cos(a) * BZ), 0.0225, 0.0016, "steel", "X", 24, 6)
        b = a + PI / 6
        K.rod((-0.040, math.sin(b) * DR, math.cos(b) * DR), (0.030, math.sin(b) * DR, math.cos(b) * DR), 0.009, "black", 10, 0.009, 0.002)
    K.cyl((-0.069, 0, 0), 0.012, 0.004, "steel", "X", 6, bev=0.0006)
    return K

def nade_into(K, c, up=False):
    ax = "Z" if up else "X"
    def at(t):
        return (c[0], c[1], c[2] + t) if up else (c[0] + t, c[1], c[2])
    K.lathe(at(-0.045), [(0, 0), (0, 0.0198), (0.004, 0.0210), (0.040, 0.0200), (0.040, 0.0)], "brass", ax, 24)
    K.lathe(at(-0.005), [(0, 0), (0, 0.0200), (0.018, 0.0200), (0.034, 0.0165), (0.046, 0.0090), (0.050, 0.0)], "olive", ax, 24)
    K.torus(at(0.004), 0.0199, 0.0012, "gold", ax, 24, 6)

def nade():
    K = Kit("launcher_nade_pc", ["brass", "olive", "gold"])
    nade_into(K, (0, 0, 0))
    return K

def box_():
    K = Kit("launcher_box_pc", ["olive", "black", "steel", "brass", "gold"])
    L_, W_, H_ = 0.200, 0.140, 0.075
    K.box((0, 0, 0.004), (L_, W_, 0.008), "olive", bev=0.0015)
    for sy in (-1, 1):
        K.box((0, sy * (W_ / 2 - 0.004), H_ / 2), (L_, 0.008, H_), "olive", bev=0.0015)
    for sx in (-1, 1):
        K.box((sx * (L_ / 2 - 0.004), 0, H_ / 2), (0.008, W_, H_), "olive", bev=0.0015)
        K.box((sx * (L_ / 2 + 0.002), 0, H_ * 0.7), (0.006, 0.060, 0.014), "steel", bev=0.001)
    K.box((0, 0, H_ * 0.55), (L_ - 0.020, W_ - 0.020, 0.006), "black", bev=0.001)
    for i in range(3):
        for j in range(2):
            nade_into(K, (-0.056 + i * 0.056, -0.028 + j * 0.056, H_ * 0.55 + 0.048), True)
    return K

n = {"body": "launcher_pc", "drum": "launcher_drum_pc", "nade": "launcher_nade_pc", "box": "launcher_box_pc"}[part]
go({"body": body, "drum": drum, "nade": nade, "box": box_}[part](), n)
