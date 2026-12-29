"""Moduli dei gusci a scatola (voci 30/59, dev DC): pannello di parete in cemento 2x2x0,2 con fori dei tiranti e giunto di getto, lastra di pavimento 2x2x0,1 con bulloni,
pannello grande 6x6x0,4 con nervature per la sala del reattore, cuore del reattore (cilindro r 4,2 h 20 con canali e fasce). La superficie 'concrete' prende il materiale della stanza (shell_kit.gd).
Assi: X larghezza, Z altezza, Y spessore (le facce sono +Y e -Y). Il cuore e' verticale (Z), origine al centro.
blender --background --python tools/blender/shell_set.py"""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("concrete", (0.42, 0.41, 0.38), 0.9, 0.0)
def reset():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def body(s, bev):
    box((0, 0, 0), s, "concrete", bev)
# parete
body((2.0, 0.2, 2.0), 0.012)
for f in (-1, 1):
    for x in (-0.5, 0.5):
        for z in (-0.5, 0.5):
            cyl((x, f * 0.1005, z), 0.042, 0.004, "concrete", 'Y', 10)
            cyl((x, f * 0.1025, z), 0.02, 0.004, "dark", 'Y', 8)
    box((0, f * 0.1005, 0.0), (1.98, 0.004, 0.012), "concrete")
export("shell_wall"); reset()
# pavimento (in Blender Z = spessore)
box((0, 0, 0), (2.0, 2.0, 0.1), "concrete", 0.008)
for x in (-0.9, 0.9):
    for y in (-0.9, 0.9):
        cyl((x, y, 0.0505), 0.022, 0.004, "dark", 'Z', 8)
export("shell_floor"); reset()
# pannello della sala del reattore
body((6.0, 0.4, 6.0), 0.05)
for f in (-1, 1):
    for x in (-2.85, 2.85):
        box((x, f * 0.215, 0), (0.3, 0.04, 5.9), "concrete", 0.012)
    for z in (-1.5, 1.5):
        box((0, f * 0.21, z), (5.4, 0.025, 0.14), "rust", 0.008)
        for x in (-2.2, -1.1, 0.0, 1.1, 2.2):
            cyl((x, f * 0.226, z), 0.04, 0.012, "dark", 'Y', 8)
    for x in (-1.5, 1.5):
        for z in (-2.3, 0.0, 2.3):
            cyl((x, f * 0.201, z), 0.11, 0.006, "dark", 'Y', 10)
export("shell_hall"); reset()
# cuore del reattore
cyl((0, 0, 0), 4.12, 20.0, "concrete", 'Z', 32)
for k in range(24):
    a = k * math.tau / 24
    o = box((0, 0, 0), (0.22, 0.34, 19.6), "concrete", 0.04, add=False)
    o.location = (math.cos(a) * 4.14, math.sin(a) * 4.14, 0); o.rotation_euler = (0, 0, a)
    fin(o, "concrete", 0.04, False)
for k in range(9):
    z = -8.8 + k * 2.2
    cyl((0, 0, z), 4.34, 0.16, "dark", 'Z', 32, 0.03)
export("reactor_heart")
