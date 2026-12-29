"""Cartelli della galleria (voce 163, 27/12): TUTTI i cartelli fatti in Blender, con geometria vera e texture PBR cotte.
Un solo GLB (assets/models/signs/gallery_signs.glb) con un oggetto per tipo di cartello e UN solo materiale/atlas (albedo, normal, ORM) condiviso: pochi materiali per i telefoni.
Fronte del cartello verso -Y Blender (= +Z Godot); origine sul retro della lamiera (cartelli a parete) o al piede (cartelli su palo/catena).
Geometria: lamiera smaltata con bordo piegato (smusso + labbro posteriore), fori, viti con intaglio, rondelle, rivetti, staffe, pali, catene a maglie, assi di legno, carta con nastro.
Texture: la grafica (scritte con i font gia' nel gioco, pittogrammi come poligoni) e' resa da Blender (Cycles, emissione) in un atlante; poi un materiale a nodi con usura (vernice scrostata, ruggine,
sporco, graffi, sbiadimento) viene COTTO da Blender (albedo, rugosita', metallo, normale) sull'atlante. Nessuna immagine esterna.
Uso:  blender -b --python tools/blender/gallery_signs.py -- [only=nome,nome] [size=2048] [samples=24] [out=cartella]
"""
import bpy, bmesh, math, os, sys, random
import numpy as np
from mathutils import Vector, Matrix
_HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(_HERE, "pista_c", "lib.py")).read())        # N, L, Ctx, _bake_pass, _mk_img, _px, run_args
ROOT = os.path.normpath(os.path.join(_HERE, "..", ".."))
KV = run_args()
ATLAS = int(KV.get("size", 2048))
ALB_K, ROUGH_MIN, METAL_MAX = 0.65, 0.70, 0.30
PPM = 640.0                                                         # pixel per metro sul fronte dei cartelli
OUT = KV.get("out", os.path.join(ROOT, "assets", "models", "signs"))
ONLY = KV.get("only", "").split(",") if KV.get("only") else []
FONT_STENCIL = os.path.join(ROOT, "assets", "fonts", "SairaStencilOne-Regular.ttf")
FONT_BOLD = os.path.join(ROOT, "assets", "fonts", "LiberationSans-Bold.ttf")

def lin(c):
    r = []
    for v in c:
        r.append(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4)
    return tuple(r)

def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))

PAL = {"yellow": hexc("e9b710"), "red": hexc("b01418"), "blue": hexc("0c4a9c"), "green": hexc("0b7b3c"), "white": hexc("ece7da"),
       "black": hexc("15130f"), "orange": hexc("dc6a0c"), "grey": hexc("6b6e70"), "paper": hexc("e6dfc8"), "wood": hexc("6e5232"), "cream": hexc("d9cfae"),
       "darkred": hexc("6f0d10"), "chalk": hexc("d8d3c4")}

# ====================================================================== definizione dei cartelli
# (id, larghezza m, altezza m, stile di montaggio)
SIGNS = [
    ("sign_danger_skull", 0.45, 0.60, "wall"),
    ("sign_high_voltage", 0.45, 0.55, "wall"),
    ("sign_no_flame", 0.40, 0.55, "wall"),
    ("sign_hard_hat", 0.40, 0.55, "wall"),
    ("sign_exit", 0.60, 0.25, "wall"),
    ("sign_dir_station", 0.90, 0.30, "hang"),
    ("sign_dir_dorm", 0.90, 0.30, "hang"),
    ("sign_dir_vent", 0.90, 0.30, "hang"),
    ("sign_level_1", 0.30, 0.30, "wall"),
    ("sign_shaft_9", 0.45, 0.30, "wall"),
    ("sign_gallery_a", 0.45, 0.20, "wall"),
    ("sign_reactor", 0.55, 0.45, "wall"),
    ("sign_notice", 0.30, 0.42, "paper"),
    ("sign_wood_zogred", 0.90, 0.45, "wood"),
    ("sign_work_closed", 0.70, 0.40, "post"),
    ("sign_caution_step", 0.45, 0.50, "wall"),
    ("sign_no_entry", 0.40, 0.40, "post"),
    ("sign_us_helmet", 0.50, 0.35, "wall"),
    # Cartelli che nel cunicolo del treno, nella sala del convoglio e al sigillo erano Label/Decal, ora modelli Blender nello stesso atlante
    ("sign_energy_line", 0.62, 0.22, "wall"),
    ("sign_vent_clear", 0.50, 0.26, "wall"),
    ("sign_no_smoking_hv", 0.42, 0.54, "wall"),
    ("sign_sealed", 0.80, 0.50, "wall"),
    ("sign_biohazard", 0.40, 0.50, "wall"),
    ("sign_sector_closed", 0.56, 0.28, "wall"),
]
ACTIVE = [s for s in SIGNS if (not ONLY or s[0] in ONLY)]

# ---------------------------------------------------------------- atlante: impacchettamento a scaffali
def pack():
    """celle in pixel (x, y dall'alto, w, h): metallo e legno generici in alto a sinistra, poi i cartelli a scaffali"""
    cells = {"_metal": (0, 0, 512, 512), "_wood": (512, 0, 512, 512)}
    items = sorted([(s[0], int(round(s[1] * PPM)), int(round(s[2] * PPM))) for s in SIGNS], key=lambda t: -t[2])
    x, y, rowh = 1024 + 4, 0, 0
    for nm, w, h in items:
        if x + w > ATLAS:
            x, y, rowh = 0, y + rowh + 4, 0
            if y < 512 + 4 and x == 0:
                y = 512 + 4
        cells[nm] = (x, y, w, h)
        x += w + 4
        rowh = max(rowh, h)
    assert y + rowh <= ATLAS, "atlante troppo piccolo: %d" % (y + rowh)
    return cells
CELLS = pack()

# ====================================================================== scena e utilita' di disegno 2D
def clean_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

_emat = {}
def emat(rgb):
    key = tuple(round(v, 4) for v in rgb)
    if key in _emat:
        return _emat[key]
    m = bpy.data.materials.new("art")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    em = N(nt, "ShaderNodeEmission")
    em.inputs["Color"].default_value = (*lin(rgb), 1.0)
    em.inputs["Strength"].default_value = 1.0
    o = N(nt, "ShaderNodeOutputMaterial")
    L(nt, em.outputs["Emission"], o.inputs["Surface"])
    _emat[key] = m
    return m

ART_COL = None
def art_collection():
    global ART_COL
    ART_COL = bpy.data.collections.new("ART")
    bpy.context.scene.collection.children.link(ART_COL)
    return ART_COL

