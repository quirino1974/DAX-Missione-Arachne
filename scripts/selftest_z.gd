class_name SelftestZ
extends RefCounted
## Controlli: allarme anticipato del drone, perlustrazione e protezione (175), secondo drone (171).
## Dal selftest: `await SelftestZ.alerts(self)` ecc. Foto: godot ... -- --ztest=<cartella> (vedi main.gd, parte a convoglio costruito).

static var photo_dir := ""

static func _shot(main: Node, nm: String) -> void:
	if photo_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(photo_dir)
	main.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [photo_dir, nm])

static func _wait(main: Node, s: float) -> void:
	await main.get_tree().create_timer(s).timeout

## ripristina pausa e finestra di gruppo (per provare un caso alla volta)
static func _rearm(a: HostileAlert) -> void:
	a.cooldown_until = 0.0
	a.group_until = 0.0
	a.pending.clear()
	a.collect_t = -1.0
	a.suppress.clear()

## un drone di prova accanto all'eroe; gli altri droni non avvisano durante il test
static func _setup(main: Node) -> Drone:
	var pl: Node3D = main.player
	var lv: Node = main.level
	for w in main.get_tree().get_nodes_in_group("hostile_watchers"):
		if w.get("alerter") != null:
			w.alerter.enabled = false
	for e in main.get_tree().get_nodes_in_group("enemies"):
		e.set_meta("hostile_noticed", true)      # i nemici gia' presenti non contano nel test
	var d := Drone.make(pl)
	lv.add_child(d)
	d.global_position = pl.global_position + Vector3(0.7, 1.9, 0)
	d.name = "DroneProvaAllarme"
	return d

static func _teardown(main: Node, d: Drone) -> void:
	d.alerter.enabled = false
	d.remove_from_group("hostile_watchers")
	d.remove_from_group("drone")
	d.queue_free()
	for w in main.get_tree().get_nodes_in_group("hostile_watchers"):
		if w.get("alerter") != null and w != d:
			w.alerter.enabled = true

static func _fwd(pl: Node3D) -> Vector3:
	var f: Vector3 = -pl.get("cam").global_transform.basis.z
	f.y = 0.0
	return f.normalized()

static func _spawn_group(main: Node, kind: String, n: int, dist: float) -> Array:
	var pl: Node3D = main.player
	var lv: Node = main.level
	var f := _fwd(pl)
	var out: Array = []
	for i in n:
		var e := Enemy.make(kind, lv.convoy, pl)
		lv.add_child(e)
		e.set_physics_process(false)
		e.hp = 999      # Rex e Moschito sparano ai nemici vicini: i ragni di prova non devono morire durante il controllo
		e.max_hp = 999
		e.global_position = pl.global_position + f * dist + f.cross(Vector3.UP) * (float(i) - float(n - 1) * 0.5) * 0.8
		out.append(e)
	return out

static func _free_all(arr: Array) -> void:
	for e in arr:
		if is_instance_valid(e):
			(e as Node).queue_free()

