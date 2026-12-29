"""Libreria pista C: modellazione dettagliata + materiali PBR procedurali cotti in texture + export glTF.
Uso dagli script d'arma:  exec(open(lib).read())  poi  K = Kit("nome", [slot...]); K.box(...); ... ; K.build(out_dir, quality)
Convenzione armi: canna lungo +X, Z su, origine al centro del castello (come i vecchi *_mdsc.glb).
Tutto e' procedurale: nessun asset esterno. Eseguire SEMPRE con blender -b."""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector, Matrix, Euler

PI = math.pi
_AX = {"X": Matrix.Rotation(PI / 2, 4, "Y"), "Y": Matrix.Rotation(-PI / 2, 4, "X"), "Z": Matrix.Identity(4)}

_LAX = {"X": Matrix.Identity(4), "Y": Matrix.Rotation(PI / 2, 4, "Z"), "Z": Matrix.Rotation(-PI / 2, 4, "Y")}

def _rot(rot):
    return Euler(rot, "XYZ").to_matrix().to_4x4()

def rpoly(pts, rad, n=5):
    """Poligono 2D con angoli arrotondati. rad: raggio unico o lista per vertice."""
    N = len(pts); out = []
    rads = rad if isinstance(rad, (list, tuple)) else [rad] * N
    for i in range(N):
        p0, p1, p2 = Vector(pts[i - 1]), Vector(pts[i]), Vector(pts[(i + 1) % N])
        r = rads[i]
        if r <= 0:
            out.append(tuple(p1)); continue
        d1, d2 = (p0 - p1), (p2 - p1)
        l1, l2 = d1.length, d2.length
        rr = min(r, l1 * 0.48, l2 * 0.48)
        a, b = p1 + d1.normalized() * rr, p1 + d2.normalized() * rr
        for k in range(n + 1):
            t = k / n
            out.append(tuple((1 - t) ** 2 * a + 2 * t * (1 - t) * p1 + t * t * b))
    return out

