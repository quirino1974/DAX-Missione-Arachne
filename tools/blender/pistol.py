# Pistola semiautomatica generica MDSC (nessun marchio). Canna lungo +X, Z su, origine in basso al centro del fusto.
# Uso: blender -b --python pistol.py -- <uscita.glb>
import os, sys
_D = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(_D, "_mdsc_head.py")).read(), "head", "exec"), globals())
SZ = 1024
BEVEL_MIN = 0.0
EXTRA_KIND = {"Acciaio": ((0.11, 0.115, 0.125), (0.55, 0.55, 0.57), 0.34, 0.92),
              "Plastica": ((0.045, 0.045, 0.045), (0.2, 0.2, 0.2), 0.72, 0.0),
              "Gomma": ((0.03, 0.03, 0.03), (0.12, 0.12, 0.12), 0.9, 0.0)}
T = math.radians(12)
def b(c, s, key, bevel=0.0012, rot=(0, 0, 0)):
    return box(c, s, key, bevel, rot=rot)
# carrello (acciaio) con muso inclinato, tacche di rinculo, finestra di espulsione, mire
b((0.005, 0, 0.13), (0.19, 0.026, 0.034), "steel", 0.003)
b((0.098, 0, 0.1215), (0.012, 0.022, 0.012), "steel", 0.002)
cyl((0.108, 0, 0.128), 0.0055, 0.02, "steel", "X", 16, 0.001)
for i in range(7):
    b((-0.089 + i * 0.0065, 0, 0.13), (0.0028, 0.0275, 0.03), "trim", 0)
b((0.01, 0.0131, 0.136), (0.05, 0.0012, 0.016), "trim", 0)
b((-0.088, 0, 0.1515), (0.012, 0.016, 0.008), "trim", 0.0015)
b((-0.088, 0, 0.1495), (0.004, 0.006, 0.004), "decal", 0)
b((0.09, 0, 0.1515), (0.007, 0.005, 0.008), "trim", 0.001)
b((0.091, 0, 0.1535), (0.002, 0.003, 0.003), "decal", 0)
# fusto in polimero, ponticello, grilletto
b((0.0, 0, 0.108), (0.17, 0.022, 0.018), "trim", 0.003)
b((0.062, 0, 0.099), (0.05, 0.022, 0.02), "trim", 0.003)
b((0.048, 0, 0.083), (0.005, 0.016, 0.035), "trim", 0.002)
b((0.012, 0, 0.0715), (0.074, 0.016, 0.006), "trim", 0.002)
b((-0.008, 0, 0.0885), (0.008, 0.008, 0.022), "steel", 0.0015, rot=(0, math.radians(-12), 0))
b((0.02, 0, 0.107), (0.01, 0.012, 0.004), "steel", 0.001)
# impugnatura inclinata con pannelli antiscivolo, fondello del caricatore
b((-0.064, 0, 0.055), (0.04, 0.024, 0.108), "trim", 0.004, rot=(0, T, 0))
for sy in (-1, 1):
    b((-0.064, sy * 0.0125, 0.055), (0.034, 0.0022, 0.092), "rubber", 0.0008, rot=(0, T, 0))
    for k in range(5):
        z = 0.022 + k * 0.016
        b((-0.0715 + z * math.tan(T) * 0.0 + (z - 0.055) * math.tan(T), sy * 0.0137, z), (0.028, 0.0008, 0.003), "trim", 0, rot=(0, T, 0))
b((-0.0775, 0, 0.003), (0.044, 0.026, 0.007), "steel", 0.002, rot=(0, T, 0))
b((-0.095, 0, 0.121), (0.014, 0.008, 0.012), "steel", 0.002)
exec(compile(open(os.path.join(_D, "_mdsc_tail.py")).read(), "tail", "exec"), globals())
