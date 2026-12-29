class_name ResumeTest
extends RefCounted
## Dopo la ripartenza dal salvataggio (resume) l'arma non spara nella mensa.
## Prova: l'eroe va in una stanza, si cattura il salvataggio (formato del file), si azzera tutto come dopo morte/riavvio, si ripristina con gli stessi passi di Flow._restore
## (reset, apply_gs due volte, convoglio, teleport, compagni, changed) e si spara con ogni arma. Lo sparo deve funzionare dopo il resume ESATTAMENTE come prima, in mensa, alloggi e altrove.
## Dal selftest: `await ResumeTest.run(main)`. Da solo: godot --headless --path . -- --level=1 --resumetest (parte quando il convoglio e' costruito).

static var fails := 0

static func check(name: String, cond: bool) -> void:
	print("SELFTEST ", "OK   " if cond else "FAIL ", name)
	if not cond:
		fails += 1

static func _wait(main: Node, s: float) -> void:
	await main.get_tree().create_timer(s).timeout

## stessi passi di Flow._restore dopo CONTINUE o RETRY (senza schermate): lo stato catturato passa dal testo del file
static func resume_from(main: Node, data: Dictionary) -> void:
	var d: Dictionary = SaveGame._unwrap(SaveGame._wrap(data))
	GameState.reset()
	var gs: Dictionary = d.get("gs", {})
	SaveGame.apply_gs(gs)
	SaveGame.apply_gs(gs)      # Flow la applica prima e dopo il caricamento del livello
	SaveGame.apply_convoy(d.get("convoy", {}))
	var pl = main.player
	pl.teleport(d["pos"] + Vector3(0, 0.1, 0), float(d.get("yaw", 0.0)))
	SaveGame.apply_companions(main, d)
	SaveGame.after_restore(main)
	GameState.changed.emit()

## il modello in mano e' quello dell'arma scelta?
static func _view_ok(pl) -> bool:
	var vm := {GameState.Weapon.RIFLE: pl.vm_rifle, GameState.Weapon.PISTOL: pl.vm_pistol, GameState.Weapon.SHOTGUN: pl.vm_shotgun, GameState.Weapon.DOUBLE: pl.vm_double,
		GameState.Weapon.DAGGER: pl.vm_dagger, GameState.Weapon.M60: pl.vm_m60, GameState.Weapon.FLAME: pl.vm_flame, GameState.Weapon.SMG: pl.vm_smg_r}
	for w in vm:
		if (vm[w] as Node3D).visible != (w == GameState.weapon):
			return false
	return true

## dito vero su FIRE (evento touch al HUD) per `secs` secondi: colpi partiti
static func _touch_fire(main: Node, secs := 0.5) -> int:
	var pl = main.player
	var hud = main.hud
	hud._layout()
	var n0: int = pl.shot_count
	var ev := InputEventScreenTouch.new()
	ev.index = 7
	ev.position = hud.buttons["fire"][0]
	ev.pressed = true
	hud._input(ev)
	await _wait(main, secs)
	var up := ev.duplicate()
	up.pressed = false
	hud._input(up)
	await _wait(main, 0.15)
	return int(pl.shot_count) - n0

## Ripresa con ogni arma (modello in mano giusto e FIRE che spara), salvataggio a secco, niente checkpoint in caduta, niente seconda morte
static func run_resume_fire(main: Node, chk: Callable) -> void:
	var pl = main.player
	var snap: Dictionary = SaveGame._unwrap(SaveGame._wrap(SaveGame.capture(main, {})))
	var nofire := Dog999.no_fire
	Dog999.no_fire = true
	for w in GUNS + [GameState.Weapon.SMG, GameState.Weapon.DAGGER]:
		GameState.reset()
		_arm(w)
		GameState.has_smg = true
		GameState.smg_l = GameState.SMG_MAG
		GameState.smg_r = GameState.SMG_MAG
		if w == GameState.Weapon.SMG:
			GameState.smg_sync()
		var d: Dictionary = SaveGame._unwrap(SaveGame._wrap(SaveGame.capture(main, {})))
		GameState.reset()
		GameState.weapon_changed.emit()
		resume_from(main, d)
		pl.cooldown = 0.0
		pl.reload_t = 0.0      # in gioco la ripresa crea un eroe nuovo: qui si toglie la ricarica rimasta dal giro prima
		pl.auto_rl_t = 0.0
		await _wait(main, 0.3)
		chk.call("resume DV: arma %d, dopo la ripresa il modello in mano e' quello giusto" % w, GameState.weapon == w and _view_ok(pl))
		if w == GameState.Weapon.DAGGER:
			await _touch_fire(main, 0.3)
			chk.call("resume DV: pugnale, FIRE touch dopo la ripresa colpisce", pl.cooldown > 0.0 or pl.recoil != 0.0)
		else:
			var n := await _touch_fire(main)
			chk.call("resume DV: arma %d, FIRE touch dopo la ripresa spara (%d colpi)" % [w, n], n > 0)
	# checkpoint preso senza piu' munizioni
	GameState.reset()
	GameState.mags[GameState.Weapon.RIFLE] = 0
	GameState.mags[GameState.Weapon.PISTOL] = 0
	GameState.reserve = 0
	var dry: Dictionary = SaveGame._unwrap(SaveGame._wrap(SaveGame.capture(main, {})))
	resume_from(main, dry)
	pl.cooldown = 0.0
	await _wait(main, 0.3)
	var nd := await _touch_fire(main)
	chk.call("resume DV: salvataggio a secco, dopo la ripresa si spara comunque (%d colpi)" % nd, nd > 0)
	pl.input_enabled = false
	chk.call("resume DV: nessun checkpoint mentre i comandi sono tolti (caduta, scena)", not SaveGame.stable(main))
	pl.input_enabled = true
	var deaths := [0]
	var count := func(): deaths[0] += 1
	var god := GameState.god
	GameState.god = false
	GameState.health = 0
	GameState.player_died.connect(count)
	GameState.hurt(5)
	GameState.player_died.disconnect(count)
	GameState.god = god
	chk.call("resume DV: un colpo da morto non ripete la morte", deaths[0] == 0)
	GameState.reset()
	SaveGame.apply_gs(snap.get("gs", {}))
	GameState.weapon_changed.emit()
	pl.teleport(snap["pos"], float(snap.get("yaw", 0.0)))
	Dog999.no_fire = nofire
	await _wait(main, 0.2)


