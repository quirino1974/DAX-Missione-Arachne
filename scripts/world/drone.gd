class_name Drone
extends Node3D
## Drone compagno minuscolo: segue il giocatore sopra la spalla destra, oscilla, ha un LED che lampeggia e informa su forme di vita e minacce.

enum S { ESCORT, AHEAD, INSPECT, REPORT, RETURN, OFFENSIVE, PATROL }
var state := S.ESCORT
var state_t := 0.0
var target: Node3D
var t := 0.0
var led: MeshInstance3D
var rotors: Array = []
var chirp_t := 0.0
var sortie: Array = []         # [[posizione globale, chiave messaggio o ""]]: tappe del sopralluogo davanti all'eroe
var findings: Array = []       # messaggi raccolti in ispezione, da riferire
var warned := {}               # chiave avviso -> tempo dell'ultimo annuncio (evita ripetizioni)
var fire_cd := 0.0
var beam: MeshInstance3D
var beam_t := 0.0
var stuck_t := 0.0
var last_pos := Vector3.ZERO
var next_sortie_t := 14.0
var sortie_from := Vector3.ZERO     # posizione dell'eroe all'ultimo sopralluogo
var no_target_t := 0.0
var visited: Dictionary = {}        # celle (8 m) in cui l'eroe e' gia' stato: il sopralluogo si fa solo in aree inesplorate
var transitions: Array = []         # registro delle transizioni (per i test)
const SIDE := Vector3(0.75, 0.0, 0.0)
var drone_name := "Moschito"        # nome nei sottotitoli (il secondo drone ha un nome diverso)
var disabled := false               # drone disattivato: niente allarmi ne' perlustrazione
var alerter: HostileAlert           # allarme anticipato
var alert_t := 0.0                  # secondi residui della luce di allarme
var alert_dir := Vector3.ZERO       # punto del mondo verso cui punta la luce
var alert_spot: SpotLight3D
## posto accanto all'eroe (il secondo drone, sta dall'altro lato e a distanze diverse)
var esc_side := 0.75               # + destra, - sinistra
var esc_fwd := 0.45
var esc_h := 1.95
var model_tag := ""                # "" = Moschito, "2" = secondo drone (modelli drone2_*)
## protezione e perlustrazione
var patrol_pts: Array = []
var patrol_i := 0
var patrol_dwell := 0.0
var patrol_t := 18.0
var patrol_origin := Vector3.ZERO
var patrol_seen := {}
var patrol_log: Array = []         # per i test: {pts, raggio_max, fine}
var patrol_rmax := 0.0
var patrol_said_t := -100.0
var guarding := false
var guard_foe: Enemy
var guard_n := 0                   # quante volte si e' messo a difendere l'eroe
var lure_t := 0.0
var lure_n := 0

func _set_state(ns: int) -> void:
	if ns == state:
		return
	transitions.append([state, ns])
	if transitions.size() > 64:
		transitions.pop_front()
	state = ns
	state_t = 0.0
	stuck_t = 0.0
	if ns == S.REPORT and Sfx.streams.has("drone_report"):
		Sfx.play("drone_report", -12.0 + Sfx.COMPANION_DB)
	elif ns == S.OFFENSIVE and Sfx.streams.has("drone_alert"):
		Sfx.play("drone_alert", -12.0 + Sfx.COMPANION_DB)

## sopralluogo: il drone va avanti alle tappe, ispeziona, riferisce e poi torna al fianco dell'eroe
func begin_sortie(points: Array) -> void:
	sortie = points.duplicate()
	findings.clear()
	if sortie.is_empty():
		return
	if target != null:
		sortie_from = target.global_position
	boost_t = 1.2
	if Sfx.streams.has("drone_ping"):
		Sfx.play("drone_ping", -14.0 + Sfx.COMPANION_DB)
	_set_state(S.AHEAD)

func scout_run(points: Array) -> void:      # compatibilita' con il convoglio
	begin_sortie(points)

## dopo morte, riavvio o salto di ambiente: annulla tutto e torna al fianco
func reset_state() -> void:
	lift = 0.0                     # atterraggio alla morte/riavvio: ridecolla dopo un attimo
	lift_goal = 0.0
	takeoff_t = 2.2
	sortie.clear()
	findings.clear()
	no_target_t = 0.0
	next_sortie_t = 14.0
	_set_state(S.ESCORT)
	if is_instance_valid(target):
		global_position = _escort_goal()
		if target != null:
			sortie_from = target.global_position

## segna sulla mappa la stanza in cui si trova il drone (la mappa si riempie con cio' che il drone attraversa e ispeziona)
func _map_update() -> void:
	var cv: Node3D = GameState.convoy_node
	if cv == null or not is_instance_valid(cv):
		return
	var px := Convoy.map_px_of(cv.to_local(global_position))
	for i in Convoy.MAP_ROOMS.size():
		var r: Array = Convoy.MAP_ROOMS[i]
		if px.x >= float(r[1]) - 6.0 and px.x <= float(r[1]) + float(r[3]) + 6.0 and px.y >= float(r[2]) - 6.0 and px.y <= float(r[2]) + float(r[4]) + 6.0:
			if not GameState.mapped.has(i):
				GameState.mapped[i] = true
				GameState.map_ver += 1

func _map_mark(kind: String) -> void:
	var cv: Node3D = GameState.convoy_node
	if cv == null or not is_instance_valid(cv):
		return
	var px := Convoy.map_px_of(cv.to_local(global_position))
	for m in GameState.map_marks:
		if (m[0] as Vector2).distance_to(px) < 14.0 and m[1] == kind:
			return
	GameState.map_marks.append([px, kind])
	GameState.map_ver += 1

