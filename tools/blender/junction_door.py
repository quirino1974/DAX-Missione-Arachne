# Le due saracinesche del bivio (STATION e DATA CENTER) con scritte a stencil dipinte e cotte nella texture, e il loro telaio.
# Fronte verso -Y (nel gioco, ruotato di -90 gradi, verso il salone). Larghezza X, Z su, origine a terra al centro del vano (2,4 x 2,6 m).
# Uso: VARIANT=station|datacenter|frame blender -b --python junction_door.py -- <uscita.glb>
import os, sys, random
_D = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(_D, "_mdsc_head.py")).read(), "head", "exec"), globals())
VAR = os.environ.get("VARIANT", "station")
SZ = int(os.environ.get("SZ", "512" if VAR == "frame" else "1024"))
OBJNAME = "Telaio" if VAR == "frame" else "Saracinesca"
CHIP = (0.60, 0.66)
PCOL = {"station": (0.13, 0.17, 0.09), "datacenter": (0.09, 0.13, 0.17), "frame": (0.11, 0.12, 0.12)}[VAR]
CHIPC = (0.22, 0.11, 0.05)
MATS["door"] = newmat("Porta", PCOL, 0.2, 0.6)
MATS["bar"] = newmat("Barra", tuple(c * 1.5 for c in PCOL), 0.3, 0.55)
MATS["yellow"] = newmat("Giallo", (0.8, 0.55, 0.03), 0.0, 0.55)
MATS["red"] = MATS.get("red") or newmat("Rosso", (0.5, 0.03, 0.03), 0.0, 0.5)
EXTRA_KIND = {"Porta": (PCOL, (0.3, 0.19, 0.1), 0.6, 0.2),
              "Barra": (tuple(c * 1.5 for c in PCOL), (0.45, 0.42, 0.36), 0.55, 0.35),
              "Giallo": ((0.8, 0.55, 0.03), (0.4, 0.3, 0.15), 0.55, 0.0),
              "Decal": ((0.82, 0.8, 0.7), (0.5, 0.47, 0.4), 0.55, 0.0),
              "Rosso": ((0.55, 0.05, 0.03), (0.3, 0.1, 0.08), 0.5, 0.0)}
rnd = random.Random(11)

def quad(pts, key, y):
    me = bpy.data.meshes.new("q")
    me.from_pydata([(x, y, z) for x, z in pts], [], [list(range(len(pts)))])
    o = bpy.data.objects.new("q", me)
    bpy.context.collection.objects.link(o)
    return fin(o, key, 0, 1)

def painted(body, size, z, key, x=0.0, maxw=1.95, drips=6):
    """scritta a stencil verniciata a filo della lamiera, con colature"""
    text(body, size, Vector((x, -0.0515, z)), ((1, 0, 0), (0, 0, -1), (0, 1, 0)), key)
    o = bpy.context.object
    bpy.context.view_layer.update()
    vs = [o.matrix_world @ v.co for v in o.data.vertices]
    w = max(v.x for v in vs) - min(v.x for v in vs)
    if w > maxw:
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            p.x = x + (p.x - x) * maxw / w
            v.co = o.matrix_world.inverted() @ p
        vs = [o.matrix_world @ v.co for v in o.data.vertices]
    lo = min(v.z for v in vs)
    low = [v for v in vs if v.z < lo + size * 0.05]
    for v in rnd.sample(low, min(drips, len(low))):
        ln, wd = rnd.uniform(0.03, 0.13) * (size / 0.25), rnd.uniform(0.005, 0.011)
        quad([(v.x - wd / 2, v.z + 0.004), (v.x + wd / 2, v.z + 0.004), (v.x + wd * 0.18, v.z - ln), (v.x - wd * 0.18, v.z - ln)], key, -0.0513)

def rivet(x, y, z, r=0.018, key="steel"):
    cyl((x, y, z), r, 0.016, key, "Y", 8, 0.003)

def hazard(x0, x1, z0, z1, y, step=0.2):
    quad([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], "yellow", y)
    x = x0 - (z1 - z0)
    while x < x1:
        pts = [(x, z0), (x + step / 2, z0), (x + step / 2 + (z1 - z0), z1), (x + (z1 - z0), z1)]
        for lim, less in ((x0, False), (x1, True)):
            out = []
            for i in range(len(pts)):
                a, b = pts[i], pts[(i + 1) % len(pts)]
                ia, ib = (a[0] <= lim) == less, (b[0] <= lim) == less
                if ia: out.append(a)
                if ia != ib:
                    t = (lim - a[0]) / (b[0] - a[0])
                    out.append((lim, a[1] + (b[1] - a[1]) * t))
            pts = out
            if len(pts) < 3: break
        if len(pts) >= 3:
            quad(pts, "trim", y - 0.001)
        x += step

