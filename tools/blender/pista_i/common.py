"""Pista I: materiali aggiuntivi (compositi, tattici) sopra la libreria della pista C. Carica lib.py e registra i materiali nuovi in MATLIB."""
import os
_here = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(_here, "..", "pista_c", "lib.py")).read())

def mat_carbon(c):
    r = _mat_out(c, (0.026, 0.028, 0.031), (0.30, 0.31, 0.32), 0.42, 0.0, 0.0, 1, 0.8, 0.3, dirt_a=0.35, scr=0.3)
    v = c.voro(900, (1, 4, 1))                       # trama del tessuto
    r["height"] = c.addv(r["height"], c.rng(v, 0.0, 0.6, 0.0, 0.5), clamp=False)
    return r
def mat_tacgrey(c): return _mat_out(c, (0.20, 0.21, 0.205), (0.45, 0.45, 0.46), 0.58, (0.0, 0.9), 0.0, 1, 0.8, 0.2, dirt=(0.035, 0.03, 0.025), dirt_a=0.6, scr=0.45)
def mat_sand(c): return _mat_out(c, (0.34, 0.285, 0.19), (0.5, 0.48, 0.44), 0.7, (0.0, 0.8), 0.0, 1, 0.8, 0.2, dirt=(0.09, 0.07, 0.04), dirt_a=0.65, scr=0.4)
def mat_alu(c): return _mat_out(c, (0.30, 0.31, 0.32), (0.72, 0.72, 0.74), 0.38, 1.0, 0.0, 1, 0.4, 0.08, dirt=(0.05, 0.048, 0.045), dirt_a=0.55, scr=0.5)
def mat_anodblack(c): return _mat_out(c, (0.03, 0.03, 0.033), (0.55, 0.55, 0.57), 0.4, 1.0, 0.0, 1, 0.4, 0.08, dirt_a=0.4, scr=0.6)
def mat_olivedrab(c): return _mat_out(c, (0.16, 0.18, 0.11), (0.45, 0.46, 0.44), 0.6, (0.0, 0.9), 0.0, 1, 0.8, 0.2, dirt=(0.04, 0.04, 0.025), dirt_a=0.6, scr=0.5)
def mat_white(c): return _mat_out(c, (0.62, 0.63, 0.62), (0.4, 0.4, 0.41), 0.5, (0.0, 0.8), 0.0, 1, 0.7, 0.15, dirt=(0.12, 0.11, 0.09), dirt_a=0.7, scr=0.5)
def mat_lens(c): return {"color": (0.01, 0.015, 0.03), "rough": 0.05, "metal": 0.0, "height": 0.0, "bump": 0.0}
def mat_mud(c):
    r = _mat_out(c, (0.12, 0.085, 0.055), (0.2, 0.15, 0.1), 0.95, 0.0, 0.0, 1, 1.0, 0.7, dirt_a=0.2)
    return r
MATLIB.update({"carbon": mat_carbon, "tacgrey": mat_tacgrey, "sand": mat_sand, "alu": mat_alu, "anodblack": mat_anodblack,
               "olivedrab": mat_olivedrab, "white": mat_white, "lens": mat_lens, "mud": mat_mud})

def out_dir():
    kv = run_args()
    return kv.get("out") or os.path.normpath(os.path.join(_here, "..", "..", "..", "assets", "models", "pista_i"))

def export_kit(K, name, q=None):
    kv = run_args(); q = q or kv.get("q", "alta"); d = out_dir()
    if q in ("alta", "all"): bake_and_export(K, os.path.join(d, name + ".glb"), size=int(kv.get("size", 1024)), samples=int(kv.get("samples", 24)))
    if q in ("media", "all"): bake_and_export(K, os.path.join(d, name + "_med.glb"), size=512, samples=12, decimate=float(kv.get("ratio", 0.5)))

def _mudify(c, r, z0, z1, amt=0.85):
    """Sporco di fango e polvere che sale dal basso: maschera su Z locale (z0 = tutto fango, z1 = pulito) con rumore."""
    nt = c.nt
    sp = N(nt, "ShaderNodeSeparateXYZ"); L(nt, c.obj, sp.inputs[0])
    nz = c.noise(14, 5, 0.6)
    zz = c.addv(sp.outputs["Z"], c.mulv(c.rng(nz, 0.3, 0.7, -0.07, 0.07), 1.0), clamp=False)
    m = c.rng(zz, z0, z1, amt, 0.0)
    m = c.mulv(m, c.rng(c.noise(40, 4, 0.6), 0.25, 0.65, 0.5, 1.0))
    r["color"] = c.mixc(m, r["color"], (0.10, 0.075, 0.05))
    r["rough"] = c.addv(r["rough"], c.mulv(m, 0.4), clamp=True)
    if isinstance(r["metal"], (int, float)):
        r["metal"] = c.mulv(r["metal"], c.rng(m, 0, 1, 1.0, 0.0)) if r["metal"] else r["metal"]
    else:
        r["metal"] = c.mulv(r["metal"], c.rng(m, 0, 1, 1.0, 0.0))
    return r
def mat_carbonmud(c): return _mudify(c, mat_carbon(c), -0.32, -0.05)
def mat_alumud(c): return _mudify(c, mat_alu(c), -0.32, -0.08, 0.7)
def mat_rubbermud(c): return _mudify(c, mat_rubber(c), -0.35, -0.28, 0.9)
def mat_anodmud(c): return _mudify(c, mat_anodblack(c), -0.32, -0.12, 0.6)
MATLIB.update({"carbonmud": mat_carbonmud, "alumud": mat_alumud, "rubbermud": mat_rubbermud, "anodmud": mat_anodmud})
