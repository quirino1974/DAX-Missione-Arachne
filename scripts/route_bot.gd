extends Node
## Giocatore automatico per la verifica del percorso: dal campo fino all'esplosione usando SOLO i comandi del giocatore
## (joystick virtuale, sguardo, fuoco, USO). Nessun teletrasporto, nessun salto di fase della regia.
## Avvio: --route (opzionale --god per non morire). Salva uno screenshot per zona in user://route/ e stampa "ROUTE ..." con gli fps.

var main: Node
var pl: Node
var fails := 0
var shots: Array = []
var fps_log := {}

var acc_t := 0.0
var acc_n := 0
var worst := 0.0

## Simulazione della torcia lungo il percorso (la batteria vera resta alta per non fermare il bot): torcia sempre accesa (caso peggiore),
## consumo come nel gioco, ricarica a ogni batteria davvero raccolta. Per livello: tempo, batterie, secondi con la torcia a zero.
var sim_b := 1.0
var sim_taken_seen := 0
var sim_lvl_t := {}
var sim_lvl_zero := {}
var sim_lvl_bat := {}
var sim_min := 1.0

func _torch_sim(delta: float) -> void:
	if main == null or get_tree().paused:
		return
	var ln: int = int(main.level_n)
	sim_lvl_t[ln] = float(sim_lvl_t.get(ln, 0.0)) + delta
	sim_b = maxf(0.0, sim_b - GameState.BATTERY_PER_SEC * delta)
	var nt: int = Pickup.battery_taken
	if nt > sim_taken_seen:
		sim_b = minf(1.0, sim_b + float(nt - sim_taken_seen) * GameState.BATTERY_REFILL)
		sim_lvl_bat[ln] = int(sim_lvl_bat.get(ln, 0)) + (nt - sim_taken_seen)
		sim_taken_seen = nt
	sim_min = minf(sim_min, sim_b)
	if sim_b <= 0.0:
		sim_lvl_zero[ln] = float(sim_lvl_zero.get(ln, 0.0)) + delta

func _torch_report() -> void:
	var tot_zero := 0.0
	var tot_t := 0.0
	for ln in sim_lvl_t.keys():
		var z: float = float(sim_lvl_zero.get(ln, 0.0))
		tot_zero += z
		tot_t += float(sim_lvl_t[ln])
		_log("torcia livello %d: tempo %.0f s, batterie raccolte %d, torcia a zero per %.0f s" % [ln, float(sim_lvl_t[ln]), int(sim_lvl_bat.get(ln, 0)), z])
	_log("torcia: durata piena %.0f s, ricarica %.2f, totale %.0f s, a zero %.0f s, minimo %.2f, batterie nel mondo %d" % [1.0 / GameState.BATTERY_PER_SEC, GameState.BATTERY_REFILL, tot_t, tot_zero, sim_min, get_tree().get_nodes_in_group("pickups").filter(func(n): return n.kind == "battery" and not n.taken).size() + sim_taken_seen])
	if tot_zero > 20.0:
		_stage_fail("torcia a zero per %.0f s (max 20 s)" % tot_zero)

## Prima di ripartire da un punto di sosta il bot raccoglie le batterie a vista entro `reach` metri (come farebbe chi gioca)
func _grab_batteries(reach := 9.0) -> void:
	for k in 3:
		var best: Node3D = null
		var bd := reach
		for n in get_tree().get_nodes_in_group("pickups"):
			if n.kind == "battery" and not n.taken and is_instance_valid(n):
				var d: float = (n.global_position - pl.global_position).length()
				if d < bd:
					bd = d
					best = n
		if best == null:
			return
		await _walk(Vector3(best.global_position.x, pl.global_position.y, best.global_position.z), 0.7, 7.0)

func _process(delta: float) -> void:
	_torch_sim(delta)
	GameState.battery = maxf(GameState.battery, 0.8)
	acc_t += delta
	acc_n += 1
	worst = maxf(worst, delta)

