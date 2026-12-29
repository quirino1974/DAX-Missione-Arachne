"""Pista H (voce 424.10): schermate dei monitor in stile terminale 1992, testo vero in inglese, righe di dati e cursore.
Python normale (non Blender): python3 tools/blender/pista_h/screens.py  ->  assets/tex/pista_h/scr_*.png
Font: Liberation Mono (SIL OFL 1.1). Il testo e' scritto qui, nessuna immagine di terzi."""
import os
import math, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "assets", "tex", "pista_h"))
FONT = "/usr/share/fonts/truetype/liberation/LiberationMono-Regular.ttf"
GREEN = (110, 255, 140)
AMBER = (255, 184, 64)


def screen(name, w, h, lines, fg, bg, cell=(8, 14), fsize=13, bars=None, graph=None, cursor_at=None, title=None, tail=None, tail_y=0):
    img = Image.new("RGB", (w, h), bg)
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(FONT, fsize)
    cw, ch = cell
    y0 = 6
    if title:
        d.rectangle([0, 0, w, ch + 4], fill=fg)
        d.text((6, 2), title, font=f, fill=bg)
        y0 = ch + 10
    for i, ln in enumerate(lines):
        c = fg
        if ln.startswith("!"):
            ln = ln[1:]; c = (255, 90, 70) if fg == GREEN else (255, 120, 60)
        elif ln.startswith("~"):
            ln = ln[1:]; c = tuple(int(v * 0.55) for v in fg)
        d.text((6, y0 + i * ch), ln, font=f, fill=c)
    if bars:
        by = y0 + len(lines) * ch + 6
        for k, (lab, v) in enumerate(bars):
            d.text((6, by + k * (ch + 2)), "%-9s" % lab, font=f, fill=fg)
            x0 = 6 + cw * 10
            d.rectangle([x0, by + k * (ch + 2) + 2, x0 + 150, by + k * (ch + 2) + ch - 2], outline=fg)
            d.rectangle([x0 + 2, by + k * (ch + 2) + 4, x0 + 2 + int(146 * v), by + k * (ch + 2) + ch - 4], fill=fg)
    if graph:
        gx0, gy0, gx1, gy1 = graph
        d.rectangle([gx0, gy0, gx1, gy1], outline=fg)
        for gx in range(gx0, gx1, 24):
            d.line([gx, gy0, gx, gy1], fill=tuple(int(v * 0.25) for v in fg))
        for gy in range(gy0, gy1, 16):
            d.line([gx0, gy, gx1, gy], fill=tuple(int(v * 0.25) for v in fg))
        rng = random.Random(7)
        pts = []
        for x in range(gx0 + 2, gx1 - 1, 3):
            t = (x - gx0) / (gx1 - gx0)
            v = 0.55 + 0.25 * math.sin(t * 9) + 0.08 * math.sin(t * 31) + 0.04 * rng.gauss(0, 1)
            pts.append((x, gy1 - 3 - v * (gy1 - gy0 - 6)))
        d.line(pts, fill=fg, width=1)
    for i, ln in enumerate(tail or []):
        c = (255, 90, 70) if ln.startswith('!') else fg
        d.text((6, tail_y + i * ch), ln.lstrip('!'), font=f, fill=c)
    if cursor_at is not None:
        cx, cy = cursor_at
        d.rectangle([6 + cx * cw, y0 + cy * ch, 6 + cx * cw + cw - 2, y0 + cy * ch + ch - 3], fill=fg)
    glow = img.filter(ImageFilter.GaussianBlur(1.6)).point(lambda v: int(v * 0.55))
    img = ImageChops.add(img, glow)
    scan = Image.new("L", (w, h), 255)
    sd = ImageDraw.Draw(scan)
    for yy in range(1, h, 2):
        sd.line([0, yy, w, yy], fill=190)
    vig = Image.radial_gradient("L").resize((w, h)).point(lambda v: 255 - int(v * 0.30))
    img = ImageChops.multiply(img, Image.merge("RGB", (scan, scan, scan)))
    img = ImageChops.multiply(img, Image.merge("RGB", (vig, vig, vig)))
    img.save(os.path.join(OUT, name))


os.makedirs(OUT, exist_ok=True)
BG_G = (4, 18, 10)
BG_A = (22, 12, 2)

# schermi a parete 384x256 (rapporto 3:2 del pannello)
screen("scr_wall_0.png", 384, 256, [
    "ZOGRED MINE - SECTOR 4 CONTROL NET",
    "~(C) 1989 ROSSUM SYSTEMS  V2.31",
    "",
    "LINE 1  MAIN SHAFT POWER ... OK",
    "LINE 2  VENTILATION ........ OK",
    "!LINE 3  COOLANT PUMP B ..... FAULT",
    "LINE 4  EMERGENCY BUS ...... OFF",
    "LINE 5  LIFT CAGE .......... LOCKED",
    "LINE 6  DATA CENTER ........ STANDBY",
    "",
    "> RESET LINE 3",
    "!ERR 0417: ACCESS DENIED (LEVEL 2)",
    "> _",
], GREEN, BG_G, title=" SYSTEM STATUS  04:17:32", cursor_at=(2, 12))
screen("scr_wall_1.png", 384, 256, [
    "SHAFT TEMPERATURE LOG  (DEG C)",
    "~TIME   L1   L2   L3   L4   CORE",
    "00:00   21   23   31   24   188",
    "01:00   21   23   34   24   191",
    "02:00   22   24   39   25   197",
    "03:00   22   24   47   25   204",
    "!04:00   23   25   63   26   229",
    "!04:17   23   25   71   26   241",
    "",
    "ALARM LIMIT ........ CORE 220",
    "COOLANT FLOW ....... 38 PCT",
    "OPERATOR ........... NONE LOGGED",
], AMBER, BG_A, title=" TEMP / PRESSURE TABLE", bars=[("CORE", 0.83), ("PRESS", 0.61)])
screen("scr_wall_2.png", 384, 256, [
    "REACTOR OUTPUT  MW",
    "~SCALE 0-500   RATE 1 MIN",
], GREEN, BG_G, title=" POWER TRACE  CH-2", graph=(8, 52, 376, 176), tail=["OUTPUT 311 MW   DEMAND 480 MW", "!SHORTFALL 169 MW  LOAD SHED ON", "> _"], tail_y=184)

# CRT da scrivania 320x240 (4:3)
screen("scr_crt_0.png", 320, 240, [
    "ROSSUM OS 3.1",
    "~COPYRIGHT 1991",
    "",
    "LOGIN: OPERATOR",
    "PASSWORD: ********",
    "",
    "WELCOME. LAST LOGIN 12/03/92",
    "",
    "C:\\>DIR",
    " LOGBOOK  TXT    4 KB",
    " SHIFT    DAT   18 KB",
    " ALARMS   LOG   92 KB",
    "C:\\>_",
], GREEN, BG_G, cursor_at=(4, 12))
screen("scr_crt_1.png", 320, 240, [
    "SHIFT REPORT  12/03/92",
    "~DISPATCH ... SECTOR 4",
    "",
    "06:00 SHIFT CHANGE",
    "09:14 LIFT TEST OK",
    "13:40 PUMP B NOISE",
    "!17:02 PUMP B VIBRATION",
    "!18:20 SEE MAINTENANCE",
    "",
    "NEXT SUPPLY TRAIN 03/14",
    "",
    "PRESS ANY KEY",
], AMBER, BG_A, title=" REPORT 04", cursor_at=None)
print("schermate in", OUT)
