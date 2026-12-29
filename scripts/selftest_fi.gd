extends RefCounted
## Cariche di salute in piu' nella base e nel tunnel. Da solo: DAX_ONLY_FI=1 ... -- --selftest
## Controlla: tutte presenti, pavimento sotto, niente compenetrazioni, raccoglibili, non ricompaiono dopo la ripresa. FI_SHOTS=cartella: foto al buio.

const ExtraHealth := preload("res://scripts/world/extra_health.gd")
const HudPaintKeys := preload("res://scripts/ui/hud_paint.gd")

static func run(st: Node, lv: Node3D, cv: Convoy, pl: Node3D) -> void:
	var tree := st.get_tree()
	if OS.get_environment("FI_GEN") != "":      # solo tessera del generatore
		await gen_card(st, lv, pl, OS.get_environment("FI_GEN"))
		return
	if OS.get_environment("FI_ARCADE") != "":      # solo sala giochi: foto e prove delle SMG
		await arcade_shots(st, cv, pl, OS.get_environment("FI_ARCADE"))
		await preload("res://scripts/selftest_smg.gd").run(st, pl)
		return
	var all := tree.get_nodes_in_group("extra_health")
	if st.main.level_n == 0:      # campo base
		st.check("salute (FI): la carica nuova al campo base c'e'", all.size() == 1)
		for n in all:
			var cp: Vector3 = (n as Node3D).global_position
			var box := BoxShape3D.new()
			box.size = Vector3(0.42, 0.3, 0.42)
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = box
			sq.transform = Transform3D(Basis.IDENTITY, cp)
			var near := tree.get_nodes_in_group("pickups").filter(func(o): return o != n and (o as Node3D).global_position.distance_to(cp) < 1.0)
			var hits := lv.get_world_3d().direct_space_state.intersect_shape(sq, 4).filter(func(h): return not (h["collider"] is CharacterBody3D))
			print("FI campo pos=", cp.snappedf(0.01), " urti=", hits.map(func(h): return str((h["collider"] as Node).name)), " vicini=", near.size())
			st.check("salute (FI) campo: niente compenetrazioni", hits.is_empty() and near.is_empty())
		if OS.get_environment("FI_SHOTS") != "":
			await _shots(st, pl, all, OS.get_environment("FI_SHOTS"))
		return
	var want := ExtraHealth.TUBE_SPOTS.size() + ExtraHealth.CONVOY_SPOTS.size()
	# nel giro completo le prove precedenti possono averne raccolte: si ripiazzano da zero
	for n in all:
		n.free()
	for spot in ExtraHealth.TUBE_SPOTS + ExtraHealth.CONVOY_SPOTS:
		GameState.flags.erase(spot[0])
	ExtraHealth.place(lv, cv)
	await tree.create_timer(0.3).timeout
	all = tree.get_nodes_in_group("extra_health")
	st.check("salute (FI): %d cariche nuove nel livello 1 su %d" % [all.size(), want], all.size() == want)
	var total := tree.get_nodes_in_group("pickups").filter(func(q): return (q as Pickup).kind == "health").size()
	print("FI cassette nel livello 1: ", total)
	var space := lv.get_world_3d().direct_space_state
	for n in all:
		var p := n as Pickup
		var c: Vector3 = p.global_position
		c.y = p.get_parent().to_global(Vector3(0, p.base_y, 0)).y if p.get_parent() == cv else c.y
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3(0, -1.2, 0), 1))
		var gap: float = c.y - (hit["position"] as Vector3).y if not hit.is_empty() else -1.0
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.42, 0.3, 0.42)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sh
		q.transform = Transform3D(Basis.IDENTITY, c)
		q.collision_mask = 1
		var inside := space.intersect_shape(q, 4).filter(func(h): return not (h["collider"] is CharacterBody3D))
		var walls := []
		for dir in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var w := space.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + dir * 4.0, 1))
			walls.append(snappedf(c.distance_to(w["position"]), 0.01) if not w.is_empty() else 9.0)
		print("FI %s pos=%s conv=%s pavimento=%.2f urti=%s pareti+x,-x,+z,-z=%s" % [p.save_id, str(c.snappedf(0.01)), str(cv.to_local(c).snappedf(0.01)), gap, str(inside.map(func(h): return str((h["collider"] as Node).name))), str(walls)])
		st.check("salute (FI) %s: pavimento sotto e niente compenetrazioni" % p.save_id, gap > 0.3 and gap < 0.65 and inside.is_empty())
	# sagoma del treno: mezza larghezza 1,32 m sull'asse z = -83,7, x da 7,5 in poi (nelle coordinate del convoglio); le cariche lungo il binario restano fuori anche col treno fermo o di passaggio
	for spot in ExtraHealth.CONVOY_SPOTS:
		var sp: Vector3 = spot[1]
		if absf(sp.z + 83.7) < 2.0 and sp.x > 7.0:
			st.check("salute (FI) %s: fuori dalla sagoma del treno" % spot[0], absf(sp.z + 83.7) - 0.15 > 1.32)
	if OS.get_environment("FI_SHOTS") != "":
		await _shots(st, pl, all, OS.get_environment("FI_SHOTS"))
	await _take(st, cv, pl)
	await gen_card(st, lv, pl, OS.get_environment("FI_SHOTS"))

