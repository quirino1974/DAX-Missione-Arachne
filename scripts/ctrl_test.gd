extends RefCounted
## Prova dei comandi touch: eventi InputEventScreenTouch/Drag simulati e foto del HUD.
## godot ... --resolution 1280x720 -- --ctrltest=<cartella>   (usare un XDG_DATA_HOME di prova: le impostazioni vengono toccate)

static var fails := 0

static func check(name: String, cond: bool) -> void:
	print("CTRLTEST ", "OK   " if cond else "FAIL ", name)
	if not cond:
		fails += 1

static func _wait(main: Node, s: float) -> void:
	await main.get_tree().create_timer(s).timeout

static func _touch(hud: Node, idx: int, pos: Vector2, pressed: bool, canceled := false) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = pressed
	ev.canceled = canceled
	hud._input(ev)

static func _drag(hud: Node, idx: int, pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	ev.relative = rel
	hud._input(ev)

static func _shot(main: Node, dir: String, nm: String) -> void:
	await _wait(main, 0.25)
	await RenderingServer.frame_post_draw
	main.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])

## nessuna coppia di pulsanti sovrapposta e tutti dentro lo schermo
static func _layout_ok(hud: Node) -> String:
	hud._layout()
	var ks: Array = hud.buttons.keys()
	for i in ks.size():
		var a: Array = hud.buttons[ks[i]]
		var p: Vector2 = a[0]
		var r: float = a[1]
		if p.x - r < 0.0 or p.y - r < 0.0 or p.x + r > hud.size.x or p.y + r > hud.size.y:
			return "fuori schermo " + String(ks[i])
		if p.distance_to(Vector2(hud.size) * 0.5) < r + 40.0:
			return "sul mirino " + String(ks[i])
		for j in range(i + 1, ks.size()):
			var b: Array = hud.buttons[ks[j]]
			if p.distance_to(b[0]) < r * 1.04 + float(b[1]) * 1.04:
				return "%s su %s" % [ks[i], ks[j]]
	return ""

## tutti gli elementi a schermo come [nome, Rect2] (pulsanti: quadrato circoscritto, controllato come cerchio)
static func _elements(hud: Node) -> Array:
	var pt = hud.painter
	var out := [["stato", pt.PANEL], ["munizioni", pt.ammo_plate().rect]]
	for i in 5:
		out.append(["chiave%d" % i, pt.key_at(i)])
	if pt.timer_rect().has_area():
		out.append(["timer", pt.timer_rect()])
	var ov = hud.hostile_ov
	if not ov.cur.is_empty() and ov.alpha > 0.01:
		out.append(["allarme", Rect2(ov.move_to if ov.move_to != Vector2.INF else Vector2(HostileOverlay.BUBBLE_X, ov.top_y), Vector2(ov.last_w, ov.last_h))])
	var blocks: Array = pt.text_blocks()
	for i in blocks.size():
		out.append(["testo%d" % i, blocks[i]])
	if not pt.use_label().is_empty():
		out.append(["scritta_use", pt.use_label().rect])
	for k in hud.buttons:
		if (k == "use" and pt.use_label().is_empty()) or (k == "dbl" and GameState.weapon != GameState.Weapon.DOUBLE) or (k == "ammo" and not hud.ammo_button_visible()):
			continue
		var b: Array = hud.buttons[k]
		var r: float = float(b[1]) * 1.04
		out.append(["btn_" + String(k), Rect2((b[0] as Vector2) - Vector2(r, r), Vector2(r, r) * 2.0)])
	var jc: Vector2 = pt.joy_rest(blocks)
	if jc != Vector2.INF:
		var jr: float = hud.JOY_R * GameSettings.touch()
		out.append(["joystick", Rect2(jc - Vector2(jr, jr), Vector2(jr, jr) * 2.0)])
	return out

## "" se nessun elemento si sovrappone o esce dallo schermo (le chiavi stanno dentro il pannello di stato; i pulsanti tra loro sono gia' controllati da _layout_ok)
static func _overlaps(hud: Node) -> String:
	hud._layout()
	var el := _elements(hud)
	var bad := []
	for i in el.size():
		var an: String = el[i][0]
		var a: Rect2 = el[i][1]
		if not Rect2(Vector2.ZERO, hud.size).grow(0.5).encloses(a):
			bad.append("fuori schermo " + an)
		for j in range(i + 1, el.size()):
			var bn: String = el[j][0]
			var b: Rect2 = el[j][1]
			if (an.begins_with("btn_") and bn.begins_with("btn_")) or (an == "stato" and bn.begins_with("chiave")):
				continue
			var hit := a.intersects(b)
			if an.begins_with("btn_") or bn.begins_with("btn_"):
				var circ := a if an.begins_with("btn_") else b
				var box := b if an.begins_with("btn_") else a
				hit = circ.get_center().distance_to(circ.get_center().clamp(box.position, box.end)) < circ.size.x * 0.5
			if hit:
				bad.append("%s su %s" % [an, bn])
	return ", ".join(bad)

