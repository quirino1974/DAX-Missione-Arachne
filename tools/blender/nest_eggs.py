"""Uova e bozzoli del nido (voce 179, dev AN, 27/12). Modelli e texture NOSTRI, nessun asset di terzi.
Crea in assets/models/props: nest_egg_a (uovo verde), nest_egg_b (uovo rosso), nest_cocoon (bozzolo con resti umani),
nest_egg_shell (guscio rotto), nest_cocoon_shell (bozzolo squarciato), nest_egg_burnt, nest_cocoon_burnt (carbonizzati).
Ogni file ha tre oggetti: Membrane (traslucida, texture PBR cotta con vene), Embryo (forma interna + tuorlo emissivo: il gioco la fa pulsare),
Body (vene, muco, ragnatele, ossa, stracci). La luce e' tutta emissiva cotta nei materiali (nessuna luce dinamica).
Texture: generate qui con numpy (rete di vene alla Voronoi + macchie + normale), 256x256, incorporate nel GLB.
z=0 e' il pavimento (diventa Y in Godot).
blender --background --python tools/blender/nest_eggs.py"""
import bpy, bmesh, math, os, random, tempfile
import numpy as np
from mathutils import Vector, noise

BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
TMP = tempfile.mkdtemp(prefix="nest_tex_")


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ------------------------------------------------------------------ texture
def _blur(a, k):
    f = np.fft.fft2(a)
    fy = np.fft.fftfreq(a.shape[0])[:, None]
    fx = np.fft.fftfreq(a.shape[1])[None, :]
    g = np.exp(-(fx * fx + fy * fy) * (k * k) * 20.0)
    return np.real(np.fft.ifft2(f * g))


def make_membrane_tex(seed=5, n=256):
    """albedo (giallo-verde pallido con macchie, rete di vene rosso scuro) e normale; ritorna i due file png"""
    rng = np.random.default_rng(seed)
    ys, xs = np.mgrid[0:n, 0:n] / float(n)
    pts = rng.random((46, 2))
    d1 = np.full((n, n), 9.0)
    d2 = np.full((n, n), 9.0)
    for px, py in pts:
        dx = np.abs(xs - px)
        dy = np.abs(ys - py)
        dx = np.minimum(dx, 1 - dx)
        dy = np.minimum(dy, 1 - dy)
        d = np.sqrt(dx * dx + dy * dy)
        m = d < d1
        d2 = np.where(m, d1, np.minimum(d2, d))
        d1 = np.where(m, d, d1)
    edge = d2 - d1
    warp = _blur(rng.standard_normal((n, n)), 2.0)
    warp /= np.abs(warp).max() + 1e-6
    veins = np.clip(1.0 - (edge + warp * 0.010) / 0.013, 0.0, 1.0)      # Vene sottili (prima 0.028)
    veins = veins ** 1.4
    blot = _blur(rng.standard_normal((n, n)), 1.2)
    blot = (blot - blot.min()) / (blot.max() - blot.min() + 1e-6)
    fine = rng.standard_normal((n, n)) * 0.02
    base = np.stack([0.17 + 0.10 * blot, 0.20 + 0.09 * blot, 0.11 + 0.05 * blot], axis=2)
    vein_col = np.array([0.13, 0.014, 0.022])
    alb = base * (1 - veins[..., None] * 0.7) + vein_col * (veins[..., None] * 0.7)
    alb += fine[..., None]
    alb *= (0.85 + 0.15 * blot)[..., None]
    h = 0.5 * blot + 0.9 * veins + 0.05 * rng.standard_normal((n, n))
    h = _blur(h, 0.6)
    gx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    gy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    k = 6.0
    nx, ny, nz = -gx * k, -gy * k, np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm = np.stack([nx / ln, ny / ln, nz / ln], axis=2) * 0.5 + 0.5
    return _save(np.clip(alb, 0, 1) ** 2.2, "alb", n), _save(nrm, "nrm", n)


