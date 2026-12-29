# Sentinella russa: droide cingolato della base Lenin. Modello e texture nostri.
# Uso: blender -b -P tools/blender/sentinel.py -- assets/models/creatures/sentinel.glb
# Coordinate qui sotto: x destra, y avanti (diventa -Z in Godot), z in alto. Nodi: corpo, testa (ruota), occhio, spia (colori cambiati dal gioco).
import bpy, math, random, sys
import numpy as np
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(22)


def paint_tex(name, base, rust=(0.23, 0.10, 0.04), size=512, amount=0.12):
    """vernice militare consumata: toni diversi, macchie di ruggine, graffi chiari"""
    rng = np.random.default_rng(22 + len(name))
    def noise(cell):
        g = rng.random((cell + 2, cell + 2))
        t = np.linspace(0, cell, size, endpoint=False)
        i = t.astype(int); f = t - i; f = f * f * (3 - 2 * f)
        a = g[i][:, i] * (1 - f) + g[i][:, i + 1] * f
        b = g[i + 1][:, i] * (1 - f) + g[i + 1][:, i + 1] * f
        return a * (1 - f[:, None]) + b * f[:, None]
    n = 0.55 * noise(6) + 0.3 * noise(24) + 0.15 * noise(96)
    rgb = np.array(base)[None, None, :] * (0.75 + 0.5 * n[:, :, None])
    r = np.clip((0.6 * noise(12) + 0.4 * noise(64) - (0.72 - amount)) * 9.0, 0, 1)[:, :, None]
    rgb = rgb * (1 - r) + np.array(rust)[None, None, :] * (0.7 + 0.6 * noise(128)[:, :, None]) * r
    for _ in range(90):
        x, y = rng.integers(0, size, 2); ln = rng.integers(6, 40); dx = rng.uniform(-1, 1)
        for k in range(ln):
            rgb[(y + k) % size, int(x + dx * k) % size] = (0.38, 0.39, 0.36)
    img = bpy.data.images.new(name, size, size, alpha=True)
    img.pixels = np.dstack([np.clip(rgb, 0, 1), np.ones((size, size))]).astype(np.float32).ravel()
    img.pack()
    return img