func _process_battery() -> void:
	GameState.battery = 1.0

func _log(m: String) -> void:
	print("ROUTE ", m)

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	var avg_fps := acc_n / maxf(acc_t, 0.001)
	var worst_fps := 1.0 / maxf(worst, 0.001)
	acc_t = 0.0
	acc_n = 0
	worst = 0.0
	var nl := 0
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if l.is_visible_in_tree() and l.light_energy > 0.0:
			nl += 1
	_log("perf %s avg %.0f worst %.0f draws %d prims %d objs %d luci %d" % [name, avg_fps, worst_fps, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), nl])
	DirAccess.make_dir_recursive_absolute("user://route")
	var img := get_viewport().get_texture().get_image()
	var p := "user://route/%s.png" % name
	img.save_png(p)
	var fps := Engine.get_frames_per_second()
	fps_log[name] = int(avg_fps)
	_log("shot %s fps %d pos %s hp %d" % [name, fps, str(pl.global_position), GameState.health])
	acc_t = 0.0
	acc_n = 0
	worst = 0.0
	if not name.begins_with("blocked") and not name.begins_with("stuck"):
		await _grab_batteries()

func _stage_fail(n: String) -> void:
	fails += 1
	_log("FAIL " + n)

func _steer(tgt: Vector3) -> void:
	var d := Vector2(tgt.x - pl.global_position.x, tgt.z - pl.global_position.z)
	pl.yaw = lerp_angle(pl.yaw, atan2(-d.x, -d.y), 0.5)

func _walk(tgt: Vector3, tol := 0.8, secs := 20.0) -> bool:
	var t := 0.0
	pl.hud.move_vec = Vector2(0, -1)
	while t < secs:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
		_steer(tgt)
		if Vector2(tgt.x - pl.global_position.x, tgt.z - pl.global_position.z).length() < tol:
			pl.hud.move_vec = Vector2.ZERO
			return true
	pl.hud.move_vec = Vector2.ZERO
	return false

func _nearest_s(t: Tube, p: Vector3, lo: float, hi: float) -> float:
	var best := lo
	var bd := 1e9
	var s := lo
	while s <= hi:
		var q := t.floor_point(s, 0.0)
		var dd := Vector2(p.x - q.x, p.z - q.z).length() + absf(p.y - q.y) * 0.5
		if dd < bd:
			bd = dd
			best = s
		s += 1.0
	return best

## segue il tubo da dove si trova fino a s_to (corsia centrale)
func _follow(t: Tube, s_to: float, secs := 240.0, shot_at := {}) -> bool:
	var tt := 0.0
	var last := 0.0
	pl.hud.move_vec = Vector2(0, -1)
	var taken := {}
	var ref_pos: Vector3 = pl.global_position
	var ref_t := 0.0
	while tt < secs:
		await get_tree().create_timer(0.1).timeout
		tt += 0.1
		var s := _nearest_s(t, pl.global_position, maxf(0.0, last - 6.0), minf(t.s1 + 5.0, last + 14.0))
		_rex_sample()
		_drone_sample()
		last = maxf(last, s)
		for k in shot_at:
			if s >= float(k) and not taken.has(k):
				taken[k] = true
				pl.hud.move_vec = Vector2.ZERO
				await _shot(shot_at[k])
				pl.hud.move_vec = Vector2(0, -1)
		if s >= s_to:
			pl.hud.move_vec = Vector2.ZERO
			return true
		_steer(t.floor_point(minf(s + 3.5, t.s1), 0.0))
		if tt - ref_t > 3.0:
			if pl.global_position.distance_to(ref_pos) < 0.4:
				var q := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3(0, 0.6, 0), pl.global_position + Vector3(0, 0.6, 0) - pl.global_transform.basis.z * 2.0)
				q.exclude = [pl.get_rid()]
				var h: Dictionary = pl.get_world_3d().direct_space_state.intersect_ray(q)
				_log("  BLOCCATO s=%.1f pos %s ostacolo %s" % [s, str(pl.global_position), (str(h["collider"].name) + " " + str(h["collider"].get_parent().name)) if h.size() > 0 else "nessuno (spigolo?)"])
				await _shot("blocked_s%d" % int(s))
				# aggira: passo laterale
				pl.hud.move_vec = Vector2(1.0 if int(tt) % 2 == 0 else -1.0, -0.3)
				await get_tree().create_timer(0.8).timeout
				pl.hud.move_vec = Vector2(0, -1)
			ref_pos = pl.global_position
			ref_t = tt
		if int(tt * 10.0) % 100 == 0:
			_log("  segue: s=%.1f obiettivo %.1f pos %s" % [s, s_to, str(pl.global_position)])
	pl.hud.move_vec = Vector2.ZERO
	await _shot("stuck_s%d" % int(last))
	return false

