extends RefCounted
##.44 Magnum (baracca, cartucce, tamburi, salvataggio) e battute dell'eroe. Da solo: DAX_ONLY_FO=1 ... -- --selftest (level=0 o 1)

const HeroLines := preload("res://scripts/ui/hero_lines.gd")

static func run(st: Node, lv: Node3D, cv: Convoy, pl: Node3D) -> void:
	var said := GameState.hero_said.duplicate()
	_lines(st)
	_hud(st, pl)
	_regen(st, pl)
	if st.main.level_n == 0:
		await _shed(st, lv, pl)
	else:
		await _magnum(st, pl)
		await _ammo(st, lv, cv, pl)
		await _wagon(st, cv, pl)
		await _blast(st, cv, pl)
		await _places(st, cv, pl)
	GameState.hero_said = said

## foto di prova (con lo schermo): eroe con i piedi in "from", sguardo verso "to"
static func look_at_point(st: Node, pl: Node3D, from: Vector3, to: Vector3, nm: String) -> void:
	var tree := st.get_tree()
	pl.teleport(from, 0.0)
	await tree.create_timer(0.5).timeout
	var dv := to - (pl.get("cam") as Camera3D).global_position
	pl.set("yaw", atan2(-dv.x, -dv.z))
	pl.set("pitch", atan2(dv.y, Vector2(dv.x, dv.z).length()))
	GameState.torch_on = true
	await tree.create_timer(1.2).timeout
	st.get_viewport().get_texture().get_image().save_png(OS.get_environment("FO_SHOTS") + "/" + nm + ".png")

static func _lines(st: Node) -> void:
	var all := true
	for k in GameState.HERO_LINES:
		if not ResourceLoader.exists("res://assets/audio/voices/hero_line_%s.wav" % k):
			all = false
			print("FO voce mancante: ", k)
	st.check("battute (FO): tutte hanno il loro file voce", all)
	GameState.hero_said.clear()
	var got: Array = []
	var f := func(t: String) -> void: got.append(t)
	GameState.message.connect(f)
	var a := GameState.hero_line("flame")
	var b := GameState.hero_line("flame")
	GameState.message.disconnect(f)
	st.check("battute (FO): ogni battuta esce una volta sola", a and not b and got.size() == 1)
	var data := {"hero_said": {}, "flags": {}}
	GameState.reset()
	SaveGame.apply_gs(data)
	st.check("battute (FO): morte e ripresa da un salvataggio precedente non le fanno ripetere", GameState.hero_said.has("flame"))

static func _shed(st: Node, lv: Node3D, pl: Node3D) -> void:
	var tree := st.get_tree()
	GameState.reset()
	GameState.hero_said.clear()
	var shed := lv.find_child("Baracca", true, false) as Node3D
	var guns := shed.find_child("Magnum44", true, false) as Pickup
	st.check("magnum (FO): le due .44 sono sul banco della baracca a sinistra dell'imbocco (x %.1f)" % shed.global_position.x, guns != null and shed.global_position.x < -5.0)
	if guns == null:
		return
	var u := shed.find_child("PrendiMagnum", true, false) as Interactable
	pl.teleport(shed.to_global(Vector3(1.1, 0.1, 0.2)), shed.global_rotation.y)
	await tree.create_timer(0.6).timeout
	var cam := pl.get("cam") as Camera3D
	var dv := u.global_position - cam.global_position
	pl.set("yaw", atan2(-dv.x, -dv.z))
	pl.set("pitch", atan2(dv.y, Vector2(dv.x, dv.z).length()))
	await tree.create_timer(0.6).timeout
	st.check("magnum (FO): davanti al banco compare il comando per prenderle", pl.get("current_interact") == u)
	pl.do_interact()
	await tree.create_timer(0.3).timeout
	st.check("magnum (FO): prese, 6+6 colpi e 24 di scorta", GameState.has_magnum and GameState.mag44_l == 6 and GameState.mag44_r == 6 and GameState.r44 >= 24)
	st.check("magnum (FO): la presa resta salvata", GameState.flags.has("magnum_found") and not u.enabled)