def _save(a, nm, n):
    a = np.clip(a, 0, 1)
    rgba = np.concatenate([a, np.ones((n, n, 1))], axis=2)
    img = bpy.data.images.new("nest_" + nm, n, n, alpha=False)
    img.pixels = rgba[::-1].reshape(-1).tolist()
    img.filepath_raw = os.path.join(TMP, "nest_%s.png" % nm)
    img.file_format = 'PNG'
    img.save()
    img.pack()
    return img


# ------------------------------------------------------------------ materiali
def mat(name, col, rough=0.7, emit=None, es=1.0, alpha=1.0, img=None, nimg=None, spec=0.4):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = False
    try:
        m.blend_method = 'BLEND' if alpha < 1.0 else 'OPAQUE'
    except Exception:
        pass
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Alpha"].default_value = alpha
    try:
        b.inputs["Specular IOR Level"].default_value = spec
    except Exception:
        pass
    if img is not None:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    if nimg is not None:
        t2 = nt.nodes.new("ShaderNodeTexImage")
        t2.image = nimg
        t2.image.colorspace_settings.name = 'Non-Color'
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(t2.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1.0)
        b.inputs["Emission Strength"].default_value = es
    return m


def box_uv(bm):
    """UV per proiezione a scatola (la texture e' organica: le cuciture non si vedono)"""
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for l in f.loops:
            c = l.vert.co
            if ax == 0:
                l[uv].uv = (c.y * 1.6 + 0.5, c.z * 1.6)
            elif ax == 1:
                l[uv].uv = (c.x * 1.6 + 0.5, c.z * 1.6)
            else:
                l[uv].uv = (c.x * 1.6 + 0.5, c.y * 1.6 + 0.5)


def to_obj(bm, name, mats, uv=False):
    bm.normal_update()
    if uv:
        box_uv(bm)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def export(fn):
    for o in bpy.data.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, fn), export_format='GLB', export_apply=True)
    tris = sum(len(o.data.polygons) for o in bpy.data.objects)
    print("FN", fn, os.path.getsize(os.path.join(BASE, fn)), "poligoni", tris)


class B:
    def __init__(self):
        self.bm = bmesh.new()

    def blob(self, c, r, mi, sc=(1, 1, 1), amp=0.15, f=2.0, sub=2, seed=0.0, rot=None):
        res = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=1.0)
        for v in res["verts"]:
            n = noise.noise(v.co * f + Vector((seed, seed * 0.7, seed * 1.3)))
            p = v.co * (1.0 + amp * n)
            p = Vector((p.x * sc[0], p.y * sc[1], p.z * sc[2])) * r
            if rot is not None:
                p = rot @ p
            v.co = p + Vector(c)
        for fc in set(fc for v in res["verts"] for fc in v.link_faces):
            fc.material_index = mi
        return res["verts"]

    def tube(self, pts, radii, mi, sides=4, cap=True):
        rings = []
        n = len(pts)
        for i, p in enumerate(pts):
            p = Vector(p)
            d = (Vector(pts[i + 1]) - p).normalized() if i < n - 1 else (p - Vector(pts[i - 1])).normalized()
            ref = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
            u = d.cross(ref).normalized()
            w = d.cross(u).normalized()
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            rings.append([self.bm.verts.new(p + (u * math.cos(2 * math.pi * k / sides) + w * math.sin(2 * math.pi * k / sides)) * r) for k in range(sides)])
        for i in range(n - 1):
            for k in range(sides):
                f = self.bm.faces.new((rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]))
                f.material_index = mi
        if cap:
            for ring in (rings[0], rings[-1]):
                try:
                    self.bm.faces.new(ring).material_index = mi
                except Exception:
                    pass

    def shell_cap(self, c, r, mi, cut, sc=(1, 1, 1), sub=3, seed=0.0, jag=0.3):
        """guscio aperto: icosfera tenuta sotto la quota cut, bordo a lembi irregolari"""
        res = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=1.0)
        for v in res["verts"]:
            n = noise.noise(v.co * 2.2 + Vector((seed, 0, 0)))
            v.co = Vector((v.co.x * sc[0], v.co.y * sc[1], v.co.z * sc[2])) * r * (1.0 + 0.08 * n)
        drop = []
        for f in set(f for v in res["verts"] for f in v.link_faces):
            cm = f.calc_center_median()
            ang = math.atan2(cm.y, cm.x)
            lim = cut + jag * r * math.sin(ang * 3 + seed) + 0.1 * r * noise.noise(Vector((ang * 2, seed, 0)))
            if cm.z > lim:
                drop.append(f)
            else:
                f.material_index = mi
        bmesh.ops.delete(self.bm, geom=drop, context='FACES')
        for v in res["verts"]:
            if v.is_valid:
                v.co += Vector(c)


