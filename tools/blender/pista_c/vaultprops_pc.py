"""Arredi della sala campioni (pista C): scaffale metallico con vasi e scatole, cassa da trasporto, banco da laboratorio con strumenti.
blender -b --python vaultprops_pc.py -- w=shelf|crate|bench q=alta|media [size=512]. Fronte verso -Y (Godot +Z), origine a terra al centro, Z su."""
import os, random
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_card(c): return {"color": (0.78, 0.76, 0.66), "rough": 0.9, "metal": 0.0, "height": 0.0, "bump": 0.0}
def mat_shelfp(c): return _mat_out(c, (0.30, 0.34, 0.33), (0.5, 0.5, 0.5), 0.5, (0.0, 0.85), 0.0, 1, 0.8, 0.25, dirt=(0.05, 0.05, 0.04), dirt_a=0.6, scr=0.4)
def mat_jar(c): return {"color": (0.08, 0.14, 0.09), "rough": 0.06, "metal": 0.0, "height": 0.0, "bump": 0.0}
def mat_fluid(c): return {"color": (0.35, 0.28, 0.06), "rough": 0.2, "metal": 0.0, "height": 0.0, "bump": 0.0}
def mat_crate(c):
    r = mat_wood(c); return r
MATLIB.update({"card": mat_card, "shelfp": mat_shelfp, "jar": mat_jar, "fluid": mat_fluid})
kv = run_args(); w = kv.get("w", "shelf")
reset()
rnd = random.Random(7)

def jar(K, x, y, z, r=0.045, h=0.13):
    K.cyl((x, y, z + h / 2), r, h, "jar", "Z", 20, bev=0.003)
    K.cyl((x, y, z + h * 0.35), r - 0.004, h * 0.62, "fluid", "Z", 18, bev=0.002)
    K.cyl((x, y, z + h + 0.008), r * 0.95, 0.016, "steel_dull", "Z", 20, bev=0.002)
    K.cyl((x, y - r * 0.6, z + h * 0.5), r * 0.98, 0.05, "card", "Z", 16, bev=0.0005, rad2=r * 0.98) if False else None
    K.box((x, y - r - 0.0005, z + h * 0.5), (0.045, 0.002, 0.04), "card", bev=0.0003)

if w == "shelf":
    K = Kit("shelf_metal_pc", ["shelfp", "steel_dull", "black", "steel", "jar", "fluid", "card", "olive", "rustiron"])
    W, D, H = 1.6, 0.5, 2.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * (W / 2 - 0.02), sy * (D / 2 - 0.02)
            K.box((x, y, H / 2), (0.04, 0.04, H), "shelfp", bev=0.003)
            K.box((x - sx * 0.013, y, H / 2), (0.014, 0.04, H), "shelfp", bev=0.002) if False else None
            for k in range(14): K.box((x, y + (-sy * 0.0205), 0.1 + k * 0.14), (0.012, 0.002, 0.045), "black", bev=0.0003)   # asole di aggancio
            K.box((x, y, 0.005), (0.06, 0.06, 0.01), "steel_dull", bev=0.002)
    zs = [0.18, 0.62, 1.06, 1.5, 1.94]
    for zi, z in enumerate(zs):
        K.box((0, 0, z), (W - 0.04, D - 0.04, 0.012), "shelfp", bev=0.002)
        K.box((0, -D / 2 + 0.022, z + 0.012), (W - 0.04, 0.012, 0.03), "shelfp", bev=0.002)    # bordo anteriore ripiegato
        K.box((0, D / 2 - 0.022, z + 0.025), (W - 0.04, 0.012, 0.05), "shelfp", bev=0.002)
        for sx in (-1, 1): K.box((sx * (W / 2 - 0.04), 0, z + 0.015), (0.01, D - 0.06, 0.03), "shelfp", bev=0.002)
        for sx in (-1, 1):
            K.screw((sx * (W / 2 - 0.02), -D / 2 + 0.0, z), (0, -1, 0), 0.0045, "steel") if False else None
    # controventi sul retro
    for sz in (0, 1):
        z0, z1 = (0.18, 1.06) if sz == 0 else (1.06, 1.94)
        K.rod((-W / 2 + 0.04, D / 2 - 0.005, z0), (W / 2 - 0.04, D / 2 - 0.005, z1), 0.006, "steel_dull", 8)
        K.rod((W / 2 - 0.04, D / 2 - 0.005, z0), (-W / 2 + 0.04, D / 2 - 0.005, z1), 0.006, "steel_dull", 8)
    # contenuto: vasi di campioni, scatole e raccoglitori
    for zi, z in enumerate(zs[:-1]):
        x = -W / 2 + 0.12
        while x < W / 2 - 0.1:
            t = rnd.random()
            if t < 0.5:
                jar(K, x, rnd.uniform(-0.05, 0.05), z + 0.006, rnd.choice([0.04, 0.05, 0.06]), rnd.choice([0.12, 0.17, 0.22])); x += 0.15
            elif t < 0.8:
                bw = rnd.uniform(0.14, 0.24); bh = rnd.uniform(0.1, 0.2)
                K.box((x + bw / 2, 0, z + 0.006 + bh / 2), (bw, D - 0.14, bh), "olive", bev=0.003)
                K.box((x + bw / 2, -(D - 0.14) / 2 - 0.0008, z + 0.006 + bh / 2), (0.1, 0.002, 0.045), "card", bev=0.0004)
                x += bw + 0.03
            else:
                for q in range(3):
                    K.box((x + q * 0.035, 0, z + 0.006 + 0.14), (0.03, D - 0.16, 0.28), "rustiron" if q == 1 else "shelfp", bev=0.002)
                x += 0.13
