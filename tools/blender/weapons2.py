# Doppietta e pugnale da combattimento generici MDSC (nessun marchio). Canna/lama lungo +X, Z su.
# Uso: WEAPON=double|dagger blender -b --python weapons2.py -- <uscita.glb>
import bpy, bmesh, math, sys, os
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/w.glb"
WEAPON = os.environ.get("WEAPON", "double")
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, col, metal, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    return m

M = {
    "steel": mat("AcciaioBrunito", (0.06, 0.065, 0.075), 0.95, 0.35),
    "worn": mat("AcciaioUsurato", (0.38, 0.38, 0.39), 0.9, 0.4),
    "blade": mat("Lama", (0.62, 0.64, 0.67), 0.95, 0.22),
    "wood": mat("Legno", (0.33, 0.16, 0.07), 0.0, 0.5),
    "woodd": mat("LegnoScuro", (0.17, 0.08, 0.035), 0.0, 0.55),
    "brass": mat("Ottone", (0.62, 0.45, 0.16), 0.9, 0.3),
    "rubber": mat("Gomma", (0.02, 0.02, 0.02), 0.0, 0.85),
    "leather": mat("Cuoio", (0.2, 0.1, 0.05), 0.0, 0.8),
    "black": mat("Nero", (0.01, 0.01, 0.012), 0.0, 0.6),
}

def finish(o, key, bevel=0.002, seg=2):
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0 and min(o.dimensions) > bevel * 3:
        md = o.modifiers.new("b", "BEVEL")
        md.width = bevel
        md.segments = seg
        md.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier="b")
    bpy.ops.object.shade_smooth()
    o.data.materials.clear()
    o.data.materials.append(M[key])
    o.select_set(False)
    return o

def box(loc, size, key, rot=(0, 0, 0), bevel=0.002):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.object
    o.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    return finish(o, key, bevel)

def cyl(loc, r, length, key, axis="X", verts=24, bevel=0.001):
    rot = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=length, location=loc, rotation=rot)
    return finish(bpy.context.object, key, bevel)

def sphere(loc, r, key):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=20, ring_count=12)
    return finish(bpy.context.object, key, 0)

def prism(points, thick, key, y0=0.0, bevel=0.002):
    """Profilo in X-Z estruso lungo Y."""
    bm = bmesh.new()
    vs = [bm.verts.new((x, y0 - thick / 2, z)) for x, z in points]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.y += thick
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("p")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("p", me)
    bpy.context.collection.objects.link(o)
    return finish(o, key, bevel)

def cut(target, cutter):
    bpy.context.view_layer.objects.active = target
    md = target.modifiers.new("c", "BOOLEAN")
    md.operation = "DIFFERENCE"
    md.object = cutter
    md.solver = "EXACT"
    bpy.ops.object.modifier_apply(modifier="c")
    bpy.data.objects.remove(cutter, do_unlink=True)

