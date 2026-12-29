"""Tombino aperto (righe 345-346). Due oggetti: "ManholeFrame" (piastra quadrata sul pavimento con foro circolare vero di 0,9 m, anello di battuta rialzato,
pozzo cilindrico di mattoni profondo 3,2 m con giunti, scaletta a pioli arrugginita, tubi e cavi, fondo scuro) e "ManholeLid" (coperchio in ghisa spesso 5 cm con
smusso, rilievi antiscivolo in geometria, croce di nervature, due tacche per il gancio, scritta MDSC in rilievo non necessaria: lo stencil e' una Decal in gioco).
Origine al centro della bocca, a livello del pavimento (Y su). Il coperchio ha l'origine al centro del disco.
blender --background --python tools/blender/manhole.py"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix
random.seed(7)
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props", "manhole.glb"))
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, col, rough=0.8, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m

IRON = mat("cast_iron", (0.07, 0.065, 0.06), 0.55, 0.9)
RUST = mat("rust", (0.30, 0.12, 0.05), 0.9, 0.3)
BRICK = mat("brick", (0.30, 0.14, 0.10), 0.95)
MORT = mat("mortar", (0.22, 0.2, 0.18), 1.0)
DARK = mat("dark", (0.01, 0.01, 0.012), 1.0)
PIPE = mat("pipe", (0.18, 0.2, 0.2), 0.5, 0.7)
CABLE = mat("cable", (0.02, 0.02, 0.02), 0.5)

def new_obj(name, bm, mats):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for m in mats:
        me.materials.append(m)
    return o

def ring(bm, r_in, r_out, z0, z1, seg=48, mi=0):
    """anello (tubo) tra raggi r_in e r_out, da z0 a z1, con facce su entrambe le superfici e bordi"""
    for i in range(seg):
        a0 = 2 * math.pi * i / seg
        a1 = 2 * math.pi * (i + 1) / seg
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        v = lambda r, a_c, a_s, z: bm.verts.new((r * a_c, r * a_s, z))
        o0, o1 = v(r_out, c0, s0, z0), v(r_out, c1, s1, z0)
        o2, o3 = v(r_out, c1, s1, z1), v(r_out, c0, s0, z1)
        i0, i1 = v(r_in, c0, s0, z0), v(r_in, c1, s1, z0)
        i2, i3 = v(r_in, c1, s1, z1), v(r_in, c0, s0, z1)
        for f, flip in (((o0, o1, o2, o3), False), ((i1, i0, i3, i2), False), ((o3, o2, i2, i3), False), ((i0, i1, o1, o0), False)):
            fc = bm.faces.new(f)
            fc.material_index = mi

# ---------------- telaio + pozzo ----------------
bm = bmesh.new()
R = 0.45          # raggio del foro
# piastra quadrata 1,5 x 1,5 con foro circolare (spessore 4 cm, a filo del pavimento: sopra y=0.0..0.04)
SEG = 48
plate_h = 0.04
sq = 0.75
# costruisco la piastra come anello quadrato-circolare: per ogni segmento il punto esterno proiettato sul quadrato
def sqpt(a):
    c, s = math.cos(a), math.sin(a)
    k = sq / max(abs(c), abs(s))
    return c * k, s * k
for i in range(SEG):
    a0 = 2 * math.pi * i / SEG
    a1 = 2 * math.pi * (i + 1) / SEG
    p0, p1 = sqpt(a0), sqpt(a1)
    t = plate_h
    top = [(R * 1.12 * math.cos(a0), R * 1.12 * math.sin(a0), t), (R * 1.12 * math.cos(a1), R * 1.12 * math.sin(a1), t), (p1[0], p1[1], t), (p0[0], p0[1], t)]
    vs = [bm.verts.new(c) for c in top]
    bm.faces.new(vs[::-1]).material_index = 0
    # lato esterno della piastra
    b0 = bm.verts.new((p0[0], p0[1], 0)); b1 = bm.verts.new((p1[0], p1[1], 0))
    bm.faces.new((b0, b1, vs[2], vs[3])).material_index = 0
# anello di battuta rialzato (bordo del telaio, 3 cm sopra la piastra)
ring(bm, R, R * 1.12, 0.0, plate_h + 0.035, SEG, 0)
# sede della battuta: gradino interno dove poggia il coperchio (raggio R-0.03, a -0.05)
ring(bm, R - 0.03, R, -0.06, -0.01, SEG, 0)
# pozzo: parete cilindrica di mattoni (a corsi) da -0.06 a -3.2; i corsi sono anelli sfalsati leggermente (rilievo)
DEPTH = 3.2
courses = int(DEPTH / 0.085)
for k in range(courses):
    z1 = -0.06 - k * 0.085
    z0 = z1 - 0.075
    seg = 36
    off = (k % 2) * (math.pi / seg)
    # ogni corso e' fatto di mattoni: anello con scanalatura verticale ogni 2 segmenti (malta)
    for i in range(seg):
        a0 = off + 2 * math.pi * i / seg + 0.012
        a1 = off + 2 * math.pi * (i + 1) / seg - 0.012
        ro = R - 0.015
        ri = R + 0.0
        # faccia interna del mattone (verso l'asse), leggermente sporgente rispetto alla malta
        q = [bm.verts.new(((R - 0.012) * math.cos(a), (R - 0.012) * math.sin(a), z)) for a, z in ((a0, z0), (a1, z0), (a1, z1), (a0, z1))]
        bm.faces.new(q[::-1]).material_index = 2
# fondo della malta: cilindro continuo interno piu' arretrato
ring(bm, R + 0.02, R + 0.021, -DEPTH, -0.06, 36, 3)
# i lati delle sporgenze non servono: la geometria resta chiusa dal cilindro di malta dietro (visto dall'interno)
# fondo del pozzo (disco scuro) e un po' di acqua nera
fl = [bm.verts.new((R * math.cos(2 * math.pi * i / 36), R * math.sin(2 * math.pi * i / 36), -DEPTH)) for i in range(36)]
bm.faces.new(fl).material_index = 4
bm.normal_update()
# scaletta: due montanti e pioli ogni 28 cm (lato +x del pozzo, dentro il foro)
def cyl_between(bm2, p0, p1, r, mi, seg=8):
    d = Vector(p1) - Vector(p0)
    L = d.length
    m = bmesh.ops.create_cone(bm2, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=L)
    rot = d.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    mid = (Vector(p0) + Vector(p1)) / 2
    for v in m["verts"]:
        v.co = rot @ v.co + mid
    for f in set(f for v in m["verts"] for f in v.link_faces):
        f.material_index = mi
lx = R - 0.07
for sy in (-0.2, 0.2):
    cyl_between(bm, (lx, sy, 0.02), (lx, sy, -DEPTH + 0.1), 0.014, 1)
for k in range(int((DEPTH - 0.2) / 0.28)):
    z = -0.15 - k * 0.28
    cyl_between(bm, (lx, -0.2, z), (lx, 0.2, z), 0.011, 1)
    if k % 4 == 1:
        cyl_between(bm, (lx + 0.015, -0.17, z + 0.03), (lx + 0.015, 0.17, z + 0.03), 0.004, 1, 5)
# staffe di fissaggio alla parete
for z in (-0.5, -1.4, -2.3):
    for sy in (-0.2, 0.2):
        cyl_between(bm, (lx, sy, z), (R - 0.01, sy, z), 0.009, 1, 6)
# tubo orizzontale e fascio di cavi lungo la parete opposta
cyl_between(bm, (-R + 0.06, -0.15, -0.3), (-R + 0.06, -0.15, -DEPTH + 0.2), 0.04, 5)
for k in range(3):
    cyl_between(bm, (-0.1 + k * 0.05, R - 0.06, -0.2), (-0.1 + k * 0.05, R - 0.06, -DEPTH + 0.3), 0.012, 6, 6)
    for z in (-0.8, -1.6, -2.4):
        pass
frame = new_obj("ManholeFrame", bm, [IRON, RUST, BRICK, MORT, DARK, PIPE, CABLE])

# ---------------- coperchio ----------------
bm = bmesh.new()
RL = R + 0.04     # appoggia sulla sede
T = 0.05          # spessore reale 5 cm
SEG = 48
tp = [bm.verts.new((RL * math.cos(2 * math.pi * i / SEG), RL * math.sin(2 * math.pi * i / SEG), T)) for i in range(SEG)]
bt = [bm.verts.new((RL * math.cos(2 * math.pi * i / SEG), RL * math.sin(2 * math.pi * i / SEG), 0)) for i in range(SEG)]
# bordo smussato: anello intermedio piu' interno in alto
bv = [bm.verts.new(((RL - 0.012) * math.cos(2 * math.pi * i / SEG), (RL - 0.012) * math.sin(2 * math.pi * i / SEG), T + 0.004)) for i in range(SEG)]
for i in range(SEG):
    j = (i + 1) % SEG
    bm.faces.new((bt[i], bt[j], tp[j], tp[i])).material_index = 0
    bm.faces.new((tp[i], tp[j], bv[j], bv[i])).material_index = 0
bm.faces.new(bt[::-1]).material_index = 0
# faccia superiore: disco interno con rilievi: anelli di bottoni antiscivolo (cilindri bassi)
top = bm.faces.new(bv)
top.material_index = 0
# bottoni antiscivolo
def stud(bm2, x, y, z, r=0.012, h=0.008):
    m = bmesh.ops.create_cone(bm2, cap_ends=True, segments=8, radius1=r, radius2=r * 0.8, depth=h)
    for v in m["verts"]:
        v.co = v.co + Vector((x, y, z + h / 2))
for ring_r, n in ((0.12, 8), (0.19, 14), (0.26, 20), (0.33, 26), (0.40, 32)):
    for i in range(n):
        a = 2 * math.pi * i / n + (0.1 if ring_r > 0.2 else 0)
        stud(bm, ring_r * math.cos(a), ring_r * math.sin(a), T + 0.004)
# nervature a croce (4 barre basse) e due tacche per il gancio (rettangoli scavati simulati con piccoli blocchi scuri)
for a in (0, math.pi / 2):
    b = bmesh.ops.create_cube(bm, size=1.0)
    for v in b["verts"]:
        v.co = Vector((v.co.x * 0.86 * (1 if a == 0 else 0.03), v.co.y * (0.03 if a == 0 else 0.86), v.co.z * 0.014 + T + 0.008))
for sx in (-0.3, 0.3):
    b = bmesh.ops.create_cube(bm, size=1.0)
    for v in b["verts"]:
        v.co = Vector((v.co.x * 0.1 + sx, v.co.y * 0.03, v.co.z * 0.01 + T + 0.007))
    for f in set(f for v in b["verts"] for f in v.link_faces):
        f.material_index = 1
# anello decorativo sporgente
ring(bm, RL - 0.07, RL - 0.055, T + 0.004, T + 0.014, SEG, 0)
# maniglia ad anello incernierata
for a in (math.pi / 2, -math.pi / 2):
    pass
lid = new_obj("ManholeLid", bm, [IRON, RUST])
bpy.context.view_layer.update()
for o in bpy.data.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True)
print("MAN", OUT, os.path.getsize(OUT))
