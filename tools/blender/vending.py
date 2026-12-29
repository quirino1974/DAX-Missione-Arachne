"""Distributori automatici (ordine titolare 24/12, riga 390c): corpo con spessore, fronte dalla fronte Gemini (tools/blender/src/vend_*.png, ritoccata) su una lastra,
cornice incassata della vetrina con vetro lucido, pulsanti rilevati, pannello gettoniera, sportello del vano di prelievo, plinto con feritoie e piedini.
Tre varianti di colore: vending_orange, vending_blue, vending_green. Fronte = -Y di Blender (+Z Godot), origine al centro a terra.
blender --background --python tools/blender/vending.py"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
BASE = os.path.join(ROOT, "assets", "models", "props")
SRC = os.path.join(ROOT, "tools", "blender", "src")
W, D, H = 0.99, 0.78, 1.9
def X(px): return (px - 119.0) / 592.0 * W - W / 2
def Z(py): return (1195.0 - py) / 1136.0 * H
def S(v): return v * 1.1886      # coordinate dell'anteprima 700 px -> immagine 832 px
def mat(n, c, r=0.6, m=0.0, alpha=None, em=None, es=0.0):
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1.0 if alpha is None else alpha); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if alpha is not None:
        b.inputs["Alpha"].default_value = alpha; x.blend_method = 'BLEND'
    if em:
        b.inputs["Emission Color"].default_value = (*em, 1); b.inputs["Emission Strength"].default_value = es
    return x
def build(name, tex, body_col):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = [mat("body", body_col, 0.55, 0.35), mat("steel", (0.45, 0.45, 0.47), 0.35, 0.9), mat("dark", (0.015, 0.015, 0.017), 0.6, 0.2),
            mat("glass", (0.6, 0.75, 0.85), 0.05, 0.0, alpha=0.1), mat("btn", (0.55, 0.52, 0.45), 0.4, 0.5), mat("red", (0.5, 0.05, 0.03), 0.5, 0.0),
            mat("rust", (0.22, 0.09, 0.04), 0.8, 0.2), mat("rubber", (0.01, 0.01, 0.01), 0.9, 0.0)]
    fm = bpy.data.materials.new("front"); fm.use_nodes = True
    nt = fm.node_tree; b = nt.nodes["Principled BSDF"]
    tx = nt.nodes.new("ShaderNodeTexImage"); tx.image = bpy.data.images.load(os.path.join(SRC, tex + ".png")); tx.image.pack()
    nt.links.new(tx.outputs["Color"], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.6
    mats.append(fm)
    K = {m.name: i for i, m in enumerate(mats)}
    bm = bmesh.new()
    def box(c, s, k):
        before = set(bm.faces)
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r["verts"]: v.co = Vector((v.co.x * s[0] + c[0], v.co.y * s[1] + c[1], v.co.z * s[2] + c[2]))
        for f in bm.faces:
            if f not in before: f.material_index = K[k]
    def cyl(c, rad, ln, k, seg=12):          # asse lungo Y (verso l'operatore)
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=ln)
        rot = Matrix.Rotation(math.pi / 2, 4, 'X')
        for v in r["verts"]: v.co = rot @ v.co + Vector(c)
        for f in set(f for v in r["verts"] for f in v.link_faces): f.material_index = K[k]
    fy = -D / 2
    box((0, 0, H / 2 + 0.06), (W, D, H - 0.12), "body")                       # cassa
    box((0, 0, 0.04), (W + 0.02, D + 0.02, 0.08), "dark")                      # plinto
    for sx in (-1, 1):
        for sy in (-1, 1): box((sx * (W / 2 - 0.05), sy * (D / 2 - 0.05), 0.0), (0.06, 0.06, 0.03), "rubber")
    for i in range(14): box((0, fy - 0.001, 0.04), (0.0, 0.0, 0.0), "dark") if False else box((-0.37 + i * 0.057, fy - 0.011, 0.045), (0.03, 0.006, 0.04), "rubber")
    box((0, 0, H - 0.02), (W + 0.02, D + 0.02, 0.04), "steel")                 # cappello superiore
    for sx in (-1, 1):                                                          # feritoie sulle fiancate e giunti
        for i in range(9): box((sx * (W / 2 + 0.002), 0.18, 0.5 + i * 0.045), (0.004, 0.3, 0.018), "dark")
        box((sx * (W / 2 + 0.002), -0.0, 1.0), (0.003, 0.01, 1.6), "rust")
    box((0.25, D / 2 + 0.005, 1.1), (0.5, 0.01, 0.4), "dark")                  # pannello posteriore con cavi
    # lastra frontale con la texture (UV sul rettangolo della macchina nell'immagine)
    me = bpy.data.meshes.new("frontquad")
    xs, zs = W / 2, H
    verts = [bm.verts.new(v) for v in ((-xs, fy - 0.006, 0.0), (xs, fy - 0.006, 0.0), (xs, fy - 0.006, zs), (-xs, fy - 0.006, zs))]
    f = bm.faces.new(verts); f.material_index = K["front"]
    uvl = bm.loops.layers.uv.verify()
    u0, u1, v0, v1 = 119 / 832.0, 711 / 832.0, 1 - 1195 / 1248.0, 1 - 59 / 1248.0
    for lp, (u, v) in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))): lp[uvl].uv = (u, v)
    # cornice della vetrina (rilevata) e vetro lucido
    wx0, wx1, wz0, wz1 = X(S(136)), X(S(483)), Z(S(733)), Z(S(243))
    fw = 0.03
    cx, cz = (wx0 + wx1) / 2, (wz0 + wz1) / 2
    box((cx, fy - 0.016, wz1 - fw / 2), (wx1 - wx0 + 0.02, 0.03, fw), "steel"); box((cx, fy - 0.016, wz0 + fw / 2), (wx1 - wx0 + 0.02, 0.03, fw), "steel")
    box((wx0 + fw / 2, fy - 0.016, cz), (fw, 0.03, wz1 - wz0), "steel"); box((wx1 - fw / 2, fy - 0.016, cz), (fw, 0.03, wz1 - wz0), "steel")
    box((cx, fy - 0.02, cz), (wx1 - wx0 - fw, 0.004, wz1 - wz0 - fw), "glass")
    for k in range(4): box((cx, fy - 0.011, Z(S(355 + k * 110))), (wx1 - wx0 - 0.08, 0.016, 0.012), "steel")   # ripiani a filo
    # pannello pulsanti con pulsanti rilevati e gettoniera
    px0, px1, pz0, pz1 = X(S(500)), X(S(583)), Z(S(636)), Z(S(325))
    box(((px0 + px1) / 2, fy - 0.013, (pz0 + pz1) / 2), (px1 - px0, 0.02, pz1 - pz0), "steel")
    for k in range(10): cyl((X(S(516)), fy - 0.03, Z(S(357 + k * 21.5))), 0.013, 0.014, "btn" if k % 3 else "red")
    box((X(S(560)), fy - 0.026, Z(S(411))), (0.03, 0.012, 0.06), "dark")       # fessura gettoni
    box((X(S(560)), fy - 0.026, Z(S(560))), (0.025, 0.012, 0.025), "btn")      # tasto di restituzione
    box((X(S(527)), fy - 0.026, Z(S(603))), (0.05, 0.012, 0.04), "dark")       # vano monete
    # sportello del vano di prelievo con cerniera e maniglia
    tx0, tx1, tz0, tz1 = X(S(208)), X(S(492)), Z(S(880)), Z(S(778))
    box(((tx0 + tx1) / 2, fy - 0.014, (tz0 + tz1) / 2), (tx1 - tx0 + 0.02, 0.022, tz1 - tz0 + 0.02), "steel")
    box(((tx0 + tx1) / 2, fy - 0.026, (tz0 + tz1) / 2 + 0.0), (tx1 - tx0 - 0.03, 0.014, tz1 - tz0 - 0.03), "dark")
    box(((tx0 + tx1) / 2, fy - 0.036, tz1 - 0.012), (tx1 - tx0 - 0.04, 0.012, 0.014), "steel")
    for sx in (-1, 1): box((((tx0 + tx1) / 2) + sx * (tx1 - tx0) / 2.4, fy - 0.034, tz1 - 0.012), (0.014, 0.014, 0.014), "rust")
    # testata: cornice rilevata attorno al cassonetto luminoso
    hx0, hx1, hz0, hz1 = X(S(118)), X(S(583)), Z(S(213)), Z(S(70))
    cxh, czh = (hx0 + hx1) / 2, (hz0 + hz1) / 2
    box((cxh, fy - 0.014, hz1 + 0.002), (hx1 - hx0 + 0.01, 0.026, 0.016), "steel"); box((cxh, fy - 0.014, hz0 - 0.002), (hx1 - hx0 + 0.01, 0.026, 0.016), "steel")
    box((hx0, fy - 0.014, czh), (0.016, 0.026, hz1 - hz0), "steel"); box((hx1, fy - 0.014, czh), (0.016, 0.026, hz1 - hz0), "steel")
    box((cxh, fy - 0.016, czh), (hx1 - hx0 - 0.02, 0.004, hz1 - hz0 - 0.02), "glass")
    bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True, use_selection=True)
    print("OK", name)
build("vending_orange", "vend_orange", (0.55, 0.19, 0.04))
build("vending_blue", "vend_blue", (0.06, 0.09, 0.3))
build("vending_green", "vend_green", (0.05, 0.25, 0.1))
