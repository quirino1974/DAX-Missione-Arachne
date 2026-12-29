# Fessura nella roccia (rifatta): parete di roccia a strati e scaglie con bordo frastagliato, spaccatura con una gola
# profonda (pareti che rientrano e si scuriscono, fondo nero con un bagliore verde), massi spigolosi ai lati e sopra, fili di seta.
# Uso: blender -b --python rock_fissure.py -- <uscita.glb>      Fronte +Y (= -Z nel gioco), su +Z, origine ai piedi al centro (x -1.85..1.85, z 0..3.7).
# Materiali: Roccia (PBR procedurale albedo/normal/ORM, colore di vertice = ombreggiatura), Vuoto (nero con emissione verde), Seta.
# Ingombro: nessuna collisione; a terra i massi stanno a |x| >= 0.75 (il corridoio dei ragni resta libero) e sporgono al massimo 0.6 dal muro.
import bpy, bmesh, math, sys, random
import numpy as np
from mathutils import Vector, noise as mnoise
OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "rock_fissure.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)
V = Vector
random.seed(11)

def _field(n, k0, seed, p=2.0):
    rg = np.random.RandomState(seed)
    F = np.fft.fft2(rg.normal(size=(n, n)))
    fx = np.fft.fftfreq(n)[:, None] * n; fy = np.fft.fftfreq(n)[None, :] * n
    F *= 1.0 / (1.0 + (np.sqrt(fx * fx + fy * fy) / k0) ** p); F[0, 0] = 0
    r = np.real(np.fft.ifft2(F)); return (r - r.min()) / (r.max() - r.min() + 1e-9)
def fbm(n, seed, k0=4.0, octs=4):
    out = np.zeros((n, n)); amp = 1.0; tot = 0.0
    for o in range(octs):
        out += amp * _field(n, k0 * 2 ** o, seed + o * 17); tot += amp; amp *= 0.55
    out /= tot; return (out - out.min()) / (out.max() - out.min() + 1e-9)
def nrm(h, k):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    l = np.sqrt(gx * gx + gy * gy + 1.0)
    return np.stack([-gx / l * 0.5 + 0.5, gy / l * 0.5 + 0.5, 1 / l * 0.5 + 0.5, np.ones_like(h)], -1)
def img(name, a, cs="sRGB"):
    n = a.shape[0]; im = bpy.data.images.new(name, n, n, alpha=False); im.colorspace_settings.name = cs
    if a.shape[-1] == 3: a = np.concatenate([a, np.ones((n, n, 1))], -1)
    im.pixels.foreach_set(np.clip(a, 0, 1).astype(np.float32).ravel()); im.pack(); return im

# ---- texture: strati ondulati, crepe sottili, grana
N = 512
yy, xx = np.mgrid[0:N, 0:N] / N
warp = fbm(N, 4, 3, 4)
layer = np.sin((yy * 11 + 1.1 * warp) * 2 * math.pi)
edge = np.clip(1 - np.abs(layer) * 5.0, 0, 1)                       # giunti fra gli strati
b = fbm(N, 3, 4, 6)
grain = fbm(N, 40, 21, 3)
cr = np.clip(1 - np.abs(fbm(N, 7, 7, 3) - 0.5) * 38, 0, 1)         # crepe
tone = 0.5 + 0.5 * np.sin((yy * 4 + 0.7 * warp) * 2 * math.pi)
alb = (np.array([0.40, 0.27, 0.17]) * (1 - tone[..., None]) + np.array([0.29, 0.235, 0.19]) * tone[..., None])
alb = alb * (0.68 + 0.62 * b[..., None]) * (0.86 + 0.28 * grain[..., None]) * (1 - 0.55 * cr[..., None]) * (1 - 0.4 * edge[..., None])
h = b * 0.8 + grain * 0.22 - cr * 0.35 - edge * 0.3 + 0.12 * layer
rough = np.clip(0.82 + 0.25 * (grain - 0.5) - 0.12 * b, 0.45, 1.0)

