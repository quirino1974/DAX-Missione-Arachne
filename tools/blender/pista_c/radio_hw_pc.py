"""Minuteria del quadro radio - pista C. blender -b --python radio_hw_pc.py -- w=needle|lever|ledbezel|btnbase|dialbezel q=alta|media
Convenzione: la faccia anteriore del pannello guarda Blender -Y (Godot +Z), l'alto e' Blender +Z (Godot +Y). Origine nel punto di montaggio sul pannello."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib.py")).read())

def mat_red(c): return _mat_out(c, (0.62, 0.05, 0.04), (0.78, 0.22, 0.15), 0.45, 0.0, 0.0, 1, 0.4, 0.15, dirt=(0.12, 0.02, 0.015), dirt_a=0.5)
MATLIB["red"] = mat_red
kv = run_args(); w = kv.get("w", "needle")
reset()
K = Kit("radio_%s_pc" % w, ["steel", "steel_dull", "black", "red", "brass", "glass"])
if w == "needle":
    K.cyl((0, -0.004, 0), 0.02, 0.008, "steel", "Y", 28, bev=0.0015)
    K.cyl((0, -0.009, 0), 0.011, 0.004, "brass", "Y", 20, bev=0.0008)
    K.slab([(-0.007, 0.0), (0.007, 0.0), (0.0025, 0.155), (0.0, 0.165), (-0.0025, 0.155)], 0.003, (0, -0.0075, 0), "red", plane="XZ", bev=0.0005, seg=1)
    K.slab([(-0.006, 0.0), (0.006, 0.0), (0.009, -0.03), (-0.009, -0.03)], 0.003, (0, -0.0075, 0), "red", plane="XZ", bev=0.0005, seg=1)
    K.rod((0, -0.011, 0), (0, -0.013, 0), 0.0045, "steel", 10)
elif w == "lever":
    # asta di acciaio con collare, impugnatura rossa zigrinata (lunghezza 0,24 verso Godot +Z = Blender -Y)
    K.rod((0, 0.0, 0), (0, -0.19, 0), 0.0125, "steel", 14)
    K.cyl((0, -0.012, 0), 0.026, 0.024, "steel_dull", "Y", 28, bev=0.003)
    K.cyl((0, -0.03, 0), 0.0175, 0.014, "steel_dull", "Y", 24, bev=0.002)
    K.knurl((0, -0.215, 0), 0.036, 0.062, "red", "Y", ridges=22, depth=0.0014)
    K.lathe((0, -0.246, 0), [(0, 0.0), (0, 0.032), (-0.006, 0.026), (-0.012, 0.0)], "red", "Y", 28) if False else K.cyl((0, -0.249, 0), 0.03, 0.006, "red", "Y", 28, rad2=0.022, bev=0.002)
    K.cyl((0, -0.182, 0), 0.0385, 0.007, "steel_dull", "Y", 28, bev=0.0015)
elif w == "ledbezel":
    K.cyl((0, 0.0, 0), 0.037, 0.008, "steel", "Y", 32, bev=0.0015)
    K.torus((0, -0.005, 0), 0.0295, 0.0045, "steel", "Y", 32, 8)
    K.cyl((0, 0.005, 0), 0.022, 0.012, "black", "Y", 24, bev=0.001)
    for a in range(3):
        ang = a * 2.094 + 0.5
        K.screw((0.0335 * math.cos(ang), -0.0045, 0.0335 * math.sin(ang)), (0, -1, 0), 0.0035, "steel_dull", rot=ang)
elif w == "btnbase":
    K.cyl((0, 0.0, 0), 0.07, 0.014, "black", "Y", 36, bev=0.002)
    K.knurl((0, -0.012, 0), 0.062, 0.012, "steel_dull", "Y", ridges=26, depth=0.0016)
    K.torus((0, -0.016, 0), 0.054, 0.004, "steel", "Y", 36, 8)
    for a in range(4):
        ang = a * PI / 2 + 0.78
        K.screw((0.066 * math.cos(ang), -0.0075, 0.066 * math.sin(ang)), (0, -1, 0), 0.0045, "steel_dull", rot=ang, cross=True)
elif w == "knob":
    # manopola zigrinata con gonna, indicatore rosso in rilievo (indicatore verso Godot +Y = Blender +Z)
    K.cyl((0, -0.006, 0), 0.075, 0.012, "black", "Y", 36, bev=0.002)
    K.knurl((0, -0.03, 0), 0.058, 0.04, "steel", "Y", ridges=30, depth=0.002)
    K.cyl((0, -0.053, 0), 0.05, 0.008, "steel_dull", "Y", 32, bev=0.0025)
    K.slab([(-0.004, 0.014), (0.004, 0.014), (0.0035, 0.05), (-0.0035, 0.05)], 0.004, (0, -0.054, 0), "red", plane="XZ", bev=0.0006, seg=1)
    for a in range(8):
        ang = a * PI / 4
        K.box((0.082 * math.sin(ang), -0.003, 0.082 * math.cos(ang)), (0.004, 0.004, 0.01), "steel_dull", rot=(0, ang, 0), bev=0.0008, seg=1) if False else None
else:  # dialbezel
    K.torus((0, -0.012, 0), 0.19, 0.0145, "steel", "Y", 56, 10)
    K.torus((0, -0.004, 0), 0.205, 0.006, "steel_dull", "Y", 56, 8)
    for a in range(8):
        ang = a * PI / 4 + 0.39
        K.screw((0.2 * math.cos(ang), -0.012, 0.2 * math.sin(ang)), (0, -1, 0), 0.007, "steel", rot=ang)
go(K, "radio_%s_pc" % w)
