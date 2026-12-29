extends Node
## Minacce nella base: INSEGUITORI (mutanti della spedizione entrati dal portone, rari, alle spalle, con rumore e ringhi: sala 1 e
## corridoio dei laboratori, mai nella sala del propulsore) e SENTINELLE RUSSE (laboratorio, galleria di ventilazione, data center).
## I mutanti fissi della galleria/convoglio sono in GrottoEvents e MutantZones. Regola porte: nessuno nasce, pattuglia o resta fermo davanti a una porta.
## Prove: --btview=<nome zona> (foto), --btprobe (spazio libero dei punti e distanza dalle porte).

const Sentinel := preload("res://scripts/enemy/sentinel.gd")
const Spitter := preload("res://scripts/enemy/spitter.gd")      # Ragni nuovi
const SpiderRig := preload("res://scripts/enemy/spider_rig.gd")
const Cocoon := preload("res://scripts/enemy/cocoon.gd")
const DOOR_CLEAR := 1.6      # distanza minima (in piano) dal centro di una porta per nascita e ronda
const DOOR_PUSH := 1.0       # un nemico fermo piu' vicino di cosi' si sposta

var cv: Convoy
var zones: Array = []
var view_zone := ""
var view_t := 0.0
var probe := false
var auto := true            # nascita automatica quando l'eroe si avvicina (spenta nel selftest, che la prova a parte)
var _acc := 0.0
var _ready_z := false

static func build(convoy: Convoy) -> Node:
	var m: Node = load("res://scripts/enemy/base_threats.gd").new()
	m.name = "MinacceBase"
	m.set("cv", convoy)
	convoy.add_child(m)
	for a in LaunchArgs.get_user():
		if String(a).begins_with("--btview="):
			m.set("view_zone", String(a).substr(9))
		elif String(a) == "--btprobe":
			m.set("probe", true)
	if LaunchArgs.get_user().has("--selftest"):
		m.set("auto", false)
	return m

## centri di tutte le porte del convoglio e della base (varchi nei muri, porte a vetri, porte stagne)
static func door_points(c: Convoy) -> Array:
	var out: Array = []
	for e in c.door_log:
		if is_instance_valid(e[0]):
			out.append((e[0] as Node3D).to_global(Vector3(float(e[1]), 0.0, float(e[2]))))
	for list in [c.gl_doors, c.en_doors]:
		for r in list:
			if is_instance_valid(r[0]):
				out.append((r[0] as Node3D).global_position)
	for lf in c.get_tree().get_nodes_in_group(DoorSolid.GROUP):      # ogni anta registrata (portone, saracinesche, porte a battente...)
		out.append((lf as Node3D).to_global((lf as Node3D).get_meta("aa_door")["center"]))
	if c.reactor != null:      # porta a vetri del reattore: varco largo, le ante aperte sono scorse di lato
		for z in [2.6, 4.0, 5.4]:
			out.append(c.reactor.to_global(Vector3(c.reactor.X_GLASS, c.reactor.YF, z)))
	return out

## [distanza in piano dalla porta piu' vicina sullo stesso piano, posizione della porta]
static func nearest_door(c: Convoy, p: Vector3) -> Array:
	var best := 1e9
	var at := Vector3.ZERO
	for d in door_points(c):
		if absf((d as Vector3).y - p.y) > 2.0:
			continue
		var f := Vector2(p.x - (d as Vector3).x, p.z - (d as Vector3).z).length()
		if f < best:
			best = f
			at = d
	return [best, at]