func busy() -> bool:
	return state == S.AHEAD or state == S.INSPECT or state == S.REPORT or state == S.PATROL

const PI_DIR := "res://assets/models/pista_i/"
const ROTOR_Y := 0.022
var rig: Node3D                      # tutto il modello: inclinazione, beccheggio, oscillazioni (il nodo radice segue l'eroe come prima)
var leds: Array = []                 # [materiale, colore base] dei led di stato
var rec_led: StandardMaterial3D
var spool := 0.0                     # giri dei rotori 0..1 (decollo e atterraggio)
var lift := 0.0                      # quota relativa del modello 0 = a terra, 1 = in volo
var lift_goal := 1.0
var dmg_t := 0.0
var prev_pos := Vector3.ZERO
var vel_s := Vector3.ZERO            # velocita' liscia (per l'inclinazione in avanzamento)
var snd: AudioStreamPlayer3D
var hq := true
var takeoff_t := 0.0                 # attesa prima di ridecollare dopo un atterraggio forzato
var boost_t := 0.0                   # spinta dei rotori all'inizio di un sopralluogo
var hp_seen := -1
var dmg_cd := 0.0

func _led_mat(col: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col * 0.3
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = e
	return m

func _led(pos: Vector3, col: Color, e: float, r := 0.0032) -> StandardMaterial3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	var m := _led_mat(col, e)
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(mi)
	leds.append([m, col, e])
	return m

func _build_model() -> void:
	rig = Node3D.new()
	rig.name = "Rig"
	add_child(rig)
	hq = AutoQuality.rich()
	var sfx := "" if hq else "_med"
	var bp := PI_DIR + "drone" + model_tag + "_body" + sfx + ".glb"
	if not ResourceLoader.exists(bp):
		bp = PI_DIR + "drone_body" + sfx + ".glb"
	if not ResourceLoader.exists(bp):
		return
	var bs := load(bp) as PackedScene
	if bs == null:
		return
	rig.add_child(bs.instantiate())
	if model_tag == "2":      # sta a due metri e non accanto alla spalla: un poco piu' grande e con la sua luce di posizione, si legge anche al buio
		rig.scale = Vector3.ONE * 1.35
		var fill := OmniLight3D.new()
		fill.light_color = Color(1.0, 0.72, 0.45)
		fill.light_energy = 0.55
		fill.omni_range = 0.7
		fill.shadow_enabled = false
		fill.position = Vector3(0.1, 0.16, 0.2)
		rig.add_child(fill)
	var rp := PI_DIR + "drone_rotor" + sfx + ".glb"
	var rs := load(rp) as PackedScene
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var piv := Node3D.new()
			piv.position = Vector3(sx * 0.11, ROTOR_Y, sz * 0.11)
			piv.rotation.y = randf() * TAU
			if rs != null:
				piv.add_child(rs.instantiate())
			rig.add_child(piv)
			rotors.append(piv)
			var disc := MeshInstance3D.new()          # disco sfocato visibile ai regimi alti
			var cm := CylinderMesh.new()
			cm.top_radius = 0.054
			cm.bottom_radius = 0.054
			cm.height = 0.001
			cm.radial_segments = 20
			disc.mesh = cm
			var dm := StandardMaterial3D.new()
			dm.albedo_color = Color(0.7, 0.8, 0.9, 0.0)
			dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			disc.material_override = dm
			disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piv.add_child(disc)
			piv.set_meta("disc", dm)
			# led di posizione sul braccio (davanti verde, dietro rosso), accesi anche al buio
			_led(Vector3(sx * 0.08, 0.0145, sz * 0.08), Color(0.2, 1.0, 0.35) if sz < 0.0 else Color(1.0, 0.12, 0.1), 3.5)
	led = MeshInstance3D.new()                    # led principale di stato (lampeggia, vedi _process)
	var sm := SphereMesh.new()
	sm.radius = 0.0055
	sm.height = 0.011
	sm.radial_segments = 8
	sm.rings = 4
	led.mesh = sm
	led.material_override = Mats.emissive(Color(0.3, 0.9, 1.0), 4.0)
	led.position = Vector3(0, 0.0295, -0.052)
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(led)
	var rl := MeshInstance3D.new()                # spia di registrazione della telecamera
	rl.mesh = sm
	rec_led = _led_mat(Color(1.0, 0.1, 0.08), 5.0)
	rl.material_override = rec_led
	rl.scale = Vector3.ONE * 0.4
	rl.position = Vector3(0.0125, -0.0178, -0.066)
	rig.add_child(rl)
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 0.9, 1.0)
	l.light_energy = 0.25
	l.omni_range = 1.5
	l.shadow_enabled = false
	add_child(l)
	snd = AudioStreamPlayer3D.new()
	if Sfx.streams.has("rotor_loop"):
		snd.stream = Sfx.streams["rotor_loop"]
		snd.unit_size = 1.5
		snd.max_distance = 10.0
		snd.volume_db = -14.0 + Sfx.COMPANION_DB
		snd.autoplay = true
	add_child(snd)

