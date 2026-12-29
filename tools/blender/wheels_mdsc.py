"""Ruote dei veicoli (nostre): pneumatico con battistrada a tasselli e fianco bombato, cerchio con fori, bulloni e mozzo, usura e fango;
ruota ferroviaria con bordino, disco, mozzo, boccola e assale. Un solo materiale cotto per file. Nel gioco le piazza scripts/level/wheels.gd (MultiMesh).
Coordinate Blender: asse della ruota = X, faccia esterna +X, centro nell'origine, Z su.
Misure nominali: stradale raggio 0,50 e larghezza 0,33; ferroviaria raggio di rotolamento 0,50 (bordino 0,56).
Uscite: assets/models/vehicles/wheel_mdsc_road.glb e assets/models/vehicles/wheel_mdsc_rail.glb.
Uso: VARIANT=road|rail blender -b --python wheels_mdsc.py -- <uscita.glb>"""
import bpy, bmesh, math, os, sys, tempfile
import numpy as np
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1]
VAR = os.environ.get("VARIANT", "road")
SZ = 1024 if VAR == "road" else 512
bpy.ops.wm.read_factory_settings(use_empty=True)
TAU = math.tau

def mat(n):
    m = bpy.data.materials.new(n)
    m.use_nodes = True
    return m

# nome: (colore, colore di usura/sporco, ruvidita', metallo, quantita' di fango, scala delle chiazze)
KIND = {
    "gomma": ((0.016, 0.016, 0.017), (0.15, 0.095, 0.05), 0.85, 0.0, 0.55, 5.0),
    "battistrada": ((0.042, 0.04, 0.038), (0.17, 0.11, 0.06), 0.78, 0.0, 0.42, 6.0),
    "cerchio": ((0.36, 0.37, 0.36), (0.2, 0.09, 0.035), 0.48, 0.55, 0.45, 9.0),
    "bullone": ((0.2, 0.2, 0.21), (0.22, 0.1, 0.04), 0.4, 0.85, 0.5, 22.0),
    "foro": ((0.006, 0.006, 0.006), (0.05, 0.035, 0.02), 0.9, 0.0, 0.3, 8.0),
    "ferro": ((0.085, 0.062, 0.05), (0.22, 0.1, 0.035), 0.7, 0.6, 0.6, 7.0),
    "lucido": ((0.42, 0.42, 0.43), (0.2, 0.1, 0.05), 0.28, 0.95, 0.3, 10.0),
}
MATS = {k: mat(k) for k in KIND}
parts = []

def add(name, verts, faces, key, sharp=35.0):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(sharp):
            e.smooth = False
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    me.materials.append(MATS[key])
    parts.append(o)
    return o

def lathe(prof, key, seg=40, sharp=35.0):
    """solido di rivoluzione attorno a X; prof = [(x, raggio)] (raggio 0 = polo)"""
    vs, rings, fs = [], [], []
    for x, r in prof:
        if r <= 1e-6:
            rings.append([len(vs)])
            vs.append((x, 0.0, 0.0))
        else:
            rings.append(list(range(len(vs), len(vs) + seg)))
            vs += [(x, r * math.cos(k / seg * TAU), r * math.sin(k / seg * TAU)) for k in range(seg)]
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            if len(a) == 1:
                fs.append((a[0], b[k], b[j]))
            elif len(b) == 1:
                fs.append((a[k], b[0], a[j]))
            else:
                fs.append((a[k], b[k], b[j], a[j]))
    return add("lathe", vs, fs, key, sharp)

