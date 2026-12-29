"""PISTA G - helper comuni: mesh builder, materiali, texture numpy, sweep, scheletro. Solo bpy/numpy, nessun asset esterno.
Convenzione: Z su, il personaggio guarda verso -Y (in Godot, dopo l'export glTF, guarda +Z)."""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector, Matrix, Quaternion, Euler
from mathutils.bvhtree import BVHTree

PI = math.pi


def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return dict(x.split("=", 1) for x in a if "=" in x)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def G(x, z, cx, cz, sx, sz):
    return np.exp(-(((x - cx) / sx) ** 2 + ((z - cz) / sz) ** 2))


# ---------------------------------------------------------------- noise
def vnoise(h, w, cells_y, cells_x, seed=0, octaves=1):
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amp = 1.0; tot = 0.0
    for o in range(octaves):
        cy, cx = cells_y * 2 ** o, cells_x * 2 ** o
        g = rng.random((cy + 2, cx + 2)).astype(np.float32)
        ys = np.linspace(0, cy, h, endpoint=False); xs = np.linspace(0, cx, w, endpoint=False)
        y0 = ys.astype(int); x0 = xs.astype(int); fy = (ys - y0)[:, None]; fx = (xs - x0)[None, :]
        fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
        a = g[y0][:, x0] * (1 - fx) + g[y0][:, x0 + 1] * fx
        b = g[y0 + 1][:, x0] * (1 - fx) + g[y0 + 1][:, x0 + 1] * fx
        out += (a * (1 - fy) + b * fy) * amp; tot += amp; amp *= 0.5
    return out / tot


def make_image(name, rgb, size_out=None):
    """rgb: float array (h,w,3) 0..1 sRGB (riga 0 = in basso, come Blender). Ritorna bpy image."""
    h, w, _ = rgb.shape
    img = bpy.data.images.new(name, w, h, alpha=False)
    a = np.ones((h, w, 4), np.float32); a[..., :3] = np.clip(rgb, 0, 1)
    img.pixels.foreach_set(a.ravel())
    img.pack()
    return img


