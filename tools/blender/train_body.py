"""Treno (regole 321/350/393, 25/12 img 39 e 41): cassa del vagone con modello proprio al posto delle scatole (la locomotiva e' in loco_tem.py).
Coordinate come loco_detail.py: X lungo il treno (52.8..70.5), Y_blender = -Z Godot, Z su; si piazza in (0,0,lz) nel nodo Treno.
Vagone: scocca a tetto curvo con 5 finestre per lato tagliate, cornici e guarnizioni, fascia bassa, panche con schienale curvo, maniglioni, plafoniere, portabagagli, carrelli.
blender --background --python tools/blender/train_body.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
bpy.ops.wm.read_factory_settings(use_empty=True)
MATS = {}
def mat(n, c, r=0.6, m=0.1, em=None, es=0.0):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if em:
        b.inputs["Emission Color"].default_value = (*em, 1); b.inputs["Emission Strength"].default_value = es
    MATS[n] = x
for s in [("wag", (0.13, 0.16, 0.17), 0.5, 0.35), ("olive", (0.2, 0.26, 0.17), 0.45, 0.3), ("steel", (0.45, 0.46, 0.48), 0.35, 0.9), ("dark", (0.03, 0.03, 0.035), 0.6, 0.3),
          ("khaki", (0.5, 0.42, 0.26), 0.95, 0.0), ("wood", (0.28, 0.17, 0.09), 0.8, 0.0), ("yellow", (0.75, 0.55, 0.05), 0.5, 0.3), ("rust", (0.3, 0.13, 0.05), 0.9, 0.2),
          ("rubber", (0.02, 0.02, 0.02), 0.9, 0.0), ("dial", (0.8, 0.8, 0.72), 0.4, 0.0), ("red", (0.5, 0.04, 0.03), 0.5, 0.1), ("inner", (0.42, 0.4, 0.33), 0.9, 0.0),
          ("leather", (0.12, 0.07, 0.05), 0.7, 0.0), ("brass", (0.6, 0.42, 0.12), 0.35, 0.9)]:
    mat(*s)
mat("led", (0.9, 0.9, 0.85), 0.5, 0.0, (1.0, 0.95, 0.85), 3.0)
mat("tail", (0.4, 0.02, 0.02), 0.5, 0.0, (1.0, 0.1, 0.08), 3.0)
mat("lamp", (0.9, 0.85, 0.6), 0.4, 0.0, (1.0, 0.9, 0.6), 3.0)
mat("sg", (0.0, 0.0, 0.0), 0.4, 0.0, (0.2, 1.0, 0.35), 1.4)
mat("sa", (0.0, 0.0, 0.0), 0.4, 0.0, (1.0, 0.6, 0.05), 1.4)
mat("sr", (0.0, 0.0, 0.0), 0.4, 0.0, (1.0, 0.1, 0.05), 1.4)
OBJS = []
def fin(o, key, bev=0.0, smooth=True):
    bpy.context.view_layer.objects.active = o
    for ob in bpy.context.selected_objects: ob.select_set(False)
    o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if bev > 0 and min(o.dimensions) > bev * 2.5:
        md = o.modifiers.new("b", "BEVEL"); md.width = bev; md.segments = 2; md.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier="b")
    if smooth: bpy.ops.object.shade_smooth()
    o.data.materials.clear(); o.data.materials.append(MATS[key]); o["m"] = key
    OBJS.append(o)
    return o
def box(c, s, key, bev=0.0, ry=0.0, rz=0.0, add=True):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=c)
    o = bpy.context.active_object; o.scale = s
    o.rotation_euler = (0, ry, rz)
    return fin(o, key, bev, False) if add else o
def cyl(c, rad, ln, key, ax='Y', seg=16, bev=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=rad, depth=ln, location=c)
    o = bpy.context.active_object
    o.rotation_euler = {'Z': (0, 0, 0), 'Y': (math.pi/2, 0, 0), 'X': (0, math.pi/2, 0)}[ax]
    return fin(o, key, bev)
def prism(profile, x0, x1, key=None, add=True):
    """estrusione lungo X del profilo (lista di (y,z))"""
    bm = bmesh.new()
    vs0 = [bm.verts.new((x0, y, z)) for y, z in profile]
    f = bm.faces.new(vs0)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    vs1 = [v for v in r["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=(x1 - x0, 0, 0), verts=vs1)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("p", me); bpy.context.scene.collection.objects.link(o)
    return o
def cut(o, cutters):
    for c in cutters:
        bpy.context.view_layer.objects.active = o
        md = o.modifiers.new("c", "BOOLEAN"); md.operation = 'DIFFERENCE'; md.object = c; md.solver = 'EXACT'
        bpy.ops.object.modifier_apply(modifier="c")
        bpy.data.objects.remove(c, do_unlink=True)
def cutbox(c, s):
    return box(c, s, "dark", 0.0, add=False)
def arch(w, z0, zs, zr, n=8):
    """profilo a sezione di vagone: pareti verticali fino a zs, tetto curvo fino a zr"""
    pts = [(-w, z0), (w, z0), (w, zs)]
    for k in range(1, n):
        a = k / n
        pts.append((w * math.cos(a * math.pi / 2) * 0 + w * (1 - a) , zs + (zr - zs) * math.sin(a * math.pi / 2) ** 0.9))
    pts.append((0, zr))
    pts += [(-y, z) for y, z in reversed(pts[3:-1])]
    pts.append((-w, zs))
    return pts
def hollow(prof_out, prof_in, x0, x1, t):
    o = prism(prof_out, x0, x1)
    i = prism(prof_in, x0 + t, x1 - t)
    cut(o, [i])
    return o
# ---------------------------------------------------------------- vagone
XW0, XW1 = 52.98, 61.62
w = 1.25
po = arch(w, 0.42, 2.12, 2.62)
pi_ = arch(w - 0.07, 0.5, 2.1, 2.54)
sh = hollow(po, pi_, XW0, XW1, 0.08)
cut_list = []
for k in range(5):
    x = 53.8 + k * 1.8
    for sg in (-1, 1): cut_list.append(cutbox((x, sg * 1.25, 1.55), (1.1, 0.4, 0.7)))
for sg in (-1, 1): cut_list.append(cutbox((XW0, sg * 0.0, 1.35), (0.4, 0.8, 1.6)))   # porticine di testata (passaggio) - chiuse da vetro/lamiera sotto
# Porta sul lato banchina (Blender -Y = +Z nel gioco) al posto della terza finestra: vano 56,85..57,95, da z 0,5 a 2,2
DX, DWD = 57.4, 1.1
door_hole = lambda: cutbox((DX, -1.25, 1.35), (DWD, 0.4, 1.7))
cut(sh, cut_list[:-2] + [door_hole()])
fin(sh, "wag", 0.012)
for sg in (-1, 1):                                                          # rivestimento interno chiaro, forato come la scocca
    lin = box((57.3, sg * 1.165, 1.34), (8.45, 0.015, 1.66), "inner", add=False)
    holes = [cutbox((53.8 + k * 1.8, sg * 1.165, 1.55), (1.1, 0.2, 0.7)) for k in range(5)]
    if sg < 0: holes.append(door_hole())
    cut(lin, holes)
    fin(lin, "inner", 0.0, False)
# cornici dei finestrini, guarnizioni di gomma, fascia bassa e gronda
for sg in (-1, 1):
    for k in range(5):
        x = 53.8 + k * 1.8
        if k == 2 and sg < 0: continue
        box((x, sg * 1.265, 1.93), (1.26, 0.04, 0.06), "steel", 0.01)
        box((x, sg * 1.265, 1.17), (1.26, 0.05, 0.07), "steel", 0.01)
        for dx in (-0.62, 0.62): box((x + dx, sg * 1.265, 1.55), (0.06, 0.04, 0.82), "steel", 0.01)
        box((x, sg * 1.27, 1.12), (1.3, 0.06, 0.03), "rubber")
    runs = ((52.98, DX - DWD / 2 - 0.06), (DX + DWD / 2 + 0.06, 61.62)) if sg < 0 else ((52.98, 61.62),)
    for x0, x1 in runs:
        box(((x0 + x1) / 2, sg * 1.262, 0.62), (x1 - x0, 0.03, 0.05), "steel", 0.008)       # fascia bassa
        x = x0 + 0.1
        while x < x1 - 0.05:
            for zz in (0.56, 1.06): cyl((x, sg * 1.258, zz), 0.012, 0.016, "steel", 'Y', 6)
            x += 0.18
    box((57.3, sg * 1.262, 2.2), (8.64, 0.03, 0.05), "steel", 0.008)
    box((57.3, sg * 1.285, 0.46), (8.64, 0.07, 0.07), "steel", 0.015)      # longherone
    for k in range(10):                                                     # nervature verticali con bulloni
        x = 53.1 + k * 0.96
        if any(abs(x - (53.8 + j * 1.8)) < 0.75 for j in range(5)): continue
        box((x, sg * 1.262, 1.4), (0.05, 0.03, 1.5), "dark")
        for zz in (0.72, 1.1, 1.8, 2.08): cyl((x, sg * 1.275, zz), 0.013, 0.02, "steel", 'Y', 6)
    box((57.3, sg * 1.2, 2.57), (8.6, 0.05, 0.07), "steel", 0.01)           # gronda
# testate con porta di passaggio
for xx, d in ((XW0, -1), (XW1, 1)):
    box((xx + d * 0.015, 0.0, 1.35), (0.05, 0.9, 1.7), "dark", 0.01)
    box((xx + d * 0.04, 0.0, 1.35), (0.02, 0.8, 1.6), "wag", 0.01)
    box((xx + d * 0.045, -0.3, 1.35), (0.02, 0.05, 0.12), "steel")
    box((xx + d * 0.03, 0.0, 2.3), (0.06, 1.0, 0.04), "steel")
# pavimento in doghe e interni
box((57.3, 0.0, 0.52), (8.5, 2.35, 0.05), "wood")
for k in range(14): box((53.6 + k * 0.6, 0.0, 0.552), (0.02, 2.34, 0.005), "dark")
for sg in (-1, 1):
    for k in range(5):                                                      # panche
        bx = 53.8 + k * 1.8
        if k == 2 and sg < 0: continue                                      # davanti alla porta
        box((bx, sg * 0.82, 0.62), (1.2, 0.42, 0.09), "khaki", 0.03)
        box((bx, sg * 1.06, 1.0), (1.2, 0.07, 0.62), "khaki", 0.03, rz=0)
        box((bx - 0.55, sg * 0.82, 0.34), (0.05, 0.38, 0.26), "dark", 0.01)
        box((bx + 0.55, sg * 0.82, 0.34), (0.05, 0.38, 0.26), "dark", 0.01)
        cyl((bx, sg * 0.45, 1.25), 0.016, 1.45, "steel", 'Z', 8)             # montante di appiglio
        cyl((bx, sg * 0.45, 1.99), 0.04, 0.03, "steel", 'Z', 8)
    # portabagagli e maniglioni sopra
    box((57.3, sg * 0.95, 1.92), (8.0, 0.22, 0.02), "steel")
    for k in range(9): box((53.5 + k * 0.95, sg * 1.04, 1.84), (0.03, 0.04, 0.12), "steel")
cyl((57.3, 0.0, 2.2), 0.012, 8.2, "steel", 'X', 8)                            # barra centrale
for k in range(9):
    cyl((53.4 + k * 0.9, 0.0, 2.12), 0.065, 0.06, "rubber", 'Z', 10)
for lk in range(3): box((54.9 + lk * 2.4, 0.0, 2.5), (1.0, 0.18, 0.04), "led", 0.01)
# ---------------------------------------------------------------- stipiti, scalini, fanalino e cartello di linea
for dx in (-DWD / 2 - 0.035, DWD / 2 + 0.035): box((DX + dx, -1.262, 1.36), (0.07, 0.05, 1.72), "steel", 0.008)
box((DX, -1.262, 2.235), (DWD + 0.14, 0.05, 0.06), "steel", 0.008)
box((DX, -1.24, 0.53), (DWD + 0.08, 0.1, 0.045), "steel", 0.006)
for zz, yy in ((0.36, -1.4), (0.18, -1.62)):
    box((DX, yy, zz), (DWD - 0.1, 0.24, 0.035), "dark", 0.006)
    box((DX, yy - 0.11, zz + 0.022), (DWD - 0.1, 0.03, 0.01), "yellow")
    for dx in (-0.48, 0.48): box((DX + dx, -1.3, zz - 0.02), (0.03, 0.2 if zz > 0.3 else 0.65, 0.03), "steel")
for dx in (-0.7, 0.7):
    cyl((DX + dx, -1.33, 1.4), 0.016, 0.85, "brass", 'Z', 8)
    for zz in (1.0, 1.8): box((DX + dx, -1.29, zz), (0.03, 0.09, 0.03), "steel")
for sg in (-1, 1):
    box((DX, sg * 1.255, 2.33), (1.3, 0.04, 0.17), "dark", 0.012)
    for k in range(7): box((DX - 0.45 + k * 0.15, sg * 1.278, 2.33), (0.09, 0.006, 0.07), "sa")
# interni: cartina della linea, bagagli, giornali, estintore
for sg in (-1, 1):
    for k in (1, 3):
        x = 53.8 + k * 1.8
        box((x, sg * 1.145, 2.0), (1.1, 0.012, 0.14), "dial")
        box((x, sg * 1.137, 2.0), (0.96, 0.006, 0.014), "red")
        for d in range(7): cyl((x - 0.45 + d * 0.15, sg * 1.134, 2.0), 0.022, 0.008, "dark", 'Y', 8)
for x, sy, kk, rz in ((54.3, 1, "leather", 0.1), (55.9, -1, "olive", -0.15), (58.8, 1, "khaki", 0.2), (60.6, -1, "leather", -0.05)):
    box((x, sy * 1.02, 2.02), (0.48, 0.2, 0.17), kk, 0.04, rz=rz)
    box((x, sy * 0.91, 2.02), (0.16, 0.02, 0.025), "brass", rz=rz)
box((55.3, 0.8, 0.77), (0.42, 0.3, 0.2), "leather", 0.035, rz=0.3)
box((59.4, -0.8, 0.79), (0.36, 0.34, 0.24), "olive", 0.08, rz=-0.2)
box((58.55, 0.34, 0.66), (0.55, 0.34, 0.18), "leather", 0.035, rz=0.9)
for k in range(11):
    box((53.7 + k * 0.72, -0.3 + (k * 7 % 5) * 0.15, 0.558 + k * 0.0004), (0.2, 0.27, 0.002), "dial", rz=k * 1.7)
cyl((61.45, 0.75, 0.87), 0.08, 0.5, "red", 'Z', 12, 0.02); cyl((61.45, 0.75, 1.16), 0.028, 0.08, "dark", 'Z', 8)
# tetto a gradini con ventilatori
roof = prism([(-0.9, 2.55), (0.9, 2.55), (0.75, 2.74), (-0.75, 2.74)], 53.3, 61.3); fin(roof, "wag", 0.015)
for vx in (54.5, 56.3, 58.1, 59.9):
    cyl((vx, 0.0, 2.8), 0.17, 0.12, "steel", 'Z', 16, 0.01); cyl((vx, 0.0, 2.88), 0.1, 0.05, "dark", 'Z', 12)
for k in range(9): box((53.8 + k * 1.0, 0.0, 2.76), (0.04, 1.3, 0.02), "steel")
# luci di coda e respingenti, carrelli
for sy in (-0.7, 0.7): box((52.965, sy, 0.9), (0.05, 0.3, 0.2), "tail", 0.01)
for sy in (-0.9, 0.9):
    cyl((52.85, sy, 0.85), 0.14, 0.12, "steel", 'X', 16); cyl((52.78, sy, 0.85), 0.17, 0.03, "steel", 'X', 16)
    cyl((61.75, sy, 0.85), 0.14, 0.12, "steel", 'X', 16); cyl((61.82, sy, 0.85), 0.17, 0.03, "steel", 'X', 16)
box((52.8, 0.0, 0.8), (0.25, 0.12, 0.14), "dark", 0.02)
for bx in (55.0, 59.6):
    for sg in (-1, 1):
        box((bx, sg * 1.0, 0.4), (2.4, 0.1, 0.1), "steel", 0.02)
        box((bx, sg * 1.0, 0.5), (2.6, 0.08, 0.06), "dark", 0.01)
        for ax in (-0.9, 0.9):
            cyl((bx + ax, sg * 1.1, 0.3), 0.08, 0.1, "steel", 'Y', 12)
            cyl((bx + ax * 0.5, sg * 1.0, 0.45), 0.06, 0.2, "steel", 'Z', 10)
            cyl((bx + ax * 0.5, sg * 1.0, 0.45), 0.075, 0.03, "rubber", 'Z', 10)
    box((bx, 0.0, 0.36), (0.3, 2.0, 0.1), "steel", 0.02)                    # traversa
box((57.3, 0.0, 0.36), (8.6, 0.4, 0.12), "dark", 0.02)                       # telaio
# la locomotiva e il suo aggancio sono un modello a parte: tools/blender/loco_tem.py
# ---------------------------------------------------------------- ante della porta (oggetti separati)
for sx, nm in ((-1, "DoorL"), (1, "DoorR")):
    first = len(OBJS)
    cx = DX + sx * DWD / 4
    leaf = box((cx, -1.245, 1.36), (DWD / 2 - 0.012, 0.035, 1.68), "olive", add=False)
    cut(leaf, [cutbox((cx, -1.245, 1.6), (0.34, 0.2, 0.62))])
    fin(leaf, "olive", 0.006, False)
    for dz in (-0.32, 0.32): box((cx, -1.265, 1.6 + dz), (0.39, 0.012, 0.03), "rubber")
    for dx in (-0.185, 0.185): box((cx + dx, -1.265, 1.6), (0.03, 0.012, 0.66), "rubber")
    for zz in (0.75, 1.05): box((cx, -1.268, zz), (0.42, 0.01, 0.045), "steel", 0.003)
    for yy in (-1.29, -1.2): cyl((DX + sx * 0.07, yy, 1.25), 0.014, 0.3, "brass", 'Z', 8)
    parts = OBJS[first:]
    del OBJS[first:]
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    bpy.context.active_object.name = nm
# ---------------------------------------------------------------- esporta
by = {}
for o in OBJS:
    if o.name in bpy.data.objects: by.setdefault(o["m"], []).append(o)
for k, lst in by.items():
    bpy.ops.object.select_all(action='DESELECT')
    for o in lst: o.select_set(True)
    bpy.context.view_layer.objects.active = lst[0]
    if len(lst) > 1: bpy.ops.object.join()
    bpy.context.active_object.name = "train_" + k
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "train_body.glb"), export_format='GLB', export_apply=True)
print("TRAIN ok", sum(len(o.data.polygons) for o in bpy.data.objects))
