extends RefCounted
## Ragni nuovi (soffitto, sputatore, bozzolo, cacciatore). Dentro --selftest, oppure da sola con DAX_ONLY_CY=1 --selftest --level=1.

static func _wait(st: Node, s: float) -> void:
	await st.get_tree().create_timer(s).timeout

static func _ck(st: Node, name: String, ok: bool, detail := "") -> void:
	if not ok and detail != "":
		print("SELFTEST dbg ", name, ": ", detail)
	st.check(name, ok)

static func run(st: Node, cv: Convoy, pl: Node3D) -> void:
	var bt: Node = cv.get_node_or_null("MinacceBase")
	if bt == null:
		_ck(st, "ragni nuovi: nodo delle minacce presente", false)
		return
	var keep_pos: Vector3 = pl.global_position
	var keep_hp: int = GameState.health
	var keep_auto: bool = bt.auto
	bt.auto = false
	var keep_nofire := Dog999.no_fire      # nel giro completo una prova precedente riaccende le armi dei compagni: abbattevano i ragnetti prima del morso
	var keep_offensive := GameState.drone_offensive
	Dog999.no_fire = true
	GameState.drone_offensive = false
	for e in st.get_tree().get_nodes_in_group("enemies"):
		e.take_damage(999)
	bt.zone("")
	var zones: Array = bt.zones.filter(func(z): return z["type"] in ["ceiling", "spitter", "cocoon", "hunter"])
	var types := zones.map(func(z): return z["type"])
	_ck(st, "ragni nuovi: 3 del soffitto, 2 sputatori, 2 bozzoli, 2 cacciatori", types.count("ceiling") == 3 and types.count("spitter") == 2 and types.count("cocoon") == 2 and types.count("hunter") == 2)
	_ck(st, "ragni nuovi: valori dalla tabella gamedata/enemies.txt", int(Enemy.stats("spitter").get("hp", 0)) == 3 and int(Enemy.stats("hunter").get("hp", 0)) == 8 and int(Enemy.stats("cocoon").get("hp", 0)) == 4 and int(Enemy.stats("spiderling").get("dmg", 0)) == 2 and DumDum.rule("spiderling") == "explode")
	var bad: Array = []
	var safe: Array = []
	for z in zones:
		var p: Vector3 = bt.gpt(z, 0)
		var nd := float(bt.nearest_door(cv, p)[0])
		pl.teleport(p + Vector3(0, 0.1, 0), 0.0, 0.0)
		if pl.in_rest_area():      # anche stazione e sala giochi, dove ora si spara, restano senza nidi
			safe.append(z["name"])
		if nd < bt.DOOR_CLEAR or not bt.space_free(p):
			bad.append("%s porta %.2f" % [z["name"], nd])
		print("SELFTEST dbg ragni ", z["name"], " ", cv.to_local(p), " porta ", "%.2f" % nd)
	_ck(st, "ragni nuovi: tutti lontano dalle porte (%.1f m) e in spazio libero" % bt.DOOR_CLEAR, bad.is_empty(), str(bad))
	_ck(st, "ragni nuovi: nessuno in una zona sicura", safe.is_empty(), str(safe))
	for z in zones:
		var at: Vector3 = bt.gpt(z, 0)
		var room: Vector3 = (z["frame"] as Node3D).to_global(cv.room_pts[z["room"]][1])
		var back := room - at
		back.y = 0.0
		if back.length() < 0.5:
			back = Vector3(2.0, 0.0, 0.0)
		GameState.health = 100
		pl.teleport(at + back.normalized() * 12.0 + Vector3(0, -40.0, 0), 0.0, 0.0)      # fuori vista mentre nasce
		var e: Enemy = bt.spawn(z, pl)
		var near := at + back.limit_length(2.2) + Vector3(0, 0.05, 0)
		match z["type"]:
			"ceiling":
				var sp: ClimbSpider = z.get("node")
				_ck(st, "%s: appeso in alto" % z["name"], sp != null and sp.global_position.y > at.y + 1.5 and sp.up.y < -0.5, "" if sp == null else str(sp.global_position.y - at.y))
				if sp == null:
					continue
				pl.teleport(at + Vector3(0, 0.05, 0), 0.0, 0.0)
				for k in 30:
					await _wait(st, 0.2)
					if sp.bites > 0:
						break
				_ck(st, "%s: cade sull'eroe e morde poco" % z["name"], sp.bites > 0 and GameState.health < 100 and GameState.health >= 90, "morsi %d vita %d modo %d" % [sp.bites, GameState.health, sp.mode])
				(sp.hitbox as StaticBody3D).call("take_damage", 1)
				await _wait(st, 0.1)
				_ck(st, "%s: un colpo lo uccide" % z["name"], not is_instance_valid(sp))
			"spitter":
				e.target = pl
				var far := at + back.limit_length(5.0) + Vector3(0, 0.05, 0)
				pl.teleport(far, 0.0, 0.0)
				e.look_at(Vector3(far.x, e.global_position.y, far.z), Vector3.UP)
				var low := [GameState.health]      # La salute puo' risalire subito (cassetta sotto i piedi): si guarda il minimo toccato
				var watch := func() -> void: low[0] = mini(int(low[0]), GameState.health)
				GameState.changed.connect(watch)
				for k in 30:
					await _wait(st, 0.2)
					if int(e.get("hits")) > 0:
						break
				GameState.changed.disconnect(watch)
				_ck(st, "%s: mira e colpisce a distanza con il getto" % z["name"], int(e.get("shots")) >= 1 and int(e.get("hits")) >= 1 and int(low[0]) < 100 and e.global_position.distance_to(pl.global_position) > 1.2, "getti %d a segno %d dist %.1f vita min %d ora %d god %s" % [int(e.get("shots")), int(e.get("hits")), e.global_position.distance_to(pl.global_position), int(low[0]), GameState.health, GameState.god])
				e.take_damage(999)
				await _wait(st, 0.2)
				_ck(st, "%s: muore" % z["name"], e.state == Enemy.S.DEAD and e.collision_layer == 0)
			"hunter":
				var d0 := 4.0
				var q := at + back.limit_length(d0) + Vector3(0, 0.05, 0)
				pl.teleport(q, 0.0, 0.0)
				e.look_at(Vector3(q.x, e.global_position.y, q.z), Vector3.UP)
				for k in 30:
					await _wait(st, 0.2)
					if GameState.health < 100:
						break
				_ck(st, "%s: insegue e morde" % z["name"], GameState.health < 100, "stato %d dist %.1f" % [e.state, e.global_position.distance_to(pl.global_position)])
				_ck(st, "%s: resta nella stanza, sul pavimento" % z["name"], absf(e.global_position.y - at.y) < 0.6)
				var h0 := e.hp
				e.take_damage(2)
				var alive := e.hp == h0 - 2 and e.state != Enemy.S.DEAD
				e.take_damage(999)
				_ck(st, "%s: regge piu' colpi, poi muore" % z["name"], alive and e.state == Enemy.S.DEAD)
			"cocoon":
				var c: StaticBody3D = z.get("node")
				await _wait(st, 0.6)
				_ck(st, "%s: fermo e chiuso finche' l'eroe e' lontano" % z["name"], not bool(c.get("done")) and (c.get("brood") as Array).is_empty())
				pl.teleport(near, 0.0, 0.0)
				for k in 20:
					await _wait(st, 0.2)
					if bool(c.get("done")):
						break
				var brood: Array = c.get("brood")
				_ck(st, "%s: all'avvicinarsi libera 3-4 ragnetti" % z["name"], brood.size() >= 3 and brood.size() <= 4 and (brood[0] as Enemy).dmg == 2, str(brood.size()))
				var h1 := GameState.health
				await _wait(st, 3.0)
				_ck(st, "%s: i ragnetti mordono" % z["name"], GameState.health < h1, str(brood.map(func(b): return [snappedf((b as Enemy).global_position.distance_to(pl.global_position), 0.01), (b as Enemy).state, (b as Enemy).can_see()])) + " eroe " + str(cv.to_local(pl.global_position)))
				var inside := brood.all(func(b): return absf((b as Enemy).global_position.y - at.y) < 1.2)
				_ck(st, "%s: i ragnetti restano sul pavimento" % z["name"], inside, str(brood.map(func(b): return [snappedf((b as Enemy).global_position.y - at.y, 0.01), cv.to_local((b as Enemy).global_position), (b as Enemy).state])) + " eroe " + str(cv.to_local(pl.global_position)))      # fallisce di rado: servono quote e posizioni
				for b in brood:
					(b as Enemy).take_damage(999)
				var c2: StaticBody3D = bt.Cocoon.create(cv, pl)      # distrutto da lontano: nessun ragnetto
				pl.teleport(at + Vector3(0, -40.0, 0), 0.0, 0.0)
				cv.level.add_child(c2)
				c2.global_position = at + Vector3(0, 8.0, 0)
				c2.call("take_damage", 99)
				_ck(st, "%s: si distrugge sparando, senza ragnetti" % z["name"], bool(c2.get("done")) and (c2.get("brood") as Array).is_empty() and c2.collision_layer == 0)
				c2.queue_free()
		for n in st.get_tree().get_nodes_in_group("enemies"):
			n.take_damage(999)
	for z in bt.zones:
		if z in zones and z.get("node") != null and is_instance_valid(z["node"]):
			(z["node"] as Node).queue_free()
		z["spawned"] = false
	bt.auto = keep_auto
	Dog999.no_fire = keep_nofire
	GameState.drone_offensive = keep_offensive
	GameState.health = keep_hp
	pl.teleport(keep_pos, 0.0, 0.0)
