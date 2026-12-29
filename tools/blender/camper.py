# Camper laboratorio MDSC LAB (solo guscio esterno: collisioni e interno restano quelli del gioco).
# Coordinate Blender: X = larghezza (porta su +X), Y = lunghezza (fronte verso -Y), Z = su. Origine al centro del pavimento.
# Gioco: z_gioco = -Y. Uso: blender -b --python camper.py -- <uscita.glb>
import bpy, bmesh, math, sys
import numpy as np
from mathutils import Vector, Matrix

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/camper.glb"
SZ = 2048
bpy.ops.wm.read_factory_settings(use_empty=True)

W, L, H = 2.7, 7.0, 3.0
DOOR_Y, DOOR_W, DOOR_H = -0.8, 1.15, 2.25      # porta: z_gioco 0.8
WHEELS_Y = [2.36, 1.22]                           # carrelli posteriori (z_gioco -2.2, -1.35)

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
    if bevel > 0 and min(o.dimensions) < 0.04:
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

# ---------------------------------------------------------------- scocca: guscio cavo con angoli arrotondati e varco porta
hull = raw_box((0, 0, H / 2), (W + 0.04, L + 0.04, H))
fin(hull, "paint", 0.09, 3)
cav = raw_box((0, 0, (H - 0.12 - 0.01) / 2 - 0.005 + 0.0), (W - 0.2, L - 0.24, H - 0.12 + 0.01))
cut(hull, cav)
door = raw_box((W / 2, DOOR_Y, DOOR_H / 2 - 0.01), (0.6, DOOR_W, DOOR_H + 0.02))
cut(hull, door)
# nicchie dei finestrini (tre per lato, lato porta con un buco per il varco)
win_y = [2.4, 0.9, -2.2]
for sx in (1, -1):
    for wy in win_y:
        pocket = raw_box((sx * (W / 2 + 0.02 - 0.03), wy, 1.85), (0.1, 0.95, 0.62))
        cut(hull, pocket)
# prese d'aria e griglia sul lato opposto alla porta
# ---------------------------------------------------------------- telaio e vetri
for sx in (1, -1):
    for wy in win_y:
        x = sx * (W / 2 - 0.01)
        for dz in (-0.33, 0.33):
            box((x + sx * 0.012, wy, 1.85 + dz), (0.05, 1.05, 0.06), "trim", 0.01)
        for dy in (-0.5, 0.5):
            box((x + sx * 0.012, wy + dy, 1.85), (0.05, 0.06, 0.66), "trim", 0.01)
        gl = raw_box((x - sx * 0.02, wy, 1.85), (0.012, 0.92, 0.6))
        fin(gl, "glass", 0, 1)
box((W / 2 + 0.01, DOOR_Y, DOOR_H + 0.03), (0.06, DOOR_W + 0.16, 0.07), "trim", 0.01)
for dy in (-1, 1):
    box((W / 2 + 0.01, DOOR_Y + dy * (DOOR_W / 2 + 0.035), DOOR_H / 2), (0.06, 0.07, DOOR_H), "trim", 0.01)
box((W / 2 + 0.28, DOOR_Y, 0.075), (0.5, DOOR_W + 0.1, 0.05), "steel", 0.01)       # scalino con grata antiscivolo
for k in range(7):
    box((W / 2 + 0.07 + k * 0.065, DOOR_Y, 0.108), (0.03, DOOR_W, 0.02), "paint", 0.004)
for dy in (-1, 1):
    box((W / 2 + 0.28, DOOR_Y + dy * (DOOR_W / 2 + 0.06), 0.09), (0.5, 0.025, 0.07), "paint", 0.006)