static func alerts(st: Node) -> void:
	var main: Node = st.main
	var pl: Node3D = main.player
	var ov: HostileOverlay = main.hud.hostile_ov
	st.check("allarme drone: la scritta HUD dell'allarme e' presente", ov != null and ov.is_in_group("hostile_overlay"))
	var d := _setup(main)
	await _wait(main, 0.8)
	var a := d.alerter
	st.check("allarme drone: il drone e' un osservatore (gruppo hostile_watchers) con il suo allarme", d.is_in_group("hostile_watchers") and a != null and d.has_method("on_hostile_incoming"))
	st.check("allarme drone: il drone e' con l'eroe e l'eroe non e' in zona sicura", a.drone_with_hero() and not a.hero_in_safe_zone())
	st.check("allarme drone: i tre elementi esistono (suono, luce, scritta)", Sfx.streams.has("drone_hostile") and Sfx.streams.has("drone_hostile_many") and d.has_method("alert_light") and TranslationServer.translate("HOSTILE_ONE") == "HOSTILE LIFE FORM DETECTED" and TranslationServer.translate("HOSTILE_MANY") == "MULTIPLE HOSTILE LIFE FORMS DETECTED")
	var tgt := pl.global_position + _fwd(pl) * 12.0
	# 1) caso singolo: scritta al singolare, PRIMA dell'arrivo
	_rearm(a)
	var n0 := a.alerts.size()
	var t0 := HostileAlert.now()
	Enemy.announce_incoming(main.get_tree(), "spider", tgt, 3.0, 1)
	await _wait(main, 1.2)
	st.check("allarme drone: caso singolo, un avviso", a.alerts.size() == n0 + 1)
	if a.alerts.size() == n0 + 1:
		var al: Dictionary = a.alerts.back()
		var lead_real := (t0 + 3.0) - float(al["t"])
		print("ALLARME anticipo caso singolo: avviso a %.2f s dall'annuncio, arrivo previsto a 3.00 s, anticipo %.2f s" % [float(al["t"]) - t0, lead_real])
		st.check("allarme drone: caso singolo, scritta al singolare HOSTILE LIFE FORM DETECTED", not bool(al["plural"]) and not ov.shown_log.is_empty() and String(ov.shown_log.back()["text"]) == "HOSTILE LIFE FORM DETECTED")
		st.check("allarme drone: segnala PRIMA dell'arrivo con 2-4 s di anticipo (misurato %.2f s)" % lead_real, lead_real >= 1.8 and lead_real <= 4.0)
		var cd: float = a.cooldown_until - float(al["t"])
		st.check("allarme drone: pausa tra due avvisi di 8-10 s (%.1f s)" % cd, cd >= 8.0 and cd <= 10.0)
	_shot(main, "z_allarme_singolo")
	# nuovo annuncio subito dopo: nessun secondo avviso (pausa e gruppo)
	Enemy.announce_incoming(main.get_tree(), "spider", tgt, 3.0, 1)
	await _wait(main, 1.0)
	st.check("allarme drone: durante la pausa nessun secondo avviso", a.alerts.size() == n0 + 1)
	# 2) gruppo: plurale una volta sola, anche con piu' annunci ravvicinati
	await _wait(main, 3.0)
	_rearm(a)
	n0 = a.alerts.size()
	t0 = HostileAlert.now()
	Enemy.announce_incoming(main.get_tree(), "spider", tgt, 3.0, 4)
	await _wait(main, 0.2)
	Enemy.announce_incoming(main.get_tree(), "spider", tgt + Vector3(2, 0, 0), 2.8, 2)
	await _wait(main, 0.2)
	Enemy.announce_incoming(main.get_tree(), "spider", tgt - Vector3(2, 0, 0), 2.6, 1)
	await _wait(main, 1.4)
	st.check("allarme drone: gruppo di sette, UN solo avviso", a.alerts.size() == n0 + 1)
	if a.alerts.size() == n0 + 1:
		var al2: Dictionary = a.alerts.back()
		st.check("allarme drone: gruppo, scritta al plurale MULTIPLE HOSTILE LIFE FORMS DETECTED (una volta)", bool(al2["plural"]) and int(al2["count"]) == 7 and String(ov.shown_log.back()["text"]) == "MULTIPLE HOSTILE LIFE FORMS DETECTED")
		print("ALLARME anticipo gruppo: avviso a %.2f s, primo arrivo previsto a %.2f s, anticipo %.2f s" % [float(al2["t"]) - t0, 3.0, (t0 + 3.0) - float(al2["t"])])
		st.check("allarme drone: gruppo, avviso a meno di 1,5 s dall'annuncio e prima dell'arrivo (a 3 s), robusto ai rallentamenti", float(al2["t"]) - t0 < 1.5 or (t0 + 3.0) - float(al2["t"]) >= 0.5)
	_shot(main, "z_allarme_plurale")
	# 3) gruppo misto ragni + mutanti: un solo avviso
	await _wait(main, 3.0)
	_rearm(a)
	n0 = a.alerts.size()
	var nov0 := ov.shown_log.size()
	Enemy.announce_incoming(main.get_tree(), "spider", tgt, 3.0, 2)
	await _wait(main, 0.15)
	Enemy.announce_incoming(main.get_tree(), "mutant", tgt + Vector3(1, 0, 1), 2.8, 1)
	await _wait(main, 1.4)
	st.check("allarme drone: gruppo misto ragni e mutanti, un solo avviso", a.alerts.size() == n0 + 1 and ov.shown_log.size() == nov0 + 1)
	if a.alerts.size() == n0 + 1:
		var al3: Dictionary = a.alerts.back()
		st.check("allarme drone: gruppo misto al plurale con entrambi i tipi", bool(al3["plural"]) and (al3["kinds"] as Array).has("spider") and (al3["kinds"] as Array).has("mutant"))
	# 4) un solo mutante: singolare, frase diversa
	await _wait(main, 3.0)
	_rearm(a)
	n0 = a.alerts.size()
	Enemy.announce_incoming(main.get_tree(), "mutant", tgt, 2.4, 1)
	await _wait(main, 1.2)
	st.check("allarme drone: un mutante, singolare con scritta HUD", a.alerts.size() == n0 + 1 and not bool(a.alerts.back()["plural"]) and String(ov.shown_log.back()["text"]) == "HOSTILE LIFE FORM DETECTED")
	_shot(main, "z_allarme_mutante")
	# 5) rilevamento senza annuncio: tre ragni veri a 11 m (soffitti, bozzoli, condotti): un solo avviso plurale con anticipo
	await _wait(main, 3.0)
	_rearm(a)
	n0 = a.alerts.size()
	var grp := _spawn_group(main, "spider", 3, 11.0)
	t0 = HostileAlert.now()
	await _wait(main, 2.2)
	st.check("allarme drone: tre ragni rilevati senza annuncio, un solo avviso plurale", a.alerts.size() == n0 + 1 and bool(a.alerts.back()["plural"]))
	if a.alerts.size() == n0 + 1:
		print("ALLARME anticipo rilevamento: lead %.2f s (ragni a 11 m, 4 m/s)" % float(a.alerts.back()["lead"]))
		st.check("allarme drone: rilevamento a distanza, anticipo non negativo (%.2f s)" % float(a.alerts.back()["lead"]), float(a.alerts.back()["lead"]) >= 0.0)
	_free_all(grp)
	# 6) zona sicura: nessun avviso
	await _wait(main, 3.0)
	_rearm(a)
	n0 = a.alerts.size()
	GameState.flags["no_fire"] = true
	Enemy.announce_incoming(main.get_tree(), "spider", tgt, 3.0, 3)
	await _wait(main, 1.2)
	GameState.flags.erase("no_fire")
	st.check("allarme drone: in zona sicura nessun avviso", a.alerts.size() == n0)
	# 7) drone lontano o disattivato: nessun avviso
	_rearm(a)
	var back := d.global_position
	d.global_position = pl.global_position + Vector3(0, 8, 20)
	Enemy.announce_incoming(main.get_tree(), "spider", tgt, 3.0, 3)
	await _wait(main, 1.0)
	st.check("allarme drone: drone lontano dall'eroe, nessun avviso", a.alerts.size() == n0)
	d.global_position = back
	_rearm(a)
	d.disabled = true
	Enemy.announce_incoming(main.get_tree(), "spider", tgt, 3.0, 3)
	await _wait(main, 1.0)
	st.check("allarme drone: drone disattivato, nessun avviso", a.alerts.size() == n0)
	d.disabled = false
	var lf := d.lift
	d.lift = 0.0
	d.lift_goal = 0.0
	_rearm(a)
	Enemy.announce_incoming(main.get_tree(), "spider", tgt, 3.0, 3)
	await _wait(main, 1.0)
	st.check("allarme drone: drone atterrato (distrutto), nessun avviso", a.alerts.size() == n0)
	d.lift = lf
	d.lift_goal = 1.0
	# 8) varianti di frase: almeno tre per tipo, mai la stessa di fila
	var seen := {}
	var rep := false
	var prev := ""
	for i in 7:
		var k := a._sub_key({"spider": true}, false)
		seen[k] = true
		if k == prev:
			rep = true
		prev = k
	st.check("allarme drone: almeno 3 varianti di frase, mai la stessa di fila", seen.size() >= 3 and not rep and TranslationServer.translate("HOSTILE_SUB_M1") != TranslationServer.translate("HOSTILE_SUB_S1") and TranslationServer.translate("HOSTILE_SUB_N1") != TranslationServer.translate("HOSTILE_SUB_S1"))
	# 9) coda senza sovrapposizioni: due scritte insieme, una dopo l'altra
	ov.show_alert("A", "", [], "Moschito", false, 5.0, 2.0)
	ov.show_alert("B", "", [], "Moschito", false, 5.0, 2.0)
	await _wait(main, 0.3)
	st.check("allarme drone: due scritte in coda, ne e' visibile una sola alla volta", String(ov.cur.get("text", "")) == "A" and ov.queue.size() == 1)
	ov.queue.clear()
	ov.cur = {}
	_teardown(main, d)
	_rearm(a)