if VAR != "frame":
    box((0, 0, 1.3), (2.4, 0.1, 2.6), "door", 0.008)
    # cornice perimetrale e irrigidimenti chiodati (stanno fuori dalle fasce con le scritte)
    for x in (-1.12, 1.12):
        box((x, -0.062, 1.3), (0.12, 0.03, 2.58), "bar", 0.006)
        for k in range(17): rivet(x, -0.08, 0.1 + k * 0.152)
    for z, h in ((2.53, 0.12), (2.38, 0.05), (1.36, 0.045), (0.9, 0.05), (0.45, 0.07)):
        box((0, -0.062, z), (2.12, 0.026, h), "bar", 0.005)
        for k in range(15): rivet(-0.98 + k * 0.14, -0.078, z, 0.012)
    for x in (-0.7, 0.0, 0.7):
        box((x, -0.06, 0.67), (0.06, 0.02, 0.4), "bar", 0.004)          # costole del pannello basso
    # rulli di scorrimento ai lati
    for x in (-1.17, 1.17):
        for z in (0.3, 1.3, 2.3):
            box((x, -0.072, z), (0.06, 0.03, 0.2), "trim", 0.004)
            cyl((x, -0.074, z), 0.028, 0.04, "steel", "X", 12, 0.004)
    # serratura con lettore di tessere, a filo: piastra, fessura, toppa, spie, chiavistello
    box((0.83, -0.068, 1.08), (0.3, 0.035, 0.36), "bar", 0.008)
    for dx in (-0.12, 0.12):
        for dz in (-0.15, 0.15): rivet(0.83 + dx, -0.088, 1.08 + dz, 0.011)
    box((0.83, -0.088, 1.15), (0.17, 0.008, 0.1), "trim", 0.003)
    box((0.83, -0.093, 1.14), (0.12, 0.004, 0.014), "steel", 0)
    box((0.79, -0.093, 1.182), (0.022, 0.006, 0.014), "red", 0)
    box((0.87, -0.093, 1.182), (0.022, 0.006, 0.014), "trim", 0)
    cyl((0.83, -0.088, 1.0), 0.038, 0.012, "steel", "Y", 16, 0.003)
    box((0.83, -0.095, 0.995), (0.01, 0.004, 0.034), "trim", 0)
    box((1.02, -0.085, 1.08), (0.22, 0.02, 0.045), "steel", 0.006)
    # maniglione di sollevamento
    for x in (-0.3, 0.3): box((x, -0.078, 0.56), (0.035, 0.06, 0.05), "trim", 0.005)
    cyl((0, -0.1, 0.56), 0.017, 0.66, "steel", "X", 10, 0.004)
    hazard(-1.06, 1.06, 0.08, 0.34, -0.052)
    # scritte
    if VAR == "station":
        painted("STATION", 0.34, 2.13, "decal", drips=8)
        painted("LABORATORY LINE - TRACK 1", 0.14, 1.8, "decal", drips=4)
        painted("<<<", 0.34, 1.155, "yellow", x=-0.35, drips=3)
        num = "SH-01"
    else:
        painted("DATA CENTER", 0.28, 2.13, "decal", drips=8)
        painted("SERVER HALL - LEVEL 2", 0.14, 1.8, "decal", drips=4)
        painted(">>>", 0.34, 1.155, "yellow", x=-0.35, drips=3)
        num = "SH-02"
    painted("KEY REQUIRED", 0.17, 1.56, "red", drips=7)
    painted("BLAST SHUTTER " + num, 0.07, 0.76, "decal", x=-0.35, maxw=0.62, drips=0)
    painted("KEEP CLEAR", 0.07, 0.76, "decal", x=0.35, maxw=0.62, drips=0)
    # graffi sopra la vernice e ammaccature scure in basso
    for k in range(90):
        x, z = rnd.uniform(-1.02, 0.95), rnd.uniform(0.38, 2.3)
        ln, a = rnd.uniform(0.04, 0.22), rnd.uniform(-0.45, 0.45)
        dx, dz = ln * math.cos(a), ln * math.sin(a)
        w = rnd.uniform(0.0015, 0.0035)
        quad([(x, z), (x + dx, z + dz), (x + dx, z + dz + w * 0.3), (x, z + w)], "bar" if k % 3 else "door", -0.0522)
    # retro
    for z in (0.3, 1.3, 2.3):
        box((0, 0.062, z), (2.2, 0.025, 0.1), "bar", 0.005)
else:
    for s in (-1, 1):
        box((s * 1.255, -0.13, 1.34), (0.11, 0.06, 2.68), "door", 0.008)
        box((s * 1.305, -0.115, 1.34), (0.025, 0.04, 2.68), "bar", 0.004)
        for k in range(12): rivet(s * 1.25, -0.165, 0.2 + k * 0.22, 0.016)
        hazard(s * 1.255 - 0.045, s * 1.255 + 0.045, 0.05, 0.9, -0.162, 0.16)
        box((s * 1.255, -0.13, 0.02), (0.18, 0.1, 0.04), "bar", 0.006)
    box((0, -0.13, 2.66), (2.62, 0.06, 0.12), "door", 0.008)
    for k in range(13): rivet(-1.14 + k * 0.19, -0.165, 2.66, 0.016)
    box((0, -0.09, 0.006), (2.4, 0.16, 0.012), "bar", 0.002)      # soglia
    for x in (-0.55, 0.55):                                          # lampade di stato sull'architrave
        box((x, -0.168, 2.66), (0.16, 0.02, 0.07), "trim", 0.006)
        box((x, -0.181, 2.66), (0.11, 0.008, 0.035), "red", 0.002)
exec(compile(open(os.path.join(_D, "_mdsc_tail.py")).read(), "tail", "exec"), globals())
