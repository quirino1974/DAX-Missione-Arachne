"""PISTA G - persona (busto seduto) con rig completo di corpo, volto e bocca + clip riusabili, export glTF.
Uso: blender -b --python person.py -- who=sci|tech|doc q=alta|media out=DIR [preview=PREFIX]
Tre personaggi INVENTATI, stesso rig e stessa topologia. Nessun volto reale."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gcommon import *
from head import *
import anim

HC = Vector((0.0, -0.02, 0.685))      # centro testa (mondo)
DESK_Z = 0.10

COAT = {
    "sci": dict(coat=(0.84, 0.84, 0.81), inner=(0.46, 0.58, 0.74), tie=(0.10, 0.11, 0.20), build=1.0, coatrough=0.85),
    "tech": dict(coat=(0.20, 0.23, 0.25), inner=(0.88, 0.40, 0.08), tie=None, build=1.12, coatrough=0.55, modern=True),
    "doc": dict(coat=(0.80, 0.80, 0.76), inner=(0.36, 0.09, 0.13), tie=None, build=0.86, coatrough=0.85),
}


def T(bm, v):
    bmesh.ops.translate(bm, vec=v, verts=bm.verts[:])


def wsum(lst, name, w=1.0):
    lst.append((name, w))


def rigid(n, name):
    return [[(name, 1.0)] for _ in range(n)]


def build(who, q):
    P = CHARS[who]; C = COAT[who]; sc = bpy.context.scene
    hq = q == "alta"
    TS = 1024 if hq else 512
    objs = []
    # ---------------- materiali
    m_skin = mat("skin_head", tex=make_image("skin_head_" + who, skin_tex(P, TS)), rough=0.52)
    sk = np.array(P["skin"], np.float32)
    bs = np.ones((256, 256, 3), np.float32) * sk * 0.96 * (0.93 + 0.14 * vnoise(256, 256, 20, 20, 4, 2))[..., None]
    m_body = mat("skin_body", tex=make_image("skin_body_" + who, bs), rough=0.55)
    m_eye = mat("eye", tex=make_image("eye_" + who, eye_tex(P, 256)), rough=0.08)
    m_hair = mat("hair", tex=make_image("hair_" + who, hair_tex(P, TS // 2)), rough=0.6)
    m_brow = mat("brow", color=P["brow"], rough=0.7)
    m_lid = mat("lid", color=tuple(np.array(P["skin"]) * 0.92), rough=0.55)
    m_lash = mat("lash", color=(0.03, 0.02, 0.02), rough=0.6)
    m_teeth = mat("teeth", color=(0.80, 0.77, 0.68), rough=0.35)
    m_mouth = mat("mouth", color=(0.16, 0.035, 0.035), rough=0.6, double=True)
    m_tongue = mat("tongue", color=(0.55, 0.20, 0.20), rough=0.45)
    m_coat = mat("coat", tex=make_image("coat_" + who, cloth_tex(C["coat"], 512 if hq else 256, 0.05, 3)), rough=C["coatrough"])
    m_inner = mat("inner", tex=make_image("inner_" + who, cloth_tex(C["inner"], 256, 0.08, 5)), rough=0.9)
    MOD = bool(C.get("modern"))
    m_tie = mat("tie", color=C["tie"] or (0.07, 0.07, 0.08), rough=0.6)
    m_disp = mat("display", color=(0.2, 0.9, 0.5), rough=0.3, emit=(0.2, 0.9, 0.5, 2.0))
    m_orange = mat("orange", color=(0.90, 0.38, 0.06), rough=0.55)
    m_lens = mat("lens", color=(0.9, 0.95, 1.0), rough=0.1, emit=(0.85, 0.92, 1.0, 3.0))
    m_cap = mat("cap", tex=make_image("cap_" + who, cloth_tex((0.09, 0.10, 0.11), 256, 0.07, 9)), rough=0.8)
    m_metal = mat("metal", color=(0.55, 0.55, 0.57), rough=0.3, metal=1.0)
    m_glass = mat("glass", color=(0.8, 0.9, 0.95), rough=0.05, alpha=0.12, double=True)
    # ---------------- testa
    bm = build_head(P, q)
    head_uv(bm)
    bvh = bvh_of(bm)
    hbm_local = bm
    # copia locale per shell/ray prima di traslare
    ob_parts = {}
    # ---- bulbi oculari, palpebre
    E = MB("eyes", [m_eye]); LID = MB("lids", [m_lid, m_lash])
    for sg, nm in ((1, "L"), (-1, "R")):
        c = Vector((sg * EYE, EYE_Y, EYE_Z)) + HC
        vs = E.ell(c, (0.0135, 0.0135, 0.0135), 0, us=32, vs=22, tag="eye_" + nm)
        # lid shell: calotta sopra
        lm = bmesh.new()
        bmesh.ops.create_uvsphere(lm, u_segments=28, v_segments=18, radius=1.0)
        kill = [v for v in lm.verts if v.co.z < -0.18 or v.co.y > 0.25]
        bmesh.ops.delete(lm, geom=kill, context="VERTS")
        for v in lm.verts: v.co = v.co * 0.0147 + c
        for f in lm.faces:
            f.material_index = 1 if all((v.co.z - c.z) < 0.0 * 0.0 - 0.0006 * 0 + (-0.0131 * 0.18 + 0.0020) for v in f.verts) else 0
            f.smooth = True
        o = len(LID.bm.verts)
        idmap = {}
        for v in lm.verts: idmap[v.index] = LID.bm.verts.new(v.co)
        for f in lm.faces:
            nf = LID.bm.faces.new([idmap[v.index] for v in f.verts]); nf.material_index = f.material_index; nf.smooth = True
        LID.tagnames.append("lid_" + nm); lay = LID._lay()
        for v in idmap.values(): v[lay] = len(LID.tagnames)
        lm.free()
    # UV occhi (proiezione frontale per ciascun bulbo)
    uvl = E.bm.loops.layers.uv.verify()
    cs = {"eye_L": Vector((EYE, EYE_Y, EYE_Z)) + HC, "eye_R": Vector((-EYE, EYE_Y, EYE_Z)) + HC}
    lay = E._lay(); tagof = {}
    for v in E.bm.verts: tagof[v.index] = E.tagnames[v[lay] - 1]
    E.bm.verts.index_update()
    for f in E.bm.faces:
        for l in f.loops:
            c = cs[tagof[l.vert.index]]; d = l.vert.co - c
            l[uvl].uv = (d.x / 0.0135 * 0.5 + 0.5, d.z / 0.0135 * 0.5 + 0.5)
    # ---- bocca interna
    M = MB("mouth", [m_mouth, m_teeth, m_tongue])
    cav_c = Vector((0, -0.047, MZ + 0.0)) + HC
    up = M.ell(cav_c + Vector((0, 0, 0.002)), (0.021, 0.030, 0.014), 0, us=20, vs=12, tag="head")
    lo = M.ell(cav_c + Vector((0, 0, -0.002)), (0.021, 0.030, 0.014), 0, us=20, vs=12, tag="jaw")
    # taglia le meta' (tiene sopra/sotto)
    for v in up:
        pass
    tw = (0.0058, 0.0045, 0.0030)
    for i in range(-3, 4):
        xx = i * 0.0052; yy = -0.0645 + 0.020 * (xx / 0.02) ** 2 * 0.6 + 0.0
        M.box(Vector((xx, yy, MZ + 0.0015)) + HC, (0.0050, 0.0030, 0.0055), 1, rot=(0, 0, -xx * 8), bev=0.0007, tag="head")
        M.box(Vector((xx, yy + 0.001, MZ - 0.0045)) + HC, (0.0048, 0.0030, 0.0050), 1, rot=(0, 0, -xx * 8), bev=0.0007, tag="jaw")
    M.ell(Vector((0, -0.048, MZ - 0.0085)) + HC, (0.014, 0.024, 0.0055), 2, us=16, vs=10, tag="jaw")
    # ---- orecchie
    ear = MB("ears", [m_body])
    for sg in (1, -1):
        ear.ell(Vector((sg * 0.0765, 0.016, -0.012)) + HC, (0.0055, 0.0125, 0.0255), 0, rot=(0, 0, sg * 0.12), us=20, vs=14, tag="head")
        ear.ell(Vector((sg * 0.0705, 0.013, -0.012)) + HC, (0.0035, 0.0115, 0.020), 0, us=14, vs=10, tag="head")
    # ---- sopracciglia (strisce sulla pelle)
    BR = MB("brows", [m_brow])
    for sg, nm in ((1, "L"), (-1, "R")):
        pts = []; rad = []
        for k in range(9):
            t = k / 8
            x = 0.011 + t * 0.043
            z = 0.0305 + 0.011 * math.sin(t * PI * 0.8) - 0.004 * t + (0.0 if P["fem"] < 0.5 else 0.004 * math.sin(t * PI))
            if P["fem"] > 0.5: z += 0.001 + 0.003 * math.sin(t * PI * 0.9)
            h = bvh.ray_cast(Vector((sg * x, -0.3, z)), Vector((0, 1, 0)), 1.0)
            y = (h[0].y - 0.0008) if h[0] is not None else -0.09
            pts.append(Vector((sg * x, y, z)) + HC)
            rad.append((0.0040 - 0.0016 * t if P["fem"] < 0.5 else 0.0027 - 0.0010 * t) * (1.0 + 0.5 * (t < 0.2)))
        BR.sweep(pts, rad, 0, seg=6, squash=0.55, tag="brow_" + nm)
    # ---- capelli e baffi (gusci sulla testa)
    def hairmask(co):
        x, y, z = co.x, co.y, co.z
        ax = abs(x)
        front = 0.062 - 0.034 * float(smooth(0.025, 0.07, ax))
        back = -0.060
        k = float(smooth(-0.07, 0.01, y))
        hl = front * (1 - k) + back * k
        if ax > 0.058 and y > -0.045: hl = max(hl, 0.020 if P["hstyle"] != "bun" else 0.008)
        m = z - hl
        if P["hstyle"] == "horseshoe":
            m = min(m, 0.056 - z, (y + 0.030) * 0.8)
        if P["hstyle"] == "bun":
            m = z - (0.060 - 0.030 * float(smooth(0.03, 0.072, ax))) * (1 - k) - (-0.05) * k
            if ax > 0.058 and y > -0.045: m = min(m, z - 0.010)
        return m

    def hairthick(co, m):
        base = {"short": 0.0075, "horseshoe": 0.0085, "bun": 0.0075}[P["hstyle"]]
        lump = 0.0018 * math.sin(co.x * 90 + co.z * 70) * math.cos(co.y * 80)
        return base * min(max(m / 0.014, 0.12), 1.0) + lump * (m > 0.01)

    hb = shell_from(bm, lambda co: hairmask(co) + 0.0022 * math.sin(co.x * 210) * math.cos(co.z * 150 + 1) * (1 if P["hstyle"] != "bun" else 0.5), hairthick, "hair", m_hair)
    uv_cyl(hb, 1.0, 0.0)
    T(hb, HC)
    hb = decimate_bm(hb, 0.30 if hq else 0.22)
    HAIR = MB("hair", [m_hair]); HAIR.bm = hb
    if P["hstyle"] == "bun":
        HAIR.ell(Vector((0, 0.080, 0.050)) + HC, (0.036, 0.030, 0.036), 0, us=24, vs=16, tag="head")
        HAIR.ell(Vector((0, 0.062, 0.050)) + HC, (0.045, 0.030, 0.040), 0, us=24, vs=16, tag="head")
        uv_cyl(HAIR.bm, 1.0, 0.7)
    if P["mus"]:
        def mm(co):
            return 1.0 - ((co.x / 0.026) ** 2 + ((co.z + 0.0525) / 0.0068) ** 2) if co.y < -0.05 else -1
        def mt(co, m): return 0.0042 * min(max(m / 0.35, 0.1), 1.0)
        mb = shell_from(bm, mm, mt, "mus", m_hair)
        uv_cyl(mb, 4.0, 0.0)
        T(mb, HC)
        # unisce al mesh capelli
        idm = {}
        for v in mb.verts: idm[v.index] = HAIR.bm.verts.new(v.co)
        for f in mb.faces:
            try: HAIR.bm.faces.new([idm[v.index] for v in f.verts]).smooth = True
            except ValueError: pass
    # ---- copricapo moderno: cappellino, lampada frontale a LED, cuffia con microfono
    HG = MB("headgear", [m_cap, m_tie, m_lens, m_orange, m_metal])
    if MOD:
        def capmask(co):
            k = float(smooth(-0.08, 0.06, co.y))
            return co.z - (0.062 * (1 - k) + (-0.014) * k)
        def capthick(co, m): return 0.0105 * min(max(m / 0.012, 0.25), 1.0)
        cb = shell_from(bm, capmask, capthick, "cap", m_cap)
        uv_cyl(cb, 1.0, 0.0)
        cb = decimate_bm(cb, 0.25 if hq else 0.15)
        T(cb, HC)
        idm = {}
        for v in cb.verts: idm[v.index] = HG.bm.verts.new(v.co)
        for f in cb.faces:
            try: HG.bm.faces.new([idm[v.index] for v in f.verts]).smooth = True
            except ValueError: pass
        cb.free()
        # visiera curva
        rows = []
        nth = 26; nv = 6
        for i in range(nth + 1):
            th = math.radians(-78 + 156 * i / nth)
            r = []
            for j in range(nv + 1):
                v = j / nv
                L = 0.014 + 0.030 * math.cos(th) ** 1.5
                x = math.sin(th) * (0.084 + v * L); y = -math.cos(th) * (0.098 + v * L)
                z = 0.068 - 0.012 * v ** 1.2 - 0.008 * (1 - math.cos(th))
                r.append(Vector((x, y, z)) + HC)
            rows.append(r)
        for lay_off, mi in ((0.0, 0), (-0.0032, 0)):
            vv = [[HG.bm.verts.new(p_ + Vector((0, 0, lay_off))) for p_ in r] for r in rows]
            for i in range(nth):
                for j in range(nv):
                    f = HG.bm.faces.new((vv[i][j], vv[i + 1][j], vv[i + 1][j + 1], vv[i][j + 1]) if lay_off == 0 else (vv[i][j + 1], vv[i + 1][j + 1], vv[i + 1][j], vv[i][j])); f.material_index = mi; f.smooth = True
        HG.ell(Vector((0, 0, 0.122)) + HC, (0.010, 0.010, 0.007), 0, us=10, vs=6)
        # lampada frontale: fascia, cinghia sopra la testa, corpo con lente
        HG.sweep([Vector((math.sin(a) * 0.091, -math.cos(a) * 0.106 + 0.012 * (1 - math.cos(a)) * 0.0, 0.064 - 0.078 * float(smooth(0.2, 0.9, 0.5 - 0.5 * math.cos(a))))) + HC for a in np.linspace(0, 2 * PI, 36, endpoint=False)], 0.0085, 1, seg=8, closed=True, squash=0.35)
        HG.sweep([Vector(q) + HC for q in ((0, -0.088, 0.068), (0, -0.040, 0.112), (0, 0.030, 0.118), (0, 0.095, 0.060), (0, 0.108, 0.010))], 0.0065, 1, seg=6, squash=0.4)
        HG.box(Vector((0, -0.1035, 0.078)) + HC, (0.046, 0.022, 0.030), 1, rot=(-0.12, 0, 0), bev=0.006)
        HG.cyl(Vector((0, -0.1160, 0.0785)) + HC, Vector((0, -0.1085, 0.0785)) + HC, 0.0115, 0.0125, 2, seg=16)
        HG.box(Vector((0.0, -0.1135, 0.0445)) + HC, (0.020, 0.003, 0.006), 3, bev=0.001)
        HG.box(Vector((0, 0.108, 0.020)) + HC, (0.060, 0.030, 0.034), 1, bev=0.006)
        # cuffia con microfono ad asta
        for sg in (1, -1):
            HG.cyl(Vector((sg * 0.079, 0.012, -0.012)) + HC, Vector((sg * 0.098, 0.012, -0.012)) + HC, 0.030, 0.029, 1, seg=20)
            HG.cyl(Vector((sg * 0.076, 0.012, -0.012)) + HC, Vector((sg * 0.082, 0.012, -0.012)) + HC, 0.027, 0.027, 4, seg=20)
        HG.sweep([Vector(q) + HC for q in ((0.096, 0.012, -0.004), (0.090, 0.062, -0.008), (0.045, 0.108, -0.022), (-0.045, 0.108, -0.022), (-0.090, 0.062, -0.008), (-0.096, 0.012, -0.004))], 0.0050, 1, seg=6, squash=0.7)
        HG.sweep([Vector(q) + HC for q in ((0.098, 0.004, -0.030), (0.084, -0.030, -0.046), (0.060, -0.078, -0.058), (0.036, -0.103, -0.064))], 0.0024, 1, seg=6)
        HG.ell(Vector((0.034, -0.1045, -0.0645)) + HC, (0.0085, 0.0085, 0.0085), 1, us=12, vs=8)
    # ---- occhiali
    GL = MB("glasses", [m_metal, m_glass]); glasses = P["glasses"]
    if glasses:
        h0 = bvh.ray_cast(Vector((0, -0.3, -0.004)), Vector((0, 1, 0)), 1.0)
        yg = (h0[0].y if h0[0] else -0.095) - 0.009
        for sg in (1, -1):
            cx, cz = sg * 0.0335, 0.0035
            if glasses == "square": ww, hh, rr = 0.0215, 0.0165, 0.006
            else: ww, hh, rr = 0.0200, 0.0200, 0.0200
            ring = []
            n = 40
            for k in range(n):
                a = 2 * PI * k / n; ca, sa = math.cos(a), math.sin(a)
                if glasses == "round": ex, ez = ww * ca, hh * sa
                else:
                    e = 4.0; ex = ww * np.sign(ca) * abs(ca) ** (2 / e); ez = hh * np.sign(sa) * abs(sa) ** (2 / e)
                ring.append(Vector((cx + ex, yg, cz + ez)) + HC)
            GL.sweep(ring, 0.0013, 0, seg=6, closed=True, tag="head")
            vs = [GL.bm.verts.new(p * 0.985 + HC * 0.015 + Vector((0, 0, 0)) if False else p) for p in ring]
            f = GL.bm.faces.new(vs); f.material_index = 1
            tpts = [Vector((sg * (0.0335 + ww), yg + 0.001, 0.0045)) + HC, Vector((sg * 0.0770, -0.040, 0.0045)) + HC,
                    Vector((sg * 0.0785, 0.012, 0.0030)) + HC, Vector((sg * 0.0775, 0.036, -0.012)) + HC]
            GL.sweep(tpts, 0.0011, 0, seg=6, tag="head")
        br = [Vector((x, yg - 0.003 * (1 - (x / 0.014) ** 2) * 0 + (-0.003 * (1 - abs(x) / 0.014)), 0.0095 + 0.0035 * (1 - (x / 0.014) ** 2))) + HC for x in np.linspace(-0.013, 0.013, 9)]
        GL.sweep(br, 0.0012, 0, seg=6, tag="head")
    # ---- teste: mesh pelle (traslata)
    bm_t = bm
    T(bm_t, HC)
    H = MB("head", [m_skin]); H.bm = bm_t
    # ---------------- corpo
    bld = C["build"]
    BODY = MB("body_skin", [m_body])
    BODY.cyl((0, -0.006, 0.44), (0, -0.016, 0.61), 0.063 * (0.93 + 0.08 * bld), 0.058 * (0.93 + 0.08 * bld), 0, seg=24, tag="neck")
    # torso: coat
    sec = [(-0.04, 0.150, 0.105), (0.10, 0.160, 0.110), (0.26, 0.172, 0.115), (0.38, 0.184, 0.115), (0.45, 0.180, 0.108), (0.485, 0.140, 0.092), (0.507, 0.100, 0.078), (0.522, 0.074, 0.066)]
    def sections(pad, scale=1.0):
        zs = np.linspace(sec[0][0], sec[-1][0], 36)
        a = np.array(sec)
        hw = np.interp(zs, a[:, 0], a[:, 1]); hd = np.interp(zs, a[:, 0], a[:, 2])
        k = np.ones(5) / 5
        hw = np.convolve(np.pad(hw, 2, mode="edge"), k, "valid"); hd = np.convolve(np.pad(hd, 2, mode="edge"), k, "valid")
        return [(float(z), float(w * bld * scale + pad), float(d * (0.9 + 0.1 * bld) + pad), 0.0, -0.004 if z > 0.3 else 0.0) for z, w, d in zip(zs, hw, hd)]
    CO = MB("coat", [m_coat, m_inner, m_tie, m_metal, m_disp, m_orange])
    vs, rings = CO.loft(sections(0.013), 0, n=96, expo=2.6, tag="torso")
    vsi, ri = CO.loft(sections(0.004, 0.99), 1, n=64, expo=2.6, tag="torso")
    # apertura a V sul davanti del camice/giacca
    CO.bm.verts.index_update(); CO.bm.faces.ensure_lookup_table()
    vkill = []
    vtop = 0.30 if not MOD else 9.0
    for f in CO.bm.faces:
        if f.material_index != 0: continue
        c = f.calc_center_median()
        if c.y < -0.02 and c.z > vtop and abs(c.x) < 0.012 + (c.z - vtop) * 0.50: vkill.append(f)
    bmesh.ops.delete(CO.bm, geom=vkill, context="FACES")
    # colletto camicia + cravatta
    CO.sweep([Vector((0.066 * math.cos(a), -0.012 + 0.062 * math.sin(a), 0.510)) for a in np.linspace(0, 2 * PI, 28, endpoint=False)], 0.011, 1, seg=8, closed=True, squash=1.6, tag="torso")
    if C["tie"] is not None:
        CO.sweep([Vector((0, -0.092, 0.500)), Vector((0, -0.100, 0.40)), Vector((0, -0.108, 0.30)), Vector((0, -0.110, 0.21))], [0.021, 0.020, 0.026, 0.019], 2, seg=6, squash=0.14, tag="torso")
    # bavero: due fasce lungo il bordo del V
    for sg in ((1, -1) if not MOD else ()):
        p = []
        bvc = bvh_of(CO.bm)
        for k in range(8):
            t = k / 7; z = 0.512 - t * (0.512 - vtop - 0.01)
            x = sg * (0.012 + (z - vtop) * 0.50 + 0.004)
            h = bvc.ray_cast(Vector((x, -0.5, z)), Vector((0, 1, 0)), 1.0)
            y = (h[0].y - 0.006) if h[0] else -0.12
            p.append(Vector((x, y, z)))
        CO.sweep(p, [0.014, 0.017, 0.019, 0.019, 0.018, 0.016, 0.013, 0.009], 0, seg=8, squash=0.40, tag="torso")
    # cuciture/bottoni (solo per gradire)
    for k in range(3):
        z = 0.24 - 0.07 * k
        if C["tie"] is not None or who == "doc":
            for sg in (1, -1): pass
    if MOD:
        bvc = bvh_of(CO.bm)
        def fy(x, z, off=0.0):
            h = bvc.ray_cast(Vector((x, -0.5, z)), Vector((0, 1, 0)), 1.0)
            return (h[0].y - off) if h[0] else -0.12
        # colletto alto da softshell con fodera arancione, cerniera, tasche
        CO.sweep([Vector((0.070 * math.cos(a), -0.012 + 0.066 * math.sin(a), 0.528)) for a in np.linspace(0, 2 * PI, 32, endpoint=False)], 0.016, 0, seg=10, closed=True, squash=1.5, tag="torso")
        CO.sweep([Vector((0.062 * math.cos(a), -0.012 + 0.058 * math.sin(a), 0.548)) for a in np.linspace(0, 2 * PI, 32, endpoint=False)], 0.0075, 5, seg=8, closed=True, squash=1.0, tag="torso")
        CO.sweep([Vector((0.0, fy(0.0, z, 0.003), z)) for z in np.linspace(0.54, 0.02, 14)], 0.0035, 3, seg=6, tag="torso")
        CO.box((0.0, fy(0.0, 0.53, 0.010), 0.53), (0.014, 0.010, 0.026), 3, bev=0.002, tag="torso")
        for sg in (1, -1):
            for zc in (0.36,):
                xc = sg * 0.095
                CO.box((xc, fy(xc, zc, 0.0) - 0.002, zc), (0.075, 0.012, 0.060), 0, rot=(0, 0, 0), bev=0.004, tag="torso")
                CO.sweep([Vector((xc - sg * 0.034, fy(xc, zc + 0.026, 0.0) - 0.009, zc + 0.026)), Vector((xc + sg * 0.034, fy(xc, zc + 0.026, 0.0) - 0.009, zc + 0.026))], 0.0028, 3, seg=6, tag="torso")
            # tracolla dello zaino
            sp = []
            for (x, z) in ((0.072, 0.520), (0.098, 0.478), (0.108, 0.40), (0.112, 0.30), (0.122, 0.20), (0.140, 0.10)):
                sp.append(Vector((sg * x, fy(sg * x, min(z, 0.48), 0.0) - 0.0045 if z < 0.5 else -0.02, z)))
            CO.sweep(sp, 0.0055, 2, seg=8, squash=4.6, tag="torso")
        # fascia sternale con fibbia, radio digitale sul petto con antenna
        CO.sweep([Vector((x, fy(x, 0.385, 0.0) - 0.011, 0.385)) for x in np.linspace(-0.105, 0.105, 9)], 0.0042, 2, seg=6, squash=3.8, tag="torso")
        CO.box((0.0, fy(0.0, 0.385, 0.0) - 0.014, 0.385), (0.026, 0.008, 0.020), 3, bev=0.002, tag="torso")
        rx, rz = 0.104, 0.255
        CO.box((rx, fy(rx, rz, 0.0) - 0.020, rz), (0.056, 0.034, 0.108), 2, bev=0.006, tag="torso")
        CO.box((rx, fy(rx, rz, 0.0) - 0.0385, rz + 0.026), (0.040, 0.004, 0.024), 4, bev=0.001, tag="torso")
        for k in range(3): CO.box((rx - 0.014 + k * 0.014, fy(rx, rz, 0.0) - 0.0385, rz - 0.012), (0.009, 0.004, 0.009), 3, bev=0.001, tag="torso")
        CO.sweep([Vector((rx + 0.016, fy(rx, rz, 0.0) - 0.02, rz + 0.054)), Vector((rx + 0.020, fy(rx, rz, 0.0) - 0.02, rz + 0.20))], [0.0045, 0.0028], 2, seg=6, tag="torso")
        CO.cyl((rx - 0.016, fy(rx, rz, 0.0) - 0.02, rz + 0.054), (rx - 0.016, fy(rx, rz, 0.0) - 0.02, rz + 0.070), 0.007, 0.007, 3, seg=10, tag="torso")
        # zaino dietro le spalle (spunta sopra le spalle), con fascia arancione
        CO.box((0.0, 0.118, 0.34), (0.36, 0.15, 0.54), 2, bev=0.035, tag="torso")
        CO.box((0.0, 0.120, 0.50), (0.37, 0.152, 0.025), 5, bev=0.006, tag="torso")
        CO.box((0.0, 0.197, 0.30), (0.20, 0.015, 0.22), 0, bev=0.01, tag="torso")
    # maniche + spalle
    ARM = {}
    for sg, nm in ((1, "L"), (-1, "R")):
        S0 = Vector((sg * 0.168, 0.0, 0.462)); E0 = Vector((sg * 0.205, 0.0, 0.150)); W0 = Vector((sg * 0.130, -0.270, 0.125))
        ARM[nm] = (S0, E0, W0)
        ra = 0.050 * (0.88 + 0.12 * bld)
        path = [S0 + (E0 - S0) * t for t in np.linspace(-0.12, 1.0, 7)]
        path += [E0 + (W0 - E0) * t for t in np.linspace(0.10, 0.93, 6)]
        rads = [ra * 1.02, ra, ra * 0.97, ra * 0.93, ra * 0.88, ra * 0.84, ra * 0.82, ra * 0.82, ra * 0.78, ra * 0.72, ra * 0.68, ra * 0.64, ra * 0.64]
        for i in range(len(path)): path[i] = Vector(path[i])
        CO.sweep(path, rads, 0, seg=16, tag="arm_" + nm, caps=False)
        CO.ell(S0 + Vector((-sg * 0.01, 0, 0)), (ra * 1.12, ra * 1.12, ra * 1.12), 0, us=20, vs=14, tag="arm_" + nm)
        # polsino
        end = E0 + (W0 - E0) * 0.93
        BODY.cyl(W0 + (W0 - E0).normalized() * 0.002 - (W0 - E0).normalized() * 0.03, W0 + (W0 - E0).normalized() * 0.03, 0.030, 0.027, 0, seg=14, tag="hand_" + nm)
    # ---------------- mani (rigide per falange)
    hand_bones = {}
    HD = MB("hands", [m_body])
    FING = [("idx", 0.030, (0.040, 0.025, 0.021), 0.0090), ("mid", 0.010, (0.045, 0.028, 0.023), 0.0093),
            ("rng", -0.010, (0.040, 0.026, 0.021), 0.0087), ("pnk", -0.029, (0.032, 0.020, 0.017), 0.0075)]
    for sg, nm in ((1, "L"), (-1, "R")):
        S0, E0, W0 = ARM[nm]
        fdir = Vector((W0.x - E0.x, W0.y - E0.y, 0.0)).normalized()
        lat = Vector((-sg * fdir.y * -1 if False else 0, 0, 0))
        lat = Vector((-fdir.y, fdir.x, 0.0)) * (1 if sg > 0 else 1)
        # lateral verso il centro (thumb side)
        toc = Vector((-sg, 0, 0))
        if lat.dot(toc) < 0: lat = -lat
        Wh = Vector((W0.x, W0.y, 0.121)) + fdir * 0.0
        z0 = 0.115

        def lp(a, l, h=0.0): return Vector((Wh.x, Wh.y, 0)) + fdir * a + lat * l + Vector((0, 0, z0 + h))
        HD.box(lp(0.046, 0.0, 0.003), (0.094, 0.084, 0.026), 0, bev=0.009, tag="hand_" + nm)
        HD.cyl(lp(-0.004, 0, 0.012), lp(0.012, 0, 0.0), 0.027, 0.030, 0, seg=14, tag="hand_" + nm)
        hand_bones[nm] = {"hand": (Vector((Wh.x, Wh.y, 0.124)), lp(0.092, 0, 0.0))}
        for fn, lo, lens, fr in FING:
            a = 0.094; cur = lp(a, lo, 0.0)
            curz = cur.z
            names = []
            for si, ln in enumerate(lens):
                nxt = cur + fdir * ln
                r1 = fr * (1.0 - 0.10 * si); r2 = fr * (0.98 - 0.10 * si)
                HD.cyl(cur, nxt, r1, r2, 0, seg=10, tag=f"{fn}_{si + 1}_{nm}")
                HD.ell(nxt, (r2, r2, r2), 0, us=10, vs=8, tag=f"{fn}_{si + 1}_{nm}")
                hand_bones[nm][f"{fn}_{si + 1}"] = (cur.copy(), nxt.copy())
                cur = nxt
        # pollice
        a0 = lp(0.034, 0.040, -0.006)
        td = (fdir * 0.86 + lat * 0.50).normalized()
        td = Vector((td.x, td.y, -0.15)).normalized()
        cur = a0
        for si, ln in enumerate((0.034, 0.032, 0.026)):
            nxt = cur + td * ln; r1 = 0.0105 - 0.0012 * si
            HD.cyl(cur, nxt, r1, r1 - 0.0008, 0, seg=10, tag=f"thm_{si + 1}_{nm}")
            HD.ell(nxt, (r1 - 0.0008,) * 3, 0, us=10, vs=8, tag=f"thm_{si + 1}_{nm}")
            hand_bones[nm][f"thm_{si + 1}"] = (cur.copy(), nxt.copy())
            cur = nxt
    # ---------------- armatura
    arm = bpy.data.armatures.new("rig_" + who); ao = bpy.data.objects.new("rig_" + who, arm)
    sc.collection.objects.link(ao)
    bpy.context.view_layer.objects.active = ao; ao.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    BONES = {}

    def bone(name, par, h, t, roll=0.0):
        b = arm.edit_bones.new(name); b.head = h; b.tail = t; b.roll = roll
        if par: b.parent = arm.edit_bones[par]
        BONES[name] = (Vector(h), Vector(t))
        return b
    bone("root", None, (0, 0, -0.10), (0, 0, 0.0))
    bone("spine", "root", (0, 0, 0.0), (0, 0, 0.17))
    bone("chest", "spine", (0, 0, 0.17), (0, 0, 0.40))
    bone("neck", "chest", (0, -0.006, 0.44), (0, -0.014, 0.55))
    bone("head", "neck", (0, -0.014, 0.55), (0, -0.02, 0.83))
    jh = Vector((0, 0.005, 0.655))
    bone("jaw", "head", jh, (0, -0.075, 0.580))
    for sg, nm in ((1, "L"), (-1, "R")):
        c = Vector((sg * EYE, EYE_Y, EYE_Z)) + HC
        bone("eye_" + nm, "head", c, c + Vector((0, -0.02, 0)))
        bone("lid_" + nm, "head", c, c + Vector((0, 0, 0.016)))
        bone("brow_" + nm, "head", Vector((sg * 0.030, -0.082, 0.032)) + HC, Vector((sg * 0.030, -0.082, 0.040)) + HC)
        bone("mouthc_" + nm, "head", Vector((sg * 0.024, -0.078, MZ + 0.004)) + HC, Vector((sg * 0.024, -0.088, MZ + 0.004)) + HC)
        bone("clav_" + nm, "chest", (sg * 0.03, -0.01, 0.470), (sg * 0.168, 0.0, 0.462))
        S0, E0, W0 = ARM[nm]
        bone("upperarm_" + nm, "clav_" + nm, S0, E0)
        bone("forearm_" + nm, "upperarm_" + nm, E0, W0)
        hb = hand_bones[nm]
        bone("hand_" + nm, "forearm_" + nm, hb["hand"][0], hb["hand"][1])
        for k, (h, t) in hb.items():
            if k == "hand": continue
            fn, si = k.rsplit("_", 1)
            par = "hand_" + nm if si == "1" else f"{fn}_{int(si) - 1}_{nm}"
            bone(f"{k}_{nm}", par, h, t)
    bpy.ops.object.mode_set(mode="OBJECT")
    # ---------------- oggetti + pesi
    def mk(mb, weights_fn, name=None):
        ob = mb.finish(smooth_all=False)
        if name: ob.name = name
        n = len(ob.data.vertices)
        w = weights_fn(ob, mb)
        apply_weights(ob, w)
        ob.parent = ao
        md = ob.modifiers.new("Armature", "ARMATURE"); md.object = ao
        objs.append(ob); return ob

    def rigid_by_tag(ob, mb):
        w = [[("head", 1.0)] for _ in ob.data.vertices]
        for t, idx in mb.tag_idx.items():
            for i in idx: w[i] = [(t, 1.0)]
        return w
    # testa: pesi mascella/angoli/head
    H.bm.verts.index_update()
    Hob = H.finish(smooth_all=True)
    Hob.name = "head"
    co = np.array([v.co[:] for v in Hob.data.vertices]) - np.array(HC[:])
    wh = []
    for p in co:
        x, y, z = p
        zb = zm_at(x) + 0.001 + 0.040 * float(smooth(0.032, 0.074, abs(x)))
        wj = float(smooth(zb + 0.0025, zb - 0.0035, z)) * (1 - float(smooth(0.0, 0.05, y)))
        if abs(x) < 0.0235 and abs(z - zm_at(x)) < 0.012 and y < -0.05:
            wj = 1.0 if z < zm_at(x) else 0.0
        out = []
        for sg, nm in ((1, "L"), (-1, "R")):
            d = math.hypot(x - sg * 0.025, z - (MZ + 0.004)) if y < -0.05 else 9
            wc = math.exp(-(d / 0.011) ** 2) * 0.9 * (x * sg > 0)
            if wc > 0.02: out.append(("mouthc_" + nm, wc))
        rest = 1.0 - sum(w for _, w in out)
        if wj > 0.01: out.append(("jaw", wj * rest))
        out.append(("head", (1 - wj) * rest))
        wh.append(out)
    apply_weights(Hob, wh); Hob.parent = ao
    md = Hob.modifiers.new("Armature", "ARMATURE"); md.object = ao; objs.append(Hob)
    mk(E, rigid_by_tag, "eyes"); mk(LID, rigid_by_tag, "lids"); mk(BR, rigid_by_tag, "brows"); mk(ear, rigid_by_tag, "ears")
    mk(M, rigid_by_tag, "mouth_in"); mk(HAIR, rigid_by_tag, "hair")
    if glasses: mk(GL, rigid_by_tag, "glasses")
    if MOD: mk(HG, rigid_by_tag, "headgear")
    # corpo: neck/hand cuffs
    def body_w(ob, mb):
        P_ = np.array([v.co[:] for v in ob.data.vertices])
        w = envelope(P_, [("neck", (0, -0.006, 0.44), (0, -0.014, 0.55)), ("head", (0, -0.014, 0.55), (0, -0.02, 0.77)), ("chest", (0, 0, 0.17), (0, 0, 0.44))], 3)
        for t, idx in mb.tag_idx.items():
            if t.startswith("hand_"):
                for i in idx: w[i] = [(t, 0.85), ("forearm_" + t[-1], 0.15)]
        return w
    mk(BODY, body_w, "body_skin")
    segs = [("spine", (0, 0, 0.0), (0, 0, 0.17)), ("chest", (0, 0, 0.17), (0, 0, 0.42)), ("neck", (0, -0.006, 0.44), (0, -0.014, 0.55))]
    for sg, nm in ((1, "L"), (-1, "R")):
        S0, E0, W0 = ARM[nm]
        segs += [("clav_" + nm, (sg * 0.03, -0.01, 0.470), (sg * 0.168, 0, 0.462)), ("upperarm_" + nm, tuple(S0), tuple(E0)), ("forearm_" + nm, tuple(E0), tuple(W0))]

    def coat_w(ob, mb):
        P_ = np.array([v.co[:] for v in ob.data.vertices])
        w = envelope(P_, segs, 3.0, keep=4)
        # parti del torso lontane dalle braccia: solo spina
        return w
    mk(CO, coat_w, "clothes")
    def hand_w(ob, mb):
        w = [[("hand_L", 1.0)] for _ in ob.data.vertices]
        for t, idx in mb.tag_idx.items():
            for i in idx: w[i] = [(t, 1.0)] if not t.startswith("hand_") else [(t, 1.0)]
        return w
    mk(HD, hand_w, "hands")
    # smooth shading per tutti
    for o in objs:
        o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    return ao, objs, hand_bones


def main():
    kv = args(); who = kv.get("who", "tech"); q = kv.get("q", "alta")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.fps = 12
    ao, objs, hb = build(who, q)
    anim.make_clips(ao, who)
    outdir = kv.get("out", ".")
    os.makedirs(outdir, exist_ok=True)
    if kv.get("preview"):
        preview(ao, kv["preview"], int(kv.get("pf", 12)), kv.get("act", "talk_calm"))
    if kv.get("export", "1") == "1":
        name = f"person_{who}" + ("" if q == "alta" else "_med")
        path = os.path.join(outdir, name + ".glb")
        for a in bpy.data.actions: a.use_fake_user = True
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=False, export_animations=True,
                                  export_animation_mode="ACTIONS", export_image_format="JPEG", export_jpeg_quality=86,
                                  export_apply=False, export_yup=True, export_skins=True, export_optimize_animation_size=True)
        print("PISTA_G esportato", path, os.path.getsize(path), "byte")


def preview(ao, prefix, frame, act):
    sc = bpy.context.scene
    ao.animation_data.action = bpy.data.actions[act]
    sc.frame_set(frame)
    if os.environ.get("JAW"):
        pb = ao.pose.bones["jaw"]; pb.rotation_mode = "QUATERNION"; Bq = ao.data.bones["jaw"].matrix_local.to_3x3().to_quaternion()
        pb.rotation_quaternion = Bq.inverted() @ Quaternion((1, 0, 0), float(os.environ["JAW"])) @ Bq
        bpy.context.view_layer.update()
    sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.device = "CPU"
    sc.render.resolution_x, sc.render.resolution_y = 640, 480
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    for loc, e in (((0.6, -1.0, 1.2), 90), ((-0.8, -0.8, 0.8), 25)):
        ld = bpy.data.lights.new("l", "AREA"); ld.energy = e; ld.size = 0.6
        lo = bpy.data.objects.new("l", ld); lo.location = loc; sc.collection.objects.link(lo)
        lo.rotation_euler = (Vector((0, 0, 0.7)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam = bpy.data.cameras.new("c"); cam.lens = 70; cam.clip_start = 0.05
    co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
    for nm, loc, tgt in (("bust", (0, -1.4, 0.62), (0, 0, 0.62)), ("face", (0.15, -0.8, 0.72), (0, 0, 0.72)), ("mouth", (0.0, -0.40, 0.65), (0, -0.05, 0.65)), ("side", (1.2, -0.7, 0.55), (0, 0, 0.5))):
        co.location = loc; co.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = f"{prefix}_{nm}.png"; bpy.ops.render.render(write_still=True)


main()