cyl((W / 2 + 0.03, DOOR_Y + DOOR_W / 2 + 0.17, 1.15), 0.03, 0.05, "steel", "X", 16, 0.004)  # maniglia accanto alla porta
box((W / 2 + 0.03, DOOR_Y + DOOR_W / 2 + 0.17, 1.15), (0.04, 0.16, 0.03), "steel", 0.006)
# ---------------------------------------------------------------- strisce (solo sulle pareti piene: salta il varco porta)
for sx in (1, -1):
    for z0, h, key in ((1.0, 0.22, "blue"), (0.78, 0.07, "red")):
        segs = [(-L / 2 + 0.04, L / 2 - 0.04)]
        if sx == 1:
            lo, hi = DOOR_Y - DOOR_W / 2 - 0.1, DOOR_Y + DOOR_W / 2 + 0.1
            segs = [(-L / 2 + 0.04, lo), (hi, L / 2 - 0.04)]
        for a, b in segs:
            box((sx * (W / 2 + 0.022), (a + b) / 2, z0 + h / 2), (0.004, b - a, h), key, 0)
# ---------------------------------------------------------------- nervature orizzontali, pannelli, griglie
for sx in (1, -1):
    for zr in (0.62, 1.38, 2.38, 2.7):
        if sx == 1 and zr < DOOR_H:        # lato porta: le nervature si interrompono, il varco resta libero
            lo, hi = DOOR_Y - DOOR_W / 2 - 0.12, DOOR_Y + DOOR_W / 2 + 0.12
            for a, b in ((-L / 2 + 0.25, lo), (hi, L / 2 - 0.25)):
                box((sx * (W / 2 + 0.008), (a + b) / 2, zr), (0.015, b - a, 0.025), "paint", 0.004, seg=1)
        else:
            box((sx * (W / 2 + 0.008), 0, zr), (0.015, L - 0.5, 0.025), "paint", 0.004, seg=1)
for wy in (-3.0, -1.9, 3.1):
    box((-W / 2 - 0.02, wy, 0.95), (0.04, 0.5, 0.35), "trim", 0.008)             # griglia
    for k in range(5):
        box((-W / 2 - 0.045, wy, 0.8 + k * 0.07), (0.015, 0.44, 0.02), "steel", 0.003, seg=1)
# sportelli esterni (vano bombole) e serrature sul lato porta
box((W / 2 + 0.012, -2.5, 0.9), (0.03, 0.8, 0.5), "paint", 0.012)
box((W / 2 + 0.03, -2.5, 0.9), (0.03, 0.1, 0.06), "steel", 0.005)
# ---------------------------------------------------------------- passaruota (le ruote sono modelli a parte: wheels_mdsc.py + scripts/level/wheels.gd)
for sx in (1, -1):
    for wy in WHEELS_Y:
        x = sx * (W / 2)
        for o in [p for p in parts if sx * p.location.x >= -9]:      # taglia tutto quello che attraversa il vano: scocca, strisce, nervature
            bb = [o.matrix_world @ Vector(v) for v in o.bound_box]
            if max(sx * v.x for v in bb) < W / 2 - 0.2 or max(v.y for v in bb) < wy - 0.5 or min(v.y for v in bb) > wy + 0.5 or min(v.z for v in bb) > 0.94:
                continue
            cut(o, raw_cyl((x, wy, 0.44), 0.5, 0.5, "X", 32))
        liner = raw_cyl((sx * (W / 2 - 0.135), wy, 0.44), 0.52, 0.27, "X", 32)      # vasca passaruota chiusa
        fin(liner, "trim", 0, 1)
        cut(liner, raw_cyl((sx * (W / 2 - 0.105), wy, 0.44), 0.495, 0.27, "X", 32))
        cut(liner, raw_box((x, wy, -0.15), (0.8, 1.4, 0.4)))
        ring = raw_cyl((x + sx * 0.02, wy, 0.44), 0.56, 0.05, "X", 32)
        fin(ring, "trim", 0, 1)
        inner = raw_cyl((x + sx * 0.02, wy, 0.44), 0.5, 0.3, "X", 32)
        cut(ring, inner)
        low = raw_box((x, wy, -0.15), (0.5, 1.4, 0.4))
        cut(ring, low)
    box((sx * (W / 2 - 0.08), min(WHEELS_Y) - 0.53, 0.33), (0.3, 0.03, 0.42), "rubber", 0)      # paraspruzzi dietro l'ultima ruota
    box((sx * (W / 2 - 0.05), (WHEELS_Y[0] + WHEELS_Y[1]) / 2, 0.14), (0.04, 1.7, 0.2), "trim", 0.02)   # paraspruzzi
