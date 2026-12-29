# Creature MDSC: ragno gigante mutante ed ex membro mutato, un GLB per ogni parte articolata (l'origine e' il perno).
# Uso: PART=<nome> blender -b --python creature.py -- <uscita.glb>      (SZ opzionale, default 512)
# Coordinate Blender: fronte +Y (= -Z nel gioco), su +Z. Gli arti scendono lungo -Z, le zampe del ragno salgono lungo +Y.
import os, sys
_D = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(_D, "_mdsc_head.py")).read(), "head", "exec"), globals())
import bmesh
from mathutils import Euler
from mathutils import noise
PART = os.environ.get("PART", "spider_thorax")
SZ = int(os.environ.get("SZ", "512"))
BEVEL_MIN = 0
OBJNAME = PART

MATS.update({
    "chit": newmat("Chitina", (0.04, 0.03, 0.025), 0.2, 0.3),
    "plate": newmat("Placca", (0.12, 0.08, 0.05), 0.15, 0.35),
    "hair": newmat("Peli", (0.22, 0.16, 0.1), 0.0, 0.9),
    "pale": newmat("Pallido", (0.3, 0.22, 0.08), 0.0, 0.4),
    "pust": newmat("Pustola", (0.3, 0.22, 0.08), 0.0, 0.4),
    "fang": newmat("Zanna", (0.8, 0.75, 0.55), 0.0, 0.35),
    "skin": newmat("Pelle", (0.2, 0.26, 0.19), 0.0, 0.5),
    "suit": newmat("Tuta", (0.1, 0.13, 0.17), 0.0, 0.85),
    "grey": newmat("Grigio", (0.09, 0.1, 0.11), 0.0, 0.8),
    "black": newmat("Nero", (0.03, 0.03, 0.03), 0.0, 0.7),
    "refl": newmat("Riflettente", (0.45, 0.45, 0.38), 0.3, 0.4),
    "tooth": newmat("Dente", (0.75, 0.7, 0.55), 0.0, 0.4),
    "claw": newmat("Artiglio", (0.05, 0.04, 0.035), 0.0, 0.4),
})
EXTRA_KIND = {
    "Chitina": ((0.04, 0.03, 0.025), (0.2, 0.1, 0.05), 0.3, 0.2),
    "Placca": ((0.12, 0.08, 0.05), (0.3, 0.2, 0.1), 0.35, 0.15),
    "Peli": ((0.22, 0.16, 0.1), (0.3, 0.25, 0.15), 0.9, 0.0),
    "Pallido": ((0.3, 0.22, 0.08), (0.33, 0.25, 0.1), 0.4, 0.0),
    "Pustola": ((0.3, 0.22, 0.08), (0.33, 0.25, 0.1), 0.4, 0.0),
    "Zanna": ((0.8, 0.75, 0.55), (0.85, 0.8, 0.6), 0.35, 0.0),
    "Pelle": ((0.3, 0.36, 0.28), (0.4, 0.28, 0.28), 0.5, 0.0),
    "Tuta": ((0.1, 0.13, 0.17), (0.16, 0.19, 0.23), 0.85, 0.0),
    "Grigio": ((0.09, 0.1, 0.11), (0.16, 0.17, 0.18), 0.8, 0.0),
    "Nero": ((0.03, 0.03, 0.03), (0.12, 0.12, 0.12), 0.7, 0.0),
    "Riflettente": ((0.45, 0.45, 0.38), (0.5, 0.5, 0.42), 0.4, 0.3),
    "Dente": ((0.75, 0.7, 0.55), (0.8, 0.75, 0.6), 0.4, 0.0),
    "Artiglio": ((0.05, 0.04, 0.035), (0.15, 0.12, 0.1), 0.4, 0.0),
}

# ---------------------------------------------------------------- geometria organica
V = Vector
def _fin(bm, key, name="p"):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(MATS[key])
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    parts.append(o)
    return o

def ell(c, r, key, lump=0.0, freq=6.0, seed=0, rot=None, u=14, v=9):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1.0)
    R = Matrix.Identity(3) if rot is None else Euler(rot).to_matrix()
    for vt in bm.verts:
        p = vt.co.copy()
        n = p.normalized()
        d = lump * noise.noise(n * freq * 0.5 + V((seed, seed * 0.7, seed * 1.3))) if lump else 0.0
        q = V((n.x * (r[0] + d), n.y * (r[1] + d), n.z * (r[2] + d)))
        vt.co = R @ q + V(c)
    return _fin(bm, key)