class Face:
    """Disegno 2D nel rettangolo del cartello: coordinate in metri dall'angolo in basso a sinistra; z cresce = sopra."""
    def __init__(self, sid, w, h):
        self.sid, self.w, self.h = sid, w, h
        rx, ry, rw, rh = CELLS[sid]
        self.ox = rx / PPM
        self.oy = (ATLAS - ry - rh) / PPM
        self.z = 0.0

    def _link(self, o):
        ART_COL.objects.link(o)
        return o

    def poly(self, pts, col, z=None):
        self.z += 0.0005
        bm = bmesh.new()
        vs = [bm.verts.new((self.ox + p[0], self.oy + p[1], self.z)) for p in pts]
        try:
            bm.faces.new(vs)
        except ValueError:
            pass
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        me = bpy.data.meshes.new("p")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(emat(PAL[col] if isinstance(col, str) else col))
        self._link(bpy.data.objects.new("p", me))

    def rect(self, x, y, w, h, col):
        self.poly([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], col)

    def rrect(self, x, y, w, h, r, col, n=6):
        pts = []
        for cx, cy, a0 in ((x + w - r, y + r, -90), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)):
            for i in range(n + 1):
                a = math.radians(a0 + 90.0 * i / n)
                pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        self.poly(pts, col)

    def circle(self, cx, cy, r, col, n=48):
        self.poly([(cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n)) for i in range(n)], col)

    def ring(self, cx, cy, r0, r1, col, n=64):
        self.circle(cx, cy, r1, col, n)
        return r0

    def arc_poly(self, cx, cy, r0, r1, a0, a1, col, n=24):
        pts = [(cx + r1 * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + r1 * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
        pts += [(cx + r0 * math.cos(math.radians(a1 - (a1 - a0) * i / n)), cy + r0 * math.sin(math.radians(a1 - (a1 - a0) * i / n))) for i in range(n + 1)]
        self.poly(pts, col)

    def line(self, p0, p1, wd, col, caps=True):
        d = Vector((p1[0] - p0[0], p1[1] - p0[1]))
        ln = d.length
        d.normalize()
        nrm = Vector((-d.y, d.x)) * wd / 2
        self.poly([(p0[0] + nrm.x, p0[1] + nrm.y), (p1[0] + nrm.x, p1[1] + nrm.y), (p1[0] - nrm.x, p1[1] - nrm.y), (p0[0] - nrm.x, p0[1] - nrm.y)], col)
        if caps:
            self.circle(p0[0], p0[1], wd / 2, col, 16)
            self.circle(p1[0], p1[1], wd / 2, col, 16)

    def text(self, s, x, y, size, col, font="bold", maxw=None, align="CENTER", spacing=1.0):
        self.z += 0.0005
        cu = bpy.data.curves.new("t", "FONT")
        cu.body = s
        cu.font = FONTS[font]
        cu.size = size
        cu.align_x = align
        cu.align_y = "CENTER"
        cu.space_character = spacing
        o = bpy.data.objects.new("t", cu)
        o.data.materials.append(emat(PAL[col] if isinstance(col, str) else col))
        self._link(o)
        bpy.context.view_layer.update()
        wdt = o.dimensions.x
        if maxw and wdt > maxw:
            k = maxw / wdt
            o.scale = (k, k, 1.0)
        o.location = (self.ox + x, self.oy + y, self.z)
        return o

FONTS = {}
def load_fonts():
    FONTS["stencil"] = bpy.data.fonts.load(FONT_STENCIL)
    FONTS["bold"] = bpy.data.fonts.load(FONT_BOLD)

# ---------------------------------------------------------------- pittogrammi
def tri_warn(f, cx, cy, s, col_bg, col_fr):
    """triangolo di avvertimento con angoli arrotondati: s = lato"""
    h = s * math.sqrt(3) / 2
    P = [(cx - s / 2, cy - h / 3), (cx + s / 2, cy - h / 3), (cx, cy + 2 * h / 3)]
    f.poly(P, col_fr)
    k = 0.80
    P2 = [(cx + (p[0] - cx) * k, cy + (p[1] - cy) * k) for p in P]
    f.poly(P2, col_bg)

def lightning(f, cx, cy, s, col):
    pts = [(0.10, 0.50), (-0.28, -0.04), (-0.02, -0.04), (-0.14, -0.50), (0.30, 0.08), (0.04, 0.08), (0.24, 0.50)]
    f.poly([(cx + p[0] * s, cy + p[1] * s) for p in pts], col)

def flame(f, cx, cy, s, col):
    pts = []
    N_ = 24
    for i in range(N_ + 1):                      # contorno goccia con punta in alto, un po' storta
        t = i / N_
        a = math.pi * 2 * t
        r = 0.34 * (1 - 0.25 * math.sin(a * 2 + 0.6))
        x = r * math.sin(a) * (0.9 + 0.5 * max(0.0, math.cos(a)) * 0.0)
        y = -r * math.cos(a) * 0.9
        pts.append((x, y))
    # profilo a fiamma: punti manuali piu' riconoscibili
    pts = [(0.0, 0.50), (0.12, 0.28), (0.26, 0.10), (0.30, -0.12), (0.20, -0.34), (0.0, -0.46), (-0.20, -0.34), (-0.30, -0.10), (-0.20, 0.06), (-0.14, 0.22), (-0.06, 0.12), (-0.08, 0.34)]
    f.poly([(cx + p[0] * s, cy + p[1] * s) for p in pts], col)

def skull(f, cx, cy, s, col, eye):
    f.circle(cx, cy + 0.12 * s, 0.34 * s, col, 40)
    f.rrect(cx - 0.18 * s, cy - 0.30 * s, 0.36 * s, 0.26 * s, 0.05 * s, col)
    f.circle(cx - 0.13 * s, cy + 0.10 * s, 0.085 * s, eye, 20)
    f.circle(cx + 0.13 * s, cy + 0.10 * s, 0.085 * s, eye, 20)
    f.poly([(cx, cy - 0.01 * s), (cx - 0.04 * s, cy - 0.09 * s), (cx + 0.04 * s, cy - 0.09 * s)], eye)
    for k in (-0.09, -0.03, 0.03, 0.09):
        f.line((cx + k * s, cy - 0.30 * s), (cx + k * s, cy - 0.17 * s), 0.016 * s, eye, False)
    f.rect(cx - 0.16 * s, cy - 0.17 * s, 0.32 * s, 0.012 * s, eye)

def bones(f, cx, cy, s, col):
    for sg in (-1, 1):
        a = (cx - sg * 0.42 * s, cy - 0.34 * s)
        b = (cx + sg * 0.42 * s, cy - 0.04 * s)
        f.line(a, b, 0.07 * s, col)
        for end in (a, b):
            d = Vector((b[0] - a[0], b[1] - a[1])).normalized()
            nr = Vector((-d.y, d.x)) * 0.05 * s
            f.circle(end[0] + nr.x, end[1] + nr.y, 0.045 * s, col, 14)
            f.circle(end[0] - nr.x, end[1] - nr.y, 0.045 * s, col, 14)

def helmet(f, cx, cy, s, col, bg):
    f.arc_poly(cx, cy - 0.06 * s, 0.0, 0.34 * s, 0, 180, col)
    f.rrect(cx - 0.42 * s, cy - 0.12 * s, 0.84 * s, 0.07 * s, 0.03 * s, col)
    f.rect(cx - 0.035 * s, cy + 0.06 * s, 0.07 * s, 0.26 * s, bg)
    f.rect(cx - 0.18 * s, cy - 0.06 * s, 0.36 * s, 0.01 * s, bg)

def arrow(f, cx, cy, ln, th, col, direction=1):
    d = direction
    hx = ln * 0.38
    pts = [(cx - d * ln / 2, cy - th / 4), (cx + d * (ln / 2 - hx), cy - th / 4), (cx + d * (ln / 2 - hx), cy - th / 2), (cx + d * ln / 2, cy), (cx + d * (ln / 2 - hx), cy + th / 2), (cx + d * (ln / 2 - hx), cy + th / 4), (cx - d * ln / 2, cy + th / 4)]
    f.poly(pts, col)

def trefoil(f, cx, cy, s, col, bg):
    f.circle(cx, cy, 0.5 * s, col, 48)
    for a0 in (30, 150, 270):
        f.arc_poly(cx, cy, 0.17 * s, 0.46 * s, a0 - 30, a0 + 30, bg)
    f.circle(cx, cy, 0.09 * s, bg, 24)

def runner(f, cx, cy, s, col):
    f.circle(cx + 0.02 * s, cy + 0.36 * s, 0.09 * s, col, 20)
    f.line((cx, cy + 0.24 * s), (cx - 0.10 * s, cy - 0.04 * s), 0.10 * s, col)
    f.line((cx - 0.02 * s, cy + 0.20 * s), (cx + 0.20 * s, cy + 0.10 * s), 0.06 * s, col)
    f.line((cx - 0.04 * s, cy + 0.20 * s), (cx - 0.22 * s, cy + 0.04 * s), 0.06 * s, col)
    f.line((cx - 0.10 * s, cy - 0.04 * s), (cx + 0.08 * s, cy - 0.22 * s), 0.07 * s, col)
    f.line((cx + 0.08 * s, cy - 0.22 * s), (cx + 0.06 * s, cy - 0.40 * s), 0.07 * s, col)
    f.line((cx - 0.10 * s, cy - 0.04 * s), (cx - 0.24 * s, cy - 0.24 * s), 0.07 * s, col)

def hatch_stripes(f, x, y, w, h, c1, c2, n=8):
    f.rect(x, y, w, h, c1)
    sw = w / n
    for i in range(-2, n + 2):
        x0 = x + i * sw * 1.0
        pts = [(x0, y), (x0 + sw / 2, y), (x0 + sw / 2 + h * 0.6, y + h), (x0 + h * 0.6, y + h)]
        pts = [(min(max(p[0], x), x + w), p[1]) for p in pts]
        f.poly(pts, c2)

# ---------------------------------------------------------------- grafica di ciascun cartello (testi INGLESI; cirillico solo dove la storia lo richiede)
def draw_faces():
    load_fonts()
    art_collection()
    for sid, w, h, style in ACTIVE:
        f = Face(sid, w, h)
        rx, ry, rw, rh = CELLS[sid]
        if sid == "sign_danger_skull":
            f.rect(0, 0, w, h, "white")
            f.rrect(0.02, 0.02, w - 0.04, h - 0.04, 0.025, "black")
            f.rrect(0.035, 0.035, w - 0.07, h - 0.07, 0.02, "white")
            f.rrect(0.035, h - 0.17, w - 0.07, 0.135, 0.02, "red")
            f.text("DANGER", w / 2, h - 0.1, 0.095, "white", "stencil", w * 0.8)
            skull(f, w / 2, h * 0.52, 0.30, "black", "white")
            bones(f, w / 2, h * 0.52, 0.30, "black")
            f.text("KEEP OUT", w / 2, 0.16, 0.06, "black", "bold", w * 0.8)
            f.text("ОПАСНО", w / 2, 0.075, 0.042, "darkred", "bold", w * 0.55)
        elif sid == "sign_high_voltage":
            f.rect(0, 0, w, h, "yellow")
            f.rrect(0.02, 0.02, w - 0.04, h - 0.04, 0.02, "black")
            f.rrect(0.034, 0.034, w - 0.068, h - 0.068, 0.015, "yellow")
            tri_warn(f, w / 2, 0.325, 0.30, "yellow", "black")
            lightning(f, w / 2, 0.31, 0.17, "black")
            f.text("HIGH VOLTAGE", w / 2, 0.135, 0.062, "black", "stencil", w * 0.84)
            f.text("AUTHORIZED STAFF ONLY", w / 2, 0.07, 0.026, "black", "bold", w * 0.84)
        elif sid == "sign_no_flame":
            f.rect(0, 0, w, h, "white")
            f.rrect(0.02, 0.02, w - 0.04, h - 0.04, 0.02, "red")
            f.rrect(0.04, 0.04, w - 0.08, h - 0.08, 0.015, "white")
            cy = 0.34
            f.circle(w / 2, cy, 0.15, "red", 56)
            f.circle(w / 2, cy, 0.126, "white", 56)
            flame(f, w / 2, cy - 0.004, 0.18, "black")
            f.line((w / 2 - 0.10, cy + 0.10), (w / 2 + 0.10, cy - 0.10), 0.026, "red")
            f.text("NO OPEN FLAME", w / 2, 0.125, 0.048, "red", "stencil", w * 0.8)
            f.text("NO SMOKING", w / 2, 0.07, 0.028, "black", "bold", w * 0.8)
        elif sid == "sign_hard_hat":
            f.rect(0, 0, w, h, "blue")
            f.rrect(0.02, 0.02, w - 0.04, h - 0.04, 0.02, "white")
            f.rrect(0.032, 0.032, w - 0.064, h - 0.064, 0.015, "blue")
            f.circle(w / 2, 0.355, 0.135, "white", 56)
            helmet(f, w / 2, 0.35, 0.17, "blue", "white")
            f.text("HARD HAT", w / 2, 0.19, 0.05, "white", "stencil", w * 0.8)
            f.text("REQUIRED", w / 2, 0.135, 0.044, "white", "stencil", w * 0.8)
            f.text("BEYOND THIS POINT", w / 2, 0.08, 0.022, "white", "bold", w * 0.82)
        elif sid == "sign_exit":
            f.rect(0, 0, w, h, "white")
            f.rrect(0.012, 0.012, w - 0.024, h - 0.024, 0.016, "green")
            f.rrect(0.024, 0.024, w - 0.048, h - 0.048, 0.012, "green")
            f.rect(0.03, 0.03, w - 0.06, h - 0.06, "green")
            f.rect(0.034, 0.034, w - 0.068, 0.006, "white")
            f.rect(0.034, h - 0.04, w - 0.068, 0.006, "white")
            runner(f, 0.10, h / 2, 0.17, "white")
            f.text("EXIT", w * 0.46, h / 2 + 0.005, 0.12, "white", "stencil", w * 0.4)
            arrow(f, w - 0.115, h / 2, 0.15, 0.10, "white", 1)
        elif sid in ("sign_dir_station", "sign_dir_dorm", "sign_dir_vent"):
            lab = {"sign_dir_station": ("STATION", "TRAINS - PLATFORM", "ST"), "sign_dir_dorm": ("DORMITORIES", "MESS HALL - ZOGRED-2", "DM"), "sign_dir_vent": ("VENTILATION", "CONTROL - STAIRS UP", "VT")}[sid]
            bgc = {"sign_dir_station": "blue", "sign_dir_dorm": "green", "sign_dir_vent": "yellow"}[sid]
            fgc = "black" if bgc == "yellow" else "white"
            f.rect(0, 0, w, h, "white")
            f.rrect(0.01, 0.01, w - 0.02, h - 0.02, 0.02, bgc)
            f.rrect(0.022, 0.022, w - 0.044, h - 0.044, 0.014, fgc)
            f.rrect(0.03, 0.03, w - 0.06, h - 0.06, 0.012, bgc)
            f.text(lab[0], w * 0.40, h * 0.60, 0.09, fgc, "stencil", w * 0.62)
            f.text(lab[1], w * 0.40, h * 0.26, 0.036, fgc, "bold", w * 0.62)
            arrow(f, w * 0.85, h / 2, 0.19, 0.15, fgc, 1)
            f.rect(w * 0.725, 0.05, 0.006, h - 0.1, fgc)
        elif sid == "sign_level_1":
            f.rect(0, 0, w, h, "black")
            f.rrect(0.014, 0.014, w - 0.028, h - 0.028, 0.02, "yellow")
            f.rrect(0.026, 0.026, w - 0.052, h - 0.052, 0.014, "black")
            f.rrect(0.034, 0.034, w - 0.068, h - 0.068, 0.012, "yellow")
            f.text("LEVEL", w / 2, h - 0.075, 0.06, "black", "stencil", w * 0.7)
            f.text("1", w / 2, h * 0.38, 0.19, "black", "stencil", w * 0.5)
        elif sid == "sign_shaft_9":
            f.rect(0, 0, w, h, "black")
            f.rrect(0.014, 0.014, w - 0.028, h - 0.028, 0.02, "white")
            f.rrect(0.028, 0.028, w - 0.056, h - 0.056, 0.012, "black")
            f.text("SHAFT 9", w / 2, h * 0.64, 0.11, "white", "stencil", w * 0.82)
            f.text("DEPTH 214 m", w / 2, h * 0.30, 0.058, "yellow", "bold", w * 0.82)
        elif sid == "sign_gallery_a":
            f.rect(0, 0, w, h, "white")
            f.rrect(0.01, 0.01, w - 0.02, h - 0.02, 0.016, "blue")
            f.rrect(0.02, 0.02, w - 0.04, h - 0.04, 0.012, "white")
            f.text("GALLERY A", w / 2, h / 2, 0.085, "blue", "stencil", w * 0.86)
        elif sid == "sign_reactor":
            f.rect(0, 0, w, h, "yellow")
            f.rrect(0.02, 0.02, w - 0.04, h - 0.04, 0.02, "black")
            f.rrect(0.034, 0.034, w - 0.068, h - 0.068, 0.014, "yellow")
            trefoil(f, 0.125, h * 0.62, 0.15, "black", "yellow")
            f.text("RADIATION", w * 0.665, h * 0.74, 0.055, "black", "stencil", w * 0.44)
            f.text("AREA", w * 0.665, h * 0.60, 0.055, "black", "stencil", w * 0.44)
            f.rect(0.05, h * 0.40, w - 0.10, 0.008, "black")
            f.text("REACTOR LINE", w / 2, h * 0.28, 0.062, "black", "stencil", w * 0.86)
            f.text("NO ENTRY WITHOUT CLEARANCE", w / 2, h * 0.13, 0.028, "black", "bold", w * 0.86)
        elif sid == "sign_notice":
            f.rect(0, 0, w, h, "paper")
            f.rect(0.012, 0.012, w - 0.024, h - 0.024, "cream")
            f.rect(0.02, h - 0.075, w - 0.04, 0.05, "black")
            f.text("NOTICE", w / 2, h - 0.05, 0.034, "white", "stencil", w * 0.7)
            ys = h - 0.115
            for ln in ("STAFF ONLY BEYOND", "THE STATION GATE.", "", "ALL PERSONNEL SIGN", "IN AND OUT AT THE", "SHIFT OFFICE.", "", "NO LAMPS WITHOUT", "A BATTERY CHECK."):
                if ln:
                    f.text(ln, w / 2, ys, 0.02, "black", "bold", w * 0.86)
                ys -= 0.03
            f.text("MINE MANAGEMENT", w / 2, 0.035, 0.018, "darkred", "bold", w * 0.8)
        elif sid == "sign_wood_zogred":
            f.rect(0, 0, w, h, "wood")
            f.text("ZOGRED MINE", w / 2, h * 0.72, 0.12, "chalk", "stencil", w * 0.86)
            f.text("GALLERY 9 - EAST FACE", w / 2, h * 0.42, 0.058, "chalk", "bold", w * 0.82)
            f.text("OPENED 1974", w / 2, h * 0.20, 0.05, "chalk", "bold", w * 0.6)
        elif sid == "sign_work_closed":
            f.rect(0, 0, w, h, "white")
            hatch_stripes(f, 0.0, 0.0, w, 0.06, "red", "white", 14)
            hatch_stripes(f, 0.0, h - 0.06, w, 0.06, "red", "white", 14)
            f.text("WORK AREA", w / 2, 0.285, 0.075, "red", "stencil", w * 0.86)
            f.text("CLOSED", w / 2, 0.20, 0.09, "red", "stencil", w * 0.7)
            f.text("DO NOT PASS - ROCKFALL", w / 2, 0.115, 0.028, "black", "bold", w * 0.84)
        elif sid == "sign_caution_step":
            f.rect(0, 0, w, h, "yellow")
            f.rrect(0.02, 0.02, w - 0.04, h - 0.04, 0.02, "black")
            f.rrect(0.034, 0.034, w - 0.068, h - 0.068, 0.014, "yellow")
            tri_warn(f, w / 2, 0.30, 0.27, "yellow", "black")
            f.rect(w / 2 - 0.013, 0.285, 0.026, 0.08, "black")
            f.circle(w / 2, 0.255, 0.018, "black", 16)
            f.text("CAUTION", w / 2, 0.13, 0.06, "black", "stencil", w * 0.8)
            f.text("UNEVEN FLOOR", w / 2, 0.075, 0.034, "black", "bold", w * 0.8)
        elif sid == "sign_no_entry":
            f.rect(0, 0, w, h, "white")
            f.circle(w / 2, 0.225, 0.16, "red", 60)
            f.circle(w / 2, 0.225, 0.126, "white", 60)
            f.rrect(w / 2 - 0.1, 0.225 - 0.024, 0.2, 0.048, 0.008, "red")
            f.text("NO ENTRY", w / 2, 0.035, 0.03, "black", "bold", w * 0.7)
        elif sid == "sign_us_helmet":
            f.rect(0, 0, w, h, "white")
            f.rect(0.0, h - 0.11, w, 0.11, "orange")
            f.text("NOTICE", w / 2, h - 0.057, 0.065, "black", "bold", w * 0.5)
            f.circle(0.10, h * 0.40, 0.075, "blue", 40)
            helmet(f, 0.10, h * 0.40, 0.10, "white", "blue")
            f.text("EXPEDITION SITE", w * 0.63, h * 0.52, 0.04, "black", "bold", w * 0.58)
            f.text("HELMET AND TORCH", w * 0.63, h * 0.36, 0.036, "black", "bold", w * 0.58)
            f.text("MANDATORY - CHECK IN", w * 0.63, h * 0.20, 0.03, "black", "bold", w * 0.58)
        elif sid == "sign_energy_line":
            f.rect(0, 0, w, h, "black")
            f.rrect(0.012, 0.012, w - 0.024, h - 0.024, 0.016, "yellow")
            f.rrect(0.024, 0.024, w - 0.048, h - 0.048, 0.012, "black")
            lightning(f, 0.085, h / 2, 0.15, "yellow")
            f.text("ENERGY LINE", w * 0.60, h * 0.64, 0.07, "yellow", "stencil", w * 0.66)
            f.text("62 m  -  STAY ON THE WALKWAY", w * 0.60, h * 0.28, 0.03, "white", "bold", w * 0.66)
        elif sid == "sign_vent_clear":
            f.rect(0, 0, w, h, "black")
            hatch_stripes(f, 0.0, 0.0, w, 0.05, "yellow", "black", 16)
            hatch_stripes(f, 0.0, h - 0.05, w, 0.05, "yellow", "black", 16)
            f.rect(0.0, 0.05, w, h - 0.10, "yellow")
            f.rrect(0.025, 0.065, w - 0.05, h - 0.13, 0.012, "black")
            f.rrect(0.035, 0.075, w - 0.07, h - 0.15, 0.008, "yellow")
            f.text("VENTILATION", w / 2, h * 0.60, 0.065, "black", "stencil", w * 0.8)
            f.text("KEEP CLEAR", w / 2, h * 0.36, 0.05, "red", "stencil", w * 0.7)
        elif sid == "sign_no_smoking_hv":
            f.rect(0, 0, w, h, "white")
            f.rrect(0.014, 0.014, w - 0.028, h - 0.028, 0.02, "red")
            f.rrect(0.03, 0.03, w - 0.06, h - 0.06, 0.014, "white")
            cy = h - 0.15
            f.circle(w / 2, cy, 0.105, "red", 56)
            f.circle(w / 2, cy, 0.088, "white", 56)
            f.rect(w / 2 - 0.07, cy - 0.012, 0.11, 0.024, "black")
            f.rect(w / 2 + 0.045, cy - 0.012, 0.025, 0.024, "orange")
            f.line((w / 2 - 0.065, cy + 0.065), (w / 2 + 0.065, cy - 0.065), 0.02, "red")
            f.text("NO SMOKING", w / 2, 0.285, 0.044, "red", "stencil", w * 0.8)
            tri_warn(f, w / 2, 0.165, 0.17, "yellow", "black")
            lightning(f, w / 2, 0.155, 0.10, "black")
            f.text("HIGH VOLTAGE", w / 2, 0.055, 0.04, "black", "stencil", w * 0.8)
        elif sid == "sign_sealed":
            f.rect(0, 0, w, h, "white")
            hatch_stripes(f, 0.0, h - 0.07, w, 0.07, "red", "white", 22)
            hatch_stripes(f, 0.0, 0.0, w, 0.07, "red", "white", 22)
            f.rrect(0.02, 0.09, w - 0.04, h - 0.18, 0.014, "black")
            f.rrect(0.03, 0.10, w - 0.06, h - 0.20, 0.01, "red")
            f.text("ACCESS SEALED", w / 2, h * 0.66, 0.095, "white", "stencil", w * 0.84)
            f.rect(0.06, h * 0.50, w - 0.12, 0.006, "white")
            f.text("MDSC LAB - DO NOT OPEN", w / 2, h * 0.38, 0.042, "white", "bold", w * 0.84)
            f.text("SEALED BY ORDER - JULY 1992", w / 2, h * 0.27, 0.028, "white", "bold", w * 0.84)
        elif sid == "sign_biohazard":
            f.rect(0, 0, w, h, "yellow")
            f.rrect(0.02, 0.02, w - 0.04, h - 0.04, 0.02, "black")
            f.rrect(0.034, 0.034, w - 0.068, h - 0.068, 0.015, "yellow")
            cx, cy, R = w / 2, h * 0.60, 0.075
            f.circle(cx, cy, 0.155, "black", 56)
            f.circle(cx, cy, 0.143, "yellow", 56)
            for a in (90, 210, 330):
                f.circle(cx + R * math.cos(math.radians(a)), cy + R * math.sin(math.radians(a)), 0.075, "black", 40)
            for a in (90, 210, 330):
                f.circle(cx + R * math.cos(math.radians(a)), cy + R * math.sin(math.radians(a)), 0.050, "yellow", 40)
            f.circle(cx, cy, 0.035, "black", 24)
            f.text("CAUTION", w / 2, 0.205, 0.05, "black", "stencil", w * 0.8)
            f.text("BIOLOGICAL", w / 2, 0.145, 0.04, "black", "stencil", w * 0.8)
            f.text("HAZARD", w / 2, 0.095, 0.04, "black", "stencil", w * 0.8)
        elif sid == "sign_sector_closed":
            f.rect(0, 0, w, h, "darkred")
            f.rrect(0.012, 0.012, w - 0.024, h - 0.024, 0.016, "white")
            f.rrect(0.024, 0.024, w - 0.048, h - 0.048, 0.012, "red")
            f.text("СЕКТОР ЗАКРЫТ", w / 2, h * 0.62, 0.07, "white", "bold", w * 0.86)
            f.rect(0.06, h * 0.44, w - 0.12, 0.005, "white")
            f.text("SECTOR CLOSED BY ORDER", w / 2, h * 0.28, 0.03, "white", "bold", w * 0.82)
    # celle generiche: metallo e legno non hanno disegno (sono solo materiale)

def render_art(path):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 12
    sc.cycles.use_denoising = False
    sc.cycles.filter_width = 1.2
    sc.render.film_transparent = True
    sc.render.resolution_x = ATLAS
    sc.render.resolution_y = ATLAS
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.image_settings.color_depth = "8"
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    cam.ortho_scale = ATLAS / PPM
    co = bpy.data.objects.new("c", cam)
    bpy.context.scene.collection.objects.link(co)
    co.location = (ATLAS / PPM / 2, ATLAS / PPM / 2, 5.0)
    co.rotation_euler = (0, 0, 0)
    sc.camera = co
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    # nasconde l'arte per il resto del lavoro
    for o in list(ART_COL.objects):
        o.hide_render = True

# ====================================================================== geometria 3D
class Geo:
    """Mesh di un cartello: bmesh con un attributo intero per faccia: 0 = metallo generico, 1 = legno, 2 = carta (arte), 3 = fronte della lamiera."""
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.cl = self.bm.faces.layers.int.new("cell")

    def tag(self, faces, v):
        for f in faces:
            f[self.cl] = v

    def box(self, c, s, cell=0, bev=0.0012, rot=(0, 0, 0)):
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        R = Euler_m(rot)
        for v in r["verts"]:
            v.co = R @ Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
        fs = list(set(f for v in r["verts"] for f in v.link_faces))
        self.tag(fs, cell)
        if bev > 0:
            es = list(set(e for f in fs for e in f.edges))
            bmesh.ops.bevel(self.bm, geom=es, offset=bev, segments=2, affect="EDGES", clamp_overlap=True)
        return fs

    def cyl(self, c, rad, ln, axis="Z", seg=16, cell=0, rad2=None, bev=0.0006):
        r = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=seg, radius1=rad, radius2=rad if rad2 is None else rad2, depth=ln)
        M = {"X": Matrix.Rotation(math.pi / 2, 4, "Y"), "Y": Matrix.Rotation(-math.pi / 2, 4, "X"), "Z": Matrix.Identity(4)}[axis]
        for v in r["verts"]:
            v.co = M @ v.co + Vector(c)
        fs = list(set(f for v in r["verts"] for f in v.link_faces))
        self.tag(fs, cell)
        if bev > 0:
            es = list(set(e for f in fs for e in f.edges))
            bmesh.ops.bevel(self.bm, geom=es, offset=bev, segments=1, affect="EDGES", clamp_overlap=True)

    def torus(self, c, R, r, axis="Z", seg=20, rseg=8, cell=0, rot=(0, 0, 0)):
        bm = self.bm
        rings = []
        M = Euler_m(rot) @ {"X": Matrix.Rotation(math.pi / 2, 4, "Y"), "Y": Matrix.Rotation(-math.pi / 2, 4, "X"), "Z": Matrix.Identity(4)}[axis]
        for i in range(seg):
            a = 2 * math.pi * i / seg
            ring = []
            for j in range(rseg):
                b = 2 * math.pi * j / rseg
                p = Vector(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b)))
                ring.append(bm.verts.new(M @ p + Vector(c)))
            rings.append(ring)
        fs = []
        for i in range(seg):
            for j in range(rseg):
                fs.append(bm.faces.new((rings[i][j], rings[(i + 1) % seg][j], rings[(i + 1) % seg][(j + 1) % rseg], rings[i][(j + 1) % rseg])))
        bmesh.ops.recalc_face_normals(bm, faces=fs)
        self.tag(fs, cell)

    def screw(self, c, r=0.0085, cell=0):
        """vite a testa bombata con intaglio e rondella, rivolta verso -Y (fronte). c = punto sul piano della lamiera"""
        x, y, z = c
        self.cyl((x, y - 0.0012, z), r * 1.7, 0.0024, "Y", 10, cell, bev=0)                 # rondella
        # testa bombata
        prof = [(r, 0), (r * 0.92, 0.3 * r), (r * 0.6, 0.55 * r), (0, 0.62 * r)]
        seg = 8
        rings = []
        for rr, hh in prof:
            if rr == 0:
                rings.append([self.bm.verts.new((x, y - 0.0024 - hh, z))])
            else:
                rings.append([self.bm.verts.new((x + rr * math.cos(2 * math.pi * k / seg), y - 0.0024 - hh, z + rr * math.sin(2 * math.pi * k / seg))) for k in range(seg)])
        fs = []
        for a, b in zip(rings[:-1], rings[1:]):
            for k in range(seg):
                k2 = (k + 1) % seg
                if len(b) == 1:
                    fs.append(self.bm.faces.new((a[k], a[k2], b[0])))
                else:
                    fs.append(self.bm.faces.new((a[k], a[k2], b[k2], b[k])))
        bmesh.ops.recalc_face_normals(self.bm, faces=fs)
        self.tag(fs, cell)
        self.box((x, y - 0.0024 - 0.62 * r + 0.0006, z), (r * 1.7, 0.0014, r * 0.28), cell, 0.0002)    # intaglio (tacca scura = geometria in rilievo che "chiude" la fessura)

    def to_object(self, extra_name=""):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        return o

