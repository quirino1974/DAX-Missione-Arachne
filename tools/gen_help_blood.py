#!/usr/bin/env python3
# Scritta HELP tracciata con le dita nel sangue e strisciate di mano. Texture nostre, procedurali (Pillow + numpy).
# Uso: python3 tools/gen_help_blood.py   -> assets/textures/decals/help_blood.png, blood_smear.png
import os, random, math
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures", "decals")
rnd = random.Random(1992)

def noise(w, h, cell, seed):
    rg = random.Random(seed)
    sw, sh = w // cell + 2, h // cell + 2
    a = Image.frombytes("L", (sw, sh), bytes(rg.randrange(256) for _ in range(sw * sh)))
    return a.resize((w, h), Image.BICUBIC).tobytes()

def finger_stroke(d, pts, width):
    """tratto di 3 dita affiancate: parte carico e si scarica verso la fine"""
    path = []
    for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) / 3) + 1
        for i in range(n):
            t = i / n
            path.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))
    path.append(pts[-1])
    dx, dy = pts[-1][0] - pts[0][0], pts[-1][1] - pts[0][1]
    L = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / L, dx / L
    for f, k in ((-0.34, 0.8), (0.0, 1.0), (0.34, 0.72)):
        for i, (x, y) in enumerate(path):
            t = i / max(1, len(path) - 1)
            r = width * 0.23 * (1.0 - 0.4 * t) * k + rnd.uniform(-2, 2)
            a = int(255 * (1.0 - 0.45 * t ** 2))
            ox = x + nx * f * width + rnd.uniform(-1.5, 1.5)
            oy = y + ny * f * width + rnd.uniform(-1.5, 1.5)
            d.ellipse((ox - r, oy - r, ox + r, oy + r), fill=a)
    d.ellipse((pts[0][0] - width * 0.45, pts[0][1] - width * 0.4, pts[0][0] + width * 0.45, pts[0][1] + width * 0.5), fill=255)

def drips(d, x, y, n, length):
    for _ in range(n):
        xx = x + rnd.uniform(-18, 18)
        ln = rnd.uniform(0.3, 1.0) * length
        wd = rnd.uniform(3, 7)
        for i in range(int(ln / 2)):
            t = i * 2 / ln
            r = wd * (1.0 - 0.6 * t)
            xx += rnd.uniform(-0.5, 0.5)
            d.ellipse((xx - r, y + i * 2 - r, xx + r, y + i * 2 + r), fill=int(235 - 60 * t))
        d.ellipse((xx - wd * 0.8, y + ln - wd * 0.8, xx + wd * 0.8, y + ln + wd), fill=240)

def finish(mask, name, seed):
    w, h = mask.size
    m = mask.filter(ImageFilter.GaussianBlur(1.1)).tobytes()
    n1, n2 = noise(w, h, 40, seed), noise(w, h, 6, seed + 1)
    out = bytearray(w * h * 4)
    clamp = lambda v: max(0, min(255, int(v)))
    for i in range(w * h):
        v, a1, a2 = m[i] / 255.0, n1[i] / 255.0, n2[i] / 255.0
        thick = max(0.0, min(1.0, (v - 0.6) * 2.5)) * a1
        out[i * 4] = clamp(118 - 62 * thick + 24 * (a2 - 0.5))
        out[i * 4 + 1] = clamp(9 - 4 * thick)
        out[i * 4 + 2] = clamp(7 - 3 * thick)
        out[i * 4 + 3] = clamp(v * (0.72 + 0.55 * a1) * (0.8 + 0.4 * a2) * 245)
    Image.frombytes("RGBA", (w, h), bytes(out)).save(os.path.join(OUT, name))

# ---- HELP
im = Image.new("L", (1024, 512), 0)
d = ImageDraw.Draw(im)
S = 46
letters = [
    [[(80, 100), (92, 360)], [(225, 85), (215, 370)], [(88, 228), (220, 212)]],
    [[(315, 110), (325, 370)], [(315, 115), (455, 98)], [(322, 232), (428, 226)], [(325, 368), (466, 362)]],
    [[(545, 95), (552, 368)], [(552, 366), (690, 382)]],
    [[(775, 110), (788, 390)], [(775, 115), (890, 105), (938, 160), (905, 232), (785, 250)]],
]
for li, l in enumerate(letters):
    for s in l:
        finger_stroke(d, [(x + rnd.uniform(-6, 6), y + rnd.uniform(-6, 6)) for x, y in s], S)
for x, y in ((92, 360), (215, 368), (325, 366), (466, 362), (690, 382), (788, 388), (905, 232)):
    drips(d, x, y, 2, 115)
for _ in range(160):
    x, y, r = rnd.uniform(20, 1000), rnd.uniform(40, 480), rnd.uniform(1, 4) * (1 if rnd.random() < 0.93 else 2.5)
    d.ellipse((x - r, y - r, x + r, y + r), fill=rnd.randint(130, 250))
finish(im, "help_blood.png", 7)

# ---- strisciata: impronta di mano che scende
im = Image.new("L", (256, 768), 0)
d = ImageDraw.Draw(im)
d.ellipse((72, 70, 176, 185), fill=245)
for i, (bx, ln, lean) in enumerate(((84, 62, -20), (110, 80, -7), (137, 84, 4), (163, 66, 18))):
    finger_stroke(d, [(bx + lean, 95 - ln), (bx, 105)], 30)
finger_stroke(d, [(48, 112), (82, 158)], 34)
for fx, end in ((88, 640), (112, 720), (138, 690), (162, 560)):
    finger_stroke(d, [(fx, 160), (fx + 14, 360), (fx + 8, end)], 34)
drips(d, 126, 700, 3, 60)
finish(im, "blood_smear.png", 11)
print("ok")