if WEAPON == "double":
    # canne affiancate con foro, nervatura centrale, bocchini e mirino a perlina in ottone
    for sy in (-1, 1):
        bar = cyl((0.42, sy * 0.0155, 0.03), 0.0148, 0.70, "steel", verts=28)
        hole = cyl((0.78, sy * 0.0155, 0.03), 0.0108, 0.1, "steel", verts=20, bevel=0)
        cut(bar, hole)
        cyl((0.768, sy * 0.0155, 0.03), 0.0162, 0.012, "worn", verts=28, bevel=0.0005)
    box((0.42, 0, 0.0525), (0.70, 0.012, 0.01), "steel")                         # nervatura superiore
    box((0.42, 0, 0.0275), (0.70, 0.008, 0.012), "steel")                         # nervatura tra le canne
    sphere((0.745, 0, 0.0605), 0.0048, "brass")                                    # mirino a perlina
    # bascula (ricevitore) con fianchi incisi e leva di apertura
    rec = box((0.045, 0, 0.012), (0.17, 0.062, 0.074), "worn", bevel=0.006)
    for sy in (-1, 1):
        box((0.045, sy * 0.0315, 0.012), (0.12, 0.002, 0.05), "steel", bevel=0.0008)
        sphere((0.115, sy * 0.032, 0.012), 0.005, "brass")                         # perno
    box((0.0, 0, 0.052), (0.05, 0.012, 0.01), "worn", rot=(0, 0.25, 0))           # chiave di apertura
    for sy in (-1, 1):                                                                # cani esterni
        box((-0.03, sy * 0.0185, 0.058), (0.012, 0.01, 0.034), "steel", rot=(0, -0.5, 0), bevel=0.0012)
        box((-0.044, sy * 0.0185, 0.075), (0.016, 0.01, 0.008), "steel", rot=(0, -0.5, 0), bevel=0.0008)
    # asta (fore-end) in legno con bordi arrotondati, fascetta in ottone, cappuccio
    box((0.27, 0, -0.004), (0.26, 0.066, 0.05), "wood", bevel=0.012)
    box((0.405, 0, 0.0), (0.012, 0.07, 0.06), "brass", bevel=0.002)
    for k in range(6):                                                                # zigrinatura dell'asta
        box((0.16 + k * 0.012, 0, -0.03), (0.004, 0.05, 0.003), "woodd", bevel=0)
    # ponticello e due grilletti
    box((-0.03, 0, -0.04), (0.12, 0.034, 0.004), "worn", bevel=0.001)
    box((-0.085, 0, -0.03), (0.004, 0.034, 0.024), "worn", bevel=0.001)
    box((0.03, 0, -0.03), (0.004, 0.034, 0.024), "worn", bevel=0.001)
    for tx in (-0.04, -0.01):
        box((tx, 0, -0.022), (0.006, 0.008, 0.026), "steel", rot=(0, 0.3, 0), bevel=0.0008)
    # piccola impugnatura (collo del calcio) e calcio con guancia, calciolo di gomma
    stock = prism([(-0.07, 0.05), (0.0, 0.05), (0.0, -0.035), (-0.06, -0.06), (-0.14, -0.075), (-0.37, -0.12),
                   (-0.38, 0.02), (-0.2, 0.052)], 0.05, "wood", bevel=0.01)
    prism([(-0.375, -0.125), (-0.385, 0.02), (-0.395, 0.024), (-0.385, -0.13)], 0.054, "rubber", bevel=0.003)
    sphere((-0.04, 0, -0.058), 0.0, "woodd") if False else None
    box((-0.09, 0, 0.0), (0.004, 0.05, 0.06), "brass", rot=(0, 0.4, 0), bevel=0.0008)   # placca di congiunzione
    box((-0.13, 0, 0.049), (0.06, 0.036, 0.006), "woodd", bevel=0.001)                 # linea della guancia
elif WEAPON == "dagger":
    # lama a doppio taglio con scanalatura centrale e punta, guardia, impugnatura di cuoio con spire e pomolo
    blade = prism([(0.1, 0.017), (0.3, 0.015), (0.385, 0.0), (0.3, -0.015), (0.1, -0.017)], 0.0065, "blade", bevel=0.0012)
    # filo: smusso piano sui due lati (lama a lenticchia)
    cutter1 = box((0.24, 0.0, 0.0), (0.33, 0.014, 0.004), "black", bevel=0)
    for sy in (-1, 1):
        box((0.26, sy * 0.0032, 0.0), (0.26, 0.0012, 0.006), "worn", bevel=0)      # scanalatura (sguscio)
    bpy.data.objects.remove(cutter1, do_unlink=True)
    box((0.095, 0, 0.0), (0.012, 0.016, 0.040), "worn", bevel=0.001)                # ricasso
    # guardia a croce leggermente incurvata
    box((0.075, 0, 0.0), (0.014, 0.014, 0.1), "steel", bevel=0.003)
    box((0.082, 0, 0.0), (0.004, 0.016, 0.104), "worn", bevel=0.001)
    sphere((0.075, 0, 0.05), 0.009, "brass")
    sphere((0.075, 0, -0.05), 0.009, "brass")
    # impugnatura ovale in cuoio con spire di cordino
    cyl((0.0, 0, 0.0), 0.0135, 0.14, "leather", axis="X", verts=18, bevel=0)
    for k in range(9):
        cyl((-0.056 + k * 0.014, 0, 0.0), 0.0149, 0.0045, "black", axis="X", verts=18, bevel=0)
    cyl((0.058, 0, 0.0), 0.0165, 0.012, "brass", axis="X", verts=18, bevel=0.001)   # collarino
    sphere((-0.085, 0, 0.0), 0.021, "steel")                                          # pomolo
    cyl((-0.1, 0, 0.0), 0.006, 0.01, "brass", axis="X", verts=12, bevel=0)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True)
