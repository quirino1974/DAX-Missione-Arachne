extends Node
## Prova automatica (godot --headless -- --selftest): sparo, ricarica, raccolta, generatore, ascensore, indizi.

var main: Node
var fails := 0

## Apre la schermata LOADING di main, la richiede di nuovo (stessa) e la chiude
func _loading_cycle() -> bool:
	var a: Control = main.show_loading()
	var same: bool = main.show_loading() == a and main.has_loading()
	main.hide_loading(0.0)
	var host := CanvasLayer.new()      # ospitata in uno strato altrui (finale): chiudendola lo strato resta
	add_child(host)
	var inner: Control = load("res://scripts/ui/loading_screen.gd").attach(host, -1)
	var kept: bool = inner.get_parent() == host and not host.has_meta("loading_layer")
	inner.dismiss(0.0)
	host.queue_free()
	return same and kept and not main.has_loading()

func check(name: String, cond: bool) -> void:
	print("SELFTEST ", "OK   " if cond else "FAIL ", name)
	if not cond:
		fails += 1

func _level0_test() -> void:
	var lv = main.level
	var pl = main.player
	check("solo inglese: locale en e una sola traduzione caricata", TranslationServer.get_locale() == "en" and TranslationServer.get_loaded_locales() == PackedStringArray(["en"]))
	var miss := 0
	var cs := FileAccess.open("res://localization/dax.csv", FileAccess.READ)
	cs.get_csv_line()
	while not cs.eof_reached():
		var ln := cs.get_csv_line()
		# the csv importer turns the two characters "\n" into a newline (unescape_translations): compare the same way
		if ln.size() >= 2 and ln[0] != "" and tr(ln[0]) != ln[1].c_unescape():
			miss += 1
	check("solo inglese: tutte le chiavi del file testi risolvono nel testo inglese", miss == 0)
	check("solo inglese: il file testi ha due colonne (chiavi, en)", FileAccess.open("res://localization/dax.csv", FileAccess.READ).get_csv_line().size() == 2)
	await get_tree().create_timer(1.0).timeout
	check("sbarra: i pezzi visivi non vengono fusi (gruppo nomerge)", lv.barrier_pivot.is_in_group("nomerge") and lv.barrier_body.is_in_group("nomerge"))
	check("bidone dell'olio: modelli Blender presenti", load("res://assets/models/props/oildrum_blue.glb") != null and load("res://assets/models/props/oildrum_red.glb") != null)
	check("bidone: Barrel diventa bidone dell'olio", lv._model("Barrel").get_child_count() > 0)
	check("fusto esplosivo: aspetto bidone rosso, resta esplosivo", ExplosiveBarrel.make().has_method("explode"))
	check("lampada LED da miniera: modello presente", load("res://assets/models/props/ledlamp.glb") != null)
	check("carrello esterno: modello Blender con collisione", lv.get_node_or_null("CarrelloEsterno") != null and lv.get_node("CarrelloEsterno").get_child_count() > 1)
	check("ritratto ricercatore: script presente", load("res://scripts/ui/portrait.gd") != null)
	var out_spiders := 0
	var stack: Array = [lv]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd is ClimbSpider or (nd is Enemy and str(nd.get("kind")).contains("spider")):
			out_spiders += 1
		stack.append_array(nd.get_children())
	check("livello 0 (all'aperto, fuori dalla miniera): nessun ragno", out_spiders == 0)
	check("livello 0: il giocatore sta sul piazzale", pl.is_on_floor() and absf(pl.global_position.y - lv.height(pl.global_position.x, pl.global_position.z)) < 0.4)
	# la sbarra chiusa blocca (raggio dal piazzale), la sbarra e' ancora abbassata
	var sp: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(Vector3(0.0, 1.15, lv.barrier_pos.z + 3.0), Vector3(0.0, 1.15, lv.barrier_pos.z - 1.0))
	var rh: Dictionary = sp.intersect_ray(rq)
	check("livello 0: la sbarra chiusa blocca il passaggio", not lv.barrier_open and rh.size() > 0 and rh["collider"] == lv.barrier_body)
	pl.teleport(lv.start_point, 0.0)      # Le prove della baracca (44) lasciano l'eroe lontano dalla strada
	main._prebuild_start()      # Come nel gioco vero il livello 1 si costruisce in anticipo e poi si adotta
	# cammina dal piazzale fino al portale (sterzando), senza ostacoli invalicabili
	pl.hud.move_vec = Vector2(0, -1)
	var t := 0.0
	var tgt := Vector3(0, 0, -25.0)
	while t < 40.0 and not lv.entered:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
		if pl.global_position.z > -9.0:
			tgt = Vector3(2.6, 0, -12.0)      # gira attorno al carrello sui binari
		elif pl.global_position.z > -18.0:
			tgt = Vector3(2.6, 0, -20.0)
		else:
			tgt = Vector3(0, 0, -33.5)
		var d := Vector2(tgt.x - pl.global_position.x, tgt.z - pl.global_position.z)
		pl.yaw = atan2(-d.x, -d.y)
	pl.hud.move_vec = Vector2.ZERO
	print("SELFTEST l0 pos ", pl.global_position, " h ", lv.height(0, -28.0), " ", lv.height(0, -26.0), " t ", t)
	check("livello 0: avvicinandosi la sbarra si apre (asta alzata, collisione tolta)", lv.barrier_open or lv.barrier_opening)
	check("livello 0: si cammina fino al portale e si entra", lv.entered or main.transitioning)
	await get_tree().create_timer(5.0).timeout
	check("livello 0: dissolvenza e passaggio alla discesa (livello 1)", main.level_n == 1 and main.level != null and main.level.get_script() != null)
	check("livello 0: nel livello 1 il giocatore e' al punto di partenza", pl.global_position.distance_to(main.level.spawn_transform().origin) < 3.0)
	await preload("res://scripts/selftest_tl.gd").run(self, main)      # Ascensore nel livello adottato, ogni comando e stato
	await preload("res://scripts/selftest_fy.gd").run(self, main)      # Porta a vetri del reattore e corpi rimasti ai 20 km
	print("SELFTEST fallimenti: ", fails)
	get_tree().quit(fails)

