"""Prese d'aria a parete e scala d'acciaio (righe 426.21/22), modelli propri.
wall_vent_closed.glb: telaio con bulloni, lamelle inclinate con spessore, supporto interno, macchie di ruggine/condensa; piano YZ, sporge verso +X, 0,9 (z) x 0,6 (y), centro a y=0.
wall_vent_open.glb: stesso telaio senza griglia: bocca scura con condotto in profondita', viti strappate, una lamella rimasta.
vent_grille_loose.glb: la griglia staccata (si appoggia a terra, normale +Y).
steel_stair.glb: scala in acciaio di 16 gradini (alzata 0,2, pedata 0,28, larghezza 1,4) che sale verso +Z (Godot) dall'origine a terra: fiancate a C, gradini a griglia con bordo antiscivolo, corrimani su due lati con montanti, pianerottolo finale.
blender --background --python tools/blender/vents_stairs.py"""
import bpy, math, os
from mathutils import Vector

BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, col, metal, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    return m

M = {"steel": mat("Lamiera", (0.34, 0.35, 0.36), 0.85, 0.45), "rust": mat("Ruggine", (0.33, 0.17, 0.08), 0.6, 0.8), "dark": mat("Buio", (0.005, 0.005, 0.006), 0.0, 0.9),
     "paint": mat("Vernice", (0.62, 0.55, 0.1), 0.2, 0.5), "bolt": mat("Bullone", (0.18, 0.18, 0.2), 0.9, 0.4), "grey": mat("CementoGrigio", (0.3, 0.3, 0.3), 0.0, 0.9)}
objs = []

def box(c, s, key, rot=(0, 0, 0), bevel=0.003):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(c[0], -c[2], c[1]))      # Godot (x,y,z) -> Blender (x,-z,y)
    o = bpy.context.active_object
    o.scale = (s[0], s[2], s[1])
    bpy.ops.object.transform_apply(scale=True)
    o.rotation_euler = (rot[0], -rot[2], rot[1]) if any(rot) else (0, 0, 0)
    if any(rot):
        bpy.ops.object.transform_apply(rotation=True)
    if bevel > 0:
        md = o.modifiers.new("b", 'BEVEL'); md.width = bevel; md.segments = 2
        bpy.ops.object.modifier_apply(modifier="b")
    o.data.materials.append(M[key])
    objs.append(o)
    return o

def cyl(c, r, length, key, axis="X", verts=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=length, location=(c[0], -c[2], c[1]))
    o = bpy.context.active_object
    if axis == "X":
        o.rotation_euler = (0, math.pi / 2, 0)
    elif axis == "Z":
        o.rotation_euler = (math.pi / 2, 0, 0)
    bpy.ops.object.transform_apply(rotation=True)
    bpy.ops.object.shade_smooth()
    o.data.materials.append(M[key])
    objs.append(o)
    return o

def export(name):
    global objs
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    j = bpy.context.active_object
    j.name = name
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', use_selection=True, export_apply=True)
    bpy.data.objects.remove(j, do_unlink=True)
    objs = []

W, Hh = 0.9, 0.6
def frame(solid=True):
    if solid:
        box((0.02, 0, 0), (0.04, Hh + 0.12, W + 0.12), "steel")                  # cornice di lamiera applicata al muro
    else:
        for sy in (-1, 1):
            box((0.02, sy * (Hh / 2 + 0.04), 0), (0.04, 0.08, W + 0.12), "steel")
        for sz in (-1, 1):
            box((0.02, 0, sz * (W / 2 + 0.04)), (0.04, Hh, 0.08), "steel")
    for sz in (-1, 1):
        box((0.05, 0, sz * (W / 2 + 0.01)), (0.05, Hh + 0.1, 0.05), "steel")      # montanti del telaio
    for sy in (-1, 1):
        box((0.05, sy * (Hh / 2 + 0.01), 0), (0.05, 0.05, W + 0.07), "steel")
    for sy in (-1, 1):
        for sz in (-1, 1):
            cyl((0.082, sy * (Hh / 2 + 0.06), sz * (W / 2 + 0.05)), 0.014, 0.014, "bolt", "X", 8)   # bulloni agli angoli
    box((0.045, -(Hh / 2 + 0.065), 0.0), (0.012, 0.012, W * 0.6), "rust", bevel=0.0)             # colatura di ruggine sul bordo basso
    for k in range(4):
        box((0.043, -(Hh / 2) - 0.12 - k * 0.04, -0.2 + k * 0.12), (0.006, 0.12 + 0.05 * (k % 2), 0.025), "rust", bevel=0.0)

# ---- griglia chiusa
frame()
box((0.02, 0, 0), (0.03, Hh, W), "dark")                                         # fondo scuro del condotto visto tra le lamelle
n = 9
for k in range(n):
    y = -Hh / 2 + 0.04 + k * (Hh - 0.08) / (n - 1)
    box((0.055, y, 0), (0.016, 0.052, W - 0.02), "steel", rot=(0.0, 0.0, -0.62))   # lamella inclinata verso il basso
box((0.04, 0, 0), (0.02, Hh, 0.03), "steel")                                      # montante centrale di sostegno
box((0.04, 0, -W / 4), (0.02, Hh, 0.015), "steel", bevel=0.001)
box((0.04, 0, W / 4), (0.02, Hh, 0.015), "steel", bevel=0.001)
export("wall_vent_closed")