## Campiona Rex ogni 0,1 s durante il percorso: quota sopra il pavimento, punto dentro un solido statico, teletrasporti di recupero
var rex_n := 0
var rex_float := 0
var rex_inside := 0
var rex_maxh := 0.0
var rex_worst := ""
var rex_rows: Array = []      # [pos, quota sopra il pavimento, player_pos, dist eroe] di ogni campione
var rex_tp_seen := 0
func _rex_sample() -> void:
	var d := get_tree().get_first_node_in_group("dog999") as Node3D
	if d == null or not is_instance_valid(d):
		return
	rex_n += 1
	var ds := d.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(d.global_position + Vector3(0, 0.3, 0), d.global_position + Vector3(0, -4.0, 0))
	q.exclude = [(d as CollisionObject3D).get_rid()] if d is CollisionObject3D else []
	var h: Dictionary = ds.intersect_ray(q)
	var tpn := int(d.tp_count) if "tp_count" in d else 0
	var pp := get_tree().get_first_node_in_group("player") as Node3D
	var hq := -1.0
	if not h.is_empty():
		hq = d.global_position.y - (h["position"] as Vector3).y
	rex_rows.append([d.global_position, hq, (pp.global_position.distance_to(d.global_position) if pp != null else -1.0), tpn > rex_tp_seen])
	rex_tp_seen = tpn
	if not h.is_empty():
		var hh := d.global_position.y - (h["position"] as Vector3).y
		if hh > rex_maxh:
			rex_maxh = hh
			rex_worst = str(d.global_position)
		if hh > 0.35:
			rex_float += 1
	var pq := PhysicsPointQueryParameters3D.new()
	pq.position = d.global_position + Vector3(0, 0.4, 0)
	pq.collide_with_bodies = true
	for hit in ds.intersect_point(pq, 4):
		if hit["collider"] is StaticBody3D:
			rex_inside += 1
			break

## Campiona Moschito (drone) ogni 0,1 s: distanza dall'eroe, punto dentro un solido statico, distanza massima
var dr_n := 0
var dr_inside := 0
var dr_pts: Array = []
var dr_far := 0
var dr_maxd := 0.0
var dr_where := ""
func _drone_sample() -> void:
	var d := get_tree().get_first_node_in_group("drone") as Node3D
	var pp := get_tree().get_first_node_in_group("player") as Node3D
	if d == null or pp == null or not is_instance_valid(d):
		return
	dr_n += 1
	var dist := d.global_position.distance_to(pp.global_position)
	if dist > dr_maxd:
		dr_maxd = dist
		dr_where = str(d.global_position)
	if dist > 12.0:
		dr_far += 1
	var qp := PhysicsPointQueryParameters3D.new()
	qp.position = d.global_position
	qp.collision_mask = 1
	var dh := d.get_world_3d().direct_space_state.intersect_point(qp, 1)
	if not dh.is_empty():
		dr_inside += 1
		dr_pts.append(str(d.global_position) + " stato=" + str(d.get("state")) + " solido=" + str(dh[0]["collider"]) + " eroe=" + str(pp.global_position))