static func _magnum(st: Node, pl: Node3D) -> void:
	var tree := st.get_tree()
	GameState.reset()
	GameState.hero_said.clear()
	GameState.god = true
	GameState.has_magnum = true
	GameState.mag44_l = 6
	GameState.mag44_r = 6
	GameState.magnum_sync()
	GameState.r44 = 20
	GameState.weapon = GameState.Weapon.MAGNUM
	GameState.weapon_changed.emit()
	await tree.create_timer(0.6).timeout
	var vr := pl.get("vm_mag_r") as Node3D
	var vl := pl.get("vm_mag_l") as Node3D
	st.check("magnum (FO): due revolver in mano, uno per parte", vr.visible and vl.visible and vr.position.x > 0.05 and vl.position.x < -0.05)
	pl.set("cooldown", 0.0)
	pl.try_fire()
	st.check("magnum (FO): un colpo da ciascuna mano, prima battuta", GameState.mag44_l == 5 and GameState.mag44_r == 5 and GameState.mags[GameState.Weapon.MAGNUM] == 10 and GameState.hero_said.has("magnum"))
	var d := SaveGame.capture(st.main, {})
	GameState.reset()
	SaveGame.apply_gs(d["gs"])
	st.check("magnum (FO): salvataggio e ripresa conservano tamburi, scorta e arma", GameState.has_magnum and GameState.mag44_l == 5 and GameState.mag44_r == 5 and GameState.r44 == 20 and GameState.weapon == GameState.Weapon.MAGNUM)
	GameState.god = true
	GameState.weapon_changed.emit()
	pl.set("cooldown", 0.0)
	pl.start_reload()
	await tree.create_timer(1.5).timeout
	var drum := vr.get_child(0).get_node("Gru") as Node3D
	st.check("magnum (FO): in ricarica il tamburo esce di lato (%.2f rad)" % drum.rotation.x, absf(drum.rotation.x) > 1.0)
	await tree.create_timer(2.2).timeout
	st.check("magnum (FO): ricarica completa 6+6, scorta scalata", GameState.mag44_l == 6 and GameState.mag44_r == 6 and GameState.r44 == 18 and absf(drum.rotation.x) < 0.05)

static func _ammo(st: Node, lv: Node3D, cv: Convoy, pl: Node3D) -> void:
	var tree := st.get_tree()
	var space := lv.get_world_3d().direct_space_state
	GameState.reset()
	var boxes := tree.get_nodes_in_group("ammo44")
	var bad: Array = []
	for n in boxes:
		var p := n as Pickup
		var c := p.global_position
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.4, 0), c + Vector3(0, -0.6, 0), 1))
		if h.is_empty() or absf((h["position"] as Vector3).y - (c.y - 0.12)) > 0.2:
			bad.append([p.name, "pavimento", h.get("position")])
	print("FO scatole .44: ", boxes.size(), " ", bad)
	st.check("magnum (FO): %d scatole di .44 nelle gallerie e nel tunnel, tutte posate a terra" % boxes.size(), boxes.size() >= 6 and bad.is_empty())      # nel giro completo una scatola puo' essere gia' stata raccolta
	if boxes.is_empty():
		return
	if OS.get_environment("FO_SHOTS") != "":
		for i in [0, 4, 5]:
			var at := (boxes[i] as Node3D).global_position
			await look_at_point(st, pl, at + Vector3(1.4, -0.1, 0.5), at, "box%d" % i)
	var p0 := boxes[0] as Pickup
	var id := p0.save_id
	p0.collect()
	st.check("magnum (FO): la scatola raccolta da' 12 cartucce e non ricompare", GameState.r44 == 12 and GameState.flags.has(id))

static func _aim(pl: Node3D, at: Vector3) -> void:
	var dv := at - (pl.get("cam") as Camera3D).global_position
	pl.set("yaw", atan2(-dv.x, -dv.z))
	pl.set("pitch", atan2(dv.y, Vector2(dv.x, dv.z).length()))