# ---- griglia asportata: bocca scura e profonda
frame(False)
for sy in (-1, 1):
    box((-0.04, sy * (Hh / 2 - 0.02), 0), (0.2, 0.04, W - 0.04), "steel")         # bordi del condotto che entrano nel muro
for sz in (-1, 1):
    box((-0.04, 0, sz * (W / 2 - 0.02)), (0.2, Hh - 0.04, 0.04), "steel")
box((-0.14, 0, 0), (0.02, Hh - 0.08, W - 0.08), "dark", bevel=0.0)                # buio in fondo
box((0.052, 0.18, -0.25), (0.008, 0.045, W * 0.35), "steel", rot=(0.0, 0.0, -0.62))   # una lamella rimasta, storta
cyl((0.078, Hh / 2 + 0.06, -W / 2 - 0.05), 0.014, 0.012, "bolt", "X", 8)
box((0.062, -Hh / 2 - 0.03, 0.34), (0.03, 0.02, 0.035), "bolt", rot=(0.4, 0.2, 0.9))      # vite strappata
export("wall_vent_open")

# ---- griglia staccata a terra (normale +Y): pannello con lamelle, un angolo piegato
box((0, 0.012, 0), (W, 0.02, Hh), "steel")
for k in range(n):
    z = -Hh / 2 + 0.04 + k * (Hh - 0.08) / (n - 1)
    box((0, 0.035, z), (W - 0.02, 0.052 * 0.4, 0.016), "steel", rot=(0.0, 0.0, 0.0))
for sx in (-1, 1):
    box((sx * (W / 2 - 0.01), 0.03, 0), (0.04, 0.04, Hh), "steel")
box((0, 0.03, 0), (0.03, 0.04, Hh), "steel")
cyl((W / 2 - 0.03, 0.03, Hh / 2 - 0.03), 0.014, 0.012, "bolt", "Z", 8)
export("vent_grille_loose")

# ---- scala in acciaio
SW, RISE, RUN, NST = 1.4, 0.2, 0.28, 16
L = NST * RUN
H = NST * RISE
ang = math.atan2(RISE, RUN)
for k in range(NST):
    y = (k + 1) * RISE
    z = k * RUN + RUN / 2
    box((0, y - 0.02, z), (SW - 0.12, 0.04, RUN - 0.01), "steel", bevel=0.002)                # gradino
    for b in range(9):                                                                        # barre a griglia
        box((-SW / 2 + 0.1 + b * (SW - 0.2) / 8, y + 0.003, z), (0.012, 0.008, RUN - 0.025), "bolt", bevel=0.0)
    box((0, y + 0.012, z + RUN / 2 - 0.02), (SW - 0.12, 0.02, 0.03), "paint", bevel=0.001)    # bordo antiscivolo giallo
    box((0, y - RISE / 2, z - RUN / 2 + 0.004), (SW - 0.14, RISE - 0.04, 0.008), "steel", bevel=0.001)   # alzata sottile
# fiancate come profilato a gradini
for sx in (-1, 1):
    for k in range(NST):
        y = (k + 1) * RISE
        z = k * RUN + RUN / 2
        box((sx * (SW / 2 - 0.02), y - 0.1, z), (0.04, 0.24, RUN + 0.02), "steel", bevel=0.002)
    for k in range(0, NST + 1, 3):                                                             # montanti dei corrimani
        y = k * RISE
        z = min(k, NST) * RUN
        box((sx * (SW / 2 - 0.02), y + 0.55, z), (0.035, 1.1, 0.035), "steel", bevel=0.002)
    # corrimano inclinato (barra tonda) che segue la scala
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.022, depth=math.hypot(L, H), location=(sx * (SW / 2 - 0.02), -(L / 2), H / 2 + 0.97))
    r = bpy.context.active_object
    r.rotation_euler = (math.pi / 2 - ang, 0, 0)
    bpy.ops.object.transform_apply(rotation=True)
    r.data.materials.append(M["paint"])
    objs.append(r)
    box((sx * (SW / 2 - 0.02), H + 0.97 - 0.0, L + 0.3), (0.04, 0.04, 0.6), "paint")        # prolungamento sul pianerottolo
box((0, H - 0.04, L + 0.3), (SW, 0.04, 0.6), "steel")                                          # pianerottolo
export("steel_stair")
# ---- ringhiera in acciaio, sezione di 2 m lungo X (origine al centro, a terra): montanti, corrimano tondo, corrente intermedio, fascia fermapiede
for sx in (-1, 1):
    box((sx * 0.98, 0.55, 0), (0.05, 1.1, 0.05), "steel", bevel=0.003)
    box((sx * 0.98, 0.04, 0), (0.12, 0.012, 0.12), "steel", bevel=0.001)          # piastra di base
    for q in (-1, 1):
        cyl((sx * 0.98, 0.012, q * 0.045), 0.008, 0.012, "bolt", "Z", 6) if False else None
cyl((0, 1.1, 0), 0.022, 2.0, "paint", "X", 10)
cyl((0, 0.58, 0), 0.016, 2.0, "paint", "X", 8)
box((0, 0.07, 0), (2.0, 0.14, 0.012), "steel", bevel=0.001)
for k in (-0.5, 0.0, 0.5):
    box((k * 1.9, 0.55, 0), (0.025, 1.0, 0.025), "steel", bevel=0.002)
export("steel_railing")
print("VENTS ok")
