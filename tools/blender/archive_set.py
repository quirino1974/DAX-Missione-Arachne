"""Archivio (ufficio 4, convoy.gd _side_room kind 3): archive_shelf_0..2 = scaffale grigio 0,98 x 2,0 x 0,35 m con montanti forati, schiena, 5 ripiani rinforzati, raccoglitori con dorso e etichetta,
scatole d'archivio con etichetta, pile di carte legate, scatola in cima; archive_cart = carrello a due piani con ruote, maniglione e tre scatoloni; archive_boxes_0/1 = pile di scatole a terra.
Origine al centro a terra, fronte verso +Z Godot (-Y Blender).
blender --background --python tools/blender/archive_set.py"""
import os, random
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
for n, c in (("grey", (0.32, 0.34, 0.35)), ("white", (0.82, 0.83, 0.82)), ("paper", (0.72, 0.69, 0.6)), ("sand", (0.55, 0.47, 0.3)), ("green", (0.12, 0.3, 0.15)),
             ("blue", (0.1, 0.2, 0.45)), ("red", (0.45, 0.06, 0.05)), ("khaki2", (0.5, 0.42, 0.26))):
    mat(n, c, 0.8, 0.0)
mat("grey", (0.32, 0.34, 0.35), 0.55, 0.3)
def P(x, y, z): return (x, -z, y)
def S(x, y, z): return (x, z, y)
def B(c, s, key, bev=0.0, yaw=0.0): return box(P(*c), S(*s), key, bev, 0.0, yaw)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
SPINE = ["khaki", "red", "green", "blue", "dark", "paper", "sand", "olive", "rust", "white"]
def shelf(seed, topbox):
    rnd = random.Random(seed)
    for sx in (-0.48, 0.48):
        B((sx, 1.0, 0.0), (0.03, 2.0, 0.35), "grey", 0.004)
        for hy in range(8):
            B((sx + (0.0155 if sx < 0 else -0.0155), 0.3 + hy * 0.22, 0.176), (0.004, 0.05, 0.004), "dark")
        B((sx, 0.015, 0.0), (0.06, 0.03, 0.4), "dark", 0.004)
    B((0.0, 1.0, -0.17), (0.94, 2.0, 0.02), "dark")
    B((0.0, 1.0, -0.15), (0.94, 0.03, 0.02), "grey"); B((0.0, 0.5, -0.15), (0.94, 0.03, 0.02), "grey")
    for sh in range(5):
        by = 0.07 + sh * 0.4
        B((0.0, by, 0.0), (0.94, 0.025, 0.34), "steel", 0.003)
        B((0.0, by + 0.0125, 0.165), (0.94, 0.03, 0.01), "steel", 0.002)
        B((0.0, by - 0.02, 0.15), (0.94, 0.02, 0.025), "grey")
        xx = -0.43
        mode = rnd.randrange(3)
        while xx < 0.40:
            if mode == 0:
                wb = 0.05 + rnd.random() * 0.04; hb = 0.24 + rnd.random() * 0.1
                key = SPINE[rnd.randrange(len(SPINE))]
                B((xx + wb / 2, by + 0.0125 + hb / 2, 0.0), (wb, hb, 0.27), key, 0.003)
                B((xx + wb / 2, by + 0.0125 + hb * 0.6, 0.137), (wb * 0.7, 0.05, 0.004), "white")
                B((xx + wb / 2, by + 0.0125 + hb * 0.2, 0.137), (wb * 0.5, 0.012, 0.004), "dark")
                xx += wb + 0.004
            elif mode == 1:
                wc = 0.22
                B((xx + wc / 2, by + 0.0125 + 0.15, 0.0), (wc, 0.30, 0.3), "khaki2", 0.006)
                B((xx + wc / 2, by + 0.0125 + 0.2, 0.152), (0.12, 0.07, 0.004), "white")
                B((xx + wc / 2, by + 0.0125 + 0.12, 0.152), (0.1, 0.045, 0.01), "dark", 0.003)
                B((xx + wc / 2, by + 0.0125 + 0.30, 0.0), (wc + 0.01, 0.012, 0.31), "khaki2", 0.003)
                xx += wc + 0.015
            else:
                wp = 0.3; hp = 0.12 + rnd.random() * 0.08
                B((xx + wp / 2, by + 0.0125 + hp / 2, 0.0), (wp, hp, 0.28), "paper", 0.004)
                B((xx + wp / 2, by + 0.0125 + hp / 2, 0.0), (0.012, hp + 0.008, 0.29), "dark")
                xx += wp + 0.02
    if topbox:
        B((0.0, 2.0 + 0.16, 0.0), (0.7, 0.32, 0.3), "khaki2", 0.008, rnd.uniform(-0.2, 0.2))
        B((0.0, 2.0 + 0.32, 0.0), (0.72, 0.012, 0.32), "khaki2", 0.003, 0.0)
for i in range(3):
    shelf(4004 + i * 17, i != 1)
    done("archive_shelf_%d" % i)
# carrello a due piani
B((0, 0.35, 0), (0.9, 0.04, 0.5), "steel", 0.005); B((0, 0.14, 0), (0.86, 0.025, 0.46), "steel", 0.004)
for lx in (-0.4, 0.4):
    for lz in (-0.2, 0.2):
        B((lx, 0.18, lz), (0.04, 0.36, 0.04), "dark", 0.004)
        cyl(P(lx, 0.04, lz), 0.04, 0.03, "rubber", 'X', 12)
        B((lx, 0.075, lz), (0.04, 0.05, 0.05), "steel", 0.003)
B((-0.46, 0.78, 0), (0.03, 0.04, 0.5), "steel", 0.004)
for lz in (-0.2, 0.2):
    B((-0.46, 0.57, lz), (0.03, 0.46, 0.03), "steel", 0.004)
for q in range(3):
    B((q * 0.28 - 0.28, 0.54, 0.0), (0.26, 0.34, 0.4), "khaki2", 0.008)
    B((q * 0.28 - 0.28, 0.72, 0.0), (0.27, 0.012, 0.41), "khaki2", 0.003)
B((0.0, 0.2, 0.0), (0.4, 0.12, 0.3), "khaki2", 0.006)
done("archive_cart")
# pile di scatole a terra
for v in range(2):
    for lv in range(2 - v):
        B((0, 0.14 + lv * 0.28, 0), (0.45, 0.28, 0.35), "khaki2", 0.008, 0.3 * lv + v)
        B((0, 0.28 + lv * 0.28, 0), (0.47, 0.012, 0.37), "khaki2", 0.003, 0.3 * lv + v)
        B((0, 0.16 + lv * 0.28, 0.18), (0.18, 0.07, 0.01), "white", 0.0, 0.3 * lv + v)
    done("archive_boxes_%d" % v)
