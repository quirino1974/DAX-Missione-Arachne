"""Kit materiali PROPRIO (riga 390/393): texture tileabili 1024 px generate in codice (nessun asset di terzi). Per ora: kit_concrete, kit_metal_painted, kit_rust
(Color, NormalGL, Roughness) in assets/tex/. Rumore tileabile = rumore a bassa risoluzione ripetuto 3x3, ingrandito e ritagliato al centro. Uso: python3 tools/materials_kit.py"""
from PIL import Image, ImageChops, ImageFilter, ImageDraw
import random, os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "tex")
S = 1024
def tnoise(res, seed, contrast=1.0):
    r = random.Random(seed)
    base = Image.new("L", (res, res))
    base.putdata([r.randint(0, 255) for _ in range(res * res)])
    big = Image.new("L", (res * 3, res * 3))
    for i in range(3):
        for j in range(3):
            big.paste(base, (i * res, j * res))
    big = big.resize((S * 3, S * 3), Image.BICUBIC)
    n = big.crop((S, S, 2 * S, 2 * S))
    if contrast != 1.0:
        n = n.point(lambda v: max(0, min(255, int(128 + (v - 128) * contrast))))
    return n
def fbm(seed, w=(1.0, 0.6, 0.35, 0.2), res=(4, 8, 16, 64)):
    acc = None
    tot = sum(w)
    for k, (wk, rk) in enumerate(zip(w, res)):
        n = tnoise(rk, seed * 31 + k).point(lambda v, wk=wk: int(v * wk / tot))
        acc = n if acc is None else ImageChops.add(acc, n)
    return acc
def normal_from(h, strength=2.0):
    dx = ImageChops.subtract(ImageChops.offset(h, 1, 0), ImageChops.offset(h, -1, 0), 1.0, 128)
    dy = ImageChops.subtract(ImageChops.offset(h, 0, 1), ImageChops.offset(h, 0, -1), 1.0, 128)
    f = lambda v: max(0, min(255, int(128 + (v - 128) * strength)))
    r = dx.point(f); g = dy.point(lambda v: 255 - f(v))
    b = Image.new("L", (S, S), 235)
    return Image.merge("RGB", (r, g, b))
def colorize(gray, lo, hi):
    return Image.merge("RGB", [gray.point(lambda v, a=a, b=b: int(a + (b - a) * v / 255)) for a, b in zip(lo, hi)])
def save(name, col, nor, rou):
    col.save(os.path.join(OUT, name + "_Color.png"), optimize=True)
    nor.save(os.path.join(OUT, name + "_NormalGL.png"), optimize=True)
    rou.save(os.path.join(OUT, name + "_Roughness.png"), optimize=True)
    print(name)
