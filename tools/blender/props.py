# Attrezzature di galleria MDSC (Blender): quadro elettrico, ventilatore con condotto, bombole, martello pneumatico,
# perforatrice, vagoncino, casse, tubazione a parete. Origine al pavimento, fronte verso -Y Blender (= +Z nel gioco).
# Uso: PROP=<nome> blender -b --python props.py -- <uscita.glb>      (SZ opzionale)
import os, sys
_D = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(_D, "_mdsc_head.py")).read(), "head", "exec"), globals())
import bmesh
PROP = os.environ.get("PROP", "cabinet")
SZ = int(os.environ.get("SZ", "1024"))
OBJNAME = PROP
BEVEL_MIN = 0
MATS.update({
    "olive": newmat("Oliva", (0.2, 0.25, 0.15), 0.0, 0.6),
    "orange": newmat("Arancio", (0.8, 0.32, 0.04), 0.0, 0.5),
    "rust": newmat("Ruggine", (0.3, 0.13, 0.06), 0.4, 0.75),
    "yellow": newmat("Giallo", (0.85, 0.65, 0.04), 0.0, 0.5),
    "green": newmat("Verde", (0.08, 0.35, 0.12), 0.0, 0.45),
    "wood": newmat("Legno", (0.35, 0.22, 0.1), 0.0, 0.8),
    "rock": newmat("Roccia", (0.12, 0.1, 0.09), 0.0, 0.9),
    "grey": newmat("Grigio", (0.25, 0.27, 0.28), 0.0, 0.6),
    "teal": newmat("Petrolio", (0.12, 0.3, 0.3), 0.3, 0.55),
    "beige": newmat("Beige", (0.68, 0.64, 0.5), 0.0, 0.55),
    "tan": newmat("Sabbia", (0.6, 0.47, 0.4), 0.15, 0.7),
    "gdg": newmat("Verdastro", (0.3, 0.36, 0.26), 0.2, 0.7),
    "conc": newmat("Cemento", (0.52, 0.52, 0.5), 0.0, 0.92),
    "conc2": newmat("Cemento2", (0.44, 0.44, 0.42), 0.0, 0.94),
})
EXTRA_KIND = {
    "Sabbia": ((0.6, 0.47, 0.4), (0.33, 0.2, 0.12), 0.72, 0.15),
    "Verdastro": ((0.3, 0.36, 0.26), (0.4, 0.28, 0.15), 0.72, 0.2),
    "Cemento": ((0.52, 0.52, 0.5), (0.3, 0.3, 0.28), 0.92, 0.0),
    "Cemento2": ((0.44, 0.44, 0.42), (0.26, 0.26, 0.24), 0.94, 0.0),
    "Petrolio": ((0.12, 0.3, 0.3), (0.35, 0.4, 0.3), 0.6, 0.3),
    "Beige": ((0.68, 0.64, 0.5), (0.45, 0.4, 0.28), 0.55, 0.0),
    "Oliva": ((0.2, 0.25, 0.15), (0.45, 0.45, 0.35), 0.6, 0.0),
    "Arancio": ((0.8, 0.32, 0.04), (0.55, 0.45, 0.3), 0.5, 0.0),
    "Ruggine": ((0.17, 0.1, 0.07), (0.38, 0.2, 0.1), 0.8, 0.45),
    "Giallo": ((0.85, 0.65, 0.04), (0.5, 0.4, 0.2), 0.5, 0.0),
    "Verde": ((0.08, 0.35, 0.12), (0.4, 0.45, 0.35), 0.45, 0.0),
    "Legno": ((0.35, 0.22, 0.1), (0.45, 0.3, 0.15), 0.8, 0.0),
    "Roccia": ((0.1, 0.085, 0.07), (0.22, 0.19, 0.15), 0.92, 0.0),
    "Grigio": ((0.25, 0.27, 0.28), (0.5, 0.5, 0.5), 0.6, 0.0),
    "Vernice": ((0.3, 0.36, 0.3), (0.5, 0.5, 0.45), 0.5, 0.0),
    "Acciaio": ((0.35, 0.36, 0.38), (0.6, 0.6, 0.62), 0.5, 0.85),
}
import bmesh
from mathutils import Vector as V

def cone(c, r0, r1, d, key, axis="Z", verts=24):
    rot = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r0, radius2=r1, depth=d, location=c, rotation=rot)
    return fin(bpy.context.object, key, 0.003)

def blob(c, s, key, seed=0):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, location=c)
    o = bpy.context.object
    bm = bmesh.new(); bm.from_mesh(o.data)
    for v in bm.verts:
        k = 1 + 0.25 * math.sin(v.co.x * 9 + seed) * math.cos(v.co.y * 7 + seed * 2) + 0.12 * math.sin(v.co.z * 11 + seed)
        v.co = V((v.co.x * s[0] * k, v.co.y * s[1] * k, v.co.z * s[2] * k))
    bm.to_mesh(o.data); bm.free()
    return fin(o, key, 0)

def chunk(c, s, key, seed=0):
    """sasso angolare (ico a bassa suddivisione, vertici spostati a caso): minerale grezzo, non sacchi"""
    import random
    r = random.Random(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, location=c)
    o = bpy.context.object
    bm = bmesh.new(); bm.from_mesh(o.data)
    for v in bm.verts:
        k = r.uniform(0.7, 1.25)
        v.co = V((v.co.x * s[0] * k, v.co.y * s[1] * k, v.co.z * s[2] * k))
    bm.to_mesh(o.data); bm.free()
    o.rotation_euler = (r.uniform(0, 6), r.uniform(0, 6), r.uniform(0, 6))
    return fin(o, key, 0)

def hose(pts, r, key, verts=8):
    """tubo flessibile lungo una spezzata di punti"""
    for a, b in zip(pts[:-1], pts[1:]):
        a, b = V(a), V(b)
        d = b - a
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d.length, location=(a + b) / 2)
        o = bpy.context.object
        o.rotation_euler = V((0, 0, 1)).rotation_difference(d.normalized()).to_euler()
        fin(o, key, 0)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=verts, ring_count=4, radius=r, location=b)
        fin(bpy.context.object, key, 0)

F = -1.0     # il fronte guarda verso -Y

def cabinet():
    box((0, 0, 0.72), (0.8, 0.35, 1.44), "olive", 0.02, seg=2)
    box((0, F * 0.18, 0.72), (0.72, 0.02, 1.34), "olive", 0.012)                      # sportello
    for i in range(9):                                                                  # feritoie di ventilazione
        box((0, F * 0.192, 0.2 + i * 0.03), (0.4, 0.006, 0.012), "trim", 0.002)
    box((0.3, F * 0.2, 0.75), (0.04, 0.03, 0.22), "steel", 0.006)                        # maniglia
    for i, k in enumerate(("red", "yellow", "green")):
        cyl((-0.22 + i * 0.11, F * 0.195, 1.2), 0.025, 0.014, k if k != "red" else "red", "Y", 16, 0.002)
    cyl((0.15, F * 0.195, 1.15), 0.07, 0.014, "decal", "Y", 24, 0.002)                  # strumento
    box((0.15, F * 0.2, 1.15), (0.004, 0.004, 0.05), "trim", 0)
    text("400V", 0.07, (0.0, F * 0.192, 0.55), [[1, 0, 0], [0, 0, -1], [0, 1, 0]], "decal")
    text("MDSC LAB", 0.035, (0.0, F * 0.192, 0.42), [[1, 0, 0], [0, 0, -1], [0, 1, 0]], "decal")
    for sx in (-0.2, 0.0, 0.2):                                                         # canaline e cavi
        cyl((sx, 0.0, 1.62), 0.03, 0.4, "steel", "Z", 12, 0.004)
    hose([(0.28, 0.1, 1.2), (0.38, 0.2, 0.8), (0.4, 0.3, 0.2), (0.45, 0.55, 0.0)], 0.018, "trim")
    box((0, 0, 0.03), (0.86, 0.4, 0.06), "trim", 0.01)

def fan():
    cyl((0, 0, 0.55), 0.43, 0.5, "olive", "Y", 40, 0.03)
    cyl((0, F * 0.0, 0.55), 0.36, 0.52, "trim", "Y", 32, 0.01)
    bpy.ops.mesh.primitive_torus_add(major_segments=24, minor_segments=6, major_radius=0.42, minor_radius=0.025, location=(0, F * 0.27, 0.55), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.object, "steel", 0)
    for r in (0.12, 0.24, 0.36):
        bpy.ops.mesh.primitive_torus_add(major_segments=24, minor_segments=6, major_radius=r, minor_radius=0.008, location=(0, F * 0.275, 0.55), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.object, "steel", 0)
    for i in range(10):                                                                  # griglia radiale
        a = i * math.pi / 5
        box((math.cos(a) * 0.21, F * 0.275, 0.55 + math.sin(a) * 0.21), (0.42, 0.012, 0.012), "steel", 0, rot=(0, -a, 0))
    for i in range(7):                                                                   # pale
        a = i * 2 * math.pi / 7
        box((math.cos(a) * 0.17, F * 0.1, 0.55 + math.sin(a) * 0.17), (0.3, 0.02, 0.1), "grey", 0.005, rot=(0.0, -a, 0.0))
    cyl((0, F * 0.15, 0.55), 0.07, 0.15, "steel", "Y", 20, 0.01)
    for sx in (-0.3, 0.3):
        box((sx, 0, 0.1), (0.1, 0.5, 0.2), "trim", 0.015)
    box((0, 0.0, 0.2), (0.7, 0.1, 0.05), "trim", 0.01)
    cyl((0, 0.95, 0.55), 0.31, 1.4, "grey", "Y", 28, 0.01)                              # condotto flessibile
    for i in range(10):
        bpy.ops.mesh.primitive_torus_add(major_segments=24, minor_segments=6, major_radius=0.31, minor_radius=0.018, location=(0, 0.3 + i * 0.14, 0.55), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.object, "steel", 0)
    box((0.42, F * 0.05, 0.3), (0.1, 0.16, 0.14), "yellow", 0.01)                        # scatola di comando
    hose([(0.42, F * 0.05, 0.3), (0.5, 0.1, 0.1), (0.55, 0.6, 0.02)], 0.015, "trim")

def cylinders():
    cols = ["green", "blue", "red"]
    for i in range(3):
        x = -0.26 + i * 0.26
        cyl((x, 0, 0.5), 0.115, 1.0, cols[i], "Z", 32, 0.01)
        cone((x, 0, 1.09), 0.115, 0.04, 0.18, cols[i])
        cyl((x, 0, 1.22), 0.035, 0.1, "steel", "Z", 12, 0.004)
        cyl((x, 0, 1.3), 0.055, 0.04, "steel", "Z", 12, 0.003)
        cyl((x + 0.06, 0, 1.25), 0.025, 0.03, "red", "X", 12, 0.002)
        cyl((x, 0, 1.0), 0.118, 0.08, "yellow" if i != 2 else "decal", "Z", 32, 0.002)   # fascia
        cyl((x, 0, 0.02), 0.12, 0.05, "trim", "Z", 32, 0.004)
        text("O2" if i == 0 else ("N2" if i == 1 else "H2"), 0.07, (x, F * 0.1185, 0.55), [[1, 0, 0], [0, 0, -1], [0, 1, 0]], "decal")
    box((0, F * 0.0, 0.8), (0.82, 0.02, 0.04), "trim", 0.004)
    box((0, F * 0.0, 0.35), (0.82, 0.02, 0.04), "trim", 0.004)
    box((0, 0.13, 0.55), (0.9, 0.04, 1.1), "wood", 0.01)

def jackhammer():
    cyl((0, 0, 0.4), 0.05, 0.8, "steel", "Z", 16, 0.006)
    box((0, 0, 0.78), (0.15, 0.15, 0.3), "orange", 0.03, seg=2)
    box((0, 0, 0.95), (0.3, 0.12, 0.06), "trim", 0.02)
    cyl((-0.15, 0, 0.95), 0.03, 0.12, "rubber", "X", 12, 0.004)
    cyl((0.15, 0, 0.95), 0.03, 0.12, "rubber", "X", 12, 0.004)
    cyl((0, 0, 0.12), 0.022, 0.26, "steel", "Z", 8, 0.004)
    cone((0, 0, 0.0), 0.0, 0.025, 0.04, "steel", "Z", 8)
    hose([(0.0, 0.09, 0.85), (0.1, 0.3, 0.7), (0.15, 0.6, 0.3), (0.3, 1.0, 0.04)], 0.02, "trim")
    box((0, F * 0.075, 0.78), (0.1, 0.006, 0.12), "yellow", 0.002)
    for i in range(3):
        box((0, 0, 0.62 + i * 0.03), (0.07, 0.07, 0.012), "steel", 0.003)

def drill():
    for i in range(3):
        a = i * 2 * math.pi / 3
        hose([(math.sin(a) * 0.45, math.cos(a) * 0.45, 0.02), (math.sin(a) * 0.1, math.cos(a) * 0.1, 1.2)], 0.025, "steel")
    cyl((0, 0, 1.2), 0.09, 0.3, "orange", "Z", 20, 0.015)
    box((0, 0, 1.15), (0.25, 0.2, 0.32), "orange", 0.03)
    cyl((0, 0, 1.0), 0.02, 1.2, "steel", "Z", 10, 0.004)
    cyl((0, 0, 1.55), 0.06, 0.1, "steel", "Z", 12, 0.004)
    box((0, 0.6, 0.15), (0.55, 0.45, 0.3), "olive", 0.03, seg=2)                         # compressore
    cyl((0.18, 0.6, 0.35), 0.07, 0.12, "steel", "Z", 12, 0.004)
    hose([(0.0, 0.6, 0.3), (0.0, 0.3, 0.15), (0.0, 0.1, 0.9)], 0.022, "trim")
    box((0, F * 0.0 + 0.38, 0.17), (0.4, 0.01, 0.1), "yellow", 0.002)
    for sx in (-0.2, 0.2):
        cyl((sx, 0.6, 0.0), 0.06, 0.04, "rubber", "X", 14, 0.004)