elif w == "crate":
    K = Kit("crate_sample_pc", ["wood", "steel", "steel_dull", "black", "card", "rustiron"])
    W, D, H = 0.9, 0.6, 0.5
    for i in range(5):
        K.box((0, -D / 2 + 0.01, 0.06 + i * 0.09), (W, 0.02, 0.085), "wood", bev=0.003)
        K.box((0, D / 2 - 0.01, 0.06 + i * 0.09), (W, 0.02, 0.085), "wood", bev=0.003)
    for i in range(5):
        for sx in (-1, 1): K.box((sx * (W / 2 - 0.01), 0, 0.06 + i * 0.09), (0.02, D, 0.085), "wood", bev=0.003)
    K.box((0, 0, 0.01), (W - 0.02, D - 0.02, 0.02), "wood", bev=0.002)
    for sx in (-1, 1):
        for sy in (-1, 1): K.box((sx * (W / 2 - 0.035), sy * (D / 2 - 0.035), H / 2), (0.07, 0.07, H), "wood", bev=0.004)   # montanti d'angolo
    for sx in (-1, 1): K.box((sx * 0.25, 0, H + 0.01), (0.07, D, 0.02), "wood", bev=0.003)
    K.box((0, 0, H + 0.015), (W, D, 0.02), "wood", bev=0.003)                                                           # coperchio
    for sx in (-1, 1):                                                                                                   # reggette d'acciaio con chiodi
        K.box((sx * 0.3, -D / 2 - 0.003, H / 2), (0.035, 0.004, H + 0.03), "steel_dull", bev=0.001)
        K.box((sx * 0.3, D / 2 + 0.003, H / 2), (0.035, 0.004, H + 0.03), "steel_dull", bev=0.001)
        for zz in (0.08, 0.25, 0.42): K.screw((sx * 0.3, -D / 2 - 0.0053, zz), (0, -1, 0), 0.006, "steel")
    for sy in (-1, 1): K.box((0, sy * (D / 2 - 0.0), H + 0.0265), (W - 0.1, 0.022, 0.004), "steel_dull", bev=0.0005)
    K.box((0, -D / 2 - 0.004, 0.3), (0.22, 0.003, 0.14), "card", bev=0.0006)                                           # etichetta
    for sx in (-1, 1): K.box((sx * (W / 2 + 0.0), 0, 0.3), (0.012, 0.18, 0.05), "black", bev=0.002)                      # presa a mano
