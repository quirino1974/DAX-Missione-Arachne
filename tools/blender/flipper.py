"""dev FN: flipper d'epoca "LUCKY SEAM" (tutto nostro). Fronte (giocatore) verso -Y, cioe' +Z nel gioco; X larghezza; origine a terra al centro.
Il piano di gioco, la testata e le fiancate dipinte sono piani con texture aggiunti da scripts/world/pinball.gd (stesse misure).
Restano oggetti separati: Ball, FlipL, FlipR, Caps (calotte dei respingenti). Uso: blender -b --python tools/blender/flipper.py"""
import bpy, bmesh, math, os
_D = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(_D, "_bh.py")).read(), "bh", "exec"), globals())
BASE = os.path.normpath(os.path.join(_D, "..", "..", "assets", "models", "props"))
for s in [("cab", (0.16, 0.035, 0.022), 0.45, 0.1), ("chrome", (0.62, 0.62, 0.64), 0.2, 0.95), ("ivory", (0.75, 0.68, 0.5), 0.5, 0.0), ("cred", (0.65, 0.04, 0.02), 0.35, 0.0),
          ("cyel", (0.85, 0.55, 0.03), 0.35, 0.0), ("plast", (0.06, 0.32, 0.36), 0.15, 0.0)]:
    mat(*s)
MATS["plast"].node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.55
MATS["plast"].surface_render_method = "BLENDED"
Y0, Y1, Z0, Z1, HW = -0.62, 0.62, 0.90, 1.035, 0.31
SL = (Z1 - Z0) / (Y1 - Y0)
TILT = math.atan(SL)
def pf(u, v, h=0.0):
    """punto sul piano inclinato: u da sinistra a destra, v da 0 (davanti) a 1,24 (fondo), h sopra il piano"""
    return (u, Y0 + v, Z0 + v * SL + h)
def pbox(u, v, h, size, key, rz=0.0, bev=0.003):
    o = box((0, 0, 0), size, key, add=False)
    o.location = pf(u, v, h)
    o.rotation_euler = (TILT, 0, rz)
    return fin(o, key, bev, False)
def pcyl(u, v, h, r, d, key, seg=20, bev=0.002):
    return cyl(pf(u, v, h), r, d, key, "Z", seg, bev)
def wire(pts, r=0.006, key="chrome"):
    for a, b in zip(pts, pts[1:]):
        pa, pb = Vector(a), Vector(b)
        d = pb - pa
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=r, depth=d.length + r, location=(pa + pb) / 2)
        o = bpy.context.active_object
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = d.to_track_quat("Z", "Y")
        fin(o, key)
from mathutils import Vector
def part(name, fn):
    first = len(OBJS)
    fn()
    ps = OBJS[first:]
    del OBJS[first:]
    bpy.ops.object.select_all(action="DESELECT")
    for o in ps: o.select_set(True)
    bpy.context.view_layer.objects.active = ps[0]
    if len(ps) > 1: bpy.ops.object.join()
    bpy.context.active_object.name = name
    return bpy.context.active_object
# ---------------------------------------------------------------- gambe cromate con piedini
for sx in (-1, 1):
    for y, top in ((-0.65, 0.78), (0.64, 0.84)):
        cyl((sx * 0.325, y, top / 2 + 0.02), 0.024, top - 0.04, "chrome", "Z", 12, 0.004)
        cyl((sx * 0.325, y, 0.015), 0.042, 0.03, "rubber", "Z", 14, 0.006)
        cyl((sx * 0.325, y, 0.05), 0.018, 0.04, "steel", "Z", 8, 0.002)
        for zz in (top - 0.06, top - 0.13): cyl((sx * 0.348, y, zz), 0.012, 0.014, "steel", "X", 8, 0.001)
# ---------------------------------------------------------------- mobile: fondo, fiancate a trapezio, testate
def side(x0, x1):
    o = prism([(-0.69, 0.68), (0.69, 0.76), (0.69, 1.105), (-0.69, 0.955)], x0, x1)
    fin(o, "cab", 0.006, False)
side(-0.35, -HW)
side(HW, 0.35)
box((0, -0.675, 0.815), (0.70, 0.03, 0.27), "cab", 0.006)
box((0, 0.675, 0.92), (0.70, 0.03, 0.34), "cab", 0.006)
o = prism([(-0.66, 0.70), (0.66, 0.78), (0.66, 0.81), (-0.66, 0.73)], -HW, HW); fin(o, "dark", 0.0, False)
pbox(0, 0.62, -0.02, (2 * HW, 1.26, 0.02), "wood")
for sx in (-1, 1):      # binari cromati sui bordi e barra frontale
    wire([(sx * 0.33, -0.69, 0.963), (sx * 0.33, 0.69, 1.113)], 0.013)
