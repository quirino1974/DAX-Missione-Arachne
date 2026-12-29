extends RefCounted
## L'ascensore nel gioco vero, cioe' col livello 1 costruito in anticipo a 20 km e poi adottato (le prove con --level=1 non ci passano).
## Gira dentro il selftest del livello 0 (--selftest --level=0): posizione di cabina, contrappeso, corpi e di ogni altro nodo; poi ogni comando
## (pulsante USE, tasto E, tocco sulla pulsantiera) per ogni pulsantiera, prima e dopo la corrente, con l'eroe sotto la cabina, uscita e rientro,
## ripresa dal checkpoint dopo morte (livello ricostruito e adottato di nuovo). Foto: DAX_TL_SHOTS=cartella (a schermo).

const DY := preload("res://scripts/selftest_dy.gd")

static func _wait(st: Node, s: float) -> void:
	await st.get_tree().create_timer(s).timeout

static func _shot(st: Node, name_: String) -> void:
	var dir := OS.get_environment("DAX_TL_SHOTS")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await _wait(st, 0.8)
	await RenderingServer.frame_post_draw
	st.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name_])

static func _far(n: Node, out: Array) -> void:
	if n is Node3D and absf((n as Node3D).global_position.x) > 5000.0:
		out.append(String(n.name))
		return
	for c in n.get_children():
		_far(c, out)

static func _park(e: Elevator, at: String) -> void:
	e.cage.position.y = e.ytop if at == "top" else e.ybot
	e.state = at
	e._set_gates()

## posto dell'eroe davanti al comando: [posizione, punto da guardare]
static func _spot(e: Elevator, which: String) -> Array:
	match which:
		"top":
			return [Vector3(e.center.x, e.ytop + 0.1, e.center.z) + e.fwd * -3.6, e.lever_top_handle.global_position + Vector3(0, 0.95, 0)]
		"bottom":
			var p: Vector3 = e.panel_bottom.global_position
			return [p + e.panel_bottom.global_transform.basis.z * 1.3 + Vector3(0, 0.1, 0), p + Vector3(0, 0.95, 0)]
	return [e.cage.to_global(Vector3(0.3, 0.05, 0.4)), e.cage.to_global(Vector3(-1.0, 1.0, -1.1))]

static func _aim(st: Node, e: Elevator, pl, which: String) -> Vector3:
	var s := _spot(e, which)
	pl.teleport(s[0], 0.0)
	await _wait(st, 0.3)
	var v: Vector3 = s[1] - pl.cam.global_position
	pl.yaw = atan2(-v.x, -v.z)
	pl.pitch = atan2(v.y, Vector2(v.x, v.z).length())
	await _wait(st, 0.3)
	return s[1]

## preme il comando nel modo chiesto; torna la scritta proposta
static func _press(st: Node, e: Elevator, pl, which: String, how: String) -> String:
	var at := await _aim(st, e, pl, which)
	var nm: String = pl.current_interact.prompt if pl.current_interact != null else "-"
	pl.hud._layout()
	match how:
		"USE":
			var p: Vector2 = pl.hud.buttons["use"][0]
			DY._touch(pl.hud, 9, p, true)
			DY._touch(pl.hud, 9, p, false)
		"tasto E":
			var ev := InputEventKey.new()
			ev.physical_keycode = KEY_E
			ev.pressed = true
			pl._input(ev)
		"tocco":
			var sp: Vector2 = pl.cam.unproject_position(at) + Vector2(50, 30)
			DY._touch(pl.hud, 9, sp, true)
			DY._touch(pl.hud, 9, sp, false)
	await _wait(st, 0.2)
	return nm

static func _finish(st: Node, e: Elevator) -> void:
	var t := 0.0
	while e.state == "moving" and t < 25.0:
		await _wait(st, 0.2)
		t += 0.2
	await _wait(st, 0.8)