def ore_cart():
    MATS["rock"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.035, 0.03, 0.027, 1)      # Minerale scuro (sembrava gesso)
    EXTRA_KIND["Roccia"] = ((0.03, 0.026, 0.023), (0.09, 0.06, 0.04), 0.7, 0.15)
    # vagoncino da miniera: telaio a longheroni, cassone rastremato con nervature e rivetti, 4 ruote a raggi con flangia, respingenti, gancio, carico di minerale
    for sx in (-0.38, 0.38):                                                             # longheroni
        box((sx, 0, 0.3), (0.07, 1.7, 0.1), "steel", 0.01)
    for sy in (-0.55, 0.55):
        box((0, sy, 0.3), (0.84, 0.08, 0.08), "steel", 0.01)                             # traverse
    for sy in (-0.5, 0.5):
        cyl((0, sy, 0.22), 0.03, 1.0, "steel", "X", 12, 0.004)                           # assali
    # ruote: modello a parte (wheels_mdsc.py, ruota ferroviaria), piazzato nel gioco da scripts/level/wheels.gd
    # cassone: fondo, pareti inclinate verso l'esterno, orlo rinforzato
    box((0, 0, 0.42), (0.95, 1.35, 0.05), "rust", 0.01)
    for sx in (-1, 1):
        box((sx * 0.52, 0, 0.7), (0.05, 1.45, 0.62), "rust", 0.012, rot=(0, sx * -0.14, 0))
        box((sx * 0.6, 0, 1.0), (0.09, 1.55, 0.06), "steel", 0.012)                       # orlo
    for sy in (-1, 1):
        box((0, sy * 0.72, 0.72), (1.02, 0.05, 0.66), "rust", 0.012, rot=(sy * 0.1, 0, 0))
        box((0, sy * 0.77, 1.0), (1.22, 0.07, 0.06), "steel", 0.012)
    for z in (0.55, 0.78):                                                               # nervature orizzontali
        for sx in (-1, 1):
            box((sx * 0.55, 0, z), (0.04, 1.5, 0.045), "steel", 0.006, rot=(0, sx * -0.14, 0))
    for sy in (-0.5, 0, 0.5):                                                            # montanti verticali
        for sx in (-1, 1):
            box((sx * 0.56, sy, 0.72), (0.04, 0.06, 0.6), "steel", 0.006, rot=(0, sx * -0.14, 0))
    for sy in (-1, 1):                                                                   # respingenti e gancio
        cyl((0, sy * 0.92, 0.35), 0.05, 0.14, "steel", "Y", 16, 0.006)
        cyl((0, sy * 0.99, 0.35), 0.09, 0.025, "steel", "Y", 16, 0.004)
    box((0, F * 0.85, 0.27), (0.06, 0.16, 0.03), "steel", 0.006)
    for i in range(26):                                                                  # cumulo di minerale: sassi angolari, piu' alti al centro
        gx = ((i * 5) % 7 - 3) * 0.12
        gy = ((i * 3) % 9 - 4) * 0.13
        hh = 1.0 + 0.2 * (1 - (abs(gx) / 0.45 + abs(gy) / 0.6) / 2) + ((i * 7) % 3) * 0.03
        chunk((gx, gy, hh), (0.13 + 0.03 * (i % 3), 0.12 + 0.03 * (i % 4), 0.1 + 0.02 * (i % 2)), "rock", i)
    for sy in (-0.5, 0.5):                                                               # rivetti sull'orlo
        for k in range(7):
            cyl((-0.5 + k * 0.17, sy * 1.5, 1.03), 0.012, 0.012, "steel", "Z", 8, 0.001)
    for sx in (-1, 1):                                                                   # piastra di rinforzo e catena di traino
        box((sx * 0.57, 0.0, 0.56), (0.02, 0.5, 0.2), "steel", 0.004, rot=(0, sx * -0.14, 0))
    for sx, rows in ((1, ((0, 0, 1), (1, 0, 0), (0, 1, 0))), (-1, ((0, 0, -1), (-1, 0, 0), (0, 1, 0)))):      # Targa col numero, maniglione di spinta, ganci di ribaltamento
        box((sx * 0.6, -0.25, 0.66), (0.02, 0.42, 0.17), "yellow", 0.004, rot=(0, sx * -0.14, 0))
        text("MDSC-12", 0.085, Vector((sx * 0.622, -0.25, 0.66)), rows, "trim")
        for sy in (-0.62, 0.62):
            cyl((sx * 0.62, sy, 0.93), 0.03, 0.05, "steel", "X", 10, 0.004)
            box((sx * 0.6, sy, 0.86), (0.02, 0.04, 0.16), "steel", 0.003, rot=(0, sx * -0.14, 0))
    for sx in (-0.42, 0.42):
        box((sx, 0.86, 0.97), (0.035, 0.2, 0.035), "steel", 0.004)
    cyl((0, 0.96, 0.97), 0.024, 0.9, "steel", "X", 10, 0.004)

def crates():
    def crate(c, s, rz=0.0):
        x, y, z = c
        for k in range(4):                                                              # assi con fessure
            box((x, y, z + (k + 0.5) * s[2] / 4), (s[0], s[1], s[2] / 4 - 0.008), "wood", 0.006, rot=(0, 0, rz))
        for sx in (-1, 1):
            box((x + sx * (s[0] / 2 - 0.03) * math.cos(rz), y + sx * (s[0] / 2 - 0.03) * math.sin(rz), z + s[2] / 2), (0.06, s[1] + 0.02, s[2] + 0.02), "wood", 0.008, rot=(0, 0, rz))
    crate((0, 0, 0), (0.8, 0.5, 0.45))
    crate((0.05, 0.02, 0.45), (0.7, 0.48, 0.4), 0.15)
    crate((-0.9, 0.1, 0), (0.6, 0.5, 0.5), -0.2)
    box((0, F * 0.255, 0.22), (0.4, 0.006, 0.2), "yellow", 0.002)
    text("MDSC LAB", 0.05, (0.0, F * 0.2565, 0.3), [[1, 0, 0], [0, 0, -1], [0, 1, 0]], "trim")
    text("FRAGILE", 0.045, (0.0, F * 0.2565, 0.15), [[1, 0, 0], [0, 0, -1], [0, 1, 0]], "trim")

def pipe():     # tubazione a parete lunga 3 m lungo X, con staffe, flange e una valvola
    cyl((0, 0, 0.3), 0.07, 3.0, "grey", "X", 20, 0.004)
    for x in (-1.45, -0.5, 0.5, 1.45):
        bpy.ops.mesh.primitive_torus_add(major_segments=24, minor_segments=6, major_radius=0.075, minor_radius=0.02, location=(x, 0, 0.3), rotation=(0, math.pi / 2, 0)); fin(bpy.context.object, "steel", 0)
    for x in (-1.0, 0.0, 1.0):
        box((x, 0.05, 0.15), (0.05, 0.05, 0.3), "steel", 0.008)
        box((x, 0.0, 0.23), (0.06, 0.2, 0.025), "steel", 0.004)
    cyl((0.0, F * 0.0, 0.42), 0.03, 0.16, "steel", "Z", 10, 0.004)
    cyl((0.0, F * 0.0, 0.52), 0.1, 0.02, "red", "Z", 16, 0.003)
    cyl((0.0, 0.1, 0.12), 0.025, 3.0, "trim", "X", 8, 0.002)
    box((0.6, 0.0, 0.3), (0.12, 0.17, 0.17), "yellow", 0.015)

def oildrum():   # bidone dell'olio da 200 l: lamiera verniciata con usura, due nervature, bordi arrotolati, due tappi, targa
    var = os.environ.get("DRUM", "blue")
    col = {"blue": (0.07, 0.2, 0.45), "green": (0.08, 0.3, 0.13), "grey": (0.36, 0.38, 0.38), "red": (0.55, 0.05, 0.04)}[var]
    EXTRA_KIND["Vernice"] = (col, (0.45, 0.42, 0.38), 0.45, 0.35)
    R, Hh = 0.29, 0.86
    cyl((0, 0, 0.03 + Hh / 2), R, Hh - 0.03, "paint", "Z", 40, 0.004)
    for z in (0.03, Hh):
        cyl((0, 0, z), R + 0.012, 0.05, "steel", "Z", 40, 0.008)
    for z in (0.3, 0.58):
        bpy.ops.mesh.primitive_torus_add(major_segments=40, minor_segments=8, major_radius=R + 0.002, minor_radius=0.016, location=(0, 0, z)); fin(bpy.context.object, "paint", 0)
    cyl((0, 0, Hh + 0.012), R - 0.03, 0.01, "paint", "Z", 40, 0.003)
    bpy.ops.mesh.primitive_torus_add(major_segments=40, minor_segments=8, major_radius=R - 0.045, minor_radius=0.008, location=(0, 0, Hh + 0.02)); fin(bpy.context.object, "steel", 0)
    cyl((0.11, 0.06, Hh + 0.025), 0.05, 0.03, "steel", "Z", 20, 0.004)
    cyl((0.11, 0.06, Hh + 0.045), 0.035, 0.02, "trim", "Z", 6, 0.003)
    cyl((-0.1, -0.1, Hh + 0.02), 0.025, 0.02, "steel", "Z", 16, 0.003)
    box((0.0, 0.0, Hh + 0.018), (0.015, 0.4, 0.004), "trim", 0.0)
    box((0.0, -R + 0.002, 0.44), (0.18, 0.008, 0.1), "steel", 0.002)
    rows = [[1, 0, 0], [0, 0, -1], [0, 1, 0]]
    if var == "red":
        for k, (sz, key) in enumerate(((0.2, "yellow"), (0.18, "trim"), (0.17, "decal"))):
            bpy.ops.mesh.primitive_cube_add(location=(0, -R + 0.002 - k * 0.0015, 0.6), rotation=(0, math.pi / 4, 0))
            o = bpy.context.object; o.scale = (sz / 2, 0.004, sz / 2); fin(o, key, 0)
        cone((0, -R - 0.004, 0.6), 0.04, 0.0, 0.1, "trim", "Z", 6)
        blob((0, -R - 0.004, 0.57), (0.03, 0.006, 0.03), "trim", 3)
        text("FLAMMABLE", 0.034, (0.0, -R - 0.003, 0.72), rows, "trim")
        text("UN 1993", 0.03, (0.0, -R - 0.003, 0.5), rows, "decal")
    else:
        text("MDSC LAB", 0.045, (0.0, -R - 0.003, 0.5), rows, "decal")
        box((0, -R + 0.0, 0.69), (0.26, 0.01, 0.025), "yellow", 0.002)

def ledlamp():   # lampada LED industriale da miniera: staffa a parete, corpo in alluminio con gabbia metallica, cavo di alimentazione
    box((0, 0.0, 0.0), (0.12, 0.02, 0.22), "steel", 0.004)                              # piastra a muro
    for z in (-0.08, 0.08):
        cyl((0.04, 0.0, z), 0.008, 0.02, "trim", "Y", 8, 0.001)                         # tasselli
    box((0, -0.1, 0.0), (0.04, 0.2, 0.03), "steel", 0.004)                               # braccio
    box((0, -0.21, 0.0), (0.08, 0.04, 0.05), "steel", 0.004)
    cyl((0, -0.27, 0.0), 0.05, 0.64, "grey", "X", 20, 0.004)                             # corpo in alluminio
    box((0, -0.27, -0.036), (0.62, 0.07, 0.012), "trim", 0.002)                          # fondo del corpo (la linea LED e' in Godot)
    for x in (-0.3, 0.3):
        cyl((x, -0.27, 0.0), 0.058, 0.03, "trim", "X", 20, 0.004)                         # testate
    for x in (-0.22, -0.11, 0.0, 0.11, 0.22):                                            # gabbia di protezione
        bpy.ops.mesh.primitive_torus_add(major_segments=20, minor_segments=5, major_radius=0.066, minor_radius=0.0035, location=(x, -0.27, 0.0), rotation=(0, math.pi / 2, 0)); fin(bpy.context.object, "steel", 0)
    for a in (0.5, 1.2, 1.9, 2.6, 3.3, 4.0, 4.7, 5.4):
        cyl((0, -0.27 + 0.066 * math.sin(a), 0.066 * math.cos(a)), 0.0035, 0.6, "steel", "X", 6, 0)
    hose([(-0.3, -0.27, 0.05), (-0.36, -0.2, 0.2), (-0.34, -0.06, 0.4), (-0.3, 0.0, 0.7), (-0.1, 0.0, 1.1), (0.4, 0.0, 1.2)], 0.011, "trim", 8)   # cavo
    for x in (-0.3, -0.1, 0.25):                                                          # fascette del cavo
        box((x, 0.0, 0.0), (0.02, 0.02, 0.02), "steel", 0.0) if False else None
    box((0.4, 0.0, 1.2), (0.03, 0.03, 0.03), "steel", 0.002)

