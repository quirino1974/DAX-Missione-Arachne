"""Tubo LED della lampada da galleria (voce 90, dev10): cilindro di 0,58 m lungo X con testate arrotondate, al posto della scatola 0,58x0,014x0,05 di Modern.led_lamp.
Origine al centro. Uso: blender -b -P tools/blender/pista_a/led_tube.py (esporta assets/models/props/led_tube.glb, materiale emissivo "led")."""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "_bh.py")).read())
L, R = 0.58, 0.022
bpy.ops.mesh.primitive_cylinder_add(radius=R, depth=L - 0.04, vertices=16, location=(0, 0, 0), rotation=(0, math.pi / 2, 0))
t = bpy.context.active_object
fin(t, "led")
for sx in (-1, 1):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=R, segments=16, ring_count=8, location=(sx * (L / 2 - 0.02), 0, 0))
    fin(bpy.context.active_object, "led")
export("led_tube")
