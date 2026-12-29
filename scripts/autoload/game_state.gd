extends Node
## Stato di gioco condiviso (autoload "GameState"): salute, armi, munizioni, torcia, maschera,
## indizi, oggetti chiave, punteggio. Logica ricalcata da GameState.kt del progetto libGDX.

signal changed
signal message(text: String)
signal clue_collected(id: String)
signal weapon_changed
signal player_died
signal noise_made(pos: Vector3, loud: float)
signal convoy_event(name: String)
signal read_requested(id: String)

## Le risposte dirette a un'azione del giocatore (USA, tastierino, pulsanti) scavalcano la coda dei messaggi del HUD
var direct_depth := 0
var direct_id := 0      # una per azione: le righe della stessa azione restano nell'ordine di arrivo

func direct(fn: Callable) -> void:
	if direct_depth == 0:
		direct_id += 1
	direct_depth += 1
	fn.call()
	direct_depth -= 1

const MAX_HEALTH := 100
const BATTERY_PER_SEC := 1.0 / 300.0   # 5 minuti di torcia piena (erano 3)
const BATTERY_REFILL := 1.0            # una batteria ricarica per intero (era 0,7)
const FILTER_SECONDS := 60.0           # durata del filtro nel gas pieno
const GAS_DPS := 5.0

enum Weapon { RIFLE, PISTOL, SHOTGUN, DOUBLE, DAGGER, M60, FLAME, SMG, MAGNUM, LAUNCHER, FIFTY }
const WEAPONS := {
	Weapon.RIFLE: {"name": "ev_rifle", "mag": 8, "cooldown": 0.45, "damage": 2, "reload": 1.0, "range": 80.0},
	Weapon.PISTOL: {"name": "ev_pistol", "mag": 12, "cooldown": 0.25, "damage": 1, "reload": 0.8, "range": 60.0},
	Weapon.SHOTGUN: {"name": "ev_shotgun", "mag": 6, "cooldown": 0.85, "damage": 2, "reload": 1.7, "range": 32.0, "pellets": 5},
	Weapon.DOUBLE: {"name": "ev_double", "mag": 2, "cooldown": 0.3, "damage": 2, "reload": 1.8, "range": 26.0, "pellets": 6},
	Weapon.DAGGER: {"name": "ev_dagger", "mag": 1, "cooldown": 0.5, "damage": 3, "reload": 0.0, "range": 2.3},
	Weapon.FLAME: {"name": "ev_flamethrower", "mag": 100, "cooldown": 0.11, "damage": 1, "reload": 3.0, "range": 11.0},      # lanciafiamme: getto di fuoco a cono, il serbatoio si ricarica dai fusti di carburante
	Weapon.M60: {"name": "ev_m60", "mag": 100, "cooldown": 0.085, "damage": 1, "reload": 3.4, "range": 90.0},      # mitragliatrice a nastro
	# Coppia di SMG (submachine gun, nome generico, nessun marchio) usate a due mani. "mag" = somma dei due caricatori (SMG_MAG ciascuno); si spara con entrambe a ogni raffica ("cooldown" = una raffica doppia);
	# munizioni dal calibro della pistola (la scorta "reserve" e' la stessa); la ricarica cambia entrambi i caricatori
	Weapon.SMG: {"name": "Twin SMG", "mag": 60, "cooldown": 0.1, "damage": 1, "reload": 2.2, "range": 70.0},
	# Due revolver .44 a tamburo, uno per mano (6+6); scorta propria "r44"; ogni pressione spara con entrambi
	Weapon.MAGNUM: {"name": "Twin .44 Magnum", "mag": 12, "cooldown": 0.55, "damage": 3, "reload": 3.0, "range": 80.0},
	# Lanciagranate a tamburo (6 granate da 40 mm), scorta propria "grenades"; lo scoppio e' in scripts/player/grenade.gd
	Weapon.LAUNCHER: {"name": "Grenade launcher", "mag": 6, "cooldown": 1.0, "damage": 40, "reload": 3.4, "range": 60.0},
	# Due grosse pistole .50, una per mano (7+7); scorta propria "r50"; ogni pressione spara con entrambe
	Weapon.FIFTY: {"name": ".50 Pistols", "mag": 14, "cooldown": 0.42, "damage": 5, "reload": 2.2, "range": 90.0},
}
const FIFTY_CLIP := 7    # colpi in ciascun caricatore .50
const SMG_MAG := 30      # colpi in ciascun caricatore della SMG
const CYL_MAG := 6       # camere di ciascun tamburo .44
const HERO_LINES := {      # battute dell'eroe: una sola volta per partita ciascuna (testo a schermo; la voce in scripts/ui/hero_lines.gd)
	"mine": "Not a living soul around here... this is really strange. Stay sharp, guys. Let's do a sweep and look for clues.",
	"magnum": "Oh, these are pretty...",
	"dumdum": "Boys, what a bang!",
	"flame": "Today's barbecue day!",
	"grenade": "Let's have some fireworks!",
	"nest": "Damn... so this is where these filthy things are born.",
	"horde": "Guys, we've got company... time for a little target practice!",
	"base": "A military base... this is getting complicated.",
	"base_2": "Could those monsters have come from in here? Let's try to open it.",
	"base_3": "Dust everywhere... looks like nobody has been through here in a long time.",
	"reactor": "Right. There's only one thing to do here: blow it all up and bury this abomination.",
	"reactor_2": "To hell with the company's samples.",
	"reactor_3": "I'm shutting down the reactor cooling... and unleashing the apocalypse.",
}
var hero_said := {}      # battute gia' dette: NON si azzera con reset() (morte e ripresa), solo con una nuova missione; salvata

