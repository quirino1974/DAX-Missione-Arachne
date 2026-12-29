"""Nido di uova di ragno V2 (voce 145, 27/12) e pozza di liquido tossico.
Crea egg_nest_v2_0..3.glb (sostituiscono egg_nest_0..3.glb) (stadi 0 integro, 1 incrinato, 2 rotto, 3 vuoto) e crea toxic_pool.glb.
Uova organiche (guscio-membrana traslucido deformato, vene rosso scuro, embrione scuro in un tuorlo che brilla), sacche scure,
muco che cola con gocce, fili di seta, uova aperte con lembi e muco. z=0 e' il soffitto, il nido pende verso -Z (diventa -Y in Godot).
blender --background --python tools/blender/egg_nest_v2.py"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix, noise

BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, col, rough=0.7, metal=0.0, emit=None, es=1.0, alpha=1.0, spec=0.5):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = False
    if alpha < 1.0:
        m.blend_method = 'BLEND' if hasattr(m, "blend_method") else None
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Alpha"].default_value = alpha
    try:
        b.inputs["Specular IOR Level"].default_value = spec
    except Exception:
        pass
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1.0)
        b.inputs["Emission Strength"].default_value = es
    return m

def to_obj(bm, name, mats):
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
    print("FN", fn, os.path.getsize(os.path.join(BASE, fn)))

class B:
    """bmesh con funzioni di forma organiche"""
    def __init__(self):
        self.bm = bmesh.new()

    def blob(self, c, r, mi, sc=(1, 1, 1), noise_amp=0.15, noise_f=2.0, sub=2, seed=0.0, rot=None):
        res = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=1.0)
        for v in res["verts"]:
            n = noise.noise(v.co * noise_f + Vector((seed, seed * 0.7, seed * 1.3)))
            p = v.co * (1.0 + noise_amp * n)
            p = Vector((p.x * sc[0], p.y * sc[1], p.z * sc[2])) * r
            if rot is not None:
                p = rot @ p
            v.co = p + Vector(c)
        for f in set(f for v in res["verts"] for f in v.link_faces):
            f.material_index = mi
        return res["verts"]

    def tube(self, pts, radii, mi, sides=5, cap=True):
        """tubo lungo una polilinea con raggio variabile"""
        rings = []
        n = len(pts)
        for i, p in enumerate(pts):
            p = Vector(p)
            if i < n - 1:
                d = (Vector(pts[i + 1]) - p).normalized()
            else:
                d = (p - Vector(pts[i - 1])).normalized()
            ref = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
            u = d.cross(ref).normalized()
            w = d.cross(u).normalized()
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            ring = []
            for k in range(sides):
                a = 2 * math.pi * k / sides
                ring.append(self.bm.verts.new(p + (u * math.cos(a) + w * math.sin(a)) * r))
            rings.append(ring)
        for i in range(n - 1):
            for k in range(sides):
                f = self.bm.faces.new((rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]))
                f.material_index = mi
        if cap:
            for ring in (rings[0], rings[-1]):
                try:
                    f = self.bm.faces.new(ring)
                    f.material_index = mi
                except Exception:
                    pass

    def shell_cap(self, c, r, mi, up_cut, sc=(1, 1, 1), sub=2, seed=0.0, petals=0):
        """guscio aperto: icosfera tagliata sotto la quota up_cut (lembi irregolari)"""
        res = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=1.0)
        keep = []
        for v in res["verts"]:
            n = noise.noise(v.co * 2.2 + Vector((seed, 0, 0)))
            v.co = Vector((v.co.x * sc[0], v.co.y * sc[1], v.co.z * sc[2])) * r * (1.0 + 0.12 * n)
        cut = []
        for f in set(f for v in res["verts"] for f in v.link_faces):
            cz = f.calc_center_median().z
            ang = math.atan2(f.calc_center_median().y, f.calc_center_median().x)
            lim = up_cut + 0.25 * r * math.sin(ang * 3 + seed) * (1 if petals else 0) + 0.12 * r * noise.noise(Vector((ang * 2, seed, 0)))
            if cz < lim:
                cut.append(f)
            else:
                f.material_index = mi
        bmesh.ops.delete(self.bm, geom=cut, context='FACES')
        for v in res["verts"]:
            if v.is_valid:
                v.co += Vector(c)

def drip_strand(b, x, y, z0, ln, mi_s, mi_bulb, r=0.012):
    """filo di muco che cola da z0 verso il basso, con goccia a fine corsa"""
    pts = []
    n = 5
    for i in range(n):
        t = i / (n - 1)
        pts.append((x + 0.02 * math.sin(t * 3 + x * 5), y + 0.02 * math.cos(t * 2 + y * 4), z0 - ln * t))
    rad = [r * (1.5 - 0.7 * i / (n - 1)) for i in range(n)]
    b.tube(pts, rad, mi_s, 5)
    b.blob((pts[-1][0], pts[-1][1], pts[-1][2] - r * 1.6), r * 2.2, mi_bulb, (1, 1, 1.7), 0.05, 2.0, 1)

def build_stage(stage):
    clear()
    random.seed(77 + stage)
    M_web = mat("nest_web", (0.36, 0.36, 0.34), 0.9, 0.0, None, 1.0, 1.0)
    M_resin = mat("nest_resin", (0.07, 0.085, 0.045), 0.35, 0.0)                    # massa scura bagnata
    M_sac = mat("nest_sac", (0.05, 0.02, 0.035), 0.12, 0.0, (0.1, 0.01, 0.06), 0.25)      # sacche scure viola-nere
    M_egg = mat("egg_shell", (0.2, 0.26, 0.15), 0.1, 0.0, (0.03, 0.07, 0.02), 0.15, 0.75)    # membrana traslucida
    M_yolk = mat("egg_yolk", (0.15, 0.3, 0.06), 0.3, 0.0, (0.1, 0.25, 0.03), 0.35, 1.0)      # nucleo che brilla
    M_emb = mat("egg_embryo", (0.03, 0.04, 0.02), 0.4, 0.0)                              # embrione scuro dentro
    M_vein = mat("egg_vein", (0.16, 0.02, 0.035), 0.3, 0.0, (0.3, 0.01, 0.03), 0.25)       # vene rosso scuro
    M_muc = mat("nest_mucus", (0.14, 0.2, 0.07), 0.03, 0.0, (0.05, 0.12, 0.02), 0.15, 0.85)   # muco lucido
    M_crack = mat("egg_crack", (0.04, 0.05, 0.02), 0.6)
    mats = [M_web, M_resin, M_sac, M_egg, M_yolk, M_emb, M_vein, M_muc, M_crack]
    I = {n: i for i, n in enumerate(["web", "resin", "sac", "egg", "yolk", "emb", "vein", "muc", "crack"])}
    b = B()
    # massa di resina e carne sul soffitto: grumi appiattiti, bagnati, deformati
    for k in range(18):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0, 1.05)
        b.blob((math.cos(a) * d, math.sin(a) * d, -random.uniform(0.02, 0.28)), random.uniform(0.3, 0.55), I["resin"], (1, 1, 0.5), 0.35, 2.2, 2, k * 1.7)
    # sacche scure fra le uova (piccole, grappoli)
    for k in range(10):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0.2, 1.2)
        zc = -0.2 - random.uniform(0.0, 0.7)
        cx, cy = math.cos(a) * d, math.sin(a) * d
        for j in range(random.randint(2, 4)):
            b.blob((cx + random.uniform(-0.1, 0.1), cy + random.uniform(-0.1, 0.1), zc - random.uniform(0, 0.14)), random.uniform(0.07, 0.14), I["sac"], (1, 1, 1.5), 0.22, 2.4, 2, k + j)
    # uova
    nE = 24
    eggs = []
    for k in range(nE):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0.12, 1.15)
        z = -0.28 - random.uniform(0, 0.6) * (1.2 - d * 0.5)
        rad = random.uniform(0.17, 0.27)
        eggs.append((a, d, z, rad))
    for k, (a, d, z, rad) in enumerate(eggs):
        state = 0
        if stage == 0 and k % 8 == 3: state = 2      # qualche uovo gia' aperto anche a nido integro
        if stage == 1 and k % 3 == 0: state = 1
        if stage == 2: state = (2 if k % 3 == 0 else (1 if k % 3 == 1 else 0)) if k % 4 else 2
        if stage == 3: state = 3
        c = (math.cos(a) * d, math.sin(a) * d, z)
        tilt = Matrix.Rotation(random.uniform(-0.25, 0.25), 3, 'X') @ Matrix.Rotation(random.uniform(-0.25, 0.25), 3, 'Y')
        sc = (1.0, 1.0, 1.3)
        if state in (0, 1):
            # membrana: icosfera con deformazione, vene che la avvolgono, nucleo luminoso con embrione
            b.blob(c, rad, I["egg"], sc, 0.16, 2.6, 3, k * 3.1, tilt)
            b.blob(c, rad * 0.62, I["yolk"], sc, 0.12, 2.0, 2, k, tilt)
            ec = Vector(c) + tilt @ Vector((0.0, 0.0, -rad * 0.05))
            b.tube([ec + tilt @ Vector(p) * rad for p in [(0.0, 0.18, -0.35), (0.14, 0.02, -0.15), (0.12, -0.15, 0.1), (-0.05, -0.2, 0.28), (-0.2, -0.05, 0.3)]],
                   [rad * 0.1, rad * 0.14, rad * 0.14, rad * 0.1, rad * 0.05], I["emb"], 5)
            # vene: 4-5 archi sulla superficie, dal polo superiore (attacco) verso il basso
            for vi in range(5):
                ph = random.uniform(0, 2 * math.pi)
                pts = []
                for s in range(6):
                    t = s / 5.0
                    th = 0.35 + t * 2.3
                    wob = 0.18 * math.sin(t * 7 + vi)
                    p = Vector((math.sin(th) * math.cos(ph + wob), math.sin(th) * math.sin(ph + wob), math.cos(th) * -1.0 * -1.0))
                    p = Vector((p.x * sc[0], p.y * sc[1], -p.z * sc[2])) * rad * 1.03
                    pts.append(Vector(c) + tilt @ p)
                b.tube(pts, [rad * 0.028] * 6, I["vein"], 4, False)
            if state == 1:
                # crepa: fessura scura con labbra e filo di muco
                cr = Vector(c) + tilt @ Vector((rad * 0.82, 0.0, -rad * 0.4))
                b.tube([cr + Vector((0.0, -rad * 0.3, rad * 0.5)), cr + Vector((0.01, -rad * 0.1, rad * 0.1)), cr + Vector((-0.01, rad * 0.15, -rad * 0.3)), cr + Vector((0.0, rad * 0.35, -rad * 0.7))],
                       [rad * 0.04, rad * 0.06, rad * 0.05, rad * 0.025], I["crack"], 4)
                drip_strand(b, cr.x, cr.y, cr.z - rad * 0.5, random.uniform(0.25, 0.5), I["muc"], I["muc"])
        elif state == 2:
            # uovo aperto: lembi di guscio verso l'alto, interno lucido vuoto e muco che trabocca
            b.shell_cap(Vector(c) + Vector((0, 0, rad * 0.3)), rad * 1.08, I["egg"], -rad * 0.25, sc, 2, k, petals=1)
            b.blob(Vector(c) + Vector((0, 0, -rad * 0.2)), rad * 0.5, I["muc"], (1, 1, 0.7), 0.25, 3.0, 2, k)
            drip_strand(b, c[0], c[1], c[2] - rad * 0.8, random.uniform(0.35, 0.75), I["muc"], I["muc"], 0.016)
            for pi in range(3):
                pa = random.uniform(0, 2 * math.pi)
                b.tube([Vector(c) + Vector((math.cos(pa) * rad * 0.8, math.sin(pa) * rad * 0.8, rad * 0.2)), Vector(c) + Vector((math.cos(pa) * rad * 1.2, math.sin(pa) * rad * 1.2, -rad * 0.2))],
                       [rad * 0.05, rad * 0.025], I["vein"], 4)
        else:
            # vuoto: calotta secca raggrinzita e resti di muco incrostato
            b.shell_cap(Vector(c) + Vector((0, 0, rad * 0.35)), rad * 0.95, I["resin"], -rad * 0.1, sc, 1, k, petals=1)
            if k % 3 == 0:
                drip_strand(b, c[0], c[1], c[2] - rad * 0.5, random.uniform(0.15, 0.35), I["resin"], I["resin"], 0.01)
    # fili di muco lunghi dalla massa (non per lo stadio vuoto: pochi)
    ndrip = 12 if stage < 3 else 2
    for k in range(ndrip):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0.2, 1.1)
        drip_strand(b, math.cos(a) * d, math.sin(a) * d, -0.6, random.uniform(0.4, 1.2), I["muc"], I["muc"], 0.012)
    # fili di seta che salgono al soffitto e ponti fra uova (tubi sottilissimi)
    for k in range(26):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0.5, 1.5)
        x0, y0 = math.cos(a) * d, math.sin(a) * d
        x1, y1 = x0 * 1.2 + random.uniform(-0.2, 0.2), y0 * 1.2 + random.uniform(-0.2, 0.2)
        b.tube([(x0, y0, -random.uniform(0.3, 0.7)), ((x0 + x1) / 2, (y0 + y1) / 2, -0.18), (x1, y1, 0.02)], [0.008, 0.007, 0.006], I["web"], 3)
    # lamine di tela tese alla base
    for k in range(7):
        a = random.uniform(0, 2 * math.pi)
        p0 = Vector((math.cos(a) * 1.15, math.sin(a) * 1.15, -0.01))
        p1 = Vector((math.cos(a + 0.22) * 1.15, math.sin(a + 0.22) * 1.15, -0.01))
        p2 = Vector((math.cos(a + 0.11) * 0.8, math.sin(a + 0.11) * 0.8, -0.2 - random.uniform(0, 0.1)))
        vs = [b.bm.verts.new(p) for p in (p0, p1, p2)]
        f = b.bm.faces.new(vs)
        f.material_index = I["web"]
    to_obj(b.bm, "Nest", mats)
    export("egg_nest_v2_%d.glb" % stage)

def build_pool():
    clear()
    random.seed(9)
    M_pool = mat("toxic_pool", (0.012, 0.03, 0.008), 0.14, 0.0, (0.02, 0.06, 0.01), 0.05, 0.92, 0.45)       # liquido verde-giallo lucido
    M_rim = mat("toxic_rim", (0.06, 0.07, 0.025), 0.4, 0.0, (0.02, 0.06, 0.01), 0.06)                  # bordo incrostato bagnato
    M_bub = mat("toxic_bubble", (0.1, 0.18, 0.06), 0.08, 0.0, (0.05, 0.14, 0.02), 0.15, 0.7, 0.5)          # bolle
    mats = [M_pool, M_rim, M_bub]
    b = B()
    bm = b.bm
    # pozza: disco irregolare a ventaglio con 40 raggi, bordo ondulato (lievemente sopra il pavimento)
    N = 44
    cen = bm.verts.new((0, 0, 0.012))
    rings = []
    for ri, rr in enumerate([0.35, 0.7, 1.0]):
        ring = []
        for k in range(N):
            a = 2 * math.pi * k / N
            rad = 1.55 * rr * (1.0 + 0.22 * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, 3.0))) + (0.12 if k % 7 == 0 and rr == 1.0 else 0.0)) * (1.0 + 0.0 * ri)
            z = 0.012 + (0.006 if rr < 1.0 else 0.0)
            ring.append(bm.verts.new((math.cos(a) * rad, math.sin(a) * rad * 0.9, z)))
        rings.append(ring)
    for k in range(N):
        bm.faces.new((cen, rings[0][k], rings[0][(k + 1) % N])).material_index = 0
    for i in range(2):
        for k in range(N):
            f = bm.faces.new((rings[i][k], rings[i + 1][k], rings[i + 1][(k + 1) % N], rings[i][(k + 1) % N]))
            f.material_index = 0
    # bordo incrostato: striscia stretta all'esterno
    outer = []
    for k in range(N):
        v = rings[2][k].co
        outer.append(bm.verts.new((v.x * 1.1, v.y * 1.1, 0.008)))
    for k in range(N):
        f = bm.faces.new((rings[2][k], outer[k], outer[(k + 1) % N], rings[2][(k + 1) % N]))
        f.material_index = 1
    # schizzi attorno (piccole macchie)
    for k in range(9):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(1.7, 2.4)
        b.blob((math.cos(a) * d, math.sin(a) * d, 0.006), random.uniform(0.07, 0.17), 0, (1, 0.8, 0.02), 0.3, 3.0, 1, k)
    # bolle: calotte semisferiche
    for k in range(11):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(0.0, 1.1)
        b.blob((math.cos(a) * d, math.sin(a) * d * 0.9, 0.02), random.uniform(0.03, 0.08), 2, (1, 1, 0.8), 0.05, 2.0, 1, k)
    to_obj(bm, "Pool", mats)
    export("toxic_pool.glb")

if os.environ.get("NEST_POOL_ONLY") != "1":      # NEST_POOL_ONLY=1 rigenera solo la pozza (muco e pozza meno luminosi)
    for st in range(4):
        build_stage(st)
build_pool()
