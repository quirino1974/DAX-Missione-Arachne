"""Impianti a parete del laboratorio 1 (righe 350/351, ex scatole nere): banco di 4 monitor CRT incassati (cornice, vetro grigio-verde spento con riflesso, targhetta, manopole), armadio elettrico a muro alto
(sportello con feritoie, spia rossa, finestrella, striscia gialla, maniglia, cerniere) e quadro piccolo da parete. Origine sul muro (y=0); fronte verso -Y (+Z Godot). Il banco e' 1,6 x 1,1 m, origine in basso.
blender --background --python tools/blender/wall_gear.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.32, 0.34, 0.35), 0.55, 0.3); mat("beige", (0.6, 0.56, 0.45), 0.6, 0.0); mat("crt", (0.03, 0.06, 0.05), 0.12, 0.0, (0.05, 0.25, 0.12), 0.25)
mat("lgrey", (0.58, 0.6, 0.6), 0.5, 0.3)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def bank():
    box((0, -0.03, 0.55), (1.6, 0.06, 1.1), "grey", 0.01)                                   # telaio di montaggio
    for mx in (-0.4, 0.4):
        for mz in (0.28, 0.82):
            box((mx, -0.12, mz), (0.7, 0.18, 0.46), "beige", 0.02)                           # corpo
            box((mx, -0.215, mz), (0.62, 0.02, 0.38), "beige", 0.012)                        # cornice
            box((mx, -0.227, mz), (0.52, 0.006, 0.3), "crt")                                  # vetro
            box((mx + 0.26, -0.225, mz - 0.19), (0.03, 0.02, 0.012), "sg")
            cyl((mx - 0.27, -0.224, mz - 0.19), 0.012, 0.012, "dark", 'Y', 8)
            cyl((mx - 0.22, -0.224, mz - 0.19), 0.012, 0.012, "dark", 'Y', 8)
    done("wall_monitor_bank")
def cab(h, w, name):
    box((0, -0.17, h / 2), (w, 0.34, h), "grey", 0.01)
    box((0, -0.345, h / 2), (w - 0.06, 0.02, h - 0.1), "lgrey", 0.006)                        # sportello
    for k in range(6): box((0, -0.358, h * 0.2 + k * 0.03), (w * 0.5, 0.01, 0.012), "dark")  # feritoie
    box((0, -0.36, h * 0.72), (w * 0.45, 0.006, h * 0.18), "dark", 0.004)                    # finestrella
    cyl((w * 0.28, -0.36, h * 0.8), 0.028, 0.02, "dark", 'Y', 10)
    cyl((w * 0.28, -0.365, h * 0.7), 0.028, 0.02, "red", 'Y', 10)                              # spia
    box((0, -0.36, h * 0.1), (w - 0.2, 0.01, 0.08), "yellow")
    box((-w * 0.38, -0.365, h * 0.5), (0.03, 0.025, 0.16), "steel", 0.004)                    # maniglia
    for z in (h * 0.15, h * 0.5, h * 0.85): cyl((w * 0.45, -0.345, z), 0.012, 0.05, "steel", 'Z', 6)
    done(name)
bank(); cab(1.9, 0.85, "wall_cab_tall"); cab(0.9, 0.6, "wall_cab_small")
