"""PISTA H - specchi da bagno/spogliatoio del 1992: cornice in lamiera con bordo piegato, viti, staffa, ruggine, e uno strato 'Overlay' (velatura di polvere,
aloni d'acqua, macchie, ditate, crepe). Il VETRO riflettente NON e' nel modello: c'e' un nodo vuoto 'GlassRect' (scala = larghezza, altezza) dove il codice
mette il nodo Mirror (scripts/render/mirror.gd). Origine al centro del vetro, faccia verso +Z in Godot (Blender -Y).
Uso: blender -b --python mirrors.py -- out=DIR"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hlib import *

VARIANTS = {            # nome: (larghezza, altezza, crepe, seed, mensola)
    "mirror_wide": (3.80, 0.95, 2, 11, True),
    "mirror_med": (1.20, 0.90, 1, 12, True),
    "mirror_tall": (0.58, 1.75, 1, 13, False),
    "mirror_small": (0.46, 0.62, 0, 14, False),
}


def blur1(a, k=2):
    out = a.copy()
    for _ in range(k):
        out = (out + np.roll(out, 1, 0) + np.roll(out, -1, 0) + np.roll(out, 1, 1) + np.roll(out, -1, 1)) / 5.0
    return out


def overlay_tex(w, h, ncrack, seed):
    rng = np.random.default_rng(seed)
    S = 512
    sx = S if w >= h else max(256, int(S * w / h)); sy = max(256, int(S * h / w)) if w >= h else S
    sy = min(sy, 512) if w < h else max(128, int(S * h / w))
    yy, xx = np.mgrid[0:sy, 0:sx].astype(np.float32); u = xx / sx; v = yy / sy
    m = max(w, h)
    def nz(cx, cy, sd, oc=3): return vnoise(sy, sx, max(cy, 2), max(cx, 2), sd, oc)
    haze = 0.02 + 0.09 * nz(5, 3, seed, 3)
    edge = np.minimum.reduce([u * w, (1 - u) * w, v * h, (1 - v) * h])
    haze += 0.30 * np.exp(-edge / 0.06)                                  # umidita' e polvere sui bordi (metri)
    haze += 0.10 * np.clip(1 - v * 2.2, 0, 1) * nz(12, 6, seed + 3, 3)
    streak = np.clip((nz(80, 2, seed + 4, 2) - 0.60) * 5, 0, 1) * np.clip(v * 1.3, 0, 1) * 0.22      # aloni d'acqua verticali
    blot = np.zeros_like(u)
    for _ in range(10):
        if rng.random() < 0.5: cx, cy = rng.choice([0.02, 0.98]) + rng.normal(0, 0.03), rng.random()
        else: cx, cy = rng.random(), rng.choice([0.04, 0.96])
        r = rng.uniform(0.03, 0.09)
        blot += np.exp(-((((u - cx) * w) / r) ** 2 + (((v - cy) * h) / r) ** 2)) * rng.uniform(0.4, 0.9)       # argentatura ossidata
    blot *= (0.5 + nz(30, 15, seed + 5, 2))
    smud = np.zeros_like(u)
    for _ in range(6):
        cx, cy = rng.uniform(0.2, 0.8), rng.uniform(0.25, 0.7)
        smud += np.exp(-((((u - cx) * w) / 0.06) ** 2 + (((v - cy) * h) / 0.045) ** 2)) * 0.10          # ditate
    crack = np.zeros_like(u)
    def line(p0, p1, r):
        n = int(max(sx, sy) * 0.6)
        for t in np.linspace(0, 1, n):
            ix = int((p0[0] + (p1[0] - p0[0]) * t) * (sx - 1)); iy = int((p0[1] + (p1[1] - p0[1]) * t) * (sy - 1))
            crack[max(iy - r, 0):iy + r + 1, max(ix - r, 0):ix + r + 1] = 1.0
    for k in range(ncrack):
        cx, cy = rng.uniform(0.2, 0.8), rng.uniform(0.35, 0.8)
        for b in range(int(rng.integers(5, 8))):
            ang = rng.uniform(0, 2 * PI); p = (cx, cy)
            for sgm in range(int(rng.integers(3, 6))):
                ln = rng.uniform(0.04, 0.15); a2 = ang + rng.normal(0, 0.45)
                q = (p[0] + math.cos(a2) * ln * (h / m), p[1] + math.sin(a2) * ln * (w / m))
                q = (min(max(q[0], 0.0), 1.0), min(max(q[1], 0.0), 1.0))
                line(p, q, 0); p = q; ang = a2
    crack = blur1(crack, 1)
    col = np.zeros((sy, sx, 3), np.float32)
    col[:] = np.array([0.80, 0.80, 0.76])                                     # velo di polvere grigio chiaro
    col = col * (1 - np.clip(blot, 0, 1)[..., None] * 0.75) + np.array([0.10, 0.07, 0.04]) * np.clip(blot, 0, 1)[..., None] * 0.75
    col = col * (1 - np.clip(streak * 2, 0, 1)[..., None] * 0.5) + np.array([0.28, 0.20, 0.12]) * np.clip(streak * 2, 0, 1)[..., None] * 0.5
    a = haze + streak + np.clip(blot, 0, 1) * 0.55 + smud + crack * 0.7
    col = col * (1 - crack[..., None]) + np.array([0.95, 0.95, 0.97]) * crack[..., None]       # le crepe sono linee chiare di rifrazione
    a = np.clip(a, 0, 0.95).astype(np.float32)
    rgba = np.concatenate([np.clip(col, 0, 1), a[..., None]], -1)
    img = bpy.data.images.new("overlay_%d" % seed, sx, sy, alpha=True)
    img.pixels.foreach_set(rgba.astype(np.float32).ravel()); img.pack(); img.file_format = "PNG"
    return img


def overlay_mat(img):
    m = bpy.data.materials.new("overlay"); m.use_nodes = True; nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL": nt.nodes.remove(n)
    out = [n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"][0]
    b = nt.nodes.new("ShaderNodeBsdfPrincipled"); nt.links.new(b.outputs[0], out.inputs[0])
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = img
    nt.links.new(t.outputs[0], b.inputs["Base Color"]); nt.links.new(t.outputs[1], b.inputs["Alpha"])
    b.inputs["Roughness"].default_value = 0.9
    try: m.surface_render_method = "BLENDED"
    except Exception: pass
    try: m.blend_method = "BLEND"
    except Exception: pass
    m.use_backface_culling = False
    return m


def build(name, w, h, ncrack, seed, shelf, outdir):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    M_fr = pbr_mat("frame_" + name, (0.50, 0.51, 0.50), 0.42, 1.0, "metal", 512, seed, 0.55, 0.5)
    M_rust = pbr_mat("rust_" + name, (0.30, 0.15, 0.07), 0.85, 0.4, "foam", 256, seed + 1, 0.2, 0.3, 1.5)
    M_back = pbr_mat("back_" + name, (0.07, 0.07, 0.07), 0.8, 0.0, "plain", 64, seed + 2, 0.2, 0.0)
    M_screw = pbr_mat("screw_" + name, (0.62, 0.62, 0.64), 0.3, 1.0, "metal", 64, seed + 3, 0.1, 0.3)
    FR = MB("Frame", [M_fr, M_rust, M_back, M_screw])
    # Blender: faccia dello specchio verso -Y (diventa +Z in Godot), spessore verso +Y
    t = 0.032                                                           # larghezza visibile del bordo
    d = 0.022                                                           # profondita' della cornice
    # 4 barre di lamiera con labbro piegato verso il vetro
    FR.box((0, d / 2, h / 2 + t / 2 - 0.004), (w + 2 * t - 0.008, d, t), 0, bev=0.004)
    FR.box((0, d / 2, -h / 2 - t / 2 + 0.004), (w + 2 * t - 0.008, d, t), 0, bev=0.004)
    FR.box((w / 2 + t / 2 - 0.004, d / 2, 0), (t, d, h - 0.0), 0, bev=0.004)
    FR.box((-w / 2 - t / 2 + 0.004, d / 2, 0), (t, d, h - 0.0), 0, bev=0.004)
    for sgn in (1, -1):       # labbro interno sul vetro
        FR.box((0, -0.002, sgn * (h / 2 - 0.004)), (w + 0.01, 0.010, 0.012), 0, bev=0.002)
        FR.box((sgn * (w / 2 - 0.004), -0.002, 0), (0.012, 0.010, h), 0, bev=0.002)
    # ruggine che cola dall'angolo inferiore e dal bordo basso
    FR.box((0, -0.006, -h / 2 - t / 2 + 0.004), (w * 0.82, 0.004, 0.012), 1, bev=0.001)
    FR.box((-w / 2 + 0.05, -0.007, -h / 2 + 0.07), (0.018, 0.004, 0.14), 1, bev=0.001)
    # pannello posteriore scuro (spessore del vetro e fondo), staffa a muro
    FR.box((0, d + 0.006, 0), (w + 0.01, 0.012, h + 0.01), 2, bev=0.002)
    for sx_ in (-1, 1):
        FR.box((sx_ * w * 0.32, d + 0.018, h * 0.30), (0.05, 0.012, 0.12), 0, bev=0.003)
    # viti agli angoli (e a meta' per i lati lunghi)
    pos = [(sx_ * (w / 2 + t / 2 - 0.004), sz * (h / 2 + t / 2 - 0.004)) for sx_ in (-1, 1) for sz in (-1, 1)]
    if w > 1.5: pos += [(k * w / 4, sz * (h / 2 + t / 2 - 0.004)) for k in (-1, 0, 1) for sz in (-1, 1)]
    for (px, pz) in pos:
        FR.cyl((px, -0.0025, pz), (px, 0.0, pz), 0.0075, 0.0075, 3, seg=10)
    # mensola in lamiera sotto il vetro (lavandini)
    if shelf:
        FR.box((0, -0.045, -h / 2 - t - 0.006), (w * 0.9, 0.11, 0.012), 0, bev=0.003)
        FR.box((0, -0.098, -h / 2 - t + 0.012), (w * 0.9, 0.012, 0.045), 0, bev=0.003)
        for sx_ in (-1, 1): FR.box((sx_ * w * 0.42, -0.02, -h / 2 - t - 0.03), (0.012, 0.07, 0.05), 0, bev=0.002)
    boxuv(FR.bm, 3.0)
    fr = FR.finish(smooth_all=False); fr.name = "Frame"
    for p in fr.data.polygons: p.use_smooth = False
    # Overlay: quad sottile davanti al vetro
    img = overlay_tex(w, h, ncrack, seed)
    om = overlay_mat(img)
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in ((-w / 2, -0.0035, -h / 2), (w / 2, -0.0035, -h / 2), (w / 2, -0.0035, h / 2), (-w / 2, -0.0035, h / 2))]
    f = bm.faces.new(vs); uv = bm.loops.layers.uv.verify()
    for l, (a, b) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))): l[uv].uv = (a, b)
    me = bpy.data.meshes.new("Overlay"); bm.to_mesh(me); me.materials.append(om)
    ov = bpy.data.objects.new("Overlay", me); bpy.context.scene.collection.objects.link(ov)
    ge = bpy.data.objects.new("GlassRect", None); bpy.context.scene.collection.objects.link(ge)
    ge.scale = (w, 1.0, h)
    os.makedirs(outdir, exist_ok=True)
    path = os.path.join(outdir, name + ".glb")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_image_format="JPEG", export_jpeg_quality=88, export_yup=True)
    print("PISTA_H specchio", path, os.path.getsize(path))


def main():
    kv = args(); out = kv.get("out", ".")
    only = kv.get("only")
    for n, (w, h, nc, sd, sh) in VARIANTS.items():
        if only and n != only: continue
        build(n, w, h, nc, sd, sh, out)


main()
