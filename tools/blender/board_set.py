"""Cornici, targhe e barre luminose al posto di scatole lisce (voci 30/59, dev DC): cornici di mappa, piano e manifesto con modanatura e borchie, targa d'ingresso del laboratorio,
targhetta e listello del tavolo del lanciafiamme, plafoniera della sala comunicazioni, cupolette/tappi/lenti del quadro radio, cassetta dei nastri.
Fronte verso -Y blender (+Z Godot), Z alto. La superficie 'concrete' riceve il materiale dal codice.
blender --background --python tools/blender/board_set.py"""
import os, math
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("concrete", (0.5, 0.5, 0.5), 0.6, 0.0)
mat("frame", (0.12, 0.1, 0.075), 0.55, 0.35)
mat("plate", (0.22, 0.2, 0.17), 0.6, 0.5)
def reset():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def frame(name, w, h, d, border, lip, key="frame", back="dark"):
    """fondo w x h x d, modanatura larga 'border' che sporge fino a y=-lip, borchie agli angoli"""
    box((0, 0, 0), (w, d, h), back, 0.002)
    dy = lip - d / 2
    yc = -(d / 2 + dy / 2)
    for s in (-1, 1):
        box((0, yc, s * (h / 2 - border / 2)), (w, dy, border), key, min(dy, border) * 0.3)
        box((s * (w / 2 - border / 2), yc, 0), (border, dy, h - 2 * border), key, min(dy, border) * 0.3)
        for t in (-1, 1):
            cyl((s * (w / 2 - border / 2), -lip - 0.002, t * (h / 2 - border / 2)), border * 0.22, 0.004, "brass", 'Y', 8)
    export(name); reset()
frame("board_frame_map", 2.32, 1.62, 0.012, 0.06, 0.03)
frame("board_frame_plan", 3.14, 2.14, 0.01, 0.07, 0.028)
frame("board_frame_poster", 1.14, 1.64, 0.03, 0.05, 0.027)
frame("plaque_lab", 1.94, 0.54, 0.03, 0.03, 0.022, "steel", "plate")
frame("plaque_flame", 0.9, 0.2, 0.012, 0.014, 0.0078, "brass", "plate")
# listello luminoso del tavolo (materiale dal codice)
cyl((0, 0, 0), 0.0065, 1.38, "concrete", 'X', 10)
for s in (-1, 1):
    cyl((s * 0.694, 0, 0), 0.0075, 0.012, "concrete", 'X', 10, 0.002)
export("flame_strip"); reset()
# diffusore della sala comunicazioni (3,4 x 0,16 x 0,05): semiguscio con nervature
box((0, 0, 0), (3.38, 0.14, 0.04), "concrete", 0.016)
for k in range(18):
    x = -1.615 + k * 0.19
    box((x, 0, 0), (0.012, 0.16, 0.05), "concrete", 0.004)
for s in (-1, 1):
    box((s * 1.685, 0, 0), (0.03, 0.16, 0.05), "concrete", 0.008)
export("light_bar"); reset()
# cupoletta spia (raggio 0,026)
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=0.026)
o = bpy.context.active_object; o.scale = (1, 1, 0.9); fin(o, "concrete")
cyl((0, 0, -0.012), 0.0285, 0.006, "concrete", 'Z', 16, 0.002)
export("radio_dome"); reset()
# tappo del pulsante (raggio 0,05, alto 0,04 lungo l'asse Godot Y)
cyl((0, 0, -0.006), 0.05, 0.028, "concrete", 'Z', 20, 0.006)
cyl((0, 0, 0.012), 0.043, 0.016, "concrete", 'Z', 20, 0.007)
export("radio_cap"); reset()
# lente rettangolare 0,1 x 0,03 x 0,015
box((0, 0, 0), (0.1, 0.012, 0.03), "concrete", 0.004)
box((0, -0.006, 0), (0.086, 0.004, 0.02), "concrete", 0.0015)
export("radio_lens"); reset()
# cassetta dei nastri dell'M60 (0,28 x 0,18 x 0,16)
box((0, 0, -0.012), (0.27, 0.17, 0.125), "olive", 0.008)
box((0, 0, 0.058), (0.285, 0.182, 0.026), "olive", 0.006)
for s in (-1, 1):
    box((s * 0.137, 0, -0.012), (0.008, 0.11, 0.07), "dark", 0.002)
    box((s * 0.07, -0.089, 0.03), (0.026, 0.01, 0.055), "steel", 0.002)
    cyl((s * 0.05, 0, 0.082), 0.004, 0.022, "steel", 'Z', 8)
cyl((0, 0, 0.093), 0.006, 0.11, "steel", 'X', 8)
box((0, -0.0865, -0.02), (0.13, 0.004, 0.035), "yellow", 0.001)
for k in range(5):
    x = -0.05 + k * 0.025
    cyl((x, 0.05, 0.085), 0.008, 0.06, "brass", 'Y', 8, 0.002)
box((0, 0.05, 0.074), (0.13, 0.02, 0.008), "dark")
export("ammo_belt_box"); reset()
