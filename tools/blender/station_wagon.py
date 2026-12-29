"""dev FN (sostituisce wagon() di props.py): vagone di servizio sovietico fermo alla stazione del reattore, con interno percorribile (porta a due ante sul lato banchina, scale, panche, casse).
X = lunghezza (10 m), Y = larghezza (Blender -Y = +Z nel gioco: lato della porta apribile), Z su; pianale a z 1,02; origine a terra al centro.
Le ante (DoorL, DoorR) restano oggetti separati. Ruote: wheels_mdsc.py. Collisioni: scripts/level/wagon_fit.gd.
Uso: blender -b --python tools/blender/station_wagon.py"""
import bpy, bmesh, math, os
_D = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(_D, "_bh.py")).read(), "bh", "exec"), globals())
BASE = os.path.normpath(os.path.join(_D, "..", "..", "assets", "models", "props"))
for s in [("w_paint", (0.27, 0.33, 0.27), 0.55, 0.3), ("w_band", (0.42, 0.44, 0.36), 0.55, 0.3), ("w_roof", (0.2, 0.21, 0.21), 0.6, 0.4), ("w_inner", (0.5, 0.47, 0.38), 0.85, 0.0),
          ("w_cloth", (0.23, 0.07, 0.05), 0.9, 0.0), ("w_olive", (0.17, 0.2, 0.1), 0.75, 0.2), ("w_paper", (0.6, 0.56, 0.45), 0.95, 0.0), ("w_glass", (0.25, 0.33, 0.36), 0.08, 0.0)]:
    mat(*s)
MATS["w_glass"].node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.28
MATS["w_glass"].surface_render_method = "BLENDED"
L, W, FL, ZT = 10.0, 2.7, 1.02, 2.98
HW = W / 2
WIN = (-3.6, -1.9, 1.9, 3.6)
DW = 1.2
def rivets(y, z, x0, x1, step=0.16, key="steel"):
    x = x0
    while x <= x1:
        cyl((x, y, z), 0.011, 0.014, key, "Y", 6)
        x += step
def leaf(sx, sy):
    """anta della porta: telaio, vetro, maniglia; ritorna la lista dei pezzi"""
    start = len(OBJS)
    y = sy * (HW + 0.005)
    cx = sx * DW / 4
    body = box((cx, y, (FL + ZT) / 2), (DW / 2 - 0.015, 0.045, ZT - FL - 0.03), "w_band", 0.008)
    cut(body, [cutbox((cx, y, 2.38), (0.38, 0.2, 0.66))])
    box((cx, y, 2.38), (0.38, 0.012, 0.66), "w_glass")
    for dz in (-0.34, 0.34): box((cx, y + sy * 0.022, 2.38 + dz), (0.44, 0.02, 0.035), "rubber", 0.006)
    for dx in (-0.205, 0.205): box((cx + dx, y + sy * 0.022, 2.38), (0.035, 0.02, 0.7), "rubber", 0.006)
    for zz in (1.25, 1.62): box((cx, y + sy * 0.026, zz), (0.42, 0.012, 0.05), "steel", 0.004)
    for yy in (sy, -sy):
        cyl((sx * 0.07, y + yy * 0.065, 1.9), 0.016, 0.42, "brass", "Z", 10)
        for dz in (-0.18, 0.18): box((sx * 0.07, y + yy * 0.04, 1.9 + dz), (0.03, 0.05, 0.03), "steel")
    box((sx * 0.01, y, (FL + ZT) / 2), (0.018, 0.055, ZT - FL - 0.04), "rubber")
    return OBJS[start:]
