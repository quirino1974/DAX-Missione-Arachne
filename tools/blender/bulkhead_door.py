"""Porta scorrevole di lamiera del condotto di fuga del reattore (voci 59/90, dev CR): pannello con telaio perimetrale, nervature, pannelli imbutiti, bulloni, fascia di avvertimento, piastrine d'attacco per il maniglione, su entrambe le facce. Base in basso al centro (origine), 1,5 x 2,1 m; spessore lungo Y blender (Z Godot).
blender --background --python tools/blender/bulkhead_door.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("plate", (0.24, 0.27, 0.25), 0.55, 0.6)
mat("frame", (0.14, 0.15, 0.15), 0.5, 0.7)
W, H = 1.5, 2.1
box((0, 0, H / 2), (W - 0.04, 0.04, H - 0.04), "plate", 0.004)
for f in (-1, 1):
    y = f * 0.028
    for x in (-W / 2 + 0.05, W / 2 - 0.05):
        box((x, y, H / 2), (0.1, 0.024, H), "frame", 0.006)                          # montanti
    for z in (0.05, H - 0.05, 0.82, 1.42):
        box((0, y, z), (W - 0.2, 0.024, 0.1), "frame", 0.006)                        # traverse
    for z, h in ((0.435, 0.56), (1.745, 0.44)):                                      # pannelli imbutiti con costole
        for x in (-0.31, 0.31):
            box((x, f * 0.022, z), (0.5, 0.012, h), "plate", 0.005)
        box((0, y, z), (0.07, 0.022, h + 0.16), "frame", 0.005)
    for i in range(9):                                                               # fascia gialla e nera
        x = -0.6 + i * 0.15
        box((x, f * 0.042, 0.82), (0.06, 0.004, 0.085), "yellow" if i % 2 == 0 else "dark", 0.0)
    for x in (-W / 2 + 0.05, W / 2 - 0.05):
        for k in range(9):
            cyl((x, f * 0.044, 0.1 + k * 0.2375), 0.018, 0.012, "steel", 'Y', 8, 0.003)  # bulloni
    for z in (0.05, H - 0.05, 1.42):
        for k in range(5):
            cyl((-0.46 + k * 0.23, f * 0.044, z), 0.016, 0.012, "steel", 'Y', 8, 0.003)
    for x in (0.3, 0.5):                                                             # attacchi del maniglione
        box((x, f * 0.036, 1.1), (0.05, 0.035, 0.1), "steel", 0.006)
export("bulkhead_door")
