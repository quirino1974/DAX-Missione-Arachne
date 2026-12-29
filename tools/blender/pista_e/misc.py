"""Contrappeso (origine: centro in basso, 0.7 x 1.4 x 0.8) e cassetta di chiamata sul pianerottolo (origine: base, 0.3 x 1.1 x 0.3, leva sul lato -X a y 0.95)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from elev_lib import *
which = sys.argv[sys.argv.index("--") + 1]
reset()
if which == "cw":
    m = Model("Contrappeso")
    for i in range(6):                                           # lastre di ghisa
        m.box((0, 0.12 + i * 0.2, 0), (0.62, 0.19, 0.74), "iron")
        m.rivet((0.0, 0.12 + i * 0.2, 0.375), "+Z", r=0.0) if False else None
    for sx in (-1, 1):
        m.cyl((sx * 0.25, 0.7, 0.0), 0.02, 1.34, "steel", axis="Y", verts=8)      # tiranti
        m.box((sx * 0.25, 1.37, 0), (0.1, 0.03, 0.8), "steel")
        m.box((sx * 0.25, 0.03, 0), (0.1, 0.03, 0.8), "steel")
    m.box((0, 1.33, 0), (0.7, 0.06, 0.84), "steel")                                # testata
    m.box((0, 0.02, 0), (0.7, 0.04, 0.84), "steel")
    m.cyl((0, 1.42, 0), 0.06, 0.12, "iron", axis="Y", verts=10, r2=0.04)          # bussola
    m.cyl((0, 1.5, 0), 0.04, 0.06, "iron", axis="Y", verts=8)
    for sz in (-1, 1):                                                              # pattini sulle guide a z=+-0.5
        for y in (0.2, 1.2):
            m.box((0, y, sz * 0.43), (0.2, 0.2, 0.09), "steel")
            m.box((0, y, sz * 0.40), (0.1, 0.2, 0.08), "iron")
    for sx in (-1, 1):
        m.text("CW", 0.2, (0, 0.7, 0.0), "yellow_nb") if False else None
    m.text("CW 480 KG", 0.07, (0, 0.5, 0.378), "yellow_nb")
    m.text("CW", 0.2, (0, 0.85, 0.378), "yellow_nb")
    # ammaccature
    m.box((0.1, 0.55, 0.375), (0.3, 0.3, 0.008), "rust")
    finish(m, "elevator_cw")
else:
    m = Model("Chiamata")
    m.box((0, 0.015, 0), (0.3, 0.03, 0.3), "steel")
    for a in (-1, 1):
        for b in (-1, 1):
            m.bolt((a * 0.11, 0.03, b * 0.11), "+Y", r=0.016)
    m.box((0, 0.4, 0), (0.12, 0.8, 0.12), "paint")                # colonna
    m.box((0, 0.88, 0), (0.28, 0.46, 0.26), "paint")              # cassa (0.65..1.11)
    m.box((0.0, 0.9, 0.134), (0.22, 0.34, 0.01), "black")
    m.box((-0.14, 0.95, 0), (0.07, 0.12, 0.14), "iron")           # boss per la leva
    m.cyl((-0.17, 0.95, 0), 0.04, 0.03, "steel", axis="X", verts=12)
    m.cyl((0.0, 0.96, 0.14), 0.026, 0.02, "green_nb", axis="Z", verts=14)
    m.cyl((0.0, 0.84, 0.14), 0.03, 0.025, "red_nb", axis="Z", verts=14)
    m.text("CALL", 0.035, (0.0, 1.04, 0.14), "plate_nb")
    m.text("STOP", 0.025, (0.0, 0.78, 0.14), "plate_nb")
    def lamp(bm, mat):
        bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=0.016, matrix=mat @ Matrix.Translation((0.07, 0.96, 0.14)))
    m.mesh_emit("Spia", (0.9, 0.12, 0.05), 1.0, lamp)
    m.rivet_row((-0.12, 0.66, 0.133), (0.12, 0.66, 0.133), 0.08, "+Z", r=0.007)
    m.rivet_row((-0.12, 1.1, 0.133), (0.12, 1.1, 0.133), 0.08, "+Z", r=0.007)
    m.cyl((0.1, 1.15, 0), 0.015, 0.2, "rubber_nb", axis="Y", verts=6)         # cavo verso l'alto
    finish(m, "elevator_callbox")
