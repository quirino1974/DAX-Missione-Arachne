"""Sanitari del bagno del guardaroba (righe 350/351): lavabo a colonna con rubinetteria e tubo a vista, vaso con cassetta alta, tubo di scarico, sedile e portarotoli.
Origine a filo parete (y=0), il locale e' verso -Y di Blender (+Z Godot). blender --background --python tools/blender/bath_fixtures.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.4, 0.4, 0.4), 0.5, 0.2); mat("porc", (0.82, 0.82, 0.78), 0.25, 0.0); mat("seat", (0.7, 0.66, 0.55), 0.5, 0.0); mat("blue", (0.05, 0.12, 0.5), 0.5, 0.2)
mat("chrome", (0.7, 0.72, 0.74), 0.2, 1.0); mat("paper", (0.8, 0.78, 0.7), 0.9, 0.0)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def sink():
    box((0, -0.19, 0.86), (0.56, 0.44, 0.16), "porc", 0.06)                         # catino
    box((0, -0.19, 0.935), (0.44, 0.32, 0.03), "grey", 0.02)                        # vasca interna
    box((0, -0.18, 0.99), (0.56, 0.44, 0.02), "porc", 0.01)                         # bordo
    box((0, -0.08, 0.99), (0.56, 0.06, 0.09), "porc", 0.02)                         # alzatina
    box((0, -0.1, 0.62), (0.12, 0.1, 0.48), "porc", 0.03)                            # colonna
    cyl((0, -0.06, 1.05), 0.014, 0.12, "chrome", 'Z', 10)
    cyl((0, -0.12, 1.1), 0.011, 0.12, "chrome", 'Y', 10)
    for sx, k in ((-0.09, "red"), (0.09, "blue")):
        cyl((sx, -0.07, 1.05), 0.022, 0.03, k, 'Z', 12)
        box((sx, -0.07, 1.075), (0.05, 0.012, 0.012), "chrome")
    cyl((0, -0.1, 0.2), 0.02, 0.4, "chrome", 'Z', 8)                                  # sifone
    box((0.12, -0.12, 0.35), (0.04, 0.04, 0.05), "steel")
    for sx in (-0.2, 0.2): box((sx, -0.04, 0.78), (0.04, 0.05, 0.04), "steel")        # staffe
    done("bath_sink")
def wc():
    box((0, -0.3, 0.2), (0.38, 0.5, 0.4), "porc", 0.1)                                # base
    box((0, -0.36, 0.34), (0.42, 0.58, 0.1), "porc", 0.07)                            # vaso
    box((0, -0.38, 0.42), (0.42, 0.50, 0.03), "seat", 0.012)                          # sedile
    box((0, -0.37, 0.435), (0.30, 0.38, 0.012), "grey", 0.01)                         # apertura
    box((0, -0.1, 0.86), (0.4, 0.2, 0.42), "porc", 0.03)                              # cassetta alta
    box((0, -0.2, 0.94), (0.1, 0.02, 0.03), "chrome")                                  # pulsante
    cyl((0.14, -0.12, 0.55), 0.012, 0.5, "chrome", 'Z', 8)                             # tubo di scarico
    cyl((0.0, -0.17, 0.62), 0.02, 0.16, "chrome", 'Z', 8)
    box((0.3, -0.12, 0.7), (0.12, 0.1, 0.12), "paper", 0.03)                           # portarotoli
    cyl((0.3, -0.12, 0.7), 0.025, 0.14, "dark", 'Y', 8)
    done("bath_wc")
def urinal():
    box((0, -0.15, 0.75), (0.3, 0.3, 0.6), "porc", 0.1)                                # vaschetta a muro
    box((0, -0.2, 0.82), (0.2, 0.2, 0.35), "grey", 0.06)                                # interno
    box((0, -0.05, 0.56), (0.14, 0.1, 0.1), "porc", 0.03)                               # attacco scarico
    cyl((0.0, -0.06, 1.2), 0.016, 0.34, "chrome", 'Z', 8)                              # tubo di mandata
    box((0, -0.1, 1.38), (0.12, 0.1, 0.1), "porc", 0.02)                                # cassetta a muro
    box((0.2, -0.015, 0.9), (0.02, 0.03, 0.9), "grey")                                  # divisorio
    done("bath_urinal")
def shower():
    box((0, -0.5, 0.06), (0.95, 0.9, 0.12), "porc", 0.02)                                # piatto
    box((0, -0.5, 0.122), (0.76, 0.74, 0.006), "grey")                                     # fondo
    for k in range(5): box((0, -0.5 + (k - 2) * 0.03, 0.127), (0.18, 0.012, 0.006), "dark")  # griglia di scarico
    cyl((0.0, -0.5, 0.13), 0.1, 0.01, "steel", 'Z', 14)
    cyl((0, -0.06, 1.2), 0.018, 2.3, "chrome", 'Z', 8)                                      # colonna
    cyl((0, -0.2, 2.34), 0.014, 0.3, "chrome", 'Y', 8)                                      # braccio
    cyl((0, -0.36, 2.3), 0.09, 0.03, "chrome", 'Z', 16)                                     # soffione
    for k in range(7): cyl((0.03 * (k - 3) * 0.6, -0.36, 2.28), 0.004, 0.012, "dark", 'Z', 4)
    for sx, k in ((-0.18, "red"), (0.18, "blue")):
        cyl((sx, -0.07, 1.2), 0.025, 0.05, k, 'Y', 10)
        box((sx, -0.1, 1.2), (0.05, 0.012, 0.012), "chrome")
    box((0.3, -0.04, 1.0), (0.14, 0.08, 0.06), "porc", 0.01)                               # portasapone
    done("bath_shower")
sink(); wc(); urinal(); shower()
