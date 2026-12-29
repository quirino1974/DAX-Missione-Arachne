"""Munizione COLPI DUM DUM (dev X, voce 153-155): cartuccia a espansione calibro 12 e scatola di cartucce.
  dd_shell_pc.glb  cartuccia con corpo nero, fascia rossa, ogiva d'argento con punta cava a croce in bocca (riconoscibile accanto alla rossa normale shell_pc)
  dd_box_pc.glb    scatola di cartone grigio-verde con fascia rossa, tre cartucce che sporgono e due appoggiate
Uso: blender -b --python dumdum.py -- q=alta|media|all [out=DIR] [part=shell|box]. Asse cartuccia +X come shell.py."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_hulldd(c):
    return _mat_out(c, (0.03, 0.03, 0.032), (0.18, 0.18, 0.19), 0.5, 0.0, 0.0, 1, 0.5, 0.3, dirt=(0.02, 0.02, 0.018), dirt_a=0.4)
def mat_redband(c):
    return _mat_out(c, (0.55, 0.02, 0.015), (0.8, 0.15, 0.1), 0.45, 0.0, 0.0, 1, 0.4, 0.3, dirt=(0.1, 0.02, 0.015), dirt_a=0.3)
def mat_card(c):
    r = _mat_out(c, (0.20, 0.21, 0.13), (0.34, 0.33, 0.22), 0.9, 0.0, 0.0, 1, 0.8, 0.6, dirt=(0.05, 0.045, 0.03), dirt_a=0.7)
    v = c.noise(400, 3, 0.6, 0.0, (1, 1, 1)); r["height"] = c.addv(r["height"], c.rng(v, 0.3, 0.7, 0.0, 0.5), clamp=False)
    return r
def mat_label(c):
    return _mat_out(c, (0.72, 0.64, 0.45), (0.8, 0.75, 0.6), 0.85, 0.0, 0.0, 1, 0.4, 0.3, dirt=(0.1, 0.08, 0.05), dirt_a=0.4)
MATLIB.update({"hulldd": mat_hulldd, "redband": mat_redband, "card": mat_card, "label": mat_label})
R = 0.0102

def cartridge(K, ox, oy, oz, rot=(0, 0, 0)):
    """Cartuccia dum dum con origine alla base in (ox,oy,oz); rot = rotazione dell'intera cartuccia (euler XYZ attorno all'origine)."""
    S = lambda x, y, z: None
    # per le rotazioni si costruisce in locale e si sposta con rot/centro nei parametri 'rot' delle primitive
    K.lathe((ox, oy, oz), [(0.0, 0.0), (0.0, R + 0.0006), (0.0012, R + 0.0008), (0.0024, R + 0.0008), (0.0026, R), (0.0185, R), (0.0185, R)], "brass", "X", 28, rot=rot)
    K.lathe((ox, oy, oz), [(0.0185, R), (0.0191, R * 1.002), (0.060, R * 1.001), (0.0605, R * 0.99), (0.0640, R * 0.96)], "hulldd", "X", 28, rot=rot)
    K.lathe((ox, oy, oz), [(0.0345, R * 1.003), (0.0345, R * 1.012), (0.0445, R * 1.012), (0.0445, R * 1.003)], "redband", "X", 28, rot=rot)
    K.lathe((ox, oy, oz), [(0.0, 0.0), (-0.0006, 0.0), (-0.0006, 0.0034), (0.0, 0.0034)], "steel", "X", 16, rot=rot)
    # ogiva d'argento sporgente con incavo a croce
    K.lathe((ox, oy, oz), [(0.0640, R * 0.96), (0.0640, R * 0.7), (0.0685, R * 0.62), (0.0725, R * 0.4), (0.0745, R * 0.26), (0.0745, R * 0.12), (0.0715, R * 0.1)], "steel", "X", 20, rot=rot)

def build_shell():
    K = Kit("dd_shell_pc", ["brass", "hulldd", "redband", "steel", "black"])
    cartridge(K, 0, 0, 0)
    K.box((0.0742, 0, 0), (0.0012, 0.0045, 0.0007), "black", bev=0.0)
    K.box((0.0742, 0, 0), (0.0012, 0.0007, 0.0045), "black", bev=0.0)
    return K

def build_box():
    K = Kit("dd_box_pc", ["card", "redband", "label", "black", "brass", "hulldd", "steel"])
    W, D, H = 0.17, 0.085, 0.052                         # scatola: lunga 17 cm (X), larga 8,5 (Y), alta 5,2 (Z)
    K.box((0, 0, H / 2), (W, D, H), "card", bev=0.0016)
    K.box((0, 0, H + 0.0012), (W * 1.005, D * 1.005, 0.0045), "card", bev=0.0014)               # coperchio che sporge un poco
    K.box((0, 0, H * 0.58), (W * 0.2, D * 1.012, H * 0.9), "redband", bev=0.0007)                # fascia rossa attorno
    K.box((0.0, D / 2 + 0.0004, H * 0.55), (W * 0.52, 0.0012, H * 0.55), "label", bev=0.0004)    # etichetta sul lato lungo
    K.box((0.0, -D / 2 - 0.0004, H * 0.55), (W * 0.52, 0.0012, H * 0.55), "label", bev=0.0004)
    for sy in (-1, 1):                                    # righe di testo simulate sull'etichetta
        for k in range(3):
            K.box((-0.02 + k * 0.004, sy * (D / 2 + 0.0011), H * 0.6 - k * 0.0095), (W * (0.40 - 0.07 * k), 0.0006, 0.0028), "black", bev=0.0)
        K.box((0.062, sy * (D / 2 + 0.0011), H * 0.62), (0.018, 0.0006, 0.018), "redband", bev=0.0)   # bollino rosso
    # cartucce dum dum: tre sul coperchio, appoggiate (come una scatola aperta)
    zc = H + 0.0034 + R
    for i, yy in enumerate((-0.027, 0.0, 0.027)):
        cartridge(K, -0.034, yy, zc, rot=(0, 0, 0))
    cartridge(K, -0.034, 0.0135, zc + 0.0204, rot=(0, 0, 0))
    cartridge(K, -0.034, -0.0135, zc + 0.0204, rot=(0, 0, 0))
    return K

def _export(K, size_hi, size_med):
    kv = run_args(); q = kv.get("q", "alta")
    name = K.name
    outp = (lambda s: os.path.join(kv["out"], name + s + ".glb")) if kv.get("out") else (lambda s: default_out(name, s))
    if q in ("alta", "all"):
        bake_and_export(K, outp(""), size=int(kv.get("size", size_hi)), samples=int(kv.get("samples", 32)))
    if q in ("media", "all"):
        bake_and_export(K, outp("_med"), size=size_med, samples=16, decimate=float(kv.get("ratio", 0.6)))

reset()
which = run_args().get("part", "all")
if which in ("shell", "all"):
    _export(build_shell(), 256, 256)
    if which == "all": reset()
if which in ("box", "all"):
    _export(build_box(), 512, 256)
