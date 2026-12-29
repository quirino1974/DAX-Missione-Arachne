"""Radio da campo portatile (stile militare anni 80, tipo zaino con cornetta) e fumogeno a mano (riga 362).
radio.glb: scatola metallica con manopole, display a LED, antenna a frusta, cornetta con cavo a spirale, cinghie, stencil.
smoke_grenade.glb: corpo cilindrico con fascia, anello di sicurezza, leva, spoletta, fascia di colore blu (dipinta con materiale), stencil in rilievo.
blender --background --python tools/blender/radio.py"""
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
def build(name, mats, fn):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ms = [mat(*m) for m in mats]
    bm = bmesh.new()
    def add(r, mi):
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = mi
    def box(c, s, mi, bev=0.0):
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r["verts"]: v.co = Vector((v.co.x*s[0]+c[0], v.co.y*s[1]+c[1], v.co.z*s[2]+c[2]))
        add(r, mi)
        if bev > 0:
            es = set(e for f in set(f for v in r["verts"] for f in v.link_faces) for e in f.edges)
            bmesh.ops.bevel(bm, geom=list(es), offset=bev, segments=2, affect='EDGES')
    def cyl(c, r0, r1, h, mi, axis='Z', seg=14):
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r0, radius2=r1, depth=h)
        rot = {'Z': Matrix.Identity(4), 'X': Matrix.Rotation(math.pi/2, 4, 'Y'), 'Y': Matrix.Rotation(math.pi/2, 4, 'X')}[axis]
        for v in r["verts"]: v.co = rot @ v.co + Vector(c)
        add(r, mi)
    fn(box, cyl)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in ms: me.materials.append(m)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for ob in bpy.data.objects: ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True)
    print("RAD", name, os.path.getsize(os.path.join(BASE, name + ".glb")))

def radio(box, cyl):
    box((0, 0, 0.14), (0.32, 0.12, 0.28), 0, 0.012)               # corpo
    box((0, -0.062, 0.14), (0.28, 0.01, 0.24), 1, 0.004)           # pannello frontale
    for k in range(3):
        cyl((-0.09 + k * 0.09, -0.075, 0.08), 0.02, 0.02, 0.025, 2, 'Y', 12)    # manopole
        box((-0.09 + k * 0.09, -0.088, 0.08), (0.004, 0.006, 0.03), 3)
    box((0, -0.07, 0.2), (0.16, 0.006, 0.05), 4)                    # display LED verde
    for k in range(4):
        box((-0.07 + k * 0.045, -0.071, 0.2), (0.025, 0.004, 0.035), 5)     # cifre
    for k in range(6):
        box((0.0, -0.072, 0.025 + k * 0.0), (0.0, 0.0, 0.0), 0) if False else None
    for k in range(8):
        box((0.08, -0.067, 0.1 + k * 0.012), (0.07, 0.004, 0.006), 2)       # griglia altoparlante
    cyl((0.12, 0.02, 0.28), 0.012, 0.012, 0.03, 2, 'Z', 10)         # attacco antenna
    cyl((0.12, 0.02, 0.58), 0.004, 0.0015, 0.6, 2, 'Z', 6)          # antenna a frusta
    box((-0.17, 0, 0.14), (0.02, 0.1, 0.12), 2, 0.004)              # gancio cinghia
    box((0.17, 0, 0.14), (0.02, 0.1, 0.12), 2, 0.004)
    for z in (0.09, 0.19):
        box((0, 0.062, z), (0.34, 0.012, 0.03), 6, 0.003)            # cinghie
    # cornetta
    box((0.0, -0.14, 0.06), (0.05, 0.04, 0.16), 2, 0.008)
    cyl((0.0, -0.14, 0.145), 0.03, 0.03, 0.04, 2, 'Z', 10)
    cyl((0.0, -0.14, -0.02), 0.03, 0.03, 0.04, 2, 'Z', 10)
    for k in range(10):                                              # cavo a spirale
        cyl((0.08 + 0.01 * k, -0.1, 0.2 - k * 0.012), 0.008, 0.008, 0.016, 2, 'X', 8)
    box((-0.1, -0.067, 0.24), (0.07, 0.004, 0.02), 7)                # targhetta stencil
def grenade(box, cyl):
    cyl((0, 0, 0.07), 0.028, 0.028, 0.14, 0, 'Z', 18)                # corpo
    cyl((0, 0, 0.07), 0.0295, 0.0295, 0.035, 1, 'Z', 18)             # fascia blu
    cyl((0, 0, 0.145), 0.026, 0.02, 0.015, 2, 'Z', 14)               # spalla
    cyl((0, 0, 0.16), 0.012, 0.012, 0.025, 2, 'Z', 10)               # spoletta
    box((0.012, 0, 0.14), (0.06, 0.012, 0.012), 2, 0.002)            # leva
    cyl((0.03, 0, 0.12), 0.02, 0.02, 0.004, 2, 'Y', 12)              # anello di sicurezza
    cyl((0, 0, 0.002), 0.028, 0.028, 0.006, 2, 'Z', 18)
    box((0, -0.0295, 0.1), (0.04, 0.003, 0.012), 3)                  # stencil in rilievo
    box((0, -0.0295, 0.04), (0.035, 0.003, 0.008), 3)
build("radio", [("radio_body", (0.2, 0.24, 0.16), 0.6, 0.3), ("radio_panel", (0.1, 0.12, 0.09), 0.5, 0.2), ("radio_dark", (0.03, 0.03, 0.03), 0.5, 0.6),
                ("radio_mark", (0.8, 0.8, 0.7), 0.7), ("radio_led", (0.05, 0.2, 0.05), 0.3, 0.0, (0.2, 1.0, 0.3), 2.0), ("radio_digit", (0.1, 0.9, 0.2), 0.3, 0.0, (0.3, 1.0, 0.3), 4.0),
                ("webbing", (0.18, 0.2, 0.12), 0.9), ("stencil", (0.9, 0.85, 0.2), 0.7)], radio)
build("smoke_grenade", [("gren_body", (0.22, 0.26, 0.2), 0.6, 0.3), ("gren_blue", (0.1, 0.35, 0.9), 0.5), ("gren_steel", (0.5, 0.5, 0.52), 0.35, 0.9), ("gren_mark", (0.9, 0.9, 0.8), 0.7)], grenade)
