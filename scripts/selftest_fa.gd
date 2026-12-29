extends RefCounted
##"l'ascensore non sale con il comando". Il comando provato da giocatore: USE presente in tutta la cabina e da ogni angolazione, chiamata da fuori,
## tocchi veri sullo schermo 20:9 (pulsante USE e pulsantiera). Solo queste prove: DAX_ONLY_FA=1 -- --selftest   (foto: DAX_FA_SHOTS=cartella, a schermo)

const DY := preload("res://scripts/selftest_dy.gd")

static func _frames(st: Node, n := 3) -> void:
	for i in n:
		await st.get_tree().physics_frame
		await st.get_tree().process_frame

## mette la cabina a un piano senza corsa
static func _park(e: Elevator, at: String) -> void:
	e.cage.position.y = e.ytop if at == "top" else e.ybot
	e.state = at
	e._set_gates()

static func _prompt(pl) -> String:
	return pl.current_interact.prompt if pl.current_interact != null else "-"

## conta i punti (posizione e angolazione) da cui il comando atteso NON viene proposto
static func _sweep(st: Node, pl, pts: Array, yaws: Array, pitches: Array, want: String) -> Array:
	var bad := 0
	var tot := 0
	var seen := {}
	var ex := ""
	for p in pts:
		pl.teleport(p, 0.0)
		await _frames(st, 8)
		for y in yaws:
			for pt in pitches:
				pl.yaw = y
				pl.pitch = pt
				await _frames(st, 1)
				tot += 1
				var nm := _prompt(pl)
				if nm != want:
					bad += 1
					seen[nm] = int(seen.get(nm, 0)) + 1
					ex = str(p - pl.get_meta("fa_c", Vector3.ZERO))
	return [bad, tot, seen, ex]

static func _cab_points(e: Elevator) -> Array:
	var out := []
	for x in [-1.05, -0.5, 0.0, 0.5, 1.05]:
		for z in [-1.05, -0.5, 0.0, 0.5, 1.05]:
			if x < -0.4 and z < -0.6:
				continue      # colonna dei comandi
			out.append(e.cage.to_global(Vector3(x, 0.05, z)))
	return out

static func _tap(pl, p: Vector2) -> void:
	DY._touch(pl.hud, 9, p, true)
	DY._touch(pl.hud, 9, p, false)

static func _tap_use(st: Node, pl) -> void:
	await _frames(st, 3)
	pl.hud._layout()
	_tap(pl, pl.hud.buttons["use"][0])
	await _frames(st, 3)

static func _shot(st: Node, name_: String) -> void:
	var dir := OS.get_environment("DAX_FA_SHOTS")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await DY._wait(st, 1.2)
	await RenderingServer.frame_post_draw
	st.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name_])

## controllo corto per il selftest normale: ai quattro angoli della cabina, spalle alla pulsantiera, USE propone il comando giusto ai due piani
static func quick(st: Node, lv, pl) -> void:
	var e: Elevator = lv.elevator
	var was := e.state
	var y := e.cage.position.y
	var back: Vector3 = pl.global_position
	for at in ["top", "bottom"]:
		_park(e, at)
		await _frames(st, 6)
		var pts := []
		for c in [Vector3(1.05, 0.05, 1.05), Vector3(1.05, 0.05, -1.05), Vector3(-1.05, 0.05, 1.05)]:
			pts.append(e.cage.to_global(c))
		var r := await _sweep(st, pl, pts, [0.0, PI * 0.5, PI, PI * 1.5], [0.0], "Send lift")
		st.check("ascensore: USE in tutta la cabina da ogni angolazione, cabina %s (mancante %d/%d %s)" % [at, r[0], r[1], r[2]], r[0] == 0)
	e.cage.position.y = y
	e.state = was
	e._set_gates()
	pl.teleport(back, 0.0)
	await _frames(st, 6)

