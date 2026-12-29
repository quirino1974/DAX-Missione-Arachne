"""Doppietta realistica (dev X, voce 153) in TRE parti per l'animazione nel gioco:
  double2_body_pc    bascula con piastre e viti, calcio e pistola in legno con zigrinatura, ponticello, due grilletti, faccia della culatta, cerniera
  double2_bar_pc     gruppo canne che si apre: due canne brunite, bindella con perlina, fascette, asta in legno con chiusura, estrattori, perno di chiusura
  double2_cane_pc    un cane esterno (se ne usano due), pivot al centro del perno
Uso: blender -b --python double2.py -- q=alta|media|all [out=DIR]. Asse canne +X, Z su (stesso riferimento di double.py).
Nel gioco: le canne ruotano attorno alla cerniera HINGE (x 0.047, z -0.026) e i cani attorno al loro perno."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())
ZB = 0.012
YB = 0.0128
HX, HZ = 0.047, -0.026          # cerniera
CANE_PIV = (-0.045, 0.0228, 0.013)   # perno dei cani (y con segno)

def build_body():
    K = Kit("double2_body_pc", ["parker", "wood", "rubber", "steel", "brass", "black", "blued", "bore"])
    # bascula: corpo con fianchi smussati
    K.slab([(-0.09, 0.03), (0.04, 0.03), (0.06, 0.022), (0.06, -0.034), (-0.09, -0.036)], 0.036, (0, 0, 0), "parker", rad=0.006, bev=0.0022, seg=3)
    # fascia incisa lungo i fianchi (scanalatura), filetti in ottone
    for sy in (-1, 1):
        K.slab([(-0.08, 0.022), (0.03, 0.022), (0.048, 0.017), (0.048, -0.025), (-0.08, -0.027)], 0.0024, (0, sy * 0.018, 0.0), "steel", rad=0.005, bev=0.0006)
        K.slab([(-0.072, 0.0165), (0.024, 0.0165), (0.04, 0.0125), (0.04, -0.0205), (-0.072, -0.0225)], 0.0008, (0, sy * 0.0194, 0.0), "parker", rad=0.004, bev=0.0002)
        K.screw((-0.055, sy * 0.0186, -0.012), (0, sy, 0), 0.0036, "brass", rot=sy)
        K.screw((0.033, sy * 0.0186, -0.013), (0, sy, 0), 0.0036, "brass", rot=2 * sy, cross=True)
        K.screw((-0.055, sy * 0.0186, 0.018), (0, sy, 0), 0.0030, "brass", rot=sy * 1.3)
        # perno di fissaggio del cane (sede) con rondella
        K.cyl((CANE_PIV[0], sy * 0.0198, CANE_PIV[2]), 0.0052, 0.0012, "steel", "Y", 18, bev=0.0003)
        # rosetta incisa sul fianco: anello di ottone
        K.torus((-0.02, sy * 0.0192, -0.004), 0.0095, 0.0009, "brass", axis="Y", seg=28, rseg=6)
        for k in range(8):                      # fiorellini incisi attorno alla rosetta
            a = k * PI / 4
            K.cyl((-0.02 + 0.0135 * math.cos(a), sy * 0.0192, -0.004 + 0.0135 * math.sin(a)), 0.0012, 0.0008, "brass", "Y", 8, bev=0.0)
    # faccia della culatta (standing breech): piastra con due fori percussori
    K.slab([(0.058, 0.026), (0.0615, 0.026), (0.0615, -0.0255), (0.058, -0.0255)], 0.034, (0, 0, 0.0), "steel", plane="XZ", bev=0.0004)
    for sy in (-1, 1):
        K.cyl((0.0618, sy * YB, ZB), 0.0035, 0.0012, "bore", "X", 14, bev=0.0)
        K.cyl((0.0622, sy * YB, ZB), 0.0016, 0.001, "brass", "X", 10, bev=0.0)      # punta del percussore
    # scasso per il perno di chiusura (ganascia sulla coda delle canne)
    K.box((0.0615, 0, ZB - 0.0185), (0.003, 0.012, 0.007), "black", bev=0.0003)
    # cerniera
    K.cyl((HX, 0, HZ), 0.0056, 0.046, "steel", "Y", 18, bev=0.0006)
    for sy in (-1, 1):
        K.cyl((HX, sy * 0.0232, HZ), 0.0043, 0.0014, "brass", "Y", 14, bev=0.0002)
    # coda superiore, leva di apertura e sicura
    K.slab([(-0.09, 0.0), (-0.004, 0.0), (-0.004, 0.005), (-0.09, 0.007)], 0.011, (0.0, 0, 0.0315), "steel", bev=0.0008)
    K.slab(strip([(-0.07, 0.036), (-0.03, 0.041), (0.0, 0.0375)], 0.0075, 4), 0.0036, (0, 0, 0), "steel", bev=0.0006)
    K.cyl((-0.095, 0.0, 0.0265), 0.0042, 0.006, "steel", "Z", 12, bev=0.0004)
    K.box((-0.0955, 0, 0.0275), (0.004, 0.0024, 0.006), "black", bev=0.0003)
    # ponticello e due grilletti
    K.slab(strip([(-0.045, -0.034), (-0.04, -0.06), (-0.015, -0.076), (0.03, -0.07), (0.04, -0.034)], 0.0048, 5), 0.01, (0, 0, 0), "parker", bev=0.0008)
    for x in (-0.003, 0.021):
        K.slab(strip([(x, -0.036), (x - 0.007, -0.056), (x - 0.002, -0.064)], 0.005, 3), 0.0032, (0, 0, 0), "steel", bev=0.0005)
    # collo del calcio con zigrinatura a rombi (pistola)
    K.slab([(-0.09, 0.029), (-0.2, 0.026), (-0.32, 0.034), (-0.44, 0.045), (-0.445, -0.07), (-0.34, -0.05), (-0.2, -0.045), (-0.09, -0.034)], 0.036, (0, 0, 0), "wood", rad=0.004, bev=0.0085, seg=4)
    for sy in (-1, 1):
        for i in range(9):                                        # zigrinatura sul polso
            x = -0.115 - i * 0.0085
            K.box((x, sy * 0.0176, -0.011 + 0.0), (0.0013, 0.0016, 0.034), "black", rot=(0, 0.33, 0), bev=0.0002)
            K.box((x, sy * 0.0176, -0.011 + 0.0), (0.0013, 0.0016, 0.034), "black", rot=(0, -0.33, 0), bev=0.0002)
    # guancia leggera sul calcio, calciolo in gomma con piastre a vite, anello portacinghia
    K.slab([(-0.447, 0.047), (-0.457, 0.047), (-0.465, -0.074), (-0.443, -0.072)], 0.04, (0, 0, 0), "rubber", rad=0.002, bev=0.0025)
    for z in (0.036, -0.062):
        K.screw((-0.461, 0, z), (-1, 0, 0), 0.0037, "steel", rot=z * 20)
    K.torus((-0.3, 0, -0.058), 0.0075, 0.0012, "steel", axis="Y", seg=18, rseg=6)
    K.cyl((-0.3, 0, -0.051), 0.0026, 0.007, "steel", "Z", 10, bev=0.0002)
    # placca del bottone di chiusura dell'asta (sul calcio, davanti alla bascula, due viti)
    K.slab([(0.045, 0.0), (0.062, 0.0), (0.062, -0.0075), (0.045, -0.0075)], 0.012, (0, 0, -0.0345), "steel", bev=0.0005)
    return K

def build_bar():
    K = Kit("double2_bar_pc", ["blued", "parker", "wood", "steel", "brass", "bore", "black"])
    X0 = 0.0625                                       # inizio delle canne (dietro: attaccate alla faccia della culatta)
    for sy in (-1, 1):
        y = sy * YB
        K.cyl((0.7, y, ZB), 0.0125, 0.01, "blued", "X", 36, bev=0.0006)
        K.cyl((0.6965, y, ZB), 0.0095, 0.002, "bore", "X", 28, bev=0)
        # tratto di canna dalla culatta a 0.7 (singolo cilindro lungo)
        K.lathe((X0, y, ZB), [(0, 0), (0, 0.0128), (0.63, 0.0128), (0.638, 0.0124), (0.638, 0)], "blued", "X", 36)
        # rientranza alla culatta: camera aperta (anello estrattore + foro scuro)
        K.cyl((X0 + 0.0003, y, ZB), 0.0108, 0.0012, "bore", "X", 28, bev=0)
        K.lathe((X0 - 0.0006, y, ZB), [(0, 0.0128), (0.0012, 0.0128), (0.0012, 0.0106), (0, 0.0106)], "brass", "X", 32)       # bordo estrattore in ottone
    # bindella superiore tra le canne e perlina
    K.slab([(X0, 0.0), (0.69, 0.0), (0.69, 0.004), (X0, 0.006)], 0.011, (0, 0, ZB + 0.0178), "blued", bev=0.0007)
    for i in range(30):
        K.box((0.075 + i * 0.0205, 0, ZB + 0.0222), (0.0035, 0.0105, 0.0009), "black", bev=0.0002)
    K.lathe((0.68, 0, ZB + 0.0225), [(0, 0), (0, 0.0022), (0.007, 0.0017), (0.007, 0)], "brass", "Z", 14)
    K.cyl((0.675, 0, ZB + 0.0195), 0.0012, 0.006, "brass", "Z", 8, bev=0)
    # fascette (giunture) e ponte di sostegno
    for x in (0.2, 0.36, 0.55):
        K.box((x, 0, ZB), (0.012, YB * 2 + 0.0255 + 0.0004, 0.0255 + 0.0004), "parker", bev=0.0014)
    # ponte della culatta: blocco sotto le canne con il gancio (lug) che si impegna nella cerniera
    K.slab([(X0, 0.0125), (0.092, 0.0125), (0.092, -0.005), (X0, -0.005)], 0.0255, (0, 0, 0.0), "parker", bev=0.0014)
    K.slab([(0.034, 0.005), (0.0625, 0.005), (0.0625, -0.03), (0.034, -0.03)], 0.0225, (0, 0, 0), "steel", plane="XZ", bev=0.001) if False else None
    for sy in (-1, 1):                                # due gambe del gancio ai lati del perno (tagliate dal perno)
        K.slab([(0.036, 0.0), (0.0625, 0.0), (0.0625, -0.03), (0.036, -0.03)], 0.0042, (0, sy * 0.0105, 0.0), "parker", rad=0.0025, bev=0.0006)
    K.cyl((HX, 0, HZ), 0.0052, 0.0205, "steel", "Y", 14, bev=0.0004)       # bussola attorno al perno (si muove con le canne)
    # asta in legno con nervature, chiusura metallica
    K.slab([(0.0935, -0.0035), (0.34, -0.0035), (0.345, -0.0105), (0.345, -0.025), (0.33, -0.0315), (0.1, -0.0315), (0.0935, -0.026)], 0.0475, (0, 0, 0), "wood", rad=0.005, bev=0.011, seg=4)
    for i in range(7):                                    # nervature trasversali a rilievo
        K.box((0.15 + i * 0.012, 0, -0.0165), (0.0045, 0.0505, 0.026), "wood", bev=0.0014)
    K.box((0.346, 0, -0.0165), (0.007, 0.048, 0.027), "steel", bev=0.0012)         # ghiera anteriore dell'asta
    K.box((0.0935, 0, -0.0105), (0.007, 0.048, 0.04), "parker", bev=0.0012)         # testa posteriore dell'asta
    K.cyl((0.24, 0, -0.0332), 0.0045, 0.012, "steel", "Z", 12, bev=0.0004)        # perno di chiusura dell'asta
    # ganascia di chiusura (sotto le canne, davanti alla culatta) con dente
    K.slab([(0.0625, 0.004), (0.085, 0.004), (0.085, -0.016), (0.0625, -0.0185)], 0.012, (0, 0, ZB - 0.0185), "steel", bev=0.0006)
    K.box((0.0618, 0, ZB - 0.0155), (0.002, 0.008, 0.004), "black", bev=0.0002)
    return K

def build_cane():
    """Cane esterno: perno al centro (0,0,0), corpo verso l'alto +Z, sperone zigrinato verso -X, becco avanti (+X)."""
    K = Kit("double2_cane_pc", ["steel", "parker", "black", "brass"])
    th = 0.0065
    K.cyl((0, 0, 0), 0.0075, th, "steel", "Y", 22, bev=0.0006)                   # mozzo
    K.slab([(-0.004, 0.005), (0.0065, 0.004), (0.0125, 0.017), (0.0115, 0.031), (0.007, 0.041), (-0.0005, 0.0455), (-0.007, 0.038), (-0.0075, 0.025), (-0.0065, 0.012)], th, (0, 0, 0), "steel", rad=0.003, bev=0.0008)
    # becco (colpisce) in basso davanti
    K.slab([(0.0055, 0.0), (0.021, -0.0055), (0.0245, -0.0035), (0.0105, 0.01)], th * 0.9, (0, 0, 0), "steel", rad=0.0012, bev=0.0005)
    # sperone: ricurvo all'indietro, con zigrinatura
    K.slab([(-0.005, 0.039), (-0.014, 0.0455), (-0.026, 0.0475), (-0.0295, 0.0425), (-0.02, 0.039), (-0.011, 0.0325)], th * 0.95, (0, 0, 0), "steel", rad=0.002, bev=0.0006)
    for i in range(8):
        K.box((-0.0095 - i * 0.0026, 0, 0.0425 + 0.0028 - i * 0.0004), (0.001, th * 0.97 + 0.0008, 0.0030), "black", rot=(0, 0.35, 0), bev=0.0001)
    K.screw((0, 0.0034, 0), (0, 1, 0), 0.0034, "brass", rot=0.3)
    return K

def _export(K, size_hi=1024, size_med=512):
    kv = run_args(); q = kv.get("q", "alta")
    name = K.name
    outp = (lambda s: os.path.join(kv["out"], name + s + ".glb")) if kv.get("out") else (lambda s: default_out(name, s))
    if q in ("alta", "all"):
        bake_and_export(K, outp(""), size=int(kv.get("size", size_hi)), samples=int(kv.get("samples", 32)))
    if q in ("media", "all"):
        bake_and_export(K, outp("_med"), size=size_med, samples=16, decimate=float(kv.get("ratio", 0.5)))

reset()
which = run_args().get("part", "all")
if which in ("body", "all"):
    _export(build_body())
    if which == "all": reset()
if which in ("bar", "all"):
    _export(build_bar())
    if which == "all": reset()
if which in ("cane", "all"):
    _export(build_cane(), 256, 256)