def shed():   # baracca degli attrezzi in assi di legno distinte, con porta, tetto in lamiera ondulata e interno attrezzato. Pianta 5 x 3,6 m, h 2,7; porta sul lato -Y
    import random
    rnd = random.Random(7)
    EXTRA_KIND["Legno2"] = ((0.3, 0.22, 0.14), (0.42, 0.34, 0.24), 0.85, 0.0)
    EXTRA_KIND["Legno3"] = ((0.16, 0.1, 0.05), (0.28, 0.19, 0.1), 0.8, 0.0)
    EXTRA_KIND["Legno"] = ((0.34, 0.2, 0.09), (0.46, 0.32, 0.18), 0.8, 0.0)
    MATS["wood2"] = newmat("Legno2", (0.36, 0.3, 0.22), 0.0, 0.85)
    MATS["wood3"] = newmat("Legno3", (0.2, 0.13, 0.07), 0.0, 0.8)
    MATS["tin"] = newmat("Lamiera", (0.45, 0.47, 0.48), 0.8, 0.5)
    EXTRA_KIND["Lamiera"] = ((0.42, 0.44, 0.45), (0.45, 0.22, 0.1), 0.55, 0.8)
    W_, D_, H_ = 5.0, 3.6, 2.7
    def wk(i):
        r = rnd.random()
        return "wood3" if r < 0.22 else ("wood2" if r < 0.5 else "wood")
    PW = 0.17
    # basamento su travetti
    for x in (-2.2, -0.7, 0.8, 2.2):
        box((x, 0, 0.07), (0.16, D_ + 0.2, 0.14), "wood3", 0.01)
    # pareti: assi verticali distinte con giunti; retro (+Y), lati (+-X), fronte (-Y) con apertura porta
    n = int(W_ / (PW + 0.012))
    for i in range(n):
        x = -W_ / 2 + PW / 2 + i * (PW + 0.012)
        top = H_ - rnd.uniform(0.0, 0.07)
        box((x, D_ / 2, 0.14 + (top - 0.14) / 2), (PW, 0.045, top - 0.14), wk(i), 0.005, rot=(0, 0, rnd.uniform(-0.004, 0.004)))
        if abs(x) > 0.62:
            box((x, -D_ / 2, 0.14 + (top - 0.14) / 2), (PW, 0.045, top - 0.14), wk(i), 0.005, rot=(0, 0, rnd.uniform(-0.004, 0.004)))
    for i in range(n * 0 + 1):
        box((0, -D_ / 2, H_ - 0.35), (1.3, 0.045, 0.7), "wood", 0.005)         # architrave sopra la porta
    m = int(D_ / (PW + 0.012))
    for sx in (-1, 1):
        for i in range(m):
            y = -D_ / 2 + PW / 2 + i * (PW + 0.012)
            top = H_ - rnd.uniform(0.0, 0.07)
            box((sx * W_ / 2, y, 0.14 + (top - 0.14) / 2), (0.045, PW, top - 0.14), wk(i), 0.005, rot=(0, 0, rnd.uniform(-0.004, 0.004)))
    # listelli di rinforzo: montanti agli angoli, traversi orizzontali con chiodi
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((sx * (W_ / 2 + 0.03), sy * (D_ / 2 + 0.03), H_ / 2 + 0.07), (0.12, 0.12, H_ - 0.1), "wood3", 0.008)
    for z in (0.55, 1.4, 2.3):
        for x0 in (-1, 1):
            xs = x0 * 1.6
            box((xs, -D_ / 2 - 0.045, z), (1.75, 0.04, 0.1), "wood3", 0.006)
        box((0, D_ / 2 + 0.045, z), (W_, 0.04, 0.1), "wood3", 0.006)
        for sx in (-1, 1):
            box((sx * (W_ / 2 + 0.045), 0, z), (0.04, D_, 0.1), "wood3", 0.006)
    for z in (0.55, 1.4, 2.3):                                                       # teste dei chiodi
        for xx in (-2.3, -1.4, -0.9, 0.9, 1.4, 2.3):
            cyl((xx, -D_ / 2 - 0.07, z), 0.011, 0.012, "steel", "Y", 6, 0)
        for k in range(8):
            cyl((-2.3 + k * 0.66, D_ / 2 + 0.07, z), 0.011, 0.012, "steel", "Y", 6, 0)
    # porta aperta contro la parete esterna (cardini a sinistra), con traverse e diagonale
    hx, hy = -0.56, -D_ / 2 - 0.09
    th = math.radians(-150)
    dx, dy = math.cos(th), math.sin(th)
    for k in range(6):
        u = 0.09 + k * 0.185
        box((hx + dx * u, hy + dy * u, 1.02 + 0.07), (PW, 0.04, 1.9), wk(k), 0.005, rot=(0, 0, th + math.pi / 2))
    for z in (0.35, 1.8):
        box((hx + dx * 0.55, hy + dy * 0.55 - 0.045 * math.cos(th), z + 0.07), (1.1, 0.04, 0.12), "wood3", 0.006, rot=(0, 0, th + math.pi / 2))
    for z in (0.35, 1.8):
        cyl((hx, hy, z + 0.07), 0.018, 0.14, "steel", "Z", 10, 0.003)
        box((hx + dx * 0.2, hy + dy * 0.2, z + 0.07), (0.4, 0.012, 0.06), "steel", 0.003, rot=(0, 0, th + math.pi / 2))
    cyl((hx + dx * 0.95, hy + dy * 0.95 - 0.06, 1.0), 0.02, 0.1, "steel", "Y", 10, 0.003)
    box((hx + dx * 0.95, hy + dy * 0.95 - 0.1, 1.0), (0.2, 0.025, 0.03), "steel", 0.003, rot=(0, 0, th + math.pi / 2))
    # finestrella sulla parete sinistra: cornice e traversi
    for dy_ in (-1, 1):
        box((-W_ / 2 - 0.06, 0.3 + dy_ * 0.32, 1.65), (0.05, 0.05, 0.6), "wood3", 0.006)
    for dz_ in (-1, 1):
        box((-W_ / 2 - 0.06, 0.3, 1.65 + dz_ * 0.3), (0.05, 0.7, 0.05), "wood3", 0.006)
    # tetto: falda in lamiera ondulata con gronda e arcarecci
    tilt = math.radians(8)
    for i in range(30):
        x = -W_ / 2 - 0.3 + i * (W_ + 0.6) / 29
        box((x, 0.05, H_ + 0.32), (0.205, D_ + 0.8, 0.035), "tin", 0.004, rot=(tilt, 0, 0))
        box((x + 0.05, 0.05, H_ + 0.345), (0.04, D_ + 0.8, 0.02), "tin", 0.003, rot=(tilt, 0, 0))
    for y in (-1.6, -0.5, 0.6, 1.7):
        box((0, y, H_ + 0.12 + (0.05 - y * 0.0) * 0.0), (W_ + 0.4, 0.1, 0.1), "wood3", 0.008)
    box((0, -D_ / 2 - 0.4, H_ + 0.28), (W_ + 0.7, 0.05, 0.04), "steel", 0.004)
    cyl((0, -D_ / 2 - 0.45, H_ + 0.2), 0.04, W_ + 0.6, "steel", "X", 10, 0.003)       # gronda
    # interno: banco con morsa, scaffale metallico con casse, pannello attrezzi, estintore, cassette
    box((1.4, 1.3, 0.9), (1.7, 0.7, 0.06), "wood", 0.008)
    for sx in (-0.75, 0.75):
        for sy in (-0.28, 0.28):
            box((1.4 + sx, 1.3 + sy, 0.45), (0.07, 0.07, 0.9), "wood3", 0.006)
    box((1.4, 1.3, 0.35), (1.6, 0.6, 0.03), "wood2", 0.004)
    box((1.9, 1.15, 1.0), (0.14, 0.1, 0.12), "steel", 0.006)                          # morsa
    cyl((1.9, 1.05, 1.0), 0.015, 0.12, "steel", "Y", 8, 0.002)
    box((1.9, 1.0, 1.02), (0.04, 0.02, 0.1), "steel", 0.002)
    box((1.0, 1.3, 0.97), (0.34, 0.24, 0.1), "orange", 0.012)                       # cassetta attrezzi
    box((1.0, 1.3, 1.04), (0.14, 0.03, 0.03), "steel", 0.003)
    for k in range(3):
        box((-0.3 + k * 0.0, 1.3, 0.0), (0.001, 0.001, 0.001), "steel", 0) if False else None
    # pannello attrezzi alla parete di fondo con sagome: martello, chiavi, pala, piccone
    box((1.4, D_ / 2 - 0.06, 1.65), (1.5, 0.03, 0.8), "wood2", 0.005)
    box((1.0, D_ / 2 - 0.09, 1.7), (0.06, 0.03, 0.45), "wood3", 0.004)          # manico martello
    box((1.0, D_ / 2 - 0.09, 1.95), (0.2, 0.04, 0.07), "steel", 0.006)
    for k in range(4):
        box((1.25 + k * 0.1, D_ / 2 - 0.09, 1.7 - k * 0.03), (0.025, 0.02, 0.3 - k * 0.03), "steel", 0.003)   # chiavi
    box((1.85, D_ / 2 - 0.09, 1.55), (0.04, 0.03, 0.75), "wood3", 0.004)         # pala
    box((1.85, D_ / 2 - 0.09, 1.15), (0.2, 0.025, 0.25), "steel", 0.006)
    box((2.1, D_ / 2 - 0.09, 1.65), (0.04, 0.03, 0.8), "wood3", 0.004)           # piccone
    box((2.1, D_ / 2 - 0.09, 2.0), (0.5, 0.03, 0.05), "steel", 0.005)
    # scaffale metallico a sinistra
    for sx in (-2.3, -1.3):
        for sy in (1.55, 1.05):
            box((sx, sy, 0.95), (0.05, 0.05, 1.9), "steel", 0.004)
    for z in (0.3, 0.95, 1.6):
        box((-1.8, 1.3, z), (1.1, 0.55, 0.03), "grey", 0.004)
    for k, (x, z, c) in enumerate(((-2.1, 0.46, "olive"), (-1.6, 0.46, "grey"), (-1.9, 1.11, "orange"), (-1.4, 1.11, "olive"), (-2.1, 1.76, "grey"))):
        box((x, 1.3, z), (0.38, 0.36, 0.3), c, 0.015)
        box((x, 1.3 - 0.19, z + 0.05), (0.2, 0.01, 0.04), "yellow", 0.002)
    cyl((-0.4, 1.5, 0.28), 0.08, 0.5, "red", "Z", 16, 0.01)                         # estintore
    cyl((-0.4, 1.5, 0.56), 0.03, 0.06, "steel", "Z", 8, 0.003)
    box((-0.4, 1.5, 0.62), (0.03, 0.1, 0.03), "steel", 0.003)

def robot():   # robot di servizio usurato (MDSC SERVICE UNIT): cingoli, torso a pannelli con griglia e ruggine, testa con display spento, braccio destro penzolante, antenna storta. Fronte -Y, h 1,5 m
    import random
    r = random.Random(4)
    for sx in (-0.3, 0.3):                                                    # cingoli
        box((sx, 0.0, 0.14), (0.2, 0.8, 0.28), "trim", 0.03, seg=2)
        for k in range(7):
            box((sx, -0.34 + k * 0.113, 0.02), (0.22, 0.05, 0.03), "grey", 0.004)
        for yy in (-0.3, 0.3):
            cyl((sx, yy, 0.14), 0.12, 0.22, "steel", "X", 20, 0.008)
    box((0, 0.0, 0.32), (0.62, 0.7, 0.1), "grey", 0.012)                       # telaio
    box((0, 0.0, 0.6), (0.7, 0.55, 0.5), "olive", 0.03, seg=2)                 # corpo
    box((0, -0.28, 0.6), (0.5, 0.02, 0.34), "grey", 0.008)                      # pannello frontale
    for k in range(5):
        box((0, -0.292, 0.47 + k * 0.045), (0.34, 0.012, 0.018), "trim", 0.002)  # griglia
    box((-0.15, -0.292, 0.75), (0.1, 0.012, 0.06), "yellow", 0.003)
    box((0.12, -0.292, 0.75), (0.08, 0.012, 0.06), "rust", 0.003)
    box((0.0, -0.292, 0.88), (0.3, 0.012, 0.07), "yellow", 0.003)               # targa
    box((0, 0.0, 1.0), (0.52, 0.42, 0.34), "gdg", 0.03, seg=2)                 # torace
    box((0, -0.215, 1.0), (0.3, 0.012, 0.2), "trim", 0.004)
    for yy in (-0.0,):
        box((0.0, -0.22, 1.05), (0.2, 0.01, 0.04), "rust", 0.002)
    cyl((0, 0.0, 1.2), 0.07, 0.1, "steel", "Z", 14, 0.006)                      # collo
    box((0, -0.02, 1.34), (0.38, 0.3, 0.26), "tan", 0.04, seg=2)               # testa
    box((0, -0.175, 1.35), (0.3, 0.02, 0.12), "trim", 0.006)                    # display spento
    box((-0.07, -0.186, 1.355), (0.05, 0.006, 0.03), "teal", 0.001)
    box((0.07, -0.186, 1.355), (0.05, 0.006, 0.03), "teal", 0.001)
    cyl((0.13, 0.05, 1.56), 0.008, 0.3, "steel", "Z", 6, 0.001)                  # antenna storta
    # braccia: la sinistra piegata con pinza, la destra penzola
    box((-0.42, 0.0, 1.0), (0.12, 0.14, 0.28), "grey", 0.015)
    box((-0.45, -0.12, 0.88), (0.08, 0.28, 0.08), "steel", 0.008, rot=(0.5, 0, 0))
    for sx in (-0.03, 0.03):
        box((-0.45 + sx, -0.3, 0.79), (0.02, 0.1, 0.05), "steel", 0.002)
    box((0.42, 0.0, 1.0), (0.12, 0.14, 0.28), "grey", 0.015)
    box((0.46, 0.04, 0.72), (0.08, 0.1, 0.5), "steel", 0.008, rot=(0.0, 0.1, 0.0))
    box((0.47, 0.06, 0.44), (0.06, 0.08, 0.1), "trim", 0.004)
    for k in range(6):                                                         # ruggine e graffi
        box((r.uniform(-0.3, 0.3), -0.285, r.uniform(0.35, 0.9)), (r.uniform(0.04, 0.12), 0.004, r.uniform(0.03, 0.1)), "rust", 0.0)

def plasmacell():   # cilindro di contenimento da laboratorio: tubo di vetro pieno di liquido verde tra due testate in acciaio, quattro tiranti, base con spia e targhetta. Alto 1,5 m, raggio 0,2. BROKEN=1: vetro sfondato davanti con crepe, liquido sceso, vetri e pozza alla base
    EXTRA_KIND["Verde"] = ((0.1, 0.55, 0.2), (0.4, 0.45, 0.35), 0.3, 0.0)
    broken = os.environ.get("BROKEN", "0") == "1"
    cyl((0, 0, 0.05), 0.3, 0.1, "grey", "Z", 24, 0.01)                          # base
    cyl((0, 0, 0.14), 0.24, 0.08, "steel", "Z", 24, 0.008)
    if broken:
        cyl((0, 0, 0.5), 0.17, 0.6, "green", "Z", 24, 0.0)                      # liquido sceso a meta'
        gl = cyl((0, 0, 0.8), 0.2, 1.22, "glass", "Z", 24, 0.0)
        cutter = box((0, -0.2, 0.75), (0.2, 0.2, 0.62), "glass", 0.0, rot=(0, 0, 0.0))
        glass.remove(cutter)
        cut(gl, cutter)
        for k, (ang, zz, ln) in enumerate(((0.5, 1.15, 0.3), (-0.6, 1.0, 0.26), (0.9, 0.55, 0.22), (-0.2, 1.3, 0.2), (1.2, 0.8, 0.28))):
            box((math.sin(ang) * 0.205, -math.cos(ang) * 0.205, zz), (0.008, 0.006, ln), "trim", 0.0, rot=(0, 0, ang))   # crepe
        for k in range(7):                                                      # schegge sul piano
            a2 = k * 0.9
            box((math.cos(a2) * (0.26 + 0.05 * (k % 3)), -0.08 - abs(math.sin(a2)) * 0.28, 0.108), (0.05, 0.035, 0.008), "glass", 0.0, rot=(0, 0, a2))
        cyl((0.0, -0.3, 0.103), 0.34, 0.006, "green", "Z", 20, 0.0)             # pozza
    else:
        cyl((0, 0, 0.8), 0.17, 1.2, "green", "Z", 24, 0.0)                      # liquido
        cyl((0, 0, 0.8), 0.2, 1.22, "glass", "Z", 24, 0.0)                      # vetro
    for z in (0.2, 1.4):
        cyl((0, 0, z), 0.23, 0.07, "steel", "Z", 24, 0.008)
        cyl((0, 0, z + (0.05 if z > 1 else -0.05)), 0.19, 0.03, "trim", "Z", 24, 0.005)
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        cyl((math.cos(a) * 0.235, math.sin(a) * 0.235, 0.8), 0.012, 1.25, "steel", "Z", 8, 0.002)
    cyl((0, 0, 1.505), 0.06, 0.06, "steel", "Z", 12, 0.004)                      # valvola di sfiato
    cyl((0, 0, 1.56), 0.03, 0.06, "trim", "Z", 12, 0.004)                         # attacco del cavo
    box((0, -0.25, 0.14), (0.12, 0.01, 0.05), "yellow", 0.002)                  # targhetta
    box((0.12, -0.215, 0.14), (0.03, 0.01, 0.03), "orange", 0.002)              # spia