def pbr(name, alb, h, rough, k):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes["Principled BSDF"]
    ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = img(name + "_albedo", alb)
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img(name + "_normal", nrm(h, k * N / 256), "Non-Color")
    to = nt.nodes.new("ShaderNodeTexImage"); to.image = img(name + "_orm", np.stack([np.ones_like(rough), rough, np.zeros_like(rough)], -1), "Non-Color")
    nm = nt.nodes.new("ShaderNodeNormalMap"); sp = nt.nodes.new("ShaderNodeSeparateColor")
    vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
    mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs["Factor"].default_value = 1.0
    nt.links.new(ta.outputs["Color"], mx.inputs["A"]); nt.links.new(vc.outputs["Color"], mx.inputs["B"])
    nt.links.new(mx.outputs["Result"], bs.inputs["Base Color"]); nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"]); nt.links.new(to.outputs["Color"], sp.inputs["Color"])
    nt.links.new(sp.outputs["Green"], bs.inputs["Roughness"]); nt.links.new(sp.outputs["Blue"], bs.inputs["Metallic"])
    return m
def flat(name, c, r, emit=None, es=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b2 = m.node_tree.nodes["Principled BSDF"]
    b2.inputs["Base Color"].default_value = (*c, 1); b2.inputs["Roughness"].default_value = r
    if emit:
        b2.inputs["Emission Color"].default_value = (*emit, 1); b2.inputs["Emission Strength"].default_value = es
    return m
MROCK = pbr("Roccia", alb, h, rough, 6.0)
MVOID = flat("Vuoto", (0.0, 0.0, 0.0), 1.0, (0.05, 0.4, 0.07), 0.12)
MSILK = flat("Seta", (0.42, 0.42, 0.38), 0.7)

bm = bmesh.new()
uvl = bm.loops.layers.uv.new("UVMap")
col = bm.loops.layers.float_color.new("Col")
def face(vs, mat, shades):
    try:
        f = bm.faces.new(vs)
    except ValueError:
        return None
    f.material_index = mat; f.smooth = False
    f.normal_update()
    n = f.normal
    for i, l in enumerate(f.loops):
        p = l.vert.co
        if abs(n.y) >= max(abs(n.x), abs(n.z)): uv = (p.x, p.z)
        elif abs(n.x) >= abs(n.z): uv = (p.y + p.x * 0.3, p.z)
        else: uv = (p.x, p.y + p.z * 0.3)
        l[uvl].uv = (uv[0] * 0.62, uv[1] * 0.62)
        s = shades[i]; l[col] = (s, s, s, 1.0)
    return f

# ---- parete con spaccatura: le colonne seguono il profilo della crepa (bordo netto, non a gradini)
H = 3.7; W = 1.85
BACK = -0.85                                        # il muro vero e' 0.75 m dietro l'origine: i bordi della roccia rientrano fin li'
def xc(z): return 0.12 * math.sin(z * 2.1) + 0.06 * math.sin(z * 6.3 + 1.0) + 0.05 * mnoise.noise(V((0.3, z * 5.0, 7.0)))
def sw(z):
    t = z / 2.6
    if t >= 1.0: return 0.0
    return max(0.0, 0.58 * (1.0 - t) ** 0.65 * (1.0 + 0.45 * mnoise.noise(V((z * 4.3, 1.7, 0.2)))))
def facet(x, z):
    # scaglie angolari: un piano inclinato per cella di Voronoi, schiacciata in verticale (strati)
    p = V((x * 2.1, 0.0, z * 3.6))
    d, pts = mnoise.voronoi(p)
    c = pts[0]
    r1 = mnoise.noise(c * 3.17 + V((5.1, 0.0, 0.0))); r2 = mnoise.noise(c * 2.71 + V((0.0, 9.2, 0.0))); r3 = mnoise.noise(c * 4.03 + V((0.0, 0.0, 3.3)))
    return 0.17 * r1 + 0.10 * r2 * (p.x - c.x) + 0.11 * r3 * (p.z - c.z), min(1.0, (d[1] - d[0]) * 4.0)
def fall_at(x, z):
    ex = (W - abs(x) + 0.55 * mnoise.noise(V((x * 1.3, 3.0, z * 1.7)))) / 0.75
    ez = (H - z + 0.55 * mnoise.noise(V((x * 1.6, 5.0, 2.0)))) / 0.75
    f = max(0.0, min(1.0, min(ex, ez))); return f * f * (3 - 2 * f)
def wall(x, z):
    fc, crease = facet(x, z)
    ledge = 0.07 * ((z * 2.6 + 0.6 * mnoise.noise(V((x * 1.1, 2.0, z)))) % 1.0)      # cenge: ogni strato sporge un poco sul precedente
    base = 0.27 + fc + ledge + 0.05 * mnoise.noise(V((x * 8, 1.0, z * 8)))
    fall = fall_at(x, z)
    y = BACK + (base - BACK) * fall
    d = abs(x - xc(z)) - sw(z)
    if z < 2.7:
        y += 0.17 * math.exp(-max(d, 0.0) * 6.0) * fall * (1.0 if z < 2.6 else 0.4)      # labbra sporgenti
    shade = (0.62 + 0.38 * crease) * (0.85 + 0.3 * max(0.0, min(1.0, fc * 3 + 0.5)))
    return max(min(y, 0.62), BACK), min(shade, 1.0), fall

NOUT, NZ = 30, 62
GOLA = [-1.0, -0.86, -0.66, -0.45, -0.24, 0.0, 0.24, 0.45, 0.66, 0.86, 1.0]
rows = []
for j in range(NZ + 1):
    z = H * j / NZ
    c, s = xc(z), sw(z)
    row = []
    for i in range(NOUT + 1):                       # sinistra: da -W al bordo
        x = -W + (c - s + W) * (1.0 - (1.0 - i / NOUT) ** 1.5)
        row.append((x, z, -1.0 if i == NOUT else None))
    for u in GOLA[1:-1]:
        row.append((c + u * s, z, u))
    for i in range(NOUT + 1):                       # destra: dal bordo a +W
        x = c + s + (W - c - s) * (i / NOUT) ** 1.5
        row.append((x, z, 1.0 if i == 0 else None))
    out = []
    for k, (x, z0, u) in enumerate(row):
        border = k == 0 or k == len(row) - 1 or j == 0 or j == NZ
        jx = 0.0 if (u is not None or border or abs(x - c) < s + 0.05) else 0.025 * mnoise.noise(V((x * 9, z0 * 9, 0.0)))
        jz = 0.0 if (j == 0 or j == NZ) else 0.022 * mnoise.noise(V((x * 7, z0 * 7, 4.0)))
        y, shade, fall = wall(x, z0)
        deep = False
        if u is not None and s > 0.02 and abs(u) < 1.0:
            ye = wall(c + (s if u > 0 else -s), z0)[0]
            a = abs(u)
            y = -0.55 + (ye + 0.55) * a ** 2.0 + 0.035 * mnoise.noise(V((u * 4, z0 * 6, 2.0))) * a
            shade = 0.015 + 0.5 * a ** 4
            deep = a < 0.3
        elif u is not None and s > 0.02:
            shade = 1.0                             # spigolo vivo del bordo
        out.append((bm.verts.new((x + jx, y, z0 + jz)), shade, fall, deep or (u is not None and abs(u) < 0.3)))
    rows.append(out)
for j in range(NZ):
    a, b2 = rows[j], rows[j + 1]
    for k in range(len(a) - 1):
        q = [a[k], a[k + 1], b2[k + 1], b2[k]]
        if all(p[2] <= 0.0 for p in q):             # fuori dalla sagoma frastagliata: niente rettangolo
            continue
        opened = sw(H * j / NZ) > 0.02
        void = opened and all(p[3] for p in q)
        for tri in (((0, 1, 2), (0, 2, 3)) if (j + k) % 2 else ((0, 1, 3), (1, 2, 3))):
            pts = [q[t] for t in tri]
            if len({tuple(round(c_, 3) for c_ in p[0].co) for p in pts}) < 3:
                continue
            face([p[0] for p in pts], 1 if void else 0, [p[1] for p in pts])
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.001)