elif w == "bench":
    K = Kit("bench_lab_pc", ["steel_dull", "steel", "black", "wood", "rubber", "brass", "jar", "fluid", "card", "rustiron"])
    W, D, H = 1.8, 0.75, 0.9
    for sx in (-1, 1):
        for sy in (-1, 1): K.box((sx * (W / 2 - 0.05), sy * (D / 2 - 0.05), (H - 0.04) / 2), (0.05, 0.05, H - 0.04), "steel_dull", bev=0.003)
        K.box((sx * (W / 2 - 0.05), 0, 0.2), (0.04, D - 0.1, 0.04), "steel_dull", bev=0.002)
    K.box((0, -D / 2 + 0.05, 0.2), (W - 0.1, 0.04, 0.04), "steel_dull", bev=0.002)
    K.box((0, D / 2 - 0.05, 0.2), (W - 0.1, 0.04, 0.04), "steel_dull", bev=0.002)
    K.box((0, 0, H - 0.02), (W, D, 0.04), "wood", bev=0.004, seg=2)
    K.box((0, 0, H + 0.002), (W - 0.02, D - 0.02, 0.003), "black", bev=0.001)                                           # piano in gomma
    K.box((0, 0, 0.215), (W - 0.12, D - 0.12, 0.02), "wood", bev=0.003)                                                  # ripiano basso
    # cassetti
    for i, z in enumerate((0.75, 0.62, 0.49)):
        K.box((0.55, -D / 2 + 0.004, z), (0.5, 0.012, 0.115), "steel_dull", bev=0.003)
        K.box((0.55, -D / 2 - 0.014, z), (0.16, 0.012, 0.014), "steel", bev=0.003)
        for dx in (-0.075, 0.075): K.screw((0.55 + dx, -D / 2 - 0.0075, z), (0, -1, 0), 0.0045, "steel")
    # parete a fori sul retro con attrezzi
    K.box((0, D / 2 - 0.01, 1.35), (W, 0.02, 0.9), "steel_dull", bev=0.003)
    for r in range(5):
        for c in range(18): K.cyl((-W / 2 + 0.06 + c * 0.095, D / 2 - 0.0215, 1.0 + r * 0.19), 0.006, 0.004, "black", "Y", 8, bev=0.0003)
    for sx in (-1, 1): K.box((sx * (W / 2 - 0.02), D / 2 - 0.01, 1.35), (0.04, 0.03, 0.9), "steel_dull", bev=0.003)
    K.box((0, D / 2 - 0.05, 1.45), (W - 0.2, 0.06, 0.02), "steel_dull", bev=0.002)                                      # mensola
    for k in range(5): jar(K, -0.65 + k * 0.17, D / 2 - 0.05, 1.46, 0.035, rnd.choice([0.09, 0.12]))
    # attrezzi appesi: martello, pinza, cacciavite
    K.rod((-0.7, D / 2 - 0.03, 1.28), (-0.7, D / 2 - 0.03, 1.1), 0.008, "wood", 8)
    K.box((-0.7, D / 2 - 0.03, 1.3), (0.085, 0.025, 0.03), "steel", bev=0.003)
    K.rod((-0.5, D / 2 - 0.03, 1.28), (-0.5, D / 2 - 0.03, 1.12), 0.01, "rubber", 8)
    K.rod((-0.5, D / 2 - 0.03, 1.12), (-0.5, D / 2 - 0.03, 1.0), 0.0035, "steel", 6)
    # microscopio sul piano
    mx, my = -0.5, 0.0
    K.cyl((mx, my, H + 0.012), 0.09, 0.024, "black", "Z", 24, bev=0.003)
    K.box((mx, my + 0.05, H + 0.14), (0.04, 0.03, 0.26), "black", bev=0.004)
    K.cyl((mx, my, H + 0.19), 0.025, 0.2, "black", "Z", 18, bev=0.003, rot=(0.0, 0.0, 0.0)) if False else None
    K.rod((mx, my + 0.05, H + 0.22), (mx, my - 0.01, H + 0.3), 0.022, "black", 16)
    K.cyl((mx, my - 0.015, H + 0.31), 0.0165, 0.04, "steel", "Z", 16, bev=0.002)
    K.cyl((mx, my - 0.02, H + 0.15), 0.014, 0.04, "steel", "Z", 12, bev=0.002)
    K.box((mx, my - 0.02, H + 0.115), (0.09, 0.07, 0.008), "steel_dull", bev=0.002)
    K.torus((mx + 0.045, my + 0.05, H + 0.14), 0.014, 0.005, "steel", "X", 14, 8)
    # lampada da banco
    lx, ly = 0.15, 0.2
    K.cyl((lx, ly, H + 0.01), 0.06, 0.02, "black", "Z", 20, bev=0.003)
    K.rod((lx, ly, H + 0.02), (lx + 0.12, ly - 0.08, H + 0.32), 0.006, "steel", 8)
    K.rod((lx + 0.12, ly - 0.08, H + 0.32), (lx + 0.28, ly - 0.16, H + 0.24), 0.006, "steel", 8)
    K.cyl((lx + 0.3, ly - 0.16, H + 0.21), 0.055, 0.1, "black", "Z", 18, rad2=0.02, bev=0.003)
    # portaprovette e vasi
    K.box((0.1, -0.12, H + 0.03), (0.28, 0.08, 0.06), "wood", bev=0.003)
    for k in range(6):
        K.cyl((-0.01 + k * 0.045, -0.12, H + 0.075), 0.007, 0.09, "jar", "Z", 10, bev=0.001)
        K.cyl((-0.01 + k * 0.045, -0.12, H + 0.06), 0.0055, 0.045, "fluid", "Z", 8, bev=0.0005)
    for k in range(3): jar(K, 0.5 + k * 0.13, 0.14, H + 0.003, 0.045, 0.14)
    K.box((0.55, -0.15, H + 0.01), (0.2, 0.28, 0.02), "card", rot=(0, 0, 0.2), bev=0.001)                              # quaderno
    # morsa
    vx = -W / 2 + 0.12
    K.box((vx, -D / 2 + 0.12, H + 0.04), (0.08, 0.14, 0.08), "rustiron", bev=0.004)
    K.box((vx, -D / 2 + 0.03, H + 0.04), (0.05, 0.06, 0.07), "rustiron", bev=0.004)
    K.rod((vx, -D / 2 + 0.2, H + 0.04), (vx, -D / 2 + 0.34, H + 0.04), 0.01, "steel", 12)
    K.rod((vx - 0.06, -D / 2 + 0.34, H + 0.04), (vx + 0.06, -D / 2 + 0.34, H + 0.04), 0.005, "steel", 8)
else:
    raise SystemExit("w sconosciuto")
nm = {"shelf": "shelf_metal_pc", "crate": "crate_sample_pc", "bench": "bench_lab_pc"}[w]
go(K, nm)
