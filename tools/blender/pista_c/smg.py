"""SMG (submachine gun) generica a otturatore aperto - voce 182. Nome SMG/submachine gun: nessun marchio ne' nome commerciale.
blender -b --python smg.py -- part=body|mag|case q=alta|media|all [out=DIR]. Canna lungo +X, Z su, destra = -Y (stesso riferimento delle altre armi pista C).
body: castello stampato in lamiera con nervature laterali e cassetto di espulsione (lato destro), coperchio superiore con costola, otturatore con maniglia di armamento sul
dorso e feritoia, ghiera anteriore, canna con compensatore a feritoie, mire (tacca ribaltabile a due fori con puntini e mirino a pilastro fra due guance di protezione),
selettore e sicura sul lato sinistro, impugnatura-serbatoio con guance zigrinate e viti, ponticello e grilletto, calcio a filo ripiegato SOTTO il castello (due aste, cerniera
posteriore, piastra di calcio), usura e brunitura (texture PBR cotte qui, nessun asset di terzi).
mag: caricatore a stecca a due file (costole, labbra di alimentazione con cartuccia in vista, fondello con anello), stesso riferimento del corpo.
case: valigetta rigida aperta con due sagome in gommapiuma per le due armi (cassa della sala giochi)."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_burn(c):
    """Brunitura con usura ai bordi, graffi e macchie d'olio."""
    r = _mat_out(c, (0.018, 0.021, 0.03), (0.52, 0.52, 0.54), 0.36, (0.88, 1.0), 0.0, 1, 0.3, 0.05, dirt=(0.004, 0.004, 0.005), dirt_a=0.5, scr=0.45)
    oil = c.rng(c.noise(3.2, 4, 0.55, 0.6), 0.42, 0.62, 0.0, 1.0)
    r["rough"] = c.mulv(r["rough"], c.rng(oil, 0.0, 1.0, 1.0, 0.5))
    r["color"] = c.mixc(c.mulv(oil, 0.7), r["color"], (0.006, 0.007, 0.01))
    return r
def mat_stamp(c):
    """Lamiera stampata fosfatata grigio-verde scuro: piu' opaca della brunitura, con ruggine leggera ai bordi e graffi."""
    r = _mat_out(c, (0.038, 0.042, 0.040), (0.46, 0.45, 0.43), 0.62, (0.55, 1.0), 0.0, 1, 0.55, 0.12, dirt=(0.02, 0.014, 0.008), dirt_a=0.55, scr=0.5)
    rust = c.rng(c.mulv(c.noise(9, 5, 0.6, 0.5), c.edge), 0.05, 0.5, 0.0, 1.0)
    r["color"] = c.mixc(c.mulv(rust, 0.35), r["color"], (0.16, 0.07, 0.03))
    return r
def mat_grip(c):
    """Polimero nero opaco: zigrinatura a rombi + puntinatura fine, usura sui bordi."""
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
def mat_foam(c):
    r = _mat_out(c, (0.03, 0.03, 0.033), (0.08, 0.08, 0.085), 0.95, 0.0, 0.0, 1, 1.0, 0.7, dirt_a=0.3)
    v = c.voro(260)
    r["height"] = c.addv(r["height"], c.rng(v, 0.0, 0.7, 0.0, 0.8), clamp=False)
    return r
MATLIB.update({"burn": mat_burn, "stamp": mat_stamp, "grip": mat_grip, "dot": mat_dot, "foam": mat_foam})

kv0 = run_args(); part = kv0.get("part", "body")
reset()

# riferimenti comuni (m)
RX0, RX1 = -0.140, 0.118      # castello: da dietro a davanti
RZ0, RZ1 = -0.032, 0.026      # fondo e dorso del castello
HW = 0.0205                   # mezza larghezza del castello
GX0, GX1 = -0.014, 0.050      # impugnatura: dorso e fronte (in alto)
GZB = -0.150                  # fondo dell'impugnatura

