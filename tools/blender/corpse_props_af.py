# Oggetti in piu' per i cadaveri: tesserino MDSC LAB della spedizione americana (solo indizio della spedizione, NON personale della base) e tessera della base senza testo di ruolo.
# Riusa gli helper di corpse_props.py (stessa pipeline, stessa texture PBR, nostro).
# Uso: blender -b --python corpse_props_af.py -- <cartella_uscita>      (scrive cad_prop_<nome>.glb)
import os, sys
_here = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(_here, "corpse_props.py")).read().split("# ------------------------------------------------------------------ torcia")[0]
exec(compile(_src, "corpse_props_head", "exec"))

# tesserino a cordino: fondo bianco-grigio, banda blu con scritta MDSC LAB, foto, "EXPEDITION", angolo arancio
reset()
mc = M("TesserinoCarta", tex=tex_wear(SZ, (0.82, 0.84, 0.86), 351, 0.35, 0.3, 0, 0.7))
mb = M("TesserinoBanda", (0.06, 0.16, 0.32), 0.5)
mo = M("TesserinoArancio", (0.78, 0.30, 0.04), 0.5)
mi = M("TesserinoInchiostro", (0.03, 0.03, 0.05), 0.5)
mf = M("TesserinoFoto", (0.32, 0.27, 0.23), 0.6)
mcd = M("CordinoBlu", (0.05, 0.10, 0.22), 0.9)
cube((0, 0, 0.0012), (0.054, 0.086, 0.0024), mc, bev=0.0008)
cube((0, 0.0335, 0.0026), (0.054, 0.019, 0.0006), mb, bev=0.0)
text("MDSC LAB", (0.0, 0.0335, 0.0030), 0.0078, M("TesserinoTestoChiaro", (0.92, 0.93, 0.95), 0.6))
cube((0, 0.004, 0.0026), (0.030, 0.034, 0.0006), mf, bev=0.0)
text("EXPEDITION", (0.0, -0.025, 0.0030), 0.0058, mi)
text("ID 0023", (0.0, -0.033, 0.0030), 0.0046, mi)
cube((0.022, -0.0385, 0.0026), (0.010, 0.010, 0.0006), mo, bev=0.0)
cube((0, 0.046, 0.0014), (0.012, 0.005, 0.002), M("ClipT", (0.5, 0.5, 0.5), 0.3, 0.9), bev=0.0005)
tube([(0.0, 0.049, 0.002), (0.03, 0.075, 0.004), (0.06, 0.10, 0.002), (0.02, 0.13, 0.002)], 0.0016, mcd)
export("tessera_mdsc")

# ------------------------------------------------------------------ scarpa da ginnastica americana, persa sul bordo del tombino (caso E del tombino, assieme alla torcia)
reset()
msole = M("ScarpaSuola", (0.62, 0.6, 0.55), 0.7)
mup = M("ScarpaTomaia", tex=tex_wear(SZ, (0.16, 0.2, 0.26), 361, 0.6, 0.4, 24.0, 0.8))
mor = M("ScarpaArancio", (0.62, 0.24, 0.04), 0.7)
mla = M("ScarpaLacci", (0.75, 0.74, 0.7), 0.8)
mint = M("ScarpaInterno", (0.03, 0.03, 0.035), 0.9)
# scarpa rovesciata su un fianco, lunga 0,29 m, punta a +Y
cube((0, 0, 0.04), (0.098, 0.285, 0.026), msole, rot=(0.0, 0.5, 0.0), bev=0.008)
ball((0.0, 0.07, 0.078), 0.05, mup, (1.0, 1.55, 0.78))                          # punta
ball((0.0, -0.045, 0.085), 0.052, mup, (1.0, 1.1, 0.95))                        # collo del piede
ball((0.0, -0.105, 0.075), 0.05, mup, (1.0, 0.9, 0.85))                         # tallone
cube((0.0, 0.0, 0.112), (0.05, 0.07, 0.004), mla, bev=0.001)
for k in range(3):
    cube((0.0, -0.01 + k * 0.022, 0.119), (0.062, 0.005, 0.004), mla, bev=0.001)
cube((0.052, -0.02, 0.085), (0.004, 0.09, 0.03), mor, bev=0.001)                # banda arancio sul fianco
cyl((0.0, -0.125, 0.092), 0.034, 0.012, mint, (math.pi / 2, 0, 0), 14)         # apertura del tallone
tube([(0.0, 0.02, 0.118), (0.04, 0.0, 0.135), (0.07, -0.03, 0.115)], 0.002, mla)  # laccio sciolto
export("scarpa")

# ------------------------------------------------------------------ registratore a nastro portatile (dittafono a microcassetta), del capo spedizione
reset()
mbd = M("RegCorpo", tex=tex_wear(SZ, (0.045, 0.046, 0.05), 371, 0.5, 0.8, 0, 0.45), metal=0.15)
mgrey = M("RegGrigio", (0.30, 0.31, 0.32), 0.45, 0.4)
mwin = M("RegFinestra", (0.04, 0.06, 0.05), 0.15)
mrd = M("RegTastoRosso", (0.55, 0.05, 0.04), 0.5)
mmk = M("RegGriglia", (0.012, 0.012, 0.014), 0.6)
mtp = M("RegNastro", (0.12, 0.07, 0.04), 0.5)
cube((0, 0, 0.0155), (0.062, 0.118, 0.031), mbd, bev=0.005)                   # corpo
cube((0, 0.012, 0.0318), (0.044, 0.05, 0.0012), mwin, bev=0.0)                # finestrella della cassetta
for sx in (-1, 1):
    cyl((sx * 0.012, 0.012, 0.0327), 0.0085, 0.0014, mtp, (0, 0, 0), 14)       # bobine
for k in range(5):
    cube((0, -0.046 + k * 0.0, 0.0322), (0.03, 0.003, 0.0006), mmk, bev=0.0) if False else None
for k in range(5):
    cube((0, -0.028 - k * 0.0055, 0.0318), (0.036, 0.0028, 0.0012), mmk, bev=0.0)  # griglia altoparlante
for i in range(4):
    cube((-0.021 + i * 0.014, 0.047, 0.0325), (0.011, 0.012, 0.004), mgrey if i != 1 else mrd, bev=0.001)   # tasti (REC rosso)
cube((0.0, 0.0, 0.0), (0.001, 0.001, 0.001), mbd, bev=0.0)
cyl((0.0305, 0.02, 0.016), 0.0045, 0.006, mgrey, (0, math.pi / 2, 0), 10)      # presa microfono
tube([(0.0305, 0.02, 0.016), (0.07, 0.03, 0.006), (0.09, 0.0, 0.003), (0.13, -0.04, 0.003)], 0.0015, mmk)     # cavo staccato
export("registratore")
