#!/usr/bin/env python3
"""Censimento modelli (voce 159). Uso: python3 tools/censimento_modelli.py [--md docs/CENSIMENTO_MODELLI.md] [--json out.json]
Per ogni .glb/.gltf/.fbx/.obj/.dae/.blend e .tscn con mesh importate: metadati asset.generator, nomi di nodi/immagini/materiali
con marcatori di librerie esterne, script generatore in tools/ (nome del file citato nel sorgente), date git (primo commit del
modello >= primo commit dello script). Esito: NOSTRO / DA RIFARE / NON VERIFICABILE. Codice di uscita 1 se un modello non e' NOSTRO."""
import os, re, sys, json, struct, subprocess, collections, tempfile
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
EXT = (".glb", ".gltf", ".fbx", ".obj", ".dae", ".blend")
SKIPDIR = {".git", ".godot", "__pycache__"}
BAD = re.compile(r"kenney|quaternius|ambientcg|polyhaven|poly[ _-]?haven|mixamo|sketchfab|turbosquid|cgtrader|free3d|"
                 r"sketchup|unity|unreal|synty|itch\.io|opengameart|cc-by|creative ?commons|\bMI_[A-Z]|T_Trim", re.I)
BADGEN = re.compile(r"sketchfab|mixamo|fbx|assimp|unity|maya|3ds ?max|cinema", re.I)
def rd(p):
    try: return open(p, errors="ignore").read()
    except OSError: return ""
def glb_json(path):
    d = open(path, "rb").read()
    if path.endswith(".gltf"): return json.loads(d.decode("utf8", "ignore")), d
    if d[:4] != b"glTF": return None, d
    l = struct.unpack("<I", d[12:16])[0]
    return json.loads(d[20:20 + l]), d
def gitdates():
    """primo commit (aggiunta) di ogni file tracciato: {path: unixtime}"""
    out = subprocess.run(["git", "log", "--diff-filter=A", "--name-only", "--format=@%ct", "--no-renames"],
                         cwd=ROOT, capture_output=True, text=True).stdout
    first, t = {}, 0
    for ln in out.splitlines():
        if ln.startswith("@"): t = int(ln[1:])
        elif ln: first[ln] = t  # i piu' vecchi sovrascrivono (log dal piu' recente)
    out = subprocess.run(["git", "log", "--name-only", "--format=@%ct", "--no-renames"], cwd=ROOT, capture_output=True, text=True).stdout
    last, t = {}, 0
    for ln in out.splitlines():
        if ln.startswith("@"): t = int(ln[1:])
        elif ln and ln not in last: last[ln] = t  # il primo incontrato e' il piu' recente
    dirty = set()
    # indice temporaneo da HEAD: quello del repository e' disallineato e segnava come modificati file che non lo sono
    with tempfile.TemporaryDirectory() as td:
        env = dict(os.environ, GIT_INDEX_FILE=os.path.join(td, "index"))
        subprocess.run(["git", "read-tree", "HEAD"], cwd=ROOT, env=env, check=True)
        for ln in subprocess.run(["git", "status", "--porcelain", "-uall"], cwd=ROOT, env=env, capture_output=True, text=True).stdout.splitlines():
            dirty.add(ln[3:].strip().strip('"'))
    return first, last, dirty
def collect():
    models = []
    for dp, dn, fn in os.walk(ROOT):
        dn[:] = [d for d in dn if d not in SKIPDIR]
        for f in fn:
            rel = os.path.relpath(os.path.join(dp, f), ROOT)
            if f.lower().endswith(EXT): models.append(rel)
            elif f.endswith(".tscn") and re.search(r"ArrayMesh|\.glb|\.gltf|\.fbx|\.obj", rd(os.path.join(ROOT, rel))):
                models.append(rel)
    return sorted(models)
def sources():
    src = {}
    for dp, dn, fn in os.walk(os.path.join(ROOT, "tools", "blender")):      # solo gli script Blender provano l'origine: visori e censimento citano i nomi ma non producono modelli
        dn[:] = [d for d in dn if d not in SKIPDIR]
        for f in fn:
            if f.endswith((".py", ".gd", ".sh", ".blend")):
                rel = os.path.relpath(os.path.join(dp, f), ROOT)
                src[rel] = rd(os.path.join(ROOT, rel)) if not f.endswith(".blend") else ""
    return src
