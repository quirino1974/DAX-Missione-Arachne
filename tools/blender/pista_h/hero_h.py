"""PISTA H - EROE (Dax) di OGGI, corpo intero, rig + animazioni, texture PBR procedurali. Un solo modello per il gioco e per il riflesso.
Uso: blender -b --python hero_h.py -- q=alta|media out=DIR [preview=PREFIX] [anims=1]
Convenzione: Z su, personaggio verso -Y (in Godot, dopo glTF, +Z). Origine ai piedi. Sinistra del personaggio = +X (nome _L), destra = -X (_R).
Bone: root, hips, spine, chest, neck, head, jaw, eye_*, lid_*, brow_*, clav_*, upperarm_*, forearm_*, hand_*, dita (idx|mid|rng|pnk _1.._3, thm_1.._3), thigh_*, shin_*, foot_*, toe_*, weapon (figlio di hand_R: attacco arma).
Torcia a spalla destra: materiale 'torch_lens' (emissione), centro lente in TORCH_POS."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hlib import *
from hface import build_face, T
import head as HD
from head import skin_tex, eye_tex, hair_tex

FPS = 24
LEGACY = os.environ.get("HERO_LEGACY") == "1"
HC = Vector((0.0, -0.02, 1.665))
TORCH_POS = Vector((-0.185, -0.165, 1.505))     # lente (destra del personaggio = -X)
DAX = dict(fem=0.0, age=0.42, skin=(0.76, 0.55, 0.43), hair=(0.11, 0.08, 0.06), hstyle="short", mus=False, beard=0.0,
           stubble=0.8, glasses=None, iris=(0.27, 0.17, 0.09), jaw=1.1, brow=(0.10, 0.075, 0.055), lip=(0.55, 0.30, 0.27))
SG = {"L": 1, "R": -1}


def face_paint(img, P):
    """bocca (fessura scura, denti appena visibili, labbra piu' piene) e barba di tre giorni sopra la texture pelle di pista G"""
    S = img.shape[0]
    u = (np.arange(S) + 0.5) / S
    X = (-0.09 + u * 0.18)[None, :].repeat(S, 0); Z = (-0.13 + u * 0.26)[:, None].repeat(S, 1)
    AX = np.abs(X)
    zm = HD.MZ + 6.0 * X * X
    dz = Z - zm
    w = np.clip(1 - (AX / 0.0245) ** 2, 0, 1) ** 0.5
    # labbra: colore piu' pieno, bordo scuro
    lipc = np.array([0.50, 0.26, 0.23], np.float32)
    lm = (((dz > 0) & (dz < 0.0105 * w)) | ((dz <= 0) & (dz > -0.0125 * w))).astype(np.float32) * 0.75
    img = img * (1 - lm[..., None]) + lipc * lm[..., None] * (0.9 + 0.2 * np.random.default_rng(2).random((S, S))[..., None])
    # fessura: interno scuro, sopra una stretta fascia di denti
    slit = np.exp(-((dz + 0.0003) / 0.0011) ** 4) * (AX < 0.0215 * np.clip(1 - (AX / 0.0235) ** 6, 0, 1) + 0.002)
    teeth = np.exp(-((dz - 0.0010) / 0.0009) ** 4) * (AX < 0.011)
    img = img * (1 - slit[..., None] * 0.95) + np.array([0.03, 0.008, 0.008], np.float32) * slit[..., None] * 0.95
    img = img * (1 - teeth[..., None] * 0.55) + np.array([0.80, 0.76, 0.68], np.float32) * teeth[..., None] * 0.55
    # barba corta di tre giorni: mento, guance basse, sopra il labbro
    rng = np.random.default_rng(31)
    mask = np.clip(HD.smooth(-0.040, -0.058, Z) * HD.smooth(0.062, 0.040, AX), 0, 1)
    mask = np.maximum(mask, HD.smooth(-0.036, -0.046, Z) * HD.smooth(0.030, 0.018, AX) * (Z < -0.044) * (Z > -0.060))
    mask = np.maximum(mask, HD.smooth(0.030, 0.045, AX) * HD.smooth(-0.020, -0.040, Z) * HD.smooth(0.075, 0.062, AX) * 0.9)
    mask = mask * (1 - np.clip(lm / 0.75, 0, 1) * 0.8)
    spk = (rng.random((S, S)) < 0.62 * mask).astype(np.float32)
    dark = np.array([0.09, 0.07, 0.065], np.float32)
    img = img * (1 - 0.18 * mask[..., None]) * 1.0
    img = img * (1 - 0.8 * spk[..., None]) + dark * 0.8 * spk[..., None]
    # aloni grigi attorno agli occhi (ombre della texture base): riportati verso il colore pelle
    skin = np.array(P["skin"], np.float32) * 0.95
    for sg in (-1, 1):
        e = np.sqrt(((X - sg * HD.EYE) / 0.0125) ** 2 + ((Z - HD.EYE_Z) / 0.0105) ** 2)
        k = np.clip(1 - (e - 1.0) / 2.2, 0, 1) * 0.65
        k = k * (e > 1.15)
        img = img * (1 - k[..., None]) + skin * k[..., None]
    return np.clip(img, 0, 1)


def build(q):
    sc = bpy.context.scene
    hq = q == "alta"; TS = 512 if hq else 256
    objs = []
    # ---------------------------------------------------------------- materiali
    P = DAX
    m_skin = mat("skin_head", tex=make_image("skin_head", face_paint(skin_tex(P, 1024 if hq else 512), P)), rough=0.52)
    sk = np.array(P["skin"], np.float32)
    bs = np.ones((128, 128, 3), np.float32) * sk * 0.96 * (0.93 + 0.14 * vnoise(128, 128, 20, 20, 4, 2))[..., None]
    m_body = mat("skin_body", tex=make_image("skin_body", bs), rough=0.55)
    m_eye = mat("eye", tex=make_image("eye", eye_tex(P, 256)), rough=0.08)
    m_hair = mat("hair", tex=make_image("hair", hair_tex(P, 512 if hq else 256)), rough=0.6)
    m_brow = mat("brow", color=P["brow"], rough=0.7)
    m_lid = mat("lid", color=tuple(np.array(P["skin"]) * 0.92), rough=0.55)
    m_lash = mat("lash", color=(0.03, 0.02, 0.02), rough=0.6)
    m_teeth = mat("teeth", color=(0.80, 0.77, 0.68), rough=0.35)
    m_mouth = mat("mouth", color=(0.16, 0.035, 0.035), rough=0.6, double=True)
    m_tongue = mat("tongue", color=(0.55, 0.20, 0.20), rough=0.45)
    m_metal = mat("metal", color=(0.55, 0.55, 0.57), rough=0.3, metal=1.0)
    m_glass = mat("glass", color=(0.8, 0.9, 0.95), rough=0.05, alpha=0.12, double=True)
    M_jacket = pbr_mat("jacket", (0.17, 0.20, 0.14), 0.88, 0.0, "weave", TS, 3, 0.4, 0.3)
    M_pants = pbr_mat("pants", (0.21, 0.20, 0.165), 0.92, 0.0, "twill", TS, 4, 0.5, 0.3)
    M_leather = pbr_mat("boots", (0.11, 0.075, 0.05), 0.55, 0.0, "leather", TS, 5, 0.5, 0.35, 0.7)
    M_rubber = pbr_mat("rubber", (0.05, 0.05, 0.05), 0.9, 0.0, "tread", TS // 2, 6, 0.4, 0.1, 1.0)
    M_web = pbr_mat("webbing", (0.05, 0.055, 0.05), 0.8, 0.0, "webbing", TS // 2, 7, 0.4, 0.3)
    M_pack = pbr_mat("pack", (0.34, 0.27, 0.17), 0.9, 0.0, "weave", TS, 8, 0.45, 0.35)
    M_glove = pbr_mat("gloves", (0.07, 0.07, 0.075), 0.6, 0.0, "leather", TS // 2, 9, 0.35, 0.3, 1.5)
    M_gear = pbr_mat("gear_metal", (0.40, 0.41, 0.42), 0.38, 1.0, "metal", TS // 2, 10, 0.3, 0.4)
    M_foam = pbr_mat("foam", (0.72, 0.33, 0.06), 0.95, 0.0, "foam", TS // 4, 11, 0.4, 0.2)
    M_bottle = pbr_mat("bottle", (0.25, 0.3, 0.33), 0.35, 1.0, "metal", TS // 4, 12, 0.4, 0.3)
    M_lens = pbr_mat("torch_lens", (0.9, 0.9, 0.8), 0.1, 0.0, "plain", 32, 13, 0.0, 0.0, emit=(1.0, 0.93, 0.8, 4.0))
    M_torch = pbr_mat("torch_body", (0.06, 0.06, 0.065), 0.45, 0.8, "metal", 64, 14, 0.2, 0.2)
    M_scarf = pbr_mat("scarf", (0.28, 0.07, 0.05), 0.9, 0.0, "twill", TS // 2, 15, 0.4, 0.2)
    # ---------------------------------------------------------------- testa (pista G)
    F = build_face(P, q, HC, m_skin, m_body, m_eye, m_hair, m_brow, m_lid, m_lash, m_teeth, m_mouth, m_tongue, m_metal, m_glass)
    # ---------------------------------------------------------------- landmark
    HIP = {s: Vector((SG[s] * 0.095, 0.0, 0.93)) for s in SG}
    KNE = {s: Vector((SG[s] * 0.10, -0.018, 0.50)) for s in SG}
    ANK = {s: Vector((SG[s] * 0.10, 0.02, 0.095)) for s in SG}
    BAL = {s: Vector((SG[s] * 0.10, -0.14, 0.045)) for s in SG}
    TOE = {s: Vector((SG[s] * 0.10, -0.225, 0.028)) for s in SG}
    SHO = {s: Vector((SG[s] * 0.200, 0.0, 1.43)) for s in SG}
    ELB = {s: Vector((SG[s] * 0.265, 0.035, 1.16)) for s in SG}
    WRI = {s: Vector((SG[s] * 0.305, 0.0, 0.92)) for s in SG}
    nseg = 20 if hq else 12
    # ---------------------------------------------------------------- pantaloni + cintura
    PA = MB("pants", [M_pants, M_web, M_gear, M_leather])
    for s in SG:
        sg = SG[s]
        path = [Vector((sg * 0.085, 0.0, 1.03)), HIP[s], Vector((sg * 0.098, -0.008, 0.72)), KNE[s] + Vector((0, 0, 0.0)), Vector((sg * 0.10, 0.0, 0.30)), ANK[s] + Vector((0, 0, 0.065))]
        rad = [0.108, 0.104, 0.094, 0.080, 0.072, 0.076]
        PA.sweep(path, rad, 0, seg=nseg, tag="legs_" + s, caps=False)
        # tasca cargo laterale con patta e bottone
        PA.box((sg * 0.208, -0.01, 0.73), (0.035, 0.17, 0.20), 0, bev=0.008, tag="legs_" + s)
        PA.box((sg * 0.214, -0.01, 0.80), (0.034, 0.175, 0.07), 0, bev=0.006, tag="legs_" + s)
        PA.box((sg * 0.2315, -0.01, 0.775), (0.004, 0.02, 0.02), 2, bev=0.001, tag="legs_" + s)
        # ginocchiera
        PA.ell((sg * 0.10, -0.092, 0.495), (0.060, 0.030, 0.085), 1, us=14, vs=10, tag="legs_" + s)
        PA.box((sg * 0.10, -0.108, 0.495), (0.085, 0.018, 0.11), 1, bev=0.008, tag="legs_" + s)
        # cucitura/orlo e laccio ai polpacci
        PA.sweep([Vector((sg * 0.10 + 0.0, 0.0, 0.30)) + Vector((math.cos(a) * 0.083, math.sin(a) * 0.083, 0)) for a in np.linspace(0, 2 * PI, 14, endpoint=False)], 0.004, 1, seg=6, closed=True, tag="legs_" + s)
    sec = [(0.86, 0.150, 0.100), (0.95, 0.178, 0.118), (1.03, 0.180, 0.115), (1.10, 0.172, 0.108)]
    PA.loft([(z, hw, hd, 0, 0.004) for z, hw, hd in sec], 0, n=nseg * 4, expo=2.5, tag="hips")
    PA.loft([(1.035, 0.186, 0.122, 0, 0.004), (1.085, 0.186, 0.122, 0, 0.004)], 1, n=nseg * 4, expo=2.5, tag="hips")   # cintura
    PA.box((0, -0.128, 1.06), (0.05, 0.012, 0.042), 2, bev=0.003, tag="hips")                                   # fibbia
    # ---------------------------------------------------------------- giubbotto
    CO = MB("jacket", [M_jacket, M_web, M_scarf, M_gear])
    cs = [(1.00, 0.186, 0.124), (1.14, 0.183, 0.122), (1.30, 0.193, 0.128), (1.40, 0.200, 0.125), (1.46, 0.178, 0.108), (1.495, 0.112, 0.086), (1.515, 0.074, 0.070)]
    zs = np.linspace(cs[0][0], cs[-1][0], 30); a = np.array(cs)
    hw = np.interp(zs, a[:, 0], a[:, 1]); hd = np.interp(zs, a[:, 0], a[:, 2])
    k = np.ones(5) / 5
    hw = np.convolve(np.pad(hw, 2, mode="edge"), k, "valid"); hd = np.convolve(np.pad(hd, 2, mode="edge"), k, "valid")
    sections = [(float(z), float(w + 0.012), float(d + 0.012), 0.0, -0.004 if z > 1.3 else 0.0) for z, w, d in zip(zs, hw, hd)]
    CO.loft(sections, 0, n=nseg * 4, expo=2.6, tag="torso")
    CO.bm.verts.index_update()
    bvj = bvh_of(CO.bm)

    def surf_y(x, z):
        h = bvj.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)), 2.0)
        return h[0].y if h[0] else -0.14

    def surf_yb(x, z):
        h = bvj.ray_cast(Vector((x, 1.0, z)), Vector((0, -1, 0)), 2.0)
        return h[0].y if h[0] else 0.14

    def surf_z(x, y):
        h = bvj.ray_cast(Vector((x, y, 2.0)), Vector((0, 0, -1)), 2.0)
        return h[0].z if h[0] else 1.5
    # cerniera frontale + tasche petto con patta + toppa
    CO.box((0, surf_y(0, 1.26) - 0.002, 1.26), (0.016, 0.010, 0.50), 3, bev=0.003, tag="torso")
    for sg in (1, -1):
        CO.box((sg * 0.095, surf_y(sg * 0.095, 1.32) - 0.002, 1.32), (0.105, 0.018, 0.09), 0, bev=0.006, tag="torso")
        CO.box((sg * 0.095, surf_y(sg * 0.095, 1.355) - 0.004, 1.355), (0.11, 0.020, 0.03), 0, bev=0.004, tag="torso")
        CO.box((sg * 0.105, surf_y(sg * 0.105, 1.10) - 0.002, 1.10), (0.12, 0.020, 0.12), 0, bev=0.006, tag="torso")
    CO.box((-0.12, surf_y(-0.12, 1.40) - 0.002, 1.405), (0.06, 0.008, 0.035), 1, bev=0.002, tag="torso")           # toppa velcro destra
    # colletto alto
    CO.sweep([Vector((0.068 * math.cos(a), -0.012 + 0.064 * math.sin(a), 1.525)) for a in np.linspace(0, 2 * PI, nseg + 8, endpoint=False)], 0.013, 0, seg=8, closed=True, squash=1.8, tag="torso")
    # sciarpa/scaldacollo rosso sotto il colletto
    CO.sweep([Vector((0.058 * math.cos(a), -0.014 + 0.056 * math.sin(a), 1.545)) for a in np.linspace(0, 2 * PI, nseg + 8, endpoint=False)], 0.017, 2, seg=8, closed=True, squash=1.5, tag="neck")
    # maniche
    for s in SG:
        sg = SG[s]; S0, E0, W0 = SHO[s], ELB[s], WRI[s]
        path = [S0 + Vector((-sg * 0.045, 0, 0.03)), S0, S0 + (E0 - S0) * 0.5, E0, E0 + (W0 - E0) * 0.5, E0 + (W0 - E0) * 0.93]
        rad = [0.070, 0.070, 0.061, 0.054, 0.049, 0.047]
        CO.sweep(path, rad, 0, seg=nseg, tag="sleeve_" + s, caps=False)
        CO.ell(S0 + Vector((-sg * 0.005, 0, 0)), (0.075, 0.075, 0.075), 0, us=14, vs=10, tag="sleeve_" + s)
        # gomito rinforzato e polsino
        CO.ell(E0 + Vector((sg * 0.012, 0.045, -0.01)), (0.048, 0.04, 0.065), 1, us=12, vs=8, tag="sleeve_" + s)
        wd = (W0 - E0).normalized()
        CO.cyl(W0 - wd * 0.075, W0 - wd * 0.01, 0.052, 0.050, 1, seg=nseg, tag="sleeve_" + s)
    # ---------------------------------------------------------------- imbracatura petto + torcia a spalla destra
    GE = MB("gear", [M_web, M_pack, M_gear, M_foam, M_bottle, M_torch, M_lens, M_pants, M_leather])
    GE.box((0, surf_y(0, 1.27) - 0.020, 1.25), (0.30, 0.028, 0.23), 0, bev=0.008, tag="chest")                    # pannello portacaricatori
    for k, x in enumerate((-0.095, 0.0, 0.095)):
        GE.box((x, surf_y(x, 1.2) - 0.050, 1.205), (0.082, 0.040, 0.115), 0, bev=0.008, tag="chest")
        GE.box((x, surf_y(x, 1.2) - 0.070, 1.255), (0.084, 0.016, 0.035), 0, bev=0.004, tag="chest")
        GE.box((x, surf_y(x, 1.2) - 0.0755, 1.246), (0.012, 0.005, 0.02), 2, bev=0.001, tag="chest")
    GE.box((0.095, surf_y(0.095, 1.40) - 0.04, 1.37), (0.07, 0.04, 0.10), 8, bev=0.006, tag="chest")               # radio/borsa
    GE.cyl((0.095, surf_y(0.095, 1.40) - 0.05, 1.43), (0.095, surf_y(0.095, 1.40) - 0.05, 1.54), 0.004, 0.003, 2, seg=6, tag="chest")   # antenna
    # cinghie a bretella (davanti, sopra la spalla, dentro lo zaino)
    for sg in (1, -1):
        x = sg * 0.10
        pts = [Vector((x, surf_y(x, z) - 0.012, z)) for z in np.linspace(1.12, 1.44, 6)]
        pts += [Vector((x, y, surf_z(x, y) + 0.012)) for y in np.linspace(-0.07, 0.07, 4)]
        pts += [Vector((x, surf_yb(x, z) + 0.012, z)) for z in np.linspace(1.44, 1.30, 3)]
        GE.sweep(pts, 0.021, 0, seg=8, squash=0.33, tag="chest", caps=False)
        GE.box((x, surf_y(x, 1.16) - 0.02, 1.15), (0.032, 0.016, 0.035), 2, bev=0.003, tag="chest")                # fibbia
    # torcia a spalla destra (-X): corpo + testa + lente
    tp = TORCH_POS
    GE.box((tp.x, surf_y(tp.x, 1.50) - 0.012 if False else -0.095, 1.495), (0.045, 0.045, 0.026), 2, bev=0.004, tag="chest")  # attacco
    GE.cyl((tp.x, -0.075, tp.z), (tp.x, tp.y + 0.06, tp.z), 0.022, 0.022, 5, seg=14, tag="chest")
    GE.cyl((tp.x, tp.y + 0.06, tp.z), (tp.x, tp.y + 0.004, tp.z), 0.022, 0.034, 5, seg=14, tag="chest")
    GE.cyl((tp.x, tp.y + 0.004, tp.z), (tp.x, tp.y, tp.z), 0.029, 0.029, 6, seg=14, tag="chest")
    for kk in range(10):
        a = kk * 2 * PI / 10
        GE.box((tp.x + math.cos(a) * 0.034, tp.y + 0.012, tp.z + math.sin(a) * 0.034), (0.008, 0.016, 0.008), 5, bev=0.0, tag="chest")
    # ---------------------------------------------------------------- cintura: fondina, borsa, coltello, caricatori
    GE.box((-0.205, -0.0, 0.86), (0.03, 0.065, 0.20), 8, bev=0.008, tag="thigh_R")                                  # fondina coscia destra
    GE.box((-0.19, 0.0, 1.0), (0.04, 0.08, 0.05), 8, bev=0.006, tag="hips")
    GE.box((-0.215, 0.0, 0.76), (0.016, 0.04, 0.03), 2, bev=0.003, tag="thigh_R")
    GE.box((0.14, 0.095, 1.045), (0.115, 0.06, 0.095), 0, bev=0.008, tag="hips")                                   # marsupio dietro sinistra
    GE.box((0.14, 0.127, 1.065), (0.118, 0.012, 0.04), 0, bev=0.004, tag="hips")
    GE.box((0.0, 0.122, 1.05), (0.09, 0.05, 0.07), 0, bev=0.008, tag="hips")                                      # sacca scarico
    GE.box((0.19, -0.055, 1.03), (0.02, 0.05, 0.14), 8, bev=0.004, tag="hips")                                     # fodero coltello
    GE.cyl((0.19, -0.055, 0.93), (0.19, -0.055, 1.0), 0.008, 0.005, 2, seg=6, tag="hips")
    # ---------------------------------------------------------------- zaino da trekking
    ys = 0.19
    GE.box((0, ys + 0.015, 1.285), (0.34, 0.17, 0.50), 1, bev=0.035, tag="chest")
    GE.box((0, ys + 0.015, 1.56), (0.30, 0.15, 0.075), 1, bev=0.030, tag="chest")                                  # cappuccio
    GE.box((0, ys + 0.105, 1.30), (0.30, 0.050, 0.34), 1, bev=0.02, tag="chest")                                   # tasca frontale
    GE.box((0, ys + 0.134, 1.43), (0.30, 0.012, 0.045), 0, bev=0.004, tag="chest")
    for sg in (1, -1):
        GE.box((sg * 0.205, ys + 0.03, 1.15), (0.065, 0.12, 0.24), 1, bev=0.02, tag="chest")                         # tasche laterali
    GE.cyl((0.205, ys + 0.03, 1.13), (0.205, ys + 0.03, 1.34), 0.047, 0.047, 4, seg=nseg, tag="chest")          # borraccia
    GE.cyl((0.205, ys + 0.03, 1.345), (0.205, ys + 0.03, 1.375), 0.022, 0.022, 2, seg=12, tag="chest")
    GE.cyl((-0.16, ys + 0.14, 1.12), (0.16, ys + 0.14, 1.12), 0.075, 0.075, 3, seg=nseg, tag="chest")            # materassino arrotolato
    for x in (-0.11, 0.11):
        GE.box((x, ys + 0.14, 1.12), (0.022, 0.19, 0.17), 0, bev=0.004, tag="chest")                                # cinghie materassino
        GE.box((x, ys + 0.1415, 1.12), (0.012, 0.012, 0.012), 2, bev=0.001, tag="chest")
    GE.cyl((0.0, ys + 0.0, 1.03), (0.0, ys + 0.12, 1.0), 0.02, 0.02, 2, seg=8, tag="chest")                    # moschettone
    GE.box((0, ys - 0.085, 1.09), (0.30, 0.02, 0.07), 0, bev=0.01, tag="hips")                                    # cinghia lombare
    # ---------------------------------------------------------------- stivali
    BO = MB("boots", [M_leather, M_rubber, M_web, M_gear])
    for s in SG:
        sg = SG[s]; A = ANK[s]
        BO.sweep([A + Vector((0, 0, 0.17)), A + Vector((0, 0.002, 0.07)), A + Vector((0, 0.0, 0.0))], [0.066, 0.064, 0.060], 0, seg=nseg, tag="shin_" + s, caps=False)
        BO.cyl(A + Vector((0, 0, 0.165)), A + Vector((0, 0, 0.185)), 0.069, 0.069, 0, seg=nseg, tag="shin_" + s)
        BO.ell((sg * 0.10, -0.075, 0.080), (0.056, 0.130, 0.058), 0, us=nseg, vs=12, tag="foot_" + s)
        BO.ell((sg * 0.10, -0.175, 0.058), (0.053, 0.085, 0.048), 0, us=nseg, vs=10, tag="foot_" + s)
        BO.ell((sg * 0.10, -0.200, 0.045), (0.048, 0.050, 0.034), 3 if False else 0, us=nseg, vs=10, tag="toe_" + s)
        BO.box((sg * 0.10, -0.065, 0.016), (0.100, 0.320, 0.034), 1, bev=0.012, tag="foot_" + s)
        BO.box((sg * 0.10, 0.058, 0.026), (0.092, 0.075, 0.052), 1, bev=0.010, tag="foot_" + s)                    # tacco
        for kk in range(6):
            t = kk / 5
            BO.box((sg * 0.10, -0.085 + t * 0.0, 0.13 + t * 0.0) if False else (sg * 0.10, -0.07 - 0.01 * (1 - t) + 0.0, 0.215 - t * 0.0) if False else (sg * 0.10, -0.095 + t * 0.068, 0.115 + t * 0.085), (0.075, 0.010, 0.008), 2, rot=(-0.65, 0, 0), bev=0.002, tag="foot_" + s)
        BO.box((sg * 0.10, -0.045, 0.165), (0.052, 0.01, 0.12), 0, rot=(-0.65, 0, 0), bev=0.003, tag="foot_" + s)  # linguetta
    # ---------------------------------------------------------------- guanti / mani con dita
    GL = MB("gloves", [M_glove, M_web, M_gear])
    hand_b = {}
    FING = [("idx", 0.030, (0.040, 0.025, 0.020)), ("mid", 0.010, (0.044, 0.027, 0.021)), ("rng", -0.010, (0.040, 0.025, 0.020)), ("pnk", -0.028, (0.032, 0.020, 0.017))]
    HAND_FRAME = {}
    for s in SG:
        sg = SG[s]; Wp = WRI[s]; d = (WRI[s] - ELB[s]).normalized()
        nin = Vector((-sg, 0, 0)); nin = (nin - d * d.dot(nin)).normalized()
        fr = Vector((0, -1, 0)); fr = (fr - d * d.dot(fr) - nin * nin.dot(fr)).normalized()
        HAND_FRAME[s] = (d.copy(), nin.copy())
        B = Matrix(((fr.x, d.x, nin.x), (fr.y, d.y, nin.y), (fr.z, d.z, nin.z)))
        pc = Wp + d * 0.055
        obox(GL, pc, B, (0.090, 0.105, 0.036), 0, 0.010, "hand_" + s)
        obox(GL, Wp - d * 0.01, B, (0.075, 0.07, 0.062), 1, 0.006, "hand_" + s)                    # polsino a strappo
        obox(GL, Wp + d * 0.098 - nin * 0.019, B, (0.082, 0.022, 0.009), 2, 0.003, "hand_" + s)     # protezione nocche
        obox(GL, Wp - d * 0.012 - nin * 0.034, B, (0.060, 0.03, 0.006), 2, 0.001, "hand_" + s)      # fibbia polsino
        hand_b[s] = {"hand": (Wp.copy(), Wp + d * 0.105)}
        ax = d.cross(nin).normalized()
        for fn, off, lens in FING:
            cur = Wp + d * 0.105 + fr * off; dirv = d.copy()
            for si, ln in enumerate(lens):
                dirv = (Matrix.Rotation(0.10, 3, ax) @ dirv).normalized()
                nxt = cur + dirv * ln
                r1 = 0.0105 - 0.0007 * si
                GL.cyl(cur, nxt, r1, r1 - 0.0005, 0, seg=8, tag=f"{fn}_{si + 1}_{s}")
                GL.ell(nxt, (r1 - 0.0004,) * 3, 0, us=8, vs=6, tag=f"{fn}_{si + 1}_{s}")
                hand_b[s][f"{fn}_{si + 1}"] = (cur.copy(), nxt.copy()); cur = nxt
        cur = Wp + d * 0.03 + fr * 0.040 + nin * 0.004
        td = (d * 0.80 + fr * 0.50 + nin * 0.25).normalized()
        for si, ln in enumerate((0.036, 0.032, 0.026)):
            nxt = cur + td * ln; r1 = 0.0115 - 0.0012 * si
            GL.cyl(cur, nxt, r1, r1 - 0.0008, 0, seg=8, tag=f"thm_{si + 1}_{s}")
            GL.ell(nxt, (r1 - 0.0006,) * 3, 0, us=8, vs=6, tag=f"thm_{si + 1}_{s}")
            hand_b[s][f"thm_{si + 1}"] = (cur.copy(), nxt.copy()); cur = nxt
    # berretto di lana nero (copre l'attaccatura dei capelli e il bordo del guscio capelli)
    M_cap = pbr_mat("cap", (0.045, 0.047, 0.05), 0.95, 0.0, "twill", TS // 2, 16, 0.3, 0.2, 2.5)
    CP = MB("cap", [M_cap])
    r = bmesh.ops.create_uvsphere(CP.bm, u_segments=44, v_segments=26, radius=1.0)
    for v in r["verts"]:
        v.co = Vector((v.co.x * 0.0885, v.co.y * 0.118 + 0.006, v.co.z * 0.127)) + HC
    kill = []
    for v in CP.bm.verts:
        y = v.co.y - HC.y; zc = 0.042 - 0.080 * float(smooth(-0.02, 0.07, y)) - 0.004 * float(abs(v.co.x - HC.x) > 0.06)
        if v.co.z - HC.z < zc: kill.append(v)
    bmesh.ops.delete(CP.bm, geom=kill, context="VERTS")
    for f in CP.bm.faces: f.smooth = True
    # bordo risvoltato: anello di tubo lungo il margine
    CP.bm.edges.ensure_lookup_table()
    bnd = [e for e in CP.bm.edges if e.is_boundary]
    for e in bnd:
        a_, b_ = e.verts[0].co, e.verts[1].co
        CP.cyl(a_, b_, 0.0042, 0.0042, 0, seg=6)
    # collo
    NK = MB("neck", [m_body])
    NK.cyl((0, -0.008, 1.46), (0, -0.016, 1.62), 0.054, 0.050, 0, seg=24, tag="neck")
    # ---------------------------------------------------------------- armatura
    arm = bpy.data.armatures.new("rig_dax"); ao = bpy.data.objects.new("rig_dax", arm)
    sc.collection.objects.link(ao)
    bpy.context.view_layer.objects.active = ao; ao.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    BONES = {}

    def bone(name, par, h, t, roll=0.0):
        b = arm.edit_bones.new(name); b.head = h; b.tail = t; b.roll = roll
        if par: b.parent = arm.edit_bones[par]
        BONES[name] = (Vector(h), Vector(t)); return b
    bone("root", None, (0, 0, 0.0), (0, 0, 0.1))
    bone("hips", "root", (0, 0, 0.95), (0, 0, 1.03))
    bone("spine", "hips", (0, 0, 1.03), (0, 0, 1.24))
    bone("chest", "spine", (0, 0, 1.24), (0, 0, 1.46))
    bone("neck", "chest", (0, -0.008, 1.46), (0, -0.016, 1.58))
    bone("head", "neck", (0, -0.016, 1.58), (0, -0.02, 1.80))
    bone("jaw", "head", (0, HC.y + 0.005, HC.z - 0.03), (0, HC.y - 0.075, HC.z - 0.085))
    for s in SG:
        sg = SG[s]
        c = Vector((sg * HD.EYE, HD.EYE_Y, HD.EYE_Z)) + HC
        bone("eye_" + s, "head", c, c + Vector((0, -0.02, 0)))
        bone("lid_" + s, "head", c, c + Vector((0, 0, 0.016)))
        bone("brow_" + s, "head", Vector((sg * 0.030, -0.082, 0.032)) + HC, Vector((sg * 0.030, -0.082, 0.040)) + HC)
        bone("clav_" + s, "chest", (sg * 0.03, -0.01, 1.44), SHO[s])
        bone("upperarm_" + s, "clav_" + s, SHO[s], ELB[s])
        bone("forearm_" + s, "upperarm_" + s, ELB[s], WRI[s])
        hb = hand_b[s]
        bone("hand_" + s, "forearm_" + s, hb["hand"][0], hb["hand"][1])
        for k, (h, t) in hb.items():
            if k == "hand": continue
            fn, si = k.rsplit("_", 1)
            par = "hand_" + s if si == "1" else f"{fn}_{int(si) - 1}_{s}"
            bone(f"{k}_{s}", par, h, t)
        bone("thigh_" + s, "hips", HIP[s], KNE[s])
        bone("shin_" + s, "thigh_" + s, KNE[s], ANK[s])
        bone("foot_" + s, "shin_" + s, ANK[s], BAL[s])
        bone("toe_" + s, "foot_" + s, BAL[s], TOE[s])
    bone("weapon", "root", (0, 0.0, 1.2), (0, 0.12, 1.2))     # segue il telaio dell'arma (copia da un empty in cottura): attacco per le armi in mano
    bpy.ops.object.mode_set(mode="OBJECT")
    # ---------------------------------------------------------------- oggetti + pesi
    def mk(mb, wfn, name, uv=True, uvs=2.0):
        if uv: boxuv(mb.bm, uvs)
        ob = mb.finish(smooth_all=False); ob.name = name
        apply_weights(ob, wfn(ob, mb))
        ob.parent = ao
        md = ob.modifiers.new("Armature", "ARMATURE"); md.object = ao
        for p in ob.data.polygons: p.use_smooth = True
        objs.append(ob); return ob

    def rigid(default):
        def f(ob, mb):
            w = [[(default, 1.0)] for _ in ob.data.vertices]
            for t, idx in mb.tag_idx.items():
                for i in idx: w[i] = [(t, 1.0)]
            return w
        return f
    bone_seg = lambda n: (n, tuple(BONES[n][0]), tuple(BONES[n][1]))

    def envw(names, keep=3, power=3.0, eps=0.012, override=None):
        segs = [bone_seg(n) for n in names]
        def f(ob, mb):
            Pp = np.array([v.co[:] for v in ob.data.vertices])
            w = envelope(Pp, segs, power, eps, keep)
            if override:
                for t, idx in mb.tag_idx.items():
                    if t in override:
                        for i in idx: w[i] = [(override[t], 1.0)]
            return w
        return f
    both = lambda base: [base + "_L", base + "_R"]
    # testa
    Hob = F["H"].finish(smooth_all=True); Hob.name = "head"
    co = np.array([v.co[:] for v in Hob.data.vertices]) - np.array(HC[:])
    wh = []
    for p in co:
        x, y, z = p
        zb = HD.zm_at(x) + 0.001 + 0.040 * float(smooth(0.032, 0.074, abs(x)))
        wj = float(smooth(zb + 0.0025, zb - 0.0035, z)) * (1 - float(smooth(0.0, 0.05, y)))
        if abs(x) < 0.0235 and abs(z - HD.zm_at(x)) < 0.012 and y < -0.05:
            wj = 1.0 if z < HD.zm_at(x) else 0.0
        out = []
        if wj > 0.01: out.append(("jaw", wj))
        out.append(("head", 1 - wj)); wh.append(out)
    apply_weights(Hob, wh); Hob.parent = ao
    md = Hob.modifiers.new("Armature", "ARMATURE"); md.object = ao; objs.append(Hob)
    for nm, key in (("eyes", "E"), ("lids", "LID"), ("brows", "BR"), ("ears", "ear"), ("mouth_in", "M")):
        if len(F[key].bm.verts) == 0: continue
        mk(F[key], rigid("head"), nm, uv=False)
    if F["glasses"]: mk(F["GL"], rigid("head"), "glasses", uv=False)
    mk(NK, envw(["neck", "head", "chest"], 2), "neck_skin", uv=False)
    mk(CP, rigid("head"), "cap", uvs=6.0)
    # pesi separati: il busto NON segue le braccia (con un inviluppo unico i vertici bassi andavano con gli avambracci e si apriva un buco nel fianco)
    def jacketw(ob, mb):
        Pp = np.array([v.co[:] for v in ob.data.vertices])
        trunk = ["hips", "spine", "chest", "neck", "clav_L", "clav_R"]
        w = envelope(Pp, [bone_seg(n) for n in trunk], 3.0, 0.012, 3)
        # spalla: li' il busto accompagna il braccio
        sh = envelope(Pp, [bone_seg(n) for n in trunk + both("upperarm")], 3.0, 0.012, 3)
        for i, p in enumerate(Pp):
            if p[2] > 1.34 and abs(p[0]) > 0.13: w[i] = sh[i]
        for s in SG:
            idx = mb.tag_idx.get("sleeve_" + s, [])
            sl = envelope(Pp, [bone_seg(n) for n in ("chest", "clav_" + s, "upperarm_" + s, "forearm_" + s)], 3.0, 0.012, 3)
            for i in idx: w[i] = sl[i]
        return w
    mk(CO, jacketw, "jacket")
    mk(PA, envw(["hips", "spine", "thigh_L", "thigh_R", "shin_L", "shin_R"], 3, 3.0, 0.012), "pants")
    mk(BO, envw(["shin_L", "shin_R", "foot_L", "foot_R", "toe_L", "toe_R"], 2, 4.0, 0.006, None), "boots")
    mk(GE, rigid("chest"), "gear")
    mk(GL, rigid("hand_L"), "gloves")
    for o in objs: o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    return ao, objs, dict(HAND_FRAME=HAND_FRAME, WRI=WRI, ELB=ELB, SHO=SHO, HIP=HIP, KNE=KNE, ANK=ANK, BAL=BAL, TOE=TOE, BONES=BONES)


# ====================================================================== ANIMAZIONE (IK + cottura su FK)
def smoothstep(x):
    x = min(max(x, 0.0), 1.0); return x * x * (3 - 2 * x)


def lerp(a, b, t): return a + (b - a) * t


class Rig:
    def __init__(self, ao, info):
        self.ao = ao; self.I = info; self.sc = bpy.context.scene
        self.E = {}
        for n in ("hand_L", "hand_R", "foot_L", "foot_R", "pole_elb_L", "pole_elb_R", "pole_knee_L", "pole_knee_R", "wpn"):
            e = bpy.data.objects.new("tgt_" + n, None); e.empty_display_size = 0.05
            self.sc.collection.objects.link(e); e.rotation_mode = "QUATERNION"; self.E[n] = e
        for s in SG:
            sg = SG[s]
            self.E["pole_elb_" + s].location = Vector((sg * 0.55, 0.45, 1.0))
            self.E["pole_knee_" + s].location = Vector((sg * 0.12, -1.0, 0.55))
        self.fk_names = ["hips", "spine", "chest", "neck", "head", "toe_L", "toe_R", "clav_L", "clav_R"] + \
            [f"{f}_{i}_{s}" for s in SG for f in ("idx", "mid", "rng", "pnk", "thm") for i in (1, 2, 3)]
        for n in self.fk_names + ["root"]:
            self.ao.pose.bones[n].rotation_mode = "QUATERNION"
        self.ao.pose.bones["hips"].rotation_mode = "QUATERNION"

    def B0(self, n): return self.ao.data.bones[n].matrix_local

    def set_rot(self, n, R3):
        M = self.B0(n).to_3x3()
        self.ao.pose.bones[n].rotation_quaternion = (M.inverted() @ R3 @ M).to_quaternion()

    def set_loc(self, n, v):
        M = self.B0(n).to_3x3()
        self.ao.pose.bones[n].location = M.inverted() @ v

    def key_fk(self, f):
        for n in self.fk_names:
            pb = self.ao.pose.bones[n]
            pb.keyframe_insert("rotation_quaternion", frame=f)
            if n == "hips": pb.keyframe_insert("location", frame=f)

    def hand_world(self, s, wrist, fv, nv):
        d, nin = self.I["HAND_FRAME"][s]
        fv = Vector(fv).normalized(); nv = Vector(nv); nv = (nv - fv * fv.dot(nv)).normalized()
        F0 = Matrix(((d.x, nin.x, d.cross(nin).x), (d.y, nin.y, d.cross(nin).y), (d.z, nin.z, d.cross(nin).z)))
        F1 = Matrix(((fv.x, nv.x, fv.cross(nv).x), (fv.y, nv.y, fv.cross(nv).y), (fv.z, nv.z, fv.cross(nv).z)))
        Gr = F1 @ F0.transposed()
        R = Gr @ self.B0("hand_" + s).to_3x3()
        return Matrix.Translation(wrist) @ R.to_4x4()

    def foot_world(self, s, ank, pitch, yaw=0.0):
        R = Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(pitch, 3, "X") @ self.B0("foot_" + s).to_3x3()
        return Matrix.Translation(ank) @ R.to_4x4()

    def put(self, name, W, f):
        e = self.E[name]
        loc, q, _ = W.decompose()
        if getattr(e, "_pq", None) is not None and q.dot(e._pq) < 0: q = -q
        e.location = loc; e.rotation_quaternion = q
        e.keyframe_insert("location", frame=f); e.keyframe_insert("rotation_quaternion", frame=f)

    def add_constraints(self):
        ao = self.ao
        for s in SG:
            c = ao.pose.bones["shin_" + s].constraints.new("IK"); c.target = self.E["foot_" + s]; c.chain_count = 2
            c.pole_target = self.E["pole_knee_" + s]; c.use_tail = True
            c2 = ao.pose.bones["foot_" + s].constraints.new("COPY_ROTATION"); c2.target = self.E["foot_" + s]
            c = ao.pose.bones["forearm_" + s].constraints.new("IK"); c.target = self.E["hand_" + s]; c.chain_count = 2
            c.pole_target = self.E["pole_elb_" + s]
            c2 = ao.pose.bones["hand_" + s].constraints.new("COPY_ROTATION"); c2.target = self.E["hand_" + s]
        c = ao.pose.bones["weapon"].constraints.new("COPY_TRANSFORMS"); c.target = self.E["wpn"]

    def fit_poles(self):
        """sceglie pole_angle per ogni catena IK: l'articolazione di mezzo piu' vicina al polo"""
        ao = self.ao; dg = bpy.context.view_layer
        for s in SG:
            for bn, pol, mid in (("shin_" + s, "pole_knee_" + s, "shin_" + s), ("forearm_" + s, "pole_elb_" + s, "forearm_" + s)):
                c = [k for k in ao.pose.bones[bn].constraints if k.type == "IK"][0]
                c.pole_subtarget = ""; best = None
                for a in (0, 90, 180, 270, -90):
                    c.pole_angle = math.radians(a); dg.update()
                    d = (ao.pose.bones[mid].head - self.E[pol].location).length
                    if best is None or d < best[0]: best = (d, a)
                c.pole_angle = math.radians(best[1]); dg.update()

    def bake(self, name, n_frames):
        ao = self.ao
        bpy.context.view_layer.objects.active = ao
        bpy.ops.object.mode_set(mode="POSE")
        bpy.ops.pose.select_all(action="SELECT")
        self.sc.frame_set(1); self.add_constraints(); bpy.context.view_layer.update(); self.fit_poles()
        if os.environ.get("HERO_DIAG"):     # Scarto polso-bersaglio (IK non raggiunge) per clip
            dm = {"hand_R": 0.0, "hand_L": 0.0}
            for fr in range(1, n_frames + 2, 2):
                self.sc.frame_set(fr); bpy.context.view_layer.update()
                for hn in dm:
                    dm[hn] = max(dm[hn], (ao.matrix_world @ ao.pose.bones[hn].head - self.E[hn].location).length)
                    if os.environ.get("HERO_DIAG") == "2" and name == "jump": print("  f", fr, hn, round((ao.matrix_world @ ao.pose.bones[hn].head - self.E[hn].location).length, 3))
            print("HERO_DIAG", name, "scarto massimo polso-bersaglio R=%.3f L=%.3f m" % (dm["hand_R"], dm["hand_L"]))
        old = ao.animation_data.action if ao.animation_data else None
        bpy.ops.nla.bake(frame_start=1, frame_end=n_frames + 1, step=1, only_selected=False, visual_keying=True,
                         clear_constraints=True, use_current_action=False, bake_types={"POSE"})
        bpy.ops.object.mode_set(mode="OBJECT")
        act = ao.animation_data.action; act.name = name; act.use_fake_user = True
        if old and old != act: bpy.data.actions.remove(old)
        ao.animation_data.action = None
        for e in self.E.values(): e.animation_data_clear()
        for n in self.fk_names:
            pb = ao.pose.bones[n]; pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0)
        return act


# ---- poses base
def WM(pos, pitch_up=0.0, yaw=0.0, roll=0.0):
    R = Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(-pitch_up, 3, "X") @ Matrix.Rotation(roll, 3, "Y")
    return Matrix.Translation(Vector(pos)) @ R.to_4x4()


# presa nel riferimento arma (canna -Y, calcio +Y, su +Z): (posizione del PALMO, direzione dita, normale palmo)
GRIP_R = ((-0.045, 0.085, -0.080), (0.30, -0.30, -0.90), (0.62, -0.78, -0.10))
GRIP_L = ((0.0, -0.215, -0.060), (-0.12, -0.92, 0.38), (-0.10, 0.32, 0.94))


def hand_target(rig, s, W, grip, palm_to_wrist=0.065):
    p, fv, nv = grip
    fv = Vector(fv).normalized()
    wr = W @ (Vector(p) - fv * palm_to_wrist)
    Rw = W.to_3x3()
    return rig.hand_world(s, wr, Rw @ fv, Rw @ Vector(nv))


CURL = {"R": dict(idx=(0.9, 1.0, 0.7), mid=(1.0, 1.1, 0.8), rng=(1.0, 1.1, 0.8), pnk=(1.0, 1.1, 0.8), thm=(0.35, 0.5, 0.3)),
        "L": dict(idx=(0.85, 0.9, 0.6), mid=(0.95, 1.0, 0.7), rng=(1.0, 1.05, 0.75), pnk=(1.0, 1.1, 0.8), thm=(0.25, 0.3, 0.2))}
OPEN = dict(idx=(0.15, 0.2, 0.1), mid=(0.2, 0.25, 0.1), rng=(0.25, 0.3, 0.12), pnk=(0.3, 0.3, 0.15), thm=(0.05, 0.1, 0.05))


def set_fingers(rig, s, curls, k=1.0):
    d, nin = rig.I["HAND_FRAME"][s]
    ax = d.cross(nin).normalized()
    for fn, c in curls.items():
        for i in range(3):
            ang = c[i] * k
            a = ax if fn != "thm" else (d.cross(nin).normalized() * 0.4 + d * 0.6).normalized()
            rig.set_rot(f"{fn}_{i + 1}_{s}", Matrix.Rotation(ang * (1 if fn != "thm" else 1), 3, a))


def pose_frame(rig, f, P):
    """P: dict con wpn(Matrix), rh_free (hand matrix o None), lh_free, feet{'L':(ank,pitch,yaw),'R':...}, hips(dx,dz,yaw,lean), spine(yaw,lean), head(pitch), curlR,k, toes"""
    I = rig.I
    rig.put("wpn", P["wpn"], f)
    rig.put("hand_R", P.get("rh") if P.get("rh") is not None else hand_target(rig, "R", P["wpn"], GRIP_R), f)
    rig.put("hand_L", P.get("lh") if P.get("lh") is not None else hand_target(rig, "L", P["wpn"], GRIP_L), f)
    for s in SG:
        ank, pitch, yaw = P["feet"][s]
        rig.put("foot_" + s, rig.foot_world(s, ank, pitch, yaw), f)
    dx, dz, yaw, lean = P["hips"]
    rig.set_loc("hips", Vector((dx, 0, dz)))
    rig.set_rot("hips", Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(lean, 3, "X"))
    syaw, slean = P["spine"]
    rig.set_rot("spine", Matrix.Rotation(syaw * 0.5, 3, "Z") @ Matrix.Rotation(slean * 0.5, 3, "X"))
    rig.set_rot("chest", Matrix.Rotation(syaw * 0.5, 3, "Z") @ Matrix.Rotation(slean * 0.5, 3, "X"))
    rig.set_rot("neck", Matrix.Rotation(-(yaw + syaw) * 0.4, 3, "Z") @ Matrix.Rotation(-(lean + slean) * 0.35 + P.get("head", 0.0) * 0.4, 3, "X"))
    rig.set_rot("head", Matrix.Rotation(-(yaw + syaw) * 0.4, 3, "Z") @ Matrix.Rotation(-(lean + slean) * 0.35 + P.get("head", 0.0) * 0.6, 3, "X"))
    for s in SG:
        rig.set_rot("toe_" + s, Matrix.Rotation(P["toes"][s], 3, "X"))
        rig.set_rot("clav_" + s, Matrix.Rotation(P.get("shrug", 0.0) * SG[s], 3, "Y"))
    kR = P.get("kR", 1.0); kL = P.get("kL", 1.0)
    set_fingers(rig, "R", CURL["R"], kR) if kR >= 0.99 else set_fingers(rig, "R", {k: tuple(lerp(OPEN[k][i], CURL["R"][k][i], kR) for i in range(3)) for k in OPEN})
    set_fingers(rig, "L", CURL["L"], kL) if kL >= 0.99 else set_fingers(rig, "L", {k: tuple(lerp(OPEN[k][i], CURL["L"][k][i], kL) for i in range(3)) for k in OPEN})
    rig.key_fk(f)


def foot_cycle(ph, L, ds, hs, sg, pitch_amp=0.45):
    """ritorna (avanti in m (positivo = -Y), quota extra, pitch) per fase 0..1 del piede"""
    ph = ph % 1.0
    rng = L * ds
    if ph < ds:
        u = ph / ds
        fwd = rng * (0.5 - u); lift = 0.0
        pitch = lerp(-0.22, 0.0, smoothstep(u / 0.3)) if u < 0.5 else lerp(0.0, pitch_amp, smoothstep((u - 0.55) / 0.45))
        if u > 0.55: lift = 0.16 * math.sin(pitch) if pitch > 0 else 0.0
    else:
        u = (ph - ds) / (1 - ds)
        fwd = -rng * 0.5 + rng * smoothstep(u)
        lift = hs * math.sin(PI * u) ** 0.8
        pitch = lerp(pitch_amp, -0.25, smoothstep(u * 1.15)) if u < 0.9 else -0.25
        pitch += 0.12 * math.sin(PI * u)
    return fwd, lift, max(pitch, -0.3)


def locomotion(rig, name, T, L, ds, hs, drop, bob, lean, sway_w, ready_pos, foot_x, aim=False, spread=0.0, extra=None, wpitch=-0.12):
    ao = rig.ao
    for fidx in range(T + 1):
        ph = fidx / T
        feet = {}; toes = {}
        for s, off in (("L", 0.0), ("R", 0.5)):
            fwd, lift, pitch = foot_cycle(ph + off, L, ds, hs, SG[s])
            ank = Vector((SG[s] * foot_x, 0.02 - fwd, 0.095 + lift))
            feet[s] = (ank, pitch, 0.0); toes[s] = -max(pitch, 0.0) * 0.9 if (ph + off) % 1.0 > ds else -max(pitch, 0.0) * 0.5
        hips = (0.02 * math.sin(2 * PI * ph) * sway_w, -drop - bob * (0.5 + 0.5 * math.cos(4 * PI * ph)), -0.06 * math.cos(2 * PI * ph) * sway_w * 1.4, lean)
        syaw = 0.04 * math.cos(2 * PI * ph) * sway_w * 1.6
        wp = ready_pos + Vector((0.008 * math.sin(2 * PI * ph) * sway_w, 0.0, -0.012 * math.cos(4 * PI * ph) * sway_w - bob * 0.5))
        W = WM(wp, wpitch + 0.02 * math.cos(4 * PI * ph) * sway_w, -syaw * 0.6 + 0.02 * math.sin(2 * PI * ph) * sway_w)
        pose_frame(rig, fidx + 1, dict(wpn=W, feet=feet, toes=toes, hips=hips, spine=(syaw, lean * 0.4), head=0.0, **(extra or {})))
    return rig.bake(name, T)


def make_clips(rig):
    ready = Vector((-0.085, -0.30, 1.27))
    # ---- idle (respiro, 3 s)
    T = 72
    for fidx in range(T + 1):
        t = fidx / T; br = math.sin(2 * PI * t)
        feet = {"L": (Vector((0.12, -0.02, 0.095)), 0.0, 0.05), "R": (Vector((-0.12, 0.03, 0.095)), 0.0, -0.05)}
        W = WM(ready + Vector((0, 0, 0.004 * br)), -0.10 + 0.01 * br, 0.0)
        pose_frame(rig, fidx + 1, dict(wpn=W, feet=feet, toes={"L": 0, "R": 0}, hips=(0.004 * math.sin(2 * PI * t), -0.03 + 0.004 * br, 0.0, 0.02), spine=(0.0, 0.012 * br), head=0.012 * br, shrug=0.01 * br))
    rig.bake("idle", T)
    # ---- walk 20 fotogrammi (0.83 s): 1.2 m/s
    if LEGACY:       # parametri di precedenti (solo per le foto di confronto: HERO_LEGACY=1)
        locomotion(rig, "walk", 16, 0.8, 0.60, 0.05, 0.045, 0.012, 0.04, 1.0, ready, 0.10)
    else:            # Passo piu' lungo, piede che sfiora meno il suolo, bacino piu' mobile, testa stabile
        locomotion(rig, "walk", 20, 0.86, 0.62, 0.065, 0.05, 0.018, 0.05, 1.25, ready, 0.10)
    # ---- run 16 fotogrammi (0.67 s): 2.9 m/s
    if LEGACY:
        locomotion(rig, "run", 14, 1.7, 0.40, 0.14, 0.08, 0.04, 0.13, 1.7, ready + Vector((0, 0.02, -0.03)), 0.09)
    else:            # Corsa piu' spinta in avanti, ginocchio piu' alto, rimbalzo e oscillazione dell'arma maggiori, due appoggi a terra veri
        locomotion(rig, "run", 16, 1.9, 0.36, 0.19, 0.10, 0.055, 0.19, 2.1, ready + Vector((0, -0.05, -0.04)), 0.09)      # AX: arma un po' piu' avanti (la sinistra non arrivava)
    # ---- aim: arma alla spalla, 3 s di respiro
    aimpos = Vector((-0.06, -0.31, 1.575))
    T = 72
    for fidx in range(T + 1):
        t = fidx / T; br = math.sin(2 * PI * t)
        feet = {"L": (Vector((0.16, -0.10, 0.095)), 0.0, 0.0), "R": (Vector((-0.10, 0.12, 0.095)), 0.0, -0.45)}
        W = WM(aimpos + Vector((0, 0, 0.003 * br)), 0.0 + 0.006 * br, 0.03)
        pose_frame(rig, fidx + 1, dict(wpn=W, feet=feet, toes={"L": 0, "R": 0}, hips=(0.0, -0.03, 0.30, 0.0), spine=(-0.18, 0.02 + 0.006 * br), head=0.0))
    rig.bake("aim", T)
    # ---- shoot: rinculo da aim, 10 fotogrammi, one-shot
    T = 10
    for fidx in range(T + 1):
        t = fidx / T; k = math.exp(-4.5 * t) * (1 - math.exp(-30 * t))
        feet = {"L": (Vector((0.16, -0.10, 0.095)), 0.0, 0.0), "R": (Vector((-0.10, 0.12, 0.095)), 0.0, -0.45)}
        W = WM(aimpos + Vector((0, 0.05 * k, 0.004 * k)), 0.075 * k, 0.03)
        pose_frame(rig, fidx + 1, dict(wpn=W, feet=feet, toes={"L": 0, "R": 0}, hips=(0.0, -0.03, 0.30, 0.0), spine=(-0.18, 0.02 - 0.02 * k), head=0.0, shrug=0.02 * k))
    rig.bake("shoot", T)
    # ---- interact: mano destra in avanti a premere, arma sostenuta dalla sinistra
    T = 30
    for fidx in range(T + 1):
        t = fidx / T
        reach = smoothstep(t / 0.3) * (1 - smoothstep((t - 0.65) / 0.3))
        press = math.sin(PI * min(max((t - 0.35) / 0.3, 0), 1)) * 0.06
        wp = ready + Vector((0.05 * reach, 0.0, -0.10 * reach))
        W = WM(wp, -0.10 - 0.35 * reach, 0.35 * reach)
        grip = hand_target(rig, "R", W, GRIP_R)
        wr_free = Vector((-0.17, -0.50 - press, 1.20))
        free = rig.hand_world("R", wr_free, (0.0, -1.0, -0.18), (0.0, 0.18, -1.0))
        rh = Matrix.Identity(4)
        # interpolazione tra presa e mano libera
        a = grip.decompose(); b = free.decompose()
        rh = Matrix.Translation(a[0].lerp(b[0], reach)) @ a[1].slerp(b[1], reach).to_matrix().to_4x4()
        feet = {"L": (Vector((0.12, -0.02, 0.095)), 0.0, 0.05), "R": (Vector((-0.12, 0.03, 0.095)), 0.0, -0.05)}
        pose_frame(rig, fidx + 1, dict(wpn=W, rh=rh, feet=feet, toes={"L": 0, "R": 0}, hips=(0.0, -0.03 - 0.02 * reach, 0.0, 0.03 * reach), spine=(0.12 * reach, 0.05 * reach), head=0.06 * reach, kR=lerp(1.0, 0.25, reach)))
    rig.bake("interact", T)
    # ---- una mano sola (pistola, pugnale): destra impugna, sinistra libera lungo il fianco
    def free_left():
        return rig.hand_world("L", Vector((0.27, -0.03, 1.08)), (0.0, -0.12, -1.0), (-1.0, 0.0, 0.0))
    lh = free_left()
    T = 72
    for fidx in range(T + 1):
        t = fidx / T; br = math.sin(2 * PI * t)
        feet = {"L": (Vector((0.12, -0.02, 0.095)), 0.0, 0.05), "R": (Vector((-0.12, 0.03, 0.095)), 0.0, -0.05)}
        W = WM(Vector((-0.13, -0.36, 1.20 + 0.004 * br)), -0.30 + 0.01 * br, 0.0)
        pose_frame(rig, fidx + 1, dict(wpn=W, lh=lh, kL=0.35, feet=feet, toes={"L": 0, "R": 0}, hips=(0.004 * math.sin(2 * PI * t), -0.03 + 0.004 * br, 0.0, 0.02), spine=(0.0, 0.012 * br), head=0.012 * br, shrug=0.01 * br))
    rig.bake("idle1", T)
    aim1 = Vector((-0.15, -0.60, 1.50))
    T = 72
    for fidx in range(T + 1):
        t = fidx / T; br = math.sin(2 * PI * t)
        feet = {"L": (Vector((0.16, -0.10, 0.095)), 0.0, 0.0), "R": (Vector((-0.10, 0.12, 0.095)), 0.0, -0.45)}
        W = WM(aim1 + Vector((0, 0, 0.003 * br)), 0.0 + 0.006 * br, 0.0)
        pose_frame(rig, fidx + 1, dict(wpn=W, lh=lh, kL=0.35, feet=feet, toes={"L": 0, "R": 0}, hips=(0.0, -0.03, 0.25, 0.0), spine=(-0.14, 0.02 + 0.006 * br), head=0.0))
    rig.bake("aim1", T)
    T = 10
    for fidx in range(T + 1):
        t = fidx / T; k = math.exp(-4.5 * t) * (1 - math.exp(-30 * t))
        feet = {"L": (Vector((0.16, -0.10, 0.095)), 0.0, 0.0), "R": (Vector((-0.10, 0.12, 0.095)), 0.0, -0.45)}
        W = WM(aim1 + Vector((0, 0.04 * k, 0.004 * k)), 0.10 * k, 0.0)
        pose_frame(rig, fidx + 1, dict(wpn=W, lh=lh, kL=0.35, feet=feet, toes={"L": 0, "R": 0}, hips=(0.0, -0.03, 0.25, 0.0), spine=(-0.14, 0.02 - 0.02 * k), head=0.0, shrug=0.02 * k))
    rig.bake("shoot1", T)
    r1 = Vector((-0.13, -0.36, 1.20))
    locomotion(rig, "walk1", 16, 0.8, 0.60, 0.05, 0.045, 0.012, 0.04, 1.0, r1, 0.10, extra=dict(lh=lh, kL=0.35), wpitch=-0.30)
    locomotion(rig, "run1", 14, 1.7, 0.40, 0.14, 0.08, 0.04, 0.13, 1.7, r1 + Vector((0, 0.02, -0.03)), 0.09, extra=dict(lh=lh, kL=0.35), wpitch=-0.30)
    make_clips_173(rig, ready)


def make_clips_173(rig, ready):
    """voce 173 (dev AC): salto, ricarica e salita (scala a pioli), tutte con rig e IK come le altre clip"""
    # ---- jump (one-shot, 28 fotogrammi, 1,17 s): accovacciata, spinta, volo a ginocchia raccolte, atterraggio ammortizzato
    T = 28
    for fidx in range(T + 1):
        t = fidx / T
        crouch = smoothstep(t / 0.18) * (1 - smoothstep((t - 0.18) / 0.10))                      # 0 -> 1 -> 0 prima dello stacco
        air = smoothstep((t - 0.26) / 0.12) * (1 - smoothstep((t - 0.62) / 0.16))                 # in volo
        land = smoothstep((t - 0.66) / 0.08) * (1 - smoothstep((t - 0.78) / 0.20))                # ammortizzo
        hz = -0.03 - 0.20 * crouch + 0.34 * air * math.sin(PI * min(max((t - 0.26) / 0.40, 0), 1)) ** 0.7 - 0.17 * land
        tuck = air * 0.9
        feet = {}; toes = {}
        for s in SG:
            sg = SG[s]
            z = 0.095 + (0.20 * tuck) * (1.0 if s == "L" else 0.8) + 0.0
            ank = Vector((sg * 0.12, 0.02 - 0.12 * tuck + 0.04 * land, z))
            feet[s] = (ank, 0.35 * tuck - 0.25 * crouch, 0.0); toes[s] = -0.5 * air - 0.35 * crouch
        lean = 0.02 + 0.10 * crouch - 0.05 * air + 0.12 * land
        wp = ready + Vector((0, 0.06 * air + 0.06 * land + 0.05 * crouch, hz * 0.95 + 0.01 * air))      # L'arma segue il bacino (prima 0,6 e il braccio sinistro non arrivava), un po' piu' vicina al petto in volo
        W = WM(wp, -0.10 + 0.15 * air - 0.1 * land, 0.0)
        pose_frame(rig, fidx + 1, dict(wpn=W, feet=feet, toes=toes, hips=(0.0, hz, 0.0, lean), spine=(0.0, 0.10 * crouch + 0.10 * land - 0.06 * air), head=-0.08 * (crouch + land) + 0.05 * air, shrug=0.04 * (air + crouch)))
    rig.bake("jump", T)
    # ---- reload (arma lunga, 72 fotogrammi, 3 s): arma al petto, sinistra sgancia il caricatore, lo porta alla cintura, ne prende uno nuovo, lo inserisce, armamento
    T = 72
    belt = rig.hand_world("L", Vector((0.22, -0.14, 0.98)), (0.0, -0.25, -1.0), (-1.0, 0.0, 0.0))
    for fidx in range(T + 1):
        t = fidx / T
        tilt = smoothstep(t / 0.12) * (1 - smoothstep((t - 0.86) / 0.12))                         # arma inclinata verso l'alto del petto
        wp = ready + Vector((0.03 * tilt, 0.05 * tilt, 0.12 * tilt))
        W = WM(wp, -0.10 + 0.55 * tilt, 0.0)
        grip = hand_target(rig, "L", W, GRIP_L)
        mag_g = ((0.0, 0.00, -0.15), (0.0, 0.0, -1.0), (1.0, 0.0, 0.0))                          # sotto il castello: caricatore
        mag = hand_target(rig, "L", W, mag_g)
        # fasi della sinistra: 0-.12 presa, .12-.25 afferra caricatore, .25-.42 va alla cintura, .42-.55 prende il nuovo, .55-.72 torna al castello, .72-.80 inserisce, .80-.92 armamento (mano indietro e avanti), poi presa
        if t < 0.12: lhm = grip
        elif t < 0.25: lhm = _mix(grip, mag, smoothstep((t - 0.12) / 0.13))
        elif t < 0.42: lhm = _mix(mag, belt, smoothstep((t - 0.25) / 0.17))
        elif t < 0.55: lhm = belt
        elif t < 0.72: lhm = _mix(belt, mag, smoothstep((t - 0.55) / 0.17))
        elif t < 0.80: lhm = _mix(mag, grip, smoothstep((t - 0.72) / 0.08))
        else: lhm = grip
        kL = 1.0 if (t < 0.12 or t > 0.80) else 0.45
        # armamento: la destra dietro e avanti nel tratto .80-.92 (spostamento dell'arma indietro e ritorno)
        cock = math.sin(PI * min(max((t - 0.82) / 0.10, 0), 1)) * 0.05
        W2 = WM(wp + Vector((0, cock, 0)), -0.10 + 0.55 * tilt, 0.0)
        feet = {"L": (Vector((0.14, -0.06, 0.095)), 0.0, 0.05), "R": (Vector((-0.12, 0.06, 0.095)), 0.0, -0.20)}
        pose_frame(rig, fidx + 1, dict(wpn=W2, lh=lhm, kL=kL, feet=feet, toes={"L": 0, "R": 0}, hips=(0.0, -0.04, 0.10, 0.03), spine=(-0.06, 0.06 * tilt), head=0.12 * (smoothstep((t - 0.30) / 0.1) * (1 - smoothstep((t - 0.55) / 0.1))), shrug=0.0))
    rig.bake("reload", T)
    # ---- climb (ciclo 24 fotogrammi = 1 s): scala a pioli davanti al personaggio, mani e piedi alternati, arma a tracolla sulla schiena
    T = 24
    for fidx in range(T + 1):
        ph = fidx / T
        feet = {}; toes = {}; hands = {}
        for s, off in (("L", 0.0), ("R", 0.5)):
            sg = SG[s]; u = (ph + off) % 1.0
            up = smoothstep(u / 0.5) if u < 0.5 else 1.0 - smoothstep((u - 0.5) / 0.5)          # 0..1..0: sale e ridiscende rispetto al corpo
            zf = 0.30 + 0.30 * up
            feet[s] = (Vector((sg * 0.11, -0.30 + 0.10 * (u < 0.5) * math.sin(PI * u * 2), zf)), 0.25, 0.0); toes[s] = -0.2
            zh = 1.22 + 0.30 * (1 - up)
            hands[s] = rig.hand_world(s, Vector((sg * 0.20, -0.42, zh)), (0.0, -0.10, 1.0), (0.0, -1.0, 0.10))
        sway = 0.02 * math.sin(2 * PI * ph)
        W = WM(Vector((0.10, 0.22, 1.25)), 1.25, 0.0)
        hz = 0.0 + 0.02 * math.cos(4 * PI * ph)
        pose_frame(rig, fidx + 1, dict(wpn=W, rh=hands["R"], lh=hands["L"], kR=0.8, kL=0.8, feet=feet, toes=toes, hips=(sway, hz, 0.0 - sway * 2, -0.10), spine=(0.0, -0.05), head=-0.25))
    rig.bake("climb", T)


def _mix(a, b, k):
    x = a.decompose(); y = b.decompose()
    return Matrix.Translation(x[0].lerp(y[0], k)) @ x[1].slerp(y[1], k).to_matrix().to_4x4()


# ====================================================================== export / anteprima
def add_preview_weapon(ao):
    p = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/models/pista_c/rifle_pc.glb"))
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=p)
    new = [o for o in bpy.data.objects if o not in before]
    root = [o for o in new if o.parent is None]
    holder = bpy.data.objects.new("wpn_prev", None); bpy.context.scene.collection.objects.link(holder)
    for o in root: o.parent = holder
    holder.rotation_euler = (0, 0, -PI / 2); holder.scale = (0.95, 0.95, 0.95)
    outer = bpy.data.objects.new("wpn_outer", None); bpy.context.scene.collection.objects.link(outer)
    holder.parent = outer
    c = outer.constraints.new("COPY_TRANSFORMS"); c.target = ao; c.subtarget = "weapon"


def preview(ao, prefix, shots):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"; sc.cycles.samples = 20; sc.cycles.device = "CPU"; sc.cycles.use_denoising = False
    sc.render.resolution_x, sc.render.resolution_y = 560, 760
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    for loc, e in (((1.5, -2.5, 2.5), 400), ((-2.5, -1.5, 1.5), 150)):
        ld = bpy.data.lights.new("l", "AREA"); ld.energy = e; ld.size = 2
        lo = bpy.data.objects.new("l", ld); lo.location = loc; sc.collection.objects.link(lo)
        lo.rotation_euler = (Vector((0, 0, 1.0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam = bpy.data.cameras.new("c"); cam.lens = 60; cam.clip_start = 0.05
    co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
    for act, fr, view, tag in shots:
        ao.animation_data_create(); ao.animation_data.action = bpy.data.actions[act]
        sc.frame_set(fr)
        views = {"front": ((0.9, -3.4, 1.0), (0, 0, 0.9)), "facef": ((0.0, -0.9, 1.66), (0, 0, 1.66)), "three": ((2.4, -2.6, 1.2), (0, 0, 0.9)), "side": ((3.6, -0.3, 1.0), (0, 0, 0.9)),
                 "back": ((-1.6, 2.8, 1.3), (0, 0, 0.95)), "face": ((0.25, -0.75, 1.72), (0, 0, 1.66)), "mouth": ((0.10, -0.50, 1.62), (0, -0.09, 1.61)), "eyes": ((0.08, -0.45, 1.69), (0, -0.09, 1.67)), "upper": ((1.3, -1.8, 1.5), (0, 0, 1.3))}
        loc, tgt = views[view]
        co.location = loc; co.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = f"{prefix}_{tag}.png"; bpy.ops.render.render(write_still=True)


def main():
    kv = args(); q = kv.get("q", "alta"); outdir = kv.get("out", ".")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene; sc.render.fps = FPS
    ao, objs, info = build(q)
    rig = Rig(ao, info)
    if kv.get("anims", "1") == "1":
        make_clips(rig)
    if kv.get("preview"):
        add_preview_weapon(ao)
        preview(ao, kv["preview"], [tuple(x.split(":")) if False else (x.split(":")[0], int(x.split(":")[1]), x.split(":")[2], x.replace(":", "_")) for x in kv.get("shots", "idle:1:front").split(",")])
    if kv.get("export", "1") == "1":
        os.makedirs(outdir, exist_ok=True)
        for o in list(bpy.data.objects):
            if o.type == "EMPTY": bpy.data.objects.remove(o)
        bpy.ops.object.select_all(action="DESELECT")
        ao.select_set(True)
        for o in objs: o.select_set(True)
        for a in bpy.data.actions: a.use_fake_user = True
        path = os.path.join(outdir, "hero_h" + ("" if q == "alta" else "_med") + ".glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=True,
                                  export_animation_mode="ACTIONS", export_image_format="JPEG", export_jpeg_quality=88,
                                  export_apply=False, export_yup=True, export_skins=True, export_optimize_animation_size=True)
        print("PISTA_H esportato", path, os.path.getsize(path), "byte")


main()