class Kit:
    def __init__(self, name, slots):
        self.name, self.slots = name, slots
        self.K = {s: i for i, s in enumerate(slots)}
        self.bm = bmesh.new()
        self.tmpl = {}

    # ------------------------------------------------------------ primitive
    def _fin(self, verts, m, bev, seg=2, cap_only=False):
        fs = set(f for v in verts for f in v.link_faces)
        for f in fs: f.material_index = self.K[m]
        if bev > 0:
            es = list(set(e for f in fs for e in f.edges))
            bmesh.ops.bevel(self.bm, geom=es, offset=bev, segments=seg, affect="EDGES", clamp_overlap=True)

    def box(self, c, s, m, rot=(0, 0, 0), bev=0.0015, seg=2):
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        R = _rot(rot)
        for v in r["verts"]: v.co = R @ Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
        self._fin(r["verts"], m, bev, seg)

    def cyl(self, c, rad, ln, m, axis="X", seg=24, rad2=None, bev=0.0012, rot=(0, 0, 0), bseg=1):
        r = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad if rad2 is None else rad2, depth=ln)
        R = _rot(rot) @ _AX[axis]
        for v in r["verts"]: v.co = R @ v.co + Vector(c)
        self._fin(r["verts"], m, bev, bseg)

    def lathe(self, c, prof, m, axis="X", seg=32, rot=(0, 0, 0), flat_start=True):
        """Solido di rivoluzione. prof = [(t, r), ...] lungo l'asse (t da 0). r=0 agli estremi chiude con ventaglio."""
        bm = self.bm; rings = []
        R = _rot(rot) @ _LAX[axis]
        for t, r in prof:
            if r <= 1e-9:
                rings.append([bm.verts.new(R @ Vector((t, 0, 0)) + Vector(c))])
            else:
                rings.append([bm.verts.new(R @ Vector((t, r * math.cos(2 * PI * k / seg), r * math.sin(2 * PI * k / seg))) + Vector(c)) for k in range(seg)])
        faces = []
        for a, b in zip(rings[:-1], rings[1:]):
            if len(a) == 1 and len(b) == 1: continue
            for k in range(seg):
                k2 = (k + 1) % seg
                try:
                    if len(a) == 1: f = bm.faces.new((a[0], b[k2], b[k]))
                    elif len(b) == 1: f = bm.faces.new((a[k], a[k2], b[0]))
                    else: f = bm.faces.new((a[k], a[k2], b[k2], b[k]))
                    faces.append(f)
                except ValueError: pass
        for f in faces: f.material_index = self.K[m]
        bmesh.ops.recalc_face_normals(bm, faces=faces)

    def slab(self, pts, thick, c, m, plane="XZ", bev=0.0015, rot=(0, 0, 0), seg=2, rad=0.0, n=5):
        """Profilo 2D estruso con spessore vero. plane XZ: estrude lungo Y; XY: lungo Z; YZ: lungo X."""
        if rad: pts = rpoly(pts, rad, n)
        def P(p, d):
            if plane == "XZ": return Vector((p[0], d, p[1]))
            if plane == "XY": return Vector((p[0], p[1], d))
            return Vector((d, p[0], p[1]))
        R = _rot(rot)
        vs = [self.bm.verts.new(R @ P(p, -thick / 2) + Vector(c)) for p in pts]
        f = self.bm.faces.new(vs)
        ex = bmesh.ops.extrude_face_region(self.bm, geom=[f])
        nv = [e for e in ex["geom"] if isinstance(e, bmesh.types.BMVert)]
        off = R @ (P((0, 0), thick / 2) - P((0, 0), -thick / 2))
        for v in nv: v.co += off
        allv = vs + nv
        bmesh.ops.recalc_face_normals(self.bm, faces=list(set(x for v in allv for x in v.link_faces)))
        self._fin(allv, m, bev, seg)

    def knurl(self, c, rad, ln, m, axis="X", ridges=24, depth=0.0006, rot=(0, 0, 0)):
        seg = ridges * 2
        r = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=ln)
        R = _rot(rot) @ _AX[axis]
        for v in r["verts"]:
            ang = math.atan2(v.co.y, v.co.x); k = round(ang / (2 * PI) * seg) % seg
            q = (rad - depth) / rad if k % 2 else 1.0
            v.co = R @ Vector((v.co.x * q, v.co.y * q, v.co.z)) + Vector(c)
        self._fin(r["verts"], m, 0.0004, 1)

    def spring(self, c, rad, wire, ln, turns, m, axis="X", seg=8, per=12, rot=(0, 0, 0)):
        bm = self.bm; R = _rot(rot) @ _AX[axis]
        n = int(turns * per); rings = []
        for i in range(n + 1):
            t = i / n; ang = 2 * PI * turns * t
            cen = Vector((rad * math.cos(ang), rad * math.sin(ang), -ln / 2 + ln * t))
            tan = Vector((-rad * math.sin(ang) * 2 * PI * turns, rad * math.cos(ang) * 2 * PI * turns, ln)).normalized()
            up = Vector((math.cos(ang), math.sin(ang), 0)); side = tan.cross(up).normalized(); up2 = side.cross(tan).normalized()
            rings.append([bm.verts.new(R @ (cen + (up2 * math.cos(2 * PI * k / seg) + side * math.sin(2 * PI * k / seg)) * wire) + Vector(c)) for k in range(seg)])
        fs = []
        for a, b in zip(rings[:-1], rings[1:]):
            for k in range(seg):
                k2 = (k + 1) % seg
                fs.append(bm.faces.new((a[k], a[k2], b[k2], b[k])))
        for f in fs: f.material_index = self.K[m]
        bmesh.ops.recalc_face_normals(bm, faces=fs)

    def rod(self, p0, p1, r, m, seg=10, r2=None, bev=0.0):
        """Cilindro fra due punti (aste, fili, gambe oblique)."""
        a, b = Vector(p0), Vector(p1); d = b - a
        q = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        rr = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=d.length)
        M = Matrix.Translation((a + b) / 2) @ q
        for v in rr["verts"]: v.co = M @ v.co
        self._fin(rr["verts"], m, bev, 1)

    def torus(self, c, R, r, m, axis="Z", seg=24, rseg=10, rot=(0, 0, 0)):
        prof = [(r * math.cos(2 * PI * i / rseg), R + r * math.sin(2 * PI * i / rseg)) for i in range(rseg)]
        bm = self.bm; Rm = _rot(rot) @ _LAX[axis]
        rings = [[bm.verts.new(Rm @ Vector((t, rad * math.cos(2 * PI * k / seg), rad * math.sin(2 * PI * k / seg))) + Vector(c)) for k in range(seg)] for t, rad in prof]
        fs = []
        for i in range(rseg):
            a, b = rings[i], rings[(i + 1) % rseg]
            for k in range(seg):
                k2 = (k + 1) % seg
                fs.append(bm.faces.new((a[k], a[k2], b[k2], b[k])))
        for f in fs: f.material_index = self.K[m]
        bmesh.ops.recalc_face_normals(bm, faces=fs)

    def copy_in(self, src, M):
        bm = self.bm; mp = {}
        for v in src.verts: mp[v] = bm.verts.new(M @ v.co)
        for f in src.faces:
            nf = bm.faces.new([mp[v] for v in f.verts]); nf.material_index = f.material_index
        return list(mp.values())

    def screw(self, c, nrm, r, m, cross=False, h=None, rot=0.0):
        """Vite a testa cilindrica con intaglio vero (boolean) rivolta lungo nrm (vettore). Il filo e' alla quota c."""
        h = h or r * 0.55
        key = (round(r, 5), m, cross)
        if key not in self.tmpl:
            self.tmpl[key] = _screw_tmpl(self, r, h, m, cross)
        n = Vector(nrm).normalized()
        q = Vector((0, 0, 1)).rotation_difference(n).to_matrix().to_4x4()
        M = Matrix.Translation(Vector(c)) @ q @ Matrix.Rotation(rot, 4, "Z")
        self.copy_in(self.tmpl[key], M)

    def rivet(self, c, nrm, r, m):
        n = Vector(nrm).normalized()
        q = Vector((0, 0, 1)).rotation_difference(n).to_matrix().to_4x4()
        M = Matrix.Translation(Vector(c)) @ q
        bm = self.bm; seg = 12; prof = [(0, 0), (0, r), (r * 0.25, r * 0.95), (r * 0.5, r * 0.6), (r * 0.62, 0)]
        rings = []
        for t, rr in prof:
            rings.append([bm.verts.new(M @ Vector((rr * math.cos(2 * PI * k / seg), rr * math.sin(2 * PI * k / seg), t))) for k in range(seg)] if rr > 0 else [bm.verts.new(M @ Vector((0, 0, t)))])
        fs = []
        for a, b in zip(rings[:-1], rings[1:]):
            for k in range(seg):
                k2 = (k + 1) % seg
                if len(a) == 1: fs.append(bm.faces.new((a[0], b[k2], b[k])))
                elif len(b) == 1: fs.append(bm.faces.new((a[k], a[k2], b[0])))
                else: fs.append(bm.faces.new((a[k], a[k2], b[k2], b[k])))
        for f in fs: f.material_index = self.K[m]
        bmesh.ops.recalc_face_normals(bm, faces=fs)

    # ------------------------------------------------------------ costruzione finale
    def mesh_object(self):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for e in bm.edges:
            e.smooth = True
            if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(38): e.smooth = False
        for f in bm.faces: f.smooth = True
        me = bpy.data.meshes.new(self.name); bm.to_mesh(me)
        o = bpy.data.objects.new(self.name, me); bpy.context.scene.collection.objects.link(o)
        for s in self.slots:
            mt = bpy.data.materials.new(s); mt.use_nodes = True; me.materials.append(mt)
        return o