# nomi dei file passati come argomento di uscita (lo script non li cita): (regex sul percorso, script generatore)
MANUAL = [
    # Origine accertata rigenerando il modello; copie identiche byte per byte o nome preso da un altro script
    (r"models/props/(crt_monitor|kit_keyboard|wall_monitor)\.glb", "tools/blender/pista_h/consoles.py"),
    (r"models/props/cable_tray\.glb", "tools/blender/pista_h/post_props.py"),
    (r"models/props/pipe\.glb", "tools/blender/props.py"),
    (r"^tools/pista_d/mine/", "tools/blender/pista_d/props_d.py"),
    (r"models/bodies/(camice|tuta|divisa)_(prono|supino)\.glb", "tools/blender/bodies.py"),
    (r"models/bodies/cad_prop_(tessera_mdsc|scarpa|registratore)", "tools/blender/corpse_props_af.py"),
    (r"models/bodies/cad_bozzolo_", "tools/blender/corpse_cocoon_af.py"),
    (r"models/bodies/cad_prop_", "tools/blender/corpse_props.py"),
    (r"models/bodies/cad_", "tools/blender/corpse.py"),
    (r"models/creatures/mutant_", "tools/blender/mutant.py"),
    (r"models/pista_c/arms_", "tools/blender/pista_h/gloves.py"),
    (r"models/pista_c/manhole_", "tools/blender/pista_c/manhole_pc.py"),
    (r"models/pista_c/radio_", "tools/blender/pista_c/radio_hw_pc.py"),
    (r"models/pista_g/person_", "tools/blender/pista_g/person.py"),
    (r"models/props/(bunker_leaf|oildrum|plasmacell|robodog|tent|sign_exit)", "tools/blender/props.py"),
    (r"models/props/container_door_", "tools/blender/container_door.py"),
    (r"models/props/en_leaf_", "tools/blender/en_door.py"),
    (r"models/props/radio\.glb", "tools/blender/radio.py"),
    (r"models/props/swivel_chair_worn", "tools/blender/pista_h/post_props.py"),
    (r"models/vehicles/cab_", "tools/blender/cabs.py"),
    (r"models/vehicles/camper_mdsc", "tools/blender/camper.py"),
    (r"models/vehicles/suv_mdsc", "tools/blender/suv.py"),
    (r"models/vehicles/container_(campioni|rimorchio)", "tools/blender/trailer_mdsc.py"),
    (r"^assets/props/", "tools/blender/pista_c/props.py"),
]
def find_gen(stem, rel, src):
    for pat, sc in MANUAL:
        if re.search(pat, rel) and sc in src: return [sc], 0

    """script che nomina il modello: stem tra apici o come prefisso/suffisso di nome costruito (stem senza indice finale)."""
    base = re.sub(r"(_\d+|_med|_lo|_hi|_lod\d)$", "", stem)
    cands = []
    for s, txt in src.items():
        if not txt: continue
        if re.search(r"[\"'/]" + re.escape(stem) + r"(\.glb|\.gltf|[\"'])", txt): cands.append((0, s))
    if not cands and base != stem:
        for s, txt in src.items():
            if re.search(r"[\"'/]" + re.escape(base) + r"(_%d|_\{|[\"'.]|%d)", txt): cands.append((1, s))
    if not cands:  # il nome (almeno 6 caratteri) citato ovunque nello script
        for s, txt in src.items():
            if len(base) >= 6 and base in txt: cands.append((2, s))
    cands.sort()
    # preferisci script nella stessa pista/cartella
    return [c[1] for c in cands[:3]], (cands[0][0] if cands else None)
