"""Attrezzature stoccate nella stazione dei laboratori (righe 350/351, sostituiscono box e cilindri di _station_storage): pila di casse militari, scaffale con scatole e taniche,
due bobine di cavo, pallet con sacchi, casse mediche. Fronte verso +Y di Blender (-Z Godot, verso i binari). blender --background --python tools/blender/station_storage.py"""
import os, random
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("sand", (0.55, 0.48, 0.33), 0.95, 0.0); mat("white", (0.78, 0.78, 0.74), 0.7, 0.0); mat("orange", (0.7, 0.27, 0.04), 0.6, 0.1); mat("grey", (0.3, 0.31, 0.32), 0.6, 0.4)
mat("rope", (0.55, 0.45, 0.28), 0.9, 0.0)
rnd = random.Random(7)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def crate(cx, cy, cz, w, d, h, key, stripe=None):
    """cassa a doghe con coperchio, cantonali, fermi e maniglie a corda; fronte +Y"""
    box((cx, cy, cz + h / 2), (w, d, h - 0.04), key, 0.012)
    box((cx, cy, cz + h - 0.02), (w + 0.03, d + 0.03, 0.04), key, 0.01)                   # coperchio sporgente
    for sx in (-1, 1):
        box((cx + sx * (w / 2 - 0.03), cy, cz + h / 2), (0.06, d + 0.02, h), "dark", 0.004)  # cantonali
        box((cx + sx * (w / 2 - 0.12), cy + d / 2 + 0.012, cz + h * 0.5), (0.05, 0.012, h * 0.85), "steel", 0.002)  # fascia
        box((cx + sx * (w * 0.18), cy + d / 2 + 0.018, cz + h - 0.07), (0.06, 0.025, 0.04), "steel", 0.003)          # fermo
    for k in range(3):
        box((cx, cy + d / 2 + 0.003, cz + 0.1 + k * (h - 0.2) / 2.0), (w - 0.14, 0.006, 0.012), "dark")             # giunti doghe
    box((cx, cy + d / 2 + 0.01, cz + h * 0.5), (w * 0.3, 0.012, h * 0.28), "dark")                                   # riquadro stencil
    for sx in (-1, 1):
        cyl((cx + sx * (w / 2 + 0.005), cy, cz + h * 0.62), 0.02, 0.1, "rope", 'X', 8)
    if stripe: box((cx, cy + d / 2 + 0.004, cz + h * 0.22), (w - 0.2, 0.01, 0.025), stripe)
def build_crates():
    for k in range(2): crate(0, 0, k * 0.6, 1.2, 0.6, 0.58, "olive", "yellow")
    done("stor_crates")
def build_shelf():
    for sx in (-0.9, 0.9):
        box((sx, 0, 0.95), (0.05, 0.5, 1.9), "steel", 0.004)
        box((sx, 0, 0.95), (0.05, 0.52, 0.04), "steel")
    for sy in (0.1, 0.7, 1.3, 1.9):
        box((0, 0, sy), (1.85, 0.5, 0.035), "steel", 0.004)
        box((0, 0.25, sy - 0.03), (1.85, 0.02, 0.05), "steel", 0.003)
    for k, kk in enumerate(("khaki", "olive", "sand", "grey")):
        box((-0.6 + k * 0.4, 0.0, 0.3), (0.34, 0.4, 0.3), kk, 0.01)
        box((-0.6 + k * 0.4, 0.2, 0.3), (0.2, 0.004, 0.08), "white")
        box((-0.6 + k * 0.4, 0.0, 0.9), (0.3, 0.36, 0.34), ("olive", "khaki", "grey", "olive")[k], 0.01)
    for k in range(3):                                                         # taniche arancio/ruggine con tappo e maniglia
        c = (-0.5 + k * 0.5, 0.0, 1.5)
        key = "orange" if k != 1 else "rust"
        box((c[0], c[1], c[2] + 0.18), (0.28, 0.2, 0.36), key, 0.03)
        cyl((c[0] + 0.07, c[1], c[2] + 0.4), 0.03, 0.05, "dark", 'Z', 10)
        box((c[0] - 0.06, c[1], c[2] + 0.4), (0.1, 0.03, 0.04), key, 0.01)
        box((c[0], c[1] + 0.101, c[2] + 0.18), (0.18, 0.004, 0.12), "dark")
    done("stor_shelf")
