"""Arredi di mensa e alloggi (riga 341): letto a castello metallico (con materasso, cuscino, coperta, scaletta, ringhiera), armadietto metallico con feritoie e lucchetto,
tavolo da mensa lungo con due panche, sedia di metallo, banco cucina industriale con cappa e pentole, frigorifero industriale, vassoio self-service con banco scaldavivande.
Tutti propri. blender --background --python tools/blender/dorm.py"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix
random.seed(3)
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
def mat(n, c, r=0.6, m=0.0):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return x
SPEC = [("metal", (0.45, 0.47, 0.5), 0.45, 0.8), ("paint_green", (0.18, 0.3, 0.2), 0.6, 0.2), ("steel", (0.65, 0.66, 0.68), 0.3, 1.0), ("wood", (0.33, 0.2, 0.1), 0.7, 0.0),
        ("mattress", (0.55, 0.52, 0.42), 0.95, 0.0), ("blanket", (0.3, 0.12, 0.1), 0.95, 0.0), ("blanket2", (0.12, 0.2, 0.35), 0.95, 0.0), ("pillow", (0.75, 0.74, 0.7), 0.95, 0.0),
        ("black", (0.03, 0.03, 0.035), 0.5, 0.3), ("white", (0.82, 0.83, 0.8), 0.5, 0.1), ("rust", (0.35, 0.16, 0.07), 0.9, 0.3), ("plastic", (0.55, 0.35, 0.12), 0.5, 0.0),
        ("brass", (0.7, 0.5, 0.15), 0.3, 1.0), ("enamel", (0.85, 0.85, 0.8), 0.25, 0.1)]
KI = {s[0]: i for i, s in enumerate(SPEC)}
def build(name, fn):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ms = [mat(*s) for s in SPEC]
    bm = bmesh.new()
    def add(r, k):
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = KI[k]
    def box(c, s, k, bev=0.0, rot=0.0):
        r = bmesh.ops.create_cube(bm, size=1.0)
        cs, sn = math.cos(rot), math.sin(rot)
        for v in r["verts"]:
            x, y, z = v.co.x*s[0], v.co.y*s[1], v.co.z*s[2]
            v.co = Vector((x*cs - y*sn + c[0], x*sn + y*cs + c[1], z + c[2]))
        add(r, k)
        if bev > 0:
            es = set(e for f in set(f for v in r["verts"] for f in v.link_faces) for e in f.edges)
            bmesh.ops.bevel(bm, geom=list(es), offset=bev, segments=2, affect='EDGES')
    def cyl(c, r0, h, k, axis='Z', seg=12, r1=None):
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r0, radius2=(r0 if r1 is None else r1), depth=h)
        rot = {'Z': Matrix.Identity(4), 'X': Matrix.Rotation(math.pi/2, 4, 'Y'), 'Y': Matrix.Rotation(math.pi/2, 4, 'X')}[axis]
        for v in r["verts"]: v.co = rot @ v.co + Vector(c)
        add(r, k)
    fn(box, cyl)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in ms: me.materials.append(m)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for ob in bpy.data.objects: ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True)
    print("DORM", name, os.path.getsize(os.path.join(BASE, name + ".glb")))

def bunk(blank):
    def f(box, cyl):
        L, W, H = 2.0, 0.9, 1.75
        for sx in (-1, 1):
            for sy in (-1, 1):
                box((sx*(L/2-0.03), sy*(W/2-0.03), H/2), (0.05, 0.05, H), "metal", 0.005)
        for z in (0.35, 1.25):
            box((0, 0, z), (L, W, 0.04), "metal", 0.004)
            for sy in (-1, 1): box((0, sy*(W/2-0.02), z+0.03), (L-0.05, 0.03, 0.06), "metal", 0.004)
            box((0.0, 0, z+0.1), (L-0.1, W-0.1, 0.12), "mattress", 0.03)
            box((0.0, 0, z+0.17), (L-0.2, W-0.2, 0.03), blank, 0.012)
            box((-L/2+0.28, 0, z+0.2), (0.4, 0.35, 0.1), "pillow", 0.04)
        for k in range(5): box((L/2-0.02, -W/2+0.01 if False else W/2-0.03, 0.35+k*0.28+0.05), (0.04, 0.03, 0.03), "metal")  # scaletta (pioli)
        for k in range(5): box((L/2-0.14, W/2-0.01, 0.35+k*0.25), (0.28, 0.02, 0.03), "steel", 0.002)
        for sz in (-1, 1): box((L/2-0.14+sz*0.14, W/2-0.01, 0.9), (0.025, 0.02, 1.0), "steel")
        box((0, W/2-0.02, 1.5), (L-0.3, 0.025, 0.2), "metal", 0.004)      # sponda alta
        box((-L/2+0.04, 0, 0.9), (0.025, W-0.1, 1.75), "paint_green") if False else None
        box((-L/2+0.005, 0, 1.55), (0.02, 0.3, 0.12), "brass")             # targhetta numero
    return f
def locker(box, cyl):
    for i in range(2):
        x = -0.2 + i * 0.4
        box((x, 0, 0.9), (0.38, 0.45, 1.8), "paint_green", 0.01)
        for k in range(5): box((x, -0.228, 1.55+k*0.04), (0.2, 0.01, 0.015), "black")     # feritoie
        for k in range(3): box((x, -0.228, 0.25+k*0.04), (0.2, 0.01, 0.015), "black")
        box((x+0.12, -0.235, 1.0), (0.025, 0.02, 0.12), "steel")
        cyl((x+0.12, -0.25, 0.88), 0.015, 0.03, "brass", 'Y', 8)               # lucchetto
        box((x, -0.231, 1.7), (0.1, 0.004, 0.05), "white")
    box((0, 0, 1.805), (0.82, 0.47, 0.02), "metal")
def mess_table(box, cyl):
    box((0, 0, 0.74), (2.6, 0.8, 0.04), "wood", 0.005)
    box((0, 0, 0.7), (2.5, 0.7, 0.04), "metal")
    for sx in (-1, 1):
        for sy in (-1, 1): box((sx*1.2, sy*0.33, 0.36), (0.05, 0.05, 0.72), "metal", 0.004)
        box((sx*1.2, 0, 0.12), (0.05, 0.7, 0.04), "metal")
    for sy in (-1, 1):
        box((0, sy*0.62, 0.45), (2.5, 0.28, 0.04), "wood", 0.005)
        for sx in (-1, 1): box((sx*1.1, sy*0.62, 0.22), (0.05, 0.25, 0.44), "metal")
    for k in range(3):  # tazze e vassoi
        cyl((-0.8+k*0.8, 0.12, 0.79), 0.05, 0.08, "enamel", 'Z', 12)
        box((-0.8+k*0.8, -0.12, 0.775), (0.35, 0.26, 0.015), "steel", 0.004)
def chair(box, cyl):
    box((0, 0, 0.45), (0.4, 0.4, 0.04), "plastic", 0.01)
    box((0, -0.19, 0.72), (0.4, 0.03, 0.5), "plastic", 0.01)
    for sx in (-1, 1):
        for sy in (-1, 1): cyl((sx*0.17, sy*0.17, 0.22), 0.012, 0.44, "metal", 'Z', 6)
def kitchen(box, cyl):
    box((0, 0, 0.45), (2.4, 0.8, 0.9), "steel", 0.01)
    box((0, 0.0, 0.92), (2.42, 0.82, 0.04), "steel", 0.006)
    for k in range(4): box((-0.9+k*0.6, -0.41, 0.5), (0.5, 0.01, 0.7), "metal"); box((-0.9+k*0.6, -0.42, 0.68), (0.2, 0.01, 0.03), "black")
    for k in range(4):
        cyl((-0.85+k*0.5, 0.1, 0.98), 0.14, 0.1, "enamel" if k % 2 else "steel", 'Z', 16)       # pentole
        cyl((-0.85+k*0.5, 0.1, 1.04), 0.145, 0.02, "steel", 'Z', 16)
        cyl((-0.85+k*0.5, 0.45, 0.9), 0.022, 0.02, "black", 'Z', 8)                              # manopole
    box((0, 0.3, 2.0), (2.2, 0.9, 0.5), "steel", 0.02)                                          # cappa
    box((0, 0.3, 2.35), (0.5, 0.5, 0.5), "steel")
    for k in range(5): cyl((-0.9+k*0.45, 0.3, 1.82), 0.08, 0.02, "black", 'Z', 8)
    for k in range(3): cyl((-0.7+k*0.7, -0.2, 1.5), 0.01, 0.4, "metal", 'Z', 4); cyl((-0.7+k*0.7, -0.2, 1.3), 0.08, 0.15, "steel", 'Z', 10, 0.05)   # mestoli appesi
def fridge(box, cyl):
    box((0, 0, 1.0), (0.9, 0.8, 2.0), "white", 0.02)
    box((0, -0.41, 1.45), (0.84, 0.02, 0.86), "metal"); box((0, -0.41, 0.5), (0.84, 0.02, 0.9), "metal")
    for z in (1.5, 0.9): box((0.35, -0.44, z), (0.03, 0.04, 0.5), "steel", 0.005)
    box((0, 0, 2.01), (0.92, 0.82, 0.03), "metal")
def counter(box, cyl):  # self-service
    box((0, 0, 0.45), (3.0, 0.8, 0.9), "metal", 0.01)
    box((0, 0.0, 0.92), (3.04, 0.84, 0.04), "steel", 0.006)
    for k in range(4):
        box((-1.05+k*0.7, 0, 0.98), (0.6, 0.55, 0.1), "steel", 0.006)   # vaschette scaldavivande
        box((-1.05+k*0.7, 0, 1.03), (0.56, 0.5, 0.02), "rust" if k % 2 else "plastic")
    box((0, -0.55, 0.78), (2.9, 0.3, 0.025), "steel")                 # scorrimano vassoi
    for sx in (-1, 1): box((sx*1.4, -0.55, 0.7), (0.03, 0.3, 0.16), "steel")
    box((0, 0.2, 1.6), (3.0, 0.03, 0.4), "glass") if "glass" in KI else None
    for sx in (-1, 1): box((sx*1.45, 0.2, 1.3), (0.03, 0.03, 0.7), "steel")
    box((0, 0.2, 1.62), (2.95, 0.4, 0.03), "steel")                   # paraspruzzi
build("bunk_a", bunk("blanket")); build("bunk_b", bunk("blanket2"))
build("locker2", locker); build("mess_table", mess_table); build("chair_m", chair)
build("kitchen_line", kitchen); build("fridge_ind", fridge); build("self_service", counter)