## caso peggiore: armi con scritte lunghe, chiavi, timer della fusione, allarme, messaggi, due pannelli di Moschito, USE; a tutte le dimensioni
static func _worst_case(main: Node, dir: String, cv: Convoy) -> void:
	var pl = main.player
	var hud = main.hud
	var lab: Label = cv.reactor.hud_label
	for kd in GameState.KEY_DEFS:
		GameState.keys[kd[0]] = "found"
	GameState.has_double = true
	GameState.ammo_sel = 1
	GameState.dd_shells = 99
	GameState.shells = 99
	GameState.reserve = 999
	var it := Interactable.new()
	it.prompt = "OPEN THE LABORATORY DOOR"
	var long := "Moschito: hostile life forms ahead, behind the second door. Keep the mask on, the air is toxic down there and the filter will not last."
	var sets := {"vuoto": [0, 0, false, false], "moschito": [0, 1, false, false], "due_pannelli": [0, 2, false, false], "messaggi": [3, 2, false, false], "timer": [2, 2, true, false], "tutto": [3, 2, true, true]}
	for sname in sets:
		var cfg: Array = sets[sname]
		hud.msgs.clear()
		hud.pending.clear()
		hud.dmsgs.clear()
		hud.hostile_ov.queue.clear()
		hud.hostile_ov.cur = {}
		hud.hostile_ov.alpha = 0.0
		lab.visible = cfg[2]
		lab.text = "%s 2:59" % main.tr("HUD_MELTDOWN")
		if cfg[3]:
			hud.hostile_ov.show_alert("MULTIPLE HOSTILE LIFE FORMS DETECTED", "They are coming from the ventilation shaft behind you.", [pl.global_position + Vector3(3, 0, 3)], "Moschito", true, 12.0, 9.0)
		for i in cfg[0]:
			hud.bubble("Door locked: you need the blue key of the laboratory sector to open it (%d)." % i, Color.WHITE, 60.0)
		for i in cfg[1]:
			hud.dmsgs.append([long, 60.0, 90.0])
		pl.set_process(false)
		pl.current_interact = it
		for w in [GameState.Weapon.DOUBLE, GameState.Weapon.SMG, GameState.Weapon.PISTOL]:
			GameState.weapon = w
			for s in [0.8, 1.0, 1.15, 1.3]:
				GameSettings.touch_scale = s
				hud.force_redraw = true
				await _wait(main, 0.3)
				var why := _overlaps(hud)
				check("nessuna sovrapposizione: %s, arma %d, %d%% %s" % [sname, w, int(round(s * 100.0)), why], why == "")
				if w == GameState.Weapon.DOUBLE and (s == 1.3 or (s == 1.0 and sname == "tutto")):
					await _shot(main, dir, "07_%s_%d" % [sname, int(round(s * 100.0))])
				# Joystick premuto in piu' punti: nessuna scritta sotto il pollice, nessuna nascosta
				var ti := 0
				for tp in [Vector2(0.2, 0.62), Vector2(0.12, 0.75), Vector2(0.25, 0.55), Vector2(0.36, 0.62)]:
					var n_before: int = hud.painter.text_blocks().size()
					_touch(hud, 5, Vector2(hud.size) * (tp as Vector2), true)
					_drag(hud, 5, Vector2(hud.size) * (tp as Vector2) + Vector2(0, -20), Vector2(0, -20))
					hud.force_redraw = true
					await _wait(main, 0.15)
					var jr_: Rect2 = hud.painter.joy_rect()
					var blocks_: Array = hud.painter.text_blocks()
					var ov_ = hud.hostile_ov
					var under := blocks_.filter(func(b): return (b as Rect2).intersects(jr_)).size()
					if not ov_.cur.is_empty() and Rect2(ov_.move_to if ov_.move_to != Vector2.INF else Vector2(HostileOverlay.BUBBLE_X, ov_.top_y), Vector2(ov_.last_w, ov_.last_h)).intersects(jr_):
						under += 1
					var why_ := _overlaps(hud)
					check("joystick premuto %d: %s, arma %d, %d%%: scritte libere (%d sotto, %d di %d) %s" % [ti, sname, w, int(round(s * 100.0)), under, blocks_.size(), n_before, why_], under == 0 and blocks_.size() >= mini(n_before, hud.msgs.size() + hud.dmsgs.size()) and why_ == "")
					if under > 0:
						print("CTRLTEST dbg joy ", jr_, " blocchi ", blocks_, " use ", hud.painter.use_label().get("rect"), " msgs ", hud.msgs.size())
					if w == GameState.Weapon.DOUBLE and ti == 0 and (s == 1.3 or s == 1.0) and sname in ["due_pannelli", "tutto"]:
						await _shot(main, dir, "08_joy_%s_%d" % [sname, int(round(s * 100.0))])
					_touch(hud, 5, Vector2(hud.size) * (tp as Vector2), false)
					ti += 1
		pl.current_interact = null
		pl.set_process(true)
	GameSettings.touch_scale = 1.0
	lab.visible = false
	it.free()