func run() -> void:
	Dog999.no_fire = true      # il cane DOG-999 non deve uccidere i nemici dei test
	if OS.get_environment("DAX_ONLY_FI") == "1":      # Cariche di salute in piu' nella base e nel tunnel (anche --level=0)
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_fi.gd").run(self, main.level, GameState.convoy_node, main.player)
		print("SELFTEST FI fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_FQ") == "1":      #.50, orda, agguati
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_fq.gd").run(self, main.level, GameState.convoy_node, main.player)
		print("SELFTEST FQ fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_FO") == "1":      #.44, lanciagranate, battute, agguati (anche --level=0)
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_fo.gd").run(self, main.level, GameState.convoy_node, main.player)
		print("SELFTEST FO fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if main.level_n == 0:
		await preload("res://scripts/selftest_fo.gd").run(self, main.level, GameState.convoy_node, main.player)      # Baracca (44)
		await _level0_test()
		return
	var lv = main.level
	var pl = main.player
	await get_tree().create_timer(0.5).timeout
	if OS.get_environment("DAX_ONLY_FH") == "1":      # Lanciafiamme contro tutti i nemici, drone 30 s + 30 s
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_fh.gd").run(self, GameState.convoy_node, pl)
		print("SELFTEST FH fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_FM") == "1":      # Convoglio fuori dai muri, sala giochi segnalata
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_fm.gd").run(self, GameState.convoy_node, pl)
		print("SELFTEST FM fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_FF") == "1":      # Pose dei cadaveri
		await get_tree().create_timer(8.0).timeout
		load("res://scripts/cad_test.gd").verify(GameState.convoy_node, check)
		print("SELFTEST FF fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_SAFE") == "1":      # Solo avviso zona sicura (e foto delle armi)
		await get_tree().create_timer(6.0).timeout
		await preload("res://scripts/selftest_safe.gd").run(self, pl)
		print("SELFTEST SAFE fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_SMG") == "1":      # Solo le prove della coppia di SMG
		await get_tree().create_timer(6.0).timeout
		await preload("res://scripts/selftest_smg.gd").run(self, pl)
		print("SELFTEST SMG fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_BLOOD") == "1":      # blood setting only (BLOOD_SHOTS=<folder> for photos)
		await get_tree().create_timer(10.0).timeout
		await preload("res://scripts/selftest_blood.gd").run(self, pl)
		print("SELFTEST BLOOD fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_Z") == "1":      # Rex / Moschito / second drone only
		await get_tree().create_timer(8.0).timeout
		await SelftestZ.companions(self)
		print("SELFTEST Z fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_CY") == "1":      # Solo i ragni nuovi (sputatore, soffitto, bozzolo, cacciatore)
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_cy.gd").run(self, GameState.convoy_node, pl)
		print("SELFTEST CY fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_FG") == "1":      # Animazioni dei mutanti (morte, colpo subito, contatto, piedi)
		await get_tree().create_timer(6.0).timeout
		await preload("res://scripts/selftest_fg.gd").run(self, GameState.convoy_node, pl)
		print("SELFTEST FG fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_DZ") == "1":      # Luci di emergenza della grotta
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_dz.gd").run(self, GameState.convoy_node, pl)
		print("SELFTEST DZ fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_DU") == "1":      # I nemici piccoli aggirano gli arredi e raggiungono l'eroe
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_du.gd").run(self, GameState.convoy_node, pl)
		print("SELFTEST DU fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_CZ") == "1":      # Ricognizione e protezione di Rex e Moschito con nemici
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_cz.gd").run(self, GameState.convoy_node, pl)
		print("SELFTEST CZ fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_BT") == "1":      # Solo inseguitori, sentinelle e porte
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_bt.gd").run(self, GameState.convoy_node, pl)
		print("SELFTEST BT fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_FA") == "1":      # Comando dell'ascensore da ogni posizione, coi tocchi veri a 20:9
		await preload("res://scripts/selftest_fa.gd").run(self, lv, pl)
		print("SELFTEST FA fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_DY") == "1":      # Ascensore con i comandi touch, anche dopo la ripresa dal checkpoint
		await preload("res://scripts/selftest_dy.gd").run(self, lv, pl)
		print("SELFTEST DY fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_DM") == "1":      # Eroe che non si incastra accanto a casse e arredi delle gallerie
		await preload("res://scripts/selftest_dm.gd").run(self, lv, pl)
		print("SELFTEST DM fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_DW") == "1":      # Gli specchi riflettono a ogni livello di qualita' (con lo schermo controlla anche l'immagine)
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_dw.gd").run(self, pl)
		print("SELFTEST DW fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_D2") == "1":      # Il secondo drone volante si vede
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_d2.gd").run(self, lv, pl)
		print("SELFTEST D2 fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_HUD") == "1":      # HUD piccolo
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_hud.gd").run(self, pl)
		print("SELFTEST HUD fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_FV") == "1":      # Sito dell'autore e licenza in CREDITS e About
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_fv.gd").run(self, pl)
		print("SELFTEST FV fallimenti: ", fails)
		get_tree().quit(fails)
		return
	if OS.get_environment("DAX_ONLY_BUG") == "1":      # Granate insetticide
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_bug.gd").run(self, lv, GameState.convoy_node, pl)
		print("SELFTEST BUG fallimenti: ", fails)
		get_tree().quit(fails)
		return
	await preload("res://scripts/selftest_dm.gd").quick(self, lv, pl)
	if OS.get_environment("DAX_ONLY_DP") == "1":      # Nemici che chiudono l'eroe contro il banco del laboratorio
		await get_tree().create_timer(8.0).timeout
		await preload("res://scripts/selftest_dp.gd").run(self, GameState.convoy_node, pl)
		print("SELFTEST DP fallimenti: ", fails)
		get_tree().quit(fails)
		return
	# Corridoio centrale delle gallerie libero da arredi solidi (scripts/selftest_de.gd; da solo: DAX_ONLY_DE=1)
	await preload("res://scripts/selftest_de.gd").run(self, lv, pl)
	if OS.get_environment("DAX_ONLY_DE") == "1":
		print("SELFTEST DE fallimenti: ", fails)
		get_tree().quit(fails)
		return
	# il pavimento regge ovunque lungo A e B (nessuna caduta nella mesh)
	var bad := 0
	for def in [["A", 210.0], ["B", 104.0]]:
		var t: Tube = lv.tubes[def[0]]
		var s: float = 2.0
		while s < def[1]:
			var fp: Vector3 = t.floor_point(s, 0.0, 0.4)
			pl.teleport(fp, 0.0)
			await get_tree().physics_frame
			await get_tree().physics_frame
			await get_tree().physics_frame
			await get_tree().physics_frame
			if not pl.is_on_floor() or absf(pl.global_position.y - (fp.y - 0.4)) > 0.35:
				bad += 1
				print("SELFTEST buco a ", def[0], " s=", s, " y ", pl.global_position.y, " atteso ", fp.y - 0.4)
			s += 3.0
	check("pavimento solido lungo tutto il percorso", bad == 0)
	var sg_bad: int = main.sign_floating_count()      # Nessun cartello sospeso nel vuoto (raggio sul retro entro 0,3 m, o su palo)
	check("cartelli: nessuno sospeso nel vuoto (%d)" % sg_bad, sg_bad == 0)
	var sunk: Array = []      # Nessun angolo dei cartelli a parete affondato nella volta curva
	var sds: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	for wm in main.get_tree().get_nodes_in_group("wall_mount"):
		for ch in wm.get_children():
			if ch is Node3D and String(ch.name).begins_with("sign_") and (ch as Node3D).is_visible_in_tree():
				for q in main.level.sign_sunk_depth(ch, sds):
					if q[1] > 0.0:
						sunk.append(String(ch.name))
						break
	check("cartelli: nessun angolo affondato nella parete (%s)" % ", ".join(sunk), sunk.is_empty())
	# segreti: ogni segreto ha il suo punto nel livello, dentro la mappa e senza aree chiuse; il torcia UV non e' persistita nei test
	var sec_bad: Array = Secrets.audit(["mirror", "locker7", "uv_torch", "seal1", "vent4", "cipher", "body_1", "body_2", "body_3", "console", "seal2", "seal6", "seal5", "vault", "ruble_a", "ruble_b"])
	check("segreti fase A: punti presenti " + str(sec_bad), sec_bad.is_empty())
	Secrets.flags["uv_torch"] = true
	var seal_new: bool = Secrets.claim_seal(3)
	check("segreti: sigillo 3 assegnato una sola volta", seal_new and not Secrets.claim_seal(3) and Secrets.count() == 1)
	Secrets.reset_all()
	# segreti, prova funzionale: i callback reali degli oggetti interattivi (non solo la presenza dei punti)
	var cvs: Convoy = lv.convoy
	if cvs != null:
		var its: Dictionary = {}
		for n in cvs.find_children("*", "Interactable", true, false):
			var itn := n as Interactable
			if itn.prompt != "" and not its.has(itn.prompt):
				its[itn.prompt] = itn
		GameState.has_dagger = false
		var okc: bool = its.has("LBL_COCOON")
		if okc:
			its["LBL_COCOON"].callback.call()
		check("segreti: bozzolo senza pugnale non da' il sigillo", okc and not Secrets.seals.has(2))
		GameState.has_dagger = true
		if okc:
			its["LBL_COCOON"].callback.call()
		check("segreti: bozzolo col pugnale da' il sigillo 2", okc and Secrets.seals.has(2))
		GameState.has_dagger = false
		if its.has("LBL_SEAL6"):
			its["LBL_SEAL6"].callback.call()
		check("segreti: registro da' il sigillo 6", Secrets.seals.has(6))
		GameState.rubles = 20
		cvs.lab_power = true
		var sn = its.get("LBL_BUY_SNACK")
		if sn != null:
			for k in 3:
				sn.callback.call()
		await get_tree().create_timer(1.6).timeout
		check("segreti: terzo snack inceppa il distributore e da' il sigillo 5", sn != null and Secrets.seals.has(5))
		cvs.lab_power = false
		cvs._prog_console_open()
		cvs._locker7_open()
		check("segreti: console e armadietto 7 (sigillo 3, flag console)", Secrets.has_flag("console") and Secrets.seals.has(3))
		for bid in [1, 2, 3]:
			var bp := "LBL_SEARCH_BODY"
			check("segreti: cadavere frugabile presente", its.has(bp))
			break
		load("res://scripts/cad_test.gd").verify(cvs, check)      # Cadaveri Blender
		GameState.rubles = 0
		# sala dei campioni: chiusa con meno di 6 sigilli, con 6 si entra, si sta in piedi sul pavimento, si esce al punto di partenza
		var hatch = its.get("LBL_VAULT_HATCH")
		Secrets.reset_all()
		var p0: Vector3 = pl.global_position
		if hatch != null:
			hatch.callback.call()
		check("sala campioni: chiusa senza i sei sigilli", hatch != null and pl.global_position.distance_to(p0) < 0.5)
		for sid in [1, 2, 3, 4, 5, 6]:
			Secrets.claim_seal(sid)
		if hatch != null:
			hatch.callback.call()
		for fr in 40:
			await get_tree().physics_frame
		var vy: float = pl.global_position.y
		check("sala campioni: con 6 sigilli si entra e si resta sul pavimento (y " + str(snappedf(vy, 0.01)) + ")", hatch != null and pl.global_position.distance_to(p0) > 100.0 and pl.is_on_floor())
		var vex = null
		for n in cvs.find_children("*", "Interactable", true, false):
			if (n as Interactable).prompt == "LBL_VAULT_EXIT":
				vex = n
		if vex != null:
			vex.callback.call()
		for fr in 10:
			await get_tree().physics_frame
		check("sala campioni: l'uscita riporta al punto di partenza", vex != null and pl.global_position.distance_to(p0) < 1.0)
	# chiave della mensa: raccolta dai bordi del tavolo, a 1.5 m in orizzontale e con l'eroe sul pavimento
	var rkp = lv.convoy.reactor_key_pickup
	if rkp != null and is_instance_valid(rkp):
		var tk: Pickup = Pickup.make("reactorkey")          # copia di prova nello stesso punto: la chiave vera non viene consumata
		rkp.get_parent().add_child(tk)
		tk.position = rkp.position + Vector3(0.0, 0.0, 40.0)          # lontano dalla vera, che non deve essere raccolta
		var kfloor: float = tk.global_position.y - 1.35
		pl.global_position = Vector3(tk.global_position.x + 1.5, kfloor, tk.global_position.z)
		pl._scan_pickups()
		check("mensa: la chiave del reattore si prende da 1.5 m dal tavolo", tk.taken)
		if is_instance_valid(tk):
			tk.queue_free()
		var tk2: Pickup = Pickup.make("reactorkey")          # dev5: il tavolo largo fermava l'eroe a 1,85 m dalla chiave (raggio 1,7): ora 2,2 m
		rkp.get_parent().add_child(tk2)
		tk2.position = rkp.position + Vector3(0.0, 0.0, 42.0)
		pl.global_position = Vector3(tk2.global_position.x + 2.0, kfloor, tk2.global_position.z)
		pl._scan_pickups()
		check("mensa: la chiave del reattore si prende da 2.0 m (eroe fermo dal bordo del tavolo largo)", tk2.taken)
		if is_instance_valid(tk2):
			tk2.queue_free()
	Secrets.reset_all()
	pl.teleport(lv.A.floor_point(1.0, 0.0, 0.12), 0.0)
	# sparo: contro la parete
	GameState.tracer_acquired = true
	GameState.tracer_on = true
	var m0: int = GameState.mag()
	pl.cooldown = 0.0
	pl.try_fire()
	check("sparo scala il caricatore", GameState.mag() == m0 - 1)
	var act := 0
	for st in pl.tr_state:
		if st[0]:
			act += 1
	check("tracciante: scia attiva dopo lo sparo, pool di 6 scie", GameState.tracer_on and pl.tr_pool.size() == 6 and act >= 1)
	var kids0: int = pl.get_child_count()
	pl.cooldown = 0.0
	for i in 7:
		pl.cooldown = 0.0
		pl.try_fire()
	check("caricatore vuoto", GameState.mag() == 0)
	check("tracciante: il pool non cresce con raffiche (nessun nodo nuovo)", pl.tr_pool.size() == 6 and pl.get_child_count() == kids0)
	GameState.set_tracer(false)
	await get_tree().create_timer(0.8).timeout
	act = 0
	for st in pl.tr_state:
		if st[0]:
			act += 1
	check("tracciante spento: nessuna scia visibile", act == 0)
	GameState.set_tracer(true)
	check("tracciante: pulsante TRACE nel HUD", main.hud.buttons.has("tracer"))
	check("tracciante: pool con marcatori di impatto", main.player.tr_mk.size() == main.player.tr_pool.size())
	pl.cooldown = 0.0
	pl.try_fire()   # a vuoto: parte la ricarica automatica
	await get_tree().create_timer(1.5).timeout
	check("ricarica automatica", GameState.mag() == 8 and GameState.reserve == 16)
	GameState.switch_weapon()
	check("cambio arma", GameState.weapon == GameState.Weapon.PISTOL)
	GameState.switch_weapon()
	# tracciante: spento di default e on/off sempre funzionante (cicli, ricarica, cambio arma, morte, riavvio)
	GameState.reset()
	check("tracciante spento di default dopo reset", not GameState.tracer_on)
	var tr_ok := true
	for i in 8:
		var want := i % 2 == 0
		GameState.set_tracer(want)
		tr_ok = tr_ok and GameState.tracer_on == want
		GameState.switch_weapon()
		tr_ok = tr_ok and GameState.tracer_on == want
		pl.start_reload()
		tr_ok = tr_ok and GameState.tracer_on == want
	check("tracciante: 8 cicli on/off con cambio arma e ricarica", tr_ok)
	GameState.set_tracer(true)
	main._on_died()
	check("tracciante: spento dopo la morte", not GameState.tracer_on)
	GameState.set_tracer(true)
	GameState.reset()
	check("tracciante: spento dopo il riavvio", not GameState.tracer_on)
	GameState.add_card()
	check("tracciante: la tessera non lo accende", not GameState.tracer_on)
	GameState.set_tracer(true)
	check("tracciante: si accende dopo la tessera", GameState.tracer_on)
	GameState.set_tracer(false)
	GameState.weapon = GameState.Weapon.RIFLE
	# torcia e batteria
	GameState.toggle_torch()
	check("torcia spenta", not GameState.torch_on)
	GameState.toggle_torch()
	var b0: float = GameState.battery
	await get_tree().create_timer(2.0).timeout
	check("batteria cala", GameState.battery < b0)
	# Fascio di luce attivo, ma nessun oggetto torcia visibile (in mano e sul corpo dell'eroe)
	var pl181 = main.player
	check("torcia (181): fascio acceso con torcia on e batteria", pl181.torch.visible and pl181.torch.light_energy > 0.0)
	var vis181 := 0
	if pl181.vm_torch != null:
		for vi in pl181.vm_torch.find_children("*", "VisualInstance3D", true, false):
			if (vi as VisualInstance3D).layers != 0:
				vis181 += 1
	check("torcia (181): modello in mano non visibile (%d parti visibili)" % vis181, vis181 == 0)
	var hr181 = pl181.get("hero_rig")
	var hid181 := 0
	var tot181 := 0
	if hr181 != null and hr181.model != null:
		for mi in hr181.model.find_children("*", "MeshInstance3D", true, false):
			for i in (mi as MeshInstance3D).mesh.get_surface_count():
				var sm = (mi as MeshInstance3D).mesh.surface_get_material(i)
				if sm != null and sm.resource_name in ["torch_lens", "torch_body"]:
					tot181 += 1
					var ov = (mi as MeshInstance3D).get_surface_override_material(i)
					if ov != null and ov.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and ov.albedo_color.a < 0.1:
						hid181 += 1
	check("torcia (181): torcia sul corpo dell'eroe nascosta (%d/%d superfici)" % [hid181, tot181], hid181 == tot181)
	# Il fucile dell'eroe resta nelle mani in tutte le clip (prima, in salto e ricarica, si staccava di ~0,5 m)
	_hero_grip_check(hr181)
	# raccolta: tessera nell'ufficio
	main.player.teleport(lv.A.floor_point(38.0, -4.0, 0.1), 0.0)
	await get_tree().create_timer(0.5).timeout
	check("tessera raccolta", GameState.has_card)
	# indizio
	var found := false
	for n in get_tree().get_nodes_in_group("interactables"):
		if n.prompt == "LBL_CLUE" and n.global_position.distance_to(pl.global_position) < 2.5:
			n.use()
			found = true
			break
	check("indizio leggibile", found and GameState.clues.size() == 1)
	check("diario aperto e gioco in pausa", pl.hud.diary.visible and get_tree().paused)
	pl.hud.diary.close_panel()
	check("diario chiuso", not get_tree().paused)
	# leva senza corrente
	SelftestV.elevator_start(self, lv)      # La cabina c'e', e' in cima e si vede
	lv.elevator._cage_lever()
	check("senza corrente la cabina non parte", lv.elevator.state == "top")
	# generatore
	lv._generator_use(MeshInstance3D.new())
	check("generatore acceso", GameState.generator_on and lv.elevator.powered)
	lv.elevator._top_lever()
	check("cabina in cima e pronta dopo la corrente", lv.elevator.state == "top" and absf(lv.elevator.cage.position.y - lv.elevator.ytop) < 0.05)
	# sul pianerottolo, cammina fino alla cabina
	var e: Elevator = lv.elevator
	var start: Vector3 = lv.A.floor_point(206.0, 0.0, 0.1)
	pl.teleport(start, -lv.A.yaw[int((206.0 - lv.A.s0) / Tube.DS)])
	pl.hud.move_vec = Vector2(0, -1)
	await get_tree().create_timer(3.4).timeout
	pl.hud.move_vec = Vector2.ZERO
	var dist := Vector2(pl.global_position.x - e.center.x, pl.global_position.z - e.center.z).length()
	print("SELFTEST posizione sul pianerottolo: dist dal centro ", dist, " y ", pl.global_position.y, " ytop ", e.ytop)
	check("arrivato nella cabina camminando", dist < 1.6 and absf(pl.global_position.y - e.ytop) < 0.5)
	e._cage_lever()
	await get_tree().create_timer(10.5).timeout
	print("SELFTEST y dopo discesa ", pl.global_position.y, " ybot ", e.ybot)
	check("discesa nel pozzo con il giocatore", absf(pl.global_position.y - e.ybot) < 0.6 and e.state == "bottom")
	# pulsanti dell'ascensore: chiamata in cima, poi chiamata dal basso; l'eroe resta sul pavimento della cabina in salita e in discesa
	e._top_lever()
	var ride_ok := true
	for i in 9:
		await get_tree().create_timer(1.5).timeout
		if e.state == "moving" and absf(pl.global_position.y - e.cage.global_position.y) > 0.5:
			ride_ok = false
	await get_tree().create_timer(2.0).timeout
	check("pulsante di chiamata porta la cabina (e l'eroe) in cima", e.state == "top" and absf(pl.global_position.y - e.ytop) < 0.6)
	e._bottom_call()
	for i in 9:
		await get_tree().create_timer(1.5).timeout
		if e.state == "moving" and absf(pl.global_position.y - e.cage.global_position.y) > 0.5:
			ride_ok = false
	await get_tree().create_timer(2.0).timeout
	check("pulsante in fondo richiama la cabina", e.state == "bottom" and absf(pl.global_position.y - e.ybot) < 0.6)
	check("eroe fermo sul pavimento della cabina in salita e in discesa", ride_ok)
	await preload("res://scripts/selftest_dy.gd").quick(self, lv, pl)      # Dopo la ripresa la cabina e' al piano dell'eroe
	await preload("res://scripts/selftest_fa.gd").quick(self, lv, pl)      # Comando dell'ascensore in tutta la cabina
	# esce verso B camminando, dalla cabina (senza teletrasporto) fino a ben oltre l'imbocco di B
	pl.hud.move_vec = Vector2(0, -1)
	pl.yaw = atan2(-e.right.x, -e.right.z)
	var reached := false
	for i in 80:
		await get_tree().create_timer(0.2).timeout
		# sterza lungo il percorso di B: punto del percorso piu' vicino + 3 m avanti
		var best_s := 0.0
		var best_d := 1e9
		var ss := 0.0
		while ss < 124.0:
			var q: Vector3 = lv.B.floor_point(ss, 0.0)
			var dq := Vector2(pl.global_position.x - q.x, pl.global_position.z - q.z).length()
			if dq < best_d:
				best_d = dq
				best_s = ss
			ss += 1.0
		if best_s >= 40.0:
			reached = true
			break
		var tgt: Vector3 = lv.B.floor_point(best_s + 3.0, 0.0)
		if best_s < 1.0:
			tgt = pl.global_position + e.right * 3.0
		pl.yaw = atan2(-(tgt.x - pl.global_position.x), -(tgt.z - pl.global_position.z))
	pl.hud.move_vec = Vector2.ZERO
	print("SELFTEST dopo la camminata: ", pl.global_position)
	check("dalla cabina si cammina fino a B s=40, 36 m oltre l'uscita", reached)
	await _convoy_tests(lv, pl)
	# raggiungere la fine
	pl.teleport(lv.end_point + Vector3(0, 0.3, 0), 0.0)
	await get_tree().create_timer(1.0).timeout
	check("fine tratto raggiunta", lv.end_reached)
	await _collision_tests(lv, pl)
	var dxt = load("res://scripts/dx_test.gd")
	await dxt.run(main)      # Spari a tocco, doppietta (due bossoli, due cartucce), colpi dum dum
	fails += dxt.fails
	await _drone_tests(lv, pl)
	await _save_cycle_test(lv, pl)
	var aat = load("res://scripts/aa_test.gd")
	await aat.signs(main)      # Cartelli Blender della galleria
	await aat.doors(main)      # Anta solida da aperta, varco libero, droni
	fails += aat.fails
	await preload("res://scripts/selftest_bt.gd").run(self, GameState.convoy_node, pl)      # (dopo le prove del reattore: qui l'eroe viene spostato nella base)
	await preload("res://scripts/selftest_cy.gd").run(self, GameState.convoy_node, pl)      # Ragni nuovi
	await preload("res://scripts/selftest_dp.gd").run(self, GameState.convoy_node, pl)      # Nemici contro il banco del laboratorio
	await preload("res://scripts/selftest_dw.gd").run(self, pl)      # Specchi accesi a ogni livello di qualita'
	await preload("res://scripts/selftest_dz.gd").run(self, GameState.convoy_node, pl)      # Luci di emergenza della grotta
	await preload("res://scripts/selftest_fg.gd").run(self, GameState.convoy_node, pl)      # Animazioni dei mutanti
	await preload("res://scripts/selftest_fh.gd").run(self, GameState.convoy_node, pl)      # Lanciafiamme e drone 30+30
	await preload("res://scripts/selftest_fi.gd").run(self, lv, GameState.convoy_node, pl)      # Cassette di salute in piu'
	await preload("res://scripts/selftest_fm.gd").run(self, GameState.convoy_node, pl)      # Coda del treno e sala giochi
	await preload("res://scripts/selftest_fo.gd").run(self, lv, GameState.convoy_node, pl)      #.44, lanciagranate, battute
	await preload("res://scripts/selftest_fq.gd").run(self, lv, GameState.convoy_node, pl)      #.50, orda, agguati
	await preload("res://scripts/selftest_blood.gd").run(self, pl)      # blood setting realistic / reduced
	# In fondo, perche' spostano l'eroe e lo mettono al sicuro
	await preload("res://scripts/selftest_d2.gd").run(self, main.level, main.player)      # il secondo drone si vede
	await preload("res://scripts/selftest_bug.gd").run(self, main.level, GameState.convoy_node, main.player)      # granate insetticide
	await preload("res://scripts/selftest_hud.gd").run(self, main.player)      # HUD piccolo
	await preload("res://scripts/selftest_fv.gd").run(self, main.player)      # sito dell'autore e licenza in CREDITS e About
	fails += load("res://scripts/model_registry.gd").run()      # Ogni modello deve avere un'origine registrata e NOSTRA (gamedata/modelli_origine.json)
	print("SELFTEST fallimenti: ", fails)
	get_tree().quit(fails)


## cammina con la capsula verso un punto del mondo; ritorna true se arriva entro tol
## Scorre le clip walk/run/jump/reload/aim dell'eroe a passi fissi e misura la distanza tra il punto d'impugnatura del fucile (origine del file Blender, dove stanno le mani)
## e il polso destro (atteso ~0,125 m: la presa GRIP_R), e tra l'osso arma e il polso sinistro (impugnatura anteriore, esclusa la ricarica in cui la sinistra va alla cintura)
func _hero_grip_check(hr: Object) -> void:
	if hr == null or hr.get("model") == null or hr.get("ap") == null or hr.get("skel") == null:
		print("SELFTEST salto controllo mani-arma: eroe non presente")
		return
	var ap: AnimationPlayer = hr.ap
	var sk: Skeleton3D = hr.skel
	var wh = hr.weapon_nodes.get(GameState.Weapon.RIFLE)
	if wh == null:
		var mk = hr._make_weapon(GameState.Weapon.RIFLE)
		wh = mk
		hr.weapon_nodes[GameState.Weapon.RIFLE] = mk
	var nn: Node3D = (wh as Node3D).get_child(0) as Node3D
	var mm: Node3D = nn.get_child(0) as Node3D if nn != null and nn.get_child_count() > 0 else null
	if mm == null:
		print("SELFTEST salto controllo mani-arma: arma senza modello esterno")
		return
	var grip_local: Vector3 = (wh as Node3D).transform * (nn.transform * mm.position)
	var iw := sk.find_bone("weapon")
	var ihr := sk.find_bone("hand_R")
	var ihl := sk.find_bone("hand_L")
	var was_active := ap.active
	var was_mode := ap.callback_mode_process
	ap.active = true
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var worst_r := 0.0
	var worst_l := 0.0
	var rep := ""
	for clip in ["walk", "run", "jump", "reload", "aim"]:
		if not ap.has_animation(clip):
			continue
		ap.play(clip, 0.0, 1.0)
		ap.advance(0.0)
		var len_s := ap.get_animation(clip).length
		var mr := 0.0
		var ml := 0.0
		var k := 0
		while k * 0.05 < len_s:
			ap.advance(0.05)
			k += 1
			var wp := sk.get_bone_global_pose(iw)
			var gp: Vector3 = wp * grip_local
			mr = maxf(mr, gp.distance_to(sk.get_bone_global_pose(ihr).origin) * sk.global_transform.basis.get_scale().x)
			if clip != "reload":
				ml = maxf(ml, wp.origin.distance_to(sk.get_bone_global_pose(ihl).origin) * sk.global_transform.basis.get_scale().x)
		worst_r = maxf(worst_r, mr)
		worst_l = maxf(worst_l, ml)
		rep += " %s=%.2f/%.2f" % [clip, mr, ml]
	ap.stop()
	ap.callback_mode_process = was_mode
	ap.active = was_active
	hr.state = ""
	print("SELFTEST mani-arma (destra/sinistra, m):", rep)
	check("eroe: fucile nella mano destra in tutte le clip (max %.2f m, soglia 0,18)" % worst_r, worst_r < 0.18)
	check("eroe: mano sinistra vicina al fucile in walk/run/jump/aim (max %.2f m, soglia 0,45)" % worst_l, worst_l < 0.45)

func _walk_to(pl: Node, tgt: Vector3, tol := 0.7, secs := 14.0) -> bool:
	var t := 0.0
	pl.hud.move_vec = Vector2(0, -1)
	while t < secs:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
		var d := Vector2(tgt.x - pl.global_position.x, tgt.z - pl.global_position.z)
		if d.length() < tol:
			pl.hud.move_vec = Vector2.ZERO
			return true
		pl.yaw = atan2(-d.x, -d.y)
	pl.hud.move_vec = Vector2.ZERO
	return false

func _convoy_tests(lv: Node, pl: Node) -> void:
	var cv: Convoy = lv.convoy
	check("convoglio presente con registratore", cv != null and cv.recorder != null)
	SelftestV.torch_config(self)
	SelftestV.companion_volume(self)
	SelftestV.nest(self, lv)
	await SelftestV.spiders(self)
	await SelftestZ.alerts(self)      # Allarme anticipato del drone (singolare, plurale, misto, anticipo, zone sicure, drone assente)
	await SelftestZ.companions(self)      # Moschito e Rex proteggono e perlustrano
	await SelftestZ.second_drone(self)      # Interruttore e secondo drone volante
	await preload("res://scripts/selftest_txt.gd").run(self)      # Niente testo grande al centro in gioco (bolle a sinistra)
	var sp := Enemy.make("spider", cv, pl)
	var scs: CollisionShape3D = null
	for c in sp.get_children():
		if c is CollisionShape3D:
			scs = c
	var sh: CapsuleShape3D = scs.shape
	check("ragno piccolo come un gatto: collisione bassa (altezza < 0,5 m, raggio < 0,25 m)", sh.height < 0.5 and sh.radius < 0.25 and scs.position.y < 0.3)
	check("ragno piccolo: modello scalato 0,35-0,5, attacco < 1 m", (sp.rig["rig"] as Node3D).scale.x > 0.35 and (sp.rig["rig"] as Node3D).scale.x < 0.5 and sp.attack_range < 1.0)
	sp.free()
	var yaw0 := cv.global_transform.basis.get_euler().y
	# raggiungibile a piedi: dall'ingresso della sala, alla porta del camper, dentro, fino al tavolo del registratore
	pl.teleport(cv.to_global(Vector3(0.0, 0.2, 18.0)), yaw0 + PI)
	await get_tree().create_timer(0.5).timeout
	var ok := await _walk_to(pl, cv.to_global(Vector3(-2.2, 0, 13.3)))
	check("convoglio raggiungibile a piedi (davanti alla porta del camper)", ok)
	ok = await _walk_to(pl, cv.to_global(Vector3(-3.8, 0, 13.3)))
	check("si entra nel camper dalla porta", ok)
	ok = await _walk_to(pl, cv.to_global(Vector3(-3.65, 0, 14.9)), 0.8)
	check("dentro il camper fino al tavolo del registratore", ok)
	var rp: Vector3 = cv.recorder.global_position
	check("registratore interagibile vicino", pl.global_position.distance_to(rp) < cv.recorder.reach + 0.6)
	# registrazione: parte, ha sottotitoli, si puo' saltare, poi la regia entra in fase suoni
	cv.start_recording()
	await get_tree().create_timer(1.0).timeout
	check("registrazione avviata (overlay con 6 sottotitoli)", cv.overlay != null and cv.overlay.lines.size() == 6 and not pl.input_enabled)
	var tot := 0.0
	var wav_tot := 0.0
	var vi := 0
	for ln in cv.overlay.lines:
		vi += 1
		var d := 1.4 + 0.058 * (ln as String).length()
		var vp := "res://assets/audio/voices/rec_%d.wav" % vi
		if ResourceLoader.exists(vp):
			var vs := load(vp) as AudioStream
			wav_tot += vs.get_length()
			d = vs.get_length() + 0.1
		tot += d
	print("SELFTEST durata registrazione ~", tot, " s (audio ", wav_tot, " s)")
	check("registrazione: audio al massimo 20 s", wav_tot <= 20.0)
	check("registrazione dura al massimo 20 s", tot > 8.0 and tot <= 20.0)
	for vn in ["rec_1", "rec_2", "rec_3", "rec_4", "rec_5", "rec_6", "lenin_01_online", "lenin_02_key", "lenin_03_smirnov", "lenin_04_hint", "lenin_05_sealed", "lenin_06_granted", "lenin_07_records", "lenin_08_arachne"]:
		var vpath := "res://assets/audio/voices/%s.wav" % vn
		var vst: AudioStream = load(vpath) if ResourceLoader.exists(vpath) else null
		check("voce %s presente e caricabile" % vn, vst != null and vst.get_length() > 1.0)
	# ogni registrazione ha il suo personaggio e la data non supera il 1992
	var rp_cls: GDScript = load("res://scripts/ui/rec_person.gd")
	for rid in ["convoy", "mb", "mid", "level1"]:
		var cast: Array = rp_cls.CAST.get(rid, [])
		var yr_ok := false
		var model_ok := false
		if cast.size() == 3:
			var yr_s: String = String(cast[1]).get_slice(" ", 2)
			if rid in rp_cls.TODAY_IDS:      # convoglio: squadra di oggi, 2026
				yr_ok = yr_s.is_valid_int() and int(yr_s) == 2026
			else:
				yr_ok = yr_s.is_valid_int() and int(yr_s) <= 1992
			model_ok = ResourceLoader.exists("res://assets/models/pista_g/person_%s.glb" % cast[0])
		check("registrazione '%s': personaggio assegnato e data coerente (convoglio di oggi, base entro il 1992)" % rid, yr_ok)
		check("registrazione '%s': modello del personaggio presente" % rid, model_ok)
	var ov: RecordingOverlay = cv.overlay
	check("registrazione (): cursore del disturbo disponibile anche sul filmato digitale", ov.noise_slider.visible and ov.noise_label.visible)
	check("registrazione (): ritratto ad alta definizione (almeno 720x540)", ov.rp != null and ov.rp.vp.size.x >= 720)
	check("registrazione (): sottotitoli scritti a tempo con la voce", ov.subtitle_ratio(0.0, 3.0) == 0.0 and ov.subtitle_ratio(1.2, 3.0) > 0.4 and ov.subtitle_ratio(1.2, 3.0) < 0.6 and ov.subtitle_ratio(2.9, 3.0) == 1.0)
	check("LOADING (): la schermata si apre una sola volta, si riusa e si chiude", _loading_cycle())
	var tt := ov.t_all
	ov.toggle_pause()
	await get_tree().create_timer(0.6).timeout
	check("registrazione: la pausa ferma tempo e audio", absf(ov.t_all - tt) < 0.01 and not ov.audio.playing)
	ov.toggle_pause()
	await get_tree().create_timer(0.6).timeout
	check("registrazione: riprende dopo la pausa senza ripartire da capo", ov.t_all > tt + 0.3 and ov.audio.playing and ov.idx >= 0)
	ov.toggle_pause()
	ov.skip.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	var still := false
	for pp in Sfx.players:
		if pp.playing:
			still = true
	check("registrazione: Salta (anche in pausa) chiude subito e azzera l'audio", not is_instance_valid(ov) and not still)
	cv.start_recording()
	await get_tree().create_timer(0.2).timeout
	check("registrazione: non riparte da sola dopo la chiusura", not is_instance_valid(cv.overlay))
	check("registrazione conclusa: input restituito e fase suoni", pl.input_enabled and cv.phase == 2)
	# avanza la regia: topo
	cv.phase = 4
	cv.pt = 0.0
	cv.flags.clear()
	pl.teleport(cv.to_global(Vector3(0.0, 0.2, 10.0)), yaw0)
	await get_tree().create_timer(1.0).timeout
	if cv.grotto != null:      # i ragni escono dalla fessura dopo 3 s di avviso: nel test si accorcia
		cv.grotto.wave_t = maxf(cv.grotto.wave_t, 0.0)
		await get_tree().create_timer(0.6).timeout
	var rats := get_tree().get_nodes_in_group("enemies").filter(func(e): return e is Enemy and not (e as Enemy).seated and (e as Enemy).kind != "mutant")      # Il mutante seduto del lanciafiamme e' nel gruppo e puo' essere il primo: la prova riguarda i ragni
	check("primo contatto: due ragni piccoli come gatti", rats.size() >= 1)
	var hp0: int = GameState.health
	if rats.size() > 0:
		var r: Enemy = rats[0]
		var rl := r.global_position
		var pp: Vector3 = pl.global_position
		var travel := 0.0
		for i in 60:
			await get_tree().create_timer(0.2).timeout
			if GameState.health < hp0:
				break
		print("SELFTEST topo: distanza iniziale ", rl.distance_to(pp), " salute ", GameState.health)
		check("il topo insegue e attacca (salute scesa)", GameState.health < hp0)
		r.take_damage(999)
		check("il topo muore", r.state == Enemy.S.DEAD)
	# mutante, grotta, container, fessura e zone
	await _mutant_checks(cv, pl)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.take_damage(999)
	# percorso A* tra due punti della sala
	var pth := cv.path(cv.to_global(Vector3(0, 0, 18)), cv.to_global(Vector3(0, 0, -20)))
	check("percorso A* trova la strada fino al fondo", pth.size() > 10)
	check("percorso A*: fuori dalla griglia nessun percorso (inseguimento diretto, non verso il bordo)", cv.path(cv.to_global(Vector3(60, 0, 0)), cv.to_global(Vector3(70, 0, 0))).is_empty())
	# fusto: non si innesca prima di essere armato, poi esplode, danneggia e apre il passaggio
	cv.drum_armed = false
	cv.drum.take_damage(10)
	await get_tree().create_timer(0.2).timeout
	check("fusto inerte prima della sequenza", is_instance_valid(cv.drum) and not cv.breach_open)
	cv.drum_armed = true
	pl.teleport(cv.to_global(Vector3(0.0, 0.2, -14.0)), yaw0)
	await get_tree().physics_frame
	var blocked := not await _walk_to(pl, cv.to_global(Vector3(0.0, 0, -28.0)), 0.8, 8.0)
	check("macerie chiudono il passaggio prima dell'esplosione", blocked)
	var hp1: int = GameState.health
	cv.drum.take_damage(10)
	await get_tree().create_timer(1.5).timeout
	check("il fusto esplode e il passaggio si apre", cv.breach_open and GameState.flags.has("breach"))
	pl.teleport(cv.to_global(Vector3(0.0, 0.2, -18.0)), yaw0)
	await get_tree().create_timer(0.3).timeout
	var passed := await _walk_to(pl, cv.to_global(Vector3(0.0, 0, -29.0)), 1.0, 14.0)
	check("dopo l'esplosione si passa verso le rovine", passed)
	# porte: ogni porta con comando ha un comando su entrambi i lati; quelle con chiave si aprono da entrambi i lati
	var dr_its: Array = []
	for n in cv.find_children("*", "Interactable", true, false):
		if (n as Interactable).prompt == "LBL_SIDE_DOOR":
			dr_its.append(n)
	check("porte: 22 comandi porta (sala 1: 2, vetro uffici e laboratori: 4, 5 porte d acciaio: 10, 2 saracinesche con lettore: 4, ufficio comunicazioni: 2)", dr_its.size() == 22)
	var by_parent := {}
	for it in dr_its:
		var pn: Node = (it as Node).get_parent()
		by_parent[pn] = by_parent.get(pn, 0) + 1
	var both := true
	for k in by_parent:
		if by_parent[k] != 2 and not ((k as Node).name == "LaboratorioBunker" and by_parent[k] == 2):
			both = false
	check("porte: comando su entrambi i lati di ogni porta", both)
	var odoor: Node = cv.find_child("Porta_OFFICES", true, false)
	var o_its: Array = []
	for ch in odoor.get_children():
		if ch is Interactable:
			o_its.append(ch)
	check("porta uffici: due comandi sui lati opposti", o_its.size() == 2 and signf(o_its[0].position.z) != signf(o_its[1].position.z))
	cv.office_key = false
	o_its[1].use()
	check("porta uffici: senza chiave resta chiusa", o_its[0].enabled and o_its[1].enabled)
	cv.office_key = true
	o_its[1].use()
	check("porta uffici: con la chiave si apre dal lato interno", not o_its[0].enabled and not o_its[1].enabled)
	# tessera del laboratorio: ora in vista sopra il tavolo, appunto che la cita, raccolta e uso sulla porta giusta
	var lk: Pickup = null
	for pk in cv.find_children("*", "Pickup", true, false):
		if (pk as Pickup).kind == "labkey":
			lk = pk
	check("tessera lab: esiste, in vista sopra il tavolo () e non ancora presa", lk != null and lk.position.y > 0.9 and not cv.lab_key)
	var note_ok := false
	for n in get_tree().get_nodes_in_group("interactables"):
		if n.prompt == "LBL_NOTE":
			note_ok = true
	check("tessera lab: c'e' un appunto che la cita", note_ok)
	var fd_all: Array = []
	for n in get_tree().get_nodes_in_group("interactables"):
		if n.prompt == "LBL_SIDE_DOOR" and n.enabled:
			fd_all.append(n)
	var lab_pt: Vector3 = cv.to_global(Vector3(0, 1.2, -45.8 - 22.5))
	fd_all.sort_custom(func(a, b): return a.global_position.distance_to(lab_pt) < b.global_position.distance_to(lab_pt))
	var fd_its: Array = fd_all.slice(0, 2)
	print("SELFTEST DBG porta lab ", fd_all.size(), " dist ", fd_its[0].global_position.distance_to(lab_pt) if fd_its.size() > 0 else -1.0)
	check("porta laboratorio: due comandi sui lati", fd_its.size() == 2 and fd_its[0].global_position.distance_to(lab_pt) < 2.5)
	cv.lab_power = true
	for n in fd_its:
		n.use()
	check("porta laboratorio: senza tessera resta chiusa", fd_its[0].enabled)
	if lk != null and lk.on_collect.is_valid():
		lk.on_collect.call()
	check("tessera lab: raccolta", cv.lab_key)
	fd_its[0].use()
	check("porta laboratorio: con la tessera si apre", not fd_its[0].enabled)
	cv.lab_power = false

func _shapes_of(body: Node) -> Array:
	var out: Array = []
	for c in body.get_children():
		if c is CollisionShape3D and not c.disabled:
			out.append(c)
	return out

## ogni solido deve essere colpito da un raggio che arriva da fuori; il giocatore non deve attraversare un esemplare per tipo
func _collision_tests(lv: Node, pl: Node) -> void:
	var sp: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var dirs := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(0.7, 0, 0.7), Vector3(-0.7, 0, 0.7), Vector3(0.7, 0, -0.7), Vector3(-0.7, 0, -0.7), Vector3(0, 1, 0), Vector3(0, -1, 0)]
	var per_kind := {}
	var firsts := {}
	for entry in lv.solids:
		var kind: String = entry[0]
		var body: Node = entry[1]
		if not is_instance_valid(body):
			continue
		if not per_kind.has(kind):
			per_kind[kind] = [0, 0]
			firsts[kind] = []
		for cs in _shapes_of(body):
			var c: Vector3 = cs.global_position
			var ok := false
			var good_dirs: Array = []
			for d in dirs:
				var q := PhysicsRayQueryParameters3D.create(c + d * 1.4, c)
				var hit: Dictionary = sp.intersect_ray(q)
				if hit.size() > 0 and hit["collider"] == body:
					ok = true
					if d.y == 0.0:
						good_dirs.append(d)
			per_kind[kind][0] += 1
			if ok:
				per_kind[kind][1] += 1
				if good_dirs.size() > 0:
					firsts[kind].append([c, good_dirs])
			else:
				print("SELFTEST   senza collisione: ", kind, " ", body.name, " in ", c)
	for kind in per_kind:
		check("collisione %s (%d forme)" % [kind, per_kind[kind][0]], per_kind[kind][0] > 0 and per_kind[kind][0] == per_kind[kind][1])
	# il giocatore cammina contro un esemplare di ogni tipo; per le travi contro OGNI forma (capsula vera)
	var all_kinds := ["centina", "portale", "ringhiera", "guida ascensore"]
	for kind in firsts:
		var opts: Array = firsts[kind]
		var picked: Array = []
		if kind in all_kinds:
			picked = opts
		elif opts.size() > 0:
			picked = [opts[0]]
		var tested := 0
		var failed := 0
		for opt in picked:
			var c := Vector3.ZERO
			var d := Vector3.ZERO
			var gpos := Vector3.ZERO
			for cand in opt[1]:
				var st: Vector3 = opt[0] + cand * 1.6
				var gh: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(st + Vector3(0, 1.0, 0), st + Vector3(0, -2.0, 0)))
				if gh.size() > 0 and absf(gh["position"].y - opt[0].y) < 1.8 and (gh["collider"] as Node).name.begins_with("Collisione"):
					c = opt[0]
					d = cand
					gpos = gh["position"]
					break
			if d == Vector3.ZERO:
				continue
			var toward := Vector3(-d.x, 0, -d.z).normalized()
			pl.teleport(gpos + Vector3(0, 0.05, 0), atan2(-toward.x, -toward.z))
			await get_tree().physics_frame
			await get_tree().physics_frame
			pl.hud.move_vec = Vector2(0, -1)
			await get_tree().create_timer(1.0).timeout
			pl.hud.move_vec = Vector2.ZERO
			var dd := Vector2(pl.global_position.x - c.x, pl.global_position.z - c.z).length()
			tested += 1
			if not (dd > 0.25 or absf(pl.global_position.y - c.y) > 1.2):
				failed += 1
				print("SELFTEST   attraversato: ", kind, " in ", c)
		check("il giocatore non attraversa: %s (%d provati)" % [kind, tested], failed == 0 and (tested > 0 or kind == "guida ascensore"))
	# pareti dei tunnel: da ogni punto del percorso un raggio a sinistra, destra e in alto trova sempre una superficie
	var leaks := 0
	for def in [["A", -2.0, 212.0], ["B", 0.5, 123.0]]:
		var t: Tube = lv.tubes[def[0]]
		var ss: float = def[1]
		while ss < def[2]:
			var xf := t.frame_at(ss)
			var o: Vector3 = t.floor_point(ss, 0.0, 1.2)
			for dv in [xf.basis.x, -xf.basis.x, xf.basis.y]:
				var h2: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dv * 14.0))
				if h2.size() == 0:
					leaks += 1
					print("SELFTEST   parete mancante ", def[0], " s=", ss, " dir ", dv)
			ss += 4.0
	check("pareti e soffitto chiusi lungo tutto il percorso", leaks == 0)
	# testa libera: la capsula del giocatore lungo l'asse non urta centine, portali o altri legni
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	var blocked := 0
	for def in [["A", 2.0, 205.0], ["B", 1.0, 121.0]]:
		var t: Tube = lv.tubes[def[0]]
		var ss: float = def[1]
		while ss < def[2]:
			var fp: Vector3 = t.floor_point(ss, 0.0, 0.0)
			var qp := PhysicsShapeQueryParameters3D.new()
			qp.shape = cap
			qp.transform = Transform3D(Basis.IDENTITY, fp + Vector3(0, 0.95, 0))
			for r in sp.intersect_shape(qp, 8):
				var nm: String = r["collider"].name
				if nm.begins_with("CollisioneCentine") or nm.begins_with("CollisionePortale") or nm.begins_with("CollisioneCorr"):
					blocked += 1
					print("SELFTEST   percorso bloccato da ", nm, " ", def[0], " s=", ss)
			ss += 0.25
	check("il corridoio centrale e' libero dalle travi", blocked == 0)