# ---------------------------------------------------------------- fiancate
for sy in (-1, 1):
    for key, yy, th in (("w_paint", sy * (HW - 0.02), 0.04), ("w_inner", sy * (HW - 0.055), 0.03)):
        wall = box((0, yy, (0.92 + ZT) / 2), (L - 0.24, th, ZT - 0.92), key)
        holes = [cutbox((x, yy, 2.4), (1.05, 0.3, 0.72)) for x in WIN]
        holes.append(cutbox((0, yy, (FL + ZT) / 2), (DW, 0.3, ZT - FL)))
        cut(wall, holes)
    y = sy * (HW + 0.004)
    for k, x in enumerate(WIN):
        for dz in (-0.385, 0.385): box((x, y, 2.4 + dz), (1.17, 0.045, 0.055), "rubber", 0.012)
        for dx in (-0.555, 0.555): box((x + dx, y, 2.4), (0.055, 0.045, 0.72), "rubber", 0.012)
        broken = (k == 2 and sy == -1) or (k == 0 and sy == 1)
        if not broken:
            box((x, sy * (HW - 0.035), 2.4), (1.05, 0.008, 0.72), "w_glass")
        else:      # vetro rotto: schegge agli angoli
            for dx, dz, a in ((-0.42, -0.26, 0.7), (0.4, 0.28, 0.9), (0.44, -0.3, -0.8)):
                box((x + dx, sy * (HW - 0.035), 2.4 + dz), (0.3, 0.006, 0.08), "w_glass", 0, ry=a)
        box((x, sy * (HW - 0.03), 2.56), (1.05, 0.028, 0.028), "steel")      # traversa del finestrino a ribalta
        box((x, sy * (HW - 0.085), 1.99), (1.15, 0.06, 0.035), "wood", 0.008)      # davanzale interno
        box((x, sy * (HW + 0.025), 2.83), (1.2, 0.05, 0.025), "steel", 0.006)      # gocciolatoio
    for x0, x1 in ((-L / 2 + 0.12, -DW / 2 - 0.08), (DW / 2 + 0.08, L / 2 - 0.12)):
        cx, ln = (x0 + x1) / 2, x1 - x0
        for z, key, h in ((0.95, "w_roof", 0.09), (1.13, "w_band", 0.05), (1.98, "w_band", 0.06), (2.93, "steel", 0.035)):
            box((cx, sy * (HW + 0.012), z), (ln, 0.024, h), key, 0.006)
        rivets(sy * (HW + 0.014), 1.055, x0 + 0.06, x1)
        rivets(sy * (HW + 0.014), 2.035, x0 + 0.06, x1)
    for x in (-4.82, -4.35, -2.75, -0.95, 0.95, 2.75, 4.35, 4.82):      # montanti sopra la fascia: le scritte sotto restano su lamiera liscia
        box((x, sy * (HW + 0.01), 2.47), (0.06, 0.022, 0.92), "w_paint", 0.006)
        for z in (2.12, 2.32, 2.52, 2.72): cyl((x, sy * (HW + 0.024), z), 0.011, 0.012, "steel", "Y", 6)
    # porta: stipiti, architrave, soglia, maniglie di salita, fanalino
    for dx in (-DW / 2 - 0.035, DW / 2 + 0.035): box((dx, sy * (HW + 0.015), (FL + ZT) / 2), (0.07, 0.06, ZT - FL), "steel", 0.008)
    box((0, sy * (HW + 0.015), ZT + 0.01), (DW + 0.14, 0.06, 0.06), "steel", 0.008)
    box((0, sy * (HW + 0.01), FL - 0.03), (DW + 0.1, 0.12, 0.05), "steel", 0.006)
    for dx in (-0.74, 0.74):
        cyl((dx, sy * (HW + 0.07), 1.85), 0.018, 0.9, "brass", "Z", 10)
        for z in (1.42, 2.28): box((dx, sy * (HW + 0.035), z), (0.035, 0.08, 0.035), "steel")
    box((0.82, sy * (HW + 0.03), 2.6), (0.1, 0.05, 0.14), "dark", 0.01)
    box((0.82, sy * (HW + 0.06), 2.6), (0.06, 0.02, 0.09), "sr", 0.008)
