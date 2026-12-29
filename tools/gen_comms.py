#!/usr/bin/env python3
"""Carte della sala comunicazioni (29/12): assets/textures/comms/comms_{map,schema,schedule}.png, disegnate da zero.
Font DejaVu Sans Mono di sistema (solo pixel). Semi fissi: la stessa esecuzione da lo stesso file.
Uso: python3 tools/gen_comms.py"""
import math, os, random
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures", "comms")
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"

def f(size):
    return ImageFont.truetype(FONT, size)

def paper(w, h, base, seed, grid=64, grid_col=None):
    rnd = random.Random(seed)
    im = Image.new("RGB", (w, h), base)
    d = ImageDraw.Draw(im)
    for _ in range(w * h // 90):      # grana
        k = rnd.randint(-10, 8)
        d.point((rnd.randrange(w), rnd.randrange(h)), fill=tuple(max(0, min(255, c + k)) for c in base))
    if grid_col:
        for x in range(0, w, grid):
            d.line((x, 0, x, h), fill=grid_col)
        for y in range(0, h, grid):
            d.line((0, y, w, y), fill=grid_col)
    return im, d, rnd

def save(im, name, edge):
    ImageDraw.Draw(im).rectangle((0, 0, im.width - 1, im.height - 1), outline=edge, width=4)
    im.save(os.path.join(OUT, "comms_%s.png" % name))
    print(name, im.size)

def district_map():
    ink, soft, line = (58, 30, 20), (108, 78, 50), (152, 118, 82)
    im, d, rnd = paper(1024, 768, (196, 180, 140), 4, 64, (170, 153, 115))
    for i in range(11):      # curve di livello attorno alla miniera, sempre piu irregolari verso il centro
        rx, ry = 70 + i * 52, 52 + i * 34
        ph = [(rnd.uniform(0, 6.3), rnd.uniform(.02, .07), k) for k in (2, 3, 5, 9)]
        pts = []
        for s in range(97):
            a = s / 96 * math.tau
            r = 1 + sum(amp * math.sin(k * a + p) for p, amp, k in ph) * max(.35, 1 - i * .08)
            pts.append((500 + math.cos(a) * rx * r, 390 + math.sin(a) * ry * r))
        d.line(pts, fill=line, width=2)
    d.line([(80, 700), (300, 560), (480, 520), (700, 380), (930, 300)], fill=(86, 52, 36), width=5)
    d.line([(480, 520), (520, 640), (600, 730)], fill=(86, 52, 36), width=4)
    d.text((40, 40), "РАЙОН  4  -  DISTRICT 4", font=f(30), fill=ink)
    d.text((620, 122), "KARAKSU RANGE", font=f(34), fill=soft)
    d.text((620, 164), "ХРЕБЕТ КАРАКСУ", font=f(22), fill=soft)
    d.polygon([(960, 48), (988, 118), (960, 102), (932, 118)], fill=ink)
    d.text((960, 140), "N", font=f(24), fill=ink, anchor="mm")
    d.rectangle((486, 364, 515, 393), fill=(180, 40, 30))
    d.text((520, 352), "ZOGRED MINE", font=f(30), fill=ink)
    d.text((90, 720), "RAIL LINE", font=f(22), fill=ink)
    d.text((780, 720), "1 : 50 000", font=f(22), fill=ink)
    save(im, "map", (70, 58, 40))

def schema():
    ink, soft = (206, 222, 236), (140, 176, 206)
    im, d, _ = paper(1024, 768, (30, 62, 94), 2, 32, (40, 76, 110))
    d.text((28, 20), "COMMS TOWER 02 - POWER AND SIGNAL", font=f(34), fill=ink)
    d.text((28, 66), "ЛИНИЯ СВЯЗИ  /  СХЕМА  №2", font=f(24), fill=soft)
    box = {"ANTENNA": (60, 160), "AMPLIFIER": (402, 160), "TX / RX": (744, 160), "BACKUP 4H": (60, 420),
           "POWER BUS": (402, 420), "CONSOLE 1": (744, 420), "MAIN LEVER": (402, 632)}
    for name, (x, y) in box.items():
        d.rectangle((x, y, x + 218, y + 88), outline=ink, width=3)
        d.text((x + 10, y + 44), name, font=f(22), fill=ink, anchor="lm")

    def arrow(a, b):
        d.line((a, b), fill=ink, width=3)
        ang = math.atan2(b[1] - a[1], b[0] - a[0])
        d.polygon([b] + [(b[0] - 16 * math.cos(ang + s), b[1] - 16 * math.sin(ang + s)) for s in (.4, -.4)], fill=ink)

    arrow((278, 204), (402, 204)); arrow((620, 204), (744, 204))
    arrow((511, 248), (511, 420)); arrow((853, 248), (853, 420))
    arrow((278, 464), (402, 464)); arrow((620, 464), (744, 464)); arrow((511, 508), (511, 632))
    d.text((640, 590), "380 V  3-PHASE", font=f(24), fill=(236, 204, 96))
    d.text((640, 624), "FUSE F7 BLOWN", font=f(24), fill=(232, 120, 104))
    d.ellipse((880, 660, 978, 738), outline=(232, 120, 104), width=4)
    d.text((929, 699), "OK?", font=f(26), fill=(232, 120, 104), anchor="mm")
    save(im, "schema", (60, 60, 60))

def schedule():
    ink, red, rule = (48, 36, 26), (132, 40, 30), (110, 90, 66)
    im, d, rnd = paper(768, 1024, (214, 204, 176), 7)
    for _ in range(14):      # pieghe e righe della carta
        x = rnd.randrange(768)
        d.line((x, 0, x + rnd.randint(-6, 6), 1024), fill=(206, 196, 168))
    d.text((40, 30), "RADIO SCHEDULE", font=f(44), fill=ink)
    d.text((40, 88), "РАСПИСАНИЕ СВЯЗИ", font=f(28), fill=red)
    d.line((40, 170, 728, 170), fill=rule, width=2)
    rows = [("06:00", "3.8", "SHAFT A"), ("08:30", "4.0", "SURFACE"), ("12:00", "4.2", "CANTEEN"),
            ("15:00", "4.4", "LABS"), ("18:00", "4.6", "SURFACE"), ("23:40", "3.8", "LAST TRAIN")]
    for i, (hour, mhz, who) in enumerate(rows):
        y = 194 + i * 90
        d.text((48, y), hour, font=f(34), fill=ink)
        d.text((250, y), mhz + " MHZ", font=f(34), fill=ink)
        d.text((520, y), who, font=f(26), fill=ink)
        d.line((40, y + 66, 728, y + 66), fill=rule, width=2)
    d.text((40, 762), "ALL CALLS LOGGED. NO PERSONAL CALLS.", font=f(26), fill=red)
    d.text((40, 812), "НЕ БОЛТАТЬ В ЭФИРЕ", font=f(30), fill=red)
    d.text((40, 902), "FREQ CHANGE: ASK OPERATOR 1", font=f(22), fill=ink)
    save(im, "schedule", (90, 74, 52))

district_map(); schema(); schedule()
