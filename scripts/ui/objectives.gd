class_name Objectives
extends RefCounted
## Obiettivi di DAX: Missione Arachne. Stato statico (nessun autoload): il controllo lo fa Flow
## leggendo lo stato del gioco (convoglio, GameState, Secrets) a intervalli, quindi non serve toccare gli altri file.
## Testi del gioco solo in inglese.

# tappe: [id, testo, nota di completamento]
const STEPS := [
	["find", "FIND THE MDSC LAB EXPEDITION", "MISSION CHANGED: PROJECT ARACHNE"],
	["base", "REACH THE SEALED BASE", "The sealed base is open."],
	["power", "RESTORE THE POWER", "The base has power."],
	["smirnov", "FIND DOCTOR SMIRNOV IN THE LABORATORY", "Smirnov is dead. The key is with him."],
	["dckey", "TAKE THE DATA CENTER KEY", "Data center key taken."],
	["datacenter", "OPEN THE DATA CENTER", "Data center open."],
	["rkey", "TAKE THE REACTOR CONTROL KEY", "Reactor control key taken."],
	["reactor", "REACH THE REACTOR ROOM", "Reactor room reached."],
	["cooling", "SHUT DOWN THE COOLING", "Cooling system offline."],
	["escape", "ESCAPE", "Dax is out."],
]
# opzionali: [id, testo]
const OPTIONAL := [
	["seals", "THE SIXTH SEAL: FIND ALL SIX BRASS SEALS"],
	["files", "READ EVERY FILE AND RECORDING"],
	["nodeath", "ESCAPE WITHOUT DYING"],
	["rex", "REX SAVES DAX"],
	["nogun", "ESCAPE WITHOUT KILLING A SPIDER WITH A FIREARM"],
]
const DESC := {
	"smirnov": "Lenin Drone 01042 says the data center key is held by Doctor Smirnov, in the laboratory.",
	"dckey": "The key lies with Smirnov's body. It will show in your KEYS page.",
	"rkey": "Lenin Drone 01042: the reactor control room door is closed. Shift keys were kept at the Zogred-2 station, on the line to the reactor.",
	"datacenter": "Take the key back to the sealed data center door.",
}
const NOTE_NEST := "EGG NEST IN FRONT OF THE NUCLEAR DOOR"
const NOTE_COOLING := "THE REACTOR COOLING IS THE BASE'S WEAK POINT"
## Piste del Diario: ogni stanza principale dice QUALE STANZA VISITARE DOPO e QUALE CHIAVE PRENDERE e DOVE, senza svelare il finale.
## id -> [stanza dove si e' trovata la pista, testo]. Lo scatto lo fanno i punti di indizio nel convoglio con Objectives.lead(id).
## Ordine = ordine della catena.
const LEADS := {
	"gencard": ["MINE GALLERY", "The hoist generator needs a service card. The night shift left it up the gallery, near the start: look for the flashing amber light."],
	"hall2": ["ROOM 1", "A spare card for Room 2 is taped under the table between the lockers. It opens the glass door ahead."],
	"offices": ["ROOM 2", "The glass door marked OFFICES needs the offices key. Staff coats and keys: try the cloakroom."],
	"office5": ["OFFICES CORRIDOR", "Sector keys are signed out at Office 5, Records. The laboratories door in Room 2 takes the LABORATORY SECTOR key."],
	"labkey": ["LABORATORIES", "Dr. Smirnov kept the DATA CENTER / STATION LINE key on him. Lenin Drone in the Radio Room knows the way."],
	"junction": ["JUNCTION", "Two shutters with key readers: station on the left, Data Center on the right. Both take the same key."],
	"station": ["STATION", "No power on the line. The control post can send emergency power to the station."],
	"reactorline": ["DATA CENTER", "The base draws its power from the energy line, past the laboratory station. The intermediate station Zogred-2 lies on the way."],
	"reactordoor": ["RADIO ROOM", "Lenin Drone 01042: the only way to stop everything is to blow up the reactor. The door of the reactor control room is closed. Find the key: shift keys were kept at the Zogred-2 station."],
	"reactorkey": ["ZOGRED-2 STATION", "The shift log says the reactor panel key is kept in the canteen, on the middle table nearest the door."],
	"tracks": ["TRACK GALLERY", "Moschito: ventilation control is up the stairs behind the glass door. Further along the line, the Zogred-2 station: mess hall and dormitories."],
}
## stanze facoltative segnalate dal drone nella galleria dei binari: si completano entrando nella stanza
const ROOMS := [["room_vent", "VENTILATION CONTROL"], ["room_mess", "MESS HALL"], ["room_dorm", "DORMITORIES"]]
## Indizi sul raffreddamento del reattore: chi costruisce i livelli imposta GameState.flags[<id>] = true quando il giocatore
## trova la fonte (documento ARACHNE, registrazione, radio, robot). Bastano due fonti diverse per l'obiettivo finale; una sola da' solo l'appunto.
const COOLING_HINTS := ["hint_cooling_doc", "hint_cooling_rec", "hint_cooling_radio", "hint_cooling_robot"]

