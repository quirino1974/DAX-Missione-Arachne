"""Texture proprie del jukebox (voce 176): venatura del legno con usura e polvere (colore, rugosita, normale), tela dell'altoparlante, pannello selettore
con titoli in inglese, targa del marchio inventato ORBIT. Solo PIL, nessun asset di terzi. Uso: python3 tools/blender/jukebox_tex.py  (scrive in tools/blender/jukebox_tex/)"""
from PIL import Image, ImageChops, ImageFilter, ImageDraw, ImageFont
import random, os, math
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "jukebox_tex")
os.makedirs(OUT, exist_ok=True)
FD = "/usr/share/fonts/truetype/dejavu/"
def font(sz, bold=False, cond=False):
    return ImageFont.truetype(FD + ("DejaVuSansCondensed-Bold.ttf" if bold else "DejaVuSansCondensed.ttf") if cond else FD + ("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"), sz)
S = 512
rnd = random.Random(176)

def noise(res, seed, size=S):
    r = random.Random(seed)
    im = Image.new("L", (res, res)); im.putdata([r.randint(0, 255) for _ in range(res * res)])
    return im.resize((size, size), Image.BICUBIC)

def wood():
    # venatura: onde lungo Y deformate dal rumore, tileabile in X e Y approssimando con rumore ripetuto
    g = Image.new("L", (S, S))
    px = g.load()
    n1 = noise(8, 1).load(); n2 = noise(32, 2).load(); n3 = noise(128, 3).load()
    for y in range(S):
        for x in range(S):
            w = (x / S) * 28.0 + (n1[x, y] - 128) / 255.0 * 6.0 + (n2[x, y] - 128) / 255.0 * 1.6
            v = 0.5 + 0.5 * math.sin(w * 2 * math.pi)
            v = 0.55 * v + 0.30 * n2[x, y] / 255.0 + 0.15 * n3[x, y] / 255.0
            px[x, y] = int(max(0, min(255, v * 255)))
    g = g.filter(ImageFilter.GaussianBlur(0.6))
    # colore noce lucido
    lo, hi = (52, 26, 12), (122, 66, 32)
    col = Image.merge("RGB", [g.point(lambda v, a=a, b=b: int(a + (b - a) * v / 255)) for a, b in zip(lo, hi)])
    # usura: graffi chiari e macchie, polvere sul fondo chiaro
    d = ImageDraw.Draw(col)
    for _ in range(26):
        x0, y0 = rnd.randint(0, S), rnd.randint(0, S)
        ln = rnd.randint(18, 90); an = rnd.uniform(-0.25, 0.25) + (math.pi / 2 if rnd.random() < 0.6 else 0.0)
        d.line([(x0, y0), (x0 + ln * math.cos(an), y0 + ln * math.sin(an))], fill=(150, 108, 70), width=1)
    wear = noise(6, 9).filter(ImageFilter.GaussianBlur(10)).point(lambda v: max(0, v - 120) * 2)
    dust = Image.new("RGB", (S, S), (118, 108, 94))
    col = Image.composite(dust, col, wear.point(lambda v: int(v * 0.35)))
    rough = g.point(lambda v: 70 + int(v * 0.25))
    rough = ImageChops.add(rough, wear.point(lambda v: int(v * 0.35)))
    h = g.filter(ImageFilter.GaussianBlur(0.8))
    dx = ImageChops.subtract(ImageChops.offset(h, 1, 0), ImageChops.offset(h, -1, 0), 1.0, 128)
    dy = ImageChops.subtract(ImageChops.offset(h, 0, 1), ImageChops.offset(h, 0, -1), 1.0, 128)
    f = lambda v: max(0, min(255, int(128 + (v - 128) * 1.2)))
    nor = Image.merge("RGB", (dx.point(f), dy.point(lambda v: 255 - f(v)), Image.new("L", (S, S), 235)))
    col.save(OUT + "/wood_color.png", optimize=True); rough.save(OUT + "/wood_rough.png", optimize=True); nor.save(OUT + "/wood_normal.png", optimize=True)

def cloth():
    im = Image.new("RGB", (256, 256), (46, 34, 18))
    d = ImageDraw.Draw(im)
    for k in range(0, 256, 4):
        d.line([(k, 0), (k, 255)], fill=(78, 58, 26), width=1)
        d.line([(0, k), (255, k)], fill=(66, 48, 22), width=1)
    n = noise(64, 5, 256).point(lambda v: int(v * 0.12))
    im = ImageChops.add(im, Image.merge("RGB", (n, n, n)))
    im.save(OUT + "/cloth_color.png", optimize=True)