static func run(st: Node, lv, pl) -> void:
	var e: Elevator = lv.elevator
	st.get_window().size = Vector2i(1600, 720)      # 20:9 come il telefono
	pl.input_enabled = true
	GameState.god = true
	if not GameState.generator_on:
		GameState.has_card = true
		lv._generator_use(MeshInstance3D.new())
	await DY._wait(st, 4.0)
	var yaws := []
	for i in 8:
		yaws.append(i * TAU / 8.0)
	# 1) dentro la cabina: USE c'e' ovunque, da ogni angolazione, ai due piani
	for at in ["top", "bottom"]:
		_park(e, at)
		await _frames(st, 6)
		var r := await _sweep(st, pl, _cab_points(e), yaws, [-0.9, 0.0, 0.7], "Send lift")
		st.check("FA cabina %s: comando proposto da ogni posizione e angolazione (mancante %d/%d, al suo posto %s)" % [at, r[0], r[1], r[2]], r[0] == 0)
	# 2) fuori, con la cabina all'altro piano: chiamata da tutta la zona davanti, anche guardando di lato
	var toward := atan2(-e.fwd.x, -e.fwd.z)
	var land := []
	for a in [-4.2, -3.6, -3.0, -2.3, -1.7]:
		for s in [-1.0, 0.0, 1.0]:
			land.append(e.center + e.fwd * a + e.right * s + Vector3(0, e.ytop - e.center.y + 0.1, 0))
	_park(e, "bottom")
	await _frames(st, 6)
	var rt := await _sweep(st, pl, land, [toward - 1.0, toward, toward + 1.0, toward + PI], [-0.5, 0.0, 0.4], "Call lift")
	st.check("FA pianerottolo alto, cabina in fondo: 'Call lift' ovunque (mancante %d/%d %s)" % [rt[0], rt[1], rt[2]], rt[0] == 0)
	var low := []
	for r_ in [1.7, 2.6, 3.4]:
		for f in [-1.6, 0.0, 1.6]:
			low.append(e.center + e.right * r_ + e.fwd * f + Vector3(0, e.ybot - e.center.y + 0.2, 0))
	_park(e, "top")
	await _frames(st, 6)
	var rb := await _sweep(st, pl, low, yaws, [-0.4, 0.2], "Call lift")
	st.check("FA fondo del pozzo, cabina in cima: 'Call lift' ovunque (mancante %d/%d %s)" % [rb[0], rb[1], rb[2]], rb[0] == 0)
	# 3) corse vere col tocco su USE: angoli della cabina, spalle alla pulsantiera, con Rex e Moschito davanti
	var dog = st.get_tree().get_first_node_in_group("dog999")
	var drn = st.get_tree().get_first_node_in_group("drone")
	for spot in [Vector3(1.05, 0.05, 1.05), Vector3(1.05, 0.05, -1.05), Vector3(-1.05, 0.05, 1.05), Vector3(0.0, 0.05, 1.05), Vector3(1.05, 0.05, 0.0)]:
		for at in ["top", "bottom"]:
			_park(e, at)
			await _frames(st, 6)
			var p: Vector3 = e.cage.to_global(spot)
			var away: Vector3 = p - e.cage.to_global(Vector3(-1.0, 0.0, -1.1))
			pl.teleport(p, atan2(-away.x, -away.z))
			if dog != null:
				dog.global_position = e.cage.to_global(Vector3(0.0, 0.1, 0.0))
			if drn != null:
				drn.global_position = p + away.normalized() * 0.8 + Vector3(0, 1.6, 0)
			await _frames(st, 8)
			var nm := _prompt(pl)
			await _tap_use(st, pl)
			var moving := e.state == "moving"
			var w := await DY._ride(st, e, pl) if moving else 9.0
			var want := "bottom" if at == "top" else "top"
			st.check("FA touch USE da %s, cabina %s, spalle alla pulsantiera: si va all'altro piano (%s, %s, scarto %.2f)" % [spot, at, nm, e.state, w], moving and e.state == want and w < 0.5)
	# 4) tocco diretto sulla pulsantiera, mira imprecisa (80 px di lato), anche con 'tocco per sparare' acceso
	var tf := GameSettings.tap_fire()
	for opt in [false, true]:
		GameSettings.tap_fire_on = opt
		for at in ["top", "bottom"]:
			_park(e, at)
			await _frames(st, 6)
			pl.teleport(e.cage.to_global(Vector3(0.3, 0.05, 0.4)), 0.0)
			var v: Vector3 = e.cage.to_global(Vector3(-1.0, 1.0, -1.1)) - (pl.global_position + Vector3(0, 1.6, 0))
			pl.yaw = atan2(-v.x, -v.z) + 0.25
			pl.pitch = atan2(v.y, Vector2(v.x, v.z).length())
			await _frames(st, 8)
			var ammo := str(GameState.mags)
			var sp: Vector2 = pl.cam.unproject_position(e.cage.to_global(Vector3(-1.0, 1.0, -1.1)))
			_tap(pl, sp + Vector2(70, 40))
			await _frames(st, 4)
			var moving := e.state == "moving"
			if moving:
				await DY._ride(st, e, pl)
			st.check("FA tocco sulla pulsantiera di cabina (%s, tocco per sparare %s): parte (schermo %s) senza sparare" % [at, opt, Vector2i(sp)], moving and str(GameState.mags) == ammo)
		# fuori: tocco sulla pulsantiera di chiamata in cima
		_park(e, "bottom")
		pl.teleport(Vector3(e.center.x, e.ytop + 0.1, e.center.z) + e.fwd * -3.6, 0.0)
		var pnl: Vector3 = e.lever_top_handle.global_position + Vector3(0, 0.95, 0)
		var u: Vector3 = pnl - (pl.global_position + Vector3(0, 1.6, 0))
		pl.yaw = atan2(-u.x, -u.z)
		pl.pitch = atan2(u.y, Vector2(u.x, u.z).length())
		await _frames(st, 8)
		_tap(pl, pl.cam.unproject_position(pnl) + Vector2(-60, 30))
		await _frames(st, 4)
		st.check("FA tocco sulla pulsantiera in cima (tocco per sparare %s): la cabina arriva" % opt, e.state == "moving")
		var t := 0.0
		while e.state == "moving" and t < 25.0:
			await DY._wait(st, 0.2)
			t += 0.2
	GameSettings.tap_fire_on = tf
	# 5) foto del comando com'e' a schermo
	_park(e, "bottom")
	pl.teleport(e.cage.to_global(Vector3(0.6, 0.05, 0.7)), atan2(-e.right.x, -e.right.z))
	pl.pitch = 0.0
	await _shot(st, "a_cabina_fondo_spalle")
	pl.teleport(e.cage.to_global(Vector3(0.3, 0.05, 0.4)), atan2(e.fwd.x, e.fwd.z) + PI - 0.6)
	await _shot(st, "b_cabina_pulsantiera")
	pl.teleport(Vector3(e.center.x, e.ytop + 0.1, e.center.z) + e.fwd * -3.4, toward)
	await _shot(st, "c_pianerottolo_chiamata")
	_park(e, "top")
	pl.teleport(Vector3(e.center.x, e.ytop + 0.05, e.center.z), toward + 0.7)
	await _shot(st, "d_cabina_cima")