def lathe(p0, p1, prof, key, sides=8, ex=1.0, ey=1.0, lump=0.0, seed=0, twist=0.0):
    """Solido di rivoluzione da p0 a p1; prof = [(t 0..1, raggio)], raggio 0 ai capi = punta."""
    p0, p1 = V(p0), V(p1)
    d = p1 - p0
    L = d.length
    rot = V((0, 0, 1)).rotation_difference(d.normalized()).to_matrix()
    bm = bmesh.new()
    rings = []
    for (t, r) in prof:
        if r <= 1e-5:
            rings.append([bm.verts.new(p0 + rot @ V((0, 0, t * L)))])
            continue
        ring = []
        for j in range(sides):
            a = 2 * math.pi * j / sides + twist * t
            loc = V((r * ex * math.cos(a), r * ey * math.sin(a), t * L))
            if lump:
                loc += V((math.cos(a), math.sin(a), 0)) * lump * noise.noise(V((loc.x * 12 + seed, loc.y * 12, loc.z * 12)))
            ring.append(bm.verts.new(p0 + rot @ loc))
        rings.append(ring)
    for a, b in zip(rings[:-1], rings[1:]):
        if len(a) == 1 and len(b) == 1:
            continue
        if len(a) == 1:
            for j in range(sides):
                bm.faces.new((a[0], b[(j + 1) % sides], b[j]))
        elif len(b) == 1:
            for j in range(sides):
                bm.faces.new((a[j], a[(j + 1) % sides], b[0]))
        else:
            for j in range(sides):
                bm.faces.new((a[j], a[(j + 1) % sides], b[(j + 1) % sides], b[j]))
    for ring, top in ((rings[0], False), (rings[-1], True)):
        if len(ring) > 1:
            bm.faces.new(ring[::-1] if not top else ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return _fin(bm, key)

def cone(p0, p1, r0, r1, key, sides=6):
    return lathe(p0, p1, [(0, r0), (1, r1)], key, sides)

def bristles(n, fn, key="hair", length=0.1, r=0.01):
    """n setole: fn(i) -> (punto, direzione)."""
    for i in range(n):
        p, d = fn(i)
        cone(p, V(p) + V(d).normalized() * length, r, 0.0, key, 3)

def flatten_text(content, size, loc, front=True, key="decal"):
    rows = [[-1, 0, 0], [0, 0, 1], [0, 1, 0]] if front else [[1, 0, 0], [0, 0, -1], [0, 1, 0]]
    text(content, size, loc, rows, key)

# ---------------------------------------------------------------- materiali procedurali delle creature
def _std(nt):
    nt.nodes.clear()
    o = N(nt, "ShaderNodeOutputMaterial")
    b = N(nt, "ShaderNodeBsdfPrincipled")
    nt.links.new(b.outputs["BSDF"], o.inputs["Surface"])
    tc = N(nt, "ShaderNodeTexCoord")
    return b, tc

def _mix(nt, a, b, fac):
    m = N(nt, "ShaderNodeMix", data_type="RGBA")
    if isinstance(a, tuple):
        m.inputs["A"].default_value = (*a, 1)
    else:
        nt.links.new(a, m.inputs["A"])
    if isinstance(b, tuple):
        m.inputs["B"].default_value = (*b, 1)
    else:
        nt.links.new(b, m.inputs["B"])
    nt.links.new(fac, m.inputs["Factor"])
    return m.outputs["Result"]

def _rng(nt, src, a, b, lo=0.0, hi=1.0):
    m = N(nt, "ShaderNodeMapRange")
    m.inputs["From Min"].default_value = a
    m.inputs["From Max"].default_value = b
    m.inputs["To Min"].default_value = lo
    m.inputs["To Max"].default_value = hi
    nt.links.new(src, m.inputs["Value"])
    return m.outputs["Result"]

def _noise(nt, tc, scale, detail=6):
    n = N(nt, "ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = detail
    nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
    return n.outputs["Fac"]

def _vor(nt, tc, scale):
    n = N(nt, "ShaderNodeTexVoronoi")
    n.voronoi_dimensions = "3D"
    n.feature = "DISTANCE_TO_EDGE"
    n.inputs["Scale"].default_value = scale
    nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
    return n.outputs["Distance"]

def _bump(nt, b, h, strength, dist):
    bp = N(nt, "ShaderNodeBump")
    bp.inputs["Strength"].default_value = strength
    bp.inputs["Distance"].default_value = dist
    nt.links.new(h, bp.inputs["Height"])
    nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])

def pr_chit(m, base, hi, edge, scale, rough, metal):
    nt = m.node_tree
    b, tc = _std(nt)
    ed = _rng(nt, _vor(nt, tc, scale), 0.0, 0.12)                 # 0 sul bordo delle placche, 1 al centro
    mott = _rng(nt, _noise(nt, tc, 5.0), 0.35, 0.7)
    c = _mix(nt, base, hi, mott)
    c = _mix(nt, edge, c, ed)
    nt.links.new(c, b.inputs["Base Color"])
    inv = _rng(nt, ed, 0.0, 1.0, rough + 0.3, rough)
    nt.links.new(inv, b.inputs["Roughness"])
    b.inputs["Metallic"].default_value = metal
    h = N(nt, "ShaderNodeMath", operation="ADD")
    nt.links.new(ed, h.inputs[0]); nt.links.new(_noise(nt, tc, 60.0, 4), h.inputs[1])
    _bump(nt, b, h.outputs["Value"], 0.9, 0.006)