def build_body():
    K = Kit("smg_pc", ["burn", "stamp", "black", "steel", "brass", "bore", "grip", "dot"])
    # ---------------------------------------------------------------- castello stampato
    K.slab([(RX0, RZ0), (RX1, RZ0), (RX1, RZ1), (RX0, RZ1)], 2 * HW, (0, 0, 0), "stamp", rad=0.0042, bev=0.0016, seg=3)
    K.slab([(RX0 + 0.008, RZ1 - 0.002), (RX1 - 0.006, RZ1 - 0.002), (RX1 - 0.006, 0.0305), (RX0 + 0.008, 0.0305)], 0.0336, (0, 0, 0), "stamp", rad=0.0025, bev=0.0012)      # coperchio superiore
    K.box((-0.012, 0, 0.0325), (0.205, 0.0095, 0.0026), "stamp", bev=0.0010)                                                      # costola stampata sul coperchio
    K.box((0.0, 0, 0.0316), (0.176, 0.0034, 0.0012), "black", bev=0.0002)                                                           # feritoia dell'otturatore (guida della maniglia)
    for sy in (-1, 1):
        for zz in (-0.010, 0.002, 0.014):                                                                                           # nervature stampate dei fianchi
            K.box((-0.004, sy * (HW + 0.0003), zz), (0.215, 0.0012, 0.0042), "stamp", bev=0.0006)
        K.box((-0.004, sy * (HW + 0.0010), -0.0165), (0.226, 0.0010, 0.0014), "black", bev=0.0002)                                  # piega del fondo
        for xx in (-0.118, -0.082, 0.088):
            K.rivet((xx, sy * (HW + 0.0015), 0.017), (0, sy, 0), 0.0031, "steel")                                                   # ribattini del coperchio
        for xx in (-0.124, 0.100):
            K.rivet((xx, sy * (HW + 0.0015), -0.024), (0, sy, 0), 0.0027, "steel")
    # cassetto di espulsione sul lato destro (-Y): finestra con otturatore, bossolo in camera, estrattore
    K.box((0.050, -(HW - 0.0004), 0.0105), (0.054, 0.0030, 0.0150), "black", bev=0.0007)
    K.box((0.046, -(HW - 0.0026), 0.0105), (0.038, 0.0022, 0.0085), "steel", bev=0.0008)                                            # bolt visto dalla finestra
    K.cyl((0.063, -(HW - 0.0030), 0.0105), 0.0033, 0.020, "brass", "X", 14, bev=0.0004)                                             # bossolo in camera
    K.slab([(0.074, 0.003), (0.092, 0.003), (0.098, 0.0065), (0.098, 0.0145), (0.074, 0.0145)], 0.0016, (0, -(HW + 0.0018), 0.0), "stamp", bev=0.0006, rad=0.001, n=3)  # deflettore di espulsione
    # ---------------------------------------------------------------- parte posteriore: cappuccio, cerniera del calcio, tacca di mira ribaltabile
    K.cyl((RX0 - 0.0065, 0, 0.0), 0.0130, 0.013, "stamp", "X", 28, bev=0.0016)                                                      # tappo posteriore
    K.cyl((RX0 - 0.0140, 0, 0.0), 0.0058, 0.0040, "steel", "X", 18, bev=0.0008)                                                     # bottone di smontaggio
    K.slab([(RX0 - 0.012, RZ0 - 0.0005), (RX0 + 0.012, RZ0 - 0.0005), (RX0 + 0.012, RZ0 + 0.0150), (RX0 - 0.012, RZ0 + 0.0150)], 0.0410, (0, 0, 0), "stamp", rad=0.0030, bev=0.0010)   # blocco cerniera
    for sy in (-1, 1):
        K.cyl((RX0 + 0.004, sy * 0.0243, RZ0 - 0.0090), 0.0046, 0.0085, "steel", "Y", 16, bev=0.0006)                                # perno cerniera calcio
    # tacca ribaltabile (due fori: vicino/lontano) con puntini
    K.box((-0.108, 0, 0.0330), (0.030, 0.0340, 0.0030), "burn", bev=0.0006)                                                         # base
    for sy in (-1, 1):
        K.box((-0.108, sy * 0.0150, 0.0420), (0.020, 0.0034, 0.0170), "black", bev=0.0007)                                          # guance
    K.box((-0.1105, 0, 0.0490), (0.006, 0.0260, 0.0036), "burn", bev=0.0005)                                                        # lama ribaltabile
    K.box((-0.1105, 0, 0.0400), (0.0060, 0.0200, 0.0030), "burn", bev=0.0004)
    for sy in (-1, 1):
        K.cyl((-0.1135, sy * 0.0000 + sy * 0.0, 0.0423), 0.0023, 0.0010, "dot", "X", 12, bev=0.0)
    # maniglia di armamento sul dorso (zigrinata, con feritoia) e fermo
    K.cyl((-0.040, 0, 0.0367), 0.0099, 0.0150, "steel", "Z", 24, bev=0.0010)
    K.knurl((-0.040, 0, 0.0400), 0.0105, 0.0100, "steel", "Z", ridges=18, depth=0.0008)
    K.box((-0.040, 0, 0.0456), (0.0030, 0.0220, 0.0030), "steel", bev=0.0003)                                                       # tacca per la presa
    # ---------------------------------------------------------------- parte anteriore: ghiera, canna, compensatore, mirino
    K.lathe((RX1, 0, 0.0), [(0, 0), (0, 0.0160), (0.014, 0.0165), (0.021, 0.0150), (0.024, 0.0125), (0.040, 0.0112), (0.040, 0.0)], "stamp", "X", 32)      # ghiera anteriore con spallamento
    K.knurl((RX1 + 0.0085, 0, 0.0), 0.0168, 0.010, "steel", "X", ridges=26, depth=0.0008)
    K.lathe((RX1 + 0.035, 0, 0.0), [(0, 0), (0, 0.0078), (0.045, 0.0078), (0.045, 0.0)], "steel", "X", 20)                           # canna
    K.lathe((RX1 + 0.062, 0, 0.0), [(0, 0), (0, 0.0098), (0.006, 0.0125), (0.040, 0.0125), (0.044, 0.0108), (0.044, 0.0)], "burn", "X", 28)  # compensatore
    K.lathe((RX1 + 0.1055, 0, 0.0), [(0.0, 0), (0.0, 0.0072), (-0.006, 0.0066), (-0.006, 0.0)], "bore", "X", 20)                    # anima (scura)
    for k in range(3):                                                                                                               # feritoie del compensatore (in alto)
        K.box((RX1 + 0.074 + k * 0.0100, 0, 0.0117), (0.0040, 0.0100, 0.0050), "black", bev=0.0003)
    # guance di protezione e mirino a pilastro
    for sy in (-1, 1):
        K.slab([(RX1 - 0.020, 0.0235), (RX1 + 0.0105, 0.0235), (RX1 + 0.0105, 0.0540), (RX1 - 0.0020, 0.0540), (RX1 - 0.0200, 0.0300)], 0.0030, (0, sy * 0.0085, 0.0), "burn", rad=0.0008, bev=0.0006, n=3)
    K.box((RX1 - 0.005, 0, 0.0420), (0.0034, 0.0030, 0.0360), "black", bev=0.0003)                                                  # pilastro del mirino
    K.cyl((RX1 - 0.0080, 0, 0.0555), 0.0017, 0.0012, "dot", "X", 12, bev=0.0)
    K.box((RX1 - 0.005, 0, 0.0245), (0.012, 0.0200, 0.0030), "burn", bev=0.0004)                                                     # base del mirino
    # ---------------------------------------------------------------- lato sinistro (+Y): selettore a tre posizioni con scritta in rilievo (puntini) e fermo
    K.cyl((-0.056, HW + 0.0030, -0.0160), 0.0090, 0.0060, "burn", "Y", 22, bev=0.0008)
    K.box((-0.054, HW + 0.0075, -0.0160), (0.020, 0.0030, 0.0042), "black", rot=(0, -0.45, 0), bev=0.0004)                           # leva
    for ang in (-0.9, 0.0, 0.9):
        K.cyl((-0.056 + 0.012 * math.cos(ang + 1.1), HW + 0.0014, -0.0160 + 0.012 * math.sin(ang + 1.1)), 0.0012, 0.0010, "dot", "Y", 8, bev=0.0)
    K.box((-0.020, HW + 0.0020, -0.0245), (0.012, 0.0020, 0.0050), "steel", bev=0.0004)                                              # fermo-otturatore
    # ---------------------------------------------------------------- impugnatura-serbatoio
    GR = [(GX0, RZ0 + 0.003), (GX1, RZ0 + 0.003), (GX1 + 0.0035, -0.080), (GX1 + 0.0060, GZB), (GX0 + 0.0010, GZB), (GX0 - 0.0010, -0.080)]
    K.slab(GR, 0.0300, (0, 0, 0), "stamp", rad=0.0030, bev=0.0012, seg=3, n=3)                                                      # corpo con alloggiamento del caricatore
    PAN = [(GX0 + 0.001, -0.036), (GX1 - 0.003, -0.036), (GX1 + 0.0005, -0.080), (GX1 + 0.0028, GZB + 0.006), (GX0 + 0.0040, GZB + 0.006), (GX0 + 0.0005, -0.080)]
    for sy in (-1, 1):
        K.slab(PAN, 0.0046, (0, sy * 0.0168, 0.0), "grip", rad=0.0026, bev=0.0013, seg=3, n=3)                                      # guance zigrinate
        for (x, z) in ((GX0 + 0.012, -0.050), (GX1 - 0.010, -0.050), (GX0 + 0.012, -0.132), (GX1 - 0.006, -0.132)):
            K.screw((x, sy * 0.0192, z), (0, sy, 0), 0.0028, "steel", rot=x * 90, cross=(sy > 0))
    K.box((GX0 + 0.0140, 0, GZB + 0.0005), (0.0460, 0.0340, 0.0030), "steel", bev=0.0009)                                            # bocca del caricatore (collare)
    K.slab([(GX0 - 0.0040, -0.0165), (GX0 + 0.0040, -0.0165), (GX0 + 0.0090, -0.0325), (GX0 - 0.0110, -0.0325)], 0.0300, (0, 0, 0), "stamp", rad=0.001, bev=0.0008, n=3)   # raccordo posteriore
    # sicura d'impugnatura (cursore) sul dorso, con molla visibile
    K.slab([(GX0 - 0.0090, -0.040), (GX0 - 0.0010, -0.040), (GX0 + 0.0015, -0.072), (GX0 - 0.0070, -0.070)], 0.0170, (0, 0, 0), "burn", rad=0.0008, bev=0.0008, n=3)
    # pulsante di sgancio del caricatore (lato sinistro, in fondo al ponticello)
    K.cyl((GX1 - 0.002, HW - 0.0045, -0.0430), 0.0040, 0.0050, "black", "Y", 14, bev=0.0005)
    # ---------------------------------------------------------------- ponticello e grilletto
    K.slab(strip([(GX1 + 0.002, -0.0270), (GX1 + 0.012, -0.0680), (0.0880, -0.0700), (0.0980, -0.0560), (0.0980, RZ0 + 0.001)], 0.0042, 5), 0.0230, (0, 0, 0), "burn", bev=0.0009)
    K.slab(strip([(0.0640, RZ0 - 0.001), (0.0610, -0.0480), (0.0585, -0.0550)], 0.0056, 4), 0.0040, (0, 0, 0), "steel", bev=0.0007)   # grilletto
    K.cyl((0.067, 0, RZ0 - 0.004), 0.0030, 0.0200, "steel", "Y", 12, bev=0.0004)                                                      # perno del grilletto
    # ---------------------------------------------------------------- calcio a filo ripiegato SOTTO il castello (due aste + piastra + cerniera)
    zs = RZ0 - 0.0085
    for sy in (-1, 1):
        K.rod((RX0 + 0.004, sy * 0.0232, zs - 0.0005), (0.098, sy * 0.0232, zs), 0.0034, "steel", 10, 0.0034, 0.0003)               # asta ripiegata
        K.rod((RX0 + 0.004, sy * 0.0232, zs), (RX0 + 0.004, sy * 0.0232, RZ0 + 0.0080), 0.0034, "steel", 10, 0.0034, 0.0003)          # attacco alla cerniera
    K.rod((0.098, -0.0232, zs), (0.098, 0.0232, zs), 0.0036, "steel", 10, 0.0036, 0.0003)                                              # traversa anteriore
    K.slab([(0.0925, -0.0215), (0.1035, -0.0230), (0.1035, 0.0230), (0.0925, 0.0215)], 0.0090, (0.0, 0, zs - 0.0020), "black", plane="XY", bev=0.0010, rad=0.0020, n=3)   # piastra del calcio
    K.rod((-0.040, -0.0232, zs), (-0.040, 0.0232, zs), 0.0030, "steel", 8, 0.0030, 0.0003)                                            # traversa intermedia
    K.rod((-0.1085, -0.0232, zs - 0.0050), (-0.1085, 0.0232, zs - 0.0050), 0.0026, "steel", 8, 0.0026, 0.0003)                        # fermo di chiusura
    # ---------------------------------------------------------------- targhetta e dettagli minuti
    K.box((0.020, -(HW + 0.0012), -0.0235), (0.040, 0.0010, 0.0080), "steel", bev=0.0003)                                              # targhetta con numero di serie (liscia: nessuna scritta di marchio)
    for k in range(6):
        K.box((0.004 + k * 0.0056, -(HW + 0.0020), -0.0235), (0.0022, 0.0006, 0.0050), "black", bev=0.0001)
    return K