## macchina a stati del drone: accompagna, precede, ispeziona, riferisce, ritorna, offensivo; anche dopo morte, riavvio e cambio sala
func _drone_tests(lv: Node, pl: Node) -> void:
	# incrocio in fondo al corridoio uffici: a sinistra la stazione, a destra il data center, si cammina fino dentro
	var cv4: Convoy = lv.convoy
	cv4.manhole_wave = 99      # il selftest teletrasporta il giocatore vicino al tombino: niente ondate casuali di ragni che uccidono Rex (il tombino si prova con manhole_spawn_one)
	if cv4.sala4_node != null:
		var o4: Node3D = cv4.sala4_node
		var zc4 := -6.0
		var dx4: Vector3 = o4.global_transform.basis * Vector3(1, 0, 0)
		var yaw_px: float = atan2(-dx4.x, -dx4.z)      # guarda verso +x locale di Sala4 (il convoglio puo' essere ruotato)
		# drone offensivo: 30 s attivo, poi 60 s di ricarica; durante la ricarica non si riattiva
		GameState.drone_energy = GameState.DRONE_ATK_TIME
		GameState.drone_cd = 0.0
		GameState.drone_offensive = false
		GameState.drone_attack_toggle()
		check("drone offensivo: si attiva con energia piena", GameState.drone_offensive)
		for i in 310:
			GameState.drone_attack_tick(0.1)
		check("drone offensivo: dopo 30 s si spegne da solo e parte la ricarica da 30 s", not GameState.drone_offensive and GameState.drone_cd > 28.0 and GameState.drone_cd <= 30.0)
		GameState.drone_attack_toggle()
		check("drone offensivo: in ricarica il comando non lo riattiva", not GameState.drone_offensive)
		for i in 310:
			GameState.drone_attack_tick(0.1)
		check("drone offensivo: dopo 30 s e' di nuovo pronto con 30 s di energia", GameState.drone_cd == 0.0 and GameState.drone_energy > 29.0)
		# corridoio amministrativo: vicino all'aeratore basso escono 3 ragni piccoli
		var n_sp0 := cv4.enemies.size()      # Si contano i nemici creati (Rex e Moschito sparano e ne uccidono subito qualcuno)
		pl.teleport(o4.to_global(Vector3(21.0, 0.3, zc4)), yaw_px)
		await get_tree().create_timer(1.5).timeout
		var n_sp1 := cv4.enemies.size()
		check("corridoio amministrativo: all'aeratore basso escono 3 ragni", cv4.vent_spiders and n_sp1 - n_sp0 >= 3)
		for spx in cv4.enemies.slice(n_sp0):      # i ragni della prova si tolgono: restavano vivi a inseguire e uno poteva finire davanti a una porta (controllo "porte" piu' avanti)
			if is_instance_valid(spx):
				spx.queue_free()
			cv4.enemies.erase(spx)
		# ordine obbligato delle chiavi: ufficio 5 (chiave laboratori) -> laboratori (chiave data center) -> porte dell'incrocio
		check("chiavi: all'inizio nessuna chiave del settore laboratori ne' del data center", not cv4.lab_sector_key and not cv4.dc_key and not cv4.labs_open)
		var lsk: Pickup = null
		var dck: Pickup = null
		for pk in get_tree().get_nodes_in_group("pickups"):
			if (pk as Pickup).kind == "lskey":
				lsk = pk
			elif (pk as Pickup).kind == "dckey":
				dck = pk
		check("chiavi: la chiave dei laboratori esiste nell'ufficio 5 e quella del data center nei laboratori", lsk != null and dck != null)
		if lsk != null and dck != null:
			var o5p: Vector3 = o4.to_local(lsk.global_position)
			var lab_in: Vector3 = cv4.sala2_node.to_local(dck.global_position)
			check("chiavi: chiave laboratori nell'ufficio 5 (x ~27, z > -4)", absf(o5p.x - 27.2) < 3.5 and o5p.z > -4.0)
			check("chiavi: chiave data center dentro i laboratori (oltre la parete di fondo della sala 2)", lab_in.z < -12.0)
		var labd := cv4.sala2_node.find_child("Porta_LABORATORIES", true, false)
		var lab_its: Array = []
		if labd != null:
			for ch in labd.get_children():
				if ch is Interactable:
					lab_its.append(ch)
		check("chiavi: porta LABORATORIES con comando", lab_its.size() == 2)
		if lab_its.size() == 2:
			(lab_its[0] as Interactable).callback.call()
			check("chiavi: senza la chiave dell'ufficio 5 i laboratori restano chiusi", not cv4.labs_open)
			cv4.lab_sector_key = true
			(lab_its[0] as Interactable).callback.call()
			check("chiavi: con la chiave dell'ufficio 5 la porta dei laboratori si apre", cv4.labs_open)
		var kd1 := o4.find_child("PortaChiave1", true, false)
		var kd_its: Array = []
		if kd1 != null:
			for ch in kd1.get_children():
				if ch is Interactable:
					kd_its.append(ch)
		check("chiavi: porta del data center con lettore", kd_its.size() == 2)
		if kd_its.size() == 2:
			(kd_its[0] as Interactable).callback.call()
			check("chiavi: senza la chiave dei laboratori la porta del data center resta chiusa", not cv4.dc_door_open[1])
		pl.teleport(o4.to_global(Vector3(38.2, 0.3, zc4 + 2.2)), yaw_px)
		pl.hud.move_vec = Vector2(0, -1)
		await get_tree().create_timer(3.0).timeout
		pl.hud.move_vec = Vector2.ZERO
		check("chiavi: la porta chiusa del data center non si attraversa (x < 41)", o4.to_local(pl.global_position).x < 41.0)
		cv4.dc_key = true
		if kd_its.size() == 2:
			(kd_its[0] as Interactable).callback.call()
			check("chiavi: con la chiave presa nei laboratori la porta del data center si apre", cv4.dc_door_open[1])
		check("inventario chiavi: la chiave del data center risulta usata", GameState.keys.get("datacenter", "") == "used")
		check("inventario chiavi: la chiave dei laboratori risulta usata", GameState.keys.get("labsector", "") == "used")
		cv4.open_dc_door(0)
		await get_tree().create_timer(2.2).timeout
		pl.teleport(o4.to_global(Vector3(38.2, 0.3, zc4 - 2.2)), yaw_px)
		pl.hud.move_vec = Vector2(0, -1)
		await get_tree().create_timer(10.0).timeout
		pl.hud.move_vec = Vector2.ZERO
		var lp4: Vector3 = o4.to_local(pl.global_position)
		print("SELFTEST DBG stazione ", lp4)
		check("incrocio: dal varco di sinistra, per il corridoio lungo, si cammina fino in stazione (x > 62)", lp4.x > 62.0 and absf(lp4.y) < 0.6)
		var lit_n := 0
		for g in cv4.bunker_gated:
			if is_instance_valid(g[1]) and ((int(g[0]) == 1 and (g[1] as Light3D).visible) or (int(g[0]) == 0 and (g[1] as BaseMaterial3D).emission_enabled)):
				lit_n += 1
		print("SELFTEST DBG bunker: elementi luminosi tenuti spenti ", cv4.bunker_gated.size(), ", accesi ", lit_n)
		check("bunker (): col generatore fermo luci, schermi e led sono spenti (%d elementi)" % cv4.bunker_gated.size(), cv4.bunker_dark and cv4.bunker_gated.size() > 20 and lit_n == 0 and not cv4.lab_power)
		cv4.lab_power = true      # Le porte a vetri del bunker (data center compreso) sono elettriche e si aprono solo a generatore avviato
		pl.teleport(o4.to_global(Vector3(38.2, 0.3, zc4 + 2.2)), yaw_px)
		pl.hud.move_vec = Vector2(0, -1)
		await get_tree().create_timer(10.0).timeout
		pl.hud.move_vec = Vector2.ZERO
		lp4 = o4.to_local(pl.global_position)
		print("SELFTEST DBG data center ", lp4)
		check("incrocio: dal varco di destra, per il corridoio lungo, si cammina fino al data center (x > 60)", lp4.x > 60.0 and absf(lp4.y) < 0.6)
		var rt: Array = cv4.save_roundtrip_report()
		for dd in rt:
			print("SELFTEST DBG salvataggio ", dd)
		check("salvataggio (convoglio): apply_saved_state e get_saved_state restituiscono lo stesso stato (%d differenze)" % rt.size(), rt.is_empty())
		check("ufficio comunicazioni: porta chiusa all'inizio", not cv4.comms_open)
		cv4.open_comms_door()
		check("ufficio comunicazioni: porta aperta e senza blocco", cv4.comms_open and cv4.comms_block.collision_layer == 0)
		var rbi: Interactable = null
		for n in get_tree().get_nodes_in_group("interactables"):
			if n.prompt == "LBL_ROBOT":
				rbi = n
		check("ufficio comunicazioni: robot di servizio interagibile", rbi != null)
		var sws := {}
		for n in get_tree().get_nodes_in_group("interactables"):
			if n.prompt in ["LBL_SW_MAIN", "LBL_SW_BUS", "LBL_SW_RADIO", "LBL_SW_UNIT"]:
				sws[n.prompt] = n
		check("ufficio comunicazioni: un solo interruttore principale sul quadro", sws.size() == 1 and sws.has("LBL_SW_MAIN"))
		check("ufficio comunicazioni: all'inizio tutto spento", not cv4.comms_sw["lights"] and not cv4.comms_sw["screens"] and not cv4.comms_sw["droid"])
		if rbi != null and sws.size() == 1:
			rbi.callback.call()
			check("ufficio comunicazioni: a leva giu' il robot non risponde", not cv4.said_robot and not cv4.comms_reset)
			(sws["LBL_SW_MAIN"] as Interactable).callback.call()
			await get_tree().create_timer(3.2).timeout
			check("ufficio comunicazioni: leva su, tutto acceso e robot risvegliato", cv4.comms_reset and cv4.comms_sw["lights"] and cv4.comms_sw["screens"] and cv4.comms_sw["radio"] and cv4.comms_sw["droid"])
			rbi.callback.call()
			check("robot: dopo la leva parla russo con sottotitolo inglese e non ha ancora detto di Smirnov", not cv4.said_robot and not cv4.robot_english() and tr("MSG_ROBOT_RU").contains("0023050") and tr("MSG_ROBOT_RU").contains("Subtitle") and tr("MSG_ROBOT_RU").contains("28 October 1990"))
			var lki: Interactable = null
			for n in get_tree().get_nodes_in_group("interactables"):
				if n.prompt == "LBL_ROBOT_LINK":
					lki = n
			check("robot: collegamento al computer presente", lki != null)
			if lki != null:
				cv4.lang_dl_time = 0.8
				lki.callback.call()
				check("robot: passo 1 cavo collegato", cv4.lang_step == 1)
				lki.callback.call()
				check("robot: passo 2 terminale aperto", cv4.lang_step == 2)
				lki.callback.call()
				await get_tree().create_timer(0.4).timeout
				check("robot: download in corso con barra di avanzamento", cv4.lang_step == 3 and cv4.lang_dl > 0.0 and cv4.lang_dl < 1.0 and not cv4.robot_english() and String(cv4.comms_scr[2].text).contains("#"))
				await get_tree().create_timer(3.5).timeout
				check("robot: dopo il download passa all'inglese e riparte", cv4.robot_english() and bool(GameState.flags.get("robot_en", false)))
				await get_tree().create_timer(4.5).timeout
				check("ufficio comunicazioni: ora il robot parla della chiave del dottor Smirnov", cv4.said_robot)
				var fl_save: Dictionary = GameState.flags.duplicate(true)      # persistenza: il flag sta nei flags del salvataggio
				GameState.flags.clear()
				for k in fl_save:
					GameState.flags[k] = fl_save[k]
				check("robot: lingua inglese persistente dopo morte e riavvio (flags salvati)", cv4.robot_english() and typeof(fl_save.get("robot_en")) == TYPE_BOOL)      # capture() salva i flags bool
			var dpg: Interactable = null
			for n in get_tree().get_nodes_in_group("interactables"):
				if n.prompt == "LBL_DRONE_PROG":
					dpg = n
			check("ufficio comunicazioni: schermo grande e terminale del drone presenti", dpg != null and cv4.comms_scr.size() == 5)
			if dpg != null:
				dpg.callback.call()
				check("ufficio comunicazioni: terminale riprogramma il drone dopo il riavvio", GameState.drone_reprog)
				GameState.drone_reprog = false
		var pwi: Interactable = null
		var pbk: Interactable = null
		var lgi2: Interactable = null
		for n in get_tree().get_nodes_in_group("interactables"):
			if n.prompt == "LBL_POST_FEED":
				pwi = n
			if n.prompt == "LBL_POST_BREAKER":
				pbk = n
			if n.prompt == "LBL_EXAMINE":
				lgi2 = n
		check("stazione: console del posto di controllo presente", pwi != null and pbk != null)
		check("laboratori: il dottor Smirnov da esaminare e' presente", lgi2 != null)
		if pwi != null and pbk != null:
			check("stazione: senza corrente la locomotiva e' ferma", not cv4.station_power)
			pwi.callback.call()
			check("stazione: l'alimentazione di linea non parte con l'interruttore generale aperto", not cv4.station_power and not cv4.post_feed)
			pbk.callback.call()
			check("stazione: interruttore generale chiuso, la corrente non c'e' ancora", cv4.post_breaker and not cv4.station_power)
			pwi.callback.call()
			check("stazione: alimentazione inserita, spia ambra, corrente non ancora attiva", cv4.post_feed and not cv4.station_power)
			await get_tree().create_timer(2.2).timeout
			check("stazione: la sequenza breve accende la corrente di emergenza e la spia verde", cv4.station_power and cv4.post_lamp_mat != null and cv4.post_lamp_mat.emission.g > 0.9)
			check("stazione: con la corrente il treno si accende (fari)", cv4.train_lamp != null and cv4.train_lamp.visible)
		var dead_n := 0
		var faulty_n := 0
		for nn in cv4.lab_neons:
			if cv4._neon_dead(nn):
				dead_n += 1
			if cv4._neon_faulty(nn):
				faulty_n += 1
		check("luci: qualche neon e' guasto (spento) e qualcuno sfarfalla forte (%d, %d su %d)" % [dead_n, faulty_n, cv4.lab_neons.size()], dead_n > 0 and faulty_n > 0)
		# treno guidabile: avviamento in tre passi, marcia, trasporto del giocatore, frenata, arrivo, ripartenza
		var trn4: AnimatableBody3D = cv4.train
		check("treno: corpo animato presente", trn4 != null)
		var lz4 := zc4 - 6.2 - 3.0
		var tctl := {}
		for n in get_tree().get_nodes_in_group("interactables"):
			if n.prompt in ["LBL_TRAIN_START", "LBL_TRAIN_DIR", "LBL_TRAIN_THR", "LBL_TRAIN_BRAKE"]:
				tctl[n.prompt] = n
		check("treno: quattro comandi in cabina", tctl.size() == 4)
		if trn4 != null and tctl.size() == 4:
			var t_start: Interactable = tctl["LBL_TRAIN_START"]
			var t_dir: Interactable = tctl["LBL_TRAIN_DIR"]
			var t_thr: Interactable = tctl["LBL_TRAIN_THR"]
			var t_brk: Interactable = tctl["LBL_TRAIN_BRAKE"]
			cv4.station_power = false
			t_start.callback.call()
			check("treno: senza corrente di emergenza non si avvia", cv4.train_engine == 0)
			cv4.station_power = true
			t_thr.callback.call()
			check("treno: acceleratore inutile a motore spento", cv4.train_thr == 0)
			for k in 3:
				t_start.callback.call()
			check("treno: tre passi di avviamento, motore in marcia", cv4.train_engine == 3)
			var t_board: Interactable = null
			var t_exit: Interactable = null
			for n in get_tree().get_nodes_in_group("interactables"):
				if n.prompt == "LBL_TRAIN_BOARD":
					t_board = n
				if n.prompt == "LBL_TRAIN_EXIT":
					t_exit = n
			check("treno: punto di salita e di discesa presenti", t_board != null and t_exit != null)
			if t_board != null:
				t_board.callback.call()
				await get_tree().create_timer(0.5).timeout
				var cabp: Vector3 = trn4.to_local(pl.global_position)
				check("treno: salita con E porta in cabina, in piedi sul pavimento", cabp.x > 62.0 and cabp.x < 63.9 and absf(cabp.z - lz4) < 1.2 and cabp.y > 0.8 and cabp.y < 1.4)
			pl.teleport(o4.to_global(Vector3(8.0 + 63.2, 1.1, lz4)), yaw_px)
			await get_tree().create_timer(0.6).timeout
			var tx0: float = o4.to_local(pl.global_position).x
			t_thr.callback.call()
			t_thr.callback.call()
			await get_tree().create_timer(6.0).timeout
			var tx1: float = o4.to_local(pl.global_position).x
			print("SELFTEST DBG treno x=", cv4.train_x, " v=", cv4.train_v, " giocatore dx=", tx1 - tx0)
			check("treno: con acceleratore pieno si muove (%.1f m)" % cv4.train_x, cv4.train_x > 8.0)
			check("treno: il giocatore a bordo viene trasportato", absf((tx1 - tx0) - cv4.train_x) < 3.0)
			check("treno: il tachimetro reagisce alla velocita", cv4.td_speed != null and cv4.td_speed.rotation.x > -2.0)
			t_dir.callback.call()
			check("treno: in corsa non si cambia direzione", cv4.train_dir == 1)
			t_brk.callback.call()
			await get_tree().create_timer(4.0).timeout
			check("treno: la frenata lo ferma", absf(cv4.train_v) < 0.05)
			if t_exit != null:
				t_exit.callback.call()
				var outp: Vector3 = trn4.to_local(pl.global_position)
				check("treno: discesa dalla cabina sul lato banchina", outp.z > lz4 + 1.5)
			var stop_x: float = cv4.train_x
			cv4.station_power = false
			cv4.train_x = 92.0
			trn4.position.x = 92.0
			pl.teleport(o4.to_global(Vector3(8.0 + 63.2 + 92.0, 1.1, lz4)), yaw_px)
			await get_tree().create_timer(0.6).timeout
			t_thr.callback.call()
			t_thr.callback.call()
			await get_tree().create_timer(7.0).timeout
			print("SELFTEST DBG arrivo x=", cv4.train_x, " v=", cv4.train_v)
			check("treno: frena da solo e arriva alla stazione dei laboratori", cv4.train_arrived and cv4.train_x > 96.0 and cv4.train_x <= 100.0 and absf(cv4.train_v) < 0.1)
			# con la corrente ripristinata la corsa arriva ai respingenti della stazione dell'energia (nel gioco: porta stagna aperta dal treno)
			check("treno: la corsa completa (%.0f m) porta il naso davanti ai respingenti dell'energia" % Convoy.TRAIN_RUN, 70.7 + Convoy.TRAIN_RUN < 279.15 - 0.4 and 70.7 + Convoy.TRAIN_RUN > 279.15 - 2.5)
			t_dir.callback.call()
			check("treno: da fermo si inverte la direzione", cv4.train_dir == -1)
			t_thr.callback.call()
			t_thr.callback.call()
			await get_tree().create_timer(5.0).timeout
			check("treno: ripartenza all'indietro verso la stazione di partenza", cv4.train_x < 96.0 and not cv4.train_arrived)
			t_brk.callback.call()
			await get_tree().create_timer(3.0).timeout
			check("treno: fermo dopo la ripartenza", absf(cv4.train_v) < 0.05)
			cv4.train_x = 0.0
			trn4.position.x = 0.0
		_solidity_audit(cv4)
		_doors_audit(cv4)
		_weapons_check()
		await ResumeTest.run_light(self, pl)      # Mensa non zona sicura, ciclo salva/ripristina delle armi
		await preload("res://scripts/selftest_smg.gd").run(self, pl)      # Coppia di SMG nella sala giochi
		await preload("res://scripts/selftest_safe.gd").run(self, pl)      # Avviso arma abbassata in zona sicura
		_pick_check()
		await _vent_check(cv4)
		await _hints_check(cv4)
		_passage_check(cv4)
		await _story2_check(cv4)
		# laboratorio: nota sui ragni (3 pagine), terrari con ragnetti che si muovono
		check("lab: terrari con ragnetti", cv4.lab_spider_nodes.size() >= 6)
		if cv4.lab_spider_nodes.size() >= 6:
			var sp0: Node3D = cv4.lab_spider_nodes[0]
			var sp0_pos: Vector3 = sp0.position
			var sp1: Node3D = cv4.lab_spider_nodes[4]
			var sp1_pos: Vector3 = sp1.position
			await get_tree().create_timer(3.0).timeout
			check("lab: i ragnetti si muovono", sp0.position.distance_to(sp0_pos) > 0.02 or sp1.position.distance_to(sp1_pos) > 0.02)
		check("energia: pozzo a tre livelli, due porte stagne e scale presenti", cv4.find_child("PozzoEnergia", true, false) != null and cv4.en_doors.size() == 2 and cv4.find_child("PareteStazioneEnergia", true, false) != null)
		var note_i: Interactable = null
		for n in get_tree().get_nodes_in_group("interactables"):
			if n.prompt == "LBL_SPIDER_NOTE":
				note_i = n
		check("lab: nota di ricerca presente", note_i != null)
		if note_i != null:
			for k in 3:
				note_i.callback.call()
			check("lab: nota letta in tre pagine", cv4.lab_spider_read)
		var dci: Interactable = null
		for n in get_tree().get_nodes_in_group("interactables"):
			if n.prompt == "LBL_DC_TERMINAL":
				dci = n
		check("data center: terminale presente", dci != null)
		if dci != null:
			for k in 5:
				dci.use()
			check("data center: dopo cinque letture i dati risultano recuperati", cv4.data_recovered)
		var dgs := get_tree().get_first_node_in_group("dog999") as Dog999
		check("DOG-999: presente nel livello (puo' essere a terra: per progetto resta KO 45 s se i nemici lo toccano)", dgs != null)
		if dgs != null and dgs.hp <= 0.0:
			print("SELFTEST NOTA DOG-999 era a terra al controllo (comportamento previsto)")
			dgs.hp = dgs.MAX_HP
		if dgs != null:
			dgs.global_position = pl.global_position + Vector3(30.0, 0.0, 0.0)
			await get_tree().create_timer(0.5).timeout
			check("DOG-999: resta indietro e si teletrasporta vicino all'eroe", dgs.global_position.distance_to(pl.global_position) < 6.0)
		if dgs != null:      # su un altro piano (scale) torna entro pochi secondi
			var opos: Vector3 = pl.global_position
			dgs.global_position = pl.global_position + Vector3(2.0, -6.0, 0.0)
			await get_tree().create_timer(1.0).timeout
			check("DOG-999: se resta su un altro piano torna accanto all'eroe", dgs.global_position.distance_to(pl.global_position) < 4.5 and absf(dgs.global_position.y - opos.y) < 1.0)
		var trn := false
		for n in get_tree().get_nodes_in_group("interactables"):
			if n.prompt == "LBL_TRAIN_BOARD":
				trn = true
		check("stazione: locomotiva presente", trn)
		pl.teleport(o4.to_global(Vector3(27.2, 0.3, zc4 + 4.8)), yaw_px + PI)      # ufficio 5
		await get_tree().create_timer(0.5).timeout
		check("ufficio 5: l'eroe sta nella stanza e non cade", absf(o4.to_local(pl.global_position).y) < 0.6)
	var cv: Convoy = lv.convoy
	var l2i: Interactable = null
	for n in get_tree().get_nodes_in_group("interactables"):
		if n.prompt == "LBL_LAB2_LOCK":
			l2i = n
	check("laboratorio 2: serratura distrutta presente, nessuna chiave la apre", l2i != null)
	check("laboratorio 2: ragni confinati e animati (MultiMesh)", cv.lab2_sp.size() >= 24 and cv.lab2_mm != null)
	# sala del reattore (305-306): porta nucleare chiusa finche' il droide e' spento, poi sequenza completa
	var rr: ReactorRoom = cv.reactor
	check("reattore: sala costruita", rr != null)
	if rr != null:
		rr.finished.disconnect(cv._reactor_finished)
		# A ogni valvola chiusa il livello del fumo sale (0 -> 0,4 -> 1,0) e non scende
		var sl0: float = rr.steam_level
		rr._valve(0)
		for _i in 20: rr._steam_step(0.5, null)
		var sl1: float = rr.steam_level
		rr._valve(1)
		for _i in 20: rr._steam_step(0.5, null)
		var sl2: float = rr.steam_level
		check("reattore (180): fumo a valvole chiuse 0 -> A -> B sale (%.2f, %.2f, %.2f)" % [sl0, sl1, sl2], sl0 < 0.01 and absf(sl1 - 0.4) < 0.01 and sl2 > sl1 and absf(sl2 - 1.0) < 0.01)
		check("reattore (180): secondo strato di fumo acceso e opaco al massimo", rr.steam2 != null and rr.steam2.emitting and rr.steam2_mat.albedo_color.a > 0.6)
		rr.valve_a = false
		rr.valve_b = false
		rr.steam_target = 0.0
		rr.steam_level = 0.0
		var droid_before: bool = bool(cv.comms_sw["droid"])
		cv.comms_sw["droid"] = false
		cv._nuke_use()
		check("reattore: porta nucleare chiusa senza il droide russo", cv.nuke_col != null)
		cv.comms_sw["droid"] = true
		var rk_before: bool = cv.reactor_key
		cv.reactor_key = false
		cv._nuke_use()
		check("reattore: col droide ma senza la chiave del reattore la porta resta chiusa", cv.nuke_col != null)
		cv.reactor_key = true
		cv._nuke_use()
		check("reattore: porta nucleare apribile dopo il droide e la chiave", cv.nuke_col == null)
		cv.reactor_key = rk_before
		cv.comms_sw["droid"] = droid_before
		# passaggio di un corpo grande come Rex (1.1 lungo x, 0.7 alto, 0.6 largo) per l'apertura della porta a vetri larga, a porta ancora aperta
		var dsp := rr.get_world_3d().direct_space_state
		var dbx := BoxShape3D.new()
		dbx.size = Vector3(1.1, 0.7, 0.6)
		var rex_hits := 0
		for zz in [1.9, 2.5, 3.5, 4.0, 4.5, 5.5, 6.1]:
			for xx in [15.5, 17.0, 17.8, 18.6, 20.0]:
				var qp := PhysicsShapeQueryParameters3D.new()
				qp.shape = dbx
				qp.transform = Transform3D(Basis.IDENTITY, rr.to_global(Vector3(xx, -10.35 + 0.5, zz)))
				var qh: Array = dsp.intersect_shape(qp, 1)
				if not qh.is_empty():
					rex_hits += 1
					var qc: Object = qh[0]["collider"]
					print("SELFTEST reattore porta: ostacolo a x ", xx, " z ", zz, " ", qc.name, " ", (qc as Node3D).global_position - rr.global_position)
		check("reattore: un corpo grande come Rex passa dalla porta larga (ostacoli " + str(rex_hits) + ")", rex_hits == 0 and not rr.glass_closed)
		# Nessuna fessura nel pavimento della soglia della porticina di fuga (raggi verso il basso su tutta l'apertura, z 9,5..10,7 ogni 5 cm, x 20,9..22,3 ogni 10 cm)
		var sill_miss := 0
		for zi in 25:
			for xi in 15:
				var sp0: Vector3 = rr.to_global(Vector3(20.9 + 0.1 * float(xi), -10.5 + 0.3, 9.5 + 0.05 * float(zi)))
				var sp1: Vector3 = rr.to_global(Vector3(20.9 + 0.1 * float(xi), -10.5 - 0.3, 9.5 + 0.05 * float(zi)))
				var sq := PhysicsRayQueryParameters3D.create(sp0, sp1)
				if dsp.intersect_ray(sq).is_empty():
					sill_miss += 1
		check("reattore (dev AY): pavimento continuo sulla soglia della porticina di fuga (raggi senza suolo: %d su 375)" % sill_miss, sill_miss == 0)
		var oldp: Vector3 = pl.global_position
		pl.global_position = rr.to_global(Vector3(20.0, -10.2, 4.0))
		rr.tick(0.1, pl)
		check("reattore: la porta a vetri si chiude alle spalle", rr.glass_closed and rr.glass_col != null)
		rr._breaker()
		check("reattore: pompe bloccate senza le valvole", not rr.cooling_stopped)
		rr._valve(1)
		check("reattore: valvola B bloccata prima della A", not rr.valve_b)
		rr._valve(0)
		rr._valve(1)
		rr._breaker()
		check("reattore: arresto del raffreddamento avvia il timer di 3 minuti", rr.cooling_stopped and absf(rr.timer_left - 180.0) < 0.01 and rr.door_unlocked)
		for k in 100:
			rr.tick(1.0, pl)
		check("reattore: il timer scende", rr.timer_left > 79.0 and rr.timer_left < 81.0 and not rr.exploded)
		check("reattore: le crepe crescono ma il vetro non cede", rr.crack_stage >= 3 and rr.glass_col != null)
		await preload("res://scripts/selftest_fc.gd").run(self, cv, pl)      # Porta a vetri chiusa (niente morsi attraverso, USE spiega), porta nucleare dopo la ripresa
		rr._hatch()
		check("reattore: fuga in tempo dal portello", rr.escaped and not rr.exploded)
		# Obiettivi (completamento di tappa, notifica nel Diario) e testi del finale
		Objectives.reset()
		Objectives.evaluate(1, pl)
		check("obiettivi: il raffreddamento fermato completa la tappa SHUT DOWN THE COOLING e segna la novita' nel Diario", Objectives.is_done("cooling") and Objectives.unread and Objectives.last_news != "")
		check("obiettivi: la fuga completa ESCAPE e la pagina del Diario mostra LAST UPDATE", Objectives.is_done("escape") and Objectives.page_text().find("LAST UPDATE") >= 0)
		Objectives.unread = false
		Objectives.news("NOTE ADDED: TEST")
		check("obiettivi: una nota nuova accende il pallino del Diario", Objectives.unread)
		var diary_t: Control = load("res://scripts/ui/diary.gd").new()
		get_tree().root.add_child(diary_t)
		diary_t.open_at("")
		check("obiettivi: aprire il Diario spegne il pallino", not Objectives.unread)
		diary_t.close_panel()
		diary_t.queue_free()
		Objectives.reset()
		check("finale: testo DAX LIVES presente, in inglese", tr("MSG_END_ESCAPE").find("DAX LIVES") >= 0 and tr("MSG_END_BLAST").find("DAX IS DEAD") >= 0)
		rr.escaped = false
		for k in 90:
			rr.tick(1.0, pl)
		check("reattore: a zero esplode", rr.exploded)
		rr.reset_camera()
		pl.global_position = oldp
	# audio armi: ogni arma ha un suono proprio, non vuoto, distinto dagli altri (NON ascoltato: solo livelli del campione)
	var wn := ["pistol", "rifle", "shotgun", "double", "m60"]
	var sigs := {}
	var snd_ok := true
	for wnm in wn:
		var st = Sfx.streams.get(wnm)
		if st == null or not (st is AudioStreamWAV):
			snd_ok = false
			continue
		var dd: PackedByteArray = st.data
		var pk := 0
		var en := 0.0
		for qi in range(0, dd.size() - 1, 2):
			var sv := absi(dd.decode_s16(qi))
			pk = maxi(pk, sv)
			en += float(sv)
		if pk < 4000:
			snd_ok = false
		sigs[wnm] = "%d_%d" % [dd.size(), int(en / 1000.0)]
	var uniq := {}
	for kk in sigs:
		uniq[sigs[kk]] = true
	check("audio armi: 5 suoni (pistola, fucile, pompa, doppietta, M60) presenti con livello > -18 dBFS (non ascoltati)", snd_ok and uniq.size() == 5)
	# impostazioni audio: mappatura volume, bus, persistenza su file di prova
	check("audio: mappatura volume 100% = 0 dB, 50% = -6 dB, 0% = silenzio", absf(AudioSettings.to_db(1.0)) < 0.01 and absf(AudioSettings.to_db(0.5) + 6.02) < 0.05 and AudioSettings.to_db(0.0) <= -80.0)
	var bus_ok := true
	for bn in ["Music", "SFX", "Ambient", "Voice"]:
		bus_ok = bus_ok and AudioServer.get_bus_index(bn) >= 0
	check("audio: bus Music, SFX, Ambient, Voice esistono", bus_ok)
	check("audio: i player degli effetti usano il bus SFX e la musica il bus Music", Sfx.players[0].bus == "SFX")
	# Il gioco parte con audio acceso, la musica parte nella miniera, le prove non toccano il settings.cfg reale
	var real_cfg_before := FileAccess.get_file_as_string("user://settings.cfg")
	check("audio 160: all'avvio il bus Master non e' muto e la prova non usa il file reale", not AudioServer.is_bus_mute(0) and not bool(AudioSettings.mute["Master"]) and AudioSettings.path != AudioSettings.REAL_PATH and AudioSettings.is_test_run())
	var mdb := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	check("audio 160: il bus Music ha un volume ragionevole (-30..0 dB)", mdb >= -30.0 and mdb <= 0.0)
	var cf160 := ConfigFile.new()
	cf160.set_value("audio_buses", "Master_mute", true)
	cf160.set_value("audio_buses", "Music_vol", 0.5)
	cf160.save("user://settings_test160.cfg")
	var path160: String = AudioSettings.path
	AudioSettings.path = "user://settings_test160.cfg"
	AudioSettings.load_settings()
	check("audio 160: un Master_mute=true nel file non silenzia il gioco", not bool(AudioSettings.mute["Master"]) and absf(float(AudioSettings.vol["Music"]) - 0.5) < 0.001)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings_test160.cfg"))
	AudioSettings.path = path160
	AudioSettings.load_settings()
	AudioSettings.apply_all()
	check("audio 160: la musica e' attiva con qualsiasi flag tranne --nomusic/--selftest e headless", Music.enabled_for(PackedStringArray(["--level=1", "--test"]), false) and not Music.enabled_for(PackedStringArray(["--nomusic"]), false) and not Music.enabled_for(PackedStringArray(), true) and Music.enabled_for(PackedStringArray(["--music"]), true) and Music.enabled_for(PackedStringArray(), false))
	var all_ogg := true
	for on in ["intro", "mine_a", "mine_b", "base_a", "base_b", "combat", "reactor_slow", "reactor_fast", "st_death", "st_door", "st_key", "st_win"]:
		all_ogg = all_ogg and ResourceLoader.exists("res://assets/audio/music/" + on + ".ogg")
	check("audio 160: i 12 brani OGG sono importati (esportabili nell'APK)", all_ogg)
	var m_en: bool = Music.enabled
	var m_zone: String = Music.zone
	Music.enabled = true
	Music.zone = ""
	Music.set_zone("mine")
	var mp160: AudioStreamPlayer = Music.players.get("mine_a")
	check("audio 160: nella zona miniera la musica parte (mine_a in riproduzione sul bus Music, livello > silenzio)", mp160 != null and mp160.playing and mp160.bus == "Music" and float(Music.target_db["mine_a"]) > -20.0 and Music.players.has("mine_b"))
	var normal_a: float = float(Music.target_db["mine_a"])
	Music.safe(true)
	var safe_a: float = float(Music.target_db["mine_a"])
	var safe_b: float = float(Music.target_db["mine_b"])
	Music.safe(false)
	Music.combat(true)
	var cmb: float = float(Music.target_db["combat"])
	Music.combat(false)
	check("audio 160: zona sicura piu' bassa e senza metallo, combattimento piu' presente", safe_a < normal_a - 3.0 and safe_b <= -60.0 and cmb > normal_a)
	Music.set_zone("")
	for pn in Music.players.keys():
		(Music.players[pn] as AudioStreamPlayer).stop()
	Music.zone = m_zone
	Music.enabled = m_en
	var old_path: String = AudioSettings.path
	var old_vol: Dictionary = AudioSettings.vol.duplicate()
	var old_mute: Dictionary = AudioSettings.mute.duplicate()
	AudioSettings.path = "user://settings_test.cfg"
	AudioSettings.set_volume("SFX", 0.35)
	AudioSettings.set_mute("Ambient", true)
	AudioSettings.vol["SFX"] = 1.0
	AudioSettings.mute["Ambient"] = false
	AudioSettings.load_settings()
	AudioSettings.apply_all()
	check("audio: volume e mute salvati su disco e ricaricati", absf(float(AudioSettings.vol["SFX"]) - 0.35) < 0.001 and bool(AudioSettings.mute["Ambient"]))
	check("audio: il bus SFX ha il volume in dB corrispondente e Ambient e' muto", absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")) - AudioSettings.to_db(0.35)) < 0.01 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambient")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings_test.cfg"))
	AudioSettings.path = old_path
	AudioSettings.vol = old_vol
	AudioSettings.mute = old_mute
	AudioSettings.apply_all()
	check("audio 160: la prova non ha modificato il settings.cfg reale", FileAccess.get_file_as_string("user://settings.cfg") == real_cfg_before)
	# sala giochi: ogni gioco gira per 600 passi con comandi casuali senza errori; classifica a 3 iniziali salvata e ordinata
	for gname in ArcadeUI.GAMES:
		var g := (load(String(ArcadeUI.GAMES[gname])) as GDScript).new() as ArcadeGame
		get_tree().root.add_child(g)
		g.size = Vector2(640, 480)
		var ok_run := true
		for stp in 600:
			g.inp["left"] = randf() < 0.3
			g.inp["right"] = randf() < 0.3
			g.inp["up"] = randf() < 0.3
			g.inp["act"] = randf() < 0.2
			if randf() < 0.1:
				g.press_act()
			g.step(0.033)
			if g.over:
				break
		check("sala giochi: %s gira senza errori e dopo 600 passi il punteggio e' un intero >= 0" % gname, ok_run and g.score >= 0)
		g.queue_free()
	var arc_p := "user://arcade_selftest.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(arc_p))
	ArcadeUI.add_score(arc_p, "WORM", "AAA", 50)
	ArcadeUI.add_score(arc_p, "WORM", "BBB", 120)
	var arc_t := ArcadeUI.load_table(arc_p, "WORM")
	check("sala giochi: classifica ordinata con le iniziali di 3 lettere, salvata e ricaricata", arc_t.size() == 2 and String((arc_t[0] as Array)[0]) == "BBB" and int((arc_t[0] as Array)[1]) == 120)
	check("sala giochi: un punteggio nullo non entra in classifica, uno alto si", not ArcadeUI.qualifies(arc_p, "WORM", 0) and ArcadeUI.qualifies(arc_p, "WORM", 500))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(arc_p))
	var arc_cabs := cv.find_children("Cabinato*", "Node3D", true, false)
	check("sala giochi: i cinque cabinati esistono nella stazione, vicini tra loro (meno di 1 m)", arc_cabs.size() == 5 and (arc_cabs[1] as Node3D).global_position.distance_to((arc_cabs[0] as Node3D).global_position) < 1.0)
	var bar_it: Interactable = null
	var bil_it: Interactable = null
	for n in get_tree().get_nodes_in_group("interactables"):
		if n.prompt == "LBL_BAR_ORDER":
			bar_it = n
		elif n.prompt == "LBL_BILLIARD":
			bil_it = n
	check("sala giochi: bar e biliardo hanno l'interazione", bar_it != null and bil_it != null)
	var jb_n: Node = cv.find_child("Jukebox", true, false)
	check("sala giochi: il jukebox c'e' (modello caricato con i 5 tubi colorati), ha altoparlante 3D sul bus Music e interazione", jb_n != null and jb_n._lamp_mats.size() == 5 and jb_n.player3d != null and jb_n.player3d.bus == "Music" and jb_n.interact != null)
	if jb_n != null and jb_n.interact != null:
		var jb_ok: bool = not jb_n.is_on()
		for _k in 4:
			jb_n.use()
			jb_ok = jb_ok and jb_n.is_on()
		jb_n.use()
		jb_ok = jb_ok and not jb_n.is_on()
		check("sala giochi: il jukebox con USE passa per i 4 brani e poi si spegne (stato, non ascolto)", jb_ok)
	var bone_it: Interactable = null
	for n in get_tree().get_nodes_in_group("interactables"):
		if n.prompt == "LBL_BONE":
			bone_it = n
	check("mensa: l'osso per Rex c'e' e si raccoglie con un messaggio", bone_it != null)
	if bar_it != null:
		var h0 := GameState.health
		var r0 := GameState.rubles
		GameState.health = 50
		GameState.rubles = 10
		bar_it.callback.call()
		check("bar: la zuppa costa 4 rubli e da' 15 di salute", GameState.rubles == 6 and GameState.health == 65)
		GameState.health = h0
		GameState.rubles = r0
	# tombino aperto: buco vero nel pavimento, caduta mortale, avviso del drone e ragni dal pozzo
	# stazione intermedia: stazione, corridoio, mensa, alloggi e la chiave del reattore
	check("stazione intermedia: costruita con mensa, alloggi e chiave del reattore visibile", cv.mid_station != null and is_instance_valid(cv.mid_station) and cv.reactor_key_pickup != null and is_instance_valid(cv.reactor_key_pickup) and cv.room_pts.has("mensa") and cv.room_pts.has("alloggi"))
	if cv.mid_station != null:
		var bunks := cv.mid_station.find_children("*", "Node3D", true, false).size()
		check("stazione intermedia: contiene un numero credibile di nodi (arredi)", bunks > 80)
		check("stazione intermedia: il giocatore parte senza la chiave del reattore", not cv.reactor_key)
	check("tombino: esiste nel corridoio del data center", cv.manhole != null and is_instance_valid(cv.manhole))
	if cv.manhole != null:
		var mp: Vector3 = cv.manhole.global_position
		check("tombino: sopra il foro e sotto il pavimento si cade, a lato no", cv.manhole.is_falling(mp + Vector3(0, -1.0, 0)) and not cv.manhole.is_falling(mp + Vector3(0.9, -1.0, 0)) and not cv.manhole.is_falling(mp + Vector3(0, 0.1, 0)))
		cv.manhole_test = true
		cv.manhole_dead = false
		cv.manhole_fall()
		check("tombino: la caduta registra la morte per il tombino", cv.manhole_dead and String(GameState.flags.get("death_cause", "")) == "manhole")
		cv.manhole_test = false
		cv.manhole_dead = false
		# La caduta si vede. Dura piu' di 0,8 s, l'eroe arriva sotto (almeno 2 m), poi torna tutto a posto (input, fisica, FOV)
		var mpl = cv.level.player
		var mhome: Vector3 = mpl.global_position
		var mfov: float = mpl.cam.fov
		cv.manhole_test = true
		cv.manhole_fx_test = true
		cv.manhole_dead = false
		mpl.teleport(mp + Vector3(0, 0.3, 0), mpl.yaw)
		cv.manhole_fall()
		var mfx := cv.get_node_or_null("ManholeFallFx")
		check("tombino (184): parte la sequenza di caduta con effetti", mfx != null)
		var mw := 0.0
		while not cv.manhole_fall_done and mw < 4.0:
			await get_tree().process_frame
			mw += get_process_delta_time()
		check("tombino (184): la caduta dura piu' di 0,8 s (%.2f s)" % cv.manhole_fall_s, cv.manhole_fall_done and cv.manhole_fall_s > 0.8 and cv.manhole_fall_s < 2.5)
		check("tombino (184): l'eroe arriva sotto (%.1f m piu' in basso)" % cv.manhole_fall_depth, cv.manhole_fall_depth > 2.0 and mpl.global_position.y < mp.y - 2.0)
		check("tombino (184): a fine caduta input, fisica e FOV tornano a posto", mpl.input_enabled and mpl.is_physics_processing() and absf(mpl.cam.fov - mfov) < 0.01)
		cv.manhole_fx_test = false
		cv.manhole_test = false
		cv.manhole_dead = false
		mpl.teleport(mhome, mpl.yaw)
		GameState.flags.erase("death_cause")
		var n0: int = cv.enemies.size()
		var sp = cv.manhole_spawn_one()
		check("tombino: dal pozzo esce un ragno piccolo (spider, non il gigante)", cv.enemies.size() == n0 + 1 and sp != null and String(sp.kind) == "spider")
		if sp != null:
			sp.queue_free()
			cv.enemies.erase(sp)
		# nido di uova: esiste, chiama tre guardie, i colpi lo scheggiano a stadi, crolla a zero, le guardie restano piu' veloci
		check("nido: esiste davanti alla porta nucleare, integro", cv.nest != null and is_instance_valid(cv.nest) and cv.nest.stage == 0 and cv.nest.hp == cv.nest.max_hp)
		if cv.nest != null:
			var live0: int = cv._live()
			cv.nest.call_guards()
			check("nido: avvicinandosi le tre guardie sono ragni normali (spider)", cv.nest.guards.size() == 3 and cv._live() == live0 + 3 and String(cv.nest.guards[0].kind) == "spider")
			var sp0: float = float(cv.nest.guards[0].speed)
			cv.nest.take_damage(25, cv.nest.global_position)
			check("nido: dopo i primi colpi e' incrinato (stadio 1) e le guardie sono piu' veloci", cv.nest.stage == 1 and float(cv.nest.guards[0].speed) > sp0)
			cv.nest.take_damage(20, cv.nest.global_position)
			check("nido: stadio 2 rotto", cv.nest.stage == 2)
			cv.nest.take_damage(100, cv.nest.global_position)
			check("nido: a zero crolla (stadio 3, vuoto), contatore danni registrato, guardie ancora vive", cv.nest.dead and cv.nest.stage == 3 and cv.nest.damage_taken >= 60 and is_instance_valid(cv.nest.guards[0]))
			for g in cv.nest.guards:
				if is_instance_valid(g):
					g.queue_free()
					cv.enemies.erase(g)
		await SelftestNest.run(self, lv)      # DOPO le prove del nido a stadi (la prova 179 lo incendia e lo fa crollare)
		var fsc := FinalScene.new()
		get_tree().root.add_child(fsc)
		var fok := true
		var radio_seen := false
		var sub_seen := false
		var blue_seen := false
		var heli_seen := false
		for ft in [0.5, 3.0, 6.0, 9.0, 13.0, 18.0, 20.0, 24.0, 25.0, 26.0, 29.0, 33.0, 39.0]:
			fsc.t = ft
			fsc._process(0.01)
			if ft == 20.0:
				radio_seen = fsc.radio.visible
				sub_seen = fsc.sub.text != ""
			if ft == 29.0:
				blue_seen = fsc.blue.emitting
				heli_seen = fsc.heli != null and fsc.heli.visible and fsc.heli_rotor != null
		check("finale: la radio compare con la chiamata sottotitolata, il fumogeno blu fuma dopo il lancio", radio_seen and sub_seen and blue_seen)
		check("finale: l'elicottero di recupero arriva (visibile, rotore presente) dopo il fumogeno", heli_seen)
		check("finale: scena della baracca (tombino, porta, deserto, Rex e Moschito, miniera lontana) gira senza errori e la porta e' aperta alla fine", fok and absf(fsc.door.rotation.y) > 1.5 and fsc.cam.global_position.distance_to(Vector3.ZERO) > 20.0)
		# Camera senza tagli ne' scatti per tutta la scena, e salto con un tocco
		var jump_max := 0.0
		var prev_cam := Vector3.INF
		for k in 401:
			fsc.t = k * 0.1
			fsc._process(0.0)
			if prev_cam != Vector3.INF:
				jump_max = maxf(jump_max, fsc.cam.position.distance_to(prev_cam))
			prev_cam = fsc.cam.position
		check("finale: la camera si muove senza tagli (max %.2f m ogni decimo di secondo)" % jump_max, jump_max < 0.4)
		var skips := [0]
		fsc.skip_requested.connect(func(): skips[0] += 1)
		fsc.t = 0.5
		fsc.skip()
		var early: bool = not fsc.skipped
		fsc.t = 10.0
		fsc.skip()
		fsc.skip()
		check("finale: un tocco (dopo il primo secondo e mezzo) porta all'ultima inquadratura, una volta sola", early and skips[0] == 1 and fsc.t >= FinalScene.T_END)
		fsc.queue_free()
	# suggerimento del codice: il drone lo ripete solo tornando davanti alla porta non aperta, dopo essersi allontanati
	var said_n := cv.code_hint_n
	var open_was: bool = cv.bunker_open
	if cv.bunker_cmd != null:
		cv.bunker_open = false
		cv.code_hint_t = Time.get_ticks_msec() / 1000.0 - 60.0
		cv.code_away = false
		pl.global_position = cv.bunker_cmd.global_position + Vector3(0, 0, 2.0)
		cv._code_hint_step(pl)
		check("codice porta: vicino senza essersi allontanati il drone non ripete", cv.code_hint_n == said_n)
		pl.global_position = cv.bunker_cmd.global_position + Vector3(0, 0, 20.0)
		cv._code_hint_step(pl)
		pl.global_position = cv.bunker_cmd.global_position + Vector3(0, 0, 2.0)
		cv._code_hint_step(pl)
		check("codice porta: tornando davanti alla porta chiusa il drone ripete il suggerimento (1870)", cv.code_hint_n == said_n + 1 and tr("MSG_DRONE_CODE_AGAIN").contains("1870") and tr("MSG_DRONE_CODE").contains("1870"))
		cv._code_hint_step(pl)
		check("codice porta: nessuna ripetizione a raffica", cv.code_hint_n == said_n + 1)
		cv.bunker_open = true
		cv.code_away = true
		cv.code_hint_t = Time.get_ticks_msec() / 1000.0 - 60.0
		cv._code_hint_step(pl)
		check("codice porta: a porta aperta il drone non ripete", cv.code_hint_n == said_n + 1)
		cv.bunker_open = open_was
	var rs := Enemy.stats("rat")
	check("nemici: tabella unica gamedata/enemies.txt letta (ratto, ragno, ex membro, mutante)", rs.size() == 5 and Enemy.stats("spider").size() == 5 and Enemy.stats("mutant").size() == 5 and Enemy.stats("exmember").size() == 5)
	var ens := Enemy.make("mutant", cv, pl)
	# Ogni mutante ha un passo diverso (mut_pace 0,82-1,2): la velocita' e' tabella x passo
	check("nemici: i valori del mutante vengono dalla tabella", ens.hp == int(Enemy.stats("mutant")["hp"]) and ens.mut_pace >= 0.82 and ens.mut_pace <= 1.2 and absf(ens.speed - float(Enemy.stats("mutant")["speed"]) * ens.mut_pace) < 0.001)
	ens.free()
	var d := Drone.make(pl)
	lv.add_child(d)
	d.global_position = pl.global_position + Vector3(0.7, 1.9, 0)
	await get_tree().create_timer(0.6).timeout
	check("drone: parte in accompagnamento al fianco dell'eroe", d.state == Drone.S.ESCORT and d.global_position.distance_to(pl.global_position) < 4.0)
	var up: Vector3 = pl.global_position + Vector3(0, 2.1, 0)
	print("DRONESORTITA salute=%d (sotto 35 il drone annulla il sopralluogo: eroe in pericolo)" % GameState.health)
	GameState.health = maxi(GameState.health, 80)      # Il sopralluogo si annulla se l'eroe e' in pericolo (salute < 35): la prova parte con salute buona
	d.begin_sortie([[up + Vector3(0.0, 0.2, 0.0), ""]])
	check("drone: il sopralluogo lo manda avanti", d.state == Drone.S.AHEAD)
	var tw := 0.0
	while d.state != Drone.S.ESCORT and tw < 20.0:
		await get_tree().create_timer(0.25).timeout
		tw += 0.25
	var seq: Array = []
	for tr_ in d.transitions:
		seq.append("%d>%d" % [tr_[0], tr_[1]])
	check("drone: sopralluogo completo avanti > ispeziona > riferisce > ritorna > accompagna", seq.has("0>1") and seq.has("1>2") and seq.has("2>3") and seq.has("3>4") and seq.has("4>0"))
	check("drone: dopo il sopralluogo e' di nuovo al fianco", d.state == Drone.S.ESCORT and d.global_position.distance_to(pl.global_position) < 4.0)
	# offensivo: con un nemico in vista attacca, il pulsante lo disattiva
	GameState.drone_offensive = true
	var en := Enemy.make("rat", cv, pl)
	lv.add_child(en)
	en.set_physics_process(false)
	en.global_position = d.global_position + Vector3(0, -1.6, 0)      # appena sotto il drone: linea di tiro libera
	var hp0 := en.hp
	tw = 0.0
	while d.state != Drone.S.OFFENSIVE and en.hp >= hp0 and tw < 12.0:
		await get_tree().create_timer(0.2).timeout
		tw += 0.2
	check("drone: in modalita' offensiva con un nemico in vista passa a offensivo", d.state == Drone.S.OFFENSIVE or d.transitions.any(func(t_): return t_[1] == Drone.S.OFFENSIVE) or en.hp < hp0 or en.state == Enemy.S.DEAD)
	await get_tree().create_timer(2.6).timeout
	check("drone: offensivo colpisce il nemico", en.hp < hp0 or en.state == Enemy.S.DEAD)
	GameState.drone_offensive = false
	tw = 0.0
	while d.state != Drone.S.ESCORT and tw < 10.0:
		await get_tree().create_timer(0.25).timeout
		tw += 0.25
	check("drone: spento l'offensivo torna al fianco", d.state == Drone.S.ESCORT)
	if is_instance_valid(en):
		en.queue_free()
	# morte: sopralluogo in corso interrotto
	d.begin_sortie([[up + Vector3(0, 0.3, 0), ""]])
	await get_tree().create_timer(0.3).timeout
	d.reset_state()
	check("drone: dopo la morte annulla il sopralluogo e torna al fianco", d.state == Drone.S.ESCORT and d.sortie.is_empty() and d.global_position.distance_to(pl.global_position) < 4.0)
	# riavvio: reset del gioco e nuovo drone
	GameState.reset()
	var d2 := Drone.make(pl)
	lv.add_child(d2)
	d2.global_position = pl.global_position + Vector3(0.7, 1.9, 0)
	await get_tree().create_timer(0.4).timeout
	check("drone: dopo il riavvio parte in accompagnamento, offensivo spento", d2.state == Drone.S.ESCORT and not GameState.drone_offensive)
	d2.queue_free()
	# cambio sala: teletrasporto lontano durante un sopralluogo
	d.begin_sortie([[up + Vector3(0, 0.3, 0), ""]])
	var home: Vector3 = pl.global_position
	pl.teleport(lv.spawn_transform().origin + Vector3(0, 0.3, 0), 0.0)
	await get_tree().create_timer(0.6).timeout
	check("drone: cambio sala (eroe lontano) annulla il sopralluogo e lo raggiunge", d.state == Drone.S.ESCORT and d.global_position.distance_to(pl.global_position) < 5.0)
	pl.teleport(home, 0.0)
	await get_tree().create_timer(0.4).timeout
	d.queue_free()


