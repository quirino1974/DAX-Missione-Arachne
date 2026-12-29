"""Carrello portabombole da saldatura (riga 350/336): telaio tubolare con due ruote a raggi e piedino, due bombole (blu ossigeno, rossa acetilene) con ogiva, valvola, manometri doppi,
catena di sicurezza, tubi gialli e blu che finiscono in una torcia appoggiata. 0.9 x 0.5 x 1.25 m, lungo asse X, fronte verso -Y di Blender.
blender --background --python tools/blender/gas_cart.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, c, r, m):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
SP = [("steel", (0.45, 0.46, 0.48), 0.35, 0.9), ("blue", (0.05, 0.15, 0.45), 0.4, 0.5), ("red", (0.6, 0.06, 0.04), 0.4, 0.5), ("brass", (0.7, 0.5, 0.15), 0.3, 0.9),
      ("rubber", (0.02, 0.02, 0.022), 0.9, 0.0), ("hose_y", (0.75, 0.6, 0.05), 0.6, 0.0), ("hose_b", (0.05, 0.1, 0.4), 0.6, 0.0), ("dial", (0.85, 0.85, 0.8), 0.4, 0.0), ("black", (0.01, 0.01, 0.012), 0.5, 0.3)]
K = {s[0]: i for i, s in enumerate(SP)}
bm = bmesh.new()
def box(c, s, k):
    r = bmesh.ops.create_cube(bm, size=1.0)
    for v in r["verts"]: v.co = Vector((v.co.x*s[0]+c[0], v.co.y*s[1]+c[1], v.co.z*s[2]+c[2]))
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
def cyl(c, rad, ln, k, axis='Z', seg=16, rad2=None):
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad if rad2 is None else rad2, depth=ln)
    R = {'Z': Matrix.Identity(4), 'X': Matrix.Rotation(math.pi/2, 4, 'Y'), 'Y': Matrix.Rotation(math.pi/2, 4, 'X')}[axis]
    for v in r["verts"]: v.co = R @ v.co + Vector(c)
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
def sph(c, rad, k):
    r = bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=8, radius=rad)
    for v in r["verts"]: v.co = v.co + Vector(c)
    for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
# telaio: base, pianali, montanti, maniglia
box((0, 0, 0.18), (0.9, 0.5, 0.03), "steel")                           # pianale
for sx in (-0.42, 0.42): box((sx, 0.0, 0.62), (0.03, 0.03, 1.0), "steel")
box((0.0, 0.2, 0.62), (0.84, 0.03, 0.03), "steel"); box((0, 0.2, 1.12), (0.9, 0.03, 0.03), "steel"); box((0, -0.2, 0.62), (0.84, 0.03, 0.03), "steel")
box((0, 0.24, 0.5), (0.84, 0.02, 0.02), "steel")                       # barra posteriore
cyl((0, 0.27, 1.12), 0.015, 0.9, "steel", 'X', 8)                      # maniglia a barra
cyl((-0.45, 0.27, 1.12), 0.015, 0.16, "steel", 'Y', 8); cyl((0.45, 0.27, 1.12), 0.015, 0.16, "steel", 'Y', 8)
# ruote posteriori a raggi e piedino anteriore
for sx in (-0.5, 0.5):
    cyl((sx, 0.2, 0.2), 0.2, 0.06, "rubber", 'X', 18)
    cyl((sx, 0.2, 0.2), 0.14, 0.07, "steel", 'X', 14)
    cyl((sx, 0.2, 0.2), 0.03, 0.09, "steel", 'X', 8)
    for a in range(4):
        r = bmesh.ops.create_cube(bm, size=1.0)
        R = Matrix.Rotation(a*math.pi/4, 4, 'X')
        for v in r["verts"]: v.co = R @ Vector((v.co.x*0.01, v.co.y*0.01, v.co.z*0.28)) + Vector((sx, 0.2, 0.2))
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K["steel"]
cyl((-0.42, -0.2, 0.08), 0.04, 0.16, "steel", 'Z', 8); cyl((0.42, -0.2, 0.08), 0.04, 0.16, "steel", 'Z', 8)
# bombole
for sx, col, h in ((-0.2, "blue", 1.0), (0.2, "red", 0.9)):
    cyl((sx, 0.0, 0.2+h/2 - 0.02), 0.095, h, col, 'Z', 18)
    sph((sx, 0.0, 0.2+h-0.06), 0.095, col)
    cyl((sx, 0.0, 0.2+h+0.03), 0.03, 0.08, "steel", 'Z', 10)
    cyl((sx, 0.0, 0.2+h+0.1), 0.05, 0.03, "brass", 'Z', 10)
    # collarino, manometri doppi con quadrante
    cyl((sx, -0.01, 0.2+h-0.18), 0.1, 0.03, "black", 'Z', 18)
    cyl((sx-0.05, -0.12, 0.2+h-0.08), 0.045, 0.03, "dial", 'Y', 16); cyl((sx+0.05, -0.12, 0.2+h-0.08), 0.045, 0.03, "dial", 'Y', 16)
    cyl((sx-0.05, -0.135, 0.2+h-0.08), 0.035, 0.005, "black", 'Y', 14); cyl((sx+0.05, -0.135, 0.2+h-0.08), 0.035, 0.005, "black", 'Y', 14)
    cyl((sx, -0.07, 0.2+h-0.04), 0.02, 0.1, "brass", 'Y', 8)
# catena di sicurezza e tubi che scendono al pianale, torcia appoggiata
cyl((0, -0.12, 0.7), 0.004, 0.45, "steel", 'X', 6)
cyl((-0.3, -0.18, 0.9), 0.012, 0.55, "hose_b", 'Z', 6); cyl((0.3, -0.18, 0.75), 0.012, 0.5, "hose_y", 'Z', 6)
box((0, -0.24, 0.215), (0.5, 0.05, 0.02), "hose_y"); box((0, -0.24, 0.235), (0.45, 0.04, 0.02), "hose_b")
cyl((0.0, -0.22, 0.25), 0.015, 0.4, "brass", 'X', 8); cyl((-0.2, -0.22, 0.25), 0.02, 0.1, "black", 'X', 8)
me = bpy.data.meshes.new("gas_cart"); bm.to_mesh(me); bm.free()
for s in SP: me.materials.append(mat(*s))
o = bpy.data.objects.new("gas_cart", me); bpy.context.scene.collection.objects.link(o)
for ob in bpy.data.objects: ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "gas_cart.glb"), export_format='GLB', export_apply=True)
print("CART ok")
