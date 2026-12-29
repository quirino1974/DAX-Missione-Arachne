"""Cartuccia calibro 12 (nessun marchio) per la ricarica della doppietta - dev P. blender -b --python shell.py -- q=alta|media [out=DIR] [size=256]
Asse lungo +X (la base e' a x=0, il bordo a x=0.0665), origine alla base. Una mesh separata: nel gioco se ne usano 2 (nuove) + 2 (esaurite), animate dalla ricarica."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_hull(c):
    r = _mat_out(c, (0.45, 0.03, 0.025), (0.7, 0.2, 0.18), 0.55, 0.0, 0.0, 1, 0.5, 0.3, dirt=(0.1, 0.02, 0.015), dirt_a=0.5)
    v = c.noise(900, 2, 0.5, 0.0, (1, 1, 1)); r["height"] = c.addv(r["height"], c.rng(v, 0.3, 0.7, 0.0, 0.4), clamp=False)
    return r
MATLIB.update({"hull": mat_hull})
reset()
K = Kit("shell_pc", ["hull", "brass", "steel", "black"])
R = 0.0102
K.lathe((0.0, 0, 0), [(0.0, 0.0), (0.0, R + 0.0006), (0.0012, R + 0.0008), (0.0024, R + 0.0008), (0.0026, R), (0.0165, R), (0.0165, R * 0.99), (0.0165, R)], "brass", "X", 28)    # culatta con bordo
K.lathe((0.0165, 0, 0), [(0.0, R), (0.0006, R * 1.002), (0.062, R * 1.001), (0.0624, R * 0.99), (0.0645, R * 0.97), (0.0665, R * 0.92)], "hull", "X", 28)                 # corpo in plastica
K.lathe((0.0, 0, 0), [(0.0, 0.0), (-0.0006, 0.0), (-0.0006, 0.0034), (0.0, 0.0034)], "steel", "X", 16)                                                                  # innesco
K.lathe((0.0665, 0, 0), [(0.0, R * 0.92), (0.0, 0.0), (-0.0004, 0.0)], "black", "X", 20)                                                                                 # chiusura a stella (disco)
for k in range(6):
    a = k * PI / 3
    K.box((0.0667, 0.0052 * math.cos(a), 0.0052 * math.sin(a)), (0.0006, 0.0095, 0.0006), "black", rot=(a + PI / 2, 0, 0), bev=0.0001)
go(K, "shell_pc")