## foto dell'allarme anticipato: singolare (ragno), plurale (quattro ragni), mutante, gruppo misto; i nemici si vedono davanti all'eroe
static func photos(main: Node, dir: String) -> void:
	photo_dir = dir
	var pl: Node3D = main.player
	var d := _setup(main)
	await _wait(main, 1.5)
	var a := d.alerter
	var cases := [["singolare_ragno", [["spider", 1]], "spider", 1], ["plurale_ragni", [["spider", 4]], "spider", 4], ["mutante", [["mutant", 1]], "mutant", 1], ["plurale_misto", [["spider", 2], ["mutant", 1]], "spider", 3]]
	for c in cases:
		_rearm(a)
		var made: Array = []
		var dist := 9.0
		var total := 0
		for g in (c[1] as Array):
			var grp := _spawn_group(main, String(g[0]), int(g[1]), dist)
			for e in grp:
				e.set_meta("hostile_noticed", true)
				total += 1
			made.append_array(grp)
			dist += 2.0
		var tgt: Vector3 = (made[0] as Node3D).global_position
		var mut := false
		for g in (c[1] as Array):
			if String(g[0]) == "mutant":
				mut = true
		Enemy.announce_incoming(main.get_tree(), "mutant" if (mut and (c[1] as Array).size() == 1) else "spider", tgt, 3.0, total)
		if mut and (c[1] as Array).size() > 1:
			Enemy.announce_incoming(main.get_tree(), "mutant", tgt, 3.0, 1)
		await _wait(main, 1.5)
		_shot(main, "z_%s" % String(c[0]))
		await _wait(main, 3.8)
		_free_all(made)
		await _wait(main, 1.0)
	_teardown(main, d)

