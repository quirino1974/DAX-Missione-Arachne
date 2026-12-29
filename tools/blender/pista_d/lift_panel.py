"""Pulsantiere dell'ascensore (modello proprio, riusa la libreria della pista E): 'call' = colonnina di chiamata sul pianerottolo (alto e basso),
'send' = pannello di invio dentro la cabina (si appoggia sulla colonna dei comandi). Origine: base, la faccia guarda +Z.
Oggetti emissivi separati (si animano da codice): BtnMain (il pulsante grande), Spia (lampada di stato).
Uso: blender -b -P lift_panel.py -- call|send"""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "pista_e"))
import elev_lib
from elev_lib import *
elev_lib.OUT = os.path.join(os.environ.get("DAX_ROOT", os.getcwd()), "assets/models/pista_d")
which = sys.argv[sys.argv.index("--") + 1]
reset()

def housing(m, y0, h, w=0.30, d=0.14):
    """cassa a muro con bordo e fascia gialla e nera in alto"""
    m.box((0, y0 + h / 2, 0), (w, h, d), "paint")
    m.box((0, y0 + h / 2, d / 2 + 0.003), (w - 0.05, h - 0.05, 0.008), "black")           # fondo scuro del frontale
    for i in range(6):
        m.box((-w / 2 + 0.025 + i * (w - 0.05) / 6 + (w - 0.05) / 12, y0 + h - 0.018, d / 2 + 0.007), ((w - 0.05) / 12, 0.03, 0.006), "yellow" if i % 2 == 0 else "black")
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.bolt((sx * (w / 2 - 0.022), y0 + h / 2 + sy * (h / 2 - 0.022), d / 2 + 0.003), "+Z", r=0.011)

if which == "call":
    m = Model("PulsantieraChiamata")
    m.box((0, 0.015, 0), (0.30, 0.03, 0.30), "steel")                      # piastra a terra
    for a in (-1, 1):
        for b in (-1, 1):
            m.bolt((a * 0.11, 0.03, b * 0.11), "+Y", r=0.016)
    m.box((0, 0.36, -0.02), (0.11, 0.72, 0.11), "paint")                   # colonna
    housing(m, 0.72, 0.48, 0.30, 0.16)                                      # cassa 0.72..1.20
    zf = 0.08 + 0.008
    m.cyl((0, 1.02, zf), 0.062, 0.02, "steel", axis="Z", verts=20)         # anello del pulsante grande
    m.cyl((0, 0.84, zf), 0.034, 0.018, "steel", axis="Z", verts=16)        # anello dello stop
    m.cyl((0, 0.84, zf + 0.012), 0.027, 0.02, "red_nb", axis="Z", verts=14)
    m.text("CALL LIFT", 0.034, (0, 1.12, zf + 0.002), "plate_nb")
    m.text("STOP", 0.024, (0, 0.775, zf + 0.002), "plate_nb")
    m.box((0.0, 0.915, zf + 0.002), (0.2, 0.012, 0.004), "steel_nb")      # filetto separatore
    def btn(bm, mat):
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=20, radius1=0.05, radius2=0.047, depth=0.03, matrix=mat @ Matrix.Translation((0, 1.02, zf + 0.012)) @ Matrix.Rotation(0.0, 4, "X"), calc_uvs=False)
    m.mesh_emit("BtnMain", (0.1, 0.9, 0.2), 1.0, btn)
    def lamp(bm, mat):
        bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.017, matrix=mat @ Matrix.Translation((0.105, 1.145, zf + 0.004)))
    m.mesh_emit("Spia", (0.9, 0.12, 0.05), 1.0, lamp)
    m.cyl((0.1, 1.28, -0.02), 0.015, 0.16, "rubber_nb", axis="Y", verts=6)  # cavo verso l'alto
    finish(m, "lift_panel_call")
else:
    m = Model("PulsantiereInvio")
    housing(m, 0.0, 0.40, 0.34, 0.07)                                       # piastra a filo della colonna, 0..0.40
    zf = 0.035 + 0.008
    m.cyl((0, 0.27, zf), 0.058, 0.02, "steel", axis="Z", verts=20)
    m.cyl((0, 0.115, zf), 0.032, 0.018, "steel", axis="Z", verts=16)
    m.cyl((0, 0.115, zf + 0.012), 0.025, 0.02, "red_nb", axis="Z", verts=14)
    m.text("SEND LIFT", 0.03, (0, 0.365, zf + 0.002), "plate_nb")
    m.text("STOP", 0.022, (0, 0.045, zf + 0.002), "plate_nb")
    def btn(bm, mat):
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=20, radius1=0.047, radius2=0.044, depth=0.03, matrix=mat @ Matrix.Translation((0, 0.27, zf + 0.012)), calc_uvs=False)
    m.mesh_emit("BtnMain", (0.95, 0.65, 0.1), 1.0, btn)
    def lamp(bm, mat):
        bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.015, matrix=mat @ Matrix.Translation((0.13, 0.355, zf + 0.004)))
    m.mesh_emit("Spia", (0.9, 0.12, 0.05), 1.0, lamp)
    finish(m, "lift_panel_send")
