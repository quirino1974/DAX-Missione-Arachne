"""Ventola gigante (riga 349) e nido di uova di ragno (righe 360/361).
fan_giant.glb: nodi Rotor (mozzo + 9 pale svergolate + cono), Housing (anello di carenatura, griglia radiale e concentrica, supporti a razza, bulloni), asse = Z di Blender (verso -Y in Godot dopo l'export: l'asse e' il +Z Blender = +Y Godot... usare la rotazione sul nodo Rotor attorno all'asse Y del glTF).
Per comodita' l'asse della ventola e' l'asse Y del glTF (Blender +Z) cioe' la ventola e' 'in piedi'; il codice la ruota di 90 gradi attorno a Z per orientarla lungo il tunnel (asse X).
egg_nest_0..3.glb: stadi 0 integro, 1 incrinato, 2 rotto, 3 vuoto: massa di tela e resina sul soffitto con 30 uova traslucide (uova a gruppi di materiali 'egg' e 'yolk'), gocce e fili verdi.
blender --background --python tools/blender/fan_nest.py"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))

def mat(name, col, rough=0.7, metal=0.0, emit=None, es=1.0, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = False
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, alpha)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Alpha"].default_value = alpha
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = es
    return m

def to_obj(bm, name, mats):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o

def prim_helpers(bm):
    def add(r, mi):
        for f in set(f for v in r["verts"] for f in v.link_faces):
            f.material_index = mi
    def box(c, s, mi, rot=0.0, axis='Z'):
        r = bmesh.ops.create_cube(bm, size=1.0)
        R = Matrix.Rotation(rot, 3, axis)
        for v in r["verts"]:
            v.co = R @ Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
        add(r, mi)
    def cyl(c, r0, r1, h, mi, seg=16, axis='Z'):
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r0, radius2=r1, depth=h)
        rot = {'Z': Matrix.Identity(4), 'X': Matrix.Rotation(math.pi / 2, 4, 'Y'), 'Y': Matrix.Rotation(math.pi / 2, 4, 'X')}[axis]
        for v in r["verts"]:
            v.co = rot @ v.co + Vector(c)
        add(r, mi)
    def sph(c, rad, mi, sc=(1, 1, 1), seg=12):
        r = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(6, seg // 2), radius=rad)
        for v in r["verts"]:
            v.co = Vector((v.co.x * sc[0], v.co.y * sc[1], v.co.z * sc[2])) + Vector(c)
        add(r, mi)
    return box, cyl, sph

def export(fn):
    for o in bpy.data.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, fn), export_format='GLB', export_apply=True)
    print("FN", fn, os.path.getsize(os.path.join(BASE, fn)))

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)

# ============ ventola gigante: diametro 4.6 m, 9 pale svergolate ============
clear()
metal = mat("fan_metal", (0.42, 0.43, 0.45), 0.4, 0.9)
dark = mat("fan_dark", (0.07, 0.07, 0.08), 0.5, 0.8)
rust = mat("fan_rust", (0.32, 0.15, 0.07), 0.9, 0.3)
yellow = mat("fan_hazard", (0.8, 0.6, 0.05), 0.6, 0.2)
R_OUT = 2.3
# rotore
bm = bmesh.new()
box, cyl, sph = prim_helpers(bm)
cyl((0, 0, 0), 0.45, 0.45, 0.5, 2, 24)                                          # mozzo
cyl((0, 0, 0.35), 0.45, 0.12, 0.3, 2, 24)                                       # ogiva
cyl((0, 0, -0.3), 0.3, 0.3, 0.2, 1, 16)
for i in range(9):
    a = i * 2 * math.pi / 9
    # pala: strisce lungo il raggio con svergolamento crescente
    N, M = 10, 4
    rows = []
    for k in range(N + 1):
        t = k / N
        r = 0.45 + t * (R_OUT - 0.5)
        chord = 0.55 - 0.25 * t * t + 0.1 * math.sin(t * math.pi)
        tw = math.radians(55 - 40 * t)                                          # angolo di calettamento
        row = []
        for j in range(M + 1):
            u = (j / M - 0.5) * chord
            camber = 0.05 * chord * (1 - (2 * j / M - 1) ** 2)
            p = Vector((u * math.cos(tw), r, u * math.sin(tw) + camber * math.cos(tw)))
            row.append(bm.verts.new(Matrix.Rotation(a, 3, 'Z') @ p))
        rows.append(row)
    for k in range(N):
        for j in range(M):
            f = bm.faces.new((rows[k][j], rows[k][j + 1], rows[k + 1][j + 1], rows[k + 1][j]))
            f.material_index = 0
    # attacco della pala al mozzo
    box(Matrix.Rotation(a, 3, 'Z') @ Vector((0, 0.5, 0)), (0.18, 0.2, 0.16), 2, a)
rotor = to_obj(bm, "Rotor", [metal, rust, dark])
# carenatura, griglia, supporti
bm = bmesh.new()
box, cyl, sph = prim_helpers(bm)
# anello esterno: 32 segmenti di sezione a C
for i in range(32):
    a = i * 2 * math.pi / 32
    c = Vector((math.cos(a) * (R_OUT + 0.14), math.sin(a) * (R_OUT + 0.14), 0.0))
    box(c, (0.2, 0.26, 0.9), 0, a + math.pi / 2 if False else 0.0, 'Z') if False else None
r = bmesh.ops.create_cone(bm, cap_ends=False, segments=48, radius1=R_OUT + 0.15, radius2=R_OUT + 0.15, depth=0.9)
for f in set(f for v in r["verts"] for f in v.link_faces):
    f.material_index = 0
r2 = bmesh.ops.create_cone(bm, cap_ends=False, segments=48, radius1=R_OUT + 0.25, radius2=R_OUT + 0.25, depth=0.9)
for f in set(f for v in r2["verts"] for f in v.link_faces):
    f.material_index = 0
def ring(z, rm, rw, th, mi, n=48):
    for i in range(n):
        a = i * 2 * math.pi / n
        L = 2 * math.pi * rm / n * 1.06
        box((math.cos(a) * rm, math.sin(a) * rm, z), (rw, L, th), mi, a, 'Z')
for z in (-0.45, 0.45):                                                          # flange con bulloni
    ring(z, R_OUT + 0.2, 0.2, 0.05, 0)
    for i in range(36):
        a = i * 2 * math.pi / 36
        cyl((math.cos(a) * (R_OUT + 0.2), math.sin(a) * (R_OUT + 0.2), z + (0.04 if z > 0 else -0.04)), 0.025, 0.025, 0.03, 2, 6)
# griglia di protezione frontale: raggi e anelli
for i in range(24):
    a = i * 2 * math.pi / 24
    cx, cy2 = math.cos(a) * (R_OUT / 2 + 0.2), math.sin(a) * (R_OUT / 2 + 0.2)
    box((cx, cy2, 0.52), (R_OUT - 0.4, 0.025, 0.025), 2, a, 'Z')
for rr in (0.7, 1.25, 1.8, R_OUT + 0.1):
    ring(0.52, rr, 0.03, 0.03, 2, 40)
    cyl((0, 0, 0.52), rr - 0.015, rr - 0.015, 0.04, 0, 48) if False else None
# supporti a razza dietro il rotore
for i in range(4):
    a = i * math.pi / 2 + math.pi / 4
    box((math.cos(a) * 1.3, math.sin(a) * 1.3, -0.35), (2.0, 0.12, 0.14), 0, a, 'Z')
cyl((0, 0, -0.5), 0.35, 0.35, 0.5, 2, 20)                                       # motore
# fascia di avviso a righe gialle e nere
for i in range(24):
    a = i * 2 * math.pi / 24
    box((math.cos(a) * (R_OUT + 0.27), math.sin(a) * (R_OUT + 0.27), 0.0), (0.04, 0.36, 0.5), 3 if i % 2 else 2, a, 'Z')
housing = to_obj(bm, "Housing", [metal, rust, dark, yellow])
export("fan_giant.glb")

# ============ nido di uova ============
for stage in range(4):
    clear()
    random.seed(21)
    web = mat("nest_web", (0.75, 0.78, 0.7), 0.9, 0.0, None, 1.0)
    resin = mat("nest_resin", (0.12, 0.14, 0.07), 0.6)
    egg = mat("egg_shell", (0.55, 0.8, 0.45), 0.25, 0.0, (0.2, 0.55, 0.15), 0.6, 0.7)
    yolk = mat("egg_yolk", (0.4, 0.9, 0.2), 0.3, 0.0, (0.35, 0.9, 0.1), 2.5, 1.0)
    drip = mat("nest_drip", (0.3, 0.95, 0.2), 0.1, 0.0, (0.25, 0.8, 0.1), 1.5, 0.85)
    bm = bmesh.new()
    box, cyl, sph = prim_helpers(bm)
    # massa di resina sul soffitto (z=0 e' il soffitto, l'ammasso pende verso -Z)
    for k in range(14):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0, 1.0)
        sph((math.cos(a) * d, math.sin(a) * d, -random.uniform(0.05, 0.3)), random.uniform(0.35, 0.6), 1, (1, 1, 0.5), 10)
    # uova
    nE = 30
    for k in range(nE):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0.1, 1.15) ** 1.0
        z = -0.25 - random.uniform(0, 0.55) * (1.2 - d * 0.5)
        rad = random.uniform(0.17, 0.27)
        state = 0
        if stage == 1 and k % 3 == 0: state = 1
        if stage == 2 and k % 3 != 0: state = 2 if k % 2 else 1
        if stage == 3: state = 3
        c = (math.cos(a) * d, math.sin(a) * d, z)
        if state == 0:
            sph(c, rad, 2, (1, 1, 1.25), 12)
            sph(c, rad * 0.55, 3, (1, 1, 1.25), 8)
        elif state == 1:
            sph(c, rad, 2, (1, 1, 1.25), 12)
            sph(c, rad * 0.5, 3, (1, 1, 1.25), 8)
            box((c[0], c[1], c[2] - rad * 0.3), (0.02, 0.01, rad * 1.1), 1, random.uniform(0, 3), 'Z')    # crepa
        elif state == 2:
            sph((c[0], c[1], c[2] + rad * 0.5), rad, 2, (1, 1, 0.5), 10)         # guscio aperto (calotta)
            box((c[0], c[1], c[2] - rad * 0.9), (0.06, 0.06, rad * 1.2), 4)      # goccia lunga
        else:
            sph((c[0], c[1], c[2] + rad * 0.5), rad * 0.9, 1, (1, 1, 0.4), 8)    # resti secchi
    # gocce e fili che pendono
    ndrip = 14 if stage < 3 else 2
    for k in range(ndrip):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0.2, 1.1)
        ln = random.uniform(0.3, 1.1)
        cyl((math.cos(a) * d, math.sin(a) * d, -0.7 - ln / 2), 0.012, 0.012, ln, 4, 5)
        sph((math.cos(a) * d, math.sin(a) * d, -0.7 - ln), 0.03, 4, (1, 1, 1.5), 6)
    # fili di tela verso il soffitto
    for k in range(18):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0.9, 1.5)
        box((math.cos(a) * d, math.sin(a) * d, -0.1), (0.02, 0.02, 0.5), 0, a, 'Z')
    o = to_obj(bm, "Nest", [web, resin, egg, yolk, drip])
    export("egg_nest_%d.glb" % stage)
