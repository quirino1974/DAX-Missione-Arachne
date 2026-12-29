"""Cabina (gabbia) dell'ascensore della miniera, stile sovietico anni '80. Origine: centro del pavimento (quota 0 = piano di calpestio).
Lati chiusi: -Z (fondo) e -X; lati aperti: +X e +Z (cancelli a parte). blender -b --python cage.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from elev_lib import *
reset()
m = Model("Cabina")
H = 2.4
HF = 1.4
V = Vector

# ---------------- pavimento: lamiera mandorlata su telaio di profilati
m.box((0, -0.03, 0), (2.8, 0.06, 2.8), "tread")
for sx in (-1, 1):
    m.box((sx * 1.36, -0.12, 0), (0.1, 0.14, 2.8), "steel")            # canali perimetrali
    m.box((0, -0.12, sx * 1.36), (2.8, 0.14, 0.1), "steel")
for z in (-0.75, 0.0, 0.75):                                           # travi a I trasversali
    m.box((0, -0.15, z), (2.62, 0.02, 0.14), "steel")
    m.box((0, -0.20, z), (2.62, 0.09, 0.025), "steel")
    m.box((0, -0.25, z), (2.62, 0.02, 0.14), "steel")
m.box((0, -0.27, 0), (1.0, 0.012, 1.0), "rust")                         # piastra sottostante
for sx in (-1, 1):
    for sz in (-1, 1):
        m.box((sx * 1.2, -0.28, sz * 1.2), (0.22, 0.02, 0.22), "steel")  # piastre dei pattini di sicurezza
        for a in (-1, 1):
            for b in (-1, 1):
                m.bolt((sx * 1.2 + a * 0.07, -0.29, sz * 1.2 + b * 0.07), "-Y", r=0.016)
# rivetti sul bordo del pavimento
m.rivet_row((-1.32, 0.0, 1.4), (1.32, 0.0, 1.4), 0.14, "+Y", r=0.01)
m.rivet_row((-1.32, 0.0, -1.32), (1.32, 0.0, -1.32), 0.14, "+Y", r=0.01)
m.rivet_row((-1.32, 0.0, -1.32), (-1.32, 0.0, 1.32), 0.14, "+Y", r=0.01)
m.rivet_row((1.32, 0.0, -1.32), (1.32, 0.0, 1.32), 0.14, "+Y", r=0.01)
# soglie sui lati aperti: fascia gialla e nera di sicurezza
for i in range(15):
    k = "yellow" if i % 2 == 0 else "black"
    t = -1.3 + i * 2.6 / 14.0
    m.box((1.325, 0.006, t), (0.15, 0.012, 2.6 / 14.0 * 0.98), k)
    m.box((t, 0.006, 1.325), (2.6 / 14.0 * 0.98, 0.012, 0.15), k)
m.box((1.4, 0.0, 0), (0.04, 0.03, 2.8), "steel")
m.box((0, 0.0, 1.4), (2.8, 0.03, 0.04), "steel")

# ---------------- montanti d'angolo (profilati scatolati) con rivetti
for sx in (-1, 1):
    for sz in (-1, 1):
        px, pz = sx * 1.355, sz * 1.355
        m.box((px, H / 2, pz), (0.1, H, 0.1), "paint")
        m.box((px, 0.06, pz), (0.14, 0.03, 0.14), "steel")                # piastra di base
        m.box((px, H - 0.04, pz), (0.14, 0.03, 0.14), "steel")            # piastra di testa
        nx = "+X" if sx < 0 else "-X"
        # rivetti sulle facce interne ai due lati
        m.rivet_row((px - sx * 0.05, 0.15, pz - sz * 0.0), (px - sx * 0.05, H - 0.15, pz), 0.17, "-X" if sx > 0 else "+X", r=0.011)
        m.rivet_row((px, 0.15, pz - sz * 0.05), (px, H - 0.15, pz - sz * 0.05), 0.17, "-Z" if sz > 0 else "+Z", r=0.011)
        for y in (0.06, H - 0.04):
            for a in (-1, 1):
                for b in (-1, 1):
                    m.bolt((px + a * 0.05, y + 0.015, pz + b * 0.05), "+Y", r=0.014)

# ---------------- pannelli chiusi: lamiera in basso, rete a losanghe in alto
def wall():
    # frame locale: u lungo il lato (-1.3..1.3), v altezza, d verso l'esterno (0 = piano di mezzo del montante)
    m.box((0, 0.56, 0.0), (2.62, 0.88, 0.03), "paint")                 # lamiera
    m.box((0, 0.13, 0.03), (2.62, 0.05, 0.05), "steel")                # angolari orizzontali
    m.box((0, 0.995, 0.03), (2.62, 0.05, 0.05), "steel")
    m.box((0, 1.0, -0.03), (2.62, 0.05, 0.05), "steel")
    m.box((0, 1.72, -0.02), (2.62, 0.04, 0.04), "steel")               # corrente intermedio
    m.box((0, 2.33, 0.0), (2.62, 0.07, 0.06), "paint")                 # trave alta
    for u in (-0.65, 0.0, 0.65):                                        # nervature verticali interne
        m.box((u, 0.56, -0.035), (0.05, 0.86, 0.04), "steel")
        m.rivet_row((u, 0.16, -0.058), (u, 0.96, -0.058), 0.16, "-Z", r=0.01)
    m.rivet_row((-1.28, 0.15, 0.058), (1.28, 0.15, 0.058), 0.12, "+Z", r=0.01)
    m.rivet_row((-1.28, 0.95, 0.058), (1.28, 0.95, 0.058), 0.12, "+Z", r=0.01)
    # lamiera ammaccata: pannello aggiuntivo leggermente rialzato (toppa saldata)
    m.box((0.5, 0.45, 0.025), (0.5, 0.35, 0.012), "rust")
    m.rivet_row((0.26, 0.28, 0.034), (0.74, 0.28, 0.034), 0.1, "+Z", r=0.008)
    m.rivet_row((0.26, 0.62, 0.034), (0.74, 0.62, 0.034), 0.1, "+Z", r=0.008)
    # rete stirata
    m.diamond(-1.29, 1.29, 1.04, 2.30, 0.0, PITCH, 0.014 if LOD != "hi" else 0.012, "wire")
    # telaio della rete
    for u in (-1.3, 1.3):
        m.box((u, 1.67, 0.0), (0.04, 1.3, 0.04), "steel")

m.push(Matrix.Translation((0, 0, -1.4)) @ Matrix.Rotation(math.pi, 4, "Y")); wall(); m.pop()      # lato -Z
m.push(Matrix.Translation((-1.4, 0, 0)) @ Matrix.Rotation(-math.pi / 2, 4, "Y")); wall(); m.pop()  # lato -X

# ---------------- lati aperti: trave d'architrave con targhe
m.box((1.38, 2.3, 0), (0.07, 0.14, 2.7), "paint")
m.box((0, 2.3, 1.38), (2.7, 0.14, 0.07), "paint")
m.rivet_row((1.418, 2.3, -1.25), (1.418, 2.3, 1.25), 0.16, "+X", r=0.01)
m.rivet_row((-1.25, 2.3, 1.418), (1.25, 2.3, 1.418), 0.16, "+Z", r=0.01)
# guide dei cancelli (binari alti) e battute
for z in (-1.3, 1.3):
    m.box((1.38, 1.36, z), (0.05, 0.05, 0.05), "steel")
# targa di portata sull'architrave +Z (esterna)
m.box((0.0, 2.3, 1.425), (0.9, 0.11, 0.008), "plate")
m.text("LIFT No.2   450 KG   6 PERS.", 0.05, (0.0, 2.3, 1.43), "ink_nb")
for sx in (-1, 1):
    m.rivet((sx * 0.42, 2.3, 1.43), "+Z", r=0.008)
# targa di collaudo sulla lamiera interna del lato -Z (leggibile dall'interno)
m.push(Matrix.Translation((0, 0, -1.4)) @ Matrix.Rotation(math.pi, 4, "Y"))
m.box((-0.45, 0.62, -0.056), (0.34, 0.2, 0.006), "plate")
m.push(Matrix.Rotation(math.pi, 4, "Y"))
m.text("INSPECTED 11.1991", 0.03, (0.45, 0.66, 0.062), "ink_nb")
m.text("NEXT 11.1992", 0.03, (0.45, 0.60, 0.062), "ink_nb")
m.pop()
for a in (-1, 1):
    for b in (-1, 1):
        m.rivet((-0.45 + a * 0.15, 0.62 + b * 0.085, -0.062), "-Z", r=0.007)
m.pop()
# numero stampigliato all'esterno del lato -Z
m.push(Matrix.Translation((0, 0, -1.4)) @ Matrix.Rotation(math.pi, 4, "Y"))
m.text("2", 0.5, (0.0, 0.56, 0.056), "yellow_nb")
m.pop()

# ---------------- tetto: lamiera con costole, boccaporto di soccorso, travi
m.box((0, 2.43, 0), (2.8, 0.04, 2.8), "paint")
for sx in (-1, 1):
    m.box((sx * 1.38, 2.455, 0), (0.04, 0.05, 2.8), "steel")
    m.box((0, 2.455, sx * 1.38), (2.8, 0.05, 0.04), "steel")
for z in (-0.7, 0.7):
    m.box((0, 2.52, z), (2.6, 0.12, 0.06), "steel")                     # travi sul tetto
    m.box((0, 2.585, z), (2.6, 0.02, 0.16), "steel")
for x in (-0.7, 0.7):
    m.box((x, 2.47, 0), (0.06, 0.05, 2.6), "steel")
m.box((0.0, 2.465, 0.0), (0.0 + 0.62, 0.04, 0.62), "steel")             # boccaporto
m.box((0.0, 2.49, 0.0), (0.54, 0.02, 0.54), "paint")
m.box((0.18, 2.515, 0.0), (0.2, 0.025, 0.03), "steel")                  # maniglia
m.cyl((-0.27, 2.49, 0.0), 0.014, 0.05, "steel_nb", axis="X", verts=8)  # cerniera
for a in (-1, 1):
    for b in (-1, 1):
        m.rivet((a * 0.27, 2.505, b * 0.27), "+Y", r=0.009)
# gabbia per la lampada sul soffitto: base, anelli e barre
m.cyl((0, 2.405, 0), 0.12, 0.03, "steel", axis="Y", verts=16)
m.cyl((0, 2.38, 0), 0.085, 0.03, "black", axis="Y", verts=14)
for i in range(6):
    a = i * math.tau / 6
    m.cyl((math.cos(a) * 0.12, 2.28, math.sin(a) * 0.12), 0.006, 0.2, "wire_nb", axis="Y", verts=5)
m.cyl((0, 2.19, 0), 0.121, 0.012, "wire", axis="Y", verts=16)
m.cyl((0, 2.27, 0), 0.121, 0.01, "wire", axis="Y", verts=16)
def bulb(bm, mat):
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.06, matrix=mat @ Matrix.Translation((0, 2.28, 0)))
m.mesh_emit("Lampadina", (1.0, 0.75, 0.42), 3.0, bulb)
# condotto elettrico dal pannello comandi alla lampada
m.cyl((-0.965, 1.78, -1.18), 0.017, 1.2, "steel", axis="Y", verts=8)     # verticale
m.cyl((-0.965, 2.36, -1.18), 0.017, 0.05, "steel", axis="Y", verts=8)
m.beam((-0.965, 2.36, -1.18), (-0.02, 2.36, -0.04), 0.034, 0.034, "steel")
for t in (0.2, 0.45, 0.7):
    p = V((-0.965, 2.36, -1.18)).lerp(V((-0.02, 2.36, -0.04)), t)
    m.box((p.x, 2.385, p.z), (0.06, 0.012, 0.03), "steel")
for y in (1.35, 1.75, 2.15):
    m.box((-0.965, y, -1.2), (0.05, 0.02, 0.034), "steel")
# ---------------- sospensione: giogo, traversa, bussola della fune, perni
for sx in (-1, 1):
    for sz in (-1, 1):
        m.beam((sx * 0.7, 2.6, sz * 0.7), (sx * 0.1, 2.97, sz * 0.02), 0.07, 0.07, "steel")   # bracci obliqui
        m.box((sx * 0.7, 2.6, sz * 0.7), (0.22, 0.08, 0.22), "steel")
        m.cyl((sx * 0.7, 2.6, sz * 0.7), 0.03, 0.2, "steel", axis="Y", verts=8)
m.box((0, 2.98, 0), (0.46, 0.12, 0.34), "steel")                            # traversa
m.box((0, 3.05, 0), (0.30, 0.05, 0.22), "rust")
m.cyl((0, 3.12, 0), 0.075, 0.12, "iron", axis="Y", verts=12, r2=0.05)       # bussola (rope socket)
m.cyl((0, 3.19, 0), 0.04, 0.06, "iron", axis="Y", verts=10)
for sx in (-1, 1):
    m.cyl((sx * 0.2, 2.98, 0), 0.025, 0.4, "brass", axis="Z", verts=8)       # perni
    m.cyl((sx * 0.2, 2.98, 0.2), 0.04, 0.02, "steel_nb", axis="Z", verts=6)
m.box((0, 2.9, 0.0), (0.3, 0.012, 0.012), "black")

# ---------------- pattini di guida agli angoli (si impegnano nelle guide del pozzo)
for sx in (-1, 1):
    for sz in (-1, 1):
        for y in (0.2, 2.15):
            cx, cz = sx * 1.52, sz * 1.52
            m.box((cx, y, cz), (0.16, 0.32, 0.16), "iron")
            m.beam((sx * 1.40, y, sz * 1.40), (cx, y, cz), 0.07, 0.2, "steel")
            for a in (-1, 1):
                m.bolt((cx + a * 0.0, y + 0.1, cz), "+Y", r=0.015)
# ---------------- pannello comandi: piedistallo con testa inclinata
px, pz = -1.0, -1.2
m.box((px, 0.01, pz), (0.34, 0.02, 0.3), "steel")                           # basamento
for a in (-1, 1):
    for b in (-1, 1):
        m.bolt((px + a * 0.13, 0.025, pz + b * 0.11), "+Y", r=0.014)
m.box((px, 0.5, pz), (0.15, 0.96, 0.15), "paint")                           # colonna
m.box((px, 1.07, pz), (0.44, 0.24, 0.22), "paint")                          # cassa
m.box((px, 1.07, pz + 0.114), (0.38, 0.19, 0.012), "black")                 # pannello frontale
m.box((px, 1.19, pz), (0.3, 0.03, 0.14), "steel")                           # base della leva
m.cyl((px, 1.215, pz), 0.04, 0.03, "steel", axis="Y", verts=12)
# pulsanti
m.cyl((px - 0.12, 1.1, pz + 0.125), 0.024, 0.02, "green_nb", axis="Z", verts=14)
m.cyl((px + 0.11, 1.1, pz + 0.125), 0.036, 0.03, "red_nb", axis="Z", verts=16)
m.cyl((px + 0.11, 1.1, pz + 0.12), 0.048, 0.01, "yellow_nb", axis="Z", verts=16)
m.cyl((px - 0.04, 1.1, pz + 0.125), 0.016, 0.02, "black", axis="Z", verts=10)
def lamps(bm, mat):
    for dx, y in ((-0.12, 1.02), (-0.05, 1.02)):
        bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=0.014, matrix=mat @ Matrix.Translation((px + dx, y, pz + 0.125)))
m.mesh_emit("Spie", (0.9, 0.12, 0.05), 1.2, lamps)
m.text("RUN", 0.02, (px - 0.12, 1.155, pz + 0.121), "plate_nb")
m.text("STOP", 0.02, (px + 0.11, 1.045, pz + 0.121), "plate_nb")
m.text("LIFT 2", 0.028, (px, 0.84, pz + 0.076), "plate_nb")
m.box((px, 0.84, pz + 0.076), (0.2, 0.07, 0.006), "black")
m.text("LIFT 2", 0.028, (px, 0.84, pz + 0.081), "plate_nb")
for a in (-1, 1):
    m.rivet((px + a * 0.17, 1.15, pz + 0.121), "+Z", r=0.008)
    m.rivet((px + a * 0.17, 0.99, pz + 0.121), "+Z", r=0.008)
# cavo che esce dal fondo della cassa
m.cyl((px + 0.15, 0.55, pz - 0.0), 0.016, 1.0, "rubber_nb", axis="Y", verts=6)
m.cyl((px + 0.19, 0.95, pz), 0.02, 0.1, "steel_nb", axis="Y", verts=8)

# ---------------- corrimano interno sul lato -X
for z in (-1.1, 1.1):
    m.box((-1.33, 0.95, z), (0.06, 0.04, 0.04), "steel")
m.cyl((-1.31, 0.95, 0), 0.016, 2.2, "steel", axis="Z", verts=8)

finish(m, "elevator_cage")
