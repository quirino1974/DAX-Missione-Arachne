"""Sostegni di legno delle gallerie (voce 35): tronchi scortecciati e travi squadrate con l'ascia, con crepe, nodi e testate con gli anelli,
un cuneo e una piastra di ferro bullonata. Pezzi "unitari": lunghezza 1 (asse Z di Blender = Y di Godot) e sezione 1x1, scalati nel gioco
(scripts/level/timber.gd). Il colore dei vertici porta venatura, crepe e nodi; la texture del legno e' quella del gioco.
UV: U attorno alla sezione (metri per 0,2 m di diametro), V lungo il pezzo 0..1; V >= 2 = testata (non si allunga).
Uso: blender -b -P tools/blender/mine_timbers.py"""
import bpy, math, os, random
from mathutils import Vector

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "models", "props", "mine_timber.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)

def material(name, col, rough, metal):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1.0); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    return m
WOOD = material("wood", (0.3, 0.19, 0.1), 0.9, 0.0)
IRON = material("iron", (0.25, 0.15, 0.09), 0.7, 0.4)

def obj(name, verts, faces, uvs, cols, mat, smooth_angle=35.0):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    uvl = me.uv_layers.new(name="UVMap")
    ca = me.color_attributes.new(name="Col", type='FLOAT_COLOR', domain='CORNER')
    for p in me.polygons:
        for k, li in enumerate(p.loop_indices):
            uvl.data[li].uv = (uvs[p.index][k][0], 1.0 - uvs[p.index][k][1])      # il glTF rovescia V: cosi' in Godot arriva quella voluta
            ca.data[li].color = (*cols[p.index][k], 1.0)
    me.materials.append(mat)
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(smooth_angle))
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    return o

def timber(name, seed, square):
    rng = random.Random(seed)
    NS, NR = 14, 10
    zs = [-0.5 + r / NR for r in range(NR + 1)]
    cracks = [(rng.randrange(NS), rng.uniform(-0.5, 0.2), rng.uniform(0.25, 0.75), rng.uniform(0.07, 0.15)) for _ in range(5)]      # lato, inizio, lunghezza, profondita'
    knots = [(rng.uniform(0, math.tau), rng.uniform(-0.42, 0.42), rng.uniform(0.6, 1.0)) for _ in range(4)]
    peel = [(rng.uniform(0, math.tau), rng.uniform(-0.5, 0.5), rng.uniform(0.5, 1.1), rng.uniform(0.1, 0.3)) for _ in range(5)]   # chiazze di corteccia rimasta
    stripe = [rng.uniform(0.82, 1.08) for _ in range(NS)]
    ph = [rng.uniform(0, math.tau) for _ in range(4)]
    P, C = [], []
    for r, z in enumerate(zs):
        ring, cring = [], []
        end = r == 0 or r == NR
        for s in range(NS):
            a = math.tau * s / NS
            ca, sa = math.cos(a), math.sin(a)
            n = 7.0 if square else 2.0
            rad = 0.5 / (abs(ca) ** n + abs(sa) ** n) ** (1.0 / n)
            if square:
                rad *= 0.93
                rad *= 1.0 + 0.035 * math.sin(z * 34 + ph[0] + s * 2.3) * rng.uniform(0.3, 1.0)      # colpi d'ascia
            else:
                rad *= 1.0 + 0.045 * math.sin(a * 3 + ph[1] + z * 4) + 0.03 * math.sin(z * 19 + ph[2] + a * 2)
                for k in range(4):                                                              # quattro facce spianate
                    d = math.cos(a - (ph[3] + k * math.pi / 2))
                    if d > 0.9: rad *= 1.0 - (d - 0.9) * 0.55
            col = stripe[s] * rng.uniform(0.92, 1.05)
            tint = [1.0, 0.98, 0.95]
            for (cs, z0, ln, dp) in cracks:
                if s == cs and z0 < z < z0 + ln:
                    f = math.sin((z - z0) / ln * math.pi)
                    rad -= dp * f; col *= 1.0 - 0.75 * min(1.0, f * 1.6)
            for (ka, kz, ks) in knots:
                da = math.atan2(math.sin(a - ka), math.cos(a - ka))
                d = math.hypot(da / 0.45, (z - kz) / 0.06)
                if d < 1.0:
                    rad += 0.045 * ks * (1.0 - d); col *= 0.4 + 0.5 * d
            for (pa, pz, pw, pl) in peel:
                da = math.atan2(math.sin(a - pa), math.cos(a - pa))
                if abs(da) < pw and abs(z - pz) < pl and not square:
                    rad += 0.025; col *= 0.6; tint = [1.0, 0.9, 0.8]
            if end:
                rad *= 0.9 + rng.uniform(-0.03, 0.02)          # spigolo smussato della testata
            zz = z + (rng.uniform(-0.006, 0.006) if end else rng.uniform(-0.012, 0.012))
            ring.append((ca * rad, sa * rad, zz))
            cring.append((col * tint[0], col * tint[1], col * tint[2]))
        P.append(ring); C.append(cring)
    verts = [v for ring in P for v in ring]
    faces, uvs, cols = [], [], []
    du = 0.65 / NS
    for r in range(NR):
        for s in range(NS):
            t = (s + 1) % NS
            faces.append((r * NS + s, r * NS + t, (r + 1) * NS + t, (r + 1) * NS + s))
            uvs.append([(s * du, r / NR), ((s + 1) * du, r / NR), ((s + 1) * du, (r + 1) / NR), (s * du, (r + 1) / NR)])
            cols.append([C[r][s], C[r][t], C[r + 1][t], C[r + 1][s]])
    # testate con due giri di anelli (chiaro/scuro) e il midollo
    for r, sign in ((0, -1), (NR, 1)):
        rings = [[r * NS + s for s in range(NS)]]
        cr = [[tuple(c * 0.7 for c in C[r][s]) for s in range(NS)]]
        for k, shade in ((0.72, 1.05), (0.45, 0.62), (0.2, 0.95)):
            base = len(verts)
            for s in range(NS):
                v = P[r][s]
                verts.append((v[0] * k, v[1] * k, sign * 0.5 + sign * rng.uniform(-0.002, 0.004)))
            rings.append([base + s for s in range(NS)])
            cr.append([(shade, shade * 0.9, shade * 0.76)] * NS)
        centre = len(verts); verts.append((0.0, 0.0, sign * 0.5))
        def uv(i): return (verts[i][0] * 0.2 + 0.3, 2.3 + verts[i][1] * 0.2)
        for k in range(len(rings) - 1):
            for s in range(NS):
                t = (s + 1) % NS
                f = [rings[k][s], rings[k][t], rings[k + 1][t], rings[k + 1][s]]
                c = [cr[k][s], cr[k][t], cr[k + 1][t], cr[k + 1][s]]
                if sign < 0: f.reverse(); c.reverse()
                faces.append(tuple(f)); uvs.append([uv(i) for i in f]); cols.append(c)
        for s in range(NS):
            t = (s + 1) % NS
            f = [rings[-1][s], rings[-1][t], centre]
            c = [cr[-1][s], cr[-1][t], (0.3, 0.22, 0.16)]
            if sign < 0: f.reverse(); c.reverse()
            faces.append(tuple(f)); uvs.append([uv(i) for i in f]); cols.append(c)
    obj(name, verts, faces, uvs, cols, WOOD)

