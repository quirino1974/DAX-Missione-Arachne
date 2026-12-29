"""Banco da laboratorio e frigo campioni del camper (righe 350/351): banco continuo 5,6 m con cassettiera a maniglie, piano in laminato con bordo, canaline, due rack strumenti con
pannelli, led e manopole; frigo con sportello vetrato, display e ripiani con provette. Fronte verso -Y di Blender; con yaw PI/2 in Godot il fronte guarda +X.
blender --background --python tools/blender/camper_lab.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("lgrey", (0.62, 0.64, 0.64), 0.5, 0.2); mat("grey", (0.32, 0.34, 0.35), 0.55, 0.3); mat("glass", (0.45, 0.6, 0.65), 0.1, 0.0)
mat("white", (0.82, 0.83, 0.82), 0.4, 0.1); mat("screen", (0.0, 0.0, 0.0), 0.4, 0.0, (0.2, 0.55, 1.0), 1.6)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def bench():
    L, cx = 5.6, 0.3                                                              # lunghezza e centro lungo X
    box((cx, 0.0, 0.45), (L, 0.7, 0.86), "lgrey", 0.015)                          # corpo
    box((cx, -0.02, 0.945), (L + 0.04, 0.74, 0.05), "dark", 0.01)                 # piano
    box((cx, -0.37, 0.95), (L + 0.04, 0.02, 0.07), "dark", 0.006)                 # bordo anteriore rialzato
    box((cx, 0.0, 0.04), (L - 0.04, 0.62, 0.08), "dark", 0.004)                   # zoccolo
    for k in range(6):                                                            # cassetti e sportelli
        px = cx - L / 2 + 0.55 + k * 1.0
        box((px, -0.352, 0.45), (0.9, 0.012, 0.7), "grey", 0.008)
        box((px, -0.364, 0.7), (0.3, 0.014, 0.03), "dark", 0.004)
        box((px, -0.364, 0.66), (0.3, 0.014, 0.008), "steel")
        box((px, -0.356, 0.22), (0.86, 0.006, 0.01), "dark")
    # canalina cavi e prese sul retro, rubinetto per gas
    box((cx, 0.3, 1.05), (L - 0.2, 0.05, 0.1), "steel", 0.004)
    for k in range(5):
        box((cx - 2.2 + k * 1.1, 0.268, 1.05), (0.07, 0.012, 0.07), "dark")
    # due rack strumenti sopra il banco, contro la parete di fondo
    for rx in (-1.7, -2.65):
        box((rx, 0.2, 1.55), (0.85, 0.28, 1.2), "dark", 0.012)
        for k in range(5):
            z = 1.15 + k * 0.22
            box((rx, 0.052, z), (0.78, 0.02, 0.17), "grey", 0.005)
            for j in range(5):
                box((rx - 0.32 + j * 0.06, 0.04, z + 0.04), (0.025, 0.01, 0.02), "sg" if (j + k) % 3 != 0 else "sr")
            box((rx, 0.04, z - 0.04), (0.5, 0.01, 0.015), "dark")
            cyl((rx + 0.2, 0.04, z), 0.03, 0.02, "dark", 'Y', 12)
            box((rx + 0.2, 0.028, z), (0.005, 0.005, 0.03), "white")
    done("camper_bench")
def fridge():
    box((0, 0, 0.9), (0.7, 0.7, 1.8), "white", 0.03)
    box((0, -0.352, 1.0), (0.56, 0.02, 1.2), "glass", 0.01)                        # sportello vetrato
    box((0, -0.35, 1.0), (0.62, 0.012, 1.26), "dark", 0.006)                       # telaio
    box((0, -0.362, 1.55), (0.3, 0.01, 0.1), "screen")                             # display
    box((0, -0.36, 0.25), (0.5, 0.02, 0.35), "grey", 0.01)                         # sportello basso
    for sx in (-0.26, 0.26): box((sx, -0.37, 1.0), (0.03, 0.03, 0.5), "steel", 0.004)
    for k in range(3):
        box((0, -0.05, 0.7 + k * 0.28), (0.5, 0.52, 0.012), "lgrey")               # ripiani
        for j in range(4):
            cyl((-0.18 + j * 0.12, -0.1, 0.74 + k * 0.28), 0.022, 0.1, "red" if (j + k) % 3 == 0 else "yellow", 'Z', 10)
    done("camper_fridge")
bench(); fridge()
