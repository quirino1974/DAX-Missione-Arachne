extends RefCounted
## Pistole .50 nel vagone del treno, orda nel tunnel, agguati, bagno e cadaveri. Da solo: DAX_ONLY_FQ=1 ... -- --selftest
## FQ_SHOTS=<cartella>: foto (con lo schermo).

const FO := preload("res://scripts/selftest_fo.gd")

static func shot(st: Node, nm: String) -> void:
	if OS.get_environment("FQ_SHOTS") != "":
		st.get_viewport().get_texture().get_image().save_png(OS.get_environment("FQ_SHOTS") + "/" + nm + ".png")

static func look(st: Node, pl: Node3D, from: Vector3, to: Vector3, nm: String) -> void:
	if OS.get_environment("FQ_SHOTS") == "":
		return
	var tree := st.get_tree()
	pl.teleport(from, 0.0)
	await tree.create_timer(0.5).timeout
	var dv := to - (pl.get("cam") as Camera3D).global_position
	pl.set("yaw", atan2(-dv.x, -dv.z))
	pl.set("pitch", atan2(dv.y, Vector2(dv.x, dv.z).length()))
	GameState.torch_on = true
	await tree.create_timer(1.2).timeout
	shot(st, nm)

static func hud(st: Node, on: bool) -> void:
	for n in st.main.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = on

static func run(st: Node, lv: Node3D, cv: Convoy, pl: Node3D) -> void:
	if OS.get_environment("FQ_PART") in ["", "50"]:
		await _fifty(st, cv, pl)
	if OS.get_environment("FQ_PART") in ["", "orda"]:
		await _horde(st, cv, pl)
	if OS.get_environment("FQ_PART") in ["", "agguati"]:
		await _ambush(st, cv, pl)
	if OS.get_environment("FQ_PART") in ["", "storia"]:
		await _story(st, cv, pl)

