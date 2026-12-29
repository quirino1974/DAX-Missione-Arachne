"""Terrario del laboratorio ragni (convoy.gd _lab_spiders) e monitor a parete sul fondo: terrarium = vassoio con bordo, sabbia, quattro montanti con staffe, coperchio con griglia, cerniera,
presa del gas, ciotola, rametti secchi e rocce; wall_monitor_spider = monitor 0,96 x 0,74 con cornice, prese d'aria, staffa, led e cavo.
Origine terrarium: centro a quota banco (0,93 Godot -> y=0); origine monitor: centro dello schermo, fronte +Z Godot.
blender --background --python tools/blender/terrarium.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("sand", (0.55, 0.47, 0.3), 0.95, 0.0); mat("rock", (0.3, 0.29, 0.27), 0.9, 0.0)
def P(x, y, z): return (x, -z, y)
def S(x, y, z): return (x, z, y)
def B(c, s, key, bev=0.0, yaw=0.0): return box(P(*c), S(*s), key, bev, 0.0, yaw)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
B((0, 0.0, 0), (0.62, 0.05, 0.72), "dark", 0.006)
for sx in (-0.3, 0.3): B((sx, 0.04, 0), (0.02, 0.04, 0.72), "dark", 0.003)
for sz in (-0.35, 0.35): B((0, 0.04, sz), (0.62, 0.04, 0.02), "dark", 0.003)
B((0, 0.04, 0), (0.56, 0.03, 0.66), "sand", 0.01)
for cx in (-0.29, 0.29):
    for cz in (-0.34, 0.34):
        B((cx, 0.24, cz), (0.025, 0.44, 0.025), "steel", 0.003)
        B((cx, 0.03, cz), (0.05, 0.02, 0.05), "steel", 0.003)
B((0, 0.47, 0), (0.62, 0.025, 0.72), "steel", 0.004)
B((0, 0.48, 0), (0.4, 0.01, 0.5), "dark")
for k in range(7): B((0, 0.487, -0.22 + k * 0.073), (0.38, 0.004, 0.012), "steel")
B((-0.29, 0.5, -0.34), (0.05, 0.02, 0.03), "steel", 0.003); B((0.29, 0.5, -0.34), (0.05, 0.02, 0.03), "steel", 0.003)
cyl(P(0.2, 0.5, 0.3), 0.012, 0.05, "brass", 'Z', 8)
B((0.0, 0.5, 0.36), (0.12, 0.012, 0.012), "steel")
cyl(P(-0.15, 0.065, 0.22), 0.06, 0.02, "steel", 'Z', 14)
B((-0.1, 0.09, -0.18), (0.14, 0.08, 0.12), "rock", 0.02, 0.5); B((0.1, 0.1, 0.15), (0.1, 0.1, 0.1), "rock", 0.02, 0.9); B((0.0, 0.07, -0.05), (0.08, 0.04, 0.07), "rock", 0.015, 0.2)
for k in range(3): B((0.12 - k * 0.08, 0.14 + k * 0.03, -0.2 + k * 0.05), (0.01, 0.16, 0.01), "wood", 0.0, 0.0)
B((0.0, 0.0, 0.372), (0.16, 0.03, 0.004), "paper") if "paper" in MATS else None
done("terrarium")
B((0, 0, 0.0), (0.96, 0.74, 0.22), "dark", 0.02)
B((0, 0, 0.115), (0.86, 0.64, 0.01), "steel", 0.004)
for k in range(5): B((0, 0.3 - k * 0.015, -0.115), (0.7, 0.006, 0.01), "steel")
B((0, -0.22, 0.12), (0.12, 0.012, 0.012), "led")
B((0.4, -0.22, 0.12), (0.025, 0.02, 0.012), "sg")
B((0, 0.0, -0.18), (0.3, 0.2, 0.15), "steel", 0.006)
cyl(P(0.2, -0.45, -0.14), 0.01, 0.3, "dark", 'Z', 6)
done("wall_monitor_spider")