static func _wagon(st: Node, cv: Convoy, pl: Node3D) -> void:
	var tree := st.get_tree()
	GameState.reset()
	GameState.god = true
	var wg := cv.find_child("VagoneStazione", true, false) as Node3D
	var gun: Pickup = null
	if wg != null:
		gun = wg.find_child("Lanciagranate", true, false) as Pickup
	st.check("granate (FO): lanciagranate e due cassette nel vagone fermo alla stazione", gun != null and tree.get_nodes_in_group("ammo40").size() == 2)
	if gun == null:
		return
	var u := wg.find_child("PrendiLanciagranate", true, false) as Interactable
	# da fuori, a porta chiusa e accanto alla fiancata: non si prende
	pl.teleport(wg.to_global(Vector3(3.4, 0.1, -1.9)), 0.0)
	await tree.create_timer(0.6).timeout
	_aim(pl, u.global_position)
	await tree.create_timer(0.4).timeout
	st.check("granate (FO): da fuori il vagone non si prende", pl.get("current_interact") != u and not GameState.has_launcher)
	var door := wg.find_child("PortaVagone", true, false) as Interactable
	door.callback.call()
	await tree.create_timer(1.6).timeout
	pl.teleport(wg.to_global(Vector3(2.5, 1.05, 0.0)), 0.0)
	await tree.create_timer(0.6).timeout
	_aim(pl, u.global_position)
	await tree.create_timer(0.6).timeout
	st.check("granate (FO): dentro il vagone compare il comando", pl.get("current_interact") == u)
	if OS.get_environment("FO_SHOTS") != "":
		await look_at_point(st, pl, wg.to_global(Vector3(2.0, 1.05, 0.5)), gun.global_position, "vagone_arma")
		pl.teleport(wg.to_global(Vector3(2.5, 1.05, 0.0)), 0.0)
		await tree.create_timer(0.5).timeout
		_aim(pl, u.global_position)
		await tree.create_timer(0.4).timeout
	pl.do_interact()
	await tree.create_timer(0.5).timeout
	st.check("granate (FO): preso, sei granate in canna, salvato", GameState.has_launcher and GameState.mags[GameState.Weapon.LAUNCHER] == 6 and GameState.flags.has("launcher_found"))
	for n in tree.get_nodes_in_group("ammo40"):
		(n as Pickup).collect()
	st.check("granate (FO): le cassette danno 12 granate di scorta", GameState.grenades == 12)
	GameState.weapon = GameState.Weapon.LAUNCHER
	GameState.weapon_changed.emit()
	await tree.create_timer(0.8).timeout
	if OS.get_environment("FO_SHOTS") != "":
		await tree.create_timer(0.3).timeout
		st.get_viewport().get_texture().get_image().save_png(OS.get_environment("FO_SHOTS") + "/in_mano.png")
	var d := SaveGame.capture(st.main, {})
	GameState.reset()
	SaveGame.apply_gs(d["gs"])
	st.check("granate (FO): salvataggio e ripresa conservano arma e granate", GameState.has_launcher and GameState.grenades == 12 and GameState.mags[GameState.Weapon.LAUNCHER] == 6)
	if OS.get_environment("FO_SHOTS") != "":      # foto dello scoppio sul piano della stazione, contro la fiancata
		GameState.god = true
		var spot := wg.to_global(Vector3(-2.5, 0.0, 2.6))
		var G := preload("res://scripts/player/grenade.gd")
		var rh := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3(0, 0.8, 0), spot + Vector3(0, -3.0, 0), 1))
		print("FO pavimento sotto lo scoppio: ", rh.get("position"), " chiesto ", spot, " ", rh.get("collider"))
		if not rh.is_empty():
			spot = rh["position"]
		await look_at_point(st, pl, wg.to_global(Vector3(-0.5, 0.1, 6.5)), spot, "piano_prima")
		G.explode(tree.current_scene, spot, Vector3.UP)
		await tree.create_timer(0.3).timeout
		st.get_viewport().get_texture().get_image().save_png(OS.get_environment("FO_SHOTS") + "/piano_scoppio.png")
		await tree.create_timer(6.0).timeout
		st.get_viewport().get_texture().get_image().save_png(OS.get_environment("FO_SHOTS") + "/piano_dopo.png")
		print("FO bruciature: ", tree.get_nodes_in_group("scorch").map(func(n): return [n.global_position - spot, n.global_basis.y]))

