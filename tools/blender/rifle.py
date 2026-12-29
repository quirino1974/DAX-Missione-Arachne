# Fucile d'assalto generico (nessun marchio). Canna lungo +X, Z su (Blender). Uso: blender -b --python rifle.py -- <uscita.glb>
import bpy, bmesh, math, sys
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/rifle.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, col, metal, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    return m

M = {
    "steel": mat("Acciaio", (0.07, 0.075, 0.085), 0.95, 0.38),
    "worn": mat("AcciaioUsurato", (0.32, 0.32, 0.33), 0.9, 0.45),
    "poly": mat("Polimero", (0.06, 0.06, 0.055), 0.0, 0.75),
    "wood": mat("Legno", (0.30, 0.15, 0.07), 0.0, 0.55),
}
parts = {k: [] for k in M}

def finish(o, key, bevel=0.0025, seg=2):
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0:
        md = o.modifiers.new("b", "BEVEL")
        md.width = bevel
        md.segments = seg
        md.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier="b")
    bpy.ops.object.shade_smooth()
    o.data.materials.clear()
    o.data.materials.append(M[key])
    parts[key].append(o)
    o.select_set(False)
    return o

def box(loc, size, key, rot=(0, 0, 0), bevel=0.0025):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.object
    o.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    return finish(o, key, bevel)

def cyl(loc, r, length, key, axis="X", verts=24, bevel=0.0012):
    rot = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=length, location=loc, rotation=rot)
    return finish(bpy.context.object, key, bevel)

def cut(target, cutters):
    bpy.context.view_layer.objects.active = target
    md = target.modifiers.new("c", "BOOLEAN")
    md.operation = "DIFFERENCE"
    md.object = cutters
    md.solver = "EXACT"
    bpy.ops.object.modifier_apply(modifier="c")
    bpy.data.objects.remove(cutters, do_unlink=True)

def join(objs):
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.object
    o.select_set(False)
    return o

def prism(points, thick, key, y0=0.0, bevel=0.002):
    """Profilo in X-Z estruso lungo Y (calcio, caricatore)."""
    bm = bmesh.new()
    vs = [bm.verts.new((x, y0 - thick / 2, z)) for x, z in points]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.y += thick
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("p")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("p", me)
    bpy.context.collection.objects.link(o)
    return finish(o, key, bevel)

# --- castello (ricevitore) con finestra di espulsione e rotaia superiore
rec = box((0.27, 0, 0.0), (0.25, 0.040, 0.056), "steel")
win = box((0.31, 0.021, 0.010), (0.09, 0.02, 0.024), "steel", bevel=0)
cut(rec, win)
box((0.27, 0, 0.034), (0.30, 0.030, 0.010), "steel")                  # coperchio / rotaia
for i in range(11):                                                       # tacche della rotaia
    box((0.14 + i * 0.024, 0, 0.0405), (0.010, 0.030, 0.004), "worn", bevel=0.0008)
box((0.25, 0, -0.040), (0.10, 0.036, 0.026), "steel")                   # blocco del grilletto
# --- canna con foro
bar = cyl((0.60, 0, 0.008), 0.0115, 0.56, "steel", verts=20)
mz = cyl((0.855, 0, 0.008), 0.0165, 0.07, "steel", verts=20)             # bocchino
hole = cyl((0.86, 0, 0.008), 0.0068, 0.09, "steel", verts=16, bevel=0)
cut(mz, hole)
for i in range(3):
    cyl((0.832 + i * 0.012, 0, 0.008), 0.0185, 0.004, "worn", verts=20, bevel=0.0005)
# --- tromba del gas con tubo
box((0.78, 0, 0.030), (0.035, 0.02, 0.02), "steel")                       # blocco del gas
cyl((0.57, 0, 0.034), 0.0095, 0.44, "worn", verts=16)
cyl((0.37, 0, 0.034), 0.013, 0.02, "steel", verts=16)
# --- guardamano forato (polimero) con fori
hg = box((0.545, 0, 0.001), (0.22, 0.044, 0.048), "poly", bevel=0.004)
cutters = []
for i in range(5):
    for s in (-1, 1):
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.0075, depth=0.12, location=(0.475 + i * 0.030, 0, 0.0), rotation=(math.pi / 2, 0, 0))
        cutters.append(bpy.context.object)