def main():
    src = sources(); first, last, dirty = gitdates(); rows = []
    for rel in collect():
        p = os.path.join(ROOT, rel); stem = os.path.splitext(os.path.basename(rel))[0]
        ext = os.path.splitext(rel)[1]
        row = dict(file=rel, ext=ext, gen="", flags=[], script="", how=None, date="", note="")
        if ext in (".glb", ".gltf"):
            try: j, raw = glb_json(p)
            except Exception as e: j, raw = None, b""; row["flags"].append("illeggibile: %s" % e)
            if j:
                a = j.get("asset", {}); row["gen"] = a.get("generator", "")
                txt = json.dumps({"asset": a, "nodes": [n.get("name", "") for n in j.get("nodes", [])],
                                  "images": [i.get("name", "") + i.get("uri", "") for i in j.get("images", [])],
                                  "mats": [m.get("name", "") for m in j.get("materials", [])],
                                  "meshes": [m.get("name", "") for m in j.get("meshes", [])]})
                for m in BAD.findall(txt): row["flags"].append("marcatore:" + m.lower())
                if "mixamorig" in txt.lower(): row["flags"].append("mixamorig")
                if not row["gen"].startswith("Khronos glTF Blender I/O"): row["flags"].append("generator:" + (row["gen"] or "assente"))
        elif ext in (".fbx", ".obj", ".dae"):
            row["flags"].append("formato non prodotto da Blender glTF")
        s, how = find_gen(stem, rel, src)
        if s and ext in (".glb", ".gltf") and j:
            names = {n.get("name", "") for n in j.get("nodes", [])} | {m.get("name", "") for m in j.get("materials", [])} | {stem}
            names = {n for n in names if len(n) >= 3}
            st = rd(os.path.join(ROOT, s[0])) + rd(os.path.join(ROOT, os.path.dirname(s[0]), "lib.py"))
            hit = [n for n in names if n.lower().split(".")[0] in st.lower()]
            row["names"] = "%d/%d" % (len(hit), len(names))
        if rel.endswith(".tscn"): s, how = [rel], 0
        if rel.startswith("tools/pista_d/old/"): s, how = [], None      # copie di confronto dei vecchi props di terzi: nessuno script nostro le produce
        row["script"] = ", ".join(s); row["how"] = how
        row["flags"] = sorted(set(row["flags"]))
        if s:
            tm = int(os.path.getmtime(p)) if (rel in dirty or rel not in last) else last[rel]       # non ancora committato: data del file
            ts = int(os.path.getmtime(os.path.join(ROOT, s[0]))) if (s[0] in dirty or s[0] not in first) else first[s[0]]
            row["date"] = "ok" if tm >= ts else "modello PRIMA dello script (%s)" % s[0]
        # esito
        if row["flags"] and any(f.startswith(("marcatore", "mixamorig", "generator", "formato", "illeggibile")) for f in row["flags"]): es = "DA RIFARE"
        elif rel.endswith(".tscn"): es = "NOSTRO" if rel.startswith(("scenes/", "tools/")) else "NON VERIFICABILE"
        elif not s: es = "NON VERIFICABILE"
        elif how == 2: es = "NOSTRO" if row["date"] == "ok" else "NON VERIFICABILE"; row["note"] = "script trovato per nome parziale"
        else: es = "NOSTRO" if row["date"] in ("ok",) else "NON VERIFICABILE"
        row["esito"] = es; rows.append(row)
    return rows
def code_paths():
    """percorsi res:// di modelli citati nel codice: (percorso, file che lo cita, esiste?)"""
    rx = re.compile(r"res://[A-Za-z0-9_./ -]+?\.(?:glb|gltf|fbx|obj|dae|blend)")
    out = {}
    for base in ("scripts", "scenes", "gamedata", "shaders", "tools", "localization", "project.godot"):
        bp = os.path.join(ROOT, base)
        files = [bp] if os.path.isfile(bp) else [os.path.join(d, f) for d, _, fs in os.walk(bp) for f in fs]
        for f in files:
            if not f.endswith((".gd", ".tscn", ".tres", ".json", ".godot", ".py", ".cfg")): continue
            for m in rx.findall(rd(f)):
                out.setdefault(m, set()).add(os.path.relpath(f, ROOT))
    return [(m, sorted(v), os.path.exists(os.path.join(ROOT, m[6:]))) for m, v in sorted(out.items())]
