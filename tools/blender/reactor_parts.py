"""Sala reattore (reactor.gd _hall): reactor_core = cerchiatura del vessel (flangia centrale, cinque anelli con bulloni, 16 costole, zoccolo, coperchio con 37 attuatori delle barre di controllo e anello di sollevamento; il cilindro luminoso resta in codice, origine al centro della base, altezza 26 m);
reactor_pipe = tubo grande 16 m lungo Z (r 0,9) con cinque flange imbullonate, fasce isolanti e selle di appoggio; reactor_pipe_rust = tubo di 40 m (r 0,7) con sei flange, giunti e un volantino rosso; reactor_silo = silo olivastro r 2 alto 10 con anelli, scaletta a gabbia e cupola.
Coordinate scritte come in Godot, convertite (x,-z,y).  blender --background --python tools/blender/reactor_parts.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("lgrey", (0.55, 0.57, 0.58), 0.6, 0.2)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def gb(c, s, key, bev=0.0, ry=0.0):
    o = box((c[0], -c[2], c[1]), (s[0], s[2], s[1]), key, bev, add=False)
    o.rotation_euler = (0, 0, ry)       # rotazione attorno alla verticale
    return fin(o, key, bev, False)
def gcy(c, rad, ln, key, seg=24): return cyl((c[0], -c[2], c[1]), rad, ln, key, 'Z', seg)      # asse verticale
def gcz(c, rad, ln, key, seg=16): return cyl((c[0], -c[2], c[1]), rad, ln, key, 'Y', seg)      # asse lungo Z Godot
def core():
    gcy((0, 10, 0), 5.2, 1.0, "steel", 32)
    gcy((0, 0.35, 0), 5.5, 0.7, "steel", 32)
    for k in range(5):
        y = 3.0 + k * 4.0
        gcy((0, y, 0), 4.7, 0.5, "dark", 32)
        for b in range(24):
            a = math.tau * b / 24
            gcy((math.cos(a) * 4.72, y + 0.0, math.sin(a) * 4.72), 0.07, 0.62, "steel", 6)
    for k in range(16):
        ar = math.tau * k / 16
        gb((math.cos(ar) * 4.3, 10.0, math.sin(ar) * 4.3), (0.28, 19.0, 0.5), "steel", 0.03, -ar)
    for b in range(32):
        a = math.tau * b / 32
        gcy((math.cos(a) * 5.35, 0.7, math.sin(a) * 5.35), 0.1, 0.18, "dark", 6)
        gcy((math.cos(a) * 5.0, 10.55, math.sin(a) * 5.0), 0.08, 0.12, "dark", 6)
    gcy((0, 25, 0), 6.5, 1.0, "steel", 40)
    gcy((0, 25.55, 0), 6.0, 0.12, "dark", 40)
    for q in range(-4, 5):
        for r in range(-4, 5):
            x = q * 1.1 + (r % 2) * 0.55; z = r * 0.95
            if x * x + z * z < 5.2 ** 2:
                gcy((x, 25.8, z), 0.28, 0.5, "dark", 10); gcy((x, 26.1, z), 0.2, 0.12, "steel", 10)
    for b in range(24):
        a = math.tau * b / 24
        gcy((math.cos(a) * 6.3, 25.55, math.sin(a) * 6.3), 0.12, 0.15, "yellow", 6)
    done("reactor_core")
def flange(z, rad, key="dark"):
    gcz((0, 0, z), rad, 0.35, key, 20)
    for b in range(12):
        a = math.tau * b / 12
        gcz((math.cos(a) * rad * 0.88, math.sin(a) * rad * 0.88, z), 0.05, 0.42, "steel", 6)
def pipe_big():
    gcz((0, 0, 0), 0.9, 16.0, "steel", 24)
    for k in range(5): flange(-6.0 + k * 3.0, 1.15)
    for z in (-4.5, -1.5, 1.5, 4.5, 7.5): gcz((0, 0, z), 0.95, 0.5, "grey" if False else "lgrey", 24)
    for z in (-7.0, 0.0, 7.0): gb((0, -1.05, z), (1.6, 0.25, 0.6), "dark", 0.04)
    done("reactor_pipe")
def pipe_rust():
    gcz((0, 0, 0), 0.7, 40.0, "rust", 20)
    for k in range(6): flange(-17.0 + k * 6.5, 0.95)
    for k in range(10): gcz((0, 0, -19.0 + k * 4.2), 0.75, 0.2, "dark", 18)
    gcz((0, 0.78, 6.5), 0.45, 0.2, "red", 8)
    gb((0, 0.78, 6.5), (1.0, 0.1, 0.1), "red")
    for z in (-15.0, -5.0, 5.0, 15.0): gb((0, -0.78, z), (1.2, 0.2, 0.5), "dark", 0.03)
    done("reactor_pipe_rust")
def silo():
    gcy((0, 5, 0), 2.0, 10.0, "olive", 28)
    gcy((0, 10.15, 0), 1.9, 0.3, "olive", 28)
    gcy((0, 10.6, 0), 1.2, 0.6, "olive", 28)
    for y in (1.5, 4.0, 6.5, 9.0): gcy((0, y, 0), 2.06, 0.18, "dark", 28)
    gcy((0, 0.1, 0), 2.2, 0.2, "steel", 28)
    for b in range(4):
        a = b * math.pi / 2 + 0.4
        gb((math.cos(a) * 2.1, 0.8, math.sin(a) * 2.1), (0.3, 1.6, 0.3), "steel", 0.02, -a)
    for y in (1.2 + 0.4 * k for k in range(22)):     # scaletta a pioli sul lato -X
        gb((-2.12, y, 0), (0.06, 0.05, 0.6), "steel")
    for sz in (-0.3, 0.3): gb((-2.1, 4.8, sz), (0.04, 9.4, 0.04), "steel")
    done("reactor_silo")
core(); pipe_big(); pipe_rust(); silo()
