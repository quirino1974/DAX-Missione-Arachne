# Cadaveri di Dax: corpi realistici modellati, texturizzati (PBR procedurale) e messi in posa interamente in Blender, nostri.
# Uso: blender -b --python corpse.py -- <uscita.glb> KIND=<exp|uni|ovr|coat|inf> POSE=<posa> [SZ=512] [DET=1.0] [SEED=0] [RENDER=<png>]
#   KIND: exp  = membro della spedizione americana di OGGI (7 giorni fa): giacca softshell blu con pannelli arancio, pantaloni grafite, stivali, zaino, radio al petto,
#               cappellino con lampada LED, cuffia; corpo recente con segni dell'infezione (pelle scurita con vene, fili di seta, bozzoli parziali, morsi). Stesso look dei mutanti (mutant.py).
#         uni  = soldato sovietico della base chiusa nel 1992: giubba kaki scolorita, cinturone, pantaloni, stivali di kirza, ushanka; resti mummificati
#         ovr  = operaio/tecnico sovietico: tuta blu-grigia con fascia rifrangente e targhetta; resti mummificati
#         coat = scienziato sovietico: camice bianco ingiallito su camicia e cravatta; resti mummificati
# haz = personale in tuta di contenimento biologico GIALLA: cappuccio chiuso con visiera scura e filtri, guanti e nastrature neri, contrassegno sul petto
#   POSE: supine_a, supine_b, prone_a, prone_b, side, sit_wall, sit_wall2, sit_table, sit_stool (vedi POSES). SZ = lato texture (512 qualita' alta, 256 MEDIA). DET = dettaglio geometrico (1.0 / 0.6 per la versione leggera).
# Convenzioni: origine = centro del bacino sul pavimento (y Blender = direzione della testa a terra, = -Z in Godot), la parete (pose sit_wall) e' dietro la schiena (-Y Blender).
import bpy, bmesh, math, os, sys, random
import numpy as np
from mathutils import Vector, Matrix, Euler, Quaternion
from mathutils.bvhtree import BVHTree
from mathutils import noise as mnoise

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[0] if args else os.path.join(os.environ.get("DAX_TMP", "tmp"), "tmp_ab/bl/corpse.glb")
OPT = dict(a.split("=", 1) for a in args[1:] if "=" in a)
KIND = OPT.get("KIND", "exp")
INF = KIND == "inf"      # Infetto abbattuto = ricercatore MDSC LAB (camice) mutato dai ragni, look della spedizione infettata (pelle scura venata, seta) + avambraccio ipertrofico con artigli, spine d'osso sulla schiena o crescita sul petto, fori di proiettile
CFGK = KIND
if INF:
    KIND = "coat"
POSE = OPT.get("POSE", "supine_a")
SZ = int(OPT.get("SZ", "512"))
DET = float(OPT.get("DET", "1.0"))
SEED = int(OPT.get("SEED", "0"))
RENDER = OPT.get("RENDER", "")
MUMMY = KIND != "exp" and not INF
PACK = int(OPT.get("PACK", "1" if POSE.startswith(("prone", "sit")) else "0"))      # lo zaino addosso solo se il corpo non ci sta sdraiato sopra
bpy.ops.wm.read_factory_settings(use_empty=True)
V = Vector
rnd = random.Random(11 + SEED)

def D(n, lo=3):
    """risoluzione geometrica scalata dal dettaglio"""
    return max(lo, int(round(n * DET)))

# ------------------------------------------------------------------ texture procedurali (numpy, tileable)
def _field(n, k0, seed, p=2.0):
    rg = np.random.RandomState(seed)
    f = rg.normal(size=(n, n))
    F = np.fft.fft2(f)
    fx = np.fft.fftfreq(n)[:, None] * n
    fy = np.fft.fftfreq(n)[None, :] * n
    k = np.sqrt(fx * fx + fy * fy)
    F *= 1.0 / (1.0 + (k / k0) ** p)
    F[0, 0] = 0
    r = np.real(np.fft.ifft2(F))
    r = (r - r.min()) / (r.max() - r.min() + 1e-9)
    return r

def fbm(n, seed, k0=4.0, octs=4):
    out = np.zeros((n, n))
    amp = 1.0
    tot = 0.0
    for o in range(octs):
        out += amp * _field(n, k0 * (2 ** o), seed + o * 17)
        tot += amp
        amp *= 0.5
    out /= tot
    return (out - out.min()) / (out.max() - out.min() + 1e-9)