static func make(pl: Node3D, second := false) -> Drone:
	var d := Drone.new()
	d.name = "DroneCompagno"
	d.target = pl
	if second:      # Secondo drone volante (Calabrone), dall'altro lato e a distanza diversa
		d.name = "SecondoDrone"
		d.drone_name = "Calabrone"
		d.model_tag = "2"
		d.esc_side = -1.05      # davanti a sinistra, dentro l'inquadratura: a -2,4 di lato e -1,2 avanti stava DIETRO la camera e in prima persona non si vedeva mai
		d.esc_fwd = 2.1
		d.esc_h = 1.85
		d.patrol_t = 30.0
	d._build_model()
	d.top_level = true
	d.spool = 1.0
	d.lift = 1.0
	GameState.player_died.connect(d.reset_state)
	d.add_to_group("drone2" if second else "drone")
	d.add_to_group("hostile_watchers")
	if not second:
		var kp := SecondDroneKeeper.new()      # Accende il secondo drone se l'interruttore e' attivo
		kp.name = "GestoreSecondoDrone"
		kp.primary = d
		d.add_child(kp)
	d.alerter = HostileAlert.new()
	d.alerter.name = "AllarmeOstili"
	d.alerter.drone = d
	d.add_child(d.alerter)
	return d

## gancio dell'allarme anticipato (Enemy.announce_incoming): chi sta per apparire si annuncia, il drone avvisa
func on_hostile_incoming(kind: String, world_pos: Vector3, eta_s: float, count: int) -> void:
	if alerter != null:
		alerter.on_incoming(kind, world_pos, eta_s, count)

## luce rossa del drone che punta verso la provenienza del pericolo
func alert_light(world_pos: Vector3, secs: float) -> void:
	alert_t = secs
	alert_dir = world_pos
	if alert_spot == null:
		alert_spot = SpotLight3D.new()
		alert_spot.light_color = Color(1.0, 0.2, 0.12)
		alert_spot.spot_angle = 24.0
		alert_spot.spot_range = 14.0
		alert_spot.light_energy = 0.0
		alert_spot.shadow_enabled = false
		alert_spot.top_level = true
		add_child(alert_spot)

## posa di prova: idle, takeoff (atterra e ridecolla), damage, fwd (avanzamento), report
var dbg_last := 0.0
var dbg_fired := false
func pose_debug(pose_name: String, tt: float) -> void:
	var dt := clampf(tt - dbg_last, 0.001, 0.1)
	dbg_last = tt
	t += dt
	state = S.ESCORT
	match pose_name:
		"takeoff":
			lift_goal = 0.0 if fmod(tt, 6.0) < 3.0 else 1.0
		"damage":
			if not dbg_fired:
				dbg_fired = true
				damage_fx()
		"fwd":
			position.x = sin(tt * 1.2) * 0.35
		"report":
			state = S.REPORT
			state_t = fmod(tt, 3.0)
	_animate(dt)

## decollo: i rotori salgono di giri, il modello si stacca da terra e sale alla quota di volo
func takeoff() -> void:
	lift_goal = 1.0

## atterraggio: scende, i rotori si fermano
func land() -> void:
	lift_goal = 0.0

## danno: scossone, led rossi, scintille di sistema
func damage_fx() -> void:
	dmg_t = 0.9
	if Sfx.streams.has("rex_spark"):
		Sfx.play("rex_spark", -12.0 + Sfx.COMPANION_DB, 1.6)

func chirp() -> void:
	chirp_t = 1.2
	Sfx.play("bip_hi" if Sfx.streams.has("bip_hi") else "static", -14.0 + Sfx.COMPANION_DB, 1.0)

func _forward() -> Vector3:
	var cam: Camera3D = target.get("cam") if target.get("cam") != null else null
	var f: Vector3 = (-cam.global_transform.basis.z) if cam != null else -target.global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD

func _escort_goal() -> Vector3:
	var fwd := _forward()
	var right := fwd.cross(Vector3.UP)
	var seen: Vector3 = target.get_meta("vis_off", Vector3.ZERO)      # Segue l'eroe come si vede, non a passi di fisica
	var g := target.global_position + seen + right * esc_side + fwd * esc_fwd + Vector3(0, esc_h + sin(t * 2.1) * 0.05, 0)
	var eye := target.global_position + Vector3(0, 1.6, 0)
	var c := _clip(eye, g)
	if model_tag != "2" or (c.distance_to(eye) >= MIN_AHEAD and not _in_solid(c)):
		return c
	# secondo drone con un muro o un arredo nel suo posto: il primo posto davanti all'eroe abbastanza lontano da essere visto
	var best := c
	for o in ALT_AHEAD:
		var a := _clip(eye, target.global_position + seen + right * o.x + fwd * o.y + Vector3(0, o.z, 0))
		if _in_solid(a):
			continue
		if a.distance_to(eye) >= MIN_AHEAD:
			return a
		if a.distance_to(eye) > best.distance_to(eye):
			best = a
	return best

const MIN_AHEAD := 1.1
const ALT_AHEAD := [Vector3(-0.4, 2.1, 1.85), Vector3(0.3, 2.0, 2.0), Vector3(0.9, 1.7, 1.85), Vector3(-0.9, 1.3, 1.8), Vector3(1.4, 0.9, 1.85), Vector3(0.0, 1.3, 1.95)]      # (lato, avanti, quota)

## primo punto libero (non dentro un solido) sopra o accanto all'eroe
func _free_near_hero() -> Vector3:
	var b := target.global_position
	for off in [Vector3(0, 1.6, 0), Vector3(0, 1.0, 0), Vector3(0, 2.2, 0), Vector3(0.8, 1.6, 0), Vector3(-0.8, 1.6, 0), Vector3(0, 1.6, 0.8), Vector3(0, 1.6, -0.8), Vector3(0, 0.6, 0)]:
		if not _in_solid(b + off):
			return b + off
	return b + Vector3(0, 1.6, 0)

