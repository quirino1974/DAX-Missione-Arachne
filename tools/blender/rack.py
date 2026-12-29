"""Armadio server del data center (riga 350/336): scocca nera con montanti, 12 unita' frontali con feritoie, maniglie, LED verdi/ambra/rossi, ventole nel pannello posteriore, fascio di cavi,
targhetta. 3 varianti (rack_server_0..2) con LED diversi. Fronte verso -Y di Blender (+Z Godot). Misure 0.62 x 0.95 x 2.1 m. blender --background --python tools/blender/rack.py"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
def mat(n, c, r, m, em=None, es=0.0):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if em:
        b.inputs["Emission Color"].default_value = (*em, 1); b.inputs["Emission Strength"].default_value = es
    return x
SP = [("frame", (0.025, 0.025, 0.03), 0.5, 0.6), ("panel", (0.17, 0.18, 0.18), 0.45, 0.7), ("slot", (0.005, 0.005, 0.006), 0.8, 0.1), ("handle", (0.45, 0.45, 0.47), 0.3, 0.9),
      ("green", (0.0, 0.0, 0.0), 0.5, 0.0, (0.1, 1.0, 0.25), 3.0), ("amber", (0.0, 0.0, 0.0), 0.5, 0.0, (1.0, 0.55, 0.05), 3.0), ("red", (0.0, 0.0, 0.0), 0.5, 0.0, (1.0, 0.08, 0.05), 3.0),
      ("cable", (0.01, 0.01, 0.012), 0.7, 0.1), ("label", (0.8, 0.78, 0.65), 0.9, 0.0), ("yellow", (0.7, 0.5, 0.04), 0.5, 0.3)]
K = {s[0]: i for i, s in enumerate(SP)}
def build(variant):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rnd = random.Random(40 + variant)
    bm = bmesh.new()
    def box(c, s, k):
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r["verts"]: v.co = Vector((v.co.x*s[0]+c[0], v.co.y*s[1]+c[1], v.co.z*s[2]+c[2]))
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
    def cyl(c, rad, ln, k, seg=12):
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=ln)
        rot = Matrix.Rotation(math.pi/2, 4, 'X')
        for v in r["verts"]: v.co = rot @ v.co + Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
    W, D, H = 0.62, 0.95, 2.1
    # scocca: montanti, pannelli laterali, tetto, base
    for sx in (-1, 1):
        for sy in (-1, 1): box((sx*(W/2-0.025), sy*(D/2-0.025), H/2), (0.05, 0.05, H), "frame")
        box((sx*(W/2-0.005), 0, H/2), (0.01, D-0.1, H-0.1), "frame")
    box((0, 0, H-0.02), (W, D, 0.04), "frame"); box((0, 0, 0.04), (W, D, 0.08), "frame")
    box((0, D/2-0.01, H/2), (W-0.08, 0.02, H-0.12), "frame")      # fondo
    # 12 unita'
    z = 0.16
    for u in range(12):
        h = 0.14 if rnd.random() < 0.7 else 0.28
        if z + h > H - 0.12: break
        box((0, -D/2+0.02, z + h/2), (W-0.1, 0.03, h-0.02), "panel")
        for k in range(6 if h < 0.2 else 12):                        # feritoie
            box((-0.12 + (k % 6) * 0.028, -D/2+0.0, z + 0.04 + (k // 6) * 0.05), (0.014, 0.012, 0.025), "slot")
        for k in range(rnd.randint(1, 3)):                            # LED
            col = rnd.choices(["green", "amber", "red"], [0.65, 0.25, 0.10])[0]
            box((0.14 + k * 0.03, -D/2-0.006, z + h/2), (0.012, 0.008, 0.012), col)
        box((-0.22, -D/2-0.012, z + h/2), (0.03, 0.02, h*0.6), "handle")
        box((0.2, -D/2-0.012, z + h - 0.05), (0.06, 0.004, 0.02), "label")
        z += h
    # porta posteriore con ventole e fascio di cavi
    for fx in (-0.14, 0.14):
        for fz in (0.5, 1.2, 1.7):
            cyl((fx, D/2+0.012, fz), 0.055, 0.02, "slot", 14)
    #i cavi erano cilindri orizzontali lunghi 1,5 m che uscivano 0,8 m dal retro dell'armadio (barre nere che sporgono): ora salgono verticali a ridosso della porta, con fascette
    for k in range(5):
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.016, radius2=0.016, depth=1.5)
        for v in r["verts"]: v.co = v.co + Vector((-0.18 + k * 0.09, D/2+0.028, 0.95))
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K["cable"]
    for cz in (0.4, 0.95, 1.5):
        box((0, D/2+0.028, cz), (0.46, 0.045, 0.03), "frame")
    # fascia gialla e targhetta in alto
    box((0, -D/2-0.004, H-0.1), (W-0.08, 0.006, 0.05), "yellow")
    me = bpy.data.meshes.new("rack"); bm.to_mesh(me); bm.free()
    for s in SP: me.materials.append(mat(*s))
    o = bpy.data.objects.new("rack", me); bpy.context.scene.collection.objects.link(o)
    for ob in bpy.data.objects: ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "rack_server_%d.glb" % variant), export_format='GLB', export_apply=True)
    print("RACK", variant)
for v in range(3): build(v)
