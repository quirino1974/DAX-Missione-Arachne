"""Pistola semiautomatica generica (nessun marchio) - pista C, versione dettagliata (dev P, 26/12).
blender -b --python pistol.py -- q=alta|media|all [out=DIR]. Canna lungo +X, Z su, destra = -Y.
Parti distinte (una sola mesh cotta): carrello brunito con finestra di espulsione, zigrinature anteriori e posteriori e mire con puntini; canna con volata a corona
e asta guidamolla; fusto con guida accessori, ponticello, grilletto con leva di sicurezza, leva fermo-carrello, pulsante sgancio caricatore, perno di smontaggio;
impugnatura sagomata (dorso a coda di castoro, incavi per le dita, guance con zigrinatura a rombi, appoggio del pollice); caricatore con fondello e vite; passante."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_burn(c):
    """Brunitura con usura ai bordi, graffi e macchie d'olio (zone piu' lucide e scure)."""
    r = _mat_out(c, (0.018, 0.021, 0.03), (0.52, 0.52, 0.54), 0.36, (0.88, 1.0), 0.0, 1, 0.3, 0.05, dirt=(0.004, 0.004, 0.005), dirt_a=0.5, scr=0.45)
    oil = c.rng(c.noise(3.2, 4, 0.55, 0.6), 0.42, 0.62, 0.0, 1.0)
    r["rough"] = c.mulv(r["rough"], c.rng(oil, 0.0, 1.0, 1.0, 0.5))
    r["color"] = c.mixc(c.mulv(oil, 0.7), r["color"], (0.006, 0.007, 0.01))
    return r
def mat_grip(c):
    """Polimero nero opaco: zigrinatura a rombi (due serie di righe a 45 gradi) + puntinatura fine, usura sui bordi."""
    r = _mat_out(c, (0.014, 0.014, 0.015), (0.09, 0.09, 0.095), 0.86, 0.0, 0.0, 1, 0.6, 0.5, dirt_a=0.2)
    nt = c.nt
    hs = []
    for rot in (PI / 4, -PI / 4):
        mp = N(nt, "ShaderNodeMapping"); mp.inputs["Rotation"].default_value = (0, rot, 0)
        L(nt, c.obj, mp.inputs["Vector"])
        wv = N(nt, "ShaderNodeTexWave"); wv.wave_type = "BANDS"; wv.bands_direction = "X"
        wv.inputs["Scale"].default_value = 2300.0; wv.inputs["Distortion"].default_value = 0.0
        L(nt, mp.outputs["Vector"], wv.inputs["Vector"])
        hs.append(c.rng(wv.outputs["Fac"], 0.55, 1.0, 0.0, 1.0))
    ch = c.addv(hs[0], hs[1])
    v = c.voro(420)
    r["height"] = c.addv(c.addv(r["height"], c.mulv(ch, 1.4), clamp=False), c.rng(v, 0.0, 0.5, 0.0, 0.5), clamp=False)
    r["bump"] = 0.9
    return r
def mat_dot(c): return {"color": (0.55, 0.9, 0.5), "rough": 0.35, "metal": 0.0, "height": 0.0, "bump": 0.0}
MATLIB.update({"burn": mat_burn, "grip": mat_grip, "dot": mat_dot})

reset()
K = Kit("pistol_pc", ["burn", "parker", "black", "steel", "brass", "bore", "grip", "dot"])

# ------------------------------------------------------------------ carrello (slide)
K.slab([(-0.105, 0.0), (0.104, 0.0), (0.108, 0.005), (0.108, 0.027), (0.101, 0.033), (-0.100, 0.033), (-0.108, 0.029), (-0.108, 0.004)], 0.0268, (0, 0, 0.0), "burn", rad=0.0022, bev=0.0016, seg=3)
K.slab([(-0.098, 0.0325), (0.098, 0.0325), (0.098, 0.0352), (-0.098, 0.0352)], 0.0172, (0, 0, 0), "burn", bev=0.0011)                      # dorso piano del carrello
for sy in (-1, 1):
    for i in range(7):                                                                                                                  # zigrinatura posteriore inclinata
        K.box((-0.1005 + i * 0.0042, sy * 0.01355, 0.0165), (0.0017, 0.0012, 0.027), "black", rot=(0, 0.35, 0), bev=0.0003)
    for i in range(4):                                                                                                                  # zigrinatura anteriore
        K.box((0.0715 + i * 0.0042, sy * 0.01355, 0.0165), (0.0017, 0.0012, 0.022), "black", rot=(0, 0.35, 0), bev=0.0003)
    K.box((0.0, sy * 0.01355, 0.0295), (0.085, 0.0010, 0.0024), "black", bev=0.0003)                                                    # scanalatura superiore del fianco
# finestra di espulsione con bossolo in camera e estrattore
K.box((0.032, -0.0132, 0.0245), (0.056, 0.0030, 0.0125), "black", bev=0.0006)
K.box((0.034, -0.0108, 0.0222), (0.046, 0.0038, 0.0072), "steel", bev=0.0008)                                                            # coda della canna in vista
K.cyl((0.036, -0.0112, 0.0242), 0.0033, 0.028, "brass", "X", 14, bev=0.0004)                                                             # bossolo
K.box((0.008, -0.0140, 0.0262), (0.006, 0.0014, 0.0060), "steel", bev=0.0003)                                                            # estrattore
# mire con puntini (tacca fra due montanti, mirino a lama)
K.box((-0.092, 0, 0.0362), (0.014, 0.0172, 0.0016), "black", bev=0.0003)                                                                 # base a coda di rondine
for sy in (-1, 1):
    K.box((-0.0925, sy * 0.0070, 0.0402), (0.0075, 0.0058, 0.0072), "black", bev=0.0005)
    K.cyl((-0.0963, sy * 0.0070, 0.0412), 0.0017, 0.0010, "dot", "X", 12, bev=0.0)
K.box((-0.0885, 0, 0.0398), (0.0045, 0.0045, 0.0062), "black", bev=0.0003)
K.box((0.0955, 0, 0.0362), (0.0095, 0.0105, 0.0016), "black", bev=0.0003)
K.box((0.0968, 0, 0.0395), (0.0070, 0.0036, 0.0062), "black", bev=0.0005)                                                                # lama
K.cyl((0.0929, 0, 0.0402), 0.0019, 0.0010, "dot", "X", 12, bev=0.0)
# ------------------------------------------------------------------ canna e volata
K.lathe((0.103, 0, 0.0145), [(0, 0), (0, 0.0074), (0.006, 0.0076), (0.0105, 0.0072), (0.0125, 0.0066), (0.0125, 0.0)], "steel", "X", 32)       # volata con corona
K.lathe((0.1155, 0, 0.0145), [(0.0, 0), (0.0, 0.0050), (-0.004, 0.0044), (-0.004, 0.0)], "bore", "X", 24)                                       # anima
K.cyl((0.06, 0, 0.0005), 0.0034, 0.07, "steel", "X", 14, bev=0.0004)                                                                             # asta guidamolla (sotto il carrello)
K.lathe((0.0955, 0, 0.0005), [(0, 0), (0, 0.0045), (0.0075, 0.0045), (0.0075, 0)], "steel", "X", 16)                                            # tappo guidamolla
# ------------------------------------------------------------------ fusto con guida accessori, ponticello, grilletto
K.slab([(-0.1, 0.0), (0.078, 0.0), (0.081, -0.005), (0.081, -0.012), (0.056, -0.0165), (0.044, -0.0165), (0.039, -0.034), (0.0, -0.036), (-0.012, -0.012), (-0.1, -0.02)], 0.0232, (0, 0, 0.0), "parker", rad=0.0018, bev=0.0013, seg=3)
for i in range(3):
    K.box((0.062 + i * 0.0036, 0, -0.0138), (0.0015, 0.0252, 0.0034), "black", bev=0.0002)                                                       # guida accessori
K.slab(strip([(0.047, -0.0135), (0.050, -0.0375), (0.033, -0.0495), (0.002, -0.0475), (-0.009, -0.021)], 0.0042, 5), 0.0214, (0, 0, 0), "parker", bev=0.0009)   # ponticello
K.slab(strip([(0.002, -0.0135), (-0.001, -0.026), (-0.006, -0.0415)], 0.0054, 4), 0.0044, (0, 0, 0), "steel", bev=0.0007)                        # grilletto curvo
K.box((-0.0005, 0, -0.0345), (0.0016, 0.0020, 0.0165), "black", rot=(0, 0.2, 0), bev=0.0004)                                                      # leva di sicurezza nel grilletto
K.slab([(-0.058, 0.0), (-0.008, 0.0), (0.004, 0.0035), (0.004, 0.0075), (-0.058, 0.0055)], 0.0030, (0.0, 0.0138, 0.0095), "steel", rad=0.001, bev=0.0004)  # leva fermo-carrello
K.cyl((-0.0135, 0.0125, -0.0215), 0.0037, 0.0065, "black", "Y", 14, bev=0.0005)                                                                   # sgancio caricatore
K.cyl((0.0285, 0.0, 0.0), 0.0034, 0.0295, "steel", "Y", 14, bev=0.0004)                                                                           # perno di smontaggio
K.cyl((-0.0625, 0.0, 0.0), 0.0025, 0.0290, "steel", "Y", 12, bev=0.0004)                                                                          # perno del grilletto
K.cyl((0.0285, 0.01485, 0.0), 0.0045, 0.0010, "steel", "Y", 16, bev=0.0002)
# ------------------------------------------------------------------ impugnatura sagomata
GRIP = [(-0.127, 0.0135), (-0.117, 0.0065), (-0.1135, -0.03), (-0.1105, -0.08), (-0.1075, -0.121), (-0.019, -0.121), (-0.0215, -0.098),
        (-0.0165, -0.083), (-0.0225, -0.066), (-0.0175, -0.050), (-0.0245, -0.034), (-0.012, -0.020), (-0.012, -0.006), (-0.1, -0.002)]
K.slab(GRIP, 0.0205, (0, 0, 0.0), "parker", rad=0.0035, bev=0.0012, seg=3, n=4)                                                                  # telaio posteriore
PAN = [(-0.1235, 0.0066), (-0.1155, 0.0), (-0.1125, -0.03), (-0.1095, -0.08), (-0.1075, -0.118), (-0.0225, -0.118), (-0.0235, -0.098),
       (-0.0185, -0.083), (-0.0245, -0.066), (-0.0195, -0.051), (-0.0268, -0.034), (-0.017, -0.021), (-0.017, -0.007), (-0.085, -0.004)]
for sy in (-1, 1):
    K.slab(PAN, 0.0050, (0, sy * 0.0128, 0.0), "grip", rad=0.0028, bev=0.0014, seg=3, n=4)                                                       # guancia zigrinata
    K.box((-0.056, sy * 0.0160, -0.0118), (0.030, 0.0030, 0.0075), "grip", rot=(0, -0.04, 0), bev=0.0013)                                         # appoggio del pollice
    for (x, z) in ((-0.0745, -0.052), (-0.0485, -0.1035), (-0.105, -0.1055)):
        K.screw((x, sy * 0.0156, z), (0, sy, 0), 0.0030, "steel", rot=x * 60, cross=(sy > 0))
for z in (-0.045, -0.065, -0.085):                                                                                                               # incavi per le dita sul davanti
    K.box((-0.0225, 0, z), (0.0036, 0.0222, 0.0030), "grip", bev=0.0012)
# fondello del caricatore con lip per il mignolo, passante per il cordino
K.slab([(-0.1135, -0.121), (-0.013, -0.121), (-0.011, -0.1265), (-0.011, -0.1335), (-0.1145, -0.1335)], 0.0225, (0, 0, 0), "black", rad=0.0018, bev=0.0014)
K.slab([(-0.0155, -0.131), (-0.0095, -0.131), (-0.0085, -0.1375), (-0.0165, -0.1375)], 0.0225, (0, 0, 0), "black", rad=0.0015, bev=0.0012)
K.lathe((-0.105, 0.0, -0.1345), [(0, 0), (0, 0.0032), (0.0025, 0.0032), (0.0025, 0)], "steel", "Z", 14)
K.torus((-0.1115, 0, -0.1175), 0.0030, 0.00085, "steel", "Y", 18, 6)
for sy in (-1, 1):
    K.box((-0.0625, sy * 0.0114, -0.1215), (0.050, 0.0008, 0.0016), "steel", bev=0.0002)                                                          # fessura caricatore/guancia
# cane/percussore: coda del carrello con indicatore di armamento
K.slab(strip([(-0.109, 0.016), (-0.119, 0.0235), (-0.118, 0.0290)], 0.0065, 3), 0.0075, (0, 0, 0), "steel", bev=0.0007)
K.box((-0.1085, 0, 0.0245), (0.0016, 0.0044, 0.0044), "steel", bev=0.0004)
go(K, "pistol_pc")