static func _fifty(st: Node, cv: Convoy, pl: Node3D) -> void:
	var tree := st.get_tree()
	GameState.reset()
	GameState.god = true
	var train := cv.find_child("Treno", true, false) as Node3D
	var guns := train.find_child("Pistole50", true, false) as Pickup if train != null else null
	var u := train.find_child("PrendiPistole50", true, false) as Interactable if train != null else null
	st.check("50 (FQ): le due pistole sono nel vagone del treno alla stazione", guns != null and u != null)
	if guns == null:
		return
	var lz: float = guns.position.z + 0.82
	await look(st, pl, train.to_global(Vector3(57.4, 0.2, lz + 3.6)), train.to_global(Vector3(57.4, 1.0, lz - 0.8)), "p50_fuori")
	hud(st, false)
	await look(st, pl, train.to_global(Vector3(58.05, 0.58, lz - 0.2)), train.to_global(Vector3(57.4, 0.68, lz - 0.82)), "p50_vicino")
	hud(st, true)
	pl.teleport(train.to_global(Vector3(57.0, 0.6, lz + 0.35)), 0.0)
	await tree.create_timer(0.6).timeout
	var cam := pl.get("cam") as Camera3D
	var dv := u.global_position - cam.global_position
	pl.set("yaw", atan2(-dv.x, -dv.z))
	pl.set("pitch", atan2(dv.y, Vector2(dv.x, dv.z).length()))
	await tree.create_timer(0.8).timeout
	shot(st, "p50_panca")
	st.check("50 (FQ): dentro il vagone compare il comando per prenderle", pl.get("current_interact") == u)
	pl.do_interact()
	await tree.create_timer(0.3).timeout
	st.check("50 (FQ): prese, 7+7 colpi e 28 di scorta", GameState.has_fifty and GameState.mag50_l == 7 and GameState.mag50_r == 7 and GameState.r50 == 28 and GameState.flags.has("fifty_found"))
	var box := train.find_child("Prendi_m50_wagon0", true, false) as Interactable
	st.check("50 (FQ): scatole di cartucce nel vagone", box != null and box.enabled)
	if box != null:
		box.callback.call()
	st.check("50 (FQ): la scatola da' 14 cartucce", GameState.r50 == 42)
	GameState.weapon = GameState.Weapon.FIFTY
	GameState.weapon_changed.emit()
	await tree.create_timer(0.8).timeout
	var vr := pl.get("vm_fifty_r") as Node3D
	var vl := pl.get("vm_fifty_l") as Node3D
	st.check("50 (FQ): due pistole in mano, una per parte", vr.visible and vl.visible and vr.position.x > 0.05 and vl.position.x < -0.05 and vr.get_child(0).get_node_or_null("Carrello") != null)
	shot(st, "p50_mano")
	hud(st, false)
	await look(st, pl, train.to_global(Vector3(57.4, 0.2, lz + 3.8)), train.to_global(Vector3(66.0, 1.4, lz + 3.0)), "p50_mano2")
	hud(st, true)
	pl.set("cooldown", 0.0)
	pl.try_fire()
	await tree.create_timer(0.03).timeout
	shot(st, "p50_sparo")
	st.check("50 (FQ): un colpo da ciascuna mano", GameState.mag50_l == 6 and GameState.mag50_r == 6 and GameState.mags[GameState.Weapon.FIFTY] == 12)
	var d := SaveGame.capture(st.main, {})
	GameState.reset()
	SaveGame.apply_gs(d["gs"])
	st.check("50 (FQ): salvataggio e ripresa conservano caricatori, scorta e arma", GameState.has_fifty and GameState.mag50_l == 6 and GameState.mag50_r == 6 and GameState.r50 == 42 and GameState.weapon == GameState.Weapon.FIFTY)
	GameState.god = true
	GameState.weapon_changed.emit()
	await tree.create_timer(0.5).timeout
	pl.set("cooldown", 0.0)
	pl.start_reload()
	await tree.create_timer(0.62).timeout
	shot(st, "p50_ricarica")
	await tree.create_timer(2.0).timeout
	st.check("50 (FQ): ricarica completa 7+7, scorta scalata", GameState.mag50_l == 7 and GameState.mag50_r == 7 and GameState.r50 == 40)
	var spots := tree.get_nodes_in_group("ammo50")
	var bad: Array = []
	var space := cv.get_world_3d().direct_space_state
	for n in spots:
		var p := n as Pickup
		if p.get_parent() != cv:
			continue
		var c := p.global_position
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.4, 0), c + Vector3(0, -0.6, 0), 1))
		if h.is_empty() or absf((h["position"] as Vector3).y - (c.y - 0.12)) > 0.2:
			bad.append([p.name, h.get("position")])
	print("FQ scatole .50: ", spots.size(), " ", bad)
	st.check("50 (FQ): scatole in giro posate a terra", bad.is_empty() and spots.size() >= 3)

