"""Porta stagna a due ante (_en_door di convoy.gd): telaio giallo con soglia e, nella versione blindata (h), telaio profondo con cerniere, bulloni, strisce di pericolo; anta con piastre, ruota di chiusura (anta 0) e chiavistello con segnale rosso (anta 1).
Modelli: en_frame_n / en_frame_h, en_leaf_n0/1 e en_leaf_h0/1 (origine al centro dell'anta, fronte verso -X; scorrono lungo Z Godot).
Coordinate scritte come in Godot (x,y,z) e convertite: Blender = (x, -z, y).  blender --background --python tools/blender/en_door.py"""
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_bh.py")).read())
mat("grey", (0.32, 0.34, 0.35), 0.55, 0.3)
def done(name):
    export(name)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
def gb(c, s, key, bev=0.0, rx=0.0):
    o = box((c[0], -c[2], c[1]), (s[0], s[2], s[1]), key, bev, add=False)
    o.rotation_euler = (rx, 0, 0)
    return fin(o, key, bev, False)
def gc(c, rad, ln, key, seg=12):      # cilindro con asse lungo X
    return cyl((c[0], -c[2], c[1]), rad, ln, key, 'X', seg)
def frame(W, H, heavy, name):
    gb((0, H + 0.1, 0), (0.4, 0.2, W + 0.5), "yellow", 0.015)
    for sz in (-W / 2 - 0.12, W / 2 + 0.12): gb((0, H / 2 + 0.1, sz), (0.4, H + 0.2, 0.24), "yellow", 0.015)
    gb((0, 0.02, 0), (0.4, 0.04, W), "steel")
    if heavy:
        for sz in (-W / 2 - 0.14, W / 2 + 0.14):
            gb((-0.2, H / 2 + 0.15, sz), (0.5, H + 0.3, 0.3), "steel", 0.02)
            for k in range(8): gc((-0.46, 0.2 + k * (H - 0.1) / 7, sz), 0.03, 0.04, "dark", 8)
        gb((-0.2, H + 0.2, 0), (0.5, 0.3, W + 0.8), "steel", 0.02)
        for k in range(16):
            gb((-0.46, H + 0.2, -W / 2 - 0.3 + k * (W + 0.6) / 15), (0.03, 0.22, (W + 0.6) / 15 * 0.95), "yellow" if k % 2 == 0 else "dark")
        for hy in (0.5, H / 2, H - 0.5):
            for sg in (-1, 1):
                gc((-0.32, hy, sg * (W / 2 + 0.02)), 0.075, 0.42, "dark", 16)
                gb((-0.32, hy, sg * (W / 2 + 0.14)), (0.1, 0.34, 0.2), "dark", 0.01)
        gb((-0.1, 0.02, 0), (0.5, 0.05, W + 0.6), "dark")
    done(name)
def leaf(W, H, heavy, side, name):
    lw = W / 2
    gb((0, H / 2, 0), (0.2, H, lw), "grey", 0.01)
    for k in range(5): gb((-0.11, 0.35 + k * (H - 0.5) / 4, 0), (0.04, 0.08, lw - 0.1), "dark", 0.005)
    gb((-0.11, H - 0.3, 0), (0.05, 0.14, lw - 0.1), "yellow", 0.004)
    gb((-0.12, H * 0.5, (lw / 2 - 0.15) * (1 if side == 0 else -1)), (0.06, 0.5, 0.08), "steel", 0.008)
    if heavy:
        gb((-0.07, H / 2, 0), (0.28, H, lw), "grey", 0.015)
        for gz in (-lw / 2 + 0.03, lw / 2 - 0.03): gb((-0.2, H / 2, gz), (0.04, H - 0.1, 0.06), "dark")
        gb((-0.2, 0.08, 0), (0.04, 0.06, lw), "dark"); gb((-0.2, H - 0.08, 0), (0.04, 0.06, lw), "dark")
        for k in range(7):
            for bz in (-lw / 2 + 0.14, lw / 2 - 0.14): gc((-0.22, 0.3 + k * (H - 0.6) / 6, bz), 0.035, 0.04, "steel", 10)
        gb((-0.21, H * 0.5, 0), (0.03, 0.12, lw - 0.3), "steel")
        wsg = 1 if side == 0 else -1
        wzc = wsg * (lw / 2 - 0.25)
        if side == 0:
            gb((-0.22, H * 0.5, wzc), (0.05, 0.5, 0.5), "dark", 0.01)
            gc((-0.27, H * 0.5, wzc), 0.09, 0.14, "dark", 16)
            for k in range(12):
                wa = k * math.tau / 12
                gb((-0.33, H * 0.5 + math.sin(wa) * 0.2, wzc + math.cos(wa) * 0.2), (0.05, 0.05, 0.13), "steel", 0.005, -(wa + math.pi / 2))
            for k in range(4):
                wa2 = k * math.pi / 2 + 0.4
                gb((-0.31, H * 0.5 + math.sin(wa2) * 0.1, wzc + math.cos(wa2) * 0.1), (0.04, 0.2, 0.04), "steel", 0.004, -(wa2 - math.pi / 2))
        else:
            gb((-0.23, H * 0.5, wzc), (0.1, 0.5, 0.4), "dark", 0.01)
            gc((-0.29, H * 0.5 + 0.12, wzc), 0.05, 0.03, "red", 12)
            gb((-0.29, H * 0.5 - 0.1, wzc), (0.03, 0.12, 0.2), "steel")
        for k in range(6): gb((-0.215, 0.35, -lw / 2 + 0.2 + k * (lw - 0.4) / 5), (0.02, 0.25, (lw - 0.4) / 5 * 0.9), "yellow" if k % 2 == 0 else "dark")
    done(name)
frame(3.0, 3.2, False, "en_frame_n"); frame(2.4, 3.1, True, "en_frame_h")
for s in (0, 1): leaf(3.0, 3.2, False, s, "en_leaf_n%d" % s); leaf(2.4, 3.1, True, s, "en_leaf_h%d" % s)
