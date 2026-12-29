"""Paesaggio dell'uscita della base (voce 173): rocce stratificate, mesa dell'orizzonte, cespugli secchi e ciuffi d'erba gialla. Tutto nostro, procedurale, colori sui vertici.
Uso: blender -b --python tools/blender/exit_landscape.py [-- out=DIR]
Uscita (default assets/models/props): exit_rock_a/b/c.glb, exit_mesa_a/b.glb, exit_shrub_a/b.glb, exit_grass.glb. Anteprima: preview=PREFIX (Cycles, un'immagine d'insieme).
Origine a terra al centro, Z su (glTF: Y su). Il materiale legge l'attributo colore "Col" (diventa COLOR_0 e quindi l'albedo in Godot)."""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, noise

kv = dict(a.split("=", 1) for a in sys.argv[sys.argv.index("--") + 1:] if "=" in a) if "--" in sys.argv else {}
OUT = kv.get("out", os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props")))
bpy.ops.wm.read_factory_settings(use_empty=True)

def vc_mat(name, rough=0.95, double=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    ca = m.node_tree.nodes.new("ShaderNodeVertexColor"); ca.layer_name = "Col"
    m.node_tree.links.new(ca.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    if double: m.use_backface_culling = False
    return m

def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0); return t * t * (3 - 2 * t)

def fbm(p, o=4, s=1.0):
    return sum(noise.noise(p * s * (2 ** i)) / (2 ** i) for i in range(o))

PALETTE = [Vector((0.80, 0.66, 0.46)), Vector((0.72, 0.52, 0.34)), Vector((0.86, 0.76, 0.58)), Vector((0.62, 0.42, 0.28)), Vector((0.84, 0.72, 0.52))]

def paint(bm, fn):
    L = bm.loops.layers.color.get("Col") or bm.loops.layers.color.new("Col")
    for f in bm.faces:
        for lp in f.loops:
            c = fn(lp.vert.co, f.normal)
            lp[L] = (c[0], c[1], c[2], 1.0)

def finish(bm, name, mat):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    for p in me.polygons: p.use_smooth = False
    return o

def export(o, fname):
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, fname), export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("EXITLAND", fname, tris, "triangoli", os.path.getsize(os.path.join(OUT, fname)), "byte")

MAT = vc_mat("exit_rock"); MAT_TW = vc_mat("exit_twig", 0.9, True)

# ---------------------------------------------------------------- rocce: blocchi stratificati con terrazzi e facce nette
def rock(name, seed, size, flat, strata, subdiv=3):
    random.seed(seed); off = Vector((seed * 7.3, seed * 3.1, seed * 1.7))
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    def sp(x, e): return math.copysign(abs(x) ** e, x)
    for v in bm.verts:
        n = v.co.normalized()
        # blocco squadrato (superellissoide) con rientranze e sporgenze di roccia fratturata
        bx, by, bz = sp(n.x, 0.55), sp(n.y, 0.55), sp(n.z, 0.45)
        d = 1.0 + 0.30 * fbm(n * 1.3 + off, 3) + 0.07 * fbm(n * 6.0 + off, 2)
        x, y, z = bx * d * size[0], by * d * size[1], bz * d * size[2] * flat
        # strati: rientranza netta a ogni piano di giacitura e scalino della quota
        zz = (z / (size[2] * flat) + 1.0) * 0.5 * strata
        fz = zz - math.floor(zz)
        inset = 1.0 - 0.07 * smooth(0.0, 0.18, fz) * (1 - smooth(0.82, 1.0, fz)) * 0 - 0.08 * (1 - smooth(0.0, 0.25, fz))
        zq = (math.floor(zz) + smooth(0.0, 0.30, fz)) / strata * 2.0 - 1.0
        z = zq * size[2] * flat
        v.co = Vector((x * inset, y * inset, z))
    zmin = min(v.co.z for v in bm.verts)
    for v in bm.verts:
        v.co.z -= zmin + 0.10 * size[2]                  # seppellisco il 10 % in basso
        if v.co.z < 0.0: v.co.z = 0.0                    # base piatta appoggiata a terra
    zmax = max(v.co.z for v in bm.verts)
    def col(co, nrm):
        h = co.z / max(zmax, 1e-3)
        band = int(h * strata + 0.25 * fbm(co * 0.9 + off, 2))
        base = PALETTE[band % len(PALETTE)]
        dust = smooth(0.50, 0.9, nrm.z) * 0.45                 # polvere sulle facce rivolte in su
        k = 0.72 + 0.30 * (0.5 + 0.5 * fbm(co * 2.6 + off, 3)) - 0.30 * (1 - h) ** 2
        c = base * k
        return c.lerp(Vector((0.90, 0.80, 0.62)), dust)
    paint(bm, col)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finish(bm, name, MAT)

# ---------------------------------------------------------------- mesa dell'orizzonte: cima piatta, pareti a gradoni lungo un profilo ondulato
def mesa(name, seed, length, depth, height):
    random.seed(seed); off = Vector((seed * 5.1, seed * 2.3, 0.0))
    bm = bmesh.new()
    nx, ny = 40, 10
    grid = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            u = i / nx; w = j / ny
            x = (u - 0.5) * length
            # profilo: la mesa sale ripida ai lati, cima piatta con lievi ondulazioni, versante a scarpata verso di noi (y negativo)
            edge = smooth(0.0, 0.10, u) * smooth(0.0, 0.10, 1 - u)
            wprof = smooth(0.0, 0.55, w)
            ridge = 0.5 + 0.5 * fbm(Vector((u * 6.0, seed, 0)) , 3)
            top = height * (0.8 + 0.2 * ridge)
            z = top * edge * wprof
            z = round(z / (height / 7.0)) * (height / 7.0) * 0.55 + z * 0.45        # gradoni
            y = (w - 0.5) * depth + 20.0 * (1 - wprof) * (1 - edge)
            z = max(z, 0.0)
            v = bm.verts.new((x + 6.0 * fbm(Vector((u * 9, w * 3, seed)), 2), y, z))
            row.append(v)
        grid.append(row)
    for j in range(ny):
        for i in range(nx):
            try: bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
            except ValueError: pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    def col(co, nrm):
        h = co.z / height
        band = int(h * 9 + 0.8 * fbm(Vector((co.x * 0.02, co.y * 0.02, co.z * 0.05)), 2))
        base = PALETTE[band % len(PALETTE)]
        haze = smooth(0.0, 1.0, 0.5)                          # la foschia e' nel fog di Godot
        return base * (0.62 + 0.36 * h) * (0.82 + 0.18 * (0.5 + 0.5 * fbm(co * 0.05, 3)))
    paint(bm, col)
    return finish(bm, name, MAT)

# ---------------------------------------------------------------- cespuglio secco: rami che si piegano, ramoscelli, qualche foglia ingiallita
def shrub(name, seed, radius, height, nbr):
    random.seed(seed)
    bm = bmesh.new()
    def strip(p0, p1, w0, w1, c0, c1):
        d = (p1 - p0); side = d.cross(Vector((0, 0, 1)))
        if side.length < 1e-4: side = Vector((1, 0, 0))
        side.normalize()
        a = bm.verts.new(p0 - side * w0); b = bm.verts.new(p0 + side * w0); c = bm.verts.new(p1 + side * w1); e = bm.verts.new(p1 - side * w1)
        f = bm.faces.new((a, b, c, e)); return f
    L = bm.loops.layers.color.new("Col")
    def branch(p, d, length, w, depth):
        segs = 4; pts = [p]; cur = p; dd = d.copy()
        for s in range(segs):
            dd = (dd + Vector((random.uniform(-0.25, 0.25), random.uniform(-0.25, 0.25), random.uniform(-0.05, 0.2)))).normalized()
            cur = cur + dd * (length / segs); pts.append(cur)
        for s in range(segs):
            f = strip(pts[s], pts[s + 1], w * (1 - s / segs), w * (1 - (s + 1) / segs), 0, 0)
            k = 0.28 + 0.12 * random.random()
            for lp in f.loops: lp[L] = (k * 1.2, k * 1.0, k * 0.75, 1.0)
        if depth > 0:
            for q in range(2 + depth):
                i = random.randint(1, segs - 1)
                nd = (dd + Vector((random.uniform(-0.9, 0.9), random.uniform(-0.9, 0.9), random.uniform(-0.1, 0.5)))).normalized()
                branch(pts[i], nd, length * 0.55, w * 0.6, depth - 1)
        else:
            # foglioline secche in punta
            for q in range(3):
                cc = pts[-1] + Vector((random.uniform(-0.04, 0.04), random.uniform(-0.04, 0.04), random.uniform(-0.02, 0.05)))
                ang = random.uniform(0, math.tau); ax = Vector((math.cos(ang), math.sin(ang), 0)) * 0.05
                f = bm.faces.new((bm.verts.new(cc - ax), bm.verts.new(cc + ax), bm.verts.new(cc + ax * 0.2 + Vector((0, 0, 0.11)))))
                k = random.choice(((0.55, 0.45, 0.2), (0.45, 0.4, 0.22), (0.38, 0.34, 0.2)))
                for lp in f.loops: lp[L] = (k[0], k[1], k[2], 1.0)
    for i in range(nbr):
        a = i / nbr * math.tau + random.uniform(-0.3, 0.3)
        d = Vector((math.cos(a) * 0.8, math.sin(a) * 0.8, random.uniform(0.9, 1.8))).normalized()
        branch(Vector((random.uniform(-0.03, 0.03), random.uniform(-0.03, 0.03), 0.0)), d, height * random.uniform(0.7, 1.05), 0.014, 1)
    return finish(bm, name, MAT_TW)

# ---------------------------------------------------------------- ciuffo d'erba gialla
def grass(name, seed, blades=18, h=0.5):
    random.seed(seed); bm = bmesh.new(); L = bm.loops.layers.color.new("Col")
    for i in range(blades):
        a = random.uniform(0, math.tau); r = random.uniform(0, 0.08)
        base = Vector((math.cos(a) * r, math.sin(a) * r, 0))
        lean = Vector((math.cos(a), math.sin(a), 0)) * random.uniform(0.05, 0.28)
        hh = h * random.uniform(0.55, 1.0); w = 0.012
        side = Vector((-math.sin(a), math.cos(a), 0)) * w
        tip = base + lean + Vector((0, 0, hh)); mid = base + lean * 0.35 + Vector((0, 0, hh * 0.55))
        v = [bm.verts.new(base - side), bm.verts.new(base + side), bm.verts.new(mid - side * 0.7), bm.verts.new(mid + side * 0.7), bm.verts.new(tip)]
        fs = [bm.faces.new((v[0], v[1], v[3], v[2])), bm.faces.new((v[2], v[3], v[4]))]
        k = random.choice(((0.62, 0.52, 0.28), (0.55, 0.47, 0.25), (0.7, 0.6, 0.34)))
        for f in fs:
            for lp in f.loops:
                z = lp.vert.co.z / hh; kk = 0.55 + 0.45 * min(z * 1.4, 1.0)
                lp[L] = (k[0] * kk, k[1] * kk, k[2] * kk, 1.0)
    return finish(bm, name, MAT_TW)

def cliff(name, seed):
    """affioramento grande (dev FP): come le rocce ma con suddivisione in piu', creste e fessure verticali, perche' si vede da vicino e in grande"""
    o = rock(name, seed, (1.6, 1.3, 1.3), 1.0, 7, subdiv=4)
    off = Vector((seed * 1.9, seed * 4.7, 0.0))
    for v in o.data.vertices:
        r = Vector((v.co.x, v.co.y, 0.0))
        if r.length < 1e-4: continue
        ridge = 1.0 - abs(noise.noise(Vector((v.co.x * 2.1, v.co.y * 2.1, v.co.z * 0.35)) + off))      # creste verticali
        k = 1.0 - 0.16 * smooth(0.80, 1.0, ridge) + 0.09 * fbm(v.co * 2.4 + off, 3)
        lump = 1.0 + 0.42 * noise.noise(Vector((v.co.x * 0.75, v.co.y * 0.75, v.co.z * 0.6)) + off * 2.0)      # massa irregolare, non un blocco
        rast = 1.0 - 0.22 * smooth(0.45, 2.4, v.co.z)                                                            # si stringe verso la cima
        v.co.x *= k * lump * rast; v.co.y *= k * lump * rast
        v.co.z *= 1.0 + 0.30 * noise.noise(Vector((v.co.x * 0.9, v.co.y * 0.9, 3.7)) + off)                      # cresta a quote diverse
    o.data.update()
    return o

objs = [("exit_cliff.glb", cliff("exit_cliff", 21)), ("exit_rock_a.glb", rock("exit_rock_a", 3, (1.6, 1.2, 1.1), 0.9, 5)), ("exit_rock_b.glb", rock("exit_rock_b", 8, (1.0, 1.5, 0.9), 1.0, 4)),
        ("exit_rock_c.glb", rock("exit_rock_c", 13, (2.4, 1.8, 1.4), 0.75, 6)),
        ("exit_mesa_a.glb", mesa("exit_mesa_a", 2, 220.0, 60.0, 38.0)), ("exit_mesa_b.glb", mesa("exit_mesa_b", 5, 160.0, 50.0, 55.0)),
        ("exit_shrub_a.glb", shrub("exit_shrub_a", 4, 0.6, 0.85, 9)), ("exit_shrub_b.glb", shrub("exit_shrub_b", 9, 0.5, 0.6, 7)),
        ("exit_grass.glb", grass("exit_grass", 6))]
os.makedirs(OUT, exist_ok=True)
for fn, o in objs:
    export(o, fn)
if kv.get("preview"):
    sc = bpy.context.scene
    place = {"exit_rock_a": (-4, 0), "exit_rock_b": (-1, 0), "exit_rock_c": (3, 0), "exit_shrub_a": (-4, 3.5), "exit_shrub_b": (-2, 3.5), "exit_grass": (0, 3.5)}
    for o in bpy.data.objects:
        if o.name in place: o.location = (place[o.name][0], place[o.name][1], 0)
        else: o.hide_render = True
    sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.device = "CPU"
    sc.render.resolution_x, sc.render.resolution_y = 1400, 700
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.6, 0.72, 0.9, 1)
    sun = bpy.data.lights.new("s", "SUN"); sun.energy = 4.0; so = bpy.data.objects.new("s", sun); sc.collection.objects.link(so); so.rotation_euler = (0.8, 0.2, 0.6)
    cam = bpy.data.cameras.new("c"); cam.lens = 38; co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
    co.location = (0.5, -12.0, 5.5); co.rotation_euler = (Vector((0, 0.5, 0.5)) - co.location).to_track_quat("-Z", "Y").to_euler()
    gm = bpy.data.objects.new("ground", bpy.data.meshes.new("g")); bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=2, y_segments=2, size=20); bm.to_mesh(gm.data); sc.collection.objects.link(gm)
    gmat = bpy.data.materials.new("gm"); gmat.use_nodes = True; gmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.55, 0.42, 0.28, 1); gm.data.materials.append(gmat)
    sc.render.filepath = kv["preview"] + "_pezzi.png"; bpy.ops.render.render(write_still=True)
