"""dev FN: grafica originale del flipper "LUCKY SEAM" (tema miniera): piano di gioco, testata, fiancata, polvere sul vetro. Nessun marchio reale.
Uscita assets/textures/pinball/*.  Uso: python3 tools/pinball_art.py"""
import os, random, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(R, "assets", "textures", "pinball")
ST = os.path.join(R, "assets", "fonts", "SairaStencilOne-Regular.ttf")
rnd = random.Random(9)
def font(s): return ImageFont.truetype(ST, s)
def mid(d, x, y, t, s, fill, stroke=(30, 16, 8), sw=0): d.text((x, y), t, font=font(s), fill=fill, anchor="mm", stroke_width=sw, stroke_fill=stroke)
def wear(im, n=260, specks=3500):
    d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y = rnd.randrange(im.width), rnd.randrange(im.height)
        l = rnd.randint(6, 60)
        d.line([x, y, x + rnd.randint(-l // 3, l // 3), y + l], fill=rnd.choice(((214, 196, 160), (60, 40, 26))), width=1)
    for _ in range(specks):
        x, y = rnd.randrange(im.width), rnd.randrange(im.height)
        d.point((x, y), fill=rnd.choice(((200, 180, 140), (40, 28, 18))))
    return im
def star(d, x, y, r, fill):
    d.polygon([(x + math.sin(k * math.pi / 5) * (r if k % 2 == 0 else r * 0.42), y - math.cos(k * math.pi / 5) * (r if k % 2 == 0 else r * 0.42)) for k in range(10)], fill=fill)
def pick(d, x, y, s, a):
    c, sn = math.cos(a), math.sin(a)
    p = lambda u, v: (x + (u * c - v * sn) * s, y + (u * sn + v * c) * s)
    d.line([p(0, -1), p(0, 1.1)], fill=(150, 96, 48), width=int(s * 0.14))
    d.line([p(-0.8, -0.55), p(-0.3, -0.92), p(0, -1), p(0.3, -0.92), p(0.8, -0.55)], fill=(188, 190, 196), width=int(s * 0.17), joint="curve")
# ---- piano di gioco (512 x 1100; in alto = fondo del mobile)
W, H = 512, 1100
im = Image.new("RGB", (W, H), (58, 34, 22))
d = ImageDraw.Draw(im)
for k in range(11):      # strati di roccia
    y = k * 105
    d.polygon([(0, y)] + [(x, y + 30 * math.sin(x * 0.019 + k * 1.7) + rnd.randint(-6, 6)) for x in range(0, W + 1, 32)] + [(W, y + 130), (0, y + 130)], fill=[(92, 52, 30), (70, 42, 28), (110, 66, 34), (56, 36, 30)][k % 4])
for _ in range(60):      # pepite
    x, y, r = rnd.randrange(W), rnd.randrange(H), rnd.randint(3, 9)
    d.polygon([(x - r, y), (x - r // 3, y - r), (x + r, y - r // 3), (x + r // 2, y + r)], fill=rnd.choice(((214, 164, 52), (232, 196, 96), (120, 170, 180))))
d.ellipse([96, 200, 416, 520], fill=(38, 26, 22), outline=(222, 176, 66), width=8)      # bocca del pozzo
for k in range(12):
    a = k * math.pi / 6
    d.line([(256 + math.cos(a) * 100, 360 + math.sin(a) * 100), (256 + math.cos(a) * 152, 360 + math.sin(a) * 152)], fill=(146, 100, 46), width=6)
for x, ch in zip((124, 212, 300, 388), "MINE"):
    d.ellipse([x - 30, 96, x + 30, 156], fill=(232, 196, 92), outline=(40, 24, 12), width=5); mid(d, x, 126, ch, 40, (60, 24, 8))
mid(d, 256, 590, "LUCKY", 74, (240, 205, 100), sw=4); mid(d, 256, 660, "SEAM", 92, (232, 96, 40), sw=4)
for k, t in enumerate(("1000", "2000", "3000", "5000")):
    y = 860 - k * 46
    d.polygon([(256, y - 22), (306, y + 8), (206, y + 8)], fill=(190, 60, 32), outline=(240, 205, 100)); mid(d, 256, y + 1, t, 17, (255, 240, 200))
mid(d, 256, 915, "SEAM BONUS", 26, (245, 225, 170), sw=2)
pick(d, 86, 610, 52, -0.6); pick(d, 426, 610, 52, 0.6)
for x in (60, 452):
    for y in (210, 470, 760): star(d, x, y, 22, (240, 205, 100))
d.rectangle([4, 4, W - 5, H - 5], outline=(222, 176, 66), width=8)
mid(d, 256, 1050, "3 BALLS PER COIN", 22, (245, 225, 170), sw=2)
wear(im).save(os.path.join(OUT, "playfield.jpg"), quality=88)
# ---- testata (640 x 660)
W, H = 640, 660
bg = Image.new("RGB", (W, H))
d = ImageDraw.Draw(bg)
for y in range(H):
    t = y / H
    d.line([0, y, W, y], fill=(int(28 + 190 * t * t), int(22 + 80 * t * t), int(52 - 20 * t)))
for _ in range(90): d.point((rnd.randrange(W), rnd.randrange(260)), fill=(240, 235, 210))
d.polygon([(0, 520), (90, 360), (180, 430), (320, 250), (450, 410), (540, 340), (640, 470), (640, 660), (0, 660)], fill=(52, 30, 24))
d.polygon([(262, 520), (262, 400), (320, 352), (378, 400), (378, 520)], fill=(14, 10, 10), outline=(150, 96, 48))
for x in (256, 384): d.line([x, 396, x, 522], fill=(160, 108, 56), width=14)
d.line([246, 392, 394, 392], fill=(160, 108, 56), width=14)
d.ellipse([292, 420, 348, 476], fill=(255, 224, 130))      # lampada nel pozzo
mid(d, 320, 82, "LUCKY", 108, (248, 214, 108), sw=7); mid(d, 320, 190, "SEAM", 138, (236, 100, 40), sw=8)
pick(d, 132, 450, 74, -0.55); pick(d, 508, 450, 74, 0.55)
for x in (60, 580): star(d, x, 190, 34, (248, 214, 108))
d.rounded_rectangle([96, 530, 544, 620], 12, fill=(12, 8, 6), outline=(222, 176, 66), width=6)      # finestra del punteggio
mid(d, 320, 640, "ZOGRED AMUSEMENTS - 1979", 20, (245, 225, 170))
d.rectangle([5, 5, W - 6, H - 6], outline=(222, 176, 66), width=10)
wear(bg, 120, 2500).save(os.path.join(OUT, "backglass.jpg"), quality=88)
# ---- fiancata (768 x 200)
W, H = 768, 200
si = Image.new("RGB", (W, H), (108, 34, 24))
d = ImageDraw.Draw(si)
d.polygon([(0, 150), (W, 60), (W, 110), (0, 200)], fill=(222, 164, 52))
d.polygon([(0, 128), (W, 38), (W, 52), (0, 142)], fill=(232, 212, 160))
mid(d, 300, 70, "LUCKY SEAM", 68, (245, 225, 170), sw=4)
pick(d, 620, 140, 44, 0.6)
for k in range(3): star(d, 70 + k * 60, 40 + k * 4, 18, (232, 212, 160))
wear(si, 320, 2500).save(os.path.join(OUT, "side.jpg"), quality=86)
# ---- polvere e ditate sul vetro (alfa)
W, H = 256, 512
a = Image.new("L", (W, H), 10)
d = ImageDraw.Draw(a)
for _ in range(1400): d.point((rnd.randrange(W), rnd.randrange(H)), fill=rnd.randint(50, 130))
for _ in range(16):
    x, y, r = rnd.randrange(W), rnd.randrange(H), rnd.randint(10, 34)
    d.ellipse([x - r, y - r, x + r, y + r], fill=rnd.randint(14, 30))
a = a.filter(ImageFilter.GaussianBlur(0.8))
for k, x in enumerate((40, 150)):
    d = ImageDraw.Draw(a); d.line([x, 30, x + 60, 190 + k * 60], fill=46, width=2)
Image.merge("RGBA", (*Image.new("RGB", (W, H), (190, 180, 160)).split(), a)).save(os.path.join(OUT, "dust.png"))
print("ok")
