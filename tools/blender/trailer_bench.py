"""Banco da laboratorio del container campioni con strumenti (righe 350/351) e ecografo su carrello: banco con piano grigio e ripiano basso su fiancate in acciaio, due microscopi (base, braccio, oculari, obiettivi,
manopole), portaprovette con sei provette e tappi colorati, centrifuga con coperchio. Banco: asse lungo = Y di Blender (Z Godot), oculari verso -X. Ecografo: fronte verso -Y.
blender --background --python tools/blender/trailer_bench.py"""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.32, 0.34, 0.35), 0.55, 0.3); mat("lgrey", (0.62, 0.64, 0.64), 0.5, 0.2); mat("white", (0.82, 0.83, 0.82), 0.4, 0.1)
mat("tube", (0.7, 0.8, 0.82), 0.1, 0.0); mat("blue", (0.08, 0.22, 0.6), 0.55, 0.0); mat("green", (0.1, 0.5, 0.2), 0.5, 0.0); mat("orange", (0.75, 0.3, 0.04), 0.55, 0.0)
mat("screen", (0.0, 0.0, 0.0), 0.4, 0.0, (0.2, 0.55, 1.0), 1.6)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def bench():
    box((0, 0, 0.82), (0.5, 2.4, 0.05), "grey", 0.01)
    box((-0.25, 0, 0.855), (0.012, 2.4, 0.04), "grey", 0.003)
    for by in (-1.15, 1.15): box((0, by, 0.4), (0.55, 0.06, 0.8), "steel", 0.008)
    box((0, 0, 0.35), (0.45, 2.3, 0.04), "steel", 0.008)
    for k in range(2):                                                                   # microscopi (oculari verso -X)
        by = 0.9 - k * 0.5
        box((0, by, 0.855), (0.2, 0.26, 0.03), "dark", 0.006)
        cyl((0.05, by, 1.0), 0.025, 0.3, "lgrey", 'Z', 10)
        box((-0.03, by, 1.2), (0.22, 0.06, 0.06), "lgrey", 0.008, 0.5)
        cyl((-0.12, by, 1.25), 0.016, 0.12, "dark", 'X', 8)
        cyl((-0.01, by, 0.95), 0.015, 0.12, "dark", 'Z', 8)
        box((0, by, 0.88), (0.16, 0.12, 0.012), "steel")
        cyl((0.07, by + 0.06, 1.0), 0.018, 0.03, "dark", 'Y', 10)
    box((0, 0.1 * 0 - 0.1, 0.84), (0.14, 0.3, 0.03), "dark", 0.006)                      # portaprovette
    for i in range(6):
        y = -0.1 - 0.12 + i * 0.047
        cyl((-0.02 + (i % 2) * 0.04, y, 0.9), 0.012, 0.1, "tube", 'Z', 8)
        cyl((-0.02 + (i % 2) * 0.04, y, 1.06), 0.013, 0.02, ["red", "blue", "yellow", "green", "orange", "white"][i], 'Z', 8)
    cyl((0, -0.95, 0.92), 0.17, 0.2, "lgrey", 'Z', 24)                                   # centrifuga
    cyl((0, -0.95, 1.03), 0.15, 0.03, "dark", 'Z', 20)
    cyl((0, -0.95, 1.06), 0.03, 0.03, "steel", 'Z', 8)
    done("trailer_bench")
def echo():
    box((0, 0, 0.55), (0.5, 0.45, 0.7), "white", 0.03)
    box((0, 0, 0.12), (0.55, 0.5, 0.08), "dark", 0.02)
    for ex in (-0.2, 0.2):
        for ey in (-0.2, 0.2): cyl((ex, ey, 0.05), 0.05, 0.04, "dark", 'Z', 10)
    box((0, 0, 1.0), (0.05, 0.05, 0.4), "lgrey", 0.01)
    box((0, 0.04 * -1, 1.3), (0.5, 0.05, 0.36), "dark", 0.015, 0.0)
    box((0, -0.075, 1.3), (0.44, 0.01, 0.3), "screen", 0.004)
    box((0, -0.12, 0.92), (0.44, 0.26, 0.03), "grey", 0.01)
    for k in range(6): box((-0.15 + k * 0.06, -0.14, 0.94), (0.04, 0.04, 0.01), "dark")
    cyl((0.28, 0, 0.75), 0.018, 0.2, "dark", 'Z', 8)
    done("trailer_echo")
bench(); echo()
