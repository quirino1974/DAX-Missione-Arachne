extends RefCounted
## I nemici muoiono col lanciafiamme (tutti i tipi) e droni d'attacco 30 s + 30 s di ricarica.
## Da solo: DAX_ONLY_FH=1 ... -- --selftest. Arena di prova sopra il livello: un pavimento, il nemico fermo davanti all'eroe.

const Sentinel := preload("res://scripts/enemy/sentinel.gd")
const Spitter := preload("res://scripts/enemy/spitter.gd")
const SpiderRig := preload("res://scripts/enemy/spider_rig.gd")
const Cocoon := preload("res://scripts/enemy/cocoon.gd")
const Save := preload("res://scripts/save/save_game.gd")
const BASE := Vector3(0, 300, 0)
const TMAX := 12.0

static func run(st: Node, cv: Convoy, pl: Node3D) -> void:
	if OS.get_environment("DAX_FH_SHOTS") != "":      # solo foto (con finestra)
		await _shots(st, cv, pl, OS.get_environment("DAX_FH_SHOTS"))
		return
	await _flame(st, cv, pl)
	await _drones(st)

static func _box(parent: Node3D, pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	parent.add_child(b)
	b.global_position = pos
	return b

static func _make(kind: String, cv: Convoy, pl: Node3D, arena: Node3D, pos: Vector3) -> Node3D:
	var n: Node3D
	match kind:
		"rat", "spider", "exmember", "mutant":
			n = Enemy.make(kind, cv, pl)
		"spiderling":
			n = Enemy.make("spider", cv, pl)
			var s := Enemy.stats("spiderling")
			n.set("hp", int(s["hp"]))
			((n as Enemy).rig["rig"] as Node3D).scale = Vector3.ONE * Enemy.SPIDER_SCALE * 0.55
		"hunter":
			n = SpiderRig.hunter(cv, pl)
		"spitter":
			n = Spitter.create(cv, pl)
		"sentinel":
			n = Sentinel.create(cv, pl, pos, pos + Vector3(1, 0, 0))
		"cocoon":
			n = Cocoon.create(cv, pl)
			n.set("trigger", 0.0)      # non si apre da solo durante la prova
		"ceiling":
			n = ClimbSpider.make(0.2)
			(n as ClimbSpider).want_speed = 0.0
			(n as ClimbSpider).up = Vector3.UP      # appoggiato a terra (di suo parte dal soffitto)
		"egg_a", "cocoon_egg":
			n = NestEgg.make("egg_a" if kind == "egg_a" else "cocoon")
		"web":
			n = NestWeb.new()
		"nest":
			n = EggNest.make()
	arena.add_child(n)
	n.global_position = pos
	if n is Enemy:
		n.set_physics_process(false)      # fermo davanti all'eroe: si misura il getto, non l'IA
		(n as Enemy).frozen = false
	return n

static func _dead(n: Variant) -> bool:
	if not is_instance_valid(n):
		return true
	if n is Enemy:
		return (n as Enemy).state == Enemy.S.DEAD
	if n is ClimbSpider:
		return not (n as ClimbSpider).alive
	if n is NestEgg:
		return (n as NestEgg).state == NestEgg.St.BURST or (n as NestEgg).state == NestEgg.St.CHARRED
	if n is EggNest:
		return (n as EggNest).dead
	if n is NestWeb:
		return (n as NestWeb).is_queued_for_deletion()
	return bool(n.get("done"))

## secondi di getto continuo per uccidere (-1 = sopravvive TMAX secondi); aimed = mira sul bersaglio, altrimenti sguardo orizzontale
static func _kill_time(st: Node, pl: Node3D, n: Node3D, center_y: float, aimed: bool) -> float:
	var cam: Camera3D = pl.cam
	var d := n.global_position + Vector3(0, center_y, 0) - cam.global_position
	pl.yaw = atan2(-d.x, -d.z)
	pl.pitch = atan2(d.y, Vector2(d.x, d.z).length()) if aimed else 0.0
	await st.get_tree().create_timer(0.15).timeout
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < TMAX * 1000.0:
		if _dead(n):
			return (Time.get_ticks_msec() - t0) * 0.001
		GameState.mags[GameState.Weapon.FLAME] = 100
		GameState.health = GameState.MAX_HEALTH
		pl.cooldown = 0.0
		pl.try_fire()
		await st.get_tree().create_timer(0.11).timeout
	return (Time.get_ticks_msec() - t0) * 0.001 if _dead(n) else -1.0

static func _flame(st: Node, cv: Convoy, pl: Node3D) -> void:
	# nel giro completo una prova precedente riaccende le armi di Rex, che aggira il muro e abbatte i bersagli: qui si misura solo il getto
	var keep_nofire := Dog999.no_fire
	Dog999.no_fire = true
	var arena := Node3D.new()
	arena.name = "ArenaFH"
	cv.level.add_child(arena)
	_box(arena, BASE + Vector3(0, -0.5, 0), Vector3(30, 1, 30))
	var had := GameState.has_flame
	var wp := GameState.weapon
	GameState.has_flame = true
	GameState.weapon = GameState.Weapon.FLAME
	GameState.weapon_changed.emit()
	pl.teleport(BASE + Vector3(0, 0.05, 0), 0.0)
	await st.get_tree().create_timer(1.0).timeout
	# tipo, altezza del centro, distanze
	var kinds := [["rat", 0.35], ["spider", 0.15], ["spiderling", 0.08], ["exmember", 0.9], ["mutant", 0.9], ["hunter", 0.35], ["spitter", 0.25],
		["sentinel", 0.8], ["cocoon", 0.4], ["ceiling", 0.1], ["egg_a", 0.3], ["cocoon_egg", 0.7], ["web", 0.15], ["nest", -0.8]]
	for k in kinds:
		for dist in [1.2, 4.0, 8.0]:
			var row := "DAXFH %-11s %4.1f m:" % [k[0], dist]
			for aimed in [false, true]:
				pl.teleport(BASE + Vector3(0, 0.05, 0), 0.0)
				var y := 0.0
				if k[0] == "nest":
					y = 2.8
				elif k[0] == "web":
					y = 1.0
				var n := _make(k[0], cv, pl, arena, BASE + Vector3(0, y, -float(dist)))
				var secs: float = await _kill_time(st, pl, n, float(k[1]), aimed)
				row += " %s %s" % ["mirato" if aimed else "orizzontale", ("%.2f s" % secs) if secs >= 0.0 else "MAI"]
				st.check("lanciafiamme: %s a %.1f m muore (%s)" % [k[0], dist, "mirando" if aimed else "sguardo orizzontale"], secs >= 0.0)
				if is_instance_valid(n):
					n.queue_free()
				await st.get_tree().create_timer(0.15).timeout
			print(row)
	# un muro ferma il getto
	pl.teleport(BASE + Vector3(0, 0.05, 0), 0.0)
	var wall := _box(arena, BASE + Vector3(0, 1.5, -2.0), Vector3(6, 3, 0.2))
	var behind := _make("mutant", cv, pl, arena, BASE + Vector3(0, 0, -3.0))
	var tw: float = await _kill_time(st, pl, behind, 0.9, true)
	st.check("lanciafiamme: un muro ferma il getto (mutante dietro illeso, hp %d)" % int(behind.get("hp")), tw < 0.0 and int(behind.get("hp")) == int(behind.get("max_hp")))
	wall.queue_free()
	behind.queue_free()
	# fuoco addosso: un getto breve accende, le fiamme si vedono e finiscono il lavoro
	await st.get_tree().create_timer(0.3).timeout
	var h := _make("sentinel", cv, pl, arena, BASE + Vector3(0, 0, -5.0))
	await st.get_tree().create_timer(0.3).timeout
	pl.yaw = 0.0
	pl.pitch = 0.0
	await st.get_tree().create_timer(0.15).timeout
	GameState.mags[GameState.Weapon.FLAME] = 100
	pl.cooldown = 0.0
	pl.try_fire()
	await st.get_tree().create_timer(0.2).timeout
	var hp1 := int(h.get("hp"))
	var lit := h.find_child("Ustione*", false, false) != null and h.find_child("Fuoco", true, false) != null
	await st.get_tree().create_timer(1.6).timeout
	st.check("lanciafiamme: chi e' colpito prende fuoco (fiamme addosso) e continua a perdere vita (%d -> %d)" % [hp1, int(h.get("hp"))], lit and int(h.get("hp")) < hp1)
	h.queue_free()
	# pipistrelli
	var tubes: Variant = cv.level.get("tubes")      # gli sciami veri possono essere gia' volati via: se ne fa uno nuovo nella galleria
	var tube: Tube = (tubes as Dictionary).get("A") if tubes is Dictionary else null
	if tube != null:
		var bt := Bats.make(tube, 34.0, 220)
		cv.level.add_child(bt)
		await st.get_tree().create_timer(0.2).timeout
		var from: Vector3 = bt.to_global(tube.floor_point(29.0, 0.0, 1.6))      # dentro la galleria, a 5 m dallo sciame
		var fw: Vector3 = (bt.to_global(bt.center) - from).normalized()
		var tot := 0
		if bt.has_method("flame_hit"):
			for i in 20:
				tot += int(bt.call("flame_hit", st.get_viewport().world_3d.direct_space_state, from, fw, 11.0))
		print("DAXFH pipistrelli abbattuti da 2,2 s di getto sul grappolo: ", tot, " su 220")
		st.check("lanciafiamme: i pipistrelli nel getto cadono bruciati (%d)" % tot, tot >= 30)
		bt.queue_free()
	else:
		st.check("lanciafiamme: sciame di pipistrelli trovato per la prova", false)
	GameState.has_flame = had
	GameState.weapon = wp
	GameState.weapon_changed.emit()
	arena.queue_free()
	Dog999.no_fire = keep_nofire

static func _drones(st: Node) -> void:
	var keep := [GameState.drone_offensive, GameState.drone_energy, GameState.drone_cd]
	GameState.drone_offensive = false
	GameState.drone_cd = 0.0
	GameState.drone_energy = GameState.DRONE_ATK_TIME
	st.check("drone: attacco 30 s e ricarica 30 s", GameState.DRONE_ATK_TIME == 30.0 and GameState.DRONE_ATK_RECHARGE == 30.0)
	GameState.drone_attack_toggle()
	for i in 290:
		GameState.drone_attack_tick(0.1)
	st.check("drone: a 29 s attacca ancora", GameState.drone_offensive)
	for i in 15:
		GameState.drone_attack_tick(0.1)
	st.check("drone: a 30 s si ferma e parte la ricarica da 30 s (%.1f)" % GameState.drone_cd, not GameState.drone_offensive and GameState.drone_cd > 29.0 and GameState.drone_cd <= 30.0)
	for i in 100:
		GameState.drone_attack_tick(0.1)
	# salvataggio e ripresa a meta' ricarica
	var snap := {}
	for k in ["drone_energy", "drone_cd"]:
		snap[k] = GameState.get(k)
	st.check("drone: energia e ricarica sono nei campi salvati", "drone_energy" in Save.GS_FIELDS and "drone_cd" in Save.GS_FIELDS)
	GameState.drone_cd = 0.0
	Save.apply_gs(snap.merged({"flags": GameState.flags.duplicate(true), "clues": GameState.clues.duplicate()}))
	st.check("drone: la ripresa a meta' ricarica riparte dal tempo salvato (%.1f s)" % GameState.drone_cd, absf(GameState.drone_cd - float(snap["drone_cd"])) < 0.01)
	Save.apply_gs({"drone_cd": 55.0, "drone_energy": 0.0, "flags": GameState.flags.duplicate(true), "clues": GameState.clues.duplicate()})
	st.check("drone: un salvataggio vecchio (ricarica da 60 s) si riduce a 30 s", GameState.drone_cd <= 30.0)
	for i in 301:
		GameState.drone_attack_tick(0.1)
	st.check("drone: finita la ricarica e' di nuovo pronto con 30 s", GameState.drone_cd == 0.0 and GameState.drone_energy == 30.0 and not GameState.drone_offensive)
	# in pausa il conto alla rovescia sta fermo
	GameState.drone_attack_toggle()
	await st.get_tree().create_timer(0.2).timeout
	st.get_tree().paused = true
	var e0 := GameState.drone_energy
	for i in 20:
		await st.get_tree().process_frame
	await st.get_tree().create_timer(0.6, true).timeout
	st.check("drone: in pausa il tempo d'attacco non scorre (%.2f -> %.2f)" % [e0, GameState.drone_energy], absf(e0 - GameState.drone_energy) < 0.05)
	st.get_tree().paused = false
	GameState.drone_offensive = keep[0]
	GameState.drone_energy = keep[1]
	GameState.drone_cd = keep[2]

static func _snap(st: Node, path: String) -> void:
	await RenderingServer.frame_post_draw
	st.get_viewport().get_texture().get_image().save_png(path)

static func _shots(st: Node, cv: Convoy, pl: Node3D, dir: String) -> void:
	var arena := Node3D.new()
	cv.level.add_child(arena)
	var floor_b := _box(arena, BASE + Vector3(0, -0.5, 0), Vector3(30, 1, 30))
	var wall_b := _box(arena, BASE + Vector3(0, 2.0, -9.0), Vector3(16, 4, 0.4))
	for bx in [[floor_b, Vector3(30, 1, 30)], [wall_b, Vector3(16, 4, 0.4)]]:
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = bx[1]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.3, 0.29, 0.27)
		m.material = mat
		mi.mesh = m
		(bx[0] as Node).add_child(mi)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 14.0
	lamp.light_energy = 1.2
	arena.add_child(lamp)
	lamp.global_position = BASE + Vector3(1.5, 2.8, -2.0)
	GameState.has_flame = true
	GameState.weapon = GameState.Weapon.FLAME
	GameState.weapon_changed.emit()
	for k in [["mutant", 3.0, 0.9], ["rat", 2.0, 0.35], ["hunter", 3.0, 0.35], ["sentinel", 4.0, 0.8], ["cocoon", 3.0, 0.4]]:
		pl.teleport(BASE + Vector3(0, 0.05, 0), 0.0)
		var n := _make(k[0], cv, pl, arena, BASE + Vector3(0, 0, -float(k[1])))
		n.set("hp", 60)      # resta in piedi il tempo della foto
		await st.get_tree().create_timer(0.8).timeout
		pl.yaw = 0.0
		pl.pitch = atan2(float(k[2]) - 1.6, float(k[1]))
		await st.get_tree().create_timer(0.3).timeout
		for i in 6:
			GameState.mags[GameState.Weapon.FLAME] = 100
			pl.cooldown = 0.0
			pl.try_fire()
			await st.get_tree().create_timer(0.11).timeout
		await _snap(st, dir + "/%s_getto.png" % k[0])
		await st.get_tree().create_timer(0.9).timeout
		await _snap(st, dir + "/%s_brucia.png" % k[0])
		n.set("hp", 1)
		await st.get_tree().create_timer(1.6).timeout
		await _snap(st, dir + "/%s_morto.png" % k[0])
		n.queue_free()
		await st.get_tree().create_timer(0.3).timeout
	# pulsante del drone: attacco e ricarica
	GameState.drone_cd = 0.0
	GameState.drone_energy = GameState.DRONE_ATK_TIME
	GameState.drone_offensive = false
	GameState.drone_attack_toggle()
	await st.get_tree().create_timer(7.0).timeout
	await _snap(st, dir + "/drone_attacco.png")
	GameState.drone_energy = 0.3
	await st.get_tree().create_timer(6.0).timeout
	await _snap(st, dir + "/drone_ricarica.png")
	GameState.drone_cd = 0.3
	await st.get_tree().create_timer(1.0).timeout
	await _snap(st, dir + "/drone_pronto.png")
