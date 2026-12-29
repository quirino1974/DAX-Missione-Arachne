"""Centine della galleria d'ingresso della miniera (righe 350/351): centina in legno (due montanti 0,24 m, trave di coronamento con incastri, mensole diagonali, cunei, chiodature, listelli)
e centina in acciaio (montanti a doppio T con ali, trave a doppio T, piastre di giunzione con bulloni, tiranti). Piano XZ, spessore lungo Y; origine al centro del piede.
blender --background --python tools/blender/mine_frames.py"""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("timber", (0.24, 0.15, 0.08), 0.9, 0.0); mat("timberd", (0.15, 0.09, 0.05), 0.95, 0.0); mat("iron", (0.3, 0.14, 0.07), 0.8, 0.5)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def timber():
    for sx in (-1, 1):
        x = sx * 1.64
        box((x, 0, 1.7), (0.24, 0.24, 3.4), "timber", 0.012)
        box((x, 0.0, 0.05), (0.34, 0.34, 0.1), "timberd", 0.01)                          # basamento
        box((x - sx * 0.14, 0.0, 3.0), (0.06, 0.26, 0.4), "timberd", 0.006, 0.0)       # cuneo
        for z in (0.8, 1.6, 2.4):
            cyl((x + sx * 0.0, -0.125, z), 0.018, 0.02, "iron", 'Y', 8)               # chiodi a testa larga
        box((x - sx * 0.5, 0.0, 2.9), (0.9, 0.14, 0.14), "timber", 0.008, 0.0, sx * 0.0)  # mensola
    box((0, 0, 3.32), (3.5, 0.24, 0.22), "timber", 0.012)                                 # coronamento
    for sx in (-1, 1):
        # mensole diagonali (puntoni) fra montante e trave
        d = bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx * 1.25, 0.0, 3.0))
        o = bpy.context.active_object; o.scale = (0.8, 0.16, 0.12); o.rotation_euler = (0, sx * math.radians(-45), 0)
        fin(o, "timber", 0.006, False)
    box((0, -0.13, 3.32), (3.46, 0.012, 0.02), "iron")
    done("mine_frame_timber")
def steel():
    for sx in (-1, 1):
        x = sx * 1.62
        box((x, 0, 1.7), (0.04, 0.12, 3.4), "iron", 0.003)                                 # anima
        for fy in (-0.07, 0.07): box((x, fy, 1.7), (0.3, 0.025, 3.4), "iron", 0.004)       # ali
        box((x, 0.0, 0.04), (0.4, 0.3, 0.04), "iron", 0.004)                               # piastra di base
        for bx in (-0.14, 0.14):
            cyl((x + bx, -0.12, 0.04), 0.018, 0.03, "steel", 'Y', 6)
    box((0, 0, 3.32), (3.5, 0.04, 0.16), "iron", 0.003)
    for zz in (3.25, 3.39): box((0, 0, zz), (3.5, 0.15, 0.025), "iron", 0.004)
    for sx in (-1, 1):                                                                      # piastre di giunzione
        box((sx * 1.5, -0.085, 3.2), (0.5, 0.02, 0.5), "iron", 0.006)
        for bx in (-0.18, 0.0, 0.18):
            for bz in (-0.18, 0.18):
                cyl((sx * 1.5 + bx, -0.105, 3.2 + bz), 0.02, 0.025, "steel", 'Y', 6)
    box((0, -0.0, 3.1), (3.2, 0.012, 0.012), "dark")                                        # tirante
    done("mine_frame_steel")
timber(); steel()