func _define() -> bool:
	if cv.mid_station == null or cv.reactor == null or cv.vent_root == null:
		return false
	for k in ["hall1", "lab", "ventgal", "dc"]:
		if not cv.room_pts.has(k):
			return false
	zones.clear()
	# INSEGUITORI: compaiono alle spalle quando l'eroe e' avanti nella stanza
	_zone("inseguitore_sala1", "chaser", "hall1", Vector3(0.0, 0.0, -8.0), 5.0, [Vector3(-1.2, 0.0, 3.6)])
	_zone("inseguitore_laboratori", "chaser", "lab", Vector3(0.0, 0.0, 0.0), 4.5, [Vector3(0.0, 0.0, 8.0)])
	# SENTINELLE: due estremi della ronda (nessuna nella sala del reattore: li' l'eroe e' chiuso dentro con ragni e conto alla rovescia)
	_zone("sentinella_laboratorio", "sentinel", "lab", Vector3(0.0, 0.0, 0.0), 10.0, [Vector3(0.6, 0.0, 0.9), Vector3(0.6, 0.0, -2.6)])
	_zone("sentinella_ventilazione", "sentinel", "ventgal", Vector3(-4.0, 0.0, 0.0), 11.0, [Vector3(-5.0, 0.0, 0.0), Vector3(-11.0, 0.0, 0.0)])
	_zone("sentinella_datacenter", "sentinel", "dc", Vector3(4.0, 0.0, 0.0), 8.0, [Vector3(3.0, 0.0, 0.0), Vector3(8.0, 0.0, 0.0)])
	# RAGNI. Il punto e' quello desiderato: gpt lo sposta nel posto libero e lontano dalle porte piu' vicino.
	# soffitto: galleria di ventilazione e corridoio dei laboratori (i tre del nido e i tre del condotto sono in reactor.gd)
	_spider_zone("soffitto_galleria_1", "ceiling", "ventgal", Vector3(-1.0, 0.0, 0.0), 14.0, Vector3(-1.0, 0.0, 0.0))
	_spider_zone("soffitto_galleria_2", "ceiling", "ventgal", Vector3(-6.0, 0.0, 0.0), 14.0, Vector3(-6.0, 0.0, 0.0))
	_spider_zone("soffitto_corridoio", "ceiling", "labcorr", Vector3(0.0, 0.0, -4.0), 12.0, Vector3(0.0, 0.0, -4.0))
	_spider_zone("sputatore_corridoio", "spitter", "labcorr", Vector3(0.0, 0.0, 0.0), 6.0, Vector3(0.8, 0.0, -7.0))
	_spider_zone("sputatore_quadri", "spitter", "quadri", Vector3(0.0, 0.0, 0.0), 6.0, Vector3(0.0, 0.0, -5.0))
	_spider_zone("bozzolo_laboratorio", "cocoon", "lab", Vector3(0.0, 0.0, 0.0), 14.0, Vector3(-4.0, 0.0, -3.0))
	_spider_zone("bozzolo_corridoio", "cocoon", "labcorr", Vector3(0.0, 0.0, -6.0), 14.0, Vector3(-1.2, 0.0, -10.0))
	_spider_zone("cacciatore_laboratori", "hunter", "lab", Vector3(0.0, 0.0, -2.0), 5.0, Vector3(1.0, 0.0, -8.0))
	_spider_zone("cacciatore_discesa", "hunter", "officina", Vector3(0.0, 0.0, 0.0), 6.0, Vector3(0.0, 0.0, 5.0))
	return true

func _spider_zone(nm: String, type: String, room: String, trig: Vector3, radius: float, at: Vector3) -> void:
	if not cv.room_pts.has(room):
		return
	_zone(nm, type, room, trig, radius, [at])
	zones[-1]["snap"] = true

## posto libero (pavimento sotto, a DOOR_CLEAR dalle porte, raggiungibile dal punto stanza senza muri) piu' vicino al punto voluto
func _snap_point(z: Dictionary) -> void:
	z.erase("snap")
	var fr: Node3D = z["frame"]
	var want: Vector3 = (z["pts"] as Array)[0]
	var from: Vector3 = fr.to_global(cv.room_pts[z["room"]][1]) + Vector3(0, 1.0, 0)
	var doors := door_points(cv)
	var space := cv.get_world_3d().direct_space_state
	for ring in 25:
		for k in maxi(1, ring * 6):
			var a := TAU * float(k) / float(maxi(1, ring * 6))
			var lp := want + Vector3(cos(a), 0.0, sin(a)) * 0.35 * float(ring)
			var p := fr.to_global(lp)
			var near := false
			for d in doors:
				if absf((d as Vector3).y - p.y) <= 2.0 and Vector2(p.x - (d as Vector3).x, p.z - (d as Vector3).z).length() < DOOR_CLEAR + 0.05:
					near = true
					break
			if near or not space_free(p):
				continue
			var down := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p + Vector3(0, -0.5, 0), 1)
			if space.intersect_ray(down).is_empty():
				continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, p + Vector3(0, 0.8, 0), 1)).is_empty():
				continue
			if z["type"] == "cocoon" or z["type"] == "hunter":      # davanti il pavimento deve essere sgombro (niente scrivanie): ragnetti e cacciatore vanno dritti sull'eroe
				var dir := from - p
				dir.y = 0.0
				dir = dir.limit_length(2.2)
				var low := p + Vector3(0, 0.12, 0)
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(low, low + dir, 1)).is_empty() or not space_free(p + dir * 0.5) or not space_free(p + dir):
					continue
			(z["pts"] as Array)[0] = lp
			return
	print("BT: nessun posto libero per ", z["name"])

