"""Modulo di binario da 2,8 m (425.19): due rotaie con profilo a doppio T (suola, anima, fungo), quattro traverse di legno con smusso, piastre di appoggio, quattro caviglie per rotaia e giunto con ganasce. Asse lungo X, rotaie a y=+-0,72, cima rotaia a z=0,13 come il resto dei binari. Origine al centro a terra.
blender --background --python tools/blender/track_module.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
L = 2.8
for s in (-0.72, 0.72):
    prof = [(s - 0.035, 0.05), (s + 0.035, 0.05), (s + 0.035, 0.062), (s + 0.01, 0.07), (s + 0.01, 0.105), (s + 0.03, 0.112), (s + 0.03, 0.13), (s - 0.03, 0.13), (s - 0.03, 0.112), (s - 0.01, 0.105), (s - 0.01, 0.07), (s - 0.035, 0.062)]
    fin(prism(prof, -L / 2, L / 2), "steel", 0.002)
for k in range(4):
    x = -L / 2 + 0.35 + k * 0.7
    box((x, 0, 0.03), (0.22, 2.0, 0.06), "wood", 0.008)
    for s in (-0.72, 0.72):
        box((x, s, 0.056), (0.16, 0.14, 0.012), "steel", 0.002)
        for dx in (-0.05, 0.05):
            for dy in (-0.05, 0.05):
                cyl((x + dx, s + dy, 0.066), 0.007, 0.012, "rust", 'Z', 6)
for s in (-0.72, 0.72):
    for dy in (-0.03, 0.03):
        box((0, s + dy, 0.085), (0.4, 0.012, 0.04), "steel", 0.002)
export("track_module")
