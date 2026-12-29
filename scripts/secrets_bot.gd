extends Node
## Prova dei segreti giocando: --secretplay=CARTELLA (usare con --level=1 --gate --opendoors --god; il secrets.cfg del giocatore non viene scritto).
## L'eroe parte vicino a ogni luogo, poi cammina con il tasto W, guarda, preme E e usa il tastierino con clic e tasti veri. Foto e righe "SECRET OK|FAIL".

var main: Node
var pl: Node
var dir := ""
var fails := 0
var msgs: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _log(m: String) -> void:
	print("SECRET ", m)

func _check(n: String, ok: bool) -> void:
	if not ok:
		fails += 1
	_log(("OK " if ok else "FAIL ") + n)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(n: String) -> void:
	await _wait(0.4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(0.12)
	_key(code, false)
	await _wait(0.25)

## clic del mouse sul tasto a schermo del tastierino
func _click(label: String) -> bool:
	for b in pl.hud.keypad.find_children("*", "Button", true, false):
		if (b as Button).text == label:
			var c: Vector2 = (b as Button).get_global_rect().get_center()
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.position = c
				e.global_position = c
				e.pressed = down
				get_viewport().push_input(e, true)
				await _wait(0.08)
			return true
	return false

func _find(prompt: String) -> Interactable:
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		if n is Interactable and (n as Interactable).prompt == prompt:
			return n
	return null

func _look(p: Vector3) -> void:
	var d: Vector3 = p - pl.cam.global_position
	pl.yaw = atan2(-d.x, -d.z)
	pl.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.4, 1.4)

## punto di partenza libero a circa `dist` metri, con pavimento sotto e vista sull'oggetto
func _start_near(p: Vector3, dist: float) -> Vector3:
	var ds: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.7
	for d: float in [dist, dist * 0.7, dist * 0.5, 1.2]:
		for k in 16:
			var at := p + Vector3(sin(k * TAU / 16.0), 0.0, cos(k * TAU / 16.0)) * d
			var down := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at + Vector3(0, -3.0, 0))
			down.exclude = [pl.get_rid()]
			var h := ds.intersect_ray(down)
			if h.is_empty():
				continue
			var feet: Vector3 = h["position"]
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = cap
			sq.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0, 0.95, 0))
			sq.exclude = [pl.get_rid()]
			if not ds.intersect_shape(sq, 1).is_empty():
				continue
			var see := PhysicsRayQueryParameters3D.create(feet + Vector3(0, 1.6, 0), p)
			see.exclude = [pl.get_rid()]
			var sh := ds.intersect_ray(see)
			if not sh.is_empty() and (sh["position"] as Vector3).distance_to(p) > 0.7:
				continue
			return feet + Vector3(0, 0.05, 0)
	return Vector3.INF

## arriva davanti all'oggetto camminando: vero se il gioco lo propone come USA (quello sotto il mirino)
func _go(it: Interactable, name_: String, dist := 3.0) -> bool:
	if it == null or not it.is_inside_tree():
		_check(name_ + ": oggetto presente", false)
		return false
	var p := it.global_position
	var from := _start_near(p, dist)
	if from == Vector3.INF:
		_check(name_ + ": punto di partenza libero", false)
		return false
	pl.teleport(from, 0.0, 0.0)
	await _wait(1.2)
	_look(p)
	await _shot(name_ + "_0_arrivo")
	_key(KEY_W, true)
	var t := 0.0
	while t < 5.0:
		await _wait(0.05)
		t += 0.05
		_look(p)
		if pl.current_interact == it and Vector2(p.x - pl.global_position.x, p.z - pl.global_position.z).length() < maxf(1.4, it.reach * 0.6):
			break
	_key(KEY_W, false)
	await _wait(0.5)
	_look(p)
	await _wait(0.3)
	var ok: bool = pl.current_interact == it
	var cur: String = pl.current_interact.prompt if pl.current_interact != null else "nessuno"
	_check("%s: USA proposto (%s, distanza camera %.2f, portata %.1f)" % [name_, cur, pl.cam.global_position.distance_to(p), it.reach], ok)
	await _shot(name_ + "_1_davanti")
	return ok

func _use(name_: String) -> void:
	msgs.clear()
	await _tap(KEY_E)
	await _wait(0.6)
	_log("%s messaggi: %s" % [name_, " | ".join(msgs)])

