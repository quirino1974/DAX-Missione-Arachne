"""Baracca di servizio in muratura (righe 342-343), circa 3 x 3 m interni: mattoni con intonaco scrostato e macchie di umidita' (texture generata in codice),
pavimento in cemento con crepe e botola del tombino, tetto piano con travetti a vista all'interno e guaina bituminosa con parapetto all'esterno, porta di ferro
(oggetto "HutDoor" con origine sulla cerniera), finestrella con inferriata e vetro sporco, canna fumaria, tubo e quadro elettrico, scaffale, taniche, cassa, lampada.
Assi Blender: la porta e' nel muro -Y (in Godot +Z). Origine al centro del pavimento interno, a quota 0.
blender --background --python tools/blender/hut.py"""
import bpy, bmesh, math, os, random
import numpy as np
from mathutils import Vector, Matrix
random.seed(11); np.random.seed(11)
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(BASE, "assets", "models", "props", "hut.glb")
TEX = os.path.join(BASE, "assets", "textures")
bpy.ops.wm.read_factory_settings(use_empty=True)

# ---------------- texture generate in codice ----------------
def noise(n, scale):
    """rumore liscio periodico: griglia casuale scale x scale interpolata in modo bilineare"""
    g = np.random.rand(scale + 1, scale + 1)
    g[-1, :] = g[0, :]
    g[:, -1] = g[:, 0]
    xs = np.linspace(0, scale, n, endpoint=False)
    i0 = xs.astype(int)
    f = xs - i0
    f = f * f * (3 - 2 * f)
    rows = g[i0][:, :] * (1 - f)[:, None] + g[i0 + 1][:, :] * f[:, None]
    out = rows[:, i0] * (1 - f)[None, :] + rows[:, i0 + 1] * f[None, :]
    return out

def save_png(name, arr, raw=False):
    img = bpy.data.images.new(name, arr.shape[1], arr.shape[0], alpha=False)
    if raw: img.colorspace_settings.name = "Non-Color"
    px = np.ones((arr.shape[0], arr.shape[1], 4), dtype=np.float32)
    px[..., :3] = arr
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = os.path.join(TEX, name + ".png")
    img.file_format = 'PNG'
    img.save()
    return img

