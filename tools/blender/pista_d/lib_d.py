"""Pista D: estensioni della libreria pista C (tools/blender/pista_c/lib.py) per props e texture. Tutto procedurale, Blender -b."""
import os
_HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(_HERE, "..", "pista_c", "lib.py")).read())

# ------------------------------------------------------------------ materiali in piu'
def _rotated(fn, rot):
    def f(c):
        mp = N(c.nt, "ShaderNodeMapping"); mp.inputs["Rotation"].default_value = rot
        L(c.nt, c.obj, mp.inputs["Vector"]); c.obj = mp.outputs["Vector"]
        return fn(c)
    return f

def _tint(fn, mul):
    """Wood/altro con colore moltiplicato (variante piu' scura o chiara)."""
    def f(c):
        d = fn(c)
        d["color"] = c.mixc(1.0, (0, 0, 0), d["color"]) if False else _mulcol(c, d["color"], mul)
        return d
    return f

def _mulcol(c, col, mul):
    n = N(c.nt, "ShaderNodeMix", data_type="RGBA"); n.blend_type = "MULTIPLY"
    n.inputs[0].default_value = 1.0
    L(c.nt, col, n.inputs[6]) if not isinstance(col, tuple) else n.inputs[6].__setattr__("default_value", (*col, 1))
    n.inputs[7].default_value = (*mul, 1)
    return n.outputs[2]

def mat_rust(c):
    r = _mat_out(c, (0.20, 0.085, 0.04), (0.55, 0.28, 0.13), 0.78, (0.0, 0.45), 0.0, 1, 0.9, 0.5, dirt=(0.03, 0.015, 0.01), dirt_a=0.6, scr=0.2)
    pit = c.rng(c.noise(22, 5, 0.65), 0.45, 0.62, 0.0, 1.0)
    r["color"] = c.mixc(c.mulv(pit, 0.8), r["color"], (0.09, 0.035, 0.018))
    return r
def mat_iron(c):
    r = _mat_out(c, (0.06, 0.06, 0.065), (0.5, 0.5, 0.52), 0.55, (0.75, 1.0), 0.0, 1, 0.6, 0.15, dirt=(0.02, 0.016, 0.012), dirt_a=0.6, scr=0.4)
    rs = c.rng(c.noise(9, 5, 0.6), 0.55, 0.72, 0.0, 0.6)
    r["color"] = c.mixc(rs, r["color"], (0.17, 0.08, 0.04))
    return r
def mat_bronze(c):
    r = _mat_out(c, (0.30, 0.19, 0.07), (0.7, 0.5, 0.2), 0.45, 1.0, 0.0, 1, 0.5, 0.1, dirt=(0.04, 0.05, 0.03), dirt_a=0.7, scr=0.3)
    pat = c.rng(c.noise(7, 4, 0.55), 0.5, 0.7, 0.0, 0.7)
    r["color"] = c.mixc(pat, r["color"], (0.08, 0.2, 0.15))
    return r