func hero_line(id: String) -> bool:
	if hero_said.has(id) or health <= 0:
		return false
	hero_said[id] = true
	say(HERO_LINES[id])
	convoy_event.emit("hero_line_" + id)
	return true
const CLUE_IDS := ["clue_01", "clue_02", "clue_03", "clue_04", "clue_05", "clue_06",
	"clue_07", "clue_08", "clue_09", "clue_10", "clue_11", "clue_12", "clue_13", "clue_14", "clue_15", "clue_16", "clue_17", "clue_18", "clue_19"]

var health := MAX_HEALTH
var weapon: int = Weapon.RIFLE
var mags := {Weapon.RIFLE: 8, Weapon.PISTOL: 12, Weapon.SHOTGUN: 0, Weapon.DOUBLE: 0, Weapon.DAGGER: 1, Weapon.M60: 0, Weapon.FLAME: 0, Weapon.SMG: 0, Weapon.MAGNUM: 0, Weapon.LAUNCHER: 0, Weapon.FIFTY: 0}
var has_fifty := false        # Pistole .50
var mag50_l := 0              # mags[FIFTY] = mag50_l + mag50_r
var mag50_r := 0
var r50 := 0
var has_magnum := false
var mag44_l := 0              # colpi nel tamburo del revolver sinistro (mags[MAGNUM] = mag44_l + mag44_r)
var mag44_r := 0
var r44 := 0                  # cartucce .44 di scorta
var has_launcher := false
var grenades := 0             # granate di scorta
var bug_nades := 0            # Granate a mano insetticide
var has_m60 := false
var has_smg := false          # La coppia di SMG e' stata trovata (sala giochi)
var smg_l := 0                # colpi nel caricatore della SMG sinistra (mags[SMG] = smg_l + smg_r)
var smg_r := 0                # colpi nel caricatore della SMG destra
var has_flame := false
var fuel := 0                 # carburante di scorta per il lanciafiamme
var belts := 0                # cartucce a nastro per la M60
var has_shotgun := false
var has_double := false
var has_dagger := false
var shells := 0               # cartucce per il fucile a pompa
var dd_shells := 0            # cartucce COLPI DUM DUM: stesso calibro, per pompa e doppietta
var ammo_sel := 0             # tipo scelto per la prossima ricarica: 0 normale, 1 dum dum (tasto X / pulsante AMMO)
var loaded_dd := {Weapon.SHOTGUN: false, Weapon.DOUBLE: false}      # tipo di cartucce ora in canna
var spent := {Weapon.SHOTGUN: 0, Weapon.DOUBLE: 0}      # bossoli vuoti ancora nelle canne (espulsi alla ricarica)
var shot_dd := false          # vero mentre si risolve un colpo dum dum (letto da Enemy.take_damage)
var rubles := 0               # rubli trovati: servono ai distributori
var reserve := 24
var battery := 1.0
var torch_on := true
var mask_on := true
var filter := 1.0
var gas_level := 0.0
var has_card := false
var generator_on := false
var score := 0
var clues: Array[String] = []
var flags := {}
var tracer_on := false      # tracciante + puntatore laser: spento all'inizio, si acquisisce prendendo la tessera/chiave (add_card); poi pulsante TRACE
var tracer_acquired := true     # il tracciante e' sempre disponibile (spento di default): il pulsante TRACE lo accende e spegne sempre
func load_tracer() -> void:
	tracer_on = false
	drone_offensive = false
	drone_reprog = false
	drone_energy = DRONE_ATK_TIME
	drone_cd = 0.0
	drone_map_open = false
	mapped.clear()
	map_marks.clear()
	map_ver += 1
	tracer_acquired = true