box((W / 2 + 0.07, DOOR_Y, DOOR_H + 0.1), (0.14, 0.5, 0.06), "trim", 0.01)
box((W / 2 + 0.14, DOOR_Y, DOOR_H + 0.1), (0.03, 0.42, 0.035), "lamp", 0.004)
# ---------------------------------------------------------------- tetto: condizionatori, rack, antenne, pannello solare, faro rotante
for wy in (-2.0, 0.0, 2.0):
    box((0, wy, H + 0.17), (1.35, 0.95, 0.26), "steel", 0.05, seg=3)
    cyl((0, wy, H + 0.31), 0.34, 0.03, "trim", "Z", 28, 0.006)
    for k in range(6):
        a = k / 6.0 * math.tau
        box((math.cos(a) * 0.2, wy + math.sin(a) * 0.2, H + 0.32), (0.34, 0.025, 0.012), "steel", 0.002, rot=(0, 0, a), seg=1)
box((0.0, -3.0, H + 0.05), (2.1, 0.92, 0.04), "trim", 0.01)
box((0.0, -3.0, H + 0.09), (2.0, 0.85, 0.035), "blue", 0.008)                          # pannello solare
for k in range(4):
    box((-0.75 + k * 0.5, -3.0, H + 0.115), (0.015, 0.84, 0.006), "steel", 0.002, seg=1)
for sx in (1, -1):
    box((sx * 1.2, 0.2, H + 0.06), (0.04, 6.0, 0.08), "steel", 0.008)                  # rotaie del portapacchi
for yy in (-2.8, -1.0, 0.8, 2.6):
    box((0, yy, H + 0.06), (2.4, 0.04, 0.05), "steel", 0.006)
cyl((0.9, 3.0, H + 0.7), 0.01, 1.4, "steel", "Z", 8, 0.002)                           # antenna a stilo
cyl((0.9, 3.0, H + 0.08), 0.045, 0.1, "trim", "Z", 16, 0.008)
cyl((-0.9, 2.6, H + 0.55), 0.008, 1.0, "steel", "Z", 8, 0.002)
box((-0.9, 2.6, H + 0.08), (0.1, 0.1, 0.08), "trim", 0.01)
cyl((-0.2, 3.0, H + 0.15), 0.12, 0.2, "red", "Z", 20, 0.015)                           # faro di emergenza
cyl((0.0, 3.0, H + 0.04), 0.16, 0.06, "trim", "Z", 20, 0.01)
# ---------------------------------------------------------------- testate: luci, scala posteriore, paraurti, attacco al furgone
for sx in (1, -1):
    box((sx * 1.05, -L / 2 - 0.02, 0.62), (0.34, 0.04, 0.12), "red", 0.01)                # fanali posteriori
    box((sx * 1.05, -L / 2 - 0.02, 0.86), (0.34, 0.04, 0.08), "lamp", 0.01)
    box((sx * 1.2, -L / 2 - 0.07, 0.3), (0.22, 0.14, 0.09), "steel", 0.01)
box((0, -L / 2 - 0.06, 0.28), (2.6, 0.1, 0.16), "steel", 0.02)                         # paraurti
for k in range(7):
    box((-0.7 + k * 0.23, -L / 2 - 0.055, 1.0 + k * 0.0 + 0.55), (0.06, 0.04, 0.9), "steel", 0.006)   # scala posteriore (montanti)
for k in range(5):
    box((0.0, -L / 2 - 0.07, 0.7 + k * 0.3), (1.0, 0.04, 0.035), "steel", 0.006, seg=1)
