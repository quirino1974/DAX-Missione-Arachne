"""dev FN: lamiera verniciata usurata (chiara, da tingere in gioco), tileabile 512 px: pannelli chiodati, scrostature col fondo ruggine, colature dalle giunte, graffi.
Uscita assets/textures/wagon/paint_{albedo.jpg,normal.png,rough.jpg}. Uso: python3 tools/wagon_textures.py"""
import os, random
from PIL import Image, ImageChops, ImageDraw, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures", "wagon")
S = 512
def noise(res, seed, ry=None):
    r = random.Random(seed)
    ry = ry or res
    a = Image.new("L", (res, ry)); a.putdata([r.randint(0, 255) for _ in range(res * ry)])
    big = Image.new("L", (res * 3, ry * 3))
    for i in range(3):
        for j in range(3):
            big.paste(a, (i * res, j * ry))
    return big.resize((S * 3, S * 3), Image.BICUBIC).crop((S, S, 2 * S, 2 * S))
def fbm(seed, *res):
    out = noise(res[0], seed)
    for k, rs in enumerate(res[1:], 1):
        out = Image.blend(out, noise(rs, seed + k * 11), 0.35)
    return out
# vernice chiara con sfumature
alb = fbm(1, 4, 9, 32).point(lambda v: int(214 + (v - 128) * 0.22))
alb = Image.merge("RGB", (alb, alb, alb))
h = noise(128, 5).point(lambda v: int(128 + (v - 128) * 0.06))
rough = fbm(9, 6, 24).point(lambda v: int(140 + (v - 128) * 0.35))
dh, da = ImageDraw.Draw(h), ImageDraw.Draw(alb)
# giunte e chiodi
for x in (0, 256):
    da.rectangle([x, 0, x + 2, S], fill=(115, 112, 108)); dh.rectangle([x, 0, x + 2, S], fill=70)
da.rectangle([0, 0, S, 2], fill=(115, 112, 108)); dh.rectangle([0, 0, S, 2], fill=70)
for x0 in (0, 256):
    for y in range(16, S, 32):
        for x in (x0 + 12, x0 + 244):
            da.ellipse([x - 5, y - 4, x + 5, y + 6], fill=(150, 146, 140))
            da.ellipse([x - 4, y - 4, x + 4, y + 4], fill=(225, 224, 220))
            dh.ellipse([x - 5, y - 5, x + 5, y + 5], fill=185); dh.ellipse([x - 3, y - 3, x + 3, y + 3], fill=210)
# colature verticali
drip = noise(96, 21, 4).point(lambda v: max(0, min(255, (v - 140) * 4)))
drip = ImageChops.multiply(drip, fbm(23, 3, 8))
alb = Image.composite(Image.new("RGB", (S, S), (128, 108, 90)), alb, drip.point(lambda v: v * 2 // 3))
alb.save(os.path.join(OUT, "clean_albedo.jpg"), quality=85)      # interni: stessi pannelli, senza scrostature
# scrostature col fondo ruggine
chip = fbm(31, 14, 40, 128)
m = chip.point(lambda v: 255 if v > 193 else 0)
edge = ImageChops.subtract(chip.point(lambda v: 255 if v > 186 else 0), m)
rn = noise(64, 41)
rust = Image.merge("RGB", (rn.point(lambda v: 92 + v // 8), rn.point(lambda v: 48 + v // 14), rn.point(lambda v: 24 + v // 24)))
alb = Image.composite(Image.new("RGB", (S, S), (120, 100, 84)), alb, edge)
alb = Image.composite(rust, alb, m)
h = Image.composite(Image.new("L", (S, S), 95), h, m)
rough = Image.composite(Image.new("L", (S, S), 228), rough, m)
# graffi
da = ImageDraw.Draw(alb)
r = random.Random(3)
for _ in range(90):
    x, y, n = r.randrange(S), r.randrange(S), r.randrange(8, 60)
    da.line([x, y, x + n, y + int(n * r.uniform(-0.35, 0.35))], fill=r.choice(((160, 156, 150), (240, 238, 232))), width=1)
alb.save(os.path.join(OUT, "paint_albedo.jpg"), quality=88)
rough.save(os.path.join(OUT, "paint_rough.jpg"), quality=80)
h = h.filter(ImageFilter.GaussianBlur(0.8))
dx = ImageChops.subtract(ImageChops.offset(h, 1, 0), ImageChops.offset(h, -1, 0), 0.4, 128)
dy = ImageChops.subtract(ImageChops.offset(h, 0, 1), ImageChops.offset(h, 0, -1), 0.4, 128)
Image.merge("RGB", (ImageChops.invert(dx), dy, Image.new("L", (S, S), 255))).save(os.path.join(OUT, "paint_normal.png"), optimize=True)
print("ok")
