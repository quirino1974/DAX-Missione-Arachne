"""Arredi di stazione (righe 339, 350): panchina con doghe e fianchi in ghisa, cestino a pedale con coperchio, estintore con manichetta e supporto, distributore di biglietti,
orologio a muro con numeri, tabellone con cornice. Fronte verso -Y di Blender (+Z in Godot). Origine a terra, schiena contro la parete dietro (+Y).
blender --background --python tools/blender/station_set.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
def mat(n, c, r=0.6, m=0.0, e=None, es=1.0):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if e:
        b.inputs["Emission Color"].default_value = (*e, 1); b.inputs["Emission Strength"].default_value = es
    return x
SPEC = [("wood", (0.3, 0.17, 0.08), 0.7, 0.0), ("cast", (0.07, 0.07, 0.075), 0.5, 0.7), ("steel", (0.6, 0.6, 0.62), 0.3, 1.0), ("red", (0.65, 0.05, 0.04), 0.4, 0.2),
        ("olive", (0.22, 0.28, 0.2), 0.5, 0.3), ("white", (0.85, 0.85, 0.82), 0.5, 0.1), ("black", (0.03, 0.03, 0.035), 0.5, 0.2), ("screen", (0.2, 0.7, 0.35), 0.3, 0.0, (0.3, 1.0, 0.5), 2.0),
        ("yellow", (0.9, 0.7, 0.08), 0.5, 0.2), ("rubber", (0.02, 0.02, 0.02), 0.9, 0.0)]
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
    def cyl(c, r0, h, k, axis='Z', seg=14, r1=None):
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
    print("ST", name, os.path.getsize(os.path.join(BASE, name + ".glb")))
def bench(box, cyl):
    for sx in (-0.82, 0.82):
        box((sx, 0.0, 0.22), (0.05, 0.5, 0.44), "cast", 0.006)               # fianchi in ghisa
        box((sx, 0.2, 0.62), (0.05, 0.06, 0.45), "cast", 0.006)
        box((sx, -0.1, 0.45), (0.07, 0.4, 0.03), "cast")
    for k in range(4):
        box((0, -0.14 + k * 0.09, 0.455), (1.7, 0.075, 0.035), "wood", 0.006)   # doghe del sedile
    for k in range(3):
        box((0, 0.2, 0.62 + k * 0.1), (1.7, 0.03, 0.08), "wood", 0.005)          # doghe dello schienale
    for sx in (-0.82, 0.82):
        for sy in (-0.15, 0.05):
            cyl((sx + 0.0, sy, 0.0), 0.02, 0.02, "steel", 'Z', 8)                # piedini / bulloni
    box((0.55, -0.12, 0.47), (0.25, 0.012, 0.012), "steel")                      # targhetta
def bin_(box, cyl):
    cyl((0, 0, 0.4), 0.22, 0.8, "olive", 'Z', 18, 0.2)
    cyl((0, 0, 0.82), 0.235, 0.04, "cast", 'Z', 18)                              # coperchio
    cyl((0, 0, 0.86), 0.12, 0.03, "cast", 'Z', 14, 0.1)
    box((0, -0.19, 0.5), (0.2, 0.03, 0.14), "black", 0.01)                       # apertura
    for k in range(3): cyl((0, 0, 0.2 + k * 0.25), 0.225, 0.015, "cast", 'Z', 18)   # cerchi
    box((0.0, -0.16, 0.06), (0.14, 0.14, 0.03), "cast")                          # pedale
def ext(box, cyl):
    box((0, 0.0, 0.55), (0.28, 0.02, 0.9), "steel")                              # piastra a muro
    cyl((0, -0.1, 0.5), 0.085, 0.5, "red", 'Z', 16)                              # bombola
    cyl((0, -0.1, 0.77), 0.07, 0.06, "red", 'Z', 14, 0.04)
    cyl((0, -0.1, 0.82), 0.025, 0.06, "cast", 'Z', 8)
    box((0, -0.16, 0.78), (0.1, 0.03, 0.025), "cast")                            # leva
    cyl((0.07, -0.1, 0.45), 0.012, 0.6, "black", 'Z', 6)                         # manichetta
    box((0, -0.1, 0.45), (0.2, 0.03, 0.03), "yellow")                            # fascia
    box((0, -0.1, 0.3), (0.12, 0.002, 0.1), "white")                             # etichetta
    for z in (0.3, 0.65): box((0, -0.04, z), (0.2, 0.05, 0.03), "steel")         # staffe
def ticket(box, cyl):
    box((0, 0.0, 0.95), (0.7, 0.5, 1.9), "olive", 0.02)
    box((0, -0.255, 1.5), (0.4, 0.015, 0.3), "screen")
    box((0, -0.255, 1.05), (0.34, 0.02, 0.06), "black")                           # fessura
    box((0.18, -0.26, 1.25), (0.08, 0.03, 0.12), "cast")
    for k in range(6): box((-0.12 + (k % 3) * 0.12, -0.262, 1.3 - (k // 3) * 0.1), (0.07, 0.015, 0.07), "yellow", 0.004)   # tasti
    box((0, -0.26, 0.6), (0.3, 0.03, 0.14), "black")                              # vano biglietti
    box((0, -0.256, 1.78), (0.5, 0.01, 0.08), "yellow")
def clock(box, cyl):
    cyl((0, -0.02, 0.0), 0.4, 0.06, "white", 'Y', 28)
    cyl((0, -0.045, 0.0), 0.43, 0.04, "black", 'Y', 28)
    cyl((0, -0.07, 0.0), 0.03, 0.03, "cast", 'Y', 10)
    box((0.08, -0.066, 0.1), (0.035, 0.012, 0.3), "black", 0.003, -0.5)
    box((-0.1, -0.066, 0.02), (0.025, 0.012, 0.24), "black", 0.003, 1.2)
    for k in range(12):
        a = k * math.tau / 12
        box((math.sin(a) * 0.34, -0.066, math.cos(a) * 0.34), (0.025, 0.01, 0.07 if k % 3 == 0 else 0.04), "black", 0.002, -a)
def board(box, cyl):
    box((0, 0.0, 0.0), (3.2, 0.1, 1.1), "black", 0.01)
    box((0, -0.055, 0.0), (3.0, 0.01, 0.9), "cast")
    for k in range(4): box((0, -0.062, 0.34 - k * 0.22), (2.9, 0.005, 0.015), "steel")
    for sx in (-1.4, 1.4): box((sx, 0.0, 0.62), (0.03, 0.03, 0.5), "steel")
build("bench_station", bench); build("bin_station", bin_); build("extinguisher", ext)
build("ticket_machine", ticket); build("wall_clock", clock); build("departure_board", board)