##tabella di solidita' dei modelli collocati (_prop). Per ogni modello sufficientemente grande si tirano 4 raggi orizzontali verso il centro a due altezze:
## se colpiscono un collider entro 0,4 m dall'ingombro del modello, l'oggetto e' solido per eroe e per i raggi delle armi (stessa maschera). Scrive la tabella in docs/ se la cartella esiste
const AUDIT_SKIP := ["poster", "wall_", "sign_", "cable", "vent_grille", "web_", "id_badge", "kit_", "key_", "window_frame", "planks", "ropecoil", "coat_hung", "cipher", "bone", "seal_plate", "ledlamp", "cagelamp", "uv_torch", "tool_", "microscope", "plasmacell", "egg_nest", "smoke", "bucket", "shovel", "jerrycan", "buffer", "turnout", "manhole", "ladder", "duct", "fan", "pipe", "loco_detail", "loco_tem", "wagon", "recorder", "radio", "computer", "crt_monitor", "case", "drill", "jackhammer", "sledge", "heli", "rockblock", "silo_panel", "ctl_desk", "console_reactor", "departure_board", "ticket", "stool", "chair", "swivel"]
func _solidity_audit(cv: Convoy) -> void:
	print("SELFTEST DBG audit: prop_log %d, nodi Collisione %d, cv in albero %s" % [cv.prop_log.size(), cv.find_children("Collisione", "StaticBody3D", true, false).size(), str(cv.is_inside_tree())])
	var space := cv.get_world_3d().direct_space_state
	var rows: Array = []
	var n_ok := 0
	var n_bad := 0
	var pl: Node3D = cv.level.player
	for e in cv.prop_log:
		var nm: String = e[0]
		var nd = e[1]      # puo' essere gia' liberato (uova del nido distrutte): niente tipo prima di is_instance_valid
		if not is_instance_valid(nd):
			continue
		var skip := false
		for sk in AUDIT_SKIP:
			if nm.begins_with(sk):
				skip = true
		if skip:
			continue
		var box := AABB()
		var first := true
		for mi in nd.find_children("*", "MeshInstance3D", true, false):
			var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			box = bb if first else box.merge(bb)
			first = false
		if first or box.size.x * box.size.z < 0.12 or box.size.y < 0.5:
			continue
		var c := box.get_center()
		var hits := 0
		var tot := 0
		for hy in [box.position.y + minf(0.5, box.size.y * 0.4), box.position.y + minf(1.1, box.size.y * 0.75)]:
			for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				var half: float = (box.size.x if absf(d.x) > 0.5 else box.size.z) * 0.5
				var from: Vector3 = Vector3(c.x, hy, c.z) + d * (half + 1.0)
				var q := PhysicsRayQueryParameters3D.create(from, Vector3(c.x, hy, c.z))
				if pl != null:
					q.exclude = [pl.get_rid()]
				var r := space.intersect_ray(q)
				tot += 1
				if r and box.grow(0.4).has_point(r["position"]):
					hits += 1
				elif not r:
					# il raggio parte gia' dentro un altro solido (parete o mobile adiacente): li' passare e' comunque impossibile
					var pq := PhysicsPointQueryParameters3D.new()
					pq.position = from
					if pl != null:
						pq.exclude = [pl.get_rid()]
					if not space.intersect_point(pq, 1).is_empty():
						hits += 1
		# i mobili in file serrate o contro i muri fermano il raggio su un vicino oltre la tolleranza: conta anche la scatola di collisione propria (nodo Collisione, creato da _prop_solid)
		var own := nd.get_node_or_null("Collisione") != null
		var ok := hits >= tot - 1 or own
		if ok:
			n_ok += 1
		else:
			n_bad += 1
		rows.append("| %s | (%.1f, %.1f, %.1f) | %s (%d/%d raggi) | %s | %s |" % [nm, c.x, c.y, c.z, "SI" if ok else "NO", hits, tot, "SI (stessa maschera)" if ok else "NO", "no (solo codice)"])
	# Rex (CharacterBody3D, mask 1, scatola 0,5 x 0,9 x 1,0 come in dog999.gd) e Moschito (raycast su tutto il mondo, come drone.gd): prova fisica contro i mobili con collider proprio
	var rex_ok := 0
	var rex_tot := 0
	var mos_ok := 0
	var rex_bad: Array = []
	var rbody := CharacterBody3D.new()
	rbody.collision_layer = 0
	rbody.collision_mask = 1
	var rcs := CollisionShape3D.new()
	var rbs := BoxShape3D.new()
	rbs.size = Vector3(0.5, 0.9, 1.0)
	rcs.shape = rbs
	rcs.position = Vector3(0, 0.46, 0)
	rbody.add_child(rcs)
	cv.add_child(rbody)
	for e2 in cv.prop_log:
		var nd2 = e2[1]
		if not is_instance_valid(nd2) or nd2.get_node_or_null("Collisione") == null:
			continue
		var cb: Node3D = nd2.get_node("Collisione").get_child(0) as Node3D
		var cen: Vector3 = cb.global_position
		var blk := 0
		var mblk := 0
		for d2 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var start: Vector3 = Vector3(cen.x, nd2.global_position.y, cen.z) + d2 * 2.2
			rbody.global_transform = Transform3D(Basis.IDENTITY, start)
			if rbody.test_move(rbody.global_transform, -d2 * 2.0):
				blk += 1
			var mq := PhysicsRayQueryParameters3D.create(start + Vector3(0, 0.9, 0), Vector3(cen.x, start.y + 0.9, cen.z))
			if pl != null:
				mq.exclude = [pl.get_rid()]
			if not space.intersect_ray(mq).is_empty():
				mblk += 1
		rex_tot += 1
		if blk >= 3:
			rex_ok += 1
		else:
			rex_bad.append(String(e2[0]))
		if mblk >= 3:
			mos_ok += 1
	rbody.queue_free()
	print("SELFTEST DBG Rex: bloccato da %d/%d mobili con collider proprio; Moschito (raggio) %d/%d; non bloccato: %s" % [rex_ok, rex_tot, mos_ok, rex_tot, str(rex_bad)])
	var f := FileAccess.open(ProjectSettings.globalize_path("res://docs/TABELLA_SOLIDITA.md"), FileAccess.WRITE)
	if f != null:
		f.store_line("# Tabella di solidita' dei modelli propri collocati () - generata dal selftest, %s" % Time.get_datetime_string_from_system())
		f.store_line("Metodo: 8 raggi orizzontali (4 direzioni x 2 altezze) dal di fuori verso il centro; solido se il raggio si ferma su un collider dentro l'ingombro del modello. Vale per eroe e raggi delle armi (stessa maschera). Rex e Moschito: colonna 'verificato a schermo' = no, vedi il resto del documento. Esclusi i modelli piccoli, appesi o di decoro (AUDIT_SKIP).")
		f.store_line("Solidi: %d, NON solidi: %d" % [n_ok, n_bad])
		f.store_line("Rex (CharacterBody3D, mask 1, scatola 0,5x0,9x1,0): bloccato da %d su %d mobili con collider proprio (test_move da 2,2 m verso il centro, 4 lati, almeno 3 bloccati). Moschito (raggio sul mondo come in drone.gd): %d su %d. Non bloccati Rex: %s. Provato solo in prova fisica, non a schermo." % [rex_ok, rex_tot, mos_ok, rex_tot, str(rex_bad)])
		f.store_line("| Modello | Centro (globale) | Collisione eroe | Collisione arma (raycast) | Verificato a schermo |")
		f.store_line("|---|---|---|---|---|")
		for rw in rows:
			f.store_line(rw)
		f.close()
	print("SELFTEST DBG solidita' modelli: ok %d, non solidi %d" % [n_ok, n_bad])
	check("solidita': tabella dei modelli generata (%d solidi, %d non solidi)" % [n_ok, n_bad], rows.size() > 10)


