"""Moduli del pozzo: guida (3 m, profilato a doppio T con giunto a piastre e bulloni) e telaio di irrigidimento tra le quattro guide.
Guida: origine alla base, asse Y. Telaio: origine al centro, 3.3 x 3.3, controventi diagonali. Tre file: elevator_rail.glb, elevator_brace.glb"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from elev_lib import *
which = sys.argv[sys.argv.index("--") + 1]
reset()
if which == "rail":
    m = Model("Guida")
    L = 3.0
    m.box((0, L / 2, 0), (0.026, L, 0.12), "steel")              # anima
    for s in (-1, 1):
        m.box((s * 0.045, L / 2, 0), (0.026, L, 0.12), "steel") if False else None
    m.box((0, L / 2, 0.055), (0.12, L, 0.02), "steel")           # ali
    m.box((0, L / 2, -0.055), (0.12, L, 0.02), "steel")
    # giunto a ganasce in alto (asimmetrico: la prossima guida si appoggia sotto)
    m.box((0.036, L - 0.2, 0.0), (0.012, 0.4, 0.1), "rust")
    m.box((-0.036, L - 0.2, 0.0), (0.012, 0.4, 0.1), "rust")
    for y in (L - 0.07, L - 0.13, L - 0.27, L - 0.33):
        m.bolt((0.043, y, 0.0), "+X", r=0.014)
        m.bolt((-0.043, y, 0.0), "-X", r=0.014)
    # fermi di fissaggio ogni 1.5 m
    for y in (0.75,):
        m.box((0, y, 0.075), (0.16, 0.06, 0.03), "iron")
        m.bolt((0.06, y, 0.094), "+Z", r=0.012)
        m.bolt((-0.06, y, 0.094), "+Z", r=0.012)
    finish(m, "elevator_rail")
elif which == "brace":
    m = Model("Telaio")
    S = 1.65
    for s in (-1, 1):
        m.box((0, 0, s * S), (2 * S, 0.1, 0.07), "steel")
        m.box((0, 0.045, s * S), (2 * S, 0.012, 0.14), "steel")
        m.box((s * S, 0, 0), (0.07, 0.1, 2 * S), "steel")
        m.box((s * S, 0.045, 0), (0.14, 0.012, 2 * S), "steel")
    m.beam((-S, 0.0, -S), (S, 0.0, S), 0.06, 0.06, "rust")
    m.beam((-S, 0.0, S), (S, 0.0, -S), 0.06, 0.06, "rust")
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.box((sx * S, 0.0, sz * S), (0.22, 0.14, 0.22), "iron")
            for a in (-1, 1):
                for b in (-1, 1):
                    m.bolt((sx * S + a * 0.07, 0.07, sz * S + b * 0.07), "+Y", r=0.014)
    m.box((0, -0.12, 0), (0.1, 0.12, 0.1), "rust")
    finish(m, "elevator_brace")