def pr_skin(m):
    nt = m.node_tree
    b, tc = _std(nt)
    bl = _rng(nt, _noise(nt, tc, 7.0), 0.35, 0.65)
    c = _mix(nt, (0.1, 0.15, 0.1), (0.15, 0.15, 0.1), bl)
    ve = _rng(nt, _vor(nt, tc, 22.0), 0.0, 0.05, 1.0, 0.0)       # vene lungo i bordi delle celle
    ve2 = _rng(nt, _noise(nt, tc, 9.0, 3), 0.45, 0.6)
    vm = N(nt, "ShaderNodeMath", operation="MULTIPLY")
    nt.links.new(ve, vm.inputs[0]); nt.links.new(ve2, vm.inputs[1])
    c = _mix(nt, c, (0.22, 0.05, 0.1), vm.outputs["Value"])
    nt.links.new(c, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.5
    h = N(nt, "ShaderNodeMath", operation="ADD")
    nt.links.new(_noise(nt, tc, 40.0, 5), h.inputs[0]); nt.links.new(vm.outputs["Value"], h.inputs[1])
    _bump(nt, b, h.outputs["Value"], 0.6, 0.004)

def pr_cloth(m, base, dark, weave=240.0):
    nt = m.node_tree
    b, tc = _std(nt)
    dirt = _rng(nt, _noise(nt, tc, 4.0), 0.4, 0.7)
    c = _mix(nt, base, dark, dirt)
    sep = N(nt, "ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs["Vector"])
    lo = _rng(nt, sep.outputs["Z"], 0.5, -0.1, 0.0, 0.55)         # sporco verso il basso
    c = _mix(nt, c, (0.03, 0.025, 0.02), lo)
    blood = _rng(nt, _noise(nt, tc, 2.6, 3), 0.67, 0.71)
    c = _mix(nt, c, (0.05, 0.01, 0.01), blood)
    nt.links.new(c, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    w = N(nt, "ShaderNodeTexWave")
    w.inputs["Scale"].default_value = weave
    w.inputs["Distortion"].default_value = 2.0
    nt.links.new(tc.outputs["Object"], w.inputs["Vector"])
    _bump(nt, b, w.outputs["Fac"], 0.35, 0.002)

def pr_hair(m):
    nt = m.node_tree
    b, tc = _std(nt)
    c = _mix(nt, (0.1, 0.07, 0.04), (0.3, 0.22, 0.12), _rng(nt, _noise(nt, tc, 30.0), 0.3, 0.7))
    nt.links.new(c, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.9

CS = 55.0 if PART in ("spider_femur", "spider_tibia", "spider_fang") else (40.0 if PART == "spider_head" else 28.0)
def PROC(m):
    n = m.name
    if n == "Chitina": pr_chit(m, (0.035, 0.026, 0.02), (0.22, 0.1, 0.04), (0.02, 0.014, 0.011), CS, 0.28, 0.25)
    elif n == "Placca": pr_chit(m, (0.09, 0.06, 0.04), (0.34, 0.2, 0.08), (0.03, 0.02, 0.012), CS * 1.3, 0.34, 0.15)
    elif n == "Pelle": pr_skin(m)
    elif n == "Tuta": pr_cloth(m, (0.11, 0.14, 0.19), (0.04, 0.05, 0.06))
    elif n == "Grigio": pr_cloth(m, (0.09, 0.1, 0.11), (0.035, 0.04, 0.045), 180.0)
    elif n == "Peli": pr_hair(m)
    else: proc(m)

# ---------------------------------------------------------------- RAGNO
def sp_thorax():
    ell((0, 0.12, 0.0), (0.28, 0.4, 0.2), "chit", 0.012, 6, 1, u=20, v=12)
    ell((0, 0.08, 0.07), (0.2, 0.3, 0.12), "plate", 0.01, 7, 2, u=18, v=10)
    ell((0, 0.05, 0.17), (0.02, 0.07, 0.025), "black")                       # fovea
    for k in range(6):                                                         # tubercoli dorsali
        ell((((k % 2) - 0.5) * 0.12, 0.2 - k * 0.07, 0.17 - abs(k - 2.5) * 0.012), (0.035, 0.035, 0.03), "chit", 0.004, 8, k, u=8, v=6)
    for i in range(4):                                                         # anche (coxae)
        for sx in (-1, 1):
            ell((sx * 0.24, 0.3 - 0.17 * i, 0.0), (0.11, 0.09, 0.095), "chit", 0.006, 8, i, u=10, v=8)
    for i in range(12):                                                        # spine marginali
        a = -1.4 + i * 0.25
        for sx in (-1, 1):
            if i % 2 == 0:
                cone((sx * 0.27 * math.cos(a * 0.9), 0.12 + 0.3 * math.sin(a), 0.1), (sx * 0.3 * math.cos(a * 0.9), 0.12 + 0.34 * math.sin(a), 0.2), 0.016, 0.0, "plate", 5)
    bristles(90, lambda i: (V((math.sin(i * 2.4) * 0.2, -0.06 + math.cos(i * 1.7) * 0.2, 0.15)), V((math.sin(i * 2.4) * 0.5, -0.3, 1))), "hair", 0.07, 0.007)

def sp_abd():
    ell((0, 0, 0), (0.31, 0.64, 0.27), "chit", 0.02, 4, 3, u=22, v=14)
    for k in range(7):                                                          # segmenti rilevati
        y = -0.5 + k * 0.15
        s = math.sqrt(max(0.0, 1 - (y / 0.64) ** 2))
        ell((0, y, 0.0), (0.315 * s, 0.045, 0.275 * s), "plate", 0.004, 6, k, u=18, v=6)
    for i in range(5):                                                          # disegno dorsale a chevron scuri
        ell((0, 0.28 - i * 0.17, 0.255 - i * 0.012), (0.17 - i * 0.02, 0.05, 0.03), "plate", 0.005, 6, 7 + i, u=12, v=6)
    for sx in (-1, 1):                                                          # strisce chiare laterali
        ell((sx * 0.2, 0.0, 0.12), (0.03, 0.46, 0.12), "pale", 0.006, 5, 3, u=8, v=12)
    for sx in (-1, 1):                                                          # filiere
        cone((sx * 0.07, -0.5, -0.05), (sx * 0.08, -0.68, -0.08), 0.06, 0.02, "plate", 8)
    bristles(230, lambda i: (V((math.sin(i * 2.4) * 0.26 * (0.6 + 0.4 * math.cos(i)), 0.55 * math.sin(i * 1.3), 0.22 + math.cos(i * 1.3) * 0.08)), V((math.sin(i * 2.4) * 0.6, math.sin(i) * 0.3 - 0.4, 1))), "hair", 0.13, 0.006)

def sp_head():
    ell((0, 0, 0), (0.16, 0.12, 0.12), "chit", 0.006, 7, 5, u=16, v=10)
    for row in range(2):                                                        # nicchie degli otto occhi
        for col in range(4):
            ell(((col - 1.5) * 0.045, 0.095 + row * 0.004, 0.07 + row * 0.03), (0.03, 0.024, 0.03), "black", 0.0, 1, 0, u=10, v=8)
    for sx in (-1, 1):
        ell((sx * 0.06, 0.1, -0.05), (0.055, 0.065, 0.075), "chit", 0.004, 8, 6, u=12, v=8)   # base dei cheliceri
        pts = [((sx * 0.1, 0.1, -0.03), (sx * 0.13, 0.19, -0.05)), ((sx * 0.13, 0.19, -0.05), (sx * 0.15, 0.27, -0.1))]
        lathe(pts[0][0], pts[0][1], [(0, 0.022), (1, 0.017)], "chit", 6)                      # pedipalpi a due segmenti
        lathe(pts[1][0], pts[1][1], [(0, 0.017), (0.7, 0.02), (1, 0.0)], "chit", 6)
        ell((sx * 0.15, 0.27, -0.1), (0.022, 0.03, 0.022), "hair", 0.006, 9, 2, u=8, v=6)
    ell((0, 0.11, -0.095), (0.07, 0.04, 0.03), "black", 0.0, 1, 0, u=10, v=6)             # bocca

def sp_fang():
    lathe((0, 0, 0.0), (0, 0.04, -0.13), [(0, 0.045), (0.5, 0.042), (1, 0.03)], "chit", 8, lump=0.002)
    lathe((0, 0.04, -0.13), (0, 0.075, -0.22), [(0, 0.03), (0.4, 0.024), (1, 0.012)], "fang", 6)
    lathe((0, 0.075, -0.22), (0, 0.14, -0.28), [(0, 0.012), (1, 0.0)], "fang", 6)

def sp_femur():
    L = 0.53    # lungo +Z (Blender) = +Y nel gioco
    lathe((0, 0, 0), (0, 0, L), [(0, 0.05), (0.07, 0.07), (0.25, 0.077), (0.6, 0.068), (0.92, 0.05), (1, 0.046)], "chit", 9, ex=1.0, ey=0.85, lump=0.004, seed=3)
    for t in (0.08, 0.52):
        ell((0, 0, L * t), (0.08, 0.07, 0.03), "plate", 0.003, 9, 1, u=10, v=6)
    ell((0, 0, L), (0.058, 0.058, 0.058), "chit", 0.0, 1, 0, u=10, v=8)
    ell((0, 0, L * 0.5), (0.074, 0.07, 0.035), "pale", 0.002, 2, 1, u=10, v=6)                  # fascia chiara a meta' femore
    bristles(40, lambda i: (V((math.cos(i * 1.9) * 0.05, math.sin(i * 1.9) * 0.045, L * (0.15 + (i % 7) * 0.1))), V((math.cos(i * 1.9), math.sin(i * 1.9), 0.5))), "hair", 0.11, 0.006)

def sp_tibia():
    L = 0.85
    ell((0, 0, 0), (0.06, 0.06, 0.06), "chit", 0.0, 1, 0, u=10, v=8)
    lathe((0, 0, 0), (0, 0, L), [(0, 0.055), (0.04, 0.062), (0.3, 0.048), (0.45, 0.046), (0.47, 0.055), (0.5, 0.042), (0.8, 0.028), (0.96, 0.016), (1, 0.0)], "chit", 8, lump=0.003, seed=7)
    lathe((0, 0, L * 0.88), (0, 0, L + 0.07), [(0, 0.016), (0.6, 0.012), (1, 0.0)], "claw", 5)
    ell((0, 0, L * 0.45), (0.055, 0.055, 0.03), "pale", 0.002, 2, 1, u=10, v=6)                  # fascia chiara sulla tibia
    bristles(60, lambda i: (V((math.cos(i * 2.1) * 0.03, math.sin(i * 2.1) * 0.03, L * (0.1 + (i % 11) * 0.075))), V((math.cos(i * 2.1), math.sin(i * 2.1), 0.4))), "hair", 0.075, 0.006)

# ---------------------------------------------------------------- EX MEMBRO MUTATO
def ex_hips():
    ell((0, 0, 0.06), (0.23, 0.16, 0.17), "grey", 0.008, 5, 11, u=16, v=10)
    ell((0, 0, 0.18), (0.2, 0.14, 0.07), "grey", 0.006, 5, 12, u=14, v=8)
    lathe((0, 0, 0.15), (0, 0, 0.21), [(0, 0.23), (1, 0.23)], "black", 20, ey=0.7)             # cintura
    box((0, 0.158, 0.18), (0.07, 0.016, 0.05), "steel", 0.004)
    for sx in (-1, 1):
        box((sx * 0.2, 0.05, 0.08), (0.08, 0.09, 0.12), "suit", 0.014)
        ell((sx * 0.13, 0, -0.02), (0.1, 0.1, 0.1), "grey", 0.004, 5, 3, u=10, v=8)             # volume dell'anca
    box((-0.19, -0.1, 0.1), (0.09, 0.05, 0.15), "black", 0.012)
    ell((0.17, 0.07, 0.03), (0.12, 0.1, 0.13), "skin", 0.025, 6, 3, u=12, v=8)                    # escrescenza
    ell((0.2, 0.13, 0.08), (0.05, 0.05, 0.05), "skin", 0.008, 6, 3, u=8, v=6)
    for sx in (-1, 1):                                                                           # tasche da cintura con patella e fibbie
        box((sx * 0.13, 0.17, 0.14), (0.08, 0.05, 0.09), "black", 0.012, seg=2)
        box((sx * 0.13, 0.196, 0.165), (0.082, 0.008, 0.04), "grey", 0.003)
        box((sx * 0.13, 0.2, 0.15), (0.016, 0.006, 0.016), "steel", 0.002)
    box((0.22, 0.02, 0.06), (0.05, 0.08, 0.2), "black", 0.012, seg=2)                              # fondina
    box((0.0, 0.16, 0.18), (0.1, 0.01, 0.05), "steel", 0.003)                                      # fibbia
    for k in range(5):
        box((-0.12 + k * 0.06, 0.158, 0.215), (0.012, 0.012, 0.04), "black", 0.002)                 # passanti
    box((-0.21, 0.05, 0.0), (0.012, 0.16, 0.2), "suit", 0.004)                                      # lembo strappato
    box((-0.12, 0.17, -0.04), (0.04, 0.006, 0.14), "suit", 0.003, rot=(0, 0.1, 0.2))

def ex_chest():
    # busto rastremato (vita stretta, torace e spalle larghe) con leggera gobba dorsale
    lathe((0, 0, -0.04), (0, 0, 0.6), [(0, 0.2), (0.15, 0.23), (0.5, 0.265), (0.8, 0.265), (0.95, 0.2), (1, 0.1)], "suit", 20, ex=1.0, ey=0.6, lump=0.006, seed=2)
    ell((0, -0.1, 0.42), (0.2, 0.12, 0.17), "suit", 0.01, 5, 4, u=14, v=8)                        # gobba
    lathe((0, 0.02, 0.5), (0, 0.04, 0.74), [(0, 0.085), (0.5, 0.06), (1, 0.06)], "skin", 10, lump=0.006, seed=9)   # collo
    ell((0, 0.03, 0.57), (0.14, 0.1, 0.06), "suit", 0.005, 5, 4, u=12, v=8)                       # trapezi
    for sx in (-1, 1):
        ell((sx * 0.31, 0, 0.5), (0.12, 0.12, 0.1), "suit", 0.008, 6, 3, u=12, v=8)               # spalle con volume
        box((sx * 0.12, 0, 0.56), (0.05, 0.3, 0.02), "black", 0.006)                                # bretelle
        box((sx * 0.12, 0.146, 0.34), (0.045, 0.012, 0.46), "black", 0.003)
    box((0, 0.147, 0.1), (0.4, 0.012, 0.05), "refl", 0.002)                                        # strisce riflettenti
    box((0, 0.147, 0.18), (0.4, 0.012, 0.028), "refl", 0.002)
    box((0, -0.147, 0.1), (0.4, 0.012, 0.05), "refl", 0.002)
    box((0.04, 0.146, 0.42), (0.3, 0.012, 0.12), "suit", 0.004)                                    # pannello per la scritta
    flatten_text("MDSC LAB", 0.052, (0.04, 0.153, 0.42), True)
    flatten_text("MDSC LAB", 0.08, (0, -0.152, 0.4), False)
    box((-0.17, 0.148, 0.3), (0.09, 0.01, 0.055), "decal", 0.002)
    box((-0.17, 0.153, 0.325), (0.09, 0.006, 0.016), "blue", 0.001)
    box((0, -0.19, 0.3), (0.34, 0.14, 0.44), "grey", 0.03, seg=2)                                   # zaino
    for sx in (-1, 1):
        lathe((sx * 0.1, -0.29, 0.08), (sx * 0.1, -0.29, 0.5), [(0, 0.06), (0.1, 0.066), (0.9, 0.066), (1, 0.05)], "steel", 12)
    lathe((0.1, -0.29, 0.5), (0.04, -0.08, 0.72), [(0, 0.014), (1, 0.014)], "black", 6)
    # strappi della tuta: pelle e tumori che sporgono sul fianco sinistro e sulla pancia
    ell((-0.2, 0.08, 0.22), (0.14, 0.1, 0.18), "skin", 0.035, 5, 8, u=14, v=8)
    ell((-0.25, 0.15, 0.3), (0.07, 0.06, 0.08), "skin", 0.012, 7, 2, u=10, v=8)
    ell((-0.22, 0.17, 0.16), (0.05, 0.05, 0.05), "skin", 0.01, 7, 4, u=8, v=6)
    ell((0.08, 0.14, 0.02), (0.1, 0.05, 0.07), "skin", 0.015, 6, 6, u=10, v=6)
    ell((0.24, -0.05, 0.4), (0.07, 0.09, 0.12), "skin", 0.02, 6, 7, u=10, v=8)
    for k in range(4):                                                                           # costole visibili dallo strappo sul fianco
        lathe((-0.3, 0.02 + k * 0.0, 0.1 + k * 0.07), (-0.2, 0.15, 0.12 + k * 0.07), [(0, 0.012), (1, 0.008)], "pale", 6)
    for k in range(3):                                                                           # tubi e fili che pendono dal colletto
        lathe((0.06 - k * 0.05, 0.1, 0.55), (0.1 - k * 0.07, 0.17, 0.34 - k * 0.04), [(0, 0.011), (1, 0.011)], "black" if k != 1 else "steel", 6)
    box((0.14, 0.152, 0.5), (0.07, 0.008, 0.1), "decal", 0.002)                                   # tesserino
    box((0.14, 0.157, 0.54), (0.07, 0.006, 0.02), "blue", 0.001)
    lathe((0.14, 0.14, 0.58), (0.05, 0.13, 0.7), [(0, 0.004), (1, 0.004)], "black", 4)             # cordino
    for k in range(5):                                                                           # strappi a lembi sul busto
        box((-0.1 + k * 0.05, 0.15, 0.05 - (k % 2) * 0.02), (0.035, 0.008, 0.06), "suit", 0.002, rot=(0, 0.2 * (k - 2), 0.3 * (k - 2)))
    for sx in (-1, 1):                                                                           # tasche del petto con cerniera
        box((sx * 0.14, 0.148, 0.46), (0.1, 0.01, 0.07), "suit", 0.004)
        box((sx * 0.14, 0.154, 0.49), (0.1, 0.006, 0.006), "steel", 0.001)

def ex_head():
    ell((0, 0, 0), (0.14, 0.155, 0.17), "skin", 0.02, 6, 21, u=20, v=14)
    ell((0.085, -0.01, 0.1), (0.1, 0.1, 0.1), "skin", 0.02, 7, 22, u=14, v=10)                   # lato destro gonfio
    ell((-0.07, 0.07, 0.02), (0.06, 0.07, 0.08), "skin", 0.015, 4, 25, u=10, v=8)                  # guancia deformata
    ell((-0.04, 0.05, -0.125), (0.1, 0.085, 0.065), "skin", 0.012, 5, 23, u=12, v=8)              # mandibola
    ell((0.08, 0.1, 0.03), (0.065, 0.045, 0.06), "black", 0.0, 1, 0, u=10, v=8)                    # orbita destra grande
    ell((-0.06, 0.125, 0.0), (0.035, 0.03, 0.03), "black", 0.0, 1, 0, u=10, v=8)                   # orbita sinistra piccola e bassa
    ell((0, 0.115, -0.06), (0.075, 0.045, 0.06), "claw", 0.0, 1, 0, u=12, v=8)                      # bocca spalancata
    ell((0, 0.1, -0.055), (0.06, 0.035, 0.045), "black", 0.0, 1, 0, u=12, v=8)
    ell((0, 0.14, -0.065), (0.04, 0.012, 0.05), "pale", 0.0, 1, 0, u=8, v=6)                        # lingua
    for k in range(11):
        a = -1.0 + k * 0.2
        L1 = 0.03 + 0.022 * abs(math.sin(k * 2.3))
        cone((math.sin(a) * 0.065, 0.135 - abs(a) * 0.03, -0.035), (math.sin(a) * 0.065, 0.14, -0.035 - L1), 0.013, 0.0, "tooth", 4)
        if k % 2 == 0:
            L2 = 0.025 + 0.025 * abs(math.cos(k * 1.7))
            cone((math.sin(a) * 0.06, 0.13 - abs(a) * 0.03, -0.115), (math.sin(a) * 0.06, 0.145, -0.115 + L2), 0.012, 0.0, "tooth", 4)
    lathe((0, -0.02, 0.06), (0, -0.02, 0.14), [(0, 0.12), (0.5, 0.125), (1, 0.09)], "grey", 20, ey=1.05)   # resti del cappuccio
    lathe((0, -0.01, 0.0), (0, -0.01, 0.025), [(0, 1.0), (1, 1.0)], "black", 20, ex=0.145, ey=0.152)      # fascia
    for k in range(7):
        cone((math.sin(k * 2.7) * 0.07, math.cos(k * 1.9) * 0.07 - 0.04, 0.15), (math.sin(k * 2.7) * 0.1, math.cos(k * 1.9) * 0.1 - 0.08, 0.24), 0.005, 0.0, "hair", 3)
    for (c, r) in (((-0.11, 0.09, 0.08), 0.03), ((0.12, 0.08, -0.02), 0.025), ((0.1, 0.12, 0.13), 0.02)):
        ell(c, (r, r, r), "skin", 0.005, 6, 9, u=8, v=6)                                           # tumori sul viso
    for sx in (-1, 1):                                                                           # orecchie
        ell((sx * 0.145, 0.0, 0.0), (0.025, 0.045, 0.06), "skin", 0.01, 6, 31 + sx, u=10, v=8)
    for k in range(6):                                                                           # vene in rilievo sulla fronte e sulla tempia
        lathe((-0.1 + k * 0.03, 0.12, 0.1 + (k % 3) * 0.02), (-0.06 + k * 0.035, 0.14, 0.06 - (k % 2) * 0.05), [(0, 0.006), (1, 0.004)], "pale", 4)
    ell((0.0, 0.14, 0.04), (0.02, 0.012, 0.02), "skin", 0.003, 6, 3, u=6, v=5)                      # naso consumato
    for k in range(4):                                                                           # ciuffi di capelli radi
        cone((-0.1 + k * 0.07, 0.0, 0.15), (-0.12 + k * 0.08, -0.06, 0.19), 0.006, 0.0, "hair", 3)

def ex_uarm():
    lathe((0, 0, 0), (0, 0, -0.5), [(0, 0.075), (0.1, 0.088), (0.55, 0.074), (1, 0.06)], "suit", 10, ex=1.0, ey=0.95, lump=0.004, seed=4)
    ell((0, 0, 0), (0.092, 0.092, 0.092), "suit", 0.0, 1, 0, u=12, v=8)
    lathe((0, 0, -0.33), (0, 0, -0.39), [(0, 0.083), (1, 0.083)], "refl", 12)
    ell((0, -0.015, -0.5), (0.075, 0.08, 0.075), "suit", 0.004, 6, 2, u=10, v=8)
    lathe((0, 0, -0.2), (0, 0, -0.26), [(0, 0.082), (1, 0.082)], "grey", 12)                         # toppa cucita
    box((0.0, 0.08, -0.4), (0.05, 0.012, 0.1), "suit", 0.003, rot=(0, 0, 0.2))                      # brandello

def ex_farm():
    lathe((0, 0, 0), (0, 0, -0.17), [(0, 0.06), (1, 0.058)], "suit", 10)
    lathe((0, 0, -0.15), (0, 0, -0.46), [(0, 0.062), (0.3, 0.074), (0.6, 0.064), (1, 0.05)], "skin", 10, ey=0.9, lump=0.008, seed=5)
    ell((0, 0, -0.56), (0.07, 0.04, 0.1), "skin", 0.006, 5, 6, u=10, v=8)
    for k, x in enumerate((-0.045, -0.015, 0.015, 0.045)):
        bx = x * 1.5
        lathe((x, 0.0, -0.62), (bx, 0.012, -0.76), [(0, 0.016), (0.5, 0.013), (1, 0.014)], "skin", 6)
        ell((bx, 0.012, -0.76), (0.016, 0.016, 0.016), "skin", 0.0, 1, 0, u=6, v=5)
        lathe((bx, 0.012, -0.76), (bx * 1.1, 0.05, -0.87), [(0, 0.013), (1, 0.009)], "skin", 6)
        lathe((bx * 1.1, 0.05, -0.87), (bx * 1.2, 0.11, -0.95), [(0, 0.011), (0.5, 0.008), (1, 0.0)], "claw", 5)
    lathe((0.055, 0.0, -0.55), (0.11, 0.05, -0.69), [(0, 0.02), (1, 0.011)], "skin", 6)
    lathe((0, 0, -0.5), (0, 0, -0.55), [(0, 0.058), (1, 0.058)], "black", 10)                        # cinturino orologio
    box((0, 0.062, -0.525), (0.05, 0.008, 0.035), "steel", 0.002)
    for k in range(5):                                                                           # vene sull'avambraccio
        lathe((-0.03 + k * 0.012, 0.05, -0.2 - k * 0.05), (-0.02 + k * 0.012, 0.06, -0.28 - k * 0.05), [(0, 0.005), (1, 0.004)], "pale", 4)

def ex_uarm_big():     # braccio destro ipertrofico, con tumori
    lathe((0, 0, 0), (0, 0, -0.5), [(0, 0.1), (0.1, 0.13), (0.55, 0.115), (1, 0.09)], "skin", 12, ex=1.0, ey=0.95, lump=0.02, seed=6)
    ell((0, 0, 0), (0.115, 0.115, 0.115), "suit", 0.0, 1, 0, u=12, v=8)
    lathe((0, 0, -0.02), (0, 0, -0.12), [(0, 0.125), (1, 0.12)], "suit", 12)                       # manica strappata
    ell((0.06, 0.05, -0.26), (0.08, 0.08, 0.1), "skin", 0.025, 5, 3, u=10, v=8)
    ell((-0.07, -0.06, -0.34), (0.06, 0.06, 0.07), "skin", 0.02, 6, 4, u=10, v=8)
    ell((0.0, 0.09, -0.42), (0.05, 0.05, 0.05), "skin", 0.01, 7, 5, u=8, v=6)
    ell((0, -0.02, -0.5), (0.1, 0.1, 0.09), "skin", 0.015, 6, 2, u=10, v=8)
    for k in range(5):                                                                           # vene gonfie
        lathe((-0.05 + k * 0.025, 0.1, -0.1 - k * 0.07), (-0.03 + k * 0.025, 0.12, -0.24 - k * 0.06), [(0, 0.01), (1, 0.007)], "pale", 5)

def ex_farm_big():
    lathe((0, 0, 0), (0, 0, -0.46), [(0, 0.09), (0.3, 0.115), (0.65, 0.095), (1, 0.07)], "skin", 12, ey=0.9, lump=0.02, seed=8)
    ell((0.05, 0.06, -0.2), (0.06, 0.06, 0.08), "skin", 0.02, 5, 3, u=10, v=8)
    ell((0, 0, -0.58), (0.1, 0.055, 0.12), "skin", 0.01, 5, 6, u=12, v=8)
    for k, x in enumerate((-0.06, -0.02, 0.02, 0.06)):
        bx = x * 1.6
        lathe((x, 0.0, -0.66), (bx, 0.015, -0.82), [(0, 0.02), (1, 0.017)], "skin", 6)
        lathe((bx, 0.015, -0.82), (bx * 1.1, 0.06, -0.97), [(0, 0.017), (1, 0.011)], "skin", 6)
        lathe((bx * 1.1, 0.06, -0.97), (bx * 1.2, 0.13, -1.08), [(0, 0.014), (0.5, 0.01), (1, 0.0)], "claw", 5)
    lathe((0.08, 0.0, -0.6), (0.15, 0.06, -0.78), [(0, 0.026), (1, 0.014)], "skin", 6)
    for k in range(6):
        lathe((-0.07 + k * 0.025, 0.08, -0.1 - k * 0.05), (-0.04 + k * 0.025, 0.11, -0.22 - k * 0.05), [(0, 0.011), (1, 0.008)], "pale", 5)

def ex_thigh():
    lathe((0, 0, 0), (0, 0, -0.5), [(0, 0.105), (0.15, 0.115), (0.7, 0.085), (1, 0.08)], "grey", 10)
    box((0.1, 0.0, -0.22), (0.05, 0.12, 0.14), "grey", 0.012)
    box((0.126, 0.0, -0.22), (0.006, 0.1, 0.03), "refl", 0.001)
    ell((0.04, 0.07, -0.12), (0.06, 0.05, 0.08), "skin", 0.012, 6, 5, u=8, v=6)                    # pelle esposta da uno strappo
    box((0.0, 0.1, -0.12), (0.13, 0.03, 0.12), "grey", 0.012)                                       # tasca cargo con patella
    box((0.0, 0.118, -0.07), (0.14, 0.012, 0.04), "black", 0.004)
    lathe((0, 0, -0.44), (0, 0, -0.5), [(0, 0.086), (1, 0.086)], "black", 12)                       # ginocchiera
    for k in range(3):
        box((-0.04 + k * 0.04, 0.0, -0.46), (0.012, 0.19, 0.03), "refl" if k == 1 else "black", 0.002)

def ex_shin():
    lathe((0, 0, 0), (0, 0, -0.32), [(0, 0.082), (0.5, 0.068), (1, 0.06)], "grey", 10)
    ell((0, 0.065, -0.01), (0.08, 0.05, 0.075), "black", 0.0, 1, 0, u=10, v=8)
    lathe((0, 0, -0.26), (0, 0, -0.34), [(0, 0.082), (1, 0.082)], "black", 12)
    box((0, 0.07, -0.36), (0.14, 0.3, 0.09), "black", 0.03, seg=2)
    box((0, 0.07, -0.395), (0.15, 0.31, 0.03), "rubber", 0.01)
    box((0, 0.0, -0.3), (0.13, 0.02, 0.012), "refl", 0.002)
    for k in range(4):                                                                           # lacci e occhielli
        box((0, 0.145, -0.31 + k * 0.012), (0.05, 0.004, 0.004), "pale", 0.001, rot=(0, 0, 0.3))
    for k in range(5):                                                                           # battistrada della suola
        box((0, 0.07 + 0.05 * (k - 2), -0.4), (0.16, 0.02, 0.012), "black", 0.002)
    box((0, 0.17, -0.36), (0.1, 0.05, 0.09), "rubber", 0.02)                                         # puntale rinforzato

globals()["fn_" + PART]() if ("fn_" + PART) in globals() else None
{"spider_thorax": sp_thorax, "spider_abd": sp_abd, "spider_head": sp_head, "spider_fang": sp_fang,
 "spider_femur": sp_femur, "spider_tibia": sp_tibia,
 "ex_hips": ex_hips, "ex_chest": ex_chest, "ex_head": ex_head, "ex_uarm": ex_uarm, "ex_farm": ex_farm,
 "ex_thigh": ex_thigh, "ex_uarm_big": ex_uarm_big, "ex_farm_big": ex_farm_big, "ex_shin": ex_shin}[PART]()
exec(compile(open(os.path.join(_D, "_mdsc_tail.py")).read(), "tail", "exec"), globals())
