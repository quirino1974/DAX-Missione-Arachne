"""Libreria comune pista E: costruzione di modelli in coordinate Godot (x destra, y su, z verso l'osservatore) con bmesh,
unione per materiale, UV, bake procedurale (ruggine, vernice scrostata, sporco) a 1K e export GLB.
Conversione: Godot (x,y,z) -> Blender (x,-z,y); l'export glTF (Y su) la riporta a Godot."""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector, Matrix, Quaternion

OUT = os.path.join(os.environ.get("DAX_ROOT", os.getcwd()), "assets/models/pista_e")
FONT = os.path.join(os.environ.get("DAX_ROOT", os.getcwd()), "assets/fonts/SairaStencilOne-Regular.ttf")
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
SZ = int(os.environ.get("ELEV_SZ", "1024"))
LOD = os.environ.get("ELEV_LOD", "hi")      # "med": versione decimata (senza rivetti e bulloni, rete piu' larga, senza smussi)
PITCH = 0.115 if LOD == "hi" else 0.18
SUF = "" if LOD == "hi" else "_med"

# nome materiale -> (base, usura/ruggine, rugosita, metallico, kind)
KIND = {
    "paint":  ((0.040, 0.058, 0.045), (0.16, 0.06, 0.024), 0.62, 0.2),   # vernice verde-grigia sovietica scrostata
    "steel":  ((0.045, 0.047, 0.05), (0.14, 0.055, 0.022), 0.5, 0.85),
    "rust":   ((0.10, 0.04, 0.016), (0.05, 0.02, 0.01), 0.85, 0.35),
    "yellow": ((0.30, 0.20, 0.010), (0.12, 0.05, 0.02), 0.6, 0.1),
    "black":  ((0.012, 0.012, 0.012), (0.06, 0.04, 0.025), 0.65, 0.1),
    "rubber": ((0.008, 0.008, 0.008), (0.03, 0.025, 0.02), 0.9, 0.0),
    "brass":  ((0.18, 0.11, 0.025), (0.1, 0.05, 0.02), 0.4, 0.85),
    "white":  ((0.62, 0.62, 0.56), (0.25, 0.14, 0.08), 0.55, 0.0),
    "plate":  ((0.26, 0.26, 0.23), (0.12, 0.06, 0.03), 0.5, 0.6),
    "ink":    ((0.006, 0.006, 0.006), (0.02, 0.015, 0.01), 0.7, 0.0),
    "red":    ((0.18, 0.012, 0.008), (0.08, 0.03, 0.02), 0.5, 0.0),
    "green":  ((0.015, 0.11, 0.025), (0.06, 0.04, 0.025), 0.5, 0.0),
    "tread":  ((0.06, 0.062, 0.065), (0.15, 0.06, 0.024), 0.55, 0.8),
    "iron":   ((0.022, 0.022, 0.024), (0.12, 0.05, 0.02), 0.75, 0.7),
    "wire":   ((0.05, 0.05, 0.05), (0.14, 0.06, 0.024), 0.45, 0.9),
}