static func _horde(st: Node, cv: Convoy, pl: Node3D) -> void:
	var tree := st.get_tree()
	GameState.reset()
	GameState.god = true
	GameState.hero_said.clear()
	var h: Node = cv.get_node_or_null("OrdaTunnel")
	var fr: Node3D = cv.train.get_parent()
	var lz: float = h.get("lz") if h != null else 0.0
	st.check("orda (FQ): presente, munizioni prima della porta sulla destra", h != null and tree.get_nodes_in_group("horde_ammo").size() >= 8)
	var right := true
	for n in tree.get_nodes_in_group("horde_ammo"):
		var p: Vector3 = (n as Node3D).position
		right = right and p.x < 176.0 and p.z > lz + 1.5
	st.check("orda (FQ): le scatole stanno a destra, di qua dalla porta", right)
	await look(st, pl, fr.to_global(Vector3(171.0, 0.15, lz + 1.6)), fr.to_global(Vector3(175.0, 0.8, lz + 3.2)), "orda_munizioni")
	var sp0: bool = cv.station_power
	var x0: float = cv.train_x
	# nel giro completo le prove precedenti possono aver gia' aperto la porta e fatto partire l'orda: si richiude e si riparte da zero
	cv.station_power = false
	await tree.create_timer(2.0).timeout
	for e in h.get("horde"):
		if is_instance_valid(e):
			cv.enemies.erase(e)
			(e as Node).queue_free()
	var old_light := fr.get_node_or_null("LuceOrda")
	if old_light != null:
		old_light.free()
	(h.get("horde") as Array).clear()
	(h.get("queue") as Array).clear()
	h.set("started", false)
	h.set("crushed", 0)
	GameState.flags.erase("horde_done")
	GameState.hero_said.clear()
	st.check("orda (FQ): con la porta chiusa non arriva nessuno", not h.get("started"))
	cv.station_power = true
	pl.teleport(fr.to_global(Vector3(173.4, 0.15, lz)), 0.0)
	var dv := fr.global_transform.basis.x
	pl.set("yaw", atan2(-dv.x, -dv.z))
	pl.set("pitch", -0.02)
	await tree.create_timer(6.0).timeout
	var tot: int = (h.get("horde") as Array).size()
	var sent := 0
	for e in h.get("horde"):
		if e.kind == "sentinel":
			sent += 1
	st.check("orda (FQ): aperta la porta arriva l'orda in lontananza (%d, di cui %d sentinelle)" % [tot, sent], h.get("started") and tot >= 7 and sent == 2)
	st.check("orda (FQ): l'eroe la vede e lo dice", GameState.hero_said.has("horde"))
	shot(st, "orda_arrivo")
	var far := 0.0
	for e in h.get("horde"):
		far += fr.to_local(e.global_position).x
	far /= maxf(1.0, float(tot))
	await tree.create_timer(5.0).timeout
	var near := 0.0
	for e in h.get("horde"):
		near += fr.to_local(e.global_position).x
	near /= maxf(1.0, float(tot))
	st.check("orda (FQ): avanza verso l'eroe (x media %.1f -> %.1f)" % [far, near], near < far - 4.0)
	shot(st, "orda_vicina")
	# il treno azionato la travolge
	pl.teleport(fr.to_global(Vector3(150.0, 0.15, lz + 4.0)), 0.0)
	cv.train_x = 90.0
	cv.train.position.x = 90.0
	cv.train_engine = 3
	cv.train_thr = 2
	cv.train_dir = 1
	cv.train_braking = false
	var el := 0.0
	var shot_done := false
	while el < 30.0 and int(h.call("alive")) > 0:
		await tree.create_timer(0.25).timeout
		el += 0.25
		if not shot_done and int(h.get("crushed")) > 0:
			shot_done = true
			var nose: float = cv.train.position.x + 70.7
			await look(st, pl, fr.to_global(Vector3(minf(nose + 9.0, 225.0), 0.15, lz + 1.5)), fr.to_global(Vector3(nose, 1.2, lz)), "orda_treno")
	st.check("orda (FQ): il treno travolge tutti, sentinelle comprese (%d travolti in %.1f s, vivi %d)" % [int(h.get("crushed")), el, int(h.call("alive"))], int(h.call("alive")) == 0 and int(h.get("crushed")) >= 6)
	await tree.create_timer(1.0).timeout
	st.check("orda (FQ): finita, non ritorna", GameState.flags.has("horde_done"))
	cv.train_thr = 0
	cv.train_engine = 0
	cv.train_v = 0.0
	cv.train_x = x0
	cv.train.position.x = x0
	cv.station_power = sp0

