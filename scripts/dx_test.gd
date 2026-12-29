class_name DxTest
extends RefCounted
## Prove: spari a tocco, doppietta con due bossoli e due cartucce, colpi dum dum.
## Dal selftest: `await DxTest.run(main, false)`. Da solo con le foto: godot ... -- --dxtest=<cartella> (parte quando il convoglio e' costruito).

static var fails := 0
static var photo_dir := ""

static func check(name: String, cond: bool) -> void:
	print("SELFTEST ", "OK   " if cond else "FAIL ", name)
	if not cond:
		fails += 1

static func _aim_at(pl, p: Vector3) -> void:
	var d: Vector3 = (p - pl.cam.global_position).normalized()
	pl.yaw = atan2(-d.x, -d.z)
	pl.pitch = asin(d.y)

static func _shot(main: Node, nm: String) -> void:
	if photo_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(photo_dir)
	main.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [photo_dir, nm])

static func _wait(main: Node, s: float) -> void:
	await main.get_tree().create_timer(s).timeout

static func _touch(hud: Node, idx: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = pressed
	hud._input(ev)

static func _drag(hud: Node, idx: int, pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	ev.relative = rel
	hud._input(ev)

static func _target(cv: Node3D, pl: Node3D, dir: Vector3, dist: float) -> Node:
	var src := GDScript.new()
	src.source_code = "extends StaticBody3D\nvar hits := 0\nfunc take_damage(_n, _p = Vector3.ZERO):\n\thits += 1\n"
	src.reload()
	var tb := StaticBody3D.new()
	tb.set_script(src)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.35
	cs.shape = sh
	tb.add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	mi.mesh = sm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.9, 0.2, 0.1)
	mi.material_override = mt
	tb.add_child(mi)
	cv.add_child(tb)
	var from: Vector3 = (pl as Node3D).get("cam").global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * dist)
	q.exclude = [pl.get_rid()]
	var h := pl.get_world_3d().direct_space_state.intersect_ray(q)
	var d := dist if h.is_empty() else maxf(from.distance_to(h["position"]) - 0.7, 1.6)
	tb.global_position = from + dir * d
	return tb

static func _ang(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.angle_to(b))

