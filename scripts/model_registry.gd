extends RefCounted
## Ogni modello nel progetto deve avere un'origine registrata in gamedata/modelli_origine.json
## (generato da tools/censimento_modelli.py --registry) con esito NOSTRO e lo script generatore esistente in tools/.
## Lo script deve stare in tools/blender/. Fallisce se compare un .fbx/.obj/.dae/.blend, o un .glb/.gltf non registrato, non NOSTRO o senza script.
## Dal selftest: `fails += load("res://scripts/model_registry.gd").run()`.
const REG := "res://gamedata/modelli_origine.json"
const EXTS := ["glb", "gltf", "fbx", "obj", "dae", "blend"]
const SKIP := [".git", ".godot"]
const OLD := "tools/pista_d/old/"      # 12 props di terzi non caricati dal gioco, gia' sostituiti

static func _walk(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.get_extension().to_lower() in EXTS:
			out.append(dir.path_join(f))
	for sd in d.get_directories():
		if not (dir == "res://" and sd in SKIP):
			_walk(dir.path_join(sd), out)

static func _ck(name: String, ok: bool, detail := "") -> int:
	print("SELFTEST ", "OK   " if ok else "FAIL ", name, "" if ok else "  " + detail)
	return 0 if ok else 1

static func run() -> int:
	var fails := 0
	var txt := FileAccess.get_file_as_string(REG)
	var js = JSON.parse_string(txt)
	fails += _ck("registro origine modelli presente (gamedata/modelli_origine.json)", js is Dictionary and js.has("modelli"))
	if not (js is Dictionary and js.has("modelli")):
		return fails
	var reg: Dictionary = js["modelli"]
	var files: Array = []
	_walk("res://", files)
	var bad: Array = []
	var orphans := 0
	for f in files:
		var rel: String = (f as String).substr(6)
		if rel.begins_with(OLD):
			orphans += 1      # residuo di terzi gia' sostituito
		elif not reg.has(rel):
			bad.append(rel + " (senza origine registrata)")
		elif reg[rel]["esito"] != "NOSTRO":
			bad.append(rel + " (esito " + str(reg[rel]["esito"]) + ")")
		elif not str(reg[rel]["script"]).begins_with("tools/blender/") or not FileAccess.file_exists("res://" + str(reg[rel]["script"])):
			bad.append(rel + " (script generatore mancante)")
		elif (rel.get_extension().to_lower() in ["fbx", "obj", "dae", "blend"]):
			bad.append(rel + " (formato non Blender glTF)")
	fails += _ck("modelli con origine registrata e NOSTRI: %d file, %d non in regola" % [files.size(), bad.size()], bad.is_empty(), "; ".join(bad.slice(0, 6)))
	if orphans > 0:
		print("SELFTEST ATTENZIONE  %d file orfani di terzi gia' sostituiti" % orphans)
	var stale := 0
	for k in reg.keys():
		if not str(k).begins_with(OLD) and not FileAccess.file_exists("res://" + str(k)):
			stale += 1
	fails += _ck("registro senza voci per file inesistenti (%d)" % stale, stale == 0, "rigenerare con tools/censimento_modelli.py --registry gamedata/modelli_origine.json")
	return fails