def disc(x0, x1, r, a, rho, key, seg=6, squash=1.0):
    """prisma (dado, bullone, foro) con asse X, centrato a raggio rho e angolo a"""
    cy, cz = rho * math.cos(a), rho * math.sin(a)
    vs, fs = [], []
    for x, s in ((x0, 1.0), (x1, 0.86)):
        for k in range(seg):
            b = k / seg * TAU
            u, v = r * s * math.cos(b), r * s * math.sin(b) * squash      # u radiale, v tangenziale
            vs.append((x, cy + u * math.cos(a) - v * math.sin(a), cz + u * math.sin(a) + v * math.cos(a)))
    for k in range(seg):
        j = (k + 1) % seg
        fs.append((k, j, seg + j, seg + k))
    fs.append(tuple(range(seg))[::-1])
    fs.append(tuple(range(seg, seg * 2)))
    return add("disc", vs, fs, key)

def block(a0, a1, skew, sections, key):
    """tassello: sections = [(x, r_base, r_cima)]; a0..a1 angoli, skew = sfalsamento angolare per la forma a freccia"""
    vs, fs = [], []
    for i, (x, rb, rt) in enumerate(sections):
        s = skew[i]
        for a, r in ((a0 + s, rb), (a1 + s, rb), (a1 - 0.012 + s, rt), (a0 + 0.012 + s, rt)):
            vs.append((x, r * math.cos(a), r * math.sin(a)))
    for i in range(len(sections) - 1):
        b = i * 4
        for k in range(4):
            j = (k + 1) % 4
            fs.append((b + k, b + j, b + 4 + j, b + 4 + k))
    fs.append((0, 1, 2, 3))
    fs.append(tuple(range(len(vs) - 4, len(vs)))[::-1])
    return add("block", vs, fs, key, 30.0)

def road():
    # ---- carcassa: fianco bombato, nervatura di protezione del cerchio, spalla arrotondata
    half = [(0.112, 0.305), (0.140, 0.316), (0.150, 0.338), (0.143, 0.348), (0.160, 0.372), (0.168, 0.400), (0.164, 0.432), (0.152, 0.456), (0.134, 0.472), (0.110, 0.478)]
    lathe([(-x, r) for x, r in half] + [(x, r) for x, r in half[::-1]], "gomma", 36, 50.0)
    # ---- battistrada: due file di spalla che scendono sul fianco e una centrale a freccia
    N = 20
    p = TAU / N
    for k in range(N):
        a = k * p
        for sx in (1, -1):
            off = 0.0 if sx > 0 else p * 0.5
            block(a + off, a + off + p * 0.64, [0.0, 0.015, 0.03, 0.035],
                  [(sx * 0.052, 0.474, 0.500), (sx * 0.118, 0.474, 0.499), (sx * 0.150, 0.455, 0.483), (sx * 0.167, 0.425, 0.438)], "battistrada")
        block(a + p * 0.2, a + p * 0.78, [0.07, 0.0, 0.07], [(-0.040, 0.474, 0.500), (0.0, 0.474, 0.501), (0.040, 0.474, 0.500)], "battistrada")
    # ---- cerchio: bordo, canale profondo, disco imbutito
    lathe([(0.108, 0.318), (0.146, 0.320), (0.154, 0.308), (0.146, 0.296), (0.122, 0.292), (0.092, 0.282), (0.052, 0.262),
           (0.046, 0.235), (0.058, 0.205), (0.082, 0.180), (0.096, 0.160), (0.100, 0.105), (0.098, 0.0)], "cerchio", 32)
    lathe([(-0.102, 0.318), (-0.135, 0.312), (-0.118, 0.292), (-0.095, 0.270), (-0.095, 0.0)], "cerchio", 28)
    lathe([(-0.096, 0.215), (-0.150, 0.205), (-0.150, 0.090), (-0.170, 0.080), (-0.170, 0.0)], "ferro", 24)   # tamburo del freno
    for k in range(8):                                              # fori di ventilazione ovali
        disc(0.052, 0.0645, 0.030, (k + 0.5) / 8 * TAU, 0.218, "foro", 8, 1.45)
    for k in range(8):                                              # rondelle e dadi esagonali
        a = k / 8 * TAU
        disc(0.096, 0.106, 0.027, a, 0.130, "cerchio", 8)
        disc(0.104, 0.136, 0.019, a, 0.130, "bullone", 6)
        disc(0.134, 0.146, 0.008, a, 0.130, "bullone", 6)
    lathe([(0.098, 0.092), (0.132, 0.086), (0.142, 0.070), (0.144, 0.058), (0.166, 0.052), (0.178, 0.034), (0.182, 0.0)], "ferro", 20)   # mozzo e coppa
    for k in range(6):
        disc(0.140, 0.153, 0.0085, k / 6 * TAU + 0.3, 0.070, "bullone", 6)
    disc(0.10, 0.165, 0.008, -1.15, 0.268, "foro", 6)                # valvola