def normal_from_height(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    nz = np.ones_like(h)
    ln = np.sqrt(gx * gx + gy * gy + nz * nz)
    return np.stack([-gx / ln * 0.5 + 0.5, gy / ln * 0.5 + 0.5, nz / ln * 0.5 + 0.5, np.ones_like(h)], axis=-1)

def mkimg(name, arr, cs="sRGB"):
    n = arr.shape[0]
    im = bpy.data.images.new(name, n, n, alpha=False)
    im.colorspace_settings.name = cs
    a = np.clip(arr, 0, 1)
    if a.shape[-1] == 3:
        a = np.concatenate([a, np.ones((n, n, 1))], axis=-1)
    im.pixels.foreach_set(a.astype(np.float32).ravel())
    im.pack()
    return im

def col(arr_rgb, shape):
    return np.ones(shape + (3,)) * np.array(arr_rgb)

def tex_skin(n, tint=(0.30, 0.25, 0.23), so=0):
    b1 = fbm(n, 11 + so, 3, 4)
    b2 = fbm(n, 23, 8, 3)
    base = col(tint, (n, n))
    purple = col((0.20, 0.12, 0.17), (n, n))
    base = base * (1 - b1[..., None]) + purple * b1[..., None]
    pale = fbm(n, 31, 2, 3)
    base = base * (0.75 + 0.5 * pale[..., None])
    rid = 1.0 - np.abs(2.0 * fbm(n, 41, 5, 3) - 1.0)
    veins = np.clip((rid - 0.93) * 14.0, 0, 1)
    base = base * (1 - 0.8 * veins[..., None]) + col((0.05, 0.07, 0.12), (n, n)) * 0.8 * veins[..., None]
    sore = np.clip((fbm(n, 53, 10, 2) - 0.78) * 9.0, 0, 1)
    base = base * (1 - sore[..., None]) + col((0.30, 0.04, 0.03), (n, n)) * sore[..., None]
    base *= 0.9 + 0.2 * b2[..., None]
    h = 0.5 + 0.25 * fbm(n, 61, 24, 3) - 0.3 * sore + 0.2 * veins
    rough = np.clip(0.62 - 0.35 * sore + 0.1 * (b2 - 0.5), 0.2, 0.95)
    return base, normal_from_height(h, 3.0 * n / 256), rough

def tex_fabric(n, color, seed, weave=64.0, dirt=0.5, stain=0.0, gloss=0.55):
    yy, xx = np.mgrid[0:n, 0:n] / n
    w = 0.5 + 0.25 * np.sin(xx * weave * 2 * math.pi) * np.sin(yy * weave * 2 * math.pi) + 0.12 * np.sin(xx * weave * 4 * math.pi)
    d = fbm(n, seed, 3, 5)
    base = col(color, (n, n)) * (0.82 + 0.3 * w[..., None])
    dirtc = col((0.07, 0.06, 0.05), (n, n))
    dm = np.clip((d - 0.45) * 2.2, 0, 1) * dirt
    base = base * (1 - dm[..., None]) + dirtc * dm[..., None]
    if stain > 0:
        s = np.clip((fbm(n, seed + 5, 3, 4) - 0.62) * 6.0, 0, 1) * stain
        base = base * (1 - s[..., None]) + col((0.16, 0.025, 0.02), (n, n)) * s[..., None]
        g = np.clip((fbm(n, seed + 9, 5, 3) - 0.7) * 8.0, 0, 1) * stain * 0.6
        base = base * (1 - g[..., None]) + col((0.12, 0.2, 0.05), (n, n)) * g[..., None]
    tear = np.clip(1.0 - np.abs(fbm(n, seed + 13, 6, 2) - 0.5) * 70.0, 0, 1)
    tear *= (fbm(n, seed + 14, 2, 2) > 0.62)
    base = base * (1 - 0.7 * tear[..., None])
    h = w * 0.6 + 0.3 * d - 0.5 * tear
    rough = np.clip(gloss + 0.25 * d + 0.1 * (0.5 - w), 0.2, 1.0)
    return base, normal_from_height(h, 2.2 * n / 256), rough

def tex_silk(n):
    """voce 60 (dev AQ): membrana scura del nido (stessa famiglia di nest_eggs.py del dev AN): nero-bruno e verde spento, rete di vene rosso scuro, nessun bianco"""
    yy, xx = np.mgrid[0:n, 0:n] / n
    f = fbm(n, 71, 3, 3)
    f2 = fbm(n, 73, 7, 3)
    cell = np.clip(1.0 - np.abs(fbm(n, 77, 5, 2) - 0.5) * 14.0, 0, 1) ** 1.5        # rete di vene a maglie irregolari
    cell2 = np.clip(1.0 - np.abs(fbm(n, 79, 11, 2) - 0.5) * 22.0, 0, 1) ** 1.8
    veins = np.clip(cell * 0.9 + cell2 * 0.5, 0, 1)
    base = col((0.085, 0.075, 0.05), (n, n)) * (0.7 + 0.5 * f[..., None])
    base = base + col((0.02, 0.05, 0.02), (n, n)) * (f2[..., None] * 1.2)             # macchie di verde spento
    vc = col((0.18, 0.018, 0.026), (n, n))
    base = base * (1 - 0.8 * veins[..., None]) + vc * 0.8 * veins[..., None]
    h = 0.5 * f + 0.9 * veins
    return base, normal_from_height(h, 2.4 * n / 256), np.clip(0.4 + 0.25 * (1 - veins) + 0.1 * f2, 0.25, 0.8)

def mk_mat(name, tex, metal=0.0, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    if tex is not None:
        alb, nrm, rgh = tex
        ia = mkimg(name + "_albedo", alb)
        inn = mkimg(name + "_normal", nrm, "Non-Color")
        orm = np.stack([np.ones_like(rgh), rgh, np.ones_like(rgh) * metal], axis=-1)
        io = mkimg(name + "_orm", orm, "Non-Color")
        ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = ia
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = inn
        to = nt.nodes.new("ShaderNodeTexImage"); to.image = io
        nm = nt.nodes.new("ShaderNodeNormalMap")
        sp = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        nt.links.new(to.outputs["Color"], sp.inputs["Color"])
        nt.links.new(sp.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sp.outputs["Blue"], bsdf.inputs["Metallic"])
    if emit:
        bsdf.inputs["Base Color"].default_value = (*[c * 0.3 for c in emit], 1)
        bsdf.inputs["Emission Color"].default_value = (*emit, 1)
        bsdf.inputs["Emission Strength"].default_value = 3.0
        bsdf.inputs["Roughness"].default_value = 0.35
    return m

def flat_mat(name, c, rough, metal):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m

def dusty(t, d, so=0):
    if d <= 0.0:
        return t
    alb, nrm, rgh = t
    n = alb.shape[0]
    f = fbm(n, 301 + so, 6, 4)
    w = np.clip((f - 0.35) * 2.2, 0, 1)[..., None] * d
    alb = alb * (1 - w) + col((0.42, 0.38, 0.33), (n, n)) * w * (0.8 + 0.3 * fbm(n, 307 + so, 20, 2)[..., None])
    return alb, nrm, np.clip(rgh * (1 - w[..., 0]) + 0.95 * w[..., 0], 0.1, 1.0)

# ------------------------------------------------------------------ texture specifiche dei cadaveri
def ridged(n, seed, k0=6.0, octs=3):
    return 1.0 - np.abs(2.0 * fbm(n, seed, k0, octs) - 1.0)

def tex_skin_recent(n, tint, so=0, infect=1.0):
    """pelle di un corpo di 7 giorni: pallore grigio-verdastro, ipostasi violacea, vene scure e pelle scurita dall'infezione, graffi, sporco"""
    b1 = fbm(n, 11 + so, 3, 4)
    b2 = fbm(n, 23 + so, 9, 3)
    base = col(tint, (n, n)) * (0.82 + 0.3 * b2[..., None])
    livid = col((0.30, 0.20, 0.27), (n, n))
    base = base * (1 - 0.45 * b1[..., None]) + livid * 0.45 * b1[..., None]
    green = np.clip((fbm(n, 17 + so, 4, 3) - 0.55) * 3.0, 0, 1)[..., None] * 0.35
    base = base * (1 - green) + col((0.30, 0.36, 0.20), (n, n)) * green
    dark = np.clip((fbm(n, 33 + so, 3, 4) - 0.42) * 2.6, 0, 1) * infect
    base = base * (1 - 0.65 * dark[..., None]) + col((0.07, 0.055, 0.06), (n, n)) * 0.65 * dark[..., None]
    rid = ridged(n, 41 + so, 5, 3)
    veins = np.clip((rid - 0.92) * 16.0, 0, 1) * (0.4 + 0.6 * infect)
    base = base * (1 - 0.85 * veins[..., None]) + col((0.04, 0.05, 0.09), (n, n)) * 0.85 * veins[..., None]
    sore = np.clip((fbm(n, 53 + so, 10, 2) - 0.8) * 10.0, 0, 1)
    base = base * (1 - sore[..., None]) + col((0.22, 0.03, 0.03), (n, n)) * sore[..., None]
    scr = np.clip(1.0 - np.abs(fbm(n, 59 + so, 14, 2) - 0.5) * 60.0, 0, 1) * (fbm(n, 60 + so, 3, 2) > 0.6)
    base = base * (1 - 0.6 * scr[..., None]) + col((0.18, 0.05, 0.04), (n, n)) * 0.6 * scr[..., None]
    grime = np.clip((fbm(n, 71 + so, 5, 4) - 0.5) * 2.0, 0, 1)[..., None] * 0.5
    base = base * (1 - grime) + col((0.09, 0.08, 0.07), (n, n)) * grime
    pores = fbm(n, 80 + so, 90, 1)
    h = 0.5 + 0.2 * fbm(n, 61 + so, 24, 3) + 0.1 * pores - 0.3 * sore - 0.2 * scr + 0.15 * veins
    rough = np.clip(0.55 - 0.3 * sore + 0.12 * (b2 - 0.5) + 0.1 * grime[..., 0], 0.2, 0.95)
    return base, normal_from_height(h, 2.6 * n / 256), rough

def tex_skin_mummy(n, so=0):
    """pelle mummificata: cuoio bruno scuro, crepe profonde, chiazze chiare di sali e muffa, polvere"""
    b1 = fbm(n, 111 + so, 3, 4)
    b2 = fbm(n, 123 + so, 12, 3)
    base = col((0.30, 0.20, 0.13), (n, n)) * (0.55 + 0.9 * b1[..., None])
    tan = col((0.50, 0.38, 0.25), (n, n))
    t = np.clip((b2 - 0.5) * 2.2, 0, 1)[..., None] * 0.5
    base = base * (1 - t) + tan * t
    crack = np.clip(1.0 - np.abs(fbm(n, 131 + so, 7, 3) - 0.5) * 26.0, 0, 1) ** 1.5
    crack2 = np.clip(1.0 - np.abs(fbm(n, 137 + so, 18, 2) - 0.5) * 40.0, 0, 1)
    base = base * (1 - 0.8 * crack[..., None]) + col((0.04, 0.025, 0.02), (n, n)) * 0.8 * crack[..., None]
    base = base * (1 - 0.4 * crack2[..., None])
    salt = np.clip((fbm(n, 141 + so, 5, 4) - 0.62) * 5.0, 0, 1)[..., None] * 0.55
    base = base * (1 - salt) + col((0.70, 0.66, 0.58), (n, n)) * salt
    mold = np.clip((fbm(n, 151 + so, 4, 3) - 0.66) * 6.0, 0, 1)[..., None] * 0.35
    base = base * (1 - mold) + col((0.22, 0.28, 0.18), (n, n)) * mold
    dust = np.clip((fbm(n, 161 + so, 6, 3) - 0.38) * 2.0, 0, 1)[..., None] * 0.35
    base = base * (1 - dust) + col((0.42, 0.38, 0.33), (n, n)) * dust
    h = 0.5 + 0.25 * fbm(n, 171 + so, 14, 3) - 0.6 * crack - 0.25 * crack2 + 0.12 * salt[..., 0]
    rough = np.clip(0.78 + 0.15 * (b1 - 0.5) - 0.2 * crack + 0.1 * salt[..., 0], 0.4, 1.0)
    return base, normal_from_height(h, 3.4 * n / 256), rough

def tex_cloth(n, color, seed, weave=64.0, dirt=0.5, blood=0.0, dust=0.0, mold=0.0, wear=0.3, folds=0.6, gloss=0.8, silk=0.0):
    """tessuto: trama, sporco a grandi macchie, sangue rappreso (bruno scuro, mai rosso vivo), polvere, muffa, abrasioni, pieghe (cresta + ombra) e fili di seta per l'infezione"""
    yy, xx = np.mgrid[0:n, 0:n] / n
    w = 0.5 + 0.25 * np.sin(xx * weave * 2 * math.pi) * np.sin(yy * weave * 2 * math.pi) + 0.12 * np.sin(xx * weave * 4 * math.pi)
    d = fbm(n, seed, 3, 5)
    base = col(color, (n, n)) * (0.82 + 0.3 * w[..., None])
    fo = ridged(n, seed + 3, 3, 2)
    fo2 = ridged(n, seed + 4, 7, 2)
    fold = np.clip((fo - 0.8) * 5.0, 0, 1) * 0.6 + np.clip((fo2 - 0.88) * 8.0, 0, 1) * 0.4
    base = base * (1 - 0.35 * folds * fold[..., None])
    dm = np.clip((d - 0.42) * 2.2, 0, 1) * dirt
    base = base * (1 - dm[..., None]) + col((0.06, 0.05, 0.04), (n, n)) * dm[..., None]
    sh = fbm(n, seed + 20, 40, 2)
    ab = np.clip((sh - 0.62) * 5.0, 0, 1) * wear
    base = base * (1 - ab[..., None] * 0.5) + col((0.4, 0.38, 0.33), (n, n)) * ab[..., None] * 0.3
    s = np.zeros((n, n))
    if blood > 0:
        s = np.clip((fbm(n, seed + 5, 3, 4) - 0.6) * 7.0, 0, 1) * blood
        dr = np.clip((fbm(n, seed + 6, 60, 1) - 0.8) * 8.0, 0, 1) * blood * 0.6
        s = np.clip(s + dr, 0, 1)
        base = base * (1 - s[..., None]) + col((0.13, 0.03, 0.025), (n, n)) * (0.7 + 0.6 * fbm(n, seed + 7, 6, 2)[..., None]) * s[..., None]
    if mold > 0:
        g = np.clip((fbm(n, seed + 9, 5, 3) - 0.66) * 7.0, 0, 1) * mold
        base = base * (1 - g[..., None]) + col((0.2, 0.28, 0.15), (n, n)) * g[..., None]
    if dust > 0:
        f = fbm(n, seed + 30, 6, 4)
        wdt = np.clip((f - 0.35) * 2.2, 0, 1)[..., None] * dust
        base = base * (1 - wdt) + col((0.45, 0.41, 0.36), (n, n)) * wdt * (0.8 + 0.3 * fbm(n, seed + 31, 20, 2)[..., None])
    if silk > 0:
        sl = np.clip((fbm(n, seed + 40, 10, 3) - 0.7) * 6.0, 0, 1) * silk
        fib = 0.5 + 0.5 * np.sin((xx * 80 + 5 * d) * math.pi) * np.sin((yy * 5 + 2 * d) * math.pi)
        vn = np.clip(1.0 - np.abs(fbm(n, seed + 44, 6, 2) - 0.5) * 16.0, 0, 1)        # Membrana scura del nido con vene rosso scuro, non piu' tela bianca
        sk = col((0.10, 0.085, 0.06), (n, n)) * (0.6 + 0.5 * fib[..., None]) * (1 - 0.7 * vn[..., None]) + col((0.17, 0.02, 0.028), (n, n)) * 0.7 * vn[..., None]
        base = base * (1 - 0.85 * sl[..., None]) + sk * 0.85 * sl[..., None]
    tear = np.clip(1.0 - np.abs(fbm(n, seed + 13, 6, 2) - 0.5) * 70.0, 0, 1) * (fbm(n, seed + 14, 2, 2) > 0.64)
    base = base * (1 - 0.7 * tear[..., None])
    h = w * 0.55 + 0.25 * d + 0.5 * fold * folds - 0.5 * tear - 0.15 * s
    rough = np.clip(gloss + 0.2 * d + 0.1 * (0.5 - w) - 0.35 * s, 0.25, 1.0)
    return base, normal_from_height(h, 2.4 * n / 256), rough

# ------------------------------------------------------------------ materiali
MATN = ["skin", "top", "accent", "pants", "gear", "boot", "hair", "silk", "plastic", "led", "blood", "bone", "lip", "shirt", "refl", "visor"]
CFG = {
    "exp":  dict(top=(0.13, 0.20, 0.30), accent=(0.78, 0.30, 0.04), pants=(0.12, 0.125, 0.135), gear=(0.20, 0.23, 0.12), shirt=(0.2, 0.22, 0.24),
                 skin=(0.50, 0.42, 0.37), hair=(0.12, 0.08, 0.05), blood=0.9, dust=0.18, mold=0.0, silk=1.0, dirt=0.55),
    "uni":  dict(top=(0.34, 0.34, 0.2), accent=(0.45, 0.08, 0.06), pants=(0.20, 0.22, 0.15), gear=(0.17, 0.10, 0.05), shirt=(0.5, 0.5, 0.42),
                 skin=(0.3, 0.2, 0.13), hair=(0.16, 0.12, 0.08), blood=0.5, dust=0.5, mold=0.25, silk=0.0, dirt=0.35),
    "ovr":  dict(top=(0.20, 0.27, 0.33), accent=(0.70, 0.60, 0.12), pants=(0.20, 0.27, 0.33), gear=(0.2, 0.17, 0.12), shirt=(0.5, 0.5, 0.45),
                 skin=(0.3, 0.2, 0.13), hair=(0.30, 0.28, 0.24), blood=0.3, dust=0.5, mold=0.3, silk=0.0, dirt=0.35),
    "coat": dict(top=(0.74, 0.72, 0.64), accent=(0.45, 0.52, 0.58), pants=(0.10, 0.10, 0.12), gear=(0.2, 0.12, 0.07), shirt=(0.45, 0.55, 0.62),
                 skin=(0.3, 0.2, 0.13), hair=(0.42, 0.4, 0.36), blood=0.6, dust=0.35, mold=0.2, silk=0.0, dirt=0.28),
    "haz":  dict(top=(0.88, 0.67, 0.035), accent=(0.09, 0.09, 0.10), pants=(0.88, 0.67, 0.035), gear=(0.07, 0.07, 0.08), shirt=(0.88, 0.67, 0.035),
                 skin=(0.3, 0.2, 0.13), hair=(0.1, 0.08, 0.06), blood=0.3, dust=0.25, mold=0.08, silk=0.0, dirt=0.22),
    "inf":  dict(top=(0.50, 0.47, 0.40), accent=(0.30, 0.34, 0.38), pants=(0.09, 0.09, 0.10), gear=(0.2, 0.12, 0.07), shirt=(0.30, 0.34, 0.36),
                 skin=(0.34, 0.27, 0.25), hair=(0.14, 0.11, 0.09), blood=1.0, dust=0.2, mold=0.1, silk=1.0, dirt=0.6),
}[CFGK]
S2 = max(128, SZ // 2)
if MUMMY:
    t_skin = tex_skin_mummy(SZ, SEED)
else:
    t_skin = tex_skin_recent(SZ, CFG["skin"], SEED, 1.0)
wearf = 0.5 if MUMMY else 0.3
MATS = [
    mk_mat("Pelle", t_skin),
    mk_mat("Giacca", tex_cloth(SZ, CFG["top"], 101 + SEED, 72, CFG["dirt"], CFG["blood"], CFG["dust"], CFG["mold"], wearf, 0.7, 0.8, CFG["silk"] * 0.7)),
    mk_mat("Pannello", tex_cloth(S2, CFG["accent"], 131 + SEED, 64, 0.5, CFG["blood"] * 0.6, CFG["dust"] * 0.7, CFG["mold"], 0.4, 0.4, 0.7)),
    mk_mat("Pantaloni", tex_cloth(SZ, CFG["pants"], 161 + SEED, 80, CFG["dirt"] + 0.1, CFG["blood"] * 0.5, CFG["dust"], CFG["mold"], wearf, 0.7, 0.85, CFG["silk"] * 0.5)),
    mk_mat("Equip", tex_cloth(S2, CFG["gear"], 191 + SEED, 48, 0.6, 0.3, CFG["dust"], CFG["mold"] * 0.5, 0.5, 0.3, 0.75)),
    flat_mat("Stivali", (0.035, 0.03, 0.028) if KIND != "coat" else (0.08, 0.05, 0.03), 0.62, 0.0),
    flat_mat("Capelli", CFG["hair"], 0.85, 0.0),
    mk_mat("Seta", tex_silk(S2)),
    flat_mat("Plastica", (0.025, 0.025, 0.03), 0.45, 0.2),
    mk_mat("LED", None, 0.0, (1.0, 0.97, 0.88)),
    flat_mat("SangueSecco", (0.07, 0.012, 0.01), 0.35, 0.0),
    flat_mat("Osso", (0.68, 0.62, 0.5), 0.55, 0.0),
    flat_mat("Labbra", (0.2, 0.09, 0.08) if not MUMMY else (0.13, 0.08, 0.05), 0.6, 0.0),
    mk_mat("Camicia", tex_cloth(S2, CFG["shirt"], 211 + SEED, 90, 0.5, CFG["blood"] * 0.4, CFG["dust"] * 0.6, CFG["mold"], 0.3, 0.3, 0.85)),
    flat_mat("Rifrangente", (0.62, 0.64, 0.6), 0.28, 0.35),
    flat_mat("Visiera", (0.02, 0.035, 0.04), 0.08, 0.55),
]
MI = {n: i for i, n in enumerate(MATN)}

# ------------------------------------------------------------------ scheletro (corpo in piedi, braccia lungo i fianchi)
BONES = [  # nome, genitore, testa, coda
    ("root", None, (0, 0, 0), (0, 0, 0.12)),
    ("hips", "root", (0, 0, 0.93), (0, 0.0, 1.06)),
    ("spine", "hips", (0, 0, 1.06), (0, 0.02, 1.28)),
    ("chest", "spine", (0, 0.02, 1.28), (0, 0.03, 1.48)),
    ("neck", "chest", (0, 0.03, 1.50), (0, 0.06, 1.62)),
    ("head", "neck", (0, 0.06, 1.62), (0, 0.07, 1.82)),
    ("jaw", "head", (0.0, 0.06, 1.66), (0.0, 0.16, 1.61)),
    ("shoulder.R", "chest", (0.05, 0.03, 1.47), (0.17, 0.02, 1.46)),
    ("upper_arm.R", "shoulder.R", (0.17, 0.02, 1.46), (0.215, 0.0, 1.19)),
    ("forearm.R", "upper_arm.R", (0.215, 0.0, 1.19), (0.23, 0.02, 0.93)),
    ("hand.R", "forearm.R", (0.23, 0.02, 0.93), (0.235, 0.04, 0.74)),
    ("shoulder.L", "chest", (-0.05, 0.03, 1.47), (-0.17, 0.02, 1.46)),
    ("upper_arm.L", "shoulder.L", (-0.17, 0.02, 1.46), (-0.215, 0.0, 1.19)),
    ("forearm.L", "upper_arm.L", (-0.215, 0.0, 1.19), (-0.23, 0.02, 0.93)),
    ("hand.L", "forearm.L", (-0.23, 0.02, 0.93), (-0.235, 0.04, 0.74)),
    ("thigh.R", "hips", (0.095, 0.0, 0.93), (0.10, 0.01, 0.50)),
    ("shin.R", "thigh.R", (0.10, 0.01, 0.50), (0.10, -0.015, 0.095)),
    ("foot.R", "shin.R", (0.10, -0.015, 0.095), (0.10, 0.17, 0.035)),
    ("thigh.L", "hips", (-0.095, 0.0, 0.93), (-0.10, 0.01, 0.50)),
    ("shin.L", "thigh.L", (-0.10, 0.01, 0.50), (-0.10, -0.015, 0.095)),
    ("foot.L", "shin.L", (-0.10, -0.015, 0.095), (-0.10, 0.17, 0.035)),
]
BI = {b[0]: i for i, b in enumerate(BONES)}
# ------------------------------------------------------------------ geometria
bm = bmesh.new()
dl = bm.verts.layers.deform.verify()
uvl = bm.loops.layers.uv.verify()
uvp = bm.loops.layers.uv.new("parte")      # Codice della parte del corpo (TEXCOORD_1), letto dal selftest_ff.gd sulla mesh caricata dal gioco

def _wv(p, w):
    v = bm.verts.new(p)
    for b, k in w.items():
        if k > 1e-4:
            v[dl][BI[b]] = k
    return v

def _face(vs, mat, smooth=True):
    try:
        f = bm.faces.new(vs)
    except ValueError:
        return None
    f.material_index = MI[mat]
    f.smooth = smooth
    return f

def smooth_step(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)

def chain_w(joints, names, band=0.07):
    """pesi lungo una catena: joints = punti dell'asse (n+1), names = n ossa; sfumatura +-band attorno alle articolazioni"""
    segs = []
    L = 0.0
    for a, b in zip(joints[:-1], joints[1:]):
        d = (V(b) - V(a)).length
        segs.append((L, L + d))
        L += d
    def f(p):
        p = V(p)
        best = None
        for i, (a, b) in enumerate(zip(joints[:-1], joints[1:])):
            a = V(a); b = V(b)
            ab = b - a
            t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
            d = (p - (a + ab * t)).length
            if best is None or d < best[0]:
                best = (d, segs[i][0] + t * ab.length)
        s = best[1]
        w = {}
        for i, nm in enumerate(names):
            lo = segs[i][0]
            hi = segs[i][1]
            a = 1.0 if i == 0 else smooth_step((s - (lo - band)) / (2 * band))
            b = 1.0 if i == len(names) - 1 else 1.0 - smooth_step((s - (hi - band)) / (2 * band))
            w[nm] = a * b
        tot = sum(w.values()) or 1.0
        return {k: v / tot for k, v in w.items()}
    return f

def rigid(b):
    return lambda p: {b: 1.0}

def sweep(pts, rads, mat, wf, sides=8, cap0=True, cap1=True, rot=0.0, lump=0.0, seed=0, up=None):
    """tubo ellittico lungo la spezzata pts; rads = [(rx, ry)] per punto (rx laterale, ry in avanti); lump = rugosita'"""
    pts = [V(p) for p in pts]
    rings = []
    ref = V(up) if up is not None else V((0, 1, 0))
    for i, p in enumerate(pts):
        if i == 0:
            t = pts[1] - pts[0]
        elif i == len(pts) - 1:
            t = pts[-1] - pts[-2]
        else:
            t = pts[i + 1] - pts[i - 1]
        t.normalize()
        side = t.cross(ref)
        if side.length < 1e-3:
            side = t.cross(V((1, 0, 0)))
        side.normalize()
        fw = side.cross(t).normalized()
        ring = []
        rx, ry = rads[i]
        for j in range(sides):
            a = 2 * math.pi * j / sides + rot
            k = 1.0
            if lump:
                k += lump * mnoise.noise(V((math.cos(a) * 2 + seed, math.sin(a) * 2 + i * 0.7, seed * 0.3)))
            q = p + side * (math.cos(a) * rx * k) + fw * (math.sin(a) * ry * k)
            ring.append(_wv(q, wf(q)))
        rings.append(ring)
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for j in range(sides):
            _face([r0[j], r0[(j + 1) % sides], r1[(j + 1) % sides], r1[j]], mat)
    for ring, tip, do in ((rings[0], pts[0], cap0), (rings[-1], pts[-1], cap1)):
        if do:
            c = _wv(tip, wf(tip))
            for j in range(sides):
                if ring is rings[0]:
                    _face([c, ring[(j + 1) % sides], ring[j]], mat)
                else:
                    _face([c, ring[j], ring[(j + 1) % sides]], mat)

def blob(c, r, mat, wf, u=8, v=6, lump=0.0, seed=0, rot=None):
    c = V(c)
    R = Euler(rot).to_matrix() if rot else Matrix.Identity(3)
    top = None
    ring_list = []
    for i in range(1, v):
        th = math.pi * i / v
        ring = []
        for j in range(u):
            ph = 2 * math.pi * j / u
            n = V((math.sin(th) * math.cos(ph), math.sin(th) * math.sin(ph), math.cos(th)))
            k = 1.0 + (lump * mnoise.noise(n * 1.6 + V((seed, seed * 0.5, 0))) if lump else 0.0)
            q = c + R @ V((n.x * r[0] * k, n.y * r[1] * k, n.z * r[2] * k))
            ring.append(_wv(q, wf(q)))
        ring_list.append(ring)
    t = _wv(c + R @ V((0, 0, r[2])), wf(c + R @ V((0, 0, r[2]))))
    b = _wv(c + R @ V((0, 0, -r[2])), wf(c + R @ V((0, 0, -r[2]))))
    for j in range(u):
        _face([t, ring_list[0][(j + 1) % u], ring_list[0][j]], mat)
        _face([b, ring_list[-1][j], ring_list[-1][(j + 1) % u]], mat)
    for r0, r1 in zip(ring_list[:-1], ring_list[1:]):
        for j in range(u):
            _face([r0[j], r0[(j + 1) % u], r1[(j + 1) % u], r1[j]], mat)

def box(c, s, mat, wf, rot=None, bev=0.0):
    c = V(c)
    R = Euler(rot).to_matrix() if rot else Matrix.Identity(3)
    hs = V(s) * 0.5
    vs = {}
    for ix in (-1, 1):
        for iy in (-1, 1):
            for iz in (-1, 1):
                q = c + R @ V((ix * hs.x, iy * hs.y, iz * hs.z))
                vs[(ix, iy, iz)] = _wv(q, wf(q))
    for quad in (((-1, -1, -1), (-1, 1, -1), (1, 1, -1), (1, -1, -1)), ((-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)),
                 ((-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)), ((-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)),
                 ((-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)), ((1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1))):
        _face([vs[k] for k in quad], mat, False)

def strand(p0, p1, r, mat, wf, bow=V((0, 0, 0)), sides=3, n=3):
    pts = []
    for i in range(n + 1):
        t = i / n
        pts.append(V(p0).lerp(V(p1), t) + bow * math.sin(t * math.pi))
    sweep(pts, [(r * (1.0 - 0.6 * i / n), r * (1.0 - 0.6 * i / n)) for i in range(n + 1)], mat, wf, sides, True, True)

wf_chest_early = lambda p: {"chest": 1.0}
# ================================================================== CORPO (in piedi, poi messo in posa)
J = {b[0]: (V(b[2]), V(b[3])) for b in BONES}
wf_head = rigid("head"); wf_chest = rigid("chest"); wf_hips = rigid("hips"); wf_jaw = rigid("jaw")
wf_torso = chain_w([(0, 0, 0.93), (0, 0, 1.06), (0, 0.02, 1.28), (0, 0.03, 1.50)], ["hips", "spine", "chest"], 0.06)
wf_neck = chain_w([(0, 0.03, 1.5), (0, 0.06, 1.60), (0, 0.07, 1.70)], ["neck", "head"], 0.03)
TOPM = "top"            # materiale del busto
SD = D(12, 6)           # lati dei tubi principali

# ---- busto
tz = [0.86, 0.95, 1.05, 1.15, 1.27, 1.38, 1.46, 1.52, 1.545]
ty = [0.0, 0.0, 0.003, 0.012, 0.022, 0.028, 0.03, 0.04, 0.05]
if KIND == "coat":
    tr = [(0.178, 0.112), (0.172, 0.108), (0.165, 0.106), (0.168, 0.108), (0.180, 0.116), (0.192, 0.118), (0.186, 0.104), (0.10, 0.08), (0.075, 0.07)]
elif KIND == "exp":
    tr = [(0.182, 0.118), (0.175, 0.114), (0.168, 0.112), (0.172, 0.114), (0.186, 0.122), (0.200, 0.126), (0.194, 0.112), (0.105, 0.085), (0.08, 0.075)]
else:
    tr = [(0.172, 0.108), (0.166, 0.106), (0.158, 0.104), (0.162, 0.106), (0.176, 0.114), (0.19, 0.118), (0.186, 0.104), (0.10, 0.08), (0.075, 0.07)]
sweep([(0, ty[i], tz[i]) for i in range(len(tz))], tr, TOPM, wf_torso, SD, True, True, lump=0.03, seed=3 + SEED)
# pelvi (pantaloni) sotto il busto
sweep([(0, 0.0, 0.78), (0, 0.0, 0.88), (0, 0.0, 0.98)], [(0.165, 0.11), (0.172, 0.112), (0.166, 0.106)], "pants", wf_hips, SD, True, True)
# pieghe del tessuto del busto: creste oblique e grinze alla vita (geometria leggera)
for k in range(D(5, 2)):
    zz = 1.0 + 0.07 * k
    box((0.03 * (k % 3 - 1), 0.108 + 0.003 * k, zz), (0.22 - 0.02 * k, 0.012, 0.02), TOPM, wf_torso, rot=(0, 0, (0.5 if k % 2 else -0.45) + 0.05 * k))
# colletto
if KIND == "coat":
    sweep([(0, 0.05, 1.52), (0, 0.06, 1.57), (0, 0.075, 1.62)], [(0.10, 0.085), (0.088, 0.078), (0.082, 0.07)], "shirt", wf_neck, SD, False, False)
    for sx in (1, -1):      # baveri del camice aperti
        box((sx * 0.07, 0.12, 1.48), (0.07, 0.014, 0.16), TOPM, wf_chest, rot=(0, 0, -sx * 0.45))
    box((0, 0.13, 1.30), (0.12, 0.01, 0.3), "shirt", wf_chest)       # camicia nella V del camice
    box((0, 0.136, 1.34), (0.032, 0.008, 0.22), "accent", wf_chest)  # cravatta
else:
    sweep([(0, 0.05, 1.53), (0, 0.065, 1.58), (0, 0.078, 1.635)], [(0.098, 0.085), (0.092, 0.08), (0.088, 0.076)], TOPM, wf_neck, SD, False, False)
# cerniera / bottoni / tasche
box((0.0, 0.118, 1.27), (0.012, 0.012, 0.5), "plastic" if KIND in ("exp", "ovr") else "bone", wf_torso)
for sx in (1, -1):
    box((sx * 0.105, 0.116, 1.33), (0.085, 0.016, 0.085), TOPM, wf_chest)
    box((sx * 0.105, 0.124, 1.365), (0.09, 0.015, 0.022), "accent" if KIND in ("exp", "uni") else TOPM, wf_chest)
    box((sx * 0.135, 0.106, 1.04), (0.085, 0.018, 0.10), TOPM, wf_torso)
# spalle arrotondate
for sx in (1, -1):
    nm = "R" if sx > 0 else "L"
    wsh = chain_w([(0.0, 0.03, 1.47), (sx * 0.17, 0.02, 1.46), (sx * 0.215, 0.0, 1.19)], ["chest", f"upper_arm.{nm}"], 0.06)
    blob((sx * 0.175, 0.02, 1.455), (0.07, 0.068, 0.068), TOPM, wsh, D(10, 6), D(7, 4), 0.05, 5 + sx)
    if KIND == "exp":
        sweep([(sx * 0.12, 0.02, 1.515), (sx * 0.17, 0.02, 1.50), (sx * 0.215, 0.015, 1.45)], [(0.056, 0.07), (0.06, 0.072), (0.056, 0.07)], "accent", wsh, D(8, 5), True, True, up=(0, 1, 0))
    if KIND == "uni":      # spalline
        box((sx * 0.15, 0.02, 1.52), (0.075, 0.052, 0.012), "accent", wsh, rot=(0, 0, sx * 0.1))

# ---- braccia (maniche) e mani
HANDM = "accent" if KIND == "haz" else "skin"      # tuta gialla: guanti di gomma
for sx in (1, -1):
    nm = "R" if sx > 0 else "L"
    sh = V((sx * 0.175, 0.02, 1.47)); el = V((sx * 0.215, 0.0, 1.19)); wr = V((sx * 0.23, 0.02, 0.935)); he = V((sx * 0.235, 0.04, 0.74))
    wa = chain_w([sh, el, wr, he], [f"upper_arm.{nm}", f"forearm.{nm}", f"hand.{nm}"], 0.055)
    pts = [sh, V((sx * 0.197, 0.012, 1.34)), V((sx * 0.212, 0.002, 1.24)), el, V((sx * 0.217, 0.003, 1.15)), V((sx * 0.224, 0.012, 1.05)), wr + V((0, 0, 0.012))]
    rds = [(0.066, 0.066), (0.058, 0.058), (0.052, 0.052), (0.057, 0.056), (0.051, 0.05), (0.046, 0.046), (0.043, 0.043)]
    sweep(pts, rds, TOPM if KIND != "ovr" else TOPM, wa, D(10, 6), True, True, lump=0.06, seed=7 + sx + SEED)
    # polsino
    sweep([wr + V((0, 0, 0.05)), wr + V((0, 0, 0.005))], [(0.047, 0.047), (0.046, 0.046)], "accent" if KIND == "exp" else "shirt", wa, D(10, 6), True, True)
    if KIND == "exp":      # fascia arancio sulla manica
        sweep([sh.lerp(el, 0.38), sh.lerp(el, 0.52)], [(0.06, 0.06), (0.059, 0.059)], "accent", wa, D(10, 6), True, True)
    # mano: palmo + 4 dita semichiuse + pollice
    wr_h = rigid(f"hand.{nm}")
    sweep([wr, wr + V((sx * 0.003, 0.012, -0.05)), wr + V((sx * 0.005, 0.022, -0.1))], [(0.032, 0.017), (0.039, 0.018), (0.036, 0.015)], HANDM, wr_h, D(8, 5), True, True, lump=0.05, seed=21)
    base = wr + V((sx * 0.005, 0.022, -0.1))
    for fi in range(4):
        fx = (fi - 1.5) * 0.0195
        ln = (0.075, 0.085, 0.082, 0.066)[fi] * (1.0 if not MUMMY else 0.95)
        cur = 0.5 + 0.12 * fi + 0.1 * (nm == "L")
        p0 = base + V((fx * sx * -1 if False else fx, 0, 0))
        p1 = p0 + V((0, 0.012 * cur, -ln * 0.55))
        p2 = p1 + V((0, 0.045 * cur, -ln * 0.42))
        p3 = p2 + V((0, 0.03 * cur, -ln * 0.15))
        sweep([p0, p1, p2, p3], [(0.0082, 0.0078), (0.0078, 0.0072), (0.0072, 0.0068), (0.006, 0.006)], HANDM, wr_h, 5, True, True)
    th0 = wr + V((sx * -0.018, 0.026, -0.045))
    sweep([th0, th0 + V((sx * -0.004, 0.032, -0.03)), th0 + V((sx * -0.002, 0.058, -0.052))], [(0.011, 0.011), (0.0095, 0.0095), (0.0085, 0.0085)], HANDM, wr_h, 5, True, True)

# ---- gambe
for sx in (1, -1):
    nm = "R" if sx > 0 else "L"
    wl = chain_w([(sx * 0.095, 0, 1.0), (sx * 0.095, 0.0, 0.93), (sx * 0.10, 0.01, 0.50), (sx * 0.10, -0.015, 0.095)], ["hips", f"thigh.{nm}", f"shin.{nm}"], 0.07)
    lp = [(sx * 0.092, 0.0, 0.95), (sx * 0.097, 0.004, 0.83), (sx * 0.100, 0.008, 0.70), (sx * 0.100, 0.010, 0.57), (sx * 0.100, 0.012, 0.50), (sx * 0.100, 0.010, 0.45),
          (sx * 0.100, 0.004, 0.34), (sx * 0.100, -0.006, 0.23), (sx * 0.100, -0.014, 0.13)]
    lr = [(0.108, 0.112), (0.100, 0.102), (0.088, 0.09), (0.076, 0.078), (0.07, 0.072), (0.074, 0.074), (0.064, 0.07), (0.056, 0.058), (0.05, 0.052)]
    sweep(lp, lr, "pants", wl, D(10, 6), False, False, lump=0.05, seed=5 + sx + SEED)
    # grinze del ginocchio e dell'inguine
    for k in range(3):
        sweep([(sx * 0.1, 0.012, 0.53 - 0.03 * k), (sx * 0.1, 0.012, 0.51 - 0.03 * k)], [(0.076 - 0.002 * k, 0.078), (0.072 - 0.002 * k, 0.074)], "pants", wl, D(10, 6), True, True)
    if KIND == "exp":
        box((sx * 0.1, 0.075, 0.5), (0.11, 0.03, 0.13), "gear", wl)       # ginocchiera
    # stivale: gambale + piede + suola
    sweep([(sx * 0.10, -0.012, 0.22), (sx * 0.10, -0.015, 0.14), (sx * 0.10, -0.016, 0.085)], [(0.062, 0.064), (0.066, 0.068), (0.072, 0.074)], "boot", chain_w([(sx * 0.1, 0, 0.5), (sx * 0.1, -0.015, 0.095), (sx * 0.1, 0.1, 0.05)], [f"shin.{nm}", f"foot.{nm}"], 0.03), D(10, 6), True, False)
    wfo = rigid(f"foot.{nm}")
    sweep([(sx * 0.10, -0.035, 0.075), (sx * 0.10, 0.03, 0.065), (sx * 0.10, 0.10, 0.052), (sx * 0.10, 0.18, 0.038)], [(0.048, 0.05), (0.054, 0.058), (0.057, 0.05), (0.05, 0.04)], "boot", wfo, D(10, 6), True, True, up=(0, 0, 1))
    box((sx * 0.10, 0.07, 0.011), (0.104, 0.232, 0.02), "plastic", wfo, bev=0.004)

# ---- testa, volto (occhi chiusi, naso, bocca, orecchie)
HEAD0 = len(bm.verts)
sweep([(0, 0.04, 1.50), (0, 0.055, 1.58), (0, 0.065, 1.66)], [(0.058, 0.06), (0.052, 0.054), (0.05, 0.052)], "skin", wf_neck, D(10, 6), False, False, lump=0.06, seed=2)
HC = V((0, 0.07, 1.735))
blob(HC, (0.080, 0.100, 0.098), "skin", wf_head, D(16, 8), D(12, 6), 0.03, 9, (0.12, 0, 0))
blob((0, 0.12, 1.69), (0.068, 0.07, 0.085), "skin", wf_head, D(14, 7), D(10, 5), 0.02, 3)
jaw_pts = [(-0.068, 0.04, 1.68), (-0.06, 0.10, 1.625), (-0.03, 0.15, 1.605), (0.0, 0.165, 1.600), (0.03, 0.15, 1.605), (0.06, 0.10, 1.625), (0.068, 0.04, 1.68)]
sweep(jaw_pts, [(0.016, 0.016), (0.026, 0.024), (0.03, 0.026), (0.03, 0.026), (0.03, 0.026), (0.026, 0.024), (0.016, 0.016)], "skin", wf_jaw, D(8, 5), True, True)
for sx in (1, -1):
    blob((sx * 0.085, 0.05, 1.70), (0.012, 0.026, 0.036), "skin", wf_head, 8, 5, 0.1, 4)                # orecchio
    if MUMMY:
        # occhiaie scavate, palpebre raggrinzite, zigomi sporgenti
        blob((sx * 0.034, 0.172, 1.72), (0.026, 0.02, 0.022), "blood", wf_head, 8, 5)
        blob((sx * 0.034, 0.186, 1.722), (0.027, 0.01, 0.014), "skin", wf_head, 8, 5, 0.2, 6)
        blob((sx * 0.056, 0.15, 1.68), (0.03, 0.03, 0.022), "skin", wf_head, 8, 5, 0.12, 7)
    else:
        blob((sx * 0.034, 0.177, 1.72), (0.021, 0.012, 0.011), "skin", wf_head, 8, 5, 0.1, 6)              # palpebra chiusa
        blob((sx * 0.034, 0.183, 1.718), (0.018, 0.005, 0.0045), "blood", wf_head, 6, 3)                    # linea delle ciglia
        blob((sx * 0.056, 0.152, 1.675), (0.03, 0.03, 0.024), "skin", wf_head, 8, 5, 0.1, 8)               # zigomo
    blob((sx * 0.034, 0.185, 1.748), (0.026, 0.012, 0.007), "hair", wf_head, 6, 3)                          # sopracciglio
    blob((sx * 0.013, 0.205, 1.655), (0.007, 0.01, 0.006), "blood", wf_head, 5, 3)                          # narice
sweep([(0, 0.168, 1.725), (0, 0.19, 1.69), (0, 0.205, 1.662)], [(0.011, 0.012), (0.014, 0.016), (0.019, 0.02)], "skin", wf_head, 8, True, True)
blob((0, 0.207, 1.655), (0.014, 0.014, 0.012), "skin", wf_head, 7, 4)
blob((0, 0.163, 1.745), (0.062, 0.02, 0.014), "skin", wf_head, 10, 5, 0.1, 12)                              # arcata sopraccigliare
# bocca
if MUMMY:
    blob((0, 0.178, 1.632), (0.034, 0.012, 0.018), "lip", wf_head, 8, 5)                                      # labbra ritirate
    for i in range(6):
        box((-0.0175 + i * 0.007, 0.188, 1.628), (0.0065, 0.008, 0.015), "bone", wf_head)                     # denti superiori scoperti
    for i in range(6):
        box((-0.0175 + i * 0.007, 0.178, 1.608), (0.0065, 0.007, 0.012), "bone", wf_jaw)
else:
    blob((0, 0.186, 1.634), (0.029, 0.011, 0.007), "lip", wf_head, 8, 4)
    blob((0, 0.182, 1.616), (0.026, 0.011, 0.007), "lip", wf_jaw, 8, 4)
    blob((0, 0.188, 1.624), (0.020, 0.005, 0.003), "blood", wf_head, 6, 3)                                    # fessura della bocca
# capelli / copricapo
if KIND == "exp":
    blob((0, 0.07, 1.78), (0.088, 0.106, 0.07), "gear", wf_head, D(12, 6), D(7, 4), 0.03, 3, (0.12, 0, 0))         # cappellino
    box((0, 0.185, 1.775), (0.15, 0.08, 0.012), "gear", wf_head, rot=(0.28, 0, 0))
    box((0, 0.146, 1.808), (0.05, 0.026, 0.022), "plastic", wf_head)
    box((0, 0.1605, 1.808), (0.034, 0.006, 0.014), "led", wf_head)
    for sx in (1, -1):      # cuffia con microfono
        sweep([(sx * 0.085, 0.05, 1.71), (sx * 0.102, 0.05, 1.71), (sx * 0.112, 0.05, 1.71)], [(0.042, 0.036), (0.046, 0.04), (0.044, 0.038)], "plastic", wf_head, 8, True, True, up=(0, 0, 1))
    sweep([(-0.105, 0.05, 1.745), (-0.09, 0.05, 1.82), (0.0, 0.05, 1.845), (0.09, 0.05, 1.82), (0.105, 0.05, 1.745)], [(0.006, 0.006)] * 5, "plastic", wf_head, 4, True, True, up=(0, 1, 0))
    strand((-0.108, 0.07, 1.70), (-0.035, 0.18, 1.625), 0.003, "plastic", wf_head, V((0, 0.02, -0.03)), 4, 3)
    blob((-0.032, 0.184, 1.622), (0.009, 0.009, 0.009), "plastic", wf_head, 5, 3)
elif KIND == "uni":
    blob((0, 0.07, 1.79), (0.098, 0.12, 0.085), "hair", wf_head, D(12, 6), D(8, 4), 0.1, 14, (0.12, 0, 0))        # ushanka: pelliccia
    for sx in (1, -1):
        box((sx * 0.092, 0.05, 1.72), (0.03, 0.09, 0.1), "hair", wf_head, rot=(0, 0, sx * 0.1))                   # paraorecchie abbassati
    blob((0, 0.17, 1.815), (0.022, 0.01, 0.022), "accent", wf_head, 8, 4)                                         # stella
else:
    blob((0, 0.05, 1.755), (0.084, 0.104, 0.085), "hair", wf_head, D(12, 6), D(8, 4), 0.1, 15, (0.12, 0, 0))
    for sx in (1, -1):
        blob((sx * 0.079, 0.07, 1.72), (0.014, 0.04, 0.04), "hair", wf_head, 6, 4, 0.1, 3)
if KIND == "coat":      # occhiali (montatura sottile)
    for sx in (1, -1):
        sweep([(sx * 0.036, 0.192, 1.74), (sx * 0.054, 0.19, 1.725), (sx * 0.052, 0.19, 1.705), (sx * 0.034, 0.192, 1.698), (sx * 0.018, 0.194, 1.718), (sx * 0.036, 0.192, 1.74)],
              [(0.0017, 0.0017)] * 6, "plastic", wf_head, 4, True, True)
    sweep([(-0.016, 0.194, 1.722), (0.016, 0.194, 1.722)], [(0.0017, 0.0017)] * 2, "plastic", wf_head, 4, True, True)

# ---- accessori e vestiario specifico
wf_c = rigid("chest")
if KIND == "haz":      # la testa sta tutta dentro il cappuccio: via la geometria del volto, resta cappuccio + visiera
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=list(bm.verts)[HEAD0:], context="VERTS")
    blob((0, 0.07, 1.745), (0.118, 0.138, 0.132), "top", wf_head, D(16, 8), D(12, 6), 0.05, 41 + SEED)
    sweep([(0, 0.04, 1.49), (0, 0.055, 1.56), (0, 0.07, 1.66)], [(0.17, 0.12), (0.125, 0.11), (0.105, 0.11)], "top", wf_neck, D(14, 8), False, False, lump=0.06, seed=43 + SEED)   # mantellina del cappuccio
    blob((0, 0.182, 1.725), (0.082, 0.036, 0.064), "visor", wf_head, D(14, 8), D(8, 5), 0.0, 1)
    ring = [(0.087 * math.cos(a), 0.19 - 0.012 * abs(math.cos(a)), 1.725 + 0.069 * math.sin(a)) for a in [i * math.pi / 8 for i in range(17)]]
    sweep(ring, [(0.008, 0.008)] * len(ring), "gear", wf_head, 5, False, False, up=(0, 1, 0))
    for sx in (1, -1):      # filtri del respiratore sotto la visiera
        sweep([(sx * 0.036, 0.165, 1.64), (sx * 0.055, 0.215, 1.625)], [(0.028, 0.028), (0.028, 0.028)], "gear", wf_head, D(10, 6), True, True, up=(0, 0, 1))
    for sx in (1, -1):      # nastro adesivo su polsi e caviglie
        nm = "R" if sx > 0 else "L"
        sweep([(sx * 0.229, 0.018, 0.975), (sx * 0.23, 0.021, 0.93)], [(0.05, 0.05)] * 2, "accent", chain_w([V((sx * 0.215, 0.0, 1.19)), V((sx * 0.23, 0.02, 0.935)), V((sx * 0.235, 0.04, 0.74))], [f"forearm.{nm}", f"hand.{nm}"], 0.04), D(10, 6), True, True)
        sweep([(sx * 0.10, -0.012, 0.25), (sx * 0.10, -0.014, 0.19)], [(0.069, 0.071)] * 2, "accent", rigid(f"shin.{nm}"), D(10, 6), True, True)
    sweep([(0, 0.0, 0.955), (0, 0.0, 1.01)], [(0.182, 0.122)] * 2, "accent", wf_hips, SD, True, True)      # nastro in vita
    box((0.0, 0.124, 1.27), (0.022, 0.012, 0.48), "gear", wf_torso)      # patta della cerniera
    box((0.105, 0.128, 1.34), (0.085, 0.008, 0.085), "bone", wf_chest)    # contrassegno: tre anelli neri su fondo chiaro
    for a in (math.pi / 2, math.pi * 7 / 6, math.pi * 11 / 6):
        cx, cz = 0.105 + 0.017 * math.cos(a), 1.34 + 0.017 * math.sin(a)
        rg = [(cx + 0.015 * math.cos(t), 0.134, cz + 0.015 * math.sin(t)) for t in [i * math.pi / 5 for i in range(11)]]
        sweep(rg, [(0.0035, 0.0035)] * 11, "gear", wf_chest, 4, False, False, up=(0, 1, 0))
    if PACK:      # bombola dell'aria sulla schiena con tubo
        sweep([(0, -0.175, 1.10), (0, -0.175, 1.46)], [(0.075, 0.075)] * 2, "gear", wf_c, D(12, 8), True, True, up=(0, 1, 0))
        box((0, -0.12, 1.28), (0.2, 0.03, 0.3), "accent", wf_c)
        sweep([(0.03, -0.17, 1.47), (0.14, -0.05, 1.56), (0.13, 0.10, 1.54), (0.055, 0.19, 1.63)], [(0.011, 0.011)] * 4, "gear", wf_c, 6, True, True, up=(0, 0, 1))
elif KIND == "exp":
    # zaino con patta, tasche e spallacci (portato sulla schiena)
    if PACK:
        box((0.0, -0.16, 1.30), (0.31, 0.16, 0.42), "gear", wf_c, bev=0.02)
        box((0.0, -0.17, 1.50), (0.29, 0.17, 0.08), "gear", wf_c, rot=(-0.12, 0, 0), bev=0.02)
        box((0.0, -0.245, 1.34), (0.21, 0.03, 0.24), "gear", wf_c)
        box((0.0, -0.25, 1.34), (0.17, 0.012, 0.10), "accent", wf_c)
        for sx in (1, -1):
            box((sx * 0.18, -0.15, 1.18), (0.07, 0.09, 0.18), "gear", wf_c)
            sweep([(sx * 0.12, -0.08, 1.50), (sx * 0.13, 0.10, 1.51), (sx * 0.115, 0.125, 1.32), (sx * 0.10, 0.10, 1.12)], [(0.026, 0.01)] * 4, "gear", wf_c, 6, True, True, up=(0, 0, 1))
    # radio sul petto con antenna
    box((0.105, 0.14, 1.36), (0.085, 0.042, 0.13), "plastic", wf_c, bev=0.005)
    box((0.105, 0.162, 1.39), (0.05, 0.008, 0.035), "led", wf_c)
    strand((0.13, 0.14, 1.42), (0.15, 0.12, 1.62), 0.005, "plastic", wf_c, V((0, 0.02, 0)), 4, 3)
    # bande riflettenti sul busto e sui polpacci
    for zz in (1.14, 1.19):
        box((0.0, 0.113, zz), (0.37, 0.012, 0.022), "refl", wf_torso)
    for sx in (1, -1):
        box((sx * 0.1, 0.07, 0.30), (0.12, 0.014, 0.022), "refl", chain_w([(sx * 0.1, 0, 0.5), (sx * 0.1, 0.0, 0.2), (sx * 0.1, 0, 0.1)], [f"shin.{'R' if sx > 0 else 'L'}", f"foot.{'R' if sx > 0 else 'L'}"], 0.03))
    box((0, 0.0, 0.93), (0.36, 0.23, 0.045), "gear", wf_hips, bev=0.008)       # cintura
    box((0.16, 0.06, 0.88), (0.10, 0.07, 0.12), "gear", wf_hips)              # tasca da cintura
elif KIND == "uni":
    box((0, 0.0, 0.985), (0.36, 0.24, 0.05), "gear", wf_hips, bev=0.008)       # cinturone
    box((0, 0.121, 0.985), (0.055, 0.016, 0.045), "bone", wf_hips)             # fibbia con stella
    box((0.0, 0.129, 0.985), (0.02, 0.008, 0.02), "accent", wf_hips)
    box((-0.14, 0.095, 0.93), (0.07, 0.04, 0.12), "gear", wf_hips)            # fondina
    for sx in (1, -1):
        box((sx * 0.065, 0.138, 1.50), (0.045, 0.01, 0.035), "accent", wf_chest, rot=(0, 0, sx * 0.3))   # mostrine sul colletto
        box((sx * 0.1, 0.122, 1.37), (0.085, 0.018, 0.085), "top", wf_chest, bev=0.004)
    box((0.0, 0.129, 1.35), (0.012, 0.01, 0.34), "bone", wf_torso)
elif KIND == "ovr":
    box((0, 0.0, 0.98), (0.35, 0.235, 0.045), "gear", wf_hips, bev=0.008)       # cintura di tela
    for zz in (1.10, 1.15):
        box((0.0, 0.111, zz), (0.37, 0.012, 0.028), "accent", wf_torso)        # fasce rifrangenti
    for sx in (1, -1):
        box((sx * 0.1, 0.07, 0.36), (0.12, 0.014, 0.026), "accent", chain_w([(sx * 0.1, 0, 0.5), (sx * 0.1, 0.0, 0.2), (sx * 0.1, 0, 0.1)], [f"shin.{'R' if sx > 0 else 'L'}", f"foot.{'R' if sx > 0 else 'L'}"], 0.03))
    box((-0.1, 0.13, 1.39), (0.058, 0.01, 0.026), "bone", wf_chest)             # targhetta col nome
    box((0.1, 0.125, 1.16), (0.07, 0.014, 0.014), "plastic", wf_torso)
else:   # camice: falde fino al ginocchio, bottoni, taschino con penna, tesserino
    sweep([(0, 0.0, 0.98), (0, 0.0, 0.86)], [(0.185, 0.122), (0.19, 0.126)], "top", wf_hips, SD, True, True)
    for sx in (1, -1):
        nm = "R" if sx > 0 else "L"
        wl2 = chain_w([(sx * 0.095, 0, 1.0), (sx * 0.095, 0.0, 0.93), (sx * 0.10, 0.01, 0.50)], ["hips", f"thigh.{nm}"], 0.07)
        sweep([(sx * 0.09, 0.005, 0.93), (sx * 0.095, 0.01, 0.80), (sx * 0.10, 0.02, 0.68), (sx * 0.10, 0.025, 0.56)], [(0.118, 0.128), (0.125, 0.134), (0.13, 0.138), (0.134, 0.14)], "top", wl2, SD, False, False, lump=0.04, seed=9 + SEED + sx)
    for k in range(4):
        box((0, 0.121, 1.22 - 0.1 * k), (0.016, 0.008, 0.016), "bone", wf_torso)
    box((0.115, 0.122, 1.36), (0.075, 0.014, 0.065), "top", wf_chest)          # taschino
    box((0.125, 0.13, 1.385), (0.008, 0.008, 0.06), "accent", wf_chest)         # penna
    box((-0.1, 0.123, 1.34), (0.045, 0.008, 0.065), "bone", wf_chest)           # tesserino
    box((-0.1, 0.128, 1.355), (0.032, 0.004, 0.02), "accent", wf_chest)

# ---- segni dell'infezione (solo spedizione di oggi): fili e bozzoli di seta, morsi, pustole
if KIND == "exp" or INF:
    wf_s = chain_w([(0, 0, 0.93), (0, 0.02, 1.28), (0, 0.03, 1.50)], ["hips", "chest"], 0.1)
    for (a, b, bow) in ((((0.18, 0.08, 1.50), (0.24, 0.08, 1.12), V((0.04, 0.05, 0))), ((-0.17, 0.08, 1.48), (-0.23, 0.09, 1.10), V((-0.04, 0.05, 0))),
                        ((0.06, 0.12, 1.52), (0.13, 0.13, 1.08), V((0.03, 0.05, 0))), ((-0.07, -0.1, 1.55), (-0.04, -0.2, 1.02), V((0, -0.06, 0)))))[:3 if POSE == "side" else 4]:      # sul fianco il filo della schiena restava teso a mezz'aria
        strand(a, b, 0.0045, "silk", wf_s, bow, 3, 3)
    for i in range(D(6, 2)):
        ang = rnd.uniform(-1.4, 1.4)
        strand((0.0, 0.1, 1.83), (0.12 * math.sin(ang), 0.1 + 0.12 * math.cos(ang), 1.70 - rnd.random() * 0.1), 0.0035, "silk", wf_head, V((0, 0.02, -0.02)), 3, 2)
    if PACK and not INF:
        blob((0.0, -0.215, 1.34), (0.17, 0.05, 0.17), "silk", wf_c, D(10, 6), D(6, 4), 0.25, 6 + SEED)          # bozzolo sullo zaino
    blob((0.05, 0.1, 1.10), (0.11, 0.04, 0.07), "silk", wf_torso, D(10, 6), D(6, 4), 0.28, 8 + SEED)           # sul ventre
    for (a, b, bow) in (((0.0, 0.118, 1.15), (0.1, 0.125, 1.06), V((0.0, 0.02, 0.0))), ((0.1, 0.121, 1.14), (0.0, 0.126, 1.05), V((0.0, 0.02, 0.0)))):      # Vene rosso scuro sul bozzolo, come le uova del nido
        strand(a, b, 0.0028, "blood", wf_torso, bow, 3, 3)
    wl_r = chain_w([(0.095, 0, 0.93), (0.10, 0.01, 0.50), (0.10, -0.015, 0.095)], ["thigh.R", "shin.R"], 0.06)
    blob((0.10, 0.065, 0.60), (0.045, 0.03, 0.12), "silk", wl_r, D(8, 5), D(6, 4), 0.3, 18)
    blob((0.10, 0.04, 0.27), (0.05, 0.04, 0.09), "silk", wl_r, D(8, 5), D(6, 4), 0.3, 19)
    wl_l = chain_w([(-0.095, 0, 0.93), (-0.10, 0.01, 0.50), (-0.10, -0.015, 0.095)], ["thigh.L", "shin.L"], 0.06)
    blob((-0.10, 0.065, 0.42), (0.045, 0.03, 0.08), "silk", wl_l, D(8, 5), D(6, 4), 0.3, 20)
    # morsi: coppie di fori su collo e avambraccio, con gonfiore scuro
    for (c, r) in (((0.04, 0.095, 1.56), 0.012), ((0.058, 0.09, 1.555), 0.012)):
        blob(c, (r, r, r), "blood", wf_neck, 6, 4, 0.2, 3)
    blob((0.05, 0.09, 1.553), (0.034, 0.022, 0.03), "skin", wf_neck, 7, 4, 0.2, 5)
    wfa = chain_w([V((-0.215, 0.0, 1.19)), V((-0.23, 0.02, 0.935)), V((-0.235, 0.04, 0.74))], ["forearm.L", "hand.L"], 0.05)
    for (c, r) in (((-0.237, 0.03, 0.88), 0.011), ((-0.226, 0.06, 0.865), 0.011)):
        blob(c, (r, r, r), "blood", wfa, 6, 4, 0.2, 4)
    for (px, py, pz, pr) in ((0.075, 0.15, 1.69, 0.012), (-0.06, 0.16, 1.73, 0.01), (0.07, 0.06, 1.66, 0.014), (0.0, 0.17, 1.76, 0.009)):
        blob((px, py, pz), (pr, pr, pr), "skin", wf_head, 6, 4, 0.3, int(abs(px) * 100))        # pustole
    sweep([(0.03, 0.172, 1.635), (0.035, 0.18, 1.60), (0.03, 0.172, 1.572)], [(0.004, 0.004)] * 3, "blood", wf_jaw, 4, True, True)    # filo di sangue dalla bocca
elif KIND != "haz":
    # sovietici: macchia scura attorno a bocca e collo (intossicazione), niente altro che riveli la causa
    sweep([(0.012, 0.19, 1.628), (0.014, 0.19, 1.60), (0.01, 0.184, 1.575)], [(0.008, 0.004)] * 3, "blood", wf_jaw, 4, True, True)

# --- infetto abbattuto: deformazioni e ferite
if INF:
    wf_ia = chain_w([V((-0.215, 0.0, 1.19)), V((-0.23, 0.02, 0.935)), V((-0.235, 0.04, 0.74))], ["forearm.L", "hand.L"], 0.05)
    sweep([(-0.225, 0.03, 1.14), (-0.245, 0.04, 0.93), (-0.255, 0.05, 0.76)], [(0.062, 0.062), (0.09, 0.085), (0.06, 0.056)], "skin", wf_ia, D(10, 6), True, True, lump=0.3, seed=21 + SEED)     # avambraccio ipertrofico
    for k in range(-1, 2):      # artigli d'osso scuro
        strand((-0.255 + 0.032 * k, 0.05, 0.74), (-0.265 + 0.05 * k, 0.085, 0.57), 0.009, "bone", wf_ia, V((0, 0.01, 0.0)), 4, 3)
    for (a, b, bow) in (((-0.22, 0.04, 1.12), (-0.25, 0.1, 0.84), V((0.0, 0.03, 0.0))), ((-0.27, 0.0, 1.10), (-0.28, 0.04, 0.80), V((-0.02, 0.0, 0.0)))):
        strand(a, b, 0.0035, "blood", wf_ia, bow, 3, 3)       # vene scure sul braccio
    wf_ic = chain_w([(0, 0, 0.93), (0, 0.02, 1.28), (0, 0.03, 1.50)], ["hips", "chest"], 0.1)
    if POSE.startswith("prone"):
        for (sx, zz, ln) in ((-0.07, 1.42, 0.17), (0.06, 1.35, 0.20), (-0.05, 1.27, 0.14), (0.08, 1.21, 0.12), (0.0, 1.47, 0.15)):      # spine d'osso che escono dalla schiena (il camice e' strappato)
            sweep([(sx, -0.10, zz), (sx * 1.2, -0.10 - ln * 0.6, zz + 0.03), (sx * 1.3, -0.10 - ln, zz + 0.05)], [(0.022, 0.022), (0.012, 0.012), (0.002, 0.002)], "bone", wf_ic, 5, True, True)
        blob((0.0, -0.105, 1.30), (0.10, 0.025, 0.16), "blood", wf_ic, D(10, 6), D(6, 4), 0.35, 31 + SEED)      # carne scura attorno alle spine
        for (px, pz) in ((0.05, 1.12), (-0.08, 1.2)):      # fori di proiettile sulla schiena
            blob((px, -0.108, pz), (0.016, 0.01, 0.016), "blood", wf_ic, 6, 4, 0.2, 5)
    else:
        blob((0.01, 0.112, 1.33), (0.115, 0.03, 0.15), "blood", wf_ic, D(10, 6), D(6, 4), 0.35, 33 + SEED)        # petto squarciato dalla crescita
        for k in range(3):      # costole sporgenti
            sweep([(-0.07, 0.125, 1.25 + 0.065 * k), (0.0, 0.14, 1.265 + 0.065 * k), (0.07, 0.125, 1.25 + 0.065 * k)], [(0.009, 0.009)] * 3, "bone", wf_ic, 5, True, True)
        blob((-0.04, 0.15, 1.34), (0.05, 0.03, 0.05), "silk", wf_ic, D(8, 5), D(6, 4), 0.35, 34 + SEED)
        for (px, pz) in ((0.09, 1.20), (-0.1, 1.12), (0.0, 1.05)):      # fori di proiettile sul petto
            blob((px, 0.124, pz), (0.016, 0.01, 0.016), "blood", wf_ic, 6, 4, 0.2, 5)
    sweep([(0.03, 0.172, 1.635), (0.04, 0.18, 1.58), (0.035, 0.172, 1.50)], [(0.006, 0.006)] * 3, "blood", wf_jaw, 4, True, True)       # bava scura dalla bocca

# ------------------------------------------------------------------ UV a proiezione a scatola (texture tileable) sulle coordinate di riposo
UVS = 1.0 / 0.55
for f in bm.faces:
    n = f.normal
    ax = max(range(3), key=lambda i: abs(n[i]))
    for l in f.loops:
        p = l.vert.co
        uv = (p.y, p.z) if ax == 0 else ((p.x, p.z) if ax == 1 else (p.x, p.y))
        l[uvl].uv = (uv[0] * UVS + (f.material_index * 0.137), uv[1] * UVS)

# ----------------------------------------------------------------- parti: 1 testa, 2/3 mano R/L, 4/5 gomito R/L, 6/7 braccio R/L, 8/9 piede R/L, 10/11 ginocchio R/L, 12/13 gamba R/L, 0 tronco
def _part(v):
    if not v[dl]:
        return 0
    nm = BONES[max(v[dl].items(), key=lambda kv: kv[1])[0]][0]
    k = 0 if nm.endswith(".R") else 1
    if nm in ("head", "jaw"):
        return 1
    if nm.startswith(("hand", "forearm", "upper_arm", "shoulder")):
        if nm.startswith("hand"):
            return 2 + k
        if (v.co - V(((1 - 2 * k) * 0.215, 0.0, 1.19))).length < 0.085:
            return 4 + k
        return 6 + k
    if nm.startswith("foot"):
        return 8 + k
    if nm.startswith(("thigh", "shin")):
        return (10 if (v.co - V(((1 - 2 * k) * 0.10, 0.01, 0.50))).length < 0.09 else 12) + k
    return 0

for f in bm.faces:
    for l in f.loops:
        l[uvp].uv = ((_part(l.vert) + 0.5) / 16.0, 0.5)

# ------------------------------------------------------------------ POSE
# angoli in gradi (rx, ry, rz) nel sistema di riferimento del genitore del corpo in piedi (+Y davanti, +Z su, +X a destra del corpo).
# Arti verso il basso: rx+ = in avanti; ry- = allontana il lato destro (ry+ il sinistro); rz+ = ruota verso sinistra.
# Gomito: avambraccio rx+ = flessione. Ginocchio: stinco rx- = flessione. Busto/collo/testa (verso l'alto): rx- = in avanti, rz+ = gira a sinistra, ry+ = inclina a destra.
# 'root' = (pitch, roll, yaw, dx, dy, dz): pitch -90 prono, +90 supino; poi il corpo e' appoggiato al pavimento (minimo z = 0).
POSES = {
    # supino disteso, un braccio aperto, l'altro sul petto, un ginocchio piegato, testa girata
    "supine_a": dict(root=(90, 0, 180, 0, 0, 0), rot={"head": (6, 0, 28), "neck": (4, 0, 8), "spine": (0, -4, -6),
        "upper_arm.R": (-18, -52, 0), "forearm.R": (8, 0, 12), "hand.R": (0, 0, 14),
        "upper_arm.L": (14, 22, 20), "forearm.L": (78, 0, 20), "hand.L": (0, 0, 0),
        "thigh.R": (6, -14, -8), "shin.R": (-4, 0, 0), "foot.R": (10, 0, 14),
        "thigh.L": (16, 22, 34), "shin.L": (-34, 0, 0), "foot.L": (14, 0, -26)}),
    # supino con la mano alla gola (asfissia), gambe lievemente divaricate, testa rovesciata
    "supine_b": dict(root=(90, 0, 180, 0, 0, 0), rot={"head": (22, 0, -14), "neck": (10, 0, 0), "spine": (6, 0, 4), "chest": (4, 0, 0),
        "upper_arm.R": (62, -6, 0), "forearm.R": (112, 0, 22), "hand.R": (-18, 0, 0),
        "upper_arm.L": (-14, 32, 0), "forearm.L": (10, 0, 0), "hand.L": (0, 0, 8),
        "thigh.R": (4, -18, 0), "shin.R": (-2, 0, 0), "foot.R": (8, 0, 20),
        "thigh.L": (6, 16, 12), "shin.L": (-14, 0, 0), "foot.L": (16, 0, -28)}),
    # prono, un braccio teso sopra la testa (cercava di arrivare alla porta), l'altro piegato sotto, testa di lato, una gamba piegata
    "prone_a": dict(root=(-90, 0, 180, 0, 0, 0), rot={"head": (0, 0, 70), "neck": (-4, 0, 14), "spine": (6, 0, 4),
        "upper_arm.R": (168, -8, 0), "forearm.R": (-6, 0, 0), "hand.R": (0, 0, 0),
        "upper_arm.L": (-30, 8, 0), "forearm.L": (92, 0, 0), "hand.L": (0, 0, 0),
        "thigh.R": (-8, -8, 0), "shin.R": (-6, 0, 0), "foot.R": (-20, 0, 0),
        "thigh.L": (-6, 30, 0), "shin.L": (-26, 0, 0), "foot.L": (-22, 0, 8)}),
    # prono, braccia lungo il corpo e un po' discoste, testa girata a destra, gambe divaricate (caduto di faccia)
    "prone_b": dict(root=(-90, 0, 180, 0, 0, 0), rot={"head": (4, 0, -62), "neck": (0, 0, -10), "spine": (-4, 0, -4),
        "upper_arm.R": (-24, -34, 0), "forearm.R": (30, 0, 0), "hand.R": (0, 0, 0),
        "upper_arm.L": (-20, 38, 0), "forearm.L": (84, 0, 0), "hand.L": (0, 0, -14),
        "thigh.R": (-10, -20, 6), "shin.R": (-4, 0, 0), "foot.R": (-30, 0, 0),
        "thigh.L": (-6, 8, -4), "shin.L": (-12, 0, 0), "foot.L": (-26, 0, 0)}),
    # su un fianco, rannicchiato (posizione fetale), braccia strette al petto
    "side": dict(root=(0, 90, 180, 0, 0, 0), rot={"head": (-14, 0, 6), "neck": (-18, 0, 0), "spine": (-38, 0, 0), "chest": (-14, 0, 0),
        "upper_arm.R": (66, -14, 0), "forearm.R": (118, 0, 0), "hand.R": (0, 0, 0),
        "upper_arm.L": (50, 18, 0), "forearm.L": (120, 0, 0), "hand.L": (0, 0, 0),
        "thigh.R": (88, -6, 0), "shin.R": (-98, 0, 0), "foot.R": (14, 0, 0),
        "thigh.L": (62, 8, 0), "shin.L": (-104, 0, 0), "foot.L": (14, 0, 0)}),
    # seduto a terra con la schiena alla parete (parete a -Y), testa reclinata di lato, mani in grembo e a terra
    "sit_wall": dict(root=(0, 0, 0, 0, 0, -0.80), rot={"head": (-8, 12, 18), "neck": (-6, 8, 8), "spine": (-6, 0, 0), "chest": (-4, 0, 0),
        "thigh.R": (92, -6, 0), "shin.R": (-4, 0, 6), "foot.R": (-8, 0, 12),
        "thigh.L": (86, 10, 0), "shin.L": (-22, 0, -4), "foot.L": (-8, 0, -14),
        "upper_arm.R": (12, -6, 0), "forearm.R": (44, 0, 0), "hand.R": (0, 0, 0),
        "upper_arm.L": (36, 16, 0), "forearm.L": (66, 0, 0), "hand.L": (0, 0, 0)}),
    # Seduto su una sedia (ginocchia a 90 gradi, piedi a terra), accasciato in avanti con le braccia sul tavolo (mensa, ultimo pasto); il sedile sta sotto il bacino (quota 0,47)
    "sit_table": dict(root=(0, 0, 0, 0, 0, 0), rot={"head": (-16, 6, 14), "neck": (-12, 0, 8), "spine": (-30, 0, 0), "chest": (-24, 0, 0),
        "thigh.R": (90, -4, 0), "shin.R": (-90, 0, 0), "foot.R": (0, 0, 0),
        "thigh.L": (90, 5, 0), "shin.L": (-90, 0, 0), "foot.L": (0, 0, -6),
        "upper_arm.R": (58, -6, 0), "forearm.R": (46, 0, 0), "hand.R": (-12, 0, 0),
        "upper_arm.L": (70, 8, 0), "forearm.L": (54, 0, 0), "hand.L": (-10, 0, 0)}),
    # seduto su uno sgabello davanti a un cabinato: busto appena chino, testa reclinata di lato, braccia che penzolano
    "sit_stool": dict(root=(0, 0, 0, 0, 0, 0), rot={"head": (-14, 10, 24), "neck": (-10, 6, 10), "spine": (-14, 0, 4), "chest": (-10, 0, 0),
        "thigh.R": (84, -8, 0), "shin.R": (-84, 0, 0), "foot.R": (0, 0, 8),
        "thigh.L": (88, 10, 0), "shin.L": (-70, 0, 0), "foot.L": (-10, 0, -10),
        "upper_arm.R": (24, -10, 0), "forearm.R": (60, 0, 0), "hand.R": (-14, 0, 0),
        "upper_arm.L": (6, 8, 0), "forearm.L": (6, 0, 0), "hand.L": (0, 0, 0)}),
    # seduto contro la parete, accasciato su un lato, gambe raccolte, un braccio a terra
    "sit_wall2": dict(root=(0, 0, 0, 0, 0, -0.80), rot={"head": (-14, 22, 4), "neck": (-8, 14, 0), "spine": (-14, 14, 0), "chest": (-6, 10, 0),
        "thigh.R": (92, -18, -10), "shin.R": (-34, 0, 14), "foot.R": (-10, 0, 24),
        "thigh.L": (80, 14, 0), "shin.L": (-32, 0, 0), "foot.L": (-4, 0, -22),
        "upper_arm.R": (60, -8, 0), "forearm.R": (88, 0, 0), "hand.R": (0, 0, 0),
        "upper_arm.L": (0, 36, 0), "forearm.L": (10, 0, 0), "hand.L": (0, 0, 0)}),
}
spec = POSES[POSE]

def rot_about(p, e):
    R = Euler(tuple(math.radians(a) for a in e), "XYZ").to_matrix().to_4x4()
    return Matrix.Translation(V(p)) @ R @ Matrix.Translation(-V(p))

DM = {}
for nm, par, h, t in BONES:
    if nm == "root":
        pr = spec["root"]
        DM[nm] = Matrix.Translation(V((pr[3], pr[4], 0))) @ rot_about((0, 0, 0.93), (pr[0], pr[1], pr[2]))
    else:
        DM[nm] = DM[par] @ rot_about(h, spec["rot"].get(nm, (0, 0, 0)))

# ----------------------------------------------------------------- GRAVITA'
# Le braccia non sono piu' quelle scritte in POSES: gli angoli di spalla, gomito e polso sono calcolati cercando il punto di riposo, cioe' il minimo di energia potenziale
# (braccio il piu' in basso possibile) senza entrare nel pavimento, nella parete, nel tavolo o nel corpo (capsule su tronco, testa e gambe). La mano tende alla mira di REST
# (variante della posa: dove e' scivolata la mano). Vale per tutte le pose e tutti i KIND.
def _snap(chain, pivot, parts, sup, tol=0.015):
    """dev FF: la mesh vera di mano/gomito/piede deve toccare: ruota l'arto attorno a spalla/anca (a passi di 1 grado) finche' lo stacco e' sotto tol"""
    vs = [v for v in bm.verts if _part(v) in parts]
    if not vs:
        return
    gap = lambda: min(q.z - sup(q) for q in (pose_co(v.co, v[dl]) for v in vs))
    end = sum((pose_co(v.co, v[dl]) for v in vs), V((0, 0, 0))) / len(vs)
    d = end - pivot
    ax = V((d.x, d.y, 0)).cross(V((0, 0, 1)))
    if ax.length < 1e-4:
        return
    ax.normalize()
    step = math.radians(1.0)
    if (Matrix.Rotation(step, 3, ax) @ d).z > d.z:
        step = -step
    R = Matrix.Translation(pivot) @ Matrix.Rotation(step, 4, ax) @ Matrix.Translation(-pivot)
    for _i in range(35):
        if gap() <= tol:
            break
        for b in chain:
            DM[b] = R @ DM[b]
    Ri = R.inverted()
    for _i in range(25):      # nessuna compenetrazione: se l'arto va sotto la superficie risale
        if gap() >= -0.012:
            break
        for b in chain:
            DM[b] = Ri @ DM[b]

ARM_BONES = {"shoulder.R", "shoulder.L", "upper_arm.R", "upper_arm.L", "forearm.R", "forearm.L", "hand.R", "hand.L"}

def pose_co(co, wmap):
    acc = [[0.0] * 4 for _ in range(4)]
    tw = 0.0
    for gi, w in wmap.items():
        m = DM[BONES[gi][0]]
        for i in range(4):
            for j in range(4):
                acc[i][j] += m[i][j] * w
        tw += w
    if tw < 1e-6:
        return DM["root"] @ co
    return Matrix([[acc[i][j] / tw for j in range(4)] for i in range(4)]) @ co

# il bacino dei seduti: il moncone sotto l'attaccatura delle gambe teneva il corpo sollevato e le gambe a mezz'aria
if POSE.startswith("sit_"):
    hip_i = [i for i, b in enumerate(BONES) if b[0] == "hips"][0]
    for v in bm.verts:
        if v[dl].get(hip_i, 0.0) > 0.6 and v.co.z < 0.90:
            v.co.z = 0.90 - (0.90 - v.co.z) * 0.15

arm_i = {i for i, b in enumerate(BONES) if b[0] in ARM_BONES}
LEG_BONES = ("thigh.R", "thigh.L", "shin.R", "shin.L", "foot.R", "foot.L")
ON_CHAIR = POSE in ("sit_table", "sit_stool")      # sedia o sgabello: gambe a 90 gradi e piedi a terra come scritte in POSES
LYING = POSE.startswith(("supine", "prone", "side"))
skip_i = {i for i, b in enumerate(BONES) if b[0] in ARM_BONES or b[0] in LEG_BONES or (LYING and b[0] in ("head", "neck", "jaw"))}
if ON_CHAIR:
    skip_i = set(arm_i)
body_pts = [pose_co(v.co, v[dl]) for v in bm.verts if sum(w for g, w in v[dl].items() if g in skip_i) < 0.3]
FLOOR = min(p.z for p in body_pts)      # quota su cui poggia il corpo (bacino e tronco): braccia, gambe e testa si appoggiano a questa
WALL = min(p.y for p in body_pts) if POSE.startswith("sit_wall") else None

def _jp(bone, p):
    return DM[bone] @ V(p)

def _seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (p - a - ab * t).length

def _solve(cost, a0, lim, seed, tries=1500):
    rr = random.Random(seed)
    cands = [a0] + [[rr.uniform(lo, hi) for lo, hi in lim] for _ in range(tries)]
    cands = [[min(max(x, lim[i][0]), lim[i][1]) for i, x in enumerate(c)] for c in cands]
    cands.sort(key=cost)
    best, bc = None, 1e18
    for c in cands[:8]:
        c = list(c)
        cc = cost(c)
        step = 24.0
        while step > 0.7:
            moved = False
            for i in range(len(c)):
                for d in (step, -step):
                    t = list(c)
                    t[i] = min(max(t[i] + d, lim[i][0]), lim[i][1])
                    tc = cost(t)
                    if tc < cc - 1e-5:
                        c, cc, moved = t, tc, True
            if not moved:
                step *= 0.5
        if cc < bc:
            best, bc = c, cc
    return best

# --- testa dei corpi distesi: il collo cede finche' la testa poggia (ne' sollevata ne' sotto il piano del busto)
if LYING:
    head_v = [v for v in bm.verts if sum(w for g, w in v[dl].items() if BONES[g][0] in ("head", "jaw")) > 0.6]
    nk0 = spec["rot"].get("neck", (0, 0, 0))

    def _head_at(dx):
        DM["neck"] = DM["chest"] @ rot_about(next(b[2] for b in BONES if b[0] == "neck"), (nk0[0] + dx, nk0[1], nk0[2]))
        for nm, par, h, t in BONES:
            if nm == "head" or par == "head":
                DM[nm] = DM[par] @ rot_about(h, spec["rot"].get(nm, (0, 0, 0)))
        return min(pose_co(v.co, v[dl]).z for v in head_v[::3])

    best_dx = min(range(-50, 51, 3), key=lambda d: abs(_head_at(d) - FLOOR) + 0.0004 * abs(d))
    _head_at(best_dx)

# --- gambe: stesso criterio delle braccia (ginocchia che cadono in fuori, talloni a terra); non sulle sedie
def _leg_points(S, a):
    sx = 1 if S == "R" else -1
    hp, kn, an = (sx * 0.10, 0, 0.90), (sx * 0.11, 0.01, 0.50), (sx * 0.11, -0.01, 0.09)
    T = DM["hips"] @ rot_about(hp, (a[0], a[1], a[2]))
    K = T @ rot_about(kn, (a[3], 0, 0))
    F = K @ rot_about(an, (a[4], 0, a[5]))
    H, N, A = T @ V(hp), T @ V(kn), K @ V(an)
    toe = F @ V((sx * 0.11, 0.17, 0.04))
    heel = F @ V((sx * 0.11, -0.05, 0.04))
    return [(H.lerp(N, 0.55), 0.092, 1.5, False), (N, 0.075, 1.2, True), (N.lerp(A, 0.5), 0.07, 1.0, True),
            (A, 0.068, 1.0, True), (heel, 0.055, 0.6, True), (toe, 0.05, 0.4, True)], A

_leg_caps = []

def settle_leg(S):
    sx = 1 if S == "R" else -1
    th, sh, ft = [spec["rot"].get(n + "." + S, (0, 0, 0)) for n in ("thigh", "shin", "foot")]
    a0 = [th[0], th[1], th[2], sh[0], ft[0], ft[2]]
    lim = ((-35, 130), (-55, 14) if S == "R" else (-14, 55), (-50, 50), (-135, 0), (-45, 30), (-55, 55))
    tgt = _leg_points(S, a0)[1]

    def cost(a):
        pts, A = _leg_points(S, a)
        e = 0.0
        for (p, r, wg, chk) in pts:
            e += wg * (p.z - FLOOR)
            pen = max(0.0, FLOOR + r - p.z)
            if WALL is not None:
                pen += max(0.0, WALL + r - p.y)
            if chk:
                for (ca, cb, cr) in _leg_caps:
                    pen += max(0.0, cr + r * 0.8 - _seg_dist(p, ca, cb))
            e += 60.0 * pen + 900.0 * pen * pen
        e += 2.0 * math.hypot(A.x - tgt.x, A.y - tgt.y)
        if POSE != "side":      # Arto senza tono = anca e piede ruotati in fuori, caviglia in flessione plantare
            e += 0.00045 * ((a[2] + 24.0 * sx) ** 2) * 0.35 + 0.00012 * (a[5] + 14.0 * sx) ** 2
            if LYING:
                e += 0.00018 * (a[4] + 28.0) ** 2
        e += 0.0006 * abs(a[2])
        e += 45.0 * max(0.0, pts[4][0].z - pts[4][1] - FLOOR - 0.0)      # Il tallone tocca terra
        return e

    best = _solve(cost, a0, lim, 551 + SEED * 7 + (1 if S == "R" else 2) + len(POSE), 900)
    spec["rot"]["thigh." + S] = (best[0], best[1], best[2])
    spec["rot"]["shin." + S] = (best[3], 0, 0)
    spec["rot"]["foot." + S] = (best[4], 0, best[5])
    DM["thigh." + S] = DM["hips"] @ rot_about((sx * 0.10, 0, 0.90), spec["rot"]["thigh." + S])
    DM["shin." + S] = DM["thigh." + S] @ rot_about((sx * 0.11, 0.01, 0.50), spec["rot"]["shin." + S])
    DM["foot." + S] = DM["shin." + S] @ rot_about((sx * 0.11, -0.01, 0.09), spec["rot"]["foot." + S])
    pts, A = _leg_points(S, best)
    _leg_caps.append((pts[0][0], pts[1][0], 0.085))
    _leg_caps.append((pts[1][0], A, 0.065))

if not ON_CHAIR:
    order = sorted(("R", "L"), key=lambda q: (DM["shin." + q] @ V(((1 if q == "R" else -1) * 0.11, 0.01, 0.50))).z)      # prima la gamba di sotto
    for _s in order:
        settle_leg(_s)

if not ON_CHAIR:
    for _s, _k, _sx in (("R", 0, 1), ("L", 1, -1)):      # i talloni toccano terra
        _snap(["thigh." + _s, "shin." + _s, "foot." + _s], DM["hips"] @ V((_sx * 0.10, 0, 0.90)), (8 + _k,), lambda q: FLOOR)

# Il pavimento vero e' il punto piu' basso di tronco, testa e gambe in posa (la quota finale del modello): talloni e braccia vanno li'
_arm_v = {i for i, b in enumerate(BONES) if b[0] in ARM_BONES}
FLOOR = min(FLOOR, min(pose_co(v.co, v[dl]).z for v in bm.verts if sum(w for g, w in v[dl].items() if g in _arm_v) < 0.3))
if not ON_CHAIR:
    for _s, _k, _sx in (("R", 0, 1), ("L", 1, -1)):
        _snap(["thigh." + _s, "shin." + _s, "foot." + _s], DM["hips"] @ V((_sx * 0.10, 0, 0.90)), (8 + _k,), lambda q: FLOOR)
if LYING:      # la testa cede fino a terra
    _snap(["neck", "head", "jaw"], DM["chest"] @ V(next(b[2] for b in BONES if b[0] == "neck")), (1,), lambda q: FLOOR)

hips_p = DM["hips"] @ V((0, 0, 0.93))
TABLE = None
if POSE == "sit_table":      # tavolo della mensa (mess_table): piano a 0,76 m, bordo vicino 0,22 m davanti al bacino (+Y)
    TABLE = (hips_p.y + 0.22, FLOOR + 0.76)

CAPS = []      # (a, b, raggio): tronco, testa, gambe nella posa
CAPS.append((_jp("hips", (0, 0, 0.90)), _jp("spine", (0, 0, 1.15)), 0.125))
CAPS.append((_jp("spine", (0, 0, 1.15)), _jp("chest", (0, 0, 1.42)), 0.135))
CAPS.append((_jp("head", (0, 0.03, 1.69)), _jp("head", (0, 0.03, 1.74)), 0.10))
for _s, _sx in (("R", 1), ("L", -1)):
    CAPS.append((_jp("thigh." + _s, (_sx * 0.10, 0, 0.90)), _jp("thigh." + _s, (_sx * 0.11, 0.01, 0.50)), 0.08))
    CAPS.append((_jp("shin." + _s, (_sx * 0.11, 0.01, 0.50)), _jp("shin." + _s, (_sx * 0.11, -0.01, 0.09)), 0.062))

# mira della mano (x laterale verso il lato del braccio, y avanti, rispetto al bacino nella posa).: mani abbandonate dove le porta la gravita'
# (a terra accanto al corpo, sul ventre, sulla coscia, sul piano del tavolo), mai al volto ne' tese in aria. VAR=b = seconda variante della stessa posa.
VAR = OPT.get("VAR", "a")
REST = {
    "sit_wall": {"a": {"R": (0.36, 0.10), "L": (0.12, 0.28)}, "b": {"R": (0.13, 0.24), "L": (0.30, 0.22)}},
    "sit_wall2": {"a": {"R": (0.10, 0.26), "L": (0.42, 0.06)}, "b": {"R": (0.34, 0.20), "L": (0.34, 0.02)}},
    "sit_stool": {"a": {"R": (0.11, 0.30), "L": (0.12, 0.22)}},
    "sit_table": {"a": {"R": (0.16, 0.48), "L": (0.11, 0.22)}, "b": {"R": (0.10, 0.44), "L": (0.24, 0.46)}},
    "supine_a": {"a": {"R": (0.52, 0.10), "L": (0.02, 0.14)}, "b": {"R": (0.34, -0.12), "L": (0.44, 0.22)}},
    "supine_b": {"a": {"R": (0.04, 0.24), "L": (0.36, 0.02)}, "b": {"R": (0.40, 0.28), "L": (0.06, 0.34)}},
    "prone_a": {"a": {"R": (0.42, 0.82), "L": (0.46, 0.02)}, "b": {"R": (0.36, 0.66), "L": (0.36, 0.56)}},
    "prone_b": {"a": {"R": (0.38, -0.04), "L": (0.34, 0.20)}, "b": {"R": (0.44, 0.34), "L": (0.30, -0.10)}},
}

_bvh = None

def _support(p):
    """quota della superficie su cui p puo' appoggiare: raggio verso il basso sulla mesh del corpo in posa (senza le braccia), poi tavolo e pavimento"""
    z = FLOOR
    if TABLE and p.y > TABLE[0]:
        if p.z > TABLE[1] - 0.04:
            z = TABLE[1]
    o = V((p.x, p.y, p.z + 0.03))
    for _i in range(6):      # solo superfici rivolte in su: il sotto di un lembo non regge niente
        hit, nrm = _bvh.ray_cast(o, V((0, 0, -1)))[:2]
        if hit is None:
            break
        if abs(nrm.z) > 0.35 and hit.z <= p.z + 0.03:
            return max(z, hit.z)
        o = hit - V((0, 0, 0.002))
    return z

def _build_support():
    global _bvh
    arm_v = lambda v: sum(w for g, w in v[dl].items() if g in arm_i) > 0.3
    bm.verts.index_update()
    co = [pose_co(v.co, v[dl]) for v in bm.verts]
    upper = {i for i, b in enumerate(BONES) if b[0] in ("spine", "chest", "neck", "head", "jaw")}
    skip = lambda v: arm_v(v) or (not LYING and sum(w for g, w in v[dl].items() if g in upper) > 0.4)      # seduti: le mani posano su cosce, bacino, tavolo o terra, non sul petto
    polys = [[v.index for v in f.verts] for f in bm.faces if not any(skip(v) for v in f.verts) and f.material_index != MI["silk"]]
    _bvh = BVHTree.FromPolygons(co, polys)

def _arm_points(S, a):
    sx = 1 if S == "R" else -1
    sh, el, wr = (sx * 0.17, 0.02, 1.46), (sx * 0.215, 0.0, 1.19), (sx * 0.23, 0.02, 0.93)
    big = INF and S == "L"
    tip = (sx * 0.245, 0.05, 0.60 if big else 0.77)
    U = DM["shoulder." + S] @ rot_about(sh, (a[0], a[1], a[2]))
    F = U @ rot_about(el, (a[3], 0, a[4]))
    H = F @ rot_about(wr, (a[5], 0, 0))
    E, W, T = U @ V(el), F @ V(wr), H @ V(tip)
    s0 = U @ V(sh)
    # (punto, raggio, peso nell'energia, controlla il corpo)
    return [(s0.lerp(E, 0.6), 0.055, 0.6, False), (E, 0.052, 1.0, True), (E.lerp(W, 0.5), 0.085 if big else 0.047, 1.0, True),
            (W, 0.06 if big else 0.034, 1.3, True), (W.lerp(T, 0.6), 0.03, 0.6, True), (T, 0.014 if big else 0.022, 0.6, True)], W

def settle_arm(S):
    sx = 1 if S == "R" else -1
    seed_a = [spec["rot"].get("upper_arm." + S, (0, 0, 0)), spec["rot"].get("forearm." + S, (0, 0, 0)), spec["rot"].get("hand." + S, (0, 0, 0))]
    a0 = [seed_a[0][0], seed_a[0][1], seed_a[0][2], seed_a[1][0], seed_a[1][2], seed_a[2][0]]
    lim = ((-70, 190), (-130, 45) if S == "R" else (-45, 130), (-80, 80), (0, 135 if LYING or POSE == "sit_table" else 100), (-45, 45), (-25, 25))
    if POSE in REST:
        tx, ty = REST[POSE].get(VAR, REST[POSE]["a"])[S]
        side = 1.0 if (DM["shoulder." + S] @ V((sx * 0.17, 0.02, 1.46))).x >= hips_p.x else -1.0      # nei supini il lato destro del corpo finisce a -x
        tgt = V((hips_p.x + side * tx, hips_p.y + ty, 0))
    else:
        tgt = _arm_points(S, a0)[1]

    def cost(a):
        pts, W = _arm_points(S, a)
        e = 0.0
        for k, (p, r, wg, chk) in enumerate(pts):
            e += (0.8 if LYING else 1.6) * wg * (p.z - FLOOR)      # gravita'
            pen = max(0.0, FLOOR + r - p.z)
            if WALL is not None:
                pen += max(0.0, WALL + r - p.y)
            if TABLE and p.y > TABLE[0] - r:
                pen += max(0.0, TABLE[1] + r - p.z)
            if chk:
                for (ca, cb, cr) in CAPS:
                    pen += max(0.0, cr + r * 0.7 - _seg_dist(p, ca, cb))
            e += 60.0 * pen + 900.0 * pen * pen
            # Appoggio vero (mesh del corpo, tavolo o pavimento) sotto gomito (1), polso (3) e punta (5): niente mani o gomiti sollevati
            gw = {1: 18.0 if LYING else 0.0, 3: 45.0, 4: 10.0, 5: 32.0}.get(k, 0.0)
            if k == 1 and not LYING:      # seduti: il gomito posa (tavolo, coscia, terra) oppure pende contro il busto, mai in fuori
                gap = min([p.z - r - _support(p)] + [_seg_dist(p, ca, cb) - cr - r for ca, cb, cr in CAPS[:2]])
                e += 25.0 * max(0.0, gap - 0.005)
            if gw:
                e += gw * max(0.0, p.z - r - _support(p) - 0.005)
        e += 5.0 * math.hypot(W.x - tgt.x, W.y - tgt.y)
        e += 0.0009 * (abs(a[2]) + abs(a[4]) + abs(a[5]))      # niente torsioni inutili
        return e

    lim = list(lim)
    if POSE == "prone_a" and (S == "R" or VAR == "b"):      # braccio allungato oltre la testa (strisciava), appoggiato a terra
        lim[0] = (120, 190) if S == "R" else (80, 180)
    if POSE == "sit_table" and VAR == "a" and S == "L":      # una mano caduta in grembo
        lim[0], lim[3] = (-15, 40), (5, 75)
    a0 = [min(max(x, lim[i][0]), lim[i][1]) for i, x in enumerate(a0)]
    best = _solve(cost, a0, lim, 971 + SEED * 13 + (1 if S == "R" else 2) + len(POSE) * 7, 2500)
    pts, _ = _arm_points(S, best)
    print("BRACCIO", POSE, S, "angoli", [round(x) for x in best], "sopra il pavimento (gomito, polso, punta)", [round(pts[i][0].z - FLOOR, 2) for i in (1, 3, 5)])
    spec["rot"]["upper_arm." + S] = (best[0], best[1], best[2])
    spec["rot"]["forearm." + S] = (best[3], 0, best[4])
    spec["rot"]["hand." + S] = (best[5], 0, 0)

_build_support()
for _s in ("R", "L"):
    settle_arm(_s)
    sx = 1 if _s == "R" else -1
    DM["upper_arm." + _s] = DM["shoulder." + _s] @ rot_about((sx * 0.17, 0.02, 1.46), spec["rot"]["upper_arm." + _s])
    DM["forearm." + _s] = DM["upper_arm." + _s] @ rot_about((sx * 0.215, 0.0, 1.19), spec["rot"]["forearm." + _s])
    DM["hand." + _s] = DM["forearm." + _s] @ rot_about((sx * 0.23, 0.02, 0.93), spec["rot"]["hand." + _s])
    _k = 0 if _s == "R" else 1
    _chain = ["upper_arm." + _s, "forearm." + _s, "hand." + _s]
    _piv = DM["shoulder." + _s] @ V((sx * 0.17, 0.02, 1.46))
    if LYING:
        _snap(_chain, _piv, (4 + _k,), _support, 0.05)
    _elb = DM["upper_arm." + _s] @ V((sx * 0.215, 0.0, 1.19))
    _snap(["forearm." + _s, "hand." + _s], _elb, (2 + _k,), _support)

for v in bm.verts:
    acc = Matrix(((0, 0, 0, 0), (0, 0, 0, 0), (0, 0, 0, 0), (0, 0, 0, 0)))
    tw = 0.0
    for gi, w in v[dl].items():
        m = DM[BONES[gi][0]]
        acc = acc + m * w if False else Matrix([[acc[i][j] + m[i][j] * w for j in range(4)] for i in range(4)])
        tw += w
    if tw < 1e-6:
        acc = DM["root"]
        tw = 1.0
    acc = Matrix([[acc[i][j] / tw for j in range(4)] for i in range(4)])
    v.co = acc @ v.co
hips_p = DM["hips"] @ V((0, 0, 0.93))
zmin = min(v.co.z for v in bm.verts)
dz = -zmin + spec["root"][5] * 0.0 + 0.003
for v in bm.verts:
    v.co.x -= hips_p.x
    v.co.y -= hips_p.y
    v.co.z += dz
bm.normal_update()
ymin = min(v.co.y for v in bm.verts)
def _g(p):      # coordinate Blender -> Godot (x, z, -y), nell'origine del bacino
    return "(%.2f, %.2f, %.2f)" % (p.x, p.z, -p.y)
for _nm in ("hips", "thigh.R", "thigh.L", "shin.R", "shin.L", "foot.R", "foot.L", "hand.R", "hand.L", "head"):      # controllo: quota minima di ogni parte (0 = appoggiata)
    _bi = [i for i, b in enumerate(BONES) if b[0] == _nm][0]
    _z = [v.co.z for v in bm.verts if v[dl].get(_bi, 0.0) > 0.6]
    print("QUOTA", _nm, round(min(_z), 2) if _z else None, end=";")
print()
print("ANCORE testa", _g(DM["head"] @ V((0, 0.07, 1.72)) + V((-hips_p.x, -hips_p.y, dz))), "mano.R", _g(DM["hand.R"] @ V((0.23, 0.04, 0.8)) + V((-hips_p.x, -hips_p.y, dz))),
      "mano.L", _g(DM["hand.L"] @ V((-0.23, 0.04, 0.8)) + V((-hips_p.x, -hips_p.y, dz))), "petto", _g(DM["chest"] @ V((0, 0.1, 1.35)) + V((-hips_p.x, -hips_p.y, dz))))
print("POSA", POSE, KIND, "min y (schiena)", round(ymin, 3), "max z", round(max(v.co.z for v in bm.verts), 3))

mesh = bpy.data.meshes.new("Cadavere")
bmesh.ops.triangulate(bm, faces=bm.faces[:])
bm.to_mesh(mesh)
bm.free()
for m in MATS:
    mesh.materials.append(m)
obj = bpy.data.objects.new("Cadavere", mesh)
bpy.context.scene.collection.objects.link(obj)
print("TRIANGOLI", len(mesh.polygons))

if RENDER:
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 20
    sc.cycles.device = "CPU"
    sc.render.resolution_x, sc.render.resolution_y = 520, 420
    bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, 0))
    pm = flat_mat("Pav", (0.3, 0.3, 0.3), 0.8, 0.0)
    bpy.context.object.data.materials.append(pm)
    ld = bpy.data.lights.new("s", "SUN"); ld.energy = 3.0
    lo = bpy.data.objects.new("s", ld); lo.rotation_euler = (0.7, 0.3, 0.5); bpy.context.scene.collection.objects.link(lo)
    w = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    sc.world = w
    for nm, loc, rot in (("top", (0, 0.1, 3.0), (0, 0, 0)), ("side", (2.6, 0.1, 0.9), (math.pi / 2, 0, math.pi / 2)), ("end", (0.0, -2.4, 1.1), (math.radians(78), 0, 0)), ("front", (0.8, 2.2, 1.5), (math.radians(65), 0, math.radians(160)))):
        cd = bpy.data.cameras.new(nm); cd.lens = 32
        co = bpy.data.objects.new(nm, cd); co.location = loc; co.rotation_euler = rot
        bpy.context.scene.collection.objects.link(co)
        sc.camera = co
        sc.render.filepath = RENDER + "_" + nm + ".png"
        bpy.ops.render.render(write_still=True)
    # il piano e le luci non vanno esportati
    sys.exit(0)

bpy.ops.object.select_all(action="DESELECT")
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=False, export_image_format="JPEG", export_jpeg_quality=88, export_yup=True)
print("EXPORT", OUT)