class Model:
    def __init__(self, name):
        self.name = name
        self.bm = {}
        self.M = Matrix.Identity(4)
        self.stack = []
        self.emit = {}      # nome -> (bm, colore) oggetti emissivi non cotti

    def push(self, m):
        self.stack.append(self.M)
        self.M = self.M @ m

    def pop(self):
        self.M = self.stack.pop()

    def _b(self, key):
        if key not in self.bm:
            self.bm[key] = bmesh.new()
        return self.bm[key]

    def _put(self, key, bm_src_verts_fn):
        pass

    def box(self, c, s, key, rot=None):
        b = self._b(key)
        m = Matrix.Translation(c)
        if rot is not None:
            m = m @ rot.to_4x4()
        m = self.M @ m @ Matrix.Diagonal((s[0], s[1], s[2], 1))
        r = bmesh.ops.create_cube(b, size=1.0, matrix=C @ m)
        return r

    def cyl(self, c, r, h, key, axis="Y", verts=12, r2=None, rot=None):
        b = self._b(key)
        ax = {"X": Matrix.Rotation(math.pi / 2, 4, "Y"), "Y": Matrix.Rotation(-math.pi / 2, 4, "X"), "Z": Matrix.Identity(4)}[axis]
        m = Matrix.Translation(c)
        if rot is not None:
            m = m @ rot.to_4x4()
        m = self.M @ m @ ax
        bmesh.ops.create_cone(b, cap_ends=True, cap_tris=False, segments=verts, radius1=r, radius2=(r if r2 is None else r2), depth=h, matrix=C @ m, calc_uvs=False)

    def beam(self, p0, p1, w, h, key):
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        q = d.to_track_quat("Z", "Y")
        self.box((p0 + p1) * 0.5, (w, h, d.length), key, rot=q.to_matrix())

    def rivet(self, c, n, key="steel_nb", r=0.011):
        if LOD != "hi":
            return
        """rivetto a calotta: n = asse della normale ('X','Y','Z' con segno es. '+Z')."""
        sgn = 1 if n[0] == "+" else -1
        ax = n[1]
        h = 0.008
        off = {"X": Vector((sgn * h * 0.5, 0, 0)), "Y": Vector((0, sgn * h * 0.5, 0)), "Z": Vector((0, 0, sgn * h * 0.5))}[ax]
        rot = None
        if sgn < 0:
            rot = Matrix.Rotation(math.pi, 3, {"X": "Y", "Y": "X", "Z": "X"}[ax])
        self.cyl(Vector(c) + off, r, h, key, axis=ax, verts=6, r2=r * 0.6)

    def rivet_row(self, p0, p1, step, n, key="steel_nb", r=0.011):
        if LOD != "hi":
            return
        p0, p1 = Vector(p0), Vector(p1)
        L = (p1 - p0).length
        k = max(int(L / step), 1)
        for i in range(k + 1):
            self.rivet(p0.lerp(p1, i / k), n, key, r)

    def bolt(self, c, n, key="steel_nb", r=0.02):
        if LOD != "hi":
            return
        sgn = 1 if n[0] == "+" else -1
        ax = n[1]
        off = {"X": Vector((sgn * 0.012, 0, 0)), "Y": Vector((0, sgn * 0.012, 0)), "Z": Vector((0, 0, sgn * 0.012))}[ax]
        self.cyl(Vector(c) + off, r, 0.024, key, axis=ax, verts=6)

    def text(self, content, size, c, key="ink_nb", rot=None, width=None):
        bpy.ops.object.text_add(location=(0, 0, 0))
        t = bpy.context.object
        t.data.body = content
        t.data.size = size
        try:
            t.data.font = bpy.data.fonts.load(FONT)
        except Exception:
            pass
        t.data.align_x = "CENTER"
        t.data.align_y = "CENTER"
        t.data.extrude = 0.0015
        t.data.resolution_u = 2
        bpy.ops.object.convert(target="MESH")
        o = bpy.context.object
        me = o.data
        m = Matrix.Translation(c)
        if rot is not None:
            m = m @ rot.to_4x4()
        m = C @ self.M @ m        # i vertici del testo sono gia' in "coordinate Godot" (piano XY, z verso l'osservatore)
        b = self._b(key)
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        tmp = bpy.data.meshes.new("t")
        bm.to_mesh(tmp)
        bm.free()
        b.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        bpy.data.objects.remove(o)

    def mesh_emit(self, name, color, strength, fn):
        """fn(bm, C@M) aggiunge geometria; oggetto emissivo separato, non cotto."""
        bm = bmesh.new()
        fn(bm, C @ self.M)
        self.emit[name] = (bm, color, strength)

    def diamond(self, u0, u1, v0, v1, d, pitch, bar, key, depth=0.012):
        """rete stirata a losanghe nel rettangolo u0..u1 x v0..v1 (piano XY, spessore lungo Z)."""
        import itertools
        W, H = u1 - u0, v1 - v0
        for sgn in (1, -1):
            k = -int(H / pitch) - 2
            while k < int(W / pitch) + int(H / pitch) + 3:
                # retta u = u0 + k*pitch*1.414 + sgn*(v-v0)... param con pendenza 45 gradi
                off = k * pitch * 1.4142
                # punti: u = u0 + off + sgn*(v - v0)
                pts = []
                # clip su v in [v0,v1], u in [u0,u1]
                tmin, tmax = 0.0, H
                # u(t) = u0 + off + sgn*t
                if sgn > 0:
                    t_lo = max(tmin, (u0 - (u0 + off)))
                    t_hi = min(tmax, (u1 - (u0 + off)))
                else:
                    t_lo = max(tmin, ((u0 + off) - u1))
                    t_hi = min(tmax, ((u0 + off) - u0))
                if t_hi - t_lo > 0.02:
                    pa = (u0 + off + sgn * t_lo, v0 + t_lo)
                    pb = (u0 + off + sgn * t_hi, v0 + t_hi)
                    z = d + (depth if sgn > 0 else -depth) * 0.5
                    self.beam((pa[0], pa[1], z), (pb[0], pb[1], z), bar, bar * 1.0, key)
                k += 1