cc = join(cutters)
cut(hg, cc)
# --- mirino e alzo
box((0.80, 0, 0.040), (0.008, 0.008, 0.045), "steel", bevel=0.001)
box((0.80, 0, 0.026), (0.02, 0.024, 0.014), "steel")
box((0.16, -0.015, 0.050), (0.018, 0.004, 0.026), "steel", bevel=0.0008)
box((0.16, 0.015, 0.050), (0.018, 0.004, 0.026), "steel", bevel=0.0008)
box((0.175, 0, 0.040), (0.05, 0.05, 0.008), "steel")
# --- caricatore curvo con nervature
mag = prism([(0.0, 0.0), (0.05, 0.0), (0.07, -0.06), (0.10, -0.12), (0.118, -0.165), (0.07, -0.17), (0.05, -0.12), (0.02, -0.06), (-0.002, -0.01)], 0.030, "poly", bevel=0.003)
mag.location = (0.275, 0, -0.045)
bpy.context.view_layer.objects.active = mag
bpy.ops.object.transform_apply(location=True)
# --- impugnatura con grilletto e ponticello
box((0.19, 0, -0.095), (0.030, 0.032, 0.095), "poly", rot=(0, 0.32, 0), bevel=0.006)
guard = prism([(0.0, 0.0), (0.075, 0.0), (0.075, -0.012), (0.0, -0.012)], 0.0, 'steel') if False else None
pts = []
for a in range(0, 11):
    ang = math.pi * a / 10.0
    pts.append((0.255 + math.cos(ang) * 0.040, -0.055 - math.sin(ang) * 0.042))
for a in range(10, -1, -1):
    ang = math.pi * a / 10.0
    pts.append((0.255 + math.cos(ang) * 0.034, -0.055 - math.sin(ang) * 0.036))
prism(pts, 0.010, "steel", bevel=0.0008)
box((0.258, 0, -0.07), (0.005, 0.006, 0.026), "steel", rot=(0, 0.3, 0), bevel=0.0006)   # grilletto
# --- calcio sagomato (legno) con guancia e calciolo
stock = prism([(0.0, 0.026), (-0.12, 0.016), (-0.22, 0.0), (-0.28, -0.02), (-0.29, -0.085), (-0.25, -0.09), (-0.17, -0.05), (-0.08, -0.034), (0.0, -0.026)], 0.036, "wood", bevel=0.005)
bpy.context.view_layer.objects.active = stock
stock.location = (0.145, 0, 0.0)
bpy.ops.object.transform_apply(location=True)
box((-0.15, 0, -0.045), (0.016, 0.042, 0.100), "poly", rot=(0, 0.12, 0), bevel=0.004)   # calciolo in gomma
# --- leva di armamento, pulsante, viti esagonali
cyl((0.34, 0.032, 0.020), 0.005, 0.05, "worn", axis="Y", verts=12)
box((0.34, 0.058, 0.020), (0.020, 0.012, 0.014), "worn", bevel=0.0012)
for x, z in [(0.20, 0.02), (0.36, -0.02), (0.42, 0.02), (0.30, -0.065), (0.56, 0.02), (0.64, -0.015)]:
    for s in (-1, 1):
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.0045, depth=0.004, location=(x, s * 0.0232 if x < 0.5 else s * 0.0272, z), rotation=(math.pi / 2, 0, 0))
        finish(bpy.context.object, "worn", 0.0004, 1)


# --- nervature del caricatore (sulla fascia anteriore e posteriore, a filo della superficie)
for zc, xc in [(-0.075, 0.045), (-0.105, 0.065), (-0.135, 0.082), (-0.165, 0.098)]:
    box((0.275 + xc, 0, -0.045 + zc), (0.050, 0.034, 0.007), "poly", rot=(0, -0.36, 0), bevel=0.0012)
box((0.275 + 0.03, 0, -0.045 - 0.012), (0.060, 0.036, 0.012), "steel", rot=(0, -0.1, 0), bevel=0.0015)   # labbro d'innesto
# --- rilievi sul guardamano: costole verticali e testata
for i in range(4):
    box((0.585 + i * 0.016, 0, 0.001), (0.007, 0.049, 0.052), "poly", bevel=0.0012)
box((0.652, 0, 0.001), (0.014, 0.048, 0.054), "steel", bevel=0.0015)      # ghiera anteriore
box((0.437, 0, 0.001), (0.014, 0.048, 0.054), "steel", bevel=0.0015)      # ghiera posteriore
for sx in (-1, 1):
    box((0.545, sx * 0.0225, -0.026), (0.20, 0.003, 0.006), "worn", bevel=0.0006)   # guida inferiore
# --- castello: coperchio di espulsione, selettore, pulsante di rilascio, cerniera dell'alzo
box((0.31, 0.0205, 0.010), (0.085, 0.003, 0.004), "worn", bevel=0.0006)
box((0.275, 0.0215, 0.000), (0.050, 0.004, 0.016), "worn", rot=(0, 0.35, 0), bevel=0.0012)  # selettore
cyl((0.255, 0.0, -0.010), 0.005, 0.047, "worn", axis="Y", verts=12)
box((0.30, -0.021, -0.012), (0.018, 0.004, 0.010), "worn", bevel=0.0008)
box((0.145, 0, 0.0), (0.012, 0.042, 0.050), "steel", bevel=0.0015)        # testata posteriore del castello
# --- calcio: guancia e scanalature
box((0.07, 0, 0.0215), (0.12, 0.030, 0.010), "wood", rot=(0, -0.07, 0), bevel=0.0025)