static func _take(st: Node, cv: Convoy, pl: Node3D) -> void:
	var tree := st.get_tree()
	var god := GameState.god
	var hp := GameState.health
	var back: Vector3 = pl.global_position
	for n in tree.get_nodes_in_group("extra_health"):
		var p := n as Pickup
		var id := p.save_id
		GameState.health = GameState.MAX_HEALTH
		pl.teleport(p.global_position + Vector3(0, -0.4, 0), 0.0)
		for i in 6:
			await tree.physics_frame
		st.check("salute (FI) %s: a salute piena non si raccoglie e resta a terra" % id, is_instance_valid(p) and not p.taken and not GameState.flags.has(id))
		GameState.health = 40
		for i in 6:
			await tree.physics_frame
		st.check("salute (FI) %s: raccolta camminandoci sopra" % id, GameState.flags.has(id) and GameState.health == 40 + ExtraHealth.AMOUNT)
	# salvataggio e ripresa: il livello si ricostruisce, le prese non ricompaiono; una non presa resta
	var gs := {}
	for k in SaveGame.GS_FIELDS:
		gs[k] = GameState.get(k)
	gs["flags"] = GameState.flags.duplicate()
	var d: Dictionary = SaveGame._unwrap(SaveGame._wrap({"gs": gs}))
	GameState.flags.clear()
	SaveGame.apply_gs(d["gs"])
	var id0 := String(ExtraHealth.CONVOY_SPOTS[0][0])
	var again := ExtraHealth._make(id0)
	var fresh := ExtraHealth._make("hp_mai_presa")
	cv.add_child(again)
	cv.add_child(fresh)
	for i in 4:
		await tree.process_frame
	st.check("salute (FI): dopo la ripresa la carica presa non ricompare, quella non presa resta", not is_instance_valid(again) and is_instance_valid(fresh))
	if is_instance_valid(fresh):
		fresh.queue_free()
	GameState.flags.erase("hp_mai_presa")
	GameState.health = hp
	GameState.god = god
	pl.teleport(back, 0.0)

## tessera del generatore (la "chiave del generatore"): segnalata, visibile, confermata, ripresa
static func gen_card(st: Node, lv: Node3D, pl: Node3D, dir: String) -> void:
	var tree := st.get_tree()
	var card := lv.find_child("TesseraGeneratore", false, false) as Pickup
	if card == null or card.is_queued_for_deletion():      # Nel giro completo una prova precedente l'ha gia' raccolta; la si rimette con lo stesso codice del livello
		if card != null:
			card.name = "TesseraPresa"
		lv._spawn_pickup("card", lv.A, 36.2, -2.3, 1, 1.05)
		card = lv.get_child(lv.get_child_count() - 1) as Pickup
		lv._card_beacon(card)
		await tree.process_frame
	st.check("generatore (FI): tessera presente con faro lampeggiante", card != null and card.kind == "card" and card.has_node("Faro"))
	if card == null:
		return
	st.check("generatore (FI): sesta chiave nel pannello, dentro il riquadro", GameState.KEY_DEFS[0][0] == "generator" and HudPaintKeys.key_rect(GameState.KEY_DEFS.size() - 1).end.x <= 276.0)
	var heard: Array = []
	var cb := func(t: String): heard.append(t)
	GameState.message.connect(cb)
	var keep := {"card": GameState.has_card, "gen": GameState.generator_on, "keys": GameState.keys.duplicate(), "flags": GameState.flags.duplicate(), "hp": GameState.health}
	var back: Vector3 = pl.global_position
	GameState.has_card = false
	GameState.generator_on = false
	GameState.keys.erase("generator")
	GameState.flags.erase("gencard_seen")
	GameState.flags.erase("gencard_miss")
	Objectives.leads.erase("gencard")
	var base := card.global_position
	# vista da circa 11 m, a torcia spenta
	var from: Vector3 = lv.A.floor_point(36.2 - 11.0, 0.0, 0.1)
	var torch := GameState.torch_on
	GameState.torch_on = false
	GameState.changed.emit()
	var d := base - from
	pl.teleport(from, atan2(-d.x, -d.z))
	pl.pitch = -0.05
	await tree.create_timer(2.5).timeout
	st.check("generatore (FI): avvicinandosi Moschito segnala la tessera e il Diario ha la pista", Objectives.leads.has("gencard") and GameState.flags.has("gencard_seen") and heard.any(func(t): return String(t).begins_with("Moschito: that flashing amber")))
	if dir != "":
		await RenderingServer.frame_post_draw
		st.get_viewport().get_texture().get_image().save_png("%s/gen_tessera.png" % dir)
	GameState.torch_on = torch
	GameState.changed.emit()
	heard.clear()
	var g: Vector3 = lv.gen_pos
	pl.teleport(lv.A.floor_point(162.0, 2.0, 0.1), 0.0)
	await tree.create_timer(1.5).timeout
	st.check("generatore (FI): arrivando al generatore senza tessera Moschito dice dove cercarla (%.1f m)" % pl.global_position.distance_to(g), GameState.flags.has("gencard_miss") and heard.any(func(t): return String(t).find("back up the gallery") >= 0))
	heard.clear()
	pl.teleport(card.global_position + Vector3(0, -0.9, 0), 0.0)
	await tree.create_timer(0.6).timeout
	st.check("generatore (FI): presa la tessera, conferma a schermo e casella accesa nel pannello", GameState.has_card and str(GameState.keys.get("generator", "")) == "found" and heard.any(func(t): return String(t).begins_with("Generator service card taken")))
	if dir != "":
		await RenderingServer.frame_post_draw
		st.get_viewport().get_texture().get_image().save_png("%s/gen_presa.png" % dir)
	# ripresa da un salvataggio, anche di quelli vecchi senza la voce tra le chiavi
	var gs := {}
	for k in SaveGame.GS_FIELDS:
		gs[k] = GameState.get(k)
	gs["keys"] = {}
	gs["flags"] = GameState.flags.duplicate()
	var d2: Dictionary = SaveGame._unwrap(SaveGame._wrap({"gs": gs}))
	GameState.keys.clear()
	SaveGame.apply_gs(d2["gs"])
	st.check("generatore (FI): dopo la ripresa la tessera resta tra le chiavi", GameState.has_card and str(GameState.keys.get("generator", "")) == "found" and GameState.flags.has("gencard_seen"))
	GameState.message.disconnect(cb)
	GameState.has_card = keep["card"]
	GameState.generator_on = keep["gen"]
	GameState.keys = keep["keys"]
	GameState.flags = keep["flags"]
	GameState.health = keep["hp"]
	GameState.changed.emit()
	pl.teleport(back, 0.0)

