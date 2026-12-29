"""Telaio metallico della vetrata del laboratorio 2 (convoy.gd _lab2): montanti d'angolo, traversi a 0,92 e 2,62 m, traversa mediana, due ante con battuta e maniglioni, zoccolo, targa scura sotto la scritta e lettore
a tessera danneggiato con fili che penzolano. Il vetro e i ragni restano in codice. Origine: piano della parete (x=xw) al centro della vetrata (z=zm), a terra; la parete guarda -X Godot. Coordinate Godot (dx, y, dz)
-> Blender (dx, -dz, y). blender --background --python tools/blender/lab2_window.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("blue", (0.08, 0.2, 0.5), 0.8, 0.0)
def gb(c, s, key, bev=0.0, ry=0.0, rz=0.0): box((c[0], -c[2], c[1]), (s[0], s[2], s[1]), key, bev, ry, rz)
for zz in (3.0, -3.0): gb((-0.03, 1.7, zz), (0.09, 1.8, 0.07), "steel")
for zz in (1.3, 1.0, -1.0, -1.3): gb((-0.03, 1.31, zz), (0.07, 2.62, 0.05), "steel")
gb((-0.03, 0.04, 0), (0.09, 0.08, 2.6), "steel")
gb((-0.03, 0.92, 0), (0.09, 0.06, 6.0), "steel")
gb((-0.03, 2.62, 0), (0.09, 0.06, 6.0), "steel")
gb((-0.03, 1.77, 2.15), (0.09, 0.04, 1.7), "steel")
gb((-0.03, 1.77, -2.15), (0.09, 0.04, 1.7), "steel")
gb((-0.03, 1.77, 0), (0.09, 0.05, 2.0), "steel")
gb((-0.03, 1.7, 0), (0.09, 1.8, 0.05), "steel")
for sg in (-1.0, 1.0): gb((-0.1, 1.05, sg * 0.14), (0.05, 0.55, 0.04), "steel")
rz = 1.5
RX = -0.32      # lettore su un palo davanti al vetro (non dietro i montanti): visibile da ogni angolo del corridoio
gb((RX, 0.55, rz), (0.07, 1.1, 0.07), "steel")
gb((RX, 0.02, rz), (0.3, 0.04, 0.3), "steel")
gb((RX - 0.0, 1.25, rz), (0.05, 0.32, 0.2), "dark")
gb((RX - 0.035, 1.33, rz), (0.03, 0.1, 0.12), "sr")
gb((RX - 0.035, 1.16, rz + 0.04), (0.02, 0.06, 0.1), "steel", 0.0, 0.0, 0.0)
for k, col in enumerate(("red", "blue", "yellow")):
    gb((RX - 0.05, 1.04 - k * 0.03, rz - 0.04 + k * 0.04), (0.012, 0.18, 0.012), col, 0.0, -(0.5 + 0.2 * k))
gb((-0.012, 2.8, 0), (0.02, 0.32, 2.5), "dark")
export("lab2_window")
