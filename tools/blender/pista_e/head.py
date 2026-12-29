"""Testata del pozzo: telaio di testa sulle quattro guide, travi principali, due pulegge (la prima sopra la cabina, la seconda sul lato del contrappeso) con
cuscinetti, fune sopra le pulegge, ancoraggi alla roccia, argano di soccorso. Origine: centro del pozzo alla quota del pianerottolo alto. Asse x = destra, -z = verso il fondo.
Contrappeso: fune che scende a x=-2.6."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from elev_lib import *
reset()
m = Model("Testata")
S = 1.65
YF = 3.1       # quota del telaio superiore (centro)
# telaio sulle teste delle guide
for s in (-1, 1):
    m.box((0, YF, s * S), (2 * S + 0.3, 0.2, 0.12), "paint")
    m.box((s * S, YF, 0), (0.12, 0.2, 2 * S + 0.3), "paint")
    m.box((0, YF + 0.1, s * S), (2 * S + 0.3, 0.02, 0.22), "steel")
    m.box((s * S, YF + 0.1, 0), (0.22, 0.02, 2 * S + 0.3), "steel")
for sx in (-1, 1):
    for sz in (-1, 1):
        m.box((sx * S, YF - 0.12, sz * S), (0.28, 0.06, 0.28), "iron")
        for a in (-1, 1):
            for b in (-1, 1):
                m.bolt((sx * S + a * 0.09, YF - 0.09, sz * S + b * 0.09), "-Y", r=0.016)
        m.beam((sx * S, YF + 0.1, sz * S), (sx * S * 0.4, YF + 0.7, sz * S * 0.4), 0.06, 0.06, "rust") if False else None
# due travi principali lungo x, dal telaio alla roccia (lato -x), con ali
for z in (-0.45, 0.45):
    m.box((-1.5, 3.35, z), (6.4, 0.3, 0.05), "paint")
    m.box((-1.5, 3.2, z), (6.4, 0.03, 0.2), "steel")
    m.box((-1.5, 3.5, z), (6.4, 0.03, 0.2), "steel")
    for i in range(14):
        m.rivet((-4.5 + i * 0.45, 3.5, z + 0.1), "+Y", r=0.0) if False else None
    m.rivet_row((-4.55, 3.35, z + 0.028), (1.65, 3.35, z + 0.028) if z > 0 else (1.65, 3.35, z + 0.028), 0.3, "+Z", r=0.01) if z > 0 else m.rivet_row((-4.55, 3.35, z - 0.028), (1.65, 3.35, z - 0.028), 0.3, "-Z", r=0.01)
    for x in (-3.2, -0.5, 1.2):                                    # costole di irrigidimento
        m.box((x, 3.35, z + (0.04 if z > 0 else -0.04)), (0.03, 0.27, 0.05), "steel")
# piastre di ancoraggio alla roccia (lato -x), con tirafondi
for z in (-0.45, 0.45):
    m.box((-4.6, 3.35, z), (0.12, 0.5, 0.32), "iron")
    for a in (-1, 1):
        for b in (-1, 1):
            m.bolt((-4.535, 3.35 + a * 0.18, z + b * 0.11), "+X", r=0.02)
m.box((-4.5, 3.35, 0), (0.1, 0.1, 0.9), "steel")
# traversa tra le due travi sotto le pulegge
for x in (-0.5, -2.1):
    m.box((x, 3.28, 0), (0.1, 0.1, 0.8), "steel")
# cuscinetti a flangia e assi
def sheave(cx, cy):
    r = 0.5
    m.cyl((cx, cy, 0), r, 0.12, "iron", axis="Z", verts=40)                       # corona
    m.cyl((cx, cy, 0), r * 0.92, 0.2, "iron", axis="Z", verts=40, r2=r * 0.92)     # gola
    m.cyl((cx, cy, 0.105), r, 0.02, "steel", axis="Z", verts=40)                  # flange laterali
    m.cyl((cx, cy, -0.105), r, 0.02, "steel", axis="Z", verts=40)
    m.cyl((cx, cy, 0), 0.11, 0.26, "steel", axis="Z", verts=16)                    # mozzo
    for i in range(6):
        a = i * math.tau / 6 + 0.3
        m.beam((cx + math.cos(a) * 0.12, cy + math.sin(a) * 0.12, 0.0), (cx + math.cos(a) * 0.45, cy + math.sin(a) * 0.45, 0.0), 0.05, 0.05, "iron")
    m.cyl((cx, cy, 0), 0.04, 1.05, "steel", axis="Z", verts=12)                    # asse
    for z in (-0.45, 0.45):
        m.box((cx, 3.64, z), (0.24, 0.3, 0.14), "iron")                             # cuscinetto
        m.cyl((cx, cy, z + (0.075 if z > 0 else -0.075)), 0.09, 0.03, "steel", axis="Z", verts=14)
        for a in (-1, 1):
            m.bolt((cx + a * 0.08, 3.795, z), "+Y", r=0.016)
    m.cyl((cx, cy, 0.58), 0.05, 0.06, "brass", axis="Z", verts=8)                  # ingrassatore
sheave(-0.5, 3.65)
sheave(-2.1, 3.65)
# fune: scende a x=0 (cabina), sopra le pulegge, scende a x=-2.6 (contrappeso)
R = 0.5
m.cyl((0.0, 3.3, 0), 0.022, 0.7, "black_nb", axis="Y", verts=8)
m.cyl((-1.3, 4.17, 0), 0.022, 1.6, "black_nb", axis="X", verts=8)
m.cyl((-2.6, 3.3, 0), 0.022, 0.7, "black_nb", axis="Y", verts=8)
for (cx, sgn) in ((-0.5, 1), (-2.1, -1)):                                        # archi sulla gola
    for i in range(1, 8):
        a0 = i * math.pi / 2 / 8
        a1 = (i + 1) * math.pi / 2 / 8
        if sgn > 0:
            p0 = (cx + math.cos(a0) * 0.5 * 1.0, 3.65 + math.sin(a0) * 0.5 * 1.0, 0)
            p1 = (cx + math.cos(a1) * 0.5, 3.65 + math.sin(a1) * 0.5, 0)
        else:
            p0 = (cx - math.cos(a0) * 0.5, 3.65 + math.sin(a0) * 0.5, 0)
            p1 = (cx - math.cos(a1) * 0.5, 3.65 + math.sin(a1) * 0.5, 0)
        m.beam(p0, p1, 0.045, 0.045, "black_nb")
# fune di sicurezza spezzata che pende dalla trave (storia dell'abbandono)
m.cyl((-3.6, 3.0, 0.45), 0.02, 0.5, "black_nb", axis="Y", verts=6)
m.box((-3.6, 3.28, 0.45), (0.08, 0.06, 0.08), "iron")
# quadro elettrico del motore sulla trave
m.box((-3.8, 3.8, 0.0), (0.5, 0.4, 0.25), "paint")
m.box((-3.8, 3.8, 0.13), (0.42, 0.32, 0.01), "steel")
m.rivet_row((-4.0, 3.99, 0.14), (-3.6, 3.99, 0.14), 0.1, "+Z", r=0.008)
m.text("HOIST No.2", 0.04, (-3.8, 3.9, 0.138), "plate_nb")
m.text("380 V", 0.035, (-3.8, 3.8, 0.138), "plate_nb")
m.text("DANGER", 0.035, (-3.8, 3.7, 0.138), "yellow_nb")
# cavo di alimentazione lungo la trave
m.beam((-3.8, 3.6, 0.0), (-3.8, 3.4, 0.0), 0.03, 0.03, "rubber_nb")
m.cyl((-2.0, 3.46, 0.3), 0.02, 4.3, "rubber_nb", axis="X", verts=6)
# lampada di testa
m.cyl((-1.5, 3.7, -0.7), 0.0, 0.0, "steel_nb", axis="Y", verts=3) if False else None
finish(m, "elevator_head")
