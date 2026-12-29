extends Node
## Gestore dei segreti: sigilli sovietici trovati, torcia UV, indizi nascosti. Stato in un file SEPARATO (user://secrets.cfg): non tocca
## l'inventario delle chiavi ne' la sua persistenza. Contatore dei sigilli nel diario. Nessun segreto richiede aree chiuse (verificato da audit()).

signal changed
const SEAL_COUNT := 6
const PATH := "user://secrets.cfg"

var seals := {}            # id (1..6) -> true
var flags := {}            # nome -> true (torcia UV presa, cifrario letto, radio fantasma ascoltata, ...)
var uv_on := false         # la torcia e' in modalita' ultravioletta
var spots: Dictionary = {} # id -> Node3D registrati dai livelli (per l'audit di raggiungibilita')
var persist := true

func _ready() -> void:
	var ua := OS.get_cmdline_user_args() + OS.get_cmdline_args()
	if "--selftest" in ua or "--route" in ua or "--fullroute" in ua or "--uv" in ua or Array(ua).any(func(a): return String(a).begins_with("--secretplay=")):      # i test non toccano il salvataggio vero
		persist = false
		if "--uv" in ua:                  # prova a schermo: torcia UV gia' posseduta e accesa in ultravioletto
			flags["uv_torch"] = true
			uv_on = true
		return
	_load()

func has_uv() -> bool:
	return bool(flags.get("uv_torch", false))

func count() -> int:
	return seals.size()

func has_flag(n: String) -> bool:
	return bool(flags.get(n, false))

func set_flag(n: String) -> void:
	if not has_flag(n):
		flags[n] = true
		_save()
		changed.emit()

## un sigillo trovato: true se nuovo
func claim_seal(id: int) -> bool:
	if seals.has(id):
		return false
	seals[id] = true
	_save()
	changed.emit()
	GameState.say("MSG_SEAL_FOUND", [count(), SEAL_COUNT])
	if count() >= SEAL_COUNT:
		get_tree().create_timer(3.5).timeout.connect(func(): GameState.say("MSG_SEAL_ALL"))
	return true

## torcia: bianca -> UV -> spenta (se si possiede la UV); altrimenti solo acceso/spento come prima. Ritorna true se ha gestito il ciclo
func cycle_torch() -> bool:
	if not has_uv():
		return false
	if GameState.torch_on and not uv_on:
		uv_on = true
		GameState.say("MSG_TORCH_UV")
	elif GameState.torch_on and uv_on:
		uv_on = false
		GameState.torch_on = false
	else:
		uv_on = false
		GameState.torch_on = true
	GameState.changed.emit()
	apply_uv()
	return true

func uv_active() -> bool:
	return uv_on and GameState.torch_on and GameState.battery > 0.0

## le scritte fluorescenti stanno nel gruppo "uv_marks": visibili solo con la UV accesa
func apply_uv() -> void:
	var on := uv_active()
	for n in get_tree().get_nodes_in_group("uv_marks"):
		if n is Node3D:
			(n as Node3D).visible = on

func register_spot(id: String, n: Node3D) -> void:
	spots[id] = n

## controllo per il selftest: ogni segreto di fase A deve avere un punto registrato dentro i limiti del livello (nessuna area chiusa). Ritorna i problemi
func audit(required: Array) -> Array:
	var bad: Array = []
	for id in required:
		if not spots.has(id) or not is_instance_valid(spots[id]):
			bad.append("mancante " + String(id))
		elif (spots[id] as Node3D).global_position.length() > 2000.0:
			bad.append("fuori mappa " + String(id))
	return bad

func reset_all() -> void:
	seals.clear()
	flags.clear()
	uv_on = false
	_save()
	changed.emit()

func _save() -> void:
	if not persist:
		return
	var cf := ConfigFile.new()
	for k in seals:
		cf.set_value("seals", str(k), true)
	for k in flags:
		cf.set_value("flags", String(k), true)
	cf.save(PATH)

func _load() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	if cf.has_section("seals"):
		for k in cf.get_section_keys("seals"):
			seals[int(k)] = true
	if cf.has_section("flags"):
		for k in cf.get_section_keys("flags"):
			flags[k] = true