static func run(main: Node, photos := "") -> void:
	photo_dir = photos
	fails = 0
	var pl = main.player
	var hud = main.hud
	var lv = main.level
	var cv: Convoy = lv.convoy
	var sz: Vector2 = hud.size
	Dog999.no_fire = true
	GameSettings._ensure()
	var tap_was: bool = GameSettings.tap_fire_on
	GameSettings.tap_fire_on = true      # senza salvare su file
	var wt := 0.0
	while cv.station_c == Vector3.ZERO and wt < 90.0:      # la stazione si costruisce a fette: si aspetta che ci sia
		await _wait(main, 1.0)
		wt += 1.0
	var rp: Array = cv.room_pts["hall1"]
	var base: Vector3 = (rp[0] as Node3D).to_global(rp[1])
	pl.teleport(base, cv.rotation.y, 0.0)
	await _wait(main, 0.6)
	check("dx: zona di prova non e' una zona sicura (si puo' sparare)", pl.can_fire_here())
	GameState.has_double = true
	GameState.has_shotgun = true
	# ---- 164: un tocco breve sposta il mirino e spara dove si tocca (pistola)
	GameState.weapon = GameState.Weapon.PISTOL
	GameState.mags[GameState.Weapon.PISTOL] = 12
	GameState.reserve = 24
	GameState.weapon_changed.emit()
	await _wait(main, 0.5)
	var p1 := Vector2(sz.x * 0.74, sz.y * 0.38)
	var d1: Vector3 = pl.cam.project_ray_normal(p1).normalized()
	var tg := _target(cv, pl, d1, 8.0)
	var off0 := _ang(-pl.cam.global_transform.basis.z, d1)
	var sc0: int = pl.shot_count
	var m0: int = GameState.mag()
	var yaw0: float = pl.yaw
	_touch(hud, 5, p1, true)
	await _wait(main, 0.05)
	_touch(hud, 5, p1, false)
	await _wait(main, 0.07)
	_shot(main, "dx_01_mirino_spostato")
	await _wait(main, 0.6)
	check("164: tocco breve: il mirino era lontano dal punto toccato (%.1f gradi)" % off0, off0 > 8.0)
	check("164: tocco breve: l'eroe ruota verso il punto (yaw cambiato)", absf(wrapf(pl.yaw - yaw0, -PI, PI)) > 0.05)
	check("164: tocco breve: spara un colpo solo e il contatore scala di uno", pl.shot_count == sc0 + 1 and GameState.mag() == m0 - 1)
	check("164: il punto toccato e' il punto colpito (il bersaglio in quel punto e' colpito)", tg.hits >= 1)
	var fw_err := _ang(-pl.cam.global_transform.basis.z, d1)
	check("164: a rotazione finita il mirino sta sul punto toccato (%.1f gradi)" % fw_err, fw_err < 4.0)
	# ---- pressione continua: sparo a ripetizione con la cadenza dell'arma (pistola 0,25 s)
	var p2 := Vector2(sz.x * 0.62, sz.y * 0.52)
	var sc1: int = pl.shot_count
	var m1: int = GameState.mag()
	_touch(hud, 6, p2, true)
	await _wait(main, 0.5)
	_drag(hud, 6, p2 + Vector2(40, -20), Vector2(40, -20))      # il dito si sposta: il tiro lo segue
	await _wait(main, 0.8)
	_touch(hud, 6, p2 + Vector2(40, -20), false)
	var n_rep: int = pl.shot_count - sc1
	check("164: pressione continua: sparo a ripetizione (%d colpi in 1,3 s)" % n_rep, n_rep >= 3 and n_rep <= 6)
	check("164: pressione continua: il contatore scala di un colpo per sparo", GameState.mag() == m1 - n_rep)
	await _wait(main, 0.7)
	check("164: rilasciando il dito lo sparo si ferma", pl.shot_count == sc1 + n_rep)
	# ---- trascinamento breve = sguardo come prima (nessuno sparo)
	var sc2: int = pl.shot_count
	var yaw1: float = pl.yaw
	_touch(hud, 7, Vector2(sz.x * 0.8, sz.y * 0.6), true)
	_drag(hud, 7, Vector2(sz.x * 0.8 + 80, sz.y * 0.6), Vector2(80, 0))
	_drag(hud, 7, Vector2(sz.x * 0.8 + 140, sz.y * 0.6), Vector2(60, 0))
	await _wait(main, 0.3)
	_touch(hud, 7, Vector2(sz.x * 0.8 + 140, sz.y * 0.6), false)
	check("164: trascinare il dito guarda in giro e non spara", pl.shot_count == sc2 and absf(wrapf(pl.yaw - yaw1, -PI, PI)) > 0.03)
	# ---- niente sparo se si tocca un pulsante dell'interfaccia o con un menu aperto
	hud._layout()
	var bt: Vector2 = (hud.buttons["tracer"] as Array)[0]
	var req0: int = hud.aim_req
	_touch(hud, 8, bt, true)
	await _wait(main, 0.3)
	_touch(hud, 8, bt, false)
	print("DXDBG trace req=", hud.aim_req, "/", req0, " shots=", pl.shot_count, "/", sc2, " cand=", hud.tap_cand, " act=", hud.aim_active, " bt=", bt)
	check("164: toccare un pulsante (TRACE) non spara e non sposta il mirino", hud.aim_req == req0 and pl.shot_count == sc2 and hud.tap_cand.is_empty() and not hud.aim_active)
	GameState.set_tracer(false)
	hud.settings.visible = true
	_touch(hud, 9, p1, true)
	await _wait(main, 0.3)
	_touch(hud, 9, p1, false)
	hud.settings.visible = false
	check("164: con le Impostazioni aperte il tocco non spara", hud.aim_req == req0 and pl.shot_count == sc2)
	# ---- opzione spenta: il tocco guarda in giro come prima
	GameSettings.tap_fire_on = false
	_touch(hud, 10, p1, true)
	await _wait(main, 0.3)
	_touch(hud, 10, p1, false)
	check("164: opzione tocco-per-sparare spenta: nessuno sparo col tocco", pl.shot_count == sc2)
	GameSettings.tap_fire_on = true
	# ---- il pulsante spara e il mirino al centro funzionano come prima
	hud.fire_held = true
	await _wait(main, 0.4)
	hud.fire_held = false
	check("164: il pulsante SPARA continua a funzionare (mirino al centro)", pl.shot_count > sc2)
	# ---- nessun colpo senza munizioni
	GameState.mags[GameState.Weapon.PISTOL] = 0
	GameState.reserve = 0
	await _wait(main, 0.4)
	var sc3: int = pl.shot_count
	_touch(hud, 11, p1, true)
	await _wait(main, 0.4)
	_touch(hud, 11, p1, false)
	await _wait(main, 0.4)
	check("164: senza munizioni nessun colpo parte (tocco)", pl.shot_count == sc3 and GameState.mag() == 0)
	pl.try_fire()
	check("164: senza munizioni nessun colpo parte (try_fire)", pl.shot_count == sc3)
	tg.queue_free()
	# --- stazione principale: si spara
	pl.teleport(cv.sala4_node.to_global(cv.station_c) + Vector3(0, -1.3, 0), cv.rotation.y, 0.0)
	await _wait(main, 0.5)
	GameState.mags[GameState.Weapon.PISTOL] = 12
	GameState.reserve = 24
	check("164: in stazione si spara", pl.can_fire_here())
	var sc4: int = pl.shot_count
	hud.fire_held = true
	_touch(hud, 12, p1, true)
	await _wait(main, 0.5)
	_touch(hud, 12, p1, false)
	hud.fire_held = false
	check("164: in stazione il pulsante spara (%d colpi)" % (pl.shot_count - sc4), pl.shot_count > sc4)
	pl.teleport(base, cv.rotation.y, 0.0)
	await _wait(main, 0.6)
	# ================= doppietta: due colpi, due bossoli insieme, due cartucce
	GameState.weapon = GameState.Weapon.DOUBLE
	GameState.mags[GameState.Weapon.DOUBLE] = 2
	GameState.shells = 6
	GameState.dd_shells = 0
	GameState.ammo_sel = 0
	GameState.spent[GameState.Weapon.DOUBLE] = 0
	GameState.loaded_dd[GameState.Weapon.DOUBLE] = false
	GameState.weapon_changed.emit()
	await _wait(main, 0.8)
	_shot(main, "dx_02_doppietta_in_mano")
	var p3 := Vector2(sz.x * 0.66, sz.y * 0.40)
	var d3: Vector3 = pl.cam.project_ray_normal(p3).normalized()
	var tg3 := _target(cv, pl, d3, 9.0)
	var live0 := ShellFx.spawned_total
	var bnc0 := ShellFx.bounce_total
	var sc5: int = pl.shot_count
	_touch(hud, 13, p3, true)      # pressione continua
	await _wait(main, 0.06)
	_shot(main, "dx_03_doppietta_primo_colpo")
	var dogs_down := false
	for i in 12:
		await _wait(main, 0.1)
		if pl.dbl_h[0] < 0.3 and pl.dbl_h[1] < 0.3:
			dogs_down = true
	await _wait(main, 0.1)
	_touch(hud, 13, p3, false)
	check("166: doppietta: un colpo spara le due canne insieme (due cartucce consumate)", pl.shot_count == sc5 + 1 and GameState.mag() == 0 and int(GameState.spent[GameState.Weapon.DOUBLE]) == 2)
	check("164: doppietta: il bersaglio e' colpito dal colpo toccato", tg3.hits >= 1)
	check("153: doppietta: i due cani sono caduti dopo i due colpi", dogs_down)
	check("164: doppietta: finite le canne parte da sola la ricarica", pl.reload_t > 0.0 and int(pl.rl_plan.get("eject", 0)) == 2 and int(pl.rl_plan.get("load", 0)) == 2)
	var fps_min := 999.0
	var t_ej := 0.0
	var two_chk := false
	var shot4 := false
	while pl.reload_t > 0.0 and t_ej < 4.0:
		await _wait(main, 0.1)
		t_ej += 0.1
		fps_min = minf(fps_min, Engine.get_frames_per_second())
		var rph: float = 1.0 - pl.reload_t / float(GameState.WEAPONS[GameState.Weapon.DOUBLE]["reload"])
		if rph > 0.2 and rph < 0.32 and ShellFx.live >= 2 and not shot4:
			shot4 = true
			_shot(main, "dx_04_bossoli_in_aria")
		if rph > 0.46 and rph < 0.58:
			_shot(main, "dx_05_ricarica_canne_aperte")
		if rph > 0.2 and rph < 0.3 and ShellFx.live >= 2 and not two_chk:
			two_chk = true
			check("153: i due bossoli escono insieme (due bossoli liberi in aria)", ShellFx.live == 2 and ShellFx.spawned_total == live0 + 2)
	await _wait(main, 0.4)
	check("153: la ricarica carica due cartucce e il contatore scala di due (scorta 6 -> 4)", GameState.mag() == 2 and GameState.shells == 4 and int(GameState.spent[GameState.Weapon.DOUBLE]) == 0)
	check("153: i cani si riarmano dopo la ricarica", pl.dbl_h[0] > 0.9 and pl.dbl_h[1] > 0.9)
	check("153: i bossoli rimbalzano a terra con rumore metallico (%d rimbalzi)" % (ShellFx.bounce_total - bnc0), ShellFx.bounce_total - bnc0 >= 2)
	print("DXFPS minimo durante lo sparo e la ricarica della doppietta: ", fps_min)
	await _wait(main, 4.6)
	check("153: i bossoli spariscono dopo qualche secondo (nessuno resta nel mondo)", ShellFx.live == 0)
	tg3.queue_free()
	# ---- una sola cartuccia in scorta: ne carica una
	GameState.mags[GameState.Weapon.DOUBLE] = 0
	GameState.spent[GameState.Weapon.DOUBLE] = 2
	GameState.shells = 1
	pl.start_reload()
	check("153: scorta di una cartuccia: si carica una sola cartuccia (piano)", int(pl.rl_plan.get("load", 0)) == 1 and int(pl.rl_plan.get("eject", 0)) == 2)
	await _wait(main, 2.2)
	check("153: scorta di una cartuccia: ne entra una e la scorta va a zero", GameState.mag() == 1 and GameState.shells == 0)
	# ---- con una sola cartuccia in canna parte una canna sola
	var spent0: int = int(GameState.spent[GameState.Weapon.DOUBLE])
	var sc6: int = pl.shot_count
	pl.cooldown = 0.0
	pl.try_fire()
	check("166: una cartuccia sola: spara una canna sola", pl.shot_count == sc6 + 1 and GameState.mag() == 0 and int(GameState.spent[GameState.Weapon.DOUBLE]) == spent0 + 1)
	await _wait(main, 0.2)
	pl.reload_t = 0.0
	GameState.reloading = false
	# ---- nessuna scorta: nessuna ricarica
	GameState.mags[GameState.Weapon.DOUBLE] = 0
	GameState.shells = 0
	pl.start_reload()
	check("153: senza cartucce la ricarica non parte", pl.reload_t <= 0.0)
	# ================= COLPI DUM DUM
	GameState.mags[GameState.Weapon.DOUBLE] = 0
	GameState.spent[GameState.Weapon.DOUBLE] = 2
	GameState.shells = 4
	GameState.dd_shells = 4
	pl.cycle_ammo()
	check("154: selezione tipo di munizione: dum dum scelto", GameState.ammo_sel == 1)
	pl.start_reload()
	await _wait(main, 0.9)
	_shot(main, "dx_08_ricarica_dum_dum")
	await _wait(main, 1.2)
	check("154: ricarica dum dum: due cartucce dum dum caricate, scorta dum dum 4 -> 2, normali intatte", GameState.mag() == 2 and GameState.dd_shells == 2 and GameState.shells == 4 and bool(GameState.loaded_dd[GameState.Weapon.DOUBLE]))
	# ragno: esplode
	var sp = Enemy.make("spider", cv, pl)
	cv.add_child(sp)
	var fwd: Vector3 = -pl.cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	sp.global_position = pl.global_position + fwd * 3.5
	sp.set_physics_process(false)
	await _wait(main, 0.3)
	var aimp: Vector3 = sp.global_position + Vector3(0, 0.2, 0)
	var dd_dir: Vector3 = (aimp - pl.cam.global_position).normalized()
	pl.yaw = atan2(-dd_dir.x, -dd_dir.z)
	pl.pitch = asin(dd_dir.y)
	await _wait(main, 0.3)
	var ex0 := DumDum.explosions
	pl.cooldown = 0.0
	pl.try_fire()
	await _wait(main, 0.12)
	_shot(main, "dx_06_esplosione_ragno")
	await _wait(main, 0.25)
	_shot(main, "dx_07_esplosione_ragno_2")
	check("154: un colpo dum dum fa esplodere il ragno (morto, modello nascosto, esplosione)", sp.state == Enemy.S.DEAD and DumDum.explosions == ex0 + 1 and not (sp.rig["rig"] as Node3D).visible)
	# mutante (ex membro dell'equipaggio): un colpo solo, anche con un solo pallino
	var mu = Enemy.make("exmember", cv, pl)
	cv.add_child(mu)
	mu.global_position = pl.global_position + fwd * 5.0
	mu.set_physics_process(false)
	GameState.shot_dd = false
	mu.take_damage(1, mu.global_position)
	check("154: senza dum dum un pallino non uccide il mutante (controllo)", mu.state != Enemy.S.DEAD)
	GameState.shot_dd = true
	mu.take_damage(1, mu.global_position)
	GameState.shot_dd = false
	check("154: un colpo dum dum uccide il mutante con un colpo solo (regola kill)", mu.state == Enemy.S.DEAD)
	check("154: regola in gamedata/enemies.txt: ragno explode, mutante kill, ratto alto, tipi mutant* kill", DumDum.rule("spider") == "explode" and DumDum.rule("exmember") == "kill" and DumDum.rule("rat") == "x3" and DumDum.rule("mutant_a") == "kill")
	# ratto: danno alto con dum dum
	var rt = Enemy.make("rat", cv, pl)
	cv.add_child(rt)
	rt.global_position = pl.global_position + fwd * 6.0
	rt.set_physics_process(false)
	GameState.shot_dd = true
	rt.take_damage(2, rt.global_position)
	GameState.shot_dd = false
	check("154: sugli altri nemici il dum dum fa danno alto (ratto, 2 -> 6 contro 5 vita)", rt.state == Enemy.S.DEAD)
	# ragno con munizione normale: non esplode
	pl.reload_t = 0.0      # la ricarica automatica partita dopo lo sparo doppio si ferma: la prova sceglie lei il tipo
	pl.auto_rl_t = 0.0
	GameState.reloading = false
	GameState.mags[GameState.Weapon.DOUBLE] = 0
	GameState.spent[GameState.Weapon.DOUBLE] = 2
	pl.cycle_ammo()
	check("154: si torna alle cartucce normali con lo stesso tasto", GameState.ammo_sel == 0)
	pl.start_reload()
	await _wait(main, 3.3)
	var sp2 = Enemy.make("spider", cv, pl)
	cv.add_child(sp2)
	sp2.global_position = pl.global_position + fwd * 3.5
	sp2.set_physics_process(false)
	await _wait(main, 0.2)
	pl.cooldown = 0.0
	var ex1 := DumDum.explosions
	pl.try_fire()
	await _wait(main, 0.2)
	check("154: con cartucce normali il ragno muore ma non esplode", DumDum.explosions == ex1 and (sp2.rig["rig"] as Node3D).visible)
	# --- scatola di dum dum nell'ufficio del direttore
	var box: Node = cv.find_child("ScatolaDumDum", true, false)
	check("155: la scatola di colpi dum dum e' nell'ufficio del direttore", box != null and box.kind == "dd_crate" and box.amount == 50)
	if box != null:
		var dd_before: int = GameState.dd_shells
		var bp: Vector3 = (box as Node3D).global_position
		var stand := bp + Vector3(1.0, -0.42, 1.0)
		pl.teleport(Vector3(stand.x, bp.y - 0.42 - 0.0, stand.z), atan2(-(bp.x - stand.x), -(bp.z - stand.z)), deg_to_rad(-22.0))
		var wsave: int = GameState.weapon
		GameState.weapon = GameState.Weapon.PISTOL      # per la foto la mano non copre la cassa
		GameState.weapon_changed.emit()
		await _wait(main, 0.7)
		_aim_at(pl, bp + Vector3(0, 0.12, 0))
		await _wait(main, 0.4)
		_shot(main, "dx_09_scatola_dum_dum_ufficio")
		pl.teleport((box as Node3D).global_position + Vector3(0.5, -0.4, 0.4), 0.0, 0.0)
		await _wait(main, 0.8)
		check("167: la cassa e' raccoglibile (+50 cartucce dum dum)", GameState.dd_shells == dd_before + 50)
		check("167: la cassa resta nel mondo (aperta, non cancellata)", cv.find_child("ScatolaDumDum", true, false) != null and box.taken)
		check("169: alla prima raccolta l'eroe dice la battuta (una volta, flag salvato)", GameState.flags.has("dd_line") and not GameState.flags.has("dd_line2"))
		pl.teleport(Vector3(stand.x, bp.y - 0.42, stand.z), 0.0, 0.0)
		await _wait(main, 0.5)
		_aim_at(pl, bp + Vector3(0, 0.12, 0))
		await _wait(main, 0.5)
		_shot(main, "dx_10_cassa_aperta_ufficio")
		GameState.weapon = wsave
		GameState.weapon_changed.emit()
	# seconda cassa nella sala giochi
	var box2: Node = cv.find_child("CassaDumDumSala", true, false)
	check("167: la seconda cassa e' nella sala giochi", box2 != null and box2.kind == "dd_crate" and box2.amount == 20)
	if box2 != null:
		var d2: int = GameState.dd_shells
		var bp2: Vector3 = (box2 as Node3D).global_position
		var st2 := bp2 + Vector3(1.4, 0.0, 0.9)
		pl.teleport(Vector3(st2.x, bp2.y + 0.0, st2.z), atan2(-(bp2.x - st2.x), -(bp2.z - st2.z)), deg_to_rad(-30.0))
		await _wait(main, 0.15)
		(box2 as Pickup).taken = true      # non scattare ancora: foto della cassa chiusa
		await _wait(main, 0.9)
		_shot(main, "dx_11_cassa_sala_giochi")
		(box2 as Pickup).taken = false
		pl.teleport(bp2 + Vector3(0.5, 0.0, 0.4), 0.0, 0.0)
		await _wait(main, 0.8)
		check("167: seconda cassa raccolta (+20) e resta nel mondo", GameState.dd_shells == d2 + 20 and cv.find_child("CassaDumDumSala", true, false) != null)
		check("169: la seconda cassa non ripete la prima battuta (solo la variante breve)", GameState.flags.has("dd_line2"))
	# ================= LANCIAFIAMME
	pl.teleport(base, cv.rotation.y, 0.0)
	await _wait(main, 0.6)
	pl.reload_t = 0.0
	GameState.reloading = false
	GameState.has_flame = true
	GameState.fuel = 100
	GameState.mags[GameState.Weapon.FLAME] = 100
	GameState.weapon = GameState.Weapon.FLAME
	GameState.weapon_changed.emit()
	await _wait(main, 1.0)
	_shot(main, "dx_20_lanciafiamme_posa")
	var fwd2: Vector3 = -pl.cam.global_transform.basis.z
	fwd2.y = 0.0
	fwd2 = fwd2.normalized()
	var rng_f: float = float(GameState.WEAPONS[GameState.Weapon.FLAME]["range"])
	check("168: gittata del lanciafiamme circa doppia (%.1f m, era 5.5)" % rng_f, rng_f >= 10.0 and rng_f <= 12.0)
	var fr_near = Enemy.make("rat", cv, pl)
	cv.add_child(fr_near)
	fr_near.global_position = pl.global_position + fwd2 * 4.0
	fr_near.set_physics_process(false)
	var fr_tip = Enemy.make("rat", cv, pl)
	cv.add_child(fr_tip)
	fr_tip.global_position = pl.global_position + fwd2 * (rng_f - 0.8)
	fr_tip.set_physics_process(false)
	var fr_out = Enemy.make("rat", cv, pl)
	cv.add_child(fr_out)
	fr_out.global_position = pl.global_position + fwd2 * (rng_f + 1.5)
	fr_out.set_physics_process(false)
	var hp_tip: int = fr_tip.hp
	var hp_out: int = fr_out.hp
	var f0: int = GameState.mag()
	var t_f := 0.0
	var shot20 := false
	while t_f < 1.5:
		pl.cooldown = 0.0
		pl.try_fire()
		await _wait(main, 0.11)
		t_f += 0.11
		if t_f > 0.7 and not shot20:
			shot20 = true
			_shot(main, "dx_21_lanciafiamme_fuoco")
	var used: int = f0 - GameState.mag()
	check("168: il serbatoio cala di circa 9 unita al secondo (%d in 1,5 s)" % used, used >= 11 and used <= 16)
	check("168: il danno arriva fino alla punta (colpito a %.1f m)" % (rng_f - 0.8), fr_tip.hp < hp_tip or fr_tip.state == Enemy.S.DEAD)
	check("168: nessun danno oltre la gittata", fr_out.hp == hp_out and fr_out.state != Enemy.S.DEAD)
	check("168: il bersaglio vicino brucia (ratto morto)", fr_near.state == Enemy.S.DEAD)
	# Battuta alla prima raccolta
	GameState.flags.erase("flame_line")
	var fp: Pickup = Pickup.make("flamethrower", 1)
	cv.add_child(fp)
	fp.global_position = pl.global_position
	fp.collect()
	check("170: alla prima raccolta del lanciafiamme l'eroe dice la battuta (flag salvato)", GameState.flags.has("flame_line"))
	var n_flame_before := 0
	fp = Pickup.make("flamethrower", 1)
	cv.add_child(fp)
	var said := [0]
	var cb := func(t: String): if t.begins_with("Who said"): said[0] += 1
	GameState.message.connect(cb)
	fp.collect()
	GameState.message.disconnect(cb)
	check("170: la battuta non si ripete", said[0] == 0)
	GameSettings.tap_fire_on = tap_was
	Dog999.no_fire = false
	print("DXTEST fallimenti: ", fails)
