"""Porta a vetri scorrevole a due ante (riga 426.20), modello proprio: telaio (stipiti con guarnizione, architrave con cassone del motore, guida, lente del sensore con LED,
soglia con binari incassati) e anta (profilo di alluminio, vetro separato "Vetro", pellicola satinata con fascia gialla e nera di sicurezza, maniglione, rotelle di scorrimento).
Piano della porta = YZ, scorrimento lungo Z (larghezza totale 2,4 m, luce 2,3 m, altezza 3,0 m). Esporta assets/models/props/glass_door_frame.glb e glass_door_leaf.glb.
blender --background --python tools/blender/glass_door.py"""
import bpy, bmesh, math, os
from mathutils import Vector

BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))

def mat(name, col, metal, rough, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = 2.0
    return m

M = {
    "alu": mat("AlluminioSatinato", (0.62, 0.64, 0.66), 0.9, 0.38),
    "dark": mat("GommaNera", (0.02, 0.02, 0.022), 0.0, 0.8),
    "steel": mat("AcciaioGuida", (0.3, 0.31, 0.33), 0.9, 0.3),
    "glass": mat("Vetro", (0.7, 0.85, 0.9), 0.0, 0.05),
    "frost": mat("PellicolaSatinata", (0.85, 0.9, 0.92), 0.0, 0.6),
    "yel": mat("Giallo", (0.8, 0.62, 0.05), 0.0, 0.5),
    "blk": mat("NeroSicurezza", (0.03, 0.03, 0.03), 0.0, 0.6),
    "led": mat("LedVerde", (0.1, 0.9, 0.3), 0.0, 0.3, (0.1, 1.0, 0.3)),
    "lens": mat("LenteSensore", (0.02, 0.02, 0.03), 0.0, 0.1),
}
objs = []

def box(c, s, key, bevel=0.003):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(c[0], -c[2], c[1]))      # Godot (x,y,z) -> Blender (x,-z,y)
    o = bpy.context.active_object
    o.scale = (s[0], s[2], s[1])
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        md = o.modifiers.new("b", 'BEVEL'); md.width = bevel; md.segments = 2
        bpy.ops.object.modifier_apply(modifier="b")
    o.data.materials.append(M[key])
    objs.append(o)
    return o

def cyl(c, r, length, key, axis="Z", verts=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=length, location=(c[0], -c[2], c[1]))
    o = bpy.context.active_object
    if axis == "X":
        o.rotation_euler = (0, math.pi / 2, 0)
    elif axis == "Z":      # asse Godot Z = asse Blender Y
        o.rotation_euler = (math.pi / 2, 0, 0)
    bpy.ops.object.transform_apply(rotation=True)
    bpy.ops.object.shade_smooth()
    o.data.materials.append(M[key])
    objs.append(o)
    return o

def export(name, keep):
    bpy.ops.object.select_all(action='DESELECT')
    for o in keep:
        o.select_set(True)
    bpy.context.view_layer.objects.active = keep[0]
    bpy.ops.object.join()
    j = bpy.context.active_object
    j.name = name
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', use_selection=True, export_apply=True)
    bpy.data.objects.remove(j, do_unlink=True)

# ---------------- telaio: larghezza 2,4 (z), altezza totale 3,1
W, H = 2.4, 3.1
for sz in (-1, 1):
    box((0, H / 2, sz * (W / 2 - 0.05)), (0.16, H, 0.10), "alu")                 # stipite
    box((-0.07, H / 2, sz * (W / 2 - 0.1)), (0.02, H - 0.1, 0.03), "dark", 0.001)    # guarnizione lato interno
    box((0.07, H / 2, sz * (W / 2 - 0.1)), (0.02, H - 0.1, 0.03), "dark", 0.001)
    for k in range(5):                                                          # viti a vista sullo stipite
        cyl((0.082, 0.4 + k * 0.6, sz * (W / 2 - 0.05)), 0.008, 0.008, "steel", "X", 8)
