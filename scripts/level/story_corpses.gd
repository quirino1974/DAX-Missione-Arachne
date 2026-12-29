class_name StoryCorpses
extends RefCounted
## Cadaveri e resti che RACCONTANO la storia, distribuiti zona per zona.
## Spedizione americana di OGGI (7 giorni fa), infettata: modelli exp (softshell blu/arancio, seta, bozzoli parziali, morsi), oggetti loro (radio, zaino, torcia, tesserino MDSC LAB).
## Personale della base 1992: resti mummificati (uni, ovr, coat), gas e intossicazione, maschera antigas, tessera "LENIN BASE" solo dove serve.
## Costo: modelli Blender gia' nel progetto (versione _lo con AutoQuality), istanze dello stesso file condivise dal motore, nessuna luce, nessuna fisica (solo il decal di sangue).
## Solo lo scheletro del lavoro sta qui; le pose e i modelli sono quelli di tools/blender/corpse.py. --nostorycorpses toglie questi corpi (foto "prima").
## Voce di tabella: [id modello, riferimento, posizione locale, yaw in gradi, chi / indizio (per la mappa), oggetti]
## yaw 0 = testa verso -Z locale e, per le pose sedute, schiena verso +Z locale; +90 = schiena verso +X, -90 = schiena verso -X, 180 = schiena verso -Z.

