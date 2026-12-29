"""Oggetti dei segreti: sigillo sovietico (disco d'acciaio con stella e simbolo del trifoglio rilevati, bordo con viti), torcia UV a mano (da raccogliere),
quaderno cifrato e badge con cordino. Origine al centro dell'oggetto (sigillo: disco in piedi, fronte -Y). blender --background --python tools/blender/secret_set.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
def mat(n, c, r=0.5, m=0.0, em=None, es=0.0):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if em:
        b.inputs["Emission Color"].default_value = (*em, 1); b.inputs["Emission Strength"].default_value = es
    return x
SP = [("steel", (0.42, 0.42, 0.4), 0.35, 0.9), ("brass", (0.55, 0.38, 0.12), 0.35, 0.9), ("red", (0.45, 0.04, 0.03), 0.5, 0.2), ("dark", (0.02, 0.02, 0.022), 0.6, 0.2),
      ("rubber", (0.015, 0.015, 0.015), 0.9, 0.0), ("uv", (0.4, 0.1, 0.9), 0.4, 0.0, (0.55, 0.15, 1.0), 4.0), ("paper", (0.78, 0.74, 0.6), 0.9, 0.0), ("cover", (0.12, 0.16, 0.1), 0.8, 0.0),
      ("card", (0.8, 0.8, 0.76), 0.6, 0.0), ("strap", (0.5, 0.05, 0.03), 0.8, 0.0)]
K = {s[0]: i for i, s in enumerate(SP)}
class M:
    def __init__(s): s.bm = bmesh.new()
    def box(s, c, sz, k, rot=0.0, rotx=0.0):
        before = set(s.bm.faces)
        r = bmesh.ops.create_cube(s.bm, size=1.0)
        for v in r["verts"]: v.co = Matrix.Rotation(rotx, 4, 'X') @ Matrix.Rotation(rot, 4, 'Y') @ Vector((v.co.x*sz[0], v.co.y*sz[1], v.co.z*sz[2])) + Vector(c)
        for f in s.bm.faces:
            if f not in before: f.material_index = K[k]
    def cyl(s, c, rad, ln, k, axis="Z", seg=24, rad2=None):
        r = bmesh.ops.create_cone(s.bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad if rad2 is None else rad2, depth=ln)
        rm = {"Z": Matrix.Identity(4), "X": Matrix.Rotation(math.pi/2, 4, 'Y'), "Y": Matrix.Rotation(math.pi/2, 4, 'X')}[axis]
        for v in r["verts"]: v.co = rm @ v.co + Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
    def prism(s, pts, y0, y1, k):         # poligono nel piano XZ, estruso lungo Y da y0 a y1
        before = set(s.bm.faces)
        a = [s.bm.verts.new((x, y0, z)) for x, z in pts]; b = [s.bm.verts.new((x, y1, z)) for x, z in pts]
        n = len(pts)
        s.bm.faces.new(a[::-1]); s.bm.faces.new(b)
        for i in range(n): s.bm.faces.new((a[i], a[(i+1) % n], b[(i+1) % n], b[i]))
        bmesh.ops.recalc_face_normals(s.bm, faces=[f for f in s.bm.faces if f not in before])
        for f in s.bm.faces:
            if f not in before: f.material_index = K[k]
    def tube(s, pts, rad, k, seg=6):
        for a, b in zip(pts[:-1], pts[1:]):
            a = Vector(a); b = Vector(b); d = b - a
            r = bmesh.ops.create_cone(s.bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=d.length)
            q = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
            for v in r["verts"]: v.co = q @ v.co + (a + b) / 2
            for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
    def out(s, name):
        me = bpy.data.meshes.new(name); s.bm.to_mesh(me); s.bm.free()
        for sp in SP: me.materials.append(mat(*sp))
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
        for ob in bpy.data.objects: ob.select_set(ob is o)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True, use_selection=True)
        bpy.data.objects.remove(o); print("OK", name)
bpy.ops.wm.read_factory_settings(use_empty=True)
# ---- sigillo: disco 0.24 m, fronte -Y
m = M()
m.cyl((0, 0.0, 0), 0.12, 0.02, "steel", "Y", 40)
m.cyl((0, -0.012, 0), 0.105, 0.008, "dark", "Y", 40)
m.cyl((0, -0.012, 0), 0.115, 0.006, "brass", "Y", 40, 0.108) if False else None
for i in range(8):                                                       # viti sul bordo
    a = i * math.pi / 4
    m.cyl((math.cos(a) * 0.112, -0.012, math.sin(a) * 0.112), 0.007, 0.01, "brass", "Y", 8)
star = []
for i in range(10):
    r = 0.062 if i % 2 == 0 else 0.026
    a = math.pi / 2 + i * math.pi / 5
    star.append((math.cos(a) * r, math.sin(a) * r + 0.012))
m.prism(star, -0.022, -0.014, "red")
for i in range(3):                                                       # simbolo del trifoglio (tre settori)
    a0 = math.radians(90 + i * 120 + 12); a1 = math.radians(90 + i * 120 + 108)
    pts = [(0.0, -0.045)]
    for k in range(7):
        a = a0 + (a1 - a0) * k / 6
        pts.append((math.cos(a) * 0.045, math.sin(a) * 0.045 - 0.045))
    m.prism(pts, -0.022, -0.014, "brass")
m.cyl((0, -0.024, -0.045), 0.011, 0.008, "brass", "Y", 14)
m.out("seal_plate")
# ---- torcia UV a mano: corpo in gomma, testa con lente viola, interruttore
m = M()
m.cyl((0, 0, 0), 0.022, 0.16, "rubber", "Y", 16)
m.cyl((0, -0.1, 0), 0.034, 0.05, "dark", "Y", 16, 0.026)
m.cyl((0, -0.127, 0), 0.026, 0.006, "uv", "Y", 16)
m.box((0, 0.0, 0.026), (0.016, 0.03, 0.01), "steel")
for i in range(5): m.cyl((0, 0.01 + i * 0.012, 0.0), 0.0235, 0.004, "dark", "Y", 16)
m.cyl((0, 0.085, 0), 0.016, 0.01, "steel", "Y", 12)
m.out("uv_torch")
# ---- quaderno cifrato con elastico
m = M()
m.box((0, 0, 0.012), (0.15, 0.21, 0.024), "cover")
m.box((0.012, 0.0, 0.013), (0.14, 0.2, 0.018), "paper")
m.box((-0.06, 0, 0.012), (0.006, 0.21, 0.026), "dark")
m.box((0.04, 0, 0.026), (0.008, 0.21, 0.002), "strap")
m.box((0.0, 0.0, 0.025), (0.08, 0.05, 0.002), "card")
m.out("cipher_book")
# ---- badge con cordino
m = M()
m.box((0, 0, 0.002), (0.054, 0.086, 0.003), "card")
m.box((0, 0.015, 0.0045), (0.04, 0.025, 0.001), "dark")
m.box((-0.012, -0.02, 0.0045), (0.02, 0.02, 0.001), "steel")
m.tube([(0.0, 0.043, 0.003), (0.06, 0.09, 0.004), (0.15, 0.1, 0.002)], 0.003, "strap", 5)
m.out("id_badge")

# ---- griglia di ventilazione a filo parete (segreto 4): cornice con viti, lamelle inclinate, dietro il condotto scuro. Origine al centro, fronte -Y, 0.8 x 0.5 m
bpy.ops.wm.read_factory_settings(use_empty=True)
m = M()
W, H = 0.8, 0.5
m.box((0, 0.02, 0), (W, 0.05, H), "dark")                                  # fondo del condotto
for sx in (-1, 1): m.box((sx * (W / 2 - 0.02), -0.01, 0), (0.04, 0.05, H), "steel")
for sz in (-1, 1): m.box((0, -0.01, sz * (H / 2 - 0.02)), (W, 0.05, 0.04), "steel")
for k in range(7):                                                          # lamelle inclinate
    m.box((0, -0.025, -H / 2 + 0.07 + k * 0.06), (W - 0.06, 0.012, 0.045), "steel", rotx=0.6)
for sx in (-1, 1):
    for sz in (-1, 1): m.cyl((sx * (W / 2 - 0.02), -0.04, sz * (H / 2 - 0.02)), 0.009, 0.012, "brass", "Y", 8)
m.out("vent_grille")