def prism(name, profile, y0, y1, mat, col, extra=None):
    """estrude lungo Y il profilo (x, z) antiorario; extra = altri solidi (verts, faces) da unire"""
    n = len(profile)
    verts = [(x, y0, z) for x, z in profile] + [(x, y1, z) for x, z in profile]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, i + n, j + n, j))
    for (v2, f2) in (extra or []):
        base = len(verts); verts += v2; faces += [tuple(base + i for i in f) for f in f2]
    uvs = [[(verts[i][0] * 2 + 0.3, verts[i][2] + 2.5) for i in f] for f in faces]
    cols = [[col] * len(f) for f in faces]
    obj(name, verts, faces, uvs, cols, mat, 30.0)

def bolt(x, z, r, y0, y1, n=6):
    v = [(x + r * math.cos(math.tau * i / n), y0, z + r * math.sin(math.tau * i / n)) for i in range(n)]
    v += [(x + r * 0.8 * math.cos(math.tau * i / n), y1, z + r * 0.8 * math.sin(math.tau * i / n)) for i in range(n)]
    f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    f += [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    return (v, f)

for i in range(3): timber("log_%d" % i, 11 + i, False)
for i in range(2): timber("sq_%d" % i, 41 + i, True)
# cuneo unitario: base larga in basso, punta in alto (spessore 1)
prism("wedge", [(-0.5, -0.5), (0.5, -0.5), (0.18, 0.5), (-0.18, 0.5)], -0.4, 0.4, WOOD, (0.7, 0.62, 0.52))
# piastra di ferro a misura vera (0,1 x 0,27 m), angoli smussati e quattro bulloni; faccia verso -Y
prism("strap", [(-0.035, -0.135), (0.035, -0.135), (0.05, -0.12), (0.05, 0.12), (0.035, 0.135), (-0.035, 0.135), (-0.05, 0.12), (-0.05, -0.12)],
      -0.006, 0.006, IRON, (1.0, 0.95, 0.9), [bolt(x, z, 0.014, -0.02, -0.006) for x in (-0.022, 0.022) for z in (-0.09, 0.09)])
for o in bpy.data.objects:      # normali verso l'esterno
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_vertex_color='ACTIVE', export_all_vertex_colors=True)
print("EXPORT", OUT, {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects})