func set_tracer(v: bool) -> void:
	tracer_on = v
var prof := {}              # tempo per fotogramma (microsecondi, media mobile) di alcune funzioni, per le prove di prestazioni
func prof_add(k: String, us: int) -> void:
	prof[k] = lerpf(prof.get(k, 0.0), float(us), 0.05)
var depth_m := 0.0
var air_tox := 0.0          # tossicita' dell'aria 0..1 (indicatore a schermo), aggiornata dal livello
var reloading := false
const DRONE_ATK_TIME := 30.0     # secondi di fuoco del drone
const DRONE_ATK_RECHARGE := 30.0 # secondi di ricarica dopo l'esaurimento
var drone_reprog := false      # drone riprogrammato dal terminale dell'ufficio comunicazioni: rilevamento delle forme di vita piu' ampio
var drone_energy := DRONE_ATK_TIME
var drone_cd := 0.0
func drone_attack_toggle() -> void:
	if drone_offensive:
		drone_offensive = false
		direct(say.bind("MSG_DRONE_OFF_OFF"))
	elif drone_cd > 0.0:
		direct(say.bind("MSG_DRONE_OFF_WAIT", [int(ceil(drone_cd))]))
		Sfx.play("click", -6.0, 0.6)
		return
	else:
		drone_offensive = true
		direct(say.bind("MSG_DRONE_OFF_ON"))
	Sfx.play("click")
func drone_attack_tick(delta: float) -> void:
	if drone_offensive:
		drone_energy -= delta
		if drone_energy <= 0.0:
			drone_energy = 0.0
			drone_offensive = false
			drone_cd = DRONE_ATK_RECHARGE
			say("MSG_DRONE_OFF_EMPTY")
	elif drone_cd > 0.0:
		drone_cd -= delta
		if drone_cd <= 0.0:
			drone_cd = 0.0
			drone_energy = DRONE_ATK_TIME
			say("MSG_DRONE_OFF_READY")
var drone_offensive := false   # modalita' offensiva del drone (pulsante ATTACCO)
var drone_map_open := false    # mappa del complesso aperta (tasto M / pulsante MAPPA)
var convoy_node: Node3D
var mapped := {}               # stanze della mappa ispezionate dal drone: indice in Convoy.MAP_ROOMS -> true
var map_marks: Array = []      # pericoli segnalati: [Vector2 pixel mappa, tipo "air"/"water"/"enemy"]
var map_ver := 0               # cambia quando la mappa cambia (per ridisegnare solo se serve)
        # convoglio corrente (serve alla mappa per posizionare il giocatore)

## inventario delle chiavi: id -> "found" | "used"; mostrato nel diario (voce KEYS)
const KEY_DEFS := [["generator", "Generator service card", "the hoist generator at the bottom of the mine gallery"],      # La chiave del generatore ora e' segnalata come le altre
	["hall2", "KEY_HALL2_NAME", "KEY_HALL2_DOOR"], ["offices", "KEY_OFFICES_NAME", "KEY_OFFICES_DOOR"],
	["labsector", "KEY_LABSECTOR_NAME", "KEY_LABSECTOR_DOOR"], ["datacenter", "KEY_DC_NAME", "KEY_DC_DOOR"], ["reactor", "KEY_REACTOR_NAME", "KEY_REACTOR_DOOR"]]
