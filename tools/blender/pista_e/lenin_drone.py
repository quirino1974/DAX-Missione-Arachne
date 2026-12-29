"""LENIN DRONE SERIES 01042 (1992), droide sperimentale sovietico della sala controllo: cingoli gommati come il modello precedente, scafo d'acciaio a pannelli rivettati,
testa girevole con ottica a tubo (pitch separato), due manipolatori, schermo a LED rossi sul petto (barre che pulsano quando "parla"), lampade, antenna, stencil cirillici,
stella rossa, ruggine e polvere di 34 anni. Parti separate con origine sul perno, cosi' il codice le muove: lenin_body (origine a terra, al centro), lenin_head (perno a (0,0.70,0.04)),
lenin_optic (perno a (0,0,0) = centro dell'ottica, da posizionare in testa a (0,0.07,0.16)), lenin_arm_l / lenin_arm_r (perno spalla (+-0.35,0.60,0.18)). Fronte = +Z (Godot).
blender -b --python lenin_drone.py -- <parte>"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import elev_lib
from elev_lib import *
elev_lib.FONT = os.path.join(os.environ.get("DAX_ROOT", os.getcwd()), "assets/fonts/LiberationSans-Bold.ttf")
which = sys.argv[sys.argv.index("--") + 1]
# Colori BIANCO e ARANCIONE, invecchiati (usura e ruggine restano). Valgono solo per questo script.
elev_lib.KIND["paint"] = ((0.52, 0.50, 0.44), (0.20, 0.10, 0.045), 0.62, 0.05)
elev_lib.KIND["orange"] = ((0.62, 0.15, 0.008), (0.17, 0.05, 0.015), 0.55, 0.05)
reset()
V = Vector
RY = lambda a: Matrix.Rotation(a, 3, "Y")

def star(m, c, R, r, key="red_nb", rot=None):
    b = m._b(key)
    pts = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        rr = R if i % 2 == 0 else r
        pts.append((math.cos(a) * rr, math.sin(a) * rr))
    mat = Matrix.Translation(c)
    if rot is not None:
        mat = mat @ rot.to_4x4()
    mat = C @ m.M @ mat
    vs = [b.verts.new(mat @ V((x, y, 0.0))) for x, y in pts]
    f = b.faces.new(vs)
    r_ = bmesh.ops.extrude_face_region(b, geom=[f])
    vv = [e for e in r_["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(b, verts=vv, vec=(mat.to_3x3() @ V((0, 0, 0.004))))

def tracks(m):
    for sx in (-1, 1):
        x = sx * 0.40
        m.box((x, 0.17, 0), (0.17, 0.30, 1.0), "rubber")                                  # nastro
        m.box((x, 0.31, 0), (0.15, 0.022, 0.96), "black")
        for k in range(16):                                                              # tasselli sul nastro
            m.box((x, 0.015, -0.49 + k * 0.0653), (0.175, 0.03, 0.03), "steel_nb")
            m.box((x, 0.33, -0.47 + k * 0.0627), (0.175, 0.02, 0.026), "steel_nb")
        for k in range(5):                                                               # ruote portanti
            z = -0.33 + k * 0.165
            m.cyl((x + sx * 0.06, 0.15, z), 0.105, 0.05, "steel", axis="X", verts=18)
            m.cyl((x + sx * 0.09, 0.15, z), 0.04, 0.02, "iron", axis="X", verts=10)
            for q in range(5):
                a = q * math.tau / 5
                m.bolt((x + sx * 0.1, 0.15 + math.cos(a) * 0.065, z + math.sin(a) * 0.065), "+X" if sx > 0 else "-X", r=0.008)
        for z in (-0.49, 0.49):                                                          # pignone e ruota folle
            m.cyl((x + sx * 0.06, 0.2, z), 0.135 if z > 0 else 0.11, 0.05, "iron", axis="X", verts=20)
            m.cyl((x + sx * 0.09, 0.2, z), 0.05, 0.02, "steel", axis="X", verts=10)
        for k in range(14):
            a = k * math.tau / 14
            m.box((x, 0.2 + math.sin(a) * 0.14, 0.49 + math.cos(a) * 0.14), (0.14, 0.02, 0.02), "iron", rot=Matrix.Rotation(a, 3, "X"))
        m.beam((x + sx * 0.08, 0.31, -0.2), (x + sx * 0.08, 0.31, 0.2), 0.02, 0.02, "steel_nb")
        # parafango sopra il cingolo, ammaccato
        m.box((x, 0.37, 0.0), (0.22, 0.025, 1.04), "orange")
        m.box((x + sx * 0.105, 0.33, 0.0), (0.012, 0.07, 1.04), "orange")
        m.box((x, 0.35, 0.53), (0.22, 0.02, 0.06), "orange", rot=Matrix.Rotation(-0.5, 3, "X"))
        m.rivet_row((x - 0.09, 0.386, -0.5), (x - 0.09, 0.386, 0.5), 0.11, "+Y", r=0.008)
        m.rivet_row((x + 0.09, 0.386, -0.5), (x + 0.09, 0.386, 0.5), 0.11, "+Y", r=0.008)
        m.box((x, 0.14, -0.57), (0.16, 0.12, 0.012), "rubber")                           # paraspruzzi

def body(m):
    tracks(m)
    # scafo: fondo, fiancate, ponte
    m.box((0, 0.30, 0), (0.62, 0.20, 1.0), "paint")
    m.box((0, 0.50, 0.0), (0.56, 0.25, 0.92), "paint")
    m.box((0, 0.635, -0.02), (0.58, 0.03, 0.94), "steel")
    m.box((0, 0.60, 0.50), (0.56, 0.12, 0.03), "paint", rot=Matrix.Rotation(0.5, 3, "X"))   # glacis anteriore inclinato
    m.box((0, 0.48, 0.545), (0.56, 0.30, 0.03), "paint", rot=Matrix.Rotation(-0.25, 3, "X"))
    m.box((0, 0.30, 0.52), (0.62, 0.20, 0.02), "steel")                                      # paraurti
    # rivetti lungo i bordi dei pannelli
    for sx in (-1, 1):
        m.rivet_row((sx * 0.282, 0.40, -0.42), (sx * 0.282, 0.40, 0.42), 0.075, "+X" if sx > 0 else "-X", r=0.009)
        m.rivet_row((sx * 0.282, 0.60, -0.42), (sx * 0.282, 0.60, 0.42), 0.075, "+X" if sx > 0 else "-X", r=0.009)
        m.rivet_row((sx * 0.282, 0.40, -0.42), (sx * 0.282, 0.60, -0.42), 0.075, "+X" if sx > 0 else "-X", r=0.009)
        m.rivet_row((sx * 0.282, 0.40, 0.42), (sx * 0.282, 0.60, 0.42), 0.075, "+X" if sx > 0 else "-X", r=0.009)
        m.box((sx * 0.285, 0.5, 0.0), (0.012, 0.01, 0.84), "steel")                          # nervatura
        m.box((sx * 0.285, 0.5, 0.0), (0.012, 0.22, 0.012), "steel")
        m.box((sx * 0.284, 0.425, 0.0), (0.012, 0.055, 0.92), "orange")                      # fascia arancione sotto lo stencil
        # sportello di servizio con maniglia
        m.box((sx * 0.287, 0.5, -0.20), (0.01, 0.16, 0.24), "rust")
        m.cyl((sx * 0.295, 0.5, -0.12), 0.012, 0.04, "steel_nb", axis="Y", verts=8)
        m.rivet_row((sx * 0.294, 0.42, -0.31), (sx * 0.294, 0.58, -0.31), 0.04, "+X" if sx > 0 else "-X", r=0.006)
        # stencil: LENIN DRONE / ЛЕНИН ДРОН, numero di serie
        rot = RY(math.pi / 2) if sx > 0 else RY(-math.pi / 2)
        m.text("ЛЕНИН ДРОН", 0.062, (sx * 0.291, 0.55, 0.14), "ink_nb", rot=rot)
        m.text("LENIN DRONE", 0.04, (sx * 0.291, 0.485, 0.14), "ink_nb", rot=rot)
        m.text("01042", 0.05, (sx * 0.291, 0.585, -0.2), "red_nb", rot=rot)
        star(m, (sx * 0.2905, 0.45, 0.36), 0.05, 0.02, "red_nb", rot=rot)
    # targhetta sul cofano posteriore con DUE scritte: nome di fabbrica russo ROVENGA 0023050, attivazione 28.10.1990,
    # e soprannome della base LENIN DRONE 01042 (il robot e' uno solo; la base fu chiusa nel 1992)
    m.box((0, 0.50, -0.466), (0.20, 0.09, 0.006), "plate")
    m.text("ROVENGA 0023050", 0.016, (0, 0.525, -0.471), "ink_nb", rot=RY(math.pi))
    m.text("ACTIVATED 28.10.1990", 0.014, (0, 0.495, -0.471), "ink_nb", rot=RY(math.pi))
    m.text("BASE: LENIN DRONE 01042", 0.014, (0, 0.465, -0.471), "ink_nb", rot=RY(math.pi))
    for a in (-1, 1):
        m.rivet((a * 0.095, 0.5, -0.47), "-Z", r=0.007)
    # griglia di raffreddamento sul retro (lamelle) e batteria
    for k in range(8):
        m.box((0, 0.36 + k * 0.025, -0.50), (0.3, 0.012, 0.015), "black", rot=Matrix.Rotation(0.4, 3, "X"))
    m.box((0, 0.36, -0.495), (0.34, 0.2, 0.01), "steel")
    # ponte: piastra con boccaporto, antenna a frusta, prese, fari anteriori
    m.cyl((0, 0.65, 0.0), 0.15, 0.03, "iron", axis="Y", verts=24)                           # anello torretta
    m.cyl((0, 0.655, 0.0), 0.12, 0.02, "steel", axis="Y", verts=24)
    m.box((-0.17, 0.655, -0.3), (0.2, 0.025, 0.22), "steel")
    m.box((-0.17, 0.675, -0.3), (0.17, 0.015, 0.19), "paint")
    m.cyl((-0.17, 0.69, -0.3), 0.02, 0.025, "brass_nb", axis="Y", verts=8)                 # maniglia
    m.box((0.18, 0.65, -0.32), (0.16, 0.025, 0.18), "rust")
    m.cyl((0.24, 0.8, -0.4), 0.007, 0.34, "steel_nb", axis="Y", verts=5)                     # antenna
    m.cyl((0.24, 0.66, -0.4), 0.03, 0.04, "black", axis="Y", verts=10)
    m.cyl((-0.24, 0.66, -0.4), 0.025, 0.05, "iron", axis="Y", verts=10)
    for dx in (-0.1, 0.1):                                                                   # fari anteriori in gabbia
        m.cyl((dx, 0.47, 0.555), 0.045, 0.04, "iron", axis="Z", verts=14)
        m.cyl((dx, 0.47, 0.58), 0.035, 0.02, "steel", axis="Z", verts=12)
        for q in range(4):
            m.box((dx, 0.47, 0.595), (0.075, 0.006, 0.006), "wire_nb", rot=Matrix.Rotation(q * math.pi / 4, 3, "Z"))
    def fari(bm, mat):
        for dx in (-0.1, 0.1):
            bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.03, matrix=mat @ Matrix.Translation((dx, 0.47, 0.585)) @ Matrix.Diagonal((1, 1, 0.5, 1)))
    m.mesh_emit("Fari", (1.0, 0.82, 0.5), 4.0, fari)
    # schermo a LED rossi sul petto: cornice + sei barre indipendenti (animate dal codice)
    m.box((0, 0.51, 0.575), (0.30, 0.15, 0.025), "black")
    m.box((0, 0.51, 0.563), (0.34, 0.19, 0.02), "iron")
    m.rivet((-0.16, 0.6, 0.575), "+Z", r=0.008); m.rivet((0.16, 0.6, 0.575), "+Z", r=0.008)
    m.rivet((-0.16, 0.42, 0.575), "+Z", r=0.008); m.rivet((0.16, 0.42, 0.575), "+Z", r=0.008)
    for i in range(6):
        def bar(bm, mat, i=i):
            h = 0.05 + 0.02 * (i % 3)
            bmesh.ops.create_cube(bm, size=1.0, matrix=mat @ Matrix.Translation((-0.105 + i * 0.042, 0.51, 0.592)) @ Matrix.Diagonal((0.026, h, 0.006, 1)))
        m.mesh_emit("Voce%d" % i, (1.0, 0.06, 0.03), 3.0, bar)
    m.text("СССР 1992", 0.022, (0, 0.425, 0.576), "plate_nb")
    star(m, (0.0, 0.62, 0.54), 0.035, 0.014, "red_nb", rot=Matrix.Rotation(-0.55, 3, "X"))
    # cavi e flessibili tra scafo e ponte
    m.cyl((0.22, 0.56, 0.2), 0.012, 0.18, "rubber_nb", axis="Z", verts=6)
    m.cyl((0.22, 0.56, 0.31), 0.02, 0.04, "steel_nb", axis="Z", verts=8)
    # asse di carico con ruggine (graffi e abrasioni)
    m.box((0.1, 0.45, 0.1), (0.003, 0.2, 0.3), "rust") if False else None

def head(m):
    m.cyl((0, 0.0, 0), 0.13, 0.03, "iron", axis="Y", verts=20)                              # cuscinetto di rotazione
    m.cyl((0, 0.05, 0), 0.085, 0.08, "steel", axis="Y", verts=16)                           # collo
    m.cyl((0, 0.08, 0), 0.10, 0.015, "iron", axis="Y", verts=16)
    # cassa: due gusci imbullonati
    m.box((0, 0.20, 0.0), (0.38, 0.22, 0.28), "paint")
    m.box((0, 0.20, 0.0), (0.40, 0.02, 0.30), "steel")                                       # giunto tra i gusci
    m.box((0, 0.32, -0.02), (0.34, 0.04, 0.24), "orange")
    m.box((0, 0.345, -0.03), (0.20, 0.02, 0.16), "steel")
    for sx in (-1, 1):
        m.rivet_row((sx * 0.192, 0.12, -0.11), (sx * 0.192, 0.12, 0.11), 0.05, "+X" if sx > 0 else "-X", r=0.007)
        m.rivet_row((sx * 0.192, 0.28, -0.11), (sx * 0.192, 0.28, 0.11), 0.05, "+X" if sx > 0 else "-X", r=0.007)
        m.cyl((sx * 0.215, 0.2, 0.0), 0.045, 0.04, "iron", axis="X", verts=14)               # orecchie-sensori
        m.cyl((sx * 0.24, 0.2, 0.0), 0.03, 0.02, "black", axis="X", verts=12)
        for q in range(4):
            a = q * math.pi / 2 + 0.4
            m.bolt((sx * 0.235, 0.2 + math.cos(a) * 0.036, math.sin(a) * 0.036), "+X" if sx > 0 else "-X", r=0.005)
        # piccole lampade a tubo ai lati (tubi di segnalazione)
        m.cyl((sx * 0.16, 0.355, 0.08), 0.014, 0.08, "steel", axis="Z", verts=8)
    # visiera: cornice dove si innesta l'ottica (l'ottica ruota a parte)
    m.box((0, 0.24, 0.145), (0.30, 0.11, 0.025), "black")
    m.box((0, 0.24, 0.138), (0.34, 0.15, 0.02), "iron")
    m.cyl((0, 0.205, 0.16), 0.075, 0.02, "steel", axis="Z", verts=20)                        # anello d'appoggio dell'ottica
    for q in range(8):
        a = q * math.tau / 8
        m.bolt((math.cos(a) * 0.075, 0.205 + math.sin(a) * 0.075, 0.172), "+Z", r=0.006)
    # tubo-lampade anteriore: due strisce in gabbia sopra la visiera
    for sx in (-1, 1):
        m.box((sx * 0.1, 0.325, 0.12), (0.12, 0.02, 0.02), "black")
    def lamp(bm, mat):
        for sx in (-1, 1):
            bmesh.ops.create_cube(bm, size=1.0, matrix=mat @ Matrix.Translation((sx * 0.1, 0.325, 0.133)) @ Matrix.Diagonal((0.10, 0.012, 0.01, 1)))
    m.mesh_emit("Occhi", (1.0, 0.1, 0.04), 3.0, lamp)
    # monitor CRT a bordo della fronte (spento, vetro scuro e bombato)
    m.box((0, 0.17, 0.148), (0.2, 0.05, 0.01), "steel_nb") if False else None
    m.box((-0.12, 0.30, 0.14), (0.09, 0.06, 0.02), "black")
    m.box((-0.12, 0.30, 0.152), (0.07, 0.045, 0.006), "iron")
    def crt(bm, mat):
        bmesh.ops.create_cube(bm, size=1.0, matrix=mat @ Matrix.Translation((-0.12, 0.30, 0.157)) @ Matrix.Diagonal((0.055, 0.035, 0.004, 1)))
    m.mesh_emit("CRT", (0.15, 0.9, 0.35), 1.2, crt)
    # antenna e piattino radar sopra
    m.cyl((0.1, 0.43, -0.05), 0.006, 0.18, "steel_nb", axis="Y", verts=5)
    m.cyl((0.1, 0.35, -0.05), 0.022, 0.02, "black", axis="Y", verts=8)
    m.box((-0.08, 0.42, -0.06), (0.14, 0.012, 0.11), "steel", rot=Matrix.Rotation(-0.4, 3, "X"))
    m.cyl((-0.08, 0.36, -0.06), 0.012, 0.1, "steel_nb", axis="Y", verts=6)
    m.cyl((0.0, 0.385, -0.1), 0.03, 0.05, "iron", axis="Y", verts=10)                        # sirena
    # retro: pannello di collegamento, spina e cavo ritorto
    m.box((0, 0.2, -0.145), (0.3, 0.14, 0.012), "plate")
    m.text("01042", 0.028, (0, 0.2, -0.152), "ink_nb", rot=RY(math.pi))
    m.cyl((0.08, 0.13, -0.17), 0.016, 0.05, "rubber_nb", axis="Z", verts=8)
    m.cyl((-0.1, 0.12, -0.16), 0.014, 0.12, "rubber_nb", axis="Y", verts=6)
    star(m, (0.0, 0.31, 0.121), 0.028, 0.011, "red_nb")

def optic(m):
    # tubo ottico: corpo, anelli di messa a fuoco, paraluce, flange; centro a (0,0,0), fronte +Z
    m.cyl((0, 0, 0.02), 0.055, 0.17, "black", axis="Z", verts=20)
    m.cyl((0, 0, -0.08), 0.062, 0.06, "paint", axis="Z", verts=20)
    for z, r in ((0.0, 0.066), (0.05, 0.064), (0.09, 0.07)):
        m.cyl((0, 0, z), r, 0.018, "iron", axis="Z", verts=22)
    for k in range(20):                                                                      # zigrinatura anello di fuoco
        a = k * math.tau / 20
        m.box((math.cos(a) * 0.067, math.sin(a) * 0.067, 0.05), (0.008, 0.008, 0.03), "steel_nb", rot=Matrix.Rotation(a, 3, "Z"))
    m.cyl((0, 0, 0.125), 0.075, 0.06, "paint", axis="Z", verts=22, r2=0.085)                  # paraluce svasato
    m.cyl((0, 0, 0.155), 0.088, 0.012, "steel", axis="Z", verts=22)
    m.cyl((0, 0, 0.08), 0.048, 0.01, "black", axis="Z", verts=16)
    for sx in (-1, 1):                                                                       # perni di brandeggio
        m.cyl((sx * 0.085, 0, -0.01), 0.025, 0.04, "iron", axis="X", verts=12)
        m.bolt((sx * 0.108, 0, -0.01), "+X" if sx > 0 else "-X", r=0.014)
    m.box((0.0, 0.07, -0.03), (0.02, 0.025, 0.13), "steel")                                 # mirino
    m.cyl((0, 0.085, 0.02), 0.012, 0.03, "black", axis="Z", verts=8)
    def lens(bm, mat):
        bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=10, radius=0.05, matrix=mat @ Matrix.Translation((0, 0, 0.14)) @ Matrix.Diagonal((1, 1, 0.3, 1)))
    m.mesh_emit("Lente", (0.8, 0.05, 0.03), 2.0, lens)
    # cavo flessibile che entra da dietro
    m.cyl((0.03, 0.02, -0.14), 0.012, 0.1, "rubber_nb", axis="Z", verts=6)

def arm(m, sx):
    xs = sx
    # spalla: giunto a snodo, braccio, pistone idraulico, gomito e avambraccio
    m.cyl((0, 0, 0), 0.055, 0.1, "iron", axis="X", verts=16)
    m.cyl((xs * 0.052, 0, 0), 0.032, 0.02, "steel", axis="X", verts=12)
    for q in range(5):
        a = q * math.tau / 5
        m.bolt((xs * 0.07, math.cos(a) * 0.04, math.sin(a) * 0.04), "+X" if xs > 0 else "-X", r=0.006)
    m.box((0, -0.15, 0.0), (0.07, 0.30, 0.08), "paint")
    m.box((0, -0.15, 0.0), (0.075, 0.02, 0.085), "steel")
    m.rivet_row((xs * 0.036, -0.28, 0.03), (xs * 0.036, -0.03, 0.03), 0.045, "+X" if xs > 0 else "-X", r=0.006)
    m.cyl((xs * 0.06, -0.14, 0.02), 0.014, 0.24, "steel", axis="Y", verts=8)                  # pistone
    m.cyl((xs * 0.06, -0.06, 0.02), 0.02, 0.1, "iron", axis="Y", verts=10)
    m.cyl((0, -0.31, 0), 0.04, 0.08, "iron", axis="X", verts=14)                               # gomito
    m.cyl((0, -0.31, 0), 0.025, 0.1, "steel", axis="X", verts=10)
    # avambraccio piegato in avanti
    m.beam((0, -0.31, 0.0), (0, -0.34, 0.24), 0.06, 0.06, "orange")
    m.rivet_row((0.032, -0.32, 0.03), (0.032, -0.34, 0.22), 0.04, "+X", r=0.006)
    m.rivet_row((-0.032, -0.32, 0.03), (-0.032, -0.34, 0.22), 0.04, "-X", r=0.006)
    m.cyl((0, -0.34, 0.25), 0.032, 0.04, "steel", axis="Z", verts=12)                          # polso
    if xs < 0:      # manipolatore a pinza: due dita e un cilindro di serraggio
        m.box((0, -0.34, 0.275), (0.08, 0.035, 0.04), "iron")
        for sg in (-1, 1):
            m.box((sg * 0.028, -0.34, 0.33), (0.016, 0.035, 0.085), "steel")
            m.box((sg * 0.02, -0.34, 0.385), (0.014, 0.035, 0.035), "steel", rot=Matrix.Rotation(sg * 0.5, 3, "Y"))
            m.box((sg * 0.04, -0.34, 0.295), (0.012, 0.012, 0.05), "steel")
    else:           # utensile: trapano/cannello con lampada di lavoro
        m.cyl((0, -0.34, 0.33), 0.028, 0.14, "iron", axis="Z", verts=12)
        m.cyl((0, -0.34, 0.41), 0.012, 0.07, "steel_nb", axis="Z", verts=8, r2=0.004)
        m.box((0, -0.29, 0.30), (0.05, 0.03, 0.06), "black")
        def lampw(bm, mat):
            bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=0.016, matrix=mat @ Matrix.Translation((0, -0.285, 0.335)))
        m.mesh_emit("Lavoro", (1.0, 0.7, 0.35), 3.0, lampw)
    # cavo di alimentazione lungo il braccio
    m.cyl((-xs * 0.04, -0.15, 0.045), 0.009, 0.3, "rubber_nb", axis="Y", verts=5)

if which == "body":
    m = Model("LeninBody"); body(m); elev_lib.SZ = 1024; finish(m, "lenin_body")
elif which == "head":
    m = Model("LeninHead"); head(m); elev_lib.SZ = 512; finish(m, "lenin_head")
elif which == "optic":
    m = Model("LeninOptic"); optic(m); elev_lib.SZ = 512; finish(m, "lenin_optic")
elif which == "arm_l":
    m = Model("LeninArmL"); arm(m, -1); elev_lib.SZ = 512; finish(m, "lenin_arm_l")
elif which == "arm_r":
    m = Model("LeninArmR"); arm(m, 1); elev_lib.SZ = 512; finish(m, "lenin_arm_r")