# porta del lato opposto: chiusa
for sx in (-1, 1): leaf(sx, 1)
# ---------------------------------------------------------------- testate con porta di intercomunicazione, soffietto, respingenti
for ex in (-1, 1):
    x = ex * (L / 2 - 0.12)
    wall = box((x, 0, (0.92 + ZT) / 2), (0.08, W, ZT - 0.92), "w_paint")
    box((x + ex * 0.05, 0, 1.96), (0.035, 0.86, 1.86), "w_band", 0.008)
    box((x - ex * 0.05, 0, 1.96), (0.03, 0.86, 1.86), "w_band", 0.008)
    for f in (0.075, -0.07):
        box((x + ex * f, 0, 2.42), (0.02, 0.5, 0.5), "dark", 0.004)
        cyl((x + ex * f * 1.3, -0.3, 1.85), 0.016, 0.22, "brass", "Z", 8)
    for yy in (-0.53, 0.53): box((x + ex * 0.08, yy, 1.96), (0.09, 0.11, 1.98), "rubber", 0.02)
    box((x + ex * 0.08, 0, 2.98), (0.09, 1.17, 0.09), "rubber", 0.02)
    for yy in (-1.05, 1.05):
        for zz in (1.2, 1.5, 1.8, 2.1, 2.4): cyl((x + ex * 0.05, yy, zz), 0.012, 0.016, "steel", "X", 6)
        cyl((ex * (L / 2 + 0.25), yy * 0.86, 0.9), 0.17, 0.07, "steel", "X", 20, 0.01)
        cyl((ex * (L / 2 + 0.1), yy * 0.86, 0.9), 0.055, 0.34, "dark", "X", 10, 0.004)
        box((ex * (L / 2 - 0.02), yy * 0.86, 0.9), (0.14, 0.3, 0.26), "w_roof", 0.012)
        box((ex * (L / 2 - 0.06), yy, 1.25), (0.05, 0.16, 0.14), "sr" if ex < 0 else "lamp", 0.02)
    box((ex * (L / 2 + 0.02), 0, 0.82), (0.45, 0.13, 0.14), "dark", 0.012)
    cyl((ex * (L / 2 + 0.26), 0, 0.82), 0.1, 0.11, "steel", "Z", 14, 0.01)
# ---------------------------------------------------------------- tetto bombato, aeratori, camminamento
roof = prism([(-1.38, 2.97), (-1.3, 3.14), (-1.0, 3.29), (-0.5, 3.38), (0.5, 3.38), (1.0, 3.29), (1.3, 3.14), (1.38, 2.97)], -L / 2 + 0.1, L / 2 - 0.1)
fin(roof, "w_roof", 0.02, False)
for xx in (-3.3, -1.1, 1.1, 3.3):
    cyl((xx, 0, 3.43), 0.22, 0.1, "steel", "Z", 18, 0.012)
    cyl((xx, 0, 3.5), 0.26, 0.035, "w_roof", "Z", 18, 0.008)
for k in range(12):
    x = -4.6 + k * 0.84
    box((x, 0, 3.385), (0.04, 1.0, 0.018), "steel")
    for yy in (-1.15, 1.15): box((x, yy, 3.23), (0.035, 0.34, 0.02), "w_roof", 0, ry=0)
for sy in (-1, 1): box((0, sy * 1.37, 2.99), (L - 0.3, 0.05, 0.05), "steel", 0.008)
# ---------------------------------------------------------------- telaio, carrelli, cassoni sotto il pianale
box((0, 0, 0.9), (L, W - 0.2, 0.1), "w_roof", 0.01)
for sy in (-1, 1): box((0, sy * 0.62, 0.8), (L - 0.4, 0.1, 0.14), "dark", 0.008)
for bx in (-3.3, 3.3):
    for sy in (-1, 1):
        box((bx, sy * 0.89, 0.62), (2.5, 0.13, 0.16), "dark", 0.012)
        for ax in (-0.9, 0.9):
            box((bx + ax, sy * 0.89, 0.5), (0.26, 0.16, 0.22), "w_roof", 0.02)
            cyl((bx + ax, sy * 0.98, 0.45), 0.075, 0.05, "steel", "Y", 12, 0.005)
        for sx in (-0.34, 0.34):
            for k in range(5): cyl((bx + sx, sy * 0.89, 0.71 + k * 0.035), 0.08, 0.018, "steel", "Z", 12)
        for k in range(3): box((bx, sy * 0.99, 0.56 + k * 0.022), (0.9 - k * 0.16, 0.035, 0.018), "steel")
    box((bx, 0, 0.66), (0.38, 1.6, 0.12), "dark", 0.012)
    cyl((bx, 0, 0.76), 0.14, 0.14, "steel", "Z", 14, 0.01)
