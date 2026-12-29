extends RefCounted
##"la cabina dell'ascensore non sale". Corse dell'ascensore fatte con i comandi touch veri (joystick sotto il pollice e pulsante USE):
## discesa e risalita, risalita spingendo col joystick, Rex e Moschito a bordo, e ripresa dal checkpoint salvato in fondo (dopo morte o riapertura).
## Solo queste prove: DAX_ONLY_DY=1 -- --selftest

static func _wait(st: Node, s: float) -> void:
	await st.get_tree().create_timer(s).timeout

static func _touch(hud: Node, idx: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = pressed
	hud._input(ev)

static func _stick(hud: Node, v: Vector2) -> void:      # v = direzione del pollice (0,-1 = avanti)
	var o := Vector2(220.0, hud.size.y - 200.0)
	if v == Vector2.ZERO:
		if hud.touches.get(7, "") != "":
			_touch(hud, 7, o, false)
		return
	if hud.touches.get(7, "") == "":
		_touch(hud, 7, o, true)
	var ev := InputEventScreenDrag.new()
	ev.index = 7
	ev.position = o + v * float(hud.JOY_R) * GameSettings.touch()
	hud._input(ev)

## cammina col joystick fino al punto (solo piano orizzontale); torna la distanza rimasta
static func _walk(st: Node, pl, to: Vector3, tol := 0.25, secs := 6.0) -> float:
	var t := 0.0
	var d := 99.0
	while t < secs:
		var v: Vector3 = to - pl.global_position
		v.y = 0.0
		d = v.length()
		if d <= tol:
			break
		pl.yaw = atan2(-v.x, -v.z)
		_stick(pl.hud, Vector2(0, -0.75))
		await st.get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	_stick(pl.hud, Vector2.ZERO)
	await _wait(st, 0.3)
	return d

## guarda il comando e preme il pulsante USE sullo schermo; torna la scritta che c'era sul pulsante ("" = il pulsante non c'era)
static func _use(st: Node, pl, at: Vector3) -> String:
	var v: Vector3 = at - pl.cam.global_position
	pl.yaw = atan2(-v.x, -v.z)
	pl.pitch = atan2(v.y, Vector2(v.x, v.z).length())
	await _wait(st, 0.3)
	if pl.current_interact == null:
		return ""
	var nm: String = pl.current_interact.prompt
	pl.hud._layout()
	var p: Vector2 = pl.hud.buttons["use"][0]
	_touch(pl.hud, 9, p, true)
	_touch(pl.hud, 9, p, false)
	await _wait(st, 0.1)
	return nm

## aspetta la fine della corsa; torna lo scarto massimo tra i piedi dell'eroe e il pavimento della cabina
static func _ride(st: Node, e: Elevator, pl, push: Vector2 = Vector2.ZERO) -> float:
	var worst := 0.0
	var t := 0.0
	while t < 25.0 and e.state == "moving":
		if push != Vector2.ZERO:
			_stick(pl.hud, push)
		await _wait(st, 0.1)
		t += 0.1
		worst = maxf(worst, absf(pl.global_position.y - e.cage.global_position.y))
	_stick(pl.hud, Vector2.ZERO)
	await _wait(st, 1.0)
	return worst

static func _panel_pos(e: Elevator) -> Vector3:
	return e.cage.to_global(Vector3(-1.0, 1.0, -1.1))

## dal centro della cabina cammina alla pulsantiera di invio e la preme
static func _send(st: Node, e: Elevator, pl) -> String:
	await _walk(st, pl, e.cage.to_global(Vector3(-0.5, 0.0, -0.3)))
	return await _use(st, pl, _panel_pos(e))

static func _at(pl, y: float) -> bool:
	return absf(pl.global_position.y - y) < 0.4

static func run(st: Node, lv, pl) -> void:
	var e: Elevator = lv.elevator
	pl.input_enabled = true
	GameState.god = true
	if not GameState.generator_on:
		GameState.has_card = true
		lv._generator_use(MeshInstance3D.new())
	await _wait(st, 2.0)
	var dog = st.get_tree().get_first_node_in_group("dog999")
	var drn = st.get_tree().get_first_node_in_group("drone")
	# dal pianerottolo alla cabina camminando
	var land: Vector3 = e.center + e.fwd * -3.3
	pl.teleport(Vector3(land.x, e.ytop + 0.15, land.z), 0.0)
	await _wait(st, 0.5)
	await _walk(st, pl, Vector3(e.center.x, e.ytop, e.center.z))
	st.check("DY touch: dal pianerottolo si cammina in cabina", e.state == "top" and _at(pl, e.ytop))
	var nm := await _send(st, e, pl)
	st.check("DY touch: USE sulla pulsantiera di cabina fa partire la discesa (%s)" % nm, nm == "Send lift" and e.state == "moving")
	var w := await _ride(st, e, pl)
	st.check("DY discesa: eroe sul pavimento della cabina (scarto %.2f)" % w, e.state == "bottom" and _at(pl, e.ybot) and w < 0.5)
	# risalita
	nm = await _send(st, e, pl)
	st.check("DY touch: in fondo USE in cabina fa partire la salita (%s)" % nm, nm == "Send lift" and e.state == "moving")
	w = await _ride(st, e, pl)
	st.check("DY salita: eroe e cabina arrivano in cima (scarto %.2f)" % w, e.state == "top" and _at(pl, e.ytop) and w < 0.5)
	# corse spingendo col joystick contro colonna, sponde e cancelli, con Rex, Moschito e una cassa addosso
	for push in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
		for leg in ["bottom", "top"]:
			if dog != null:
				dog.global_position = e.cage.to_global(Vector3(0.7, 0.1, 0.6))
			if drn != null:
				drn.global_position = e.cage.to_global(Vector3(-0.6, 1.8, 0.4))
			nm = await _send(st, e, pl)
			w = await _ride(st, e, pl, push)
			var want: float = e.ybot if leg == "bottom" else e.ytop
			st.check("DY corsa %s spingendo %s con Rex e Moschito (scarto %.2f, y %.2f)" % [leg, push, w, pl.global_position.y], e.state == leg and _at(pl, want) and w < 0.5)
			if e.state != leg or not _at(pl, want):
				print("SELFTEST dbg DY nm=", nm, " state=", e.state, " eroe ", e.cage.to_local(pl.global_position))
				return
	# due nemici nella cabina insieme all'eroe
	var wt := 0.0
	while lv.convoy == null and wt < 90.0:
		await _wait(st, 1.0)
		wt += 1.0
	if lv.convoy != null:
		for leg in ["bottom", "top"]:
			var foes := []
			for k in ["rat", "exmember"]:
				var foe := Enemy.make(k, lv.convoy, pl)
				lv.add_child(foe)
				foe.global_position = e.cage.to_global(Vector3(0.8 if k == "rat" else -0.2, 0.1, 0.8))
				foes.append(foe)
			await _wait(st, 0.3)
			nm = await _send(st, e, pl)
			w = await _ride(st, e, pl)
			st.check("DY corsa %s con un topo e un mutante a bordo (%s, scarto %.2f)" % [leg, nm, w], e.state == leg and _at(pl, e.ybot if leg == "bottom" else e.ytop) and w < 0.5)
			for foe in foes:
				if is_instance_valid(foe):
					foe.queue_free()
	# checkpoint salvato in cabina in fondo, poi morte o riapertura: la scena riparte con la cabina in cima
	nm = await _send(st, e, pl)
	await _ride(st, e, pl)
	await _walk(st, pl, Vector3(e.center.x, e.ybot, e.center.z))
	await _resume_case(st, lv, pl, "salvato in cabina in fondo")
	# salvato in galleria B, cabina in fondo
	await _walk(st, pl, e.center + e.right * 6.0)
	await _resume_case(st, lv, pl, "salvato in galleria B")

## controllo corto per il selftest normale: dopo la ripresa la cabina e' al piano dell'eroe (poi tutto come prima)
static func quick(st: Node, lv, pl) -> void:
	var e: Elevator = lv.elevator
	var was := e.state
	var y := e.cage.position.y
	for c in [["bottom", e.ybot, "bottom"], ["top", e.ytop, "top"], ["", e.ybot, "bottom"], ["moving", e.ybot, "bottom"]]:
		e.cage.position.y = e.ytop      # come in una scena appena caricata
		e.state = "top"
		await _wait(st, 0.1)
		var at := SaveGame.apply_elevator(lv, c[0], Vector3(e.center.x + 0.3, float(c[1]) + 0.4, e.center.z))
		await _wait(st, 0.1)
		st.check("ascensore dopo la ripresa (stato salvato '%s'): cabina al piano dell'eroe, eroe sul suo pavimento" % c[0], e.state == c[2] and absf(e.cage.position.y - float(c[1])) < 0.05 and absf(at.y - float(c[1])) < 0.05)
	e.cage.position.y = y
	e.state = was
	e._set_gates()
	await _wait(st, 0.2)

## riproduce la ripresa: cabina come in una scena appena caricata (in cima), poi gli stessi passi di Flow._restore
static func _resume_case(st: Node, lv, pl, label: String) -> void:
	var e: Elevator = lv.elevator
	var d: Dictionary = SaveGame._unwrap(SaveGame._wrap(SaveGame.capture(st.main, {})))
	e.cage.position.y = e.ytop
	e.state = "top"
	e._set_gates()
	pl.teleport(Vector3(0, 500.0, 0), 0.0)
	await _wait(st, 0.2)
	SaveGame.apply_elevator(lv, String(d.get("elevator", "")), d["pos"])
	pl.teleport(d["pos"] + Vector3(0, 0.1, 0), float(d.get("yaw", 0.0)))
	await _wait(st, 1.0)
	st.check("DY ripresa (%s): la cabina e' in fondo, dove era stata salvata (%s)" % [label, e.state], e.state == "bottom" and absf(e.cage.position.y - e.ybot) < 0.05 and _at(pl, e.ybot))
	await _walk(st, pl, Vector3(e.center.x, e.ybot, e.center.z), 0.3, 8.0)
	var nm := await _send(st, e, pl)
	var w := await _ride(st, e, pl)
	st.check("DY ripresa (%s): con USE si risale in cima (%s, scarto %.2f)" % [label, nm, w], e.state == "top" and _at(pl, e.ytop) and w < 0.5)
	# e si ridiscende per il caso successivo
	nm = await _send(st, e, pl)
	await _ride(st, e, pl)
