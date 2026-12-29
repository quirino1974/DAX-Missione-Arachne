"""Jukebox della sala giochi (voce 176, ordine del titolare 27/12): modello proprio ORBIT 45, stile anni 50-60 (cassa di noce con venatura, cromature, cupola di vetro
curva con tubi colorati, meccanismo con dischi, deck inclinato con titoli e selettori, griglia dell'altoparlante con barre cromate, targa in ottone).
Origine a terra al centro, fronte verso -Y di Blender (+Z in Godot dopo l'esportazione glTF). Dimensioni 0,92 x 0,64 x 1,50 m.
I tubi colorati sono materiali emissivi "jukebox_lamp0..4" (animati in Godot da scripts/world/jukebox.gd); "jukebox_backlight" e' il fondo caldo della cupola.
Texture proprie (PIL) generate da tools/blender/jukebox_tex.py: legno colore/rugosita/normale con usura e polvere, tela altoparlante, targa selettori, targa marchio.
blender --background --python tools/blender/jukebox.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "jukebox_tex")

def tmat(name, color=None, rough=None, normal=None, metal=0.0, rgh=0.6, tint=None):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rgh
    def img(fn, nc):
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(TEX, fn))
        if nc: t.image.colorspace_settings.name = "Non-Color"
        return t
    if color:
        t = img(color, False); nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    if rough:
        t = img(rough, True); nt.links.new(t.outputs["Color"], b.inputs["Roughness"])
    if normal:
        t = img(normal, True); n = nt.nodes.new("ShaderNodeNormalMap"); n.inputs["Strength"].default_value = 0.25
        nt.links.new(t.outputs["Color"], n.inputs["Color"]); nt.links.new(n.outputs["Normal"], b.inputs["Normal"])
    MATS[name] = m
    return m

tmat("wood", "wood_color.png", "wood_rough.png", "wood_normal.png", 0.0, 0.6)
tmat("cloth", "cloth_color.png", None, None, 0.0, 0.95)
tmat("plate", "plate_color.png", None, None, 0.1, 0.45)
tmat("nameplate", "nameplate_color.png", None, None, 0.7, 0.3)
mat("chrome", (0.55, 0.56, 0.59), 0.3, 0.65)      # cromo: metallo parziale perche' nel gioco non ci sono riflessi d'ambiente (a 1.0 verrebbe nero)
mat("ivory", (0.78, 0.72, 0.55), 0.4, 0.0)
mat("disc", (0.015, 0.015, 0.018), 0.25, 0.0)
mat("lab_r", (0.55, 0.05, 0.04), 0.6, 0.0)
mat("lab_y", (0.75, 0.55, 0.08), 0.6, 0.0)
mat("lab_b", (0.1, 0.25, 0.55), 0.6, 0.0)
for i, (c, e) in enumerate([((1.0, 0.1, 0.05), (1.0, 0.12, 0.05)), ((1.0, 0.55, 0.05), (1.0, 0.5, 0.05)), ((0.2, 1.0, 0.2), (0.25, 1.0, 0.25)),
                            ((0.1, 0.45, 1.0), (0.15, 0.5, 1.0)), ((1.0, 0.1, 0.7), (1.0, 0.15, 0.7))]):
    mat("lamp%d" % i, c, 0.25, 0.0, e, 3.0)
mat("backlight", (0.6, 0.35, 0.1), 0.6, 0.0, (1.0, 0.62, 0.22), 0.9)
mat("glass", (0.8, 0.9, 0.9), 0.03, 0.0)
MATS["glass"].node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.12

def uv_box(o, k=1.0):
    bm = bmesh.new(); bm.from_mesh(o.data)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal; ax = max(range(3), key=lambda i: abs(n[i]))
        for l in f.loops:
            c = l.vert.co
            l[uv].uv = ((c.y, c.z) if ax == 0 else (c.x, c.z) if ax == 1 else (c.x, c.y))
            l[uv].uv = (l[uv].uv[0] * k, l[uv].uv[1] * k)
    bm.to_mesh(o.data); bm.free()

def arch_pts(hw, z0, zs, narc=40, nst=6):
    pts = []
    for i in range(nst):      # lato sinistro dal basso verso l'alto
        pts.append((-hw, z0 + (zs - z0) * i / nst))
    for i in range(narc + 1):
        a = math.pi - math.pi * i / narc
        pts.append((hw * math.cos(a), zs + hw * math.sin(a)))
    for i in range(1, nst):
        pts.append((hw, zs - (zs - z0) * i / nst))
    # lato inferiore (da destra a sinistra), solo estremi
    return pts

def prism_xz(pts, y0, y1):
    bm = bmesh.new()
    vs = [bm.verts.new((x, y0, z)) for x, z in pts]
    f = bm.faces.new(vs[::-1])
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    v1 = [v for v in r["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=(0, y1 - y0, 0), verts=v1)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    me = bpy.data.meshes.new("a"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("a", me); bpy.context.scene.collection.objects.link(o)
    return o

def bdiff(o, cutter):
    bpy.context.view_layer.objects.active = o
    md = o.modifiers.new("c", "BOOLEAN"); md.operation = 'DIFFERENCE'; md.object = cutter; md.solver = 'EXACT'
    bpy.ops.object.modifier_apply(modifier="c")
    bpy.data.objects.remove(cutter, do_unlink=True)

def quad(bl, uvec, vvec, key, name="q"):
    bm = bmesh.new()
    p = [Vector(bl), Vector(bl) + Vector(uvec), Vector(bl) + Vector(uvec) + Vector(vvec), Vector(bl) + Vector(vvec)]
    vs = [bm.verts.new(c) for c in p]
    f = bm.faces.new(vs)
    uv = bm.loops.layers.uv.verify()
    for l, t in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        l[uv].uv = t
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    return fin(o, key, 0.0, False)

Y0, Y1 = -0.27, 0.31      # fronte e retro della cassa
# ---- cassa di legno: arco pieno con tasca per la cupola, dietro un fondo
body = prism_xz([(-0.45, 0.08)] + arch_pts(0.45, 0.08, 1.05) + [(0.45, 0.08)], Y0, Y1)
bdiff(body, prism_xz(arch_pts(0.365, 0.87, 1.05) + [(0.365, 0.87)], Y0 - 0.05, 0.12))
fin(body, "wood", 0.006); uv_box(body, 1.1)
# zoccolo: nero con listello cromato
box((0, 0.02, 0.035), (0.96, 0.66, 0.07), "dark", 0.01)
box((0, 0.02, 0.075), (0.95, 0.65, 0.012), "chrome", 0.003)
# fianchi: listelli cromati verticali e due bande orizzontali
for sx in (-1, 1):
    for yy in (-0.20, 0.25):
        box((sx * 0.4535, yy, 0.45), (0.008, 0.035, 0.64), "chrome", 0.002)
    for z in (0.12, 0.78):
        box((sx * 0.452, 0.02, z), (0.012, 0.58, 0.014), "chrome", 0.003)
# ---- fascia cromata ad arco (contorno) e cornice dell'oblo
ring = prism_xz([(-0.45, 0.80)] + arch_pts(0.45, 0.80, 1.05) + [(0.45, 0.80)], Y0 - 0.04, Y0 + 0.005)
bdiff(ring, prism_xz([(-0.405, 0.70)] + arch_pts(0.405, 0.70, 1.05) + [(0.405, 0.70)], Y0 - 0.1, Y0 + 0.1))
fin(ring, "chrome", 0.005)
frame = prism_xz(arch_pts(0.367, 0.87, 1.05) + [(0.367, 0.87)], Y0 - 0.035, Y0 + 0.005)
bdiff(frame, prism_xz(arch_pts(0.34, 0.89, 1.05) + [(0.34, 0.89)], Y0 - 0.1, Y0 + 0.1))
fin(frame, "chrome", 0.004)
# cresta in cima: cappello cromato con due alette
bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.032, depth=0.1, location=(0, Y0 - 0.02, 1.505), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.active_object, "chrome", 0.004)
for sx in (-1, 1):
    box((sx * 0.07, Y0 - 0.02, 1.478), (0.05, 0.07, 0.02), "chrome", 0.004, ry=sx * 0.4)
# ---- tubi colorati lungo l'arco e sui montanti
def tube(p0, p1, y, r, key):
    d = (p1[0] - p0[0], p1[1] - p0[1]); ln = math.hypot(*d)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=r, depth=ln, location=((p0[0] + p1[0]) / 2, y, (p0[1] + p1[1]) / 2))
    o = bpy.context.active_object; o.rotation_euler = (0, math.atan2(d[0], d[1]), 0)
    return fin(o, key, 0.0)
path = [(-0.385, 0.84 + 0.21 * i / 3.0) for i in range(3)]
for i in range(41):
    a = math.pi - math.pi * i / 40.0
    path.append((0.385 * math.cos(a), 1.05 + 0.385 * math.sin(a)))
path += [(0.385, 1.05 - 0.21 * i / 3.0) for i in range(1, 4)]
acc = 0.0; seg = [path[0]]; k = 0; segs = []
for p in path[1:]:
    seg.append(p)
    if math.hypot(p[0] - seg[0][0], p[1] - seg[0][1]) >= 0.065:
        segs.append((seg[0], p)); seg = [p]
for i, (a, b) in enumerate(segs):
    # accorcia un poco ogni segmento (spazio tra un tubo e l'altro) lungo la sua direzione
    d = (b[0] - a[0], b[1] - a[1]); ln = math.hypot(*d); e = 0.004 / ln
    tube((a[0] + d[0] * e, a[1] + d[1] * e), (b[0] - d[0] * e, b[1] - d[1] * e), Y0 - 0.014, 0.0145, "lamp%d" % (i % 5))
NA = len(segs)
for sx in (-1, 1):
    box((sx * 0.405, Y0 - 0.008, 0.31), (0.05, 0.018, 0.44), "chrome", 0.004)
    box((sx * 0.405, Y0 - 0.004, 0.31), (0.034, 0.02, 0.41), "dark", 0.0)
    for j in range(7):
        z = 0.12 + j * 0.0565
        tube((sx * 0.405, z), (sx * 0.405, z + 0.047), Y0 - 0.016, 0.0125, "lamp%d" % ((j + (2 if sx > 0 else 0)) % 5))
# ---- cupola di vetro curva (ventaglio da un centro, rigonfia in avanti) e fondo caldo
pp = arch_pts(0.34, 0.89, 1.05, 40, 8)
pp = pp + [(0.34 - 0.68 * i / 12.0, 0.89) for i in range(0, 12)]
bm = bmesh.new(); C = (0.0, 1.0); rings = 10
vrow = []
for r in range(rings + 1):
    kk = 1.0 - r / rings * 0.999
    row = []
    for (x, z) in pp:
        row.append(bm.verts.new((C[0] + kk * (x - C[0]), Y0 - 0.012 - 0.085 * (1.0 - kk * kk), C[1] + kk * (z - C[1]))))
    vrow.append(row)
for r in range(rings):
    for i in range(len(pp)):
        j = (i + 1) % len(pp)
        try: bm.faces.new([vrow[r][i], vrow[r][j], vrow[r + 1][j], vrow[r + 1][i]])
        except ValueError: pass
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
me = bpy.data.meshes.new("dome"); bm.to_mesh(me); bm.free()
do = bpy.data.objects.new("dome", me); bpy.context.scene.collection.objects.link(do); fin(do, "glass", 0.0)
bk = prism_xz(arch_pts(0.352, 0.87, 1.05) + [(0.352, 0.87)], 0.115, 0.12); fin(bk, "backlight", 0.0, False)
# raggi cromati a ventaglio dietro i dischi
for i in range(13):
    an = math.radians(-80 + i * 160.0 / 12.0)
    ln = 0.34
    box((math.sin(an) * ln / 2, 0.104, 0.95 + math.cos(an) * ln / 2), (0.006, 0.004, ln), "chrome", 0.0, ry=an)
# ---- meccanismo: ventaglio di nove dischi (45 giri), guida e braccio cromati, piatto con disco in riproduzione
lab_keys = ["lab_r", "lab_y", "lab_b"]
for i in range(9):
    x = -0.235 + i * 0.0585; z = 1.03 + 0.045 * math.cos((x / 0.25) * 1.2) - 0.045
    yy = 0.02 + i * 0.011
    bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=0.088, depth=0.004, location=(x, yy, z), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.active_object, "disc", 0.0)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.03, depth=0.0045, location=(x, yy - 0.0004, z), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.active_object, lab_keys[i % 3], 0.0)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.004, depth=0.006, location=(x, yy - 0.0014, z), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.active_object, "chrome", 0.0)
bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.007, depth=0.64, location=(0, -0.045, 0.905), rotation=(0, math.pi / 2, 0)); fin(bpy.context.active_object, "chrome", 0.0)
for sx in (-1, 1):
    box((sx * 0.318, -0.045, 0.905), (0.026, 0.05, 0.03), "chrome", 0.004)
box((0.07, -0.05, 1.0), (0.022, 0.03, 0.16), "chrome", 0.004)           # braccio della pinza
box((0.07, -0.05, 0.925), (0.05, 0.03, 0.014), "chrome", 0.003)
bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.075, depth=0.012, location=(0.21, -0.05, 0.94), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.active_object, "chrome", 0.002)    # piatto
bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=0.07, depth=0.003, location=(0.21, -0.058, 0.94), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.active_object, "disc", 0.0)
bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.022, depth=0.0035, location=(0.21, -0.0595, 0.94), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.active_object, "lab_r", 0.0)
box((0.275, -0.07, 0.99), (0.008, 0.012, 0.1), "chrome", 0.0015, ry=0.5)   # braccio del pick-up
bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.014, depth=0.02, location=(0.31, -0.065, 1.03), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.active_object, "chrome", 0.0015)
# ---- deck inclinato con targa stampata, selettori, gettoniera
deck = prism([(-0.27, 0.50), (-0.36, 0.53), (-0.37, 0.57), (-0.30, 0.78), (-0.27, 0.80)], -0.43, 0.43)
fin(deck, "wood", 0.004); uv_box(deck, 1.1)
Bb = Vector((-0.37, 0.57)); Tt = Vector((-0.30, 0.78)); v = (Tt - Bb).normalized(); nn = Vector((-v.y, v.x))
if nn.x > 0: nn = -nn
alpha = math.pi / 2 - math.atan2(abs(Tt.x - Bb.x), abs(Tt.y - Bb.y))      # rotazione attorno a X che porta l'asse Z sulla normale del deck
def P(px, py, h=0.0):
    u = (px - 512) * 0.00074; s = (280 - py) * 0.00074 + 0.007
    q = Bb + v * s + nn * (0.0035 + h)
    return (u, q.x, q.y)
quad((-0.379, Bb.x + v.x * 0.007 + nn.x * 0.0035, Bb.y + v.y * 0.007 + nn.y * 0.0035), (0.758, 0, 0), (0, v.x * 0.207, v.y * 0.207), "plate", "plate")
def btn(px, py, key, r=0.017, h=0.012):
    x, y, z = P(px, py, h / 2)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=r, depth=h, location=(x, y, z), rotation=(alpha, 0, 0)); fin(bpy.context.active_object, key, 0.002)
    x, y, z = P(px, py, 0.003)
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=r + 0.0045, depth=0.006, location=(x, y, z), rotation=(alpha, 0, 0)); fin(bpy.context.active_object, "chrome", 0.0015)
for (px, py) in [(585, 107), (675, 107), (585, 207), (675, 207)]:
    btn(px, py, "ivory")
btn(720, 46, "red", 0.011, 0.01)
# gettoniera: feritoia scura e coppetta di restituzione sul piano inclinato (stessa inclinazione del deck)
def sbox(px, py, h, sx, sy, sz, key, bev=0.0015):
    x, y, z = P(px, py, h)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y, z)); o = bpy.context.active_object
    o.scale = (sx, sy, sz); o.rotation_euler = (alpha - math.pi / 2, 0, 0)
    return fin(o, key, bev, False)
sbox(888, 140, 0.003, 0.075, 0.006, 0.009, "dark")
sbox(888, 140, 0.0015, 0.095, 0.004, 0.026, "chrome")
sbox(888, 214, 0.003, 0.07, 0.008, 0.032, "chrome", 0.002)
sbox(888, 214, 0.0045, 0.058, 0.008, 0.022, "dark", 0.001)
# cornici cromate della targa (alto e basso)
for q, ln in ((Bb + v * 0.004, 0.77), (Bb + v * 0.2125, 0.77)):
    o = box((0, q.x + nn.x * 0.005, q.y + nn.y * 0.005), (ln, 0.007, 0.007), "chrome", 0.0015)
# ---- targa del marchio
quad((-0.15, Y0 - 0.0035, 0.805), (0.30, 0, 0), (0, 0, 0.056), "nameplate", "nameplate")
box((0, Y0 - 0.0015, 0.8035), (0.31, 0.004, 0.003), "chrome", 0.0005); box((0, Y0 - 0.0015, 0.8625), (0.31, 0.004, 0.003), "chrome", 0.0005)
# ---- griglia dell'altoparlante: telaio cromato, tela, barre orizzontali, due montanti e bottone centrale
box((0, Y0 - 0.002, 0.30), (0.62, 0.008, 0.40), "cloth", 0.0)
uv_box(OBJS[-1], 3.0)
for sz in (-1, 1):
    box((0, Y0 - 0.006, 0.30 + sz * 0.205), (0.66, 0.014, 0.014), "chrome", 0.003)
for sx in (-1, 1):
    box((sx * 0.32, Y0 - 0.006, 0.30), (0.014, 0.014, 0.40), "chrome", 0.003)
for k in range(11):
    z = 0.13 + k * 0.034
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.0085, depth=0.62, location=(0, Y0 - 0.016, z), rotation=(0, math.pi / 2, 0)); fin(bpy.context.active_object, "chrome", 0.0)
for sx in (-0.11, 0.11):
    box((sx, Y0 - 0.012, 0.30), (0.014, 0.014, 0.39), "chrome", 0.003)
bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.032, depth=0.014, location=(0, Y0 - 0.02, 0.30), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.active_object, "chrome", 0.003)
bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.02, depth=0.006, location=(0, Y0 - 0.028, 0.30), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.active_object, "lamp1", 0.0)
# ---- piedini regolabili e retro: pannello di servizio con fessure di areazione e scatola della spina
for sx in (-1, 1):
    for sy in (-1, 1):
        cyl((sx * 0.42, 0.02 + sy * 0.28, 0.008), 0.022, 0.016, "rubber", 'Z', 12)
box((0, Y1 + 0.004, 0.45), (0.62, 0.008, 0.62), "dark", 0.004)
for k in range(9):
    box((0, Y1 + 0.009, 0.20 + k * 0.045), (0.46, 0.004, 0.012), "chrome", 0.0015)
box((0.28, Y1 + 0.012, 0.09), (0.07, 0.02, 0.05), "dark", 0.004)
cyl((0.28, Y1 + 0.03, 0.09), 0.008, 0.03, "rubber", 'Y', 8)
export("jukebox")