def Euler_m(rot):
    from mathutils import Euler
    return Euler(rot, "XYZ").to_matrix().to_4x4()

def rounded_rect_pts(w, h, r, n=6):
    pts = []
    for cx, cz, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90.0 * i / n)
            pts.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return pts

def plate(g, w, h, t=0.0035, r=0.02, lip=0.011, cz=0.0, bend=0.003):
    """lamiera smaltata: fronte a y=-t, retro chiuso a y=lip (il labbro piegato all'indietro poggia al muro), spigoli smussati"""
    bm = g.bm
    pts = rounded_rect_pts(w, h, r)
    k = bend
    sx = 1 + k / (w / 2)
    sz = 1 + k / (h / 2)
    vf = [bm.verts.new((p[0], -t, p[1] + cz)) for p in pts]
    ring2 = [bm.verts.new((p[0] * sx, -t + 0.0009, p[1] * sz + cz)) for p in pts]
    ring3 = [bm.verts.new((p[0] * sx, lip, p[1] * sz + cz)) for p in pts]
    n = len(pts)
    bm.faces.new(vf)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((vf[i], ring2[i], ring2[j], vf[j]))
        bm.faces.new((ring2[i], ring3[i], ring3[j], ring2[j]))
    bm.faces.new(ring3)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    es = [e for e in bm.edges if all(abs(v.co.y + t) < 1e-5 for v in e.verts)]
    bmesh.ops.bevel(bm, geom=es, offset=0.0016, segments=2, affect="EDGES", clamp_overlap=True)
    for f in bm.faces:
        if f.normal.y < -0.95 and all(abs(v.co.y + t) < 1e-4 for v in f.verts):
            f[g.cl] = 3

