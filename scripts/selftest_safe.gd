extends RefCounted
## (BB2): avviso "arma abbassata" nella zona sicura (dal solo il campo base: stazione e sala giochi sparano). Si lancia dentro --selftest, oppure da sola con DAX_ONLY_SAFE=1 --selftest --level=1.
## Senza --headless e con DAX_SHOTDIR=cartella salva anche le foto: l'avviso in stazione e ogni arma in mano (prima persona) fuori dalla zona sicura.

static func _shot(st: Node, nm: String) -> void:
	var dir := OS.get_environment("DAX_SHOTDIR")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	st.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])

static func _count(pl: Node3D) -> int:
	var n := 0
	for m in pl.hud.msgs + pl.hud.pending:
		if m[0] == pl.SAFE_WARN_TEXT:
			n += 1
	return n

static func _clear(pl: Node3D) -> void:
	pl.hud.msgs.clear()
	pl.hud.pending.clear()
	pl._safe_warn_t = -100.0

static func _tap(st: Node, pl: Node3D, drag: float) -> void:
	var p := Vector2(pl.hud.size.x * 0.65, pl.hud.size.y * 0.4)
	var ev := InputEventScreenTouch.new()
	ev.index = 7
	ev.position = p
	ev.pressed = true
	pl.hud._input(ev)
	await st.get_tree().process_frame
	var up := InputEventScreenTouch.new()
	up.index = 7
	up.position = p + Vector2(drag, 0.0)
	up.pressed = false
	pl.hud._input(up)

## sparare in stazione e sala giochi non rompe nulla: porta a vetri, compagni, cabinati
static func _objects(st: Node, pl: Node3D, cv: Node3D) -> void:
	var door: Node3D = null      # l'anta di vetro della sala giochi: la piu' vicina al punto d'ingresso
	var at: Vector3 = cv.room_global("arcade")
	for e in cv.gl_doors:
		var h := e[0] as Node3D
		if is_instance_valid(h) and (door == null or h.global_position.distance_to(at) < door.global_position.distance_to(at)):
			door = h
	var leaf: Node3D = null
	for c in door.get_children():
		if c is StaticBody3D and c.is_in_group(DoorSolid.GROUP):
			leaf = c
			break
	pl._impact(leaf.global_position + Vector3(0, 1.0, 0), Vector3.RIGHT, leaf)
	var hole: Node3D = pl.holes[-1]
	st.check("zona sicura tolta: il foro sulla porta a vetri scorre con l'anta", hole.get_parent() == leaf)
	var rex: Node3D = null
	for n in st.main.find_children("*", "CharacterBody3D", true, false):
		if n is Dog999:
			rex = n
			break
	var nh: int = pl.holes.size()
	var last: Node3D = pl.holes[-1]
	if rex != null:
		pl._impact(rex.global_position + Vector3(0, 0.4, 0), Vector3.UP, rex)
	st.check("zona sicura tolta: un colpo su Rex non lascia fori sospesi e Rex non ha punti da perdere", rex != null and pl.holes.size() == nh and pl.holes[-1] == last and not rex.has_method("take_damage"))
	var cabs: Array = []
	for n in st.main.find_children("*", "Node3D", true, false):
		if n is ArcadeCabinet:
			cabs.append(n)
	st.check("zona sicura tolta: i cinque cabinati ci sono (%d)" % cabs.size(), cabs.size() == 5)
	if cabs.is_empty():
		return
	var cab: ArcadeCabinet = cabs[0]
	var front: Vector3 = cab.global_transform.basis.z.normalized()
	var p: Vector3 = cab.global_position + front * 1.8
	pl.teleport(p + Vector3(0, 0.15, 0), atan2(front.x, front.z), 0.0)
	for k in 20:
		await st.get_tree().physics_frame
	GameState.mags[GameState.Weapon.PISTOL] = 12
	pl.cooldown = 0.0
	pl.reload_t = 0.0
	var s0: int = pl.shot_count
	pl.try_fire()
	await st.get_tree().create_timer(0.3).timeout
	st.check("zona sicura tolta: dopo uno sparo il cabinato resta al suo posto e giocabile", pl.shot_count == s0 + 1 and is_instance_valid(cab) and cab.interact != null and cab.interact.enabled)
	var coins: int = GameState.rubles
	GameState.rubles = 50
	cab._play()
	var open: bool = st.get_tree().paused
	var ev := InputEventScreenTouch.new()
	ev.index = 9
	ev.position = pl.hud.size * Vector2(0.9, 0.8)
	ev.pressed = true
	pl.hud._input(ev)
	var held: bool = pl.hud.fire_held or pl.hud.touches.has(9)
	for n in st.get_tree().root.get_children():
		if n is ArcadeUI:
			(n as ArcadeUI).close()
	GameState.rubles = coins
	st.check("zona sicura tolta: con il gioco del cabinato aperto i tocchi non sparano, chiuso si riprende", open and not held and not st.get_tree().paused)