func run() -> void:
	for a in LaunchArgs.get_user():
		if a.begins_with("--secretplay="):
			dir = a.substr(13)
	GameState.message.connect(func(t: String): msgs.append(t))
	Secrets.persist = false      # reset_all qui sotto non deve mai toccare il secrets.cfg del giocatore
	await _wait(14.0)
	pl = main.player
	var cv: Node = main.level.convoy
	Secrets.reset_all()

	# radio fantasma: accendi il ricevitore, gira FREQ fino a 4.0 MHz, ascolta
	var rx := _find("LBL_SW_RXPWR")
	if await _go(rx, "radio"):
		if not bool(cv.comms_sw["radio"]):
			await _use("radio RX")
		var fq := _find("LBL_SW_FREQ")
		_look(fq.global_position)
		await _wait(0.4)
		_check("radio: mirando la manopola FREQ si propone FREQ", pl.current_interact == fq)
		for k in 5:
			if int(cv.comms_sw["freq"]) == 1:
				break
			await _use("radio FREQ")
		_check("radio: accesa su 4.0 MHz", bool(cv.comms_sw["radio"]) and int(cv.comms_sw["freq"]) == 1)
		msgs.clear()
		await _wait(3.0)
		await _shot("radio_2_voce")
		await _wait(27.0)
		_log("radio ascolto: " + " | ".join(msgs))
		_check("radio: tre trasmissioni -> flag ghost_radio", Secrets.has_flag("ghost_radio"))

	# drone: Moschito nel condotto
	if await _go(_find("LBL_VENT"), "drone"):
		await _tap(KEY_F)
		_look(_find("LBL_VENT").global_position + Vector3(0, -0.25, 0))
		await _shot("drone_1_torcia")
		await _tap(KEY_F)
		_look(_find("LBL_VENT").global_position)
		await _use("drone")
		_check("drone: sigillo 4", Secrets.seals.has(4))
		await _shot("drone_2_dopo")
		await _use("drone ancora")

	# cane: Rex scava il cumulo nella galleria della miniera
	if await _go(_find("LBL_SEAL_DIG"), "cane", 4.0):
		var rex := get_tree().get_first_node_in_group("dog999") as Node3D
		for k in 40:
			if rex != null and rex.global_position.distance_to(_find("LBL_SEAL_DIG").global_position) < 5.0:
				break
			await _wait(0.25)
		_log("cane: distanza di Rex dal cumulo %.2f" % [rex.global_position.distance_to(_find("LBL_SEAL_DIG").global_position) if rex != null else -1.0])
		await _tap(KEY_F)
		var pile := _find("LBL_SEAL_DIG")
		var at: Vector3 = pile.global_position + Vector3(0, -0.3, 0)
		_look(at)
		await _shot("cane_1_torcia")
		_look(_find("LBL_SEAL_DIG").global_position)
		await _use("cane")
		_check("cane: sigillo 1", Secrets.seals.has(1))
		_look(at)
		await _shot("cane_2_dopo")
		await _tap(KEY_F)

	# torcia UV dal banco, scritta sullo specchio, armadietto 7 con il tastierino
	if await _go(_find("LBL_UV_TORCH"), "uv"):
		await _use("uv")
	_check("uv: torcia presa", Secrets.has_uv())
	var mir: Node3D = Secrets.spots.get("mirror")
	var fake := Interactable.new()      # solo bersaglio di sguardo per arrivare davanti allo specchio
	fake.prompt = "-"
	mir.add_child(fake)
	var from := _start_near(mir.global_position, 2.0)
	if from != Vector3.INF:
		pl.teleport(from, 0.0, 0.0)
		await _wait(1.0)
		_look(mir.global_position)
		for k in 3:
			if Secrets.uv_active():
				break
			await _tap(KEY_F)
		_check("specchio: con F la luce passa a UV e la scritta si vede", Secrets.uv_active() and mir.visible)
		_look(mir.global_position)
		await _shot("specchio_uv")
		await _tap(KEY_F)
		_check("specchio: spenta la UV la scritta sparisce", not mir.visible)
	else:
		_check("specchio: punto di vista libero", false)
	fake.queue_free()
	await _keypad_secret("LBL_LOCKER7", "armadietto", "6192", func(): return Secrets.seals.has(3), true)
	await _keypad_secret("LBL_PROG_CONSOLE", "console", "0999", func(): return Secrets.has_flag("console"), false)

	# gli altri sigilli, per arrivare alla sala campioni giocando
	var dag: Node3D = null
	for n in get_tree().get_nodes_in_group("pickups"):
		if n.kind == "dagger" and not n.taken:
			dag = n
	if dag != null:
		pl.teleport(_start_near(dag.global_position + Vector3(0, 0.3, 0), 1.2), 0.0, 0.0)
		await _wait(0.5)
		_key(KEY_W, true)
		for k in 30:
			_look(dag.global_position)
			await _wait(0.05)
			if GameState.has_dagger:
				break
		_key(KEY_W, false)
	_log("pugnale: " + str(GameState.has_dagger))
	if await _go(_find("LBL_COCOON"), "bozzolo"):
		await _use("bozzolo")
	_check("sigillo 2 (bozzolo)", Secrets.seals.has(2))
	if await _go(_find("LBL_SEAL6"), "registro"):
		await _use("registro")
	_check("sigillo 6 (registro)", Secrets.seals.has(6))
	GameState.rubles = 10
	if await _go(_find("LBL_BUY_SNACK"), "snack"):
		for k in 3:
			await _use("snack %d" % (k + 1))
			await _wait(1.5)
	_check("sigillo 5 (distributore)", Secrets.seals.has(5))
	_check("sei sigilli (%d)" % Secrets.count(), Secrets.count() == 6)

	# sala dei campioni: entra, legge, lascia il campione, esce
	if await _go(_find("LBL_VAULT_HATCH"), "sala"):
		var back: Vector3 = pl.global_position
		await _use("sala")
		await _wait(1.5)
		_check("sala: entrato", pl.global_position.distance_to(back) > 100.0 and pl.is_on_floor())
		pl.pitch = 0.0
		await _shot("sala_2_dentro")
		for s in [["LBL_VAULT_LOG", "registro_sala", "vault_truth"], ["LBL_VAULT_SAMPLE", "campione", "sample_left"]]:
			await _walk_use(s[0], s[1])
			_check("sala: " + s[1], Secrets.has_flag(s[2]))
		await _walk_use("LBL_VAULT_EXIT", "uscita")
		await _wait(1.0)
		_check("sala: tornato indietro", pl.global_position.distance_to(back) < 1.5)
		await _shot("sala_3_uscito")

	await _power_check(cv)
	_log("FINE fallimenti %d" % fails)
	get_tree().quit()