def holes_and_screws(g, w, h, positions, t=0.0035, cz=0.0, cell=0):
    """fori veri (bordo del foro come anello di facce) + viti con rondella"""
    for (x, z) in positions:
        g.screw((x, -t, z + cz), 0.0085, cell)

# ---------------------------------------------------------------- montaggi
def mount_wall(g, w, h):
    inset = 0.03
    pos = [(-w / 2 + inset, h / 2 - inset), (w / 2 - inset, h / 2 - inset), (-w / 2 + inset, -h / 2 + inset), (w / 2 - inset, -h / 2 + inset)]
    holes_and_screws(g, w, h, pos)
    # staffa di lamiera sul retro (angolari saldati) e piccola distanza dal muro
    for sx in (-1, 1):
        g.box((sx * (w / 2 - 0.05), 0.014, 0.0), (0.016, 0.02, h * 0.8), 0, 0.002)
    g.box((0.0, 0.014, h / 2 - 0.05), (w * 0.8, 0.02, 0.016), 0, 0.002)

def mount_hang(g, w, h):
    """cartello appeso a due catene: occhielli, anelli e maglie vere, staffa a gancio in alto"""
    for sx in (-1, 1):
        x = sx * (w / 2 - 0.06)
        g.torus((x, -0.0035, h / 2 + 0.006), 0.012, 0.0035, "Y", 14, 6, 0)           # occhiello sulla lamiera
        n = 7
        for i in range(n):
            z = h / 2 + 0.03 + i * 0.036
            if i % 2 == 0:
                g.torus((x, -0.0035, z), 0.014, 0.0028, "Y", 14, 6, 0)
            else:
                g.torus((x, -0.0035, z), 0.014, 0.0028, "X", 14, 6, 0)
        zt = h / 2 + 0.03 + n * 0.036
        g.torus((x, -0.0035, zt), 0.02, 0.004, "Y", 14, 6, 0)
    # barra di sostegno in alto
    zt = h / 2 + 0.03 + 7 * 0.036 + 0.02
    g.cyl((0.0, -0.0035, zt), 0.01, w + 0.1, "X", 12, 0)
    for sx in (-1, 1):
        g.box((sx * (w / 2 + 0.05), 0.02, zt), (0.02, 0.05, 0.05), 0, 0.003)

