"""Lanciafiamme proprio (riga 426.22), generico MDSC senza marchi. Canna lungo +X (avanti), Z su: tubo con manica termica a anelli, ugello con fiammella pilota,
impugnatura a pistola con ponticello, impugnatura anteriore, serbatoio laterale del carburante con cinghie, tubo flessibile, manometro e valvola a volantino.
Esporta assets/models/weapons/flamethrower_mdsc.glb. blender --background --python tools/blender/flamethrower.py"""
import bpy, math, os
from mathutils import Vector

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "weapons", "flamethrower_mdsc.glb"))
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, col, metal, rough, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = 6.0
    return m

M = {"olive": mat("VerniceOliva", (0.16, 0.2, 0.09), 0.3, 0.55), "steel": mat("AcciaioBrunito", (0.08, 0.085, 0.09), 0.9, 0.35), "brass": mat("Ottone", (0.62, 0.45, 0.16), 0.9, 0.3),
     "rubber": mat("Gomma", (0.02, 0.02, 0.02), 0.0, 0.85), "red": mat("RossoValvola", (0.55, 0.05, 0.03), 0.2, 0.5), "wood": mat("Legno", (0.3, 0.15, 0.06), 0.0, 0.55),
     "flame": mat("FiammaPilota", (0.4, 0.6, 1.0), 0.0, 0.3, (0.3, 0.55, 1.0)), "dial": mat("Quadrante", (0.9, 0.9, 0.85), 0.0, 0.5), "worn": mat("MetalloUsurato", (0.45, 0.45, 0.46), 0.9, 0.4)}
objs = []

def fin(o, key, bevel):
    if bevel > 0:
        md = o.modifiers.new("b", 'BEVEL'); md.width = bevel; md.segments = 2
        bpy.ops.object.modifier_apply(modifier="b")
    o.data.materials.append(M[key])
    objs.append(o)
    return o

def box(c, s, key, rot=(0, 0, 0), bevel=0.003):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=c)
    o = bpy.context.active_object
    o.scale = s
    o.rotation_euler = rot
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    return fin(o, key, bevel)

def cyl(c, r, length, key, axis="X", verts=20, r2=None, bevel=0.0):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=length, location=c)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=length, location=c)
    o = bpy.context.active_object
    if axis == "X":
        o.rotation_euler = (0, math.pi / 2, 0)
    elif axis == "Y":
        o.rotation_euler = (math.pi / 2, 0, 0)
    bpy.ops.object.transform_apply(rotation=True)
    bpy.ops.object.shade_smooth()
    return fin(o, key, bevel)

def tube(p0, p1, r, key, verts=8):
    a, b = Vector(p0), Vector(p1)
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d.length, location=(a + b) / 2)
    o = bpy.context.active_object
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bpy.ops.object.transform_apply(rotation=True)
    bpy.ops.object.shade_smooth()
    return fin(o, key, 0)

# canna: tubo interno, manica termica con anelli, ugello conico, fiammella pilota
cyl((0.25, 0, 0.03), 0.017, 0.95, "steel", "X", 20)
cyl((0.18, 0, 0.03), 0.034, 0.55, "worn", "X", 24, bevel=0.0)
for k in range(11):
    cyl((-0.05 + k * 0.05, 0, 0.03), 0.0385, 0.012, "olive", "X", 24)
for k in range(8):
    for q in range(8):
        a = q * math.pi / 4
        box((0.0 + k * 0.06 + 0.02, math.cos(a) * 0.0345, 0.03 + math.sin(a) * 0.0345), (0.018, 0.006, 0.006), "rubber", bevel=0.0)   # fori di raffreddamento
cyl((0.66, 0, 0.03), 0.026, 0.1, "steel", "X", 20, r2=0.014)                           # ugello
cyl((0.72, 0, 0.03), 0.016, 0.02, "brass", "X", 18)
tube((0.62, 0.0, 0.065), (0.74, 0.0, 0.07), 0.004, "brass")                           # tubicino pilota
box((0.745, 0, 0.074), (0.012, 0.012, 0.012), "flame", bevel=0.001)                    # fiammella
# corpo valvola e impugnature
box((-0.05, 0, 0.0), (0.2, 0.07, 0.1), "olive", bevel=0.008)
box((0.0, 0, 0.0), (0.12, 0.074, 0.05), "steel", bevel=0.004)
box((-0.09, 0, -0.1), (0.04, 0.045, 0.17), "wood", rot=(0, -0.2, 0), bevel=0.01)       # impugnatura a pistola
box((-0.02, 0, -0.055), (0.11, 0.03, 0.006), "steel", bevel=0.001)                       # ponticello
box((-0.075, 0, -0.045), (0.006, 0.026, 0.03), "steel", rot=(0, 0.3, 0), bevel=0.001)    # grilletto
box((0.34, 0, -0.04), (0.035, 0.04, 0.13), "wood", rot=(0, 0.08, 0), bevel=0.008)        # impugnatura anteriore
# serbatoio laterale (sinistra, -Y) con cinghie, tubo flessibile verso il corpo
cyl((0.12, -0.12, -0.02), 0.075, 0.5, "olive", "X", 28)
cyl((0.37, -0.12, -0.02), 0.075, 0.03, "steel", "X", 28)
cyl((-0.13, -0.12, -0.02), 0.075, 0.03, "steel", "X", 28)
for x in (0.0, 0.25):
    cyl((x, -0.12, -0.02), 0.079, 0.035, "rubber", "X", 28)                              # cinghie
cyl((0.12, -0.12, 0.062), 0.022, 0.05, "brass", "Z", 16) if False else None
cyl((0.12, -0.12, 0.07), 0.02, 0.03, "brass", "Y", 16, bevel=0.0) if False else None
bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.022, depth=0.03, location=(0.12, -0.12, 0.085))
o = bpy.context.active_object; fin(o, "brass", 0)                                        # bocchettone di carico
cyl((0.12, -0.12, 0.11), 0.016, 0.02, "steel", "Y", 12) if False else None
tube((0.04, -0.12, 0.07), (-0.02, -0.07, 0.04), 0.011, "rubber", 10)                    # tubo flessibile (due tratti)
tube((-0.02, -0.07, 0.04), (-0.04, -0.03, 0.0), 0.011, "rubber", 10)
# manometro e volantino rosso sul lato destro
cyl((-0.05, 0.047, 0.04), 0.026, 0.02, "steel", "Y", 24)
cyl((-0.05, 0.059, 0.04), 0.02, 0.004, "dial", "Y", 24)
box((-0.05, 0.062, 0.043), (0.002, 0.003, 0.017), "red", rot=(0.0, 0.0, 0.5), bevel=0.0)
cyl((0.04, 0.045, 0.01), 0.022, 0.012, "red", "Y", 16)
for q in range(4):
    a = q * math.pi / 2 + 0.4
    box((0.04 + math.cos(a) * 0.016, 0.055, 0.01 + math.sin(a) * 0.016), (0.006, 0.006, 0.014), "red", bevel=0.0)
cyl((0.04, 0.036, 0.01), 0.007, 0.03, "steel", "Y", 10)
bpy.ops.object.select_all(action='DESELECT')
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.object.join()
j = bpy.context.active_object
j.name = "Lanciafiamme"
print("FLAME tri", sum(len(p.vertices) - 2 for p in j.data.polygons), tuple(round(x, 2) for x in j.dimensions))
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_apply=True)
