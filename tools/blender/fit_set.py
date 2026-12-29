"""Barattolo dei gettoni della sala giochi e fune d'acciaio dell'ascensore al posto dei cilindri lisci (voci 30/59, dev DC). La superficie 'concrete' riceve il materiale dal codice.
Barattolo r 0,1 h 0,2 con fondo, spalla, ghiera e gettoni in cima; fune a sei trefoli attorcigliati, alta 1 (il codice la allunga).
blender --background --python tools/blender/fit_set.py"""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("concrete", (0.6, 0.5, 0.25), 0.4, 0.6)
def reset():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
cyl((0, 0, -0.092), 0.092, 0.016, "concrete", 'Z', 20, 0.004)
cyl((0, 0, -0.015), 0.1, 0.14, "concrete", 'Z', 20, 0.012)
cyl((0, 0, 0.063), 0.082, 0.022, "concrete", 'Z', 20, 0.006)
for z in (0.078, 0.09):
    cyl((0, 0, z), 0.09, 0.007, "concrete", 'Z', 20, 0.002)
for k in range(7):
    a = k * 2.4
    r = 0.015 + 0.007 * k
    o = box((0, 0, 0), (0.038, 0.038, 0.006), "concrete", add=False)
    bpy.data.objects.remove(o, do_unlink=True)
    cyl((math.cos(a) * r, math.sin(a) * r, 0.097 + 0.0012 * k), 0.022, 0.005, "brass", 'Z', 12)
export("token_jar"); reset()
# fune: trefoli a elica (un giro ogni 0,25 m)
for s in range(6):
    cu = bpy.data.curves.new("s", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = 0.009; cu.bevel_resolution = 0
    sp = cu.splines.new("POLY"); n = 32; sp.points.add(n)
    for i in range(n + 1):
        t = i / n
        a = s * math.tau / 6 + t * math.tau * 4
        sp.points[i].co = (math.cos(a) * 0.0135, math.sin(a) * 0.0135, t - 0.5, 1)
    o = bpy.data.objects.new("s", cu); bpy.context.scene.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    fin(bpy.context.active_object, "concrete")
export("lift_cable")