box((0, -0.685, 0.963), (0.71, 0.05, 0.022), "chrome", 0.008)
for sx in (-1, 1):      # pulsanti delle alette sui fianchi
    cyl((sx * 0.355, -0.55, 0.86), 0.03, 0.014, "chrome", "X", 16, 0.003)
    cyl((sx * 0.368, -0.55, 0.86), 0.019, 0.016, "cred", "X", 16, 0.004)
# sportello delle monete, fessure illuminate, gettoniera, pulsante di avvio, serratura
box((-0.05, -0.695, 0.80), (0.27, 0.012, 0.19), "steel", 0.006)
for x in (-0.11, 0.01):
    box((x, -0.704, 0.835), (0.075, 0.008, 0.055), "dark", 0.003)
    box((x, -0.71, 0.835), (0.008, 0.004, 0.035), "sa")
    box((x, -0.704, 0.765), (0.055, 0.008, 0.028), "chrome", 0.002)
cyl((-0.05, -0.705, 0.725), 0.012, 0.012, "chrome", "Y", 10, 0.002)
cyl((-0.245, -0.695, 0.86), 0.028, 0.018, "chrome", "Y", 16, 0.003)
cyl((-0.245, -0.71, 0.86), 0.018, 0.016, "cyel", "Y", 16, 0.004)
# lanciapalla
cyl((0.265, -0.70, 0.865), 0.032, 0.012, "chrome", "Y", 16, 0.003)
cyl((0.265, -0.76, 0.865), 0.008, 0.11, "chrome", "Y", 10, 0.001)
cyl((0.265, -0.825, 0.865), 0.027, 0.035, "rubber", "Y", 16, 0.012)
for k in range(5): cyl((0.265, -0.715 - k * 0.013, 0.865), 0.015, 0.004, "steel", "Y", 12, 0.0)
# ---------------------------------------------------------------- arredo del piano di gioco
pbox(0, 0.045, 0.022, (0.5, 0.09, 0.012), "chrome")      # grembiule davanti
for x in (-0.13, 0.13): pbox(x, 0.045, 0.031, (0.13, 0.055, 0.003), "ivory")
wire([pf(0.243, 0.05, 0.018), pf(0.243, 0.98, 0.018)], 0.008)      # corsia di lancio
wire([pf(0.243, 1.0, 0.018), pf(0.21, 1.12, 0.018), pf(0.12, 1.2, 0.018), pf(0.0, 1.22, 0.018)], 0.008)
for sx in (-1, 1):
    u = lambda x: x if sx < 0 else x - 0.045      # la corsia di lancio toglie spazio a destra
    wire([pf(u(sx * 0.275), 0.36, 0.018), pf(u(sx * 0.215), 0.19, 0.018), pf(u(sx * 0.115), 0.155, 0.018)])
    tri = [(sx * 0.215, 0.27), (sx * 0.215, 0.43), (sx * 0.135, 0.265)]      # fionde
    for a, b in ((0, 1), (1, 2), (2, 0)):
        wire([pf(u(tri[a][0]), tri[a][1], 0.022), pf(u(tri[b][0]), tri[b][1], 0.022)], 0.007, "rubber")
    for t in tri:
        pcyl(u(t[0]), t[1], 0.018, 0.012, 0.036, "chrome", 10)
    c = pbox(u(sx * 0.188), 0.32, 0.036, (0.05, 0.09, 0.004), "plast", rz=sx * 0.25)
BUMPS = [(-0.105, 0.86), (0.075, 0.90), (-0.02, 0.72)]
for u_, v_ in BUMPS:
    pcyl(u_, v_, 0.006, 0.062, 0.008, "chrome", 24)
    pcyl(u_, v_, 0.026, 0.033, 0.034, "ivory", 20)
    pcyl(u_, v_, 0.045, 0.052, 0.006, "chrome", 24)
def caps():
    for i, (u_, v_) in enumerate(BUMPS):
        pcyl(u_, v_, 0.056, 0.047, 0.016, "cred" if i < 2 else "cyel", 24, 0.006)
        pcyl(u_, v_, 0.066, 0.02, 0.006, "ivory", 16)
part("Caps", caps)
for k in range(4):      # corsie in alto
    pbox(-0.155 + k * 0.095, 1.09, 0.016, (0.008, 0.085, 0.032), "ivory")
