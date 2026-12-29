# Container-rimorchio MDSC LAB (container campioni e rimorchio scuro). Tutto nostro, costruito con la stessa base del SUV e del camper (_mdsc_head/_mdsc_tail).
# Coordinate Blender: X = larghezza (porta laterale su +X), Y = lunghezza (z_gioco = -Y), Z su, origine a terra al centro.
# Misure come la scocca di collisione del gioco (7,0 x 2,7 x 3,0): le pareti sono lastre cave con onde in geometria, la porta e' un vero vano.
# Uso: VARIANT=campioni|rimorchio blender -b --python trailer_mdsc.py -- <uscita.glb>
#   campioni : porta al centro (y=0), scocca oliva, battente scardinato aperto, testata chiusa  -> assets/models/vehicles/container_campioni.glb
#   rimorchio: porta a y=+1,0, scocca grigia, testata posteriore (-z gioco = +Y... dopo la rotazione di 180 gradi del gioco) sfondata  -> container_rimorchio.glb
import os, sys
_D = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(_D, "_mdsc_head.py")).read(), "head", "exec"), globals())
VAR = os.environ.get("VARIANT", "campioni")
SZ = int(os.environ.get("SZ", "1024"))
OBJNAME = "ContainerMDSC"
if VAR == "campioni":
    MATS["shell"] = newmat("Oliva", (0.2, 0.25, 0.14), 0.0, 0.7); DOOR_Y, DOOR_W, DOOR_AJAR = 0.0, 1.3, 1.15; LABEL = "SAMPLES"
else:
    MATS["shell"] = newmat("Grigio", (0.38, 0.4, 0.4), 0.0, 0.65); DOOR_Y, DOOR_W, DOOR_AJAR = 1.0, 1.2, 0.0; LABEL = "UNIT C"
MATS["blue"] = MATS.get("blue") or newmat("Blu", (0.05, 0.12, 0.32), 0.0, 0.45)
MATS["hazard"] = newmat("Giallo", (0.8, 0.62, 0.05), 0.0, 0.55)
EXTRA_KIND = {"Oliva": ((0.2, 0.25, 0.14), (0.45, 0.45, 0.3), 0.7, 0.0),
              "Grigio": ((0.38, 0.4, 0.4), (0.6, 0.6, 0.58), 0.65, 0.0),
              "Giallo": ((0.8, 0.62, 0.05), (0.5, 0.4, 0.2), 0.55, 0.0)}
W, L, H = 2.7, 7.0, 3.0
Z0 = 0.5                       # piano del pavimento da terra
T = 0.08                       # spessore delle pareti
DOOR_H = 2.25
HX = W / 2

# ---- telaio del semirimorchio: longheroni, traverse, perno di ralla, gambe d'appoggio, assali e ruote gemellate
for sx in (-1, 1):
    box((sx * 0.9, 0, Z0 - 0.12), (0.16, L, 0.24), "steel", 0.015)
for y in range(-3, 4):
    box((0, y * 1.0, Z0 - 0.06), (1.9, 0.12, 0.12), "trim", 0.01)
cyl((0, L / 2 - 0.9, Z0 - 0.3), 0.11, 0.22, "steel", "Z", 16, 0.01)
for sx in (-1, 1):
    box((sx * 0.85, L / 2 - 1.6, 0.0 + 0.3), (0.12, 0.12, 0.6), "steel", 0.01)          # gamba d'appoggio
    box((sx * 0.85, L / 2 - 1.6, 0.03), (0.3, 0.3, 0.06), "trim", 0.01)
for ay in (-L / 2 + 0.9, -L / 2 + 2.2):      # assali; le ruote gemellate sono modelli a parte (wheels_mdsc.py)
    cyl((0, ay, 0.43), 0.07, 2.2, "steel", "X", 12, 0.005)
    box((0, ay, 0.9), (2.2, 0.7, 0.07), "trim", 0.01)                                            # parafango
# luci posteriori, paraurti
for sx in (-1, 1):
    box((sx * 1.0, -L / 2 - 0.02, Z0 + 0.1), (0.2, 0.05, 0.1), "red", 0.01)
box((0, -L / 2 - 0.1, Z0 - 0.15), (2.3, 0.14, 0.12), "steel", 0.01)

# ---- pavimento e tetto
box((0, 0, Z0 + 0.03), (W - 0.04, L, 0.06), "trim", 0.01)
roof = box((0, 0, Z0 + H - 0.04), (W, L, 0.08), "shell", 0.015)
for i in range(-14, 15):
    box((0, i * 0.24, Z0 + H + 0.008), (W - 0.16, 0.06, 0.016), "shell", 0)                      # nervature del tetto
