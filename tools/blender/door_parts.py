"""Componenti delle porte del convoglio (_sala2_door): telaio con stipiti gialli di segnalazione (door_frame), cornice dell'anta blindata a vetri con fascia grigia, maniglione, zoccolo giallo e rete metallica
(door_glass_frame, origine sul piano dell'anta, 1,62 x 2,36 m; il vetro trasparente resta in codice), lettore a tastierino con LED rosso (door_reader). Fronte verso +Z Godot = -Y Blender.
blender --background --python tools/blender/door_parts.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.32, 0.34, 0.35), 0.55, 0.3); mat("wire", (0.35, 0.38, 0.4), 0.4, 0.8)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def frame():
    for jx in (-0.84, 0.84): box((jx, -0.07, 1.2), (0.18, 0.14, 2.4), "dark", 0.01)
    box((0, -0.07, 2.38), (1.86, 0.14, 0.18), "dark", 0.01)
    for hz in (-1.0, 1.0): box((hz * 0.84, -0.15, 0.3), (0.05, 0.02, 0.6), "yellow", 0.002)
    done("door_frame")
def glassf():
    lw, lh = 1.62, 2.36
    box((0, 0, 0.06), (lw, 0.06, 0.12), "dark", 0.008)
    box((0, 0, lh - 0.07), (lw, 0.06, 0.14), "dark", 0.008)
    for sx in (-1, 1): box((sx * (lw / 2 - 0.05), 0, lh / 2), (0.1, 0.06, lh), "dark", 0.008)
    box((0, 0, 1.1), (lw - 0.2, 0.07, 0.1), "grey", 0.008)
    box((lw / 2 - 0.2, -0.045, 1.1), (0.22, 0.04, 0.28), "steel", 0.01)
    box((0, -0.04, 0.2), (lw - 0.2, 0.02, 0.1), "yellow", 0.003)
    for wx in range(-5, 6): box((wx * 0.13, 0, lh / 2), (0.006, 0.004, lh - 0.3), "wire")
    for wy in range(14): box((0, 0, 0.25 + wy * 0.16), (lw - 0.22, 0.004, 0.006), "wire")
    done("door_glass_frame")
def reader():
    box((0, -0.05, 0), (0.22, 0.08, 0.46), "dark", 0.012)
    box((0, -0.095, 0.14), (0.16, 0.01, 0.09), "grey", 0.002)
    for kr in range(3):
        for kc in range(3): box((-0.06 + kc * 0.06, -0.093, 0.0 - kr * 0.05), (0.04, 0.01, 0.03), "grey", 0.003)
    box((0, -0.095, -0.2), (0.14, 0.012, 0.02), "red", 0.002)
    done("door_reader")
frame(); glassf(); reader()