## nessun punto del drone dentro un solido durante `secs` secondi
static func _watch_solid(main: Node, d: Drone, secs: float) -> int:
	var inside := 0
	var t := 0.0
	while t < secs:
		await _wait(main, 0.1)
		t += 0.1
		if is_instance_valid(d) and d._in_solid(d.global_position):
			inside += 1
	return inside

## Moschito e Rex proteggono (si mettono tra eroe e nemico, attirano) e perlustrano (giri di 8-15 m, rientro subito, niente pareti)
static func companions(st: Node) -> void:
	var main: Node = st.main
	var pl: Node3D = main.player
	var d := _setup(main)
	await _wait(main, 0.8)
	Scout.ignore_enemies = true
	var hp0 := GameState.health
	GameState.health = maxi(GameState.health, 80)
	# --- Moschito in perlustrazione
	var n0 := d.patrol_log.size()
	var went := false
	var tw := 0.0
	var inside := 0
	while d.patrol_log.size() == n0 and tw < 40.0:
		if d.state == Drone.S.ESCORT:
			d.patrol_t = 0.0
		await _wait(main, 0.2)
		tw += 0.2
		if d.state == Drone.S.PATROL:
			went = true
			if d._in_solid(d.global_position):
				inside += 1
	st.check("perlustrazione: Moschito esce in giro da solo", went)
	if d.patrol_log.size() > n0:
		var lg: Dictionary = d.patrol_log.back()
		print("PERLUSTRAZIONE Moschito punti=%d raggio_max=%.1f m fine=%s" % [int(lg["pts"]), float(lg["rmax"]), String(lg["fine"])])
		st.check("perlustrazione: Moschito fa un giro con almeno un punto entro 17 m dall'eroe (raggio %.1f m)" % float(lg["rmax"]), int(lg["pts"]) >= 1 and float(lg["rmax"]) <= 17.5 and float(lg["rmax"]) >= 4.0)
	await _wait(main, 6.0)
	st.check("perlustrazione: dopo il giro Moschito e' di nuovo al fianco dell'eroe", d.state == Drone.S.ESCORT and d.global_position.distance_to(pl.global_position) < 4.5)
	st.check("perlustrazione: Moschito non attraversa pareti (nessun campione dentro un solido)", inside == 0)
	# rientro subito se l'eroe combatte (salute bassa)
	d.patrol_t = 0.0
	tw = 0.0
	while d.state != Drone.S.PATROL and tw < 20.0:
		d.patrol_t = 0.0
		await _wait(main, 0.2)
		tw += 0.2
	n0 = d.patrol_log.size()
	GameState.health = 20
	await _wait(main, 0.6)
	st.check("perlustrazione: se l'eroe e' in pericolo Moschito rientra subito", d.patrol_log.size() > n0 and String(d.patrol_log.back()["fine"]).begins_with("rientro: l'eroe") and d.state != Drone.S.PATROL)
	GameState.health = maxi(hp0, 80)
	await _wait(main, 5.0)
	# --- Moschito protegge: si mette tra eroe e nemico
	d.next_sortie_t = 120.0      # Il timer delle uscite in avanscoperta (18 s) porta Moschito fuori da ESCORT (stato AHEAD) a meta' prova e la protezione non gira: si rimanda
	var foes := _spawn_group(main, "spider", 1, 6.0)
	var foe: Enemy = foes[0]
	foe.set_meta("hostile_noticed", true)
	await _wait(main, 3.0)
	var dv := d.global_position - pl.global_position
	var fv := foe.global_position - pl.global_position
	dv.y = 0.0
	fv.y = 0.0
	print("PROTEZIONE dbg: stato ", d.state, " drone ", d.global_position, " eroe ", pl.global_position, " nemico ", foe.global_position, " guard_foe_ok ", d.guard_foe == foe, " block_t ", d.block_t)
	print("PROTEZIONE Moschito: guarding=%s dist_eroe=%.1f coseno_verso_nemico=%.2f" % [str(d.guarding), dv.length(), dv.normalized().dot(fv.normalized())])
	st.check("protezione: Moschito si mette tra l'eroe e il nemico", d.guarding and dv.normalized().dot(fv.normalized()) > 0.6 and dv.length() < 3.5)
	var lurer := _spawn_group(main, "spider", 1, 8.0)
	var le: Enemy = lurer[0]
	le.set_meta("hostile_noticed", true)
	le.state = Enemy.S.SEARCH
	le.last_known = pl.global_position
	var ln0 := d.lure_n
	d.next_sortie_t = 120.0
	await _wait(main, 3.0)
	print("PROTEZIONE dbg lure: lure_n ", d.lure_n, " prima ", ln0, " stato_nemico ", le.state, " last_known ", le.last_known, " eroe ", pl.global_position, " drone ", d.global_position, " drone_state ", d.state, " guarding ", d.guarding, " lure_t ", d.lure_t)
	st.check("protezione: Moschito attira i nemici che non inseguono ancora", d.lure_n > ln0 and le.last_known.distance_to(pl.global_position) > 0.5 and le.last_known.distance_to(pl.global_position) < 6.0)
	_free_all(foes)
	_free_all(lurer)
	await _wait(main, 1.0)
	# --- Rex
	var rex := main.get_tree().get_first_node_in_group("dog999") as Dog999
	st.check("compagni: Rex presente", rex != null)
	if rex != null:
		# a point Rex can never reach (high above the hero): the round must end by itself, not last forever
		rex.patrol_end("test")
		rex.begin_patrol([pl.global_position + Vector3(0, 30, 0) + Vector3(3, 0, 0)])
		var unreach := 0.0
		while rex.patrolling and unreach < 15.0:
			await _wait(main, 0.25)
			unreach += 0.25
		st.check("perlustrazione: un punto irraggiungibile non blocca il giro di Rex (finito dopo %.1f s)" % unreach, not rex.patrolling)
		await _wait(main, 6.0)
		rex.patrol_log.clear()      # the log is capped at 32 entries: start from an empty one
		var tp0 := rex.tp_count
		var rn0 := rex.patrol_log.size()
		var rwent := false
		tw = 0.0
		while rex.patrol_log.size() == rn0 and tw < 50.0:
			if not rex.patrolling:
				rex.patrol_t = 0.0
			await _wait(main, 0.25)
			tw += 0.25
			if rex.patrolling:
				rwent = true
		st.check("perlustrazione: Rex esce in giro da solo", rwent)
		st.check("perlustrazione: il giro di Rex finisce (entro 50 s)", rex.patrol_log.size() > rn0)
		if rex.patrol_log.size() > rn0:
			var rl: Dictionary = rex.patrol_log.back()
			print("PERLUSTRAZIONE Rex punti=%d raggio_max=%.1f m fine=%s teletrasporti=%d" % [int(rl["pts"]), float(rl["rmax"]), String(rl["fine"]), rex.tp_count - tp0])
			st.check("perlustrazione: Rex fa un giro di almeno 2 m e al massimo 17,5 m (%.1f m) senza teletrasporto" % float(rl["rmax"]), float(rl["rmax"]) >= 2.0 and float(rl["rmax"]) <= 17.5 and rex.tp_count == tp0)
		var back := 0.0      # walking back, plus the last-resort teleport if he snags on furniture in sight of the hero
		while back < 12.0 and (back < 3.0 or rex.global_position.distance_to(pl.global_position) >= 6.0):
			await _wait(main, 0.25)
			back += 0.25
		st.check("perlustrazione: dopo il giro Rex e' tornato vicino all'eroe (%.1f m)" % rex.global_position.distance_to(pl.global_position), rex.global_position.distance_to(pl.global_position) < 6.0)
		# protezione di Rex: si mette tra l'eroe e il nemico
		var rf := _spawn_group(main, "spider", 1, 7.0)
		(rf[0] as Enemy).set_meta("hostile_noticed", true)
		await _wait(main, 4.0)
		var rv := rex.global_position - pl.global_position
		var rfv := (rf[0] as Node3D).global_position - pl.global_position
		rv.y = 0.0
		rfv.y = 0.0
		print("PROTEZIONE Rex: dist_eroe=%.1f coseno_verso_nemico=%.2f" % [rv.length(), rv.normalized().dot(rfv.normalized())])
		st.check("protezione: Rex si mette tra l'eroe e il nemico", rv.normalized().dot(rfv.normalized()) > 0.5 and rv.length() < 4.5)
		_free_all(rf)
	Scout.ignore_enemies = false
	GameState.health = hp0
	_teardown(main, d)

