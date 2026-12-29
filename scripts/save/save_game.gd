class_name SaveGame
extends RefCounted
## Salvataggio vero di DAX: Missione Arachne. Uno slot principale + uno di sicurezza (copia del precedente).
## Scrittura sicura: file temporaneo, riletto e verificato (md5), poi rename; il vecchio slot diventa la copia di sicurezza.
## Nessun file di prova (--selftest/--route) tocca il salvataggio: usare SaveGame.enabled = false.

const MAIN := "user://dax_save.sav"
const BACKUP := "user://dax_save_backup.sav"
const TMP := "user://dax_save.tmp"
const VERSION := 1

static var enabled := true
static var last_error := ""

## campi semplici di GameState salvati e ripristinati per nome
const GS_FIELDS := ["health", "weapon", "mags", "has_m60", "has_flame", "has_smg", "smg_l", "smg_r", "has_magnum", "mag44_l", "mag44_r", "r44", "has_fifty", "mag50_l", "mag50_r", "r50","has_launcher", "grenades", "bug_nades", "hero_said", "fuel", "belts", "has_shotgun", "has_double", "has_dagger",
	"shells", "dd_shells", "ammo_sel", "loaded_dd", "spent", "rubles", "reserve", "battery", "torch_on", "mask_on", "filter", "has_card", "generator_on", "score", "keys",
	"tracer_on", "tracer_acquired", "drone_reprog", "drone_energy", "drone_cd", "mapped", "map_marks"]

static func _wrap(data: Dictionary) -> String:
	var body := var_to_str(data)
	return var_to_str({"v": VERSION, "md5": body.md5_text(), "body": body})

static func _unwrap(txt: String) -> Dictionary:
	var outer: Variant = str_to_var(txt)
	if typeof(outer) != TYPE_DICTIONARY or not outer.has("body") or not outer.has("md5"):
		return {}
	var body: String = outer["body"]
	if body.md5_text() != String(outer["md5"]):
		return {}
	var d: Variant = str_to_var(body)
	return d if typeof(d) == TYPE_DICTIONARY else {}

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	return _unwrap(f.get_as_text())

## true se c'e' almeno uno slot valido
static func exists() -> bool:
	return not load_best().is_empty()

## slot principale se valido, altrimenti quello di sicurezza
static func load_best() -> Dictionary:
	var d := _read(MAIN)
	if d.is_empty():
		d = _read(BACKUP)
	return d

static func write(data: Dictionary) -> bool:
	if not enabled:
		return false
	var f := FileAccess.open(TMP, FileAccess.WRITE)
	if f == null:
		last_error = "cannot open temp file"
		return false
	f.store_string(_wrap(data))
	f.flush()
	f.close()
	if _read(TMP).is_empty():          # rilettura di controllo: se non torna, il vecchio salvataggio resta intatto
		last_error = "verify failed"
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
		return false
	if FileAccess.file_exists(MAIN):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(MAIN), ProjectSettings.globalize_path(BACKUP))
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(TMP), ProjectSettings.globalize_path(MAIN))
	if err != OK:
		last_error = "rename failed %d" % err
		return false
	last_error = ""
	return true

## NUOVA MISSIONE dopo conferma: cancella entrambi gli slot
static func erase_all() -> void:
	for p in [MAIN, BACKUP, TMP]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

## variabili booleane del convoglio salvate (stato logico di chiavi, porte, corrente); le porte gia' aperte si riaprono con i replay in Flow
const CONVOY_BOOLS := ["office_key", "lab_sector_key", "dc_key", "reactor_key", "lab_key", "lab_power", "station_power", "labs_open",
	"bunker_open", "comms_open", "data_recovered", "lab_scouted", "office_door_open", "vent_mode", "said_robot", "comms_reset", "said_comms", "said_labs", "said_station", "said_dc", "said_junction", "said_o5", "lab_spider_read"]