const ENTRIES: Array = [
	# --- SPEDIZIONE AMERICANA (7 giorni fa, infettata) ---------------------------------------------------------------------------------------------------------------------------------
	# miniera, galleria A, tratto largo prima dell'ascensore: seduto con la schiena alla parete, radio in mano: ha cercato di risalire e di chiamare la superficie (l'ascensore e' fermo, CLUE_04)
	["spedizione_seduto", "A", Vector3(172.0, -3.0, 0.0), "wall", "miniera A: membro seduto alla parete, radio e tesserino MDSC LAB", [["radio", 0.55, -0.55, 0.4, 1.0], ["tessera_mdsc", -0.25, -0.95, 1.6, 1.0]]],
	# miniera, galleria B, slargo: strisciava verso l'ascensore (testa verso l'ingresso), la torcia gli e' caduta davanti
	["spedizione_teso", "B", Vector3(105.0, 3.3, 0.0), 180.0, "miniera B: membro prono che striscia verso l'ascensore, torcia caduta", [["torcia", 0.55, -1.15, 1.2, 1.0]]],
	# convoglio: seduto contro la fiancata del camper, accanto al passaggio centrale
	["spedizione_seduto", "hall", Vector3(-2.3, 0.0, 11.9), -90.0, "convoglio: membro seduto alla fiancata del camper, radio e torcia", []],
	# convoglio: rannicchiato tra il container dei campioni e l'ambulanza, zaino accanto
	["spedizione_fianco", "hall", Vector3(-3.9, 0.0, 1.75), 0.0, "convoglio: membro rannicchiato tra i veicoli, zaino e tesserino MDSC LAB", []],
	# grotta, verso la breccia: prono, scappava dalla breccia (testa verso l'uscita)
	["spedizione_teso", "hall", Vector3(0.9, 0.0, -17.5), 180.0, "grotta: membro prono che si allontanava dalla breccia, torcia caduta", []],
	# --- PERSONALE DELLA BASE (1992, mummificato) --------------------------------------------------------------------------------------------------------------------------------
	# stazione principale: in attesa dell'ultimo treno delle 23:40, seduto contro la parete nord della banchina, senza sangue
	["sovietico_seduto", "st", Vector3(59.9, 0.0, -7.14), 0.0, "stazione: ferroviere seduto in attesa dell'ultimo treno (accanto alla panchina)", [["maschera", 0.55, -0.5, -0.4, 1.0]]],
	# galleria dei binari, sotto la presa d'aria aperta: tentava di uscire nel condotto (griglia a terra)
	["operaio_prono", "st", Vector3(111.5, 0.0, -16.9), 90.0, "galleria binari: tecnico prono verso la presa d'aria aperta", [["maschera", 0.9, 0.5, 0.3, 1.0]]],
	# data center: scienziato del programma ARACHNE seduto contro la parete sud, vicino alla console dei programmatori
	["scienziato_seduto", "dc", Vector3(54.4, 0.0, 4.82), 0.0, "data center: scienziato seduto, console dei programmatori", []],
	# galleria dell'energia, sul binario: fuggiva a piedi lungo la linea verso Zogred-2
	["sovietico_prono", "st", Vector3(186.0, 0.0, -16.5), -90.0, "galleria energia: soldato prono sul binario", []],
	# mensa: morto a tavola, seduto nel corridoio tra i tavoli, con la maschera antigas a terra
	["operaio_seduto", "mid", Vector3(206.1, 0.0, -5.62), 180.0, "mensa: tecnico seduto contro la parete di fondo, maschera antigas", []],
	# alloggi: rannicchiato ai piedi del letto a castello (gas nel sonno) e supino con la mano alla gola verso la porta
	["sovietico_fianco", "mid", Vector3(219.6, 0.0, -3.7), 0.0, "alloggi: soldato rannicchiato ai piedi dei letti", []],
	["operaio_gas", "mid", Vector3(218.4, 0.0, 0.9), 0.4, "alloggi: tecnico supino con la mano alla gola", []],
	# pozzo del reattore (livello -3), accanto alla porta nucleare: il capoturno con la tessera in mano
	["sovietico_seduto", "o2", Vector3(13.8, -10.5, 5.95), 90.0, "reattore: capoturno seduto accanto alla porta, tessera LENIN BASE", [["tessera", 0.55, -0.55, 0.5, 1.0]]],
	# --VOCE 60, SECONDA PARTE: laboratori, atrio del reattore e nido (bozzoli), sala propulsore, sala giochi, mensa a tavola, capo spedizione, tombino ---------------------------------
	# laboratorio 1 (sala grande): due ricercatori della Compagnia caduti in mezzo alla sala, uno prono verso l'uscita e uno supino accanto ai banchi
	["scienziato_prono", "lb", Vector3(-1.6, 0.0, -11.5), 160.0, "laboratorio 1: ricercatore prono, scappava verso l'uscita", []],
	["scienziato_supino", "lb", Vector3(2.4, 0.0, -15.2), -40.0, "laboratorio 1: ricercatore supino accanto ai banchi", []],
	# laboratorio 2 (ragni): vittime avvolte nella tela, come i bozzoli del nido
	["bozzolo_disteso", "s2", Vector3(3.0, 0.0, -25.4), 80.0, "laboratorio 2: vittima avvolta, a terra", []],
	["bozzolo_appeso", "s2", Vector3(3.6, 0.0, -19.4), 0.0, "laboratorio 2: vittima appesa al soffitto", []],
	["bozzolo_parete", "s2", Vector3(7.4, 0.0, -26.78), 180.0, "laboratorio 2: vittima avvolta appoggiata alla parete", []],
	# atrio davanti alla porta nucleare: un soldato del 1992 e un ricercatore
	["sovietico_supino", "o2", Vector3(15.2, -10.5, 1.9), 70.0, "atrio del reattore: soldato supino davanti alla porta nucleare", []],
	["scienziato_prono", "o2", Vector3(16.9, -10.5, 6.1), 200.0, "atrio del reattore: ricercatore prono verso la porta a vetri", []],
	# nido: vittime avvolte vicino alle uova
	["bozzolo_parete", "o2", Vector3(6.4, -10.5, 0.45), 180.0, "nido: vittima avvolta appoggiata alla parete", []],
	["bozzolo_vuoto", "o2", Vector3(5.2, -10.5, 0.5), 180.0, "nido: bozzolo squarciato e vuoto", []],
	["bozzolo_disteso", "o2", Vector3(8.6, -10.5, 2.4), 100.0, "nido: vittima avvolta, a terra", []],
	# sala propulsore: ricercatore seduto alla parete nord, tecnico a terra
	["scienziato_parete", "o2", Vector3(25.0, -10.5, -1.82), 180.0, "sala propulsore: ricercatore seduto contro la parete nord", []],
	["operaio_fianco", "o2", Vector3(28.4, -10.5, 8.6), 30.0, "sala propulsore: tecnico rannicchiato", []],
	# sala giochi: seduto sullo sgabello davanti al cabinato TIC-TAC-TOE
	["operaio_sgabello", "st", Vector3(58.28, 0.0, -29.6), 0.0, "sala giochi: seduto davanti al cabinato TIC-TAC-TOE (tris sullo schermo)", [], {"lift": 0.22}],
	# mensa: ultimo pasto, tre corpi sulla panca sud del tavolo
	["operaio_tavola", "mid", Vector3(202.95, 0.0, -0.28), 0.0, "mensa: ultimo pasto, tre corpi a tavola", []],
	["sovietico_tavola", "mid", Vector3(203.8, 0.0, -0.28), 0.0, "mensa: ultimo pasto, tre corpi a tavola", []],
	["scienziato_tavola", "mid", Vector3(204.65, 0.0, -0.28), 0.0, "mensa: ultimo pasto, tre corpi a tavola", []],
	# pozzo dell'ascensore (fondo): il capo spedizione seduto alla parete con il registratore
	["capo_seduto", "B", Vector3(6.5, 1.75, 0.0), "wall", "pozzo: capo spedizione seduto alla parete, registratore e tesserino", []],
	# --VOCE 60, TERZA PARTE: infetti abbattuti (D), bozzoli C di miniera e galleria dei binari, corpi B nelle stanze laterali ---------------------------------------------------------
	# D: ricercatori della Compagnia mutati dai ragni e abbattuti a colpi di arma da fuoco (fori di proiettile, avambraccio ipertrofico, spine o crescita sul petto)
	["infetto_prono", "hall", Vector3(4.6, 0.0, -8.5), 20.0, "convoglio: infetto abbattuto prono (spine sulla schiena, fori di proiettile)", []],
	["infetto_supino", "st", Vector3(135.0, 0.0, -16.5), 80.0, "galleria binari: infetto abbattuto supino, petto squarciato", []],
	["infetto_fianco", "s2", Vector3(0.9, 0.0, -38.9), 90.0, "laboratorio 2: infetto abbattuto su un fianco (sala dei ragni)", []],
	# C: bozzoli della miniera (galleria A: appoggiato alla parete; galleria B: a terra) e della galleria dei binari (parete sud e a terra)
	["bozzolo_parete", "A", Vector3(110.0, 2.7, 0.0), "wall", "miniera A: vittima avvolta appoggiata alla parete", []],
	["bozzolo_disteso", "B", Vector3(70.0, -2.9, 0.0), 0.0, "miniera B: vittima avvolta a terra lungo la galleria", []],
	["bozzolo_parete", "st", Vector3(100.0, 0.0, -17.18), 180.0, "galleria binari: vittima avvolta appoggiata alla parete sud", []],
	["bozzolo_disteso", "st", Vector3(150.0, 0.0, -16.2), -90.0, "galleria binari: vittima avvolta a terra lungo il muro", []],
	# B: personale sovietico nelle stanze laterali (uffici del corridoio del data center, sala del propulsore)
	["sovietico_seduto", "s4", Vector3(21.05, 0.0, -3.0), 90.0, "archivio (stanza laterale sud): soldato 1992 seduto contro la parete est, tessera in mano", []],
	["sovietico_seduto", "o2", Vector3(31.47, -10.5, 8.4), 90.0, "sala propulsore: soldato 1992 seduto contro la parete est", []],
	# Personale della base in tuta di contenimento biologico gialla (pose a terra o sedute, braccia lungo il corpo o in grembo)
	["tuta_supino", "lb", Vector3(-3.2, 0.0, -16.5), 20.0, "laboratorio 1: tecnico in tuta gialla supino", []],
	["tuta_seduto", "dc", Vector3(50.6, 0.0, 4.74), 0.0, "data center: tecnico in tuta gialla seduto contro la parete sud", []],
	["tuta_prono", "lb", Vector3(0.9, 0.0, -7.4), 165.0, "laboratorio 1, ingresso: tecnico in tuta gialla prono, in fuga", []],
	["tuta_fianco", "o2", Vector3(22.6, -10.5, 2.9), 65.0, "sala propulsore: tecnico in tuta gialla su un fianco", []],
]