def mount_post(g, w, h):
    """cartello su palo: due fascette, palo tubolare con base saldata e quattro bulloni; il cartello e' a quota 1,05 (centro)"""
    zc = 0.0
    hp = 1.0 + h / 2
    base_z = -hp
    g.cyl((0.0, 0.032, base_z + (hp + h / 2 + 0.25) / 2), 0.021, hp + h / 2 + 0.25, "Z", 14, 0)
    g.cyl((0.0, 0.032, base_z + 0.012), 0.12, 0.024, "Z", 18, 0)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        g.cyl((0.085 * math.cos(a), 0.032 + 0.085 * math.sin(a), base_z + 0.03), 0.011, 0.014, "Z", 6, 0)
    for z in (h / 2 - 0.06, -h / 2 + 0.06):
        g.box((0.0, 0.016, z), (0.07, 0.034, 0.03), 0, 0.003)
        g.box((0.0, 0.032, z), (0.058, 0.07, 0.03), 0, 0.003)
    mount_wall_screws_only(g, w, h)

def mount_wall_screws_only(g, w, h):
    inset = 0.03
    pos = [(-w / 2 + inset, h / 2 - inset), (w / 2 - inset, h / 2 - inset), (-w / 2 + inset, -h / 2 + inset), (w / 2 - inset, -h / 2 + inset)]
    holes_and_screws(g, w, h, pos)