N = 512
# muro: mattoni 4 per metro in orizzontale, 13 file per metro
wall = np.zeros((N, N, 3), dtype=np.float32)
bh = N // 13
bw = N // 4
for row in range(14):
    y0 = row * bh
    sh = (bw // 2) if row % 2 else 0
    for col in range(-1, 5):
        x0 = col * bw + sh
        c = np.array([0.42, 0.19, 0.12]) * (0.8 + 0.4 * random.random())
        c = c * np.array([1.0, 0.95 + 0.1 * random.random(), 0.95 + 0.1 * random.random()])
        xs, xe = max(0, x0 + 3), min(N, x0 + bw - 3)
        ys, ye = y0 + 3, min(N, y0 + bh - 3)
        if xe > xs and ye > ys:
            wall[ys:ye, xs:xe] = c
mort = (wall.sum(axis=2) == 0)
wall[mort] = np.array([0.45, 0.42, 0.38])
g = noise(N, 64)[..., None]
wall = wall * (0.85 + 0.3 * g)
# intonaco: copre la maggior parte del muro, scrostato a chiazze piccole con bordo irregolare; sotto, i mattoni
m1 = noise(N, 6)
m2 = noise(N, 24)
m3 = noise(N, 96)
loss = (m1 * 0.55 + m2 * 0.35 + m3 * 0.10)
plaster = loss < 0.60                                  # circa 75 % intonacato
pcol = np.array([0.74, 0.66, 0.52])[None, None, :] * (0.82 + 0.3 * noise(N, 128)[..., None])
streak = noise(N, 3)[..., None]
pcol = pcol * (1.0 - 0.09 * (streak > 0.5))              # macchie d'umidita' larghe
fine = noise(N, 200)[..., None]
pcol = pcol * (0.93 + 0.14 * fine)
wall = np.where(plaster[..., None], pcol, wall)
# crepe sottili nell'intonaco
for _ in range(7):
    x, y = random.randint(0, N - 1), random.randint(0, N - 1)
    for _ in range(140):
        x = (x + random.randint(-1, 2)) % N
        y = (y + random.randint(-2, 2)) % N
        wall[y, x] *= 0.45
edge = plaster ^ np.roll(plaster, 2, 0) ^ np.roll(plaster, 2, 1)
wall[edge & ~plaster] *= 0.72
wall[edge & plaster] *= 0.9
# altezza (per la normal map): mattoni in rilievo, intonaco liscio e un po' rialzato, malta incassata
hgt = np.where(mort, 0.0, 0.5).astype(np.float32)
hgt = np.where(plaster, 0.75 + 0.05 * noise(N, 64), hgt)
hgt = hgt + np.where(edge, -0.12, 0.0)
def to_normal(h, k):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    nz = np.ones_like(h)
    ln = np.sqrt(gx * gx + gy * gy + nz * nz)
    return np.stack([0.5 - 0.5 * gx / ln, 0.5 - 0.5 * gy / ln, 0.5 + 0.5 * nz / ln], axis=2).astype(np.float32)
nrm_wall = save_png("hut_brick_n", to_normal(hgt, 6.0), raw=True)
tex_wall = save_png("hut_brick", np.clip(wall, 0, 1))
# cemento con crepe
conc = np.ones((N, N, 3), dtype=np.float32) * np.array([0.38, 0.37, 0.35])
conc *= (0.8 + 0.4 * noise(N, 64)[..., None])
for _ in range(5):
    x, y = random.randint(0, N - 1), random.randint(0, N - 1)
    for _ in range(300):
        x = (x + random.randint(-2, 3)) % N
        y = (y + random.randint(-1, 3)) % N
        conc[y, x] *= 0.35
tex_conc = save_png("hut_concrete", np.clip(conc, 0, 1))
# guaina bituminosa
roof = np.ones((N, N, 3), dtype=np.float32) * np.array([0.08, 0.08, 0.085])
roof *= (0.7 + 0.6 * noise(N, 64)[..., None])
for i in range(0, N, 128):
    roof[i:i + 3, :] *= 1.8
tex_roof = save_png("hut_roof", np.clip(roof, 0, 1))
# legno
wood = np.ones((N, N, 3), dtype=np.float32) * np.array([0.28, 0.18, 0.1])
for y in range(N):
    wood[y, :] *= 0.85 + 0.3 * (np.sin(y * 0.4 + np.sin(y * 0.05) * 3.0) * 0.5 + 0.5)
tex_wood = save_png("hut_wood", np.clip(wood, 0, 1))

def img_mat(name, img, rough=0.95, metal=0.0, tint=None, nrm=None, vcol=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img
    if vcol:       # sporco di altezza e colature, dipinto sui vertici (attributo colore "Col")
        ca = nt.nodes.new("ShaderNodeVertexColor"); ca.layer_name = "Col"
        mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs["Factor"].default_value = 1.0
        nt.links.new(t.outputs["Color"], mx.inputs["A"]); nt.links.new(ca.outputs["Color"], mx.inputs["B"])
        nt.links.new(mx.outputs["Result"], b.inputs["Base Color"])
    else:
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    if nrm is not None:
        nrm.colorspace_settings.name = "Non-Color"
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = nrm
        nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 1.2
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m

def mat(name, col, rough=0.7, metal=0.0, alpha=None, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if alpha is not None:
        b.inputs["Alpha"].default_value = alpha
        m.blend_method = 'BLEND'
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = 2.0
    return m

M_WALL = img_mat("wall", tex_wall, 0.9, 0.0, None, nrm_wall, True)
M_CONC = img_mat("concrete", tex_conc)
M_ROOF = img_mat("roof", tex_roof)
M_WOOD = img_mat("wood", tex_wood, 0.8)
M_IRON = mat("iron_rust", (0.22, 0.1, 0.06), 0.8, 0.5)
M_DOOR = mat("door_green", (0.12, 0.2, 0.15), 0.7, 0.4)
M_STEEL = mat("steel", (0.35, 0.36, 0.38), 0.4, 1.0)
M_GLASS = mat("glass_dirty", (0.35, 0.4, 0.38), 0.3, 0.0, alpha=0.35)
M_RED = mat("red", (0.55, 0.06, 0.04), 0.6)
M_YEL = mat("yellow", (0.8, 0.65, 0.1), 0.6)
M_DARK = mat("dark", (0.02, 0.02, 0.025), 0.8)
M_LAMP = mat("lamp", (1.0, 0.85, 0.5), 0.3, 0.0, emit=(1.0, 0.75, 0.35))
M_PANEL = mat("panel_grey", (0.3, 0.32, 0.3), 0.6, 0.3)

def new_obj(name, bm, mats, loc=(0, 0, 0)):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    o.location = loc
    bpy.context.scene.collection.objects.link(o)
    for m in mats:
        me.materials.append(m)
    return o

def box(bm, c, s, mi=0, uvmode=True, rot=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    uvl = bm.loops.layers.uv.verify()
    cs, sn = math.cos(rot), math.sin(rot)
    for v in r["verts"]:
        x, y, z = v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]
        v.co = Vector((x * cs - y * sn + c[0], x * sn + y * cs + c[1], z + c[2]))
    faces = set(f for v in r["verts"] for f in v.link_faces)
    for f in faces:
        f.material_index = mi
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for lp in f.loops:
            co = lp.vert.co
            u, v2 = [(co.y, co.z), (co.x, co.z), (co.x, co.y)][ax]
            lp[uvl].uv = (u, v2)
    return r["verts"]

def cyl(bm, c, r, h, mi=0, axis='Z', seg=12):
    m = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=h)
    rotm = {'Z': Matrix.Identity(4), 'X': Matrix.Rotation(math.pi / 2, 4, 'Y'), 'Y': Matrix.Rotation(math.pi / 2, 4, 'X')}[axis]
    for v in m["verts"]:
        v.co = rotm @ v.co + Vector(c)
    for f in set(f for v in m["verts"] for f in v.link_faces):
        f.material_index = mi

I = 1.5           # semi-lato interno
T = 0.25          # spessore muri
H = 2.5           # altezza interna
DW, DH = 1.0, 2.05   # porta
# materiali: 0 wall, 1 concrete, 2 roof, 3 wood, 4 iron, 5 door, 6 steel, 7 glass, 8 red, 9 yellow, 10 dark, 11 lamp, 12 panel
MATS = [M_WALL, M_CONC, M_ROOF, M_WOOD, M_IRON, M_DOOR, M_STEEL, M_GLASS, M_RED, M_YEL, M_DARK, M_LAMP, M_PANEL]
bm = bmesh.new()
O = I + T
# pavimento (con apertura quadrata 1,5 per il tombino) e soglia
hole = 0.75
box(bm, (0, -(I + hole) / 2 + 0.0, -0.1), (2 * I, I - hole, 0.2), 1)
box(bm, (0, (I + hole) / 2, -0.1), (2 * I, I - hole, 0.2), 1)
box(bm, (-(I + hole) / 2, 0, -0.1), (I - hole, 2 * hole, 0.2), 1)
box(bm, ((I + hole) / 2, 0, -0.1), (I - hole, 2 * hole, 0.2), 1)
# fondazione esterna (marciapiede di cemento attorno)
box(bm, (0, 0, -0.15), (2 * O + 0.6, 2 * O + 0.6, 0.1), 1)
# muri: -Y (porta), +Y, -X, +X (finestra)
# muro +Y e -X
box(bm, (0, I + T / 2, H / 2), (2 * O, T, H), 0)
box(bm, (-(I + T / 2), 0, H / 2), (T, 2 * I, H), 0)
# muro +X con finestra 0,7 x 0,5 a 1,5 m
wx = I + T / 2
box(bm, (wx, -0.9, H / 2), (T, 1.2, H), 0)
box(bm, (wx, 0.9, H / 2), (T, 1.2, H), 0)
box(bm, (wx, 0.0, 0.65 + 0.0), (T, 0.6, 1.3), 0)
box(bm, (wx, 0.0, 2.25), (T, 0.6, 0.5), 0)
# muro -Y con porta
box(bm, (-(DW / 2 + (I + T - DW / 2) / 2 - 0.0) + 0.0, -(I + T / 2), H / 2), ((I + T) - DW / 2, T, H), 0)
box(bm, ((DW / 2 + (I + T - DW / 2) / 2), -(I + T / 2), H / 2), ((I + T) - DW / 2, T, H), 0)
box(bm, (0, -(I + T / 2), (DH + H) / 2), (DW, T, H - DH), 0)
# architrave e stipiti in cemento
box(bm, (0, -(I + T / 2), DH + 0.04), (DW + 0.2, T + 0.08, 0.08), 1)
for sx in (-1, 1):
    box(bm, (sx * (DW / 2 + 0.04), -(I + T / 2), DH / 2), (0.08, T + 0.08, DH), 1)
# soglia
box(bm, (0, -(I + T + 0.15), 0.03), (DW + 0.4, 0.3, 0.06), 1)
# davanzale e inferriata alla finestra
box(bm, (wx + 0.04, 0.0, 1.27), (T + 0.1, 0.8, 0.05), 1)
for k in range(5):
    box(bm, (wx + T / 2 + 0.03, -0.24 + k * 0.12, 1.55), (0.02, 0.02, 0.5), 4)
for z in (1.35, 1.75):
    box(bm, (wx + T / 2 + 0.03, 0.0, z), (0.02, 0.62, 0.02), 4)
# vetro sporco (dentro l'architrave)
box(bm, (wx - 0.05, 0.0, 1.55), (0.015, 0.58, 0.46), 7)
# tetto: solaio + guaina + parapetto, travetti a vista all'interno
box(bm, (0, 0, H + 0.08), (2 * O + 0.2, 2 * O + 0.2, 0.16), 1)
box(bm, (0, 0, H + 0.18), (2 * O + 0.1, 2 * O + 0.1, 0.04), 2)
for sx, sy, sw, sd in ((0, O + 0.05, 2 * O + 0.2, 0.1), (0, -(O + 0.05), 2 * O + 0.2, 0.1), (O + 0.05, 0, 0.1, 2 * O), (-(O + 0.05), 0, 0.1, 2 * O)):
    box(bm, (sx, sy, H + 0.3), (sw, sd, 0.22), 0)
for k in range(5):
    box(bm, (-1.2 + k * 0.6, 0, H - 0.07), (0.1, 2 * I, 0.14), 3)
# canna fumaria e presa d'aria sul tetto
box(bm, (-0.9, 0.9, H + 0.75), (0.4, 0.4, 1.1), 0)
box(bm, (-0.9, 0.9, H + 1.33), (0.5, 0.5, 0.06), 1)
cyl(bm, (0.8, -0.8, H + 0.55), 0.09, 0.7, 6, 'Z')
cyl(bm, (0.8, -0.8, H + 0.93), 0.14, 0.05, 6, 'Z')
# antenna a stelo sul tetto
cyl(bm, (0.9, 0.9, H + 1.2), 0.012, 2.0, 6, 'Z', 6)
for k in range(3):
    box(bm, (0.9, 0.9, H + 1.5 + k * 0.3), (0.012, 0.5 - k * 0.12, 0.012), 6)
# interni: scaffale a parete -X con taniche, cassa, quadro elettrico, tubi, lampada, branda
shelf_x = -I + 0.2
for z in (0.5, 1.0, 1.5):
    box(bm, (shelf_x, 0.9, z), (0.38, 1.1, 0.04), 3)
for sy in (0.4, 1.4):
    box(bm, (shelf_x, sy, 0.8), (0.04, 0.04, 1.6), 3)
for k, (z, c) in enumerate(((0.52, 8), (0.52, 9), (1.02, 8))):
    box(bm, (shelf_x, 0.55 + k * 0.3, z + 0.14), (0.24, 0.2, 0.24), c)     # taniche (rossa, gialla)
    box(bm, (shelf_x, 0.55 + k * 0.3 - 0.0, z + 0.3), (0.06, 0.05, 0.04), 10)
box(bm, (shelf_x, 0.9, 1.52 + 0.12), (0.3, 0.5, 0.2), 3)       # cassetta attrezzi
box(bm, (-I + 0.6, -1.0, 0.25), (0.8, 0.6, 0.5), 3)            # cassa di legno
box(bm, (-I + 0.6, -1.0, 0.52), (0.84, 0.64, 0.04), 3)
# quadro elettrico sulla parete +Y
box(bm, (0.5, I - 0.06, 1.55), (0.6, 0.12, 0.8), 12)
box(bm, (0.5, I - 0.13, 1.55), (0.5, 0.02, 0.7), 10)
for k in range(4):
    box(bm, (0.32 + k * 0.12, I - 0.15, 1.75), (0.06, 0.02, 0.08), 8 if k % 2 else 9)
for k in range(3):
    cyl(bm, (0.2 + k * 0.1, I - 0.08, 0.9 - 0.0), 0.012, 1.0, 10, 'Z', 6)     # cavi che scendono
# tubi lungo la parete +Y e verso il soffitto
cyl(bm, (-0.6, I - 0.07, 1.2), 0.04, 2.4, 6, 'Z')
cyl(bm, (-0.6, I - 0.07, 2.4), 0.04, 1.2, 6, 'X')
# lampada a muro sopra la porta (interno) con gabbia
box(bm, (0.9, -(I - 0.06), 2.1), (0.12, 0.12, 0.16), 6)
box(bm, (0.9, -(I - 0.14), 2.1), (0.1, 0.1, 0.14), 11)
# brandina con coperta (lato +X, +Y)
box(bm, (1.0, 0.95, 0.38), (0.7, 1.7, 0.05), 3)
for sx in (0.7, 1.3):
    for sy in (0.2, 1.7):
        box(bm, (sx, sy, 0.18), (0.05, 0.05, 0.36), 6)
box(bm, (1.0, 0.95, 0.43), (0.62, 1.6, 0.06), 12)
# cartello stencil di pericolo (rettangolo giallo sulla parete -X)
box(bm, (-I + 0.02, -0.3, 1.6), (0.02, 0.5, 0.35), 9)
box(bm, (-I + 0.03, -0.3, 1.6), (0.02, 0.4, 0.25), 10)
# attrezzi appesi: martello, piccone (barre)
box(bm, (-I + 0.05, -1.0, 1.7), (0.03, 0.04, 0.5), 3)
box(bm, (-I + 0.06, -1.0, 1.95), (0.04, 0.22, 0.05), 6)
# --- tettoia di lamiera sopra la porta, scalini, trave di legno, grondaia, persiane, interni piu' vissuti
M_TIN = M_STEEL
box(bm, (0, -(O + 0.05), DH + 0.20), (DW + 0.5, 0.2, 0.18), 3)                                   # trave di legno sopra l'architrave
for sx in (-1, 1):
    box(bm, (sx * (DW / 2 + 0.3), -(O + 0.85), 1.0), (0.1, 0.1, 2.0), 3)                          # pali della tettoia
    box(bm, (sx * (DW / 2 + 0.3), -(O + 0.45), 2.18), (0.08, 0.9, 0.08), 3)
for k in range(9):                                                                                 # lamiera ondulata (listelli sfalsati)
    box(bm, (-0.6 + k * 0.15, -(O + 0.5), 2.27 + 0.02 * (k % 2)), (0.13, 1.1, 0.025), 6, rot=0.0)
for z0, d0 in ((0.0, 0.0), (0.09, 0.0)):                                                           # due scalini di pietra davanti alla soglia
    box(bm, (0, -(I + T + 0.45 + 0.28 * (1 - z0 * 11)), z0 / 2 + 0.03), (DW + 0.7, 0.3, 0.06 + z0), 1)
box(bm, (-(O + 0.12), -(O - 0.3), H - 0.1), (0.08, 0.08, 0.05), 6)
cyl(bm, (-(O + 0.12), -(O - 0.15), H / 2 + 0.2), 0.035, H - 0.1, 6, 'Z', 8)                       # tubo di scarico della grondaia
box(bm, (0, -(O + 0.1), H + 0.0), (2 * O + 0.1, 0.12, 0.08), 6)                                   # grondaia
# persiane di legno spalancate alla finestra
for sy in (-1, 1):
    box(bm, (wx + 0.28, sy * 0.46, 1.55), (0.03, 0.34, 0.54), 3, rot=sy * 0.5)
# interni: bidone, fune, secchio, coperta arrotolata, lampada appesa con cavo
cyl(bm, (-I + 0.45, 1.0 - 0.1, 0.45), 0.24, 0.9, 4, 'Z', 12)                                      # bidone arrugginito
cyl(bm, (-I + 0.45, 1.0 - 0.1, 0.92), 0.25, 0.04, 6, 'Z', 12)
cyl(bm, (0.4, -1.1, 0.12), 0.18, 0.24, 6, 'Z', 12)                                                  # secchio di lamiera
for k in range(6):
    cyl(bm, (1.05, -1.0, 0.06 + k * 0.0), 0.2 - k * 0.02, 0.025, 3, 'Z', 12)                    # matassa di fune
box(bm, (1.0, 0.95, 0.52), (0.5, 0.3, 0.14), 12)                                                  # coperta arrotolata sulla branda
cyl(bm, (0.0, 0.0, H - 0.5), 0.006, 1.0, 10, 'Z', 6)                                              # cavo
cyl(bm, (0.0, 0.0, H - 1.05), 0.1, 0.12, 11, 'Z', 10)                                              # lampadina con paralume
box(bm, (0.0, 0.0, H - 0.97), (0.22, 0.22, 0.03), 6)

# vertex color "Col": sporco in basso (umidita' di risalita e polvere), colature sotto il bordo del tetto, macchie casuali
bmesh.ops.subdivide_edges(bm, edges=list({e for f in bm.faces if f.material_index == 0 for e in f.edges}), cuts=7, use_grid_fill=True)
colL = bm.loops.layers.color.new("Col")
def _h(x, y, z):
    return (math.sin(x * 12.9898 + y * 78.233 + z * 37.719) * 43758.5453) % 1.0
for f in bm.faces:
    for lp in f.loops:
        co = lp.vert.co
        g = 1.0
        if f.material_index == 0:
            z = co.z
            g *= 0.50 + 0.50 * min(1.0, (z / 0.9) ** 0.7)                 # fascia bassa scura
            col = 0.5 * (_h(round(co.x * 3), round(co.y * 3), 0) + _h(round(co.y * 5), round(co.x * 2), 1))
            g *= 0.78 + 0.22 * col                                         # macchie
            if z > H - 0.45:
                g *= 0.80 + 0.2 * _h(round(co.x * 6), round(co.y * 6), 2)   # colature sotto il tetto
            if f.normal.z > 0.5: g = 1.0
        lp[colL] = (g, g * 0.98, g * 0.95, 1.0)
hut = new_obj("Hut", bm, MATS)

# porta di ferro con cerniera: origine sull'asse delle cerniere (lato -X della porta), spessa 5 cm
bm = bmesh.new()
box(bm, (DW / 2, 0, DH / 2), (DW - 0.02, 0.05, DH - 0.02), 5)
box(bm, (DW / 2, -0.03, DH / 2), (DW - 0.22, 0.02, DH - 0.22), 4)
box(bm, (DW - 0.12, -0.04, 1.0), (0.04, 0.04, 0.14), 6)        # maniglia
box(bm, (DW - 0.12, -0.05, 1.0), (0.14, 0.03, 0.03), 6)
for z in (0.25, 1.0, 1.8):
    box(bm, (0.0, 0.0, z), (0.05, 0.07, 0.14), 6)             # cerniere
box(bm, (DW / 2, -0.04, 1.6), (0.4, 0.015, 0.25), 9)           # targa stencil
door = new_obj("HutDoor", bm, MATS, loc=(-DW / 2, -(I + T / 2), 0))
for o in bpy.data.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True)
print("HUT", OUT, os.path.getsize(OUT))