## Pose e oggetti dei modelli in piu' (stesso formato di Convoy.CAD_DEF; "none" = niente sangue a decal, per i bozzoli)
const DEFS := {
	"spedizione_parete": {"st": "wet", "pool": Vector3(0.0, 0.45, 1.0), "props": [["radio", 0.62, -0.55, 0.4, 1.0]], "drag": []},
	"capo_seduto": {"st": "wet", "pool": Vector3(0.0, 0.45, 1.0), "props": [["registratore", 0.5, -0.5, 0.6, 1.0], ["tessera_mdsc", -0.3, -0.9, 1.4, 1.0]], "drag": []},
	"scienziato_prono": {"st": "dry", "pool": Vector3(0.0, 0.55, 1.5), "props": [], "drag": [], "prints": [0.9, -0.3, 1.9]},
	"scienziato_supino": {"st": "dry", "pool": Vector3(0.1, -0.4, 1.6), "props": [], "drag": [], "prints": [-1.0, 0.4, -2.0]},
	"scienziato_parete": {"st": "dry", "pool": Vector3(0.0, 0.3, 0.7), "props": [], "drag": []},
	"operaio_fianco": {"st": "dry", "pool": Vector3(0.1, -0.1, 0.8), "props": [], "drag": []},
	"sovietico_supino": {"st": "dry", "pool": Vector3(0.1, -0.4, 0.7), "props": [], "drag": []},
	"operaio_tavola": {"st": "dry", "pool": Vector3(0.0, 0.1, 0.5), "props": [], "drag": []},
	"sovietico_tavola": {"st": "dry", "pool": Vector3(0.0, 0.1, 0.5), "props": [], "drag": []},
	"scienziato_tavola": {"st": "dry", "pool": Vector3(0.0, 0.1, 0.5), "props": [], "drag": []},
	"operaio_sgabello": {"st": "none", "pool": Vector3.ZERO, "props": [], "drag": []},
	"bozzolo_disteso": {"st": "none", "pool": Vector3.ZERO, "props": [], "drag": []},
	"bozzolo_parete": {"st": "none", "pool": Vector3.ZERO, "props": [], "drag": []},
	"bozzolo_appeso": {"st": "none", "pool": Vector3.ZERO, "props": [], "drag": []},
	"bozzolo_vuoto": {"st": "none", "pool": Vector3.ZERO, "props": [], "drag": []},
	"infetto_prono": {"st": "wet", "pool": Vector3(0.0, 0.4, 1.3), "props": [], "drag": []},
	"infetto_supino": {"st": "wet", "pool": Vector3(0.1, -0.4, 1.3), "props": [], "drag": []},
	"infetto_fianco": {"st": "wet", "pool": Vector3(0.1, -0.1, 1.1), "props": [], "drag": []},
	"tuta_supino": {"st": "dry", "pool": Vector3(0.1, -0.4, 0.8), "props": [], "drag": []},
	"tuta_seduto": {"st": "dry", "pool": Vector3(0.0, 0.3, 0.6), "props": [], "drag": []},
	"tuta_prono": {"st": "dry", "pool": Vector3(0.0, 0.55, 1.2), "props": [], "drag": []},
	"tuta_fianco": {"st": "dry", "pool": Vector3(0.1, -0.1, 0.8), "props": [], "drag": []},
}

