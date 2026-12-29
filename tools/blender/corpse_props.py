# Oggetti accanto ai cadaveri: torcia, radio portatile, tessera "LENIN BASE shift supervisor", zaino della spedizione, maschera antigas GP-5.
# Uso: blender -b --python corpse_props.py -- <cartella_uscita>      (scrive cad_prop_<nome>.glb). Modelli e texture nostri; origine = centro dell'oggetto appoggiato a terra (z=0).
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector, Matrix, Euler
SZ = 256
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUTD = args[0] if args else os.path.join(os.environ.get("DAX_TMP", "tmp"), "tmp_ab/bl")
V = Vector
# ------------------------------------------------------------------ texture procedurali (numpy, tileable)
def _field(n, k0, seed, p=2.0):
    rg = np.random.RandomState(seed)
    f = rg.normal(size=(n, n))
    F = np.fft.fft2(f)
    fx = np.fft.fftfreq(n)[:, None] * n
    fy = np.fft.fftfreq(n)[None, :] * n
    k = np.sqrt(fx * fx + fy * fy)
    F *= 1.0 / (1.0 + (k / k0) ** p)
    F[0, 0] = 0
    r = np.real(np.fft.ifft2(F))
    r = (r - r.min()) / (r.max() - r.min() + 1e-9)
    return r

def fbm(n, seed, k0=4.0, octs=4):
    out = np.zeros((n, n))
    amp = 1.0
    tot = 0.0
    for o in range(octs):
        out += amp * _field(n, k0 * (2 ** o), seed + o * 17)
        tot += amp
        amp *= 0.5
    out /= tot
    return (out - out.min()) / (out.max() - out.min() + 1e-9)

