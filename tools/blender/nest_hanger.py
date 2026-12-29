"""Supporto del nido di uova davanti alla porta nucleare (voce 100, 25/12): travi a doppio T da parete a parete del pozzo, quattro catene a maglie alternate con occhielli,
anello di fissaggio attorno alla testa del nido. Origine = centro del piano di attacco del nido (stesso punto del nodo NidoUova), la trave e' 0,95 m sopra, lunga 7,8 m lungo Y di Blender (= asse Z del gioco).
blender --background --python tools/blender/nest_hanger.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
from mathutils import Matrix, Vector
mat("chain", (0.34, 0.33, 0.31), 0.45, 0.85)
L = 7.8
ZB = 0.98                                    # centro della trave
box((0, 0, ZB + 0.09), (0.14, L, 0.02), "steel", 0.002)         # ala alta
box((0, 0, ZB - 0.09), (0.14, L, 0.02), "steel", 0.002)         # ala bassa
box((0, 0, ZB), (0.012, L, 0.16), "steel", 0.002)               # anima
for s in (-1, 1):
    yy = s * (L / 2 - 0.01)
    box((0, yy, ZB), (0.24, 0.02, 0.34), "dark", 0.003)         # piastra di testa contro la parete
    for bx in (-0.08, 0.08):
        for bz in (-0.12, 0.12):
            cyl((bx, yy - s * 0.02, ZB + bz), 0.014, 0.025, "chain", 'Y', 6)   # bulloni
    for k in (-1, 1):                                            # fazzoletti di rinforzo
        box((0, s * (L / 2 - 0.35), ZB + k * 0.17), (0.012, 0.5, 0.012), "steel", 0.001, 0.0, 0.0)
for y in (-2.3, -1.2, 1.2, 2.3):
    box((0, y, ZB), (0.012, 0.012, 0.2), "steel", 0.001)        # irrigidimenti dell'anima (nervature sottili)
    box((0, y, ZB), (0.1, 0.012, 0.15), "steel", 0.001)
def link(c, d, n, k):
    bpy.ops.mesh.primitive_torus_add(major_segments=10, minor_segments=5, major_radius=0.026, minor_radius=0.0065, location=(0, 0, 0))
    o = bpy.context.active_object
    o.scale = (1.0, 1.7, 1.0)
    Y = d.normalized(); Z = n.normalized(); X = Y.cross(Z)
    m = Matrix(((X.x, Y.x, Z.x, c.x), (X.y, Y.y, Z.y, c.y), (X.z, Y.z, Z.z, c.z), (0, 0, 0, 1)))
    o.matrix_world = m @ Matrix.Diagonal((1.0, 1.7, 1.0, 1.0))
    o.scale = (1.0, 1.7, 1.0) if False else o.scale
    return fin(o, "chain", 0.0)
def chain(p0, p1):
    p0 = Vector(p0); p1 = Vector(p1)
    d = p1 - p0
    ln = d.length
    u = d / ln
    t = Vector((1, 0, 0)) if abs(u.x) < 0.9 else Vector((0, 1, 0))
    n1 = (t - u * t.dot(u)).normalized()
    n2 = u.cross(n1).normalized()
    n = int(ln / 0.047)
    for k in range(n):
        c = p0 + u * (0.0235 + k * (ln - 0.047) / max(1, n - 1))
        link(c, u, n1 if k % 2 == 0 else n2, k)
anchors = [(-0.85, -0.85), (0.85, -0.85), (-0.85, 0.85), (0.85, 0.85)]
for ax, ay in anchors:
    lug = (0.0, 0.5 if ay > 0 else -0.5, ZB - 0.1)
    box((0.0, lug[1], ZB - 0.115), (0.05, 0.08, 0.02), "dark", 0.002)            # staffa di attacco sotto l'ala
    cyl((0.0, lug[1], ZB - 0.145), 0.016, 0.04, "chain", 'Y', 8)                    # grillo
    chain((0.0, lug[1], ZB - 0.15), (ax, ay, 0.06))
    box((ax, ay, 0.045), (0.07, 0.07, 0.014), "dark", 0.002)                         # piastrina con occhiello sull'anello
bpy.ops.mesh.primitive_torus_add(major_segments=36, minor_segments=8, major_radius=1.2, minor_radius=0.03, location=(0, 0, 0.02))
fin(bpy.context.active_object, "dark", 0.0)
export("nest_hanger")
