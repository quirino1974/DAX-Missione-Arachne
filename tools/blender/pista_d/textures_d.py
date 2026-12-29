"""Pista D - texture PBR NOSTRE, tileable, 1K (albedo + normal GL + roughness [+ metalness/AO]). Tutto procedurale (numpy dentro Blender).
Uso: blender -b --python textures_d.py -- [tex=all|ground,rock_light,...] [out=DIR]
Le uscite sostituiscono le texture di terzi (ambientCG / Poly Haven) con lo stesso significato visivo:
 ground (Ground109) rock_light (Rock018) bricks (Bricks084, 1024x512) rust (Rust005) metal (Metal034) gravel (Gravel023)
 rock_dark (Rock030) cliff (ph_cliff_side) dark_rock (ph_dark_rock) concrete (extra)."""
import os, sys
import numpy as np
try:
    import bpy
except ImportError:
    bpy = None      # prova fuori da Blender: salva con PIL

S = 1024
def _args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return dict(x.split("=", 1) for x in a if "=" in x)

# ------------------------------------------------------------------ primitive tileable
def fbm(W, H, beta=2.0, seed=0, ax=1.0, ay=1.0, lo=0.0):
    """Rumore periodico a spettro 1/f^beta (anisotropo: ax,ay scalano le frequenze)."""
    rng = np.random.default_rng(seed)
    fx = np.fft.fftfreq(W)[None, :] * W * ax
    fy = np.fft.fftfreq(H)[:, None] * H * ay
    f = np.sqrt(fx * fx + fy * fy); f[0, 0] = 1.0
    amp = 1.0 / np.power(f, beta / 2.0 * 1.0 + 0.0); amp[0, 0] = 0
    if lo: amp *= (f > lo)
    ph = np.exp(2j * np.pi * rng.random((H, W)))
    n = np.real(np.fft.ifft2(amp * ph))
    n = (n - n.mean()) / (n.std() + 1e-9)
    return np.clip(0.5 + 0.22 * n, 0, 1).astype(np.float32)

def voro(W, H, cx, cy, seed=0, jit=0.9, warp=0.0):
    """Voronoi periodico: ritorna F1, F2 (in unita' di cella), id casuale per cella, distanza anisotropa corretta."""
    rng = np.random.default_rng(seed)
    px = (rng.random((cy, cx)) - 0.5) * jit + 0.5; py = (rng.random((cy, cx)) - 0.5) * jit + 0.5
    rid = rng.random((cy, cx)).astype(np.float32)
    X = (np.arange(W, dtype=np.float32)[None, :] + 0.5) / W * cx; Y = (np.arange(H, dtype=np.float32)[:, None] + 0.5) / H * cy
    if warp:
        X = X + (fbm(W, H, 5.0, seed + 700) - 0.5) * 2 * warp; Y = Y + (fbm(W, H, 5.0, seed + 701) - 0.5) * 2 * warp
        X = np.mod(X, cx); Y = np.mod(Y, cy)
    ix = np.floor(X).astype(int) % cx; iy = np.floor(Y).astype(int) % cy
    f1 = np.full((H, W), 9e9, np.float32); f2 = np.full((H, W), 9e9, np.float32); cid = np.zeros((H, W), np.float32)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            jx = (ix + dx) % cx; jy = (iy + dy) % cy
            qx = (ix + dx) + px[jy, jx]; qy = (iy + dy) + py[jy, jx]
            d = np.sqrt((X - qx) ** 2 + (Y - qy) ** 2)
            closer = d < f1
            f2 = np.where(closer, f1, np.minimum(f2, d)); cid = np.where(closer, rid[jy, jx], cid); f1 = np.where(closer, d, f1)
    return f1, f2, cid

def sstep(a, b, x):
    t = np.clip((x - a) / (b - a + 1e-9), 0, 1); return t * t * (3 - 2 * t)

def blur(a, r):
    """Sfocatura periodica (box ripetuto via FFT gaussiano)."""
    H, W = a.shape
    fx = np.fft.fftfreq(W)[None, :]; fy = np.fft.fftfreq(H)[:, None]
    g = np.exp(-2 * (np.pi ** 2) * (r ** 2) * (fx * fx + fy * fy))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g)).astype(np.float32)

