"""Passerella portacavi da soffitto (cable_tray_a/b, 4,7 m lungo Z, origine al centro del fondo) con fianchi, traversini e cinque cavi di colore e spessore diversi, e tubo a parete (pipe_run_a grigio 7,6 m, pipe_run_b giallo sottile) con flange, tappo e staffe.
Usati dal corridoio delle scale della stazione energia (convoy.gd). Coordinate scritte come in Godot, convertite (x,-z,y).  blender --background --python tools/blender/cable_tray.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.32, 0.34, 0.35), 0.55, 0.3); mat("blue", (0.05, 0.12, 0.45), 0.6, 0.1)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def gb(c, s, key, bev=0.0):
    return box((c[0], -c[2], c[1]), (s[0], s[2], s[1]), key, bev)
def gcz(c, rad, ln, key, seg=12):      # lungo Z Godot
    return cyl((c[0], -c[2], c[1]), rad, ln, key, 'Y', seg)
def gcx(c, rad, ln, key, seg=10):      # lungo X
    return cyl((c[0], -c[2], c[1]), rad, ln, key, 'X', seg)
def tray(name, cols, off):
    L = 4.7
    gb((0, 0, 0), (0.62, 0.05, L), "steel", 0.006)
    for sx in (-1, 1):
        gb((sx * 0.3, 0.06, 0), (0.03, 0.14, L), "steel", 0.005)
        gb((sx * 0.3, 0.13, 0), (0.07, 0.025, L), "steel", 0.004)       # bordo ripiegato
    for k in range(8): gb((0, -0.04, -L / 2 + 0.3 + k * 0.58), (0.66, 0.03, 0.05), "steel", 0.004)
    for k in range(5):
        gcz((-0.2 + k * 0.1, 0.08, 0), 0.04 + 0.012 * ((k + off) % 3), L - 0.05, cols[k], 10)
    for z in (-1.6, 1.6):      # fascette
        for k in range(5): gb((-0.2 + k * 0.1, 0.1, z), (0.1, 0.1, 0.015), "dark")
    done(name)
def pipe(name, rad, key, sgn=1):
    L = 7.6
    gcz((0, 0, 0), rad, L, key, 16)
    for z in (-L / 2 + 0.04, L / 2 - 0.04): gcz((0, 0, z), rad * 1.4, 0.08, "steel", 16)
    for z in (-2.5, 0.0, 2.5):
        gcz((0, 0, z), rad * 1.25, 0.06, "dark", 14)
        gb((sgn * (rad + 0.1), 0, z), (0.2, 0.05, 0.06), "dark", 0.005)
        gb((sgn * (rad + 0.21), 0, z), (0.02, 0.14, 0.12), "steel")
    for k in range(10):          # giunti
        gcz((0, 0, -L / 2 + 0.8 + k * 0.7), rad * 1.12, 0.03, "steel", 14)
    done(name)
tray("cable_tray_a", ["dark", "red", "rust", "grey", "yellow"], 0)
tray("cable_tray_b", ["blue", "dark", "red", "dark", "grey"], 1)
pipe("pipe_run_a", 0.07, "grey"); pipe("pipe_run_b", 0.045, "yellow")