const GUNS := [GameState.Weapon.RIFLE, GameState.Weapon.PISTOL, GameState.Weapon.SHOTGUN, GameState.Weapon.DOUBLE, GameState.Weapon.M60, GameState.Weapon.FLAME]

static func _arm(w: int) -> void:
	GameState.has_shotgun = true
	GameState.has_double = true
	GameState.has_m60 = true
	GameState.has_flame = true
	GameState.has_dagger = true
	GameState.shells = 12
	GameState.belts = 200
	GameState.fuel = 200
	GameState.reserve = 60
	GameState.weapon = w
	GameState.mags[w] = int(GameState.WEAPONS[w]["mag"])

## spara con il pulsante tenuto premuto per mezzo secondo: quanti colpi sono partiti
static func _burst(main: Node, pl, hud) -> int:
	var n0: int = pl.shot_count
	pl.cooldown = 0.0
	pl.reload_t = 0.0
	hud.fire_held = true
	await _wait(main, 0.5)
	hud.fire_held = false
	await _wait(main, 0.15)
	return int(pl.shot_count) - n0

static func run(main: Node) -> void:
	fails = 0
	var pl = main.player
	var hud = main.hud
	var cv: Convoy = main.level.convoy
	Dog999.no_fire = true
	var wt := 0.0
	while (cv.station_c == Vector3.ZERO or cv.mid_station == null or not cv.room_pts.has("mensa") or not cv.room_pts.has("alloggi")) and wt < 120.0:
		await _wait(main, 1.0)
		wt += 1.0
	check("resume: stazione e stazione intermedia costruite", cv.station_c != Vector3.ZERO and cv.mid_station != null and cv.room_pts.has("mensa"))
	GameState.flags.erase("no_fire")
	var zones := {}      # nome -> [punto, deve sparare?]
	for k in ["mensa", "bone", "key_reactor", "alloggi", "hall1", "arcade2", "stazione2", "traincab"]:      # anche sala giochi, stazione e cabina
		if cv.room_pts.has(k):
			var rp: Array = cv.room_pts[k]
			zones[k] = (rp[0] as Node3D).to_global(rp[1])
	for zk in zones:
		var pos: Vector3 = zones[zk]
		pl.teleport(pos, cv.rotation.y, 0.0)
		await _wait(main, 0.4)
		var room: String = cv.track_room_at(pl.global_position)
		var base_ok: bool = pl.can_fire_here()
		check("resume: in %s (stanza '%s') prima del salvataggio si puo' sparare" % [zk, room], base_ok)
		for w in GUNS:
			GameState.reset()
			_arm(w)
			GameState.weapon_changed.emit()
			var data: Dictionary = SaveGame._unwrap(SaveGame._wrap(SaveGame.capture(main, {})))      # come il file: copia fissata al momento del salvataggio (capture da' i dizionari vivi)
			var before := await _burst(main, pl, hud)
			# morte e riavvio: tutto azzerato, il giocatore e' altrove, arma e munizioni di partenza
			GameState.reset()
			pl.teleport(pos + Vector3(0, 0, 3.0), 0.0, 0.0)
			pl.cooldown = 0.0
			pl.reload_t = 0.0
			resume_from(main, data)
			await _wait(main, 0.4)
			check("resume: %s, arma %d: dopo il resume arma e caricatore tornano (%d)" % [zk, w, GameState.mags[w]], GameState.weapon == w and GameState.mags[w] == int(data["gs"]["mags"][w]))
			check("resume: %s, arma %d: nessun flag che blocca il fuoco dopo il resume" % [zk, w], not GameState.flags.has("no_fire") and not GameState.flags.has("recording") and pl.input_enabled and not get_paused(main))
			check("resume: %s, arma %d: can_fire_here uguale a prima del salvataggio" % [zk, w], pl.can_fire_here() == base_ok)
			var pre := "cd=%.2f rl=%.2f auto=%.2f mag=%d can=%s reloading=%s weapon=%d input=%s" % [pl.cooldown, pl.reload_t, pl.auto_rl_t, GameState.mag(), pl.can_fire_here(), GameState.reloading, GameState.weapon, pl.input_enabled]
			var after := await _burst(main, pl, hud)
			if after == 0:
				print("SELFTEST dbg resume 186 stato prima del colpo: ", pre, " dopo: cd=%.2f rl=%.2f mag=%d" % [pl.cooldown, pl.reload_t, GameState.mag()])
			check("resume: %s, arma %d: dopo il resume spara (prima %d colpi, dopo %d)" % [zk, w, before, after], before > 0 and after > 0)
	# pugnale dopo il resume
	var rp0: Array = cv.room_pts["mensa"]
	pl.teleport((rp0[0] as Node3D).to_global(rp0[1]), cv.rotation.y, 0.0)
	await _wait(main, 0.3)
	GameState.reset()
	_arm(GameState.Weapon.DAGGER)
	var dd: Dictionary = SaveGame._unwrap(SaveGame._wrap(SaveGame.capture(main, {})))
	resume_from(main, dd)
	pl.cooldown = 0.0
	pl.try_fire()
	check("resume: mensa, pugnale dopo il resume (il colpo parte)", pl.cooldown > 0.0)
	await run_resume_fire(main, func(nm: String, c: bool): check(nm, c))
	Dog999.no_fire = false