def rail_wheel():
    lathe([(-0.070, 0.400), (-0.110, 0.430), (-0.112, 0.535), (-0.096, 0.558), (-0.074, 0.556), (-0.056, 0.530), (-0.040, 0.508)], "ferro", 40)   # bordino (lato interno)
    lathe([(-0.040, 0.508), (0.095, 0.496), (0.112, 0.484)], "lucido", 40)                       # piano di rotolamento consumato
    lathe([(0.112, 0.484), (0.114, 0.440), (0.096, 0.425), (0.092, 0.405), (0.050, 0.385), (0.030, 0.300), (0.046, 0.215), (0.090, 0.165), (0.120, 0.150), (0.130, 0.095), (0.130, 0.0)], "ferro", 40)
    lathe([(-0.070, 0.400), (-0.040, 0.385), (-0.020, 0.280), (-0.060, 0.160), (-0.090, 0.140), (-0.090, 0.0)], "ferro", 32)
    for k in range(8):
        disc(0.030, 0.052, 0.050, (k + 0.5) / 8 * TAU, 0.290, "foro", 10, 0.85)
    for k in range(6):
        disc(0.128, 0.152, 0.018, k / 6 * TAU, 0.108, "bullone", 6)
    disc(0.128, 0.170, 0.062, 0.0, 0.0, "bullone", 14)

def box(c, s, key, bev=0.015):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=s, verts=bm.verts)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bev, segments=1, affect="EDGES")
    bmesh.ops.translate(bm, vec=c, verts=bm.verts)
    me = bpy.data.meshes.new("b")
    bm.to_mesh(me)
    bm.free()
    vs = [tuple(v.co) for v in me.vertices]
    fs = [tuple(p.vertices) for p in me.polygons]
    bpy.data.meshes.remove(me)
    return add("box", vs, fs, key)

def axlebox():      # boccola: origine sull'asse, faccia +X verso l'esterno; balestra sopra
    box((0.0, 0, 0), (0.20, 0.34, 0.34), "ferro", 0.04)
    disc(0.09, 0.14, 0.12, 0.0, 0.0, "cerchio", 16)
    for k in range(4):
        disc(0.135, 0.155, 0.018, k / 4 * TAU + 0.78, 0.085, "bullone", 6)
    for k in range(4):
        box((0.0, 0, 0.19 + k * 0.035), (0.09, 0.86 - k * 0.16, 0.03), "bullone" if k % 2 else "ferro", 0.006)
    box((0.0, 0, 0.21), (0.14, 0.09, 0.11), "ferro", 0.012)

def axle():         # assale lungo X da 0 a 1 (nel gioco si scala alla lunghezza voluta)
    lathe([(0.0, 0.0), (0.0, 0.075), (0.08, 0.075), (0.09, 0.062), (0.91, 0.062), (0.92, 0.075), (1.0, 0.075), (1.0, 0.0)], "ferro", 12)

def take(name, dz):
    """unisce le parti correnti in un oggetto; lo sposta di dz solo durante la cottura (niente sovrapposizioni nell'AO)"""
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    o = bpy.context.object
    o.name = name
    o.location.z = dz
    parts.clear()
    return o