## scoppio in galleria: nemici entro 3 m morti, quello lontano vivo, eroe ferito ma vivo, bruciature
static func _blast(st: Node, cv: Convoy, pl: Node3D) -> void:
	var tree := st.get_tree()
	GameState.reset()
	GameState.hero_said.clear()
	GameState.god = false
	GameState.has_launcher = true
	GameState.mags[GameState.Weapon.LAUNCHER] = 6
	GameState.grenades = 6
	GameState.weapon = GameState.Weapon.LAUNCHER
	GameState.weapon_changed.emit()
	var t: Tube = st.main.level.A
	var at: Vector3 = st.main.level.to_global(t.floor_point(90.0, 0.0, 0.05))
	var fwd: Vector3 = (st.main.level.to_global(t.floor_point(91.0, 0.0, 0.05)) - at).normalized()
	for n in tree.get_nodes_in_group("enemies"):
		if (n as Node3D).global_position.distance_to(at) < 14.0:
			n.queue_free()
	pl.teleport(at - fwd * 9.0, 0.0)
	await tree.create_timer(0.5).timeout
	var made: Array = []
	for d in [["rat", 0.6], ["spider", -1.6], ["mutant", 0.9], ["mutant", 8.0]]:
		var e := Enemy.make(d[0], cv, pl)
		tree.current_scene.add_child(e)
		e.global_position = at + fwd * float(d[1])
		e.frozen = true
		e.set_physics_process(false)
		made.append(e)
	await tree.create_timer(0.3).timeout
	var hp := GameState.health
	_aim(pl, at)
	await tree.create_timer(0.4).timeout
	pl.set("cooldown", 0.0)
	pl.try_fire()
	await tree.create_timer(1.0).timeout
	var dead := func(e: Enemy) -> bool: return e.state == Enemy.S.DEAD
	st.check("granate (FO): un colpo, cinque restano, battuta dei fuochi d'artificio", GameState.mags[GameState.Weapon.LAUNCHER] == 5 and GameState.hero_said.has("grenade"))
	print("FO scoppio: ", made.map(func(e): return [e.kind, dead.call(e), at.distance_to(e.global_position)]), " bruciatura a ", tree.get_nodes_in_group("scorch").map(func(n): return at.distance_to(n.global_position)))
	st.check("granate (FO): entro 3 m muoiono tutti (ratto, ragno, mutante)", dead.call(made[0]) and dead.call(made[1]) and dead.call(made[2]))
	st.check("granate (FO): il mutante a 8 m resta vivo", not dead.call(made[3]))
	st.check("granate (FO): bruciature a terra (%d)" % tree.get_nodes_in_group("scorch").size(), tree.get_nodes_in_group("scorch").size() >= 1)
	st.check("granate (FO): lontano l'eroe non si fa male (%d)" % GameState.health, GameState.health == hp)
	if OS.get_environment("FO_SHOTS") != "":
		await look_at_point(st, pl, at - fwd * 4.0, at, "scoppio_dopo")
		preload("res://scripts/player/grenade.gd").explode(tree.current_scene, at, Vector3.UP)
		await tree.create_timer(7.0).timeout
		await look_at_point(st, pl, at - fwd * 2.4, at, "galleria_bruciata")
	GameState.health = 100
	preload("res://scripts/player/grenade.gd").explode(tree.current_scene, pl.global_position, Vector3.UP)
	st.check("granate (FO): sotto i piedi l'eroe si fa molto male (%d) ma vive" % GameState.health, GameState.health < 60 and GameState.health > 0)
	GameState.health = 20
	preload("res://scripts/player/grenade.gd").explode(tree.current_scene, pl.global_position, Vector3.UP)
	st.check("granate (FO): con poca vita il proprio scoppio non uccide", GameState.health >= 1)
	for i in 20:
		preload("res://scripts/player/grenade.gd").explode(tree.current_scene, at, Vector3.UP)
	st.check("granate (FO): bruciature limitate per il telefono", tree.get_nodes_in_group("scorch").size() <= 14)
	for e in made:
		e.queue_free()
	GameState.god = true