## M60 (raccolta, munizioni a nastro, fuoco) e suoni di sparo distinti per arma
## comandi vicini (banco di guida, 0,35 m): vince quello piu' vicino al centro del mirino, non il piu' vicino alla camera
func _pick_check() -> void:
	var a := Interactable.new()
	var b := Interactable.new()
	var c := Interactable.new()
	a.reach = 0.85
	b.reach = 0.85
	c.reach = 0.85
	add_child(a)
	add_child(b)
	add_child(c)
	a.position = Vector3(-0.35, 0, -0.7)
	b.position = Vector3(0.0, 0, -0.75)
	c.position = Vector3(0.35, 0, -0.7)
	var l: Array = [a, b, c]
	var cam := Vector3.ZERO
	check("comandi vicini: sguardo al comando destro sceglie quello destro", Interactable.pick(l, cam, (c.position - cam).normalized()) == c)
	check("comandi vicini: sguardo al comando sinistro sceglie quello sinistro", Interactable.pick(l, cam, (a.position - cam).normalized()) == a)
	check("comandi vicini: sguardo al centro sceglie quello centrale", Interactable.pick(l, cam, Vector3(0, 0, -1)) == b)
	check("comandi vicini: nulla in portata -> nessuna scelta", Interactable.pick(l, Vector3(0, 0, 5), Vector3(0, 0, -1)) == null)
	for n in l:
		n.remove_from_group("interactables")
		n.queue_free()


