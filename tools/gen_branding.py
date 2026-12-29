#!/usr/bin/env python3
"""Icona a tema Android e schermata d'avvio col nostro ragno (al posto del logo Godot), ricavate da assets/icon/icon_512.png.
assets/icon/icon_mono_432.png: sagoma bianca del ragno nella zona sicura; assets/icon/boot_splash.png: ragno e titolo.
Uso: python3 tools/gen_branding.py"""
import os
from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ICON = os.path.join(ROOT, "assets", "icon")

src = Image.open(os.path.join(ICON, "icon_512.png")).convert("RGB")
r, g, b = src.split()
mask = ImageChops.subtract(r, g).point(lambda v: max(0, min(255, (v - 40) * 3)))      # solo il rosso del ragno (il mirino e' azzurro)
spider = mask.crop(mask.getbbox())

def fit(im, side):
    k = side / max(im.size)
    return im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)

m = fit(spider, 230)      # zona sicura dell'icona adattiva: cerchio di 264 px su 432
a = Image.new("L", (432, 432), 0)
a.paste(m, ((432 - m.width) // 2, (432 - m.height) // 2))
mono = Image.new("RGBA", (432, 432), (255, 255, 255, 0))
mono.putalpha(a)
mono.save(os.path.join(ICON, "icon_mono_432.png"))

BG = (14, 16, 21)      # uguale a application/boot_splash/bg_color
splash = Image.new("RGB", (1280, 720), BG)
s = fit(spider, 360)
splash.paste(Image.new("RGB", s.size, (224, 26, 36)), ((1280 - s.width) // 2, 110), s)
d = ImageDraw.Draw(splash)
f = ImageFont.truetype(os.path.join(ROOT, "assets", "fonts", "SairaStencilOne-Regular.ttf"), 76)
d.text((640, 580), "DAX: Missione Arachne", font=f, fill=(242, 184, 82), anchor="mm")
splash.save(os.path.join(ICON, "boot_splash.png"))
print("ok")