var keys := {}
func key_found(id: String) -> void:
	if not keys.has(id):
		keys[id] = "found"
		changed.emit()
func key_used(id: String) -> void:
	keys[id] = "used"
	changed.emit()

func reset() -> void:
	keys.clear()
	health = MAX_HEALTH
	calm_t = 0.0
	regen_acc = 0.0
	weapon = Weapon.RIFLE
	tracer_on = false
	mags = {Weapon.RIFLE: 8, Weapon.PISTOL: 12, Weapon.SHOTGUN: 0, Weapon.DOUBLE: 0, Weapon.DAGGER: 1, Weapon.M60: 0, Weapon.FLAME: 0, Weapon.SMG: 0, Weapon.MAGNUM: 0, Weapon.LAUNCHER: 0, Weapon.FIFTY: 0}
	has_fifty = false
	mag50_l = 0
	mag50_r = 0
	r50 = 0
	has_magnum = false
	mag44_l = 0
	mag44_r = 0
	r44 = 0
	has_launcher = false
	grenades = 0
	bug_nades = 0
	has_smg = false
	smg_l = 0
	smg_r = 0
	has_m60 = false
	has_flame = false
	fuel = 0
	belts = 0
	has_shotgun = false
	has_double = false
	has_dagger = false
	shells = 0
	dd_shells = 0
	ammo_sel = 0
	loaded_dd = {Weapon.SHOTGUN: false, Weapon.DOUBLE: false}
	spent = {Weapon.SHOTGUN: 0, Weapon.DOUBLE: 0}
	shot_dd = false
	rubles = 0
	reserve = 24
	battery = 1.0
	torch_on = true
	mask_on = true
	filter = 1.0
	gas_level = 0.0
	has_card = false
	generator_on = false
	score = 0
	clues.clear()
	flags.clear()
	reloading = false
	changed.emit()

func say(key: String, args: Array = []) -> void:
	var t := tr(key)
	if args.size() > 0:
		t = t % args
	message.emit(t)

func mag() -> int:
	return mags[weapon]

func mag_size() -> int:
	return WEAPONS[weapon]["mag"]

func weapon_name() -> String:
	return tr(WEAPONS[weapon]["name"].to_upper())

func uses_shells(w: int = -1) -> bool:
	var ww := weapon if w < 0 else w
	return ww == Weapon.SHOTGUN or ww == Weapon.DOUBLE

## vero se la cartuccia in canna dell'arma in mano e' dum dum
func shot_is_dd() -> bool:
	return uses_shells() and bool(loaded_dd.get(weapon, false))

func use_shot() -> bool:
	if weapon == Weapon.DAGGER:
		return true
	if mags[weapon] <= 0:
		return false
	if weapon == Weapon.SMG:      # chiamata generica: toglie dal caricatore piu' pieno (lo sparo vero e' use_smg_shot, una mano per volta)
		return use_smg_shot(1 if smg_r >= smg_l else 0)
	if weapon == Weapon.MAGNUM:
		return use_magnum_shot(1 if mag44_r >= mag44_l else 0)
	if weapon == Weapon.FIFTY:
		return use_fifty_shot(1 if mag50_r >= mag50_l else 0)
	mags[weapon] -= 1
	if uses_shells():
		spent[weapon] = mini(int(spent[weapon]) + 1, int(WEAPONS[weapon]["mag"]))
	changed.emit()
	return true

## Un colpo dalla SMG di una mano (0 = sinistra, 1 = destra); falso se quel caricatore e' vuoto
func use_smg_shot(hand: int) -> bool:
	if hand == 0:
		if smg_l <= 0:
			return false
		smg_l -= 1
	else:
		if smg_r <= 0:
			return false
		smg_r -= 1
	smg_sync()
	changed.emit()
	return true

func smg_sync() -> void:
	mags[Weapon.SMG] = smg_l + smg_r