## punto dentro un solido statico (maschera 1)?
var block_t := 0.0
func _in_solid(p: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var qp := PhysicsPointQueryParameters3D.new()
	qp.position = p
	qp.collision_mask = 1
	return not get_world_3d().direct_space_state.intersect_point(qp, 1).is_empty()

## scorrimento verso l'obiettivo senza attraversare le pareti: si ferma prima di un muro e, se il punto e' dentro un solido, torna sopra l'eroe
func _glide_to(esc: Vector3, delta: float, rate := 4.0) -> void:
	var goal := esc
	if _in_solid(goal):
		goal = _free_near_hero()
	var nxt := global_position.lerp(goal, clampf(delta * rate, 0.0, 1.0)) if global_position.distance_to(goal) < 6.0 else goal
	if _in_solid(global_position):      # gia' dentro (cambio sala, teletrasporto): fuori subito, sopra l'eroe
		nxt = _free_near_hero()
	elif nxt.distance_to(global_position) > 0.001:
		var q := PhysicsRayQueryParameters3D.create(global_position, nxt)
		q.collision_mask = 1
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			nxt = (hit["position"] as Vector3).lerp(global_position, 0.3)
			block_t += delta
		else:
			block_t = maxf(0.0, block_t - delta)
	if block_t > 0.0 and global_position.distance_to(goal) < 1.0:
		block_t = 0.0
	if block_t > 0.8 or global_position.distance_to(target.global_position) > 9.0:      # dietro una parete troppo a lungo o troppo lontano: raggiunge l'eroe (fuori campo se possibile)
		block_t = 0.0
		nxt = goal
	if _in_solid(nxt):
		nxt = global_position if not _in_solid(global_position) else _free_near_hero()
	global_position = nxt

## accorcia il punto se tra l'origine e il punto c'e' una parete
func _clip(from: Vector3, to: Vector3) -> Vector3:
	if not is_inside_tree():
		return to
	var q := PhysicsRayQueryParameters3D.create(from, to)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return to
	return (hit["position"] as Vector3).lerp(from, 0.2)

## vola verso g; ritorna true quando e' arrivato. Se resta bloccato piu' di 1,5 s rinuncia (stuck_t)
func _fly(g: Vector3, speed: float, delta: float) -> bool:
	var dv := g - global_position
	var dist := dv.length()
	if dist < 0.3:
		return true
	var step := minf(speed * delta, dist)
	var nxt := global_position + dv.normalized() * step
	var q := PhysicsRayQueryParameters3D.create(global_position, nxt + dv.normalized() * 0.25)
	var blocked := not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if blocked:
		stuck_t += delta
		nxt = global_position + Vector3(0, minf(speed * delta, 0.4), 0)      # sale per aggirare l'ostacolo
	else:
		stuck_t = maxf(0.0, stuck_t - delta)
	if _in_solid(nxt):      # non entra mai in un solido (salita contro un soffitto)
		stuck_t += delta
		return false
	global_position = nxt
	if dv.length() > 0.5:
		look_at(global_position + dv.normalized() * 2.0, Vector3.UP)
	return false

var dbg_t := 0.0
var dbg_n := 0
var dbg_inside := 0
var dbg_shots := 0
var dbg_cam: Camera3D = null

## prove (solo con variabili d'ambiente): DAX_DRONE_LOG controlla che il drone non sia dentro un solido; DAX_DRONE_SHOT=dir foto ravvicinate
func _dbg_step(delta: float) -> void:
	dbg_t += delta
	if OS.has_environment("DAX_DRONE_LOG") and dbg_t - floorf(dbg_t / 0.5) * 0.5 < delta:
		var sq := PhysicsShapeQueryParameters3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.1
		sq.shape = sp
		sq.transform = Transform3D(Basis.IDENTITY, global_position)
		sq.collision_mask = 1
		dbg_n += 1
		var ov := get_world_3d().direct_space_state.intersect_shape(sq, 1)
		if not ov.is_empty():
			dbg_inside += 1
			print("DRONEINSIDE pos=%s t=%.1f" % [str(global_position), dbg_t])
		if dbg_n % 20 == 0:
			print("DRONELOG campioni=%d dentro_solido=%d pos=%s" % [dbg_n, dbg_inside, str(global_position)])
	if OS.has_environment("DAX_DRONE_SHOT") and dbg_shots < 3 and dbg_t > 8.0 + 2.0 * float(dbg_shots):
		if dbg_cam == null:
			dbg_cam = Camera3D.new()
			dbg_cam.fov = 55.0
			get_tree().root.add_child(dbg_cam)
		dbg_cam.make_current()
		var ang := float(dbg_shots) * 2.1
		dbg_cam.global_position = global_position + Vector3(sin(ang), 0.25, cos(ang)) * 0.75
		dbg_cam.look_at(global_position, Vector3.UP)
		dbg_shots += 1
		await get_tree().process_frame
		await get_tree().process_frame
		var dd := OS.get_environment("DAX_DRONE_SHOT")
		DirAccess.make_dir_recursive_absolute(dd)
		get_viewport().get_texture().get_image().save_png("%s/drone_%d.png" % [dd, dbg_shots])
		print("DRONESHOT %d pos=%s" % [dbg_shots, str(global_position)])

func _process(delta: float) -> void:
	_dbg_step(delta)
	if not is_instance_valid(target):
		return
	t += delta
	state_t += delta
	map_t -= delta
	if map_t <= 0.0:
		map_t = 0.5
		_map_update()
	var now := Time.get_ticks_msec() * 0.001
	var esc := _escort_goal()
	# sicurezza: troppo lontano dall'eroe (cambio sala, teletrasporto, morte): annulla tutto
	if global_position.distance_to(target.global_position) > 32.0:
		reset_state()
		esc = _escort_goal()
	match state:
		S.ESCORT:
			visited[_cell(target.global_position)] = true
			esc = _guard_goal(esc, delta)
			_glide_to(esc, delta, 5.0 if guarding else 4.0)
			var f := _forward()
			if alert_t > 0.0 and alert_dir.distance_to(global_position) > 1.0:
				look_at(alert_dir, Vector3.UP)      # il muso e la luce di allarme puntano verso la provenienza
			elif guarding and guard_foe != null and is_instance_valid(guard_foe) and guard_foe.global_position.distance_to(global_position) > 0.6:
				look_at(guard_foe.global_position + Vector3(0, 0.6, 0), Vector3.UP)      # protezione: guarda il nemico
			else:
				look_at(global_position + f * 2.0 + Vector3(0, sin(t * 1.3) * 0.1, 0), Vector3.UP)
			next_sortie_t -= delta
			_passive_scan(now, delta)
			if GameState.drone_offensive and model_tag == "":
				_offense_check(delta)
			if next_sortie_t <= 0.0 and model_tag == "":
				next_sortie_t = 18.0
				if not guarding and target.global_position.distance_to(sortie_from) > 6.0:      # Con un nemico vicino resta a proteggere
					_plan_sortie()
			_patrol_tick(delta)
		S.PATROL:
			_patrol_step(delta)
		S.AHEAD:
			if global_position.distance_to(target.global_position) > 14.0 or GameState.health < 35:
				sortie.clear()      # distanza massima di ricognizione / eroe in pericolo: rientro automatico
			if _hero_attacked():
				sortie.clear()      # Un nemico sta addosso all'eroe: torna a proteggerlo
			if sortie.is_empty():
				_set_state(S.RETURN)
			else:
				var sp: Vector3 = sortie[0][0]
				if _fly(sp, 3.2, delta):
					_set_state(S.INSPECT)
				elif stuck_t > 1.5:
					sortie.clear()
					_set_state(S.RETURN)
		S.INSPECT:
			look_at(global_position + Vector3(cos(t * 2.0), 0, sin(t * 2.0)), Vector3.UP)
			if state_t > 1.3:
				_inspect_point()
				_set_state(S.REPORT)
		S.REPORT:
			if state_t > 2.6:
				if not sortie.is_empty():
					sortie.pop_front()
				_set_state(S.AHEAD if not sortie.is_empty() else S.RETURN)
		S.RETURN:
			if _fly(esc, 4.5, delta) or state_t > 12.0 or stuck_t > 2.0:
				if state_t > 12.0 or stuck_t > 2.0:
					global_position = esc if not _in_solid(esc) else _free_near_hero()
				_set_state(S.ESCORT)
		S.OFFENSIVE:
			var tgt := _best_target()
			if tgt == null:
				no_target_t += delta
				if no_target_t > 1.5 or not GameState.drone_offensive:
					no_target_t = 0.0
					_set_state(S.RETURN)
			else:
				no_target_t = 0.0
				# si tiene sopra l'eroe, un po' avanti, e spara
				var og := _clip(target.global_position + Vector3(0, 1.6, 0), target.global_position + _forward() * 1.8 + Vector3(0, 2.0, 0))
				_glide_to(og, delta, 3.0)
				look_at(tgt.global_position + Vector3(0, 0.5, 0), Vector3.UP)
				if not GameState.drone_offensive:
					_set_state(S.RETURN)
				elif fire_cd <= 0.0:
					_shoot(tgt)
	fire_cd -= delta
	beam_t -= delta
	if alert_t > 0.0:
		alert_t -= delta
	if alert_spot != null:
		if alert_t > 0.0 and alert_dir.distance_to(global_position) > 0.5:
			alert_spot.global_position = global_position
			alert_spot.look_at(alert_dir, Vector3.UP)
			alert_spot.light_energy = (2.2 if fmod(t * 6.0, 1.0) < 0.6 else 0.6) * clampf(alert_t * 2.0, 0.0, 1.0)
		else:
			alert_spot.light_energy = 0.0
	if beam != null:
		beam.visible = beam_t > 0.0
	_animate(delta)

## animazione procedurale del modello (il nodo radice, la posizione e le collisioni restano invariati)
func _animate(delta: float) -> void:
	if rig == null or led == null or rotors.is_empty():
		return      # modello mancante: nessun errore, il drone resta invisibile ma funziona
	if lift_goal <= 0.0 and takeoff_t > 0.0:
		takeoff_t -= delta
		if takeoff_t <= 0.0:
			takeoff()
	boost_t = maxf(0.0, boost_t - delta)
	dmg_cd = maxf(0.0, dmg_cd - delta)
	if hp_seen < 0:
		hp_seen = GameState.health
	if GameState.health < hp_seen and dmg_cd <= 0.0 and GameState.health > 0:
		dmg_cd = 1.0
		damage_fx()      # l'eroe e' stato colpito: il drone si scuote e segnala
	hp_seen = GameState.health
	var v := (global_position - prev_pos) / maxf(delta, 0.0001)
	prev_pos = global_position
	if v.length() > 12.0:
		v = Vector3.ZERO      # teletrasporto
	vel_s = vel_s.lerp(v, clampf(delta * 5.0, 0.0, 1.0))
	lift = move_toward(lift, lift_goal, delta / (1.4 if lift_goal > lift else 1.8))
	var tgt_spool := 1.0 if (lift_goal > 0.0 or lift > 0.05) else 0.0
	spool = move_toward(spool, tgt_spool, delta / (1.0 if tgt_spool > spool else 2.2))
	dmg_t = maxf(0.0, dmg_t - delta)
	var lv := global_transform.basis.inverse() * vel_s
	var pitch := clampf(-lv.z * 0.09, -0.35, 0.35)        # in avanti: muso in giu'
	var roll := clampf(-lv.x * 0.09, -0.35, 0.35)
	var hover := sin(t * 2.3) * 0.004 * lift + sin(t * 1.1 + 1.0) * 0.003 * lift     # micro-oscillazioni
	var yaw_w := 0.0
	if state == S.INSPECT:
		yaw_w = sin(state_t * 3.0) * 0.5                  # scansione: ruota a destra e sinistra
	var nod := 0.0
	if state == S.REPORT:
		nod = sin(state_t * 9.0) * 0.07 * clampf(1.5 - state_t, 0.0, 1.0)      # cenno di segnalazione
	var shake := 0.0
	if dmg_t > 0.0:
		shake = sin(t * 70.0) * 0.06 * dmg_t
	rig.rotation = Vector3(pitch + nod + sin(t * 1.7) * 0.012 * lift, yaw_w, roll + sin(t * 1.3 + 0.7) * 0.012 * lift + shake)
	rig.position = Vector3(0, hover - (1.0 - lift) * 0.35 * 0.0 - (1.0 - lift) * 1.9, 0)
	for r in rotors:
		var rn := r as Node3D
		var dir := 1.0 if (rotors.find(r) % 3 == 0) else -1.0
		rn.rotation.y += delta * 85.0 * (spool + boost_t * 0.25) * dir
		var dm: StandardMaterial3D = rn.get_meta("disc")
		dm.albedo_color.a = clampf((spool - 0.4) * 0.45, 0.0, 0.3)
	if snd != null:
		snd.pitch_scale = 0.5 + 0.6 * spool + clampf(vel_s.length() * 0.03, 0.0, 0.15)
		snd.volume_db = (-14.0 + Sfx.COMPANION_DB) if spool > 0.05 else -60.0
	chirp_t = maxf(0.0, chirp_t - delta)
	var on := (fmod(t, 1.0) < 0.12) or chirp_t > 0.0 and fmod(t * 8.0, 1.0) < 0.5
	var col := Color(0.3, 0.9, 1.0)
	if state == S.REPORT:
		col = Color(1.0, 0.75, 0.15)
		on = fmod(t * 4.0, 1.0) < 0.5
	elif state == S.OFFENSIVE:
		col = Color(1.0, 0.2, 0.15)
		on = fmod(t * 6.0, 1.0) < 0.6
	if alert_t > 0.0:
		col = Color(1.0, 0.12, 0.08)
		on = fmod(t * 7.0, 1.0) < 0.6
	if dmg_t > 0.0:
		col = Color(1.0, 0.1, 0.1)
		on = fmod(t * 14.0, 1.0) < 0.5
	(led.material_override as StandardMaterial3D).emission = col
	(led.material_override as StandardMaterial3D).albedo_color = col * 0.3
	led.visible = on and spool > 0.1
	if rec_led != null:
		rec_led.emission_energy_multiplier = 5.0 if fmod(t, 2.0) < 1.2 else 0.5
	for ld in leds:
		(ld[0] as StandardMaterial3D).emission_energy_multiplier = ld[2] * (0.35 + 0.65 * (1.0 if fmod(t * 1.5, 1.0) < 0.15 else 0.45)) if spool > 0.1 else 0.2

## messaggio del compagno con il suo nome (Moschito o Calabrone)
func _say_named(key: String) -> void:
	GameState.say("%s: %s" % [drone_name, tr(key)])

## PROTEZIONE: con un nemico vicino all'eroe il drone si mette tra l'eroe e il nemico, lo guarda e ne attira l'attenzione
func _guard_goal(esc: Vector3, delta: float) -> Vector3:
	var foe: Enemy = null
	var bd := 11.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en == null or en.state == Enemy.S.DEAD or en.frozen:
			continue
		var dd := en.global_position.distance_to(target.global_position)
		if dd < bd:
			bd = dd
			foe = en
	if foe == null:
		guarding = false
		guard_foe = null
		return esc
	if not guarding:
		guard_n += 1
		var nowg := Time.get_ticks_msec() * 0.001
		if nowg - float(warned.get("guard", -1000.0)) > 25.0:
			warned["guard"] = nowg
			_say_named("HOSTILE_GUARD_%d" % (1 + guard_n % 3))
	guarding = true
	guard_foe = foe
	var dv := foe.global_position - target.global_position
	dv.y = 0.0
	if dv.length() < 0.5:
		return esc
	var gp := target.global_position + dv.normalized() * minf(2.0, maxf(1.2, dv.length() * 0.5)) + Vector3(0, 1.7, 0)
	gp = _clip(target.global_position + Vector3(0, 1.6, 0), gp)
	# attirare: i nemici che non stanno ancora inseguendo vengono verso il drone, non verso l'eroe
	lure_t -= delta
	if lure_t <= 0.0:
		lure_t = 2.0
		for e2 in get_tree().get_nodes_in_group("enemies"):
			var en2 := e2 as Enemy
			if en2 != null and (en2.state == Enemy.S.SEARCH or en2.state == Enemy.S.IDLE) and not en2.frozen and en2.global_position.distance_to(global_position) < 12.0:
				en2.last_known = global_position
				lure_n += 1
	return gp

## Un nemico a meno di 8 m dall'eroe lo sta inseguendo o attaccando
func _hero_attacked() -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en != null and not en.frozen and en.state in [Enemy.S.CHASE, Enemy.S.ATTACK, Enemy.S.WINDUP, Enemy.S.CHARGE] and en.global_position.distance_to(target.global_position) < 8.0:
			return true
	return false

## PERLUSTRAZIONE: a intervalli (piu' spesso nelle zone sicure) un breve giro di 8-15 m attorno all'eroe
func _patrol_tick(delta: float) -> void:
	if guarding or disabled or lift < 0.5:
		return
	patrol_t -= delta
	if patrol_t > 0.0:
		return
	if not Scout.hero_calm(target, get_tree()):
		patrol_t = 4.0
		return
	var pts := Scout.pick(get_world_3d(), target.global_position, 3, false, [(target as CollisionObject3D).get_rid()] if target is CollisionObject3D else [])
	var safe: bool = target.has_method("in_rest_area") and bool(target.call("in_rest_area"))
	patrol_t = randf_range(12.0, 20.0) if safe else randf_range(40.0, 70.0)
	if pts.is_empty():
		patrol_t = 6.0      # nessun punto libero (stanzino chiuso): riprova piu' tardi
		return
	begin_patrol(pts)

func begin_patrol(pts: Array) -> void:
	patrol_pts = pts.duplicate()
	patrol_i = 0
	patrol_dwell = 0.0
	patrol_origin = target.global_position
	patrol_rmax = 0.0
	boost_t = 0.8
	var nowp := Time.get_ticks_msec() * 0.001
	if nowp - patrol_said_t > 40.0:
		patrol_said_t = nowp
		_say_named("HOSTILE_PATROL_%d" % (1 + randi() % 3))
	_set_state(S.PATROL)

func patrol_end(why: String) -> void:
	patrol_log.append({"pts": patrol_pts.size(), "rmax": patrol_rmax, "fine": why, "visited": patrol_i})
	if patrol_log.size() > 32:
		patrol_log.pop_front()
	patrol_pts.clear()
	_set_state(S.RETURN)

func _patrol_step(delta: float) -> void:
	var hd := global_position.distance_to(target.global_position)
	patrol_rmax = maxf(patrol_rmax, hd)
	if disabled or Scout.hero_busy(target, get_tree()):
		patrol_end("rientro: l'eroe corre o combatte")      # torna subito
		return
	if hd > 17.0 or target.global_position.distance_to(patrol_origin) > 7.0:
		patrol_end("rientro: troppo lontano")
		return
	if patrol_i >= patrol_pts.size():
		patrol_end("giro finito")
		return
	if patrol_dwell > 0.0:
		patrol_dwell -= delta
		look_at(global_position + Vector3(cos(t * 1.8), -0.1, sin(t * 1.8)), Vector3.UP)      # guarda negli angoli
		if patrol_dwell <= 0.0:
			patrol_i += 1
		return
	if _fly(patrol_pts[patrol_i], 3.8, delta):
		patrol_dwell = 1.4
		stuck_t = 0.0
		_patrol_report(patrol_pts[patrol_i])
	elif stuck_t > 1.2:
		patrol_end("rientro: passaggio bloccato")

func _patrol_report(p: Vector3) -> void:
	var said := false
	for f in Scout.scan(get_tree(), p, patrol_seen):
		var kind := String(f[0])
		if kind == "enemy":
			var en := f[1] as Enemy
			if not en.has_meta("hostile_noticed"):
				en.set_meta("hostile_noticed", true)
				if alerter != null:
					alerter.on_incoming("mutant" if (en.kind == "mutant" or en.kind == "exmember") else "spider", en.global_position, maxf(0.6, en.global_position.distance_to(target.global_position) / maxf(en.speed, 1.0)), 1)
			continue
		var n := f[1] as Node3D
		patrol_seen[n.get_instance_id()] = true
		if not said:
			said = true
			_say_named(String(f[2]))
			chirp()

func _warn(key: String, msg: String, cool: float, now: float) -> bool:
	if now - float(warned.get(key, -1000.0)) < cool:
		return false
	warned[key] = now
	_map_mark("air" if key == "air" else ("water" if key == "water" else ("life" if key == "life" else "enemy")))
	GameState.say(msg)
	chirp()
	return true

var pscan_t := 0.0
var map_t := 0.0
## pericoli immediati (aria molto tossica, acqua infetta, nemico vicino davanti): riferisce subito senza sopralluogo
func _passive_scan(now: float, delta: float) -> void:
	pscan_t -= delta
	if pscan_t > 0.0:
		return
	pscan_t = 0.8
	for m in _collect(target.global_position, _forward(), 26.0):
		if String(m[0]).begins_with("en_"):
			continue      # i nemici in arrivo li segnala l'allarme anticipato (HostileAlert): un solo avviso, mai due
		if _warn(String(m[0]), String(m[1]), float(m[2]), now):
			return

## raccoglie i pericoli attorno a un punto, davanti alla direzione fwd: [[chiave dedup, messaggio, pausa]]
func _collect(pp: Vector3, fwd: Vector3, radius: float) -> Array:
	var out: Array = []
	if GameState.air_tox > 0.55:
		out.append(["air", "MSG_DRONE_AIR_HIGH", 35.0])
	for w in get_tree().get_nodes_in_group("infected_water"):
		if w is Node3D and (w as Node3D).global_position.distance_to(pp) < 12.0:
			out.append(["water", "MSG_DRONE_WATER", 40.0])
			break
	for lf in get_tree().get_nodes_in_group("life_forms"):
		if lf is Node3D and (lf as Node3D).global_position.distance_to(pp) < (24.0 if GameState.drone_reprog else 14.0):
			out.append(["life", "MSG_DRONE_LIFE", 20.0])
			break
	var seen := {}
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en == null or en.state == Enemy.S.DEAD or seen.has(en.kind):
			continue
		var dv := en.global_position - pp
		var dist := dv.length()
		if dist > radius:
			continue
		if dist > 7.0 and fwd.dot(dv.normalized()) < 0.15:
			continue
		seen[en.kind] = true
		out.append(["en_" + en.kind, "MSG_DRONE_EN_" + en.kind.to_upper(), 22.0])
	return out

static func _cell(p: Vector3) -> Vector3i:
	return Vector3i(int(floor(p.x / 8.0)), int(floor(p.y / 3.5)), int(floor(p.z / 8.0)))

func _plan_sortie() -> void:
	var f := _forward()
	var from := target.global_position + Vector3(0, 1.8, 0)
	var pt := _clip(from, from + f * 10.0)
	if pt.distance_to(from) < 3.0:
		return     # parete subito davanti: niente da ispezionare
	if visited.has(_cell(pt)) or randf() > 0.7:
		return     # area gia' vista, oppure non questa volta: la ricognizione e' solo ogni tanto
	begin_sortie([[pt, ""]])

func _inspect_point() -> void:
	var pp: Vector3 = sortie[0][0] if not sortie.is_empty() else global_position
	var key := String(sortie[0][1]) if not sortie.is_empty() else ""
	var msgs: Array = []
	if key != "":
		msgs.append(key)
	else:
		var now := Time.get_ticks_msec() * 0.001
		var n := 0
		var nd := 99.0
		var machines := 0      # Le sentinelle sono macchine, non contano tra le forme di vita
		for e in get_tree().get_nodes_in_group("enemies"):
			var en := e as Enemy
			if en != null and en.state != Enemy.S.DEAD and en.global_position.distance_to(pp) < 22.0:
				if en.kind == "sentinel":
					machines += 1
					continue
				n += 1
				nd = minf(nd, en.global_position.distance_to(target.global_position))
		if n > 0:
			GameState.say("MSG_DRONE_CONTACT", [n, int(nd)])
			warned["contact"] = now
		var unk := 99.0
		for lf in get_tree().get_nodes_in_group("life_forms"):
			if lf is Node3D:
				unk = minf(unk, (lf as Node3D).global_position.distance_to(target.global_position))
		if n == 0 and unk < 26.0:
			GameState.say("MSG_DRONE_UNKNOWN", [int(unk)])
		elif n == 0 and machines == 0:
			if now - float(warned.get("clear", -1000.0)) > 30.0:
				warned["clear"] = now
				msgs.append("MSG_DRONE_CLEAR")
				var rx := get_tree().get_first_node_in_group("dog999")
				if rx != null and randf() < 0.4:
					get_tree().create_timer(2.5).timeout.connect(func(): GameState.say("MSG_REX_RECON"))
		for m in _collect(pp, _forward(), 22.0):
			if String(m[0]) != "life" and String(m[0]) != "en_sentinel":
				msgs.append(String(m[1]))
		if machines > 0:
			msgs.append("MSG_DRONE_EN_SENTINEL")
	findings = msgs
	for m in _collect(pp, _forward(), 22.0):
		_map_mark("air" if m[0] == "air" else ("water" if m[0] == "water" else ("life" if m[0] == "life" else "enemy")))
	for m in msgs:
		GameState.say(String(m))
	if not msgs.is_empty():
		chirp()

func _best_target() -> Enemy:
	var best: Enemy = null
	var bd := 14.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en == null or en.state == Enemy.S.DEAD:
			continue
		var dist := en.global_position.distance_to(global_position)
		if dist < bd:
			var q := PhysicsRayQueryParameters3D.create(global_position, en.global_position + Vector3(0, 0.5, 0))
			if target is CollisionObject3D:
				q.exclude = [(target as CollisionObject3D).get_rid()]
			var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
			var hc: Object = hit.get("collider") if not hit.is_empty() else null
			# libero se non colpisce nulla o colpisce il nemico stesso (o una sua parte)
			if hit.is_empty() or hc == en or (hc is Node and en.is_ancestor_of(hc as Node)):
				bd = dist
				best = en
	return best

func _offense_check(_delta: float) -> void:
	if _best_target() != null:
		no_target_t = 0.0
		_set_state(S.OFFENSIVE)

func _shoot(best: Enemy) -> void:
	fire_cd = 1.0
	var tp := best.global_position + Vector3(0, 0.5, 0)
	if beam == null:
		beam = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.012
		cm.bottom_radius = 0.012
		cm.height = 1.0
		cm.radial_segments = 4
		beam.mesh = cm
		beam.material_override = Mats.emissive(Color(1.0, 0.3, 0.2), 6.0)
		beam.top_level = true
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
	var mid := (global_position + tp) * 0.5
	var dir := tp - global_position
	beam.global_position = mid
	beam.global_basis = Basis.looking_at(dir.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI / 2)
	beam.scale = Vector3(1, dir.length(), 1)
	beam_t = 0.1
	Sfx.play("pistol", -10.0 + Sfx.COMPANION_DB, 1.6)
	best.hit_src = "drone"
	best.take_damage(1, tp)
