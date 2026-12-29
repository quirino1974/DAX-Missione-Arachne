"""Rex (DOG-999): robot quadrupede da combattimento, fittizio 'Varnholt Dynamics QD-9' - pista I.
blender -b --python rex.py -- part=body|head|lidar|upper|lower q=alta|media [out=DIR]
Orientamento: fronte = -Y (in Godot +Z), Z su, unita' metri, origine a terra sotto il baricentro (body), al collo (head), all'anca (upper), al ginocchio (lower)."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "common.py")).read())
SL = ["carbon", "tacgrey", "olivedrab", "alu", "anodblack", "black", "rubber", "lens", "steel", "brass", "sand"]
HX, HY, HZ = 0.235, 0.33, 0.62      # posizione anche (x, |y|, z)

def cable(K, pts, r=0.004, m="black"):
    for a, b in zip(pts[:-1], pts[1:]): K.rod(a, b, r, m, 8)

def ring_screws(K, c, nrm_axis, R, n, r, off=0.0):
    for i in range(n):
        a = 2 * PI * i / n
        if nrm_axis == "X": p = (c[0], c[1] + R * math.cos(a), c[2] + R * math.sin(a)); nr = (math.copysign(1, off or 1), 0, 0)
        else: p = (c[0] + R * math.cos(a), c[1], c[2] + R * math.sin(a)); nr = (0, math.copysign(1, off or 1), 0)
        K.screw(p, nr, r, "steel", cross=(i % 2 == 0), rot=a)

def body():
    reset(); K = Kit("rex_body", SL)
    out = [(-0.12, -0.42), (0.12, -0.42), (0.17, -0.34), (0.17, 0.36), (0.13, 0.43), (-0.13, 0.43), (-0.17, 0.36), (-0.17, -0.34)]
    K.slab(out, 0.09, (0, 0, 0.62), "anodblack", plane="XY", rad=0.02, bev=0.003, seg=3)                       # telaio
    K.slab([(-0.15, -0.38), (0.15, -0.38), (0.19, -0.3), (0.19, 0.3), (0.15, 0.38), (-0.15, 0.38), (-0.19, 0.3), (-0.19, -0.3)], 0.012, (0, 0, 0.568), "alu", plane="XY", rad=0.02, bev=0.002)    # piastra ventrale
    K.slab([(-0.15, -0.38), (0.15, -0.38), (0.158, -0.3), (0.158, 0.3), (0.12, 0.4), (-0.12, 0.4), (-0.158, 0.3), (-0.158, -0.3)], 0.05, (0, 0, 0.7), "olivedrab", plane="XY", rad=0.022, bev=0.0035, seg=3)   # corazza superiore
    K.slab([(-0.12, -0.2), (0.12, -0.2), (0.115, 0.3), (-0.115, 0.3)], 0.014, (0, 0, 0.738), "tacgrey", plane="XY", rad=0.012, bev=0.002)
    # cuneo di prua inclinato
    K.slab([(-0.4, 0.0), (-0.4, 0.09), (-0.30, 0.12), (-0.2, 0.0)], 0.2, (0, 0, 0.58), "olivedrab", plane="YZ", rad=0.01, bev=0.003, seg=3) if False else None
    K.slab([(-0.44, 0.58), (-0.4, 0.72), (-0.28, 0.745), (-0.28, 0.58)], 0.22, (0, 0, 0), "olivedrab", plane="YZ", rad=0.012, bev=0.003, seg=3)
    K.slab([(-0.445, 0.6), (-0.41, 0.69), (-0.43, 0.69)], 0.21, (0, 0, 0), "tacgrey", plane="YZ", bev=0.002) if False else None
    # piastre laterali con viti, feritoie e strisce di riconoscimento
    for sx in (-1, 1):
        K.slab([(-0.3, 0.6), (-0.28, 0.72), (0.28, 0.72), (0.3, 0.6), (0.2, 0.585), (-0.2, 0.585)], 0.008, (sx * 0.1715, 0, 0), "olivedrab", plane="YZ", rad=0.01, bev=0.0022) if False else None
        K.slab([(-0.3, 0.6), (-0.28, 0.72), (0.28, 0.72), (0.3, 0.6), (0.2, 0.585), (-0.2, 0.585)], 0.008, (0, 0, 0), "olivedrab", plane="YZ", rad=0.01, bev=0.0022, rot=(0, 0, 0)) if False else None
    for sx in (-1, 1):
        x = sx * 0.1745
        pl = [(-0.3, 0.6), (-0.28, 0.72), (0.28, 0.72), (0.3, 0.6), (0.2, 0.585), (-0.2, 0.585)]
        K.slab(pl, 0.008, (0, 0, 0), "olivedrab", plane="YZ", rad=0.01, bev=0.0022) if False else None
        K.box((x, 0.0, 0.655), (0.008, 0.62, 0.12), "olivedrab", bev=0.0022)
        K.box((x + sx * 0.0045, 0.12, 0.665), (0.003, 0.05, 0.1), "sand", bev=0.0006)                         # banda di riconoscimento
        for i in range(6): K.box((x + sx * 0.0045, -0.24 + i * 0.015, 0.68), (0.003, 0.008, 0.06), "black", bev=0.0004)     # feritoie
        for (y, z) in ((-0.28, 0.63), (-0.28, 0.69), (0.28, 0.63), (0.28, 0.69), (0.0, 0.625), (0.0, 0.695), (0.2, 0.625), (0.2, 0.695)):
            K.screw((x + sx * 0.004, y, z), (sx, 0, 0), 0.0045, "steel", cross=((y > 0)), rot=y * 40)
        for k in range(3): K.box((x + sx * 0.0045, -0.05 + k * 0.1, 0.612), (0.004, 0.032, 0.012), "black", bev=0.0006)     # basi dei led di stato
        # serbatoio idraulico e centralina sui fianchi
        K.cyl((sx * 0.192, 0.0, 0.595), 0.034, 0.24, "sand", "Y", 22, bev=0.0025)
        for yy in (-0.1, 0.1): K.box((sx * 0.192, yy, 0.595), (0.07, 0.014, 0.07), "anodblack", bev=0.0025)
        K.cyl((sx * 0.192, -0.125, 0.595), 0.018, 0.012, "steel", "Y", 14, bev=0.001)
        # alloggiamento dell'attuatore d'anca (4)
        for sy in (-1, 1):
            hx, hy = sx * HX, sy * HY
            K.cyl((sx * 0.2, hy, HZ), 0.078, 0.07, "anodblack", "X", 32, bev=0.004)
            K.cyl((sx * 0.172, hy, HZ), 0.092, 0.02, "alu", "X", 32, bev=0.003)
            ring_screws(K, (sx * 0.183, hy, HZ), "X", 0.084, 8, 0.0036, off=sx)
            K.cyl((sx * 0.235, hy, HZ), 0.04, 0.012, "steel", "X", 20, bev=0.002) if False else None
            # cavi dal fianco al giunto
            cable(K, [(sx * 0.17, hy * 0.6, 0.67), (sx * 0.19, hy * 0.85, 0.7), (sx * 0.215, hy, 0.705), (sx * 0.23, hy, 0.69)], 0.0045)
            cable(K, [(sx * 0.17, hy * 0.5, 0.64), (sx * 0.2, hy * 0.8, 0.655), (sx * 0.215, hy, 0.68)], 0.0035, "tacgrey")
    # batteria posteriore con maniglia, feritoie e ventola
    K.box((0, 0.435, 0.64), (0.22, 0.03, 0.12), "black", bev=0.004)
    K.box((0, 0.452, 0.66), (0.2, 0.012, 0.09), "tacgrey", bev=0.003)
    K.torus((0, 0.462, 0.66), 0.044, 0.0035, "alu", "Y", 28, 6)
    K.cyl((0, 0.458, 0.66), 0.04, 0.004, "anodblack", "Y", 28, bev=0.0004)
    for k in range(3):
        a = k * PI / 3
        K.box((0, 0.462, 0.66), (0.082 * math.cos(a) + 0.002, 0.003, 0.082 * math.sin(a) + 0.002) if False else (0.082, 0.003, 0.003), "alu", bev=0.0004, rot=(0, a, 0)) if False else None
    for k in range(4):
        a = k * PI / 4
        K.rod((0.04 * math.cos(a), 0.462, 0.66 + 0.04 * math.sin(a)), (-0.04 * math.cos(a), 0.462, 0.66 - 0.04 * math.sin(a)), 0.0018, "alu", 6)
    for sx in (-1, 1):
        K.box((sx * 0.1, 0.45, 0.66), (0.022, 0.016, 0.03), "anodblack", bev=0.002)          # fermi della batteria
    K.torus((0, 0.45, 0.72), 0.04, 0.005, "black", "Y", 20, 6) if False else None
    cable(K, [(-0.06, 0.44, 0.7), (-0.06, 0.47, 0.72), (0.06, 0.47, 0.72), (0.06, 0.44, 0.7)], 0.0055)      # maniglia di sollevamento posteriore
    # binari dorsali, modulo arma, maniglia centrale
    for sx in (-1, 1):
        K.box((sx * 0.065, 0.05, 0.75), (0.014, 0.4, 0.008), "anodblack", bev=0.0012)
        for i in range(12): K.box((sx * 0.065, -0.14 + i * 0.033, 0.7555), (0.016, 0.01, 0.003), "black", bev=0.0003)
    K.box((0, -0.13, 0.78), (0.11, 0.17, 0.065), "tacgrey", bev=0.004)
    K.box((0, -0.13, 0.8185), (0.07, 0.12, 0.012), "anodblack", bev=0.002)
    K.cyl((0, -0.29, 0.785), 0.016, 0.14, "anodblack", "Y", 18, bev=0.0012)                    # canna
    K.cyl((0, -0.372, 0.785), 0.021, 0.026, "alu", "Y", 18, bev=0.0016)                        # rompifiamma
    K.cyl((0, -0.386, 0.785), 0.011, 0.004, "black", "Y", 14, bev=0.0002)
    K.box((0, -0.2, 0.74), (0.08, 0.05, 0.02), "alu", bev=0.002)
    for sx in (-1, 1): K.screw((sx * 0.04, -0.07, 0.8125), (0, 0, 1), 0.0034, "steel", cross=True)
    for sx in (-1, 1): K.box((sx * 0.058, 0.18, 0.775), (0.012, 0.02, 0.09), "anodblack", bev=0.0015)
    K.box((0, 0.18, 0.815), (0.13, 0.02, 0.012), "anodblack", bev=0.002)                        # maniglia
    # antenne e puck di comunicazione
    for sx in (-1, 1):
        K.cyl((sx * 0.1, 0.32, 0.745), 0.01, 0.02, "anodblack", "Z", 14, bev=0.0015)
        K.rod((sx * 0.1, 0.32, 0.752), (sx * 0.115, 0.34, 1.0), 0.0023, "black", 6, r2=0.0011)
        K.lathe((sx * 0.115, 0.34, 1.0), [(0, 0), (0, 0.0026), (0.006, 0.0026), (0.006, 0)], "black", "Z", 8)
    K.cyl((0.0, 0.25, 0.752), 0.03, 0.02, "tacgrey", "Z", 24, bev=0.003)
    K.lathe((0.0, 0.25, 0.762), [(0, 0.0), (0, 0.022), (0.014, 0.018), (0.02, 0.0)], "anodblack", "Z", 24)
    # stemmi: marcatura in rilievo, targa dati
    K.box((0, 0.395, 0.735), (0.1, 0.004, 0.034), "alu", bev=0.0008)
    for (x, z) in ((-0.045, 0.745), (0.045, 0.745), (-0.045, 0.725), (0.045, 0.725)): K.rivet((x, 0.398, z), (0, 1, 0), 0.0025, "steel")
    # cavi ventrali e piastrine
    cable(K, [(-0.08, -0.3, 0.552), (-0.08, 0.0, 0.548), (0.08, 0.0, 0.548), (0.08, 0.3, 0.552)], 0.005, "black")
    for (x, y) in ((-0.1, -0.3), (0.1, -0.3), (-0.1, 0.3), (0.1, 0.3)): K.screw((x, y, 0.5615), (0, 0, -1), 0.0045, "steel", cross=True)
    export_kit(K, "rex_body")

def head():
    reset(); K = Kit("rex_head", SL)
    K.cyl((0, 0, 0), 0.05, 0.15, "anodblack", "X", 28, bev=0.003)
    K.cyl((0.08, 0, 0), 0.056, 0.012, "alu", "X", 28, bev=0.002); K.cyl((-0.08, 0, 0), 0.056, 0.012, "alu", "X", 28, bev=0.002)
    ring_screws(K, (0.087, 0, 0), "X", 0.045, 6, 0.0028, 1); ring_screws(K, (-0.087, 0, 0), "X", 0.045, 6, 0.0028, -1)
    K.box((0, 0.1, -0.005), (0.13, 0.17, 0.1), "anodblack", bev=0.004)                          # braccio di collegamento al telaio
    for sx in (-1, 1):
        K.rod((sx * 0.05, 0.12, -0.04), (sx * 0.05, 0.02, 0.05), 0.011, "alu", 12)           # pistoni del collo
        K.rod((sx * 0.05, 0.12, -0.04), (sx * 0.05, 0.07, 0.01), 0.016, "tacgrey", 12)
    hp = [(-0.09, -0.185), (0.09, -0.185), (0.115, -0.13), (0.115, -0.01), (0.085, 0.045), (-0.085, 0.045), (-0.115, -0.01), (-0.115, -0.13)]
    K.slab(hp, 0.12, (0, 0, 0.055), "tacgrey", plane="XY", rad=0.014, bev=0.003, seg=3)           # scocca sensori
    K.slab([(-0.1, -0.15), (0.1, -0.15), (0.1, 0.0), (-0.1, 0.0)], 0.016, (0, 0, 0.12), "olivedrab", plane="XY", rad=0.008, bev=0.0025)     # tetto corazzato
    K.slab([(-0.1, -0.19), (0.1, -0.19), (0.115, -0.15), (-0.115, -0.15)], 0.09, (0, 0, 0.055), "anodblack", plane="XY", bev=0.002)
    # telecamere stereo, termica e telemetro laser (a fronte: -Y)
    for sx in (-1, 1):
        K.lathe((sx * 0.058, -0.214, 0.075), [(0, 0), (0, 0.028), (0.006, 0.03), (0.03, 0.03), (0.03, 0.034), (0.034, 0.034), (0.034, 0)][:-1] + [(0.034, 0.0)], "anodblack", "Y", 28) if False else None
        K.cyl((sx * 0.058, -0.2, 0.075), 0.03, 0.03, "anodblack", "Y", 28, bev=0.002)
        K.torus((sx * 0.058, -0.2165, 0.075), 0.026, 0.0035, "alu", "Y", 28, 6)
        K.cyl((sx * 0.058, -0.2155, 0.075), 0.0235, 0.004, "lens", "Y", 26, bev=0.0004)
        K.cyl((sx * 0.058, -0.2175, 0.075), 0.012, 0.002, "black", "Y", 20, bev=0.0003)
        K.cyl((sx * 0.058, -0.0, 0.075), 0.0, 0.0, "black", "Y", 4) if False else None
        K.cyl((sx * 0.036, -0.2, 0.017), 0.009, 0.018, "anodblack", "Y", 16, bev=0.001)      # telemetro laser
        K.cyl((sx * 0.036, -0.2085, 0.017), 0.0065, 0.002, "lens", "Y", 14, bev=0.0002)
    K.cyl((0, -0.2, 0.025), 0.022, 0.03, "anodblack", "Y", 24, bev=0.0016)                      # camera termica
    K.cyl((0, -0.2165, 0.025), 0.0175, 0.004, "lens", "Y", 22, bev=0.0004)
    K.torus((0, -0.2175, 0.025), 0.02, 0.003, "steel", "Y", 24, 6)
    # luci da lavoro e griglie
    for sx in (-1, 1):
        K.box((sx * 0.1, -0.175, 0.0), (0.03, 0.02, 0.026), "black", bev=0.002, rot=(0, 0, -sx * 0.5))
        K.box((sx * 0.1, -0.175, 0.125), (0.0, 0.0, 0.0), "black") if False else None
        for i in range(5): K.box((sx * 0.1165, -0.05, 0.03 + i * 0.016), (0.004, 0.07, 0.007), "black", bev=0.0005)    # prese d'aria
    for (x, z) in ((-0.07, 0.125), (0.07, 0.125), (-0.07, 0.115), (0.07, 0.115)): K.screw((x, -0.12, 0.1285), (0, 0, 1), 0.003, "steel", cross=True, rot=x * 90) if z > 0.12 else None
    # piedistallo del LIDAR e antenna GNSS
    K.cyl((0, -0.045, 0.14), 0.03, 0.022, "anodblack", "Z", 24, bev=0.002)
    ring_screws_z = [(0.03 * math.cos(a), -0.045 + 0.03 * math.sin(a)) for a in [i * PI / 2 for i in range(4)]]
    K.cyl((0.075, 0.03, 0.14), 0.014, 0.022, "tacgrey", "Z", 18, bev=0.0016) if False else None
    K.cyl((0, 0.02, 0.138), 0.016, 0.018, "tacgrey", "Z", 20, bev=0.002)
    K.rod((0.09, 0.025, 0.12), (0.11, 0.05, 0.3), 0.0022, "black", 6, r2=0.001)
    export_kit(K, "rex_head")

def lidar():
    reset(); K = Kit("rex_lidar", SL)
    K.cyl((0, 0, 0.004), 0.042, 0.008, "anodblack", "Z", 36, bev=0.002)
    K.lathe((0, 0, 0.008), [(0, 0.0), (0, 0.04), (0.006, 0.04), (0.012, 0.037), (0.044, 0.037), (0.05, 0.034), (0.052, 0.0)] , "tacgrey", "Z", 36) if False else None
    K.cyl((0, 0, 0.03), 0.037, 0.044, "lens", "Z", 36, bev=0.0005)                                # finestra scura del sensore
    K.cyl((0, 0, 0.056), 0.04, 0.012, "anodblack", "Z", 36, bev=0.002)
    K.lathe((0, 0, 0.062), [(0, 0.0), (0, 0.032), (0.006, 0.026), (0.012, 0.0)], "tacgrey", "Z", 36)
    for k in range(6):
        a = k * PI / 3
        K.box((0.039 * math.cos(a), 0.039 * math.sin(a), 0.03), (0.005, 0.005, 0.046), "anodblack", bev=0.0008, rot=(0, 0, a))
    K.screw((0, 0, 0.0745), (0, 0, 1), 0.004, "steel", cross=True)
    export_kit(K, "rex_lidar")

def upper():
    reset(); K = Kit("rex_upper", SL)
    K.cyl((0, 0, 0), 0.062, 0.1, "anodblack", "X", 30, bev=0.003)                               # attuatore d'anca
    K.cyl((0.056, 0, 0), 0.052, 0.014, "alu", "X", 28, bev=0.0025); K.cyl((-0.056, 0, 0), 0.052, 0.014, "alu", "X", 28, bev=0.0025)
    ring_screws(K, (0.064, 0, 0), "X", 0.043, 6, 0.0028, 1); ring_screws(K, (-0.064, 0, 0), "X", 0.043, 6, 0.0028, -1)
    K.slab([(-0.045, 0.04), (0.045, 0.04), (0.04, -0.04), (0.032, -0.26), (0.044, -0.3), (-0.044, -0.3), (-0.032, -0.26), (-0.04, -0.04)], 0.05, (0, 0, 0), "carbon", plane="YZ", rad=0.008, bev=0.0025, seg=3)  # braccio coscia
    for sx in (-1, 1):
        K.slab([(-0.04, -0.045), (0.036, -0.045), (0.03, -0.2), (-0.032, -0.2)], 0.008, (sx * 0.0285, 0, 0), "olivedrab", plane="YZ", rad=0.006, bev=0.0018) if False else None
        K.slab([(-0.04, -0.05), (0.036, -0.05), (0.03, -0.19), (-0.032, -0.19)], 0.009, (sx * 0.0295, 0, 0), "olivedrab", plane="YZ", rad=0.006, bev=0.0018, rot=(0, 0, 0)) if False else None
        K.box((sx * 0.0295, 0.0, -0.12), (0.008, 0.075, 0.15), "olivedrab", bev=0.002)          # piastra corazzata
        for (y, z) in ((-0.025, -0.07), (0.025, -0.07), (-0.025, -0.17), (0.025, -0.17)): K.screw((sx * 0.034, y, z), (sx, 0, 0), 0.0036, "steel", cross=(y > 0))
        K.box((sx * 0.0345, 0.0, -0.12), (0.002, 0.075, 0.02), "sand", bev=0.0004)
    # pistone idraulico anteriore e staffe
    K.rod((0, -0.06, -0.03), (0, -0.052, -0.14), 0.0145, "alu", 16)
    K.rod((0, -0.052, -0.14), (0, -0.04, -0.24), 0.007, "steel", 12)
    K.cyl((0, -0.06, -0.03), 0.02, 0.07, "anodblack", "X", 18, bev=0.0015)
    K.cyl((0, -0.04, -0.248), 0.018, 0.07, "anodblack", "X", 18, bev=0.0015)
    # cavi lungo la coscia
    cable(K, [(0.02, 0.052, 0.02), (0.02, 0.06, -0.08), (0.02, 0.058, -0.2), (0.01, 0.05, -0.285)], 0.0042)
    cable(K, [(-0.016, 0.052, 0.02), (-0.016, 0.062, -0.09), (-0.016, 0.06, -0.21), (-0.01, 0.05, -0.285)], 0.0034, "tacgrey")
    # giunto del ginocchio
    K.cyl((0, 0, -0.3), 0.046, 0.1, "anodblack", "X", 28, bev=0.003)
    K.cyl((0.053, 0, -0.3), 0.04, 0.012, "alu", "X", 26, bev=0.002); K.cyl((-0.053, 0, -0.3), 0.04, 0.012, "alu", "X", 26, bev=0.002)
    ring_screws(K, (0.06, 0, -0.3), "X", 0.032, 5, 0.0026, 1); ring_screws(K, (-0.06, 0, -0.3), "X", 0.032, 5, 0.0026, -1)
    export_kit(K, "rex_upper")

def lower():
    reset(); K = Kit("rex_lower", ["carbonmud", "alumud", "anodmud", "rubbermud", "steel", "black", "sand", "olivedrab"])
    K.slab([(-0.036, 0.0), (0.036, 0.0), (0.026, -0.2), (0.019, -0.29), (-0.019, -0.29), (-0.026, -0.2)], 0.044, (0, 0, 0), "carbonmud", plane="YZ", rad=0.007, bev=0.0022, seg=3)
    K.cyl((0, 0, 0), 0.04, 0.09, "anodmud", "X", 26, bev=0.003)
    for sx in (-1, 1):
        K.box((sx * 0.025, -0.01, -0.12), (0.006, 0.05, 0.1), "olivedrab", bev=0.0018)
        for (y, z) in ((-0.025, -0.1), (-0.025, -0.14)): K.screw((sx * 0.029, y, z), (sx, 0, 0), 0.003, "steel", cross=True)
    K.rod((0, -0.052, -0.02), (0, -0.034, -0.16), 0.012, "alumud", 14)                            # pistone della caviglia
    K.rod((0, -0.034, -0.16), (0, -0.027, -0.255), 0.0058, "steel", 10)
    K.rod((0, 0.045, -0.015), (0, 0.032, -0.255), 0.0075, "alumud", 10)                           # biella posteriore
    cable(K, [(0.015, 0.03, -0.02), (0.016, 0.044, -0.12), (0.014, 0.038, -0.24)], 0.0035)
    K.cyl((0, 0, -0.28), 0.03, 0.07, "anodmud", "X", 22, bev=0.0025)                              # caviglia
    K.lathe((0, 0, -0.325), [(0, 0.0), (0, 0.021), (0.004, 0.027), (0.012, 0.03), (0.026, 0.031), (0.036, 0.024), (0.046, 0.016), (0.05, 0.0)], "rubbermud", "Z", 30)     # piede con battistrada
    K.torus((0, 0, -0.29), 0.0175, 0.004, "black", "Z", 18, 6)
    for k in range(8):
        a = k * PI / 4
        K.box((0.027 * math.cos(a), 0.027 * math.sin(a), -0.321), (0.012, 0.006, 0.0042), "black", bev=0.0006, rot=(0, 0, a))
    export_kit(K, "rex_lower")

if __name__ == "__main__":
    pass
w = run_args().get("part", "body")
{"body": body, "head": head, "lidar": lidar, "upper": upper, "lower": lower}[w]()
