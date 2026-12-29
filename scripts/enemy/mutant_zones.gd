class_name MutantZones
extends Node
## Zone dei MUTANTI: membri della spedizione americana infettati dai ragni. Qui sono definite tutte le posizioni fuori dalla grotta
## (la grotta, cioe' container e fessura, e' in GrottoEvents). Regole: mai piu' di MAX_ACTIVE mutanti vivi insieme (Android), nessuno nelle zone sicure
## (banchine, stazione principale, sala giochi, mensa), ogni zona si attiva una volta sola quando l'eroe si avvicina; i mutanti nascono fermi (IDLE):
## vista e udito li fanno partire. Prima di nascere ogni gruppo si annuncia con Enemy.announce_incoming() (hook dell'allarme anticipato del drone).
## Zone: DORMITORI (2), SALA DI CONTROLLO DEL PROPULSORE (2), laboratori (1), STANZA DEL LANCIAFIAMME (1, seduto di spalle: si gira quando l'eroe sale le scale).

const MAX_ACTIVE := 3

var cv: Convoy
var zones: Array = []
var _acc := 0.0
var _ready_z := false
var view_zone := ""
var view_t := 0.0
var seat: Dictionary = {}                # mutante seduto del soppalco (stato 0 attesa, 1 conto alla rovescia, 2 si gira, 3 si alza, 4 attivo)
var seat_wait := 4.0
const SEAT_STAND_T := 1.4

static func build(convoy: Convoy) -> MutantZones:
	var m := MutantZones.new()
	m.name = "ZoneMutanti"
	m.cv = convoy
	convoy.add_child(m)
	for a in LaunchArgs.get_user():
		if String(a).begins_with("--mzview="):
			m.view_zone = String(a).substr(9)
	return m

## definizione delle zone: appena i riferimenti (stazione intermedia, sala reattore, ...) esistono
func _define() -> bool:
	if cv.mid_station == null or cv.reactor == null:
		return false
	var dr: Rect2 = cv.track_boxes.get("dorm", Rect2())
	if dr.size.x < 1.0:
		return false
	var ac := dr.position + dr.size * 0.5           # centro degli alloggi (x, z nel riferimento della stazione intermedia)
	zones.clear()
	# DORMITORI: due mutanti nel corridoio centrale fra le file di letti, in fondo alla stanza (a est)
	_zone("dormitori", cv.mid_station, Vector3(ac.x - 5.0, 0.0, ac.y), 11.0,
		[Vector3(ac.x + 2.6, 0.0, ac.y - 1.2), Vector3(ac.x + 5.0, 0.0, ac.y + 1.4)], [250.0, 120.0], "dorm")
	# SALA DI CONTROLLO DEL PROPULSORE: due mutanti negli angoli lontani della sala, nascosti dalla penombra (si spawnano all'anticamera)
	var yf := -10.5 + 0.05
	_zone("propulsore", cv.reactor, Vector3(16.0, yf, 4.0), 8.0,
		[Vector3(27.0, yf, 0.0), Vector3(24.5, yf, 8.6)], [110.0, 20.0], "reactor")
	# altri due, pochi e ben distribuiti: laboratori e galleria di ventilazione
	var lp: Array = cv.room_pts.get("lab", [])
	if lp.size() == 2:
		var lv: Vector3 = lp[1]
		_zone("laboratorio", lp[0], lv + Vector3(0.0, 0.0, -2.0), 9.0, [lv + Vector3(2.0, -0.1, 3.6)], [200.0], "lab")
	# STANZA DEL LANCIAFIAMME: un mutante seduto di spalle sulla sedia del soppalco di controllo dell'areazione
	if cv.vent_root != null:
		seat = {"frame": cv.vent_root, "pos": Vector3(cv.vent_gx - 0.5, 3.2, cv.vent_lz + 11.9), "state": 0, "t": 0.0, "e": null}
	return true

func _zone(nm: String, frame: Node3D, trig: Vector3, radius: float, pts: Array, yaws: Array, tag: String) -> void:
	zones.append({"name": nm, "frame": frame, "trig": trig, "radius": radius, "pts": pts, "yaws": yaws, "spawned": false, "enemies": [], "tag": tag})

func alive_mutants() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and (e.kind == "mutant" or e.kind == "exmember") and e.state != Enemy.S.DEAD and not e.seated and not (e.frozen and e.kind == "mutant"):
			n += 1
	return n

## elenco per il rapporto e per le prove: [nome, quanti]
func summary() -> Array:
	var out: Array = []
	for z in zones:
		out.append([z["name"], (z["pts"] as Array).size()])
	if not seat.is_empty():
		out.append(["lanciafiamme", 1])
	return out