for k in range(3):      # bersagli a caduta
    pbox(-0.262, 0.60 + k * 0.06, 0.022, (0.01, 0.045, 0.044), "cyel")
    pbox(-0.274, 0.60 + k * 0.06, 0.015, (0.012, 0.035, 0.03), "steel")
for u_, v_ in ((-0.22, 0.52), (0.17, 0.52), (-0.21, 0.98), (0.17, 1.02), (0.19, 0.70)):      # pioli con gommino
    pcyl(u_, v_, 0.018, 0.008, 0.036, "chrome", 10)
    pcyl(u_, v_, 0.018, 0.014, 0.012, "rubber", 12)
# rampa in filo cromato a sinistra con ritorno, rampa in plastica a destra
for off in (-0.022, 0.022):
    wire([pf(-0.17 + off, 0.54, 0.008), pf(-0.21 + off, 0.74, 0.07), pf(-0.245 + off, 0.95, 0.065), pf(-0.20 + off, 1.13, 0.072), pf(-0.08, 1.18 + off, 0.072),
          pf(0.06, 1.14 + off, 0.07)], 0.005)
    wire([pf(-0.245 + off, 0.95, 0.065), pf(-0.262 + off, 0.55, 0.055), pf(-0.25 + off, 0.34, 0.05)], 0.005)
def ramp_slab(a, b, w):
    pa, pb = Vector(pf(*a)), Vector(pf(*b))
    d = (pb - pa).normalized()
    s = Vector((d.y, -d.x, 0)).normalized() * (w / 2)
    me = bpy.data.meshes.new("rp")
    me.from_pydata([pa - s, pa + s, pb + s, pb - s], [], [[0, 1, 2, 3]])
    o = bpy.data.objects.new("rp", me); bpy.context.collection.objects.link(o)
    fin(o, "plast", 0.0, False)
    for k in (-1, 1): wire([pa + s * k + Vector((0, 0, 0.022)), pb + s * k + Vector((0, 0, 0.022))], 0.004)
ramp_slab((0.13, 0.56, 0.006), (0.165, 0.83, 0.055), 0.085)
ramp_slab((0.165, 0.83, 0.055), (0.16, 1.05, 0.062), 0.085)
for sx, nm in ((-1, "FlipL"), (1, "FlipR")):
    def flip(sx=sx):
        ax = -0.115 if sx < 0 else 0.072
        tip = ax - sx * 0.072
        a, b = Vector(pf(ax, 0.155, 0.02)), Vector(pf(tip, 0.115, 0.02))
        wire([a, b], 0.011, "ivory")
        wire([a + Vector((0, 0, 0.011)), b + Vector((0, 0, 0.011))], 0.008, "cred")
        pcyl(ax, 0.155, 0.02, 0.018, 0.026, "cred", 14)
    o = part(nm, flip)
    bpy.context.scene.cursor.location = pf(-0.115 if sx < 0 else 0.072, 0.155, 0.02)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
def ball():
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=0.017, location=(0, 0, 0))
    o = bpy.context.active_object
    o.location = pf(0.272, 0.13, 0.019)
    fin(o, "chrome")
o = part("Ball", ball)
bpy.context.scene.cursor.location = pf(0.272, 0.13, 0.019)
bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
# ---------------------------------------------------------------- testata con cornice, altoparlanti, cerniere
box((0, 0.585, 1.135), (0.55, 0.14, 0.07), "cab", 0.008)
box((0, 0.60, 1.50), (0.72, 0.17, 0.68), "cab", 0.016)
box((0, 0.60, 1.855), (0.76, 0.2, 0.035), "chrome", 0.01)
for x in (-0.335, 0.335): box((x, 0.51, 1.50), (0.025, 0.02, 0.64), "chrome", 0.004)
for z in (1.185, 1.815): box((0, 0.51, z), (0.695, 0.02, 0.025), "chrome", 0.004)
box((0, 0.515, 1.17), (0.66, 0.012, 0.035), "dark", 0.002)
for k in range(22): box((-0.29 + k * 0.0276, 0.505, 1.17), (0.009, 0.006, 0.026), "steel")
for sx in (-1, 1):
    for z in (1.3, 1.5, 1.7): box((sx * 0.365, 0.6, z), (0.012, 0.11, 0.012), "steel", 0.002)
box((0.31, 0.6, 1.89), (0.05, 0.05, 0.035), "sr", 0.012)
export("flipper")