def silo_panel():   # centralina dei silos da parete, 1,8 x 0,8 x 0,25 m: tre display, tre file di pulsanti e spie, manopole, interruttore di emergenza, ventilazione, tre pressacavi in basso. Origine al centro del retro, fronte -Y
    EXTRA_KIND["Verde"] = ((0.1, 0.55, 0.2), (0.4, 0.45, 0.35), 0.3, 0.0)
    box((0, 0.0, 0.4), (1.8, 0.25, 0.8), "grey", 0.015, seg=2)                      # cassa
    box((0, -0.13, 0.4), (1.74, 0.02, 0.74), "trim", 0.01)                           # frontale
    for k in range(3):
        x = (k - 1) * 0.55
        box((x, -0.145, 0.56), (0.42, 0.012, 0.26), "steel", 0.006)                  # cornice display
        box((x, -0.153, 0.56), (0.36, 0.008, 0.2), "teal", 0.004)                    # schermo
        for j in range(4):
            box((x - 0.15 + j * 0.1, -0.15, 0.32), (0.07, 0.02, 0.045), "paint" if j % 2 else "grey", 0.004)   # pulsanti
        for j in range(4):
            box((x - 0.15 + j * 0.1, -0.145, 0.25), (0.025, 0.012, 0.025), "green" if (j + k) % 3 else "orange", 0.003)  # spie
        cyl((x + 0.14, -0.16, 0.4), 0.025, 0.03, "steel", "Y", 12, 0.003)             # manopola
    box((0.7, -0.15, 0.1), (0.1, 0.04, 0.08), "yellow", 0.005)                      # emergenza
    cyl((0.7, -0.175, 0.1), 0.028, 0.03, "orange", "Y", 14, 0.004)
    for k in range(8):
        box((-0.7 + k * 0.03, -0.13, 0.1), (0.014, 0.012, 0.09), "trim", 0.0)        # ventilazione
    for k in range(3):
        cyl(((k - 1) * 0.55, -0.1, -0.01), 0.04, 0.06, "steel", "Z", 12, 0.004)       # pressacavi sul fondo
    for sx in (-0.86, 0.86):
        for sz in (0.04, 0.76):
            cyl((sx, -0.14, sz), 0.012, 0.02, "steel", "Y", 6, 0.002)                 # viti

def microscope():   # microscopio da laboratorio d'epoca: base a ferro di cavallo, braccio curvo, tubo binoculare, torretta con tre obiettivi, tavolino con vetrino, specchio. Alto 0,42 m
    box((0, 0.0, 0.015), (0.2, 0.26, 0.03), "trim", 0.008, seg=2)               # base
    box((0, 0.1, 0.05), (0.08, 0.06, 0.06), "trim", 0.006)
    box((0, 0.1, 0.18), (0.05, 0.05, 0.3), "trim", 0.01)                        # colonna
    box((0, 0.06, 0.34), (0.05, 0.14, 0.05), "trim", 0.01, rot=(0.5, 0, 0))     # braccio
    box((0, -0.02, 0.34), (0.06, 0.06, 0.2), "steel", 0.008, rot=(-0.5, 0, 0))   # tubo
    box((0.0, -0.095, 0.4), (0.08, 0.04, 0.06), "trim", 0.008)
    for sx in (-0.025, 0.025):
        cyl((sx, -0.11, 0.43), 0.012, 0.08, "steel", "Z", 10, 0.002)
    cyl((0, -0.05, 0.2), 0.045, 0.03, "steel", "Z", 14, 0.003)                  # torretta
    for k, a in enumerate((-0.4, 0.0, 0.4)):
        cyl((math.sin(a) * 0.04, -0.05 - 0.01, 0.17), 0.012, 0.06 + 0.01 * k, "steel", "Z", 8, 0.002)
    box((0, -0.04, 0.11), (0.14, 0.12, 0.012), "steel", 0.003)                  # tavolino
    box((0, -0.04, 0.119), (0.075, 0.025, 0.004), "glass", 0.0)                 # vetrino
    box((0.09, 0.09, 0.15), (0.03, 0.03, 0.06), "steel", 0.004)                  # manopole
    cyl((0.09, 0.09, 0.15), 0.025, 0.02, "steel", "X", 12, 0.002)
    cyl((0, -0.035, 0.06), 0.03, 0.006, "steel", "Z", 14, 0.001)                # specchio

def ultrasound():   # ecografo su carrello: monitor su braccio snodato, pannello comandi con tastiera, sonda con cavo, quattro ruote. Alto 1,45 m
    box((0, 0, 0.12), (0.5, 0.7, 0.06), "grey", 0.012, seg=2)                   # pianale
    for sx in (-0.2, 0.2):
        for sy in (-0.3, 0.3):
            cyl((sx, sy, 0.06), 0.06, 0.04, "trim", "X", 14, 0.004)
            box((sx, sy, 0.09), (0.03, 0.05, 0.06), "steel", 0.004)
    box((0, 0.12, 0.55), (0.42, 0.42, 0.8), "beige", 0.02, seg=2)               # corpo
    box((0, -0.095, 0.5), (0.34, 0.02, 0.5), "paint", 0.004)
    for k in range(4):
        box((0, -0.108, 0.3 + k * 0.1), (0.3, 0.008, 0.012), "trim", 0.002)
    box((0, -0.12, 0.98), (0.46, 0.26, 0.04), "grey", 0.01)                      # pannello comandi
    box((0, -0.14, 1.005), (0.36, 0.14, 0.012), "trim", 0.004)
    for k in range(8):
        box((-0.14 + k * 0.04, -0.13, 1.015), (0.03, 0.03, 0.008), "paint", 0.002)
    box((0.15, -0.16, 1.0), (0.05, 0.05, 0.015), "orange", 0.004)
    cyl((0, 0.2, 1.16), 0.025, 0.3, "steel", "Z", 10, 0.003)                    # braccio del monitor
    box((0, 0.12, 1.27), (0.46, 0.06, 0.34), "trim", 0.015, rot=(0.15, 0, 0))   # monitor
    box((0, 0.09, 1.27), (0.40, 0.012, 0.28), "glass", 0.0, rot=(0.15, 0, 0))
    box((0.0, 0.085, 1.27), (0.36, 0.006, 0.24), "teal", 0.0, rot=(0.15, 0, 0))
    cyl((0.27, -0.05, 0.75), 0.012, 0.2, "steel", "Z", 8, 0.002)                # sonda e supporto
    box((0.28, -0.05, 0.84), (0.05, 0.04, 0.12), "trim", 0.012)
    box((0.28, -0.05, 0.9), (0.06, 0.05, 0.04), "paint", 0.012)
    hose([(0.28, -0.05, 0.84), (0.34, 0.0, 0.5), (0.3, 0.2, 0.25), (0.1, 0.34, 0.3)], 0.008, "trim")

def computer():   # postazione da scrivania anni '90: monitor CRT beige con bordo e griglie, tastiera a tasti separati, unita' centrale con due floppy, cavi. Origine sul piano della scrivania, fronte -Y
    EXTRA_KIND["Beige"] = ((0.68, 0.64, 0.5), (0.45, 0.4, 0.28), 0.55, 0.0)
    box((0.0, 0.05, 0.015), (0.3, 0.3, 0.03), "beige", 0.01)                        # base del monitor
    box((0.0, 0.05, 0.04), (0.14, 0.14, 0.03), "beige", 0.01)
    box((0.0, 0.0, 0.25), (0.42, 0.36, 0.34), "beige", 0.02, seg=2)                   # fronte del CRT
    box((0.0, 0.2, 0.25), (0.3, 0.3, 0.26), "beige", 0.03, seg=2)                     # retro rastremato
    box((0.0, 0.32, 0.25), (0.2, 0.12, 0.17), "beige", 0.02)
    box((0.0, -0.186, 0.25), (0.35, 0.012, 0.28), "trim", 0.01)                       # cornice scura dello schermo
    box((0.0, -0.194, 0.255), (0.31, 0.006, 0.24), "teal", 0.012)                     # vetro
    for k in range(5):
        box((0.1 + k * 0.025, -0.186, 0.085), (0.012, 0.01, 0.012), "trim", 0.002)      # pulsanti
    box((-0.14, -0.186, 0.085), (0.03, 0.01, 0.012), "green", 0.002)                    # spia
    for k in range(7):
        box((0.0, 0.15, 0.37 + 0.0), (0.2, 0.01, 0.006), "trim", 0.0, rot=(0, 0, 0)) if k == 0 else None
        box((-0.1 + k * 0.033, 0.2, 0.382), (0.012, 0.16, 0.004), "trim", 0.0)            # fessure di ventilazione
    box((0.0, -0.4, 0.012), (0.44, 0.15, 0.024), "beige", 0.008, rot=(0.1, 0, 0))     # tastiera
    for r in range(4):
        for c in range(13):
            box((-0.19 + c * 0.032, -0.37 - r * 0.03 - 0.0, 0.03 + r * 0.004), (0.026, 0.024, 0.01), "paint" if (r + c) % 5 else "grey", 0.003, rot=(0.1, 0, 0))
    box((0.0, -0.455, 0.036), (0.2, 0.022, 0.01), "paint", 0.003, rot=(0.1, 0, 0))     # barra spaziatrice
    box((0.5, 0.05, 0.22), (0.2, 0.42, 0.44), "beige", 0.015, seg=2)                  # unita' centrale
    box((0.5, -0.162, 0.3), (0.17, 0.006, 0.08), "trim", 0.002)                         # pannello floppy
    for z in (0.32, 0.26):
        box((0.5, -0.166, z), (0.12, 0.004, 0.012), "trim", 0.001)
    box((0.56, -0.165, 0.3), (0.015, 0.006, 0.015), "green", 0.001)
    box((0.5, -0.166, 0.14), (0.14, 0.006, 0.05), "grey", 0.002)                        # griglia frontale
    for k in range(6):
        box((0.5, -0.17, 0.12 + k * 0.01), (0.12, 0.004, 0.003), "trim", 0.0)
    box((0.5, -0.166, 0.4), (0.06, 0.006, 0.014), "paint", 0.002)                       # targhetta
    hose([(0.0, 0.38, 0.22), (0.1, 0.45, 0.05), (0.3, 0.3, 0.02), (0.5, 0.26, 0.1)], 0.008, "trim")   # cavo monitor
    hose([(0.0, -0.33, 0.015), (0.1, -0.2, 0.0), (0.35, -0.12, 0.0), (0.5, -0.12, 0.1)], 0.005, "trim")   # cavo tastiera

def turbine_case():   # turbina di espulsione aria industriale, parte fissa: involucro cilindrico cavo con flangia imbullonata al soffitto, nervature, griglia di protezione a raggi e anelli, motore sul tappo, targhetta. Base (griglia) a z=0, flangia a z=0.5, raggio 0.55
    EXTRA_KIND["Acciaio"] = ((0.35, 0.36, 0.38), (0.6, 0.6, 0.62), 0.5, 0.85)
    tube = cyl((0, 0, 0.25), 0.55, 0.5, "grey", "Z", 48, 0.0)
    inner = cyl((0, 0, 0.25), 0.5, 0.52, "grey", "Z", 48, 0.0)
    parts.remove(inner)
    cut(tube, inner)
    for z in (0.04, 0.46):                                                       # anelli di rinforzo
        cyl((0, 0, z), 0.575, 0.04, "steel", "Z", 48, 0.004)
    cyl((0, 0, 0.5), 0.72, 0.04, "steel", "Z", 48, 0.006)                          # flangia al soffitto
    cyl((0, 0, 0.47), 0.5, 0.04, "grey", "Z", 48, 0.004)                           # tappo
    for k in range(16):                                                           # bulloni della flangia
        a = k * math.pi / 8
        cyl((math.cos(a) * 0.65, math.sin(a) * 0.65, 0.53), 0.028, 0.03, "trim", "Z", 6, 0.003)
        cyl((math.cos(a) * 0.65, math.sin(a) * 0.65, 0.555), 0.015, 0.02, "steel", "Z", 6, 0.002)
    for k in range(8):                                                            # nervature tra involucro e flangia
        a = k * math.pi / 4 + math.pi / 8
        box((math.cos(a) * 0.6, math.sin(a) * 0.6, 0.44), (0.12, 0.025, 0.1), "grey", 0.004, rot=(0, 0, a))
    cyl((0, 0, 0.42), 0.1, 0.1, "trim", "Z", 20, 0.008)                            # motore
    for k in range(5):
        cyl((0, 0, 0.38 + k * 0.02), 0.105, 0.008, "steel", "Z", 20, 0.0)
    for k in range(12):                                                           # raggi della griglia
        a = k * math.pi / 6
        box((math.cos(a) * 0.27, math.sin(a) * 0.27, 0.0), (0.54, 0.018, 0.018), "steel", 0.002, rot=(0, 0, a))
    for r in (0.12, 0.24, 0.36, 0.48):                                            # anelli della griglia
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=0.01, major_segments=40, minor_segments=6, location=(0, 0, 0.0))
        fin(bpy.context.object, "steel", 0)
    cyl((0, 0, -0.005), 0.05, 0.03, "steel", "Z", 16, 0.004)                       # mozzo della griglia
    box((0.0, -0.545, 0.25), (0.2, 0.012, 0.09), "yellow", 0.002)                  # targhetta
    box((0.0, -0.553, 0.25), (0.15, 0.006, 0.03), "trim", 0.0)

def turbine_rotor():   # rotore della turbina: mozzo, 12 pale svergolate, cerchio esterno. Centro in 0, asse Z, raggio 0.47
    cyl((0, 0, 0), 0.11, 0.14, "steel", "Z", 24, 0.01)
    cyl((0, 0, 0.075), 0.06, 0.03, "trim", "Z", 16, 0.004)
    for k in range(12):
        a = k * math.pi / 6
        box((math.cos(a) * 0.29, math.sin(a) * 0.29, 0.0), (0.36, 0.14, 0.03), "grey", 0.006, rot=(0.5, 0.0, a))      # passo della pala: rotazione attorno all'asse radiale
    bpy.ops.mesh.primitive_torus_add(major_radius=0.465, minor_radius=0.012, major_segments=48, minor_segments=6, location=(0, 0, 0))
    fin(bpy.context.object, "steel", 0)