def mount_wood(g, w, h):
    """asse di legno fissato a due pali con chiodi grossi; scritta dipinta"""
    for sx in (-1, 1):
        g.box((sx * (w / 2 - 0.07), 0.04, -0.15), (0.08, 0.07, h + 0.6), 1, 0.006)
    g.box((0.0, 0.0, 0.0), (w, 0.03, h), 1, 0.004)
    for sx in (-1, 1):
        for sz in (-1, 1):
            g.cyl((sx * (w / 2 - 0.07), -0.0165, sz * (h / 2 - 0.07)), 0.009, 0.006, "Y", 8, 0)
    return

def mount_paper(g, w, h):
    """foglio plastificato su cartone: due strati e quattro strisce di nastro, puntine"""
    g.box((0.0, 0.0, 0.0), (w + 0.03, 0.006, h + 0.03), 1, 0.001)
    g.box((0.0, -0.0042, 0.0), (w, 0.0018, h), 2, 0.0004)
    for (x, z, ang) in ((-w / 2 + 0.01, h / 2 - 0.01, 0.6), (w / 2 - 0.01, h / 2 - 0.01, -0.6), (-w / 2 + 0.012, -h / 2 + 0.01, -0.6), (w / 2 - 0.01, -h / 2 + 0.012, 0.6)):
        g.box((x, -0.0056, z), (0.055, 0.0012, 0.02), 2, 0.0003, (0, ang, 0))
    for (x, z) in ((0.0, h / 2 - 0.02),):
        g.cyl((x, -0.0066, z), 0.007, 0.004, "Y", 8, 0)

def build_sign(sid, w, h, style):
    g = Geo(sid)
    if style == "wood":
        mount_wood(g, w, h)
    elif style == "paper":
        mount_paper(g, w, h)
    else:
        # lamiera con foro-viti: la fronte e' marcata cell=3
        plate(g, w, h, 0.0035, 0.02 if min(w, h) > 0.25 else 0.014, 0.011 if min(w, h) > 0.2 else 0.008)
        if style == "wall":
            mount_wall(g, w, h)
        elif style == "hang":
            holes_and_screws(g, w, h, [(-w / 2 + 0.03, 0), (w / 2 - 0.03, 0)])
            mount_hang(g, w, h)
        elif style == "post":
            mount_post(g, w, h)
    return g

# ---------------------------------------------------------------- UV: fronte -> cella del cartello; il resto -> metallo/legno
def assign_uv(g, ob, sid, w, h, style):
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    cl = bm.faces.layers.int.get("cell")
    uvl = bm.loops.layers.uv.verify()
    rx, ry, rw, rh = CELLS[sid]
    # estensione dell'oggetto per scalare metallo/legno senza ripetizioni
    bb = [v.co for v in bm.verts]
    mn = Vector((min(c.x for c in bb), min(c.y for c in bb), min(c.z for c in bb)))
    mx = Vector((max(c.x for c in bb), max(c.y for c in bb), max(c.z for c in bb)))
    ext = max((mx - mn).x, (mx - mn).y, (mx - mn).z, 0.3)
    for f in bm.faces:
        cell = f[cl] if cl else 0
        nrm = f.normal
        for lp in f.loops:
            co = lp.vert.co
            if cell == 3 or (cell == 2 and nrm.y < -0.9):
                u = (rx + (co.x + w / 2) / w * rw) / ATLAS
                v = 1.0 - (ry + (h / 2 - co.z) / h * rh) / ATLAS
                if style == "wood":
                    pass
            else:
                base = CELLS["_wood"] if cell == 1 else CELLS["_metal"]
                ax = max(range(3), key=lambda i: abs(nrm[i]))
                a, b = [(co.y, co.z), (co.x, co.z), (co.x, co.y)][ax]
                uu = 0.06 + 0.88 * ((a - mn[[1, 0, 0][ax]]) / ext)
                vv = 0.06 + 0.88 * ((b - mn[[2, 2, 1][ax]]) / ext)
                u = (base[0] + min(max(uu, 0.0), 1.0) * base[2]) / ATLAS
                v = 1.0 - (base[1] + (1.0 - min(max(vv, 0.0), 1.0)) * base[3]) / ATLAS
            lp[uvl].uv = (u, v)
    # il legno: fronte del cartello di legno usa la cella del cartello (testo dipinto) -> per lo stile "wood" le facce frontali piatte
    bm.to_mesh(me)
    bm.free()

