"""Transennamento del tombino aperto (manhole.gd): barrier_post (paletto 0,9 m con base zavorrata e cappuccio), traffic_cone (cono stradale con base quadra e due fasce riflettenti, altezza 0,5 m), hazard_sign (cartello giallo 0,5 x 0,35 con bordo e due gambe che arrivano a terra; origine al centro del cartello, a 0,72 m).
blender --background --python tools/blender/manhole_cordon.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("cone_or", (0.95, 0.35, 0.05), 0.55, 0.0)
mat("refl", (0.9, 0.9, 0.85), 0.35, 0.2)
mat("signy", (0.9, 0.75, 0.05), 0.5, 0.1)
def mk(name, fn):
    del OBJS[:]
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    fn(); export(name)
def post():
    cyl((0, 0, 0.45), 0.02, 0.9, "dark", 'Z', 10, 0.002)
    cyl((0, 0, 0.02), 0.11, 0.04, "dark", 'Z', 16, 0.004)      # base zavorrata
    cyl((0, 0, 0.05), 0.04, 0.03, "dark", 'Z', 12, 0.003)      # raccordo
    cyl((0, 0, 0.905), 0.03, 0.02, "yellow", 'Z', 10, 0.003)   # cappuccio
    cyl((0, 0, 0.78), 0.027, 0.04, "yellow", 'Z', 10, 0.002)   # anello per il nastro
def cone():
    box((0, 0, 0.015), (0.4, 0.4, 0.03), "dark", 0.01)          # base quadra in gomma
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, segments=24, radius1=0.17, radius2=0.025, depth=0.47)
    for v in bm.verts: v.co.z += 0.265
    me = bpy.data.meshes.new("cone"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("cone", me); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    fin(o, "cone_or", 0.0)
    cyl((0, 0, 0.30), 0.0775, 0.07, "refl", 'Z', 24, 0.0)       # fasce riflettenti (cilindri conici approssimati)
    cyl((0, 0, 0.19), 0.1175, 0.05, "refl", 'Z', 24, 0.0)
    cyl((0, 0, 0.505), 0.03, 0.02, "cone_or", 'Z', 12, 0.002)
def sign():
    box((0, 0, 0), (0.5, 0.02, 0.35), "signy", 0.006)
    box((0, -0.011, 0), (0.46, 0.004, 0.31), "dark", 0.0)       # cornice nera
    box((0, -0.0135, 0), (0.44, 0.003, 0.29), "signy", 0.0)
    for x in (-0.19, 0.19):
        cyl((x, 0.02, -0.4475), 0.012, 0.55, "steel", 'Z', 8, 0.002)   # gambe
        box((x, 0.02, -0.714), (0.14, 0.04, 0.012), "steel", 0.002)  # piedini
mk("barrier_post", post); mk("traffic_cone", cone); mk("hazard_sign", sign)