box((0, L / 2 + 0.03, 0.45), (0.5, 0.35, 0.18), "steel", 0.02)                          # timone / giunto
box((0, L / 2 + 0.01, 2.6), (2.1, 0.03, 0.18), "trim", 0.01)                            # feritoia anteriore
# ---------------------------------------------------------------- decalcomanie "MDSC LAB"
def text(content, size, loc, mat_rows, key="decal"):
    bpy.ops.object.text_add(location=loc)
    t = bpy.context.object
    t.data.body = content
    t.data.size = size
    try:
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
    return o
for sx, rows in ((1, ((0, 0, 1), (1, 0, 0), (0, 1, 0))), (-1, ((0, 0, -1), (-1, 0, 0), (0, 1, 0)))):
    cy_ = 0.2 if sx == 1 else 0.0
    box((sx * (W / 2 + 0.02), cy_, 2.6), (0.012, 3.2, 0.52), "blue", 0)
    text("MDSC LAB", 0.46, Vector((sx * (W / 2 + 0.036), cy_, 2.64)), rows, key="decal")
    if sx == -1:
        text("FIELD UNIT 2", 0.19, Vector((sx * (W / 2 + 0.0245), -0.1, 0.5)), rows, "mdsc")      # Blu (era bianco su bianco)
box((0, -L / 2 - 0.02, 2.4), (1.9, 0.012, 0.36), "blue", 0)
text("MDSC LAB", 0.3, Vector((0, -L / 2 - 0.036, 2.4)), ((1, 0, 0), (0, 0, -1), (0, 1, 0)), key="decal")

# ---------------------------------------------------------------- unione, UV, materiali procedurali, bake
import os
if os.environ.get("STATS"):
    from collections import Counter
    c = Counter()
    for o in parts:
        o.data.calc_loop_triangles()
        c[o.data.materials[0].name if o.data.materials else "?"] += len(o.data.loop_triangles)
    big = sorted(((len(o.data.loop_triangles), o.name) for o in parts), reverse=True)[:14]
    print("DAXSTATS", dict(c), big, sum(c.values()))
    sys.exit(0)
body = parts[0]
for o in parts[1:]:
    o.select_set(True)
bpy.context.view_layer.objects.active = body
body.select_set(True)
bpy.ops.object.join()
body = bpy.context.object
body.name = "CamperMDSC"
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.002)
bpy.ops.object.mode_set(mode="OBJECT")
body.data.calc_loop_triangles()
print("DAXTRIS body", len(body.data.loop_triangles))

for i, m in reversed(list(enumerate(body.data.materials))):
    if m is None:
        body.data.materials.pop(index=i)

def N(nt, t, **kw):
    n = nt.nodes.new(t)
    for k, v in kw.items():
        setattr(n, k, v)
    return n

KIND = {"Vernice": ((0.78, 0.78, 0.74), (0.5, 0.49, 0.46), 0.5, 0.0),
        "Blu": ((0.03, 0.08, 0.26), (0.1, 0.14, 0.24), 0.4, 0.0),
        "Rosso": ((0.5, 0.03, 0.03), (0.3, 0.1, 0.1), 0.4, 0.0),
        "Plastica": ((0.025, 0.025, 0.025), (0.12, 0.12, 0.12), 0.7, 0.0),
        "Acciaio": ((0.4, 0.41, 0.43), (0.7, 0.7, 0.72), 0.4, 0.9),
        "Gomma": ((0.018, 0.018, 0.018), (0.09, 0.09, 0.09), 0.88, 0.0),
        "Decal": ((0.95, 0.95, 0.92), (0.8, 0.8, 0.78), 0.5, 0.0),
        "Scritta": ((0.05, 0.12, 0.32), (0.2, 0.24, 0.32), 0.55, 0.0),
        "Fanali": ((0.9, 0.5, 0.12), (0.9, 0.5, 0.12), 0.3, 0.0)}

