"""Carrello a mano della stazione (_cart e _cart_goods): piano di acciaio, ripiano basso, quattro gambe con ruote di gomma e maniglione posteriore. Due varianti: cart_base_a (maniglione a 0,95 m, carrello dei materiali)
e cart_base_b (maniglione a 0,80 m, carrello con i fusti). Origine al centro a terra, maniglione verso +Z Godot (-Y Blender).
blender --background --python tools/blender/cart_base.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
try:
    mat("rubber", (0.04, 0.04, 0.045), 0.9, 0.0)
except Exception:
    pass
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def cart(hh, ph, pz, name):
    box((0, 0, 0.32), (0.9, 1.5, 0.05), "steel", 0.01)
    box((0, 0, 0.15), (0.8, 1.4, 0.04), "steel", 0.01)
    for sx in (-0.4, 0.4):
        for sz in (-0.7, 0.7):
            box((sx, -sz, 0.17), (0.04, 0.04, 0.34), "steel", 0.005)
            cyl((sx * 1.05, -sz, 0.08), 0.08, 0.05, "rubber", 'X', 10)
    box((0, -0.77, hh), (0.9, 0.04, 0.04), "steel", 0.005)
    for sx in (-0.43, 0.43): box((sx, -0.77, pz), (0.04, 0.04, ph), "steel", 0.005)
    done(name)
cart(0.95, 0.64, 0.64, "cart_base_a"); cart(0.8, 0.5, 0.57, "cart_base_b")