## punti = scostamenti dal punto stanza `room` di convoy.room_pts, nel riferimento della stanza
func _zone(nm: String, type: String, room: String, trig: Vector3, radius: float, pts: Array) -> void:
	var frame: Node3D = cv.room_pts[room][0]
	var base: Vector3 = cv.room_pts[room][1]
	var abs_pts: Array = []
	for p in pts:
		abs_pts.append(base + (p as Vector3))
	zones.append({"name": nm, "type": type, "room": room, "frame": frame, "trig": base + trig, "radius": radius, "pts": abs_pts, "spawned": false, "enemy": null})

func zone(nm: String) -> Dictionary:
	if not _ready_z:
		_ready_z = _define()
	for z in zones:
		if z["name"] == nm:
			return z
	return {}

## punto di zona in coordinate globali
func gpt(z: Dictionary, i: int) -> Vector3:
	if z.has("snap"):
		_snap_point(z)
	return (z["frame"] as Node3D).to_global((z["pts"] as Array)[i])

func spawn(z: Dictionary, pl: Node3D) -> Enemy:
	z["spawned"] = true
	var at := gpt(z, 0)
	var e: Enemy
	if z["type"] == "cocoon":
		var c: StaticBody3D = Cocoon.create(cv, pl)
		cv.level.add_child(c)
		c.global_position = at
		z["node"] = c
		return null
	if z["type"] == "ceiling":
		z["node"] = _ceiling_spider(at)
		return null
	if z["type"] == "spitter" or z["type"] == "hunter":
		Enemy.announce_incoming(get_tree(), "spider", at, 1.5, 1)
		e = Spitter.create(cv, pl) if z["type"] == "spitter" else SpiderRig.hunter(cv, pl)
		cv.level.add_child(e)
		e.global_position = at
		cv.enemies.append(e)
		Sfx.play("skitter", -6.0, 0.8)
	elif z["type"] == "sentinel":
		e = Sentinel.create(cv, pl, at, gpt(z, 1))
		cv.level.add_child(e)
		e.global_position = at
		cv.enemies.append(e)
	else:
		Enemy.announce_incoming(get_tree(), "mutant", at, 2.0, 1)
		Enemy.mut_variant = ["cave3", "cave2"][zones.find(z) % 2]
		e = cv._spawn("mutant", cv.to_local(at), true)
		e.global_position = at
		Sfx.play("thud", -6.0, 0.6)
		Sfx.play("growl", -1.0, 0.65)
	var d := pl.global_position - at
	e.rotation.y = atan2(-d.x, -d.z)
	z["enemy"] = e
	return e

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
	if probe:
		probe = false
		for z in zones:
			for i in (z["pts"] as Array).size():
				print("BTPROBE ", z["name"], " ", i, " porta ", "%.2f" % float(nearest_door(cv, gpt(z, i))[0]), " libero ", space_free(gpt(z, i)), " ", gpt(z, i))
			if (z["pts"] as Array).size() == 2:      # tratti liberi vicini, per scegliere la ronda (riferimento della stanza)
				for dz in range(-7, 8):
					var row := ""
					for dx in range(-8, 9):
						var lp: Vector3 = (z["pts"] as Array)[0] + Vector3(float(dx) * 0.5, 0.0, float(dz) * 0.5)
						row += "." if space_free((z["frame"] as Node3D).to_global(lp)) else "#"
					print("BTGRID ", z["name"], " dz ", float(dz) * 0.5, " ", row)
	if view_zone != "":
		_view_step(pl)
	clear_doors()
	if not auto:
		return
	for z in zones:
		if bool(z["spawned"]):
			continue
		if (z["type"] == "spitter" or z["type"] == "hunter") and cv._live() >= Cocoon.MAX_LIVE:
			continue
		var tg: Vector3 = (z["frame"] as Node3D).to_global(z["trig"])
		if absf(pl.global_position.y - tg.y) > 2.0 or pl.global_position.distance_to(tg) > float(z["radius"]):
			continue
		if z["type"] == "sentinel" and not ResourceLoader.exists(Sentinel.PATH):
			continue      # modello non ancora importato: meglio nessuna sentinella che una senza corpo
		if z["type"] == "chaser" and cv.mutants.alive_mutants() >= MutantZones.MAX_ACTIVE:
			continue
		spawn(z, pl)

