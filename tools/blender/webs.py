"""Libreria di ragnatele proprie (riga 319): fili veri (nastri sottili) con ventre pendente, esportati in GLB.
blender --background --python tools/blender/webs.py
Modelli: web_corner (ventaglio d'angolo), web_orb (tela circolare), web_net (tenda tra due bordi), web_strands (filamenti)."""
import bpy, bmesh, math, random, os
from mathutils import Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props")
random.seed(1992)

def ribbon(bm, pts, w):
    """nastro di larghezza w lungo una spezzata (due facce incrociate per leggerlo da ogni lato)"""
    for off in ((0, 0, 1), (1, 0, 0)):
        o = Vector(off) * (w * 0.5)
        prev = None
        for p in pts:
            a = bm.verts.new(p - o)
            b = bm.verts.new(p + o)
            if prev:
                try:
                    bm.faces.new((prev[0], prev[1], b, a))
                except ValueError:
                    pass
            prev = (a, b)

def sag(p, amount):
    return Vector((p.x, p.y - amount, p.z))

def make(name, builder):
    me = bpy.data.meshes.new(name)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    bm = bmesh.new()
    builder(bm)
    bm.to_mesh(me)
    bm.free()
    mat = bpy.data.materials.new("web")
    mat.diffuse_color = (0.92, 0.92, 0.9, 0.7)
    ob.data.materials.append(mat)
    return ob

def fan(bm, ang0, ang1, radials, rings, radius, w, plane):
    w = w * 2.6
    """ventaglio nel piano (x,y) o (x,z): raggi e anelli con ventre"""
    pts = {}
    for i in range(radials):
        a = ang0 + (ang1 - ang0) * i / (radials - 1)
        line = []
        for k in range(1, 9):
            r = radius * k / 8.0 * (0.9 + 0.1 * random.random())
            p = Vector((math.cos(a) * r, math.sin(a) * r, 0.0))
            p.z = -0.04 * math.sin(math.pi * k / 8.0) * radius
            line.append(p)
        ribbon(bm, [Vector((0, 0, 0))] + line, w)
        pts[i] = line
    for k in range(1, rings + 1):
        idx = min(7, int(k * 8 / (rings + 1)))
        for i in range(radials - 1):
            a = pts[i][idx]
            b = pts[i + 1][idx]
            mid = (a + b) * 0.5
            mid.z -= 0.03 * radius
            mid = mid * (0.93)
            ribbon(bm, [a, mid, b], w * 0.7)

def corner(bm):
    fan(bm, 0.0, math.pi / 2.0, 7, 5, 0.8, 0.006, "xy")
    ribbon(bm, [Vector((0, 0, 0)), Vector((0.1, -0.4, 0.02)), Vector((0.05, -0.8, 0.0))], 0.005)     # filo pendente

def orb(bm):
    fan(bm, 0.0, math.tau * 0.97, 14, 7, 0.55, 0.005, "xy")
    ribbon(bm, [Vector((0, 0.55, 0)), Vector((0.02, 1.1, 0.0))], 0.006)

def net(bm):
    n = 9
    rows = 6
    grid = [[None] * n for _ in range(rows)]
    for j in range(rows):
        for i in range(n):
            x = -0.6 + 1.2 * i / (n - 1)
            z = 0.5 * j / (rows - 1)
            y = -0.12 * math.sin(math.pi * i / (n - 1)) * (0.4 + j / rows) - 0.03 * random.random()
            # Nodi fuori squadra, altrimenti la tenda pare una grata
            jx = random.uniform(-0.055, 0.055) if 0 < i < n - 1 else 0.0
            jz = random.uniform(-0.035, 0.035) if j > 0 else 0.0
            grid[j][i] = Vector((x + jx, y, -z + jz))
    for j in range(rows):
        ribbon(bm, grid[j], 0.0045)
    for i in range(n):
        ribbon(bm, [grid[j][i] for j in range(rows)], 0.004)
    for k in range(14):      # fili di traverso
        i, j = random.randrange(n - 2), random.randrange(rows - 2)
        ribbon(bm, [grid[j][i], grid[j + random.randint(1, 2)][i + random.randint(1, 2)]], 0.003)
    for i in (1, 4, 7):
        ribbon(bm, [grid[rows - 1][i], grid[rows - 1][i] + Vector((0.02, 0, -0.06)), grid[rows - 1][i] + Vector((0.0, 0, -0.11))], 0.0035)     # filamenti corti che pendono

def strands(bm):
    base = Vector((0, 0, 0))
    for k in range(7):
        a = k / 6.0 * math.pi - math.pi / 2
        tip = Vector((math.sin(a) * 0.5, -0.1 * random.random() - 0.35, -0.9 + 0.2 * random.random()))
        mid = tip * 0.5
        mid.y -= 0.08
        ribbon(bm, [base, mid, tip], 0.011)

for nm, fn in (("web_corner", corner), ("web_orb", orb), ("web_net", net), ("web_strands", strands)):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    random.seed(len(nm))
    make(nm, fn)
    path = os.path.normpath(os.path.join(OUT, nm + ".glb"))
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_apply=True)
    print("WEB", path, os.path.getsize(path))