# --- unisce, UV, materiali procedurali, bake in texture PBR, export
import numpy as np
objs = []
for k, lst in parts.items():
    for o in lst:
        try:
            if o.name in bpy.data.objects:
                objs.append(o)
        except ReferenceError:
            pass
obj = join(objs)
obj.name = "Fucile"
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=1.0, island_margin=0.004)
bpy.ops.object.mode_set(mode="OBJECT")
obj.data.calc_loop_triangles()
print("DAXTRIS", len(obj.data.loop_triangles))

SZ = 1024
def N(nt, t, **kw):
    n = nt.nodes.new(t)
    for k, v in kw.items():
        setattr(n, k, v)
    return n

def build_proc(m, kind):
    nt = m.node_tree
    nt.nodes.clear()
    out = N(nt, "ShaderNodeOutputMaterial")
    bs = N(nt, "ShaderNodeBsdfPrincipled")
    nt.links.new(bs.outputs["BSDF"], out.inputs["Surface"])
    tc = N(nt, "ShaderNodeTexCoord")
    nz = N(nt, "ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 90; nz.inputs["Detail"].default_value = 8
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    nz2 = N(nt, "ShaderNodeTexNoise"); nz2.inputs["Scale"].default_value = 9; nz2.inputs["Detail"].default_value = 3
    nt.links.new(tc.outputs["Object"], nz2.inputs["Vector"])
    # graffi: rumore molto allungato, soglia stretta
    mp = N(nt, "ShaderNodeMapping"); mp.inputs["Scale"].default_value = (260, 14, 14)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    sc = N(nt, "ShaderNodeTexNoise"); sc.inputs["Scale"].default_value = 1.0; sc.inputs["Detail"].default_value = 1
    nt.links.new(mp.outputs["Vector"], sc.inputs["Vector"])
    scr = N(nt, "ShaderNodeMapRange"); scr.inputs["From Min"].default_value = 0.64; scr.inputs["From Max"].default_value = 0.67
    nt.links.new(sc.outputs["Fac"], scr.inputs["Value"])
    # usura sui bordi: differenza tra normale smussata e geometrica
    bv = N(nt, "ShaderNodeBevel"); bv.inputs["Radius"].default_value = 0.003; bv.samples = 8
    ge = N(nt, "ShaderNodeNewGeometry")
    dt = N(nt, "ShaderNodeVectorMath", operation="DOT_PRODUCT")
    nt.links.new(bv.outputs["Normal"], dt.inputs[0]); nt.links.new(ge.outputs["Normal"], dt.inputs[1])
    ed = N(nt, "ShaderNodeMapRange"); ed.inputs["From Min"].default_value = 1.0; ed.inputs["From Max"].default_value = 0.93
    nt.links.new(dt.outputs["Value"], ed.inputs["Value"])
    wr = N(nt, "ShaderNodeMath", operation="ADD")
    nt.links.new(ed.outputs["Result"], wr.inputs[0]); nt.links.new(scr.outputs["Result"], wr.inputs[1])
    wc = N(nt, "ShaderNodeMath", operation="ADD", use_clamp=True)
    nt.links.new(wr.outputs["Value"], wc.inputs[0])
    nm = N(nt, "ShaderNodeMath", operation="MULTIPLY"); nm.inputs[1].default_value = 0.12
    nt.links.new(nz2.outputs["Fac"], nm.inputs[0]); nt.links.new(nm.outputs["Value"], wc.inputs[1])
    mix = N(nt, "ShaderNodeMix", data_type="RGBA")
    nt.links.new(wc.outputs["Value"], mix.inputs["Factor"])
    rr = N(nt, "ShaderNodeMath", operation="ADD")
    bump = N(nt, "ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.35; bump.inputs["Distance"].default_value = 0.002
    nt.links.new(bump.outputs["Normal"], bs.inputs["Normal"])
    h = N(nt, "ShaderNodeMath", operation="ADD")
    nt.links.new(nz.outputs["Fac"], h.inputs[0]); nt.links.new(scr.outputs["Result"], h.inputs[1])
    nt.links.new(h.outputs["Value"], bump.inputs["Height"])
    if kind == "wood":
        wv = N(nt, "ShaderNodeTexWave", wave_type="BANDS", bands_direction="X")
        wv.inputs["Scale"].default_value = 55; wv.inputs["Distortion"].default_value = 3.5; wv.inputs["Detail"].default_value = 4
        nt.links.new(tc.outputs["Object"], wv.inputs["Vector"])
        cr = N(nt, "ShaderNodeValToRGB")
        cr.color_ramp.elements[0].color = (0.10, 0.045, 0.02, 1); cr.color_ramp.elements[1].color = (0.36, 0.18, 0.075, 1)
        nt.links.new(wv.outputs["Fac"], cr.inputs["Fac"])
        nt.links.new(cr.outputs["Color"], mix.inputs["A"])
        mix.inputs["B"].default_value = (0.42, 0.26, 0.12, 1)
        bs.inputs["Roughness"].default_value = 0.5
        nt.links.new(nz.outputs["Fac"], rr.inputs[0]); rr.inputs[1].default_value = 0.25
        nt.links.new(rr.outputs["Value"], bs.inputs["Roughness"])
        bs.inputs["Metallic"].default_value = 0.0
    else:
        base = {"steel": (0.025, 0.027, 0.032, 1), "worn": (0.18, 0.18, 0.19, 1), "poly": (0.035, 0.035, 0.033, 1)}[kind]
        wear = {"steel": (0.42, 0.42, 0.44, 1), "worn": (0.55, 0.55, 0.56, 1), "poly": (0.16, 0.16, 0.15, 1)}[kind]
        mix.inputs["A"].default_value = base; mix.inputs["B"].default_value = wear
        rbase = {"steel": 0.32, "worn": 0.4, "poly": 0.78}[kind]
        nt.links.new(nz.outputs["Fac"], rr.inputs[0]); rr.inputs[1].default_value = rbase - 0.15
        nt.links.new(rr.outputs["Value"], bs.inputs["Roughness"])
        bs.inputs["Metallic"].default_value = 0.0 if kind == "poly" else 0.95
    nt.links.new(mix.outputs["Result"], bs.inputs["Base Color"])

# slot vuoti (oggetti di taglio) -> si riassegna tutto ai quattro materiali
for i, m in reversed(list(enumerate(obj.data.materials))):
    if m is None:
        obj.data.materials.pop(index=i)
mats_by_name = {"Acciaio": "steel", "AcciaioUsurato": "worn", "Polimero": "poly", "Legno": "wood"}
metal_val = {"steel": 0.95, "worn": 0.95, "poly": 0.0, "wood": 0.0}
for m in obj.data.materials:
    build_proc(m, mats_by_name[m.name])

sc_ = bpy.context.scene
sc_.render.engine = "CYCLES"
sc_.cycles.device = "CPU"
sc_.cycles.samples = 24
sc_.cycles.use_denoising = False

def bake(kind, name, **kw):
    img = bpy.data.images.new(name, SZ, SZ, alpha=False)
    if kind == "NORMAL":
        img.colorspace_settings.name = "Non-Color"
    for m in obj.data.materials:
        nd = m.node_tree.nodes.new("ShaderNodeTexImage")
        nd.image = img
        m.node_tree.nodes.active = nd
        nd.select = True
    bpy.ops.object.bake(type=kind, margin=6, **kw)
    return img

alb = bake("DIFFUSE", "alb", pass_filter={"COLOR"})
rou = bake("ROUGHNESS", "rou")
nor = bake("NORMAL", "nor", normal_space="TANGENT")
ao = bake("AO", "ao")
# metallo: ogni materiale emette il proprio valore costante
for m in obj.data.materials:
    nt = m.node_tree
    em = nt.nodes.new("ShaderNodeEmission")
    v = metal_val[mats_by_name[m.name]]
    em.inputs["Color"].default_value = (v, v, v, 1)
    outn = [n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"][0]
    nt.links.new(em.outputs["Emission"], outn.inputs["Surface"])
met = bake("EMIT", "met")

def arr(img):
    a = np.empty(SZ * SZ * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(-1, 4)

A, R, Mt, AO = arr(alb), arr(rou), arr(met), arr(ao)
A[:, :3] *= (0.55 + 0.45 * AO[:, :1])
mr = np.ones_like(A)
mr[:, 0] = AO[:, 0]; mr[:, 1] = R[:, 0]; mr[:, 2] = Mt[:, 0]
def mk(name, a, cs):
    im = bpy.data.images.new(name, SZ, SZ, alpha=False)
    im.colorspace_settings.name = cs
    im.pixels.foreach_set(a.reshape(-1))
    im.filepath_raw = "/tmp/rifle_" + name + ".png"
    im.file_format = "PNG"
    im.save()
    return im
i_alb = mk("albedo", A, "sRGB")
i_mr = mk("mr", mr, "Non-Color")
nor.filepath_raw = "/tmp/rifle_normal.png"; nor.file_format = "PNG"; nor.save()

# materiale finale (un solo materiale, tre texture), pronto per glTF
fm = bpy.data.materials.new("FucileMDSC")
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
obj.data.materials.clear()
obj.data.materials.append(fm)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True)