def normal_from_h(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    n = np.stack([-dx * strength, dy * strength, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5

def ramp(v, stops):
    """stops: [(pos, (r,g,b)), ...] -> immagine RGB sRGB."""
    v = np.clip(v, 0, 1); out = np.zeros(v.shape + (3,), np.float32)
    ps = [s[0] for s in stops]
    for c in range(3):
        out[..., c] = np.interp(v, ps, [s[1][c] for s in stops])
    return out

def mixc(a, b, m):
    return a * (1 - m[..., None]) + b * m[..., None]

def ao_from_h(h, r=6):
    return np.clip(0.55 + 2.2 * (h - blur(h, r)), 0.25, 1.0)

def lines(n, lo, hi):
    """Linee sottili dove n attraversa lo 0.5 (crepe)."""
    return 1 - sstep(lo, hi, np.abs(n - 0.5))

# ------------------------------------------------------------------ generatori
def gen_ground(W=S, H=S):
    g1 = fbm(W, H, 2.4, 1); g2 = fbm(W, H, 1.3, 2); g3 = fbm(W, H, 3.0, 3, ax=0.25, ay=1.0)   # g3: solchi verticali
    f1, f2, cid = voro(W, H, 20, 20, 4, 0.95, 0.35); sizem = (cid > 0.78)
    peb = (sstep(0.5, 0.22, f1) * sizem)
    pebh = peb * (0.55 + 0.45 * cid)
    h = 0.45 * g1 + 0.18 * g2 + 0.18 * (g3 - 0.5) + 0.5 * pebh
    moss = sstep(0.52, 0.68, fbm(W, H, 2.8, 5)); damp = sstep(0.55, 0.75, fbm(W, H, 3.2, 6))
    base = ramp(g1 * 0.7 + g2 * 0.3, [(0.0, (0.16, 0.12, 0.08)), (0.5, (0.30, 0.23, 0.15)), (1.0, (0.44, 0.36, 0.25))])
    col = mixc(base, np.broadcast_to(np.array([0.19, 0.21, 0.09], np.float32), base.shape), moss * 0.55)
    col = mixc(col, col * 0.55, damp * 0.6)
    pc = ramp(cid, [(0, (0.2, 0.19, 0.17)), (0.5, (0.32, 0.29, 0.25)), (1, (0.42, 0.38, 0.32))])
    col = mixc(col, pc, peb * 0.85)
    col *= (0.85 + 0.3 * g2[..., None])
    rough = np.clip(0.9 - 0.18 * peb + 0.1 * (g1 - 0.5) - 0.12 * damp, 0.45, 1)
    return col, rough, h, 3.0, None

def gen_rock_light(W=S, H=S):
    b = fbm(W, H, 2.6, 11); fine = fbm(W, H, 1.0, 12); grain = fbm(W, H, 0.45, 17)
    d1 = fbm(W, H, 3.2, 13, ax=0.35, ay=1.4); d2 = fbm(W, H, 3.4, 14, ax=1.4, ay=0.4)
    cr = np.clip(lines(d1, 0.0, 0.012) * 0.8 + lines(d2, 0.0, 0.01) * 0.6, 0, 1)
    f1, f2, cid = voro(W, H, 6, 6, 15, 1.0, 0.5); edge = sstep(0.0, 0.25, f2 - f1)
    f1b, f2b, cidb = voro(W, H, 22, 22, 18, 1.0, 0.7); edge2 = sstep(0.0, 0.2, f2b - f1b)      # scaglie piu' piccole
    ridge = 1 - np.abs(2 * fbm(W, H, 2.0, 19) - 1)
    h = 0.45 * b + 0.2 * fine + 0.18 * grain + 0.25 * edge + 0.18 * edge2 + 0.15 * ridge - 0.5 * cr
    base = ramp(b * 0.5 + fine * 0.3 + grain * 0.2, [(0, (0.30, 0.30, 0.29)), (0.5, (0.50, 0.50, 0.48)), (1, (0.70, 0.70, 0.67))])
    stain = sstep(0.55, 0.78, fbm(W, H, 3.0, 16))
    col = mixc(base, np.broadcast_to(np.array([0.50, 0.46, 0.33], np.float32), base.shape), stain * 0.55)
    col = mixc(col, col * 0.4, cr)
    col = mixc(col, col * 0.7, (1 - edge2) * 0.45)
    col *= (0.85 + 0.3 * cidb[..., None] * 0.5 + 0.1 * grain[..., None])
    rough = np.clip(0.78 + 0.15 * (fine - 0.5) - 0.2 * edge, 0.4, 1)
    return col, rough, h, 7.0, None

def gen_bricks(W=S, H=S // 2):
    rng = np.random.default_rng(21)
    # corsi di altezza variabile (somma = H) e blocchi di larghezza variabile (somma = W)
    rows = []; tot = 0
    while True:
        hh = int(rng.integers(44, 84))
        if H - tot < 100:
            hh = H - tot
        rows.append(hh); tot += hh
        if tot >= H: break
    blk = np.zeros((H, W), np.int32); bid = 0; y = 0
    ys, xs = np.mgrid[0:H, 0:W]
    edge_d = np.full((H, W), 99.0, np.float32); rnd = np.zeros((H, W), np.float32)
    for hh in rows:
        x = int(rng.integers(0, 40)); cuts = []
        while x < W + 40:
            cuts.append(x); x += int(rng.integers(70, 190))
        cuts = [c for c in cuts]
        for i, c in enumerate(cuts):
            c2 = cuts[i + 1] if i + 1 < len(cuts) else cuts[0] + W
            val = rng.random()
            x_idx = (np.arange(c, c2) % W)
            sub = np.s_[y:y + hh, x_idx]
            ly = np.arange(hh)[:, None]; lx = np.arange(c2 - c)[None, :]
            d = np.minimum(np.minimum(ly, hh - 1 - ly), np.minimum(lx, (c2 - c) - 1 - lx)).astype(np.float32)
            edge_d[sub] = d; rnd[sub] = val
        y += hh
    g1 = fbm(W, H, 2.0, 22); g2 = fbm(W, H, 1.2, 23); g3 = fbm(W, H, 3.0, 24)
    inner = sstep(2.0, 9.0, edge_d + 5 * (g2 - 0.5)) ; mortar = 1 - sstep(1.0, 4.5, edge_d + 3 * (g2 - 0.5))
    surf = 0.6 * g1 + 0.4 * g2
    h = 0.16 + 0.84 * inner * (0.82 + 0.18 * rnd) + 0.07 * (surf - 0.5) * inner + 0.03 * (g2 - 0.5)
    pale = ramp(surf * 0.5 + rnd * 0.5, [(0, (0.46, 0.40, 0.30)), (0.5, (0.60, 0.53, 0.40)), (1, (0.72, 0.66, 0.52))])
    col = mixc(pale, np.broadcast_to(np.array([0.30, 0.27, 0.21], np.float32), pale.shape), sstep(0.6, 0.85, g3) * 0.45)
    mc = ramp(g2, [(0, (0.33, 0.31, 0.27)), (1, (0.48, 0.45, 0.39))])
    col = mixc(col, mc, mortar)
    col *= (0.85 + 0.3 * h[..., None])
    rough = np.clip(0.82 + 0.14 * (g3 - 0.5) + 0.06 * mortar, 0.5, 1)
    return col, rough, h, 4.0, None

def gen_rust(W=S, H=S):
    g1 = fbm(W, H, 2.6, 31); g2 = fbm(W, H, 1.4, 32); st = fbm(W, H, 2.4, 33, ax=0.12, ay=1.0)       # strisce verticali
    p1 = sstep(0.54, 0.7, fbm(W, H, 3.0, 34)); pit = sstep(0.55, 0.9, fbm(W, H, 0.6, 35))
    f1, f2, cid = voro(W, H, 40, 40, 36); blist = sstep(0.4, 0.15, f1) * (cid > 0.82) * p1
    h = 0.45 * g1 + 0.2 * g2 + 0.2 * (st - 0.5) - 0.25 * p1 + 0.15 * pit - 0.3 * blist
    dark = ramp(g1 * 0.5 + st * 0.5, [(0, (0.09, 0.04, 0.025)), (0.5, (0.22, 0.09, 0.04)), (1, (0.33, 0.14, 0.06))])
    orange = ramp(g2, [(0, (0.42, 0.18, 0.06)), (1, (0.62, 0.3, 0.1))])
    col = mixc(dark, orange, p1 * 0.85)
    col = mixc(col, np.broadcast_to(np.array([0.06, 0.03, 0.02], np.float32), col.shape), pit * 0.45)
    col = mixc(col, np.broadcast_to(np.array([0.5, 0.22, 0.07], np.float32), col.shape), blist * 0.5)
    rough = np.clip(0.62 + 0.3 * p1 + 0.1 * (g1 - 0.5) - 0.2 * (1 - p1) * st, 0.35, 1)
    metal = np.clip(0.55 - 0.5 * p1 - 0.3 * pit + 0.15 * (g2 - 0.5), 0, 1)
    return col, rough, h, 3.0, metal

def gen_metal(W=S, H=S):
    """Lamiera verniciata gialla (come l'originale: usata per cabine e coperture)."""
    g1 = fbm(W, H, 2.2, 41); g2 = fbm(W, H, 0.5, 42); sc = fbm(W, H, 1.0, 43, ax=2.5, ay=0.04)
    scr = sstep(0.64, 0.74, sc); orange_peel = fbm(W, H, 0.8, 44)
    f1, f2, cid = voro(W, H, 18, 18, 45); chips = sstep(0.55, 0.9, g2) * (cid > 0.8) * sstep(0.35, 0.1, f1)
    h = 0.04 * (orange_peel - 0.5) - 0.2 * scr - 0.3 * chips
    paint = ramp(g1, [(0, (0.80, 0.58, 0.02)), (1, (0.90, 0.68, 0.03))])
    col = mixc(paint, np.broadcast_to(np.array([0.55, 0.5, 0.45], np.float32), paint.shape), scr * 0.35)
    col = mixc(col, np.broadcast_to(np.array([0.34, 0.33, 0.35], np.float32), col.shape), chips * 0.9)
    col = mixc(col, col * 0.7, sstep(0.55, 0.8, fbm(W, H, 3.2, 46)) * 0.5)
    rough = np.clip(0.42 + 0.1 * (orange_peel - 0.5) + 0.2 * scr + 0.2 * chips, 0.25, 0.9)
    metal = np.clip(0.1 + 0.8 * chips + 0.3 * scr, 0, 1)
    return col, rough, h, 2.0, metal

def gen_gravel(W=S, H=S):
    f1, f2, cid = voro(W, H, 52, 52, 51, 0.95, 0.5); g = fbm(W, H, 1.5, 52); g2 = fbm(W, H, 2.4, 53)
    stone = sstep(0.6, 0.18, f1); gap = sstep(0.0, 0.15, f2 - f1)
    h = 0.8 * stone * (0.5 + 0.5 * cid) + 0.15 * gap + 0.1 * (g - 0.5)
    shade = ramp(cid, [(0, (0.46, 0.45, 0.43)), (0.35, (0.66, 0.64, 0.6)), (0.7, (0.8, 0.77, 0.72)), (1, (0.62, 0.56, 0.5))])
    col = shade * (0.8 + 0.3 * g[..., None])
    col = mixc(col, col * 0.3, (1 - gap) * 0.9)
    col = mixc(col, col * 0.7, sstep(0.55, 0.78, g2) * 0.5)
    rough = np.clip(0.78 + 0.14 * (g - 0.5) - 0.12 * stone, 0.5, 1)
    return col, rough, h, 3.5, None

def gen_rock_dark(W=S, H=S):
    b = fbm(W, H, 2.5, 61); fine = fbm(W, H, 1.0, 62); lich = sstep(0.55, 0.75, fbm(W, H, 3.0, 63))
    vein = lines(fbm(W, H, 3.3, 64, ax=0.6, ay=1.3), 0.0, 0.014); f1, f2, cid = voro(W, H, 8, 8, 65, 1.0, 0.9)
    edge = sstep(0.0, 0.3, f2 - f1)
    h = 0.55 * b + 0.15 * fine + 0.3 * edge - 0.3 * vein
    col = ramp(b * 0.6 + fine * 0.4, [(0, (0.09, 0.09, 0.09)), (0.5, (0.2, 0.2, 0.19)), (1, (0.36, 0.35, 0.33))])
    col = mixc(col, np.broadcast_to(np.array([0.25, 0.25, 0.12], np.float32), col.shape), lich * 0.55)
    col = mixc(col, np.broadcast_to(np.array([0.7, 0.7, 0.68], np.float32), col.shape), vein * 0.55)
    col = mixc(col, col * 0.6, (1 - edge) * 0.6)
    rough = np.clip(0.8 + 0.15 * (fine - 0.5) - 0.3 * vein, 0.4, 1)
    return col, rough, h, 4.0, None

def gen_cliff(W=S, H=S):
    """Calcare stratificato: bande orizzontali, blocchi, ocra e rosso ferro."""
    band = fbm(W, H, 2.2, 71, ax=1.0, ay=0.09); band2 = fbm(W, H, 1.6, 72, ax=1.0, ay=0.16)
    f1, f2, cid = voro(W, H, 5, 14, 73, 0.95, 0.9); edge = sstep(0.0, 0.4, f2 - f1)
    g = fbm(W, H, 1.2, 74); g2 = fbm(W, H, 2.6, 75)
    hb = 0.5 * band + 0.2 * band2
    h = hb + 0.35 * edge + 0.22 * cid * edge + 0.12 * (g - 0.5)
    base = ramp(band * 0.55 + g2 * 0.45, [(0, (0.28, 0.14, 0.07)), (0.35, (0.48, 0.28, 0.13)), (0.7, (0.66, 0.44, 0.22)), (1, (0.78, 0.6, 0.36))])
    iron = sstep(0.55, 0.78, fbm(W, H, 2.8, 76, ax=1.0, ay=0.2))
    col = mixc(base, np.broadcast_to(np.array([0.4, 0.14, 0.07], np.float32), base.shape), iron * 0.5)
    col = mixc(col, col * 0.5, (1 - edge) * 0.6)
    col *= (0.85 + 0.3 * cid[..., None] * 0.5 + 0.15 * g[..., None])
    rough = np.clip(0.8 + 0.15 * (g - 0.5) - 0.15 * edge, 0.45, 1)
    return col, rough, h, 5.0, None

def gen_dark_rock(W=S, H=S):
    """Ardesia nera con rete di crepe sottili color terra."""
    b = fbm(W, H, 2.4, 81); fine = fbm(W, H, 0.9, 82)
    f1, f2, cid = voro(W, H, 6, 6, 83, 1.0, 1.1); crack = 1 - sstep(0.0, 0.04, f2 - f1)
    f1b, f2b, _ = voro(W, H, 14, 14, 84, 1.0, 1.2); crack2 = (1 - sstep(0.0, 0.022, f2b - f1b)) * 0.5
    hl = lines(fbm(W, H, 3.0, 85, ax=1.0, ay=0.06), 0.0, 0.01)        # fessure orizzontali di giunto
    cr = np.clip(crack + crack2 + hl * 0.8, 0, 1)
    h = 0.5 * b + 0.25 * fine + 0.2 * fbm(W, H, 1.6, 86) - 0.45 * cr + 0.1 * cid * (1 - crack)
    col = ramp(b * 0.5 + fine * 0.5, [(0, (0.035, 0.032, 0.03)), (0.6, (0.085, 0.075, 0.068)), (1, (0.17, 0.15, 0.13))])
    col = mixc(col, np.broadcast_to(np.array([0.30, 0.23, 0.15], np.float32), col.shape), cr * 0.4)
    col = mixc(col, col * 1.5, (cid > 0.7) * 0.25 * (1 - crack))
    rough = np.clip(0.55 + 0.25 * (fine - 0.5) + 0.25 * cr + 0.1 * cid, 0.3, 1)
    return col, rough, h, 6.5, None

def gen_concrete(W=S, H=S):
    g1 = fbm(W, H, 2.2, 91); g2 = fbm(W, H, 0.7, 92); stain = sstep(0.5, 0.8, fbm(W, H, 3.0, 93, ax=0.3, ay=1.0))
    f1, f2, cid = voro(W, H, 70, 70, 94); pore = sstep(0.22, 0.08, f1) * (cid > 0.84)
    h = 0.3 * g1 + 0.12 * g2 - 0.5 * pore
    col = ramp(g1 * 0.5 + g2 * 0.5, [(0, (0.28, 0.28, 0.27)), (0.5, (0.42, 0.42, 0.4)), (1, (0.56, 0.55, 0.52))])
    col = mixc(col, col * 0.55, stain * 0.55); col = mixc(col, col * 0.3, pore)
    rough = np.clip(0.88 + 0.1 * (g2 - 0.5) - 0.15 * stain, 0.5, 1)
    return col, rough, h, 2.5, None

GENS = {"ground": gen_ground, "rock_light": gen_rock_light, "bricks": gen_bricks, "rust": gen_rust, "metal": gen_metal, "gravel": gen_gravel,
        "rock_dark": gen_rock_dark, "cliff": gen_cliff, "dark_rock": gen_dark_rock, "concrete": gen_concrete}

AO_USED = ('bricks', 'ground', 'rock_light')      # le sole usate dal gioco (come gli originali)
DEFAULT = [k for k in GENS if k != 'concrete']     # concrete: extra, solo su richiesta (tex=concrete)

def save(path, arr, fmt, q=92):
    if bpy is None:
        a = np.clip(arr, 0, 1)
        if a.ndim == 2: a = np.stack([a] * 3, -1)
        u = (a * 255 + 0.5).astype(np.uint8)
        with open(path + ".ppm", "wb") as fh: fh.write(b"P6 %d %d 255\n" % (u.shape[1], u.shape[0])); fh.write(u.tobytes())
        return
    a = np.clip(arr, 0, 1).astype(np.float32)
    if a.ndim == 2: a = np.stack([a] * 3, -1)
    H, W = a.shape[:2]
    rgba = np.concatenate([a, np.ones((H, W, 1), np.float32)], -1)[::-1]
    im = bpy.data.images.new(os.path.basename(path), W, H, alpha=False, float_buffer=False)
    im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(rgba.reshape(-1)); im.update()
    im.file_format = fmt; im.filepath_raw = path
    bpy.context.scene.render.image_settings.quality = q
    im.save(); bpy.data.images.remove(im)

def main():
    kv = _args(); which = kv.get("tex", "all"); names = DEFAULT if which == "all" else which.split(",")
    root = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "assets", "tex", "pista_d"))
    out = kv.get("out", root); os.makedirs(out, exist_ok=True)
    for nm in names:
        col, rough, h, nstr, metal = GENS[nm]()
        H, W = h.shape
        ao = ao_from_h(h)
        n = normal_from_h(h, nstr)
        save(os.path.join(out, f"pd_{nm}_Color.jpg"), col, "JPEG")
        save(os.path.join(out, f"pd_{nm}_NormalGL.jpg"), n, "JPEG", 95)
        save(os.path.join(out, f"pd_{nm}_Roughness.jpg"), rough, "JPEG")
        if nm in AO_USED: save(os.path.join(out, f"pd_{nm}_AmbientOcclusion.jpg"), ao, "JPEG", 85)
        if metal is not None: save(os.path.join(out, f"pd_{nm}_Metalness.jpg"), metal, "JPEG", 88)
        print("PISTA_D tex", nm, W, H)
if __name__ == "__main__":
    main()