for xx in (-1.15, 0.0):
    cyl((xx, 0.5, 0.62), 0.19, 0.95, "w_roof", "X", 16, 0.015)
    for d in (-0.3, 0.3): cyl((xx + d, 0.5, 0.62), 0.198, 0.04, "steel", "X", 16)
box((0.3, -0.62, 0.64), (1.3, 0.55, 0.34), "w_olive", 0.02)
box((0.3, -0.9, 0.64), (1.15, 0.03, 0.26), "w_roof", 0.008)
box((-1.05, -0.7, 0.66), (0.65, 0.4, 0.28), "dark", 0.02)
for k in range(5): box((-1.28 + k * 0.115, -0.91, 0.66), (0.045, 0.02, 0.2), "steel")
# ---------------------------------------------------------------- scala d'accesso (lato banchina = -Y)
RUN, N = 0.92, 6
for k in range(N - 1):
    z = FL * (k + 1) / N
    y = -HW - RUN + (k + 0.5) * RUN / N
    box((0, y, z - 0.02), (1.3, RUN / N - 0.02, 0.04), "w_roof", 0.006)
    box((0, y - RUN / N * 0.5 + 0.03, z + 0.003), (1.3, 0.035, 0.012), "yellow")
ang = math.atan2(FL, RUN)
for sx in (-1, 1):
    o = box((0, 0, 0), (0.06, math.hypot(RUN, FL), 0.16), "dark", add=False)
    o.location = (sx * 0.68, -HW - RUN / 2, FL / 2 - 0.04)
    o.rotation_euler = (ang, 0, 0)
    fin(o, "dark", 0.008)
    for f in (0.1, 0.9):
        y = -HW - RUN + RUN * f
        cyl((sx * 0.72, y, FL * f + 0.45), 0.022, 0.92, "steel", "Z", 8)
    o = box((0, 0, 0), (0.04, math.hypot(RUN, FL) * 0.82, 0.04), "yellow", add=False)
    o.location = (sx * 0.72, -HW - RUN / 2, FL / 2 + 0.9)
    o.rotation_euler = (ang, 0, 0)
    fin(o, "yellow", 0.008)
# ---------------------------------------------------------------- interno
box((0, 0, FL - 0.03), (L - 0.3, W - 0.12, 0.06), "wood")
for k in range(9): box((0, -1.1 + k * 0.275, FL + 0.001), (L - 0.34, 0.012, 0.003), "dark")
box((0, 0, FL + 0.003), (1.15, W - 0.2, 0.005), "w_roof")      # lamiera zigrinata all'ingresso
for k in range(8): box((-0.42 + k * 0.12, 0, FL + 0.007), (0.02, W - 0.3, 0.003), "steel")
for xx in (-3.3, 0.0, 3.3):
    box((xx, 0, 2.955), (0.9, 0.22, 0.04), "w_roof", 0.008)
    box((xx, 0, 2.93), (0.78, 0.14, 0.02), "led", 0.006)
cyl((0, 0.55, 2.86), 0.014, L - 0.5, "steel", "X", 8); cyl((0, -0.55, 2.86), 0.014, L - 0.5, "steel", "X", 8)
# zona equipaggio (x < 0): panche con schienale e tavolino
for sy in (-1, 1):
    for bx in (-3.75, -1.85):
        box((bx, sy * 1.0, FL + 0.42), (1.65, 0.46, 0.1), "w_cloth", 0.035)
        box((bx, sy * 1.22, FL + 0.82), (1.65, 0.08, 0.5), "w_cloth", 0.03)
        for k in range(1, 4): box((bx - 0.825 + k * 0.41, sy * 1.175, FL + 0.82), (0.012, 0.012, 0.48), "dark")
        for dx in (-0.75, 0.75):
            box((bx + dx, sy * 1.0, FL + 0.18), (0.05, 0.42, 0.36), "dark", 0.01)
            cyl((bx + dx * 1.07, sy * 0.78, FL + 0.95), 0.018, 1.9, "steel", "Z", 8)