static func cooling_hint_count() -> int:
	var n := 0
	for h in COOLING_HINTS:
		if GameState.flags.has(h):
			n += 1
	return n

static var done := {}          # id -> secondi di gioco in cui e' stato completato
static var notes := {}         # id nota -> true (appunti scoperti)
static var play_time := 0.0    # secondi di gioco (solo partita attiva)
static var deaths := 0
static var leads := {}             # Id pista -> true (le piste raccolte compaiono nel Diario)
static var unread := false         # C'e' una novita' non ancora vista nel Diario (pallino sul pulsante DIARY)
static var last_news := ""         # testo dell'ultima novita', mostrato in cima alla pagina OBJECTIVES
static var notify := Callable()    # (testo: String) -> void, impostato da Flow

static func reset() -> void:
	done.clear()
	notes.clear()
	leads.clear()
	play_time = 0.0
	deaths = 0
	unread = false
	last_news = ""

## nuova voce nel Diario: pallino sul pulsante e riga "LAST UPDATE"
static func news(text: String) -> void:
	if text == "":
		return
	unread = true
	last_news = text
	if notify.is_valid():
		notify.call(text)

## Nuova pista nel Diario (una volta sola): pallino sul pulsante e riga "LAST UPDATE"
static func lead(id: String) -> void:
	if leads.has(id) or not LEADS.has(id):
		return
	leads[id] = true
	news("LEAD ADDED: " + String(LEADS[id][0]))

## Indizi dei sigilli. Ogni sigillo ha almeno un punto in cui Moschito da' l'indizio (una volta sola, avvicinandosi): [id sigillo, punto registrato in Secrets.spots, raggio]
const SEAL_HINTS := [
	[1, "seal1", 9.0], [2, "seal2", 7.0], [3, "mirror", 6.0], [3, "locker7", 5.0], [4, "vent4", 7.0], [5, "seal5", 9.0], [6, "seal6", 8.0],
]

static func seal_hint(n: int, key: String) -> void:
	var id := "%s_%d" % [key, n]
	if leads.has("seal_" + id):
		return
	leads["seal_" + id] = true
	var first := not leads.has("seal_%d" % n)
	leads["seal_%d" % n] = true
	GameState.say("MSG_SEALHINT_" + id)
	if first:
		news("SEAL HINT ADDED: see the diary, Soviet seals")

static func seal_hint_known(n: int) -> bool:
	return leads.has("seal_%d" % n)

static func _seal_hints_step(player: Node3D) -> void:
	if player == null:
		return
	for h in SEAL_HINTS:
		var n: int = h[0]
		if Secrets.seals.has(n):
			continue
		var sp: Variant = Secrets.spots.get(h[1])
		if sp == null or not is_instance_valid(sp) or not (sp as Node).is_inside_tree():
			continue
		var key := "a" if h[1] != "locker7" else "b"
		if h[0] == 3 and h[1] == "mirror":
			key = "a"
		if leads.has("seal_%s_%d" % [key, n]):
			continue
		if (sp as Node3D).global_position.distance_to(player.global_position) < float(h[2]):
			seal_hint(n, key)

## Le tre stanze facoltative sono visibili solo dopo la segnalazione del drone
static func rooms_visible() -> bool:
	return leads.has("tracks")

static func room_done(id: String) -> void:
	if not rooms_visible():
		return
	for r in ROOMS:
		if r[0] == id:
			_complete(id, "OPTIONAL OBJECTIVE: " + String(r[1]))

static func stamp(t := -1.0) -> String:
	var s := int(play_time if t < 0.0 else t)
	return "%02d:%02d" % [s / 60, s % 60]

static func _lenin_sent(cv: Object) -> bool:
	return (bool(GameState.flags.get("lenin_woken", false)) and bool(GameState.flags.get("robot_en", false))) or (cv != null and bool(cv.get("said_robot")))      #serve il pacchetto inglese

static func _t(id: String) -> String:
	for st in STEPS:
		if st[0] == id:
			return st[1]
	return ""

static func is_done(id: String) -> bool:
	return done.has(id)

static func _complete(id: String, text: String) -> void:
	if done.has(id):
		return
	done[id] = play_time
	news(text)

