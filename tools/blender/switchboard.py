"""Quadro elettrico a muro della sala radio (img 34): cassa di lamiera con cornice rialzata e smussata, cerniere, serratura, bulloni d'angolo, feritoie di ventilazione,
sedi dei manometri con ghiere, vani delle leve, portaetichette e targa di avviso. 2,16 x 1,5 m, fronte verso -Y blender (+Z Godot), origine al centro, retro a y=+0.04.
blender --background --python tools/blender/switchboard.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("plate", (0.2, 0.25, 0.17), 0.5, 0.35); mat("warn", (0.7, 0.55, 0.05), 0.6, 0.1)
F = -0.04     # piano frontale
box((0, 0.0, 0), (2.1, 0.08, 1.5), "olive", 0.012)                                   # cassa
box((0, F + 0.0, 0.74), (2.16, 0.06, 0.05), "dark", 0.01); box((0, F, -0.74), (2.16, 0.06, 0.05), "dark", 0.01)   # cornice
for sg in (-1, 1):
    box((sg * 1.07, F, 0), (0.05, 0.06, 1.5), "dark", 0.01)
    for z in (0.66, -0.66): cyl((sg * 0.98, F - 0.012, z), 0.02, 0.02, "steel", 'Y', 8)                # bulloni d'angolo
    for z in (0.5, -0.5): box((sg * 1.1, F + 0.03, z), (0.035, 0.05, 0.16), "steel", 0.008)           # cerniere/gancetti
# fasce e portaetichette
for z in (0.52, 0.03, -0.36): box((0, F - 0.004, z), (1.9, 0.01, 0.02), "dark")
box((0, F - 0.006, 0.64), (1.4, 0.012, 0.09), "steel", 0.004); box((0, F - 0.009, 0.64), (1.34, 0.01, 0.06), "warn")   # targa in alto
box((0, F - 0.006, -0.69), (1.2, 0.012, 0.07), "steel", 0.004); box((0, F - 0.009, -0.69), (1.14, 0.01, 0.045), "warn")
# sedi dei manometri: anello, ghiera e profondita'
for x in (0.45, 0.82):
    for rad, mn, key, dy in ((0.215, 0.014, "steel", 0.02), (0.195, 0.008, "dark", 0.012)):
        bpy.ops.mesh.primitive_torus_add(major_radius=rad, minor_radius=mn, major_segments=32, minor_segments=8, location=(x, F - dy, -0.5), rotation=(math.pi / 2, 0, 0))
        fin(bpy.context.active_object, key, 0.0)
    for a in range(8): cyl((x + 0.235 * math.cos(a * math.pi / 4), F - 0.02, -0.5 + 0.235 * math.sin(a * math.pi / 4)), 0.008, 0.012, "steel", 'Y', 6)
# vani delle leve (cornice rilevata)
for x in (-0.7, 0.0, 0.7):
    box((x, F - 0.006, 0.28), (0.3, 0.012, 0.48), "steel", 0.006)
    box((x, F - 0.012, 0.28), (0.26, 0.012, 0.44), "dark", 0.004)
    box((x, F - 0.014, 0.55), (0.05, 0.01, 0.02), "steel")
# feritoie di ventilazione in basso a sinistra e serratura
for k in range(7): box((-0.62, F - 0.006, -0.38 - k * 0.055), (0.7, 0.012, 0.022), "dark")
cyl((-1.0, F - 0.016, -0.1), 0.03, 0.03, "brass", 'Y', 12); box((-1.0, F - 0.032, -0.1), (0.008, 0.006, 0.04), "dark")
# cavi in uscita dal basso nel pressacavo
cyl((0.0, F + 0.01, -0.77), 0.05, 0.1, "steel", 'Z', 12)
export("switchboard")