box((-2.8, 0.93, FL + 0.74), (0.5, 0.62, 0.04), "wood", 0.01)
cyl((-2.8, 1.05, FL + 0.36), 0.03, 0.72, "steel", "Z", 8)
for x, y in ((-2.9, 0.8), (-2.72, 1.02)):
    cyl((x, y, FL + 0.82), 0.035, 0.11, "steel", "Z", 10, 0.004)
box((-2.78, 0.76, FL + 0.765), (0.24, 0.17, 0.006), "w_paper", 0, rz=0.4)
# valigie, zaino, giornali
box((-4.35, 1.0, FL + 0.6), (0.34, 0.4, 0.24), "leather", 0.04)
box((-1.35, -1.0, FL + 0.58), (0.5, 0.36, 0.2), "w_olive", 0.07)
box((-3.6, -0.55, FL + 0.11), (0.62, 0.4, 0.2), "leather", 0.035, rz=0.55)
box((-3.6, -0.55, FL + 0.22), (0.3, 0.03, 0.03), "brass", 0.005, rz=0.55)
for k in range(9):
    box((-4.2 + k * 0.45 + (k % 3) * 0.07, -0.35 + (k * 7 % 5) * 0.17, FL + 0.012 + k * 0.0006), (0.22, 0.3, 0.002), "w_paper", 0, rz=k * 1.3)
# zona materiali (x > 0): casse, rastrelliera, mappa, estintore, bidone
def crate(c, s, rz=0.0):
    box(c, s, "w_olive", 0.015, rz=rz)
    for dz in (-s[2] / 2 + 0.03, s[2] / 2 - 0.03): box((c[0], c[1], c[2] + dz), (s[0] + 0.014, s[1] + 0.014, 0.035), "dark", 0.004, rz=rz)
    box((c[0], c[1], c[2]), (s[0] * 0.25, s[1] + 0.02, 0.05), "steel", 0.004, rz=rz)
crate((3.4, 0.82, FL + 0.265), (0.95, 0.56, 0.53))      # piano libero a z 1,55: posto dell'arma
crate((4.45, 0.9, FL + 0.22), (0.6, 0.6, 0.44))
crate((4.45, 0.9, FL + 0.62), (0.56, 0.5, 0.36), 0.12)
crate((4.3, -0.85, FL + 0.25), (0.9, 0.6, 0.5), -0.08)
crate((3.4, -0.95, FL + 0.19), (0.7, 0.45, 0.38), 0.1)
crate((4.4, -0.8, FL + 0.68), (0.55, 0.4, 0.34), 0.2)
for k, x in enumerate((1.35, 1.6, 1.85)):
    cyl((x, -1.12, FL + 0.42), 0.085, 0.84, "w_roof" if k != 1 else "w_olive", "Z", 14, 0.012)
    cyl((x, -1.12, FL + 0.88), 0.035, 0.09, "brass", "Z", 8)
box((1.6, -1.02, FL + 0.55), (0.68, 0.03, 0.05), "yellow", 0.004)
cyl((1.1, 1.15, FL + 0.3), 0.09, 0.56, "red", "Z", 14, 0.02); cyl((1.1, 1.15, FL + 0.62), 0.03, 0.08, "dark", "Z", 8)
box((4.74, 0.0, 2.25), (0.02, 0.8, 0.6), "w_paper", 0)      # cartina sulla testata
for k in range(5): box((4.727, -0.28 + k * 0.14, 2.25 + (k % 3 - 1) * 0.12), (0.004, 0.16, 0.012), "red" if k % 2 else "dark")
for dz in (-0.31, 0.31): box((4.735, 0, 2.25 + dz), (0.03, 0.86, 0.035), "wood", 0.006)
for z in (1.75, 2.15):      # mensola portafucili (vuota) sopra la cassa dell'arma
    box((3.4, 1.22, z), (1.3, 0.08, 0.05), "wood", 0.008)
    for k in range(5): box((2.9 + k * 0.25, 1.17, z + 0.045), (0.035, 0.07, 0.05), "steel")
# ---------------------------------------------------------------- ante apribili ed esportazione
for sx, nm in ((-1, "DoorL"), (1, "DoorR")):
    parts = [o for o in leaf(sx, -1) if o.name in bpy.data.objects]
    for o in parts: OBJS.remove(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    bpy.context.active_object.name = nm
export("wagon")