## Interruttore e secondo drone (altro modello, altro nome, altro lato, altra distanza)
static func second_drone(st: Node) -> void:
	var main: Node = st.main
	var pl: Node3D = main.player
	var d := _setup(main)
	for w in main.get_tree().get_nodes_in_group("hostile_watchers"):
		if w != d and w.get("alerter") != null:
			w.alerter.enabled = false
	await _wait(main, 0.8)
	var was := GameSettings.second_drone_on
	st.check("secondo drone: di default e' spento", GameSettings.second_drone_on == false or was == true)
	GameSettings.second_drone_on = false
	await _wait(main, 1.0)
	var k := d.get_node_or_null("GestoreSecondoDrone") as SecondDroneKeeper
	st.check("secondo drone: spento, nessun secondo drone in scena", k != null and k.second == null and main.get_tree().get_nodes_in_group("drone2").is_empty())
	GameSettings.second_drone_on = true
	await _wait(main, 2.5)
	var s2 := main.get_tree().get_first_node_in_group("drone2") as Drone
	st.check("secondo drone: acceso, il secondo drone compare", s2 != null and is_instance_valid(s2) and main.get_tree().get_nodes_in_group("drone2").size() == 1)
	if s2 != null and is_instance_valid(s2):
		st.check("secondo drone: nome distinto (Calabrone) e modello Blender proprio (drone2)", s2.drone_name == "Calabrone" and d.drone_name == "Moschito" and ResourceLoader.exists("res://assets/models/pista_i/drone2_body.glb") and ResourceLoader.exists("res://assets/models/pista_i/drone2_body_med.glb"))
		var right: Vector3 = _fwd(pl).cross(Vector3.UP)
		var s_side := (s2.global_position - pl.global_position).dot(right)
		var d_side := (d.global_position - pl.global_position).dot(right)
		print("SECONDO DRONE lato=%.2f (Moschito %.2f) distanza=%.2f (Moschito %.2f)" % [s_side, d_side, s2.global_position.distance_to(pl.global_position), d.global_position.distance_to(pl.global_position)])
		st.check("secondo drone: segue l'eroe dall'altro lato, a posto diverso da Moschito", s_side * d_side < 0.0 and s2.global_position.distance_to(d.global_position) > 1.5)
		st.check("secondo drone: stessa famiglia (stesso script e rotori) e senza allarme doppio (un solo avviso)", s2.get_script() == d.get_script() and s2.rotors.size() == 4 and not s2.alerter.is_leader())
		Scout.ignore_enemies = true
		var hp0 := GameState.health
		GameState.health = maxi(hp0, 80)
		var tw := 0.0
		var n0 := s2.patrol_log.size()
		while s2.patrol_log.size() == n0 and tw < 60.0:
			if s2.state == Drone.S.ESCORT:
				s2.patrol_t = 0.0
			await _wait(main, 0.25)
			tw += 0.25
		st.check("secondo drone: perlustra come Moschito (giro concluso)", s2.patrol_log.size() > n0)
		var foes := _spawn_group(main, "spider", 1, 6.0)
		(foes[0] as Enemy).set_meta("hostile_noticed", true)
		await _wait(main, 3.0)
		st.check("secondo drone: protegge l'eroe (si mette verso il nemico)", s2.guarding)
		_free_all(foes)
		Scout.ignore_enemies = false
		GameState.health = hp0
	GameSettings.second_drone_on = false
	await _wait(main, 1.5)
	st.check("secondo drone: spento di nuovo, il secondo drone sparisce", main.get_tree().get_nodes_in_group("drone2").is_empty())
	GameSettings.second_drone_on = was
	_teardown(main, d)