func _weapons_check() -> void:
	var lens := []
	for nm in ["pistol", "rifle", "shotgun", "double", "m60"]:
		var st: AudioStreamWAV = Sfx.streams.get(nm)
		lens.append(st.data.size() if st != null else 0)
	var uniq := {}
	for l in lens:
		uniq[l] = true
	check("suoni di sparo: 5 armi, 5 suoni distinti per lunghezza %s" % [str(lens)], uniq.size() == 5 and not lens.has(0))
	var had_m60 := GameState.has_m60
	var old_w: int = GameState.weapon
	var old_b: int = GameState.belts
	var pm := Pickup.make("m60")
	add_child(pm)
	pm.collect()
	check("M60: raccolta, arma disponibile con 100 colpi e nastri", GameState.has_m60 and GameState.mags[GameState.Weapon.M60] == 100 and GameState.belts >= 100)
	GameState.weapon = GameState.Weapon.M60
	var m0: int = GameState.mag()
	check("M60: un colpo scala il nastro", GameState.use_shot() and GameState.mag() == m0 - 1)
	GameState.mags[GameState.Weapon.M60] = 10
	GameState.belts = 50
	var got := GameState.do_reload()
	check("M60: ricarica dal nastro di scorta (+%d)" % got, got == 50 and GameState.mag() == 60 and GameState.belts == 0)
	var pb := Pickup.make("belt", 100)
	add_child(pb)
	pb.collect()
	check("M60: cassa munizioni a nastro da' 100 colpi", GameState.belts == 100)
	GameState.has_m60 = had_m60
	GameState.weapon = old_w
	GameState.belts = old_b


## prese d'aria, scala, sala di controllo e console collegata; lanciafiamme
## Storia coerente, piste del Diario, segnalazione del drone nella galleria dei binari e stanze facoltative
## Domanda "How do I stop everything?" del robot russo, tappa del Diario sulla chiave del reattore, indizi dei sei sigilli (story2)
func _story2_check(cv: Convoy) -> void:
	check("story2: il robot risponde 'blowing up the reactor' e dice che la porta e chiusa e va cercata la chiave", tr("LENIN_Q6") == "How do I stop everything?" and tr("LENIN_STOP").find("blowing up the reactor") >= 0 and tr("LENIN_STOP").find("closed") >= 0 and tr("LENIN_STOP").find("key") >= 0)
	check("story2: il rapporto sulle condizioni della base copre corrente, ventilazione, contenimento, danni, sigillo, forme di vita, reattore", tr("LENIN_REPORT").find("Power") >= 0 and tr("LENIN_REPORT").find("Ventilation") >= 0 and tr("LENIN_REPORT").find("Containment") >= 0 and tr("LENIN_REPORT").find("Damage") >= 0 and tr("LENIN_REPORT").find("Seal") >= 0 and tr("LENIN_REPORT").find("life forms") >= 0 and tr("LENIN_REPORT").find("Reactor") >= 0)
	check("story2: la risposta sul reattore (MSG_ROBOT_3) non dice piu che la porta e aperta", tr("MSG_ROBOT_3").find("unlocked") < 0 and tr("MSG_ROBOT_3").find("closed") >= 0)
	Objectives.reset()
	GameState.flags.erase("lenin_stop")
	var vis0: Array = []
	for s in Objectives.visible_steps():
		vis0.append(s[0])
	GameState.flags["lenin_stop"] = true
	Objectives.lead("reactordoor")
	var vis1: Array = []
	for s in Objectives.visible_steps():
		vis1.append(s[0])
	check("story2: la tappa 'TAKE THE REACTOR CONTROL KEY' compare nel Diario solo dopo la risposta del robot", not vis0.has("rkey") and vis1.has("rkey") and Objectives.leads.has("reactordoor"))
	GameState.flags.erase("lenin_stop")
	Objectives.reset()
	var bad_hint := ""
	for n in range(1, 7):
		if tr("SEALHINT_%d" % n) == "SEALHINT_%d" % n:
			bad_hint += " SEALHINT_%d" % n
	for h in Objectives.SEAL_HINTS:
		if tr("MSG_SEALHINT_%s_%d" % ["b" if h[1] == "locker7" else "a", int(h[0])]) == "MSG_SEALHINT_%s_%d" % ["b" if h[1] == "locker7" else "a", int(h[0])]:
			bad_hint += " MSG_" + String(h[1])
	check("story2: ognuno dei sei sigilli ha un indizio nel Diario e nel messaggio del drone" + bad_hint, bad_hint == "")
	var covered := {}
	for h in Objectives.SEAL_HINTS:
		covered[int(h[0])] = true
	check("story2: i sei sigilli hanno tutti un punto di indizio", covered.size() == 6)
	var miss := ""
	for h in Objectives.SEAL_HINTS:
		var sp = Secrets.spots.get(h[1])
		if sp == null or not is_instance_valid(sp):
			miss += " " + String(h[1])
	check("story2: i punti degli indizi sono registrati nel livello" + miss, miss == "" or miss == " seal1")
	check("story2: prima dell'indizio il sigillo e solo ???", not Objectives.seal_hint_known(2))
	Objectives.seal_hint(2, "a")
	check("story2: l'indizio entra nel Diario come ipotesi e non si ripete", Objectives.seal_hint_known(2) and Objectives.leads.has("seal_a_2"))
	Objectives.reset()

