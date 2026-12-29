"""Scaffale metallico con apparecchiature del laboratorio 1 (righe 350/351): quattro ripiani su montanti a pannello, strumenti scuri con manopole e display, scatole verdi e contenitori. 0,5 x 1,1 x 2,3 m;
lungo asse = X di Blender, fronte verso -Y (con yaw -PI/2 in Godot guarda -X). Origine a terra al centro. blender --background --python tools/blender/lab_shelf_equip.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.3, 0.32, 0.33), 0.55, 0.4); mat("olive", (0.2, 0.26, 0.17), 0.45, 0.3)
for sy in (0.1, 0.8, 1.5, 2.2):
    box((0, 0, sy), (1.1, 0.5, 0.04), "grey", 0.004)
    box((0, -0.25, sy + 0.03), (1.1, 0.012, 0.05), "grey", 0.003)
for sx in (-0.55, 0.55):
    box((sx, 0, 1.15), (0.04, 0.5, 2.3), "grey", 0.004)
for h in (0.3, 1.0, 1.7):
    box((0.25, 0.02, h + 0.12), (0.4, 0.36, 0.22), "dark", 0.01)                            # strumento
    box((0.25, -0.162, h + 0.12), (0.34, 0.008, 0.16), "grey")
    box((0.1, -0.168, h + 0.12), (0.06, 0.006, 0.05), "sg")
    for k in range(3): cyl((0.25 + k * 0.07, -0.17, h + 0.12), 0.018, 0.012, "steel", 'Y', 10)
    box((-0.28, -0.02, h + 0.1), (0.3, 0.34, 0.18), "olive", 0.01)                          # cassa
    box((-0.28, -0.195, h + 0.1), (0.2, 0.006, 0.03), "dark")
    cyl((-0.02, 0.1, h + 0.07), 0.05, 0.1, "steel", "Z", 10)
export("lab_shelf_equip")