## Un colpo dal revolver di una mano (0 = sinistra, 1 = destra)
func use_magnum_shot(hand: int) -> bool:
	if hand == 0:
		if mag44_l <= 0:
			return false
		mag44_l -= 1
	else:
		if mag44_r <= 0:
			return false
		mag44_r -= 1
	magnum_sync()
	changed.emit()
	return true

func magnum_sync() -> void:
	mags[Weapon.MAGNUM] = mag44_l + mag44_r

func add_44(n: int) -> void:
	r44 += n
	score += 10
	say("You found %d rounds of .44 Magnum.", [n])
	changed.emit()

## Un colpo dalla pistola .50 di una mano (0 = sinistra, 1 = destra)
func use_fifty_shot(hand: int) -> bool:
	if hand == 0:
		if mag50_l <= 0:
			return false
		mag50_l -= 1
	else:
		if mag50_r <= 0:
			return false
		mag50_r -= 1
	fifty_sync()
	changed.emit()
	return true

func fifty_sync() -> void:
	mags[Weapon.FIFTY] = mag50_l + mag50_r

func add_50(n: int) -> void:
	r50 += n
	score += 10
	say("You found %d rounds of .50 pistol ammo.", [n])
	changed.emit()

func add_grenades(n: int) -> void:
	grenades += n
	score += 10
	say("You found %d grenades for the launcher.", [n])
	changed.emit()

func add_bug_nades(n: int) -> void:
	bug_nades += n
	score += 10
	say("You found %d insecticide grenades. Press GAS to throw one: the red gas kills small spiders.", [n])
	changed.emit()

func reserve_now() -> int:
	if weapon == Weapon.DAGGER:
		return 0
	if weapon == Weapon.M60:
		return belts
	if weapon == Weapon.FLAME:
		return fuel
	if weapon == Weapon.MAGNUM:
		return r44
	if weapon == Weapon.FIFTY:
		return r50
	if weapon == Weapon.LAUNCHER:
		return grenades
	if uses_shells():
		if ammo_sel == 1 and dd_shells <= 0 and not (mag() > 0 and bool(loaded_dd[weapon])):
			ammo_sel = 0      # scorta dum dum finita: si torna alle cartucce normali
		return dd_shells if ammo_sel == 1 else shells
	return reserve

## la ricarica serve (e si puo' fare): caricatore non pieno, oppure tipo di cartuccia da cambiare, e scorta del tipo scelto non vuota
func can_reload() -> bool:
	if reserve_now() <= 0:
		return false
	if uses_shells() and mag() > 0 and bool(loaded_dd[weapon]) != (ammo_sel == 1):
		return true
	return mag() < mag_size()

## piano della ricarica: quanti bossoli/cartucce escono dalle canne (espulsi) e quante nuove ne entrano; non cambia lo stato
func reload_plan() -> Dictionary:
	var kept := mag()
	var eject := int(spent.get(weapon, 0)) if uses_shells() else 0
	if uses_shells() and kept > 0 and bool(loaded_dd[weapon]) != (ammo_sel == 1):
		eject += kept      # cartucce vive di tipo diverso: tornano nella scorta, escono dalle canne
		kept = 0
	var n := mini(mag_size() - kept, reserve_now())
	return {"eject": eject, "load": maxi(n, 0), "dd": ammo_sel == 1}

