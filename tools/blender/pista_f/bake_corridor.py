"""Pista F: cottura Cycles di una stanza di prova (corridoio 3x3x12 m), due versioni: off = bunker spento (solo AO + lucina di emergenza fioca), on = acceso (neon).
Uso: nice -n 10 blender -b -P bake_corridor.py -- [off|on]  -> assets/textures/baked/corridor_<modo>.png (lightmap, UV2 'Lightmap').
In Godot la mappa si usa come texture emissiva/albedo-light sui muri (nessuna luce prima del generatore:, usare solo 'off' finche' il generatore non parte)."""
import bpy, sys, os
mode = (sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "off")
OUT = os.path.join(os.environ.get("DAX_ROOT", os.getcwd()), "assets/textures/baked")
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 1.5))
r = bpy.context.active_object; r.scale = (3, 12, 3)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.flip_normals()
bpy.ops.uv.smart_project(island_margin=0.02); bpy.ops.object.mode_set(mode="OBJECT")
m = bpy.data.materials.new("wall"); m.use_nodes = True
b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (0.5, 0.5, 0.5, 1); r.data.materials.append(m)
img = bpy.data.images.new("lm", 1024, 1024)
n = m.node_tree.nodes.new("ShaderNodeTexImage"); n.image = img; m.node_tree.nodes.active = n
def light(y, e, col):
    d = bpy.data.lights.new("l", "POINT"); d.energy = e; d.color = col; d.shadow_soft_size = 0.2
    o = bpy.data.objects.new("l", d); o.location = (0, y, 2.7); bpy.context.collection.objects.link(o)
if mode == "on":
    for y in (-4.5, 0, 4.5): light(y, 400, (0.85, 0.95, 1.0))
else:
    light(5.5, 8, (1.0, 0.1, 0.05))     # solo una spia di emergenza rossa, quasi nulla
w = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[1].default_value = 0.02; bpy.context.scene.world = w
s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = 64; s.cycles.device = "CPU"
s.cycles.bake_type = "COMBINED"; s.render.bake.use_pass_direct = True; s.render.bake.use_pass_indirect = True; s.render.bake.use_pass_color = False
bpy.context.view_layer.objects.active = r; r.select_set(True)
bpy.ops.object.bake(type="COMBINED")
img.filepath_raw = f"{OUT}/corridor_{mode}.png"; img.file_format = "PNG"; img.save()
print("BAKED", mode, img.filepath_raw)
