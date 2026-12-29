"""Bagno degli alloggi (riga 341): wc, lavabo con specchio, doccia con tendina, cabina. Fronte verso -Y di Blender (+Z Godot), schiena a +Y.
blender --background --python tools/blender/bath.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
def mat(n, c, r, m, e=None):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
SP = [("ceramic", (0.8, 0.8, 0.76), 0.25, 0.0), ("steel", (0.6, 0.6, 0.62), 0.3, 1.0), ("tile", (0.45, 0.5, 0.48), 0.4, 0.0), ("mirror", (0.55, 0.62, 0.65), 0.05, 1.0),
      ("curtain", (0.25, 0.4, 0.45), 0.8, 0.0), ("dark", (0.04, 0.04, 0.045), 0.6, 0.2), ("door", (0.3, 0.34, 0.3), 0.5, 0.4), ("rust", (0.35, 0.16, 0.07), 0.8, 0.4)]
K = {s[0]: i for i, s in enumerate(SP)}
def build(name, fn):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ms = [mat(*s) for s in SP]
    bm = bmesh.new()
    def box(c, s, k, bev=0.0):
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r["verts"]: v.co = Vector((v.co.x*s[0]+c[0], v.co.y*s[1]+c[1], v.co.z*s[2]+c[2]))
        fs = set(f for v in r["verts"] for f in v.link_faces)
        for f in fs: f.material_index = K[k]
        if bev > 0: bmesh.ops.bevel(bm, geom=list(set(e for f in fs for e in f.edges)), offset=bev, segments=2, affect='EDGES')
    def cyl(c, r0, h, k, seg=16, r1=None, ax='Z'):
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
    print("BATH", name)
def toilet(box, cyl):
    box((0, 0.22, 0.5), (0.4, 0.2, 0.4), "ceramic", 0.02)           # cassetta
    box((0, 0.22, 0.72), (0.42, 0.22, 0.04), "ceramic", 0.01)
    cyl((0, 0.18, 0.88), 0.03, 0.03, "steel", 8)                     # pulsante
    cyl((0, -0.08, 0.2), 0.17, 0.4, "ceramic", 18, 0.22)             # tazza
    cyl((0, -0.1, 0.42), 0.21, 0.04, "ceramic", 18)                  # bordo
    cyl((0, -0.1, 0.45), 0.2, 0.03, "dark", 18)                      # sedile
    box((0, 0.1, 0.46), (0.36, 0.08, 0.02), "dark")
    box((0.0, 0.05, 0.04), (0.3, 0.3, 0.08), "ceramic")
def sink(box, cyl):
    box((0, 0.1, 0.8), (0.55, 0.4, 0.14), "ceramic", 0.03)           # vasca
    box((0, 0.08, 0.86), (0.42, 0.3, 0.06), "dark")
    cyl((0, 0.2, 0.55), 0.05, 0.5, "ceramic", 10)                    # sifone/colonna
    cyl((0, 0.27, 0.99), 0.02, 0.16, "steel", 8)                     # rubinetto
    box((0, 0.2, 1.07), (0.03, 0.14, 0.03), "steel")
    for sx in (-0.1, 0.1): cyl((sx, 0.27, 0.92), 0.025, 0.04, "steel", 8)
    box((0, 0.29, 1.5), (0.5, 0.02, 0.7), "steel")                   # cornice specchio
    box((0, 0.275, 1.5), (0.46, 0.01, 0.66), "mirror")
    box((0, 0.26, 1.2), (0.4, 0.04, 0.02), "steel")                  # mensola
def shower(box, cyl):
    box((0, 0.0, 0.03), (0.9, 0.9, 0.06), "tile")                    # piatto
    cyl((0.0, 0.0, 0.065), 0.04, 0.01, "dark", 10)
    box((0.42, 0.0, 1.1), (0.03, 0.9, 2.1), "tile")                  # pareti
    box((-0.42, 0.0, 1.1), (0.03, 0.9, 2.1), "tile")
    box((0.0, 0.43, 1.1), (0.9, 0.03, 2.1), "tile")
    cyl((0.0, 0.3, 1.9), 0.015, 0.4, "steel", 8, None, 'Y')          # braccio doccia
    cyl((0.0, 0.1, 1.9), 0.09, 0.03, "steel", 14, None, 'Z')         # soffione
    cyl((0.25, 0.4, 1.2), 0.015, 1.0, "steel", 8)                    # tubo
    box((0.25, 0.38, 1.1), (0.1, 0.04, 0.1), "steel")                # miscelatore
    box((0, -0.44, 2.05), (0.9, 0.02, 0.04), "steel")                # binario tenda
    for i in range(5): box((-0.35 + i * 0.175, -0.44, 1.05), (0.15, 0.015, 1.9), "curtain")   # tenda a pieghe
    for i in range(10): box((-0.4 + i * 0.09, -0.44, 2.0), (0.012, 0.012, 0.05), "steel")      # anelli
def stall(box, cyl):
    box((0, -0.55, 1.15), (0.9, 0.04, 1.8), "door")                  # porta
    box((0, -0.57, 1.55), (0.7, 0.01, 0.3), "dark")
    box((0.3, -0.58, 1.15), (0.08, 0.04, 0.05), "steel")             # chiavistello
    for sx in (-0.47, 0.47): box((sx, 0.0, 1.15), (0.04, 1.1, 1.8), "door")   # divisori
    for sx in (-0.47, 0.47):
        for sy in (-0.55, 0.55): cyl((sx, sy, 0.1), 0.02, 0.2, "steel", 8)   # piedini
    box((0.0, 0.5, 1.0), (0.1, 0.03, 0.2), "steel")                  # portarotolo
    cyl((0.0, 0.5, 1.0), 0.06, 0.12, "ceramic", 12, None, 'X')       # rotolo
build("toilet", toilet); build("sink_mirror", sink); build("shower", shower); build("stall", stall)