func do_reload() -> int:
	if uses_shells():
		var want_dd := ammo_sel == 1
		if mag() > 0 and bool(loaded_dd[weapon]) != want_dd:      # cambio di tipo: le cartucce vive tornano nella loro scorta
			if bool(loaded_dd[weapon]):
				dd_shells += mag()
			else:
				shells += mag()
			mags[weapon] = 0
		spent[weapon] = 0
		var m := mini(mag_size() - mag(), reserve_now())
		if m <= 0:
			changed.emit()
			return 0
		mags[weapon] += m
		loaded_dd[weapon] = want_dd
		if want_dd:
			dd_shells -= m
		else:
			shells -= m
		changed.emit()
		return m
	if weapon == Weapon.SMG:      # Entrambi i caricatori tornano pieni (a turno uno e l'altro), dalla scorta del calibro della pistola
		var got := 0
		while reserve > 0 and (smg_l < SMG_MAG or smg_r < SMG_MAG):
			if smg_l < SMG_MAG and (smg_l <= smg_r or smg_r >= SMG_MAG):
				smg_l += 1
			else:
				smg_r += 1
			reserve -= 1
			got += 1
		smg_sync()
		changed.emit()
		return got
	if weapon == Weapon.MAGNUM:      # entrambi i tamburi si riempiono, un colpo per volta a turno, dalla scorta .44
		var got44 := 0
		while r44 > 0 and (mag44_l < CYL_MAG or mag44_r < CYL_MAG):
			if mag44_l < CYL_MAG and (mag44_l <= mag44_r or mag44_r >= CYL_MAG):
				mag44_l += 1
			else:
				mag44_r += 1
			r44 -= 1
			got44 += 1
		magnum_sync()
		changed.emit()
		return got44
	if weapon == Weapon.FIFTY:      # Due caricatori nuovi, riempiti a turno dalla scorta .50
		var got50 := 0
		while r50 > 0 and (mag50_l < FIFTY_CLIP or mag50_r < FIFTY_CLIP):
			if mag50_l < FIFTY_CLIP and (mag50_l <= mag50_r or mag50_r >= FIFTY_CLIP):
				mag50_l += 1
			else:
				mag50_r += 1
			r50 -= 1
			got50 += 1
		fifty_sync()
		changed.emit()
		return got50
	var n := mini(mag_size() - mag(), reserve_now())
	if n <= 0:
		return 0
	mags[weapon] += n
	if weapon == Weapon.LAUNCHER:
		grenades -= n
	elif weapon == Weapon.FLAME:
		fuel -= n
	elif weapon == Weapon.M60:
		belts -= n
	else:
		reserve -= n
	changed.emit()
	return n

## sceglie normale / dum dum per la prossima ricarica (solo pompa e doppietta); torna vero se cambia
func cycle_ammo() -> bool:
	if not uses_shells():
		return false
	var nx := 1 - ammo_sel
	if nx == 1 and dd_shells <= 0 and not (mag() > 0 and bool(loaded_dd[weapon])):
		direct(say.bind("No dum dum rounds in stock."))
		return false
	ammo_sel = nx
	direct(say.bind("Dum dum rounds selected: they are used at the next reload." if nx == 1 else "Standard shells selected: they are used at the next reload."))
	changed.emit()
	return true

## munizioni dum dum raccolte (scatola nell'ufficio): torna nella scorta
func add_dd(n: int) -> void:
	dd_shells += n
	score += 25
	flags["dd_found"] = true
	say("You found %d dum dum shells. Hollow-point rounds: they blow spiders apart and kill mutants in one hit.", [n])
	changed.emit()

func switch_weapon() -> void:
	var order: Array = [Weapon.RIFLE, Weapon.PISTOL]
	if has_shotgun:
		order.append(Weapon.SHOTGUN)
	if has_double:
		order.append(Weapon.DOUBLE)
	if has_m60:
		order.append(Weapon.M60)
	if has_flame:
		order.append(Weapon.FLAME)
	if has_smg:
		order.append(Weapon.SMG)      # la coppia di SMG e' un'arma a se' nel selettore
	if has_magnum:
		order.append(Weapon.MAGNUM)
	if has_fifty:
		order.append(Weapon.FIFTY)
	if has_launcher:
		order.append(Weapon.LAUNCHER)
	if has_dagger:
		order.append(Weapon.DAGGER)
	var k := order.find(weapon)
	weapon = order[(k + 1) % order.size()]
	reloading = false
	weapon_changed.emit()
	changed.emit()
	say("EV_WEAPON_NOW", [weapon_name()])

func add_fuel(n: int) -> void:
	fuel += n
	score += 10
	say("MSG_FUEL_FOUND", [n])
	changed.emit()

func add_belts(n: int) -> void:
	belts += n
	score += 10
	say("MSG_BELT_FOUND", [n])
	changed.emit()

func add_shells(n: int) -> void:
	shells += n
	score += 10
	changed.emit()

func add_rubles(n: int) -> void:
	rubles += n
	changed.emit()

func spend_rubles(n: int) -> bool:
	if rubles < n:
		return false
	rubles -= n
	changed.emit()
	return true

