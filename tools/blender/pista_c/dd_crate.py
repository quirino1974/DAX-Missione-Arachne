"""Casse di munizioni COLPI DUM DUM (dev X, voce 167): cassa militare verde oliva con maniglie di corda, chiusure d'acciaio, fasce rosse
e la scritta stencil bianca "DUM DUM" / "<N> ROUNDS" sui due lati lunghi e sul coperchio (lettere vere in geometria, leggibili).
  dd_crate50_pc.glb / dd_crate50_open_pc.glb   cassa grande da 50 (ufficio dell'amministrazione), chiusa e aperta (coperchio rialzato, 50 cartucce in piedi)
  dd_crate20_pc.glb / dd_crate20_open_pc.glb   cassa piu' piccola da 20 (sala giochi)
Uso: blender -b --python dd_crate.py -- n=50|20 open=0|1 [out=DIR] [size=512]. Asse lungo X, larghezza Y, su Z."""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_paint(c):
    return _mat_out(c, (0.9, 0.9, 0.84), (0.9, 0.9, 0.84), 0.8, 0.0, 0.0, 1, 0.3, 0.2, dirt=(0.12, 0.11, 0.09), dirt_a=0.55)
def mat_hulldd(c):
    return _mat_out(c, (0.03, 0.03, 0.032), (0.18, 0.18, 0.19), 0.5, 0.0, 0.0, 1, 0.5, 0.3, dirt=(0.02, 0.02, 0.018), dirt_a=0.4)
def mat_redband(c):
    return _mat_out(c, (0.55, 0.02, 0.015), (0.8, 0.15, 0.1), 0.45, 0.0, 0.0, 1, 0.4, 0.3, dirt=(0.1, 0.02, 0.015), dirt_a=0.3)
def mat_olivec(c):
    return _mat_out(c, (0.05, 0.07, 0.025), (0.25, 0.27, 0.2), 0.7, 0.0, 0.0, 1, 0.8, 0.3, dirt=(0.02, 0.02, 0.012), dirt_a=0.6)
MATLIB.update({"olivec": mat_olivec, "paint": mat_paint, "hulldd": mat_hulldd, "redband": mat_redband})

G = {
 "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
 "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
 "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
 "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
 "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
 "N": ["10001", "11001", "10101", "10101", "10011", "10001", "10001"],
 "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
 "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
 "2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
 "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
 "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
 " ": ["00000"] * 7,
}

def text(K, s, cx, cz, p, face, mat="paint", y0=0.0):
    """Scrive s centrato in (cx, cz) con pixel p. face: -y (letto da chi guarda verso +y), +y, top (cz = y)."""
    n = len(s); w = n * 6 - 1
    for i, ch in enumerate(s):
        rows = G[ch]
        for r in range(7):
            for cc in range(5):
                if rows[r][cc] != "1": continue
                u = (i * 6 + cc - (w - 1) / 2.0) * p          # verso destra del lettore
                v = (3 - r) * p                               # verso l'alto del testo
                if face == "-y":   K.box((cx + u, -y0, cz + v), (p * 1.02, 0.0014, p * 1.02), mat, bev=0.0)
                elif face == "+y": K.box((cx - u, y0, cz + v), (p * 1.02, 0.0014, p * 1.02), mat, bev=0.0)
                else:              K.box((cx + u, cz + v, y0), (p * 1.02, p * 1.02, 0.0014), mat, bev=0.0)