def mat(name, col, rough=0.6, metal=0.4, img=None, emit=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if img:
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = img
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    if emit:
        b.inputs["Emission Color"].default_value = (*col, 1.0)
        b.inputs["Emission Strength"].default_value = emit
    return m


M = {
    "green": mat("Vernice", (0.16, 0.19, 0.11), 0.55, 0.45, paint_tex("sent_vernice", (0.19, 0.23, 0.14))),
    "dark": mat("Ferro", (0.05, 0.05, 0.055), 0.5, 0.7, paint_tex("sent_ferro", (0.09, 0.09, 0.095), amount=0.08)),
    "steel": mat("Acciaio", (0.35, 0.35, 0.34), 0.35, 0.9),
    "rubber": mat("Gomma", (0.015, 0.015, 0.015), 0.9, 0.0),
    "red": mat("Rosso", (0.45, 0.02, 0.015), 0.5, 0.2),
    "white": mat("Bianco", (0.72, 0.70, 0.62), 0.6, 0.1),
    "yellow": mat("Giallo", (0.75, 0.48, 0.02), 0.5, 0.2),
    "eye": mat("Occhio", (1.0, 0.45, 0.02), 0.2, 0.0, emit=3.0),
    "lamp": mat("Spia", (1.0, 0.16, 0.02), 0.3, 0.0, emit=2.0),
}
GROUPS = {}


def keep(o, group, key, bevel=0.0):
    o.data.materials.clear(); o.data.materials.append(M[key])
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel:
        md = o.modifiers.new("b", "BEVEL"); md.width = bevel; md.segments = 1
        bpy.ops.object.modifier_apply(modifier=md.name)
    GROUPS.setdefault(group, []).append(o)
    return o


def box(g, c, s, key, bevel=0.012, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot)
    o = bpy.context.object; o.scale = s
    return keep(o, g, key, min(bevel, min(s) * 0.3) if min(s) > 0.03 else 0.0)


def cyl(g, c, r, h, key, axis="z", n=14, bevel=0.0):
    rot = {"z": (0, 0, 0), "x": (0, math.pi / 2, 0), "y": (math.pi / 2, 0, 0)}[axis]
    bpy.ops.mesh.primitive_cylinder_add(vertices=n, radius=r, depth=h, location=c, rotation=rot)
    return keep(bpy.context.object, g, key, min(bevel, r * 0.3, h * 0.3))


def tube(g, pts, r, key):
    cu = bpy.data.curves.new("t", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = 1; cu.resolution_u = 5
    sp = cu.splines.new("BEZIER"); sp.bezier_points.add(len(pts) - 1)
    for p, co in zip(sp.bezier_points, pts):
        p.co = co; p.handle_left_type = p.handle_right_type = "AUTO"
    o = bpy.data.objects.new("t", cu); bpy.context.scene.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    return keep(bpy.context.object, g, key)


def text(g, s, c, size, key, facing):
    cu = bpy.data.curves.new("x", "FONT"); cu.body = s; cu.size = size; cu.align_x = "CENTER"; cu.align_y = "CENTER"; cu.extrude = 0.003; cu.resolution_u = 2
    o = bpy.data.objects.new("x", cu); bpy.context.scene.collection.objects.link(o)
    o.location = c
    o.rotation_euler = (math.pi / 2, 0, {"front": math.pi, "right": math.pi / 2, "left": -math.pi / 2, "back": 0.0}[facing])
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    return keep(bpy.context.object, g, key)


def star(g, c, r, key, facing):
    pts = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.4
        pts.append((math.cos(a) * rr, 0.0, math.sin(a) * rr))
    me = bpy.data.meshes.new("s")
    me.from_pydata([(c[0] + p[0], c[1], c[2] + p[2]) for p in pts], [], [list(range(10))[::-1] if facing == "front" else list(range(10))])
    o = bpy.data.objects.new("s", me); bpy.context.scene.collection.objects.link(o)
    return keep(o, g, key)


# ---------------- cingoli: cinghia, pattini, ruote con mozzo, parafanghi
for sx in (-1, 1):
    x = sx * 0.27
    path = []
    for k in range(9): path.append((-0.28 + 0.07 * k, 0.015))
    for k in range(1, 9):
        a = -math.pi / 2 + math.pi * k / 9; path.append((0.28 + 0.125 * math.cos(a), 0.14 + 0.125 * math.sin(a)))
    for k in range(9): path.append((0.28 - 0.07 * k, 0.265))
    for k in range(1, 9):
        a = math.pi / 2 + math.pi * k / 9; path.append((-0.28 + 0.125 * math.cos(a), 0.14 + 0.125 * math.sin(a)))
    for i, (y, z) in enumerate(path):
        y2, z2 = path[(i + 1) % len(path)]
        ang = math.atan2(z2 - z, y2 - y)
        box("corpo", (x, (y + y2) / 2, (z + z2) / 2), (0.15, math.hypot(y2 - y, z2 - z) * 1.05, 0.022), "rubber", 0.004, (ang, 0, 0))
        box("corpo", (x, (y + y2) / 2 + math.sin(ang) * 0.016, (z + z2) / 2 - math.cos(ang) * 0.016), (0.16, 0.028, 0.016), "dark", 0.003, (ang, 0, 0))
    for y in (-0.28, -0.095, 0.095, 0.28):
        cyl("corpo", (x, y, 0.14), 0.105 if abs(y) > 0.2 else 0.085, 0.1, "dark", "x")
        cyl("corpo", (x + sx * 0.06, y, 0.14), 0.045, 0.03, "steel", "x", 12)
        for k in range(6):
            a = k * math.pi / 3
            cyl("corpo", (x + sx * 0.078, y + 0.025 * math.cos(a), 0.14 + 0.025 * math.sin(a)), 0.007, 0.01, "dark", "x", 6, 0.0)
    box("corpo", (x, 0.0, 0.31), (0.19, 0.74, 0.025), "green")
    box("corpo", (x, 0.39, 0.29), (0.19, 0.09, 0.022), "green", 0.008, (-0.6, 0, 0))
    box("corpo", (x, -0.39, 0.29), (0.19, 0.09, 0.022), "green", 0.008, (0.6, 0, 0))
    for k in range(6):
        box("corpo", (x + sx * 0.096, -0.25 + k * 0.1, 0.31), (0.006, 0.05, 0.026), "yellow" if k % 2 == 0 else "rubber", 0.0)

# ---------------- scafo, torace corazzato, scritte russe
box("corpo", (0, 0, 0.27), (0.34, 0.6, 0.18), "dark", 0.03)
box("corpo", (0, -0.02, 0.45), (0.42, 0.46, 0.18), "green", 0.04)
box("corpo", (0, 0.215, 0.46), (0.3, 0.02, 0.11), "green", 0.006)
text("corpo", "ОХРАНА", (0, 0.229, 0.462), 0.066, "white", "front")
for i in range(5):
    box("corpo", (-0.08 + i * 0.04, 0.305, 0.3), (0.018, 0.014, 0.08), "rubber", 0.002)
cyl("corpo", (0, -0.02, 0.6), 0.14, 0.13, "dark")
for k in range(4):
    cyl("corpo", (0, -0.02, 0.55 + k * 0.032), 0.155, 0.012, "rubber")
box("corpo", (0, 0.0, 0.85), (0.44, 0.32, 0.4), "green", 0.06)
box("corpo", (0, 0.165, 0.88), (0.34, 0.03, 0.28), "green", 0.02)
star("corpo", (-0.1, 0.183, 0.95), 0.05, "red", "front")
text("corpo", "СТРАЖ-4", (0.04, 0.183, 0.83), 0.058, "white", "front")
text("corpo", "0023-7", (0.07, 0.183, 0.96), 0.035, "white", "front")
for sx in (-1, 1):
    for z in (0.76, 1.0):
        cyl("corpo", (sx * 0.15, 0.182, z), 0.011, 0.012, "steel", "y", 8)
    for k in range(5):
        box("corpo", (sx * 0.222, -0.02, 0.76 + k * 0.035), (0.01, 0.18, 0.014), "rubber", 0.002)
    text("corpo", "№ 7", (sx * 0.228, 0.02, 0.98), 0.06, "white", "right" if sx > 0 else "left")
# zaino batterie e tubi
box("corpo", (0, -0.21, 0.85), (0.32, 0.12, 0.34), "dark", 0.02)
for sx in (-1, 1):
    cyl("corpo", (sx * 0.08, -0.285, 0.85), 0.055, 0.28, "green")
    tube("corpo", [(sx * 0.12, -0.24, 0.7), (sx * 0.19, -0.27, 0.58), (sx * 0.13, -0.18, 0.5)], 0.016, "rubber")
    tube("corpo", [(sx * 0.08, -0.28, 1.0), (sx * 0.14, -0.2, 1.1), (sx * 0.08, -0.08, 1.07)], 0.009, "red" if sx < 0 else "rubber")
# braccia: a destra il cannone a scarica (bobine), a sinistra la pinza
for sx in (-1, 1):
    cyl("corpo", (sx * 0.27, 0.0, 0.96), 0.075, 0.1, "dark", "x")
    cyl("corpo", (sx * 0.325, 0.0, 0.96), 0.045, 0.03, "steel", "x", 10)
    tube("corpo", [(sx * 0.3, 0.0, 0.94), (sx * 0.33, -0.02, 0.8), (sx * 0.32, 0.08, 0.7)], 0.035, "green")
    tube("corpo", [(sx * 0.27, -0.05, 0.99), (sx * 0.37, -0.07, 0.8), (sx * 0.34, 0.05, 0.72)], 0.008, "rubber")
box("corpo", (0.32, 0.17, 0.7), (0.12, 0.2, 0.12), "green", 0.025)
cyl("corpo", (0.32, 0.36, 0.7), 0.028, 0.22, "steel", "y")
for k in range(4):
    cyl("corpo", (0.32, 0.29 + k * 0.043, 0.7), 0.052, 0.018, "yellow" if k % 2 == 0 else "dark", "y")
for dz in (-0.028, 0.028):
    cyl("corpo", (0.32, 0.5, 0.7 + dz), 0.008, 0.09, "steel", "y", 8, 0.0)
box("corpo", (-0.32, 0.13, 0.7), (0.09, 0.12, 0.09), "dark", 0.02)
for dz in (-0.04, 0.04):
    tube("corpo", [(-0.32, 0.18, 0.7 + dz * 0.6), (-0.32, 0.25, 0.7 + dz * 1.3), (-0.32, 0.31, 0.7 + dz * 0.4)], 0.014, "steel")
# collo
cyl("corpo", (0, 0, 1.08), 0.09, 0.07, "dark")
cyl("corpo", (0, 0, 1.12), 0.11, 0.02, "steel")

# ---------------- testa (origine sul collo): cupola, visiera, occhio, antenne, lampeggiante
HZ = 1.13
box("testa", (0, 0.0, HZ + 0.1), (0.3, 0.27, 0.17), "green", 0.06)
cyl("testa", (0, -0.01, HZ + 0.19), 0.12, 0.05, "green", "z", 24, 0.02)
box("testa", (0, 0.135, HZ + 0.1), (0.22, 0.03, 0.1), "dark", 0.012)
box("testa", (0, 0.15, HZ + 0.16), (0.25, 0.07, 0.018), "green", 0.004, (-0.2, 0, 0))
cyl("testa", (0, 0.158, HZ + 0.1), 0.05, 0.03, "steel", "y", 20)
cyl("occhio", (0, 0.176, HZ + 0.1), 0.034, 0.012, "eye", "y", 20, 0.004)
for sx in (-1, 1):
    cyl("testa", (sx * 0.075, 0.155, HZ + 0.075), 0.016, 0.02, "rubber", "y", 10)
    cyl("testa", (sx * 0.165, -0.02, HZ + 0.1), 0.05, 0.04, "dark", "x")
    cyl("testa", (sx * 0.105, -0.08, HZ + 0.27), 0.006, 0.17, "steel", "z", 8, 0.0)
    cyl("testa", (sx * 0.105, -0.08, HZ + 0.36), 0.012, 0.014, "red", "z", 8, 0.0)
cyl("testa", (0, -0.02, HZ + 0.225), 0.045, 0.02, "dark")
cyl("spia", (0, -0.02, HZ + 0.257), 0.032, 0.045, "lamp", "z", 16, 0.012)
for k in range(4):
    a = math.pi / 4 + k * math.pi / 2
    cyl("testa", (0.04 * math.cos(a), -0.02 + 0.04 * math.sin(a), HZ + 0.26), 0.004, 0.06, "steel", "z", 6, 0.0)


def join(name, origin):
    bpy.ops.object.select_all(action="DESELECT")
    objs = GROUPS[name]
    for o in objs:
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
        else:
            o.data.uv_layers[0].name = "UVMap"
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.object; o.name = name; o.data.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=0.8)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.scene.cursor.location = origin
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    return o


body = join("corpo", (0, 0, 0))
head = join("testa", (0, 0, HZ))
for n in ("occhio", "spia"):
    o = join(n, (0, 0, HZ))
    o.parent = head
    o.matrix_parent_inverse.identity()
    o.location = (0, 0, 0)
tris = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)
print("SENTINELLA triangoli", tris)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_apply=True, export_image_format="JPEG", export_image_quality=85)