static func run(main: Node, dir: String) -> void:
	fails = 0
	DirAccess.make_dir_recursive_absolute(dir)
	var pl = main.player
	var hud = main.hud
	var cv: Convoy = main.level.convoy
	Dog999.no_fire = true
	GameSettings._ensure()
	check("predefiniti: aiuto alla mira acceso, tocco-per-sparare spento, pulsanti 100%%", GameSettings.aim_assist() and not GameSettings.tap_fire() and is_equal_approx(GameSettings.touch(), 1.0))
	var wt := 0.0
	while cv.station_c == Vector3.ZERO and wt < 90.0:
		await _wait(main, 1.0)
		wt += 1.0
	var rp: Array = cv.room_pts["hall1"]
	var base: Vector3 = (rp[0] as Node3D).to_global(rp[1])
	pl.teleport(base, cv.rotation.y, 0.0)
	await _wait(main, 1.0)
	var sz: Vector2 = hud.size
	print("CTRLTEST schermo ", sz)
	GameState.weapon = GameState.Weapon.PISTOL
	GameState.mags[GameState.Weapon.PISTOL] = 12
	GameState.reserve = 60
	GameState.weapon_changed.emit()
	await _wait(main, 0.6)
	for s in [0.8, 1.0, 1.15, 1.3]:
		GameSettings.touch_scale = s
		var why := _layout_ok(hud)
		check("pulsanti senza sovrapposizioni e dentro lo schermo al %d%% %s" % [int(round(s * 100.0)), why], why == "")
	GameSettings.touch_scale = 1.0
	hud._layout()
	await _shot(main, dir, "01_hud_riposo")
	# ---- joystick: nasce sotto il pollice, zona morta, velocita' proporzionale, corsa
	var j := Vector2(sz.x * 0.2, sz.y * 0.62)
	_touch(hud, 0, j, true)
	check("joystick: nasce dove appoggia il pollice, fermo", hud.joy_active and hud.joy_origin == j and hud.move_vec == Vector2.ZERO)
	_drag(hud, 0, j + Vector2(0, -10), Vector2(0, -10))
	check("joystick: zona morta (10 px non muovono)", hud.move_vec == Vector2.ZERO)
	_drag(hud, 0, j + Vector2(0, -50), Vector2(0, -40))
	var half: float = hud.move_vec.length()
	check("joystick: corsa parziale = velocita' parziale (%.2f)" % half, half > 0.3 and half < 0.7 and not hud.run_on)
	_drag(hud, 0, j + Vector2(0, -95), Vector2(0, -45))
	check("joystick: all'anello velocita' piena senza corsa", is_equal_approx(hud.move_vec.length(), 1.0) and not hud.run_on)
	var p0: Vector3 = pl.global_position
	await _wait(main, 0.5)
	var walk: float = pl.global_position.distance_to(p0)
	_drag(hud, 0, j + Vector2(0, -150), Vector2(0, -55))
	check("joystick: oltre l'anello in avanti si corre", hud.run_on)
	await _shot(main, dir, "02_joystick_corsa")
	pl.teleport(base, cv.rotation.y, 0.0)
	await _wait(main, 0.1)
	p0 = pl.global_position
	await _wait(main, 0.5)
	var runned: float = pl.global_position.distance_to(p0)
	check("corsa piu' veloce del passo (%.2f m contro %.2f m in 0,5 s)" % [runned, walk], runned > walk * 1.2)
	_drag(hud, 0, j + Vector2(150, 0), Vector2(150, 150))
	check("joystick: di lato niente corsa", not hud.run_on and hud.move_vec.x > 0.9)
	_drag(hud, 0, j + Vector2(400, 0), Vector2(250, 0))
	_drag(hud, 0, j + Vector2(130, 0), Vector2(-270, 0))
	check("joystick: l'origine segue il pollice, l'inversione e' immediata", hud.move_vec.x < -0.5)
	# ---- multitouch: cammino, guardo, sparo insieme
	pl.teleport(base, cv.rotation.y, 0.0)
	_drag(hud, 0, hud.joy_origin + Vector2(0, -95), Vector2.ZERO)
	var fire: Vector2 = hud.buttons["fire"][0]
	var sc0: int = pl.shot_count
	var yaw0: float = pl.yaw
	_touch(hud, 1, fire, true)
	_touch(hud, 2, Vector2(sz.x * 0.6, sz.y * 0.3), true)
	_drag(hud, 2, Vector2(sz.x * 0.6 - 60, sz.y * 0.3), Vector2(-60, 0))
	await _wait(main, 0.7)
	check("multitouch: joystick, FIRE e visuale insieme", hud.move_vec.length() > 0.9 and hud.fire_held and pl.shot_count >= sc0 + 2 and absf(wrapf(pl.yaw - yaw0, -PI, PI)) > 0.1)
	await _shot(main, dir, "03_tre_dita")
	_touch(hud, 2, Vector2(sz.x * 0.6 - 60, sz.y * 0.3), false)
	check("multitouch: sollevare la visuale non stacca joystick e FIRE", hud.fire_held and hud.move_vec.length() > 0.9)
	_touch(hud, 0, j, false)
	check("multitouch: sollevare il joystick non stacca FIRE", hud.fire_held and hud.move_vec == Vector2.ZERO and not hud.joy_active)
	# ---- mira trascinando mentre si tiene FIRE
	yaw0 = pl.yaw
	var pitch0: float = pl.pitch
	_drag(hud, 1, fire + Vector2(3, 2), Vector2(3, 2))
	await _wait(main, 0.1)
	check("FIRE: il tremolio del dito non sposta la mira", is_equal_approx(pl.yaw, yaw0))
	_drag(hud, 1, fire + Vector2(-120, -40), Vector2(-123, -42))
	var sc1: int = pl.shot_count
	await _wait(main, 0.6)
	check("FIRE: trascinando si mira (yaw %.2f, pitch %.2f) e si continua a sparare" % [pl.yaw - yaw0, pl.pitch - pitch0], wrapf(pl.yaw - yaw0, -PI, PI) > 0.3 and pl.pitch > pitch0 + 0.05 and pl.shot_count > sc1)
	_touch(hud, 1, fire + Vector2(-120, -40), false)
	var sc2: int = pl.shot_count
	await _wait(main, 0.6)
	check("FIRE: rilasciato, smette", not hud.fire_held and pl.shot_count == sc2)
	# ---- tocco rapidissimo (premuto e sollevato nello stesso fotogramma)
	_touch(hud, 1, fire, true)
	_touch(hud, 1, fire, false)
	await _wait(main, 0.5)
	check("FIRE: un tocco rapidissimo spara un colpo", pl.shot_count == sc2 + 1)
	# ---- sensibilita'
	var turns := []
	for s in [0.5, 1.5]:
		GameSettings.sensitivity = s
		pl.teleport(base, cv.rotation.y, 0.0)
		await _wait(main, 0.1)
		yaw0 = pl.yaw
		_touch(hud, 3, Vector2(sz.x * 0.6, sz.y * 0.3), true)
		_drag(hud, 3, Vector2(sz.x * 0.6 + 100, sz.y * 0.3), Vector2(100, 0))
		await _wait(main, 0.1)
		_touch(hud, 3, Vector2(sz.x * 0.6 + 100, sz.y * 0.3), false)
		turns.append(absf(wrapf(pl.yaw - yaw0, -PI, PI)))
	GameSettings.sensitivity = 1.0
	check("sensibilita' regolabile (%.3f contro %.3f rad per 100 px)" % [turns[0], turns[1]], is_equal_approx(snappedf(turns[1] / turns[0], 0.1), 3.0))
	# ---- menu aperto, annullamento del sistema, pausa: niente resta incastrato
	_touch(hud, 0, j, true)
	_drag(hud, 0, j + Vector2(0, -95), Vector2(0, -95))
	_touch(hud, 1, fire, true)
	hud.settings.open()
	_touch(hud, 0, j, false)
	_touch(hud, 1, fire, false)
	await _shot(main, dir, "04_impostazioni")
	hud.settings.close()
	check("menu aperto con le dita giu': nessun comando incastrato", hud.move_vec == Vector2.ZERO and not hud.fire_held and hud.touches.is_empty())
	_touch(hud, 1, fire, true)
	_touch(hud, 1, fire, false, true)
	check("tocco annullato dal sistema: FIRE rilasciato", not hud.fire_held)
	_touch(hud, 0, j, true)
	_drag(hud, 0, j + Vector2(0, -95), Vector2(0, -95))
	_touch(hud, 0, j + Vector2(20, 20), true)
	check("dito ripremuto senza sollevamento: joystick riparte da fermo", hud.joy_origin == j + Vector2(20, 20) and hud.move_vec == Vector2.ZERO)
	_touch(hud, 0, j, false)
	# ---- tocco a destra con l'opzione spenta: non spara
	var sc3: int = pl.shot_count
	_touch(hud, 4, Vector2(sz.x * 0.62, sz.y * 0.35), true)
	await _wait(main, 0.5)
	_touch(hud, 4, Vector2(sz.x * 0.62, sz.y * 0.35), false)
	await _wait(main, 0.3)
	check("tocco-per-sparare spento (predefinito): toccare a destra non spara", pl.shot_count == sc3)
	# ---- aiuto alla mira
	var src := GDScript.new()
	src.source_code = "extends StaticBody3D\nfunc take_damage(_n, _p = Vector3.ZERO):\n\tpass\n"
	src.reload()
	var res := []
	for on in [true, false]:
		GameSettings.aim_assist_on = on
		pl.teleport(base, cv.rotation.y, 0.0)
		await _wait(main, 0.3)
		var tb := StaticBody3D.new()
		tb.set_script(src)
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.25
		cs.shape = sh
		tb.add_child(cs)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.25
		sm.height = 0.5
		mi.mesh = sm
		tb.add_child(mi)
		cv.add_child(tb)
		tb.add_to_group("enemies")
		var fw: Vector3 = -pl.cam.global_transform.basis.z
		tb.global_position = pl.cam.global_position + fw.rotated(Vector3.UP, 0.08) * 3.0
		await _wait(main, 0.2)
		var t: Vector3 = (tb.global_position - pl.cam.global_position).normalized()
		var e0: float = (-pl.cam.global_transform.basis.z).angle_to(t)
		await _wait(main, 0.3)
		var idle: float = (-pl.cam.global_transform.basis.z).angle_to(t)
		hud.fire_held = true
		await _wait(main, 0.25)
		if on:
			await _shot(main, dir, "05_aiuto_mira")
		hud.fire_held = false
		var e1: float = (-pl.cam.global_transform.basis.z).angle_to(t)
		res.append([e0, idle, e1])
		tb.queue_free()
		await _wait(main, 0.3)
	GameSettings.aim_assist_on = true
	print("CTRLTEST aiuto mira (acceso, spento) ", res)
	check("aiuto alla mira: da fermo non muove la visuale", absf(res[0][0] - res[0][1]) < 0.01)
	check("aiuto alla mira acceso: tenendo FIRE il mirino si avvicina al nemico", res[0][2] < res[0][0] - 0.03)
	check("aiuto alla mira spento: nessun richiamo sull'asse orizzontale", res[1][2] > res[0][2] + 0.02)
	# ---- foto: doppietta con dum dum e USE, poi pulsanti al 130%
	GameState.has_double = true
	GameState.weapon = GameState.Weapon.DOUBLE
	GameState.mags[GameState.Weapon.DOUBLE] = 2
	GameState.shells = 12
	GameState.dd_shells = 20
	GameState.weapon_changed.emit()
	pl.teleport(base, cv.rotation.y, 0.0)
	await _wait(main, 0.8)
	var it := Interactable.new()
	it.prompt = "OPEN THE LABORATORY DOOR"
	for s in [1.0, 1.3, 0.8]:
		GameSettings.touch_scale = s
		pl.set_process(false)
		pl.current_interact = it
		hud.force_redraw = true
		await _shot(main, dir, "06_doppietta_use_%d" % int(round(s * 100.0)))
		pl.current_interact = null
		pl.set_process(true)
	GameSettings.touch_scale = 1.0
	it.free()
	await _worst_case(main, dir, cv)
	Dog999.no_fire = false
	print("CTRLTEST fallimenti: ", fails)