## la missione e' cambiata: la spedizione era una copertura, il progetto ARACHNE e' emerso
static func arachne_revealed(cv: Object) -> bool:
	if cooling_hint_count() >= 2:
		return true
	for i in range(13, 20):
		if ("clue_%02d" % i) in GameState.clues:
			return true
	if cv != null and is_instance_valid(cv):
		if bool(cv.get("said_robot")) or bool(cv.get("comms_reset")):
			return true
	return false

## controlla le condizioni (chiamata ~2 volte al secondo)
static func evaluate(level_n: int, player: Node3D) -> void:
	var cv: Object = GameState.convoy_node if (GameState.convoy_node != null and is_instance_valid(GameState.convoy_node)) else null
	var reactor: Object = null
	if cv != null and cv.get("reactor") != null and is_instance_valid(cv.get("reactor")):
		reactor = cv.get("reactor")
	if arachne_revealed(cv):
		_complete("find", "MISSION CHANGED: SHUT DOWN THE REACTOR COOLING AND ESCAPE")
	if cv != null and bool(cv.get("bunker_open")):
		_complete("base", "OBJECTIVE COMPLETE: %s" % _t("base"))
	if cv != null and bool(cv.get("lab_power")):
		_complete("power", "OBJECTIVE COMPLETE: %s" % _t("power"))
	# Il robot Lenin manda dal dottor Smirnov, poi la chiave, poi la porta del data center
	if cv != null:
		if bool(cv.get("lab_scouted")) or bool(cv.get("dc_key")):
			if _lenin_sent(cv):
				_complete("smirnov", "OBJECTIVE COMPLETE: %s" % _t("smirnov"))
		if bool(cv.get("dc_key")):
			if _lenin_sent(cv):
				_complete("smirnov", "OBJECTIVE COMPLETE: %s" % _t("smirnov"))
				_complete("dckey", "OBJECTIVE COMPLETE: %s" % _t("dckey"))
		var dco: Variant = cv.get("dc_door_open")
		if dco is Array and (dco as Array).has(true):
			_complete("smirnov", "")
			_complete("dckey", "")
			_complete("datacenter", "OBJECTIVE COMPLETE: %s" % _t("datacenter"))
	if cv != null and bool(cv.get("reactor_key")):
		_complete("rkey", "OBJECTIVE COMPLETE: %s" % _t("rkey"))
	if reactor != null and bool(reactor.get("entered")):
		_complete("rkey", "")
		_complete("reactor", "OBJECTIVE COMPLETE: %s" % _t("reactor"))
	if reactor != null and bool(reactor.get("cooling_stopped")):
		_complete("cooling", "OBJECTIVE COMPLETE: %s" % _t("cooling"))
	if reactor != null and bool(reactor.get("escaped")):
		_complete("escape", "OBJECTIVE COMPLETE: %s" % _t("escape"))
		if deaths == 0:
			_complete("nodeath", "OPTIONAL OBJECTIVE: %s" % OPTIONAL[2][1])
		if not bool(GameState.flags.get("spider_gun_kill", false)):
			_complete("nogun", "OPTIONAL OBJECTIVE: %s" % OPTIONAL[4][1])
	if bool(GameState.flags.get("rex_saved_dax", false)):
		_complete("rex", "OPTIONAL OBJECTIVE: %s" % OPTIONAL[3][1])
	if Secrets.count() >= Secrets.SEAL_COUNT:
		_complete("seals", "OPTIONAL OBJECTIVE: %s" % OPTIONAL[0][1])
	var n := 0
	for id in GameState.CLUE_IDS:
		if id in GameState.clues:
			n += 1
	if n >= GameState.CLUE_IDS.size():
		_complete("files", "OPTIONAL OBJECTIVE: %s" % OPTIONAL[1][1])
	# Entrando in una delle tre stanze segnalate dal drone si completa la voce facoltativa (anche se la stanza e' stata visitata prima)
	if cv != null and player != null and cv.has_method("track_room_at"):
		var tr_room: String = cv.call("track_room_at", player.global_position)
		if tr_room != "":
			if bool(GameState.flags.get("tracks_said", false)):
				room_done("room_" + tr_room)
			else:
				GameState.flags["seen_room_" + tr_room] = true
		elif bool(GameState.flags.get("tracks_said", false)):
			for rr in ["vent", "mess", "dorm"]:
				if GameState.flags.has("seen_room_" + rr):
					room_done("room_" + rr)
	_seal_hints_step(player)
	if cooling_hint_count() >= 1 and not notes.has("cooling"):
		notes["cooling"] = true
		news("NOTE ADDED: " + NOTE_COOLING)
	# appunto sul nido davanti alla porta nucleare: si scopre avvicinandosi
	if cv != null and not notes.has("nest") and player != null:
		var nest: Variant = cv.get("nest")
		if nest != null and is_instance_valid(nest) and nest is Node3D:
			if (nest as Node3D).global_position.distance_to(player.global_position) < 22.0:
				notes["nest"] = true
				news("NOTE ADDED: " + NOTE_NEST)