static func _ambush(st: Node, cv: Convoy, pl: Node3D) -> void:
	var tree := st.get_tree()
	GameState.reset()
	GameState.god = true
	cv.manhole_wave = 0
	cv.vent_spiders = false
	cv.vent_ann = false
	var am: Node = cv.get_node_or_null("Agguati")
	am.call("arm")
	var names: Array = []
	for a in am.get("list"):
		names.append(a["name"])
	print("FQ agguati: ", names)
	st.check("agguati (FQ): tombini, aeratore e prese aperte coperti (%d)" % names.size(), "tombino_dc" in names and "aeratore_basso" in names and names.size() >= 6)
	for a in am.get("list"):
		var nm: String = a["name"]
		var fr: Node3D = a["dir"]
		var land: Vector3 = a["land"]
		if int(a["stage"]) != 0:
			continue
		# punto di vista: il primo punto libero attorno che veda la griglia
		var at := land + Vector3(3.0, 0.1, 0.0)
		var space := cv.get_world_3d().direct_space_state
		for k in 16:
			var c := land + Vector3(cos(k * TAU / 16.0), 0.0, sin(k * TAU / 16.0)) * minf(2.8, float(a["radius"]) - 0.8)
			var dn := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.2, 0), c + Vector3(0, -0.6, 0), 1))
			var see := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.4, 0), land + Vector3(0, 0.7, 0), 1))
			if not dn.is_empty() and see.is_empty():
				at = Vector3(c.x, (dn["position"] as Vector3).y + 0.1, c.z)
				break
		var cover: Node3D = a["cover"]
		pl.teleport(at, 0.0)
		var dv: Vector3 = (cover.global_position + Vector3(0, 0.2, 0)) - (at + Vector3(0, 1.6, 0))
		pl.set("yaw", atan2(-dv.x, -dv.z))
		pl.set("pitch", atan2(dv.y, Vector2(dv.x, dv.z).length()))
		GameState.torch_on = true
		var p0: Vector3 = cover.position
		await tree.create_timer(0.8).timeout
		var warned := int(a["stage"]) == 1
		var none: bool = (a["spiders"] as Array).is_empty()
		shot(st, nm + "_1avviso")
		await tree.create_timer(1.3).timeout
		var still := int(a["stage"]) == 2 and cover.position.distance_to(p0) < 0.02 and (a["spiders"] as Array).is_empty()
		await tree.create_timer(1.15).timeout
		var flying: bool = int(a["stage"]) == 3
		shot(st, nm + "_2salta")
		await tree.create_timer(1.6).timeout
		shot(st, nm + "_3ragni")
		var n: int = (a["spiders"] as Array).size()
		var moved: bool = cover.position.distance_to(p0) > 0.3 or not cover.visible
		var want: bool = n >= 1 if int(a["count"]) > 0 else true
		if a.get("main", false):
			want = cv.manhole_wave >= 1
		st.check("agguati (FQ) %s: avviso, pausa, griglia che salta, ragni (%d)" % [nm, n], warned and none and still and flying and moved and want)
		for e in cv.enemies:
			if is_instance_valid(e) and e.kind == "spider" and e.state != Enemy.S.DEAD:
				e.take_damage(999)
	cv.manhole_wave = 99
	# fessura e container
	var g := cv.grotto
	for s0 in g.spiders:
		if is_instance_valid(s0):
			(s0 as Enemy).take_damage(999)
	g.spiders.clear()
	g.spiders_out = 0
	g.wave_started = false
	await look(st, pl, cv.to_global(g.fissure_pos + Vector3(-4.6, 0.15, 0.8)), cv.to_global(g.fissure_pos + Vector3(0, 1.0, 0)), "fessura_0")
	g.start_fissure()
	await tree.create_timer(1.3).timeout
	var w_ok: bool = g.spiders_out == 0 and g.warn_n >= 3
	shot(st, "fessura_1avviso")
	await tree.create_timer(1.2).timeout
	var p_ok: bool = g.spiders_out == 0
	await tree.create_timer(2.0).timeout
	shot(st, "fessura_2ragni")
	st.check("agguati (FQ) fessura: rumori e sassi, pausa, ragni (%d scosse, %d ragni)" % [g.warn_n, g.spiders_out], w_ok and p_ok and g.spiders_out >= 1)
	for s0 in g.spiders:
		if is_instance_valid(s0):
			(s0 as Enemy).take_damage(999)
	var d: Dictionary = g.doors[0]
	if int(d["state"]) == 0:
		await look(st, pl, cv.to_global(Vector3(0.6, 0.15, -1.2)), cv.to_global(Vector3(-2.6, 1.2, -2.4)), "container_0")
		g.start_containers()
		await tree.create_timer(1.3).timeout
		var c1: bool = int(d["state"]) == 1
		shot(st, "container_1rumori")
		await tree.create_timer(3.0).timeout
		shot(st, "container_2porta")
		await tree.create_timer(2.6).timeout
		shot(st, "container_3due")
		st.check("agguati (FQ) container: rumori dentro, porta spalancata, due mutanti", c1 and d.get("mutant") != null and d.get("mutant2") != null)
	else:
		print("FQ container gia' aperto, stato ", d["state"])

