"""Binari (ordini titolare 24/12, righe 394 e 395): respingente di stazione (buffer_a), respingente povero da miniera (buffer_mine) e scambio/deviatoio (turnout).
Convenzioni: asse del binario = X di Blender (= X Godot), rotaie a y = +-0.72, cima rotaia z = 0.13. Respingente: origine sulla faccia della piastra frontale (guarda +X), il corpo sta a -X.
Scambio: punta degli aghi in x = 0, binario dritto verso +X, il ramo deviato curva verso -Y (= +Z Godot) con due archi inversi di raggio ~27.8 m e arriva a 3.6 m di scarto in x = 20, tangente al binario di raccordo (curva a S).
blender --background --python tools/blender/rail_set.py"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix, Euler
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
def mat(n, c, r=0.6, m=0.0):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
SP = [("steel", (0.33, 0.33, 0.35), 0.45, 0.9), ("rail", (0.2, 0.16, 0.14), 0.55, 0.8), ("rust", (0.26, 0.1, 0.04), 0.85, 0.4), ("red", (0.42, 0.04, 0.03), 0.6, 0.2),
      ("white", (0.62, 0.6, 0.55), 0.7, 0.0), ("wood", (0.2, 0.12, 0.06), 0.9, 0.0), ("wood_dk", (0.1, 0.065, 0.04), 0.9, 0.0), ("dark", (0.015, 0.015, 0.016), 0.5, 0.3),
      ("grease", (0.03, 0.025, 0.02), 0.25, 0.3), ("bright", (0.55, 0.55, 0.57), 0.3, 0.9), ("sand", (0.5, 0.4, 0.26), 0.95, 0.0), ("sack", (0.36, 0.3, 0.2), 0.95, 0.0), ("rock", (0.3, 0.27, 0.22), 0.95, 0.0),
      ("yellow", (0.6, 0.45, 0.03), 0.5, 0.0)]
K = {s[0]: i for i, s in enumerate(SP)}
class M:
    def __init__(s): s.bm = bmesh.new()
    def box(s, c, sz, k, rz=0.0, ry=0.0, rx=0.0):
        before = set(s.bm.faces)
        r = bmesh.ops.create_cube(s.bm, size=1.0)
        rm = Euler((rx, ry, rz), 'XYZ').to_matrix().to_4x4()
        for v in r["verts"]: v.co = rm @ Vector((v.co.x*sz[0], v.co.y*sz[1], v.co.z*sz[2])) + Vector(c)
        for f in s.bm.faces:
            if f not in before: f.material_index = K[k]
    def cyl(s, c, rad, ln, k, axis="Z", seg=16, rad2=None):
        r = bmesh.ops.create_cone(s.bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad if rad2 is None else rad2, depth=ln)
        rm = {"Z": Matrix.Identity(4), "X": Matrix.Rotation(math.pi/2, 4, 'Y'), "Y": Matrix.Rotation(math.pi/2, 4, 'X')}[axis]
        for v in r["verts"]: v.co = rm @ v.co + Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
    def sack(s, c, sz, k, rz=0.0):          # sacco di sabbia: cubo smussato e appiattito
        before = set(s.bm.faces)
        r = bmesh.ops.create_cube(s.bm, size=1.0)
        for v in r["verts"]: v.co = Vector((v.co.x*sz[0], v.co.y*sz[1], v.co.z*sz[2]))
        es = list(set(e for v in r["verts"] for e in v.link_edges))
        bmesh.ops.bevel(s.bm, geom=es, offset=min(sz) * 0.32, segments=2, affect='EDGES')
        nf = [f for f in s.bm.faces if f not in before]
        rm = Matrix.Rotation(rz, 4, 'Z')
        for v in set(v for f in nf for v in f.verts): v.co = rm @ v.co + Vector(c)
        for f in nf: f.material_index = K[k]
    def out(s, name):
        me = bpy.data.meshes.new(name); s.bm.to_mesh(me); s.bm.free()
        for sp in SP: me.materials.append(mat(*sp))
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
        for ob in bpy.data.objects: ob.select_set(ob is o)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True, use_selection=True)
        bpy.data.objects.remove(o); print("OK", name)
rnd = random.Random(21)
bpy.ops.wm.read_factory_settings(use_empty=True)
G = 0.72                      # semi-scartamento
RZ = 0.09                     # quota centro rotaia (altezza 0.08, cima a 0.13)

def rail(m, pts, k="rail"):
    """rotaia lungo una polilinea nel piano XY: segmenti con fungo, anima e suola"""
    for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
        L = math.hypot(x1 - x0, y1 - y0); a = math.atan2(y1 - y0, x1 - x0)
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        m.box((cx, cy, RZ + 0.03), (L + 0.01, 0.07, 0.04), k, rz=a)           # fungo
        m.box((cx, cy, RZ - 0.005), (L + 0.01, 0.025, 0.05), k, rz=a)          # anima
        m.box((cx, cy, RZ - 0.035), (L + 0.01, 0.11, 0.012), k, rz=a)          # suola

# ---- respingente di stazione a blocco fisso con travatura d'acciaio
m = M()
for sy in (-1, 1):
    m.box((-0.45, sy * G, 0.45), (0.9, 0.12, 0.1), "steel")                  # longheroni sopra le rotaie (travi a doppio T)
    m.box((-0.45, sy * G, 0.38), (0.9, 0.03, 0.14), "steel")
    m.box((-0.45, sy * G, 0.31), (0.9, 0.12, 0.03), "steel")
    m.box((-0.6, sy * G, 0.14), (0.18, 0.2, 0.28), "rust")                   # blocchi d'appoggio sulla rotaia (ganasce)
    m.box((-0.2, sy * G, 0.25), (0.12, 0.12, 0.2), "steel", ry=0.6)         # puntoni obliqui
    m.box((0.0, sy * 0.92, 0.5), (0.1, 0.1, 1.0), "steel")                    # montanti verticali
    m.box((0.0, sy * 0.92, 1.05), (0.14, 0.14, 0.06), "dark")
m.box((-0.02, 0.0, 0.95), (0.18, 1.95, 0.2), "red")                          # trave d'urto: vernice rossa
for i in range(5):                                                            # strisce bianche scrostate sul trave
    m.box((0.075, -0.8 + i * 0.4, 0.95), (0.012, 0.18, 0.18), "white")
for i in range(7):                                                            # scrostature (ruggine che affiora)
    m.box((0.082, rnd.uniform(-0.9, 0.9), rnd.uniform(0.88, 1.03)), (0.006, rnd.uniform(0.04, 0.12), rnd.uniform(0.02, 0.06)), "rust")
m.box((-0.02, 0.0, 0.62), (0.16, 1.7, 0.1), "steel")                         # traversa bassa
for sy in (-1, 1):                                                           # due piatti frontali con molle: stelo, collare e disco
    yy = sy * 0.5
    m.cyl((0.05, yy, 0.62), 0.045, 0.2, "bright", "X", 12)
    m.cyl((0.14, yy, 0.62), 0.07, 0.04, "steel", "X", 14)
    m.cyl((0.19, yy, 0.62), 0.16, 0.05, "steel", "X", 24)                    # disco
    m.cyl((0.222, yy, 0.62), 0.12, 0.006, "bright", "X", 24)                 # anello lucido di contatto
    for k in range(9):                                                        # molla a spirale visibile tra collare e trave
        m.cyl((-0.02 + k * 0.01, yy, 0.62), 0.062 - (k % 2) * 0.008, 0.008, "dark", "X", 10)
for k in range(5):                                                            # traversine pesanti con piastre e bulloni
    xx = -0.1 - k * 0.2
    m.box((xx, 0.0, 0.07), (0.22, 2.5, 0.14), "wood_dk")
    for sy in (-1, 1):
        m.box((xx, sy * G, 0.145), (0.16, 0.22, 0.012), "steel")
        for b in (-0.06, 0.06):
            m.cyl((xx + b, sy * (G + 0.06), 0.158), 0.012, 0.015, "rust", "Z", 6)
for sy in (-1, 1):                                                           # tiranti di ancoraggio al suolo
    m.box((-0.75, sy * 1.1, 0.14), (0.8, 0.05, 0.05), "steel", rz=sy * 0.18)
    m.cyl((-1.1, sy * 1.18, 0.06), 0.06, 0.1, "rust", "Z", 8)
m.out("buffer_a")

# ---- respingente povero da miniera: travi di legno, rotaia piegata, sacchi di sabbia e massi
m = M()
for sy in (-1, 1):
    m.box((-0.15, sy * 0.85, 0.5), (0.2, 0.2, 1.0), "wood", ry=sy * 0.04)    # pali verticali
    m.box((-0.55, sy * 0.85, 0.16), (1.0, 0.16, 0.16), "wood_dk")            # puntoni a terra
m.box((0.0, 0.0, 0.78), (0.2, 2.0, 0.24), "wood")                            # trave orizzontale alta
m.box((0.03, 0.0, 0.42), (0.18, 1.9, 0.2), "wood_dk")                        # trave bassa
for i in range(4): m.box((0.12, -0.7 + i * 0.47, 0.78), (0.02, 0.2, 0.2), "yellow") if i % 2 == 0 else None   # tacche di vernice gialla
for sy in (-1, 1):                                                           # rotaia piegata ad uncino davanti alle travi
    pts = []
    for k in range(9):
        a = k / 8.0 * 1.35
        pts.append((0.1 + 0.28 * math.sin(a) + 0.0, sy * G * 0.0 + sy * 0.0, 0.1 + 0.34 * (1 - math.cos(a))))
    for p0, p1 in zip(pts[:-1], pts[1:]):
        d = Vector(p1) - Vector(p0); L = d.length
        c = (Vector(p0) + Vector(p1)) / 2
        m.box((c.x, sy * G, c.z + 0.01), (L + 0.01, 0.07, 0.07), "rail", ry=-math.atan2(d.z, d.x))
for r in range(3):                                                           # sacchi di sabbia impilati dietro e di lato
    for k in range(4 - r):
        m.sack((-0.28 - r * 0.0, -0.6 + k * 0.4 + r * 0.2, 0.14 + r * 0.19), (0.3, 0.52, 0.18), "sack" if (k + r) % 2 else "sand", rz=rnd.uniform(-0.15, 0.15))
for sy in (-1, 1):                                                           # massi ai lati
    m.sack((-0.35, sy * 1.15, 0.2), (0.5, 0.42, 0.38), "rock", rz=0.3 * sy)
    m.sack((-0.15, sy * 1.35, 0.14), (0.3, 0.3, 0.26), "rock", rz=-0.5 * sy)
for k in range(4):
    xx = -0.1 - k * 0.55
    m.box((xx, 0.0, 0.05), (0.2, 2.1, 0.1), "wood_dk")
m.out("buffer_mine")

# ---- scambio (deviatoio) semplice a sinistra: lunghezza 20 m, scarto 3.6 m
LEN = 20.0
R = LEN * LEN / 14.4          # curva a S (due archi inversi) per 3.6 m di scarto: R ~ 27.8 m, raccordo tangente al binario di raccordo
def lat(x):
    x = min(max(x, 0.0), LEN)
    return x * x / (2 * R) if x <= LEN / 2 else 3.6 - (LEN - x) ** 2 / (2 * R)
m = M()
N = 40
xs = [LEN * i / N for i in range(N + 1)]
rail(m, [(0.0, G), (LEN, G)])                                                 # R1: rotaia sinistra dritta (controago lato interno)
rail(m, [(0.0, -G), (LEN, -G)])                                               # R2: rotaia destra dritta
rail(m, [(x, -lat(x) - G) for x in xs[1:]])                                   # R3: rotaia esterna del ramo deviato
rail(m, [(x, -lat(x) + G) for x in xs if x >= 3.5])                           # R4: rotaia interna del ramo deviato (dall'heel)
# aghi mobili: due lame affusolate (x da 0 a 3.6), una appoggiata alla rotaia, una scostata
m.box((1.8, -G + 0.05, RZ + 0.03), (3.6, 0.045, 0.045), "bright", rz=-0.012)  # ago appoggiato
m.box((1.8, G - 0.06, RZ + 0.03), (3.6, 0.045, 0.045), "bright", rz=-0.02)    # ago scostato (dal lato dritto)
for t in (0.0, 0.6, 1.2, 1.8, 2.4, 3.0):                                       # grasso lungo gli aghi
    m.box((t + 0.3, -G + 0.04, RZ + 0.056), (0.5, 0.05, 0.006), "grease")
# cuore del raccordo: dove R4 incrocia R2 (x tale che lat = 2G)
xf = math.sqrt(2 * R * 2 * G)
m.box((xf, -G, RZ + 0.045), (1.3, 0.12, 0.07), "steel", rz=0.0)               # cuore fuso
m.box((xf - 0.3, -G - 0.09, RZ + 0.03), (0.7, 0.045, 0.05), "steel", rz=-0.1)  # ali
m.box((xf - 0.3, -G + 0.09, RZ + 0.03), (0.7, 0.045, 0.05), "steel", rz=0.1)
m.box((xf + 0.1, -G, RZ + 0.075), (0.5, 0.03, 0.03), "bright")                # punta del cuore
for yy in (G, -lat(xf) - G):                                                  # controrotaie (contromaschere) di fronte al cuore
    m.box((xf, yy + (0.09 if yy > 0 else 0.09) * (-1 if yy > 0 else 1), RZ + 0.03), (1.6, 0.045, 0.05), "steel")
# traversine: lunghe nel tratto dello scambio, scarto crescente
x = -0.3
while x < LEN + 0.2:
    la = lat(max(x, 0.0))
    ylo = -la - 1.15; yhi = G + 0.5
    L = yhi - ylo
    m.box((x, (yhi + ylo) / 2, 0.03), (0.22, L, 0.07), "wood" if rnd.random() > 0.35 else "wood_dk")
    for yy in (G, -G, -la - G, -la + G):                                       # piastre e bulloni sotto ogni rotaia (non dove manca il ferro)
        if (yy == -la + G and x < 3.4) or (yy == -la - G and x < 0.2): continue
        m.box((x, yy, RZ - 0.04), (0.17, 0.15, 0.012), "steel")
        m.cyl((x - 0.05, yy + 0.07, RZ - 0.028), 0.01, 0.015, "rust", "Z", 6); m.cyl((x + 0.05, yy - 0.07, RZ - 0.028), 0.01, 0.015, "rust", "Z", 6)
    x += 0.62
# tirante di manovra e leva con contrappeso e disco segnale
m.box((1.2, 0.0, RZ - 0.02), (0.06, 2 * G, 0.04), "steel")
m.box((2.5, 0.0, RZ - 0.02), (0.05, 2 * G - 0.2, 0.035), "steel")
m.box((1.5, G + 0.75, 0.12), (0.7, 0.07, 0.05), "steel")                      # asta di manovra verso il basamento
m.box((1.8, G + 0.9, 0.17), (0.42, 0.34, 0.26), "dark")                       # basamento del leverismo
m.box((1.8, G + 0.9, 0.31), (0.46, 0.36, 0.03), "steel")
m.box((1.7, G + 0.9, 0.62), (0.05, 0.05, 0.6), "steel", ry=0.0)               # leva a mano
m.cyl((1.7, G + 0.9, 0.95), 0.045, 0.14, "red", "Y", 10)                      # impugnatura rossa
m.cyl((1.85, G + 0.9, 0.35), 0.1, 0.05, "rust", "X", 12)                       # contrappeso
m.box((1.78, G + 0.9, 0.78), (0.03, 0.03, 0.5), "steel")                      # palo del disco
m.cyl((1.78, G + 0.9, 1.05), 0.16, 0.025, "red", "X", 18)                      # disco segnale (rosso con bordo bianco)
m.cyl((1.775, G + 0.9, 1.05), 0.2, 0.012, "white", "X", 18)
for k in range(10):                                                             # ganasce e bulloni alle giunzioni: fascette lungo le rotaie
    xx = 4.8 + k * 1.5
    m.box((xx, G, RZ + 0.0), (0.42, 0.14, 0.07), "steel")
    m.box((xx, -G, RZ + 0.0), (0.42, 0.14, 0.07), "steel") if xx < xf - 1.2 or xx > xf + 1.2 else None
    for b in (-0.12, 0.0, 0.12):
        m.cyl((xx + b, G + 0.075, RZ + 0.0), 0.01, 0.02, "rust", "Y", 6)
for k in range(6):                                                             # macchie di ruggine e olio su rotaie e traversine
    xx = rnd.uniform(0.5, 19.0)
    m.box((xx, rnd.choice((G, -G)), RZ + 0.052), (rnd.uniform(0.2, 0.5), 0.06, 0.004), "rust")
m.out("turnout")