## portone della base e sala del reattore: una volta sola, tre parti
static func _places(st: Node, cv: Convoy, pl: Node3D) -> void:
	var tree := st.get_tree()
	GameState.reset()
	GameState.god = true
	GameState.hero_said.clear()
	cv.set("bunker_open", false)
	var hl: Node = tree.get_first_node_in_group("hero_lines")
	var own := hl == null      # nel selftest il Flow (che la crea) puo' non esserci
	if own:
		hl = HeroLines.new()
		tree.current_scene.add_child(hl)
	var got: Array = []
	var f := func(tx: String) -> void: got.append(tx)
	GameState.message.connect(f)
	print("FO battute: livello principale ", tree.current_scene.name, " player ", tree.current_scene.get("player"), " others ", hl.others_speaking())
	pl.teleport(cv.to_global(Vector3(0.0, 0.1, -42.0)), 0.0)
	var parts := [GameState.HERO_LINES["base"], GameState.HERO_LINES["base_2"], GameState.HERO_LINES["base_3"]]
	for i in 100:
		await tree.create_timer(0.25).timeout
		if parts.all(func(x): return got.has(x)):
			break
	st.check("battute (FO): davanti al portone della base, tre sottotitoli in ordine", parts.all(func(x): return got.has(x)) and got.find(parts[0]) < got.find(parts[1]) and got.find(parts[1]) < got.find(parts[2]))
	var n := got.count(parts[0])
	pl.teleport(cv.to_global(Vector3(0.0, 0.1, -30.0)), 0.0)
	await tree.create_timer(0.6).timeout
	pl.teleport(cv.to_global(Vector3(0.0, 0.1, -42.0)), 0.0)
	await tree.create_timer(1.0).timeout
	st.check("battute (FO): tornando al portone non si ripete", n == 1 and got.count(parts[0]) == 1)
	if OS.get_environment("FO_SHOTS") != "":
		await look_at_point(st, pl, cv.to_global(Vector3(0.6, 0.1, -41.0)), cv.to_global(Vector3(0.0, 1.2, -45.2)), "portone_polvere")
	st.check("battute (FO): il portone e' impolverato", cv.find_child("PolvereTerra", true, false) != null)
	var r: Node = cv.get("reactor")
	st.check("battute (FO): c'e' la sala del reattore", r != null)
	if r != null:
		var was: bool = r.get("entered")
		var cool: bool = r.get("cooling_stopped")      # nel giro completo il raffreddamento e' gia' spento
		r.set("cooling_stopped", false)
		r.set("entered", true)
		await tree.create_timer(1.0).timeout
		st.check("battute (FO): entrando nella sala del reattore", GameState.hero_said.has("reactor") and got.has(GameState.HERO_LINES["reactor"]))
		r.set("entered", was)
		r.set("cooling_stopped", cool)
	GameState.message.disconnect(f)
	if own:
		hl.queue_free()