def finish(model, out_name, bevel=0.0025 if LOD == "hi" else 0.0, emit_light=None, bake=True):
    scene = bpy.context.scene
    objs = []
    for key, bm in model.bm.items():
        mat = key.split("_")[0]
        nb = key.endswith("_nb")
        me = bpy.data.meshes.new(key)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(key, me)
        scene.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        if not nb and bevel > 0:
            md = o.modifiers.new("b", "BEVEL")
            md.width = bevel
            md.segments = 1
            md.limit_method = "ANGLE"
            md.angle_limit = math.radians(35)
            md.use_clamp_overlap = True
            bpy.ops.object.modifier_apply(modifier="b")
        me.materials.append(proc_mat(mat))
        o.select_set(False)
        objs.append(o)
    # unione
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    body = bpy.context.object
    body.name = model.name
    # rimuove i materiali duplicati (slot per nome)
    bpy.ops.object.shade_flat()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.00005)
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.0015)
    bpy.ops.object.mode_set(mode="OBJECT")
    body.data.calc_loop_triangles()
    tris = len(body.data.loop_triangles)
    print("DAXTRIS", model.name, tris)
    if bake:
        bake_obj(body, out_name)
    keep = [body]
    for name, (bm, col, st) in model.emit.items():
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(name, me)
        scene.collection.objects.link(o)
        m = bpy.data.materials.new(name + "Mat")
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*col, 1)
        b.inputs["Emission Color"].default_value = (*col, 1)
        b.inputs["Emission Strength"].default_value = st
        me.materials.append(m)
        keep.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in keep:
        o.select_set(True)
    path = os.path.join(OUT, out_name + SUF + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_image_format="JPEG", export_jpeg_quality=88)
    print("DAXOUT", path, os.path.getsize(path), "tris", tris)

def N(nt, t, **kw):
    n = nt.nodes.new(t)
    for k, v in kw.items():
        setattr(n, k, v)
    return n

_MATS = {}

