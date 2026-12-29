"""Cabinato da sala giochi proprio (riga 333): fianchi sagomati in legno e metallo, cornice dello schermo, schermo CRT leggermente curvo (oggetto "Screen"),
insegna ("Marquee"), pannello comandi inclinato con joystick e due pulsanti, sportello gettoniera con feritoia, battitacco, piedini, bordi smussati.
Gli oggetti "Screen" e "Marquee" ricevono in Godot materiali emissivi (titolo del gioco). Dimensioni 0,72 x 0,85 x 1,80 m. Origine al centro del pavimento.
blender --background --python tools/blender/arcade.py"""
import bpy, bmesh, math, os
from mathutils import Vector

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props", "arcade_cabinet.glb"))
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, col, rough=0.7, metal=0.0, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = 1.0
    return m

WOOD = mat("wood_dark", (0.16, 0.07, 0.04), 0.65)
BLACK = mat("black_trim", (0.025, 0.025, 0.03), 0.5)
METAL = mat("metal", (0.55, 0.56, 0.58), 0.35, 1.0)
RED = mat("red_btn", (0.8, 0.05, 0.04), 0.3)
YEL = mat("yellow_btn", (0.9, 0.7, 0.05), 0.3)
SCR = mat("screen", (0.02, 0.05, 0.03), 0.15)
MARQ = mat("marquee", (0.9, 0.85, 0.6), 0.4)
SLOT = mat("coin_door", (0.35, 0.05, 0.04), 0.4, 0.6)

def obj(name, bm, m):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(m)
    return o

def box(bm, c, s):
    r = bmesh.ops.create_cube(bm, size=1.0)
    for v in r["verts"]:
        v.co = Vector((v.co.x * s[0] + c[0], v.co.y * s[1] + c[1], v.co.z * s[2] + c[2]))
    return r["verts"]

def bevel_all(bm, w=0.008):
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=w, segments=2, affect='EDGES')

# --- profilo laterale (Y = profondita' avanti -, Z = altezza): sagoma classica a gradini
prof = [(-0.42, 0.0), (0.42, 0.0), (0.42, 1.80), (0.20, 1.80), (0.20, 1.52), (-0.02, 1.38), (-0.02, 1.04), (-0.34, 0.98), (-0.42, 0.92)]
def side(x):
    bm = bmesh.new()
    vs = [bm.verts.new((x, p[0], p[1])) for p in prof]
    bm.faces.new(vs if x > 0 else vs[::-1])
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=0.035)
    return bm
body = obj("SideL", side(-0.36), WOOD)
body2 = obj("SideR", side(0.36), WOOD)
# traversa posteriore, fondo, ripiano comandi, cornice schermo (nero), tetto
bm = bmesh.new()
box(bm, (0, 0.40, 0.9), (0.72, 0.03, 1.8))        # retro
box(bm, (0, 0.0, 0.06), (0.72, 0.84, 0.12))       # zoccolo
box(bm, (0, -0.2, 0.99), (0.72, 0.42, 0.05))      # piano dei comandi (inclinato sotto)
box(bm, (0, 0.31, 1.79), (0.72, 0.22, 0.04))      # tetto
bevel_all(bm, 0.006)
frame = obj("Frame", bm, WOOD)
bm = bmesh.new()
box(bm, (0.0, -0.03, 1.26), (0.66, 0.05, 0.50))   # cornice nera attorno allo schermo
box(bm, (0.0, -0.17, 0.80), (0.72, 0.30, 0.10))   # pannello frontale basso
bevel_all(bm, 0.005)
trim = obj("Trim", bm, BLACK)
# schermo CRT: griglia curva (bombatura verso l'esterno)
bm = bmesh.new()
nx, nz = 12, 9
sw, sh = 0.52, 0.40
grid = []
for j in range(nz + 1):
    row = []
    for i in range(nx + 1):
        u = i / nx - 0.5
        v = j / nz - 0.5
        y = -0.06 - 0.025 * (1 - (2 * u) ** 2) * (1 - (2 * v) ** 2)
        row.append(bm.verts.new((u * sw, y, 1.26 + v * sh)))
    grid.append(row)
for j in range(nz):
    for i in range(nx):
        bm.faces.new((grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1]))
bm.normal_update()
for f in bm.faces:
    if f.normal.y > 0:
        f.normal_flip()
uvl = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for lp in f.loops:
        co = lp.vert.co
        lp[uvl].uv = ((co.x / sw) + 0.5, (co.z - 1.26) / sh + 0.5)
screen = obj("Screen", bm, SCR)
# insegna illuminata sopra lo schermo
bm = bmesh.new()
box(bm, (0, -0.02, 1.64), (0.66, 0.05, 0.20))
marq = obj("Marquee", bm, MARQ)
# comandi: joystick e pulsanti, gettoniera
bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.014, radius2=0.011, depth=0.08)
for v in bm.verts:
    v.co = Vector((v.co.x - 0.14, v.co.y - 0.26, v.co.z + 1.05 + 0.0))
stick = obj("StickShaft", bm, METAL)
bm = bmesh.new()
bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.03)
for v in bm.verts:
    v.co = Vector((v.co.x - 0.14, v.co.y - 0.26, v.co.z + 1.115))
ball = obj("StickBall", bm, RED)
bm = bmesh.new()
for k, x in enumerate((0.07, 0.15)):
    bmesh.ops.create_cone(bm, cap_ends=True, segments=14, radius1=0.026, radius2=0.026, depth=0.02)
    pass
btn = []
for k, (x, mm) in enumerate(((0.06, YEL), (0.14, RED))):
    b2 = bmesh.new()
    bmesh.ops.create_cone(b2, cap_ends=True, segments=14, radius1=0.026, radius2=0.024, depth=0.025)
    for v in b2.verts:
        v.co = Vector((v.co.x + x, v.co.y - 0.28, v.co.z + 1.02))
    btn.append(obj("Button%d" % k, b2, mm))
bm.free()
bm = bmesh.new()
box(bm, (0.0, -0.325, 0.72), (0.20, 0.03, 0.24))
box(bm, (0.0, -0.343, 0.76), (0.02, 0.01, 0.07))
coin = obj("CoinDoor", bm, SLOT)
# battitacco e piedini
bm = bmesh.new()
box(bm, (0, -0.0, 0.015), (0.76, 0.88, 0.03))
for sx in (-0.33, 0.33):
    for sy in (-0.38, 0.38):
        box(bm, (sx, sy, -0.0), (0.04, 0.04, 0.02))
base = obj("Base", bm, BLACK)
for o in bpy.data.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True)
print("ARC", OUT, os.path.getsize(OUT))