## ragno del soffitto (ClimbSpider che attacca) con i valori della riga "ceiling"
func _ceiling_spider(at: Vector3) -> ClimbSpider:
	var st := Enemy.stats("ceiling")
	var sp := ClimbSpider.make(0.2)
	sp.want_speed = 0.1
	sp.attacker = true
	sp.bite_dmg = int(st["dmg"])
	sp.trigger_dist = float(st["range"])
	cv.level.add_child(sp)
	sp.global_position = at + Vector3(0, 1.0, 0)
	if not sp.snap(Vector3.UP, 6.0):
		sp.queue_free()
		print("BT: nessun soffitto sopra ", at)
		return null
	# soffitti alti: si lascia cadere comunque quando l'eroe gli passa sotto
	sp.trigger_dist = maxf(sp.trigger_dist, sp.global_position.y - at.y - 1.1 + 1.5)
	return sp

## la capsula di un nemico ci sta (pavimento escluso)
func space_free(p: Vector3) -> bool:
	var sh := CapsuleShape3D.new()
	sh.radius = 0.36
	sh.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.85, 0))
	q.collision_mask = 1
	for h in cv.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var c: Object = h["collider"]
		if not (c is Enemy) and c != cv.level.player:
			return false
	return true

## un mutante o una sentinella che si ferma davanti a una porta si sposta di lato rispetto al vano (SEARCH verso un punto a DOOR_CLEAR + 0,4 m)
func clear_doors() -> void:
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e == null or e.kind == "spider" or e.kind == "rat" or e.kind == "spitter" or e.kind == "hunter" or e.state != Enemy.S.IDLE or e.frozen or e.seated or e.emerging:
			continue
		var nd := nearest_door(cv, e.global_position)
		if float(nd[0]) >= DOOR_PUSH:
			continue
		var away: Vector3 = e.global_position - (nd[1] as Vector3)
		away.y = 0.0
		if away.length() < 0.05:
			away = e.global_transform.basis.z
		e.last_known = (nd[1] as Vector3) + away.normalized() * (DOOR_CLEAR + 0.4)
		e.last_known.y = e.global_position.y
		if e.kind != "sentinel":      # la sentinella torna gia' da sola alla ronda
			e.state = Enemy.S.SEARCH

## prova (--btview=<zona>): porta l'eroe davanti alla zona e fa nascere subito il nemico (foto)
func _view_step(pl: Node3D) -> void:
	view_t += 0.5
	Dog999.no_fire = true      # in foto il cane non deve abbattere il soggetto
	if view_t != 1.0:
		return
	var z := zone(view_zone)
	if z.is_empty():
		return
	var p0 := gpt(z, 0)
	var back: Vector3 = (z["frame"] as Node3D).to_global(z["trig"]) - p0
	back.y = 0.0
	if back.length() < 0.5:
		back = Vector3(3.0, 0.0, 0.0)
	var at := p0 + back.normalized() * 3.2
	var look := p0 - at
	pl.teleport(at + Vector3(0, 0.15, 0), atan2(-look.x, -look.z), 0.5 if z["type"] == "ceiling" else (-0.25 if z["type"] in ["cocoon", "spitter", "hunter"] else -0.08))
	if not bool(z["spawned"]):
		var e := spawn(z, pl)
		if e != null and z["type"] in ["spitter", "hunter"]:      # foto: fermo, di tre quarti
			e.set_physics_process(false)
			e.global_position.y -= 0.13
			e.rotation.y += 0.7
