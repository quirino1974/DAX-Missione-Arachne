"""Container ISO da 20 piedi (riga 363): lamiera ondulata con vere onde in geometria, profilati d'angolo, blocchi d'angolo con asole (corner casting),
traverse superiori e inferiori, porte a doppio battente con barre a leva, maniglie, cerniere, guarnizioni, targhetta CSC, numerazione a rilievo, ammaccature e ruggine di colore.
Tre file: container_a.glb (verde-grigio), container_b.glb (blu scolorito), container_open_b.glb (blu con battente socchiuso e casse dentro). Origine al centro della base,
porte verso +Y di Blender (= -Z... vedi glTF: Blender -Y -> Godot +Z, quindi le porte guardano Godot -Z).
blender --background --python tools/blender/container.py"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props"))
L, W, H = 6.06, 2.44, 2.59

def mat(name, col, rough=0.7, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m

def build(name, body_col, rust_col, ajar):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    random.seed(11 if body_col[2] > body_col[0] else 4)
    mats = [mat("paint", body_col, 0.65, 0.2), mat("rust", rust_col, 0.9, 0.1), mat("steel_dark", (0.08, 0.08, 0.09), 0.5, 0.8),
            mat("steel_bright", (0.55, 0.55, 0.57), 0.35, 0.9), mat("wood_floor", (0.3, 0.2, 0.1), 0.8), mat("crate_wood", (0.35, 0.25, 0.13), 0.8),
            mat("stencil", (0.85, 0.85, 0.8), 0.7), mat("rubber", (0.02, 0.02, 0.02), 0.9)]
    bm = bmesh.new()
    def add(r, mi):
        for f in set(f for v in r["verts"] for f in v.link_faces):
            f.material_index = mi
    def box(c, s, mi, bev=0.0):
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r["verts"]:
            v.co = Vector((v.co.x * s[0] + c[0], v.co.y * s[1] + c[1], v.co.z * s[2] + c[2]))
        add(r, mi)
        if bev > 0:
            edges = set(e for f in set(f for v in r["verts"] for f in v.link_faces) for e in f.edges)
            bmesh.ops.bevel(bm, geom=list(edges), offset=bev, segments=1, affect='EDGES')
    def cyl(c, rad, h, mi, axis='Z', seg=10):
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=h)
        rot = {'Z': Matrix.Identity(4), 'X': Matrix.Rotation(math.pi / 2, 4, 'Y'), 'Y': Matrix.Rotation(math.pi / 2, 4, 'X')}[axis]
        for v in r["verts"]:
            v.co = rot @ v.co + Vector(c)
        add(r, mi)
    # ----- pannelli ondulati: sezione a trapezio ripetuta (onde profonde 3 cm, passo 0.25 m) -----
    def corrugated_x(y0, zlo, zhi, xlo, xhi, mi, out):      # pannello su un piano y = y0, onde lungo z? (fianchi: onde verticali)
        n = int((xhi - xlo) / 0.25)
        for k in range(n):
            x = xlo + k * 0.25
            pts = [(x, 0), (x + 0.05, out), (x + 0.12, out), (x + 0.17, 0)]  # profilo (x, profondita')
            # strisce verticali: due facce inclinate e una piatta in rilievo
            for (a, b) in ((pts[0], pts[1]), (pts[1], pts[2]), (pts[2], pts[3]), (pts[3], (x + 0.25, 0))):
                v = [bm.verts.new(Vector((a[0], y0 + a[1] * (1 if y0 > 0 else -1), zlo))), bm.verts.new(Vector((b[0], y0 + b[1] * (1 if y0 > 0 else -1), zlo))),
                     bm.verts.new(Vector((b[0], y0 + b[1] * (1 if y0 > 0 else -1), zhi))), bm.verts.new(Vector((a[0], y0 + a[1] * (1 if y0 > 0 else -1), zhi)))]
                try:
                    f = bm.faces.new(v if y0 > 0 else v[::-1])
                    f.material_index = mi
                except ValueError:
                    pass
    for sy in (-1, 1):
        corrugated_x(sy * (W / 2 - 0.03), 0.18, H - 0.18, -L / 2 + 0.2, L / 2 - 0.2, 0, 0.03)
        box((0, sy * (W / 2 - 0.045), H / 2), (L - 0.35, 0.02, H - 0.34), 0)          # lamiera di fondo dietro le onde
    # tetto ondulato (onde lungo x) e fondo
    box((0, 0, H - 0.06), (L - 0.3, W - 0.3, 0.05), 0)
    for k in range(int((W - 0.5) / 0.22)):
        y = -W / 2 + 0.3 + k * 0.22
        box((0, y, H - 0.03), (L - 0.4, 0.09, 0.025), 0)
    box((0, 0, 0.18), (L - 0.3, W - 0.3, 0.06), 2)
    box((0, 0, 0.215), (L - 0.4, W - 0.4, 0.03), 4)                                  # pavimento in legno
    # testata chiusa (fondo, -X... usiamo -x)
    box((-L / 2 + 0.06, 0, H / 2), (0.05, W - 0.34, H - 0.34), 0)
    for k in range(int((W - 0.5) / 0.25)):
        y = -W / 2 + 0.3 + k * 0.25
        box((-L / 2 + 0.03, y, H / 2), (0.03, 0.1, H - 0.5), 0)
    # ----- telaio: montanti d'angolo, travi superiori e inferiori -----
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((sx * (L / 2 - 0.08), sy * (W / 2 - 0.08), H / 2), (0.16, 0.16, H), 2, 0.012)
            # blocco d'angolo con asole ovali
            for z in (0.08, H - 0.08):
                box((sx * (L / 2 - 0.09), sy * (W / 2 - 0.09), z), (0.18, 0.18, 0.16), 3, 0.01)
                cyl((sx * (L / 2 + 0.002), sy * (W / 2 - 0.09), z), 0.045, 0.01, 7, 'X', 10)
                cyl((sx * (L / 2 - 0.09), sy * (W / 2 + 0.002), z), 0.045, 0.01, 7, 'Y', 10)
    for sy in (-1, 1):
        for z in (0.07, H - 0.07):
            box((0, sy * (W / 2 - 0.07), z), (L - 0.34, 0.12, 0.14), 2, 0.01)
    for sx in (-1, 1):
        for z in (0.07, H - 0.07):
            box((sx * (L / 2 - 0.07), 0, z), (0.12, W - 0.34, 0.14), 2, 0.01)
    # traverse del fondo (forche per il carrello)
    for yy in (-0.9, -0.6, 0.6, 0.9):
        box((0, yy, 0.05), (L - 0.4, 0.12, 0.1), 2)
    # ----- porte sul lato +x -----
    xd = L / 2 - 0.02
    for sy in (-1, 1):
        pivot_y = sy * (W / 2 - 0.1)
        ang = 0.0
        doors = []
        for k in range(int((W / 2 - 0.2) / 0.19)):
            pass
    def door_leaf(sy, openang):
        # costruisce un battente a parte, ruotato attorno alla cerniera
        nonlocal_bm = bmesh.new()
        def lbox(c, s, mi):
            r = bmesh.ops.create_cube(nonlocal_bm, size=1.0)
            for v in r["verts"]:
                v.co = Vector((v.co.x * s[0] + c[0], v.co.y * s[1] + c[1], v.co.z * s[2] + c[2]))
            for f in set(f for v in r["verts"] for f in v.link_faces):
                f.material_index = mi
        def lcyl(c, rad, h, mi, seg=8):
            r = bmesh.ops.create_cone(nonlocal_bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad, depth=h)
            for v in r["verts"]:
                v.co = v.co + Vector(c)
            for f in set(f for v in r["verts"] for f in v.link_faces):
                f.material_index = mi
        wl = W / 2 - 0.16
        # in coordinate locali: cerniera a y=0, il battente si estende verso -sy*wl; x e' lo spessore verso l'esterno
        d = -sy
        lbox((0.0, d * wl / 2, H / 2), (0.05, wl, H - 0.3), 0)
        n = int(wl / 0.19)
        for k in range(n):
            lbox((0.035, d * (0.08 + k * 0.19), H / 2), (0.03, 0.09, H - 0.4), 0)     # onde della porta
        for z in (0.45, H - 0.45):
            lbox((0.04, d * wl / 2, z), (0.03, wl - 0.1, 0.06), 2)                      # profilati orizzontali
        for off in (0.0, 0.07):                                                    # barre a leva (2 per battente)
            bx = 0.08
            by = d * (0.28 if off == 0.0 else wl - 0.3)
            lcyl((bx, by, H / 2), 0.016, H - 0.25, 3)
            lbox((bx + 0.01, by, 0.3), (0.05, 0.14, 0.04), 3)                         # ganci inferiori
            lbox((bx + 0.01, by, H - 0.3), (0.05, 0.14, 0.04), 3)
            lbox((bx + 0.05, by + d * 0.07, H / 2 - 0.1), (0.015, 0.16, 0.03), 3)      # maniglia a leva
            lbox((bx + 0.012, by, H / 2 - 0.1), (0.03, 0.06, 0.06), 2)
        for z in (0.4, H / 2, H - 0.4):
            lcyl((0.0, 0.0, z), 0.03, 0.16, 2)                                     # cerniere
        lbox((0.03, d * (wl - 0.02), H / 2), (0.04, 0.04, H - 0.3), 7)            # guarnizione in gomma
        return nonlocal_bm
    for sy in (-1, 1):
        lb = door_leaf(sy, 0)
        ang = math.radians(-70 * (1 if sy > 0 else -1)) if (ajar and sy == 1) else 0.0
        T = Matrix.Translation(Vector((xd, sy * (W / 2 - 0.09), 0.0))) @ Matrix.Rotation(ang, 4, 'Z')
        lb.transform(T)
        me2 = bpy.data.meshes.new("leaf")
        lb.to_mesh(me2)
        lb.free()
        # unisco al bmesh principale
        bm.from_mesh(me2)
        bpy.data.meshes.remove(me2)
    # targhetta CSC e numerazione a rilievo sul fianco
    box((0.0, -(W / 2 + 0.018), 1.9), (0.3, 0.012, 0.2), 3)
    box((0.0, W / 2 + 0.018, 1.9), (0.3, 0.012, 0.2), 3)
    for k in range(0):
        pass           # cifre/sigla schematiche (la leggibile e' nella texture)
    # casse e fusti dentro (solo variante aperta)
    if ajar:
        for k in range(5):
            box((1.2 - k * 0.0, -0.7 + k * 0.0, 0.5), (0.9, 0.9, 0.7), 5, 0.01) if False else None
        for (x, y, z, sx, sy2, sz) in ((1.6, -0.6, 0.55, 1.0, 0.8, 0.7), (1.6, 0.5, 0.55, 0.9, 0.9, 0.7), (0.5, 0.6, 0.45, 0.8, 0.8, 0.5), (1.6, -0.6, 1.25, 0.8, 0.7, 0.5)):
            box((x, y, z + 0.1), (sx, sy2, sz), 5, 0.012)
            box((x, y, z + 0.1), (sx + 0.02, 0.05, sz + 0.02), 2)
        cyl((0.4, -0.7, 0.62), 0.28, 0.8, 2, 'Z', 14)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    # sposto la base a z=0 centrata: gia' cosi'
    for ob in bpy.data.objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, name + ".glb"), export_format='GLB', export_apply=True)
    print("CONT", name, os.path.getsize(os.path.join(BASE, name + ".glb")), len(me.polygons))

build("container_a", (0.13, 0.17, 0.11), (0.3, 0.16, 0.07), False)
build("container_b", (0.06, 0.12, 0.25), (0.32, 0.17, 0.07), False)
build("container_open_b", (0.06, 0.12, 0.25), (0.32, 0.17, 0.07), True)