static func capture(main: Node, extra: Dictionary) -> Dictionary:
	var d := {"version": VERSION, "level": main.level_n, "time": Time.get_unix_time_from_system()}
	d["pos"] = main.player.global_position
	d["yaw"] = main.player.yaw
	var gs := {}
	for k in GS_FIELDS:
		gs[k] = GameState.get(k)
	gs["clues"] = Array(GameState.clues)
	var fl := {}
	for k in GameState.flags:
		var v: Variant = GameState.flags[k]
		if typeof(v) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING]:
			fl[k] = v
	gs["flags"] = fl
	d["gs"] = gs
	d["seals"] = Secrets.seals.duplicate()
	d["secret_flags"] = Secrets.flags.duplicate()
	var cv: Object = GameState.convoy_node
	var cvd := {}
	if cv != null and is_instance_valid(cv) and cv.has_method("get_saved_state"):
		cvd = cv.call("get_saved_state")
	d["convoy"] = cvd
	var dog := main.get_tree().get_first_node_in_group("dog999")
	var rex := {}
	if dog != null and "hp" in dog:
		rex = {"hp": dog.hp, "energy": dog.get("energy"), "cool_t": dog.get("cool_t"), "down_t": dog.get("down_t"),
			"rel": dog.global_position - main.player.global_position}
	var lvl: Object = main.level
	if lvl != null and "elevator" in lvl and lvl.get("elevator") != null:
		d["elevator"] = String(lvl.get("elevator").state)
	d["rex"] = rex
	var mos := {"reprog": GameState.drone_reprog, "offensive": GameState.drone_offensive}
	var dr := main.get_tree().get_first_node_in_group("drone")
	if dr != null and is_instance_valid(dr):
		mos["rel"] = dr.global_position - main.player.global_position
		mos["visited"] = (dr.get("visited") as Dictionary).keys() if dr.get("visited") != null else []
	d["moschito"] = mos
	d.merge(extra)
	return d

## --- ripristino: stesse funzioni usate da Flow dopo CONTINUE e dal selftest del ciclo salva/ricarica ----
static func apply_gs(gs: Dictionary) -> void:
	for k in GS_FIELDS:
		if gs.has(k):
			var v: Variant = gs[k]
			if typeof(v) == TYPE_DICTIONARY or typeof(v) == TYPE_ARRAY:
				v = v.duplicate(true)      # copia: il livello svuota GameState.keys sul posto e non deve toccare il salvataggio letto
			if k == "mags":      # salvataggi vecchi: manca il caricatore delle armi aggiunte dopo (es. SMG)
				var all := GameState.mags.duplicate()
				all.merge(v, true)
				v = all
			if k == "hero_said":      # Le battute gia' dette non si dimenticano tornando a un salvataggio precedente
				v.merge(GameState.hero_said)
			GameState.set(k, v)
	GameState.drone_cd = minf(GameState.drone_cd, GameState.DRONE_ATK_RECHARGE)      # Salvataggi con la vecchia ricarica da 60 s
	if GameState.has_card and not GameState.keys.has("generator"):      # Salvataggi fatti prima che la tessera del generatore fosse tra le chiavi
		GameState.keys["generator"] = "used" if GameState.generator_on else "found"
	GameState.clues.assign(gs.get("clues", []))
	GameState.flags.clear()
	for k in gs.get("flags", {}):
		GameState.flags[k] = gs["flags"][k]

