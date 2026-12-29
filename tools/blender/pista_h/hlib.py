"""PISTA H - libreria: texture PBR cotte (albedo + normal + ORM) tileable, UV a proiezione scatola, materiali glTF-friendly, box orientato."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "pista_g"))
from gcommon import *


def tn(S, cells, seed=0, octaves=1):
    """rumore di valore TILEABLE (periodico), S x S, valori 0..1"""
    rng = np.random.default_rng(seed)
    out = np.zeros((S, S), np.float32); amp = 1.0; tot = 0.0
    for o in range(octaves):
        c = cells * 2 ** o
        g = rng.random((c, c)).astype(np.float32)
        xs = np.linspace(0, c, S, endpoint=False); x0 = xs.astype(int); fx = xs - x0
        fx = fx * fx * (3 - 2 * fx)
        x1 = (x0 + 1) % c
        a = g[x0][:, x0] * (1 - fx)[None, :] + g[x0][:, x1] * fx[None, :]
        b = g[x1][:, x0] * (1 - fx)[None, :] + g[x1][:, x1] * fx[None, :]
        out += (a * (1 - fx)[:, None] + b * fx[:, None]) * amp; tot += amp; amp *= 0.5
    return out / tot


def height_pattern(kind, S, seed):
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    if kind == "weave":      # ripstop
        p = S / 64.0
        h = 0.5 + 0.5 * np.sin(xx * 2 * PI / (S / 64.0)) * np.sin(yy * 2 * PI / (S / 64.0))
        rip = ((xx // (S / 8)) % 1 == 0)
        thick = (np.abs(((xx % (S / 8)) / (S / 8)) - 0.5) < 0.04) | (np.abs(((yy % (S / 8)) / (S / 8)) - 0.5) < 0.04)
        h = h * 0.6 + thick * 0.4
    elif kind == "twill":
        h = 0.5 + 0.5 * np.sin((xx + yy) * 2 * PI / (S / 96.0)) * 0.8 + 0.2 * np.sin(xx * 2 * PI / (S / 96.0))
    elif kind == "leather":
        n = tn(S, 48, seed, 2); h = np.abs(n - 0.5) * 2; h = 1 - h ** 0.6
        h = h * 0.6 + tn(S, 6, seed + 1, 2) * 0.4
    elif kind == "tread":
        h = (np.sin(xx * 2 * PI / (S / 12.0)) > 0.1) * 1.0 * (0.6 + 0.4 * (np.sin(yy * 2 * PI / (S / 6.0)) > -0.2)) + tn(S, 64, seed, 1) * 0.2
    elif kind == "webbing":
        h = 0.5 + 0.5 * np.sin(xx * 2 * PI / (S / 48.0)) * 0.6 + 0.3 * np.sin(yy * 2 * PI / (S / 12.0)) * (np.sin(xx * 2 * PI / (S / 48.0)) > 0)
    elif kind == "metal":
        h = tn(S, 128, seed, 1) * 0.3 + tn(S, 8, seed + 2, 2) * 0.2
    elif kind == "foam":
        h = tn(S, 96, seed, 2)
    else:
        h = tn(S, 32, seed, 2)
    return np.clip(h, 0, 1).astype(np.float32)


def pbr_images(name, base, rough, metal, kind, S, seed=1, dirt=0.35, wear=0.25, nstr=2.2):
    h = height_pattern(kind, S, seed)
    low = tn(S, 4, seed + 10, 4); mid = tn(S, 16, seed + 11, 3)
    base = np.array(base, np.float32)
    var = 0.80 + 0.40 * low[..., None] * 0.5 + 0.2 * (h[..., None] - 0.5)
    alb = base[None, None, :] * var
    # sporco: macchie scure/marroni dal basso, usura chiara
    d = np.clip((mid - 0.5) * 2.2 + (tn(S, 3, seed + 12, 3) - 0.5) * 1.5, 0, 1)
    dirtc = np.array([0.10, 0.075, 0.05], np.float32)
    alb = alb * (1 - dirt * d[..., None]) + dirtc * dirt * d[..., None] * 0.8
    w = np.clip((tn(S, 24, seed + 13, 2) - 0.62) * 5.0, 0, 1) * wear
    alb = alb + w[..., None] * 0.10
    alb = np.clip(alb, 0.0, 1.0)
    # normal (OpenGL, +Y su)
    gy, gx = np.gradient(h)
    k = nstr * S / 128.0
    nx = -gx * k; ny = -gy * k; nz = np.ones_like(h)
    L = np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm = np.stack([nx / L, ny / L, nz / L], -1) * 0.5 + 0.5
    r = np.clip(rough + (h - 0.5) * 0.12 - d * 0.0 + w * -0.12 + d * 0.08, 0.05, 1.0)
    orm = np.stack([np.ones_like(h), r, np.full_like(h, metal) * (1 - 0.3 * d)], -1)
    return alb, nrm.astype(np.float32), orm.astype(np.float32)


def _img(name, arr, fmt, nc=False):
    img = make_image(name, arr)
    img.file_format = fmt
    if nc: img.colorspace_settings.name = "Non-Color"
    return img


def pbr_mat(name, base, rough=0.8, metal=0.0, kind="weave", S=512, seed=1, dirt=0.35, wear=0.25, nstr=2.2, emit=None, alpha=None):
    alb, nrm, orm = pbr_images(name, base, rough, metal, kind, S, seed, dirt, wear, nstr)
    ia = _img(name + "_alb", alb, "JPEG"); inr = _img(name + "_nrm", nrm, "PNG", True); io = _img(name + "_orm", orm, "JPEG", True)
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL": nt.nodes.remove(n)
    out = [n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"][0]
    b = nt.nodes.new("ShaderNodeBsdfPrincipled"); nt.links.new(b.outputs[0], out.inputs[0])
    ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = ia; nt.links.new(ta.outputs[0], b.inputs["Base Color"])
    tn_ = nt.nodes.new("ShaderNodeTexImage"); tn_.image = inr
    nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 1.0
    nt.links.new(tn_.outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
    to = nt.nodes.new("ShaderNodeTexImage"); to.image = io
    sp = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(to.outputs[0], sp.inputs[0])
    nt.links.new(sp.outputs[1], b.inputs["Roughness"]); nt.links.new(sp.outputs[2], b.inputs["Metallic"])
    if emit is not None:
        b.inputs["Emission Color"].default_value = (emit[0], emit[1], emit[2], 1); b.inputs["Emission Strength"].default_value = emit[3]
    m.use_backface_culling = True
    return m


def boxuv(bm, scale=2.0):
    """UV a proiezione scatola in metri (scale = ripetizioni per metro), per tessuti tileable"""
    bm.normal_update()
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal; ax = max(range(3), key=lambda i: abs(n[i]))
        for l in f.loops:
            c = l.vert.co
            if ax == 0: l[uv].uv = (c.y * scale, c.z * scale)
            elif ax == 1: l[uv].uv = (c.x * scale, c.z * scale)
            else: l[uv].uv = (c.x * scale, c.y * scale)


def obox(mb, c, basis, s, mi=0, bev=0.0, tag=None):
    """box orientato: basis = Matrix 3x3 (colonne = assi locali)"""
    r = bmesh.ops.create_cube(mb.bm, size=1.0)
    for v in r["verts"]:
        v.co = basis @ Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
    mb._fin(r["verts"], mi, bev); mb._tag(None, tag); return r["verts"]
