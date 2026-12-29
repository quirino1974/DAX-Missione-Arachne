extends "res://scripts/route_bot.gd"
## Prova della fuga dal reattore: l'eroe parte nell'atrio del reattore e, usando SOLO i comandi del giocatore (joystick virtuale, USO),
## chiude le due valvole, abbassa la leva delle pompe (parte il timer di 3 minuti), apre la porticina del condotto, la porta con maniglia e il portello.
## Poi fotografa il finale (porta, boato, bagliore, DAX LIVES). Avvio: --escapetest [--shotdir=DIR] (livello 1, --god consigliato). Log "ESCAPE ...".

var out_dir := "user://esc"
var reactor: ReactorRoom

func _elog(m: String) -> void:
	print("ESCAPE ", m)

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	_elog("shot %s timer_left %.1f pos %s" % [name, (reactor.timer_left if reactor != null else -1.0), str(pl.global_position)])

func _loc(x: float, z: float) -> Vector3:
	return reactor.to_global(Vector3(x, ReactorRoom.YF, z))

func _step(label: String, ok: bool) -> void:
	var lp := reactor.to_local(pl.global_position)
	_elog("%s: %s (timer %.1f s, tempo di gioco %.1f, posizione nel reattore x %.1f z %.1f)" % [label, "OK" if ok else "FALLITO", reactor.timer_left, Time.get_ticks_msec() / 1000.0, lp.x, lp.z])
	if not ok:
		fails += 1

## modo --escapemode=post: dal punto "post" usa il quadro di emergenza (interruttore generale, alimentazione di linea) e fotografa leve, spia e treno
func _run_post() -> void:
	var cv: Object = GameState.convoy_node
	var rg: Variant = cv.room_global("post")
	pl.teleport(rg as Vector3, 0.0)
	await get_tree().create_timer(1.5).timeout
	await _snap("p00_prima")
	_elog("quadro: usa MAIN BREAKER: %s" % str(await _use_near("LBL_POST_BREAKER", 25.0)))
	await get_tree().create_timer(1.0).timeout
	await _snap("p01_interruttore")
	for it in get_tree().get_nodes_in_group("interactables"):      # il bot sceglie sempre l'interruttore piu' vicino: due passi a sinistra, come farebbe una persona
		if it.prompt == "LBL_POST_FEED":
			pl.teleport(Vector3(it.global_position.x, pl.global_position.y, it.global_position.z - 0.3), 0.0)
	await get_tree().create_timer(0.5).timeout
	_elog("quadro: usa LINE FEED: %s" % str(await _use_near("LBL_POST_FEED", 25.0)))
	await get_tree().create_timer(1.0).timeout
	await _snap("p02_linea")
	await get_tree().create_timer(6.0).timeout
	await _snap("p03_spia_verde")
	_elog("quadro: breaker %s feed %s station_power %s" % [str(cv.get("post_breaker")), str(cv.get("post_feed")), str(cv.get("station_power"))])
	get_tree().quit()

func run() -> void:
	pl = main.player
	var mode := ""
	for a in LaunchArgs.get_user():
		if String(a).begins_with("--shotdir="):
			out_dir = String(a).substr(10)
		if String(a).begins_with("--escapemode="):
			mode = String(a).substr(13)
	if mode == "post":
		GameState.god = true
		await get_tree().create_timer(4.0).timeout
		await _run_post()
		return
	GameState.god = true
	await get_tree().create_timer(4.0).timeout
	var cv: Object = GameState.convoy_node
	if cv == null or cv.get("reactor") == null:
		_elog("FALLITO: nessun reattore nel livello")
		get_tree().quit()
		return
	reactor = cv.get("reactor")
	GameState.has_card = true
	var fwd: Vector3 = reactor.global_transform.basis * Vector3(1, 0, 0)
	pl.teleport(_loc(15.5, 4.0) + Vector3(0, 0.15, 0), atan2(-fwd.x, -fwd.z))
	await get_tree().create_timer(1.0).timeout
	await _snap("e00_atrio")
	_step("atrio -> sala", await _walk(_loc(24.0, 4.0), 1.0, 25.0))
	await _snap("e01_sala")
	var t_in := Time.get_ticks_msec()
	_step("valvola A", await _use_near("LBL_VALVE_A", 25.0))
	_step("valvola B", await _use_near("LBL_VALVE_B", 25.0))
	await _snap("e02_valvole")
	_step("leva pompe", await _use_near("LBL_PUMP_BREAKER", 25.0) and reactor.cooling_stopped)
	var t_cool := Time.get_ticks_msec()
	_elog("dalla porta a vetri alla leva: %.1f s" % ((t_cool - t_in) / 1000.0))
	await get_tree().create_timer(0.8).timeout
	await _snap("e03_timer")
	_step("porticina del condotto", await _use_near("LBL_ESC_DOOR", 25.0))
	await get_tree().create_timer(1.0).timeout
	_step("allineamento alla porticina", await _walk(_loc(21.6, 8.6), 0.4, 10.0))      # il bot non sa scivolare lungo la parete: si mette in asse, poi entra
	_step("verso il condotto", await _walk(_loc(21.6, 13.0), 1.0, 20.0))
	await _snap("e04_condotto")
	_step("porta con maniglia", await _use_near("LBL_ESC_HANDLE", 25.0))
	await get_tree().create_timer(1.0).timeout
	_step("verso il portello", await _walk(_loc(21.6, 31.5), 1.0, 25.0))
	await _snap("e05_portello")
	var ok_h := await _use_near("LBL_HATCH", 25.0)
	var used := (Time.get_ticks_msec() - t_cool) / 1000.0
	_step("portello", ok_h and reactor.escaped)
	_elog("RISULTATO: dalla leva al portello %.1f s su 180 (margine %.1f s)" % [used, 180.0 - used])
	var t0 := Time.get_ticks_msec()
	for st in [[2.0, "f00_inizio"], [6.5, "f01_porta"], [9.6, "f02_boato"], [10.3, "f03_bagliore"], [13.5, "f04_dopo"], [26.0, "f05_radio"], [37.0, "f06_dax_lives"], [41.0, "f07_dax_lives2"]]:
		while (Time.get_ticks_msec() - t0) / 1000.0 < float(st[0]):
			await get_tree().create_timer(0.1).timeout
		await _snap(String(st[1]))
	_elog("TERMINATO fallimenti %d" % fails)
	get_tree().quit()