def mat_burlap(c):
    nt = c.nt
    mp = N(nt, "ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1, 1, 1)
    L(nt, c.obj, mp.inputs["Vector"])
    w1 = N(nt, "ShaderNodeTexWave"); w1.wave_type = "BANDS"; w1.bands_direction = "X"; w1.inputs["Scale"].default_value = 260; w1.inputs["Distortion"].default_value = 1.5
    w2 = N(nt, "ShaderNodeTexWave"); w2.wave_type = "BANDS"; w2.bands_direction = "Y"; w2.inputs["Scale"].default_value = 260; w2.inputs["Distortion"].default_value = 1.5
    L(nt, mp.outputs["Vector"], w1.inputs["Vector"]); L(nt, mp.outputs["Vector"], w2.inputs["Vector"])
    weave = c.mulv(w1.outputs["Fac"], w2.outputs["Fac"])
    gr = c.noise(6, 4, 0.55); fine = c.noise(90, 4, 0.6)
    col = c.mixc(c.rng(weave, 0.0, 0.5, 0.0, 1.0), (0.12, 0.085, 0.045), (0.30, 0.22, 0.12))
    col = c.mixc(c.rng(gr, 0.35, 0.65, 0.0, 0.5), col, (0.2, 0.15, 0.09))
    col = c.mixc(c.rng(fine, 0.4, 0.6, 0.0, 0.3), col, (0.08, 0.06, 0.04))
    col = c.mixc(c.mulv(c.cav, 0.6), col, (0.02, 0.015, 0.008))
    ro = c.rng(fine, 0.3, 0.7, 0.88, 1.0)
    h = c.addv(c.mulv(weave, 1.0), c.mulv(fine, 0.4), clamp=False)
    return {"color": col, "rough": ro, "metal": 0.0, "height": h, "bump": 1.2}
def mat_rope(c):
    nt = c.nt
    mp = N(nt, "ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1, 1, 1)
    L(nt, c.obj, mp.inputs["Vector"])
    fine = c.noise(240, 4, 0.7, 0.0, (1, 1, 1)); gr = c.noise(5, 3, 0.5); mid = c.noise(40, 4, 0.6)
    col = c.mixc(c.rng(mid, 0.3, 0.7, 0.0, 1.0), (0.27, 0.2, 0.11), (0.44, 0.34, 0.19))
    col = c.mixc(c.rng(gr, 0.35, 0.65, 0.0, 0.5), col, (0.13, 0.1, 0.06))
    col = c.mixc(c.mulv(c.cav, 0.7), col, (0.03, 0.02, 0.01))
    ro = c.rng(fine, 0.3, 0.7, 0.85, 1.0)
    h = c.addv(c.mulv(fine, 1.0), c.mulv(mid, 0.6), clamp=False)
    return {"color": col, "rough": ro, "metal": 0.0, "height": h, "bump": 1.0}
def mat_cloth_dark(c):
    r = _mat_out(c, (0.07, 0.06, 0.05), (0.12, 0.1, 0.08), 0.95, 0.0, 0.0, 1, 0.9, 0.5, dirt=(0.01, 0.008, 0.006), dirt_a=0.7)
    v = c.voro(500); r["height"] = c.addv(r["height"], c.rng(v, 0.0, 0.7, 0.0, 1.0), clamp=False); r["bump"] = 0.8
    return r
def mat_tar(c):
    r = _mat_out(c, (0.012, 0.010, 0.008), (0.05, 0.04, 0.03), 0.7, 0.0, 0.0, 1, 0.9, 0.4, dirt_a=0.2)
    return r

_wood0 = MATLIB["wood"]
_wood = _tint(_wood0, (0.8, 0.7, 0.62))
_leather0 = MATLIB["leather"]
def _leather_d(c):
    d = _tint(_leather0, (0.38, 0.32, 0.28))(c); d["bump"] = 0.2; return d
def _dim(fn, mul, bump=None):
    def f(c):
        d = _tint(fn, mul)(c)
        if bump is not None: d["bump"] = bump
        return d
    return f
MATLIB.update({
    "wood_z": _rotated(_wood, (0, PI / 2, 0)),
    "wood_y": _rotated(_wood, (0, 0, PI / 2)),
    "wood_dark": _tint(_wood, (0.55, 0.5, 0.45)),
    "wood_dark_z": _tint(_rotated(_wood, (0, PI / 2, 0)), (0.55, 0.5, 0.45)),
    "wood_pale": _tint(_wood, (1.35, 1.3, 1.2)),
    "leather": _leather_d, "rope": _dim(mat_rope, (0.62, 0.58, 0.55), 0.6), "burlap": _dim(mat_burlap, (0.7, 0.66, 0.62), 0.9), "rust": mat_rust, "iron": mat_iron, "bronze": mat_bronze, "burlap": mat_burlap, "rope": mat_rope,
    "cloth_dark": mat_cloth_dark, "tar": mat_tar,
})

# ------------------------------------------------------------------ geometria in piu'
def rod(K, a, b, r, m, seg=12, bev=0.0008, r2=None):
    """Cilindro fra due punti."""
    a, b = Vector(a), Vector(b); d = b - a; ln = d.length
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    K.cyl(tuple((a + b) / 2), r, ln, m, "Z", seg, rad2=r2, bev=bev, rot=tuple(q.to_euler("XYZ")))

def tube(K, path, rad, m, lobes=0, seg=8, twist=0.0, lobe_amp=0.2, up=(0, 0, 1), cap=True, close=False):
    """Tubo lungo una polilinea (lista di punti). rad: numero o funzione(t). lobes>0: sezione lobata con torsione (corde). close: anello."""
    bm = K.bm; P = [Vector(p) for p in path]; n = len(P); rings = []
    upv = Vector(up)
    for i, p in enumerate(P):
        if close: a, b = P[i - 1], P[(i + 1) % n]
        else: a, b = P[max(i - 1, 0)], P[min(i + 1, n - 1)]
        t = (b - a).normalized()
        if abs(t.dot(upv)) > 0.97: ref = Vector((1, 0, 0))
        else: ref = upv
        s = t.cross(ref).normalized(); u = s.cross(t).normalized()
        tt = i / max(n - 1, 1); r = rad(tt) if callable(rad) else rad
        ring = []
        if r <= 1e-7:
            rings.append([bm.verts.new(p)]); continue
        for k in range(seg):
            ang = 2 * PI * k / seg
            rr = r * (1 + (lobe_amp * math.cos(lobes * ang + twist * i) if lobes else 0.0))
            ring.append(bm.verts.new(p + (u * math.cos(ang) + s * math.sin(ang)) * rr))
        rings.append(ring)
    fs = []
    pairs = list(zip(rings[:-1], rings[1:])) + ([(rings[-1], rings[0])] if close else [])
    for a, b in pairs:
        if len(a) == 1 and len(b) == 1: continue
        for k in range(seg):
            k2 = (k + 1) % seg
            try:
                if len(a) == 1: fs.append(bm.faces.new((a[0], b[k2], b[k])))
                elif len(b) == 1: fs.append(bm.faces.new((a[k], a[k2], b[0])))
                else: fs.append(bm.faces.new((a[k], a[k2], b[k2], b[k])))
            except ValueError: pass
    if cap and not close:
        for ring, flip in ((rings[0], True), (rings[-1], False)):
            if len(ring) > 2:
                try: fs.append(bm.faces.new(ring[::-1] if flip else ring))
                except ValueError: pass
    for f in fs: f.material_index = K.K[m]
    bmesh.ops.recalc_face_normals(bm, faces=fs)

def blob_lathe(K, c, prof, m, seg=40, wob=0.0, wob_f=(3, 5, 2), seed=0.0, axis="Z"):
    """Solido di rivoluzione con increspature deterministiche (sacchi, borse)."""
    n0 = len(K.bm.verts)
    K.lathe(c, prof, m, axis, seg)
    vs = list(K.bm.verts)[n0:]
    cv = Vector(c)
    for v in vs:
        d = v.co - cv
        ang = math.atan2(d.y, d.x); h = d.z
        f = (math.sin(wob_f[0] * ang + seed + h * 9) * 0.5 + math.sin(wob_f[1] * ang - seed * 1.7 + h * 17) * 0.3 + math.sin(wob_f[2] * ang + h * 5 + seed * 3) * 0.2)
        rr = math.hypot(d.x, d.y)
        if rr > 1e-6:
            k = 1 + wob * f
            v.co.x = cv.x + d.x * k; v.co.y = cv.y + d.y * k

def spiral(cx, cy, z0, r0, r1, turns, dz, n_per=28, end_tail=None):
    pts = []; N_ = int(turns * n_per)
    for i in range(N_ + 1):
        t = i / N_; a = 2 * PI * turns * t; r = r0 + (r1 - r0) * t
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a), z0 + dz * turns * t))
    return pts

def export_prop(K, name, out_dir, size=1024, ratio=None, samples=24, gltf_dir=None):
    out = os.path.join(out_dir, name + ".glb")
    bake_and_export(K, out, size=size, samples=samples, decimate=ratio)