box((0.7, 1.4, Z0 + H + 0.12), (0.8, 0.9, 0.2), "steel", 0.03)                                   # presa d'aria
for k in range(5):
    box((0.7, 1.4, Z0 + H + 0.23 + k * 0.0), (0.7, 0.8, 0.012), "trim", 0)
cyl((-0.6, -1.8, Z0 + H + 0.1), 0.2, 0.18, "steel", "Z", 18, 0.01)                             # sfiato

# ---- pareti laterali: lastra con vano porta (su +X), onde in rilievo fuori dal vano
def side_wall(sx):
    w = raw_box((sx * (HX - T / 2), 0, Z0 + H / 2), (T, L, H))
    fin(w, "shell", 0.0)
    if sx == 1:
        cut(w, raw_box((sx * (HX - T / 2), DOOR_Y, Z0 + 0.06 + DOOR_H / 2), (T * 3, DOOR_W, DOOR_H)))
    return w
for sx in (-1, 1):
    side_wall(sx)
    n = int(L / 0.16)
    for i in range(n):
        y = -L / 2 + 0.16 * (i + 0.5)
        if sx == 1 and abs(y - DOOR_Y) < DOOR_W / 2 + 0.09:
            continue
        box((sx * (HX + 0.012), y, Z0 + H / 2), (0.024, 0.07, H - 0.2), "shell", 0)

# ---- telaio del vano porta, battente scardinato, maniglia
if True:
    for dy in (-1, 1):
        box((HX - 0.04, DOOR_Y + dy * (DOOR_W / 2 + 0.04), Z0 + 0.06 + DOOR_H / 2), (0.1, 0.08, DOOR_H + 0.1), "steel", 0.01)
    box((HX - 0.04, DOOR_Y, Z0 + 0.06 + DOOR_H + 0.05), (0.1, DOOR_W + 0.16, 0.1), "steel", 0.01)
    box((HX - 0.04, DOOR_Y, Z0 + 0.03), (0.1, DOOR_W, 0.05), "steel", 0.01)
    if DOOR_AJAR > 0:                                                                            # battente aperto a battente, un po' storto
        hy = DOOR_Y + DOOR_W / 2
        lw = DOOR_W - 0.04
        a = math.radians(115)
        cx, cy = HX + 0.03 + math.sin(a - math.pi / 2) * 0, hy
        lf = box((HX + 0.05 + lw / 2 * math.cos(math.radians(60)), hy + lw / 2 * math.sin(math.radians(60)), Z0 + 0.06 + DOOR_H / 2 - 0.04),
                 (0.06, lw, DOOR_H - 0.06), "shell", 0.01, rot=(0, math.radians(2.5), math.radians(-30)))
        for sz in (0.3, 1.1, 1.9):
            box((HX + 0.07 + 0.2, hy + 0.12, Z0 + sz), (0.1, 0.05, 0.12), "steel", 0.01)
    else:
        box((HX + 0.01, DOOR_Y - DOOR_W / 2 + 0.2, Z0 + 1.1), (0.04, 0.32, 0.05), "steel", 0.01)    # maniglia di una porta scorrevole

# ---- testate: anteriore chiusa; posteriore chiusa (campioni) o sfondata (rimorchio)
front = box((0, L / 2 - T / 2, Z0 + H / 2), (W, T, H), "shell", 0.0)
for i in range(-7, 8):
    box((i * 0.16, L / 2 + 0.012, Z0 + H / 2), (0.07, 0.024, H - 0.2), "shell", 0)
rear_y = -L / 2 + T / 2
if VAR == "campioni":
    box((0, rear_y, Z0 + H / 2), (W, T, H), "shell", 0.0)
    for i in range(-7, 8):
        box((i * 0.16, -L / 2 - 0.012, Z0 + H / 2), (0.07, 0.024, H - 0.2), "shell", 0)
else:                                                                                            # solo cornice e un pezzo di lamiera piegato in dentro
    for sx in (-1, 1):
        box((sx * (HX - 0.06), -L / 2 + 0.05, Z0 + H / 2), (0.12, 0.1, H), "steel", 0.01)
    box((0, -L / 2 + 0.05, Z0 + H - 0.05), (W, 0.1, 0.1), "steel", 0.01)
    box((-0.7, -L / 2 + 0.35, Z0 + 0.9), (0.9, 0.04, 1.6), "shell", 0.01, rot=(math.radians(-14), math.radians(7), math.radians(4)))

# ---- blocchi d'angolo ISO con asola, traverse e pannello blu della sigla
for sx in (-1, 1):
    for sy in (-1, 1):
        for zz in (Z0 + 0.09, Z0 + H - 0.09):
            box((sx * (HX - 0.02), sy * (L / 2 - 0.1), zz), (0.2, 0.2, 0.18), "trim", 0.015)