## ascensore dopo la ripresa: la scena nuova ha la cabina in cima; va rimessa al piano dell'eroe, altrimenti in fondo al pozzo non c'e' piu'
## nessuna cabina su cui salire. Ritorna la posizione dell'eroe (se salvato a meta' corsa viene appoggiato sul pavimento della cabina).
static func apply_elevator(lv: Object, elev_state: String, pos: Vector3) -> Vector3:
	var el: Object = lv.get("elevator")
	var low: bool = elev_state == "bottom" or pos.y < (float(el.ytop) + float(el.ybot)) * 0.5
	var floor_y: float = el.ybot if low else el.ytop      # da non rileggere dal corpo: con sync_to_physics la posizione nuova si vede solo al passo dopo
	el.cage.position.y = floor_y
	el.state = "bottom" if low else "top"
	el._set_gates()
	var off: Vector3 = pos - (el.center as Vector3)
	if absf(off.dot(el.right)) < float(el.HALF) and absf(off.dot(el.fwd)) < float(el.HALF):
		pos.y = floor_y
	return pos

## il momento e' buono per un checkpoint? Non durante una caduta o una scena (comandi tolti) ne' a mezz'aria: la ripresa ci tornerebbe dentro
static func stable(main: Node) -> bool:
	var pl = main.player
	return GameState.health > 0 and pl.input_enabled and pl.is_on_floor()

## ultimo passo della ripresa, a giocatore gia' nella posizione salvata
static func after_restore(main: Node) -> void:
	GameState.flags.erase("death_cause")
	# il salvataggio puo' essere di un momento a secco: si riparte sempre con qualcosa con cui sparare
	var m := GameState.mags
	if int(m[GameState.Weapon.RIFLE]) + int(m[GameState.Weapon.PISTOL]) + GameState.reserve < 20:
		m[GameState.Weapon.RIFLE] = maxi(int(m[GameState.Weapon.RIFLE]), 8)
		m[GameState.Weapon.PISTOL] = maxi(int(m[GameState.Weapon.PISTOL]), 12)
		GameState.reserve = maxi(GameState.reserve, 24)
	if GameState.weapon != GameState.Weapon.DAGGER and GameState.mag() <= 0 and GameState.reserve_now() <= 0:
		GameState.weapon = GameState.Weapon.RIFLE
	# salvataggi gia' scritti a meta' caduta nel tombino: si riparte qualche metro prima del foro
	var cv: Object = GameState.convoy_node
	if cv != null and is_instance_valid(cv) and cv.get("manhole") != null:
		var l: Vector3 = (cv.get("manhole") as Node3D).to_local(main.player.global_position)
		if Vector2(l.x, l.z).length() < 1.0 and l.y < -0.1:
			var rp: Array = cv.get("room_pts")["manhole2"]
			main.player.teleport((rp[0] as Node3D).to_global(rp[1]), main.player.yaw)
	GameState.weapon_changed.emit()      # senza, il giocatore teneva in mano il fucile anche se l'arma salvata era un'altra

static func apply_convoy(cvd: Dictionary) -> void:
	var cv: Object = GameState.convoy_node
	if cv != null and is_instance_valid(cv) and cv.has_method("apply_saved_state") and not cvd.is_empty():
		cv.call("apply_saved_state", cvd)

## Rex (vita, energia, tempi) e Moschito (modo offensivo, sale visitate, posizione): il giocatore deve gia' essere nella posizione salvata
static func apply_companions(main: Node, d: Dictionary) -> void:
	var dog := main.get_tree().get_first_node_in_group("dog999")
	var rex: Dictionary = d.get("rex", {})
	if dog != null and rex.has("hp"):
		dog.hp = float(rex["hp"])
		for k in ["energy", "cool_t", "down_t"]:
			if rex.get(k) != null:
				dog.set(k, float(rex[k]))
		dog.global_position = main.player.global_position + Vector3(-1.1, 0.05, -2.2)
	var mos: Dictionary = d.get("moschito", {})
	GameState.drone_offensive = bool(mos.get("offensive", GameState.drone_offensive))
	var drn := main.get_tree().get_first_node_in_group("drone")
	if drn != null and not mos.is_empty():
		for c in mos.get("visited", []):
			(drn.visited as Dictionary)[c] = true
		if mos.has("rel"):
			drn.global_position = main.player.global_position + (mos["rel"] as Vector3)