def wagon():   # vagone passeggeri/servizio sovietico abbandonato: cassa di lamiera con nervature e finestrini incassati, porte a libro con maniglie, tetto bombato con ventilatori, due carrelli a due assi con balestre e ruote, respingenti e gancio, serbatoi sotto il pianale, ruggine. Lungo 10 m lungo X, largo 2,7, alto 3,5; fianchi a +-Y; pianale a z 0,95
    raise SystemExit("wagon.glb ora nasce da tools/blender/station_wagon.py (dev FN)")
    L, W = 10.0, 2.7
    for ys in (-1, 1):
        box((0, ys * (W / 2 - 0.02), 2.0), (L - 0.4, 0.06, 2.3), "gdg", 0.01, seg=2)             # fiancata
        for k in range(21):                                                                 # nervature verticali
            x = -L / 2 + 0.5 + k * 0.45
            if abs(x) < 0.6:
                continue
            box((x, ys * (W / 2 + 0.01), 2.55), (0.05, 0.05, 1.0), "grey", 0.004)
            box((x, ys * (W / 2 + 0.01), 1.25), (0.05, 0.05, 0.6), "grey", 0.004)
        for xx in (-3.6, -1.9, 1.9, 3.6):                                                   # finestrini incassati
            box((xx, ys * (W / 2 - 0.03), 2.45), (1.1, 0.1, 0.7), "trim", 0.01)
            glass_box = box((xx, ys * (W / 2 - 0.02), 2.45), (0.98, 0.04, 0.58), "glass", 0.0)
            box((xx, ys * (W / 2 + 0.02), 2.12), (1.2, 0.05, 0.04), "steel", 0.005)         # davanzale
            box((xx, ys * (W / 2 - 0.06), 2.45), (0.03, 0.03, 0.58), "trim", 0.0)           # montante
        box((0, ys * (W / 2 + 0.015), 1.7), (L - 0.5, 0.03, 0.05), "steel", 0.004)          # fascia
        box((0, ys * (W / 2 + 0.015), 3.0), (L - 0.5, 0.03, 0.05), "steel", 0.004)
        for xs in (-1, 1):                                                                 # porta centrale a libro con maniglie
            box((xs * 0.28, ys * (W / 2 + 0.03), 1.95), (0.52, 0.04, 2.0), "grey", 0.008)
            box((xs * 0.28, ys * (W / 2 + 0.055), 2.5), (0.34, 0.02, 0.5), "trim", 0.004)
            cyl((xs * 0.1, ys * (W / 2 + 0.09), 1.9), 0.015, 0.4, "steel", "Z", 8, 0.002)
        for k in range(6):                                                                 # gradini d'ingresso
            pass
        box((0, ys * (W / 2 + 0.08), 1.05), (0.9, 0.2, 0.05), "steel", 0.005)
        box((0, ys * (W / 2 + 0.07), 0.78), (0.9, 0.18, 0.05), "steel", 0.005)
        for k in range(7):                                                                 # chiazze di ruggine (placche piatte)
            box((-4.2 + k * 1.4 + (k % 2) * 0.2, ys * (W / 2 + 0.012), 1.05 + (k * 37 % 5) * 0.09), (0.5 + (k % 3) * 0.2, 0.012, 0.18 + (k % 2) * 0.1), "rust", 0.0)
        box((-3.8, ys * (W / 2 + 0.012), 3.15), (1.6, 0.012, 0.3), "rust", 0.0)
    box((0, 0, 0.95), (L, W - 0.2, 0.12), "steel", 0.01)                                    # pianale
    box((0, 0, 1.0), (L - 0.1, W, 0.1), "grey", 0.01)                                      # orlo basso della cassa
    for ys in (-1, 1):
        box((0, ys * 0.7, 0.82), (L - 0.4, 0.1, 0.16), "steel", 0.008)                      # longheroni
    for ex in (-1, 1):                                                                     # testate
        box((ex * (L / 2 - 0.2), 0, 2.0), (0.06, W - 0.1, 2.3), "gdg", 0.01)
        box((ex * (L / 2 - 0.16), 0, 2.0), (0.04, 0.9, 2.0), "grey", 0.008)                   # porta di intercomunicazione
        box((ex * (L / 2 - 0.12), 0, 2.4), (0.03, 0.5, 0.5), "trim", 0.004)
        for ys in (-1, 1):                                                                 # respingenti
            cyl((ex * (L / 2 + 0.25), ys * 0.9, 0.95), 0.17, 0.08, "steel", "X", 20, 0.01)
            cyl((ex * (L / 2 + 0.1), ys * 0.9, 0.95), 0.05, 0.34, "trim", "X", 10, 0.004)
            box((ex * (L / 2 - 0.05), ys * 0.9, 0.95), (0.2, 0.3, 0.3), "grey", 0.01)
        box((ex * (L / 2 + 0.05), 0, 0.82), (0.5, 0.12, 0.14), "trim", 0.01)               # gancio di traino
        cyl((ex * (L / 2 + 0.3), 0, 0.82), 0.1, 0.12, "steel", "Z", 14, 0.01)
        hose([(ex * (L / 2 + 0.05), -0.5, 0.7), (ex * (L / 2 + 0.2), -0.45, 0.5), (ex * (L / 2 + 0.1), -0.3, 0.7)], 0.025, "trim")   # tubo del freno
        box((ex * (L / 2 + 0.08), 0.0, 1.05), (0.04, 1.3, 0.04), "steel", 0.003)           # cavo/maniglione
    # tetto bombato a gradini + ventilatori
    box((0, 0, 3.2), (L - 0.3, W - 0.2, 0.12), "grey", 0.02, seg=2)
    box((0, 0, 3.34), (L - 0.5, W - 0.7, 0.12), "grey", 0.03, seg=2)
    box((0, 0, 3.44), (L - 0.9, W - 1.5, 0.08), "grey", 0.03, seg=2)
    for xx in (-3.0, -1.0, 1.0, 3.0):
        cyl((xx, 0, 3.55), 0.2, 0.14, "steel", "Z", 18, 0.01)
        cyl((xx, 0, 3.63), 0.15, 0.02, "trim", "Z", 18, 0.004)
    for k in range(10):
        box((-4.5 + k, 0.0, 3.5), (0.05, W - 1.0, 0.03), "steel", 0.002)                    # fasce del tetto
    box((-2.0, 0.5, 3.52), (1.4, 0.3, 0.06), "rust", 0.0)
    # carrelli
    for bx in (-3.3, 3.3):
        for ys in (-1, 1):
            box((bx, ys * 0.85, 0.62), (2.5, 0.14, 0.2), "trim", 0.01)                     # fiancata del carrello
            box((bx - 1.2, ys * 0.85, 0.5), (0.14, 0.14, 0.4), "trim", 0.01)
            box((bx + 1.2, ys * 0.85, 0.5), (0.14, 0.14, 0.4), "trim", 0.01)
            for ax in (-0.9, 0.9):      # ruote, boccole e assali: modelli a parte (wheels_mdsc.py)
                box((bx + ax, ys * 0.85, 0.8), (0.3, 0.12, 0.18), "grey", 0.01)
            for sx in (-0.45, 0.45):                                                       # molle a elica (cilindri) tra carrello e cassa
                cyl((bx + sx, ys * 0.85, 0.85), 0.07, 0.2, "steel", "Z", 12, 0.008)
        box((bx, 0, 0.7), (0.4, 1.4, 0.12), "trim", 0.01)                                  # traversa
        cyl((bx, 0, 0.78), 0.12, 0.14, "steel", "Z", 14, 0.01)                             # perno
    for xx in (-1.2, 1.4):                                                                 # serbatoi e casse sotto il pianale
        cyl((xx, 0.3, 0.7), 0.2, 1.0, "steel", "X", 16, 0.01)
    box((0.2, -0.4, 0.74), (1.2, 0.5, 0.26), "grey", 0.012)
    box((-0.7, 0.45, 0.76), (0.6, 0.4, 0.22), "trim", 0.01)


def robodog():   # robot quadrupede di pattuglia (MDSC SERVICE UNIT K-9), in parti separate per l'animazione: DOGPART = body | head | upper | lower. Fronte -Y (= +Z nel gioco). body: origine a terra sotto il centro, anca a z 0,62; head: origine sul perno del collo; upper: origine sull'anca; lower: origine sul ginocchio
    part = os.environ.get("DOGPART", "body")
    BK = "paint" if os.environ.get("DOGSKIN") == "usa" else "beige"
    if part == "body":
        box((0, 0, 0.62), (0.4, 0.92, 0.26), BK, 0.04, seg=2)                         # torso
        box((0, 0, 0.77), (0.34, 0.8, 0.04), "grey", 0.012)                                 # pannello dorsale
        box((0, 0.05, 0.5), (0.32, 0.7, 0.06), "trim", 0.015)                               # ventre
        box((0, 0.02, 0.8), (0.14, 0.4, 0.05), "steel", 0.01)                               # barra sensori
        for sy in (-0.12, 0.2):                                                             # telecamere sul dorso
            cyl((0, sy, 0.83), 0.05, 0.05, "trim", "Z", 20, 0.006)
            cyl((0, sy - 0.03, 0.835), 0.026, 0.03, "steel", "Y", 14, 0.004)
        box((0.0, 0.34, 0.74), (0.26, 0.1, 0.1), "grey", 0.02)                              # blocco batteria
        box((0.0, 0.3, 0.8), (0.18, 0.02, 0.02), "orange", 0.004)
        for sx in (-1, 1):
            box((sx * 0.205, 0.0, 0.64), (0.02, 0.5, 0.14), "grey", 0.006)                  # fiancate: prese d'aria
            for k in range(6):
                box((sx * 0.215, -0.15 + k * 0.06, 0.64), (0.012, 0.025, 0.1), "trim", 0.002)
            box((sx * 0.205, -0.12, 0.7), (0.02, 0.3, 0.025), "yellow", 0.003)              # fascia di pericolo
            box((sx * 0.205, 0.22, 0.58), (0.02, 0.12, 0.08), "trim", 0.004)                # targhetta
        for sx in (-1, 1):                                                                   # supporti delle anche
            for sy in (-0.33, 0.33):
                cyl((sx * 0.235, sy, 0.62), 0.075, 0.07, "trim", "X", 24, 0.006)
                cyl((sx * 0.275, sy, 0.62), 0.04, 0.03, "steel", "X", 16, 0.004)
        cyl((0, -0.5, 0.64), 0.07, 0.1, "trim", "Y", 20, 0.006)                              # attacco del collo
        box((0, 0.48, 0.63), (0.3, 0.04, 0.16), "grey", 0.01)                                # coda: copertura motori
        cyl((0.1, 0.5, 0.7), 0.02, 0.1, "steel", "Y", 8, 0.002)                              # scarico
    elif part == "head":
        box((0, -0.16, 0.0), (0.3, 0.3, 0.22), BK, 0.04, seg=2)                         # custodia del sensore
        box((0, -0.318, 0.0), (0.27, 0.012, 0.13), "trim", 0.006)                            # visiera
        for sx in (-1, 1):
            cyl((sx * 0.075, -0.322, 0.0), 0.038, 0.02, "steel", "Y", 20, 0.004)             # alloggio degli occhi
        box((0, -0.16, 0.12), (0.18, 0.2, 0.03), "grey", 0.008)                              # copertura superiore
        cyl((0, -0.12, 0.15), 0.035, 0.05, "trim", "Z", 16, 0.004)                           # cupola della telecamera
        cyl((0.1, -0.05, 0.2), 0.006, 0.18, "steel", "Z", 6, 0.001)                          # antenna
        box((0, -0.0, 0.0), (0.2, 0.08, 0.14), "trim", 0.01)                                 # collo
        box((0, -0.322, -0.09), (0.12, 0.012, 0.04), "orange", 0.003)                        # luce di stato
        box((0, -0.33, 0.07), (0.1, 0.01, 0.03), "trim", 0.002)
    elif part == "upper":
        cyl((0, 0, 0), 0.062, 0.1, "trim", "X", 24, 0.006)                                    # motore dell'anca
        box((0, 0.01, -0.16), (0.075, 0.095, 0.32), "trim", 0.018, seg=2)                    # coscia
        box((0, -0.05, -0.12), (0.05, 0.02, 0.18), "steel", 0.004)                           # cilindro idraulico
        cyl((0, 0, -0.3), 0.045, 0.09, "grey", "X", 20, 0.005)                                # giunto del ginocchio
    elif part == "lower":
        cyl((0, 0, 0), 0.04, 0.085, "grey", "X", 20, 0.005)
        box((0, -0.01, -0.17), (0.05, 0.07, 0.3), "trim", 0.012)                              # stinco
        box((0, 0.045, -0.17), (0.03, 0.02, 0.26), "steel", 0.003)
        box((0, -0.02, -0.34), (0.09, 0.15, 0.06), "trim", 0.02, seg=2)                       # piede
        box((0, -0.03, -0.372), (0.085, 0.14, 0.012), "rust", 0.002)                          # suola


def rudroid():   # droide russo da lavoro su cingoli gommati, bianco e arancione: telaio, due cingoli con ruote, torretta con telecamera, braccio manipolatore, faro. Fronte -Y.
    box((0, 0, 0.42), (0.62, 0.9, 0.32), "paint", 0.03, seg=2)
    box((0, 0.02, 0.6), (0.5, 0.7, 0.05), "orange", 0.01)
    box((0, 0.46, 0.45), (0.5, 0.05, 0.2), "grey", 0.01)
    for sx in (-1, 1):
        box((sx * 0.4, 0, 0.24), (0.2, 1.05, 0.3), "trim", 0.06, seg=2)                      # cingolo
        for k in range(6):
            cyl((sx * 0.4, -0.42 + k * 0.17, 0.24), 0.13, 0.22, "rubber", "X", 16, 0.004)    # ruote
        for k in range(14):
            box((sx * 0.4, -0.5 + k * 0.077, 0.37), (0.215, 0.025, 0.012), "steel", 0.002)   # tasselli
        box((sx * 0.4, 0, 0.45), (0.22, 1.0, 0.03), "orange", 0.005)                         # parafango
    cyl((0, -0.1, 0.72), 0.17, 0.12, "grey", "Z", 24, 0.008)                                   # torretta
    box((0, -0.1, 0.84), (0.26, 0.2, 0.14), "paint", 0.02, seg=2)
    cyl((0, -0.22, 0.86), 0.055, 0.1, "trim", "Y", 16, 0.004)                                  # telecamera
    cyl((0, -0.275, 0.86), 0.035, 0.02, "steel", "Y", 12, 0.002)
    box((0.1, -0.2, 0.94), (0.06, 0.05, 0.04), "yellow", 0.005)                                # faro
    cyl((-0.1, -0.02, 0.97), 0.007, 0.2, "steel", "Z", 6, 0.001)                               # antenna
    box((0.26, -0.32, 0.5), (0.07, 0.4, 0.07), "orange", 0.01, rot=(0.0, 0, 0))               # braccio
    box((0.26, -0.55, 0.42), (0.06, 0.07, 0.3), "grey", 0.01)
    box((0.26, -0.55, 0.26), (0.12, 0.05, 0.04), "steel", 0.004)                               # pinza
    box((-0.26, 0.45, 0.62), (0.08, 0.06, 0.1), "red", 0.005)                                  # luce di stato
    box((0, 0.46, 0.66), (0.3, 0.02, 0.18), "orange", 0.004)

def sign_danger():   # cartello di pericolo in lamiera smaltata: bordo piegato, rivetti, ruggine, DANGER / PERICOLO. Fronte -Y
    EXTRA_KIND["Giallo"] = ((0.85, 0.6, 0.04), (0.38, 0.17, 0.07), 0.45, 0.3)
    rows = [[1, 0, 0], [0, 0, -1], [0, 1, 0]]
    box((0, 0, 0), (0.56, 0.012, 0.78), "yellow", 0.02, seg=2)
    for sx in (-1, 1):
        box((sx * 0.275, -0.012, 0), (0.014, 0.02, 0.78), "yellow", 0.004)      # bordo piegato
    for sz in (-1, 1):
        box((0, -0.012, sz * 0.385), (0.56, 0.02, 0.014), "yellow", 0.004)
    for sx in (-1, 1):
        for sz in (-1, 1):
            cyl((sx * 0.22, -0.012, sz * 0.33), 0.016, 0.012, "steel", "Y", 10, 0.002)   # rivetti
    cone((0, -0.014, 0.12), 0.2, 0.2, 0.008, "trim", "Y", 3)
    box((0, -0.02, 0.15), (0.03, 0.006, 0.14), "yellow", 0.001)
    cyl((0, -0.02, 0.05), 0.017, 0.006, "yellow", "Y", 10, 0.001)
    text("DANGER", 0.085, (0.0, -0.02, -0.15), rows, "trim")
    text("PERICOLO", 0.065, (0.0, -0.02, -0.26), rows, "trim")
    box((0, -0.03, -0.31), (0.4, 0.006, 0.012), "trim", 0.001)
    for k in range(5):                                                                    # graffi
        box((-0.2 + k * 0.09, -0.014, 0.3 - k * 0.12), (0.12, 0.004, 0.006), "steel", 0.001, rot=(0, 0.5 * k, 0.6))