box((0, H - 0.17, 0), (0.2, 0.34, W), "alu")                                    # cassone del motore (architrave)
box((0, H - 0.04, 0), (0.22, 0.04, W + 0.04), "steel", 0.002)                    # coperchio superiore
box((0, H - 0.34, 0), (0.12, 0.03, W - 0.2), "steel", 0.001)                     # guida di scorrimento
box((0.105, H - 0.17, 0), (0.012, 0.18, W - 0.3), "dark", 0.002)                 # feritoia di ventilazione
for k in range(9):
    box((0.112, H - 0.17, -0.9 + k * 0.225), (0.006, 0.12, 0.012), "steel", 0.0005)
box((0.1, H - 0.3, 0), (0.06, 0.07, 0.3), "lens", 0.006)                         # sensore radar con lente
box((0.134, H - 0.3, 0), (0.012, 0.045, 0.2), "dark", 0.002)
cyl((0.14, H - 0.3, 0.12), 0.011, 0.012, "led", "X", 10)                        # led di stato
box((0, 0.012, 0), (0.22, 0.024, W), "steel", 0.002)                            # soglia
for off in (-0.045, 0.045):
    box((off, 0.026, 0), (0.025, 0.016, W - 0.2), "dark", 0.001)                 # binari incassati
frame_objs = list(objs)
objs.clear()
export("glass_door_frame", frame_objs)

# ---------------- anta: 1,16 x 2,92 (z, y), spessore 0,04
LW, LH = 1.16, 2.92
box((0, 0.1, 0), (0.05, 0.2, LW), "alu")                                         # traversa bassa
box((0, LH - 0.04, 0), (0.05, 0.08, LW), "alu")                                  # traversa alta
for sz in (-1, 1):
    box((0, LH / 2, sz * (LW / 2 - 0.03)), (0.05, LH, 0.06), "alu")               # montanti
    box((0, LH / 2, sz * (LW / 2 - 0.07)), (0.012, LH - 0.2, 0.012), "dark", 0.0005)   # guarnizione del vetro
for sx in (-0.045, 0.045):
    cyl((sx * 0.0, LH - 0.01, sx * 10.0 + 0.0), 0.0, 0.0, "steel") if False else None
for zz in (-0.42, 0.42):
    cyl((0, LH + 0.015, zz), 0.03, 0.02, "steel", "X", 14)                        # rotelle di scorrimento sulla guida
    box((0, LH + 0.0, zz), (0.015, 0.04, 0.04), "steel", 0.001)                    # staffa
box((0.0, 1.05, 0), (0.014, 0.18, LW - 0.2), "frost", 0.001)                      # fascia satinata a media altezza
box((0.0, 1.5, 0), (0.014, 0.06, LW - 0.2), "yel", 0.0005)                         # fascia di sicurezza gialla e nera
for k in range(7):
    box((0.0075, 1.5, -LW / 2 + 0.2 + k * 0.145), (0.003, 0.058, 0.055), "blk", 0.0)
box((0.0, 0.5 + LH / 2 - 0.4, 0), (0.0, 0.0, 0.0), "dark", 0.0) if False else None
glass = box((0, LH / 2 + 0.1, 0), (0.012, LH - 0.28, LW - 0.14), "glass", 0.0)  # vetro
glass.name = "Vetro"
for sy in (0.9, 1.35):                                                           # maniglione verticale
    pass
box((0.045, 1.05, LW / 2 - 0.16), (0.03, 0.9, 0.03), "steel", 0.003)              # maniglia a barra
for sy in (0.7, 1.4):
    box((0.03, sy, LW / 2 - 0.16), (0.03, 0.02, 0.03), "steel", 0.001)
leaf_objs = list(objs)
objs.clear()
# il vetro resta un oggetto a parte: lo esporto separato (nome "Vetro") unendo il resto
glass_o = [o for o in leaf_objs if o.name == "Vetro"][0]
rest = [o for o in leaf_objs if o is not glass_o]
bpy.ops.object.select_all(action='DESELECT')
for o in rest:
    o.select_set(True)
bpy.context.view_layer.objects.active = rest[0]
bpy.ops.object.join()
r = bpy.context.active_object
r.name = "TelaioAnta"
glass_o.select_set(True)
r.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "glass_door_leaf.glb"), export_format='GLB', use_selection=True, export_apply=True)
print("GLASSDOOR ok")
