"""Tombino aperto - pista C. blender -b --python manhole_pc.py -- w=frame|lid|grate q=alta|media [size=1024]
Frame: piastra quadrata 1,5 m con foro tondo vero, anello di battuta con bulloni, pozzo di mattoni profondo 3,2 m con scaletta, tubo con flange che attraversa il pozzo, cavi.
Lid: coperchio in ghisa spesso 5 cm con smusso, rilievi antiscivolo, anello di presa. Grate: griglia a lamelle con spessore reale e costole.
Origine al centro della bocca, a filo pavimento, Z su (Godot: Y su)."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_castiron(c): return _mat_out(c, (0.055, 0.05, 0.045), (0.32, 0.3, 0.28), 0.58, (0.7, 1.0), 0.0, 1, 0.7, 0.3, dirt=(0.12, 0.05, 0.02), dirt_a=0.65, scr=0.35)
def mat_brick(c):
    nt = c.nt
    mp = N(nt, "ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1.0, 1.0, 1.0)
    L(nt, c.obj, mp.inputs["Vector"])
    br = N(nt, "ShaderNodeTexBrick"); br.offset = 0.5; br.squash = 1.0
    br.inputs["Scale"].default_value = 3.2; br.inputs["Mortar Size"].default_value = 0.025; br.inputs["Brick Width"].default_value = 0.5; br.inputs["Row Height"].default_value = 0.25
    br.inputs["Color1"].default_value = (0.30, 0.13, 0.09, 1); br.inputs["Color2"].default_value = (0.24, 0.1, 0.075, 1); br.inputs["Mortar"].default_value = (0.19, 0.18, 0.16, 1)
    L(nt, mp.outputs["Vector"], br.inputs["Vector"])
    n = c.noise(25, 5, 0.6); gr = c.noise(2.5, 3, 0.55)
    col = c.mixc(c.rng(gr, 0.3, 0.7, 0.0, 0.5), br.outputs["Color"], (0.1, 0.12, 0.08))          # muschio/umidita'
    col = c.mixc(c.mulv(c.cav, 0.5), col, (0.02, 0.018, 0.015))
    h = c.addv(c.mulv(br.outputs["Fac"], -0.7), c.mulv(n, 0.35), clamp=False)
    return {"color": col, "rough": c.rng(n, 0.3, 0.7, 0.8, 1.0), "metal": 0.0, "height": h, "bump": 0.9}
MATLIB.update({"castiron": mat_castiron, "brick": mat_brick})

kv = run_args(); w = kv.get("w", "frame")
reset()
K = Kit("manhole_%s_pc" % w, ["castiron", "brick", "rustiron", "galv", "steel_dull", "black"])
PIPE_Z = -1.35
if w == "frame":
    H = 0.75
    # piastra quadrata: 4 fasce attorno al foro quadrato 0,9, coperte dall'anello tondo
    for (cx, cy, sx, sy) in ((0, 0.6, 1.5, 0.3), (0, -0.6, 1.5, 0.3), (0.6, 0, 0.3, 0.9), (-0.6, 0, 0.3, 0.9)):
        K.box((cx, cy, 0.02), (sx, sy, 0.04), "castiron", bev=0.004, seg=2)
    K.lathe((0, 0, 0.0), [(0, 0.45), (0.04, 0.45), (0.04, 0.72), (0.0, 0.72), (0, 0.45)], "castiron", "Z", 64)
    # anello di battuta rialzato con smusso e tacca di sede
    K.lathe((0, 0, 0.04), [(0, 0.45), (0.032, 0.45), (0.04, 0.47), (0.04, 0.53), (0.032, 0.55), (0, 0.55), (0, 0.45)], "castiron", "Z", 64)
    # rilievo antiscivolo a rombi sulla piastra (piccoli dossi)
    for i in range(-6, 7):
        for j in range(-6, 7):
            x, y = i * 0.1, j * 0.1
            if math.hypot(x, y) > 0.62 and abs(x) < 0.72 and abs(y) < 0.72 and (i + j) % 2 == 0:
                K.box((x, y, 0.043), (0.05, 0.012, 0.006), "castiron", rot=(0, 0, 0.78 if i % 2 else -0.78), bev=0.0015, seg=1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.cyl((sx * 0.68, sy * 0.68, 0.047), 0.022, 0.014, "steel_dull", "Z", 6, bev=0.0015)            # bulloni esagonali
            K.cyl((sx * 0.68, sy * 0.68, 0.039), 0.03, 0.004, "steel_dull", "Z", 24, bev=0.0008)
    # pozzo di mattoni: parete spessa con bordo, profondo 3,2 m
    K.lathe((0, 0, -3.2), [(0, 0.45), (3.2, 0.45), (3.2, 0.56), (0, 0.56), (0, 0.45)], "brick", "Z", 48)
    K.lathe((0, 0, -3.26), [(0, 0.0), (0, 0.5), (0.06, 0.5), (0.06, 0.0), (0, 0.0)], "black", "Z", 24) if False else K.cyl((0, 0, -3.15), 0.46, 0.06, "black", "Z", 36, bev=0.004)
    # scaletta a pioli sulla parete -X: due montanti e pioli, con staffe
    for sy in (-0.16, 0.16):
        K.rod((-0.40, sy, -0.15), (-0.40, sy, -3.0), 0.012, "rustiron", 8)
    for k in range(10):
        z = -0.3 - k * 0.28
        K.rod((-0.40, -0.17, z), (-0.40, 0.17, z), 0.0095, "rustiron", 8)
        for sy in (-0.16, 0.16): K.box((-0.425, sy, z), (0.04, 0.03, 0.02), "rustiron", bev=0.002)
    # tubo che attraversa il pozzo (asse Y) con flange, bulloni e giunto
    K.rod((0.0, -0.62, PIPE_Z), (0.0, 0.62, PIPE_Z), 0.105, "galv", 20)
    for yy in (-0.3, 0.3):
        K.cyl((0.0, yy, PIPE_Z), 0.15, 0.03, "galv", "Y", 24, bev=0.003)
        for a in range(8):
            ang = a * PI / 4
            K.cyl((0.128 * math.cos(ang), yy, PIPE_Z + 0.128 * math.sin(ang)), 0.014, 0.012, "steel_dull", "Y", 6, bev=0.001)
    K.cyl((0.0, 0.0, PIPE_Z), 0.118, 0.12, "rustiron", "Y", 24, bev=0.004)
    K.rod((0.0, 0.0, PIPE_Z - 0.105), (0.0, 0.0, -2.2), 0.045, "galv", 12)                                  # diramazione verso il fondo
    K.cyl((0.0, 0.0, -2.2), 0.075, 0.025, "galv", "Z", 16, bev=0.002)
    # cavi in fascio lungo la parete +X
    for k, dy in enumerate((-0.05, 0.0, 0.05)):
        K.rod((0.42, dy, -0.12), (0.43, dy, -1.0), 0.011, "black", 8)
        K.rod((0.43, dy, -1.0), (0.38, dy + 0.02, PIPE_Z + 0.1), 0.011, "black", 8)
elif w == "lid":
    K.cyl((0, 0, 0.0), 0.5, 0.05, "castiron", "Z", 64, bev=0.007, bseg=2)
    K.lathe((0, 0, -0.012), [(0, 0.0), (0, 0.46), (0.012, 0.47), (0.012, 0.0)], "castiron", "Z", 48) if False else None
    # rilievi antiscivolo: dossi in file sfalsate
    for i in range(-8, 9):
        for j in range(-8, 9):
            x, y = i * 0.055, j * 0.055 + (0.0275 if i % 2 else 0.0)
            if math.hypot(x, y) < 0.41:
                K.cyl((x, y, 0.028), 0.012, 0.007, "castiron", "Z", 10, bev=0.0015)
    # croce di nervature in rilievo e anello esterno
    K.box((0, 0, 0.03), (0.82, 0.03, 0.012), "castiron", bev=0.003)
    K.box((0, 0, 0.03), (0.03, 0.82, 0.012), "castiron", bev=0.003)
    K.torus((0, 0, 0.026), 0.43, 0.008, "castiron", "Z", 64, 8)
    K.torus((0, 0, 0.026), 0.485, 0.005, "castiron", "Z", 64, 8)
    # due tacche per il gancio con anello
    for sx in (-1, 1):
        K.box((sx * 0.36, 0, 0.026), (0.07, 0.032, 0.012), "black", bev=0.002)
        K.torus((sx * 0.36, 0, 0.034), 0.02, 0.004, "castiron", "X", 20, 8)
    K.cyl((0, 0, -0.03), 0.45, 0.012, "rustiron", "Z", 48, bev=0.002)
else:  # grate
    R = 0.5
    K.lathe((0, 0, -0.025), [(0, R - 0.06), (0.05, R - 0.06), (0.05, R), (0, R), (0, R - 0.06)], "castiron", "Z", 64)
    n = 11
    for i in range(n):
        y = -0.4 + i * 0.08
        ch = math.sqrt(max(R - 0.045, 0.01) ** 2 - y * y) * 2.0
        if ch > 0.1:
            K.box((0, y, 0.0), (ch, 0.028, 0.05), "castiron", bev=0.004, seg=2)          # lamelle (spessore 5 cm: sezione reale)
    for sx in (-0.26, 0.0, 0.26):
        ch = math.sqrt(max(R - 0.045, 0.01) ** 2 - sx * sx) * 2.0
        K.box((sx, 0, -0.012), (0.03, ch, 0.026), "castiron", bev=0.003)                 # costole di sostegno sotto
    K.torus((0, 0, 0.0), 0.5, 0.006, "castiron", "Z", 64, 8)
    for ang in (0.4, 2.0, 3.6, 5.2):
        K.cyl((0.46 * math.cos(ang), 0.46 * math.sin(ang), 0.027), 0.016, 0.006, "steel_dull", "Z", 6, bev=0.001)
go(K, "manhole_%s_pc" % w)