def proc(m):
    base, wearc, rbase, metal = KIND[m.name]
    nt = m.node_tree
    nt.nodes.clear()
    out_ = N(nt, "ShaderNodeOutputMaterial")
    bs = N(nt, "ShaderNodeBsdfPrincipled")
    nt.links.new(bs.outputs["BSDF"], out_.inputs["Surface"])
    tc = N(nt, "ShaderNodeTexCoord")
    nz = N(nt, "ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 18; nz.inputs["Detail"].default_value = 8
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    # striature verticali di sporco: rumore allungato in Z
    mp = N(nt, "ShaderNodeMapping"); mp.inputs["Scale"].default_value = (14, 14, 1.6)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    st = N(nt, "ShaderNodeTexNoise"); st.inputs["Scale"].default_value = 1.0; st.inputs["Detail"].default_value = 4
    nt.links.new(mp.outputs["Vector"], st.inputs["Vector"])
    sep = N(nt, "ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs["Vector"])
    low = N(nt, "ShaderNodeMapRange"); low.inputs["From Min"].default_value = 1.3; low.inputs["From Max"].default_value = 0.0
    nt.links.new(sep.outputs["Z"], low.inputs["Value"])            # sporco: piu' forte in basso
    dm = N(nt, "ShaderNodeMath", operation="MULTIPLY")
    nt.links.new(low.outputs["Result"], dm.inputs[0]); nt.links.new(st.outputs["Fac"], dm.inputs[1])
    dc = N(nt, "ShaderNodeMath", operation="MULTIPLY", use_clamp=True); dc.inputs[1].default_value = 0.4
    nt.links.new(dm.outputs["Value"], dc.inputs[0])
    bv = N(nt, "ShaderNodeBevel"); bv.inputs["Radius"].default_value = 0.012; bv.samples = 4
    ge = N(nt, "ShaderNodeNewGeometry")
    dt = N(nt, "ShaderNodeVectorMath", operation="DOT_PRODUCT")
    nt.links.new(bv.outputs["Normal"], dt.inputs[0]); nt.links.new(ge.outputs["Normal"], dt.inputs[1])
    ed = N(nt, "ShaderNodeMapRange"); ed.inputs["From Min"].default_value = 1.0; ed.inputs["From Max"].default_value = 0.9
    nt.links.new(dt.outputs["Value"], ed.inputs["Value"])
    wr = N(nt, "ShaderNodeMix", data_type="RGBA")
    wr.inputs["A"].default_value = (*base, 1); wr.inputs["B"].default_value = (*wearc, 1)
    nt.links.new(ed.outputs["Result"], wr.inputs["Factor"])
    dirt = N(nt, "ShaderNodeMix", data_type="RGBA")
    dirt.inputs["B"].default_value = (0.36, 0.31, 0.25, 1)
    nt.links.new(wr.outputs["Result"], dirt.inputs["A"])
    nt.links.new(dc.outputs["Value"], dirt.inputs["Factor"])
    if m.name in ("Decal", "Blu", "Giallo", "Scritta"):
        # vernice scrostata: rumore ad alta frequenza che lascia vedere il colore del metallo/vernice sotto
        cn = N(nt, "ShaderNodeTexNoise"); cn.inputs["Scale"].default_value = 110; cn.inputs["Detail"].default_value = 8
        nt.links.new(tc.outputs["Object"], cn.inputs["Vector"])
        cr = N(nt, "ShaderNodeMapRange"); cr.inputs["From Min"].default_value = 0.66; cr.inputs["From Max"].default_value = 0.72
        nt.links.new(cn.outputs["Fac"], cr.inputs["Value"])
        chip = N(nt, "ShaderNodeMix", data_type="RGBA")
        chip.inputs["B"].default_value = (*KIND["Vernice"][1], 1)
        nt.links.new(dirt.outputs["Result"], chip.inputs["A"])
        nt.links.new(cr.outputs["Result"], chip.inputs["Factor"])
        nt.links.new(chip.outputs["Result"], bs.inputs["Base Color"])
    else:
        nt.links.new(dirt.outputs["Result"], bs.inputs["Base Color"])
    rr = N(nt, "ShaderNodeMath", operation="ADD")
    nt.links.new(nz.outputs["Fac"], rr.inputs[0]); rr.inputs[1].default_value = rbase - 0.1
    r2 = N(nt, "ShaderNodeMath", operation="ADD", use_clamp=True)
    nt.links.new(rr.outputs["Value"], r2.inputs[0]); nt.links.new(dc.outputs["Value"], r2.inputs[1])
    nt.links.new(r2.outputs["Value"], bs.inputs["Roughness"])
    bs.inputs["Metallic"].default_value = metal
    bump = N(nt, "ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.25; bump.inputs["Distance"].default_value = 0.004
    nt.links.new(nz.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bs.inputs["Normal"])

for m in body.data.materials:
    proc(m)
metal_val = {m.name: KIND[m.name][3] for m in body.data.materials}

sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 10
sc.cycles.use_denoising = False
bpy.context.view_layer.objects.active = body
body.select_set(True)

def bake(kind, name, **kw):
    img = bpy.data.images.new(name, SZ, SZ, alpha=False)
    if kind == "NORMAL":
        img.colorspace_settings.name = "Non-Color"
    for m in body.data.materials:
        nd = m.node_tree.nodes.new("ShaderNodeTexImage")
        nd.image = img
        m.node_tree.nodes.active = nd
        nd.select = True
    bpy.ops.object.bake(type=kind, margin=8, **kw)
    return img

alb = bake("DIFFUSE", "alb", pass_filter={"COLOR"})
rou = bake("ROUGHNESS", "rou")
nor = bake("NORMAL", "nor", normal_space="TANGENT")
sc.cycles.samples = 24
ao = bake("AO", "ao")
for m in body.data.materials:
    nt = m.node_tree
    em = nt.nodes.new("ShaderNodeEmission")
    v = metal_val[m.name]
    em.inputs["Color"].default_value = (v, v, v, 1)
    outn = [n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"][0]
    nt.links.new(em.outputs["Emission"], outn.inputs["Surface"])
sc.cycles.samples = 1
met = bake("EMIT", "met")

def arr(img):
    a = np.empty(SZ * SZ * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(-1, 4)
A, R, Mt, AO = arr(alb), arr(rou), arr(met), arr(ao)
A[:, :3] *= (0.6 + 0.4 * AO[:, :1])
mr = np.ones_like(A)
mr[:, 0] = AO[:, 0]; mr[:, 1] = R[:, 0]; mr[:, 2] = Mt[:, 0]
def mk(name, a, cs):
    im = bpy.data.images.new(name, SZ, SZ, alpha=False)
    im.colorspace_settings.name = cs
    im.pixels.foreach_set(a.reshape(-1))
    im.filepath_raw = "/tmp/camper_" + name + ".png"
    im.file_format = "PNG"
    im.save()
    return im
i_alb = mk("albedo", A, "sRGB")
i_mr = mk("mr", mr, "Non-Color")
nor.filepath_raw = "/tmp/camper_normal.png"; nor.file_format = "PNG"; nor.save()

fm = bpy.data.materials.new("CamperMDSC")
fm.use_nodes = True
nt = fm.node_tree
bs = nt.nodes["Principled BSDF"]
ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = i_alb
nt.links.new(ta.outputs["Color"], bs.inputs["Base Color"])
tm = nt.nodes.new("ShaderNodeTexImage"); tm.image = i_mr
sp = nt.nodes.new("ShaderNodeSeparateColor")
nt.links.new(tm.outputs["Color"], sp.inputs["Color"])
nt.links.new(sp.outputs["Green"], bs.inputs["Roughness"])
nt.links.new(sp.outputs["Blue"], bs.inputs["Metallic"])
tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = nor
nmn = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(tn.outputs["Color"], nmn.inputs["Color"])
nt.links.new(nmn.outputs["Normal"], bs.inputs["Normal"])
body.data.materials.clear()
body.data.materials.append(fm)

# vetri: oggetto separato, materiale trasparente
if glass:
    bpy.ops.object.select_all(action="DESELECT")
    g0 = glass[0]
    for o in glass[1:]:
        o.select_set(True)
    bpy.context.view_layer.objects.active = g0
    g0.select_set(True)
    bpy.ops.object.join()
    g0 = bpy.context.object
    g0.name = "CamperVetri"
    g0.select_set(False)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True)