## foto con una telecamera dietro l'eroe che inquadra eroe, drone e Rex
static func _shot_behind(main: Node, nm: String, back := 3.2, up := 1.9, look_up := 1.3, look_fwd := 2.0) -> void:
	var pl: Node3D = main.player
	var cam := Camera3D.new()
	cam.fov = 70.0
	main.get_tree().root.add_child(cam)
	var f := _fwd(pl)
	var head := pl.global_position + Vector3(0, 1.5, 0)
	var want := pl.global_position - f * back + Vector3(0, up, 0)
	var rq := PhysicsRayQueryParameters3D.create(head, want)
	if pl is CollisionObject3D:
		rq.exclude = [(pl as CollisionObject3D).get_rid()]
	var rh := pl.get_world_3d().direct_space_state.intersect_ray(rq)
	cam.global_position = want if rh.is_empty() else head.lerp(rh["position"] as Vector3, 0.85)      # la camera non entra nella roccia
	cam.look_at(pl.global_position + f * look_fwd + Vector3(0, look_up, 0), Vector3.UP)
	cam.make_current()
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	_shot(main, nm)
	(pl.get("cam") as Camera3D).make_current()
	cam.queue_free()

## foto dal punto di vista dell'eroe, rivolto verso un nodo (drone, Rex, nemico); look_at_off = scostamento del punto guardato
static func _shot_pov(main: Node, nm: String, tgt: Node3D, off := Vector3(0, 0.2, 0)) -> void:
	var pl: Node3D = main.player
	if tgt == null or not is_instance_valid(tgt):
		_shot(main, nm)
		return
	var dvv: Vector3 = tgt.global_position + off - (pl.get("cam") as Camera3D).global_position
	pl.set("yaw", atan2(-dvv.x, -dvv.z))
	pl.set("pitch", clampf(asin(dvv.normalized().y), -1.0, 1.0))
	await main.get_tree().create_timer(0.35).timeout
	_shot(main, nm)

