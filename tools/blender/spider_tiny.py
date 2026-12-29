"""Ragno piccolo proprio (riga 424.2, rifatto il 25/12): cefalotorace e addome ellissoidali, 2 occhi, 8 zampe a due segmenti (femore che sale, tibia che scende) con ginocchio,
piedini appoggiati. Leggibile anche da lontano e dietro un vetro: i vecchi ragnetti erano stecche sparse (solo zampe visibili). Avanti = -Z (Godot), su = +Y, apertura zampe circa 0,19 m.
Esporta assets/models/creatures/spider_tiny.glb. blender --background --python tools/blender/spider_tiny.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "creatures", "spider_tiny.glb"))
bpy.ops.wm.read_factory_settings(use_empty=True)

def g(x, y, z):          # coordinate Godot (y su, avanti -z) -> Blender (z su, avanti +y)
    return Vector((x, -z, y))

def mat(name, col, rough, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m

BODY = mat("ragno_corpo", (0.05, 0.035, 0.03), 0.45)
MARK = mat("ragno_disegno", (0.30, 0.07, 0.03), 0.5)
EYE = mat("ragno_occhi", (0.8, 0.1, 0.05), 0.15)

parts = []
def add(obj, m):
    obj.data.materials.append(m)
    parts.append(obj)
    return obj

def ellipsoid(c, r, m, seg=18, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=1.0, location=g(*c))
    o = bpy.context.active_object
    o.scale = (r[0], r[2], r[1])      # x, z(Godot)->y Blender, y->z
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.shade_smooth()
    return add(o, m)

def tube(p0, p1, r0, r1, m, verts=8):
    a, b = g(*p0), g(*p1)
    d = b - a
    L = d.length
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r0, radius2=r1, depth=L, location=(a + b) / 2)
    o = bpy.context.active_object
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bpy.ops.object.transform_apply(rotation=True)
    bpy.ops.object.shade_smooth()
    return add(o, m)

# corpo
ellipsoid((0, 0.016, -0.006), (0.0155, 0.0115, 0.021), BODY)         # cefalotorace
ellipsoid((0, 0.019, 0.03), (0.021, 0.019, 0.03), BODY)              # addome
ellipsoid((0, 0.0285, 0.03), (0.007, 0.0045, 0.018), MARK, 12, 8)     # disegno sul dorso
for sx in (-1, 1):
    ellipsoid((sx * 0.0065, 0.023, -0.0255), (0.0032, 0.0032, 0.0032), EYE, 8, 6)
    ellipsoid((sx * 0.0035, 0.0185, -0.0265), (0.002, 0.002, 0.002), EYE, 8, 6)
    # cheliceri
    tube((sx * 0.004, 0.012, -0.022), (sx * 0.004, 0.006, -0.03), 0.0025, 0.0012, BODY, 6)
# zampe: 4 per lato, ginocchio alto, piede a terra, con sfasamento avanti/indietro
for sx in (-1, 1):
    for k in range(4):
        zz = -0.016 + 0.0105 * k
        fan = (-0.9 + 0.55 * k) * 0.018          # le anteriori vanno avanti, le posteriori indietro
        hip = (sx * 0.012, 0.015, zz)
        knee = (sx * 0.052, 0.048, zz + fan * 0.9)
        foot = (sx * 0.098, 0.0015, zz + fan * 2.0)
        tube(hip, knee, 0.004, 0.003, BODY)
        ellipsoid(knee, (0.0042, 0.0042, 0.0042), BODY, 8, 6)
        tube(knee, foot, 0.003, 0.0013, BODY)
for o in bpy.data.objects:
    o.select_set(o in parts)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
o = bpy.context.active_object
o.name = "Ragnetto"
tri = sum(len(p.vertices) - 2 for p in o.data.polygons)
print("SPIDER tri", tri, "dim", tuple(round(x, 3) for x in o.dimensions))
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_apply=True)
