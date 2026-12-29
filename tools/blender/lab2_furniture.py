"""Arredi del laboratorio 2 (righe 350/351): isola centrale (armadi con ante e maniglie, piano nero con bordo, 2 microscopi, rastrelliere con provette, becher, rubinetti) e cappa chimica a vetri
con anta scorrevole, plafoniera, piano di lavoro con lavello e condotto. Isola: asse lungo = Y di Blender (Z Godot). Cappa: fronte verso -Y (con yaw -PI/2 guarda -X Godot), asse lungo = X.
blender --background --python tools/blender/lab2_furniture.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("lgrey", (0.62, 0.64, 0.64), 0.5, 0.2); mat("white", (0.82, 0.83, 0.82), 0.4, 0.1); mat("glass", (0.5, 0.7, 0.75), 0.08, 0.0)
mat("green", (0.1, 0.5, 0.2), 0.3, 0.0); mat("grey", (0.32, 0.34, 0.35), 0.55, 0.3)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def island():
    L = 3.4
    box((0, 0, 0.43), (1.3, L, 0.86), "lgrey", 0.012)
    box((0, 0, 0.04), (1.2, L - 0.1, 0.08), "dark")
    box((0, 0, 0.92), (1.45, 3.55, 0.05), "dark", 0.012)                            # piano con sporgenza
    for sx in (-1, 1):
        for k in range(6):                                                           # ante e cassetti sui due lati lunghi
            y = -L / 2 + 0.3 + k * 0.56
            box((sx * 0.652, y, 0.45), (0.012, 0.52, 0.72), "grey", 0.006)
            box((sx * 0.662, y, 0.7), (0.014, 0.18, 0.025), "steel", 0.004)
    for k in range(2):                                                               # microscopi
        mz = -0.9 + k * 1.8
        mz = -mz
        box((0, mz, 0.97), (0.26, 0.22, 0.04), "dark", 0.006)
        cyl((0, mz - 0.04, 1.15), 0.03, 0.36, "dark", 'Z', 10)
        box((0, mz + 0.0, 1.32), (0.07, 0.2, 0.06), "dark", 0.008, 0.5)
        cyl((-0.06, mz + 0.02, 1.1), 0.025, 0.14, "steel", 'X', 8)
        box((0, mz, 1.05), (0.16, 0.12, 0.012), "steel")
    for k in range(6):
        y = -(-1.4 + k * 0.5)
        box((0.35, y, 0.96), (0.3, 0.14, 0.03), "steel", 0.004)
        cyl((0.35, y - 0.0, 1.03), 0.012, 0.1, ["glass", "green", "glass", "red", "glass", "green"][k], 'Z', 8)
        cyl((-0.4, y, 0.99), 0.05, 0.1, "glass", 'Z', 12)
    cyl((0.55, 1.45, 1.05), 0.012, 0.2, "chrome", 'Z', 8) if False else None
    done("lab2_island")
def hood():
    L = 2.6
    box((0, 0, 0.45), (L, 0.9, 0.9), "white", 0.012)                                 # base
    box((0, 0.0, 0.93), (L + 0.05, 0.95, 0.05), "dark", 0.01)                         # piano
    for k in range(5):
        box((-L / 2 + 0.26 + k * 0.52, -0.452, 0.45), (0.48, 0.01, 0.8), "lgrey", 0.005)
        box((-L / 2 + 0.26 + k * 0.52, -0.46, 0.72), (0.14, 0.012, 0.02), "steel")
    box((0, 0.1, 2.4), (L, 0.7, 1.2), "white", 0.012)                                # cassone superiore
    box((0, 0.1, 3.0), (L + 0.04, 0.74, 0.04), "lgrey", 0.006)
    box((0, -0.29, 1.65), (2.4, 0.03, 0.9), "glass", 0.0)                             # vetro a ghigliottina
    for k in range(4):
        box((-1.2 + k * 0.8, -0.3, 1.65), (0.04, 0.05, 0.94), "steel", 0.004)        # montanti
    box((0, -0.3, 2.13), (2.46, 0.05, 0.05), "steel", 0.004)
    box((0, -0.3, 1.17), (2.46, 0.05, 0.05), "steel", 0.004)
    box((0.4, -0.33, 1.3), (0.5, 0.03, 0.03), "dark", 0.006)                         # maniglia
    box((0, -0.35, 2.3), (0.8, 0.012, 0.18), "dark")                                  # targa
    box((0, -0.3, 2.25), (2.3, 0.02, 0.2), "grey")                                    # frontalino
    cyl((0, 0.2, 3.25), 0.25, 0.5, "steel", 'Z', 14)                                  # condotto
    box((0, 0.2, 3.52), (0.7, 0.7, 0.04), "steel")
    box((-0.8, -0.1, 0.96), (0.4, 0.3, 0.04), "steel", 0.006)                         # lavello
    cyl((-0.8, 0.05, 1.1), 0.014, 0.3, "chrome", 'Z', 8) if False else None
    cyl((-0.8, 0.05, 1.12), 0.014, 0.3, "steel", 'Z', 8)
    cyl((-0.8, -0.04, 1.25), 0.012, 0.18, "steel", 'Y', 8)
    for k in range(3):                                                                # rubinetti del gas
        cyl((0.2 + k * 0.2, -0.22, 1.0), 0.015, 0.06, "red", 'Z', 8)
        cyl((0.2 + k * 0.2, -0.26, 1.03), 0.008, 0.08, "steel", 'Y', 6)
    done("lab2_hood")
island(); hood()
