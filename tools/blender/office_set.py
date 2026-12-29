"""Arredi d'ufficio (riga 336): scrivania con cassettiera, sedia girevole, schedario a 4 cassetti, distributore d'acqua, appendiabiti, pianta secca, cestino a rete,
libreria con raccoglitori, lavagna con cavalletto. Fronte verso -Y di Blender (+Z Godot), origine a terra.
blender --background --python tools/blender/office_set.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
def mat(n, c, r, m):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
SP = [("wood", (0.28, 0.17, 0.09), 0.65, 0.0), ("steel", (0.55, 0.56, 0.58), 0.35, 1.0), ("grey", (0.32, 0.34, 0.33), 0.5, 0.4), ("dark", (0.04, 0.04, 0.045), 0.55, 0.2),
      ("olive", (0.22, 0.28, 0.2), 0.5, 0.3), ("white", (0.82, 0.82, 0.8), 0.4, 0.0), ("blue", (0.1, 0.25, 0.5), 0.35, 0.0), ("leaf", (0.25, 0.22, 0.08), 0.8, 0.0),
      ("pot", (0.4, 0.2, 0.12), 0.7, 0.0), ("red", (0.5, 0.06, 0.05), 0.5, 0.0), ("paper", (0.78, 0.74, 0.62), 0.9, 0.0), ("green", (0.12, 0.3, 0.2), 0.6, 0.0)]
K = {s[0]: i for i, s in enumerate(SP)}
def build(name, fn):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ms = [mat(*s) for s in SP]
    bm = bmesh.new()
    def box(c, s, k, bev=0.0, rz=0.0):
        r = bmesh.ops.create_cube(bm, size=1.0)
        cs, sn = math.cos(rz), math.sin(rz)
        for v in r["verts"]:
            x, y, z = v.co.x*s[0], v.co.y*s[1], v.co.z*s[2]
            v.co = Vector((x*cs - y*sn + c[0], x*sn + y*cs + c[1], z + c[2]))
        fs = set(f for v in r["verts"] for f in v.link_faces)
        for f in fs: f.material_index = K[k]
        if bev > 0: bmesh.ops.bevel(bm, geom=list(set(e for f in fs for e in f.edges)), offset=bev, segments=2, affect='EDGES')
    def cyl(c, r0, h, k, seg=14, r1=None, ax='Z'):
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r0, radius2=(r0 if r1 is None else r1), depth=h)
        rot = {'Z': Matrix.Identity(4), 'Y': Matrix.Rotation(math.pi/2, 4, 'X'), 'X': Matrix.Rotation(math.pi/2, 4, 'Y')}[ax]
        for v in r["verts"]: v.co = rot @ v.co + Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
    fn(box, cyl)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in ms: me.materials.append(m)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for ob in bpy.data.objects: ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True)
    print("OFF", name)
def desk(box, cyl):
    box((0, 0, 0.74), (1.5, 0.75, 0.04), "wood", 0.008)                # piano
    box((-0.6, 0.0, 0.37), (0.04, 0.7, 0.74), "grey")                  # fianco sinistro
    for k in range(3):                                                  # cassettiera destra
        box((0.52, 0.0, 0.62 - k * 0.22), (0.42, 0.66, 0.2), "grey", 0.005)
        box((0.52, -0.34, 0.62 - k * 0.22), (0.14, 0.015, 0.025), "steel")
    box((0.0, 0.34, 0.5), (1.1, 0.02, 0.4), "grey")                    # pannello posteriore
    box((0.0, 0.0, 0.14), (0.04, 0.0, 0.0), "dark")
    box((-0.3, 0.1, 0.78), (0.4, 0.28, 0.005), "green")                # sottomano
    box((0.1, -0.1, 0.77), (0.3, 0.21, 0.01), "paper")                 # fogli
    box((0.25, -0.05, 0.775), (0.3, 0.21, 0.01), "paper", 0.0, 0.3)
    cyl((-0.55, 0.2, 0.8), 0.04, 0.08, "red", 10)                      # portapenne
    cyl((-0.1, 0.25, 0.82), 0.03, 0.12, "steel", 8, 0.015)             # lampada: stelo
    box((-0.1, 0.2, 0.9), (0.14, 0.08, 0.05), "dark", 0.01)
def chair(box, cyl):
    cyl((0, 0, 0.5), 0.025, 0.4, "steel", 8)                            # colonna
    for k in range(5):
        a = k * math.tau / 5
        box((math.cos(a) * 0.2, math.sin(a) * 0.2, 0.08), (0.4, 0.04, 0.03), "dark", 0.004, a)
        cyl((math.cos(a) * 0.38, math.sin(a) * 0.38, 0.035), 0.03, 0.05, "dark", 8)
    box((0, 0, 0.5), (0.46, 0.44, 0.08), "blue", 0.03)                  # seduta
    box((0, 0.2, 0.82), (0.44, 0.07, 0.5), "blue", 0.03)                # schienale
    box((-0.25, 0.0, 0.65), (0.04, 0.3, 0.03), "dark"); box((0.25, 0.0, 0.65), (0.04, 0.3, 0.03), "dark")
    box((-0.25, 0.0, 0.58), (0.03, 0.03, 0.14), "dark"); box((0.25, 0.0, 0.58), (0.03, 0.03, 0.14), "dark")
def filing(box, cyl):
    box((0, 0, 0.66), (0.46, 0.6, 1.32), "olive", 0.01)
    for k in range(4):
        box((0, -0.305, 0.25 + k * 0.3), (0.42, 0.01, 0.27), "olive", 0.004)
        box((0, -0.318, 0.31 + k * 0.3), (0.16, 0.02, 0.03), "steel")
        box((0, -0.312, 0.2 + k * 0.3), (0.1, 0.005, 0.05), "paper")
def cooler(box, cyl):
    box((0, 0, 0.45), (0.34, 0.34, 0.9), "white", 0.02)
    cyl((0, 0, 1.08), 0.15, 0.4, "blue", 16)                            # bottiglione
    cyl((0, 0, 1.3), 0.06, 0.06, "blue", 12)
    box((0, -0.18, 0.78), (0.14, 0.04, 0.12), "dark"); box((-0.05, -0.2, 0.8), (0.03, 0.04, 0.03), "red"); box((0.05, -0.2, 0.8), (0.03, 0.04, 0.03), "blue")
    box((0, -0.18, 0.62), (0.2, 0.06, 0.02), "steel")
def coatstand(box, cyl):
    cyl((0, 0, 0.8), 0.025, 1.6, "dark", 8)
    cyl((0, 0, 0.03), 0.22, 0.05, "dark", 14)
    for k in range(4):
        a = k * math.pi / 2 + 0.4
        box((math.cos(a) * 0.1, math.sin(a) * 0.1, 1.55), (0.2, 0.02, 0.02), "dark", 0.0, a)
        cyl((math.cos(a) * 0.2, math.sin(a) * 0.2, 1.58), 0.015, 0.06, "dark", 6)
    box((0.12, 0.0, 1.2), (0.3, 0.12, 0.8), "olive", 0.03)              # cappotto appeso
    cyl((0, 0, 1.64), 0.1, 0.04, "dark", 12)
def plant(box, cyl):
    cyl((0, 0, 0.2), 0.16, 0.4, "pot", 12, 0.12)
    cyl((0, 0, 0.4), 0.15, 0.03, "dark", 12)
    for k in range(7):
        a = k * math.tau / 7
        box((math.cos(a) * 0.12, math.sin(a) * 0.12, 0.62), (0.025, 0.025, 0.4), "leaf", 0.0, 0.0)
        box((math.cos(a) * 0.2, math.sin(a) * 0.2, 0.78), (0.18, 0.03, 0.02), "leaf", 0.0, a)
def bin_(box, cyl):
    cyl((0, 0, 0.15), 0.14, 0.3, "steel", 14, 0.11)
    for k in range(6):
        a = k * math.tau / 6
        box((math.cos(a) * 0.125, math.sin(a) * 0.125, 0.15), (0.01, 0.01, 0.3), "dark")
    box((0.03, 0.0, 0.33), (0.12, 0.09, 0.03), "paper", 0.0, 0.5)
def shelf(box, cyl):
    box((-0.485, 0, 1.0), (0.03, 0.32, 2.0), "grey", 0.004)      # fianchi
    box((0.485, 0, 1.0), (0.03, 0.32, 2.0), "grey", 0.004)
    box((0, 0.15, 1.0), (0.94, 0.02, 2.0), "dark")                # fondo sottile
    box((0, 0, 1.99), (1.0, 0.32, 0.03), "grey", 0.004)           # cappello
    for k in range(5): box((0, -0.01, 0.1 + k * 0.4), (0.96, 0.3, 0.03), "grey")
    import random
    random.seed(7)
    cols = ["red", "blue", "olive", "paper", "wood", "green", "dark"]
    for lvl in range(4):
        x = -0.43
        while x < 0.38:
            w = random.uniform(0.04, 0.08); h = random.uniform(0.25, 0.34)
            box((x + w / 2, -0.03, 0.12 + lvl * 0.4 + h / 2), (w, 0.22, h), random.choice(cols), 0.003)
            x += w + 0.005
            if random.random() < 0.08: x += 0.18
def board(box, cyl):
    box((0, 0, 1.55), (1.3, 0.04, 0.9), "white", 0.01)
    box((0, 0.0, 1.55), (1.36, 0.03, 0.96), "steel", 0.0)
    box((0, -0.025, 1.55), (1.24, 0.01, 0.84), "white")
    box((0, -0.03, 1.2), (1.0, 0.04, 0.03), "steel")
    for sx in (-0.5, 0.5):
        box((sx, 0.2, 0.7), (0.04, 0.04, 1.4), "dark", 0.0, 0.0)
        box((sx, 0.0, 0.7), (0.04, 0.5, 0.04), "dark")
        box((sx, 0.0, 1.0), (0.04, 0.04, 0.6), "dark")
    for k in range(5): box((-0.45 + k * 0.1, -0.03, 1.8 - (k % 3) * 0.1), (0.07, 0.006, 0.02), ["red", "blue", "green", "dark", "red"][k])
for n, f in (("desk_office", desk), ("chair_office", chair), ("filing_cabinet", filing), ("water_cooler", cooler), ("coat_stand", coatstand), ("plant_dry", plant), ("bin_mesh", bin_), ("bookshelf", shelf), ("whiteboard", board)):
    build(n, f)
