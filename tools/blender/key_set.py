"""Chiavi del gioco (ordine titolare 24/12, riga 422): chiave vera in piedi (anello in alto, asta in basso, mappa dentata) con targhetta colorata appesa all'anello.
Cinque varianti: key_lab (rosso), key_office (blu), key_ls (verde), key_dc (giallo), key_reactor (viola). Altezza 0.27 m, origine al centro.
blender --background --python tools/blender/key_set.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
def mat(n, c, r, m, em=0.0):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if em > 0:
        b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = em
    return x
VARS = {"key_lab": (0.8, 0.07, 0.05), "key_office": (0.1, 0.3, 0.85), "key_ls": (0.1, 0.6, 0.2), "key_dc": (0.95, 0.75, 0.05), "key_reactor": (0.6, 0.12, 0.75), "key_mine": (0.15, 0.75, 0.9)}
bpy.ops.wm.read_factory_settings(use_empty=True)
for name, tag in VARS.items():
    bm = bmesh.new()
    def box(c, sz, k):
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r["verts"]: v.co = Vector((v.co.x*sz[0], v.co.y*sz[1], v.co.z*sz[2])) + Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = k
    def torus(c, R, r, k, nu=24, nv=8):          # anello nel piano XZ (asse Y)
        vs = []
        for i in range(nu):
            a = 2*math.pi*i/nu
            row = []
            for j in range(nv):
                b = 2*math.pi*j/nv
                rr = R + r*math.cos(b)
                row.append(bm.verts.new((c[0] + rr*math.cos(a), c[1] + r*math.sin(b), c[2] + rr*math.sin(a))))
            vs.append(row)
        for i in range(nu):
            for j in range(nv):
                f = bm.faces.new((vs[i][j], vs[(i+1) % nu][j], vs[(i+1) % nu][(j+1) % nv], vs[i][(j+1) % nv]))
                f.material_index = k
    torus((0, 0, 0.1), 0.048, 0.012, 0)            # anello
    box((0, 0, 0.045), (0.034, 0.02, 0.022), 0)    # colletto
    box((0, 0, -0.04), (0.02, 0.012, 0.17), 0)     # asta
    box((0, 0, -0.095), (0.012, 0.014, 0.06), 0)   # rinforzo asta
    for (dx, dz, w, h) in [(0.024, -0.085, 0.03, 0.02), (0.02, -0.112, 0.024, 0.02), (0.028, -0.132, 0.036, 0.022)]:
        box((dx, 0, dz), (w, 0.012, h), 0)         # denti
    box((0.0, 0.0, -0.138), (0.02, 0.012, 0.006), 0)
    box((0.07, 0.0, 0.07), (0.05, 0.01, 0.075), 1)  # targhetta colorata
    box((0.07, 0.0, 0.07), (0.03, 0.012, 0.02), 2)  # etichetta bianca
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    me.materials.append(mat("brass", (0.62, 0.46, 0.12), 0.35, 0.9))
    me.materials.append(mat("tag", tag, 0.5, 0.0, 0.35))
    me.materials.append(mat("label", (0.9, 0.9, 0.85), 0.6, 0.0))
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for ob in bpy.data.objects: ob.select_set(ob is o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True, use_selection=True)
    bpy.data.objects.remove(o); print("OK", name)
