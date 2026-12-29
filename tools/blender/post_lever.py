"""Leva e spia del quadro del posto di controllo (voci 59/90, dev CR): collare avvitato, stelo cromato, manopola rossa tornita (post_lever.glb, origine alla base, alta 0,265 m); ghiera con vetro a cupola, mesh 'glass' col materiale dato dal codice (post_lamp.glb, origine al centro del vetro).
blender --background --python tools/blender/post_lever.py"""
import os, bpy
_bh = os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")
exec(open(_bh).read())
cyl((0, 0, 0.006), 0.038, 0.012, "dark", 'Z', 16, 0.003)                          # collare
for sx in (-1, 1):
    cyl((sx * 0.028, 0, 0.014), 0.006, 0.006, "steel", 'Z', 8)
cyl((0, 0, 0.022), 0.022, 0.022, "steel", 'Z', 14, 0.004)
cyl((0, 0, 0.11), 0.012, 0.17, "steel", 'Z', 12)                                  # stelo
cyl((0, 0, 0.196), 0.019, 0.014, "brass", 'Z', 14, 0.003)
for z, r, h in ((0.208, 0.028, 0.012), (0.225, 0.044, 0.024), (0.247, 0.038, 0.022), (0.262, 0.022, 0.01)):
    cyl((0, 0, z), r, h, "red", 'Z', 16, 0.005)                                   # manopola
export("post_lever")

exec(open(_bh).read())
mat("glass", (0.5, 0.04, 0.03), 0.2, 0.0)
cyl((0, 0, -0.035), 0.088, 0.03, "dark", 'Z', 20, 0.005)                          # ghiera
cyl((0, 0, -0.014), 0.076, 0.016, "brass", 'Z', 20, 0.003)
bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=0.062, location=(0, 0, -0.008))
fin(bpy.context.active_object, "glass")
for k in range(2):                                                                # gabbia di protezione
    for i in range(9):
        a = math.pi * i / 8
        p = Vector((math.cos(a) * 0.072, 0, math.sin(a) * 0.068 - 0.008))
        if k: p = Vector((0, p.x, p.z))
        box(p, (0.009, 0.009, 0.03), "steel", 0.0, math.pi / 2 - a) if not k else cyl(p, 0.005, 0.03, "steel", 'Z', 6)
cyl((0, 0, -0.085), 0.016, 0.075, "steel", "Z", 10)                                  # gambo sul piano
export("post_lamp")
