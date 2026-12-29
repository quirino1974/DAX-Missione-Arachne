# Camper laboratorio MDSC LAB (solo guscio esterno: collisioni e interno restano quelli del gioco).
# Coordinate Blender: X = larghezza (porta su +X), Y = lunghezza (fronte verso -Y), Z = su. Origine al centro del pavimento.
# Gioco: z_gioco = -Y. Uso: blender -b --python camper.py -- <uscita.glb>
import os
import bpy, bmesh, math, sys
import numpy as np
from mathutils import Vector, Matrix

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/camper.glb"
SZ = 2048
bpy.ops.wm.read_factory_settings(use_empty=True)

W, L, H = 2.7, 7.0, 3.0
DOOR_Y, DOOR_W, DOOR_H = -0.8, 1.15, 2.25      # porta: z_gioco 0.8
WHEELS_Y = [2.2, 1.35]                           # carrelli posteriori (z_gioco -2.2, -1.35)

def newmat(name, col, metal, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    return m

MATS = {
    "paint": newmat("Vernice", (0.86, 0.86, 0.83), 0.0, 0.45),
    "blue": newmat("Blu", (0.05, 0.12, 0.32), 0.0, 0.45),
    "red": newmat("Rosso", (0.45, 0.03, 0.03), 0.0, 0.45),
    "trim": newmat("Plastica", (0.03, 0.03, 0.03), 0.0, 0.7),
    "steel": newmat("Acciaio", (0.45, 0.46, 0.48), 0.9, 0.4),
    "rubber": newmat("Gomma", (0.02, 0.02, 0.02), 0.0, 0.85),
    "decal": newmat("Decal", (0.95, 0.95, 0.92), 0.0, 0.5),
    "mdsc": newmat("Scritta", (0.05, 0.12, 0.32), 0.0, 0.5),
    "lamp": newmat("Fanali", (0.9, 0.55, 0.15), 0.0, 0.3),
}
GLASS = newmat("Vetro", (0.12, 0.18, 0.22), 0.0, 0.05)
GLASS.blend_method = "BLEND" if hasattr(GLASS, "blend_method") else None
GLASS.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.35

parts = []
glass = []

def fin(o, key, bevel=0.01, seg=1, bucket=None):
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0 and min(o.dimensions) < globals().get('BEVEL_MIN', 0.04):
        bevel = 0
    if bevel > 0:
        md = o.modifiers.new("b", "BEVEL")
        md.width = bevel
        md.segments = seg
        md.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier="b")
    bpy.ops.object.shade_smooth()
    o.data.materials.clear()
    o.data.materials.append(GLASS if key == "glass" else MATS[key])
    (glass if key == "glass" else parts).append(o)
    o.select_set(False)
    return o

def box(c, s, key, bevel=0.01, rot=(0, 0, 0), seg=1):
    bpy.ops.mesh.primitive_cube_add(location=c, rotation=rot)
    o = bpy.context.object
    o.scale = (s[0] / 2, s[1] / 2, s[2] / 2)
    return fin(o, key, bevel, seg)

def cyl(c, r, d, key, axis="X", verts=32, bevel=0.01):
    rot = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d, location=c, rotation=rot)
    return fin(bpy.context.object, key, bevel)

def cut(target, cutter):
    bpy.context.view_layer.objects.active = target
    md = target.modifiers.new("c", "BOOLEAN")
    md.operation = "DIFFERENCE"
    md.object = cutter
    md.solver = "EXACT"
    bpy.ops.object.modifier_apply(modifier="c")
    bpy.data.objects.remove(cutter, do_unlink=True)

def raw_box(c, s):
    bpy.ops.mesh.primitive_cube_add(location=c)
    o = bpy.context.object
    o.scale = (s[0] / 2, s[1] / 2, s[2] / 2)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return o

def raw_cyl(c, r, d, axis="X", verts=40):
    rot = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d, location=c, rotation=rot)
    return bpy.context.object

# ---------------------------------------------------------------- decalcomanie "MDSC LAB"
def text(content, size, loc, mat_rows, key="decal"):
    bpy.ops.object.text_add(location=loc)
    t = bpy.context.object
    t.data.body = content
    t.data.size = size
    try:                                  # carattere stencil industriale (Saira Stencil One, OFL), piu' spesso e leggibile
        t.data.font = bpy.data.fonts.load(os.path.join(os.environ.get("DAX_ROOT", os.getcwd()), "assets/fonts/SairaStencilOne-Regular.ttf"))
    except Exception:
        pass
    t.data.align_x = "CENTER"
    t.data.align_y = "CENTER"
    t.data.extrude = 0.0
    t.data.resolution_u = 1
    t.matrix_world = Matrix.Translation(loc) @ Matrix(mat_rows).to_4x4()
    bpy.ops.object.convert(target="MESH")
    o = bpy.context.object
    fin(o, key, 0, 1)
