"""Neon appeso del laboratorio bunker (425.19): canale metallico con bordi piegati, tubo (mesh separata 'tube', materiale animato dal codice), portalampade e tappi alle estremita, due catenelle con maglie alternate e piastre a soffitto, cavo di alimentazione. Origine al centro del canale; le catenelle salgono di 1,0 m; lungo Y blender (Z Godot), 2,5 m.
blender --background --python tools/blender/neon_fixture.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("tube", (0.55, 0.56, 0.58), 0.3, 0.0)
L = 2.5
box((0, 0, 0.012), (0.14, L, 0.008), "steel", 0.002)                               # fondo del canale
for s in (-1, 1):
    box((s * 0.068, 0, 0.03), (0.008, L, 0.04), "steel", 0.002)                    # fianchi
    box((s * 0.085, 0, 0.048), (0.03, L, 0.006), "steel", 0.002, 0, s * 0.5)       # labbro piegato
cyl((0, 0, -0.012), 0.013, L - 0.1, "tube", 'Y', 14)                                # tubo
for s in (-1, 1):
    y = s * (L / 2 - 0.04)
    box((0, y, -0.004), (0.08, 0.035, 0.028), "dark", 0.004)                        # portalampade
    box((0, s * (L / 2 - 0.004), 0.025), (0.14, 0.008, 0.06), "steel", 0.002)       # tappo
    box((0, y, 0.014), (0.03, 0.04, 0.02), "steel", 0.003)
    yc = s * 1.0
    for k in range(10):                                                              # catenella 1 m
        z = 0.05 + k * 0.1
        box((0, yc, z), (0.012, 0.012, 0.075), "steel", 0.002, 0, 0) if k % 2 == 0 else box((0, yc, z), (0.012, 0.012, 0.075), "steel", 0.002, 0, 0.0)
        cyl((0, yc, z), 0.007, 0.07, "steel", 'Z', 6)
    box((0, yc, 1.03), (0.08, 0.08, 0.012), "steel", 0.002)                          # piastra a soffitto
    cyl((0, yc, 1.015), 0.012, 0.03, "dark", 'Z', 8)
    box((0, yc, 0.045), (0.03, 0.01, 0.012), "steel", 0.002)                         # occhiello
box((0, 0, 0.018), (0.05, 0.05, 0.03), "dark", 0.004)                               # scatola alimentazione
cyl((0, 0.0, 0.5), 0.004, 1.0, "dark", 'Z', 6)                                       # cavo verso il soffitto
export("neon_fixture")