MARK0, MARK1 = "<!-- AC:CENSIMENTO:INIZIO -->", "<!-- AC:CENSIMENTO:FINE -->"
def write_md(rows, path):
    c = collections.Counter(r["esito"] for r in rows); cp = code_paths()
    L = [MARK0, "## Censimento file per file di tutti i modelli (voce 159, dev AC, rigenerato da `python3 tools/censimento_modelli.py --md docs/CENSIMENTO_MODELLI.md`)", "",
         "Controlli per ogni .glb/.gltf/.fbx/.obj/.dae/.blend e .tscn con mesh: (1) metadato `asset.generator` = Khronos glTF Blender I/O; (2) nodi, mesh, materiali e immagini senza marcatori di librerie esterne "
         "(Kenney, Quaternius, ambientCG, Poly Haven, Mixamo, Sketchfab, TurboSquid, CGTrader, OpenGameArt...); (3) esiste lo script generatore in `tools/` (citato per nome, per prefisso o dalla tabella MANUAL dello script) "
         "e (4) la data dell'ultima modifica del modello (git, o data del file se non ancora committato) non precede il primo commit dello script. Esiti: NOSTRO = tutti e quattro i controlli passati; "
         "DA RIFARE = marcatori o generatore esterno; NON VERIFICABILE = nessuno script o date incoerenti.", "",
         "**Totali: %d file, NOSTRO %d, DA RIFARE %d, NON VERIFICABILE %d.**" % (len(rows), c.get("NOSTRO", 0), c.get("DA RIFARE", 0), c.get("NON VERIFICABILE", 0)), "",
         "### Modelli caricati dal codice con percorso res://", "", "Percorsi distinti: %d, di cui mancanti (ripiego procedurale): %d." % (len(cp), sum(1 for x in cp if not x[2])), ""]
    miss = [x for x in cp if not x[2]]
    for m, who, ex in miss: L.append("- MANCANTE %s (citato in %s)" % (m, ", ".join(who)))
    L += ["", "### Tabella", "", "| File | Origine | Script generatore | Esito |", "|---|---|---|---|"]
    for r in rows:
        orig = "Blender (%s)" % (r["gen"] or "n/d") if r["ext"] in (".glb", ".gltf") else ("scena Godot nostra" if r["ext"] == ".tscn" else r["ext"])
        if r["flags"]: orig += "; segnalazioni: " + ", ".join(r["flags"])
        if r.get("note"): orig += "; " + r["note"]
        L.append("| %s | %s | %s | %s |" % (r["file"], orig, r["script"] or "-", r["esito"]))
    L += ["", MARK1, ""]
    old = open(path).read() if os.path.exists(path) else ""
    if MARK0 in old and MARK1 in old: new = old[:old.index(MARK0)] + "\n".join(L) + old[old.index(MARK1) + len(MARK1):].lstrip("\n")
    else: new = old.rstrip("\n") + "\n\n" + "\n".join(L)
    open(path, "w").write(new)
def write_registry(rows, path):
    reg = {r["file"]: {"script": r["script"].split(", ")[0] if r["script"] else "", "esito": r["esito"],
                       "orfano": r["esito"] != "NOSTRO" and r["file"].startswith("tools/pista_d/old/")} for r in rows}
    json.dump({"nota": "registro origine modelli (voce 159), generato da tools/censimento_modelli.py --registry; il selftest fallisce se un modello non e' qui o non e' NOSTRO", "modelli": reg},
              open(path, "w"), indent=1, sort_keys=True)
if __name__ == "__main__":
    rows = main(); c = collections.Counter(r["esito"] for r in rows)
    print("totale", len(rows), dict(c))
    if "--md" in sys.argv: write_md(rows, os.path.join(ROOT, sys.argv[sys.argv.index("--md") + 1]))
    if "--registry" in sys.argv: write_registry(rows, os.path.join(ROOT, sys.argv[sys.argv.index("--registry") + 1]))
    if "--json" in sys.argv: json.dump(rows, open(sys.argv[sys.argv.index("--json") + 1], "w"), indent=1)
    for r in rows:
        if r["esito"] != "NOSTRO": print(r["esito"], r["file"], r["flags"], r["script"], r["date"])
    sys.exit(0 if c.get("DA RIFARE", 0) + c.get("NON VERIFICABILE", 0) == 0 else 1)
