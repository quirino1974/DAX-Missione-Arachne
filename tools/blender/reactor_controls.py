"""Controlli della sala di controllo del reattore (voce 156, dev AJ; reactor.gd _console): modelli propri al posto delle primitive.
reactor_valve = corpo della valvola A/B (piastra di fissaggio con bulloni e tacche, giogo, stelo, premistoppa, targhetta); origine al centro del volantino, il pannello e' a +X 0,36 m, il volantino guarda -X.
reactor_valve_wheel = volantino rosso (corona, 6 razze, mozzo, dado) che gira attorno a X nel gioco.
reactor_breaker = scatola dell'interruttore pompe (piastra, feritoia, due settori graduati con arresti, perno, strisce giallo/nere, due spie, passacavi); origine sul perno della leva.
reactor_breaker_lever = leva isolata (asta, collare, impugnatura rossa con scanalature e pomello) che sale lungo +Y dal perno.
reactor_console_front = fronte del mobile della plancia (zoccolo, tre pannelli con bulloni: 12 spie con ghiera, pulsanti, 8 interruttori a levetta con 2 protezioni, quadrante, fungo di emergenza con chiave, selettore, 6 magnetotermici, canaline); origine al centro del fronte (z), a terra, sporge verso -X.
Coordinate scritte come in Godot, convertite (x,-z,y).  blender --background --python tools/blender/reactor_controls.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("lgrey", (0.55, 0.57, 0.58), 0.6, 0.2)
mat("redwheel", (0.55, 0.05, 0.04), 0.45, 0.25)
mat("grip", (0.45, 0.03, 0.03), 0.35, 0.05)
mat("plate", (0.12, 0.13, 0.13), 0.55, 0.45)
mat("hazard", (0.8, 0.6, 0.03), 0.55, 0.1)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def gb(c, s, key, bev=0.0, rb=(0, 0, 0)):
    o = box((c[0], -c[2], c[1]), (s[0], s[2], s[1]), key, bev, add=False)
    o.rotation_euler = rb
    return fin(o, key, bev, False)
def gcx(c, rad, ln, key, seg=16): return cyl((c[0], -c[2], c[1]), rad, ln, key, 'X', seg)      # asse lungo X
def gcy(c, rad, ln, key, seg=16): return cyl((c[0], -c[2], c[1]), rad, ln, key, 'Z', seg)      # asse verticale
def gcz(c, rad, ln, key, seg=16): return cyl((c[0], -c[2], c[1]), rad, ln, key, 'Y', seg)      # asse lungo Z Godot
def gsph(c, rad, key):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=rad, location=(c[0], -c[2], c[1]), segments=16, ring_count=10)
    return fin(bpy.context.active_object, key, 0.0, True)
def gtor_x(c, R, r, key, seg=40):
    bpy.ops.mesh.primitive_torus_add(location=(c[0], -c[2], c[1]), rotation=(0, math.pi / 2, 0), major_radius=R, minor_radius=r, major_segments=seg, minor_segments=10)
    return fin(bpy.context.active_object, key, 0.0, True)
def sector(zc, th, R, a0, a1, key, n=14):
    """settore piano nel piano XY di Godot (pivot all'origine), spessore th lungo Z centrato su zc; angoli in gradi (90 = +Y)"""
    pts = [(0.0, 0.0)] + [(R * math.cos(math.radians(a0 + (a1 - a0) * i / n)), R * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
    bm = bmesh.new()
    vs = [bm.verts.new((x, -(zc - th / 2), y)) for x, y in pts]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    v1 = [v for v in r["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=(0, -th, 0), verts=v1)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    me = bpy.data.meshes.new("s"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("s", me); bpy.context.scene.collection.objects.link(o)
    return fin(o, key, 0.0, False)
def bolts4(x, y, z, dy, dz, key="steel", r=0.014):
    for sy in (-1, 1):
        for sz in (-1, 1):
            gcx((x, y + sy * dy, z + sz * dz), r, 0.014, key, 6)

def valve():
    # piastra di fissaggio al pannello (+X 0.36), bulloni, tacche giallo/nere sul bordo e targhetta
    gb((0.345, 0, 0), (0.03, 0.36, 0.36), "plate", 0.008)
    bolts4(0.325, 0, 0, 0.15, 0.15)
    for k in range(12):
        a = math.tau * k / 12
        gb((0.33, math.sin(a) * 0.125, math.cos(a) * 0.125), (0.006, 0.026, 0.008), "yellow" if k % 3 == 0 else "steel", 0.0, (math.pi / 2 - a, 0, 0))
    gb((0.335, -0.255, 0), (0.012, 0.075, 0.2), "dial", 0.004)         # targhetta sotto la piastra
    gb((0.33, -0.255, 0), (0.008, 0.012, 0.17), "dark")
    # corpo e giogo
    gcx((0.30, 0, 0), 0.075, 0.05, "steel", 20)
    gcx((0.25, 0, 0), 0.055, 0.08, "brass", 18)               # premistoppa
    gcx((0.19, 0, 0), 0.06, 0.04, "steel", 6)                 # dado esagonale
    for sz in (-1, 1):
        gb((0.19, 0, sz * 0.095), (0.2, 0.03, 0.028), "steel", 0.006)       # bracci del giogo
    gb((0.09, 0, 0), (0.035, 0.05, 0.23), "steel", 0.008)       # traversa del giogo
    gcx((0.15, 0, 0), 0.02, 0.22, "steel", 10)                # stelo
    for k in range(6): gcx((0.09 + k * 0.025, 0, 0), 0.0235, 0.008, "dark", 10)       # filettatura
    gcx((0.07, 0, 0), 0.03, 0.04, "brass", 12)                # bussola
    done("reactor_valve")
    # volantino
    gtor_x((0, 0, 0), 0.215, 0.021, "redwheel", 44)
    gcx((0, 0, 0), 0.05, 0.075, "steel", 16)
    gcx((-0.055, 0, 0), 0.03, 0.03, "brass", 6)
    for k in range(6):
        a = math.tau * k / 6
        gb((0, math.sin(a) * 0.11, math.cos(a) * 0.11), (0.024, 0.02, 0.21), "redwheel", 0.004, (-a, 0, 0))
        gcx((-0.0, math.sin(a) * 0.215, math.cos(a) * 0.215), 0.03, 0.03, "rubber", 8)      # presa in gomma sulla corona
    done("reactor_valve_wheel")

def breaker():
    gb((0, -0.075, 0), (0.36, 0.16, 0.54), "plate", 0.018)               # scatola
    gb((0, 0.012, 0), (0.32, 0.016, 0.48), "steel", 0.006)               # piastra superiore
    gb((0.0, 0.022, 0), (0.2, 0.01, 0.045), "black" if "black" in MATS else "dark")   # feritoia della leva
    gcz((0, 0, 0), 0.05, 0.19, "brass", 18)                              # perno
    gcz((0, 0, 0.097), 0.025, 0.012, "steel", 6); gcz((0, 0, -0.097), 0.025, 0.012, "steel", 6)
    for zs in (-1, 1):
        sector(zs * 0.075, 0.012, 0.36, 100, 28, "lgrey")                # settore graduato (si legge da entrambi i lati)
        for k in range(8):                                               # tacche sull'arco, ogni 9 gradi da 100 a 28
            a = math.radians(100 - k * 9.0)
            gb((math.cos(a) * 0.335, math.sin(a) * 0.335, zs * 0.083), (0.05, 0.008, 0.006), "dark", 0.0, (0, -a, 0))
        # arresti a fine corsa: ON verticale, OFF a 57 gradi (la leva cade di 1 rad)
        a = math.radians(33)
        gb((math.cos(a) * 0.33, math.sin(a) * 0.33, zs * 0.083), (0.03, 0.03, 0.02), "red", 0.004)
        a = math.radians(95)
        gb((math.cos(a) * 0.33, math.sin(a) * 0.33, zs * 0.083), (0.03, 0.03, 0.02), "sg", 0.004)
    for k in range(6):                                                   # strisce giallo/nere sul fianco operatore
        gb((-0.182, -0.075, -0.21 + k * 0.084), (0.006, 0.12, 0.042), "yellow" if k % 2 == 0 else "dark")
    gcy((-0.1, 0.03, 0.2), 0.03, 0.025, "sr", 14); gcy((-0.1, 0.03, -0.2), 0.03, 0.025, "sg", 14)       # spie ghierate
    gcy((-0.1, 0.018, 0.2), 0.04, 0.012, "steel", 14); gcy((-0.1, 0.018, -0.2), 0.04, 0.012, "steel", 14)
    for sz in (-1, 1): gcy((0.1, -0.2, sz * 0.12), 0.03, 0.12, "rubber", 10)      # passacavi
    for sx in (-1, 1):
        for sz in (-1, 1): gcy((sx * 0.15, 0.022, sz * 0.22), 0.012, 0.012, "steel", 6)
    done("reactor_breaker")
    # leva
    gcz((0, 0, 0), 0.04, 0.115, "steel", 14)
    gcy((0, 0.22, 0), 0.016, 0.44, "steel", 12)
    gcy((0, 0.13, 0), 0.026, 0.05, "brass", 14)
    gcy((0, 0.335, 0), 0.02, 0.06, "steel", 12)
    gcy((0, 0.46, 0), 0.03, 0.17, "grip", 16)
    for k in range(6): gcy((0, 0.395 + k * 0.026, 0), 0.0345, 0.01, "rubber", 16)
    gsph((0, 0.565, 0), 0.042, "grip")
    done("reactor_breaker_lever")

def front():
    W = 5.0
    gb((-0.03, 0.05, 0), (0.06, 0.1, W + 0.2), "dark", 0.01)             # zoccolo
    gb((-0.012, 0.72, 0), (0.024, 0.02, W + 0.1), "steel", 0.004)       # cornice alta
    for zc in (-1.7, 0.0, 1.7):
        gb((-0.012, 0.43, zc), (0.024, 0.5, 1.5), "plate", 0.008)       # pannello rialzato
        for sy in (-1, 1):
            for sz in (-1, 1): gcx((-0.027, 0.43 + sy * 0.23, zc + sz * 0.72), 0.014, 0.014, "steel", 6)
    # pannello sinistro: 12 spie con ghiera e 6 pulsanti
    cols = ["sg", "sg", "sa", "sa", "sr", "sg"]
    for row, y in enumerate((0.58, 0.46)):
        for i in range(6):
            z = -1.7 - 0.6 + i * 0.24
            gcx((-0.032, y, z), 0.033, 0.016, "steel", 16)
            gcx((-0.044, y, z), 0.022, 0.014, cols[(i + row * 2) % 6], 16)
    for i in range(6):
        z = -1.7 - 0.6 + i * 0.24
        gcx((-0.034, 0.32, z), 0.026, 0.02, "steel", 14)
        gcx((-0.047, 0.32, z), 0.019, 0.016, "yellow" if i % 2 == 0 else "dial", 14)
    gb((-0.03, 0.235, -1.7), (0.006, 0.03, 1.2), "dial", 0.002)         # targhetta
    # pannello centrale: 8 interruttori a levetta in due file, due con protezione, un quadrante con indice
    for row, y in enumerate((0.58, 0.46)):
        for i in range(4):
            z = -0.5 + i * 0.3 - (0.0 if row == 0 else 0.0)
            gcx((-0.03, y, z), 0.022, 0.014, "steel", 6)
            gb((-0.052, y + (0.012 if (i + row) % 2 == 0 else -0.012), z), (0.05, 0.012, 0.012), "steel", 0.003, (0, (0.5 if (i + row) % 2 == 0 else -0.5), 0))
            gsph((-0.078, y + (0.026 if (i + row) % 2 == 0 else -0.026), z), 0.012, "steel")
    for z in (-0.5, 0.4):                                                # protezioni a ribalta
        gb((-0.07, 0.58, z), (0.04, 0.07, 0.1), "red", 0.006)
    gcx((-0.03, 0.30, -0.3), 0.075, 0.02, "dial", 24)                    # quadrante
    gcx((-0.042, 0.30, -0.3), 0.07, 0.004, "dark", 24)
    for k in range(9):
        a = math.radians(-60 + k * 15)
        gb((-0.047, 0.30 + math.cos(a) * 0.058, -0.3 + math.sin(a) * 0.058), (0.004, 0.012, 0.004), "dial", 0.0, (a, 0, 0))
    gb((-0.052, 0.30 + math.cos(0.6) * 0.025, -0.3 + math.sin(0.6) * 0.025), (0.006, 0.05, 0.006), "red", 0.0, (0.6, 0, 0))
    gcx((-0.054, 0.30, -0.3), 0.012, 0.01, "steel", 10)
    gcx((-0.03, 0.30, 0.45), 0.045, 0.02, "dark", 20)                    # selettore a manopola
    gcx((-0.052, 0.30, 0.45), 0.034, 0.03, "dark", 20)
    gb((-0.068, 0.31, 0.45), (0.006, 0.026, 0.008), "dial", 0.0, (0.4, 0, 0))
    # pannello destro: fungo di emergenza con collare giallo, interruttore a chiave, 6 magnetotermici
    gcx((-0.03, 0.50, 1.7 - 0.45), 0.095, 0.02, "yellow", 24)
    gcx((-0.05, 0.50, 1.7 - 0.45), 0.062, 0.03, "dark", 20)
    gcx((-0.075, 0.50, 1.7 - 0.45), 0.052, 0.03, "red", 20)
    gcx((-0.093, 0.50, 1.7 - 0.45), 0.038, 0.012, "red", 20)
    gcx((-0.03, 0.50, 1.7 + 0.1), 0.04, 0.016, "steel", 16)
    gcx((-0.045, 0.50, 1.7 + 0.1), 0.028, 0.02, "dark", 16)
    gb((-0.062, 0.51, 1.7 + 0.1), (0.014, 0.045, 0.012), "brass", 0.003, (0.5, 0, 0))      # chiave
    for i in range(6):
        z = 1.7 - 0.6 + i * 0.075 + (0.0 if i < 3 else 0.0)
        gb((-0.03, 0.30, z + 0.05), (0.03, 0.07, 0.05), "black" if "black" in MATS else "dark", 0.004)
        gb((-0.047, 0.31 if i % 3 else 0.29, z + 0.05), (0.012, 0.035, 0.03), "dial", 0.003)
    gb((-0.03, 0.2, 1.7), (0.006, 0.026, 1.3), "dial", 0.002)
    # canaline laterali e piastrina seriale
    for sz in (-1, 1):
        gcy((-0.03, 0.4, sz * 2.62), 0.025, 0.7, "steel", 10)
    gb((-0.014, 0.12, 1.2), (0.006, 0.05, 0.3), "dial", 0.002)
    done("reactor_console_front")

def status_screen():
    # Cornice dello schermo di stato (apertura 0,96 x 0,26 al centro), cappuccio, staffe verso il pannello basso, 4 viti, 3 spie; origine al centro dello schermo, il frontale guarda -X
    for sy in (-1, 1): gb((-0.01, sy * 0.185, 0), (0.08, 0.09, 1.1), "plate", 0.012)
    for sz in (-1, 1): gb((-0.01, 0, sz * 0.515), (0.08, 0.28, 0.07), "plate", 0.012)
    gb((-0.045, 0.245, 0), (0.05, 0.03, 1.12), "steel", 0.008)           # cappuccio antiriflesso
    gb((0.03, 0, 0), (0.02, 0.28, 1.0), "dark")                           # fondo dietro al vetro
    for sy in (-1, 1):
        for sz in (-1, 1): gcx((-0.054, sy * 0.185, sz * 0.5), 0.011, 0.012, "steel", 6)
    for sz in (-1, 1):
        gb((0.03, -0.31, sz * 0.4), (0.05, 0.25, 0.05), "steel", 0.008)   # staffe fino al pannello basso
    for i, k in enumerate(("sg", "sa", "sr")):
        gcx((-0.054, -0.185, -0.12 + i * 0.12), 0.016, 0.012, k, 12)
    done("reactor_status_screen")

valve(); breaker(); front(); status_screen()
