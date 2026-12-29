extends RefCounted
## Inseguitori e sentinelle russe, e porte mai ostruite dai nemici. Dentro --selftest, oppure da sola con DAX_ONLY_BT=1 --selftest --level=1.

static func _wait(st: Node, s: float) -> void:
	await st.get_tree().create_timer(s).timeout

static func run(st: Node, cv: Convoy, pl: Node3D) -> void:
	var bt: Node = cv.get_node_or_null("MinacceBase")
	if bt == null:
		st.check("minacce nella base: nodo presente", false)
		return
	var keep_pos: Vector3 = pl.global_position
	var keep_hp: int = GameState.health
	for e in st.get_tree().get_nodes_in_group("enemies"):
		e.take_damage(999)
	bt.zone("")
	var zones: Array = bt.zones
	var types := zones.map(func(z): return z["type"])
	st.check("minacce nella base: 2 inseguitori () e 3 sentinelle russe ()", types.count("chaser") == 2 and types.count("sentinel") == 3)
	st.check("porte: l'elenco delle porte da lasciare libere non e' vuoto", bt.door_points(cv).size() >= 10)
	# nessun punto di nascita o di ronda davanti a una porta o dentro un arredo
	var bad: Array = []
	for z in zones:
		var n: int = (z["pts"] as Array).size()
		for i in n:
			var p: Vector3 = bt.gpt(z, i)
			if float(bt.nearest_door(cv, p)[0]) < bt.DOOR_CLEAR or not bt.space_free(p):
				bad.append("%s/%d" % [z["name"], i])
		if n == 2:      # tutta la ronda
			for k in 25:
				var q: Vector3 = bt.gpt(z, 0).lerp(bt.gpt(z, 1), float(k) / 24.0)
				if float(bt.nearest_door(cv, q)[0]) < bt.DOOR_CLEAR or not bt.space_free(q):
					bad.append("%s ronda %d" % [z["name"], k])
					break
	print("SELFTEST dbg minacce, punti non validi: ", bad)
	st.check("porte e arredi: nascite e ronde degli inseguitori e delle sentinelle a %.1f m dalle porte e in spazio libero" % bt.DOOR_CLEAR, bad.is_empty())
	var zm: MutantZones = cv.mutants
	if zm.zones.is_empty():
		zm._ready_z = zm._define()
	var near: Array = []
	for z in zm.zones:
		for p in z["pts"]:
			var d := float(bt.nearest_door(cv, (z["frame"] as Node3D).to_global(p))[0])
			if d < bt.DOOR_CLEAR:
				near.append("%s %.2f m" % [z["name"], d])
	print("SELFTEST dbg mutanti fissi vicino a porte: ", near)
	st.check("porte: nessun mutante fisso nasce davanti a una porta", near.is_empty())
	var safe: Array = []      # nessuna minaccia nei luoghi tranquilli
	for z in zones:
		pl.teleport(bt.gpt(z, 0) + Vector3(0, 0.1, 0), 0.0, 0.0)
		if pl.in_rest_area():      # campo base, stazione, sala giochi: nessuna minaccia
			safe.append(z["name"])
	st.check("minacce nella base: nessuna in stazione, sala giochi o campo base", safe.is_empty())
	# inseguitore: nasce da solo quando l'eroe e' avanti, alle spalle, e insegue
	var zc: Dictionary = bt.zone("inseguitore_sala1")
	var fr: Node3D = zc["frame"]
	pl.teleport(fr.to_global(zc["trig"]) + Vector3(0, 0.1, 0), 0.0, 0.0)
	await _wait(st, 0.3)
	bt.auto = true
	for k in 20:
		await _wait(st, 0.2)
		if zc["spawned"]:
			break
	bt.auto = false
	var ch: Enemy = zc["enemy"]
	st.check("inseguitore: compare da solo alle spalle nella sala 1 e insegue", ch != null and ch.kind == "mutant" and ch.state == Enemy.S.CHASE)
	if ch != null:
		var d0 := ch.global_position.distance_to(pl.global_position)
		await _wait(st, 1.5)
		st.check("inseguitore: si avvicina all'eroe", ch.global_position.distance_to(pl.global_position) < d0 - 1.0)
		ch.take_damage(999)
	# sentinelle: ronda, scarica, riparo, morte
	for z in zones:
		if z["type"] != "sentinel":
			continue
		var at: Vector3 = bt.gpt(z, 0)
		var s: Enemy = bt.spawn(z, pl)
		s.target = null      # senza bersaglio: solo la ronda
		await _wait(st, 3.0)
		st.check("%s: fa la ronda (si muove dal punto di partenza) e resta lontana dalle porte" % z["name"], s.global_position.distance_to(at) > 1.0 and float(bt.nearest_door(cv, s.global_position)[0]) >= bt.DOOR_PUSH)
		st.check("%s: resta in piedi sul pavimento" % z["name"], absf(s.global_position.y - at.y) < 0.6)
		s.target = pl
		var tp: Vector3 = s.global_position + (bt.gpt(z, 1) - s.global_position).limit_length(3.0)
		if tp.distance_to(s.global_position) < 2.0:
			tp = bt.gpt(z, 0)
		GameState.health = 100
		pl.teleport(tp + Vector3(0, 0.05, 0), 0.0, 0.0)
		s.look_at(Vector3(tp.x, s.global_position.y, tp.z), Vector3.UP)
		for k in 25:
			await _wait(st, 0.2)
			if GameState.health < 100:
				break
		st.check("%s: vede l'eroe e lo colpisce con la scarica" % z["name"], int(s.get("shots")) >= 1 and GameState.health < 100)
		var n0: int = s.get("shots")
		var wall := StaticBody3D.new()      # un muro di prova a meta' strada
		var wcs := CollisionShape3D.new()
		var wbs := BoxShape3D.new()
		wbs.size = Vector3(3.0, 3.0, 0.15)
		wcs.shape = wbs
		wall.add_child(wcs)
		cv.level.add_child(wall)
		var mid := (s.global_position + pl.global_position) * 0.5 + Vector3(0, 1.2, 0)
		var to := pl.global_position - s.global_position
		to.y = 0.0
		wall.global_transform = Transform3D(Basis.looking_at(to.normalized()), mid)
		await st.get_tree().physics_frame
		await st.get_tree().physics_frame
		n0 = s.get("shots")
		s.call("_fire")
		st.check("%s: senza linea di tiro non colpisce" % z["name"], int(s.get("shots")) == n0)
		wall.queue_free()
		var h0 := s.hp
		s.take_damage(2)
		var alive := s.state != Enemy.S.DEAD and s.hp == h0 - 2
		s.take_damage(999)
		await _wait(st, 0.3)
		st.check("%s: regge piu' colpi, poi si spegne e non blocca il passaggio" % z["name"], alive and s.state == Enemy.S.DEAD and s.collision_layer == 0 and not s.is_in_group("enemies"))
	st.check("sentinella: valori dalla tabella gamedata/enemies.txt", int(Enemy.stats("sentinel").get("hp", 0)) == 10 and DumDum.rule("sentinel") == "x3")
	# rete di sicurezza: un mutante fermo davanti a una porta si sposta
	var zl: Dictionary = bt.zone("inseguitore_sala1")
	var door := Vector3.ZERO
	for p in bt.door_points(cv):
		var nd := (zl["frame"] as Node3D).to_global(zl["pts"][0]).distance_to(p)
		if door == Vector3.ZERO or nd < (zl["frame"] as Node3D).to_global(zl["pts"][0]).distance_to(door):
			door = p
	var m := cv._spawn("mutant", cv.to_local(door), false)
	m.global_position = door + Vector3(0, 0.05, 0) + ((zl["frame"] as Node3D).to_global(zl["pts"][0]) - door).normalized() * 0.4
	m.target = null
	await _wait(st, 5.0)
	var dd := float(bt.nearest_door(cv, m.global_position)[0])
	print("SELFTEST dbg porta liberata: distanza ", dd)
	st.check("porte: un mutante fermo nel vano si sposta da solo", dd >= bt.DOOR_PUSH)
	m.take_damage(999)
	for e in st.get_tree().get_nodes_in_group("enemies"):
		e.take_damage(999)
	for z in zones:
		z["spawned"] = false
	GameState.health = keep_hp
	pl.teleport(keep_pos, 0.0, 0.0)
