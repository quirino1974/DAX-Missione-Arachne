"""Granata a mano insetticida generica (nessun marchio), dev TL. blender -b --python bugnade.py -- part=nade|box q=alta|media [out=DIR].
Bomboletta verticale (asse Z, origine al centro): corpo verde oliva con due fasce rosse, leva di sicurezza, spoletta, anello.
box: cassetta aperta con sei granate in piedi (origine sul fondo)."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())
def mat_red(c): return _mat_out(c, (0.45, 0.02, 0.012), (0.25, 0.015, 0.01), 0.45, 0.25, 0.0, 1, 0.3, 0.1, dirt_a=0.35)
MATLIB.update({"red": mat_red})
kv0 = run_args(); part = kv0.get("part", "nade")
reset()

def nade_into(K, c):
    x, y, z = c
    R = 0.031
    K.lathe((x, y, z - 0.052), [(0, 0), (0, R - 0.004), (0.004, R), (0.082, R), (0.088, R - 0.006), (0.092, 0.014), (0.092, 0.0)], "olive", "Z", 28)
    for h in (-0.026, 0.018):
        K.lathe((x, y, z + h - 0.008), [(0, R + 0.0006), (0.001, R + 0.0014), (0.015, R + 0.0014), (0.016, R + 0.0006)], "red", "Z", 28)
    K.torus((x, y, z - 0.044), R + 0.0006, 0.0016, "black", "Z", 28, 6)
    K.torus((x, y, z + 0.032), R + 0.0006, 0.0016, "black", "Z", 28, 6)
    # spoletta, leva, spina con anello
    K.cyl((x, y, z + 0.049), 0.012, 0.018, "steel", "Z", 12, bev=0.0008)
    K.cyl((x, y, z + 0.062), 0.008, 0.010, "black", "Z", 12, bev=0.0008)
    K.box((x + 0.012, y, z + 0.064), (0.032, 0.012, 0.004), "steel", bev=0.0008)
    K.box((x + 0.034, y, z + 0.034), (0.004, 0.012, 0.060), "steel", rot=(0, -0.12, 0), bev=0.0008)
    K.torus((x - 0.018, y, z + 0.060), 0.011, 0.0018, "brass", "Y", 18, 6)
    K.rod((x - 0.008, y, z + 0.060), (x + 0.004, y, z + 0.060), 0.0018, "brass", 8, 0.0018, 0.0003)

def nade():
    K = Kit("bugnade_pc", ["olive", "red", "black", "steel", "brass"])
    nade_into(K, (0, 0, 0))
    return K

def box_():
    K = Kit("bugnade_box_pc", ["olive", "red", "black", "steel", "brass"])
    L_, W_, H_ = 0.250, 0.170, 0.070
    K.box((0, 0, 0.004), (L_, W_, 0.008), "black", bev=0.0015)
    for sy in (-1, 1):
        K.box((0, sy * (W_ / 2 - 0.004), H_ / 2), (L_, 0.008, H_), "olive", bev=0.0015)
        K.box((0, sy * (W_ / 2 + 0.0006), H_ * 0.55), (L_ - 0.040, 0.0016, 0.016), "red", bev=0.0004)
    for sx in (-1, 1):
        K.box((sx * (L_ / 2 - 0.004), 0, H_ / 2), (0.008, W_, H_), "olive", bev=0.0015)
        K.box((sx * (L_ / 2 + 0.002), 0, H_ * 0.75), (0.006, 0.060, 0.012), "steel", bev=0.001)
    for i in range(3):
        for j in range(2):
            nade_into(K, (-0.074 + i * 0.074, -0.038 + j * 0.076, 0.060))
    return K

go({"nade": nade, "box": box_}[part](), {"nade": "bugnade_pc", "box": "bugnade_box_pc"}[part])