static func _story(st: Node, cv: Convoy, pl: Node3D) -> void:
	var tree := st.get_tree()
	GameState.reset()
	GameState.god = true
	for e in cv.enemies:
		if is_instance_valid(e) and e.state != Enemy.S.DEAD:
			e.set_physics_process(false)
	var space := cv.get_world_3d().direct_space_state
	var bodies: Array = []
	for n in cv.level.find_children("Cadavere_tuta_*", "Node3D", true, false):
		bodies.append(n)
	st.check("storia (FQ): quattro corpi in tuta gialla nella base (%d)" % bodies.size(), bodies.size() == 4)
	for b in bodies:
		var c: Vector3 = (b as Node3D).global_position
		var dn := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.0, 0), c + Vector3(0, -0.6, 0), 1))
		var floor_ok: bool = not dn.is_empty() and absf((dn["position"] as Vector3).y - c.y) < 0.12
		var around: Array = []      # distanza dal primo ostacolo nelle 8 direzioni, a 25 cm da terra
		var free := Vector3.ZERO
		var best := 0.0
		for k in 8:
			var dir := Vector3(cos(k * TAU / 8.0), 0.0, sin(k * TAU / 8.0))
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.3, 0), c + Vector3(0, 0.3, 0) + dir * 4.0, 1))
			var dist: float = 4.0 if h.is_empty() else (h["position"] as Vector3).distance_to(c + Vector3(0, 0.3, 0))
			around.append(snappedf(dist, 0.1))
			if dist > best:
				best = dist
				free = dir
		print("FQ corpo ", b.name, " ", c, " pavimento ", floor_ok, " attorno ", around)
		st.check("storia (FQ) %s: posato a terra" % b.name, floor_ok)
		await look(st, pl, c + free * minf(best - 0.4, 1.6) + Vector3(0, 0.1, 0), c + Vector3(0, 0.25, 0), "corpo_" + String(b.name))
	var help: Decal = null
	var marks := 0
	for n in cv.level.find_children("Strisciata*", "Decal", true, false):
		marks += 1
	var hl := cv.level.find_children("ScrittaHelp", "Decal", true, false)
	if not hl.is_empty():
		help = hl[0]
	st.check("storia (FQ): HELP nel sangue e strisciate sulle pareti (%d)" % marks, help != null and marks >= 3)
	if help != null:
		var p := help.global_position
		var nrm := help.global_transform.basis.y.normalized()
		print("FQ HELP ", p, " normale ", nrm)
		await look(st, pl, p + nrm * 2.8 - Vector3(0, 1.45, 0), p, "help")
		await look(st, pl, p + nrm * 3.5 + nrm.cross(Vector3.UP) * 3.0 - Vector3(0, 1.45, 0), p, "help_largo")
	for n in cv.level.find_children("Strisciata2", "Decal", true, false):
		var p2: Vector3 = (n as Decal).global_position
		await look(st, pl, p2 + (n as Decal).global_transform.basis.y * 2.2 - Vector3(0, 1.0, 0), p2, "strisciata_lab2")
	var wc := cv.level.find_children("Bagni", "Node3D", true, false)
	if not wc.is_empty():
		var bt := wc[0] as Node3D
		var c: Vector3 = (cv.room_pts["bagni"] as Array)[1]
		await look(st, pl, bt.to_global(c + Vector3(2.2, 0, 0)), bt.to_global(c + Vector3(-2.0, 0.9, -2.0)), "bagno_nord")
		await look(st, pl, bt.to_global(c + Vector3(2.2, 0, -0.4)), bt.to_global(c + Vector3(-2.0, 0.9, 2.0)), "bagno_sud")
		await look(st, pl, bt.to_global(c + Vector3(-0.4, 0, 0)), bt.to_global(c + Vector3(-3.0, 0.9, -0.6)), "bagno_docce")
		hud(st, false)
		await look(st, pl, bt.to_global(c + Vector3(1.0, 0, -0.3)), bt.to_global(c + Vector3(-0.7, 0.1, -1.9)), "bagno_dett_nord")
		await look(st, pl, bt.to_global(c + Vector3(0.9, 0, -0.9)), bt.to_global(c + Vector3(-0.6, 0.0, 0.9)), "bagno_dett_sud")
		hud(st, true)
