"""Scrivania da terminale con monitor a tubo catodico, tastiera, cassettiera e pila di fogli (data center, righe 350/351: sostituisce le primitive dei terminali).
Operatore verso -Y di Blender (+Z Godot); scrivania 1,2 (X) x 0,9 (Y) x 0,76 m; la faccia dello schermo e' a y=-0.035, h 0,96 m. blender --background --python tools/blender/crt_desk.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("beige", (0.62, 0.58, 0.46), 0.6, 0.0); mat("glass", (0.01, 0.015, 0.012), 0.15, 0.0); mat("paperw", (0.78, 0.76, 0.68), 0.9, 0.0)
mat("deskgrey", (0.30, 0.32, 0.31), 0.55, 0.3)
W, D = 1.2, 0.9
box((0, 0, 0.745), (W, D, 0.035), "wood", 0.006)                                    # piano
for sx in (-1, 1):
    box((sx * (W / 2 - 0.02), 0, 0.36), (0.04, D - 0.06, 0.72), "deskgrey", 0.004)  # fianchi
box((0, D / 2 - 0.04, 0.45), (W - 0.08, 0.02, 0.5), "deskgrey", 0.004)              # pannello posteriore
box((0, 0, 0.18), (W - 0.08, D - 0.1, 0.02), "deskgrey", 0.004)                     # ripiano basso
for k in range(3):                                                                  # cassettiera sul lato +X
    box((0.38, -D / 2 + 0.06, 0.62 - k * 0.17), (0.34, 0.02, 0.15), "steel", 0.004)
    box((0.38, -D / 2 + 0.045, 0.62 - k * 0.17), (0.12, 0.015, 0.02), "dark", 0.003)
box((0.38, 0, 0.36), (0.36, D - 0.1, 0.5), "deskgrey", 0.004)
# monitor CRT: cornice frontale, vetro incassato, corpo posteriore rastremato, collo e base girevole
box((0, -0.01, 0.96), (0.38, 0.05, 0.32), "beige", 0.012)
box((0, -0.034, 0.96), (0.29, 0.004, 0.22), "glass", 0.0)
box((0, 0.13, 0.955), (0.30, 0.26, 0.25), "beige", 0.02)
box((0, 0.27, 0.95), (0.20, 0.08, 0.17), "beige", 0.015)
box((0, 0.1, 0.80), (0.16, 0.16, 0.03), "beige", 0.008)
cyl((0, 0.1, 0.775), 0.12, 0.02, "beige", 'Z', 20)
for k in range(5):
    box((0.1 + k * 0.012 - 0.03, 0.08, 1.088), (0.006, 0.12, 0.004), "dark")       # feritoie
box((0.15, -0.037, 0.865), (0.02, 0.006, 0.012), "sg")                               # led
# tastiera con tasti
box((0, -0.3, 0.775), (0.46, 0.18, 0.025), "beige", 0.006)
for r in range(4):
    for k in range(12):
        box((-0.2 + k * 0.0365, -0.35 + r * 0.04, 0.792), (0.028, 0.03, 0.01), "dark")
box((0, -0.265, 0.792), (0.3, 0.025, 0.01), "dark")
cyl((0.0, -0.3, 0.775), 0.0, 0.0, "dark", 'Z', 3) if False else None
# fogli, tazza
for k in range(4):
    box((0.42 + 0.01 * k, -0.18, 0.766 + 0.0035 * k), (0.21, 0.3, 0.003), "paperw", 0.0, 0.0, 0.1 * k)
cyl((-0.48, -0.25, 0.8), 0.04, 0.09, "red", 'Z', 14)
export("crt_desk")
