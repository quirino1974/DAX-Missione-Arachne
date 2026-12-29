# Ragno CACCIATORE (taglia cane) e sacca del ragno SPUTATORE, nostri, un GLB per parte articolata.
# Uso: PART=<hunter_thorax|hunter_abd|hunter_head|hunter_fang|hunter_femur|hunter_tibia|spitter_abd> SZ=512 blender -b --python hunter.py -- <uscita.glb>
# TMPP = prefisso dei file temporanei del bake. Riusa le funzioni di creature.py; stesse lunghezze delle zampe del ragno (l'andatura IK resta valida).
import os, sys
_D = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(_D, "creature.py")).read().split('globals()["fn_" + PART]')[0]
exec(compile(_src, "creature", "exec"), globals())

def PROC(m):
    n = m.name
    if PART.startswith("hunter"):
        if n == "Chitina": pr_chit(m, (0.05, 0.022, 0.014), (0.2, 0.06, 0.02), (0.008, 0.004, 0.003), 30.0, 0.3, 0.3)
        elif n == "Placca": pr_chit(m, (0.16, 0.035, 0.015), (0.42, 0.14, 0.03), (0.03, 0.008, 0.004), 38.0, 0.26, 0.2)
        elif n == "Peli": pr_hair(m)
        else: proc(m)
    else:
        if n == "Chitina": pr_chit(m, (0.035, 0.04, 0.015), (0.14, 0.17, 0.04), (0.02, 0.022, 0.008), 24.0, 0.25, 0.2)
        elif n == "Pustola": pr_chit(m, (0.32, 0.48, 0.03), (0.62, 0.75, 0.08), (0.1, 0.16, 0.01), 18.0, 0.15, 0.0)
        elif n == "Peli": pr_hair(m)
        else: proc(m)

def hunter_thorax():
    ell((0, 0.1, 0.0), (0.33, 0.42, 0.22), "chit", 0.014, 6, 11, u=14, v=9)
    ell((0, 0.14, 0.12), (0.22, 0.3, 0.15), "plate", 0.012, 7, 12, u=11, v=7)        # scudo rialzato
    for k in range(4):                                                              # cresta di spine dorsali
        cone((0, 0.28 - k * 0.14, 0.22), (0, 0.2 - k * 0.14, 0.38 - k * 0.025), 0.035, 0.0, "plate", 6)
    for i in range(4):
        for sx in (-1, 1):
            ell((sx * 0.27, 0.3 - 0.17 * i, -0.01), (0.14, 0.1, 0.12), "chit", 0.006, 8, i, u=6, v=4)
            cone((sx * 0.3, 0.3 - 0.17 * i, 0.07), (sx * 0.43, 0.27 - 0.17 * i, 0.19), 0.028, 0.0, "plate", 5)
    bristles(24, lambda i: (V((math.sin(i * 2.4) * 0.24, math.cos(i * 1.7) * 0.24, 0.14)), V((math.sin(i * 2.4) * 0.5, -0.5, 1))), "hair", 0.1, 0.008)

def hunter_abd():
    ell((0, 0, 0), (0.3, 0.5, 0.27), "chit", 0.025, 4, 13, u=14, v=9)
    for k in range(5):                                                              # placche a embrice
        y = -0.3 + k * 0.14
        s = math.sqrt(max(0.0, 1 - (y / 0.5) ** 2))
        ell((0, y, 0.05), (0.28 * s, 0.075, 0.26 * s), "plate", 0.006, 6, k, u=9, v=5)
    for sx in (-1, 1):
        for k in range(3):
            cone((sx * 0.18, 0.15 - k * 0.2, 0.2), (sx * 0.3, 0.05 - k * 0.2, 0.34), 0.03, 0.0, "chit", 5)
        cone((sx * 0.07, -0.42, -0.05), (sx * 0.09, -0.62, -0.1), 0.06, 0.015, "chit", 6)
    bristles(50, lambda i: (V((math.sin(i * 2.4) * 0.24, 0.42 * math.sin(i * 1.3), 0.2 + math.cos(i * 1.3) * 0.07)), V((math.sin(i * 2.4) * 0.6, -0.6, 1))), "hair", 0.12, 0.007)

def hunter_head():
    ell((0, 0, 0), (0.2, 0.15, 0.14), "chit", 0.008, 7, 15, u=12, v=8)
    ell((0, 0.02, 0.09), (0.15, 0.1, 0.07), "plate", 0.006, 7, 16, u=8, v=5)
    for sx in (-1, 1):
        ell((sx * 0.055, 0.125, 0.05), (0.045, 0.035, 0.045), "black", u=8, v=5)    # orbite dei due occhi grandi
        ell((sx * 0.085, 0.085, -0.05), (0.075, 0.09, 0.1), "plate", 0.004, 8, 6, u=8, v=5)   # cheliceri massicci
        lathe((sx * 0.14, 0.11, -0.02), (sx * 0.2, 0.25, -0.02), [(0, 0.032), (1, 0.025)], "chit", 6)
        lathe((sx * 0.2, 0.25, -0.02), (sx * 0.19, 0.36, -0.13), [(0, 0.025), (0.6, 0.03), (1, 0.0)], "chit", 6)
    ell((0, 0.12, -0.11), (0.085, 0.045, 0.04), "black", u=7, v=4)

