"""Attrezzatura del campo: led_tripod_m (treppiede con faro LED, h 2,2 m, fronte verso +Z Godot) e safety_post (cartello di sicurezza su palo con piede, 0,7 x 1,45 m, fronte +Z Godot).
blender --background --python tools/blender/camp_gear.py"""
import os
from mathutils import Vector
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("white", (0.9, 0.9, 0.88), 0.6, 0.0)
def gb(c, s, key, bev=0.0, ry=0.0, rz=0.0): return box((c[0], -c[2], c[1]), (s[0], s[2], s[1]), key, bev, ry, rz)
def gc(c, rad, ln, key, ax='Y', seg=12): return cyl((c[0], -c[2], c[1]), rad, ln, key, ax, seg)
def tube(a, b, rad, key, seg=8):
    """cilindro tra due punti (coordinate Godot)"""
    A = Vector((a[0], -a[2], a[1])); B = Vector((b[0], -b[2], b[1]))
    o = cyl(tuple((A + B) / 2), rad, (B - A).length, key, 'Z', seg)
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = (B - A).to_track_quat('Z', 'Y')
    return o
def clear():
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(); OBJS.clear()
# --- treppiede LED
H = 2.2
for k in range(3):
    a = k * math.tau / 3 + 0.5
    foot = (math.cos(a) * 0.62, 0.0, math.sin(a) * 0.62)
    tube(foot, (math.cos(a) * 0.06, H - 0.35, math.sin(a) * 0.06), 0.017, "steel")
    gb((foot[0], 0.015, foot[2]), (0.07, 0.03, 0.07), "rubber", 0.008)
    mid = (math.cos(a) * 0.3, 0.9, math.sin(a) * 0.3)
    gb(mid, (0.05, 0.07, 0.05), "dark", 0.006)               # manopola di blocco
gc((0, H - 0.3, 0), 0.05, 0.14, "dark", 'Z', 14)             # testa del treppiede
gc((0, H - 0.1, 0), 0.022, 0.4, "steel", 'Z', 10)            # palo centrale
gb((0, H + 0.03, -0.02), (0.56, 0.4, 0.09), "dark", 0.02)    # corpo del faro
gb((0, H + 0.03, 0.035), (0.5, 0.34, 0.02), "steel", 0.005)  # cornice
gb((0, H + 0.03, 0.047), (0.45, 0.29, 0.012), "led", 0.002)  # pannello LED
for i in range(-3, 4): gb((i * 0.07, H + 0.03, -0.075), (0.012, 0.34, 0.05), "dark", 0.002)   # alette di raffreddamento
for sx in (-1, 1):
    gb((sx * 0.29, H + 0.03, -0.01), (0.03, 0.1, 0.06), "steel", 0.005)  # staffe del giogo
    gc((sx * 0.31, H + 0.03, -0.01), 0.025, 0.03, "dark", 'X', 10)
gc((0, H + 0.29, -0.02), 0.012, 0.18, "dark", 'X', 8)       # maniglia
export("led_tripod_m")
# --- cartello su palo
clear()
gb((0, 0.015, 0), (0.5, 0.03, 0.4), "dark", 0.008)         # piede
gb((0, 0.06, 0), (0.46, 0.05, 0.36), "rubber", 0.01)       # zavorra in gomma
gb((0, 0.7, 0), (0.06, 1.3, 0.05), "steel", 0.006)         # palo
gb((0, 1.15, 0.04), (0.7, 0.5, 0.025), "white", 0.006)     # pannello
gb((0, 1.31, 0.055), (0.66, 0.1, 0.003), "yellow")
for i in range(6): gb((-0.28 + i * 0.112, 1.31, 0.058), (0.05, 0.1, 0.002), "dark", 0.0, 0.0, 0.5)
gb((-0.2, 1.1, 0.055), (0.22, 0.2, 0.003), "red")
for j, w in ((1.1, 0.28), (1.05, 0.22), (1.0, 0.26)): gb((0.15, j, 0.055), (w, 0.012, 0.003), "dark")
gb((0.28, 0.93, 0.055), (0.09, 0.09, 0.003), "dark")
for sx in (-1, 1): gc((sx * 0.3, 1.0, 0.06), 0.012, 0.012, "steel", 'Z', 8)   # viti
export("safety_post")