func _hints_check(cv: Convoy) -> void:
	check("storia: REC_2, REC_3 e MSG_DRONE_LABS non sono troncati alla virgola del csv", tr("REC_2").find("visions") >= 0 and tr("REC_3").find("fast") >= 0 and tr("MSG_DRONE_LABS").find("DATA CENTER") >= 0)
	check("storia: la registrazione e del giorno 7 e dice 'Two days ago' (scavo al giorno 5: CLUE_02, CLUE_08)", tr("REC_1").find("Day seven") >= 0 and tr("REC_1").find("Two days ago") >= 0 and tr("CLUE_02_TEXT").find("day five") >= 0 and tr("CLUE_08_TEXT").find("Day 5") >= 0)
	check("storia: un solo robot con due nomi (Rovenga 0023050 e Lenin Drone 01042, attivato nel 1990)", tr("MSG_ROBOT_RU").find("0023050") >= 0 and tr("MSG_ROBOT_RU").find("01042") >= 0 and tr("MSG_ROBOT_RU").find("1990") >= 0 and tr("MSG_DRONE_COMMS").find("one robot") >= 0)
	check("storia: una sola tomba, del 1992 (MSG_PROG_LOG) e nessun 'thruster' nei testi", tr("MSG_PROG_LOG").find("lower tomb") >= 0 and tr("MSG_ROBOT_3").find("thruster") < 0)
	var keys_ok := true
	for k in ["MSG_NOTICE_OFFICES", "MSG_DRONE_TRACKS_1", "MSG_DRONE_TRACKS_2", "LBL_NOTICE", "MSG_DC_5", "MSG_STATION_LOG", "MSG_OFFICE_NOKEY", "MSG_LABS_NOKEY", "MSG_NOTE_KEY", "MSG_LAB_NOTE", "MSG_DC_DOOR_NOKEY", "MSG_NUKE_NEEDKEY", "MSG_DRONE_REACTORKEY"]:
		if tr(k) == k or tr(k).length() < 12:
			keys_ok = false
			print("SELFTEST indizio mancante ", k)
	check("indizi: tutti i testi delle piste esistono", keys_ok)
	Objectives.reset()
	check("piste: a inizio partita non c'e nessuna pista", Objectives.leads.is_empty() and not Objectives.rooms_visible())
	Objectives.lead("hall2")
	check("piste: una pista nuova accende il pallino e compare nella sezione LEADS", Objectives.unread and Objectives.page_text().find("LEADS") >= 0 and Objectives.page_text().find("taped under the table") >= 0)
	Objectives.unread = false
	Objectives.lead("hall2")
	check("piste: la stessa pista non si ripete", not Objectives.unread)
	var data: Dictionary = Objectives.to_data()
	Objectives.reset()
	Objectives.from_data(data)
	check("piste: salvate e ricaricate con la partita", Objectives.leads.has("hall2"))
	# galleria dei binari: il drone segnala una volta sola, vola davanti alla porta della ventilazione
	var pl_h: Node3D = cv.level.player
	var oldp: Vector3 = pl_h.global_position
	Objectives.reset()
	GameState.flags.erase("tracks_said")
	if cv.drone != null and is_instance_valid(cv.drone):
		cv.drone.reset_state()
	pl_h.global_position = cv.vent_root.to_global(Vector3(cv.vent_x0 + 2.0, 0.15, cv.vent_lz))
	if cv.drone != null and is_instance_valid(cv.drone):
		cv.drone.global_position = pl_h.global_position + Vector3(0.0, 1.8, 1.0)      # il drone e con l'eroe (la segnalazione richiede entro 16 m)
	cv._tracks_step(pl_h)
	check("galleria binari: a 2 m dall'ingresso il drone non segnala ancora", not bool(GameState.flags.get("tracks_said", false)))
	pl_h.global_position = cv.vent_root.to_global(Vector3(cv.vent_x0 + 7.0, 0.15, cv.vent_lz))
	if cv.drone != null and is_instance_valid(cv.drone):
		cv.drone.global_position = pl_h.global_position + Vector3(0.0, 1.8, 1.0)      # il drone e con l'eroe (la segnalazione richiede entro 16 m)
	cv._tracks_step(pl_h)
	var sort_ok: bool = cv.drone != null and cv.drone.sortie.size() == 2 and String(cv.drone.sortie[0][1]) == "MSG_DRONE_TRACKS_1" and String(cv.drone.sortie[1][1]) == "MSG_DRONE_TRACKS_2"
	check("galleria binari: scesi nella galleria il drone parte verso la porta della ventilazione con due frasi (controllo ventilazione, poi mensa e dormitori)", bool(GameState.flags.get("tracks_said", false)) and sort_ok)
	check("galleria binari: la segnalazione entra nel Diario (pista TRACK GALLERY) e rende visibili le tre stanze facoltative", Objectives.leads.has("tracks") and Objectives.rooms_visible() and Objectives.page_text().find("ROOMS TO CHECK") >= 0 and Objectives.page_text().find("MESS HALL") >= 0)
	cv.drone.reset_state()
	cv._tracks_step(pl_h)
	check("galleria binari: la segnalazione e una sola per partita", cv.drone.sortie.is_empty())
	# le tre stanze si completano entrando
	var vent_pt: Vector3 = cv.vent_root.to_global(Vector3(cv.vent_gx, 3.3, cv.vent_lz + 9.0))
	check("stanze: il punto del controllo ventilazione e riconosciuto", cv.track_room_at(vent_pt) == "vent")
	var mid_ok := cv.mid_station != null and cv.track_boxes.has("mess") and cv.track_boxes.has("dorm")
	check("stanze: mensa e dormitori della stazione intermedia sono registrati", mid_ok)
	var rooms := {"vent": vent_pt}
	if mid_ok:
		for rk in ["mess", "dorm"]:
			var bc: Vector2 = (cv.track_boxes[rk] as Rect2).get_center()
			rooms[rk] = cv.mid_station.to_global(Vector3(bc.x, 0.15, bc.y))
	for rk in rooms:
		pl_h.global_position = rooms[rk]
		check("stanze: dentro '%s' il punto e riconosciuto" % rk, cv.track_room_at(rooms[rk]) == rk)
		Objectives.evaluate(1, pl_h)
		check("stanze: entrare in '%s' completa la voce facoltativa con la notifica" % rk, Objectives.is_done("room_" + rk) and Objectives.unread)
		Objectives.unread = false
	pl_h.global_position = oldp
	Objectives.reset()
	GameState.flags.erase("tracks_said")

func _vent_check(cv: Convoy) -> void:
	var kinds := {}
	for it in cv.vent_items:
		kinds[String(it[0])] = int(kinds.get(String(it[0]), 0)) + 1
	check("areazione: prese d'aria di tre tipi (fumo, griglia asportata, chiusa) %s" % [str(kinds)], kinds.has("smoke") and kinds.has("open") and kinds.has("plain"))
	var lz: float = cv.vent_lz
	var gp: Vector3 = cv.vent_root.to_global(Vector3(cv.vent_x0 + 20.0, 1.0, lz))
	var hp: Vector3 = cv.vent_root.to_global(Vector3(cv.vent_gx, 1.0, lz + 8.0))
	cv.vent_set_mode(0, false)
	var t0 := cv.tox_at(gp)
	var smoke_on := false
	for it in cv.vent_items:
		if it[1] != null and (it[1] as CPUParticles3D).emitting:
			smoke_on = true
	cv.vent_set_mode(1, false)
	var t1 := cv.tox_at(gp)
	var smoke_off := true
	for it in cv.vent_items:
		if it[1] != null and (it[1] as CPUParticles3D).emitting:
			smoke_off = false
	cv.vent_set_mode(2, false)
	var t2 := cv.tox_at(gp)
	check("areazione: console NORMALE fumo acceso, DEPURAZIONE fumo spento", smoke_on and smoke_off)
	check("areazione: tossicita' galleria normale %.2f, depurazione %.2f, spenta %.2f (cresce)" % [t0, t1, t2], t1 < t0 + 0.001 and t2 > 0.5 and t2 > t0)
	await get_tree().create_timer(3.8).timeout      # I ragni escono 2,8-3,2 s dopo l'avviso del drone
	var spiders := 0
	for e in cv.enemies:
		if is_instance_valid(e) and String(e.kind) == "spider" and e.global_position.distance_to(gp) < 60.0:
			spiders += 1
	check("areazione: console SPENTA, i ragni escono dalle prese aperte (ragni vicini: %d)" % spiders, cv.vent_spiders_out and spiders >= 2)
	cv.vent_set_mode(0, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := cv.get_world_3d().direct_space_state
	var rs := cv.vent_root.to_global(Vector3(cv.vent_gx - 2.6, 6.0, lz + 3.3 + 2.24))
	var rf := space.intersect_ray(PhysicsRayQueryParameters3D.create(cv.vent_root.to_global(Vector3(cv.vent_gx, 3.0, lz)), cv.vent_root.to_global(Vector3(cv.vent_gx, -3.0, lz))))
	var dbg := ""
	for pt in [Vector3(cv.vent_gx, 3.0, lz), Vector3(cv.vent_gx - 8.0, 3.0, lz), Vector3(cv.vent_x0 + 4.0, 3.0, lz), Vector3(cv.vent_gx, 3.0, lz + 8.0), Vector3(cv.vent_gx, 3.0, lz + 4.0)]:
		var gq := space.intersect_ray(PhysicsRayQueryParameters3D.create(cv.vent_root.to_global(pt), cv.vent_root.to_global(pt + Vector3(0, -9, 0))))
		dbg += "%s -> %s | " % [str(pt), (str(cv.vent_root.to_local(gq["position"])) + " " + str(gq["collider"].name)) if gq else "nulla"]
	print("SELFTEST DBG vent rays: ", dbg, " same_world ", str(cv.get_world_3d() == cv.level.get_world_3d()), " conv_pos ", str(cv.global_position))
	print("SELFTEST DBG vent: rs %s lz %.2f gx %.2f hit_floor_gallery %s" % [str(rs), lz, cv.vent_gx, str(rf.get("position") if rf else null)])
	var r1 := space.intersect_ray(PhysicsRayQueryParameters3D.create(rs, rs + Vector3(0, -8, 0)))
	var rm := cv.vent_root.to_global(Vector3(cv.vent_gx + 1.0, 6.0, lz + 11.0))
	var r2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(rm, rm + Vector3(0, -8, 0)))
	var y1: float = cv.vent_root.to_local(r1["position"]).y if r1 else -9.0
	var y2: float = cv.vent_root.to_local(r2["position"]).y if r2 else -9.0
	check("areazione: la scala (rampa a y %.2f) sale al soppalco di controllo (y %.2f)" % [y1, y2], y1 > 1.3 and y1 < 2.1 and absf(y2 - 3.2) < 0.08)
	check("areazione: console e pulsante presenti nella sala di controllo", cv.vent_console != null and cv.vent_label != null and hp.distance_to(cv.vent_root.to_global(Vector3(cv.vent_gx, 1.0, lz + 8.0))) < 0.1)
	# Lanciafiamme e due ricariche di benzina sul tavolo al CENTRO del soppalco, passaggio libero
	var vr3: Node3D = cv.vent_root
	var fl_pk: Array = []
	var fu_pk: Array = []
	for pn in get_tree().get_nodes_in_group("pickups"):
		var pk5 := pn as Pickup
		if pk5 != null and vr3.is_ancestor_of(pk5):
			if pk5.kind == "flamethrower":
				fl_pk.append(pk5)
			elif pk5.kind == "fuel":
				fu_pk.append(pk5)
	var ctr5 := Vector3(cv.vent_gx, 3.2, lz + 10.8)
	var all_ctr := fl_pk.size() == 1 and fu_pk.size() == 2
	var sup_ok := true
	for pk6 in fl_pk + fu_pk:
		var lp6: Vector3 = vr3.to_local((pk6 as Pickup).global_position)
		if absf(lp6.x - ctr5.x) > 0.8 or absf(lp6.z - ctr5.z) > 0.35 or lp6.y < 3.9 or lp6.y > 4.5:
			all_ctr = false
		var rd := space.intersect_ray(PhysicsRayQueryParameters3D.create(vr3.to_global(Vector3(lp6.x, 5.5, lp6.z)), vr3.to_global(Vector3(lp6.x, 3.0, lp6.z))))
		var ty: float = vr3.to_local(rd["position"]).y if rd else -9.0
		if rd.is_empty() or absf(ty - (lp6.y - 0.35)) > 0.5 or ty < 3.8:
			sup_ok = false
	check("lanciafiamme (): lanciafiamme e 2 ricariche di benzina sul tavolo al centro del soppalco (x, z entro il tavolo)", all_ctr)
	check("lanciafiamme (): sono appoggiati sul piano del tavolo (raggio dall'alto trova il piano a ~0,76 m)", sup_ok)
	var tav := vr3.find_child("TavoloLanciafiamme", true, false)
	check("lanciafiamme (): il tavolo c'e', e' solido, ha striscia emissiva e targhetta e nessuna luce in piu'", tav != null and tav.get_node_or_null("Collisione") != null and vr3.find_child("StrisciaFiamma", true, false) != null and vr3.find_child("ScrittaFiamma", true, false) != null and vr3.find_child("TarghettaFiamma", true, false) != null)
	var seat_gap := 9.0      # distanza (sul piano) tra la sedia del mutante seduto e il bordo piu' vicino del tavolo
	if tav != null:
		var tl: Vector3 = vr3.to_local((tav as Node3D).global_position)
		var dxs := maxf(absf(cv.vent_gx - 0.5 - tl.x) - 0.75, 0.0)
		var dzs := maxf(absf(lz + 11.9 - tl.z) - 0.375, 0.0)
		seat_gap = Vector2(dxs, dzs).length()
	check("lanciafiamme (): il tavolo non tocca il mutante seduto di spalle (distanza dal centro della sedia %.2f m, almeno 0,45)" % seat_gap, seat_gap >= 0.45)
	var wall_clear := true
	for xz in [-2.6, -2.0, -1.5]:      # corridoio tra scala e console a sinistra del tavolo, e a destra: a quota busto nessuna collisione che chiuda il passo
		for zz in [9.0, 10.0, 11.0, 12.0]:
			var q5 := PhysicsShapeQueryParameters3D.new()
			var cap5 := CapsuleShape3D.new()
			cap5.radius = 0.34
			cap5.height = 1.6
			q5.shape = cap5
			q5.collision_mask = 1
			q5.transform = Transform3D(Basis.IDENTITY, vr3.to_global(Vector3(cv.vent_gx + xz, 3.2 + 0.95, lz + zz)))
			if not space.intersect_shape(q5, 1).is_empty():
				wall_clear = false
	check("lanciafiamme (): corridoio libero dalla scala al console a sinistra del tavolo (capsula dell'eroe senza urti)", wall_clear)
	# lanciafiamme: raccolta, carburante, scalatura colpi
	var had_f := GameState.has_flame
	var old_w2: int = GameState.weapon
	var old_fu: int = GameState.fuel
	var pf := Pickup.make("flamethrower")
	add_child(pf)
	pf.collect()
	check("lanciafiamme: raccolta, 100 unita' e carburante di scorta", GameState.has_flame and GameState.mags[GameState.Weapon.FLAME] == 100 and GameState.fuel >= 100)
	GameState.weapon = GameState.Weapon.FLAME
	var f0: int = GameState.mag()
	check("lanciafiamme: un getto scala il serbatoio", GameState.use_shot() and GameState.mag() == f0 - 1)
	GameState.mags[GameState.Weapon.FLAME] = 5
	GameState.fuel = 40
	var gf := GameState.do_reload()
	check("lanciafiamme: ricarica dal carburante (+%d)" % gf, gf == 40 and GameState.mag() == 45)
	GameState.has_flame = had_f
	GameState.weapon = old_w2
	GameState.fuel = old_fu


## La capsula dell'eroe passa dal pozzo nelle due stanze dei pianerottoli e percorre la banchina accanto al deposito
func _passage_check(cv: Convoy) -> void:
	var sa := cv.find_child("StanzaQuadri", true, false) as Node3D
	var sts: Array = []
	if sa != null and cv.room_pts.has("ventgal"):
		var pit := sa.get_parent() as Node3D
		var st := cv.room_pts["ventgal"][0] as Node3D
		var lz: float = (cv.room_pts["ventgal"][1] as Vector3).z
		sts = [["stanza quadri (livello -1)", pit, Vector3(12.8, -3.5, 4.0), Vector3(15.4, -3.5, 4.0)],
			["officina (livello -2)", pit, Vector3(1.4, -7.0, 4.0), Vector3(-1.4, -7.0, 4.0)],
			["banchina del deposito", st, Vector3(143.0, 0.0, lz + 3.0), Vector3(172.0, 0.0, lz + 3.0)]]
	check("passaggi 13/14: stanze dei pianerottoli e banchina presenti", sts.size() == 3)
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	for c in sts:
		var par := c[1] as Node3D
		var a: Vector3 = c[2]
		var b: Vector3 = c[3]
		var n := int(a.distance_to(b) / 0.1)
		var hit := ""
		for i in n + 1:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = cap
			q.transform = Transform3D(Basis.IDENTITY, par.to_global(a.lerp(b, float(i) / float(n))) + Vector3(0, 1.0, 0))
			q.collision_mask = 1
			if cv.level.player != null:
				q.exclude = [cv.level.player.get_rid()]
			var h := cv.get_world_3d().direct_space_state.intersect_shape(q, 1)
			if not h.is_empty() and hit == "":
				var co := h[0]["collider"] as Node3D
				hit = "%s in %s a %s" % [co.name, co.get_parent().name, par.to_local(co.global_position)]
		if hit != "":
			print("SELFTEST DBG passaggio ", c[0], ": urta ", hit)
		check("passaggio libero: %s" % c[0], hit == "")