## oggetti senza corpo (caso E del tombino): [id modello oggetto, riferimento, posizione locale, yaw in gradi, scala, indizio]
const PROPS_ONLY: Array = [
	["scarpa", "s4", Vector3(54.95, 0.0, -3.95), 60.0, 1.2, "tombino: scarpa persa sul bordo (qualcuno e' sceso, o e' stato tirato giu')"],
	["torcia", "s4", Vector3(53.15, 0.0, -3.1), -130.0, 1.3, "tombino: torcia caduta sul bordo, ancora accesa nel racconto"],
]

## riferimenti: "hall" = convoglio, "st" = stazione spostata (binari, galleria, ventilazione, galleria energia), "dc" = data center, "mid" = stazione intermedia (mensa, alloggi),
## "o2" = pozzo del reattore, "mine" = livello (coordinate globali, gallerie A e B)
static func frame(cv: Convoy, key: String) -> Node3D:
	match key:
		"hall":
			return cv
		"st":
			return cv.vent_root
		"dc":
			return cv.find_child("DataCenterSpostato", true, false) as Node3D
		"mid":
			return cv.mid_station
		"o2":
			return cv.reactor_o2
		"mine":
			return cv.level
		"s2":
			return cv.find_child("Sala2", true, false) as Node3D
		"s4":
			return cv.find_child("Sala4", true, false) as Node3D
		"lb":
			return cv.find_child("LaboratorioBunker", true, false) as Node3D
		"rx":
			return cv.reactor_o2.find_child("SalaReattore", true, false) as Node3D if cv.reactor_o2 != null else null
	return null