func add_ammo(n: int) -> void:
	reserve += n
	score += 10
	say("MSG_AMMO", [n])
	changed.emit()

func add_health(n: int) -> void:
	health = mini(MAX_HEALTH, health + n)
	score += 10
	say("MSG_MEDKIT")
	changed.emit()

func add_battery(f: float) -> void:
	battery = clampf(battery + f, 0.0, 1.0)
	score += 10
	say("MSG_BATTERY")
	changed.emit()

func add_filter(f: float) -> void:
	filter = clampf(filter + f, 0.0, 1.0)
	score += 10
	say("MSG_FILTER")
	changed.emit()

func add_card() -> void:
	has_card = true
	score += 25
	key_found("generator")
	say("Generator service card taken. It starts the hoist generator at the bottom of the mine gallery.")
	Objectives.news("KEY FOUND: GENERATOR SERVICE CARD")
	if not flags.has("tracer_msg"):
		flags["tracer_msg"] = true
		get_tree().create_timer(2.5).timeout.connect(func(): say("MSG_DRONE_TRACER"))
	changed.emit()

func add_clue(id: String) -> bool:
	if id in clues:
		return false
	clues.append(id)
	score += 50
	clue_collected.emit(id)
	changed.emit()
	return true

func toggle_torch() -> void:
	if battery > 0.0:
		if Secrets.cycle_torch():          # con la torcia UV: bianca -> ultravioletta -> spenta
			return
		torch_on = not torch_on
		changed.emit()

var god := false

func hurt(n: int) -> void:
	if god or health <= 0:      # da morto niente secondo player_died (altrimenti main azzerava lo stato sotto la schermata di fine)
		return
	health = maxi(0, health - n)
	if n > 0:
		disturb()
	changed.emit()
	if health == 0:
		player_died.emit()

## se l'eroe non partecipa a scontri recupera a poco a poco energia vitale
const REGEN_DELAY := 8.0      # secondi senza sparare, colpire o prendere danni
const REGEN_RATE := 1.0       # punti di salute al secondo
const REGEN_MAX_TOX := 0.4     # aria tossica (stessa soglia del "!" nel pannello): niente recupero
const REGEN_RANGE := 14.0     # un nemico che insegue o attacca entro questa distanza ferma il recupero
var calm_t := 0.0
var regen_acc := 0.0

## colpo sparato o dato, o danno preso: il conto della calma ricomincia
func disturb() -> void:
	calm_t = 0.0
	regen_acc = 0.0

func _threat_near() -> bool:
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return false
	for e in get_tree().get_nodes_in_group("enemies"):
		var s: Variant = e.get("state")
		if e is Enemy and (s == Enemy.S.CHASE or s == Enemy.S.ATTACK) and (e as Node3D).is_visible_in_tree() and (e as Node3D).global_position.distance_to(pl.global_position) < REGEN_RANGE:
			return true
	return false

func regen(dt: float) -> void:
	var toxic := gas_level > 0.02 or air_tox > REGEN_MAX_TOX
	if health <= 0 or health >= MAX_HEALTH or toxic:
		regen_acc = 0.0
		if toxic:
			calm_t = 0.0
		return
	calm_t += dt
	if calm_t < REGEN_DELAY:
		return
	regen_acc += dt * REGEN_RATE
	if regen_acc >= 1.0:
		if _threat_near():
			disturb()
			return
		var n := int(regen_acc)
		regen_acc -= n
		health = mini(MAX_HEALTH, health + n)

## Respirazione nell'aria contaminata: con maschera e filtro si consuma il filtro, altrimenti danno.
func breathe(conc: float, dt: float) -> void:
	gas_level = conc
	if conc <= 0.02:
		return
	if mask_on and filter > 0.0:
		filter = maxf(0.0, filter - conc * dt / FILTER_SECONDS)
	else:
		hurt(int(conc * GAS_DPS * dt + randf()))

func tick(dt: float) -> void:
	regen(dt)
	if torch_on:
		battery = maxf(0.0, battery - BATTERY_PER_SEC * dt)
		if battery == 0.0:
			torch_on = false
			say("EV_BATTERY_LOW")
	changed.emit()
