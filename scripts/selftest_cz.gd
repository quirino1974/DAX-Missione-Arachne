extends RefCounted
## Ricognizione, rapporto sulle forme di vita e protezione dell'eroe di Rex e Moschito con nemici veri (inseguitori, sentinelle, ragni).
## Da sola: DAX_ONLY_CZ=1 -- --selftest --level=1. Foto (senza --headless): DAX_CZ_SHOTS=<cartella assoluta>.

static var said: Array = []

static func _wait(st: Node, s: float) -> void:
	await st.get_tree().create_timer(s).timeout

static func _cos(a: Vector3, b: Vector3) -> float:
	a.y = 0.0
	b.y = 0.0
	return a.normalized().dot(b.normalized())

static func _raw() -> Array:
	return said.filter(func(t: String): return t.contains("MSG_") or t.contains("HOSTILE_"))

static func _calm(d: Drone, rex: Dog999, pl: Node3D) -> void:
	d.reset_state()
	d.next_sortie_t = 200.0
	d.patrol_t = 200.0
	d.warned.clear()
	rex.patrol_end("prova")
	rex.patrol_t = 200.0
	rex.teleport_near()

static func _kill_all(st: Node) -> void:
	for e in st.get_tree().get_nodes_in_group("enemies"):
		e.take_damage(9999)