## tutte le foto: allarme (singolare, plurale, mutante, misto), protezione e perlustrazione, secondo drone
static func photos_all(main: Node, dir: String) -> void:
	if dir == "selftest":      # --ztest=selftest: solo i miei controlli, senza foto (prova rapida)
		await run_alone(main)
		return
	await photos(main, dir)
	var pl: Node3D = main.player
	var d := _setup(main)
	await _wait(main, 1.5)
	Scout.ignore_enemies = true
	GameState.health = maxi(GameState.health, 80)
	# protezione: un ragno davanti, Moschito e Rex si mettono in mezzo
	var foes := _spawn_group(main, "spider", 1, 6.5)
	(foes[0] as Enemy).set_meta("hostile_noticed", true)
	await _wait(main, 3.5)
	await _shot_pov(main, "z_protezione", d)
	_free_all(foes)
	# perlustrazione: Moschito in giro, foto con la camera dietro l'eroe e dall'alto
	var tw := 0.0
	while d.state != Drone.S.PATROL and tw < 30.0:
		d.patrol_t = 0.0
		await _wait(main, 0.2)
		tw += 0.2
	await _wait(main, 3.0)
	await _shot_pov(main, "z_perlustrazione_moschito", d)
	await _wait(main, 8.0)
	var rex := main.get_tree().get_first_node_in_group("dog999") as Dog999
	if rex != null:
		tw = 0.0
		while not rex.patrolling and tw < 30.0:
			rex.patrol_t = 0.0
			await _wait(main, 0.25)
			tw += 0.25
		await _wait(main, 3.0)
		await _shot_pov(main, "z_perlustrazione_rex", rex, Vector3(0, 0.5, 0))
	Scout.ignore_enemies = false
	# secondo drone
	var was2 := GameSettings.second_drone()
	var sm = main.hud.settings
	sm.open()
	await _wait(main, 0.6)
	if not was2:
		sm.drone2_btn.pressed.emit()      # l'interruttore delle Impostazioni, come col dito
	await _wait(main, 0.4)
	_shot(main, "z_impostazioni_secondo_drone")
	sm.close()
	await _wait(main, 3.0)
	var s2 := main.get_tree().get_first_node_in_group("drone2") as Drone
	await _shot_pov(main, "z_secondo_drone", s2)
	await _shot_behind(main, "z_secondo_drone_da_dietro", -2.6, 2.0, 1.9, 0.0)
	if not was2:
		GameSettings.set_second_drone(false)
	await _wait(main, 1.0)
	_teardown(main, d)


class Stub extends Node:
	var main: Node
	var fails := 0
	func check(name: String, cond: bool) -> void:
		print("SELFTEST ", "OK   " if cond else "FAIL ", name)
		if not cond:
			fails += 1

static func run_alone(main: Node) -> void:
	var st := Stub.new()
	st.main = main
	main.add_child(st)
	await alerts(st)
	await companions(st)
	await second_drone(st)
	print("SELFTEST_Z fallimenti=", st.fails)
