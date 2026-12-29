"""PISTA H - volto/testa estratti dalla pista G (person.py righe 56-199), come funzione."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "pista_g"))
from gcommon import *
from head import *

def T(bm, v):
    bmesh.ops.translate(bm, vec=v, verts=bm.verts[:])

def _lips(bm):
    """labbra con volume e fessura sottile (la testa non ha piu' fori per occhi e bocca)"""
    for v in bm.verts:
        c = v.co
        if c.y > -0.05: continue
        ax = abs(c.x)
        zm = MZ + 6.0 * c.x * c.x
        w = max(0.0, 1.0 - (ax / 0.026) ** 2)
        dz = c.z - zm
        up = math.exp(-((dz - 0.0050) / 0.0042) ** 2) * w
        lo = math.exp(-((dz + 0.0060) / 0.0052) ** 2) * w
        pinch = math.exp(-(dz / 0.0011) ** 2) * w
        v.co.y += -0.0032 * up - 0.0038 * lo + 0.0020 * pinch
    bm.normal_update()


def build_face(P, q, HC, m_skin, m_body, m_eye, m_hair, m_brow, m_lid, m_lash, m_teeth, m_mouth, m_tongue, m_metal, m_glass):
    hq = q == "alta"
    bm = build_head(P, q, holes=False)
    _lips(bm)
    head_uv(bm)
    bvh = bvh_of(bm)
    hbm_local = bm
    # copia locale per shell/ray prima di traslare
    ob_parts = {}
    # ---- bulbi oculari, palpebre
    EC = {}
    E = MB("eyes", [m_eye]); LID = MB("lids", [m_lid, m_lash])
    for sg, nm in ((1, "L"), (-1, "R")):
        hh = bvh.ray_cast(Vector((sg * EYE, -0.3, EYE_Z)), Vector((0, 1, 0)), 1.0)
        ysk = hh[0].y if hh[0] is not None else -0.085
        EYEY = ysk + 0.0095
        c = Vector((sg * EYE, EYEY, EYE_Z)) + HC
        EC[nm] = c
        vs = E.ell(c, (0.0135, 0.0135, 0.0135), 0, us=32, vs=22, tag="eye_" + nm)
        # lid shell: calotta sopra
        lm = bmesh.new()
        bmesh.ops.create_uvsphere(lm, u_segments=28, v_segments=18, radius=1.0)
        kill = [v for v in lm.verts if v.co.z < 0.12 or v.co.y > 0.25]
        bmesh.ops.delete(lm, geom=kill, context="VERTS")
        for v in lm.verts: v.co = v.co * 0.0147 + c
        for f in lm.faces:
            f.material_index = 1 if all((v.co.z - c.z) < 0.0 * 0.0 - 0.0006 * 0 + 0.0147 * 0.12 + 0.0021 for v in f.verts) else 0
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
    cs = {"eye_L": EC["L"], "eye_R": EC["R"]}
    lay = E._lay(); tagof = {}
    for v in E.bm.verts: tagof[v.index] = E.tagnames[v[lay] - 1]
    E.bm.verts.index_update()
    for f in E.bm.faces:
        for l in f.loops:
            c = cs[tagof[l.vert.index]]; d = l.vert.co - c
            l[uvl].uv = (d.x / 0.0135 * 0.5 + 0.5, d.z / 0.0135 * 0.5 + 0.5)
    # ---- bocca interna
    M = MB("mouth", [m_mouth, m_teeth, m_tongue])      # vuoto: la bocca e' dipinta nella texture (niente buco)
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
    hb = decimate_bm(hb, 0.6 if hq else 0.4)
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
    return dict(H=H, E=E, LID=LID, M=M, ear=ear, BR=BR, HAIR=HAIR, GL=GL, glasses=glasses, bm=bm_t)