def build(n, openl):
    S = 1.0 if n >= 50 else 0.8
    K = Kit("dd_crate%d%s_pc" % (n, "_open" if openl else ""), ["olivec", "wood", "steel_dull", "paint", "rope", "redband", "hulldd", "brass", "steel", "black"])
    L, W, H = 0.30 * S, 0.16 * S, 0.14 * S
    t = 0.012 * S
    K.box((0, 0, H / 2 - 0.004), (L, W, H - 0.008), "olivec", bev=0.0014)
    K.box((0, 0, 0.003), (L * 1.02, W * 1.02, 0.006), "wood", bev=0.001)                 # slitte di legno sotto
    for sx in (-1, 1):
        K.box((sx * (L / 2 - 0.016 * S), 0, H / 2 - 0.004), (0.018 * S, W * 1.03, H - 0.012), "olivec", bev=0.001)   # montanti di testa
        K.box((sx * (L / 2 + 0.003), 0, H * 0.7), (0.010 * S, 0.05 * S, 0.034 * S), "steel_dull", bev=0.001)      # attacco della maniglia
        K.torus((sx * (L / 2 + 0.014 * S), 0, H * 0.62), 0.028 * S, 0.0045, "rope", axis="X", seg=20, rseg=8)
    # coperchio e chiusure
    zt = H - 0.008
    if not openl:
        K.box((0, 0, zt + t / 2), (L * 1.01, W * 1.01, t), "olivec", bev=0.0012)
        K.box((0, 0, zt + t + 0.0015), (L * 0.9, W * 0.82, 0.003), "olivec", bev=0.0008)
    else:
        hy, hz = W / 2, zt
        a = -math.radians(112)
        cy, cz = -W / 2, t / 2
        cyo = cy * math.cos(a) - cz * math.sin(a); czo = cy * math.sin(a) + cz * math.cos(a)
        K.box((0, hy + cyo, hz + czo), (L * 1.01, W * 1.01, t), "olivec", bev=0.0012, rot=(a, 0, 0))
        # interno: cassa vuota con vassoio e 50/20 cartucce in piedi
        K.box((0, 0, 0.040 * S), (L - 0.04 * S, W - 0.03 * S, 0.004), "black", bev=0.0)
        cols, rows = (10, 5) if n >= 50 else (5, 4)
        pitch = 0.0216
        for i in range(cols):
            for j in range(rows):
                x = (i - (cols - 1) / 2.0) * pitch; y = (j - (rows - 1) / 2.0) * pitch
                z0 = 0.044 * S
                K.cyl((x, y, z0 + 0.009), 0.0102, 0.018, "brass", axis="Z", seg=10, bev=0.0)
                K.cyl((x, y, z0 + 0.018 + 0.021), 0.0102, 0.042, "hulldd", axis="Z", seg=10, bev=0.0)
                K.cyl((x, y, z0 + 0.0425), 0.0104, 0.009, "redband", axis="Z", seg=10, bev=0.0)
                K.cyl((x, y, z0 + 0.0605 + 0.006), 0.0095, 0.012, "steel", axis="Z", seg=10, rad2=0.003, bev=0.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.box((sx * L * 0.28, sy * (W / 2 + 0.003), zt - 0.012 * S), (0.034 * S, 0.006, 0.050 * S), "steel_dull", bev=0.0012)
            K.box((sx * L * 0.28, sy * (W / 2 + 0.0065), zt + 0.004 * S), (0.040 * S, 0.004, 0.012 * S), "steel", bev=0.0008)
            K.screw((sx * L * 0.28, sy * (W / 2 + 0.0085), zt - 0.02 * S), (0, sy, 0), 0.0035 * S, "steel", cross=True, h=0.0015)
    # fasce rosse (munizione speciale) e scritte
    for sy in (-1, 1):
        K.box((0, sy * (W / 2 + 0.0007), H * 0.83), (L * 0.97, 0.0014, 0.014 * S), "redband", bev=0.0)
        K.box((0, sy * (W / 2 + 0.0007), H * 0.10), (L * 0.97, 0.0014, 0.010 * S), "redband", bev=0.0)
    p1 = 0.0054 * S / 0.8 * 0.8 if False else 0.0058 * S
    p2 = 0.0044 * S
    line2 = "%d ROUNDS" % n
    for face in ("-y", "+y"):
        text(K, "DUM DUM", 0, H * 0.62, p1, face, y0=W / 2 + 0.0007)
        text(K, line2, 0, H * 0.62 - 0.0435 * S, p2, face, y0=W / 2 + 0.0007)
    if not openl:
        text(K, "DUM DUM", 0, 0.026 * S, 0.0052 * S, "top", y0=zt + t + 0.0035)
        text(K, line2, 0, -0.026 * S, 0.0040 * S, "top", y0=zt + t + 0.0035)
    return K

reset()
kv = run_args()
n = int(kv.get("n", 50)); ol = int(kv.get("open", 0)) == 1
K = build(n, ol)
outp = os.path.join(kv["out"], K.name + ".glb") if kv.get("out") else default_out(K.name, "")
bake_and_export(K, outp, size=int(kv.get("size", 512)), samples=int(kv.get("samples", 24)))
