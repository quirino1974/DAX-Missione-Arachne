"""Telaio del contenitore stagno da laboratorio (pista C): angolari gialli, base e testata in lamiera, bulloni, volantino, manometro, maniglie, targa.
blender -b --python pinktank_pc.py -- q=alta|media [size=512]. Dimensioni come il vecchio telaio di _pink_tank (sc=0,62): vetro e fluido restano dentro, nel codice. Fronte verso -Y (Godot +Z). Origine a terra al centro."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_yel(c): return _mat_out(c, (0.62, 0.46, 0.04), (0.42, 0.40, 0.38), 0.55, (0.0, 0.85), 0.0, 1, 0.8, 0.25, dirt=(0.06, 0.05, 0.02), dirt_a=0.6, scr=0.5)
def mat_red(c): return _mat_out(c, (0.45, 0.03, 0.025), (0.4, 0.38, 0.36), 0.45, (0.0, 0.8), 0.0, 1, 0.5, 0.15, scr=0.3)
MATLIB.update({"yel": mat_yel, "red": mat_red})
reset()
K = Kit("pink_tank_pc", ["yel", "steel_dull", "black", "red", "steel", "brass"])
sc = 0.62; hw = 0.5 * sc; top = 0.04 + sc
S = sc + 0.1
K.box((0, 0, 0.03), (S, S, 0.06), "steel_dull", bev=0.006)                       # base
K.box((0, 0, 0.075), (sc, sc, 0.03), "black", bev=0.003)                          # vasca di fondo
for sx in (-1, 1):
    for sy in (-1, 1):
        K.box((sx * (hw + 0.03), sy * (hw + 0.03), 0.0), (0.07, 0.07, 0.014), "black", bev=0.003)   # piedini
        # angolare ad L giallo
        x, y = sx * hw, sy * hw
        K.box((x, y, 0.04 + sc / 2), (0.045, 0.045, sc), "yel", bev=0.004)
        K.box((x + sx * 0.02, y, 0.04 + sc / 2), (0.006, 0.07, sc), "yel", bev=0.002)
        for zz in (0.12, top - 0.1):                                              # piastre d'angolo imbullonate
            K.box((x + sx * 0.026, y + sy * 0.0, zz), (0.006, 0.075, 0.06), "steel_dull", bev=0.002)
            for dy in (-0.022, 0.022): K.screw((x + sx * 0.03, y + dy, zz), (sx, 0, 0), 0.006, "steel")
        K.box((x + sx * 0.03, y + sy * 0.0, 0.04 + sc / 2), (0.006, 0.02, 0.006), "black") if False else None
K.box((0, 0, top + 0.035), (S, S, 0.07), "yel", bev=0.008, seg=2)                 # testata
K.box((0, 0, top - 0.005), (sc, sc, 0.02), "black", bev=0.002)                    # guarnizione
for k in range(8):
    a = k * math.tau / 8
    x, y = math.cos(a) * hw * 0.82, math.sin(a) * hw * 0.82
    K.cyl((x, y, top + 0.075), 0.018, 0.014, "steel", "Z", 6, bev=0.0015)         # bulloni esagonali
    K.cyl((x, y, top + 0.0705), 0.026, 0.002, "steel_dull", "Z", 16, bev=0.0004)  # rondella
# valvola centrale con volantino
K.cyl((0, 0, top + 0.115), 0.04, 0.09, "steel", "Z", 20, bev=0.004)
K.cyl((0, 0, top + 0.165), 0.052, 0.012, "steel_dull", "Z", 20, bev=0.002)
K.rod((0, 0, top + 0.16), (0, 0, top + 0.215), 0.007, "steel", 10)
K.torus((0, 0, top + 0.21), 0.072, 0.0065, "red", "Z", 28, 10)
for k in range(4):
    a = k * math.pi / 2 + 0.3
    K.rod((0, 0, top + 0.21), (math.cos(a) * 0.072, math.sin(a) * 0.072, top + 0.21), 0.0045, "red", 8)
K.cyl((0, 0, top + 0.226), 0.012, 0.012, "steel", "Z", 10, bev=0.001)
# manometro sul lato anteriore della testata (fronte -Y)
gy = -S / 2 - 0.005
K.cyl((0.2, gy, top + 0.035), 0.036, 0.022, "steel", "Y", 24, bev=0.003)
K.cyl((0.2, gy - 0.012, top + 0.035), 0.03, 0.004, "brass", "Y", 24, bev=0.0006)
K.torus((0.2, gy - 0.014, top + 0.035), 0.033, 0.0035, "steel", "Y", 24, 8)
K.rod((0.2, gy - 0.016, top + 0.035), (0.215, gy - 0.016, top + 0.052), 0.0014, "black", 6)
# maniglie di trasporto sui lati (staffa a U)
for sx in (-1, 1):
    x = sx * (S / 2 + 0.012)
    for yy in (-0.12, 0.12):
        K.rod((sx * S / 2, yy, top + 0.035), (x + sx * 0.03, yy, top + 0.035), 0.009, "steel", 10)
    K.rod((x + sx * 0.03, -0.12, top + 0.035), (x + sx * 0.03, 0.12, top + 0.035), 0.009, "steel", 10)
# targa frontale con bande di pericolo, viti, targhetta
K.box((0, -hw - 0.062, 0.16), (0.27, 0.008, 0.095), "black", bev=0.002)
for k in range(9):
    K.box((-0.12 + k * 0.03, -hw - 0.0675, 0.16), (0.013, 0.002, 0.08), "yel", rot=(0, 0.6, 0), bev=0.0004)
for sx in (-1, 1):
    for sz in (-1, 1): K.screw((sx * 0.12, -hw - 0.066, 0.16 + sz * 0.04), (0, -1, 0), 0.0042, "steel")
# valvola di scarico bassa sul lato destro
K.cyl((S / 2 + 0.03, 0, 0.032), 0.016, 0.06, "steel", "X", 14, bev=0.002)
K.cyl((S / 2 + 0.07, 0, 0.032), 0.012, 0.035, "steel_dull", "X", 12, bev=0.002)
K.torus((S / 2 + 0.06, 0, 0.032), 0.033, 0.0045, "red", "X", 20, 8)
go(K, "pink_tank_pc")