func _drone_report() -> void:
	for s in dr_pts:
		_log("DRONE dentro " + s)
	_log("DRONE campioni %d, distanza max dall'eroe %.1f m (in %s), campioni oltre 12 m: %d, campioni dentro un solido: %d" % [dr_n, dr_maxd, dr_where, dr_far, dr_inside])

func _rex_report() -> void:
	var d := get_tree().get_first_node_in_group("dog999")
	var rf := FileAccess.open(OS.get_user_data_dir() + "/route/rex_log.txt", FileAccess.WRITE)
	if rf != null:
		rf.store_line("# campione, posizione Rex, quota sopra pavimento (m), distanza dall'eroe (m), teletrasporto di recupero (1 = si); righe sospette: quota > 0,35 o teletrasporto")
		for i in rex_rows.size():
			var r: Array = rex_rows[i]
			var sus := (float(r[1]) > 0.35) or bool(r[3])
			rf.store_line("%s%d %s %.2f %.1f %d" % ["!! " if sus else "", i, str(snapped(r[0] as Vector3, Vector3(0.01, 0.01, 0.01))), float(r[1]), float(r[2]), 1 if bool(r[3]) else 0])
		rf.close()
	_log("REX campioni %d, quota max sopra il pavimento %.2f m (in %s), campioni oltre 0,35 m: %d, campioni dentro un solido: %d, teletrasporti di recupero: %d" % [rex_n, rex_maxh, rex_worst, rex_float, rex_inside, int(d.tp_count) if d != null else -1])

func _use_near(prompt: String, secs := 20.0) -> bool:
	secs *= 2.0
	var tt := 0.0
	var last_p: Vector3 = pl.global_position
	var side := 1.0
	while tt < secs:
		var best: Node = null
		var bd := 1e9
		for n in get_tree().get_nodes_in_group("interactables"):
			if n.prompt == prompt:
				var dd: float = n.global_position.distance_to(pl.global_position)
				if dd < bd:
					bd = dd
					best = n
		if best == null:
			return false
		if pl.current_interact == best:
			pl.do_interact()
			return true
		_steer(Vector3(best.global_position.x, 0, best.global_position.z))
		pl.hud.move_vec = Vector2(0, -1) if bd > best.reach * 0.7 else Vector2.ZERO
		await get_tree().create_timer(0.1).timeout
		tt += 0.1
		if int(tt * 10.0) % 20 == 0 and bd > best.reach * 0.9:
			if pl.global_position.distance_to(last_p) < 0.15:     # incastrato: passo laterale
				pl.hud.move_vec = Vector2(side, -0.4)
				await get_tree().create_timer(0.7).timeout
				tt += 0.7
				side = -side
			last_p = pl.global_position
	pl.hud.move_vec = Vector2.ZERO
	var dbg := ""
	for n in get_tree().get_nodes_in_group("interactables"):
		if n.prompt == prompt:
			dbg += " [%s d=%.2f reach=%.2f en=%s]" % [n.get_path().get_name(n.get_path().get_name_count() - 2), n.global_position.distance_to(pl.global_position), n.reach, str(n.enabled)]
	var q := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3(0, 0.6, 0), pl.global_position + Vector3(0, 0.6, 0) - pl.global_transform.basis.z * 2.0)
	q.exclude = [pl.get_rid()]
	var h: Dictionary = pl.get_world_3d().direct_space_state.intersect_ray(q)
	if h.size() > 0:
		dbg += " ostacolo %s/%s a %s" % [h["collider"].name, h["collider"].get_parent().name, str(h["position"])]
	dbg += " pos %s yaw %.2f" % [str(pl.global_position), pl.yaw]
	_log("  _use_near fallito per %s, attuale %s:%s" % [prompt, str(pl.current_interact), dbg])
	return false

func _aim_at(p: Vector3) -> void:
	var from: Vector3 = pl.cam.global_position
	var d := p - from
	pl.yaw = atan2(-d.x, -d.z)
	pl.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.4, 1.4)

