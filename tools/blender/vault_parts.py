"""Sala campioni (_build_vault di convoy.gd): vault_tomb = sarcofago di cemento con zoccolo, specchiature, coperchio d'acciaio con rivetti, fasce di seta e telaio della teca (il vetro e il campione restano in codice);
vault_niche = nicchia per un sigillo con cornice d'acciaio, fondo incassato, mensola e viti. Coordinate scritte come in Godot (x,y,z), convertite in Blender (x,-z,y). Origine a terra, fronte verso +Z.
blender --background --python tools/blender/vault_parts.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.32, 0.34, 0.35), 0.55, 0.3); mat("concrete", (0.46, 0.45, 0.42), 0.95, 0.0); mat("silk", (0.82, 0.8, 0.74), 0.95, 0.0)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def gb(c, s, key, bev=0.0):
    return box((c[0], -c[2], c[1]), (s[0], s[2], s[1]), key, bev)
def gcz(c, rad, ln, key, seg=10):
    return cyl((c[0], -c[2], c[1]), rad, ln, key, 'Z', seg)
def tomb():
    gb((0, 0.05, 0), (2.7, 0.1, 1.5), "dark", 0.01)
    gb((0, 0.5, 0), (2.4, 0.8, 1.2), "concrete", 0.035)
    for sg in (-1, 1):
        for k in range(3): gb((-0.8 + k * 0.8, 0.5, sg * 0.605), (0.64, 0.5, 0.025), "grey", 0.01)
    for sx in (-1, 1): gb((sx * 1.2, 0.5, 0), (0.025, 0.5, 0.7), "grey", 0.01)
    gb((0, 0.95, 0), (2.6, 0.1, 1.4), "steel", 0.02)
    for k in range(13):
        x = -1.2 + k * 0.2
        for sz in (-0.65, 0.65): gcz((x, 1.01, sz), 0.018, 0.02, "dark")
    for sx in (-1, 1):
        for k in range(6): gcz((sx * 1.25, 1.01, -0.55 + k * 0.22), 0.018, 0.02, "dark")
    for x in (-0.85, 0.7, 1.0):      # fasce di seta che avvolgono il sarcofago
        gb((x, 0.5, 0), (0.1, 0.82, 1.24), "silk", 0.012); gb((x, 1.0, 0), (0.1, 0.03, 1.44), "silk")
    gb((0, 1.025, 0), (1.12, 0.05, 0.72), "dark", 0.01)          # base della teca
    for sx in (-1, 1):
        for sz in (-1, 1): gb((sx * 0.52, 1.27, sz * 0.32), (0.04, 0.5, 0.04), "steel", 0.006)
    gb((0, 1.52, 0), (1.12, 0.04, 0.72), "steel", 0.01)
    gb((0, 0.75, 0.62), (0.5, 0.14, 0.012), "yellow")             # targhetta
    done("vault_tomb")
def niche():
    for sx in (-1, 1): gb((sx * 0.5, 1.5, 0.05), (0.1, 1.3, 0.14), "steel", 0.01)
    for sy in (-1, 1): gb((0, 1.5 + sy * 0.6, 0.05), (1.1, 0.1, 0.14), "steel", 0.01)
    gb((0, 1.5, 0.0), (0.9, 1.1, 0.06), "dark", 0.005)
    gb((0, 0.84, 0.13), (0.96, 0.05, 0.3), "steel", 0.01)
    for sx in (-1, 1):
        for sy in (-1, 1): gcz((sx * 0.5, 1.5 + sy * 0.6, 0.13), 0.014, 0.02, "grey", 8)
    done("vault_niche")
tomb(); niche()