## foto della sala giochi: dalla porta d'ingresso e davanti al tavolo delle SMG
static func arcade_shots(st: Node, cv: Convoy, pl: Node3D, dir: String) -> void:
	var tree := st.get_tree()
	var gun := cv.find_child("ValigettaSMG", true, false) as Node3D
	for def in [["arcade_ingresso", "arcade", -0.12], ["arcade_tavolo", "smg_case", -0.55]]:
		var rp: Array = cv.room_pts[def[1]]
		var eye: Vector3 = (rp[0] as Node3D).to_global(rp[1])
		var d := gun.global_position - eye
		pl.teleport(eye, atan2(-d.x, -d.z))
		pl.pitch = def[2]
		await tree.create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		st.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, def[0]])
		for nm in ["FarettoSMG", "LuceValigetta"]:
			var l := cv.find_child(nm, true, false) as Light3D
			st.check("SMG (FI): %s acceso anche senza corrente" % nm, l != null and l.is_visible_in_tree())
		var torch := GameState.torch_on
		GameState.torch_on = true
		GameState.changed.emit()
		await tree.create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		st.get_viewport().get_texture().get_image().save_png("%s/%s_torcia.png" % [dir, def[0]])
		GameState.torch_on = torch
		GameState.changed.emit()

## foto a torcia spenta, da circa 4 m
static func _shots(st: Node, pl: Node3D, all: Array, dir: String) -> void:
	var tree := st.get_tree()
	var torch := GameState.torch_on
	GameState.torch_on = false
	GameState.changed.emit()
	var space: PhysicsDirectSpaceState3D = (pl as Node3D).get_world_3d().direct_space_state
	for n in all:
		var p := n as Pickup
		var c := p.global_position
		var best := Vector3.RIGHT
		var far := 0.0
		for k in 16:
			var a := TAU * k / 16.0
			var v := Vector3(cos(a), 0, sin(a))
			var w := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.4, 0), c + Vector3(0, 0.4, 0) + v * 4.0, 1))
			var dist: float = 4.0 if w.is_empty() else (w["position"] as Vector3).distance_to(c)
			if dist > far:
				far = dist
				best = v
		var eye := c + best * minf(far - 0.4, 3.0)
		eye.y = c.y - 0.4
		var d := c - eye
		pl.teleport(eye, atan2(-d.x, -d.z))
		pl.pitch = -0.3
		await tree.create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		st.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, p.save_id])
		GameState.health = GameState.MAX_HEALTH
	GameState.torch_on = torch
	GameState.changed.emit()