## mutante del lanciafiamme: nasce subito (seduto, immobile, respira), poi segue la sequenza. Non esce dall'atrio dell'areazione (limite: porta verso la galleria).
func _physics_process(delta: float) -> void:
	if seat.is_empty() or cv == null or cv.level == null or cv.level.player == null:
		return
	var fr: Node3D = seat["frame"]
	if not is_instance_valid(fr):
		return
	var pl: Node3D = cv.level.player
	var ev: Variant = seat["e"]
	if typeof(ev) != TYPE_NIL and not is_instance_valid(ev):
		return      # gia ucciso e rimosso: un nodo liberato non si puo assegnare a una variabile tipata
	var e: Enemy = ev
	if e == null:
		var gp := fr.to_global(seat["pos"])
		Enemy.mut_variant = "base2"
		e = cv._spawn("mutant", cv.to_local(gp), false)
		e.global_position = gp
		e.rotation.y = fr.global_transform.basis.get_euler().y + PI      # di spalle alle scale, rivolto alla console
		e.seated = true
		e.frozen = true
		e.collision_mask = 0
		seat["e"] = e
		return
	if e.state == Enemy.S.DEAD:
		return
	if st_woken(e):
		seat["state"] = 4
	var st: int = seat["state"]
	if st < 4:      # prova AH: seduto e alzandosi senza collisioni, la gravita' lo faceva cadere nel vuoto (quota -1500 m in 22 s): resta inchiodato alla sedia
		e.global_position = fr.to_global(seat["pos"])
		e.velocity = Vector3.ZERO
	var lp := fr.to_local(pl.global_position)
	var gp0: Vector3 = seat["pos"]
	match st:
		0:
			var near := Vector2(lp.x - gp0.x, lp.z - gp0.z).length() < 11.0 and lp.z > cv.vent_lz + 3.0 and lp.y > -0.5
			if near and absf(lp.x - cv.vent_gx) < 4.6 and (e.can_see_loose() or lp.y > 1.2):
				seat["state"] = 1
				seat["t"] = randf_range(3.0, 5.0)
				Enemy.announce_incoming(get_tree(), "mutant", e.global_position, float(seat["t"]), 1)
		1:
			seat["t"] = float(seat["t"]) - delta
			if float(seat["t"]) <= 0.0:
				seat["state"] = 2
				seat["t"] = 0.0
				Sfx.play("scratch", -4.0, 0.55)      # la sedia gira
		2:
			seat["t"] = float(seat["t"]) + delta
			var d := pl.global_position - e.global_position
			e.rotation.y = lerp_angle(e.rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 1.6))
			if float(seat["t"]) > 1.9:
				seat["state"] = 3
				seat["t"] = 0.0
				e.seated = false      # il clip "stand" parte da _anim_mutant (stand_t)
				e.stand_t = SEAT_STAND_T
				Sfx.play("growl", -4.0, 0.6)
				Sfx.play("thud", -8.0, 0.8)
		3:
			seat["t"] = float(seat["t"]) + delta
			if float(seat["t"]) >= SEAT_STAND_T:
				seat["state"] = 4
				e.frozen = false
				e.collision_mask = 1
				e.state = Enemy.S.CHASE
				e.last_known = pl.global_position
		4:
			if lp.z < 0.0:
				pass
			var le := fr.to_local(e.global_position)
			if le.z < cv.vent_lz + 3.2:      # limite sensato: non esce dall'atrio dell'areazione
				le.z = cv.vent_lz + 3.2
				e.global_position = fr.to_global(le)
				e.velocity = Vector3.ZERO

func st_woken(e: Enemy) -> bool:      # svegliato da un colpo prima della sequenza
	return int(seat["state"]) < 4 and not e.frozen

func _process(delta: float) -> void:
	if cv == null or cv.level == null or cv.level.player == null:
		return
	_acc += delta
	if _acc < 0.5:
		return
	_acc = 0.0
	if not _ready_z:
		_ready_z = _define()
		return
	var pl: Node3D = cv.level.player
	if view_zone != "":
		_view_step(pl)
	for z in zones:
		if bool(z["spawned"]):
			continue
		var fr: Node3D = z["frame"]
		if not is_instance_valid(fr):
			continue
		if pl.global_position.distance_to(fr.to_global(z["trig"])) > float(z["radius"]):
			continue
		if alive_mutants() + (z["pts"] as Array).size() > MAX_ACTIVE:
			continue      # troppi attivi: la zona aspetta
		_spawn_zone(z, pl)

func _spawn_zone(z: Dictionary, pl: Node3D) -> void:
	z["spawned"] = true
	var fr: Node3D = z["frame"]
	var n: int = (z["pts"] as Array).size()
	Enemy.announce_incoming(get_tree(), "mutant", fr.to_global((z["pts"] as Array)[0]), 3.0, n)
	for i in n:
		var gp := fr.to_global((z["pts"] as Array)[i])
		var vl: Array = {"dorm": ["base1", "base2"], "reactor": ["base2", "base1"], "lab": ["base1"]}.get(String(z["tag"]), [""])
		Enemy.mut_variant = String(vl[i % vl.size()])
		var e := cv._spawn("mutant", cv.to_local(gp), false)
		e.global_position = gp
		e.rotation.y = fr.global_transform.basis.get_euler().y + deg_to_rad(float((z["yaws"] as Array)[i]))
		(z["enemies"] as Array).append(e)

## prova (--mzview=<zona>): porta l'eroe davanti alla zona e fa nascere subito i mutanti (foto)
func _view_step(pl: Node3D) -> void:
	view_t += 0.5
	if view_zone == "seat" and not seat.is_empty() and view_t == 0.5:
		var fr0: Node3D = seat["frame"]
		var p0s: Vector3 = seat["pos"]
		pl.teleport(fr0.to_global(Vector3(cv.vent_gx - 2.6, 0.2, cv.vent_lz + 3.0)), PI, 0.0)
		return
	for z in zones:
		if String(z["name"]) != view_zone and String(z["tag"]) != view_zone:
			continue
		if view_t == 0.5:
			var fr: Node3D = z["frame"]
			var p0: Vector3 = (z["pts"] as Array)[0]
			var back := Vector3(-3.4, 0.0, 0.0)
			if String(z["tag"]) == "vent":
				back = Vector3(4.0, 0.0, 0.0)
			elif String(z["tag"]) == "reactor":
				back = Vector3(-6.0, 0.0, 3.6)
			elif String(z["tag"]) == "lab":
				back = Vector3(0.0, 0.0, -4.5)
			var at := fr.to_global(p0 + back + Vector3(0, 0.15, 0))
			var look := (fr.to_global(p0) - at)
			look.y = 0.0
			pl.teleport(at, atan2(-look.x, -look.z), -0.05)
			if not bool(z["spawned"]):
				_spawn_zone(z, pl)
