"""Cornice e nastro per manifesti (righe 399/401): poster_frame (cornice sottile in metallo/legno scuro con puntine, 0.6 x 0.9 m, fronte -Y = +Z Godot, il manifesto sta davanti al piano di fondo)
e poster_tape (quattro strisce di nastro adesivo agli angoli, stesso ingombro). blender --background --python tools/blender/poster_set.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
def mat(n, c, r=0.6, m=0.0, a=1.0):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if a < 1.0:
        b.inputs["Alpha"].default_value = a; x.blend_method = 'BLEND' if hasattr(x, 'blend_method') else None
    return x
class M:
    def __init__(s, mats): s.bm = bmesh.new(); s.mats = mats
    def box(s, c, sz, k, rz=0.0):
        before = set(s.bm.faces)
        r = bmesh.ops.create_cube(s.bm, size=1.0)
        rm = Matrix.Rotation(rz, 4, 'Y')
        for v in r["verts"]: v.co = rm @ Vector((v.co.x*sz[0], v.co.y*sz[1], v.co.z*sz[2])) + Vector(c)
        for f in s.bm.faces:
            if f not in before: f.material_index = k
    def cyl(s, c, rad, ln, k):
        r = bmesh.ops.create_cone(s.bm, cap_ends=True, segments=10, radius1=rad, radius2=rad, depth=ln)
        rm = Matrix.Rotation(math.pi/2, 4, 'X')
        for v in r["verts"]: v.co = rm @ v.co + Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = k
    def out(s, name):
        me = bpy.data.meshes.new(name); s.bm.to_mesh(me); s.bm.free()
        for m in s.mats: me.materials.append(m)
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
        for ob in bpy.data.objects: ob.select_set(ob is o)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True, use_selection=True)
        bpy.data.objects.remove(o); print("OK", name)
bpy.ops.wm.read_factory_settings(use_empty=True)
W, H = 0.6, 0.9
# cornice: quattro profili, la faccia anteriore e' a y = -0.02; dietro una lastra scura che da' spessore alla parete (il manifesto, un quad, sta a y = -0.021 davanti)
m = M([mat("frame", (0.07, 0.065, 0.06), 0.45, 0.8), mat("back", (0.03, 0.03, 0.03), 0.9), mat("pin", (0.6, 0.58, 0.5), 0.3, 0.9), mat("rust", (0.25, 0.1, 0.04), 0.9, 0.3)])
b = 0.028
m.box((0, -0.008, 0), (W + 2 * b, 0.016, H + 2 * b), 1)
for sz in (-1, 1):
    m.box((0, -0.017, sz * (H / 2 + b / 2)), (W + 2 * b, 0.034, b), 0)
    m.box((sz * (W / 2 + b / 2), -0.017, 0), (b, 0.034, H), 0)
for sx in (-1, 1):
    for sz in (-1, 1):
        m.cyl((sx * (W / 2 + b / 2), -0.036, sz * (H / 2 + b / 2)), 0.007, 0.006, 2)
m.box((0.0, -0.036, H / 2 + b / 2), (0.1, 0.004, 0.018), 3)
m.out("poster_frame")
# nastro adesivo: 4 pezzi inclinati (beige opaco), spessore 2 mm
m = M([mat("tape", (0.75, 0.68, 0.45), 0.85)])
for sx in (-1, 1):
    for sz in (-1, 1):
        m.box((sx * (W / 2 - 0.03), -0.003, sz * (H / 2 - 0.03)), (0.16, 0.004, 0.045), 0, rz=sx * sz * 0.75)
m.out("poster_tape")