# ---- massi spigolosi (icosfera deformata e tagliata da piani)
def boulder(cx, cy, cz, sx, sy, sz, seed, shade=1.0):
    rg = random.Random(seed)
    tmp = bmesh.new()
    bmesh.ops.create_icosphere(tmp, subdivisions=2, radius=1.0)
    cuts = [(V((rg.uniform(-1, 1), rg.uniform(-1, 1), rg.uniform(-0.6, 1))).normalized(), rg.uniform(0.52, 0.75)) for _ in range(7)]
    for v in tmp.verts:
        p = v.co.copy()
        p *= 1.0 + 0.33 * mnoise.noise(p * 1.7 + V((seed, 0, 0)))
        for n, d in cuts:
            e = p.dot(n) - d
            if e > 0: p -= n * e
        v.co = V((p.x * sx + cx, min(0.6, max(BACK, p.y * sy * (2.6 if p.y < 0 else 1.0) + cy)), max(0.0, p.z * sz + cz)))
    tmp.verts.index_update()
    new = [bm.verts.new(v.co) for v in tmp.verts]
    for f in tmp.faces:
        zs = [v.co.z for v in f.verts]
        s = shade * (0.55 + 0.45 * max(0.0, min(1.0, (sum(zs) / len(zs) - (cz - sz)) / (1.4 * sz)))) * rg.uniform(0.85, 1.0)
        face([new[v.index] for v in f.verts], 0, [s] * len(f.verts))
    tmp.free()