static func build(cv: Convoy) -> void:
	if "--nostorycorpses" in LaunchArgs.get_user():
		return
	preload("res://scripts/world/blood_writing.gd").place(cv)      # HELP nel sangue e strisciate
	for po in PROPS_ONLY:
		var pfr := frame(cv, String(po[1]))
		var pps := "res://assets/models/bodies/cad_prop_%s.glb" % String(po[0])
		if pfr == null or not ResourceLoader.exists(pps):
			push_warning("StoryCorpses: oggetto o riferimento mancante " + String(po[0]))
			continue
		var pn := (load(pps) as PackedScene).instantiate() as Node3D
		pn.name = "Racconto_" + String(po[0])
		pn.position = po[2]
		pn.rotation.y = deg_to_rad(float(po[3]))
		pn.scale = Vector3.ONE * float(po[4])
		pn.set_meta("story", String(po[5]))
		pfr.add_child(pn)
	for e in ENTRIES:
		var key := String(e[1])
		var extra: Dictionary = {}
		if e.size() > 5 and not (e[5] as Array).is_empty():
			extra["props"] = e[5]
		if e.size() > 6:
			for ok in (e[6] as Dictionary).keys():
				extra[ok] = (e[6] as Dictionary)[ok]
		if key == "A" or key == "B":
			_mine(cv, e, extra)
			continue
		var fr := frame(cv, key)
		if fr == null:
			push_warning("StoryCorpses: riferimento mancante " + key)
			continue
		var cb: Node3D = cv._corpse_cad(fr, e[2], deg_to_rad(float(e[3])), String(e[0]), extra)
		if cb != null:
			cb.set_meta("story", String(e[4]))

## galleria della miniera: pos = (s, x laterale, 0). yaw: "wall" = seduto con la schiena alla parete del lato x; numero = gradi rispetto alla direzione +s (0 = testa verso +s, 180 = testa verso l'ingresso)
static func _mine(cv: Convoy, e: Array, extra: Dictionary) -> void:
	var lv := cv.level
	var tb: Tube = lv.get(String(e[1]))
	var p: Vector3 = e[2]
	var c0: Vector3 = tb.floor_point(p.x, p.y, 0.0)
	var f: Vector3 = tb.floor_point(p.x + 1.0, p.y, 0.0) - c0
	f.y = 0.0
	f = f.normalized()
	var lat: Vector3 = tb.floor_point(p.x, p.y + 1.0, 0.0) - c0
	lat.y = 0.0
	lat = lat.normalized()
	var yaw := atan2(-f.x, -f.z)
	if typeof(e[3]) == TYPE_STRING:
		var sd := 1.0 if p.y > 0.0 else -1.0
		yaw = atan2(lat.x * sd, lat.z * sd)
	else:
		yaw += deg_to_rad(float(e[3]))
	var cb: Node3D = cv._corpse_cad(lv, c0, yaw, String(e[0]), extra)      # floor_point e' gia' nelle coordinate del livello (con to_local, nel livello costruito in anticipo a 20 km, i corpi restavano 20 km piu' in la')
	if cb != null:
		cb.set_meta("story", String(e[4]))