def sign_board():   # asse di legno con scritta MDSC LAB - DAX dipinta, chiodi, venature. Fronte -Y
    rows = [[1, 0, 0], [0, 0, -1], [0, 1, 0]]
    MATS["wood2"] = newmat("Legno2", (0.36, 0.3, 0.22), 0.0, 0.85)
    EXTRA_KIND["Legno2"] = ((0.36, 0.3, 0.22), (0.5, 0.45, 0.36), 0.85, 0.0)
    box((0, 0, 0), (1.9, 0.05, 0.3), "wood2", 0.008, rot=(0, 0.01, 0))
    for sx in (-1, 1):
        box((sx * 0.75, 0.05, 0), (0.1, 0.05, 0.36), "wood", 0.006)
        for sz in (-1, 1):
            cyl((sx * 0.75, -0.027, sz * 0.1), 0.012, 0.012, "steel", "Y", 6, 0)
        cyl((sx * 0.92, -0.027, 0.0), 0.012, 0.012, "steel", "Y", 6, 0)
    text("MDSC LAB - DAX", 0.15, (0.0, -0.028, 0.0), rows, "trim")      # vernice scura: il bianco sull'asse chiara al sole non si leggeva
    # montanti piantati a terra e traversa dietro l'asse: l'insegna non resta appesa in aria (il centro sta a 3 m dal suolo)
    for sx in (-1, 1):
        box((sx * 0.9, 0.085, -1.5), (0.11, 0.09, 3.5), "wood", 0.012, rot=(0, 0.008 * sx, 0))
        for sz in (-0.06, 0.06):
            cyl((sx * 0.9, -0.027, sz), 0.012, 0.012, "steel", "Y", 6, 0)
    box((0.0, 0.07, -0.02), (1.9, 0.07, 0.09), "wood", 0.008)

def tent():   # tenda da campo a falde: telo teso con pieghe e cedimento, pali, tiranti con picchetti, pavimento, brandina e zaino. Base 3 x 3,6 m, h 2; fronte aperto verso -Y
    import random
    rnd = random.Random(11)
    col = {"khaki": (0.5, 0.42, 0.26), "olive": (0.2, 0.25, 0.14)}[os.environ.get("TENT", "khaki")]
    EXTRA_KIND["Telo"] = (col, (col[0] * 1.15, col[1] * 1.1, col[2] * 1.0), 0.88, 0.0)
    MATS["tent"] = newmat("Telo", col, 0.0, 0.88)
    MATS["cot"] = newmat("Brandina", (0.12, 0.2, 0.28), 0.0, 0.7)
    EXTRA_KIND["Brandina"] = ((0.12, 0.2, 0.28), (0.25, 0.3, 0.35), 0.7, 0.0)
    Wd, Ld, Hd, WH = 3.0, 3.6, 2.0, 0.9
    prof = [(-Wd / 2, 0.0), (-Wd / 2, WH), (0.0, Hd), (Wd / 2, WH), (Wd / 2, 0.0)]
    NU, NV = 10, 28
    verts, faces = [], []
    def ptu(u):            # u in 0..4 lungo il profilo
        i = min(int(u), 3); f = u - i
        return (prof[i][0] + (prof[i + 1][0] - prof[i][0]) * f, prof[i][1] + (prof[i + 1][1] - prof[i][1]) * f, i, f)
    for j in range(NV + 1):
        y = -Ld / 2 + Ld * j / NV
        for k in range(4 * NU + 1):
            u = 4.0 * k / (4 * NU)
            x, z, i, f = ptu(min(u, 3.999))
            nx, nz = -(prof[i + 1][1] - prof[i][1]), (prof[i + 1][0] - prof[i][0])
            nl = math.hypot(nx, nz) or 1
            sag = -0.07 * math.sin(math.pi * f) * (math.sin(math.pi * (j / NV)) * 0.6 + 0.4)
            fold = 0.012 * math.sin(j * 1.7 + k * 0.6) * math.sin(math.pi * f) + 0.006 * rnd.uniform(-1, 1)
            d = sag + fold
            verts.append((x + nx / nl * d, y, z + nz / nl * d))
    row = 4 * NU + 1
    for j in range(NV):
        for k in range(4 * NU):
            faces.append((j * row + k, j * row + k + 1, (j + 1) * row + k + 1, (j + 1) * row + k))
    me = bpy.data.meshes.new("telo")
    me.from_pydata(verts, [], faces); me.update()
    ob = bpy.data.objects.new("telo", me); bpy.context.collection.objects.link(ob)
    # chiusura posteriore (timpano) come ventaglio
    bk = [(-Wd / 2, Ld / 2 - 0.001, 0), (-Wd / 2, Ld / 2 - 0.001, WH), (0, Ld / 2 - 0.001, Hd), (Wd / 2, Ld / 2 - 0.001, WH), (Wd / 2, Ld / 2 - 0.001, 0)]
    me2 = bpy.data.meshes.new("retro"); me2.from_pydata(bk, [], [(0, 1, 2, 3, 4)]); me2.update()
    ob2 = bpy.data.objects.new("retro", me2); bpy.context.collection.objects.link(ob2)
    for o in (ob, ob2):
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        md = o.modifiers.new("s", "SOLIDIFY"); md.thickness = 0.012
        bpy.ops.object.modifier_apply(modifier="s")
        o.select_set(False)
        fin(o, "tent", 0)
    box((0, 0, 0.015), (Wd - 0.04, Ld - 0.04, 0.03), "olive", 0.004)                      # pavimento
    for sy in (-1, 1):                                                                        # pali: arco di ingresso e ritto posteriore
        cyl((0, sy * (Ld / 2 + 0.02), Hd / 2 + 0.04), 0.02, Hd + 0.2, "steel", "Z", 8, 0.003)
    for sx in (-1, 1):
        cyl((sx * (Wd / 2 + 0.02), -Ld / 2 - 0.02, WH / 2), 0.016, WH + 0.1, "steel", "Z", 8, 0.003)
    cyl((0, 0, Hd + 0.015), 0.016, Ld + 0.5, "steel", "Y", 8, 0.003)                           # trave di colmo
    for sx in (-1, 1):                                                                        # tiranti e picchetti
        for sy in (-1, 1):
            a = Vector((sx * (Wd / 2 + 0.0), sy * (Ld / 2 - 0.2), WH + 0.05)); b = Vector((sx * (Wd / 2 + 1.0), sy * (Ld / 2 + 0.7), 0.02))
            hose([tuple(a), tuple(b)], 0.006, "trim", 6)
            cyl(tuple(b), 0.012, 0.22, "steel", "Z", 6, 0.002)
            box(tuple(a), (0.05, 0.05, 0.02), "steel", 0.003)
    for sy in (-1, 1):                                                                        # picchetti di colmo
        a = Vector((0, sy * (Ld / 2 + 0.25), Hd)); b = Vector((0, sy * (Ld / 2 + 1.4), 0.02))
        hose([tuple(a), tuple(b)], 0.006, "trim", 6); cyl(tuple(b), 0.012, 0.22, "steel", "Z", 6, 0.002)
    for sx in (-1, 1):                                                                        # lembi arrotolati dell'ingresso
        cyl((sx * (Wd / 2 - 0.08), -Ld / 2 + 0.01, WH * 0.5), 0.045, WH, "tent", "Z", 12, 0.005)
    # interno: brandina con sacco a pelo, zaino, scatola
    for sx in (-1, 1):
        cyl((sx * 0.5, 0.2, 0.17), 0.02, 0.34, "steel", "Z", 6, 0.002)
        cyl((sx * 0.5, 1.2, 0.17), 0.02, 0.34, "steel", "Z", 6, 0.002)
    box((0.0, 0.7, 0.32), (1.1, 2.0, 0.03), "cot", 0.008)
    box((0.0, 0.5, 0.4), (0.7, 1.7, 0.12), "olive", 0.04, seg=2)
    box((0.0, 1.4, 0.4), (0.4, 0.3, 0.08), "grey", 0.03, seg=2)
    box((-1.0, -0.8, 0.28), (0.45, 0.3, 0.5), "olive", 0.05, seg=2)
    box((-1.0, -0.8, 0.58), (0.36, 0.2, 0.1), "olive", 0.03)
    box((0.95, -0.9, 0.15), (0.5, 0.35, 0.28), "grey", 0.012)

def jerrycan():   # tanica da 20 l tipo militare: lamiera stampata, X in rilievo, maniglia a tre barre, bocchettone con tappo
    EXTRA_KIND["Vernice"] = ((0.17, 0.2, 0.1), (0.42, 0.4, 0.3), 0.5, 0.3)
    W, D, H = 0.34, 0.16, 0.46
    box((0, 0, H / 2), (W, D, H), "paint", 0.02, seg=3)
    for z in (0.14, 0.32):
        box((0, -D / 2 - 0.002, z), (W - 0.04, 0.006, 0.012), "paint", 0.002)
        box((0, D / 2 + 0.002, z), (W - 0.04, 0.006, 0.012), "paint", 0.002)
    for sy in (-1, 1):                                      # X di rinforzo in rilievo
        for sgn in (-1, 1):
            box((0, sy * (D / 2 + 0.003), 0.23), (0.30, 0.006, 0.016), "paint", 0.002, rot=(0, sgn * 0.78, 0))
    box((0.0, 0.0, H + 0.003), (W - 0.06, D - 0.04, 0.006), "paint", 0.002)
    box((-0.08, 0.0, H + 0.035), (0.03, D - 0.05, 0.07), "paint", 0.005)         # maniglia: montanti e barre
    box((0.08, 0.0, H + 0.035), (0.03, D - 0.05, 0.07), "paint", 0.005)
    box((0.0, 0.0, H + 0.07), (0.19, D - 0.05, 0.028), "paint", 0.006)
    cyl((0.12, 0.0, H + 0.02), 0.026, 0.04, "steel", "Z", 16, 0.004)             # bocchettone
    cyl((0.12, 0.0, H + 0.045), 0.032, 0.02, "steel", "Z", 16, 0.004)
    box((0.12, 0.0, H + 0.058), (0.07, 0.012, 0.008), "steel", 0.002)
    box((-0.14, -D / 2 - 0.002, 0.07), (0.09, 0.004, 0.035), "yellow", 0.001)
    rows = [[1, 0, 0], [0, 0, -1], [0, 1, 0]]
    text("20 L", 0.035, (0.0, -D / 2 - 0.0055, 0.4), rows, "decal")
    text("MDSC LAB", 0.026, (0.0, -D / 2 - 0.0055, 0.06), rows, "decal")

def generator():   # gruppo elettrogeno portatile in gabbia tubolare: motore, serbatoio, marmitta, pannello con prese
    EXTRA_KIND["Vernice"] = ((0.72, 0.4, 0.04), (0.45, 0.38, 0.28), 0.5, 0.2)
    W, D = 0.8, 0.56
    for sx in (-1, 1):                                       # slitte e gabbia tubolare
        cyl((sx * (W / 2 - 0.02), 0, 0.03), 0.022, D + 0.1, "steel", "Y", 12, 0.002)
        for sy in (-1, 1):
            cyl((sx * (W / 2 - 0.02), sy * (D / 2 - 0.02), 0.37), 0.016, 0.68, "steel", "Z", 10, 0.002)
        cyl((sx * (W / 2 - 0.02), 0, 0.7), 0.016, D, "steel", "Y", 10, 0.002)
        cyl((sx * (W / 2 - 0.02), 0, 0.2), 0.013, D, "steel", "Y", 10, 0.002)
    for z in (0.06, 0.7):
        cyl((0, -(D / 2 - 0.02), z), 0.016, W, "steel", "X", 10, 0.002)
        cyl((0, (D / 2 - 0.02), z), 0.016, W, "steel", "X", 10, 0.002)
    box((0, 0.0, 0.3), (0.66, 0.46, 0.42), "paint", 0.03, seg=3)                  # cofano motore
    box((0, -0.08, 0.53), (0.42, 0.32, 0.04), "paint", 0.012)
    for k in range(7):                                                              # feritoie sul fianco
        for sx in (-1, 1):
            box((sx * 0.332, 0.04, 0.2 + k * 0.03), (0.006, 0.2, 0.012), "trim", 0.001)
    cyl((-0.18, 0.14, 0.58), 0.11, 0.2, "paint", "Z", 24, 0.01)                     # serbatoio
    cyl((-0.18, 0.14, 0.69), 0.035, 0.03, "steel", "Z", 16, 0.004)                  # tappo
    cyl((0.18, 0.18, 0.5), 0.045, 0.14, "steel", "Y", 16, 0.004)                    # marmitta
    cyl((0.18, 0.28, 0.5), 0.02, 0.1, "trim", "Y", 10, 0.002)
    box((0, -D / 2 + 0.01, 0.34), (0.5, 0.03, 0.3), "trim", 0.006)                    # pannello frontale
    for i, x in enumerate((-0.17, -0.06, 0.05)):                                    # prese
        cyl((x, -D / 2 - 0.012, 0.25), 0.026, 0.024, "steel", "Y", 14, 0.003)
        cyl((x, -D / 2 - 0.022, 0.25), 0.018, 0.012, "trim", "Y", 10, 0.002)
    for x, key in ((0.17, "yellow"), (0.2, "green")):
        cyl((x, -D / 2 - 0.016, 0.4), 0.012, 0.02, "steel", "Y", 10, 0.002)
    box((-0.1, -D / 2 - 0.012, 0.4), (0.12, 0.012, 0.05), "dial" if "dial" in MATS else "trim", 0.002)
    cyl((0.0, -D / 2 - 0.02, 0.1), 0.016, 0.04, "steel", "Y", 10, 0.003)
    box((0.23, -D / 2 - 0.026, 0.3), (0.06, 0.04, 0.06), "yellow", 0.006)            # interruttore
    rows = [[1, 0, 0], [0, 0, -1], [0, 1, 0]]
    text("MDSC LAB", 0.04, (0.0, -D / 2 - 0.0, 0.47), rows, "decal")
    for sx in (-1, 1):                                                              # ruote
        cyl((sx * (W / 2 + 0.01), 0.16, 0.09), 0.09, 0.05, "trim", "X", 20, 0.008)
        cyl((sx * (W / 2 + 0.035), 0.16, 0.09), 0.04, 0.02, "steel", "X", 12, 0.002)