# (cx, sporgenza, cz, semiassi x/y/z): ai piedi, ai lati e sopra la spaccatura
for i, d in enumerate([
    (-1.42, 0.22, 0.22, 0.46, 0.36, 0.40), (1.38, 0.20, 0.28, 0.42, 0.38, 0.48), (-1.68, 0.02, 0.62, 0.40, 0.30, 0.55),
    (1.66, 0.02, 0.20, 0.36, 0.32, 0.34), (-1.12, 0.30, 0.09, 0.24, 0.26, 0.18), (1.05, 0.34, 0.07, 0.18, 0.20, 0.13),
    (-1.05, 0.24, 1.35, 0.34, 0.24, 0.42), (1.08, 0.22, 1.75, 0.38, 0.26, 0.34), (-0.55, 0.22, 2.62, 0.55, 0.26, 0.28),
    (0.48, 0.20, 2.85, 0.50, 0.24, 0.33), (1.55, 0.14, 1.05, 0.30, 0.24, 0.50), (-1.45, 0.08, 2.10, 0.36, 0.24, 0.44),
    (0.02, 0.14, 3.20, 0.46, 0.20, 0.26)]):
    boulder(*d, 40 + i)
# schegge a terra, ai lati del corridoio dei ragni
for k in range(16):
    side = -1 if k % 2 else 1
    r = random.uniform(0.035, 0.085)
    boulder(side * random.uniform(0.85, 1.6), random.uniform(0.3, 0.5), r * 0.5, r * 1.4, r, r * 0.8, 100 + k, 0.85)

# ---- fili di seta tra le labbra e verso terra
def lip(z, side):
    x = xc(z) + side * sw(z)
    return V((x, wall(x, z)[0] + 0.012, z))
def strand(a, bb, r, bow):
    pts = [a.lerp(bb, t / 4) + V(bow) * math.sin(math.pi * t / 4) for t in range(5)]
    rings = []
    for p in pts:
        rings.append([bm.verts.new(p + V((math.cos(2 * math.pi * j / 3) * r, 0, math.sin(2 * math.pi * j / 3) * r))) for j in range(3)])
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for j in range(3):
            face([r0[j], r0[(j + 1) % 3], r1[(j + 1) % 3], r1[j]], 2, [1.0] * 4)
for k in range(4):
    z0 = 0.5 + 0.48 * k
    strand(lip(z0, -1), lip(min(z0 + 0.14 * math.sin(k * 2.3), 2.3), 1), 0.0028, (0, 0.03, -0.06))
for k in range(2):
    zz = 0.55 + 0.55 * k
    strand(lip(zz, -1), V((xc(zz) - 0.75 - 0.12 * k, 0.45, 0.02)), 0.0035, (0, 0.05, 0))

me = bpy.data.meshes.new("Fessura"); bm.to_mesh(me); bm.free()
for m in (MROCK, MVOID, MSILK): me.materials.append(m)
me.color_attributes.active_color_index = 0
ob = bpy.data.objects.new("Fessura", me); bpy.context.scene.collection.objects.link(ob)
print("TRIANGOLI", sum(len(p.vertices) - 2 for p in me.polygons))
bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=True, export_yup=True, export_vertex_color="MATERIAL", export_all_vertex_colors=False)
print("EXPORT", OUT)