## i quattro comandi (chiamata in cima, chiamata in fondo, invio dalla cabina ai due piani) nei tre modi
static func _matrix(st: Node, e: Elevator, pl, label: String, hows: Array) -> void:
	for c in [["top", "bottom", "top", "Call lift"], ["bottom", "top", "bottom", "Call lift"], ["cab", "top", "bottom", "Send lift"], ["cab", "bottom", "top", "Send lift"]]:
		for how in hows:
			_park(e, c[1])
			await _wait(st, 0.3)
			var nm := await _press(st, e, pl, c[0], how)
			var moving := e.state == "moving"
			await _finish(st, e)
			var y := e.ytop if c[2] == "top" else e.ybot
			var ride: bool = c[0] != "cab" or absf(pl.global_position.y - y) < 0.4
			st.check("TL %s: pulsantiera %s con %s, cabina %s -> %s (%s)" % [label, c[0], how, c[1], c[2], nm], nm == c[3] and moving and e.state == c[2] and absf(e.cage.global_position.y - y) < 0.05 and ride)

static func _placed(st: Node, lv, label: String) -> void:
	var e: Elevator = lv.elevator
	var want := Vector3(e.center.x, e.ytop, e.center.z)
	var rid := e.cage.get_rid()
	var body: Vector3 = (PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D).origin
	st.check("TL %s: cabina in cima al SUO pozzo, nodo %s e collisione %s" % [label, e.cage.global_position.snapped(Vector3.ONE * 0.1), body.snapped(Vector3.ONE * 0.1)], e.cage.global_position.distance_to(want) < 0.1 and body.distance_to(want) < 0.1)
	var out := []
	_far(lv, out)
	st.check("TL %s: nessun nodo rimasto ai 20 km della costruzione anticipata (%d %s)" % [label, out.size(), out.slice(0, 4)], out.is_empty())

