"""Calabrone (secondo drone volante, voce 171): stessa famiglia FlyBot di Moschito (drone.py), altro colore e altra sigla.
blender -b --python drone2.py -- q=alta|media|all [out=DIR]. Scocca arancio segnale con strisce nere, batteria grigio acciaio, sigla 'II' a barre bianche sul dorso
e sulle braccia, punte delle eliche arancio. Stesso rig e stesse dimensioni di Moschito (i rotori si riusano: drone_rotor)."""
import os
_here2 = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(_here2, "common.py")).read())

def mat_signal(c): return _mat_out(c, (0.74, 0.27, 0.05), (0.45, 0.45, 0.46), 0.52, (0.0, 0.9), 0.0, 1, 0.8, 0.2, dirt=(0.04, 0.03, 0.02), dirt_a=0.6, scr=0.5)
def mat_steelgrey(c): return _mat_out(c, (0.34, 0.36, 0.38), (0.5, 0.5, 0.52), 0.45, (0.0, 0.9), 0.0, 1, 0.8, 0.2, dirt=(0.05, 0.05, 0.05), dirt_a=0.5, scr=0.5)
MATLIB.update({"signal": mat_signal, "steelgrey": mat_steelgrey})

src = open(os.path.join(_here2, "drone.py")).read()
src = src.replace('exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "common.py")).read())', "")
src = src.replace('SL = ["carbon", "tacgrey", "olivedrab", "alu", "anodblack", "black", "rubber", "lens", "steel", "brass"]',
                  'SL = ["carbon", "tacgrey", "olivedrab", "alu", "anodblack", "black", "rubber", "lens", "steel", "brass", "signal", "steelgrey", "white"]')
# colore: coperchio arancio segnale, batteria grigio acciaio
src = src.replace('(0, 0, 0.02), "tacgrey", plane="XY", rad=0.006', '(0, 0, 0.02), "signal", plane="XY", rad=0.006')
src = src.replace('(0, 0, 0.037), "olivedrab", plane="XY", rad=0.004', '(0, 0, 0.037), "steelgrey", plane="XY", rad=0.004')
# sigla "II" (due barre bianche) sul dorso, due strisce nere sul coperchio, barre sulle braccia
mark = '''    for sx in (-1, 1):
        K.box((sx * 0.009, -0.012, 0.0474), (0.0055, 0.034, 0.0014), "white", bev=0.0002)      # sigla II sul dorso
    for sx in (-1, 1):
        K.box((sx * 0.037, 0.0, 0.0332), (0.006, 0.07, 0.0012), "black", bev=0.0002)           # strisce nere sul coperchio
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.box((sx * 0.062, sy * 0.062, ZR + 0.0015), (0.012, 0.0035, 0.0012), "white", bev=0.0002, rot=(0, 0, sx * sy * PI / 4))   # barra bianca sul giunto di ogni braccio
    export_kit(K, "drone2_body")'''
src = src.replace('    export_kit(K, "drone_body")', mark, 1)
# il rotore non si rigenera: si riusa drone_rotor
src = src.replace('''    if w in ("rotor", "all"): rotor()''', '''    pass''')
exec(src)