## voce visibile (tappa) : la prima non completata e' la corrente; quelle future appaiono solo quando e' il loro turno
static func visible_steps() -> Array:
	var out: Array = []
	var cv: Object = GameState.convoy_node if (GameState.convoy_node != null and is_instance_valid(GameState.convoy_node)) else null
	var rev := arachne_revealed(cv)
	for s in STEPS:
		var id: String = s[0]
		var show := true
		match id:
			"base":
				show = true
			"power":
				show = is_done("base")
			"smirnov":
				show = is_done("smirnov") or _lenin_sent(cv)
			"dckey":
				show = is_done("smirnov") and not is_done("datacenter")
			"datacenter":
				show = is_done("dckey") or is_done("datacenter")
			"rkey":
				show = is_done("rkey") or bool(GameState.flags.get("lenin_stop", false)) or bool(cv != null and cv.get("reactor_key"))
			"reactor":
				show = is_done("power") or rev
			"cooling":
				show = rev and (is_done("reactor") or is_done("power"))
			"escape":
				show = is_done("cooling")
		if show:
			out.append(s)
	return out

static func current_id() -> String:
	for s in visible_steps():
		if s[0] == "find":
			if not is_done("find"):
				return "find"
			continue
		if not is_done(s[0]):
			return s[0]
	return ""

static func to_data() -> Dictionary:
	return {"done": done.duplicate(), "notes": notes.duplicate(), "leads": leads.duplicate(), "time": play_time, "deaths": deaths}

static func from_data(d: Dictionary) -> void:
	done = (d.get("done", {}) as Dictionary).duplicate()
	notes = (d.get("notes", {}) as Dictionary).duplicate()
	leads = (d.get("leads", {}) as Dictionary).duplicate()
	play_time = float(d.get("time", 0.0))
	deaths = int(d.get("deaths", 0))

## testo della pagina OBJECTIVES del diario (BBCode)
static func page_text() -> String:
	var t := ""
	if last_news != "":
		t += "[color=#ffcc66][b]LAST UPDATE[/b][/color]\n%s\n\n" % last_news
	t += "[b]MISSION[/b]\n"
	var cur := current_id()
	for s in visible_steps():
		var id: String = s[0]
		if id == "find" and is_done("find"):
			t += "[color=#8a8a8a][s]%s[/s]  %s[/color]\n    [color=#ffcc66]%s[/color]\n" % [s[1], stamp(done[id]), s[2]]
		elif is_done(id):
			t += "[color=#7fd47f](x)[/color] %s  [color=#8a8a8a]%s[/color]\n" % [s[1], stamp(done[id])]
		elif id == cur:
			t += "[color=#ffcc66]>>[/color] [b]%s[/b]\n" % s[1]
			if DESC.has(id):
				t += "    [color=#b8b8b8]%s[/color]\n" % DESC[id]
		else:
			t += "( ) %s\n" % s[1]
	var last := ""
	for i in range(GameState.CLUE_IDS.size() - 1, -1, -1):
		if GameState.CLUE_IDS[i] in GameState.clues:
			last = TranslationServer.translate(String(GameState.CLUE_IDS[i]).to_upper() + "_TITLE")
			break
	if last != "":
		t += "\n[b]LATEST LEAD[/b]\n%s\n" % last
	if not leads.is_empty():
		t += "\n[b]LEADS[/b]\n"
		for lid in LEADS:
			if leads.has(lid):
				t += "[color=#ffcc66]%s[/color]  %s\n" % [LEADS[lid][0], LEADS[lid][1]]
	if rooms_visible():
		t += "\n[b]ROOMS TO CHECK[/b] (optional)\n"
		for r in ROOMS:
			if is_done(r[0]):
				t += "[color=#7fd47f](x)[/color] %s  [color=#8a8a8a]%s[/color]\n" % [r[1], stamp(done[r[0]])]
			else:
				t += "( ) %s\n" % r[1]
	t += "\n[b]THE SIXTH SEAL[/b]   %d/%d\n" % [Secrets.count(), Secrets.SEAL_COUNT]
	t += "\n[b]OPTIONAL[/b]\n"
	for o in OPTIONAL:
		if is_done(o[0]):
			t += "[color=#7fd47f](x)[/color] %s  [color=#8a8a8a]%s[/color]\n" % [o[1], stamp(done[o[0]])]
		else:
			t += "( ) %s\n" % o[1]
	if not notes.is_empty():
		t += "\n[b]NOTES[/b]\n"
		if notes.has("cooling"):
			t += "- %s\n" % NOTE_COOLING
		if notes.has("nest"):
			t += "- %s\n" % NOTE_NEST
	return t