def _screw_tmpl(kit, r, h, m, cross):
    bpy.ops.wm.read_factory_settings(use_empty=True) if False else None
    tb = bmesh.new()
    cone = bmesh.ops.create_cone(tb, cap_ends=True, segments=16, radius1=r, radius2=r * 0.92, depth=h)
    for v in cone["verts"]: v.co.z += h / 2
    es = [e for e in tb.edges if all(abs(v.co.z - h) < 1e-6 for v in e.verts)]
    bmesh.ops.bevel(tb, geom=es, offset=r * 0.12, segments=2, affect="EDGES")
    me = bpy.data.meshes.new("_sc"); tb.to_mesh(me); tb.free()
    o = bpy.data.objects.new("_sc", me); bpy.context.scene.collection.objects.link(o)
    cuts = [(2.4 * r, r * 0.28, h * 0.7)] + ([(r * 0.28, 2.4 * r, h * 0.7)] if cross else [])
    for i, s in enumerate(cuts):
        bm2 = bmesh.new(); bmesh.ops.create_cube(bm2, size=1.0)
        for v in bm2.verts: v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2] * 2)) + Vector((0, 0, h))
        m2 = bpy.data.meshes.new("_cut"); bm2.to_mesh(m2); bm2.free()
        co = bpy.data.objects.new("_cut", m2); bpy.context.scene.collection.objects.link(co)
        md = o.modifiers.new("b", "BOOLEAN"); md.object = co; md.operation = "DIFFERENCE"; md.solver = "EXACT"
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier="b")
        bpy.data.objects.remove(co)
    out = bmesh.new(); out.from_mesh(o.data)
    for f in out.faces: f.material_index = kit.K[m]
    bpy.data.objects.remove(o)
    return out

# ====================================================================== materiali procedurali
def N(nt, t, **kw):
    n = nt.nodes.new(t)
    for k, v in kw.items(): setattr(n, k, v)
    return n