def proc_mat(kind):
    if kind in _MATS:
        return _MATS[kind]
    base, wear, rough, metal = KIND[kind]
    m = bpy.data.materials.new(kind)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = N(nt, "ShaderNodeOutputMaterial")
    bs = N(nt, "ShaderNodeBsdfPrincipled")
    nt.links.new(bs.outputs["BSDF"], out.inputs["Surface"])
    tc = N(nt, "ShaderNodeTexCoord")
    sep = N(nt, "ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs["Vector"])
    # rumore fine (grana) e a macchie (ruggine)
    fine = N(nt, "ShaderNodeTexNoise"); fine.inputs["Scale"].default_value = 40; fine.inputs["Detail"].default_value = 8
    nt.links.new(tc.outputs["Object"], fine.inputs["Vector"])
    blot = N(nt, "ShaderNodeTexNoise"); blot.inputs["Scale"].default_value = 3.2; blot.inputs["Detail"].default_value = 6; blot.inputs["Roughness"].default_value = 0.65
    nt.links.new(tc.outputs["Object"], blot.inputs["Vector"])
    # colate verticali: rumore allungato in Z (Blender Z = su)
    mp = N(nt, "ShaderNodeMapping"); mp.inputs["Scale"].default_value = (18, 18, 1.4)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    st = N(nt, "ShaderNodeTexNoise"); st.inputs["Scale"].default_value = 1.2; st.inputs["Detail"].default_value = 3
    nt.links.new(mp.outputs["Vector"], st.inputs["Vector"])
    # usura sui bordi (Bevel node)
    bv = N(nt, "ShaderNodeBevel"); bv.inputs["Radius"].default_value = 0.01; bv.samples = 4
    ge = N(nt, "ShaderNodeNewGeometry")
    dt = N(nt, "ShaderNodeVectorMath", operation="DOT_PRODUCT")
    nt.links.new(bv.outputs["Normal"], dt.inputs[0]); nt.links.new(ge.outputs["Normal"], dt.inputs[1])
    ed = N(nt, "ShaderNodeMapRange"); ed.inputs["From Min"].default_value = 1.0; ed.inputs["From Max"].default_value = 0.93
    nt.links.new(dt.outputs["Value"], ed.inputs["Value"])
    # fattore ruggine = macchie + bordi
    rm = N(nt, "ShaderNodeMapRange"); rm.inputs["From Min"].default_value = 0.46; rm.inputs["From Max"].default_value = 0.62
    nt.links.new(blot.outputs["Fac"], rm.inputs["Value"])
    ra = N(nt, "ShaderNodeMath", operation="ADD", use_clamp=True)
    nt.links.new(rm.outputs["Result"], ra.inputs[0]); nt.links.new(ed.outputs["Result"], ra.inputs[1])
    if kind in ("rust", "iron"):
        ra.inputs[1].default_value = 0.0
    wr = N(nt, "ShaderNodeMix", data_type="RGBA")
    wr.inputs["A"].default_value = (*base, 1); wr.inputs["B"].default_value = (*wear, 1)
    nt.links.new(ra.outputs["Value"], wr.inputs["Factor"])
    # sporco/colate in basso
    low = N(nt, "ShaderNodeMapRange"); low.inputs["From Min"].default_value = 3.2; low.inputs["From Max"].default_value = -1.0
    nt.links.new(sep.outputs["Z"], low.inputs["Value"])
    dm = N(nt, "ShaderNodeMath", operation="MULTIPLY"); nt.links.new(low.outputs["Result"], dm.inputs[0]); nt.links.new(st.outputs["Fac"], dm.inputs[1])
    dc = N(nt, "ShaderNodeMath", operation="MULTIPLY", use_clamp=True); dc.inputs[1].default_value = 0.55
    nt.links.new(dm.outputs["Value"], dc.inputs[0])
    dirt = N(nt, "ShaderNodeMix", data_type="RGBA"); dirt.inputs["B"].default_value = (0.09, 0.07, 0.05, 1)
    nt.links.new(wr.outputs["Result"], dirt.inputs["A"]); nt.links.new(dc.outputs["Value"], dirt.inputs["Factor"])
    # grana sul colore
    gr = N(nt, "ShaderNodeMix", data_type="RGBA"); gr.inputs["B"].default_value = (0.0, 0.0, 0.0, 1)
    nt.links.new(dirt.outputs["Result"], gr.inputs["A"])
    gm = N(nt, "ShaderNodeMath", operation="MULTIPLY"); gm.inputs[1].default_value = 0.25
    nt.links.new(fine.outputs["Fac"], gm.inputs[0]); nt.links.new(gm.outputs["Value"], gr.inputs["Factor"])
    nt.links.new(gr.outputs["Result"], bs.inputs["Base Color"])
    # rugosita: piu' alta dove c'e' ruggine
    r1 = N(nt, "ShaderNodeMath", operation="MULTIPLY", use_clamp=True); r1.inputs[1].default_value = 0.35
    nt.links.new(ra.outputs["Value"], r1.inputs[0])
    r2 = N(nt, "ShaderNodeMath", operation="ADD", use_clamp=True); r2.inputs[1].default_value = rough - 0.08
    nt.links.new(r1.outputs["Value"], r2.inputs[0])
    r3 = N(nt, "ShaderNodeMath", operation="ADD", use_clamp=True)
    nt.links.new(r2.outputs["Value"], r3.inputs[0]); nt.links.new(gm.outputs["Value"], r3.inputs[1])
    nt.links.new(r3.outputs["Value"], bs.inputs["Roughness"])
    bs.inputs["Metallic"].default_value = metal
    # rilievo: grana + (per il battistrada) rombi
    bump = N(nt, "ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.35; bump.inputs["Distance"].default_value = 0.003
    if kind == "tread":
        bump.inputs["Distance"].default_value = 0.006
        bump.inputs["Strength"].default_value = 1.0
        w1 = N(nt, "ShaderNodeTexWave", wave_type="BANDS", bands_direction="DIAGONAL")
        w1.inputs["Scale"].default_value = 22; w1.inputs["Distortion"].default_value = 0.0
        w2 = N(nt, "ShaderNodeTexWave", wave_type="BANDS", bands_direction="DIAGONAL")
        w2.inputs["Scale"].default_value = 22
        mp2 = N(nt, "ShaderNodeMapping"); mp2.inputs["Scale"].default_value = (1, -1, 1)
        nt.links.new(tc.outputs["Object"], w1.inputs["Vector"])
        nt.links.new(tc.outputs["Object"], mp2.inputs["Vector"]); nt.links.new(mp2.outputs["Vector"], w2.inputs["Vector"])
        mx = N(nt, "ShaderNodeMath", operation="MULTIPLY")
        nt.links.new(w1.outputs["Fac"], mx.inputs[0]); nt.links.new(w2.outputs["Fac"], mx.inputs[1])
        ad = N(nt, "ShaderNodeMath", operation="ADD")
        nt.links.new(mx.outputs["Value"], ad.inputs[0]); nt.links.new(fine.outputs["Fac"], ad.inputs[1]); ad.inputs[1].default_value = 0
        nt.links.new(mx.outputs["Value"], bump.inputs["Height"])
    else:
        nt.links.new(fine.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bs.inputs["Normal"])
    _MATS[kind] = m
    return m

def bake_obj(body, name):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 8
    sc.cycles.use_denoising = False
    for o in bpy.context.scene.objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    mats = [m for m in body.data.materials]
    metal_val = {m.name: KIND[m.name][3] for m in mats}
    def bake(kind, nm, **kw):
        img = bpy.data.images.new(nm, SZ, SZ, alpha=False)
        if kind == "NORMAL":
            img.colorspace_settings.name = "Non-Color"
        for m in mats:
            nd = m.node_tree.nodes.new("ShaderNodeTexImage")
            nd.image = img
            m.node_tree.nodes.active = nd
            nd.select = True
        bpy.ops.object.bake(type=kind, margin=6, **kw)
        return img
    alb = bake("DIFFUSE", "alb", pass_filter={"COLOR"})
    rou = bake("ROUGHNESS", "rou")
    nor = bake("NORMAL", "nor", normal_space="TANGENT")
    sc.cycles.samples = 16
    ao = bake("AO", "ao")
    for m in mats:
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
    A[:, :3] *= (0.55 + 0.45 * AO[:, :1])
    mr = np.ones_like(A)
    mr[:, 0] = AO[:, 0]; mr[:, 1] = R[:, 0]; mr[:, 2] = Mt[:, 0]
    def mk(nm, a, cs):
        im = bpy.data.images.new(nm, SZ, SZ, alpha=False)
        im.colorspace_settings.name = cs
        im.pixels.foreach_set(a.reshape(-1))
        return im
    i_alb = mk(name + "_albedo", A, "sRGB")
    i_mr = mk(name + "_mr", mr, "Non-Color")
    nor.name = name + "_normal"
    fm = bpy.data.materials.new(name + "_mat")
    fm.use_nodes = True
    nt = fm.node_tree
    bs = nt.nodes["Principled BSDF"]
    ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = i_alb
    nt.links.new(ta.outputs["Color"], bs.inputs["Base Color"])
    tm = nt.nodes.new("ShaderNodeTexImage"); tm.image = i_mr
    spn = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tm.outputs["Color"], spn.inputs["Color"])
    nt.links.new(spn.outputs["Green"], bs.inputs["Roughness"])
    nt.links.new(spn.outputs["Blue"], bs.inputs["Metallic"])
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = nor
    nm_ = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tn.outputs["Color"], nm_.inputs["Color"])
    nt.links.new(nm_.outputs["Normal"], bs.inputs["Normal"])
    body.data.materials.clear()
    body.data.materials.append(fm)
    for pl in body.data.polygons:
        pl.material_index = 0

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _MATS.clear()
