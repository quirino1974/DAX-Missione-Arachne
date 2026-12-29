"""Moschito (drone volante americano, fittizio 'Varnholt Dynamics VK-4 Mosquito') - pista I.
blender -b --python drone.py -- q=alta|media|all [out=DIR]. Fronte = +Y (in Godot -Z), Z su. Unita' metri.
Parti: drone_body (scocca, condotti, motori, gimbal, batteria, antenne, carrello) e drone_rotor (elica con mozzo, al centro)."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "common.py")).read())
SL = ["carbon", "tacgrey", "olivedrab", "alu", "anodblack", "black", "rubber", "lens", "steel", "brass"]
RC = 0.11      # distanza dei rotori dal centro (x e y)
ZR = 0.022     # quota del piano dei rotori

def body():
    reset()
    K = Kit("drone_body", SL)
    out = [(-0.038, 0.064), (0.038, 0.064), (0.05, 0.048), (0.05, -0.05), (0.036, -0.068), (-0.036, -0.068), (-0.05, -0.05), (-0.05, 0.048)]
    K.slab(out, 0.026, (0, 0, 0.0), "carbon", plane="XY", rad=0.007, bev=0.0016, seg=3)                  # guscio inferiore
    K.slab([(-0.034, 0.05), (0.034, 0.05), (0.044, 0.038), (0.044, -0.045), (0.032, -0.058), (-0.032, -0.058), (-0.044, -0.045), (-0.044, 0.038)], 0.014, (0, 0, 0.02), "tacgrey", plane="XY", rad=0.006, bev=0.0015, seg=3)   # coperchio
    K.slab([(-0.03, 0.042), (0.03, 0.042), (0.03, -0.05), (-0.03, -0.05)], 0.018, (0, 0, 0.037), "olivedrab", plane="XY", rad=0.004, bev=0.0014, seg=3)   # batteria rimovibile
    for sx in (-1, 1):
        K.box((sx * 0.0312, -0.004, 0.036), (0.003, 0.016, 0.012), "anodblack", bev=0.0008)       # fermi della batteria
        K.box((sx * 0.0265, 0.028, 0.0465), (0.004, 0.012, 0.0016), "black", bev=0.0003)
    K.box((0, -0.058, 0.04), (0.04, 0.006, 0.01), "black", bev=0.0008)                              # maniglia/presa batteria
    for i in range(5): K.box((0, 0.02 - i * 0.012, 0.0462), (0.036, 0.004, 0.0012), "black", bev=0.0002)      # feritoie di raffreddamento
    K.cyl((0, -0.045, 0.0465), 0.0045, 0.0016, "anodblack", "Z", 16, bev=0.0003)                       # pulsante di accensione
    for (x, y) in ((-0.04, 0.04), (0.04, 0.04), (-0.04, -0.056), (0.04, -0.056)):
        K.screw((x, y, 0.027), (0, 0, 1), 0.0028, "steel", cross=True, rot=x * 90)
    for sx in (-1, 1):                                                                                # linee di pannello e viti laterali
        K.box((sx * 0.0505, 0.0, 0.0), (0.0012, 0.1, 0.0016), "black", bev=0.0002)
        for y in (-0.04, -0.01, 0.025): K.screw((sx * 0.0508, y, 0.006), (sx, 0, 0), 0.0022, "steel", cross=False)
    # sensori anteriori (evitamento ostacoli) e fari
    for sx in (-1, 1):
        K.cyl((sx * 0.026, 0.0665, 0.0), 0.0075, 0.006, "anodblack", "Y", 18, bev=0.0006)
        K.cyl((sx * 0.026, 0.0698, 0.0), 0.0052, 0.002, "lens", "Y", 18, bev=0.0002)
        K.box((sx * 0.036, 0.0, 0.0), (0.006, 0.0, 0.0), "black", bev=0.0) if False else None
    # antenne posteriori
    for sx in (-1, 1):
        K.cyl((sx * 0.032, -0.072, 0.012), 0.0035, 0.012, "anodblack", "Y", 12, bev=0.0004)
        K.rod((sx * 0.032, -0.078, 0.012), (sx * 0.05, -0.1, 0.07), 0.0016, "black", 8)
        K.lathe((sx * 0.05, -0.1, 0.07), [(0, 0), (0, 0.0022), (0.003, 0.0022), (0.003, 0)], "black", "Z", 10)
    # carrello: 4 piedini ripiegabili
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.box((sx * 0.04, sy * 0.04, -0.017), (0.012, 0.012, 0.008), "anodblack", bev=0.0014)
            K.rod((sx * 0.04, sy * 0.04, -0.02), (sx * 0.062, sy * 0.062, -0.045), 0.0035, "carbon", 10, bev=0.0)
            K.cyl((sx * 0.062, sy * 0.062, -0.0485), 0.0065, 0.007, "rubber", "Z", 14, bev=0.0012)
    # gimbal con telecamera sotto il muso
    K.box((0, 0.052, -0.017), (0.036, 0.02, 0.008), "anodblack", bev=0.0014)
    for sx in (-1, 1):
        K.slab([(0.0, 0.0), (0.004, 0.0), (0.004, -0.022), (0.0, -0.022)], 0.026, (sx * 0.0215, 0.052, -0.021), "alu", plane="XZ", bev=0.0007) if False else None
        K.box((sx * 0.0215, 0.052, -0.029), (0.004, 0.012, 0.022), "alu", bev=0.0008)
        K.cyl((sx * 0.0245, 0.052, -0.033), 0.0045, 0.003, "steel", "X", 14, bev=0.0004)
    K.lathe((0, 0.052, -0.033), [(-0.0175, 0), (-0.0175, 0.011), (-0.0085, 0.0165), (0.0085, 0.0165), (0.0175, 0.011), (0.0175, 0)], "tacgrey", "X", 28) if False else None
    K.cyl((0, 0.05, -0.034), 0.0165, 0.036, "tacgrey", "X", 28, bev=0.002, bseg=2)                  # corpo sferoidale approssimato con cilindro smussato
    K.lathe((0, 0.066, -0.034), [(0, 0), (0, 0.0125), (0.005, 0.0135), (0.011, 0.0112), (0.011, 0.0085), (0.005, 0.0085), (0.0, 0.0085)], "anodblack", "Y", 26)   # barilotto dell'obiettivo
    K.cyl((0, 0.0775, -0.034), 0.0074, 0.0014, "lens", "Y", 22, bev=0.0002)
    K.torus((0, 0.0764, -0.034), 0.0082, 0.0007, "steel", "Y", 28, 6)
    K.box((0, 0.062, -0.0455), (0.016, 0.01, 0.003), "black", bev=0.0006)                          # sensore ausiliario sotto la camera
    # condotti, motori, bracci
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * RC, sy * RC
            K.lathe((cx, cy, ZR - 0.016), [(0, 0.0575), (0.032, 0.0575), (0.032, 0.0625), (0, 0.0625), (0, 0.0575)], "carbon", "Z", 40)
            K.torus((cx, cy, ZR + 0.016), 0.0605, 0.0033, "carbon", "Z", 40, 8)          # labbro superiore
            K.torus((cx, cy, ZR - 0.016), 0.0605, 0.0028, "carbon", "Z", 40, 8)
            K.box((cx, cy, ZR + 0.0), (0.0, 0.0, 0.0), "black", bev=0) if False else None
            K.cyl((cx, cy, ZR - 0.008), 0.0125, 0.02, "alu", "Z", 24, bev=0.0012)          # campana del motore
            K.cyl((cx, cy, ZR - 0.0165), 0.0105, 0.004, "anodblack", "Z", 20, bev=0.0006)
            for k in range(3):
                a = k * 2 * PI / 3 + (PI / 2 if sy > 0 else -PI / 2)
                K.rod((cx + 0.011 * math.cos(a), cy + 0.011 * math.sin(a), ZR - 0.014), (cx + 0.058 * math.cos(a), cy + 0.058 * math.sin(a), ZR - 0.014), 0.0018, "carbon", 8)
            # braccio dalla scocca al condotto
            K.rod((sx * 0.044, sy * 0.044, 0.0), (sx * (RC - 0.047), sy * (RC - 0.047), ZR - 0.012), 0.0085, "carbon", 12)
            K.box((sx * 0.062, sy * 0.062, ZR - 0.0035), (0.016, 0.016, 0.005), "anodblack", bev=0.0012, rot=(0, 0, sx * sy * PI / 4))     # giunto
            K.screw((sx * 0.066, sy * 0.066, ZR - 0.001), (0, 0, 1), 0.0022, "steel", cross=True)
            K.box((sx * 0.08, sy * 0.08, ZR - 0.0075), (0.011, 0.011, 0.004), "black", bev=0.0008, rot=(0, 0, sx * sy * PI / 4))          # base del led di stato
            K.cyl((sx * RC, sy * RC, ZR + 0.0), 0.0012, 0.0, "steel") if False else None
            K.cyl((cx, cy, ZR + 0.005), 0.0055, 0.01, "steel", "Z", 16, bev=0.0006)         # albero
    # rete di cavi e dettaglio sul ventre
    K.box((0, -0.02, -0.0155), (0.04, 0.05, 0.002), "tacgrey", bev=0.0005)
    K.cyl((0, 0.0, -0.0165), 0.012, 0.003, "steel", "Z", 18, bev=0.0003)
    export_kit(K, "drone_body")

def rotor(name="drone_rotor", flip=1):
    reset()
    K = Kit(name, SL)
    K.cyl((0, 0, 0.0), 0.0085, 0.012, "alu", "Z", 22, bev=0.001)
    K.cyl((0, 0, 0.0075), 0.0062, 0.004, "anodblack", "Z", 20, bev=0.0008)
    K.screw((0, 0, 0.0095), (0, 0, 1), 0.0028, "steel", cross=True)
    for k in range(2):
        a = k * PI
        c, s = math.cos(a), math.sin(a)
        # pala rastremata con torsione simulata da due strisce inclinate
        pts = [(0.007, -0.0042), (0.03, -0.0075), (0.052, -0.0055), (0.0535, 0.0), (0.052, 0.0035), (0.03, 0.0085), (0.007, 0.0045)]
        K.slab(pts, 0.0016, (0, 0, 0.0012), "carbon", plane="XY", rot=(0, 0, a), bev=0.0003, seg=1)
        K.box((c * 0.0525, s * 0.0525, 0.0012), (0.002, 0.0035, 0.0016), "olivedrab", bev=0.0002, rot=(0, 0, a))   # punta segnata
    export_kit(K, name)

if __name__ == "__main__" or True:
    w = run_args().get("part", "all")
    if w in ("body", "all"): body()
    if w in ("rotor", "all"): rotor()
