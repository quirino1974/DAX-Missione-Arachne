# Braccia e mani del giocatore sul fucile (stesso sistema di riferimento di rifle.py: canna +X, Z su).
# Destra: impugnatura, indice sul grilletto, orologio al polso. Sinistra: sotto il guardamano. Maniche di giacca scura.
# Uso: blender -b --python arm_rifle.py -- <uscita.glb>
import bpy, math, sys
from mathutils import Vector
out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/arm_rifle.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, col, metal=0.0, rough=0.7):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    return m
M = {
    "skin": mat("Pelle", (0.56, 0.38, 0.29), 0.0, 0.62),
    "nail": mat("Unghia", (0.72, 0.55, 0.47), 0.0, 0.35),
    "sleeve": mat("ManicaGiacca", (0.035, 0.042, 0.052), 0.0, 0.92),
    "cuff": mat("Polsino", (0.02, 0.024, 0.03), 0.0, 0.95),
    "strap": mat("CinturinoOrologio", (0.02, 0.02, 0.022), 0.0, 0.6),
    "bezel": mat("CassaOrologio", (0.55, 0.56, 0.58), 0.9, 0.3),
    "dial": mat("Quadrante", (0.02, 0.03, 0.035), 0.2, 0.2),
}

def fin(o, key):
    o.data.materials.clear()
    o.data.materials.append(M[key])
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.shade_smooth()
    return o

def sph(c, r, key, sc=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=9, radius=r, location=c)
    o = bpy.context.object
    o.scale = sc
    return fin(o, key)

def tube(a, b, r1, r2, key, verts=14, caps=True):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=d.length, location=(a + b) / 2, end_fill_type='NGON')
    o = bpy.context.object
    o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
    return fin(o, key)

def capsule(a, b, r, key, r2=None):
    r2 = r if r2 is None else r2
    tube(a, b, r, r2, key)
    sph(a, r, key)
    sph(b, r2, key)

def box(c, s, key, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(location=c, rotation=rot)
    o = bpy.context.object
    o.scale = (s[0] / 2, s[1] / 2, s[2] / 2)
    return fin(o, key)

def finger(pts, r0, r1, nail=True):
    n = len(pts)
    for i in range(n - 1):
        ra = r0 + (r1 - r0) * i / (n - 1)
        rb = r0 + (r1 - r0) * (i + 1) / (n - 1)
        capsule(pts[i], pts[i + 1], ra, "skin", rb)
    if nail:
        a, b = Vector(pts[-2]), Vector(pts[-1])
        m = a.lerp(b, 0.62)
        sph(m + Vector((0, 0, 0.0)), r1 * 0.78, "nail", (1.0, 1.0, 0.45))

def sleeve(w, d, length, r_wrist, r_end, cuff=True, watch=False):
    """Avambraccio nudo breve + polsino + manica lunga; d = direzione unitaria dal polso verso il gomito."""
    w, d = Vector(w), Vector(d).normalized()
    tube(w, w + d * 0.05, r_wrist, r_wrist * 1.12, "skin")
    if watch:
        wc = w + d * 0.024
        tube(wc - d * 0.011, wc + d * 0.011, r_wrist * 1.08, r_wrist * 1.1, "strap", 18)
        up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
        nrm = (up - d * up.dot(d)).normalized()
        box(wc + nrm * (r_wrist * 1.1 + 0.002), (0.030, 0.030, 0.007), "bezel")
        box(wc + nrm * (r_wrist * 1.1 + 0.0065), (0.024, 0.024, 0.003), "dial")
    tube(w + d * 0.05, w + d * 0.085, r_wrist * 1.5, r_wrist * 1.55, "cuff", 16)                      # polsino
    tube(w + d * 0.085, w + d * length, r_wrist * 1.55, r_end, "sleeve", 16)                           # manica

# ---------------------------------------------------------------- MANO DESTRA (-Y = lato destro del tiratore)
def right_hand():
    # palmo sul lato destro dell'impugnatura
    sph((0.185, -0.040, -0.075), 0.030, "skin", (1.15, 0.62, 1.15))
    sph((0.150, -0.036, -0.056), 0.022, "skin", (1.0, 0.8, 1.0))                  # base del pollice
    for k, z in enumerate((-0.052, -0.074, -0.095, -0.115)):                     # nocche
        sph((0.220, -0.040, z), 0.0125, "skin")
    # indice sul grilletto
    finger([(0.222, -0.040, -0.052), (0.247, -0.030, -0.060), (0.262, -0.016, -0.066), (0.262, -0.004, -0.068)], 0.0115, 0.0085)
    # medio, anulare, mignolo avvolti davanti all'impugnatura
    for z, ln in ((-0.075, 1.0), (-0.096, 0.95), (-0.116, 0.82)):
        f = [(0.222, -0.040, z), (0.228, -0.022, z - 0.001), (0.226, 0.000, z - 0.002), (0.212, 0.016 * ln, z - 0.003), (0.196, 0.020 * ln, z - 0.004)]
        finger(f, 0.0118 * (0.96 if z < -0.11 else 1), 0.0085)
    # pollice sul lato sinistro, dietro l'impugnatura, lungo il castello
    finger([(0.150, -0.036, -0.056), (0.150, -0.018, -0.044), (0.160, 0.016, -0.040), (0.190, 0.030, -0.036), (0.215, 0.034, -0.032)], 0.0135, 0.0095)
    # polso e avambraccio verso il basso-destra-dietro
    sleeve((0.135, -0.040, -0.082), (-0.42, -0.34, -0.55), 0.46, 0.0255, 0.040, watch=True)

# ---------------------------------------------------------------- MANO SINISTRA (sotto il guardamano)
def left_hand():
    sph((0.540, 0.000, -0.044), 0.033, "skin", (1.2, 1.0, 0.55))                  # palmo sotto il guardamano
    for k, x in enumerate((0.505, 0.530, 0.555, 0.580)):                          # dita avvolte dal lato destro sopra
        ln = 1.0 - 0.07 * abs(k - 1.2)
        finger([(x, 0.020, -0.048), (x, -0.012, -0.050), (x, -0.032, -0.028), (x, -0.030, 0.000), (x, -0.014, 0.026 * ln)], 0.0112, 0.0082)
    finger([(0.495, 0.026, -0.040), (0.510, 0.030, -0.018), (0.540, 0.028, 0.004), (0.572, 0.026, 0.018)], 0.0135, 0.0098)   # pollice sul lato sinistro
    sleeve((0.468, 0.012, -0.064), (-0.62, 0.30, -0.40), 0.5, 0.0255, 0.040)

right_hand()
left_hand()
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True)
print("ARM OK")