for sx in (-1, 1):
    box((sx * (HX + 0.004), 0, Z0 + H - 0.03), (0.02, L, 0.06), "steel", 0)
    box((sx * (HX + 0.004), 0, Z0 + 0.03), (0.02, L, 0.06), "steel", 0)
    # Targhe piene, sopra le creste delle onde (prima le nervature bucavano il fondo blu)
    py = -2.0 if sx == 1 else -1.4
    box((sx * (HX + 0.031), py, Z0 + 2.15), (0.02, 2.0, 0.62), "blue", 0.004)
    box((sx * (HX + 0.031), py, Z0 + 1.68), (0.02, 1.2, 0.3), "blue", 0.004)
    for dy in (-0.95, 0.95):
        for dz in (-0.26, 0.26): cyl((sx * (HX + 0.043), py + dy, Z0 + 2.15 + dz), 0.018, 0.008, "steel", "X", 8, 0)
text("MDLU 482915 7", 0.17, Vector((0, -2.6, Z0 + H + 0.022)), ((1, 0, 0), (0, 1, 0), (0, 0, 1)), "decal")
for sx, rows in ((1, ((0, 0, 1), (1, 0, 0), (0, 1, 0))), (-1, ((0, 0, -1), (-1, 0, 0), (0, 1, 0)))):
    ny = 2.3 if sx == 1 else 2.0                                         # lontano dal vano porta
    box((sx * (HX + 0.031), ny, Z0 + 0.45), (0.02, 1.5, 0.24), "trim", 0.003)
    text("MDLU 482915 7  22G1", 0.11, Vector((sx * (HX + 0.043), ny, Z0 + 0.45)), rows, "decal")
# ---- fasce di pericolo gialle e scritte (stencil Saira, OFL)
# pannello di pericolo a strisce diagonali: lamiera piana sopra le onde, strisce ritagliate nel pannello
HY, HZ0, HZ1 = L / 2 - 0.55, Z0 + 0.35, Z0 + 2.05
box((HX + 0.031, HY, (HZ0 + HZ1) / 2), (0.02, 0.5, HZ1 - HZ0), "trim", 0.003)
def clip(poly, axis, val, keep_less):
    out = []
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        ia, ib = (a[axis] <= val) == keep_less, (b[axis] <= val) == keep_less
        if ia: out.append(a)
        if ia != ib:
            t = (val - a[axis]) / (b[axis] - a[axis])
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out
for k in range(-2, 7):
    z = HZ0 + k * 0.34
    q = [(HY - 0.23, z), (HY + 0.23, z + 0.46), (HY + 0.23, z + 0.62), (HY - 0.23, z + 0.16)]
    q = clip(clip(q, 1, HZ0 + 0.03, False), 1, HZ1 - 0.03, True)
    if len(q) < 3: continue
    me = bpy.data.meshes.new("hz")
    me.from_pydata([(HX + 0.043, y, zz) for y, zz in q], [], [list(range(len(q)))])
    o = bpy.data.objects.new("hz", me); bpy.context.collection.objects.link(o)
    fin(o, "hazard", 0, 1)
# aste di chiusura sulla testata posteriore, scaletta e targa dati
if VAR == "campioni":
    for x in (-0.75, -0.25, 0.25, 0.75):
        cyl((x, -L / 2 - 0.045, Z0 + H / 2), 0.022, H - 0.25, "steel", "Z", 8, 0.003)
        for z in (0.5, 1.5, 2.6): box((x, -L / 2 - 0.035, Z0 + z), (0.09, 0.03, 0.06), "trim", 0.004)
        box((x + 0.11, -L / 2 - 0.07, Z0 + 1.15), (0.22, 0.03, 0.04), "steel", 0.004)
    box((0, -L / 2 - 0.03, Z0 + H / 2), (0.03, 0.03, H - 0.15), "trim", 0)
for k in range(8):
    box((-HX - 0.05, L / 2 - 0.45, Z0 + 0.3 + k * 0.33), (0.03, 0.42, 0.03), "steel", 0.004)
for dy in (-0.21, 0.21):
    box((-HX - 0.05, L / 2 - 0.45 + dy, Z0 + 1.45), (0.035, 0.035, 2.6), "steel", 0.004)
for sx, rows in ((1, ((0, 0, 1), (1, 0, 0), (0, 1, 0))), (-1, ((0, 0, -1), (-1, 0, 0), (0, 1, 0)))):
    text("MDSC LAB", 0.34, Vector((sx * (HX + 0.045), -2.0 if sx == 1 else -1.4, Z0 + 2.15)), rows, "decal")
    text(LABEL, 0.2, Vector((sx * (HX + 0.045), -2.0 if sx == 1 else -1.4, Z0 + 1.68)), rows, "decal")

exec(compile(open(os.path.join(_D, "_mdsc_tail.py")).read(), "tail", "exec"), globals())