def L(nt, a, b):
    nt.links.new(a, b)

class Ctx:
    """Maschere comuni di un materiale: coordinate oggetto, bordo consumato (Bevel), cavita' (AO)."""
    def __init__(self, nt, bevel_r=0.0025):
        self.nt = nt
        self.tc = N(nt, "ShaderNodeTexCoord")
        self.obj = self.tc.outputs["Object"]
        bv = N(nt, "ShaderNodeBevel"); bv.inputs["Radius"].default_value = bevel_r; bv.samples = 8
        self.bevel = bv
        ge = N(nt, "ShaderNodeNewGeometry")
        dt = N(nt, "ShaderNodeVectorMath", operation="DOT_PRODUCT")
        L(nt, bv.outputs["Normal"], dt.inputs[0]); L(nt, ge.outputs["Normal"], dt.inputs[1])
        ed = N(nt, "ShaderNodeMapRange"); ed.inputs["From Min"].default_value = 1.0; ed.inputs["From Max"].default_value = 0.93
        L(nt, dt.outputs["Value"], ed.inputs["Value"])
        self.edge = ed.outputs["Result"]
        ao = N(nt, "ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = 0.012; ao.samples = 12
        self.ao = ao
        inv = N(nt, "ShaderNodeMath", operation="SUBTRACT"); inv.inputs[0].default_value = 1.0
        L(nt, ao.outputs["AO"], inv.inputs[1]); self.cav = inv.outputs["Value"]

    def noise(self, scale, detail=6, rough=0.55, distort=0.0, stretch=(1, 1, 1), w=0.0):
        nt = self.nt
        mp = N(nt, "ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch
        L(nt, self.obj, mp.inputs["Vector"])
        nz = N(nt, "ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = scale; nz.inputs["Detail"].default_value = detail
        nz.inputs["Roughness"].default_value = rough; nz.inputs["Distortion"].default_value = distort
        L(nt, mp.outputs["Vector"], nz.inputs["Vector"])
        return nz.outputs["Fac"]

    def voro(self, scale, stretch=(1, 1, 1), out="Distance"):
        nt = self.nt
        mp = N(nt, "ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch
        L(nt, self.obj, mp.inputs["Vector"])
        v = N(nt, "ShaderNodeTexVoronoi"); v.inputs["Scale"].default_value = scale
        L(nt, mp.outputs["Vector"], v.inputs["Vector"])
        return v.outputs[out]

    def rng(self, sock, a, b, c, d, clamp=True):
        r = N(nt := self.nt, "ShaderNodeMapRange"); r.clamp = clamp
        r.inputs["From Min"].default_value = a; r.inputs["From Max"].default_value = b
        r.inputs["To Min"].default_value = c; r.inputs["To Max"].default_value = d
        if isinstance(sock, (int, float)): r.inputs["Value"].default_value = sock
        else: L(nt, sock, r.inputs["Value"])
        return r.outputs["Result"]

    def mulv(self, a, b):
        n = N(self.nt, "ShaderNodeMath", operation="MULTIPLY")
        for i, x in enumerate((a, b)):
            if isinstance(x, (int, float)): n.inputs[i].default_value = x
            else: L(self.nt, x, n.inputs[i])
        return n.outputs["Value"]

    def addv(self, a, b, clamp=True):
        n = N(self.nt, "ShaderNodeMath", operation="ADD", use_clamp=clamp)
        for i, x in enumerate((a, b)):
            if isinstance(x, (int, float)): n.inputs[i].default_value = x
            else: L(self.nt, x, n.inputs[i])
        return n.outputs["Value"]

    def mixc(self, fac, ca, cb):
        """Mix colore: ca, cb = tuple RGB o socket."""
        n = N(self.nt, "ShaderNodeMix", data_type="RGBA")
        if isinstance(fac, (int, float)): n.inputs[0].default_value = fac
        else: L(self.nt, fac, n.inputs[0])
        for i, x in ((6, ca), (7, cb)):
            if isinstance(x, tuple): n.inputs[i].default_value = (*x, 1)
            else: L(self.nt, x, n.inputs[i])
        return n.outputs[2]

def _mat_out(ctx, base, edge_c, rough, metal, edge_r, wear_amt, bump_h, bump_s, dirt=(0.01, 0.009, 0.008), dirt_a=0.35, scr=0.0):
    """Schema generale: colore base, usura ai bordi + graffi (colore metallo lucido), sporco nelle cavita', rugosita', bump."""
    n = ctx.noise(60, 5, 0.6)                                   # variazione fine
    gr = ctx.noise(5, 4, 0.55)                                  # variazione grande (macchie)
    wear = ctx.rng(ctx.mulv(ctx.edge, ctx.rng(gr, 0.25, 0.75, 0.55, 1.4, True)), 0.25, 0.75, 0.0, 1.0)
    if scr > 0:
        st = ctx.noise(380, 3, 0.7, 0.0, (1, 6, 6))             # graffi lunghi lungo X
        sc = ctx.rng(st, 0.62, 0.7, 0.0, scr)
        wear = ctx.addv(wear, ctx.mulv(sc, ctx.rng(gr, 0.3, 0.7, 0.3, 1.0)))
    col = ctx.mixc(ctx.rng(n, 0.3, 0.7, 0.85, 1.0), (base[0] * 0.8, base[1] * 0.8, base[2] * 0.8), base)
    col = ctx.mixc(ctx.mulv(ctx.cav, dirt_a), col, dirt)
    col = ctx.mixc(wear, col, edge_c)
    ro = ctx.addv(ctx.rng(n, 0.3, 0.7, rough * 0.8, rough * 1.2, True), ctx.mulv(wear, -0.12), clamp=True)
    me = metal
    if isinstance(me, tuple): me = ctx.addv(ctx.mulv(wear, me[1] - me[0]), me[0])
    h = ctx.addv(ctx.mulv(n, bump_h), ctx.mulv(wear, -bump_h * 0.5), clamp=False)
    return {"color": col, "rough": ro, "metal": me, "height": h, "bump": bump_s}

def mat_parker(c): return _mat_out(c, (0.032, 0.034, 0.038), (0.42, 0.42, 0.44), 0.52, (0.82, 1.0), 0.0, 1, 0.5, 0.08, scr=0.55)
def mat_blued(c): return _mat_out(c, (0.02, 0.024, 0.034), (0.5, 0.5, 0.52), 0.34, (0.9, 1.0), 0.0, 1, 0.3, 0.05, scr=0.4)
def mat_steel(c): return _mat_out(c, (0.55, 0.56, 0.58), (0.75, 0.75, 0.77), 0.28, 1.0, 0.0, 1, 0.3, 0.05, dirt=(0.08, 0.075, 0.07), dirt_a=0.5, scr=0.35)
def mat_steel_dull(c): return _mat_out(c, (0.30, 0.31, 0.33), (0.6, 0.6, 0.62), 0.45, 1.0, 0.0, 1, 0.5, 0.1, dirt=(0.03, 0.028, 0.026), dirt_a=0.55, scr=0.4)
def mat_black(c): return _mat_out(c, (0.012, 0.012, 0.013), (0.09, 0.09, 0.095), 0.78, 0.0, 0.0, 1, 0.9, 0.35, dirt_a=0.2)
def mat_rubber(c):
    r = _mat_out(c, (0.018, 0.018, 0.019), (0.07, 0.07, 0.072), 0.9, 0.0, 0.0, 1, 1.0, 0.6, dirt_a=0.15)
    v = c.voro(480)                                              # puntinatura
    r["height"] = c.addv(r["height"], c.rng(v, 0.0, 0.6, 0.0, 0.7), clamp=False)
    return r
def mat_brass(c): return _mat_out(c, (0.62, 0.42, 0.14), (0.82, 0.62, 0.28), 0.28, 1.0, 0.0, 1, 0.3, 0.06, dirt=(0.15, 0.09, 0.03), dirt_a=0.6, scr=0.2)
def mat_olive(c):
    r = _mat_out(c, (0.115, 0.135, 0.06), (0.4, 0.4, 0.42), 0.62, (0.0, 0.9), 0.0, 1, 0.7, 0.2, dirt=(0.03, 0.03, 0.02), dirt_a=0.5, scr=0.5)
    return r
def mat_wood(c):
    nt = c.nt
    # fibre lungo X: onde allungate disturbate + rumore fine anisotropo
    mp = N(nt, "ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1.4, 70, 70)
    L(nt, c.obj, mp.inputs["Vector"])
    wv = N(nt, "ShaderNodeTexWave"); wv.wave_type = "BANDS"; wv.bands_direction = "Y"
    wv.inputs["Scale"].default_value = 1.0; wv.inputs["Distortion"].default_value = 9.0; wv.inputs["Detail"].default_value = 3.0
    L(nt, mp.outputs["Vector"], wv.inputs["Vector"])
    fine = c.noise(8, 5, 0.6, 0.0, (1, 120, 120))
    g = c.mulv(c.rng(wv.outputs["Fac"], 0.0, 1.0, 0.0, 1.0), 1.0)
    pore = c.rng(fine, 0.35, 0.7, 0.0, 1.0)
    gr = c.noise(3.0, 3, 0.5)
    col = c.mixc(c.rng(g, 0.2, 0.9, 0.0, 1.0), (0.17, 0.075, 0.03), (0.30, 0.15, 0.065))
    col = c.mixc(c.mulv(pore, 0.55), col, (0.07, 0.03, 0.012))
    col = c.mixc(c.rng(gr, 0.3, 0.7, 0.0, 0.25), col, (0.36, 0.2, 0.09))
    wear = c.rng(c.mulv(c.edge, c.rng(gr, 0.2, 0.8, 0.7, 1.5)), 0.2, 0.7, 0.0, 1.0)
    col = c.mixc(wear, col, (0.42, 0.26, 0.13))
    col = c.mixc(c.mulv(c.cav, 0.5), col, (0.02, 0.01, 0.005))
    ro = c.addv(c.rng(pore, 0, 1, 0.42, 0.62), c.mulv(wear, 0.15))
    h = c.addv(c.mulv(pore, -0.5), c.mulv(c.rng(g, 0, 1, 0, 0.3), 1.0), clamp=False)
    return {"color": col, "rough": ro, "metal": 0.0, "height": h, "bump": 0.25}
def mat_leather(c):
    r = _mat_out(c, (0.12, 0.055, 0.025), (0.28, 0.16, 0.08), 0.7, 0.0, 0.0, 1, 0.9, 0.5, dirt=(0.02, 0.01, 0.005), dirt_a=0.6)
    v = c.voro(260)
    r["height"] = c.addv(r["height"], c.rng(v, 0.0, 0.8, 0.0, 1.0), clamp=False); r["bump"] = 0.7
    return r
def mat_rope(c):
    r = _mat_out(c, (0.34, 0.26, 0.14), (0.45, 0.36, 0.2), 0.92, 0.0, 0.0, 1, 0.9, 0.6, dirt=(0.05, 0.035, 0.02), dirt_a=0.6)
    v = c.noise(90, 3, 0.6, 0.0, (1, 1, 6))
    r["height"] = c.addv(r["height"], c.rng(v, 0.3, 0.7, 0.0, 1.0), clamp=False)
    return r
def mat_galv(c): return _mat_out(c, (0.42, 0.44, 0.46), (0.62, 0.63, 0.65), 0.38, 1.0, 0.0, 1, 0.5, 0.1, dirt=(0.06, 0.055, 0.045), dirt_a=0.6, scr=0.45)
def mat_rustiron(c): return _mat_out(c, (0.16, 0.075, 0.04), (0.28, 0.12, 0.05), 0.75, (0.3, 0.9), 0.0, 1, 0.9, 0.5, dirt=(0.04, 0.02, 0.01), dirt_a=0.6, scr=0.3)
def mat_bore(c): return {"color": (0.003, 0.003, 0.003), "rough": 0.9, "metal": 0.0, "height": 0.0, "bump": 0.0}
def mat_glass(c): return {"color": (0.02, 0.05, 0.04), "rough": 0.08, "metal": 0.0, "height": 0.0, "bump": 0.0}
def mat_cloth(c):
    r = _mat_out(c, (0.14, 0.15, 0.1), (0.2, 0.21, 0.15), 0.95, 0.0, 0.0, 1, 0.9, 0.5, dirt_a=0.5)
    v = c.voro(700, (1, 1, 1))
    r["height"] = c.addv(r["height"], c.rng(v, 0.0, 0.7, 0.0, 1.0), clamp=False); r["bump"] = 0.8
    return r

MATLIB = {"parker": mat_parker, "blued": mat_blued, "steel": mat_steel, "steel_dull": mat_steel_dull, "black": mat_black, "rubber": mat_rubber,
          "brass": mat_brass, "olive": mat_olive, "wood": mat_wood, "leather": mat_leather, "bore": mat_bore, "rope": mat_rope, "galv": mat_galv, "rustiron": mat_rustiron, "glass": mat_glass, "cloth": mat_cloth}

def _const(nt, v):
    return v

def build_materials(o, kit, overrides=None):
    """Costruisce i nodi procedurali su ogni slot. Ritorna dict slot->sockets."""
    res = {}
    for mt in o.data.materials:
        nt = mt.node_tree; nt.nodes.clear()
        c = Ctx(nt, 0.0025)
        kind = (overrides or {}).get(mt.name, mt.name)
        d = MATLIB[kind](c)
        res[mt.name] = (nt, d)
    return res

def _val_socket(nt, v):
    if isinstance(v, (int, float)):
        n = N(nt, "ShaderNodeValue"); n.outputs[0].default_value = v; return n.outputs[0]
    if isinstance(v, tuple):
        n = N(nt, "ShaderNodeRGB"); n.outputs[0].default_value = (*v, 1); return n.outputs[0]
    return v

def _bake_pass(o, mats, kind, img):
    nt_out = None
    for nm, (nt, d) in mats.items():
        for n in list(nt.nodes):
            if n.name.startswith("_BK"): nt.nodes.remove(n)
        out = N(nt, "ShaderNodeOutputMaterial"); out.name = "_BKout"
        tex = N(nt, "ShaderNodeTexImage"); tex.name = "_BKtex"; tex.image = img; tex.select = True
        nt.nodes.active = tex
        if kind == "NORMAL":
            bp = N(nt, "ShaderNodeBump"); bp.inputs["Strength"].default_value = d["bump"]; bp.inputs["Distance"].default_value = 0.01
            hs = _val_socket(nt, d["height"]); L(nt, hs, bp.inputs["Height"])
            # il Bevel entra come normale di partenza: i bordi smussati finiscono nella normal map
            bvn = [n for n in nt.nodes if n.bl_idname == "ShaderNodeBevel"][0]
            L(nt, bvn.outputs["Normal"], bp.inputs["Normal"])
            bs = N(nt, "ShaderNodeBsdfPrincipled"); L(nt, bp.outputs["Normal"], bs.inputs["Normal"])
            L(nt, bs.outputs["BSDF"], out.inputs["Surface"])
        elif kind == "AO":
            bs = N(nt, "ShaderNodeBsdfDiffuse"); L(nt, bs.outputs["BSDF"], out.inputs["Surface"])
        else:
            em = N(nt, "ShaderNodeEmission")
            if kind == "COLOR":
                L(nt, _val_socket(nt, d["color"]), em.inputs["Color"])
            else:
                s = _val_socket(nt, d["rough"] if kind == "ROUGH" else d["metal"])
                cm = N(nt, "ShaderNodeCombineColor"); 
                for i in range(3): L(nt, s, cm.inputs[i])
                L(nt, cm.outputs[0], em.inputs["Color"])
            L(nt, em.outputs["Emission"], out.inputs["Surface"])
    sc = bpy.context.scene
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    bk = sc.render.bake
    bk.margin = 10; bk.margin_type = "EXTEND"; bk.use_clear = True
    if kind == "NORMAL":
        bk.normal_space = "TANGENT"; bpy.ops.object.bake(type="NORMAL")
    elif kind == "AO":
        bpy.ops.object.bake(type="AO")
    else:
        bpy.ops.object.bake(type="EMIT")

def _px(img):
    a = np.empty(len(img.pixels), dtype=np.float32); img.pixels.foreach_get(a)
    return a.reshape(img.size[1], img.size[0], 4)

def _mk_img(name, size, rgb=(0, 0, 0), alpha=True, nc=False):
    im = bpy.data.images.new(name, size, size, alpha=False, float_buffer=False)
    im.generated_color = (*rgb, 1)
    if nc: im.colorspace_settings.name = "Non-Color"
    return im

def bake_and_export(kit, out_glb, size=1024, overrides=None, samples=32, decimate=None, keep_proc=True):
    """Unisce, UV, materiali procedurali, bake (colore, rugosita', metallo, normale, AO), impacchetta ORM e esporta glTF con un solo materiale PBR."""
    sc = bpy.context.scene
    o = kit.mesh_object()
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    if decimate:
        md = o.modifiers.new("dec", "DECIMATE"); md.ratio = decimate; md.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="dec")
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("PISTA_C triangoli", kit.name, tris)
    mats = build_materials(o, kit, overrides)
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = samples
    sc.cycles.bake_type = "EMIT"
    imgs = {}
    for k, nc in (("COLOR", False), ("ROUGH", True), ("METAL", True), ("NORMAL", True), ("AO", True)):
        im = _mk_img(f"{kit.name}_{k}", size, (0.5, 0.5, 1.0) if k == "NORMAL" else (0, 0, 0), nc=nc)
        _bake_pass(o, mats, k, im); imgs[k] = im
    # pacchetto ORM
    rough, metal, ao = _px(imgs["ROUGH"])[..., 0], _px(imgs["METAL"])[..., 0], _px(imgs["AO"])[..., 0]
    col = _px(imgs["COLOR"]).copy()
    aoc = np.clip(0.55 + 0.45 * ao, 0, 1)
    col[..., :3] *= aoc[..., None] ** 0.8
    orm = np.stack([np.clip(0.35 + 0.65 * ao, 0, 1), rough, metal, np.ones_like(rough)], -1).astype(np.float32)
    d = os.path.dirname(out_glb); os.makedirs(d, exist_ok=True)
    base = os.path.splitext(os.path.basename(out_glb))[0]
    def mk(n, arr, nc, fmt):
        im = bpy.data.images.new(n, size, size, alpha=False)
        if nc: im.colorspace_settings.name = "Non-Color"
        im.pixels.foreach_set(arr.reshape(-1)); im.update()
        im.file_format = fmt
        im.filepath_raw = os.path.join(d, n + (".jpg" if fmt == "JPEG" else ".png"))
        sc.render.image_settings.file_format = fmt; sc.render.image_settings.quality = 90
        im.save(); im.pack(); return im
    alb = mk(base + "_albedo", col, False, "JPEG"); ormi = mk(base + "_orm", orm, True, "JPEG")
    nrm = _px(imgs["NORMAL"]).copy(); nrm[..., 3] = 1
    nmi = mk(base + "_normal", nrm, True, "PNG")
    # materiale finale unico
    for i in range(len(o.data.materials)): o.data.materials.pop(index=0)
    fm = bpy.data.materials.new(base + "_pbr"); fm.use_nodes = True; nt = fm.node_tree; nt.nodes.clear()
    ot = N(nt, "ShaderNodeOutputMaterial"); bs = N(nt, "ShaderNodeBsdfPrincipled"); L(nt, bs.outputs["BSDF"], ot.inputs["Surface"])
    t1 = N(nt, "ShaderNodeTexImage"); t1.image = alb; L(nt, t1.outputs["Color"], bs.inputs["Base Color"])
    t2 = N(nt, "ShaderNodeTexImage"); t2.image = ormi
    sp = N(nt, "ShaderNodeSeparateColor"); L(nt, t2.outputs["Color"], sp.inputs["Color"])
    L(nt, sp.outputs["Green"], bs.inputs["Roughness"]); L(nt, sp.outputs["Blue"], bs.inputs["Metallic"])
    t3 = N(nt, "ShaderNodeTexImage"); t3.image = nmi
    nm = N(nt, "ShaderNodeNormalMap"); L(nt, t3.outputs["Color"], nm.inputs["Color"]); L(nt, nm.outputs["Normal"], bs.inputs["Normal"])
    o.data.materials.append(fm)
    for a in bpy.context.selected_objects: a.select_set(False)
    o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format=("GLTF_SEPARATE" if out_glb.endswith(".gltf") else "GLB"), use_selection=True, export_apply=True, export_image_format="AUTO", export_jpeg_quality=90)
    print("PISTA_C esportato", out_glb, os.path.getsize(out_glb), "byte")
    bpy.data.objects.remove(o)

def run_args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    kv = dict(x.split("=", 1) for x in a if "=" in x)
    return kv

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def strip(path, w, n=5):
    """Poligono 2D (lista di punti) di una fascia di larghezza w che segue la polilinea path (per ponticelli, gruccie, staffe)."""
    P = [Vector(p) for p in path]; L_ = []; R_ = []
    for i, p in enumerate(P):
        a = P[i - 1] if i > 0 else p; b = P[i + 1] if i < len(P) - 1 else p
        d = (b - a).normalized(); nrm = Vector((-d.y, d.x))
        L_.append(tuple(p + nrm * w / 2)); R_.append(tuple(p - nrm * w / 2))
    return L_ + R_[::-1]

def arc(cx, cy, r, a0, a1, n=10):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]

def default_out(name, suffix=""):
    root = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "assets", "models", "pista_c"))
    return os.path.join(root, name + suffix + ".glb")

def go(K, name, overrides=None):
    """Esporta ALTA (1024) e MEDIA (512, decimata) secondo gli argomenti: q=alta|media|all  out=cartella  size=N"""
    kv = run_args(); q = kv.get("q", "alta")
    if kv.get("out"):
        outp = lambda s: os.path.join(kv["out"], name + s + ".glb")
    else:
        outp = lambda s: default_out(name, s)
    sz = int(kv.get("size", 1024))
    if q in ("alta", "all"):
        bake_and_export(K, outp(""), size=sz, overrides=overrides, samples=int(kv.get("samples", 32)))
    if q in ("media", "all"):
        import copy
        bake_and_export(K, outp("_med"), size=512, overrides=overrides, samples=16, decimate=float(kv.get("ratio", 0.45)))