if VAR == "road":
    road()
    objs = [take("Ruota", 0.0)]
else:
    rail_wheel(); w = take("Ruota", 0.0)
    axlebox(); b = take("Boccola", 3.0)
    axle(); a = take("Assale", -3.0)
    objs = [w, b, a]

bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.003)
bpy.ops.object.mode_set(mode="OBJECT")
for o in objs:
    o.data.calc_loop_triangles()
    print("DAXTRIS", VAR, o.name, len(o.data.loop_triangles))

def N(nt, t, **kw):
    n = nt.nodes.new(t)
    for k, v in kw.items():
        setattr(n, k, v)
    return n

for key, m in MATS.items():
    base, grime, rough, metal, amount, scale = KIND[key]
    nt = m.node_tree
    nt.nodes.clear()
    outn = N(nt, "ShaderNodeOutputMaterial")
    bs = N(nt, "ShaderNodeBsdfPrincipled")
    nt.links.new(bs.outputs["BSDF"], outn.inputs["Surface"])
    tc = N(nt, "ShaderNodeTexCoord")
    nz = N(nt, "ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = scale
    nz.inputs["Detail"].default_value = 9
    nz.inputs["Roughness"].default_value = 0.65
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    mr = N(nt, "ShaderNodeMapRange")                                   # chiazze di fango / ruggine
    mr.inputs["From Min"].default_value = 0.62 - amount * 0.22
    mr.inputs["From Max"].default_value = 0.72 - amount * 0.16
    nt.links.new(nz.outputs["Fac"], mr.inputs["Value"])
    mx = N(nt, "ShaderNodeMix", data_type="RGBA")
    mx.inputs["A"].default_value = (*base, 1)
    mx.inputs["B"].default_value = (*grime, 1)
    nt.links.new(mr.outputs["Result"], mx.inputs["Factor"])
    fine = N(nt, "ShaderNodeTexNoise")
    fine.inputs["Scale"].default_value = 60
    nt.links.new(tc.outputs["Object"], fine.inputs["Vector"])
    sp = N(nt, "ShaderNodeMapRange")                                   # schizzi e polvere fine
    sp.inputs["From Min"].default_value = 0.6
    sp.inputs["From Max"].default_value = 0.72
    sp.inputs["To Max"].default_value = 0.55
    nt.links.new(fine.outputs["Fac"], sp.inputs["Value"])
    mx2 = N(nt, "ShaderNodeMix", data_type="RGBA")
    mx2.inputs["B"].default_value = (0.2, 0.15, 0.095, 1)
    nt.links.new(mx.outputs["Result"], mx2.inputs["A"])
    nt.links.new(sp.outputs["Result"], mx2.inputs["Factor"])
    bv = N(nt, "ShaderNodeBevel")                                      # spigoli consumati piu' chiari
    bv.inputs["Radius"].default_value = 0.008
    bv.samples = 4
    ge = N(nt, "ShaderNodeNewGeometry")
    dt = N(nt, "ShaderNodeVectorMath", operation="DOT_PRODUCT")
    nt.links.new(bv.outputs["Normal"], dt.inputs[0])
    nt.links.new(ge.outputs["Normal"], dt.inputs[1])
    ed = N(nt, "ShaderNodeMapRange")
    ed.inputs["From Min"].default_value = 0.99
    ed.inputs["From Max"].default_value = 0.88
    nt.links.new(dt.outputs["Value"], ed.inputs["Value"])
    mx3 = N(nt, "ShaderNodeMix", data_type="RGBA")
    mx3.inputs["B"].default_value = (*[min(1.0, c * 2.2 + 0.03) for c in base], 1)
    nt.links.new(mx2.outputs["Result"], mx3.inputs["A"])
    nt.links.new(ed.outputs["Result"], mx3.inputs["Factor"])
    nt.links.new(mx3.outputs["Result"], bs.inputs["Base Color"])
    rr = N(nt, "ShaderNodeMapRange")
    rr.inputs["To Min"].default_value = rough
    rr.inputs["To Max"].default_value = 0.92
    nt.links.new(mr.outputs["Result"], rr.inputs["Value"])
    nt.links.new(rr.outputs["Result"], bs.inputs["Roughness"])
    bump = N(nt, "ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.35
    bump.inputs["Distance"].default_value = 0.008
    nt.links.new(nz.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bs.inputs["Normal"])

sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.use_denoising = False
used = [m for m in MATS.values() if any(m.name in [x.name for x in o.data.materials] for o in objs)]

def bake(kind, samples, name, **kw):
    sc.cycles.samples = samples
    img = bpy.data.images.new(name, SZ, SZ, alpha=False)
    if kind == "NORMAL":
        img.colorspace_settings.name = "Non-Color"
    for m in used:
        nd = m.node_tree.nodes.new("ShaderNodeTexImage")
        nd.image = img
        m.node_tree.nodes.active = nd
    bpy.ops.object.bake(type=kind, margin=6, **kw)
    return img

alb = bake("DIFFUSE", 8, "alb", pass_filter={"COLOR"})
# la componente diffusa di un metallo e' nera: si cuoce il colore con metallo a zero (e' il default dei nodi), il metallo si scrive a parte
rou = bake("ROUGHNESS", 4, "rou")
nor = bake("NORMAL", 8, "nor", normal_space="TANGENT")
ao = bake("AO", 32, "ao")
for m in used:
    nt = m.node_tree
    em = nt.nodes.new("ShaderNodeEmission")
    v = KIND[m.name][3]
    em.inputs["Color"].default_value = (v, v, v, 1)
    nt.links.new(em.outputs["Emission"], [n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"][0].inputs["Surface"])
met = bake("EMIT", 1, "met")

def arr(img):
    a = np.empty(SZ * SZ * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(-1, 4)
A, R, M, O = arr(alb), arr(rou), arr(met), arr(ao)
A[:, :3] *= (0.45 + 0.55 * O[:, :1])
orm = np.ones_like(A)
orm[:, 0], orm[:, 1], orm[:, 2] = O[:, 0], R[:, 0], M[:, 0]
tmp = tempfile.mkdtemp(prefix="dax_ruote_")

def mk(name, a, cs):
    im = bpy.data.images.new(name, SZ, SZ, alpha=False)
    im.colorspace_settings.name = cs
    im.pixels.foreach_set(a.reshape(-1))
    im.filepath_raw = os.path.join(tmp, name + ".png")
    im.file_format = "PNG"
    im.save()
    return im
i_alb = mk("albedo", A, "sRGB")
i_orm = mk("mr", orm, "Non-Color")
nor.filepath_raw = os.path.join(tmp, "normal.png")
nor.file_format = "PNG"
nor.save()

fm = mat("RuotaStradale" if VAR == "road" else "RuotaFerro")
nt = fm.node_tree
bs = nt.nodes["Principled BSDF"]
ta = N(nt, "ShaderNodeTexImage"); ta.image = i_alb
nt.links.new(ta.outputs["Color"], bs.inputs["Base Color"])
tm = N(nt, "ShaderNodeTexImage"); tm.image = i_orm
sep = N(nt, "ShaderNodeSeparateColor")
nt.links.new(tm.outputs["Color"], sep.inputs["Color"])
nt.links.new(sep.outputs["Green"], bs.inputs["Roughness"])
nt.links.new(sep.outputs["Blue"], bs.inputs["Metallic"])
tn = N(nt, "ShaderNodeTexImage"); tn.image = nor
nm = N(nt, "ShaderNodeNormalMap")
nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
for o in objs:
    o.data.materials.clear()
    o.data.materials.append(fm)
    for p in o.data.polygons:
        p.material_index = 0
    o.location.z = 0.0
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True)