def finalize_object(g, sid, w, h, style):
    ob = g.to_object()
    # fronte: per "wood" la faccia frontale dell'asse e' marcata 1 (legno); si ri-marca in base alla normale e alla posizione
    if style in ("wood", "paper"):
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        cl = bm.faces.layers.int.get("cell")
        for f in bm.faces:
            c = f.calc_center_median()
            if f.normal.y < -0.9 and abs(abs(c.x) - 0) < w / 2 and abs(c.z) < h / 2 + 0.001:
                if style == "wood" and abs(c.y + 0.015) < 0.0007:
                    f[cl] = 3
                if style == "paper" and abs(c.y + 0.0051) < 0.0009:
                    f[cl] = 3
        bm.to_mesh(ob.data)
        bm.free()
    # smussatura: normali morbide con spigoli vivi
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for e in bm.edges:
        e.smooth = True
        if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(40):
            e.smooth = False
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(ob.data)
    bm.free()
    assign_uv(g, ob, sid, w, h, style)
    ob.name = sid
    ob.data.name = sid
    return ob

# ====================================================================== materiale e bake
def build_atlas_material(art_path):
    """piano 2x2 con UV 0..1 e materiale a nodi: arte + usura; si cuociono colore, rugosita', metallo e normale"""
    me = bpy.data.meshes.new("bake_plane")
    bm = bmesh.new()
    vs = [bm.verts.new((0, 0, 0)), bm.verts.new((1, 0, 0)), bm.verts.new((1, 1, 0)), bm.verts.new((0, 1, 0))]
    f = bm.faces.new(vs)
    uvl = bm.loops.layers.uv.verify()
    for lp, uv in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        lp[uvl].uv = uv
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("bake_plane", me)
    bpy.context.scene.collection.objects.link(ob)
    mt = bpy.data.materials.new("atlas_bake")
    mt.use_nodes = True
    me.materials.append(mt)
    nt = mt.node_tree
    nt.nodes.clear()
    c = Ctx(nt, 0.0025)
    # coordinate dell'atlante: l'oggetto va da 0 a 1; scala per il rumore (1 unita' = 3,2 m a 640 px/m)
    tc = c.tc
    img = bpy.data.images.load(art_path)
    img.colorspace_settings.name = "sRGB"
    tex = N(nt, "ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Linear"
    tex.extension = "EXTEND"
    L(nt, tc.outputs["UV"], tex.inputs["Vector"])
    art_c = tex.outputs["Color"]
    art_a = tex.outputs["Alpha"]
    # rumori in "metri" (l'atlante e' ATLAS/PPM metri)
    S = ATLAS / PPM
    def nz(scale, detail=5, rough=0.55, stretch=(1, 1, 1)):
        return c.noise(scale * 1.0, detail, rough, 0.0, (S * stretch[0], S * stretch[1], S * stretch[2]))
    big = nz(2.2, 4, 0.55)                    # macchie grandi
    mid = nz(9.0, 5, 0.6)
    fine = nz(90.0, 4, 0.6)
    # usura: scrostature della vernice (chips) dove il rumore medio supera la soglia, piu' forti nelle macchie grandi
    chip_n = nz(26.0, 6, 0.62)
    chip = c.rng(c.addv(chip_n, c.mulv(big, 0.35), clamp=False), 0.80, 0.90, 0.0, 1.0)
    chip = c.mulv(chip, c.rng(big, 0.30, 0.65, 0.35, 1.0))
    # graffi sottili e lunghi
    scr1 = c.rng(nz(160.0, 2, 0.7, (1, 7, 1)), 0.66, 0.70, 0.0, 1.0)
    scr2 = c.rng(nz(140.0, 2, 0.7, (6, 1, 1)), 0.67, 0.71, 0.0, 1.0)
    scr = c.addv(c.mulv(scr1, 0.55), c.mulv(scr2, 0.45))
    # colate di ruggine dall'alto e sporco
    drip = c.rng(nz(40.0, 3, 0.6, (1.0, 0.04, 1.0)), 0.5, 0.8, 0.0, 1.0)
    dirt = c.mulv(c.rng(mid, 0.35, 0.7, 0.0, 1.0), 0.55)
    # colori di base di metallo (ruggine con grana) e legno
    rust_a = c.mixc(c.rng(mid, 0.3, 0.7, 0.0, 1.0), (0.16, 0.07, 0.035), (0.30, 0.13, 0.05))
    rust_b = c.mixc(c.rng(fine, 0.35, 0.65, 0.0, 0.7), rust_a, (0.10, 0.05, 0.03))
    steel = c.mixc(c.rng(mid, 0.35, 0.65, 0.0, 1.0), (0.17, 0.17, 0.18), (0.26, 0.26, 0.27))
    steel = c.mixc(c.rng(big, 0.4, 0.7, 0.0, 0.8), steel, rust_b)
    # legno: venature con onde stirate
    wv = nz(14.0, 5, 0.55, (0.15, 1.0, 1.0))
    wood = c.mixc(c.rng(wv, 0.3, 0.7, 0.0, 1.0), (0.22, 0.14, 0.07), (0.34, 0.22, 0.12))
    # dove NON c'e' arte (alpha ~0) c'e' il metallo/legno generico: celle metallo(0..512,0..512 px) e legno
    px = lambda v: v / ATLAS
    sepxyz = N(nt, "ShaderNodeSeparateXYZ")
    L(nt, tc.outputs["UV"], sepxyz.inputs["Vector"])
    # maschera "legno" = u tra 512 e 1024 px e v nella fascia alta [1-512/ATLAS, 1]
    def band(sock, a, b):
        r1 = c.rng(sock, a - 0.001, a, 0.0, 1.0)
        r2 = c.rng(sock, b, b + 0.001, 1.0, 0.0)
        return c.mulv(r1, r2)
    inwood = c.mulv(band(sepxyz.outputs["X"], px(512), px(1024)), band(sepxyz.outputs["Y"], 1.0 - px(512), 1.0))
    # vernice (colore dell'arte) con sbiadimento, sporco e usura
    # Albedo piu' scuro (smalto opaco, max ~0.45 lineare) e nero davvero nero (niente grigio di sbiadimento/sporco sul nero)
    art_d = c.mixc(0.5, art_c, (0.0, 0.0, 0.0))
    fade = c.rng(big, 0.3, 0.7, 0.0, 0.07)
    paint = c.mixc(fade, art_d, (0.20, 0.18, 0.15))
    paint = c.mixc(c.mulv(dirt, 0.5), paint, (0.025, 0.02, 0.014))
    paint = c.mixc(c.mulv(drip, 0.2), paint, (0.17, 0.08, 0.04))
    wear = c.addv(chip, c.mulv(scr, 0.45))
    wear = c.addv(wear, c.mulv(c.edge, 0.0))
    under = c.mixc(c.rng(mid, 0.4, 0.6, 0.0, 1.0), (0.20, 0.09, 0.04), (0.33, 0.15, 0.06))        # ruggine sotto la vernice
    col_art = c.mixc(wear, paint, under)
    col_metal = steel
    col_wood = c.mixc(c.mulv(dirt, 0.6), wood, (0.07, 0.05, 0.03))
    col = c.mixc(art_a, col_metal, col_art)
    col = c.mixc(inwood, col, col_wood)
    # rugosita': vernice 0.38 lucida, ruggine 0.85, acciaio 0.55; legno 0.8
    ro_paint = c.rng(fine, 0.3, 0.7, 0.62, 0.84)
    ro_metal = c.rng(mid, 0.3, 0.7, 0.68, 0.92)
    # rugosita' come colore grigio mixato (poi si legge il canale)
    def mixv(fac, a, b):
        m = N(nt, "ShaderNodeMix", data_type="FLOAT")
        if isinstance(fac, (int, float)): m.inputs[0].default_value = fac
        else: L(nt, fac, m.inputs[0])
        for i, x in ((2, a), (3, b)):
            if isinstance(x, (int, float)): m.inputs[i].default_value = x
            else: L(nt, x, m.inputs[i])
        return m.outputs[0]
    ro_art2 = mixv(c.rng(wear, 0.0, 0.5, 0.0, 1.0), ro_paint, 0.92)
    rough = mixv(art_a, ro_metal, ro_art2)
    rough = mixv(inwood, rough, 0.88)
    # metallo: acciaio nudo 0.75, ruggine 0.25, vernice 0 (le scrostature mostrano metallo grezzo)
    me_art = mixv(c.rng(wear, 0.3, 1.0, 0.0, 1.0), 0.0, 0.22)
    me_metal = c.rng(mid, 0.3, 0.7, 0.30, 0.60)
    metal = mixv(art_a, me_metal, me_art)
    metal = mixv(inwood, metal, 0.0)
    # altezza: vernice leggermente in rilievo sulle scrostature (gradino), pitting della ruggine, venature del legno
    h_paint = c.mulv(c.rng(wear, 0.0, 1.0, 1.0, 0.0), 0.5)
    h_pit = c.mulv(fine, 0.35)
    height = c.addv(c.mulv(art_a, h_paint), c.mulv(c.rng(art_a, 0.0, 1.0, 1.0, 0.0), h_pit), clamp=False)
    height = c.addv(height, c.mulv(wv, 0.0), clamp=False)
    return ob, {"atlas_bake": (nt, {"color": col, "rough": rough, "metal": metal, "height": height, "bump": 0.9})}

def bake_atlas(art_path):
    ob, mats = build_atlas_material(art_path)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = int(KV.get("samples", 24))
    sc.cycles.bake_type = "EMIT"
    imgs = {}
    for k, nc in (("COLOR", False), ("ROUGH", True), ("METAL", True), ("NORMAL", True)):
        im = _mk_img("atlas_" + k, ATLAS, (0.5, 0.5, 1.0) if k == "NORMAL" else (0, 0, 0), nc=nc)
        _bake_pass(ob, mats, k, im)
        imgs[k] = im
    return imgs, ob

def save_textures(imgs):
    os.makedirs(OUT, exist_ok=True)
    col = _px(imgs["COLOR"]).copy()
    rough = _px(imgs["ROUGH"])[..., 0]
    metal = _px(imgs["METAL"])[..., 0]
    # Smalto opaco e scuro per la torcia (albedo x0.65 in sRGB, rugosita' minima 0.70, metallo massimo 0.30): a torcia accesa i cartelli non devono bruciare
    col[..., :3] *= ALB_K
    rough = np.clip(rough, ROUGH_MIN, 1.0)
    metal = np.clip(metal, 0.0, METAL_MAX)
    nrm = _px(imgs["NORMAL"]).copy()
    nrm[..., 3] = 1.0
    orm = np.stack([np.ones_like(rough), np.clip(rough, 0, 1), np.clip(metal, 0, 1), np.ones_like(rough)], -1).astype(np.float32)
    def mk(n, arr, nc, fmt, ext):
        im = bpy.data.images.new(n, ATLAS, ATLAS, alpha=False)
        if nc:
            im.colorspace_settings.name = "Non-Color"
        im.pixels.foreach_set(arr.reshape(-1))
        im.update()
        im.file_format = fmt
        im.filepath_raw = os.path.join(OUT, n + ext)
        bpy.context.scene.render.image_settings.file_format = fmt
        bpy.context.scene.render.image_settings.quality = 92
        im.save()
        im.pack()
        return im
    return mk("gallery_signs_albedo", col, False, "JPEG", ".jpg"), mk("gallery_signs_orm", orm, True, "JPEG", ".jpg"), mk("gallery_signs_normal", nrm, True, "JPEG", ".jpg")

def final_material(alb, ormi, nmi):
    fm = bpy.data.materials.new("gallery_signs_pbr")
    fm.use_nodes = True
    nt = fm.node_tree
    nt.nodes.clear()
    ot = N(nt, "ShaderNodeOutputMaterial")
    bs = N(nt, "ShaderNodeBsdfPrincipled")
    L(nt, bs.outputs["BSDF"], ot.inputs["Surface"])
    t1 = N(nt, "ShaderNodeTexImage"); t1.image = alb
    L(nt, t1.outputs["Color"], bs.inputs["Base Color"])
    t2 = N(nt, "ShaderNodeTexImage"); t2.image = ormi
    sp = N(nt, "ShaderNodeSeparateColor")
    L(nt, t2.outputs["Color"], sp.inputs["Color"])
    L(nt, sp.outputs["Green"], bs.inputs["Roughness"])
    L(nt, sp.outputs["Blue"], bs.inputs["Metallic"])
    t3 = N(nt, "ShaderNodeTexImage"); t3.image = nmi
    nm = N(nt, "ShaderNodeNormalMap")
    L(nt, t3.outputs["Color"], nm.inputs["Color"])
    L(nt, nm.outputs["Normal"], bs.inputs["Normal"])
    return fm

# ====================================================================== principale
def main():
    clean_scene()
    os.makedirs(OUT, exist_ok=True)
    tmp = KV.get("tmp", os.path.join(OUT, "_work"))
    os.makedirs(tmp, exist_ok=True)
    draw_faces()
    art_path = os.path.join(tmp, "art.png")
    render_art(art_path)
    # oggetti 3D
    objs = []
    for sid, w, h, style in ACTIVE:
        g = build_sign(sid, w, h, style)
        ob = finalize_object(g, sid, w, h, style)
        objs.append((ob, w, h, style))
    imgs, bakeob = bake_atlas(art_path)
    alb, ormi, nmi = save_textures(imgs)
    fm = final_material(alb, ormi, nmi)
    bpy.data.objects.remove(bakeob)
    # disposizione per l'anteprima e l'export: ogni cartello e' un oggetto separato (stessa origine locale)
    x = 0.0
    for ob, w, h, style in objs:
        ob.data.materials.clear()
        ob.data.materials.append(fm)
        ob.location = (x, 0, 1.0 if style != "post" else 1.2)
        x += max(w, 0.6) + 0.25
        bpy.context.scene.collection.objects.link(ob) if ob.name not in bpy.context.scene.collection.objects else None
    # esporta (senza gli oggetti dell'arte)
    for o in list(ART_COL.objects):
        bpy.data.objects.remove(o)
    for o in list(bpy.context.scene.objects):
        o.select_set(o.type == "MESH" and o.name.startswith("sign_"))
    for ob, w, h, style in objs:
        ob.location = (0, 0, 0)
    out_glb = os.path.join(OUT, "gallery_signs.glb")
    # tutti gli oggetti nell'origine: Godot li separa per nome
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB", use_selection=True, export_apply=True, export_image_format="AUTO", export_jpeg_quality=92)
    print("GSIGNS esportato", out_glb, os.path.getsize(out_glb), "byte,", len(objs), "cartelli, triangoli:", sum(sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob, _, _, _ in objs))
    for ob, w, h, style in objs:
        print("GSIGNS tris", ob.name, sum(len(p.vertices) - 2 for p in ob.data.polygons))
    # anteprima: una riga di cartelli visti da -Y con luce, resa con Cycles
    if KV.get("preview", "1") == "1":
        preview(objs, os.path.join(tmp, "preview"))

def preview(objs, prefix):
    sc = bpy.context.scene
    cols = 6
    rows = (len(objs) + cols - 1) // cols
    for i, (ob, w, h, style) in enumerate(objs):
        r, cx = divmod(i, cols)
        ob.location = (cx * 1.2, 0, -r * 1.35 + 1.0)
    sun = bpy.data.lights.new("sun", "AREA")
    sun.energy = 1200
    sun.size = 8
    so = bpy.data.objects.new("sun", sun)
    sc.collection.objects.link(so)
    so.location = (3.0, -5.0, 3.5)
    so.rotation_euler = (math.radians(65), 0, math.radians(8))
    cam = bpy.data.cameras.new("pc")
    cam.type = "ORTHO"
    cam.ortho_scale = cols * 1.2
    co = bpy.data.objects.new("pc", cam)
    sc.collection.objects.link(co)
    co.location = ((cols - 1) * 0.6, -6.0, 1.0 - (rows - 1) * 0.675 - 0.2)
    co.rotation_euler = (math.radians(90), 0, 0)
    sc.camera = co
    sc.render.film_transparent = False
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.06, 0.06, 0.065, 1)
    sc.render.resolution_x = 1800
    sc.render.resolution_y = int(1800 * (rows * 1.35 + 0.3) / (cols * 1.2))
    sc.cycles.samples = 24
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    sc.render.filepath = prefix + ".png"
    bpy.ops.render.render(write_still=True)

main()