static func run(st: Node, main: Node) -> void:
	var lv = main.level
	var pl = main.player
	var e: Elevator = lv.elevator
	pl.input_enabled = true
	GameState.god = true
	Dog999.no_fire = true
	await _wait(st, 1.0)
	await _placed(st, lv, "ingresso vero")
	# a piedi dal pianerottolo in cabina: c'e' davvero sotto i piedi
	pl.teleport(Vector3(e.center.x, e.ytop + 0.15, e.center.z) + e.fwd * -3.3, 0.0)
	await _wait(st, 0.5)
	await DY._walk(st, pl, Vector3(e.center.x, e.ytop, e.center.z))
	await _wait(st, 0.8)
	st.check("TL ingresso vero: dal pianerottolo si cammina in cabina senza cadere (y %.2f)" % pl.global_position.y, absf(pl.global_position.y - e.ytop) < 0.3)
	await _shot(st, "a_pianerottolo_cabina")
	# senza corrente: ogni comando risponde e niente si muove
	if not GameState.generator_on:
		for c in [["top", "bottom"], ["bottom", "top"], ["cab", "top"]]:
			for how in ["USE", "tasto E", "tocco"]:
				_park(e, c[1])
				await _wait(st, 0.3)
				var nm := await _press(st, e, pl, c[0], how)
				var lbl: String = pl.current_interact.text() if pl.current_interact != null else "-"
				st.check("TL senza corrente: pulsantiera %s con %s (%s, '%s'): ferma" % [c[0], how, nm, lbl], nm != "-" and lbl == "LIFT: NO POWER" and e.state == c[1])
		_park(e, "top")
		GameState.has_card = true
		lv._generator_use(MeshInstance3D.new())
		await _wait(st, 2.0)
	await _matrix(st, e, pl, "con corrente", ["USE", "tasto E", "tocco"])
	# eroe sotto la cabina (piede del pozzo) che la chiama: non resta schiacciato ne' finisce sotto il pavimento
	_park(e, "top")
	pl.teleport(Vector3(e.center.x, e.ybot + 0.1, e.center.z), 0.0)
	await _wait(st, 0.5)
	st.check("TL eroe sotto la cabina: il comando e' 'Call lift'", pl.current_interact != null and pl.current_interact.prompt == "Call lift")
	pl.do_interact()
	await _finish(st, e)
	st.check("TL eroe sotto la cabina: alla fine e' sul pavimento della cabina arrivata (eroe %.2f, cabina %.2f, %s)" % [pl.global_position.y, e.cage.global_position.y, e.state], e.state == "bottom" and absf(pl.global_position.y - e.ybot) < 0.4)
	await _shot(st, "b_sotto_cabina_arrivata")
	var nm2 := await _press(st, e, pl, "cab", "USE")
	await _finish(st, e)
	st.check("TL eroe sotto la cabina: poi USE lo porta in cima (%s, y %.2f)" % [nm2, pl.global_position.y], e.state == "top" and absf(pl.global_position.y - e.ytop) < 0.4)
	# uscita dalla zona e rientro: la cabina resta dove era e risponde
	for at in ["top", "bottom"]:
		_park(e, at)
		pl.teleport(lv.A.floor_point(40.0, 0.0, 0.2), 0.0)
		await _wait(st, 3.0)
		var nm3 := await _press(st, e, pl, "cab", "USE")
		await _finish(st, e)
		st.check("TL uscita e rientro nella zona (cabina %s): USE parte (%s, %s)" % [at, nm3, e.state], e.state == ("bottom" if at == "top" else "top"))
	# morte e ripresa dal checkpoint: livello ricostruito in anticipo e adottato di nuovo
	for at in ["bottom", "top"]:
		_park(e, at)
		await _wait(st, 0.3)
		var s := _spot(e, "cab")
		pl.teleport(s[0], 0.0)
		await _wait(st, 0.8)
		var d: Dictionary = SaveGame._unwrap(SaveGame._wrap(SaveGame.capture(main, {})))
		main._load_level(0)
		await _wait(st, 0.5)
		main._prebuild_start()
		var t := 0.0
		while (main._pre == null or not main._pre.is_built) and t < 90.0:
			await _wait(st, 0.5)
			t += 0.5
		# gli stessi passi di Flow._restore (nelle prove Flow non c'e')
		GameState.reset()
		SaveGame.apply_gs(d.get("gs", {}))
		main._enter_mine()
		await _wait(st, 1.0)
		while main.level_n != 1 or main.transitioning:
			await _wait(st, 0.5)
		SaveGame.apply_gs(d.get("gs", {}))
		var pos: Vector3 = d["pos"]
		main.level.elevator.power_on()
		pos = SaveGame.apply_elevator(main.level, String(d.get("elevator", "")), pos)
		GameState.generator_on = true
		pl.teleport(pos + Vector3(0, 0.1, 0), float(d.get("yaw", 0.0)))
		SaveGame.after_restore(main)
		t = 0.0
		while (main.level_n != 1 or main.transitioning) and t < 60.0:
			await _wait(st, 0.5)
			t += 0.5
		await _wait(st, 1.5)
		lv = main.level
		e = lv.elevator
		pl.input_enabled = true
		GameState.god = true
		var y := e.ytop if at == "top" else e.ybot
		st.check("TL ripresa con cabina %s: cabina ed eroe li' (cabina %s %.2f, eroe %.2f)" % [at, e.state, e.cage.global_position.y, pl.global_position.y], e.state == at and absf(e.cage.global_position.y - y) < 0.1 and absf(pl.global_position.y - y) < 0.4 and absf(e.cage.global_position.x - e.center.x) < 0.1)
		var out := []
		_far(lv, out)
		st.check("TL ripresa con cabina %s: nessun nodo ai 20 km (%d)" % [at, out.size()], out.is_empty())
		await _shot(st, "c_ripresa_" + at)
		await _matrix(st, e, pl, "dopo la ripresa (%s)" % at, ["USE"])