def build_mag():
    K = Kit("smg_mag_pc", ["parker", "black", "steel", "brass"])
    x0, x1 = GX0 + 0.0035, GX1 - 0.0035           # sezione nell'impugnatura (stecca a due file)
    zt, zb = RZ0 + 0.0040, GZB - 0.080            # dal fondo del castello al fondello
    K.slab([(x0, zt), (x1, zt), (x1 + 0.0004, zb), (x0 + 0.0004, zb)], 0.0230, (0, 0, 0), "parker", rad=0.0016, bev=0.0010, n=3)
    for sy in (-1, 1):
        for k in range(9):                                                                                                         # costole stampate di rinforzo
            zz = GZB + 0.012 - k * 0.0084
            if zz > zb + 0.010:
                K.box(((x0 + x1) / 2, sy * 0.0118, zz), (x1 - x0 - 0.004, 0.0016, 0.0030), "parker", bev=0.0004)
    # labbra e cartuccia in vista
    K.box(((x0 + x1) / 2, 0, zt + 0.0014), (x1 - x0 + 0.0010, 0.0250, 0.0050), "steel", bev=0.0006)
    K.cyl(((x0 + x1) / 2 - 0.004, 0.0, zt + 0.0105), 0.0044, 0.0140, "brass", "X", 14, bev=0.0004)
    K.cyl(((x0 + x1) / 2 + 0.002, 0.0, zt + 0.0105), 0.0044, 0.0100, "brass", "X", 14, bev=0.0004)
    # fondello con anello e finestrelle contacolpi
    K.slab([(x0 - 0.0040, zb + 0.0090), (x1 + 0.0040, zb + 0.0090), (x1 + 0.0050, zb - 0.0020), (x0 - 0.0050, zb - 0.0020)], 0.0300, (0, 0, 0), "black", rad=0.0014, bev=0.0012, n=3)
    K.torus(((x0 + x1) / 2, 0, zb - 0.0010), 0.0036, 0.00085, "steel", "Y", 18, 6)
    for k in range(5):                                                                                                             # finestrelle di conteggio (lato sinistro)
        K.box(((x0 + x1) / 2, 0.0117, zb + 0.020 + k * 0.014), (0.0070, 0.0006, 0.0050), "black", bev=0.0001)
    return K

