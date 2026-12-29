"""Utensili a mano per il pannello portautensili dell'officina (riga 350/336) e morsa da banco: tool_hammer, tool_wrench, tool_pliers, tool_saw, tool_screwdriver, vise.
Gli utensili sono piatti nel piano XZ di Blender, appesi con l'origine al punto di aggancio in alto (Z negativo verso il basso), fronte verso -Y (+Z Godot).
blender --background --python tools/blender/hand_tools.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
def mat(n, c, r, m):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
SP = [("steel", (0.55, 0.56, 0.58), 0.3, 0.9), ("wood", (0.4, 0.26, 0.12), 0.7, 0.0), ("red", (0.65, 0.07, 0.05), 0.6, 0.0), ("yellow", (0.8, 0.6, 0.05), 0.6, 0.0),
      ("dark", (0.04, 0.04, 0.045), 0.7, 0.3), ("iron", (0.12, 0.12, 0.13), 0.5, 0.8), ("blue", (0.05, 0.12, 0.35), 0.6, 0.0)]
K = {s[0]: i for i, s in enumerate(SP)}
def export(name, fn):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm = bmesh.new()
    def box(c, s, k, rot=0.0):
        r = bmesh.ops.create_cube(bm, size=1.0)
        R = Matrix.Rotation(rot, 4, 'Y')
        for v in r["verts"]: v.co = R @ Vector((v.co.x*s[0], v.co.y*s[1], v.co.z*s[2])) + Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
    def cyl(c, rad, ln, k, axis='Z', seg=10):
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=ln)
        R = {'Z': Matrix.Identity(4), 'X': Matrix.Rotation(math.pi/2, 4, 'Y'), 'Y': Matrix.Rotation(math.pi/2, 4, 'X')}[axis]
        for v in r["verts"]: v.co = R @ v.co + Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
    fn(box, cyl)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for s in SP: me.materials.append(mat(*s))
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for ob in bpy.data.objects: ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True)
    print("TOOL", name)
def hammer(box, cyl):
    box((0, 0, -0.18), (0.028, 0.026, 0.34), "wood")
    box((0, 0, -0.025), (0.12, 0.04, 0.045), "iron"); box((0.07, 0, -0.025), (0.03, 0.04, 0.05), "iron"); box((-0.075, 0, -0.025), (0.02, 0.03, 0.03), "iron")
    box((0, 0, -0.34), (0.034, 0.03, 0.03), "dark")
def wrench(box, cyl):
    box((0, 0, -0.17), (0.026, 0.012, 0.34), "steel")
    for z, s in ((-0.02, 1), (-0.32, -1)):
        box((0, 0, z), (0.07, 0.012, 0.06), "steel")
        box((0.02*s, 0, z + 0.01*s), (0.022, 0.014, 0.034), "dark")   # bocca
def pliers(box, cyl):
    box((-0.012, 0, -0.07), (0.016, 0.012, 0.14), "steel", 0.08); box((0.012, 0, -0.07), (0.016, 0.012, 0.14), "steel", -0.08)
    cyl((0, 0, -0.14), 0.014, 0.02, "iron", 'Y', 8)
    box((-0.03, 0, -0.25), (0.026, 0.02, 0.16), "red", 0.06); box((0.03, 0, -0.25), (0.026, 0.02, 0.16), "red", -0.06)
    box((-0.012, 0, -0.03), (0.014, 0.012, 0.06), "steel", -0.05); box((0.012, 0, -0.03), (0.014, 0.012, 0.06), "steel", 0.05)
def saw(box, cyl):
    box((0, 0, -0.03), (0.04, 0.03, 0.06), "wood")
    box((0, 0, -0.07), (0.045, 0.03, 0.025), "wood")
    box((0, 0.0, -0.3), (0.1, 0.004, 0.46), "steel")
    for i in range(20): box((0.052, 0.0, -0.08 - i*0.02), (0.012, 0.004, 0.012), "steel")
def screwdriver(box, cyl):
    cyl((0, 0, -0.05), 0.016, 0.1, "yellow", 'Z', 10); cyl((0, 0, -0.007), 0.012, 0.014, "dark", 'Z', 8)
    cyl((0, 0, -0.18), 0.004, 0.16, "steel", 'Z', 6)
    box((0, 0, -0.263), (0.012, 0.003, 0.012), "steel")
def vise(box, cyl):
    box((0, 0, 0.04), (0.22, 0.18, 0.08), "blue"); box((0, 0.0, 0.13), (0.2, 0.12, 0.1), "blue")
    box((0, -0.065, 0.2), (0.2, 0.03, 0.06), "steel"); box((0, 0.045, 0.2), (0.2, 0.03, 0.06), "iron")
    cyl((0, -0.08, 0.1), 0.012, 0.16, "steel", 'Y', 8); cyl((0, -0.17, 0.1), 0.01, 0.2, "steel", 'X', 6)
    cyl((-0.1, -0.17, 0.1), 0.02, 0.03, "iron", 'X', 8); cyl((0.1, -0.17, 0.1), 0.02, 0.03, "iron", 'X', 8)
for n, f in (("tool_hammer", hammer), ("tool_wrench", wrench), ("tool_pliers", pliers), ("tool_saw", saw), ("tool_screwdriver", screwdriver), ("vise", vise)):
    export(n, f)
