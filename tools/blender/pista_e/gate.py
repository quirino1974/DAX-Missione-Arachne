"""Cancello a rete scorrevole della cabina (larghezza 2.8, altezza 1.3), piano XY. Origine: centro in basso."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from elev_lib import *
reset()
m = Model("Cancello")
W, H = 2.8, 1.3
m.box((0, 0.04, 0), (W, 0.07, 0.05), "paint")                  # traversa bassa
m.box((0, 0.58, 0), (W, 0.045, 0.045), "steel")                # traversa intermedia
m.box((0, H - 0.04, 0), (W, 0.06, 0.06), "yellow")             # traversa alta: gialla e nera
for i in range(14):
    if i % 2:
        m.box((-W / 2 + (i + 0.5) * W / 14, H - 0.04, 0.032), (W / 14, 0.06, 0.008), "black")
for sx in (-1, 1):
    m.box((sx * (W / 2 - 0.025), H / 2, 0), (0.05, H, 0.05), "paint")
    m.rivet_row((sx * (W / 2 - 0.025), 0.12, 0.028), (sx * (W / 2 - 0.025), H - 0.12, 0.028), 0.14, "+Z", r=0.009)
m.rivet_row((-W / 2 + 0.1, 0.04, 0.028), (W / 2 - 0.1, 0.04, 0.028), 0.14, "+Z", r=0.009)
m.diamond(-W / 2 + 0.05, W / 2 - 0.05, 0.075, H - 0.07, 0.0, PITCH if LOD != "hi" else 0.11, 0.014 if LOD != "hi" else 0.012, "wire")
m.beam((-W / 2 + 0.05, 0.08, 0.035), (W / 2 - 0.05, H - 0.07, 0.035), 0.03, 0.012, "steel")   # tirante diagonale
m.beam((-W / 2 + 0.05, H - 0.07, -0.035), (W / 2 - 0.05, 0.08, -0.035), 0.03, 0.012, "steel")
# maniglia e chiavistello
m.box((W / 2 - 0.2, 0.7, 0.05), (0.04, 0.5, 0.025), "steel")
m.cyl((W / 2 - 0.2, 0.7, 0.07), 0.012, 0.5, "steel_nb", axis="Y", verts=8)
m.box((W / 2 - 0.08, 0.65, 0.04), (0.14, 0.05, 0.03), "iron")
m.cyl((W / 2 - 0.02, 0.65, 0.04), 0.012, 0.1, "steel_nb", axis="Z", verts=8)
# carrucole di scorrimento in alto
for sx in (-1, 1):
    m.box((sx * 1.1, H + 0.03, 0), (0.14, 0.07, 0.03), "steel")
    m.cyl((sx * 1.1, H + 0.09, 0.0), 0.035, 0.03, "iron", axis="Z", verts=12)
m.text("KEEP CLEAR", 0.045, (0.0, 0.31, 0.027), "yellow_nb")
finish(m, "elevator_gate")