def build_case():
    K = Kit("smg_case_pc", ["stamp", "foam", "steel", "black", "brass", "olive"])
    L_, W_, H_ = 0.66, 0.42, 0.075                  # valigetta aperta, vista dall'alto: lunghezza X, larghezza Y
    # guscio inferiore olivastro con costole e angolari
    K.slab([(-L_ / 2, 0), (L_ / 2, 0), (L_ / 2, H_), (-L_ / 2, H_)], W_, (0, 0, 0.0), "olive", plane="XZ", rad=0.012, bev=0.0035, seg=3)
    # incavo con gommapiuma
    K.box((0, 0, H_ - 0.004), (L_ - 0.034, W_ - 0.034, 0.016), "foam", bev=0.0016)
    # sagome scure sotto le due armi (distese di fianco) e scomparto dei caricatori di scorta
    for sy in (-1, 1):
        K.box((0.04, sy * 0.0975, H_ + 0.0035), (0.430, 0.172, 0.0050), "black", bev=0.0015)
    K.box((-0.265, 0.0, H_ + 0.0035), (0.070, 0.340, 0.0050), "black", bev=0.0015)
    for k in range(3):
        K.box((-0.285 + k * 0.026, 0.0, H_ + 0.0075), (0.016, 0.300, 0.0035), "foam", bev=0.0008)
    # bordo, cerniera e fermi
    K.box((0, W_ / 2 - 0.004, H_ + 0.001), (L_ - 0.010, 0.012, 0.004), "steel", bev=0.0008)
    for sx in (-0.18, 0.18):
        K.box((sx, -W_ / 2 - 0.004, H_ - 0.026), (0.050, 0.010, 0.030), "steel", bev=0.0012)                                    # fermi frontali
        K.box((sx, -W_ / 2 - 0.008, H_ - 0.020), (0.032, 0.004, 0.012), "black", bev=0.0006)
    for sx in (-0.2, 0.2):
        K.cyl((sx, W_ / 2 + 0.003, H_ - 0.004), 0.007, 0.060, "steel", "X", 14, bev=0.0006)                                      # cerniera
    # coperchio aperto indietro (+Y), ruotato di circa 105 gradi
    K.slab([(-L_ / 2, 0), (L_ / 2, 0), (L_ / 2, 0.050), (-L_ / 2, 0.050)], W_, (0, W_ / 2 + 0.040, H_ - 0.002), "olive", plane="XZ", rad=0.012, bev=0.0030, seg=3, rot=(-1.83, 0, 0))
    K.box((0, W_ / 2 + 0.081, H_ + 0.028), (L_ - 0.040, 0.014, 0.008), "foam", rot=(-1.83, 0, 0), bev=0.0010)
    for sx in (-0.2, 0.2):
        K.box((sx, W_ / 2 + 0.043, H_ + 0.012), (0.030, 0.034, 0.030), "steel", rot=(-1.83, 0, 0), bev=0.0010)                 # staffe del coperchio
    # maniglia
    for sx in (-0.045, 0.045):
        K.box((sx, -W_ / 2 - 0.006, H_ * 0.45), (0.012, 0.010, 0.040), "steel", bev=0.0008)
    K.rod((-0.045, -W_ / 2 - 0.016, H_ * 0.45), (0.045, -W_ / 2 - 0.016, H_ * 0.45), 0.0065, "black", 10, 0.0065, 0.0)
    # targhetta metallica con un fregio a puntini (nessuna scritta di marchio)
    K.box((0.0, W_ / 2 + 0.082, H_ + 0.045), (0.120, 0.003, 0.034), "steel", rot=(-1.83, 0, 0), bev=0.0006)
    return K

if part == "body":
    go(build_body(), "smg_pc")
elif part == "mag":
    go(build_mag(), "smg_mag_pc")
else:
    go(build_case(), "smg_case_pc")
