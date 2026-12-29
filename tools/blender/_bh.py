"""Helper comuni per i modelli propri (box con smusso, cilindri, prismi, tagli booleani, esportazione per materiale). Uso: exec(open(_bh.py).read()) dagli altri script."""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.join(os.environ.get("DAX_ROOT", os.getcwd()), "assets/models/props")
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

def export(name):
    by = {}
    for o in OBJS:
        if o.name in bpy.data.objects: by.setdefault(o["m"], []).append(o)
    for k, lst in by.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in lst: o.select_set(True)
        bpy.context.view_layer.objects.active = lst[0]
        if len(lst) > 1: bpy.ops.object.join()
        bpy.context.active_object.name = name + "_" + k
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True)
    print("EXPORT", name, sum(len(o.data.polygons) for o in bpy.data.objects))