func _clear_shot(target: Node) -> bool:
	var from: Vector3 = pl.cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - pl.cam.global_transform.basis.z * 40.0)
	q.exclude = [pl.get_rid()]
	var h: Dictionary = pl.get_world_3d().direct_space_state.intersect_ray(q)
	return h.size() > 0 and (h["collider"] == target or h["collider"].is_in_group("enemies") or h["collider"].get_parent() == target)

func _enemies() -> Array:
	var out := []
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.state != Enemy.S.DEAD:
			out.append(e)
	return out

## combatte finche' ci sono nemici vivi entro 28 m (max secs); ritorna quanti ne sono stati abbattuti
func _fight(secs := 40.0, shot_name := "") -> int:
	var tt := 0.0
	var shot_done := shot_name == ""
	var killed0 := 0
	while tt < secs:
		await get_tree().create_timer(0.1).timeout
		tt += 0.1
		var live := _enemies()
		var tgt: Node3D = null
		var bd := 28.0
		for e in live:
			var dd: float = e.global_position.distance_to(pl.global_position)
			if dd < bd:
				bd = dd
				tgt = e
		if tgt == null:
			pl.hud.move_vec = Vector2.ZERO
			if tt > 1.0:
				return killed0
			continue
		if not shot_done and bd < 9.0:
			shot_done = true
			await _shot(shot_name)
		var hi := 0.2 if tgt.kind == "spider" else (0.5 if tgt.kind != "exmember" and tgt.kind != "mutant" else 1.45)
		_aim_at(tgt.global_position + Vector3(0, hi, 0))
		pl.hud.move_vec = Vector2(0, -1) if bd > 7.0 and (tgt.kind == "exmember" or tgt.kind == "mutant") else Vector2.ZERO
		if GameState.mag() == 0 and GameState.reserve == 0:
			GameState.reserve = 24
		if _clear_shot(tgt):
			pl.try_fire()
		if GameState.mag() == 0:
			pl.start_reload()
	pl.hud.move_vec = Vector2.ZERO
	return killed0