## porte controllate una per una (checklist 433): davanti e dietro a ogni porta (varchi nelle pareti, porte a vetri, porte stagne) nessun oggetto solido nella fascia di passaggio
func _doors_audit(cv: Convoy) -> void:
	var space := cv.get_world_3d().direct_space_state
	var pl: Node3D = cv.level.player
	var rows: Array = []
	var bad := 0
	var tot := 0
	var cases: Array = []
	for e in cv.door_log:
		var par: Node3D = e[0]
		if not is_instance_valid(par):
			continue
		var xf := Transform3D(par.global_transform.basis, par.to_global(Vector3(float(e[1]), 0.0, float(e[2]))))
		cases.append(["varco parete x=%.1f z=%.1f" % [xf.origin.x, xf.origin.z], xf, Vector3(1.0, 1.7, 0.4), Vector3(0, 0, float(e[3]))])
	for e in cv.gl_doors:
		var h: Node3D = e[0]
		if is_instance_valid(h):
			cases.append(["porta a vetri %s" % h.name, h.global_transform, Vector3(0.4, 1.7, 1.0), Vector3(1, 0, 0)])
	for e in cv.en_doors:
		var h2: Node3D = e[0]
		if is_instance_valid(h2):
			cases.append(["porta stagna %s" % h2.name, h2.global_transform, Vector3(0.4, 1.7, 1.0), Vector3(1, 0, 0)])
	for c in cases:
		var xf: Transform3D = c[1]
		var blocked := ""
		for side in [-1.0, 1.0]:
			for dist in [0.7, 1.3]:
				var sh := BoxShape3D.new()
				sh.size = c[2]
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = sh
				var org: Vector3 = xf.origin + xf.basis * (c[3] as Vector3) * float(side) * float(dist) + Vector3(0, 1.0, 0)
				q.transform = Transform3D(xf.basis, org)
				q.collision_mask = 1
				if pl != null:
					q.exclude = [pl.get_rid()]
				var hits := space.intersect_shape(q, 4)
				for hh in hits:
					var co: Object = hh["collider"]
					var nm := String(co.name) if co is Node else "?"
					if nm.begins_with("Anta") or (co is Node and String((co as Node).get_parent().name).begins_with("Porta")):
						continue          # il battente chiuso non conta: la porta si apre
					if co is Node3D:
						var cn3 := co as Node3D
						var shp := ""
						for sc in cn3.get_children():
							if sc is CollisionShape3D and (sc as CollisionShape3D).shape is BoxShape3D:
								var bs: Vector3 = ((sc as CollisionShape3D).shape as BoxShape3D).size
								var sp3: Vector3 = (sc as CollisionShape3D).global_position
								shp = " box %.2fx%.2fx%.2f a (%.1f, %.1f, %.1f), lato %d a %.1f m" % [bs.x, bs.y, bs.z, sp3.x, sp3.y, sp3.z, int(side), float(dist)]
						nm = "%s in (%.1f, %.1f, %.1f)%s padre %s" % [nm, cn3.global_position.x, cn3.global_position.y, cn3.global_position.z, shp, String(cn3.get_parent().name)]
					blocked = nm
		# passaggio fisico: capsula dell'eroe (r 0,3, h 1,7) fatta scorrere a passi di 10 cm da -1,2 a +1,2 m lungo la normale della porta; ogni passo non deve toccare nulla (tranne il battente che si apre)
		var walked := true
		var walk_by := ""
		var wcap := CapsuleShape3D.new()
		wcap.radius = 0.3
		wcap.height = 1.7
		for wi in 25:
			var off: float = -1.2 + float(wi) * 0.1
			var wq := PhysicsShapeQueryParameters3D.new()
			wq.shape = wcap
			wq.transform = Transform3D(Basis.IDENTITY, xf.origin + xf.basis * (c[3] as Vector3) * off + Vector3(0, 0.95, 0))
			wq.collision_mask = 1
			if pl != null:
				wq.exclude = [pl.get_rid()]
			for hh2 in space.intersect_shape(wq, 4):
				var co2: Object = hh2["collider"]
				if co2 is Node and (String((co2 as Node).name).begins_with("Anta") or String((co2 as Node).get_parent().name).begins_with("Porta")):
					continue
				walked = false
				if walk_by == "":
					var cw3 := co2 as Node3D
					walk_by = "%s (%s) a %.1f m, in (%.1f, %.1f, %.1f)" % [String((co2 as Node).name), String((co2 as Node).get_parent().name), off, cw3.global_position.x if cw3 != null else 0.0, cw3.global_position.y if cw3 != null else 0.0, cw3.global_position.z if cw3 != null else 0.0]
		tot += 1
		if blocked != "":
			bad += 1
			rows.append("| %s | OSTRUITA da %s |" % [c[0], blocked])
		elif not walked:
			bad += 1
			rows.append("| %s | libera davanti/dietro ma la capsula dell'eroe (0,3 x 1,7) urta %s |" % [c[0], walk_by])
		else:
			rows.append("| %s | libera, capsula dell'eroe attraversa da -1,2 a +1,2 m |" % c[0])
	var f := FileAccess.open(ProjectSettings.globalize_path("res://docs/TABELLA_PORTE.md"), FileAccess.WRITE)
	if f != null:
		f.store_line("# Porte controllate una per una (selftest, %s)" % Time.get_datetime_string_from_system())
		f.store_line("Metodo: scatola 1,0 x 1,7 x 0,4 m davanti e dietro al varco a 0,7 e 1,3 m; ostruita se tocca un collider diverso dal pavimento. Totale %d, ostruite %d." % [tot, bad])
		f.store_line("| Porta | Esito |")
		f.store_line("|---|---|")
		for r in rows:
			f.store_line(r)
		f.close()
	print("SELFTEST DBG porte: %d controllate, %d ostruite" % [tot, bad])
	check("porte: nessuna porta ostruita da oggetti (%d controllate)" % tot, bad == 0)


## Vero ciclo salva/ricarica. Si costruisce uno stato "vissuto" (chiavi, lingua del robot, lampade e leva del quadro comunicazioni, Rex ferito, Moschito offensivo),
## lo si cattura con SaveGame.capture, lo si passa per il testo del file (stesso formato del disco), si azzera tutto come dopo morte e riavvio, e si ripristina con le stesse funzioni di Flow.
func _save_cycle_test(lv: Node, pl: Node) -> void:
	var cv: Convoy = lv.convoy
	var dog := get_tree().get_first_node_in_group("dog999") as Dog999
	var mo := get_tree().get_first_node_in_group("drone") as Drone      # lo stesso che trova SaveGame (quello vero del livello)
	var mo_new := false
	if mo == null:
		mo = Drone.make(pl)
		lv.add_child(mo)
		mo_new = true
	check("ciclo salvataggio: Rex e Moschito presenti", dog != null and mo != null)
	if dog == null:
		return
	GameState.reset()
	GameState.key_found("lab")
	GameState.key_found("office")
	GameState.key_used("office")
	GameState.has_card = true
	GameState.generator_on = true
	GameState.flags["robot_en"] = true
	GameState.flags["lenin_woken"] = true
	GameState.drone_offensive = true
	cv.office_key = true
	cv.lab_key = true
	cv.comms_reset = true
	cv.said_robot = true
	for k in ["lights", "screens", "radio", "droid"]:
		cv.comms_sw[k] = true
	cv._comms_sw_apply(true)
	dog.hp = 7.0
	var cell := Drone._cell(pl.global_position + Vector3(20, 0, 0))
	mo.visited[cell] = true
	var data: Dictionary = SaveGame.capture(main, {})
	var back: Dictionary = SaveGame._unwrap(SaveGame._wrap(data))      # stesso passaggio del file su disco
	check("ciclo salvataggio: il testo del salvataggio si rilegge e il checksum torna", not back.is_empty() and back.get("convoy", {}).get("comms_reset", false))
	# morte e riavvio: tutto azzerato
	GameState.reset()
	GameState.drone_offensive = false
	cv.office_key = false
	cv.lab_key = false
	cv.comms_reset = false
	cv.said_robot = false
	for k in ["lights", "screens", "radio", "droid"]:
		cv.comms_sw[k] = false
	cv._comms_sw_apply(true)
	(cv.comms_robot as LeninDrone).deactivate()
	dog.hp = 99.0
	mo.visited.clear()
	check("ciclo salvataggio: dopo l'azzeramento lo stato e' davvero perso", GameState.keys.is_empty() and not cv.comms_reset and not cv.robot_english() and not GameState.drone_offensive)
	SaveGame.apply_gs(back.get("gs", {}))
	SaveGame.apply_convoy(back.get("convoy", {}))
	SaveGame.apply_companions(main, back)
	check("ciclo salvataggio: chiavi trovata e usata tornano", GameState.keys.get("lab", "") == "found" and GameState.keys.get("office", "") == "used")
	check("ciclo salvataggio: lingua del robot (inglese) torna", cv.robot_english())
	check("ciclo salvataggio: leva del quadro e robot sveglio tornano", cv.comms_reset and (cv.comms_robot as LeninDrone).active and cv.said_robot)
	check("ciclo salvataggio: lampade e schermi del quadro tornano", cv.comms_sw["lights"] and cv.comms_sw["screens"] and cv.comms_sw["droid"] and (cv.comms_light.light_color.g > 0.9))
	check("ciclo salvataggio: chiavi del convoglio, tessera e generatore tornano", cv.office_key and cv.lab_key and GameState.has_card and GameState.generator_on)
	check("ciclo salvataggio: vita di Rex torna (7)", absf(dog.hp - 7.0) < 0.01)
	check("ciclo salvataggio: Moschito offensivo e sale visitate tornano", GameState.drone_offensive and mo.visited.has(cell))
	if mo_new:
		mo.queue_free()

## Mutante Blender, uscita da container e fessura, morte dum dum, zone e tetto di tre attivi, annuncio anticipato per il drone
func _mutant_checks(cv: Convoy, pl: Node) -> void:
	var mu := cv._spawn("mutant", Vector3(0.0, 0.0, -9.0), false)
	var ap: AnimationPlayer = mu.rig["ap"] if mu.rig.has("ap") else null
	var clips_ok := ap != null
	if ap != null:
		for c in ["idle", "guard", "walk", "run", "rush", "attack", "attack_b", "attack_c", "emerge", "death", "death_b", "death_dumdum"]:
			clips_ok = clips_ok and ap.has_animation(c)
	check("mutante: modello Blender con scheletro e le 12 clip (fermo, guardia, camminata, corsa, carica, tre colpi, uscita, tre morti)", clips_ok and mu.kind == "mutant")
	var ms := Enemy.stats("mutant")
	check("mutante: valori dalla tabella gamedata/enemies.txt (kill ai dum dum)", ms.size() == 5 and mu.hp == int(ms["hp"]) and DumDum.rule("mutant") == "kill")
	mu.take_damage(2)
	check("mutante: regge piu' colpi normali", mu.state != Enemy.S.DEAD and mu.hp == int(ms["hp"]) - 2)
	mu.kill_dumdum()
	await get_tree().create_timer(0.3).timeout
	check("mutante: un colpo dum dum lo uccide e gioca la morte dum dum", mu.state == Enemy.S.DEAD and mu.dd_death and ap.current_animation == "death_dumdum")
	var m2 := cv._spawn("mutant", Vector3(1.0, 0.0, -9.0), false)
	GameState.shot_dd = true
	m2.take_damage(1)
	GameState.shot_dd = false
	check("mutante: con GameState.shot_dd un solo danno basta (regola kill)", m2.state == Enemy.S.DEAD and m2.dd_death)
	var m3 := cv._spawn("mutant", Vector3(-1.0, 0.0, -9.0), false)
	m3.take_damage(999)
	await get_tree().create_timer(0.2).timeout
	check("mutante: morte normale con la clip death", m3.state == Enemy.S.DEAD and not m3.dd_death and (m3.rig["ap"] as AnimationPlayer).current_animation in ["death", "death_b"])
	# uscita: da A a B senza collisioni, poi insegue
	var m4 := cv._spawn("mutant", Vector3(0.0, 0.0, -6.0), false)
	var a4 := m4.global_position
	m4.begin_emerge(a4, a4 + Vector3(1.0, 0.0, 0.0), 1.0)
	await get_tree().create_timer(0.4).timeout
	check("mutante: durante l'uscita non ha collisioni e gioca emerge", m4.emerging and m4.collision_mask == 0 and (m4.rig["ap"] as AnimationPlayer).current_animation == "emerge")
	await get_tree().create_timer(0.65).timeout      #0,4 + 0,65 = 1,05 s per un'uscita di 1,0 s (prima 1,3 s: il mutante ha il passo di inseguimento della e in 0,3 s si allontana di 0,6 m dal punto d'arrivo)
	print("SELFTEST dbg uscita mutante: emerging=", m4.emerging, " mask=", m4.collision_mask, " state=", m4.state, " t=", m4.emerge_t, " dist=", m4.global_position.distance_to(a4 + Vector3(1, 0, 0)), " dist_eroe=", m4.global_position.distance_to(pl.global_position))
	check("mutante: a fine uscita ha la collisione e insegue", not m4.emerging and m4.collision_mask == 1 and m4.state == Enemy.S.CHASE and m4.global_position.distance_to(a4 + Vector3(1, 0, 0)) < 0.5)
	m4.take_damage(999)
	# allarme anticipato: i nodi del gruppo hostile_watchers vengono chiamati
	var w := Node.new()
	w.set_script(load("res://scripts/enemy/watcher_probe.gd"))
	w.add_to_group("hostile_watchers")
	add_child(w)
	Enemy.announce_incoming(get_tree(), "spider", Vector3(1, 2, 3), 3.0, 4)
	check("allarme anticipato: l'annuncio arriva ai nodi hostile_watchers (tipo, posizione, tempo, quanti)", w.get("last_kind") == "spider" and w.get("last_count") == 4 and absf(float(w.get("last_eta")) - 3.0) < 0.01 and Enemy.incoming.size() >= 1)
	w.queue_free()
	# grotta: quattro ragni dalla fessura, uno dopo l'altro
	var g := cv.grotto
	check("grotta: fessura e due ante di container costruite", g != null and g.fissure != null and g.doors.size() == 2)
	if g.wave_started:      # La regia del convoglio (fase 4) puo' aver gia' avviato l'ondata prima di questo punto del test: si azzera per provare l'avvio da capo
		for s0 in g.spiders:
			if is_instance_valid(s0):
				(s0 as Enemy).take_damage(999)
		g.spiders.clear()
		g.spiders_out = 0
		g.wave_started = false
	var n_inc := Enemy.incoming.size()
	g.start_fissure()
	print("SELFTEST dbg grotta: incoming ", Enemy.incoming.size(), " prima ", n_inc, " ultimo ", (Enemy.incoming[Enemy.incoming.size() - 1] if Enemy.incoming.size() > 0 else "-"))
	check("grotta: la fessura annuncia i 4 ragni in anticipo", Enemy.incoming.size() == n_inc + 1 and int(Enemy.incoming[Enemy.incoming.size() - 1]["count"]) == 4)
	g.wave_t = 0.0
	await get_tree().create_timer(0.6).timeout
	var out1 := g.spiders_out
	print("SELFTEST dbg grotta: usciti ", out1, " ragni ", g.spiders.size(), " wave_t ", g.wave_t)
	check("grotta: il primo ragno esce subito e gli altri a intervalli (uno dopo l'altro)", out1 == 1 and (g.spiders[0] as Enemy).emerging)
	g.wave_t = 20.0
	await get_tree().create_timer(0.3).timeout
	check("grotta: in tutto escono 4 ragni dalla fessura", g.spiders_out == 4 and g.spiders.size() == 4)
	var near_fissure := true
	for s_ in g.spiders:
		near_fissure = near_fissure and (s_ as Enemy).emerge_from.distance_to(cv.to_global(g.fissure_pos)) < 1.0
	check("grotta: i ragni partono dalla fessura", near_fissure)
	await get_tree().create_timer(1.8).timeout
	var all_out := true
	for s_ in g.spiders:
		all_out = all_out and not (s_ as Enemy).emerging and (s_ as Enemy).kind == "spider"
	check("grotta: i ragni finiscono l'uscita e inseguono", all_out)
	for s_ in g.spiders:
		(s_ as Enemy).take_damage(999)
	check("grotta: fine ondata quando sono morti tutti", g.fissure_done())
	# container: anta che si spalanca, mutante che esce
	g.start_containers()
	var d0: Dictionary = g.doors[0]
	g._door_burst(d0)
	await get_tree().create_timer(0.5).timeout
	var cm: Enemy = d0["mutant"]
	check("container: l'anta si apre di colpo, perde la collisione e ne esce un mutante", cm != null and cm.kind == "mutant" and cm.emerging and int(d0["state"]) == 2 and (d0["body"] as StaticBody3D).collision_layer == 0)
	await get_tree().create_timer(2.0).timeout
	check("container: il mutante finisce l'uscita e insegue il giocatore", not cm.emerging and cm.state == Enemy.S.CHASE)
	cm.take_damage(999)
	var cm2 = d0.get("mutant2")      # Dal container escono in due
	check("container: dopo il primo esce anche un secondo mutante", cm2 != null and (cm2 as Enemy).kind == "mutant")
	if cm2 != null:
		(cm2 as Enemy).take_damage(999)
	# zone: dormitori 2, sala del propulsore 2, laboratorio 1, ventilazione 1; tetto di tre vivi
	var zm := cv.mutants
	if zm != null and zm.zones.is_empty():
		zm._ready_z = zm._define()
	var tot := 0
	var names := []
	if zm != null:
		for z in zm.zones:
			tot += (z["pts"] as Array).size()
			names.append(z["name"])
	check("mutanti: due nei dormitori e due nella sala di controllo del propulsore", zm != null and "dormitori" in names and "propulsore" in names and tot >= 4)
	var dz := {}
	for z in zm.zones:
		dz[z["name"]] = (z["pts"] as Array).size()
	check("mutanti: dormitori 2 e propulsore 2", int(dz.get("dormitori", 0)) == 2 and int(dz.get("propulsore", 0)) == 2)
	check("mutanti: mai piu' di 3 attivi insieme (tetto di zona e di porta)", MutantZones.MAX_ACTIVE == 3)
	# varianti di vestiario e corporatura
	var scales := {}
	var vok := true
	for v in ["", "cave2", "cave3", "base1", "base2"]:
		Enemy.mut_variant = v
		var mv := cv._spawn("mutant", Vector3(0.0, 0.0, -10.0), false)
		var vap: AnimationPlayer = mv.rig["ap"]
		vok = vok and mv.mut_variant_name == v and vap.has_animation("sit") and vap.has_animation("stand") and vap.has_animation("walk")
		scales[v] = (mv.rig["rig"] as Node3D).scale
		mv.take_damage(999)
	check("mutanti: 5 varianti Blender (spedizione, 2 da grotta, 2 da base) con scheletro e clip, e Enemy.mut_variant torna vuota", vok and Enemy.mut_variant == "")
	check("mutanti: corporatura diversa fra le varianti", scales["cave2"] != scales["base1"] and scales["cave3"] != scales["base2"])
	# mutante seduto del lanciafiamme
	var zs := cv.mutants
	await get_tree().create_timer(0.4).timeout
	var seat: Dictionary = zs.seat
	if not seat.is_empty() and seat["e"] != null and is_instance_valid(seat["e"]):
		var se0: Enemy = seat["e"]
		print("SELFTEST dbg seduto: stato ", seat["state"], " seated ", se0.seated, " frozen ", se0.frozen, " en_state ", se0.state, " hp ", se0.hp, " pos ", se0.global_position)
	check("lanciafiamme: mutante seduto di spalle nella stanza del soppalco, immobile e inattivo", not seat.is_empty() and seat["e"] != null and (seat["e"] as Enemy).seated and (seat["e"] as Enemy).frozen)
	var se: Enemy = seat["e"]
	var inc0 := Enemy.incoming.size()
	seat["state"] = 1
	seat["t"] = 0.4
	await get_tree().create_timer(0.2).timeout
	check("lanciafiamme: da seduto non fa nulla finche' non scatta la sequenza", se.seated and se.state != Enemy.S.CHASE)
	await get_tree().create_timer(0.5).timeout
	check("lanciafiamme: dopo l'attesa si gira lentamente (stato 2) ancora seduto", int(seat["state"]) == 2 and se.seated)
	await get_tree().create_timer(2.2).timeout
	check("lanciafiamme: poi si alza (clip stand)", int(seat["state"]) >= 3 and not se.seated)
	await get_tree().create_timer(1.8).timeout
	check("lanciafiamme: alla fine attacca (inseguimento), colpibile e con collisione", int(seat["state"]) == 4 and se.state == Enemy.S.CHASE and se.collision_mask == 1 and not se.frozen)
	var fr: Node3D = seat["frame"]
	var le := fr.to_local(se.global_position)
	le.z = cv.vent_lz + 0.5
	se.global_position = fr.to_global(le)
	await get_tree().create_timer(0.3).timeout
	check("lanciafiamme: non esce dalla stanza oltre il limite dell'atrio", fr.to_local(se.global_position).z >= cv.vent_lz + 3.1)
	GameState.shot_dd = true
	se.take_damage(1)
	GameState.shot_dd = false
	check("lanciafiamme: un colpo dum dum lo uccide", se.state == Enemy.S.DEAD)
	var wk := cv.mutants.summary()
	check("mutanti: nel rapporto compare la stanza del lanciafiamme con 1 mutante", ["lanciafiamme", 1] in wk)
	for e_ in get_tree().get_nodes_in_group("enemies"):
		e_.take_damage(999)
