"""Osso per Rex (riga 335): diafisi con quattro nodi. blender --background --python tools/blender/bone.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
bpy.ops.wm.read_factory_settings(use_empty=True)
m = bpy.data.materials.new("bone"); m.use_nodes = True
b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (0.82, 0.76, 0.6, 1); b.inputs["Roughness"].default_value = 0.8
bm = bmesh.new()
def cyl(c, r0, ln):
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=14, radius1=r0, radius2=r0, depth=ln)
    rot = Matrix.Rotation(math.pi/2, 4, 'Y')
    for v in r["verts"]: v.co = rot @ v.co + Vector(c)
def sph(c, r0):
    r = bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=8, radius=r0)
    for v in r["verts"]: v.co = v.co + Vector(c)
cyl((0, 0, 0.03), 0.03, 0.3)
for sx in (-1, 1):
    for sy in (-1, 1):
        sph((sx * 0.16, sy * 0.028, 0.035), 0.04)
me = bpy.data.meshes.new("bone"); bm.to_mesh(me); bm.free(); me.materials.append(m)
for p in me.polygons: p.use_smooth = True
o = bpy.data.objects.new("bone", me); bpy.context.scene.collection.objects.link(o)
for ob in bpy.data.objects: ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "bone.glb"), export_format='GLB', export_apply=True)
print("BONE ok")
