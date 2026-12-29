# Icona propria di DAX (ripiego finché non arriva quella di Gemini): sfondo sporco + primo piano ragno rosso/nero con scritta DAX.
# Safe zone adattiva: il contenuto del primo piano sta nel cerchio/quadrato centrale del 66% (285 px su 432).
import os
import math, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter
random.seed(7)
S = 4; N = 432 * S
OUT = os.path.join(os.environ.get("DAX_ROOT", os.getcwd()), "assets/icon") + "/"
def background():
    im = Image.new("RGB", (N, N), (22, 22, 24))
    px = im.load()
    # sporco: rumore a blocchi sfumato + macchie di ruggine
    noise = Image.effect_noise((N // 8, N // 8), 60).resize((N, N), Image.BICUBIC).convert("L")
    im = Image.composite(Image.new("RGB", (N, N), (46, 44, 42)), im, noise.point(lambda v: max(0, v - 110) * 2))
    d = ImageDraw.Draw(im, "RGBA")
    for _ in range(26):
        x, y, r = random.randint(0, N), random.randint(0, N), random.randint(20, 90) * S // 2
        d.ellipse((x - r, y - r, x + r, y + r), fill=(70, 30, 18, 38))
    for _ in range(60):   # graffi
        x, y = random.randint(0, N), random.randint(0, N)
        d.line((x, y, x + random.randint(-120, 120), y + random.randint(-120, 120)), fill=(8, 8, 8, 90), width=S)
    return im.filter(ImageFilter.GaussianBlur(S * 0.6))
def foreground():
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = N / 2; cy = N * 0.44
    u = N / 432.0
    red = (214, 30, 24, 255); blk = (10, 10, 12, 255)
    # zampe (8): ginocchio e punta, nere con filo rosso
    for side in (-1, 1):
        for k, (a0, a1, l1, l2) in enumerate([(-62, -88, 58, 62), (-30, -52, 62, 66), (8, 20, 62, 64), (42, 62, 54, 52)]):
            ang = math.radians(a0); knee = (c + side * math.cos(ang) * l1 * u * 1.0, cy + math.sin(ang) * l1 * u * 1.0)
            ang2 = math.radians(a1 + (0 if k < 3 else 0))
            foot = (knee[0] + side * abs(math.cos(ang2)) * l2 * u * 0.9, knee[1] + math.sin(ang2) * -l2 * u * -0.9 + (k - 1.2) * 14 * u)
            for col, w in ((red, 15), (blk, 8)):
                d.line((c, cy, knee[0], knee[1]), fill=col, width=int(w * u))
                d.line((knee, foot), fill=col, width=int(w * u)) if False else d.line((knee[0], knee[1], foot[0], foot[1]), fill=col, width=int(w * u))
            for p in (knee, foot):
                d.ellipse((p[0] - 4 * u, p[1] - 4 * u, p[0] + 4 * u, p[1] + 4 * u), fill=blk)
    # addome e cefalotorace
    d.ellipse((c - 36 * u, cy - 4 * u, c + 36 * u, cy + 70 * u), fill=blk, outline=red, width=int(4 * u))
    d.ellipse((c - 24 * u, cy - 36 * u, c + 24 * u, cy + 8 * u), fill=blk, outline=red, width=int(4 * u))
    # clessidra rossa sull'addome
    d.polygon([(c - 12 * u, cy + 14 * u), (c + 12 * u, cy + 14 * u), (c, cy + 32 * u)], fill=red)
    d.polygon([(c - 14 * u, cy + 56 * u), (c + 14 * u, cy + 56 * u), (c, cy + 36 * u)], fill=red)
    # occhi
    for ex in (-9, 9):
        d.ellipse((c + ex * u - 4 * u, cy - 22 * u, c + ex * u + 4 * u, cy - 14 * u), fill=red)
    # scritta DAX
    f = ImageFont.truetype(os.path.join(os.environ.get("DAX_ROOT", os.getcwd()), "assets/fonts/SairaStencilOne-Regular.ttf"), int(70 * u))
    t = "DAX"; bb = d.textbbox((0, 0), t, font=f)
    tx = c - (bb[2] - bb[0]) / 2 - bb[0]; ty = N * 0.655
    d.text((tx, ty), t, font=f, fill=red, stroke_width=int(5 * u), stroke_fill=blk)
    return im
bg = background(); fg = foreground()
_k = int(N * 0.88); _f = fg.resize((_k, _k), Image.LANCZOS); fg = Image.new("RGBA", (N, N), (0, 0, 0, 0)); fg.paste(_f, ((N - _k) // 2, (N - _k) // 2))   # tutto dentro la safe zone del 66%
bg432 = bg.resize((432, 432), Image.LANCZOS); fg432 = fg.resize((432, 432), Image.LANCZOS)
bg432.save(OUT + "icon_bg_432.png"); fg432.save(OUT + "icon_fg_432.png")
full = bg.convert("RGBA"); full.alpha_composite(fg)
# icona legacy 512 con angoli arrotondati
f512 = full.resize((512, 512), Image.LANCZOS); f512.convert("RGB").save(OUT + "icon_512.png")
f192 = full.resize((192, 192), Image.LANCZOS).convert("RGB"); f192.save(OUT + "icon_192.png")
# anteprima: maschera circolare e 48 px
prev = Image.new("RGB", (432 + 200, 432), (60, 60, 60)); 
m = Image.new("L", (432, 432), 0); ImageDraw.Draw(m).ellipse((0, 0, 431, 431), fill=255)
a = bg432.convert("RGBA"); a.alpha_composite(fg432)
prev.paste(a.convert("RGB"), (0, 0), m)
sm = f512.resize((48, 48), Image.LANCZOS).convert("RGB")
prev.paste(sm, (460, 40)); prev.paste(sm.resize((144, 144), Image.NEAREST), (460, 120))
prev.save(OUT + "preview_48.png")
