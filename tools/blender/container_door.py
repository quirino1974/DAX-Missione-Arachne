# Anta del container: lamiera ondulata con barre di chiusura, maniglie a camma, cerniere e ammaccature dall'interno (i mutanti la sfondano).
# Uso: COL=olive|wag NAME=container_door_a blender -b --python container_door.py      L'origine e' la cerniera; l'anta si estende lungo +X (1.25 m), alta 2.2 m, spessa 6 cm (fronte esterno +Y).
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
COL = os.environ.get("COL", "olive")
NAME = os.environ.get("NAME", "container_door_a")
W, H, T = 1.25, 2.2, 0.06
box((W / 2, 0.0, H / 2), (W, T * 0.5, H), COL, 0.004)                      # lamiera di fondo
for i in range(11):                                                         # nervature verticali (ondulazione)
    box((0.07 + i * (W - 0.14) / 10, T * 0.35, H / 2), (0.05, T * 0.5, H - 0.12), COL, 0.006)
box((W / 2, T * 0.2, 0.06), (W, T, 0.12), "dark", 0.004)                    # traverse di telaio
box((W / 2, T * 0.2, H - 0.06), (W, T, 0.12), "dark", 0.004)
box((0.04, T * 0.2, H / 2), (0.08, T, H), "dark", 0.004)
box((W - 0.04, T * 0.2, H / 2), (0.08, T, H), "dark", 0.004)
for x in (W * 0.45, W * 0.75):                                              # barre di chiusura con camme
    cyl((x, T * 0.9, H / 2), 0.016, H - 0.1, "steel", 'Z', 8)
    for z in (0.35, H - 0.35):
        box((x, T * 0.9, z), (0.07, 0.03, 0.05), "steel", 0.004)
    box((x + 0.05, T * 1.5, 1.05), (0.12, 0.02, 0.02), "steel", 0.003)      # leva
    box((x, T * 1.2, 1.05), (0.04, 0.05, 0.05), "steel", 0.004)
for z in (0.3, 1.1, 1.9):                                                   # cerniere
    cyl((0.0, T * 0.6, z), 0.025, 0.14, "steel", 'Z', 10)
    box((0.04, T * 0.6, z), (0.08, 0.02, 0.1), "steel", 0.003)
# targa di identificazione e adesivo di rischio biologico (riquadri)
box((W * 0.6, T * 0.8, 1.6), (0.3, 0.008, 0.18), "dial", 0.0)
box((W * 0.6, T * 0.82, 1.6), (0.26, 0.006, 0.02), "dark", 0.0)
box((W * 0.28, T * 0.8, 1.7), (0.18, 0.008, 0.18), "yellow", 0.0, 0, 0.785)
# ammaccature violente dall'interno e ruggine ai bordi
for (x, z, rx, rz) in ((0.5, 1.1, 0.5, 0.35), (0.8, 1.5, 0.35, 0.28), (0.6, 0.7, 0.4, 0.3)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=1.0, location=(x, -T * 0.25 + 0.012, z))
    o = bpy.context.active_object; o.scale = (rx * 0.5, 0.05, rz * 0.5)
    fin(o, "rust")
box((W / 2, T * 0.5, 0.02), (W, 0.03, 0.04), "rust", 0.0)
export(NAME)
