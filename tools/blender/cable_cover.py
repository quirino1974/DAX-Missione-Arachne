"""Passacavi da pavimento (img 35/36, 'estremita nere che sporgono'): rampa di gomma 3,0 x 0,42 m con pendenze alle testate, tre canali, strisce gialle, cavi che
entrano nei canali alle estremita. Sostituisce il fascio di cavi appoggiato a terra. blender --background --python tools/blender/cable_cover.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("cb", (0.02, 0.02, 0.15), 0.6, 0.0); mat("cr", (0.5, 0.03, 0.02), 0.6, 0.0); mat("cy", (0.6, 0.45, 0.03), 0.6, 0.0)
L, Wd, H = 3.0, 0.42, 0.055
body = prism([(-Wd / 2, 0.0), (Wd / 2, 0.0), (Wd / 2 - 0.02, H * 0.8), (Wd / 2 - 0.06, H), (-Wd / 2 + 0.06, H), (-Wd / 2 + 0.02, H * 0.8)], -L / 2 + 0.25, L / 2 - 0.25)
fin(body, "rubber", 0.004)
for sg in (-1, 1):
    ramp = prism([(-Wd / 2, 0.0), (Wd / 2, 0.0), (Wd / 2 - 0.06, H * 0.0 + 0.002), (-Wd / 2 + 0.06, 0.002)], 0, 0.01)
    bpy.data.objects.remove(ramp, do_unlink=True)
    bm = bmesh.new()
    x0, x1 = sg * (L / 2 - 0.25), sg * L / 2
    vs = [bm.verts.new(v) for v in [(x0, -Wd / 2, 0), (x0, Wd / 2, 0), (x0, Wd / 2 - 0.06, H), (x0, -Wd / 2 + 0.06, H), (x1, -Wd / 2, 0), (x1, Wd / 2, 0), (x1, Wd / 2 - 0.06, 0.004), (x1, -Wd / 2 + 0.06, 0.004)]]
    for f in ([0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [3, 2, 6, 7], [0, 3, 7, 4], [1, 5, 6, 2]):
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    me = bpy.data.meshes.new("r"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("r", me); bpy.context.scene.collection.objects.link(o); fin(o, "rubber", 0.0)
for k in (-1, 0, 1):
    box((0, k * 0.11, H + 0.001), (L - 0.5, 0.012, 0.004), "dark")                 # scanalature dei canali
for sg in (-1, 1):
    box((sg * (L / 2 - 0.4), 0, H + 0.002), (0.18, Wd - 0.14, 0.004), "yellow")       # strisce di segnalazione
    box((sg * (L / 2 - 0.65), 0, H + 0.002), (0.18, Wd - 0.14, 0.004), "yellow")
    for k, key in enumerate(("cb", "cr", "cy")):                                          # cavi che entrano nel passacavi
        cyl((sg * (L / 2 + 0.12), (k - 1) * 0.11, 0.014), 0.011, 0.26, key, 'X', 6)
export("cable_cover")
