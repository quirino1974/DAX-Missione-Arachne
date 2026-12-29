"""Camice/giacca appesi a una gruccia, versione 2: corpo ottenuto con sezioni ellittiche sovrapposte (svasato dal petto all'orlo) con pieghe e
grinze verticali, spalle spioventi, maniche a tubo con gomito e polsino, colletto e bavero a risvolto, listino con bottoni, tasca sul petto e due tasche a toppa in basso,
gruccia di filo metallico con gancio.
4 varianti di colore (coat_hung_0 bianco sporco, 1 scuro, 2 oliva, 3 cachi). Origine a terra, gancio in alto a y=1.88; il davanti guarda -Y di Blender (+Z Godot).
blender --background --python tools/blender/coat.py"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
COL = [(0.78, 0.76, 0.69), (0.07, 0.07, 0.08), (0.22, 0.25, 0.12), (0.45, 0.4, 0.27)]
TOP = 1.86
def mat(n, c, r, m):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
def loft(bm, rings, mi, cap=False):
    n = len(rings[0]); vs = [[bm.verts.new(p) for p in r] for r in rings]
    for a in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new((vs[a][i], vs[a][j], vs[a + 1][j], vs[a + 1][i])); f.material_index = mi; f.smooth = True
    if cap:
        for ring in (vs[0], vs[-1]):
            f = bm.faces.new(ring[::-1] if ring is vs[0] else ring); f.material_index = mi
def sup(w, d, n=2.7, seg=28):
    pts = []
    for i in range(seg):
        a = 2 * math.pi * i / seg; c, s = math.cos(a), math.sin(a)
        pts.append((w * math.copysign(abs(c) ** (2 / n), c), d * math.copysign(abs(s) ** (2 / n), s)))
    return pts
def tube(bm, path, rad, mi, sides=8):
    rings = []
    for k, p in enumerate(path):
        t = (Vector(path[min(k + 1, len(path) - 1)]) - Vector(path[max(k - 1, 0)])).normalized()
        u = t.cross(Vector((0, 1, 0)))
        if u.length < 0.1: u = t.cross(Vector((1, 0, 0)))
        u.normalize(); v = t.cross(u)
        rings.append([Vector(p) + (u * math.cos(2 * math.pi * i / sides) + v * math.sin(2 * math.pi * i / sides)) * rad[k] for i in range(sides)])
    loft(bm, rings, mi, cap=True)
def box(bm, c, s, k, rot=(0, 0, 0), bev=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    R = Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')
    for q in r["verts"]: q.co = R @ Vector((q.co.x * s[0], q.co.y * s[1], q.co.z * s[2])) + Vector(c)
    fs = set(f for q in r["verts"] for f in q.link_faces)
    for f in fs: f.material_index = k
    if bev > 0: bmesh.ops.bevel(bm, geom=list(set(e for f in fs for e in f.edges)), offset=bev, segments=1, affect='EDGES')
def build(v):
    random.seed(40 + v)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm = bmesh.new()
    CL, WOOD, STEEL, DARK, BTN = 0, 1, 2, 3, 4
    # corpo: sezioni dal collo (0) all'orlo (1.02); pieghe verticali = spostamento sinusoidale diverso per sezione
    prof = [(0.0, 0.07, 0.055), (0.03, 0.14, 0.062), (0.07, 0.205, 0.068), (0.2, 0.225, 0.085), (0.4, 0.225, 0.095), (0.65, 0.245, 0.1), (0.85, 0.262, 0.105), (1.0, 0.272, 0.1)]
    fo = [(random.uniform(0, 6), random.uniform(5, 9), random.uniform(0.004, 0.009)) for _ in range(3)]
    rings = []
    for h, w, d in prof:
        z = TOP - 0.06 - h
        ring = []
        for (x, y) in sup(w, d):
            off = sum(a * math.sin(x * f + ph + h * 3.0) for ph, f, a in fo) * min(1.0, h * 4 + 0.15)
            ring.append((x, y + off * (1 if y > 0 else 0.6), z))
        rings.append(ring)
    loft(bm, rings, CL, cap=True)
    zf = lambda h: TOP - 0.06 - h
    yf = lambda h: -(0.062 + 0.04 * min(h, 0.5) / 0.5 + 0.005 * max(0, h - 0.5)) - 0.014      # davanti: appena fuori dalla superficie
    # listino abbottonato al centro e 4 bottoni, fessura scura del davanti
    box(bm, (0, yf(0.5), zf(0.55)), (0.05, 0.008, 0.9), CL, bev=0.003)
    box(bm, (0.0, yf(0.5) - 0.002, zf(0.55)), (0.004, 0.008, 0.9), DARK)
    for i in range(4):
        h = 0.25 + i * 0.2
        bpy.context.scene  # noqa
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.014, radius2=0.012, depth=0.008)
        for q in r["verts"]: q.co = Matrix.Rotation(math.pi / 2, 4, 'X') @ q.co + Vector((0.0, yf(h) - 0.008, zf(h)))
        for f in set(f for q in r["verts"] for f in q.link_faces): f.material_index = BTN
    # tasche a toppa con bordo di cucitura: due in basso, una sul petto a destra (a sinistra di chi guarda)
    for (px, h, pw, ph_) in [(-0.145, 0.72, 0.15, 0.17), (0.145, 0.72, 0.15, 0.17), (0.1, 0.33, 0.1, 0.115)]:
        box(bm, (px, yf(h) - 0.003, zf(h)), (pw, 0.01, ph_), CL, bev=0.003)
        box(bm, (px, yf(h) - 0.008, zf(h) + ph_ / 2 - 0.006), (pw, 0.005, 0.012), CL)       # bordo superiore
    # bavero a risvolto e colletto
    for sx in (-1, 1):
        pts = [(sx * 0.02, 0.0), (sx * 0.075, 0.0), (sx * 0.15, 0.1), (sx * 0.095, 0.2), (sx * 0.022, 0.15)]
        face = [bm.verts.new((px, -0.068 - 0.012 - (0.012 if sx == 1 else 0.0) * 0, zf(hh) + 0.0)) for px, hh in pts]
        f = bm.faces.new(face); f.material_index = CL
        r = bmesh.ops.extrude_face_region(bm, geom=[f])
        for e in r["geom"]:
            if isinstance(e, bmesh.types.BMVert): e.co.y -= 0.012
    collar = []
    for a in range(-80, 81, 20):
        t = math.radians(a)
        collar.append((0.085 * math.sin(t), 0.062 * math.cos(t) + 0.004, TOP - 0.055))
    ring_lo = [(x, y, z) for (x, y, z) in collar]
    ring_hi = [(x * 1.06, y + 0.012, z + 0.045) for (x, y, z) in collar]
    for i in range(len(collar) - 1):
        f = bm.faces.new((bm.verts.new(ring_lo[i]), bm.verts.new(ring_lo[i + 1]), bm.verts.new(ring_hi[i + 1]), bm.verts.new(ring_hi[i]))); f.material_index = CL
        f2 = bm.faces.new((bm.verts.new(ring_hi[i]), bm.verts.new(ring_hi[i + 1]), bm.verts.new(ring_lo[i + 1]), bm.verts.new(ring_lo[i]))); f2.material_index = CL
    # maniche: tubo spalla -> gomito -> polsino, leggermente piegato in avanti, con pieghe di grinze (raggio che oscilla)
    for sx in (-1, 1):
        path = [(sx * 0.2, 0.0, TOP - 0.1), (sx * 0.245, -0.005, TOP - 0.3), (sx * 0.275, -0.015, TOP - 0.55), (sx * 0.295, -0.02, TOP - 0.78), (sx * 0.305, -0.02, TOP - 0.93), (sx * 0.307, -0.02, TOP - 0.975)]
        rad = [0.056, 0.052, 0.047, 0.043, 0.04, 0.04]
        tube(bm, path, [r_ + 0.002 * math.sin(i * 2.3 + sx) for i, r_ in enumerate(rad)], CL, 12)
        box(bm, (sx * 0.307, -0.02, TOP - 0.965), (0.092, 0.092, 0.04), CL, bev=0.006)      # polsino
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.008, radius2=0.007, depth=0.006)
        for q in r["verts"]: q.co = Matrix.Rotation(math.pi / 2, 4, 'Z') @ q.co + Vector((sx * 0.352, -0.02, TOP - 0.965))
        for f in set(f for q in r["verts"] for f in q.link_faces): f.material_index = BTN
    # gruccia in filo metallico con gancio
    hp = [(-0.215 + 0.0, 0.0, TOP - 0.115), (-0.12, 0.0, TOP - 0.075), (-0.04, 0.0, TOP - 0.03), (0.0, 0.0, TOP - 0.012), (0.04, 0.0, TOP - 0.03), (0.12, 0.0, TOP - 0.075), (0.215, 0.0, TOP - 0.115)]
    tube(bm, hp, [0.003] * len(hp), STEEL, 6)
    tube(bm, [(-0.215, 0, TOP - 0.115), (0.0, 0, TOP - 0.118), (0.215, 0, TOP - 0.115)], [0.003] * 3, STEEL, 6)
    hook = [(0.0, 0, TOP - 0.012), (0.0, 0, TOP + 0.01), (0.012, 0, TOP + 0.03), (0.0, 0, TOP + 0.048), (-0.018, 0, TOP + 0.036), (-0.014, 0, TOP + 0.02)]
    tube(bm, hook, [0.003] * len(hook), STEEL, 6)
    me = bpy.data.meshes.new("coat"); bm.to_mesh(me); bm.free()
    for n, c, r, m in [("cloth", COL[v], 0.92, 0.0), ("wood", (0.32, 0.2, 0.1), 0.6, 0.0), ("steel", (0.5, 0.5, 0.52), 0.35, 0.9), ("dark", (0.04, 0.04, 0.045), 0.8, 0.0), ("btn", (0.62, 0.58, 0.46), 0.4, 0.2)]:
        me.materials.append(mat(n, c, r, m))
    o = bpy.data.objects.new("coat", me); bpy.context.scene.collection.objects.link(o)
    for ob in bpy.data.objects: ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "coat_hung_%d.glb" % v), export_format='GLB', export_apply=True)
    print("COAT", v)
for v in range(4): build(v)
