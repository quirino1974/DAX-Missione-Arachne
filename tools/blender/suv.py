# Fuoristrada MDSC LAB (Blender). Fronte verso +Y (nel gioco -Z), larghezza X, origine a terra al centro.
# Uso: blender -b --python suv.py -- <uscita.glb>
import os, sys
_D = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(_D, "_mdsc_head.py")).read(), "head", "exec"), globals())
SZ = 1024
MATS["orange"] = newmat("Arancio", (0.8, 0.3, 0.05), 0.0, 0.6)
MATS["olive"] = newmat("Oliva", (0.2, 0.25, 0.14), 0.0, 0.7)
EXTRA_KIND = {"Vernice": ((0.27, 0.34, 0.24), (0.5, 0.5, 0.45), 0.5, 0.0),
              "Arancio": ((0.8, 0.3, 0.05), (0.5, 0.4, 0.3), 0.6, 0.0),
              "Oliva": ((0.2, 0.25, 0.14), (0.4, 0.4, 0.3), 0.7, 0.0)}
L, W = 4.6, 1.95
WY = [1.4, -1.4]

def prism(prof, hw, key, bevel=0.05, seg=2):
    vs = [(-hw, p[0], p[1]) for p in prof] + [(hw, p[0], p[1]) for p in prof]
    n = len(prof)
    fs = [list(range(n))[::-1], [n + i for i in range(n)]]
    for i in range(n):
        j = (i + 1) % n
        fs.append([i, j, n + j, n + i])
    me = bpy.data.meshes.new("pr")
    me.from_pydata(vs, [], fs)
    me.update()
    o = bpy.data.objects.new("pr", me)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return fin(o, key, bevel, seg)

# ---- scocca bassa con passaruota
low = raw_box((0, 0, 0.7), (W, L, 0.72))
fin(low, "paint", 0.12, 3)
for sx in (1, -1):
    for wy in WY:
        cut(low, raw_cyl((sx * (W / 2 - 0.05), wy, 0.38), 0.5, 0.5, "X", 28))