TITLES = [("A1", "NEON ROAD BOOGIE"), ("A2", "LAST TRAM HOME"), ("B1", "COPPER MOON TWIST"), ("B2", "SNOWED IN AT BAR 12")]
def plate():
    W, H = 1024, 280
    im = Image.new("RGB", (W, H), (30, 26, 22))
    d = ImageDraw.Draw(im)
    # bordo cromato e fondo avorio-crema per i titoli
    d.rectangle([3, 3, W - 4, H - 4], outline=(150, 150, 150), width=3)
    # finestra titoli (sinistra): 4 cartellini con riga colorata
    wx0, wy0, wx1, wy1 = 28, 34, 520, 248
    d.rectangle([wx0, wy0, wx1, wy1], fill=(20, 18, 16), outline=(120, 120, 120), width=2)
    colors = [(190, 40, 40), (210, 160, 40), (60, 140, 70), (50, 100, 170)]
    rh = (wy1 - wy0 - 12) // 4
    for k, (code, t) in enumerate(TITLES):
        y = wy0 + 6 + k * rh
        d.rectangle([wx0 + 8, y + 2, wx1 - 8, y + rh - 3], fill=(176, 160, 118))
        d.rectangle([wx0 + 8, y + 2, wx0 + 24, y + rh - 3], fill=colors[k])
        d.text((wx0 + 34, y + rh // 2), code, font=font(30, True), fill=(18, 8, 4), anchor="lm")
        d.text((wx0 + 100, y + rh // 2), t, font=font(27, False, True), fill=(18, 8, 4), anchor="lm")
    # selettori: lettere A B, numeri 1 2, stop, volume
    d.text((545, 40), "SELECT", font=font(24, True), fill=(210, 200, 170), anchor="lm")
    for i, lab in enumerate(["A", "B"]):
        cx = 585 + i * 90; d.ellipse([cx - 31, 76, cx + 31, 138], outline=(170, 170, 170), width=3); d.text((cx, 160), lab, font=font(30, True), fill=(220, 210, 180), anchor="mm")
    for i, lab in enumerate(["1", "2"]):
        cx = 585 + i * 90; d.ellipse([cx - 31, 176, cx + 31, 238], outline=(170, 170, 170), width=3); d.text((cx, 258), lab, font=font(24, True), fill=(220, 210, 180), anchor="mm") if False else None
    d.text((585 + 45, 255), "A-B     1-2", font=font(20, True), fill=(220, 210, 180), anchor="mm")
    # moneta (destra)
    d.rectangle([780, 30, 995, 250], fill=(60, 56, 52), outline=(150, 150, 150), width=3)
    d.text((888, 56), "INSERT COIN", font=font(26, True), fill=(230, 210, 120), anchor="mm")
    d.text((888, 90), "FREE PLAY - STAFF", font=font(18, False, True), fill=(210, 200, 170), anchor="mm")
    d.text((888, 232), "COIN RETURN", font=font(16, True), fill=(200, 190, 160), anchor="mm")
    d.text((660, 20), "", font=font(10), fill=(0, 0, 0))
    # polvere e graffi sulla targa
    n = noise(6, 7, W).resize((W, W)).crop((0, 0, W, H)).filter(ImageFilter.GaussianBlur(6)).point(lambda v: int(max(0, v - 110) * 0.35))
    im = Image.composite(Image.new("RGB", (W, H), (120, 112, 100)), im, n)
    d = ImageDraw.Draw(im)
    for _ in range(40):
        x0, y0 = rnd.randint(0, W), rnd.randint(0, H); ln = rnd.randint(10, 50); an = rnd.uniform(0, math.pi)
        d.line([(x0, y0), (x0 + ln * math.cos(an), y0 + ln * math.sin(an))], fill=(90, 86, 80), width=1)
    im.save(OUT + "/plate_color.png", optimize=True)

def nameplate():
    W, H = 512, 96
    im = Image.new("RGB", (W, H), (176, 134, 52))
    d = ImageDraw.Draw(im)
    d.rectangle([2, 2, W - 3, H - 3], outline=(240, 214, 130), width=3)
    d.text((W // 2, H // 2 - 8), "ORBIT 45", font=font(46, True), fill=(60, 34, 8), anchor="mm")
    d.text((W // 2, H - 20), "MUSIC SYSTEM", font=font(15, True, True), fill=(60, 34, 8), anchor="mm")
    im.save(OUT + "/nameplate_color.png", optimize=True)

wood(); cloth(); plate(); nameplate()
print("texture jukebox scritte in", OUT)