def mat(name, color=(0.5, 0.5, 0.5), tex=None, rough=0.6, metal=0.0, alpha=1.0, double=False, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL":
            nt.nodes.remove(n)
    out = [n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"][0]
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(b.outputs[0], out.inputs[0])
    b.inputs["Base Color"].default_value = (color[0] ** 2.2, color[1] ** 2.2, color[2] ** 2.2, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if tex is not None:
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = tex
        nt.links.new(t.outputs[0], b.inputs["Base Color"])
    if emit is not None:
        b.inputs["Emission Color"].default_value = (emit[0], emit[1], emit[2], 1)
        b.inputs["Emission Strength"].default_value = emit[3] if len(emit) > 3 else 1.0
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        try: m.surface_render_method = "BLENDED"
        except Exception: pass
        try: m.blend_method = "BLEND"
        except Exception: pass
    m.use_backface_culling = not double
    return m


# ---------------------------------------------------------------- mesh builder
class MB:
    """bmesh con parti etichettate (per pesi rigidi) e materiali per indice."""
    def __init__(self, name, mats):
        self.name = name; self.mats = mats; self.bm = bmesh.new(); self.tagnames = []; self.cur = None
        self._lay()

    def _lay(self):
        return self.bm.verts.layers.int.get("tag") or self.bm.verts.layers.int.new("tag")

    def _tag(self, verts, tag):
        """verts ignorato: marca tutti i vertici ancora senza etichetta (robusto al bevel che ricrea i vertici)."""
        if not tag: return
        if tag not in self.tagnames: self.tagnames.append(tag)
        i = self.tagnames.index(tag) + 1; lay = self._lay()
        for v in self.bm.verts:
            if v[lay] == 0: v[lay] = i

    def _fin(self, verts, mi, bev=0.0, seg=2):
        fs = set(f for v in verts for f in v.link_faces)
        for f in fs: f.material_index = mi
        if bev > 0:
            es = list(set(e for f in fs for e in f.edges))
            bmesh.ops.bevel(self.bm, geom=es, offset=bev, segments=seg, affect="EDGES", clamp_overlap=True)

    def box(self, c, s, mi=0, rot=(0, 0, 0), bev=0.0, tag=None):
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        R = Euler(rot, "XYZ").to_matrix()
        for v in r["verts"]: v.co = R @ Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
        self._fin(r["verts"], mi, bev); self._tag(None, tag); return r["verts"]

    def ell(self, c, r3, mi=0, rot=(0, 0, 0), us=24, vs=16, tag=None):
        r = bmesh.ops.create_uvsphere(self.bm, u_segments=us, v_segments=vs, radius=1.0)
        R = Euler(rot, "XYZ").to_matrix()
        for v in r["verts"]: v.co = R @ Vector((v.co.x * r3[0], v.co.y * r3[1], v.co.z * r3[2])) + Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = mi; f.smooth = True
        self._tag(r["verts"], tag); return r["verts"]

    def cyl(self, a, b, r1, r2=None, mi=0, seg=16, tag=None, caps=True):
        a = Vector(a); b = Vector(b); d = b - a; ln = d.length
        r = bmesh.ops.create_cone(self.bm, cap_ends=caps, segments=seg, radius1=r1, radius2=r1 if r2 is None else r2, depth=ln)
        q = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix()
        for v in r["verts"]: v.co = q @ v.co + (a + b) / 2
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = mi; f.smooth = True
        self._tag(r["verts"], tag); return r["verts"]

    def loft(self, sections, mi=0, n=48, tag=None, expo=2.0, close_top=False):
        """sections: [(z, hw, hd, cx, cy)]; anello superellisse. Ritorna (verts, rings)."""
        rings = []
        for (z, hw, hd, cx, cy) in sections:
            ring = []
            for k in range(n):
                a = 2 * PI * k / n; ca, sa = math.cos(a), math.sin(a)
                x = cx + hw * np.sign(ca) * abs(ca) ** (2 / expo); y = cy + hd * np.sign(sa) * abs(sa) ** (2 / expo)
                ring.append(self.bm.verts.new((x, y, z)))
            rings.append(ring)
        for i in range(len(rings) - 1):
            for k in range(n):
                f = self.bm.faces.new((rings[i][k], rings[i][(k + 1) % n], rings[i + 1][(k + 1) % n], rings[i + 1][k]))
                f.material_index = mi; f.smooth = True
        if close_top:
            f = self.bm.faces.new(rings[-1][::-1]); f.material_index = mi
        vs = [v for r in rings for v in r]; self._tag(vs, tag); return vs, rings

    def sweep(self, path, radius, mi=0, seg=8, closed=False, tag=None, squash=1.0, caps=True):
        """Tubo lungo una polilinea; radius numero o lista. squash: schiaccia lungo la normale locale 'su'."""
        P = [Vector(p) for p in path]; N = len(P)
        rad = radius if isinstance(radius, (list, tuple)) else [radius] * N
        rings = []
        up = Vector((0, 0, 1))
        for i, p in enumerate(P):
            if closed: t = (P[(i + 1) % N] - P[i - 1]).normalized()
            else: t = (P[min(i + 1, N - 1)] - P[max(i - 1, 0)]).normalized()
            ref = up if abs(t.dot(up)) < 0.9 else Vector((1, 0, 0))
            u = t.cross(ref).normalized(); w = t.cross(u).normalized()
            ring = []
            for k in range(seg):
                a = 2 * PI * k / seg
                ring.append(self.bm.verts.new(p + u * math.cos(a) * rad[i] + w * math.sin(a) * rad[i] * squash))
            rings.append(ring)
        top = N if closed else N - 1
        for i in range(top):
            j = (i + 1) % N
            for k in range(seg):
                f = self.bm.faces.new((rings[i][k], rings[i][(k + 1) % seg], rings[j][(k + 1) % seg], rings[j][k]))
                f.material_index = mi; f.smooth = True
        if not closed and caps:
            for r, rev in ((rings[0], True), (rings[-1], False)):
                f = self.bm.faces.new(r[::-1] if rev else r); f.material_index = mi
        vs = [v for r in rings for v in r]; self._tag(vs, tag); return vs

    def finish(self, collection=None, smooth_all=False):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces[:])
        self.bm.verts.index_update()
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        for m in self.mats: me.materials.append(m)
        if smooth_all: me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        ob = bpy.data.objects.new(self.name, me)
        (collection or bpy.context.scene.collection).objects.link(ob)
        lay = self._lay(); self.tag_idx = {}
        for v in self.bm.verts:
            if v[lay] > 0: self.tag_idx.setdefault(self.tagnames[v[lay] - 1], []).append(v.index)
        return ob


def seg_dist(P, a, b):
    a = np.array(a); b = np.array(b); ab = b - a
    t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
    return np.linalg.norm(P - (a + t[:, None] * ab), axis=1)


def envelope(P, segs, power=3.0, eps=0.008, keep=4, floor=0.03):
    """segs: [(nome, a, b)]. Ritorna lista per vertice di [(nome, peso)]."""
    D = np.stack([seg_dist(P, a, b) for (_, a, b) in segs], 1)
    W = 1.0 / (D + eps) ** power
    out = []
    for i in range(len(P)):
        idx = np.argsort(-W[i])[:keep]; w = W[i][idx]; w = w / w.sum()
        out.append([(segs[j][0], float(x)) for j, x in zip(idx, w) if x > floor])
    return out


def apply_weights(ob, weights):
    """weights: lista per vertice di [(nome,peso)]"""
    groups = {}
    for i, lst in enumerate(weights):
        s = sum(w for _, w in lst) or 1.0
        for n, w in lst: groups.setdefault(n, []).append((i, w / s))
    for n, items in groups.items():
        vg = ob.vertex_groups.new(name=n)
        for i, w in items: vg.add([i], w, "REPLACE")


def bvh_of(bm):
    return BVHTree.FromBMesh(bm)


def hit(bvh, x, z, y0=-1.0):
    h = bvh.ray_cast(Vector((x, y0, z)), Vector((0, 1, 0)), 3.0)
    return h  # (loc, normal, idx, dist) o (None,)*4


def decimate_bm(bm, ratio):
    """Decima un bmesh (collapse) e ritorna un nuovo bmesh con UV conservate."""
    me = bpy.data.meshes.new("dec_tmp"); bm.to_mesh(me)
    ob = bpy.data.objects.new("dec_tmp", me); bpy.context.scene.collection.objects.link(ob)
    md = ob.modifiers.new("d", "DECIMATE"); md.ratio = ratio; md.use_collapse_triangulate = False
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg); me2 = bpy.data.meshes.new_from_object(ev)
    nb = bmesh.new(); nb.from_mesh(me2)
    bpy.data.objects.remove(ob); bpy.data.meshes.remove(me); bpy.data.meshes.remove(me2)
    for f in nb.faces: f.smooth = True
    return nb