static func get_paused(main: Node) -> bool:
	return main.get_tree().paused

## versione corta per il selftest: la mensa non e' zona sicura, e il ciclo salva/ripristina riporta arma, caricatori e cartucce dum dum; poi lo stato precedente viene rimesso
static func run_light(st: Node, pl: Node3D) -> void:
	var cv: Convoy = GameState.convoy_node as Convoy
	if cv == null or not cv.room_pts.has("mensa"):
		st.check("resume: mensa costruita", false)
		return
	var back_pos: Vector3 = pl.global_position
	var back_yaw: float = pl.yaw
	var rp: Array = cv.room_pts["mensa"]
	pl.teleport((rp[0] as Node3D).to_global(rp[1]), cv.rotation.y, 0.0)
	await st.get_tree().create_timer(0.3).timeout
	st.check("resume: la mensa e' una stanza segnalata ('mess') ma NON una zona sicura: si puo' sparare", cv.track_room_at(pl.global_position) == "mess" and pl.can_fire_here())
	var keep := {"weapon": GameState.weapon, "mags": GameState.mags.duplicate(), "dd": GameState.dd_shells, "sel": GameState.ammo_sel, "ldd": GameState.loaded_dd.duplicate(), "spent": GameState.spent.duplicate(), "shells": GameState.shells, "flags": GameState.flags.duplicate()}
	GameState.weapon = GameState.Weapon.DOUBLE
	GameState.mags[GameState.Weapon.DOUBLE] = 2
	GameState.dd_shells = 7
	GameState.ammo_sel = 1
	GameState.loaded_dd[GameState.Weapon.DOUBLE] = true
	GameState.spent[GameState.Weapon.DOUBLE] = 1
	var d: Dictionary = SaveGame._unwrap(SaveGame._wrap(SaveGame.capture(st.main, {})))
	GameState.weapon = GameState.Weapon.RIFLE
	GameState.mags[GameState.Weapon.DOUBLE] = 0
	GameState.dd_shells = 0
	GameState.ammo_sel = 0
	GameState.loaded_dd[GameState.Weapon.DOUBLE] = false
	GameState.spent[GameState.Weapon.DOUBLE] = 0
	SaveGame.apply_gs(d.get("gs", {}))
	st.check("resume: dopo il ripristino tornano arma (doppietta), caricatore, cartucce dum dum e tipo in canna", GameState.weapon == GameState.Weapon.DOUBLE and GameState.mags[GameState.Weapon.DOUBLE] == 2 and GameState.dd_shells == 7 and GameState.ammo_sel == 1 and bool(GameState.loaded_dd[GameState.Weapon.DOUBLE]) and int(GameState.spent[GameState.Weapon.DOUBLE]) == 1)
	st.check("resume: dopo il ripristino nessun flag blocca il fuoco e in mensa si spara", not GameState.flags.has("no_fire") and pl.input_enabled and pl.can_fire_here())
	GameState.weapon = keep["weapon"]
	GameState.mags = keep["mags"]
	GameState.dd_shells = keep["dd"]
	GameState.ammo_sel = keep["sel"]
	GameState.loaded_dd = keep["ldd"]
	GameState.spent = keep["spent"]
	GameState.shells = keep["shells"]
	GameState.flags = keep["flags"]      # apply_gs svuota e riscrive i flag
	GameState.weapon_changed.emit()
	pl.teleport(back_pos, back_yaw, 0.0)
	await st.get_tree().create_timer(0.2).timeout
	await run_resume_fire(st.main, st.check)