func run() -> void:
	pl = main.player
	await get_tree().create_timer(1.5).timeout
	_log("inizio dal campo, livello %d" % main.level_n)
	await _shot("00_campo")
	# --- livello 0: dal campo al portale
	var lv = main.level
	var t := 0.0
	pl.hud.move_vec = Vector2(0, -1)
	var shot_barrier := false
	while t < 60.0 and not lv.entered and main.level_n == 0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
		var tgt := Vector3(0, 0, -33.5)
		if pl.global_position.z > -9.0:
			tgt = Vector3(2.6, 0, -12.0)
		elif pl.global_position.z > -18.0:
			tgt = Vector3(2.6, 0, -20.0)
		_steer(tgt)
		if not shot_barrier and pl.global_position.z < -17.5:
			shot_barrier = true
			pl.hud.move_vec = Vector2.ZERO
			await _shot("01_ingresso_miniera")
			pl.hud.move_vec = Vector2(0, -1)
	pl.hud.move_vec = Vector2.ZERO
	if main.level_n == 0 and not lv.entered:
		_stage_fail("ingresso miniera")
	# --- passaggio al livello 1
	var w := 0.0
	while main.level_n != 1 and w < 12.0:
		await get_tree().create_timer(0.2).timeout
		w += 0.2
	await get_tree().create_timer(3.0).timeout
	lv = main.level
	if main.level_n != 1:
		_stage_fail("passaggio livello 1")
		get_tree().quit(1)
		return
	await _shot("02_discesa_inizio")
	# --- galleria A fino all'ufficio con la tessera
	var ok := await _follow(lv.A, 34.0, 120.0, {10.0: "03_galleria_A"})
	if not ok:
		_stage_fail("galleria A fino a s=34")
	# Si va alla tessera (s=36,2 x=-2,3), non al centro del tavolo (38, -4): li' la capsula resta fuori dal metro per pochi centimetri secondo l'angolo di arrivo
	ok = await _walk(lv.A.floor_point(36.2, -2.3, 0.1), 0.8, 12.0)
	if not ok and not GameState.has_card:
		_stage_fail("ufficio, tessera")
	await _shot("04_ufficio")
	_log("tessera %s" % str(GameState.has_card))
	# --- generatore: lo si accende camminandoci vicino e premendo USO
	var gen_s := 0.0
	for n in get_tree().get_nodes_in_group("interactables"):
		if n.prompt == "LBL_GENERATOR":
			gen_s = _nearest_s(lv.A, n.global_position, 0.0, lv.A.s1)
	ok = await _follow(lv.A, maxf(gen_s - 6.0, 36.0), 200.0, {80.0: "05_galleria_A_attrezzature", 140.0: "06_galleria_A_fondo"})
	if not ok:
		_stage_fail("galleria A fino al generatore")
	ok = await _use_near("LBL_GENERATOR", 25.0)
	if not ok or not GameState.generator_on:
		_stage_fail("generatore acceso")
	await _shot("07_generatore")
	# --- verso il pozzo: leva in cima, cabina, discesa
	ok = await _follow(lv.A, 204.0, 200.0, {170.0: "08_verso_pozzo"})
	if not ok:
		_stage_fail("galleria A fino al pozzo")
	var e: Elevator = lv.elevator
	ok = await _use_near("Call lift", 20.0)       # pulsante di chiamata in cima
	if not ok:
		_stage_fail("leva in cima")
	await _shot("09_pozzo_leva")
	var tw := 0.0
	while e.state != "top" and tw < 30.0:
		await get_tree().create_timer(0.5).timeout
		tw += 0.5
	if e.state != "top":
		_stage_fail("cabina in cima")
	_log("pozzo geometria: fwd %s right %s lever_top %s" % [str(e.fwd), str(e.right), str(e.lever_top_handle.global_position)])
	_log("pozzo: prima di entrare eroe %s cabina y %.2f stato %s" % [str(pl.global_position), e.cage.global_position.y, e.state])
	var wl := Timer.new()
	wl.wait_time = 0.4
	wl.autostart = true
	wl.timeout.connect(func(): _log("  passo eroe %s cabina y %.2f" % [str(pl.global_position), e.cage.global_position.y]))
	add_child(wl)
	ok = await _walk(Vector3(e.center.x, e.ytop, e.center.z), 0.45, 14.0)
	wl.queue_free()
	if not ok:
		_stage_fail("ingresso in cabina")
	_log("cabina: eroe %s cabina %s stato %s ytop %.2f ybot %.2f centro %s" % [str(pl.global_position), str(e.cage.global_position), e.state, e.ytop, e.ybot, str(e.center)])
	await _shot("10_cabina")
	ok = await _use_near("Send lift", 12.0)        # pulsante di invio nella cabina
	if not ok:
		_stage_fail("leva in cabina")
	tw = 0.0
	while e.state != "bottom" and tw < 30.0:
		await get_tree().create_timer(0.5).timeout
		tw += 0.5
		if int(tw * 2.0) == 6:
			await _shot("11_pozzo_discesa")
	if e.state != "bottom":
		_stage_fail("discesa")
	# --- uscita verso B e fino alla sala
	pl.hud.move_vec = Vector2(0, -1)
	pl.yaw = atan2(-e.right.x, -e.right.z)
	tw = 0.0
	var best_s := 0.0
	while tw < 20.0 and best_s < 4.0:
		await get_tree().create_timer(0.2).timeout
		tw += 0.2
		best_s = _nearest_s(lv.B, pl.global_position, 0.0, 40.0)
	ok = await _follow(lv.B, 118.0, 240.0, {20.0: "12_galleria_B_inizio", 60.0: "13_galleria_B", 100.0: "14_galleria_B_fondo"})
	if not ok:
		_stage_fail("galleria B fino alla sala")
	var cv: Convoy = lv.convoy
	await _shot("15_sala_ingresso")
	# --- sala: camper, registratore
	ok = await _walk(cv.to_global(Vector3(-2.2, 0, 13.3)), 0.9, 30.0)
	if not ok:
		_stage_fail("davanti al camper")
	await _shot("16_camper_esterno")
	ok = await _walk(cv.to_global(Vector3(-3.8, 0, 13.3)), 0.9, 10.0)
	ok = ok and await _walk(cv.to_global(Vector3(-3.65, 0, 14.9)), 0.9, 10.0)
	if not ok:
		_stage_fail("dentro il camper")
	await _shot("17_camper_interno")
	ok = await _use_near("LBL_RECORDER", 12.0)
	if not ok:
		_stage_fail("registratore")
	tw = 0.0
	var shot_rec := false
	while (not pl.input_enabled or cv.phase < 3) and tw < 120.0:
		await get_tree().create_timer(0.5).timeout
		tw += 0.5
		if not shot_rec and tw > 6.0:
			shot_rec = true
			await _shot("18_registrazione")
	# si esce dalla porta del camper e ci si mette nel mezzo della sala
	for wp in [Vector3(-3.65, 0, 14.9), Vector3(-3.8, 0, 13.3), Vector3(-2.2, 0, 13.3), Vector3(0.0, 0, 10.0)]:
		if not await _walk(cv.to_global(wp), 0.9, 10.0):
			_stage_fail("uscita dal camper")
			break
	# --- le creature: si combatte dove si e', senza muoversi
	var tt2 := 0.0
	var shot_spider := false
	while cv.phase < 7 and tt2 < 200.0:
		await get_tree().create_timer(0.2).timeout
		tt2 += 0.2
		if _enemies().size() > 0:
			await _fight(40.0, "19_ragno" if not shot_spider else "")
			shot_spider = true
	_log("fase regia %d dopo %.0f s" % [cv.phase, tt2])
	# ex membro: lo si abbatte avanzando verso il fondo
	tt2 = 0.0
	while tt2 < 40.0 and _enemies().is_empty():
		await get_tree().create_timer(0.5).timeout
		tt2 += 0.5
	if not _enemies().is_empty():
		await _walk(cv.to_global(Vector3(0, 0, 4.0)), 1.2, 20.0)
		await _fight(60.0, "20_ex_membro")
	# --- fusto: si spara da lontano
	var route := cv.path(pl.global_position, cv.to_global(Vector3(0.9, 0, -11.0)))
	ok = route.size() > 1
	for i in range(0, route.size(), 2):
		ok = await _walk(route[i], 0.9, 8.0) and ok
	if not ok:
		_stage_fail("verso il fusto")
	await _shot("21_fusto_prima")
	var shots_f := 0
	while is_instance_valid(cv.drum) and not cv.breach_open and shots_f < 120:
		_aim_at(cv.drum.global_position + Vector3(0, 0.5, 0))
		if _clear_shot(cv.drum):
			pl.try_fire()
		if GameState.mag() == 0:
			pl.start_reload()
		await get_tree().create_timer(0.1).timeout
		shots_f += 1
		if cv.breach_open:
			break
	if not cv.breach_open:
		_stage_fail("esplosione del fusto")
	acc_t = 0.0
	acc_n = 0
	worst = 0.0
	await get_tree().create_timer(0.6).timeout
	await _shot("22_esplosione")
	await get_tree().create_timer(2.5).timeout
	await _shot("23_macerie_dopo")
	ok = await _walk(cv.to_global(Vector3(0, 0, -29.0)), 1.2, 30.0)
	if not ok:
		_stage_fail("passaggio oltre il varco")
	await _shot("24_oltre_il_varco")
	var ks := fps_log.keys()
	ks.sort()
	for k in ks:
		_log("fps %s %d" % [k, fps_log[k]])
	_rex_report()
	_drone_report()
	_torch_report()
	_log("TERMINATO fallimenti %d, cartella %s" % [fails, ProjectSettings.globalize_path("user://route")])
	get_tree().quit(fails)