def build_reels():
    for k in range(2):
        rx = k * 1.15
        for fy in (0.0, 0.3):
            cyl((rx, 0.15 - fy + 0.0, 0.45), 0.45, 0.05, "wood", 'Y', 24)
            cyl((rx, 0.15 - fy, 0.45), 0.43, 0.02, "dark", 'Y', 24) if False else None
        cyl((rx, 0.0, 0.45), 0.3, 0.3, "dark", 'Y', 20)                         # cavo avvolto
        for r in (0.26, 0.2):
            cyl((rx, 0.0, 0.45), r, 0.31, "rubber", 'Y', 20)
        cyl((rx, 0.0, 0.45), 0.07, 0.44, "steel", 'Y', 10)
        for a in range(8):                                                     # bulloni sulla flangia
            ang = a * math.pi / 4
            cyl((rx + math.cos(ang) * 0.36, 0.178, 0.45 + math.sin(ang) * 0.36), 0.012, 0.012, "steel", 'Y', 6)
        box((rx + 0.1, 0.14, 0.05), (0.04, 0.5, 0.03), "wood")                    # pattini
        box((rx - 0.1, 0.14, 0.05), (0.04, 0.5, 0.03), "wood")
    # capo libero che esce dalla prima bobina e appoggia a terra
    cyl((0.3, 0.2, 0.02), 0.012, 0.5, "dark", 'Y', 6)
    done("stor_reels")
def build_pallet():
    box((0, 0, 0.07), (1.2, 0.9, 0.05), "wood", 0.004)
    for k in range(3):
        box((-0.5 + k * 0.5, 0, 0.0 + 0.025), (0.1, 0.9, 0.05), "wood", 0.003)
        box((-0.45 + k * 0.45, 0, 0.1), (0.1, 0.9, 0.02), "wood")
    for lvl in range(3):
        for k in range(2):
            sx = -0.3 + k * 0.6 + rnd.uniform(-0.02, 0.02)
            key = ("sand", "khaki", "sand")[(lvl + k) % 3]
            box((sx, 0.0, 0.26 + lvl * 0.24), (0.55, 0.8, 0.22), key, 0.06, 0.0, rnd.uniform(-0.05, 0.05))   # sacco pieno, bordi arrotondati
            box((sx, 0.34, 0.26 + lvl * 0.24 + 0.06), (0.4, 0.04, 0.02), "dark")                              # cucitura
    box((0.0, 0.0, 0.78), (1.18, 0.88, 0.006), "dark")                                                            # telo di fissaggio
    for sx in (-0.35, 0.35): box((sx, 0.0, 0.5), (0.03, 0.92, 0.5), "dark") if False else None
    for sx in (-0.4, 0.4):
        box((sx, 0.45, 0.45), (0.025, 0.012, 0.7), "rope")                                                          # reggette
    done("stor_pallet")
def build_med():
    crate(0, 0, 0, 0.85, 0.5, 0.5, "white")
    box((0, 0.255, 0.25), (0.5, 0.004, 0.12), "red"); box((0, 0.257, 0.25), (0.12, 0.005, 0.34), "red")   # croce rossa
    crate(1.0, 0, 0, 0.85, 0.5, 0.5, "olive")
    box((1.0, 0.255, 0.25), (0.7, 0.012, 0.04), "dark")
    done("stor_med")
for f in (build_crates, build_shelf, build_reels, build_pallet, build_med): f()