def hunter_fang():
    lathe((0, 0, 0.0), (0, 0.05, -0.14), [(0, 0.062), (0.5, 0.058), (1, 0.04)], "plate", 8, lump=0.003)
    lathe((0, 0.05, -0.14), (0, 0.11, -0.27), [(0, 0.04), (0.4, 0.032), (1, 0.018)], "fang", 7)
    lathe((0, 0.11, -0.27), (0, 0.21, -0.32), [(0, 0.018), (1, 0.0)], "fang", 6)

def hunter_femur():
    L = 0.53
    lathe((0, 0, 0), (0, 0, L), [(0, 0.07), (0.1, 0.1), (0.35, 0.12), (0.7, 0.085), (0.93, 0.064), (1, 0.06)], "chit", 6, ey=0.85, lump=0.006, seed=23)
    ell((0, 0, L * 0.55), (0.1, 0.092, 0.05), "plate", 0.003, 9, 1, u=6, v=4)
    ell((0, 0, L), (0.085, 0.085, 0.08), "plate", u=6, v=4)                          # ginocchio corazzato
    cone((0.05, 0, L), (0.16, 0, L + 0.07), 0.035, 0.0, "chit", 5)
    bristles(8, lambda i: (V((math.cos(i * 1.9) * 0.08, math.sin(i * 1.9) * 0.07, L * (0.2 + (i % 6) * 0.12))), V((math.cos(i * 1.9), math.sin(i * 1.9), 0.5))), "hair", 0.11, 0.007)

def hunter_tibia():
    L = 0.85
    ell((0, 0, 0), (0.078, 0.078, 0.078), "chit", u=6, v=4)
    lathe((0, 0, 0), (0, 0, L), [(0, 0.075), (0.08, 0.085), (0.4, 0.06), (0.45, 0.074), (0.5, 0.055), (0.8, 0.038), (0.96, 0.02), (1, 0.0)], "chit", 6, lump=0.005, seed=27)
    lathe((0, 0, L * 0.86), (0, 0, L + 0.07), [(0, 0.028), (0.6, 0.018), (1, 0.0)], "fang", 5)       # artiglio chiaro
    ell((0, 0, L * 0.45), (0.08, 0.08, 0.04), "plate", 0.002, 2, 1, u=6, v=4)
    for k in range(3):
        cone((0.04, 0, L * (0.2 + k * 0.18)), (0.13, 0, L * (0.27 + k * 0.18)), 0.022, 0.0, "plate", 4)
    bristles(9, lambda i: (V((math.cos(i * 2.1) * 0.045, math.sin(i * 2.1) * 0.045, L * (0.1 + (i % 9) * 0.085))), V((math.cos(i * 2.1), math.sin(i * 2.1), 0.4))), "hair", 0.08, 0.006)

def spitter_abd():
    ell((0, -0.04, 0.05), (0.38, 0.52, 0.34), "chit", 0.03, 5, 31, u=18, v=12)       # sacca del veleno gonfia
    for i in range(24):                                                             # vesciche
        t = i / 23.0
        a = i * 2.39996
        z = 0.95 - t * 1.1
        r = math.sqrt(max(0.0, 1 - z * z))
        p = (0.36 * r * math.cos(a), -0.04 + 0.49 * r * math.sin(a), 0.05 + 0.32 * z)
        s = 0.05 + 0.045 * ((i * 7) % 5) / 4.0
        ell(p, (s, s, s * 0.8), "pust", 0.004, 8, i, u=8, v=6)
    lathe((0, 0.4, 0.28), (0, 0.56, 0.44), [(0, 0.09), (0.6, 0.055), (1, 0.035)], "pust", 8)     # ugello dorsale
    for sx in (-1, 1):
        cone((sx * 0.07, -0.5, -0.02), (sx * 0.08, -0.68, -0.06), 0.06, 0.02, "chit", 6)
    bristles(70, lambda i: (V((math.sin(i * 2.4) * 0.3, 0.42 * math.sin(i * 1.3), 0.32 + math.cos(i * 1.3) * 0.05)), V((math.sin(i * 2.4) * 0.6, -0.4, 1))), "hair", 0.11, 0.006)

globals()[PART]()
_tail = open(os.path.join(_D, "_mdsc_tail.py")).read().replace("/tmp/camper_", os.environ.get("TMPP", "/tmp/camper_"))
exec(compile(_tail, "tail", "exec"), globals())