## HUD: percentuali al posto dei quadratini, chiavi in basso a sinistra senza coprire joystick a riposo, targa e pulsanti
static func _hud(st: Node, pl: Node3D) -> void:
	var hud: Node = pl.get("hud")
	if hud == null or hud.painter == null:
		st.check("HUD (FO): presente", false)
		return
	var pt: Control = hud.painter
	var P := preload("res://scripts/ui/hud_paint.gd")
	st.check("HUD (FO): valori in percentuale", P.percent_text(1.0) == "100%" and P.percent_text(0.5) == "50%" and P.percent_text(0.001) == "1%" and P.percent_text(0.0) == "0%")
	var keep_size: Vector2 = hud.size
	var keep_scale: float = GameSettings.touch_scale
	var bad: Array = []
	for res in [Vector2(1280, 720), Vector2(1600, 720), Vector2(1560, 720), Vector2(1280, 800), Vector2(960, 720)]:
		for sc in [0.8, 1.0, 1.3]:
			for ins in [Vector2.ZERO, Vector2(60, 24)]:
				GameSettings.touch_scale = sc
				hud.size = res
				pt.size = res
				pt.safe_test = ins
				hud._layout()
				var kr: Rect2 = pt.keys_rect()
				var tag := "%s %d%% margine %s" % [res, int(sc * 100), ins]
				if not Rect2(Vector2.ZERO, res).encloses(kr) or kr.position.x > res.x * 0.3 or kr.position.y < res.y * 0.75:
					bad.append(tag + " fuori posto")
				if kr.intersects(pt.ammo_plate().rect):
					bad.append(tag + " sulla targa munizioni")
				for k in hud.buttons:
					var b: Array = hud.buttons[k]
					if (b[0] as Vector2).distance_to((b[0] as Vector2).clamp(kr.position, kr.end)) < float(b[1]) * 1.04:
						bad.append(tag + " sotto " + String(k))
				var jr: float = hud.JOY_R * sc
				var jc: Vector2 = pt.joy_rest([])
				if jc.distance_to(jc.clamp(kr.position, kr.end)) < jr:
					bad.append(tag + " sotto il joystick")
	pt.safe_test = Vector2.ZERO
	GameSettings.touch_scale = keep_scale
	hud.size = keep_size
	pt.size = keep_size
	hud._layout()
	print("FO HUD: ", bad.slice(0, 8))
	st.check("HUD (FO): chiavi in basso a sinistra, libere da joystick, targa e pulsanti (5 schermi, 80-130%, notch)", bad.is_empty())

## recupero della salute a riposo
static func _regen(st: Node, pl: Node3D) -> void:
	var keep := {"hp": GameState.health, "gas": GameState.gas_level, "god": GameState.god, "tox": GameState.air_tox}
	GameState.air_tox = 0.0
	var near: Array = []
	for e in st.get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and (e as Node3D).global_position.distance_to(pl.global_position) < GameState.REGEN_RANGE:
			near.append([e, e.state])
			e.state = Enemy.S.IDLE
	GameState.god = false
	GameState.gas_level = 0.0
	GameState.health = 50
	GameState.disturb()
	GameState.regen(7.5)
	st.check("salute (FO): prima di 8 s di calma non sale", GameState.health == 50)
	for i in 60:
		GameState.regen(0.25)
	st.check("salute (FO): poi sale di circa 1 punto al secondo (%d)" % GameState.health, GameState.health >= 63 and GameState.health <= 66)
	var h := GameState.health
	GameState.hurt(1)
	GameState.regen(5.0)
	st.check("salute (FO): un danno ferma subito il recupero", GameState.health == h - 1)
	pl.set("cooldown", 0.0)
	GameState.calm_t = 30.0
	pl.try_fire()
	st.check("salute (FO): sparare ferma il recupero", GameState.calm_t == 0.0)
	GameState.gas_level = 0.5
	GameState.calm_t = 30.0
	GameState.regen(5.0)
	st.check("salute (FO): nell'aria tossica non si recupera", GameState.health == h - 1)
	GameState.gas_level = 0.0
	GameState.health = 0
	GameState.calm_t = 30.0
	GameState.regen(5.0)
	st.check("salute (FO): da morto non si recupera", GameState.health == 0)
	GameState.health = GameState.MAX_HEALTH - 1
	GameState.calm_t = 30.0
	GameState.regen(10.0)
	st.check("salute (FO): non supera il massimo", GameState.health == GameState.MAX_HEALTH)
	for d in near:
		d[0].state = d[1]
	GameState.health = keep["hp"]
	GameState.air_tox = 0.8
	GameState.health = 50
	GameState.calm_t = 30.0
	GameState.regen(5.0)
	st.check("salute (FO): con l'aria molto tossica non si recupera", GameState.health == 50)
	GameState.air_tox = keep["tox"]
	GameState.gas_level = keep["gas"]
	GameState.god = keep["god"]
