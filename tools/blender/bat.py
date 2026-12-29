"""Pipistrello proprio (riga 332): corpo, testa con orecchie, piedi con artigli, due ali articolate (dita e membrana) con origine alla spalla,
cosi' in Godot si animano ruotando WipL / WingR. Esporta tools/blender/src/bat.glb (nodi: Body, WingL, WingR).
blender --background --python tools/blender/bat.py"""
import bpy, bmesh, math, os
from mathutils import Vector

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "src", "bat.glb"))
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, col, rough=0.9):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    return m

FUR = mat("fur", (0.10, 0.075, 0.06))
SKIN = mat("membrane", (0.06, 0.045, 0.045), 0.7)
CLAW = mat("claw", (0.35, 0.3, 0.25), 0.5)

def obj(name, me, m, loc=(0, 0, 0)):
    o = bpy.data.objects.new(name, me)
    o.location = loc
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(m)
    return o

def ellipsoid(bm, c, r, segs=12, rings=8):
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    verts = [v for v in bm.verts if getattr(v, "tag", False) is False]
    return verts

def add_sphere(bm, c, sx, sy, sz, segs=12, rings=8):
    before = set(bm.verts)
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    for v in bm.verts:
        if v not in before:
            v.co = Vector((v.co.x * sx + c[0], v.co.y * sy + c[1], v.co.z * sz + c[2]))

def add_cone(bm, base, tip, r, segs=6):
    before = set(bm.verts)
    d = tip - base
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=0.002, depth=d.length)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix()
    mid = (base + tip) / 2
    for v in bm.verts:
        if v not in before:
            v.co = rot @ v.co + mid

# --- corpo (asse del volo: -Y avanti; Z su)
me = bpy.data.meshes.new("Body")
bm = bmesh.new()
add_sphere(bm, (0, 0, 0), 0.032, 0.062, 0.03)               # torace
add_sphere(bm, (0, -0.075, 0.006), 0.026, 0.03, 0.024)      # testa
add_sphere(bm, (0, -0.1, 0.0), 0.012, 0.014, 0.01, 8, 5)    # muso
add_cone(bm, Vector((-0.014, -0.082, 0.024)), Vector((-0.022, -0.09, 0.07)), 0.011)   # orecchie
add_cone(bm, Vector((0.014, -0.082, 0.024)), Vector((0.022, -0.09, 0.07)), 0.011)
for sx in (-1, 1):
    add_cone(bm, Vector((sx * 0.016, 0.05, -0.01)), Vector((sx * 0.02, 0.085, -0.03)), 0.006)   # piedi
bm.to_mesh(me)
bm.free()
body = obj("Body", me, FUR)

# --- ali: origine alla spalla (x = +-0.03), apertura circa 0.34 m in totale
def wing(name, side):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    sh = Vector((0, 0, 0))
    # dita (ossa) a ventaglio verso l'esterno: punte nel piano XY, leggermente piegate
    tips = [Vector((0.17 * side, -0.07, 0.0)), Vector((0.19 * side, -0.01, -0.01)), Vector((0.15 * side, 0.06, -0.01)), Vector((0.09 * side, 0.1, -0.005))]
    wrist = Vector((0.085 * side, -0.045, 0.004))
    add_cone(bm, sh, wrist, 0.005)
    for t in tips:
        mid = wrist.lerp(t, 0.5) + Vector((0, 0, 0.004))
        add_cone(bm, wrist, mid, 0.0035, 5)
        add_cone(bm, mid, t, 0.0025, 5)
    # membrana: triangoli tra spalla, polso, punte e fianco
    pts = [sh, wrist] + tips + [Vector((0.02 * side, 0.07, -0.015))]
    vs = [bm.verts.new(p) for p in pts]
    for i in range(len(vs) - 1):
        try:
            bm.faces.new((vs[0], vs[i], vs[i + 1]) if side > 0 else (vs[0], vs[i + 1], vs[i]))
        except ValueError:
            pass
    # lato inferiore (doppia faccia per il rendering senza culling)
    for i in range(len(vs) - 1):
        try:
            bm.faces.new((vs[0], vs[i + 1], vs[i]) if side > 0 else (vs[0], vs[i], vs[i + 1]))
        except ValueError:
            pass
    bm.to_mesh(me)
    bm.free()
    return obj(name, me, SKIN, (0.028 * side, 0.0, 0.01))

wl = wing("WingL", -1)
wr = wing("WingR", 1)
for o in (body, wl, wr):
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True)
print("BAT", OUT, os.path.getsize(OUT))
