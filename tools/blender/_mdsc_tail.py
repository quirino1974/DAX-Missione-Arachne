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
body.name = globals().get("OBJNAME", "CamperMDSC")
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

KIND.update(globals().get("EXTRA_KIND", {}))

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
    if m.name in ("Decal", "Blu", "Giallo", "Scritta", "Rosso", "Verde"):
        cn = N(nt, "ShaderNodeTexNoise"); cn.inputs["Scale"].default_value = 110; cn.inputs["Detail"].default_value = 8
        nt.links.new(tc.outputs["Object"], cn.inputs["Vector"])
        cr = N(nt, "ShaderNodeMapRange"); _ch = globals().get("CHIP", (0.66, 0.72)); cr.inputs["From Min"].default_value = _ch[0]; cr.inputs["From Max"].default_value = _ch[1]
        nt.links.new(cn.outputs["Fac"], cr.inputs["Value"])
        chip = N(nt, "ShaderNodeMix", data_type="RGBA")
        chip.inputs["B"].default_value = (*globals().get("CHIPC", KIND["Vernice"][1]), 1)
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

_pp = globals().get('PROC') or proc
for m in body.data.materials:
    _pp(m)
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
import tempfile
_TMP = tempfile.mkdtemp(prefix="dax_bake_")      # due cotture insieme non si sovrascrivono
def mk(name, a, cs):
    im = bpy.data.images.new(name, SZ, SZ, alpha=False)
    im.colorspace_settings.name = cs
    im.pixels.foreach_set(a.reshape(-1))
    im.filepath_raw = _TMP + "/camper_" + name + ".png"
    im.file_format = "PNG"
    im.save()
    return im
i_alb = mk("albedo", A, "sRGB")
i_mr = mk("mr", mr, "Non-Color")
nor.filepath_raw = _TMP + "/camper_normal.png"; nor.file_format = "PNG"; nor.save()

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
