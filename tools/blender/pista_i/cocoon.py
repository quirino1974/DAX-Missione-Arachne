"""Bozzolo di seta (Lab 2, sala infestata) - pista I, sostituisce le 7 sfere schiacciate di convoy.gd::_lab2_infest.
blender -b --python cocoon.py -- q=alta|media. Asse lungo = Y (in Godot -Z), lunghezza 0.48 m, diametro 0.22 m, centro nell'origine."""
import os, math, random
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "common.py")).read())
SL = ["white", "sand", "rubber", "black"]
reset()
K = Kit("pod_cocoon", SL)
LL, RR_ = 0.48, 0.11
prof = []
n = 14
for i in range(n + 1):
    t = i / n
    r = RR_ * math.sin(math.pi * t) ** 0.62 * (1.0 + 0.08 * math.sin(t * 9.0))
    prof.append((t * LL - LL / 2, r if 0 < i < n else 0))
K.lathe((0, 0, 0), prof, "white", "Y", 20)
rnd = random.Random(7)
# fasce di seta avvolte a spirale
for k in range(9):
    t = 0.12 + 0.76 * k / 8.0
    y = t * LL - LL / 2
    r = RR_ * math.sin(math.pi * t) ** 0.62 * 1.04
    K.torus((0, y, 0), r, 0.0045 + 0.002 * rnd.random(), "sand" if k % 3 == 0 else "white", "Y", 20, 5, rot=(rnd.uniform(-0.12, 0.12), 0, rnd.uniform(-0.12, 0.12)))
# fili che escono e ancorano alla parete
for k in range(7):
    a = rnd.uniform(0, 2 * math.pi); y = rnd.uniform(-0.22, 0.22)
    r = RR_ * math.sin(math.pi * (y / LL + 0.5)) ** 0.62
    p0 = (math.cos(a) * r, y, math.sin(a) * r)
    p1 = (math.cos(a) * (r + rnd.uniform(0.04, 0.09)), y + rnd.uniform(-0.06, 0.06), math.sin(a) * (r + rnd.uniform(0.04, 0.09)))
    K.rod(p0, p1, 0.0016, "white", 6)
# punta con ciuffo di fibre
for k in range(6):
    a = k * math.pi / 3
    K.rod((0, LL / 2 - 0.01, 0), (math.cos(a) * 0.025, LL / 2 + 0.05, math.sin(a) * 0.025), 0.0012, "sand", 5)
export_kit(K, "pod_cocoon")