box((0, 0, 0.33), (W - 0.3, L - 0.5, 0.18), "trim", 0.02)
# ---- cabina: profilo rastremato con parabrezza inclinato
PROF = [(1.1, 1.0), (0.5, 1.74), (-1.95, 1.78), (-2.2, 1.0)]
prism(PROF, 0.88, "paint", 0.07, 2)
CEN = (0.0, 1.4)
def slope(pa, pb, wx, inset, thick, key, off, bevel=0):
    dy, dz = pb[0] - pa[0], pb[1] - pa[1]
    ln = math.hypot(dy, dz)
    ty, tz = dy / ln, dz / ln
    ny, nz = tz, -ty
    my, mz = (pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2
    if (my - CEN[0]) * ny + (mz - CEN[1]) * nz < 0:
        ny, nz = -ny, -nz
    th = math.atan2(tz, ty) - math.pi / 2 + math.pi / 2
    return box((0, my + ny * off, mz + nz * off), (wx, ln - 2 * inset, thick), key, bevel, rot=(math.atan2(tz, ty), 0, 0))
slope(PROF[0], PROF[1], 1.55, 0.1, 0.01, "trim", 0.004)
g = slope(PROF[0], PROF[1], 1.45, 0.14, 0.012, "glass", 0.012)
slope(PROF[2], PROF[3], 1.4, 0.1, 0.01, "trim", 0.004)
slope(PROF[2], PROF[3], 1.3, 0.14, 0.012, "glass", 0.012)
for sx in (1, -1):
    for y0, y1 in ((0.3, -0.62), (-0.74, -1.62), (-1.74, -2.0)):
        yc, ln = (y0 + y1) / 2, abs(y0 - y1)
        top = 1.62 if y0 < 0.2 else 1.66
        box((sx * 0.882, yc, (1.18 + top) / 2), (0.008, ln + 0.05, top - 1.18 + 0.05), "trim", 0)
        box((sx * 0.886, yc, (1.2 + top) / 2), (0.012, ln, top - 1.2), "glass", 0, seg=1)
# ---- cofano, griglia, fari, paraurti
box((0, 1.55, 1.08), (1.75, 1.15, 0.05), "paint", 0.02)
for sx in (-1, 1):
    box((sx * 0.45, 1.7, 1.115), (0.4, 0.5, 0.02), "trim", 0)
box((0, L / 2 + 0.005, 0.78), (1.1, 0.05, 0.3), "trim", 0.01)
for k in range(4):
    box((0, L / 2 + 0.03, 0.68 + k * 0.08), (1.0, 0.02, 0.03), "steel", 0, seg=1)
for sx in (1, -1):
    box((sx * 0.76, L / 2 - 0.02, 0.86), (0.34, 0.06, 0.2), "trim", 0.02)
    box((sx * 0.76, L / 2 + 0.015, 0.86), (0.28, 0.03, 0.15), "lamp", 0.008)
    box((sx * 0.62, L / 2 + 0.07, 0.46), (0.14, 0.05, 0.08), "lamp", 0.01)
box((0, L / 2 + 0.07, 0.46), (W - 0.1, 0.2, 0.24), "trim", 0.06, seg=2)
box((0, L / 2 + 0.1, 0.4), (0.9, 0.06, 0.14), "steel", 0.01)
# ---- retro
box((0, -L / 2 - 0.06, 0.46), (W - 0.1, 0.2, 0.24), "trim", 0.06, seg=2)
for sx in (1, -1):
    box((sx * 0.8, -L / 2 + 0.0, 0.92), (0.26, 0.05, 0.3), "red", 0.01)
box((0.1, -L / 2 - 0.08, 0.98), (0.3, 0.16, 0.3), "trim", 0.02)      # supporto della ruota di scorta
# ---- porte: fessure, maniglie, specchietti, predellini
for sx in (1, -1):
    for y in (0.34, -0.7, -1.7):
        box((sx * (W / 2 + 0.003), y, 0.72), (0.012, 0.02, 0.6), "trim", 0)
    for y in (-0.5, -1.5):
        box((sx * (W / 2 + 0.01), y, 1.0), (0.025, 0.16, 0.03), "steel", 0.004)
    box((sx * 1.04, 0.36, 1.32), (0.12, 0.2, 0.14), "trim", 0.03)
    box((sx * 0.95, 0.36, 1.3), (0.1, 0.03, 0.03), "trim", 0)
    box((sx * 1.04, 0.0, 0.36), (0.1, 1.66, 0.04), "trim", 0.01)
# ---- ruote: modelli a parte (wheels_mdsc.py), piazzate nel gioco da scripts/level/wheels.gd (anche la scorta)
# ---- portapacchi con attrezzatura
for sx in (1, -1):
    box((sx * 0.72, -0.85, 1.84), (0.04, 2.3, 0.04), "trim", 0)
    for y in (-1.8, -0.3):
        box((sx * 0.72, y, 1.81), (0.04, 0.04, 0.06), "trim", 0)
for y in (-1.95, -1.3, -0.65, 0.0):
    box((0, y, 1.86), (1.5, 0.04, 0.04), "trim", 0)
box((-0.3, -0.5, 2.08), (0.7, 0.5, 0.4), "orange", 0.05)
box((-0.3, -0.5, 2.3), (0.4, 0.04, 0.03), "trim", 0)
cyl((0.32, -1.2, 2.06), 0.17, 0.85, "olive", "Y", 14, 0.03)
box((0.25, -0.1, 2.05), (0.4, 0.14, 0.34), "olive", 0.03)
box((0, 0.2, 1.93), (1.3, 0.06, 0.08), "lamp", 0.01)
box((0, 0.2, 1.88), (1.34, 0.1, 0.04), "trim", 0)
cyl((0.8, -2.0, 2.45), 0.01, 1.2, "steel", "Z", 6, 0)
cyl((0.8, -2.0, 1.9), 0.04, 0.08, "trim", "Z", 10, 0.006)
# ---- decalcomanie
for sx, rows in ((1, ((0, 0, 1), (1, 0, 0), (0, 1, 0))), (-1, ((0, 0, -1), (-1, 0, 0), (0, 1, 0)))):
    text("MDSC LAB", 0.17, Vector((sx * (W / 2 + 0.012), -0.18, 0.62)), rows, "mdsc")      # Sulla porta, fra le battute (prima finiva sul passaruota posteriore)
text("MDSC LAB", 0.2, Vector((0, L / 2 + 0.07, 0.4)), ((-1, 0, 0), (0, 0, -1), (0, 1, 0))) if False else None
exec(compile(open(os.path.join(_D, "_mdsc_tail.py")).read(), "tail", "exec"), globals())