## dentro la sala campioni si va solo a piedi (niente teletrasporto)
func _walk_use(prompt: String, name_: String) -> void:
	var it := _find(prompt)
	var p := it.global_position
	_key(KEY_W, true)
	var t := 0.0
	while t < 7.0:
		_look(p)
		await _wait(0.05)
		t += 0.05
		if pl.current_interact == it and pl.cam.global_position.distance_to(p) < it.reach * 0.85:
			break
	_key(KEY_W, false)
	await _wait(0.4)
	_look(p)
	await _wait(0.3)
	_check("%s: USA proposto (%s)" % [name_, pl.current_interact.prompt if pl.current_interact != null else "nessuno"], pl.current_interact == it)
	await _shot(name_ + "_1_davanti")
	await _use(name_)
	await _shot(name_ + "_2_dopo")

## tastierino: codice sbagliato con i clic (rifiutato), Esc, riapertura, codice giusto con la tastiera o con i clic
func _keypad_secret(prompt: String, name_: String, code: String, done: Callable, keyboard: bool) -> void:
	if not await _go(_find(prompt), name_):
		return
	var kp: Keypad = pl.hud.keypad
	await _use(name_)
	_check(name_ + ": tastierino aperto e gioco in pausa", kp.visible and get_tree().paused)
	for ch in ["1", "2", "3", "4", "OK"]:
		await _click(ch)
	_check(name_ + ": codice sbagliato rifiutato", kp.visible and kp.info.text != "" and not done.call())
	await _shot(name_ + "_2_rifiutato")
	await _tap(KEY_ESCAPE)
	_check(name_ + ": Esc chiude e riprende il gioco", not kp.visible and not get_tree().paused)
	_check(name_ + ": Esc non apre il menu di pausa", not get_tree().paused)
	await _use(name_)
	if keyboard:
		for ch in code:
			await _tap((KEY_0 + int(ch)) as Key)
		await _tap(KEY_ENTER)
	else:
		for ch in code:
			await _click(ch)
		await _click("OK")
	await _wait(0.5)
	_check(name_ + ": codice giusto accettato", done.call() and not kp.visible and not get_tree().paused)
	await _shot(name_ + "_3_aperto")
	await _use(name_ + " di nuovo")
	_check(name_ + ": riuso senza tastierino", not kp.visible)

## una luce in attesa della corrente viene liberata prima e dopo il ripristino: non deve esserci SCRIPT ERROR nel log
func _power_check(cv: Node) -> void:
	var a := OmniLight3D.new()
	var b := OmniLight3D.new()
	add_child(a)
	add_child(b)
	var was: Array = cv.bunker_gated
	cv.bunker_gated = [[1, a, 1.0], [1, b, 1.0]]
	a.free()
	cv.bunker_dark = true
	cv._bunker_power_restore(false)
	b.free()
	await _wait(4.0)
	cv.bunker_gated = was
	_log("corrente: prova con luci liberate eseguita")
