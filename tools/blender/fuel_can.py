"""Tanica di benzina (voce 185, dev AW): lamiera rossa stampata, fascia gialla, scritta FUEL in rilievo bianca su due facce, X di rinforzo, maniglia a tre barre, bocchettone con tappo. 0,34 x 0,16 x 0,46 m, origine a terra al centro. Ricarica del lanciafiamme (pickup "fuel").
blender --background --python tools/blender/fuel_can.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("fuelred", (0.55, 0.05, 0.03), 0.45, 0.25)
mat("fuelwhite", (0.92, 0.9, 0.82), 0.5, 0.0)
mat("fuelband", (0.8, 0.6, 0.05), 0.5, 0.2)
W, D, H = 0.34, 0.16, 0.46
box((0, 0, H / 2), (W, D, H), "fuelred", 0.02)
for sy in (-1, 1):
    box((0, sy * (D / 2 + 0.002), 0.14), (W - 0.02, 0.006, 0.07), "fuelband", 0.001)      # fascia gialla
    for sgn in (-1, 1):                                                                    # X di rinforzo
        box((0, sy * (D / 2 + 0.003), 0.30), (0.30, 0.006, 0.016), "fuelred", 0.002, ry=sgn * 0.78)
box((0.0, 0.0, H + 0.003), (W - 0.06, D - 0.04, 0.006), "fuelred", 0.002)
box((-0.08, 0.0, H + 0.035), (0.03, D - 0.05, 0.07), "fuelred", 0.005)                    # maniglia
box((0.08, 0.0, H + 0.035), (0.03, D - 0.05, 0.07), "fuelred", 0.005)
box((0.0, 0.0, H + 0.07), (0.19, D - 0.05, 0.028), "fuelred", 0.006)
cyl((0.12, 0.0, H + 0.02), 0.026, 0.04, "steel", "Z", 16, 0.004)                           # bocchettone e tappo
cyl((0.12, 0.0, H + 0.045), 0.032, 0.02, "steel", "Z", 16, 0.004)
def txt(body, size, z, sy, key):
    bpy.ops.object.text_add(location=(0, sy * (D / 2 + 0.005), z))
    o = bpy.context.active_object
    o.data.body = body; o.data.size = size; o.data.extrude = 0.003; o.data.align_x = 'CENTER'; o.data.align_y = 'CENTER'
    o.rotation_euler = (math.pi / 2, 0, 0 if sy < 0 else math.pi)
    bpy.ops.object.convert(target='MESH')
    return fin(o, key, 0.0, False)
for sy in (-1, 1):
    txt("FUEL", 0.075, 0.30, sy, "fuelwhite")
    txt("PETROL", 0.028, 0.14, sy, "dark")
export("fuel_can")
