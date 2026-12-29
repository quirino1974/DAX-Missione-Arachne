extends RefCounted
##"il secondo drone volante se attivato non si vede". Acceso dall'interruttore delle Impostazioni deve stare davanti all'eroe, a sinistra,
## nell'inquadratura e senza muri in mezzo: in galleria al buio, nel convoglio, a qualita' bassa e alta, dopo la morte, dopo lo spegnimento.
## Solo queste prove: DAX_ONLY_D2=1 -- --selftest   (foto: DAX_D2_SHOTS=cartella, a schermo)

static func _wait(st: Node, s: float) -> void:
	await st.get_tree().create_timer(s).timeout

static func _shot(st: Node, name_: String) -> void:
	var dir := OS.get_environment("DAX_D2_SHOTS")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	st.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name_])

## cosa vede l'eroe: "" se il drone e' in vista, altrimenti il motivo
static func _unseen(st: Node, pl) -> String:
	var d := st.get_tree().get_first_node_in_group("drone2") as Drone
	if d == null or d.rig == null or d.rig.get_child_count() == 0:
		return "drone o modello assente"
	var p: Vector3 = d.rig.global_position
	var cam: Camera3D = pl.cam
	if not d.is_visible_in_tree():
		return "nascosto"
	if cam.is_position_behind(p):
		return "dietro la camera"
	var sz: Vector2 = cam.get_viewport().get_visible_rect().size
	var sp := cam.unproject_position(p)
	if sp.x < sz.x * 0.08 or sp.x > sz.x * 0.92 or sp.y < sz.y * 0.08 or sp.y > sz.y * 0.75:
		return "fuori inquadratura %s" % Vector2i(sp)
	var dist := p.distance_to(cam.global_position)
	if dist < 0.7 or dist > 4.0:
		return "distanza %.2f" % dist
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, 1)
	if not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return "coperto da un muro"
	var q2 := PhysicsPointQueryParameters3D.new()
	q2.position = p
	q2.collision_mask = 1
	if not pl.get_world_3d().direct_space_state.intersect_point(q2, 1).is_empty():
		return "dentro un solido"
	return ""

static func _look(st: Node, pl, label: String, shot := "") -> void:
	await _wait(st, 1.8)
	var why := _unseen(st, pl)
	var extra := 0.0
	while why != "" and extra < 8.0:      # nella suite intera il drone puo' arrivare tardi (salto lontano, macchina carica): si aspetta, con limite
		await _wait(st, 0.5)
		extra += 0.5
		why = _unseen(st, pl)
	if extra > 0.0:
		print("SELFTEST nota D2 %s: atteso %.1f s in piu' %s" % [label, extra, why])
	st.check("D2 %s: secondo drone in vista davanti all'eroe%s" % [label, "" if why == "" else " (" + why + ")"], why == "")
	if shot != "":
		await _shot(st, shot)

static func _switch(st: Node, main: Node, on: bool) -> void:
	var sm = main.hud.settings if main.get("hud") != null else main.player.hud.settings
	if GameSettings.second_drone() != on:
		sm.drone2_btn.pressed.emit()      # l'interruttore delle Impostazioni, come col dito
	await _wait(st, 1.5)

static func run(st: Node, lv, pl) -> void:
	var main: Node = st.main
	var was := GameSettings.second_drone()
	var q := AutoQuality.setting
	pl.input_enabled = true
	var god_was := GameState.god
	GameState.god = true
	Scout.ignore_enemies = true
	var cv = GameState.convoy_node
	for lvq in [[0, "bassa"], [2, "alta"]]:
		await _switch(st, main, false)
		AutoQuality.set_setting(lvq[0])
		var p: Vector3 = lv.A.floor_point(60.0, 0.0, 0.15)
		var f: Vector3 = lv.A.floor_point(61.0, 0.0, 0.15) - p
		var yaw := atan2(-f.x, -f.z)
		pl.teleport(p, yaw)
		pl.pitch = 0.0
		GameState.torch_on = false
		await _switch(st, main, true)
		var tag := "qualita' " + String(lvq[1])
		st.check("D2 %s: acceso dalle Impostazioni, ce n'e' uno" % tag, st.get_tree().get_nodes_in_group("drone2").size() == 1)
		await _look(st, pl, tag + ", galleria al buio", "d2_%s_a_buio" % lvq[1])
		GameState.torch_on = true
		await _look(st, pl, tag + ", galleria con la torcia", "d2_%s_b_torcia" % lvq[1])
		GameState.torch_on = false
		pl.yaw = yaw + PI
		await _look(st, pl, tag + ", eroe voltato indietro", "d2_%s_c_voltato" % lvq[1])
		pl.yaw = yaw + PI * 0.5      # faccia al muro della galleria
		await _look(st, pl, tag + ", faccia alla parete")
		pl.teleport(lv.A.floor_point(60.0, -1.8, 0.15), yaw)      # spalla sinistra contro la parete
		await _look(st, pl, tag + ", parete a sinistra", "d2_%s_d_parete" % lvq[1])
		if cv != null:
			pl.teleport(cv.to_global(Vector3(0.0, 0.15, 6.0)), cv.global_transform.basis.get_euler().y)
			await _wait(st, 3.0)      # salto lontano (> 32 m): il drone riparte da terra, come Moschito
			await _look(st, pl, tag + ", sala del convoglio", "d2_%s_e_convoglio" % lvq[1])
		# morte: atterra, ridecolla e torna in vista
		pl.teleport(p, yaw)
		await _wait(st, 0.5)
		GameState.player_died.emit()
		await _wait(st, 4.0)
		await _look(st, pl, tag + ", dopo la morte", "d2_%s_f_morte" % lvq[1])
		# ripresa: scena con il drone da ricreare (il gestore lo riaccende da se')
		var d2 := st.get_tree().get_first_node_in_group("drone2")
		d2.queue_free()
		await _wait(st, 1.5)
		await _look(st, pl, tag + ", ricreato dopo la ripresa")
	await _switch(st, main, false)
	st.check("D2 spento: sparisce", st.get_tree().get_nodes_in_group("drone2").is_empty())
	await _switch(st, main, was)
	AutoQuality.set_setting(q)
	GameState.god = god_was
	Scout.ignore_enemies = false