static func run(st: Node, cv: Convoy, pl: Node3D) -> void:
	var main: Node = st.main
	var bt: Node = cv.get_node_or_null("MinacceBase")
	var d := st.get_tree().get_first_node_in_group("drone") as Drone
	var rex := st.get_tree().get_first_node_in_group("dog999") as Dog999
	st.check("minacce, Moschito e Rex presenti", bt != null and d != null and rex != null)
	if bt == null or d == null or rex == null:
		return
	SelftestZ.photo_dir = OS.get_environment("DAX_CZ_SHOTS")
	said.clear()
	var rec := func(t: String): said.append(t)
	GameState.message.connect(rec)
	var god0 := GameState.god
	GameState.god = true
	GameState.health = 100
	GameState.drone_offensive = false
	GameState.torch_on = OS.has_environment("DAX_CZ_SHOTS")
	GameState.battery = 1.0
	_kill_all(st)
	bt.zone("")
	# --- protezione: ogni inseguitore e sentinella
	for z in bt.zones.duplicate():
		if not (z["type"] in ["chaser", "sentinel"]):
			continue
		_kill_all(st)      # un solo nemico alla volta
		var nm: String = z["name"]
		var p0: Vector3 = bt.gpt(z, 0)
		var back: Vector3 = (z["frame"] as Node3D).to_global(z["trig"]) - p0
		if (z["pts"] as Array).size() == 2:
			back = bt.gpt(z, 1) - p0
		back.y = 0.0
		if back.length() < 0.5:
			back = Vector3(3.0, 0.0, 0.0)
		var at := p0 + back.normalized() * 5.0 if (z["pts"] as Array).size() == 1 else p0 + back.limit_length(4.0)
		var look := p0 - at
		pl.teleport(at + Vector3(0, 0.15, 0), atan2(-look.x, -look.z), -0.08)
		await _wait(st, 0.4)
		_calm(d, rex, pl)
		await _wait(st, 0.6)
		_kill_all(st)      # il teletrasporto puo' far nascere i mutanti fissi della stanza
		rex.teleport_near()
		await _wait(st, 0.2)
		said.clear()
		var e: Enemy = bt.spawn(z, pl)
		e.hp = 9999
		e.max_hp = 9999
		e.state = Enemy.S.IDLE
		e.set_physics_process(false)      # fermo: si misura il posto preso dai compagni
		await _wait(st, 3.5)
		var tf := e.global_position - pl.global_position
		var dv := d.global_position - pl.global_position
		var rv := rex.global_position - pl.global_position
		var sees_rex: bool = rex._best_target() == e
		print("CZ ", nm, ": nemico a %.1f m; Moschito guarding=%s cos=%.2f dist=%.1f; Rex vede=%s cos=%.2f dist=%.1f" % [tf.length(), str(d.guarding), _cos(dv, tf), dv.length(), str(sees_rex), _cos(rv, tf), rv.length()])
		print("CZ ", nm, " messaggi: ", said)
		print("CZ ", nm, " altri nemici entro 22 m: ", st.get_tree().get_nodes_in_group("enemies").filter(func(o): return o != e and o.global_position.distance_to(pl.global_position) < 22.0).map(func(o): return "%s %.1f" % [o.kind, o.global_position.distance_to(pl.global_position)]))
		st.check("%s: Moschito si mette tra l'eroe e il nemico" % nm, d.guarding and d.guard_foe == e and _cos(dv, tf) > 0.6 and Vector2(dv.x, dv.z).length() < 3.0)
		st.check("%s: Rex vede il nemico e si mette dalla sua parte" % nm, sees_rex and _cos(rv, tf) > 0.5 and rv.length() < 4.5)
		st.check("%s: Moschito non e' dentro un solido" % nm, not d._in_solid(d.global_position))
		await SelftestZ._shot_behind(main, "cz_prot_" + nm)
		await SelftestZ._shot_pov(main, "cz_pov_" + nm, e, Vector3(0, 0.8, 0))
		# rapporto: ricognizione sul punto del nemico
		said.clear()
		d.next_sortie_t = 200.0
		d.begin_sortie([[p0 + Vector3(0, 1.8, 0), ""]])
		for k in 40:
			await _wait(st, 0.2)
			if d.state == Drone.S.REPORT:
				break
		var got := d.state == Drone.S.REPORT
		await SelftestZ._shot_pov(main, "cz_recon_" + nm, d)
		print("CZ ", nm, " rapporto (arrivato=", got, "): ", said)
		st.check("%s: Moschito arriva sul posto e riferisce il contatto" % nm, got and said.any(func(t: String): return t.contains("contact")))
		if z["type"] == "sentinel":
			st.check("%s: la sentinella non e' contata come forma di vita" % nm, said.any(func(t: String): return t.contains("sentinel")) and not said.any(func(t: String): return t.contains("life signs")))
		st.check("%s: nessuna chiave di testo grezza a schermo %s" % [nm, str(_raw())], _raw().is_empty())
		e.take_damage(99999)
		await _wait(st, 0.5)
	# --- ricognizione: con un nemico addosso il drone non parte e, se e' fuori, rientra
	var zs: Dictionary = bt.zone("sentinella_laboratorio")
	var a0: Vector3 = bt.gpt(zs, 0)
	var a1: Vector3 = bt.gpt(zs, 1)
	var hp := a0 + (a1 - a0).limit_length(3.5)
	pl.teleport(hp + Vector3(0, 0.1, 0), atan2(-(a0 - hp).x, -(a0 - hp).z), -0.05)
	await _wait(st, 0.3)
	_calm(d, rex, pl)
	var s: Enemy = bt.spawn(zs, pl)
	s.hp = 9999
	s.set_physics_process(false)
	await _wait(st, 1.0)
	d.visited.clear()
	d.sortie_from = pl.global_position + Vector3(20, 0, 0)
	var went := false
	for k in 30:
		d.next_sortie_t = 0.0 if d.state == Drone.S.ESCORT else d.next_sortie_t
		d.sortie_from = pl.global_position + Vector3(20, 0, 0)
		await _wait(st, 0.1)
		if d.state == Drone.S.AHEAD or d.state == Drone.S.INSPECT:
			went = true
	st.check("protezione: con un nemico vicino Moschito non parte in ricognizione", not went)
	s.take_damage(99999)
	await _wait(st, 0.5)
	_calm(d, rex, pl)
	await _wait(st, 0.5)
	# --- ricognizione interrotta: se durante il volo un nemico attacca l'eroe, il drone rientra
	var zi: Dictionary = bt.zone("sentinella_ventilazione")
	var i0: Vector3 = bt.gpt(zi, 0)
	var ih: Vector3 = i0 + (bt.gpt(zi, 1) - i0).limit_length(4.0)
	pl.teleport(ih + Vector3(0, 0.1, 0), atan2(-(i0 - ih).x, -(i0 - ih).z), -0.05)
	await _wait(st, 0.3)
	_calm(d, rex, pl)
	await _wait(st, 0.3)
	d.begin_sortie([[i0 + Vector3(0, 1.8, 0), ""]])
	await _wait(st, 0.3)
	var was_out := d.state == Drone.S.AHEAD
	var att: Enemy = bt.spawn(zi, pl)
	att.hp = 9999
	att.state = Enemy.S.CHASE
	att.set_physics_process(false)
	await _wait(st, 0.3)
	st.check("ricognizione: un nemico che attacca richiama Moschito", was_out and d.state != Drone.S.AHEAD and d.state != Drone.S.INSPECT)
	att.take_damage(99999)
	await _wait(st, 0.5)
	_kill_all(st)
	# --- perlustrazione: un inseguitore vero richiama subito Rex e Moschito
	var zc: Dictionary = bt.zone("inseguitore_sala1")
	var fr: Node3D = zc["frame"]
	pl.teleport(fr.to_global(zc["trig"]) + Vector3(0, 0.1, 0), 0.0, 0.0)
	await _wait(st, 0.3)
	_calm(d, rex, pl)
	await _wait(st, 0.5)
	d.patrol_t = 0.0
	rex.patrol_t = 0.0
	var dp := false
	var rp := false
	for k in 40:
		await _wait(st, 0.1)
		dp = d.state == Drone.S.PATROL
		rp = rex.patrolling
		if dp and rp:
			break
		if not dp and d.state == Drone.S.ESCORT:
			d.patrol_t = 0.0
		if not rp:
			rex.patrol_t = 0.0
	print("CZ perlustrazione partita: Moschito=", dp, " Rex=", rp)
	var c: Enemy = bt.spawn(zc, pl)
	c.hp = 9999
	c.set_physics_process(false)
	c.global_position = pl.global_position + Vector3(0, 0, 6.0)
	await _wait(st, 0.6)
	st.check("perlustrazione: con un inseguitore vicino Moschito e Rex rientrano subito", d.state != Drone.S.PATROL and not rex.patrolling)
	await _wait(st, 3.0)
	st.check("perlustrazione: dopo il rientro Moschito protegge (guarding)", d.guarding)
	c.take_damage(99999)
	await _wait(st, 1.0)
	# --- fuoco vero: Rex e Moschito in attacco contro un inseguitore e una sentinella
	for nm2 in ["inseguitore_laboratori", "sentinella_datacenter"]:
		_kill_all(st)
		var z2: Dictionary = bt.zone(nm2)
		var q0: Vector3 = bt.gpt(z2, 0)
		var q: Vector3 = q0 + ((bt.gpt(z2, 1) - q0).limit_length(4.0) if (z2["pts"] as Array).size() == 2 else ((z2["frame"] as Node3D).to_global(z2["trig"]) - q0).limit_length(5.0))
		pl.teleport(q + Vector3(0, 0.1, 0), atan2(-(q0 - q).x, -(q0 - q).z), -0.05)
		await _wait(st, 0.3)
		_calm(d, rex, pl)
		var f: Enemy = bt.spawn(z2, pl)
		var h0 := f.hp
		Dog999.no_fire = false
		GameState.drone_offensive = true
		await _wait(st, 0.8)
		await SelftestZ._shot_behind(main, "cz_fuoco_" + nm2)
		await _wait(st, 3.0)
		Dog999.no_fire = true
		GameState.drone_offensive = false
		var left := f.hp if is_instance_valid(f) else 0
		print("CZ fuoco ", nm2, ": hp %d -> %d" % [h0, left])
		st.check("%s: Rex e Moschito in attacco lo colpiscono" % nm2, left < h0)
		if is_instance_valid(f):
			f.take_damage(99999)
		await _wait(st, 0.5)
	GameState.message.disconnect(rec)
	GameState.god = god0