static func run(st: Node, pl: Node3D) -> void:
	var cv: Node3D = GameState.convoy_node
	if cv == null or pl.hud == null:
		st.check("avviso zona sicura: convoglio e HUD presenti", false)
		return
	var keep_w: int = GameState.weapon
	var keep_pos: Vector3 = pl.global_position
	var tap_was: bool = GameSettings.tap_fire_on
	GameSettings.tap_fire_on = true      # senza salvare su file
	GameState.weapon = GameState.Weapon.PISTOL
	pl._on_weapon_changed()
	# stazione principale e sala giochi: FIRE spara, con TAP TO SHOOT acceso e spento
	var spots := {"sala giochi": cv.room_global("arcade2"), "ingresso sala giochi": cv.room_global("arcade"), "stazione": (cv.sala4_node as Node3D).to_global(cv.station_c + Vector3(0, -1.5, -4.5))}      # banchina
	for extra in [["stazione Zogred-2", "stazione2"], ["cabina del treno", "traincab"]]:      # altre soste con le armi: banchina e posto di guida
		var p: Variant = cv.room_global(extra[1])
		if p != null:
			spots[extra[0]] = p
	var mags_was = GameState.mags.duplicate()
	var res_was: int = GameState.reserve
	for nm in spots:
		pl.teleport((spots[nm] as Vector3) + Vector3(0, 0.3, 0), 0.0, 0.0)
		for k in 30:
			await st.get_tree().physics_frame
		for tap_on in [true, false]:
			GameSettings.tap_fire_on = tap_on
			GameState.mags[GameState.Weapon.PISTOL] = 12
			GameState.reserve = 24
			pl.cooldown = 0.0
			pl.reload_t = 0.0
			_clear(pl)
			var s0: int = pl.shot_count
			pl.hud.fire_held = true
			await st.get_tree().create_timer(0.6).timeout
			pl.hud.fire_held = false
			st.check("zona sicura tolta: in %s FIRE spara (tap to shoot %s), nessuna bolla" % [nm, "acceso" if tap_on else "spento"], pl.can_fire_here() and pl.shot_count > s0 and _count(pl) == 0)
			await st.get_tree().create_timer(0.4).timeout
			var s1: int = pl.shot_count
			pl.cooldown = 0.0
			await _tap(st, pl, 0.0)
			await st.get_tree().create_timer(0.6).timeout
			st.check("zona sicura tolta: in %s il tocco sullo schermo %s" % [nm, "spara (tap to shoot acceso)" if tap_on else "non spara (tap to shoot spento)"], (pl.shot_count > s1) == tap_on)
		if OS.get_environment("DAX_SHOTDIR") != "":      # foto con la torcia accesa nel momento del colpo (lampo alla bocca)
			var torch_was: bool = GameState.torch_on
			GameState.torch_on = true
			await st.get_tree().create_timer(1.0).timeout
			pl.cooldown = 0.0
			var s2: int = pl.shot_count
			pl.hud.fire_held = true
			for k in 30:
				await st.get_tree().process_frame
				if pl.shot_count > s2:
					break
			await _shot(st, "sparo_" + nm.replace(" ", "_"))
			pl.hud.fire_held = false
			GameState.torch_on = torch_was
		if nm.begins_with("sala") or nm.begins_with("ingresso") or nm == "stazione":
			st.check("zona sicura tolta: %s resta un luogo tranquillo (musica, compagni)" % nm, pl.in_rest_area())
	await _objects(st, pl, cv)
	GameState.mags = mags_was
	GameState.reserve = res_was
	GameSettings.tap_fire_on = true
	# campo base (livello 0): unica zona sicura rimasta, simulata qui cambiando il numero di livello
	var lvn: int = st.main.level_n
	st.main.level_n = 0
	_clear(pl)
	for k in 5:
		await st.get_tree().process_frame
	st.check("avviso zona sicura: al campo base non si spara e senza premere nulla non compare avviso", not pl.can_fire_here() and _count(pl) == 0)
	var sc: int = pl.shot_count
	pl.hud.fire_held = true
	for k in 20:
		await st.get_tree().process_frame
	st.check("avviso zona sicura: tenendo SPARA compare una sola bolla e nessun colpo parte", _count(pl) == 1 and pl.shot_count == sc)
	await st.get_tree().create_timer(0.6).timeout
	await _shot(st, "avviso_zona_sicura")
	pl.hud.fire_held = false
	_clear(pl)
	await _tap(st, pl, 0.0)
	st.check("avviso zona sicura: un tocco breve sullo schermo (tocca per sparare) mostra la bolla", _count(pl) == 1)
	_clear(pl)
	await _tap(st, pl, 120.0)
	st.check("avviso zona sicura: un trascinamento per guardarsi attorno non mostra la bolla", _count(pl) == 0)
	_clear(pl)
	GameState.flags["no_fire"] = true
	pl.warn_safe_zone()
	st.check("avviso zona sicura: nessuna bolla durante il blocco delle scene (no_fire)", _count(pl) == 0)
	GameState.flags.erase("no_fire")
	st.main.level_n = lvn
	# fuori dalla zona sicura: nessun avviso; foto di ogni arma in mano
	var mess: Variant = cv.room_global("mensa")
	if mess == null:
		mess = cv.room_global("lab")
	pl.teleport((mess as Vector3) + Vector3(0, 0.3, 0), 0.0, 0.0)
	for k in 30:
		await st.get_tree().physics_frame
	_clear(pl)
	await _tap(st, pl, 0.0)
	st.check("avviso zona sicura: fuori dalle zone sicure nessuna bolla", pl.can_fire_here() and _count(pl) == 0)
	if OS.get_environment("DAX_SHOTDIR") != "" and DisplayServer.get_name() != "headless":
		GameState.has_smg = true
		GameState.smg_l = 30
		GameState.smg_r = 30
		GameState.smg_sync()
		for w in GameState.Weapon.values():
			GameState.weapon = w
			GameState.weapon_changed.emit()
			pl._on_weapon_changed()
			await st.get_tree().create_timer(1.5).timeout
			await _shot(st, "fp_%d" % w)
	GameSettings.tap_fire_on = tap_was
	pl.teleport(keep_pos, 0.0, 0.0)
	GameState.weapon = keep_w
	pl._on_weapon_changed()