def case():   # valigia rigida da trasporto: guscio con nervature, 4 chiusure a scatto, maniglia, angolari, targhetta
    EXTRA_KIND["Vernice"] = ((0.8, 0.32, 0.04), (0.5, 0.4, 0.3), 0.55, 0.0)
    W, D, H = 0.9, 0.6, 0.45
    box((0, 0, H / 2), (W, D, H), "paint", 0.03, seg=3)
    box((0, 0, H * 0.5), (W + 0.012, D + 0.012, 0.012), "trim", 0.002)                 # giunto coperchio
    for k in range(5):                                                                 # nervature sul coperchio
        box((-0.3 + k * 0.15, 0, H + 0.006), (0.04, D - 0.12, 0.012), "paint", 0.004)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((sx * (W / 2 - 0.03), sy * (D / 2 - 0.03), H - 0.03), (0.07, 0.07, 0.07), "trim", 0.012)   # angolari
            box((sx * (W / 2 - 0.03), sy * (D / 2 - 0.03), 0.03), (0.07, 0.07, 0.07), "trim", 0.012)
    for x in (-0.32, -0.1, 0.1, 0.32):                                                 # chiusure
        box((x, -D / 2 - 0.01, H * 0.5), (0.07, 0.016, 0.07), "steel", 0.004)
        box((x, -D / 2 - 0.02, H * 0.5 + 0.01), (0.045, 0.012, 0.025), "trim", 0.003)
    box((0, 0, H + 0.03), (0.2, 0.04, 0.03), "trim", 0.008)                           # maniglia
    box((0.12, 0.0, H + 0.016), (0.02, 0.04, 0.03), "trim", 0.004)
    box((-0.12, 0.0, H + 0.016), (0.02, 0.04, 0.03), "trim", 0.004)
    box((W / 2 + 0.014, 0, H * 0.5), (0.03, 0.14, 0.045), "trim", 0.005)               # maniglia laterale
    rows = [[1, 0, 0], [0, 0, -1], [0, 1, 0]]
    box((0.0, -D / 2 - 0.004, 0.14), (0.26, 0.004, 0.07), "blue" if "blue" in MATS else "trim", 0.0)
    text("MDSC LAB", 0.05, (0.0, -D / 2 - 0.0065, 0.14), rows, "decal")


# ---------------------------------------------------------------- GALLERIE NUOVO STILE
def _chunk(c, s, key, seed, rough=0.12):
    """blocco di roccia arrotondato e leggermente deformato (cubo suddiviso, spinto verso la sfera, rumore)"""
    bpy.ops.mesh.primitive_cube_add(location=c)
    o = bpy.context.object
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=7, use_grid_fill=True)
    for v in bm.verts:
        p = Vector(v.co)
        q = p.normalized() * 1.12
        p = p.lerp(q, 0.1)
        n = noise.noise(Vector((p.x * 3.2 + seed * 3.1, p.y * 3.2 + seed * 1.3, p.z * 3.2 - seed * 2.2)))
        p = p * (1.0 + n * rough * 2.0)
        v.co = Vector((p.x * s[0] / 2, p.y * s[1] / 2, p.z * s[2] / 2))
    bm.to_mesh(o.data); bm.free()
    return fin(o, key, 0)

def rockblock():   # blocco di roccia stratificata arancio-ocra a 3 strati sovrapposti; VAR = variante (seme)
    from mathutils import noise as _n
    global noise
    noise = _n
    v = int(os.environ.get("VAR", "0"))
    MATS["oc1"] = newmat("Ocra1", (0.78, 0.40, 0.14), 0.0, 0.85)
    MATS["oc2"] = newmat("Ocra2", (0.84, 0.62, 0.34), 0.0, 0.88)
    MATS["oc3"] = newmat("Ocra3", (0.50, 0.26, 0.12), 0.0, 0.9)
    EXTRA_KIND["Ocra1"] = ((0.78, 0.40, 0.14), (0.9, 0.6, 0.35), 0.85, 0.0)
    EXTRA_KIND["Ocra2"] = ((0.84, 0.62, 0.34), (0.95, 0.8, 0.55), 0.88, 0.0)
    EXTRA_KIND["Ocra3"] = ((0.50, 0.26, 0.12), (0.7, 0.45, 0.25), 0.9, 0.0)
    W = 0.7 + (v % 4) * 0.18
    D = 0.55 + ((v * 3) % 5) * 0.1
    keys = [("oc1", "oc2", "oc3"), ("oc2", "oc3", "oc1"), ("oc3", "oc1", "oc2"), ("oc1", "oc3", "oc2")][v % 4]
    z = 0.0
    hs = [0.28 + 0.06 * ((v + i) % 3) for i in range(3)]
    for i in range(3):
        sc = 1.0 - 0.12 * i + 0.05 * ((v + i) % 2)
        _chunk((0.04 * (i - 1) * ((v % 2) * 2 - 1), 0.03 * i, z + hs[i] / 2), (W * sc, D * sc, hs[i]), keys[i], v * 7 + i * 3, 0.09)
        z += hs[i] * 0.9

def ladder():   # scala a pioli di legno con rope: montanti grezzi, 9 pioli, corda annodata in cima. Dritta: l'inclinazione la da' il gioco
    EXTRA_KIND["Legno"] = ((0.35, 0.22, 0.1), (0.55, 0.4, 0.25), 0.8, 0.0)
    for sx in (-1, 1):
        box((sx * 0.23, 0, 1.2), (0.07, 0.045, 2.4), "wood", 0.006)
    for k in range(9):
        cyl((0, 0, 0.25 + k * 0.25), 0.022, 0.5, "wood", "X", 10, 0.002)
        for sx in (-1, 1):
            cyl((sx * 0.23, 0, 0.25 + k * 0.25), 0.03, 0.02, "steel", "Y", 8, 0.002)    # chiodo/rondella
    EXTRA_KIND["Corda"] = ((0.55, 0.45, 0.28), (0.7, 0.6, 0.4), 0.95, 0.0)
    MATS["rope"] = newmat("Corda", (0.55, 0.45, 0.28), 0.0, 0.95)
    for k in range(6):
        bpy.ops.mesh.primitive_torus_add(major_segments=16, minor_segments=6, major_radius=0.05, minor_radius=0.014, location=(0.23, 0, 2.2 - k * 0.025)); fin(bpy.context.object, "rope", 0)
    for k in range(10):
        cyl((0.26 + 0.01 * (k % 2), 0.015 * k, 2.15 - k * 0.12), 0.013, 0.13, "rope", "Z", 6, 0)

def shovel():   # pala: manico di legno con impugnatura a D, lama in acciaio inclinata
    EXTRA_KIND["Legno"] = ((0.35, 0.22, 0.1), (0.55, 0.4, 0.25), 0.8, 0.0)
    cyl((0, 0, 0.55), 0.016, 1.1, "wood", "Z", 10, 0.002)
    box((0, 0, 1.12), (0.18, 0.025, 0.03), "wood", 0.004)
    for sx in (-1, 1):
        box((sx * 0.085, 0, 1.06), (0.025, 0.025, 0.1), "wood", 0.004)
    box((0, 0.0, 0.02), (0.22, 0.012, 0.28), "steel", 0.003, rot=(0.1, 0, 0))
    box((0, 0.0, 0.2), (0.07, 0.02, 0.1), "steel", 0.003)
    for sx in (-1, 1):
        box((sx * 0.105, 0.012, 0.03), (0.012, 0.02, 0.26), "steel", 0.002)

def sledge():   # mazza da miniera con manico di legno
    EXTRA_KIND["Legno"] = ((0.35, 0.22, 0.1), (0.55, 0.4, 0.25), 0.8, 0.0)
    cyl((0, 0, 0.3), 0.02, 0.6, "wood", "Z", 10, 0.002)
    box((0, 0, 0.62), (0.17, 0.07, 0.07), "steel", 0.01)
    box((0.07, 0, 0.62), (0.03, 0.08, 0.08), "rust")

def bucket():   # secchio zincato con manico a filo e fascia di rinforzo
    EXTRA_KIND["Acciaio"] = ((0.5, 0.5, 0.5), (0.7, 0.7, 0.7), 0.55, 0.45)
    cone((0, 0, 0.17), 0.17, 0.2, 0.34, "steel", "Z", 28)
    for z in (0.0, 0.34):
        bpy.ops.mesh.primitive_torus_add(major_segments=28, minor_segments=6, major_radius=0.17 + 0.03 * (z > 0.1), minor_radius=0.012, location=(0, 0, z + 0.005)); fin(bpy.context.object, "steel", 0)
    cyl((0, 0, 0.17), 0.1, 0.01, "rust", "Z", 20, 0)
    for k in range(18):
        a = math.pi * k / 17
        cyl((math.cos(a) * 0.2, 0, 0.34 + math.sin(a) * 0.15), 0.006, 0.05, "steel", "Y", 6, 0)

def planks():   # asse di legno impilate e inclinate, con una scheggia spezzata
    EXTRA_KIND["Legno"] = ((0.35, 0.22, 0.1), (0.55, 0.4, 0.25), 0.8, 0.0)
    for i, (l, w, x) in enumerate(((1.8, 0.22, 0.0), (1.5, 0.2, 0.1), (1.9, 0.24, -0.05), (1.2, 0.2, 0.08), (1.7, 0.22, 0.0))):
        box((x, 0.02 * (i % 2), 0.02 + i * 0.037), (w, l, 0.032), "wood", 0.003, rot=(0, 0, 0.03 * (i - 2)))
    box((0.0, 0.0, 0.0), (0.001, 0.001, 0.001), "wood", 0)

