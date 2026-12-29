"""Props piu' visti (sostituiscono i Quaternius con lo stesso nome e le stesse misure) - pista C.
blender -b --python props.py -- p=Table_Large [out=DIR] [size=512]. Origine e misure come il gltf originale (assets/props/NOME.gltf). Blender: X larghezza, Y profondita' (gltf -Z), Z su."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())
reset()
kv = run_args(); P = kv.get("p", "Stool")
SZ = int(kv.get("size", 512))
def plank_top(K, w, d, z, th, n, m="wood", gap=0.004, nails=True):
    pw = (d - gap * (n - 1)) / n
    for i in range(n):
        y = -d / 2 + pw / 2 + i * (pw + gap)
        K.box((0, y, z), (w, pw, th), m, bev=0.004, seg=2)
        if nails:
            for sx in (-1, 1):
                for k in (0.06, 0.12):
                    K.cyl((sx * (w / 2 - k), y, z + th / 2), 0.0042, 0.003, "steel", "Z", 10, bev=0.0006)

if P == "Table_Large":
    K = Kit(P, ["wood", "steel", "rustiron"]); W, D, H = 2.848, 1.097, 0.815
    plank_top(K, W, D, H - 0.03, 0.06, 5)
    for sx in (-1, 1):
        K.box((sx * (W / 2 - 0.06), 0, H - 0.075), (0.09, D - 0.1, 0.06), "wood", bev=0.005)                 # traversa di testa
        for sy in (-1, 1):
            x, y = sx * (W / 2 - 0.12), sy * (D / 2 - 0.1)
            K.box((x, y, (H - 0.1) / 2), (0.1, 0.1, H - 0.1), "wood", bev=0.006, seg=2)                         # gamba
            K.box((x, y, 0.06), (0.108, 0.108, 0.02), "rustiron", bev=0.004)                                    # puntale in ferro
            K.box((x, y + sy * 0.0505, H - 0.18), (0.075, 0.008, 0.09), "rustiron", bev=0.003)                  # piastra
            for dz in (-0.03, 0.03): K.screw((x, y + sy * 0.0545, H - 0.18 + dz), (0, sy, 0), 0.0075, "steel", rot=dz * 90)
        K.box((sx * (W / 2 - 0.12), 0, 0.2), (0.07, D - 0.2, 0.06), "wood", bev=0.005)                         # traversa bassa
    K.box((0, 0, 0.22), (W - 0.3, 0.07, 0.05), "wood", bev=0.005)                                                # stanga centrale
    for sy in (-1, 1): K.box((0, sy * (D / 2 - 0.1), H - 0.1), (W - 0.3, 0.05, 0.1), "wood", bev=0.005)       # grembiule
elif P == "Workbench":
    K = Kit(P, ["wood", "steel", "rustiron", "black"]); W, D, H = 2.02, 1.02, 0.895
    K.box((0, 0, H - 0.04), (W, D, 0.08), "wood", bev=0.006, seg=2)
    for i in range(8): K.box((0, -D / 2 + 0.06 + i * 0.128, H + 0.0005), (W - 0.01, 0.0016, 0.002), "black", bev=0.0003)   # giunti fra le doghe
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.box((sx * (W / 2 - 0.1), sy * (D / 2 - 0.1), (H - 0.08) / 2), (0.1, 0.1, H - 0.08), "wood", bev=0.006)
    for sy in (-1, 1): K.box((0, sy * (D / 2 - 0.1), H - 0.15), (W - 0.2, 0.05, 0.12), "wood", bev=0.005)
    for sx in (-1, 1): K.box((sx * (W / 2 - 0.1), 0, H - 0.15), (0.05, D - 0.2, 0.12), "wood", bev=0.005)
    K.box((0, 0, 0.25), (W - 0.22, D - 0.2, 0.04), "wood", bev=0.005)                                              # ripiano basso
    # morsa sul piano (ganasce in ferro, vite lungo X con manovella)
    vx = W / 2 - 0.16; vy = -D / 2 + 0.11; vz = H + 0.03
    K.box((vx, vy, H + 0.03), (0.07, 0.12, 0.06), "rustiron", bev=0.004)
    K.box((vx - 0.16, vy, H + 0.03), (0.05, 0.12, 0.06), "rustiron", bev=0.004)
    K.rod((vx - 0.04, vy, vz), (vx - 0.4, vy, vz), 0.012, "steel", 14)
    K.rod((vx - 0.4, vy - 0.07, vz), (vx - 0.4, vy + 0.07, vz), 0.0055, "steel", 10)
    for yy in (-1, 1): K.lathe((vx - 0.4, vy + yy * 0.07, vz), [(0, 0), (0, 0.013), (0.007, 0.013), (0.007, 0)], "steel", "Y", 14)
    # cassetto con maniglia
    K.box((-W / 4, -D / 2 + 0.002, H - 0.15), (0.6, 0.02, 0.12), "wood", bev=0.004)
    K.box((-W / 4, -D / 2 - 0.012, H - 0.15), (0.2, 0.012, 0.016), "steel", bev=0.003)
    for dx in (-0.09, 0.09): K.screw((-W / 4 + dx, -D / 2 - 0.0071, H - 0.15), (0, -1, 0), 0.006, "steel")
elif P == "Stool":
    K = Kit(P, ["wood", "steel", "rustiron"]); H = 0.588
    K.lathe((0, 0, H - 0.05), [(0, 0), (0, 0.236), (0.012, 0.24), (0.04, 0.24), (0.05, 0.232), (0.05, 0)], "wood", "Z", 40)
    for i in range(3):
        a = i * 2 * PI / 3 + 0.3; c, s = math.cos(a), math.sin(a)
        K.rod((c * 0.15, s * 0.15, H - 0.05), (c * 0.215, s * 0.215, 0.0), 0.024, "wood", 12, 0.017, 0.002)
        K.screw((c * 0.152, s * 0.152, H - 0.0), (0, 0, 1), 0.006, "steel", rot=a) if False else None
    for i in range(3):
        a = i * 2 * PI / 3 + 0.3 + PI / 3
    K.torus((0, 0, 0.2), 0.162, 0.011, "wood", "Z", 32, 8)
elif P in ("Bucket_Metal", "Bucket_Wooden_1"):
    if P == "Bucket_Metal":
        K = Kit(P, ["galv", "steel"]); h = 0.365
        K.lathe((0, 0, 0.0), [(0, 0), (0, 0.19), (0.008, 0.2), (0.02, 0.205), (0.35, 0.236), (0.362, 0.24), (0.368, 0.2415), (0.365, 0.236)], "galv", "Z", 40)
        K.torus((0, 0, h - 0.004), 0.2395, 0.0065, "galv", "Z", 40, 8)
        for z in (0.1, 0.2, 0.28): K.torus((0, 0, z), 0.2 + 0.036 * (z / 0.35) , 0.003, "galv", "Z", 40, 6)
        for sx in (-1, 1):
            K.cyl((sx * 0.233, 0, 0.3), 0.012, 0.012, "steel", "X", 12, bev=0.001)
        pts = [(math.cos(PI * t / 12) * 0.233, 0.0, 0.3 + math.sin(PI * t / 12) * 0.058) for t in range(13)]
        for a, b in zip(pts[:-1], pts[1:]): K.rod(a, b, 0.0035, "steel", 8)
    else:
        K = Kit(P, ["wood", "rustiron", "rope"]); h = 0.293
        K.lathe((0, 0, 0.0), [(0, 0), (0, 0.18), (0.005, 0.184), (0.28, 0.216), (0.29, 0.216), (0.29, 0.206), (0.03, 0.18)], "wood", "Z", 36)
        for i in range(24):
            a = i * 2 * PI / 24
            K.box((math.cos(a) * 0.2, math.sin(a) * 0.2, 0.15), (0.0035, 0.06, 0.28), "wood", rot=(0, 0, a + PI / 2) if False else (0, 0, a), bev=0.0006) if False else None
        for z, r in ((0.045, 0.191), (0.12, 0.2), (0.235, 0.211)): K.torus((0, 0, z), r + 0.002, 0.0055, "rustiron", "Z", 40, 8)
        pts = [(math.cos(PI * t / 12) * 0.213, 0.0, 0.25 + math.sin(PI * t / 12) * 0.11) for t in range(13)]
        for a, b in zip(pts[:-1], pts[1:]): K.rod(a, b, 0.006, "rope", 8)
elif P == "Bag":
    K = Kit(P, ["rope", "cloth"]) ; K.slots = K.slots
    K = Kit(P, ["cloth", "rope"])
    # sacco di tela: corpo a botte irregolare con colletto legato
    prof = [(0, 0), (0, 0.26), (0.05, 0.3), (0.25, 0.32), (0.5, 0.28), (0.62, 0.17), (0.66, 0.1), (0.72, 0.075), (0.78, 0.115), (0.81, 0.16), (0.8, 0.05), (0.8, 0.0)]
    K.lathe((0, 0, 0.0), prof, "cloth", "Z", 28, rot=(0, 0, 0))
    K.torus((0, 0, 0.7), 0.083, 0.0065, "rope", "Z", 24, 8); K.torus((0, 0, 0.67), 0.1, 0.0055, "rope", "Z", 24, 8)
    K.rod((0.08, 0, 0.7), (0.16, 0.0, 0.6), 0.0045, "rope", 8)
elif P == "Pouch_Large":
    K = Kit(P, ["leather", "rope"])
    K.lathe((0, 0, 0.0), [(0, 0), (0, 0.09), (0.03, 0.115), (0.09, 0.11), (0.125, 0.07), (0.145, 0.05), (0.18, 0.06), (0.16, 0.03), (0.16, 0.0)], "leather", "Z", 24)
    K.torus((0, 0, 0.128), 0.048, 0.0035, "rope", "Z", 20, 6)
    K.rod((0.05, 0, 0.128), (0.09, 0.0, 0.08), 0.003, "rope", 6)
elif P == "Rope_1":
    K = Kit(P, ["rope"])
    for layer in range(2):
        for ring in range(3):
            r = 0.17 + ring * 0.036 + layer * 0.01
            K.torus((0, 0, 0.018 + layer * 0.03), r, 0.0165, "rope", "Z", 44, 9)
    K.rod((0.2, 0.0, 0.03), (0.34, 0.1, 0.012), 0.0165, "rope", 9)
elif P == "Chain_Coil":
    K = Kit(P, ["rustiron"])
    n = 150
    for i in range(n):
        t = i / n * 3 * 2 * PI; r = 0.4 - 0.036 * (t / (2 * PI))
        x, y, z = math.cos(t) * r, math.sin(t) * r, 0.012 + (0.011 if i % 2 else 0.0) + 0.006 * (t / (2 * PI))
        K.torus((x, y, z + (0.012 if i % 2 == 0 else 0.0)), 0.0215, 0.0052, "rustiron", "Z", 18, 7, rot=(PI / 2 if i % 2 else 0, 0, t + PI / 2))
elif P == "Pickaxe_Bronze":
    K = Kit(P, ["wood", "steel_dull", "rope"]);
    K.lathe((0, 0, -0.494), [(0, 0), (0, 0.016), (0.1, 0.019), (0.6, 0.021), (1.1, 0.028), (1.198, 0.026), (1.198, 0)], "wood", "Z", 18)
    hz = 0.64
    hd = [(-0.4, hz - 0.045), (-0.3, hz - 0.015), (-0.12, hz + 0.03), (0.0, hz + 0.04), (0.12, hz + 0.03), (0.3, hz - 0.015), (0.4, hz - 0.045), (0.3, hz - 0.03), (0.12, hz - 0.045), (0.0, hz - 0.045), (-0.12, hz - 0.045), (-0.3, hz - 0.03)]
    K.slab(hd, 0.045, (0, 0, 0), "steel_dull", plane="XZ", rad=0.004, bev=0.003, seg=2)
    K.box((0, 0, hz), (0.07, 0.056, 0.095), "steel_dull", bev=0.005)
    K.torus((0, 0, hz - 0.1), 0.027, 0.006, "steel_dull", "Z", 16, 6) if False else None
elif P == "Torch_Metal":
    K = Kit(P, ["rustiron", "wood", "steel"])
    K.box((0, 0.004, 0.0), (0.22, 0.008, 0.3), "rustiron", bev=0.002)
    for dz in (-0.1, 0.1):
        for dx in (-0.08, 0.08): K.screw((dx, 0.0, dz), (0, 1, 0), 0.0065, "steel", rot=dx * 80 + dz * 50)
    K.rod((0, -0.01, 0.0), (0, -0.2, -0.04), 0.014, "rustiron", 10)
    K.rod((0, -0.2, -0.04), (0, -0.25, 0.06), 0.012, "rustiron", 10)
    K.lathe((0, -0.26, 0.04), [(0, 0), (0, 0.035), (0.04, 0.065), (0.1, 0.095), (0.1, 0.085), (0.04, 0.056), (0.0, 0.03)], "rustiron", "Z", 20)
    K.rod((0, -0.26, 0.04), (0, -0.26, 0.37), 0.025, "wood", 12, 0.028)
    K.torus((0, -0.26, 0.1), 0.027, 0.004, "rustiron", "Z", 16, 6); K.torus((0, -0.26, 0.2), 0.0305, 0.004, "rustiron", "Z", 16, 6)
elif P == "Shelf_Simple":
    K = Kit(P, ["wood", "rustiron", "steel"])
    K.box((0, -0.19, 0.092), (1.18, 0.29, 0.032), "wood", bev=0.004)
    for sx in (-1, 1):
        K.slab([(0.0, 0.0), (0.0, -0.3), (0.025, -0.3), (0.28 * 0, -0.04)], 0.03, (sx * 0.4, 0, 0), "rustiron", plane="YZ", bev=0.002) if False else None
        K.box((sx * 0.45, -0.045, -0.04), (0.04, 0.012, 0.28), "rustiron", bev=0.002)
        K.rod((sx * 0.45, -0.05, -0.17), (sx * 0.45, -0.3, 0.076), 0.011, "rustiron", 10)
        for dz in (-0.12, 0.0): K.screw((sx * 0.45, -0.0515, dz), (0, -1, 0), 0.005, "steel", rot=dz * 70)
    K.box((0, -0.047, 0.02), (1.18, 0.012, 0.18), "wood", bev=0.004)
elif P == "Barrel":
    K = Kit(P, ["wood", "rustiron", "steel"])
    prof = [(0, 0), (0, 0.31), (0.012, 0.334), (0.1, 0.347), (0.3, 0.3495), (0.45, 0.3495), (0.6, 0.349), (0.8, 0.347), (0.888, 0.334), (0.9, 0.31), (0.9, 0)]
    prof = [(z, r) for z, r in [(0, 0), (0.0, 0.3), (0.02, 0.325), (0.2, 0.343), (0.45, 0.349), (0.7, 0.343), (0.88, 0.325), (0.9, 0.3), (0.9, 0)]]
    K.lathe((0, 0, 0), prof, "wood", "Z", 40)
    for z, r in ((0.08, 0.333), (0.2, 0.344), (0.7, 0.344), (0.82, 0.333)):
        K.torus((0, 0, z), r + 0.002, 0.0085, "rustiron", "Z", 40, 8)
    for i in range(20):                                  # doghe: scanalature fra le assi
        a = i * 2 * PI / 20
        K.box((math.cos(a) * 0.3492, math.sin(a) * 0.3492, 0.45), (0.0035, 0.004, 0.86), "black" if False else "rustiron", rot=(0, 0, a), bev=0.0004) if False else None
    K.cyl((0, 0, 0.9), 0.3, 0.012, "wood", "Z", 36, bev=0.003)
    K.lathe((0.14, 0.1, 0.9), [(0, 0), (0, 0.04), (0.012, 0.04), (0.012, 0)], "steel", "Z", 20)
elif P == "Crate_Metal":
    K = Kit(P, ["galv", "steel", "olive"]); W = 0.864; H = 0.871
    K.box((0, 0, H / 2), (W - 0.02, W - 0.02, H - 0.02), "olive", bev=0.012, seg=2)
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.box((sx * (W / 2 - 0.02), sy * (W / 2 - 0.02), H / 2), (0.05, 0.05, H), "galv", bev=0.006)
    for z in (0.03, H - 0.03):
        for sd in (-1, 1):
            K.box((sd * (W / 2 - 0.005), 0, z), (0.014, W, 0.06), "galv", bev=0.004)
            K.box((0, sd * (W / 2 - 0.005), z), (W, 0.014, 0.06), "galv", bev=0.004)
    for sd in (-1, 1):                                    # nervature stampate sulle facce
        for k in (-1, 0, 1):
            K.box((k * 0.24, sd * (W / 2 - 0.0005), H / 2), (0.07, 0.01, H - 0.2), "olive", bev=0.003)
            K.box((sd * (W / 2 - 0.0005), k * 0.24, H / 2), (0.01, 0.07, H - 0.2), "olive", bev=0.003)
    for sx in (-1, 1):                                    # maniglie
        K.box((sx * (W / 2 + 0.01), 0, H - 0.2), (0.02, 0.2, 0.03), "steel", bev=0.005)
    for sy in (-1, 1): K.box((0, sy * (W / 2 + 0.014), H * 0.72), (0.12, 0.028, 0.06), "steel", bev=0.005)
    K.rivet((0, W / 2 + 0.001, 0.5), (0, 1, 0), 0.01, "steel") if False else None
    for sx in (-1, 1):
        for z in (0.1, H - 0.1): K.rivet((sx * (W / 2 - 0.02), W / 2 + 0.0, z), (0, 1, 0), 0.01, "steel")
elif P == "Crate_Wooden":
    K = Kit(P, ["wood", "steel", "rustiron"]); W = 0.85; H = 0.93
    z0 = 0.0
    for i in range(6):
        K.box((0, 0, 0.03 + i * 0.155 + 0.07), (W - 0.1, W - 0.1, 0.15), "wood", bev=0.004) if False else None
    for sd in (-1, 1):
        for i in range(6):
            zc = 0.06 + i * 0.152
            K.box((sd * (W / 2 - 0.012), 0, zc + 0.04), (0.024, W - 0.08, 0.148), "wood", bev=0.004)
            K.box((0, sd * (W / 2 - 0.012), zc + 0.04), (W - 0.08, 0.024, 0.148), "wood", bev=0.004)
    K.box((0, 0, 0.08), (W - 0.06, W - 0.06, 0.02), "wood", bev=0.003)
    K.box((0, 0, H - 0.015), (W - 0.02, W - 0.02, 0.03), "wood", bev=0.004)
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.box((sx * (W / 2 - 0.035), sy * (W / 2 - 0.035), H / 2), (0.07, 0.07, H - 0.04), "wood", bev=0.006)
    for sd in (-1, 1):
        for sw in ((1, 0), (0, 1)):
            K.slab([(-0.4, -0.02), (0.4, -0.02), (0.4, 0.02), (-0.4, 0.02)], 0.012, (0, 0, 0), "wood", bev=0.002) if False else None
        for i in range(2):
            a = 0.0
            K.box((0, sd * (W / 2 + 0.003), 0.18 + i * 0.57), (W - 0.1, 0.012, 0.07), "wood", bev=0.003)
            K.box((sd * (W / 2 + 0.003), 0, 0.18 + i * 0.57), (0.012, W - 0.1, 0.07), "wood", bev=0.003)
            for k in (-0.34, -0.17, 0.0, 0.17, 0.34):
                K.cyl((k, sd * (W / 2 + 0.01), 0.18 + i * 0.57), 0.0052, 0.004, "steel", "Y", 10, bev=0.0006)
                K.cyl((sd * (W / 2 + 0.01), k, 0.18 + i * 0.57), 0.0052, 0.004, "steel", "X", 10, bev=0.0006)
elif P == "Chest_Wood":
    K = Kit(P, ["wood", "rustiron", "steel", "brass"]); W, D, H = 1.276, 0.756, 0.716
    K.box((0, 0, 0.2), (W - 0.04, D - 0.04, 0.4), "wood", bev=0.008)
    prof = [(0.0, 0.0)] 
    # coperchio a botte: profilo ad arco estruso lungo X
    arc_pts = [(-D / 2 + 0.02 + (D - 0.04) * i / 12, 0.4 + 0.18 * math.sin(PI * i / 12) * 0.0 + (0.316 * 0.0)) for i in range(13)]
    lid = [(-D / 2 + 0.01, 0.4)] + [(math.cos(PI - PI * i / 14) * (D / 2 - 0.01), 0.4 + math.sin(PI * i / 14) * 0.316) for i in range(15)] + [(D / 2 - 0.01, 0.4)]
    K.slab(lid, W - 0.02, (0, 0, 0), "wood", plane="XZ", bev=0.004, rot=(0, 0, 0)) if False else None
    K.slab([(p[0], p[1]) for p in lid], W - 0.02, (0, 0, 0), "wood", plane="YZ", bev=0.005)
    for x in (-W / 2 + 0.1, W / 2 - 0.1):
        K.slab([(p[0], p[1]) for p in lid], 0.07, (x, 0, 0), "rustiron", plane="YZ", bev=0.003) if False else None
        K.slab([(p[0] * 1.0, p[1] + 0.0) for p in lid], 0.06, (x, 0, 0.0), "rustiron", plane="YZ", bev=0.003)
        K.box((x, 0, 0.2), (0.062, D - 0.0, 0.4), "rustiron", bev=0.004)
    K.box((0, -D / 2 - 0.012, 0.4), (0.12, 0.03, 0.14), "brass", bev=0.008)
    K.cyl((0, -D / 2 - 0.03, 0.395), 0.012, 0.01, "black" if False else "steel", "Y", 14, bev=0.002)
    for sx in (-1, 1):
        for sy in (-1, 1): K.box((sx * (W / 2 - 0.04), sy * (D / 2 - 0.04), 0.03), (0.08, 0.08, 0.06), "rustiron", bev=0.006)
    for sx in (-1, 1): K.box((sx * (W / 2 + 0.015), 0, 0.3), (0.03, 0.14, 0.03), "steel", bev=0.006)
    K.rod((-0.3, D / 2 + 0.004, 0.43), (-0.3, D / 2 + 0.004, 0.35), 0.012, "steel", 10) if False else None
else:
    raise SystemExit("prop sconosciuto " + P)
outd = kv.get("out") or os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "assets", "props"))
bake_and_export(K, os.path.join(outd, P + ".gltf"), size=SZ, samples=int(kv.get("samples", 16)))