def normal_from_height(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    nz = np.ones_like(h)
    ln = np.sqrt(gx * gx + gy * gy + nz * nz)
    return np.stack([-gx / ln * 0.5 + 0.5, gy / ln * 0.5 + 0.5, nz / ln * 0.5 + 0.5, np.ones_like(h)], axis=-1)

def mkimg(name, arr, cs="sRGB"):
    n = arr.shape[0]
    im = bpy.data.images.new(name, n, n, alpha=False)
    im.colorspace_settings.name = cs
    a = np.clip(arr, 0, 1)
    if a.shape[-1] == 3:
        a = np.concatenate([a, np.ones((n, n, 1))], axis=-1)
    im.pixels.foreach_set(a.astype(np.float32).ravel())
    im.pack()
    return im

def col(arr_rgb, shape):
    return np.ones(shape + (3,)) * np.array(arr_rgb)

def tex_skin(n, tint=(0.30, 0.25, 0.23), so=0):
    b1 = fbm(n, 11 + so, 3, 4)
    b2 = fbm(n, 23, 8, 3)
    base = col(tint, (n, n))
    purple = col((0.20, 0.12, 0.17), (n, n))
    base = base * (1 - b1[..., None]) + purple * b1[..., None]
    pale = fbm(n, 31, 2, 3)
    base = base * (0.75 + 0.5 * pale[..., None])
    rid = 1.0 - np.abs(2.0 * fbm(n, 41, 5, 3) - 1.0)
    veins = np.clip((rid - 0.93) * 14.0, 0, 1)
    base = base * (1 - 0.8 * veins[..., None]) + col((0.05, 0.07, 0.12), (n, n)) * 0.8 * veins[..., None]
    sore = np.clip((fbm(n, 53, 10, 2) - 0.78) * 9.0, 0, 1)
    base = base * (1 - sore[..., None]) + col((0.30, 0.04, 0.03), (n, n)) * sore[..., None]
    base *= 0.9 + 0.2 * b2[..., None]
    h = 0.5 + 0.25 * fbm(n, 61, 24, 3) - 0.3 * sore + 0.2 * veins
    rough = np.clip(0.62 - 0.35 * sore + 0.1 * (b2 - 0.5), 0.2, 0.95)
    return base, normal_from_height(h, 3.0 * n / 256), rough

def tex_fabric(n, color, seed, weave=64.0, dirt=0.5, stain=0.0, gloss=0.55):
    yy, xx = np.mgrid[0:n, 0:n] / n
    w = 0.5 + 0.25 * np.sin(xx * weave * 2 * math.pi) * np.sin(yy * weave * 2 * math.pi) + 0.12 * np.sin(xx * weave * 4 * math.pi)
    d = fbm(n, seed, 3, 5)
    base = col(color, (n, n)) * (0.82 + 0.3 * w[..., None])
    dirtc = col((0.07, 0.06, 0.05), (n, n))
    dm = np.clip((d - 0.45) * 2.2, 0, 1) * dirt
    base = base * (1 - dm[..., None]) + dirtc * dm[..., None]
    if stain > 0:
        s = np.clip((fbm(n, seed + 5, 3, 4) - 0.62) * 6.0, 0, 1) * stain
        base = base * (1 - s[..., None]) + col((0.16, 0.025, 0.02), (n, n)) * s[..., None]
        g = np.clip((fbm(n, seed + 9, 5, 3) - 0.7) * 8.0, 0, 1) * stain * 0.6
        base = base * (1 - g[..., None]) + col((0.12, 0.2, 0.05), (n, n)) * g[..., None]
    tear = np.clip(1.0 - np.abs(fbm(n, seed + 13, 6, 2) - 0.5) * 70.0, 0, 1)
    tear *= (fbm(n, seed + 14, 2, 2) > 0.62)
    base = base * (1 - 0.7 * tear[..., None])
    h = w * 0.6 + 0.3 * d - 0.5 * tear
    rough = np.clip(gloss + 0.25 * d + 0.1 * (0.5 - w), 0.2, 1.0)
    return base, normal_from_height(h, 2.2 * n / 256), rough

def tex_silk(n):
    yy, xx = np.mgrid[0:n, 0:n] / n
    f = fbm(n, 71, 3, 3)
    fib = 0.5 + 0.5 * np.sin((xx * 90 + 6 * f) * math.pi) * np.sin((yy * 7 + 2 * f) * math.pi)
    base = col((0.82, 0.8, 0.72), (n, n)) * (0.7 + 0.35 * fib[..., None]) * (0.75 + 0.3 * f[..., None])
    h = fib * 0.7 + f * 0.3
    return base, normal_from_height(h, 2.0 * n / 256), np.clip(0.55 + 0.2 * (1 - fib), 0.3, 0.9)

def mk_mat(name, tex, metal=0.0, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    if tex is not None:
        alb, nrm, rgh = tex
        ia = mkimg(name + "_albedo", alb)
        inn = mkimg(name + "_normal", nrm, "Non-Color")
        orm = np.stack([np.ones_like(rgh), rgh, np.ones_like(rgh) * metal], axis=-1)
        io = mkimg(name + "_orm", orm, "Non-Color")
        ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = ia
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = inn
        to = nt.nodes.new("ShaderNodeTexImage"); to.image = io
        nm = nt.nodes.new("ShaderNodeNormalMap")
        sp = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        nt.links.new(to.outputs["Color"], sp.inputs["Color"])
        nt.links.new(sp.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sp.outputs["Blue"], bsdf.inputs["Metallic"])
    if emit:
        bsdf.inputs["Base Color"].default_value = (*[c * 0.3 for c in emit], 1)
        bsdf.inputs["Emission Color"].default_value = (*emit, 1)
        bsdf.inputs["Emission Strength"].default_value = 3.0
        bsdf.inputs["Roughness"].default_value = 0.35
    return m

def flat_mat(name, c, rough, metal):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m

def dusty(t, d, so=0):
    if d <= 0.0:
        return t
    alb, nrm, rgh = t
    n = alb.shape[0]
    f = fbm(n, 301 + so, 6, 4)
    w = np.clip((f - 0.35) * 2.2, 0, 1)[..., None] * d
    alb = alb * (1 - w) + col((0.42, 0.38, 0.33), (n, n)) * w * (0.8 + 0.3 * fbm(n, 307 + so, 20, 2)[..., None])
    return alb, nrm, np.clip(rgh * (1 - w[..., 0]) + 0.95 * w[..., 0], 0.1, 1.0)

# ------------------------------------------------------------------ utilita'
def tex_wear(n, color, seed, dirt=0.5, scratch=0.5, weave=0.0, gloss=0.5):
    """superficie rigida (plastica, metallo, cartone) con sporco, graffi e polvere"""
    d = fbm(n, seed, 3, 5)
    base = col(color, (n, n)) * (0.85 + 0.25 * fbm(n, seed + 1, 8, 3)[..., None])
    if weave > 0:
        yy, xx = np.mgrid[0:n, 0:n] / n
        w = 0.5 + 0.25 * np.sin(xx * weave * 2 * math.pi) * np.sin(yy * weave * 2 * math.pi)
        base = base * (0.85 + 0.3 * w[..., None])
    else:
        w = np.zeros((n, n))
    dm = np.clip((d - 0.45) * 2.2, 0, 1) * dirt
    base = base * (1 - dm[..., None]) + col((0.06, 0.05, 0.04), (n, n)) * dm[..., None]
    sc = np.clip(1.0 - np.abs(fbm(n, seed + 3, 30, 2) - 0.5) * 40.0, 0, 1) * (fbm(n, seed + 4, 3, 2) > 0.45) * scratch
    base = base * (1 - 0.3 * sc[..., None]) + col((0.6, 0.58, 0.55), (n, n)) * 0.3 * sc[..., None]
    dust = np.clip((fbm(n, seed + 5, 6, 3) - 0.5) * 2.4, 0, 1)[..., None] * 0.3
    base = base * (1 - dust) + col((0.45, 0.42, 0.37), (n, n)) * dust
    h = 0.5 + 0.2 * d - 0.5 * sc + 0.2 * w
    rough = np.clip(gloss + 0.3 * d - 0.2 * sc, 0.2, 1.0)
    return base, normal_from_height(h, 2.0 * n / 256), rough

def M(name, c=None, rough=0.6, metal=0.0, tex=None, emit=None):
    if tex is not None:
        return mk_mat(name, tex, metal)
    if emit:
        return mk_mat(name, None, 0.0, emit)
    return flat_mat(name, c, rough, metal)

def fin(o, m, smooth=True):
    o.data.materials.clear()
    o.data.materials.append(m)
    if smooth:
        bpy.ops.object.shade_smooth()
    return o

def cube(c, s, m, rot=(0, 0, 0), bev=0.003):
    bpy.ops.mesh.primitive_cube_add(location=c, rotation=rot)
    o = bpy.context.object
    o.scale = (s[0] / 2, s[1] / 2, s[2] / 2)
    bpy.ops.object.transform_apply(scale=True)
    if bev > 0:
        md = o.modifiers.new("b", "BEVEL"); md.width = bev; md.segments = 2
        bpy.ops.object.modifier_apply(modifier="b")
    return fin(o, m, False)

def cyl(c, r, h, m, rot=(0, 0, 0), seg=20, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=h, location=c, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r, radius2=r2, depth=h, location=c, rotation=rot)
    return fin(bpy.context.object, m)

def ball(c, r, m, sc=(1, 1, 1), seg=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=max(6, seg // 2), radius=r, location=c)
    o = bpy.context.object
    o.scale = sc
    return fin(o, m)

def tube(pts, r, m, seg=6):
    cu = bpy.data.curves.new("t", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 2
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        bp = sp.bezier_points[i]
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = "AUTO"
    ob = bpy.data.objects.new("t", cu)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return fin(bpy.context.object, m)

def text(s, loc, size, m, bold=False, rot=(0, 0, 0), ext=0.0004):
    cu = bpy.data.curves.new("tx", "FONT")
    cu.body = s
    cu.size = size
    cu.extrude = ext
    cu.resolution_u = 1
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    ob = bpy.data.objects.new("tx", cu)
    ob.location = loc
    ob.rotation_euler = rot
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return fin(bpy.context.object, m, False)

def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUTD, "cad_prop_%s.glb" % name), export_format="GLB", use_selection=True, export_apply=True, export_image_format="JPEG", export_jpeg_quality=88, export_yup=True)
    print("PROP", name, sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"))

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

# ------------------------------------------------------------------ torcia (metallo anodizzato scuro con anelli zigrinati)
reset()
mb = M("TorciaCorpo", tex=tex_wear(SZ, (0.06, 0.07, 0.08), 301, 0.45, 0.8, 0, 0.42), metal=0.75)
mg = M("TorciaGomma", (0.015, 0.015, 0.016), 0.8)
ml = M("TorciaLente", (0.75, 0.8, 0.82), 0.08, 0.1)
R = (math.pi / 2, 0, 0)
cyl((0, 0.0, 0.022), 0.0185, 0.15, mb, R)                                   # corpo lungo Y
for k in range(7):
    cyl((0, -0.055 + k * 0.016, 0.022), 0.0198, 0.006, mg, R)             # anelli zigrinati
cyl((0, 0.095, 0.022), 0.0275, 0.05, mb, R, 24, 0.0275)                     # testa piu' larga
cyl((0, 0.1205, 0.022), 0.025, 0.004, ml, R, 24)                            # lente
cyl((0, 0.0, 0.022 + 0.0185), 0.006, 0.02, mg, (0, math.pi / 2, 0))         # pulsante
cyl((0, -0.077, 0.022), 0.0178, 0.012, mb, R)
cube((0, -0.06, 0.003), (0.04, 0.012, 0.006), mb)                           # appoggio
tube([(0, -0.083, 0.022), (0.02, -0.095, 0.02), (0.03, -0.085, 0.006)], 0.0015, mg)   # cinghia
export("torcia")

# ------------------------------------------------------------------ radio portatile moderna (plastica nera con fascia arancio)
reset()
mp = M("RadioPlastica", tex=tex_wear(SZ, (0.03, 0.032, 0.036), 311, 0.5, 0.9, 0, 0.5), metal=0.1)
mo = M("RadioArancio", tex=tex_wear(SZ, (0.75, 0.3, 0.05), 312, 0.5, 0.6, 0, 0.5))
mscr = M("RadioSchermo", (0.02, 0.05, 0.04), 0.2)
mled = M("RadioLED", emit=(0.2, 0.9, 0.2))
mgr = M("RadioGriglia", (0.01, 0.01, 0.012), 0.6)
# la radio e' appoggiata sulla schiena: asse lungo = Y, schermo e tasti verso l'alto (+Z)
def P(x, y, z):
    return (x, z - 0.0195, 0.017 + y)
cube(P(0, 0, 0.0195), (0.062, 0.13, 0.034), mp, bev=0.006)
cube(P(0, 0, 0.0195), (0.063, 0.012, 0.0355), mo, bev=0.002)               # fascia arancio
for k in range(5):
    cube(P(0, -0.0172, 0.0035 + k * 0.0065), (0.04, 0.003, 0.002), mgr, bev=0.0)        # griglia altoparlante (sul fianco)
cube(P(0, 0.0175, 0.045), (0.038, 0.026, 0.002), mscr, bev=0.001)         # schermo
cube(P(0.02, 0.0175, 0.028), (0.008, 0.008, 0.003), mled, bev=0.001)
for i in range(6):
    cube(P(-0.018 + (i % 3) * 0.018, 0.0178, 0.012 + (i // 3) * 0.012), (0.012, 0.008, 0.003), mgr, bev=0.001)
cyl(P(0.018, 0.0, 0.088), 0.009, 0.014, mgr, (math.pi / 2, 0, 0))          # manopola
cube(P(-0.034, 0.0, 0.055), (0.006, 0.04, 0.014), mo, bev=0.002)          # tasto PTT
cyl(P(-0.02, 0.0, 0.125), 0.004, 0.09, mp, (math.pi / 2, 0, 0))           # antenna
export("radio")

# ------------------------------------------------------------------ tessera personale: LENIN BASE / shift supervisor, con cordino
reset()
mc = M("TesseraCarta", tex=tex_wear(SZ, (0.78, 0.74, 0.62), 321, 0.45, 0.4, 0, 0.7))
mr = M("TesseraBanda", (0.45, 0.07, 0.05), 0.6)
mi = M("TesseraInchiostro", (0.03, 0.03, 0.03), 0.5)
mf = M("TesseraFoto", (0.28, 0.24, 0.2), 0.6)
mcd = M("Cordino", (0.12, 0.12, 0.1), 0.9)
cube((0, 0, 0.0012), (0.086, 0.054, 0.0024), mc, bev=0.0008)
cube((0, 0.0205, 0.0026), (0.086, 0.013, 0.0006), mr, bev=0.0)
text("LENIN BASE", (0.0, 0.0205, 0.0030), 0.0072, M("TesseraTestoChiaro", (0.9, 0.88, 0.8), 0.6))
cube((-0.027, -0.002, 0.0026), (0.026, 0.03, 0.0006), mf, bev=0.0)
text("shift supervisor", (0.017, 0.006, 0.0030), 0.0046, mi)
text("ID 0417", (0.017, -0.004, 0.0030), 0.0042, mi)
text("CCCP 1991", (0.017, -0.0125, 0.0030), 0.0036, mi)
cube((0, 0.031, 0.0014), (0.012, 0.005, 0.002), M("Clip", (0.5, 0.5, 0.5), 0.3, 0.9), bev=0.0005)
tube([(0.0, 0.034, 0.002), (0.03, 0.06, 0.004), (0.06, 0.09, 0.002), (0.02, 0.12, 0.002)], 0.0016, mcd)
export("tessera")

# ------------------------------------------------------------------ zaino della spedizione (olive con pannello arancio), appoggiato a terra
reset()
mt = M("ZainoTessuto", tex=tex_wear(SZ, (0.20, 0.23, 0.12), 331, 0.6, 0.3, 56.0, 0.8))
mt2 = M("ZainoArancio", tex=tex_wear(SZ, (0.78, 0.30, 0.04), 332, 0.5, 0.2, 48.0, 0.75))
mk = M("ZainoNero", (0.025, 0.025, 0.03), 0.55, 0.1)
cube((0, 0.0, 0.085), (0.30, 0.46, 0.17), mt, bev=0.03)                      # corpo del zaino, a terra sulla schiena
cube((0, 0.12, 0.178), (0.29, 0.24, 0.03), mt, rot=(0.05, 0, 0), bev=0.012)  # patta
cube((0, 0.12, 0.198), (0.26, 0.2, 0.008), mt2, rot=(0.05, 0, 0), bev=0.003) # pannello arancio sulla patta
cube((0, -0.18, 0.18), (0.22, 0.08, 0.05), mt, bev=0.015)                    # tasca bassa
for sx in (1, -1):
    cube((sx * 0.17, -0.02, 0.07), (0.05, 0.2, 0.12), mt, bev=0.015)         # tasche laterali
    tube([(sx * 0.1, 0.20, 0.17), (sx * 0.14, 0.3, 0.12), (sx * 0.15, 0.34, 0.03)], 0.014, mk)    # spallacci in tessuto nero
    cube((sx * 0.075, 0.12, 0.21), (0.022, 0.03, 0.01), mk, bev=0.002)      # fibbie
cube((0, 0.0, 0.0), (0.0, 0.0, 0.0), mk, bev=0.0) if False else None
tube([(-0.12, -0.2, 0.17), (0.0, -0.24, 0.17), (0.12, -0.2, 0.17)], 0.004, mk)  # cordino
export("zaino")

# ------------------------------------------------------------------ maschera antigas GP-5 (gomma grigio-verde, filtro cilindrico)
reset()
mgm = M("GommaMaschera", tex=tex_wear(SZ, (0.16, 0.18, 0.14), 341, 0.55, 0.2, 0, 0.85))
mgl = M("LentiMaschera", (0.05, 0.06, 0.06), 0.1, 0.3)
mfi = M("Filtro", tex=tex_wear(SZ, (0.28, 0.3, 0.2), 342, 0.55, 0.7, 0, 0.5), metal=0.4)
mst = M("CinghiaMaschera", (0.1, 0.1, 0.09), 0.9)
ball((0, 0.0, 0.07), 0.095, mgm, (1.0, 0.8, 0.62), 20)                       # facciale a terra
cyl((-0.04, 0.045, 0.1), 0.027, 0.02, mgl, (math.pi / 2 - 0.35, 0, 0), 16)   # lenti
cyl((0.04, 0.045, 0.1), 0.027, 0.02, mgl, (math.pi / 2 - 0.35, 0, 0), 16)
cyl((-0.04, 0.052, 0.103), 0.032, 0.008, mfi, (math.pi / 2 - 0.35, 0, 0), 16)  # ghiere
cyl((0.04, 0.052, 0.103), 0.032, 0.008, mfi, (math.pi / 2 - 0.35, 0, 0), 16)
cyl((0, -0.07, 0.075), 0.03, 0.04, mgm, (math.pi / 2, 0, 0), 14)             # attacco
tube([(0, -0.09, 0.07), (0.05, -0.14, 0.04), (0.12, -0.12, 0.02), (0.16, -0.08, 0.02)], 0.012, mgm)   # tubo corrugato
cyl((0.2, -0.05, 0.05), 0.045, 0.16, mfi, (math.pi / 2, 0, 0.5), 20)         # filtro
tube([(-0.09, 0.0, 0.07), (-0.2, 0.05, 0.03), (-0.26, 0.12, 0.012)], 0.007, mst)   # cinghie
tube([(0.09, 0.0, 0.07), (0.18, 0.11, 0.03), (0.2, 0.2, 0.012)], 0.007, mst)
export("maschera")
print("FINE PROPS")