def woodcart():   # carrello di legno da miniera: cassone di assi con cerchiature di ferro, quattro ruote d'acciaio, timone
    EXTRA_KIND["Legno"] = ((0.35, 0.22, 0.1), (0.55, 0.4, 0.25), 0.8, 0.0)
    L, W, H = 1.3, 0.8, 0.55
    for k in range(5):
        z = 0.3 + k * 0.1
        for sy in (-1, 1):
            box((0, sy * (L / 2), z), (W, 0.035, 0.095), "wood", 0.003)
        for sx in (-1, 1):
            box((sx * (W / 2), 0, z), (0.035, L, 0.095), "wood", 0.003)
    box((0, 0, 0.27), (W - 0.04, L - 0.04, 0.03), "wood", 0.003)
    for sy in (-0.45, 0.0, 0.45):
        for sx in (-1, 1):
            box((sx * (W / 2 + 0.02), sy * (L / 2) * 1.2, 0.55), (0.012, 0.05, 0.6), "steel", 0.002)
    for z in (0.34, 0.74):
        for sy in (-1, 1):
            box((0, sy * (L / 2 + 0.02), z), (W + 0.04, 0.012, 0.04), "steel", 0.002)
    for sx in (-1, 1):
        for sy in (-1, 1):
            cyl((sx * (W / 2 + 0.07), sy * L * 0.3, 0.15), 0.15, 0.05, "steel", "X", 20, 0.004)
            cyl((sx * (W / 2 + 0.1), sy * L * 0.3, 0.15), 0.05, 0.03, "rust", "X", 10, 0.002)
    cyl((0, 0, 0.15), 0.02, W + 0.2, "steel", "X", 8, 0.002)
    for k in range(7):                                     # carico di roccia
        _r = (k * 37) % 11
        box((-0.25 + (k % 3) * 0.25, -0.35 + (k // 3) * 0.3, 0.73 + 0.03 * (k % 2)), (0.2 + 0.02 * _r % 0.1, 0.2, 0.16), "rock", 0.05)

def ropecoil():   # rotolo di corda
    MATS["rope"] = newmat("Corda", (0.55, 0.45, 0.28), 0.0, 0.95)
    EXTRA_KIND["Corda"] = ((0.55, 0.45, 0.28), (0.7, 0.6, 0.4), 0.95, 0.0)
    for k in range(5):
        for j in range(3):
            bpy.ops.mesh.primitive_torus_add(major_segments=20, minor_segments=6, major_radius=0.17 - j * 0.035, minor_radius=0.02, location=(0, 0, 0.02 + k * 0.035)); fin(bpy.context.object, "rope", 0)
    cyl((0.2, 0.1, 0.02), 0.012, 0.3, "rope", "X", 6, 0)


# ---------------------------------------------------------------- CARTELLI INVECCHIATI (lamiera smaltata scrostata, viti, bordi arrotolati)
def _signmats():
    globals()["CHIP"] = (0.57, 0.64)
    globals()["CHIPC"] = (0.30, 0.15, 0.08)
    EXTRA_KIND["Giallo"] = ((0.85, 0.62, 0.04), (0.5, 0.35, 0.15), 0.55, 0.15)
    EXTRA_KIND["Blu"] = ((0.04, 0.16, 0.42), (0.4, 0.3, 0.2), 0.55, 0.15)
    EXTRA_KIND["Rosso"] = ((0.55, 0.05, 0.04), (0.45, 0.2, 0.1), 0.55, 0.15)
    EXTRA_KIND["Verde"] = ((0.05, 0.36, 0.14), (0.4, 0.3, 0.2), 0.55, 0.15)

def _tri(pts, th, key, y0=0.0, bevel=0.006):
    bm = bmesh.new()
    vs = [bm.verts.new((x, y0 - th / 2, z)) for x, z in pts]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.y += th
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("t")
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("t", me)
    bpy.context.collection.objects.link(o)
    return fin(o, key, bevel)

_ROWF = [[1, 0, 0], [0, 0, -1], [0, 1, 0]]     # testo leggibile da -Y (fronte)

def _screws(pts, y=-0.009):
    for x, z in pts:
        cyl((x, y, z), 0.011, 0.008, "steel", "Y", 8, 0.002)

def sign_warn():
    _signmats()
    _tri([(0, 0.30), (-0.30, -0.2), (0.30, -0.2)], 0.012, "trim", 0.0, 0.012)
    _tri([(0, 0.255), (-0.255, -0.178), (0.255, -0.178)], 0.006, "yellow", -0.008, 0.004)
    text("!", 0.26, (0.0, -0.0125, -0.03), _ROWF, "trim")
    box((0, -0.0125, -0.135), (0.05, 0.004, 0.05), "trim", 0.002)
    _screws([(0, 0.2), (-0.2, -0.15), (0.2, -0.15)])

def _backplate(w, h, cz=0.0):
    """lamiera di supporto spessa con bordo ripiegato: il cartello non e' piu' un cartoncino"""
    box((0, 0.022, cz), (w, 0.028, h), "steel", 0.008)
    for sx in (-1, 1):
        box((sx * (w / 2 - 0.008), 0.004, cz), (0.016, 0.02, h), "steel", 0.003)
    for sz in (-1, 1):
        box((0, 0.004, cz + sz * (h / 2 - 0.008)), (w, 0.02, 0.016), "steel", 0.003)

def sign_ppe():
    _signmats()
    _backplate(0.62, 0.94, -0.14)
    cyl((0, 0, 0.0), 0.26, 0.012, "blue", "Y", 40, 0.006)
    bpy.ops.mesh.primitive_torus_add(major_segments=40, minor_segments=6, major_radius=0.235, minor_radius=0.008, location=(0, -0.007, 0.0), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.object, "decal", 0)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=10, radius=1.0, location=(0, -0.012, 0.03)); o = bpy.context.object
    o.scale = (0.12, 0.012, 0.09); fin(o, "decal", 0)                                                    # calotta del casco
    box((0, -0.012, -0.045), (0.25, 0.012, 0.02), "decal", 0.006)                                          # visiera
    box((0, -0.017, 0.07), (0.022, 0.008, 0.07), "decal", 0.003)                                           # cresta
    box((0, 0, -0.34), (0.52, 0.012, 0.13), "blue", 0.006)
    text("HARD HAT", 0.075, (0.0, -0.0075, -0.34), _ROWF, "decal")
    _screws([(-0.22, -0.34), (0.22, -0.34)])

def sign_exit():
    _signmats()
    _backplate(0.7, 0.3)
    box((0, 0.002, 0), (0.66, 0.008, 0.26), "decal", 0.012)
    box((0, 0, 0), (0.62, 0.012, 0.22), "green", 0.01)
    text("EXIT", 0.15, (-0.07, -0.0085, 0.0), _ROWF, "decal")
    _tri([(0.2, 0.06), (0.2, -0.06), (0.27, 0.0)], 0.006, "decal", -0.008, 0.002)
    _screws([(-0.28, 0.09), (0.28, 0.09), (-0.28, -0.09), (0.28, -0.09)])

def sign_noentry():
    _signmats()
    _backplate(0.58, 0.58)
    cyl((0, 0, 0.0), 0.26, 0.012, "red", "Y", 40, 0.006)
    box((0, -0.008, 0), (0.38, 0.008, 0.09), "decal", 0.004)
    _screws([(0, 0.2), (0, -0.2)])


def cistern():   # cisterna d'acqua cilindrica in lamiera ondulata: anelli di rinforzo, boccaporto, scaletta, tubo e valvola, scritta WATER
    EXTRA_KIND["Vernice"] = ((0.62, 0.55, 0.42), (0.45, 0.3, 0.2), 0.7, 0.2)
    R, H = 1.3, 2.6
    cyl((0, 0, H / 2), R, H, "paint", "Z", 48, 0.01)
    for k in range(9):
        bpy.ops.mesh.primitive_torus_add(major_segments=48, minor_segments=8, major_radius=R + 0.005, minor_radius=0.03, location=(0, 0, 0.2 + k * 0.28)); fin(bpy.context.object, "paint", 0)
    cyl((0, 0, 0.04), R + 0.05, 0.08, "steel", "Z", 48, 0.01)
    cyl((0, 0, H + 0.03), R - 0.05, 0.08, "paint", "Z", 48, 0.01)
    cone((0, 0, H + 0.15), R - 0.1, 0.5, 0.2, "paint", "Z", 48)
    cyl((0.3, 0.2, H + 0.32), 0.3, 0.12, "steel", "Z", 24, 0.01)                      # boccaporto
    cyl((0.3, 0.2, H + 0.4), 0.22, 0.05, "rust", "Z", 20, 0.005)
    for sx in (-1, 1):                                                                 # scaletta a pioli sul fianco
        box((sx * 0.22 + 0.0, R + 0.06, 1.35), (0.05, 0.05, 2.7), "steel", 0.004)
    for k in range(10):
        box((0, R + 0.06, 0.2 + k * 0.26), (0.44, 0.04, 0.04), "steel", 0.003)
    cyl((0.9, -R + 0.1, 0.45), 0.06, 0.7, "steel", "Y", 14, 0.005)                    # tubo di scarico
    cyl((0.9, -R - 0.3, 0.45), 0.07, 0.1, "steel", "Y", 14, 0.005)
    cyl((0.9, -R - 0.15, 0.75), 0.05, 0.2, "red", "Z", 12, 0.004)                      # valvola a volantino
    cyl((0.9, -R - 0.15, 0.87), 0.12, 0.025, "red", "Z", 16, 0.004)
    rows = [[1, 0, 0], [0, 0, -1], [0, 1, 0]]
    text("ACQUA / WATER", 0.28, (0.0, -R - 0.005, 1.7), rows, "decal")
    box((0.0, -R - 0.003, 1.35), (1.6, 0.006, 0.12), "blue", 0.0)
    text("MDSC LAB", 0.12, (0.0, -R - 0.008, 1.35), rows, "decal")


def trolley():   # carrello portapacchi in tubo arancio con piano di lamiera e quattro ruote orbitanti (stile deposito sotterraneo)
    box((0, 0, 0.32), (0.9, 0.6, 0.04), "steel", 0.006)
    box((0, 0, 0.29), (0.82, 0.52, 0.03), "orange", 0.004)
    for sx in (-1, 1):
        cyl((sx * 0.43, -0.27, 0.8), 0.016, 1.0, "orange", "Z", 10, 0.002)       # montanti
        cyl((sx * 0.43, 0.27, 0.8), 0.016, 1.0, "orange", "Z", 10, 0.002)
        cyl((sx * 0.43, 0.0, 1.28), 0.016, 0.6, "orange", "Y", 10, 0.002)         # maniglione
        for z in (0.55, 0.8, 1.05):
            cyl((sx * 0.43, 0.0, z), 0.012, 0.54, "orange", "Y", 8, 0.002)        # traverse
    for sx in (-1, 1):
        for sy in (-1, 1):
            cyl((sx * 0.38, sy * 0.24, 0.2), 0.011, 0.14, "steel", "Z", 8, 0.002)
            cyl((sx * 0.38, sy * 0.24, 0.1), 0.085, 0.045, "rubber", "X", 18, 0.006)
    box((-0.2, 0.0, 0.37), (0.35, 0.3, 0.09), "beige", 0.008)                      # tower di un PC vecchio appoggiato

def shelfpc():   # scaffale metallico petrolio con monitor CRT, case di PC beige e scatole
    for sx in (-1, 1):
        for sy in (-1, 1):
            cyl((sx * 0.55, sy * 0.2, 0.9), 0.02, 1.8, "steel", "Z", 10, 0.002)
    for z in (0.12, 0.7, 1.28, 1.8):
        box((0, 0, z), (1.15, 0.45, 0.025), "teal", 0.004)
    box((-0.25, 0.0, 0.95), (0.45, 0.4, 0.34), "beige", 0.02, seg=2)                 # CRT: scocca
    box((-0.25, F * 0.2, 0.95), (0.36, 0.01, 0.26), "trim", 0.006)                    # vetro scuro
    box((-0.25, 0.1, 0.8), (0.3, 0.3, 0.06), "beige", 0.01)
    box((0.3, 0.0, 0.89), (0.22, 0.4, 0.34), "beige", 0.012)                          # tower
    box((0.3, F * 0.2, 1.0), (0.18, 0.01, 0.05), "trim", 0.003)
    box((0.3, F * 0.2, 0.9), (0.18, 0.01, 0.02), "trim", 0.002)
    box((0.1, 0.0, 0.36), (0.5, 0.4, 0.22), "beige", 0.012, rot=(0, 0, 0.0))          # case orizzontale
    box((-0.35, 0.0, 0.2), (0.3, 0.3, 0.14), "wood", 0.006)                           # scatolone
    box((0.35, 0.0, 1.43), (0.3, 0.35, 0.28), "wood", 0.006)
    box((-0.3, 0.0, 1.4), (0.4, 0.3, 0.22), "beige", 0.01)

def cagelamp():  # lampada a parete con gabbia metallica e vetro, bracciolo (come nei sottoscala)
    box((0, 0.02, 0), (0.12, 0.04, 0.18), "steel", 0.006)
    cyl((0, -0.07, 0), 0.03, 0.12, "steel", "Y", 10, 0.003)
    cyl((0, -0.17, 0), 0.07, 0.16, "olive", "Y", 18, 0.005)
    cyl((0, -0.26, 0), 0.065, 0.04, "trim", "Y", 18, 0.004)
    for k in range(6):
        a = k * math.pi / 3
        cyl((math.cos(a) * 0.075, -0.17, math.sin(a) * 0.075), 0.005, 0.2, "steel", "Y", 6, 0.001)
    for z in (-0.06, 0.0, 0.06):
        bpy.ops.mesh.primitive_torus_add(major_segments=18, minor_segments=5, major_radius=0.077, minor_radius=0.005, location=(0, -0.17 + z, 0), rotation=(math.pi / 2, 0, 0)); fin(bpy.context.object, "steel", 0)

def bunker_wall():   # muro di blocchi di cemento a corsi sfalsati con vano 3,0 x 2,7, architrave sporgente, putrella a sinistra con rivetti, tubo arrugginito a destra, soglia in lamiera striata
    import random
    r = random.Random(4)
    BW, BH, OW, OH = 0.4, 0.2, 1.5, 2.7
    X0, X1, ZH = -3.5, 3.5, 4.6
    row = 0
    z = 0.0
    while z < ZH - 0.01:
        h = min(BH, ZH - z)
        x = X0 - (BW * 0.5 if row % 2 else 0.0)
        while x < X1:
            xa, xb = max(x, X0), min(x + BW, X1)
            if xb - xa > 0.03:
                cx, cz = (xa + xb) / 2, z + h / 2
                inside = (xb > -OW - 0.02 and xa < OW + 0.02 and z < OH + 0.02)
                if not inside:
                    d = r.uniform(-0.012, 0.01)
                    box((cx, d, cz), (xb - xa - 0.012, 0.78 + d, h - 0.012), "conc" if r.random() < 0.6 else "conc2", 0.006)
            x += BW
        z += BH; row += 1
    # lastra di fondo con il vano 3,0 x 2,7 lasciato libero (prima era piena e dalla porta aperta si vedeva un velo scuro)
    box((-(OW + X1) / 2, 0.1, ZH / 2), (X1 - OW, 0.5, ZH), "trim", 0.0)
    box(((OW + X1) / 2, 0.1, ZH / 2), (X1 - OW, 0.5, ZH), "trim", 0.0)
    box((0, 0.1, (OH + ZH) / 2), (2 * OW, 0.5, ZH - OH), "trim", 0.0)
    box((0, -0.44, OH + 0.13), (3.9, 0.3, 0.26), "conc", 0.012)
    box((0, -0.3, OH - 0.05), (3.2, 0.1, 0.1), "trim", 0.004)
    box((-OW - 0.06, -0.3, OH / 2), (0.12, 0.16, OH), "grey", 0.01)
    box((OW + 0.06, -0.3, OH / 2), (0.12, 0.16, OH), "grey", 0.01)
    box((0, -0.3, OH + 0.02), (3.2, 0.16, 0.12), "grey", 0.01)
    box((0, -0.35, 0.03), (3.3, 0.5, 0.06), "grey", 0.008)
    for i in range(-7, 8):
        box((i * 0.2, -0.6, 0.065), (0.1, 0.012, 0.012), "steel", 0.002, rot=(0, 0, 0.5))
    box((-2.05, -0.5, 1.6), (0.18, 0.12, 3.2), "grey", 0.008)
    box((-2.05, -0.5, 1.6), (0.05, 0.2, 3.2), "grey", 0.004)
    for k in range(14):
        cyl((-2.05 - 0.07, -0.57, 0.2 + k * 0.22), 0.012, 0.02, "steel", "Y", 8, 0.002)
    cyl((2.1, -0.5, 1.7), 0.07, 3.4, "rust", "Z", 14, 0.004)
    for zz in (0.5, 1.5, 2.5):
        box((2.1, -0.46, zz), (0.2, 0.06, 0.05), "grey", 0.004)
    box((0, -0.5, OH + 0.55), (0.18, 0.12, 0.14), "olive", 0.01)
    box((2.0, -0.46, 1.3), (0.34, 0.1, 0.48), "grey", 0.01)
    box((2.0, -0.53, 1.4), (0.2, 0.02, 0.14), "trim", 0.004)
    for k in range(5):
        box((-1.3 + k * 0.65, -0.402, OH + 0.5 - r.random() * 0.1), (0.05 + r.random() * 0.05, 0.004, 0.4 + r.random() * 0.5), "conc2", 0.0)

def bunker_leaf():   # anta scorrevole 1,46 x 2,6 in lamiera ondulata verticale sabbia-rosata, cornice verdastra, cerniere, serratura; LEAF=R aggiunge la targa rattoppata
    LW, LH = 1.46, 2.6
    right = os.environ.get("LEAF", "L") == "R"
    sd = 1 if right else -1
    box((0, 0.0, LH / 2 + 0.02), (LW, 0.05, LH), "gdg", 0.006)
    for k in range(11):
        kx = -0.66 + k * 0.132
        box((kx, -0.03 if k % 2 == 0 else -0.06, LH / 2 + 0.02), (0.1, 0.03, LH - 0.12), "tan", 0.012, seg=2)
    for zz in (LH - 0.06, 0.1):
        box((0, -0.075, zz), (LW, 0.06, 0.11), "gdg", 0.006)
    for xx in (-LW / 2 + 0.04, LW / 2 - 0.04):
        box((xx, -0.075, LH / 2 + 0.02), (0.08, 0.06, LH), "gdg", 0.006)
    for zz in (0.5, 1.3, 2.1):
        box((sd * (LW / 2 - 0.02), -0.1, zz), (0.1, 0.07, 0.24), "grey", 0.008)
        cyl((sd * (LW / 2 + 0.02), -0.12, zz), 0.03, 0.26, "steel", "Z", 12, 0.003)
    box((-sd * 0.6, -0.1, 1.1), (0.26, 0.05, 0.42), "trim", 0.01)
    box((-sd * 0.6, -0.13, 1.12), (0.07, 0.03, 0.26), "steel", 0.005)
    cyl((-sd * 0.6, -0.14, 1.28), 0.03, 0.03, "steel", "Y", 10, 0.003)
    for zz in (LH - 0.06, 0.1):
        for k in range(9):
            cyl((-0.64 + k * 0.16, -0.11, zz), 0.012, 0.015, "steel", "Y", 8, 0.002)
    if right:
        box((0.05, -0.095, 1.75), (1.0, 0.02, 0.46), "tan", 0.004)
        box((0.0, -0.108, 1.72), (0.52, 0.01, 0.2), "grey", 0.002)
        box((0.0, -0.114, 1.72), (0.44, 0.006, 0.13), "decal", 0.0)
        for ex in (-0.45, 0.45):
            box((ex + 0.05, -0.108, 1.75), (0.04, 0.012, 0.46), "grey", 0.001)
    box((0.2, -0.085, 0.5), (0.4, 0.02, 0.5), "gdg", 0.006, rot=(0, 0, 0.05))

{"bunker_wall": bunker_wall, "bunker_leaf": bunker_leaf, "cistern": cistern, "trolley": trolley, "shelfpc": shelfpc, "cagelamp": cagelamp, "sign_warn": sign_warn, "sign_ppe": sign_ppe, "sign_exit": sign_exit, "sign_noentry": sign_noentry, "cabinet": cabinet, "rockblock": rockblock, "ladder": ladder, "shovel": shovel, "sledge": sledge, "bucket": bucket, "planks": planks, "woodcart": woodcart, "ropecoil": ropecoil, "jerrycan": jerrycan, "generator": generator, "case": case, "fan": fan, "cylinders": cylinders, "jackhammer": jackhammer, "drill": drill,
 "ore_cart": ore_cart, "crates": crates, "pipe": pipe, "oildrum": oildrum, "ledlamp": ledlamp, "shed": shed, "sign_danger": sign_danger, "sign_board": sign_board, "tent": tent, "robot": robot, "plasmacell": plasmacell, "microscope": microscope, "ultrasound": ultrasound, "computer": computer, "turbine_case": turbine_case, "silo_panel": silo_panel, "turbine_rotor": turbine_rotor, "wagon": wagon, "robodog": robodog, "rudroid": rudroid}[PROP]()
exec(compile(open(os.path.join(_D, "_mdsc_tail.py")).read(), "tail", "exec"), globals())