def surf(r, hh, c, phi, th, k=1.03):
    """punto sulla superficie dell'ellissoide (raggio r, semialtezza hh, centro a quota c)"""
    return (r * k * math.sin(phi) * math.cos(th), r * k * math.sin(phi) * math.sin(th), c + hh * k * math.cos(phi))


def vein(b, r, hh, c, th0, mi, burnt=False):
    pts = []
    th = th0
    n = 7
    for i in range(n):
        t = i / (n - 1)
        phi = math.pi * (0.92 - 0.8 * t)
        th += random.uniform(-0.35, 0.35)
        pts.append(surf(r, hh, c, phi, th))
    rad = [0.0055 - 0.003 * i / (n - 1) for i in range(n)]
    b.tube(pts, rad, mi, 4)


def web_strands(b, r, mi, count, spread=0.9, top=0.5, ground=True):
    for _ in range(count):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0.5, spread)
        z0 = random.uniform(0.1, top)
        p0 = (r * 0.9 * math.cos(a), r * 0.9 * math.sin(a), z0)
        p1 = (d * math.cos(a + 0.2), d * math.sin(a + 0.2), 0.01 if ground else z0 + 0.3)
        mid = ((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, (p0[2] + p1[2]) / 2 - 0.03)
        b.tube([p0, mid, p1], 0.0035, mi, 3, False)


def bone(b, p0, p1, mi, r=0.016):
    p0, p1 = Vector(p0), Vector(p1)
    b.tube([p0, (p0 + p1) / 2, p1], [r * 0.8, r * 0.55, r * 0.8], mi, 5)
    b.blob(p0, r * 1.6, mi, (1, 1, 1), 0.1, 3.0, 1)
    b.blob(p1, r * 1.5, mi, (1, 1, 1), 0.1, 3.0, 1)


def skull(b, c, s, mi, dark):
    b.blob(c, 0.075 * s, mi, (1, 0.85, 0.95), 0.06, 3.0, 2)
    b.blob((c[0], c[1] - 0.05 * s, c[2] - 0.045 * s), 0.045 * s, mi, (0.9, 0.8, 0.7), 0.05, 3.0, 1)
    for sx in (-1, 1):
        b.blob((c[0] + sx * 0.03 * s, c[1] - 0.06 * s, c[2] + 0.005 * s), 0.02 * s, dark, (1, 0.6, 1), 0.0, 1.0, 1)


def rib_cage(b, c, s, mi, spine_len=0.4):
    z = c[2]
    b.tube([(c[0], c[1], z), (c[0], c[1], z + spine_len * 0.5), (c[0], c[1], z + spine_len)], 0.014 * s, mi, 5)
    for i in range(5):
        zz = z + spine_len * (0.15 + 0.17 * i)
        L = 0.11 * s * (1.0 - 0.1 * abs(i - 2))
        for sx in (-1, 1):
            b.tube([(c[0], c[1], zz), (c[0] + sx * L * 0.7, c[1] - 0.03 * s, zz - 0.02), (c[0] + sx * L, c[1] - 0.07 * s, zz - 0.06)], [0.008, 0.007, 0.005], mi, 4)


def mucus_pool(b, r, mi, seed, n=5, sz=0.12):
    b.blob((0, 0, 0.004), r, mi, (1, 1, 0.025), 0.2, 2.0, 2, seed)
    for k in range(n):
        a = random.uniform(0, 2 * math.pi)
        d = r * random.uniform(0.7, 1.15)
        b.blob((d * math.cos(a), d * math.sin(a), 0.004), r * random.uniform(0.2, 0.4), mi, (1, 1, 0.03), 0.25, 2.5, 1, k)
    for k in range(4):
        a = random.uniform(0, 2 * math.pi)
        d = r * random.uniform(0.3, 0.9)
        b.blob((d * math.cos(a), d * math.sin(a), 0.01), random.uniform(0.012, 0.03), mi, (1, 1, 0.8), 0.05, 2.0, 1, k)


def embers(b, r, hh, c, mi, count):
    for _ in range(count):
        th = random.uniform(0, 2 * math.pi)
        phi = random.uniform(0.3, 2.4)
        p = surf(r, hh, c, phi, th, 1.0)
        b.blob(p, random.uniform(0.012, 0.025), mi, (1, 1, 0.5), 0.2, 3.0, 1, th)


# ------------------------------------------------------------------ materiali condivisi
def make_mats(yolk=(0.45, 1.0, 0.15), burnt=False):
    alb, nrm = make_membrane_tex()
    M = {}
    if burnt:
        M["mem"] = mat("char_shell", (0.025, 0.022, 0.02), 0.85)
        M["vein"] = mat("char_vein", (0.015, 0.012, 0.012), 0.9)
        M["muc"] = mat("tar", (0.03, 0.025, 0.02), 0.15)
        M["web"] = mat("ash_web", (0.18, 0.17, 0.16), 0.9, alpha=0.5)
        M["bone"] = mat("char_bone", (0.12, 0.1, 0.085), 0.8)
        M["ember"] = mat("ember", (0.2, 0.05, 0.0), 0.6, emit=(1.0, 0.22, 0.02), es=1.5)
        M["dark"] = mat("char_dark", (0.01, 0.01, 0.01), 0.9)
        M["skin"] = M["dark"]
        M["cloth"] = mat("char_cloth", (0.04, 0.04, 0.045), 0.95)
        M["yolk"] = M["dark"]
        M["emb"] = M["dark"]
    else:
        M["mem"] = mat("membrane", (0.8, 0.85, 0.7), 0.1, emit=(0.05, 0.09, 0.03), es=0.3, alpha=0.72, img=alb, nimg=nrm, spec=1.0)
        M["vein"] = mat("vein", (0.10, 0.012, 0.016), 0.4, emit=(0.2, 0.01, 0.015), es=0.08)
        M["muc"] = mat("mucus", (0.055, 0.075, 0.03), 0.18, emit=(0.03, 0.06, 0.012), es=0.10, alpha=0.85, spec=0.4)      # Muco scuro e opaco (prima lucido e luminoso)
        M["web"] = mat("web", (0.3, 0.3, 0.28), 0.5, emit=(0.2, 0.2, 0.2), es=0.15, alpha=0.8)
        M["bone"] = mat("bone", (0.42, 0.38, 0.3), 0.55)
        M["ember"] = M["bone"]
        M["dark"] = mat("embryo", (0.04, 0.045, 0.025), 0.35)
        M["skin"] = mat("skin", (0.27, 0.23, 0.18), 0.5, spec=0.3)      # Pelle del volto e della mano, chiara per leggerla nel buio
        M["cloth"] = mat("cloth", (0.05, 0.07, 0.1), 0.9)
        M["yolk"] = mat("yolk", (yolk[0] * 0.12, yolk[1] * 0.12, yolk[2] * 0.12), 0.25, emit=yolk, es=0.2)
        M["emb"] = M["dark"]
    return M


# ------------------------------------------------------------------ uovo intatto / bruciato
def build_egg(fn, seed, yolk, h=0.72, r=0.30, burnt=False, skullb=False):
    clear()
    random.seed(seed)
    M = make_mats(yolk, burnt)
    hh = h / 2
    c = hh * 0.93
    mem, emb, body = B(), B(), B()
    mem.blob((0, 0, c), r, 0, (1.0, 1.0, hh / r), 0.05, 1.7, 3, seed)
    to_obj(mem.bm, "Membrane", [M["mem"]], uv=True)
    # embrione: tuorlo emissivo + corpo scuro raggomitolato con zampette
    if not burnt:
        emb.blob((0.01, 0, c + 0.02), r * 0.62, 1, (1, 1, 1.35), 0.12, 2.0, 2, seed + 1)
        emb.blob((0.03, -0.02, c - 0.03), r * 0.34, 0, (1.0, 0.9, 1.2), 0.12, 2.5, 2, seed + 2)
        emb.blob((0.0, 0.06, c + 0.16), r * 0.2, 0, (1, 1, 0.9), 0.1, 2.5, 1, seed + 3)
        for k in range(7):
            a = k * 0.9 + seed
            p0 = (0.03 * math.cos(a), 0.03 * math.sin(a), c)
            p1 = (r * 0.5 * math.cos(a), r * 0.5 * math.sin(a), c + 0.1 * math.sin(a * 2))
            p2 = (r * 0.42 * math.cos(a + 0.5), r * 0.42 * math.sin(a + 0.5), c - 0.1 + 0.05 * math.cos(a))
            emb.tube([p0, p1, p2], [0.012, 0.009, 0.004], 0, 4)
        to_obj(emb.bm, "Embryo", [M["dark"], M["yolk"]])
    else:
        emb.bm.free()
    # corpo: vene, muco, ragnatele, ossa
    for k in range(11):
        vein(body, r, hh, c, k * 0.58 + random.uniform(0, 0.3), 0)
    mucus_pool(body, r * 1.45, 1, seed)
    for k in range(5):
        a = random.uniform(0, 2 * math.pi)
        x, y = r * 0.95 * math.cos(a), r * 0.95 * math.sin(a)
        z0 = c + random.uniform(-0.1, 0.1)
        pts = [(x * (1.0 - 0.1 * i / 4), y * (1.0 - 0.1 * i / 4), z0 * (1 - i / 4) + 0.01) for i in range(5)]
        body.tube(pts, [0.014, 0.01, 0.009, 0.008, 0.01], 1, 4)
        body.blob((pts[-1][0], pts[-1][1], 0.02), 0.022, 1, (1, 1, 1.5), 0.05, 2.0, 1, k)
    web_strands(body, r, 2, 9, 1.0, h * 0.85)
    # ragnatela fitta a ventaglio sul lato
    for k in range(3):
        a = random.uniform(0, 2 * math.pi)
        fan = [(r * 0.9 * math.cos(a + d), r * 0.9 * math.sin(a + d), random.uniform(0.2, 0.6)) for d in (-0.3, 0.0, 0.3)]
        out = [(0.95 * math.cos(a + d * 1.8), 0.95 * math.sin(a + d * 1.8), 0.02) for d in (-0.3, 0.0, 0.3)]
        for p, q in zip(fan, out):
            body.tube([p, q], 0.003, 2, 3, False)
    rr = random.Random(seed)
    bone(body, (0.4, 0.3, 0.02), (0.62, 0.05, 0.03), 3)
    bone(body, (0.46, 0.26, 0.02), (0.55, 0.5, 0.025), 3)
    bone(body, (-0.5, -0.2, 0.02), (-0.7, -0.4, 0.02), 3, 0.02)
    if skullb:
        skull(body, (-0.55, 0.4, 0.07), 1.2, 3, 5)
    if burnt:
        embers(body, r, hh, c, 4, 14)
    mats = [M["vein"], M["muc"], M["web"], M["bone"], M["ember"], M["dark"]]
    to_obj(body.bm, "Body", mats)
    export(fn)


# ------------------------------------------------------------------ bozzolo (intero / squarciato / bruciato)
def cocoon_parts(M, seed, burnt, torn):
    random.seed(seed)
    L = 0.34
    hh = 0.8
    c = hh * 0.98
    mem, emb, body = B(), B(), B()
    if torn:
        mem.shell_cap((0, 0, c), L, 0, 0.35, (1.0, 0.9, hh / L), 3, seed, 0.28)
    else:
        mem.blob((0, 0, c), L, 0, (1.0, 0.9, hh / L), 0.05, 1.5, 3, seed)
    if not burnt and not torn:
        # sagoma umana avvolta: testa, spalle, bacino (si intravede dietro la membrana)
        emb.blob((0, 0, c + 0.5), 0.1, 0, (1, 1, 1.1), 0.1, 2.0, 2, seed)
        emb.blob((0, 0, c + 0.25), 0.18, 0, (1.2, 0.8, 0.6), 0.1, 2.0, 2, seed + 1)
        emb.blob((0, 0, c - 0.1), 0.14, 0, (1.0, 0.7, 1.4), 0.1, 2.0, 2, seed + 2)
        emb.blob((0, 0, c - 0.1), 0.22, 1, (1, 0.9, 2.2), 0.08, 1.6, 2, seed + 3)
    if not burnt and not torn:
        # volto e mano spinti da dentro contro la membrana (piu' grandi, in materiale pelle chiara, con occhiaie, naso, bocca aperta; guardano verso -Y = +Z in Godot)
        hz = c + 0.5
        mem.blob((0, -0.2, hz), 0.1, 0, (0.9, 0.55, 1.2), 0.04, 2.0, 2, seed)
        body.blob((0, -0.228, hz), 0.115, 7, (0.85, 0.55, 1.15), 0.025, 2.0, 2, seed)         # testa
        body.blob((0, -0.282, hz + 0.056), 0.032, 7, (2.4, 0.6, 0.5), 0.0, 1.0, 1)             # arcata
        for sx in (-1, 1):
            body.blob((sx * 0.04, -0.283, hz + 0.028), 0.024, 6, (1.0, 0.45, 0.75), 0.0, 1.0, 1)   # occhiaie scure
        body.blob((0, -0.296, hz - 0.012), 0.022, 7, (0.6, 0.9, 1.6), 0.0, 1.0, 1)             # naso
        body.blob((0, -0.288, hz - 0.07), 0.03, 6, (1.3, 0.5, 0.85), 0.0, 1.0, 1)              # bocca aperta
        mem.blob((0.14, -0.255, c + 0.2), 0.08, 0, (1.0, 0.5, 1.1), 0.05, 2.0, 1, seed)
        body.blob((0.14, -0.272, c + 0.2), 0.072, 7, (1.0, 0.4, 1.0), 0.03, 2.0, 1, seed)      # palmo
        for f, ang in enumerate((-0.75, -0.38, 0.0, 0.38, 0.72)):
            ln = 0.15 if f != 0 else 0.1
            dx, dz = math.sin(ang), math.cos(ang)
            b0 = (0.14 + dx * 0.05, -0.292, c + 0.23 + dz * 0.04)
            body.tube([b0, (b0[0] + dx * ln * 0.5, -0.298, b0[2] + dz * ln * 0.5), (b0[0] + dx * ln, -0.294, b0[2] + dz * ln)], [0.016, 0.013, 0.009], 7, 5)
    # vene
    for k in range(8):
        pts = []
        th = k * 0.79
        for i in range(8):
            t = i / 7.0
            th += random.uniform(-0.3, 0.3)
            phi = math.pi * (0.9 - 0.82 * t)
            pts.append(surf(L, hh, c, phi, th, 1.02))
        body.tube(pts, [0.0065 - 0.0035 * i / 7 for i in range(8)], 0, 4)
    # fasce di seta che avvolgono (anelli) e spirali
    for zz in [0.18, 0.4, 0.62, 0.86, 1.1, 1.32, 1.5]:
        if torn and zz > 0.75 + 0.1 * math.sin(zz * 9):
            continue
        rad = L * math.sqrt(max(0.05, 1 - ((zz - c) / hh) ** 2)) * 1.02
        ring = [(rad * math.cos(a / 10.0 * 2 * math.pi), rad * 0.9 * math.sin(a / 10.0 * 2 * math.pi), zz + 0.03 * math.sin(a * 1.3)) for a in range(11)]
        body.tube(ring, 0.009, 2, 3, False)
    mucus_pool(body, 0.7, 1, seed, 6)
    web_strands(body, L, 2, 12, 1.1, 1.4)
    # cima: pochi fili spessi che si aprono a ventaglio verso la parete (non antenne)
    for k in range(4):
        a = random.uniform(0, 2 * math.pi)
        body.tube([(0.05 * math.cos(a), 0.05 * math.sin(a), c + hh * 0.93), (0.2 * math.cos(a), 0.2 * math.sin(a), c + hh * 0.93 + 0.14), (0.42 * math.cos(a), 0.42 * math.sin(a), c + hh * 0.93 + 0.1)], [0.016, 0.011, 0.007], 2, 4, False)
    # resti: scheletro (torn / burnt) o mano e stracci che spuntano (intero)
    if torn or burnt:
        skull(body, (0.02, -0.04, 0.2), 1.5, 3, 6)
        rib_cage(body, (0.0, 0.0, 0.3), 1.4, 3, 0.45)
        bone(body, (0.15, -0.1, 0.03), (0.5, -0.2, 0.03), 3, 0.02)
        bone(body, (-0.2, 0.0, 0.03), (-0.45, 0.25, 0.03), 3, 0.02)
        body.blob((0.0, 0.05, 0.08), 0.12, 4, (1.3, 0.9, 0.25), 0.2, 2.0, 1, seed)
    else:
        # mano scheletrica che esce da uno strappo sul fianco: pende inerte lungo il bozzolo, legata da due fili
        p0 = (0.3, 0.0, 0.9)
        body.tube([p0, (0.385, 0.035, 0.76), (0.40, 0.05, 0.57)], [0.02, 0.018, 0.015], 3, 5)
        for f in range(4):
            a = -0.035 + f * 0.023
            body.tube([(0.40, 0.05, 0.57), (0.405, 0.05 + a, 0.50 - 0.008 * f), (0.385, 0.05 + a * 1.3, 0.43 - 0.012 * f)], [0.007, 0.006, 0.004], 3, 4)
        for zz in (0.72, 0.62):
            body.tube([(0.3, -0.11, zz + 0.05), (0.43, 0.04, zz), (0.3, 0.17, zz - 0.04)], 0.004, 2, 3, False)
        body.blob((0.31, 0.0, 0.9), 0.09, 4, (0.6, 1.0, 1.4), 0.3, 3.0, 1, seed)
        body.blob((0.26, -0.1, 0.72), 0.06, 4, (0.5, 1.0, 1.2), 0.3, 3.0, 1, seed + 2)
        bone(body, (0.4, 0.3, 0.02), (0.6, 0.5, 0.03), 3, 0.02)
    # stracci della tuta
    for k in range(3):
        a = random.uniform(0, 2 * math.pi)
        body.blob((0.5 * math.cos(a), 0.5 * math.sin(a), 0.015), 0.09, 4, (1.3, 0.8, 0.05), 0.4, 3.0, 1, k)
    if burnt:
        embers(body, L, hh, c, 5, 18)
    return mem, emb, body


def build_cocoon(fn, seed, burnt=False, torn=False):
    clear()
    M = make_mats((0.8, 0.14, 0.05), burnt)
    mem, emb, body = cocoon_parts(M, seed, burnt, torn)
    to_obj(mem.bm, "Membrane", [M["mem"]], uv=True)
    if len(emb.bm.verts):
        to_obj(emb.bm, "Embryo", [M["dark"], M["yolk"]])
    else:
        emb.bm.free()
    to_obj(body.bm, "Body", [M["vein"], M["muc"], M["web"], M["bone"], M["cloth"], M["ember"], M["dark"], M["skin"]])
    export(fn)


# ------------------------------------------------------------------ guscio rotto (uovo)
def build_egg_shell(fn, seed=31):
    clear()
    random.seed(seed)
    M = make_mats((0.35, 0.8, 0.1), False)
    r, hh = 0.30, 0.36
    c = hh * 0.93
    mem, body, emb = B(), B(), B()
    mem.shell_cap((0, 0, c), r, 0, -0.07, (1, 1, hh / r), 3, seed, 0.32)
    to_obj(mem.bm, "Membrane", [M["mem"]], uv=True)
    # poltiglia: tuorlo sparso (emissivo debole) con frammenti scuri dell'embrione
    emb.blob((0, 0, 0.03), 0.2, 1, (1, 1, 0.22), 0.25, 2.0, 2, seed)
    for k in range(5):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0.2, 0.55)
        emb.blob((d * math.cos(a), d * math.sin(a), 0.012), random.uniform(0.04, 0.1), random.choice([0, 1]), (1, 1, 0.12), 0.3, 2.5, 1, k)
    for k in range(5):
        a = k * 1.3
        emb.tube([(0.05 * math.cos(a), 0.05 * math.sin(a), 0.05), (0.18 * math.cos(a), 0.18 * math.sin(a), 0.12), (0.3 * math.cos(a + 0.3), 0.3 * math.sin(a + 0.3), 0.03)], [0.012, 0.008, 0.004], 0, 4)
    to_obj(emb.bm, "Goo", [M["dark"], M["yolk"]])
    for k in range(7):
        a = random.uniform(0, 2 * math.pi)
        vein_pts = [surf(r, hh, c, 0.6 + 0.12 * i + 1.0, a + 0.1 * i, 1.0) for i in range(5)]
        vein_pts = [p for p in vein_pts if p[2] < 0.3]
        if len(vein_pts) >= 2:
            body.tube(vein_pts, 0.0055, 0, 4)
    mucus_pool(body, 0.85, 1, seed, 7)
    for k in range(6):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0.35, 0.8)
        body.blob((d * math.cos(a), d * math.sin(a), 0.02), random.uniform(0.04, 0.09), 2, (1.4, 1, 0.12), 0.35, 3.0, 1, k)
    web_strands(body, r, 2, 6, 0.9, 0.3)
    bone(body, (-0.5, 0.2, 0.02), (-0.7, 0.45, 0.02), 3, 0.018)
    to_obj(body.bm, "Body", [M["vein"], M["muc"], M["web"], M["bone"]])
    export(fn)


clear()
build_egg("nest_egg_a.glb", 11, (0.35, 0.8, 0.1), 0.95, 0.38)
build_egg("nest_egg_b.glb", 23, (0.8, 0.14, 0.05), 1.1, 0.34, skullb=True)
build_egg_shell("nest_egg_shell.glb")
build_egg("nest_egg_burnt.glb", 11, (0, 0, 0), 0.72, 0.30, burnt=True)
build_cocoon("nest_cocoon.glb", 41)
build_cocoon("nest_cocoon_shell.glb", 43, torn=True)
build_cocoon("nest_cocoon_burnt.glb", 43, burnt=True, torn=True)