# ---- calcestruzzo: macchie larghe, grana, bolle d'aria, casseri orizzontali tenui
h = fbm(1)
grain = tnoise(96, 7).point(lambda v: v // 7)
pits = tnoise(64, 9, 3.0).point(lambda v: 255 if v > 240 else 0).filter(ImageFilter.GaussianBlur(2.0)).point(lambda v: v // 3)
streak = tnoise(8, 11).resize((S, S)).resize((S, S))
vstreak = tnoise(4, 13).resize((S // 8, S), Image.BICUBIC).resize((S, S), Image.BICUBIC).point(lambda v: v // 6)
height = ImageChops.subtract(ImageChops.add(ImageChops.add(h, grain), vstreak), pits.point(lambda v: v // 40))
col = colorize(ImageChops.add(h.point(lambda v: 70 + v * 3 // 4), vstreak.point(lambda v: v // 3)), (140, 138, 132), (176, 172, 164))
col = ImageChops.add(col, Image.merge("RGB", [grain.point(lambda v: v // 3)] * 3), 1.0, -4)
d = ImageDraw.Draw(col)
for y in (S // 3, 2 * S // 3):
    d.line([(0, y), (S, y)], fill=(70, 68, 64), width=2)                          # giunti dei casseri
col = ImageChops.multiply(col, Image.merge("RGB", [ImageChops.invert(pits.point(lambda v: v // 40))] * 3)).filter(ImageFilter.GaussianBlur(0.7))
rou = height.point(lambda v: 170 + v // 6)
save("kit_concrete", col, normal_from(height.filter(ImageFilter.GaussianBlur(2.0)), 1.2), rou)
# ---- lamiera verniciata: pannelli con giunti e rivetti, vernice grigio-verde sbiadita, graffi e sporco
h = fbm(21, (1.0, 0.5, 0.3, 0.15), (3, 6, 24, 96))
base = h.point(lambda v: 150 + v // 6)
col = colorize(base, (98, 108, 106), (150, 158, 152))
d = ImageDraw.Draw(col)
hh = Image.new("L", (S, S), 128)
dh = ImageDraw.Draw(hh)
for k in range(4):
    for xy in (k * S // 4,):
        d.line([(xy, 0), (xy, S)], fill=(52, 56, 54), width=3); dh.line([(xy, 0), (xy, S)], fill=60, width=5)
        d.line([(0, xy), (S, xy)], fill=(52, 56, 54), width=3); dh.line([(0, xy), (S, xy)], fill=60, width=5)
    for t in range(0, S, 64):                                                    # rivetti lungo i giunti
        for xy in (k * S // 4,):
            for (px, py) in ((xy + 12, t + 32), (t + 32, xy + 12)):
                d.ellipse([px - 4, py - 4, px + 4, py + 4], fill=(72, 78, 74)); dh.ellipse([px - 4, py - 4, px + 4, py + 4], fill=200)
scr = tnoise(120, 5, 4.0).filter(ImageFilter.GaussianBlur(1.0)).point(lambda v: 255 if v > 246 else 0)       # graffi chiari
col = Image.composite(Image.new("RGB", (S, S), (170, 172, 160)), col, scr.point(lambda v: v // 2))
dirt = tnoise(6, 44).resize((S // 16, S), Image.BICUBIC).resize((S, S), Image.BICUBIC).point(lambda v: 255 - v // 3)       # colature di sporco verticali
col = ImageChops.multiply(col, Image.merge("RGB", [dirt.point(lambda v: 200 + v // 5)] * 3))
height = ImageChops.add(hh.filter(ImageFilter.GaussianBlur(1.0)), h.point(lambda v: v // 8))
rou = h.point(lambda v: 120 + v // 5)
save("kit_metal_painted", col, normal_from(height.filter(ImageFilter.GaussianBlur(1.0)), 1.2), rou)
# (kit_rust: prototipo scartato, non generato di default)
# ---- ruggine v2: solo frequenze medie/basse (niente grana per pixel: scintillava)
h = fbm(51, (1.0, 0.7, 0.5, 0.3), (4, 10, 24, 48))
patch = ImageChops.add(tnoise(5, 52, 1.6).point(lambda v: v * 2 // 3), tnoise(32, 57, 1.4).point(lambda v: v // 3))
rust = Image.merge("RGB", (patch.point(lambda v: 110 + v * 60 // 255), patch.point(lambda v: 62 + v * 34 // 255), patch.point(lambda v: 38 + v * 16 // 255)))
steel = colorize(h.point(lambda v: 60 + v // 5), (52, 50, 48), (92, 88, 84))
m = ImageChops.add(tnoise(7, 53, 2.0).point(lambda v: v * 2 // 3), tnoise(32, 58, 1.5).point(lambda v: v // 3)).point(lambda v: 255 if v > 150 else int(v * 255 // 150) if v > 90 else 0).filter(ImageFilter.GaussianBlur(3.0))
col = Image.composite(rust, steel, m)
height = ImageChops.add(h, tnoise(48, 56).point(lambda v: v // 3)).filter(ImageFilter.GaussianBlur(1.5))
rou = m.point(lambda v: 150 + v // 3)
save("kit_rust", col, normal_from(height, 1.4), rou)
# ---- legno vecchio: fibre lungo l'asse verticale (v) della texture, anelli morbidi, nodi radi
def streak(res, seed, sx):
    n = tnoise(res, seed)
    return n.resize((S // sx, S), Image.BICUBIC).resize((S, S), Image.BICUBIC)
g1 = streak(256, 61, 24); g2 = streak(256, 62, 6).point(lambda v: v // 3); g3 = tnoise(6, 63).point(lambda v: v // 3)
wh = ImageChops.add(ImageChops.add(g1.point(lambda v: v * 2 // 3), g2), g3)
col = colorize(wh.point(lambda v: min(255, v * 5 // 4)), (84, 62, 42), (156, 124, 90))
rows = Image.new("L", (S, S), 0)
dr = ImageDraw.Draw(rows)
for xx in range(0, S, S // 4):
    dr.line([(xx, 0), (xx, S)], fill=255, width=3)
col = ImageChops.multiply(col, Image.merge("RGB", [rows.filter(ImageFilter.GaussianBlur(1)).point(lambda v: 255 - v // 2)] * 3))
save("kit_wood", col, normal_from(wh.filter(ImageFilter.GaussianBlur(1.2)), 1.3), wh.point(lambda v: 150 + v // 5))
# (terra e ghiaia: provati e scartati - le crepe sembravano curve di livello e la ghiaia un liquido; da rifare)
# ---- mattoni 2048 px (rosso-bruno, malta chiara, tono per mattone, sbeccature)
S2 = 2048
def tn2(res, seed):
    r = random.Random(seed)
    base = Image.new("L", (res, res)); base.putdata([r.randint(0, 255) for _ in range(res * res)])
    big = Image.new("L", (res * 3, res * 3))
    for i in range(3):
        for j in range(3): big.paste(base, (i * res, j * res))
    big = big.resize((S2 * 3, S2 * 3), Image.BICUBIC)
    return big.crop((S2, S2, 2 * S2, 2 * S2))
BW, BH, MG = 256, 128, 12
rr = random.Random(91)
col = Image.new("RGB", (S2, S2), (176, 168, 152))                    # malta
hmap = Image.new("L", (S2, S2), 40)
dc2 = ImageDraw.Draw(col); dh2 = ImageDraw.Draw(hmap)
for row in range(S2 // BH):
    off = (BW // 2) if row % 2 else 0
    for cx in range(-1, S2 // BW + 1):
        x0 = cx * BW + off + MG // 2; y0 = row * BH + MG // 2
        t = rr.uniform(0.78, 1.18)
        base_c = (int(128 * t + rr.randint(-8, 8)), int(62 * t + rr.randint(-6, 6)), int(48 * t + rr.randint(-5, 5)))
        for (xx, yy, ox, oy) in ((x0, y0, 0, 0),):
            dc2.rectangle([x0, y0, x0 + BW - MG, y0 + BH - MG], fill=base_c)
            dh2.rectangle([x0, y0, x0 + BW - MG, y0 + BH - MG], fill=200)
        for k in range(rr.randint(0, 2)):                                 # sbeccatura agli angoli
            cxk = x0 + rr.choice([0, BW - MG]); cyk = y0 + rr.choice([0, BH - MG]); rk = rr.randint(6, 16)
            dc2.ellipse([cxk - rk, cyk - rk, cxk + rk, cyk + rk], fill=(176, 168, 152)); dh2.ellipse([cxk - rk, cyk - rk, cxk + rk, cyk + rk], fill=40)
cl = tn2(6, 92).point(lambda v: 200 + v // 5); cl = Image.merge("RGB", [cl] * 3)
fine = tn2(48, 93).point(lambda v: 215 + v // 8); fine = Image.merge("RGB", [fine] * 3)
col = ImageChops.multiply(ImageChops.multiply(col, cl.point(lambda v: v)), fine.point(lambda v: v))
col = col.point(lambda v: min(255, v * 255 // 230))
hmap = ImageChops.add(hmap.filter(ImageFilter.GaussianBlur(3)), tn2(32, 94).point(lambda v: v // 16))
dx = ImageChops.subtract(ImageChops.offset(hmap, 2, 0), ImageChops.offset(hmap, -2, 0), 1.0, 128)
dy = ImageChops.subtract(ImageChops.offset(hmap, 0, 2), ImageChops.offset(hmap, 0, -2), 1.0, 128)
nrm = Image.merge("RGB", (dx.point(lambda v: max(0, min(255, int(128 + (v - 128) * 1.1)))), dy.point(lambda v: max(0, min(255, 255 - int(128 + (v - 128) * 1.1)))), Image.new("L", (S2, S2), 235)))
rouh = hmap.point(lambda v: 245 - v // 8)
for nm, im in (("Color", col), ("NormalGL", nrm), ("Roughness", rouh)):
    im.save(os.path.join(OUT, "kit_bricks_%s.png" % nm), optimize=True)
print("kit_bricks")
