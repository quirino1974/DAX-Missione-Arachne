extends Node
## Scena principale: monta livello 1, giocatore e HUD. Argomenti utili per le prove:
##   --view=N   parte dal punto di vista N      --gas   mostra l'effetto maschera con gas
##   --power    corrente e tessera gia' ottenute  --tour  fa il giro dei punti di vista con screenshot in user://

var level: Node3D
var player: CharacterBody3D
var hud: Control
var view_i := 0
var views: Array = []   # [tubo, s, x, rotazione yaw in gradi, pitch in gradi]
var tour := false
var autofire := false
var fire_t := 0.0
var tour_t := 0.0
var shot_n := 0
var tour_interval := 5.0
var shot_dir := "user://"
var fade: ColorRect
var level_n := 0
var views0: Array = []
var transitioning := false
var flow: DaxFlow = null
var _boot_ld: Control = null          # schermata LOADING a schermo: avvio, ricaricamenti e ingresso in miniera la riusano
var keep_loading := false             # il ripristino di un salvataggio la chiude solo a eroe gia' al suo posto

func _ready() -> void:
	TranslationServer.set_locale("en")      # il gioco e' solo in inglese
	GameState.reset()
	var args: PackedStringArray = LaunchArgs.get_user()
	# in un APK o in una build release gli argomenti di prova sono ignorati (anche il vecchio file args.txt)
	var argfile := "/storage/emulated/0/Android/data/it.dax.godot/files/args.txt"
	print("DAXARGS ", args)
	for a in args:
		if a.begins_with("--no"):
			GameState.flags[a.substr(2)] = true   # --noprobes, --nolamps, --notorchshadow: prove di prestazioni
	var start_level := 0
	for a in args:
		if a.begins_with("--level="):
			start_level = int(a.substr(8))
		elif a == "--selftest":
			start_level = 0 if args.has("--level=0") else 1
	if args.has("--fpsprobe"):      # prova: fps ogni mezzo secondo in console e foto --bootshots=s1,s2 dall'avvio (parte prima della schermata LOADING)
		add_child(load("res://scripts/ui/fps_probe.gd").new())
	# schermata LOADING all'avvio: niente schermo nero mentre si costruisce il livello 0 e si prepara in anticipo la miniera
	if start_level == 0 and ((args.is_empty() and not FileAccess.file_exists(argfile)) or args.has("--intro")):
		_boot_ld = (load("res://scripts/ui/loading_screen.gd") as GDScript).call("attach", self, 90, "LOADING", 0.0)
		await get_tree().process_frame
		await get_tree().process_frame
	player = load("res://scenes/player.tscn").instantiate()
	add_child(player)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	hud = load("res://scenes/hud.tscn").instantiate()
	layer.add_child(hud)
	player.hud = hud
	hud.player = player
	GameState.player_died.connect(_on_died)
	_define_views()
	hud.debug_cb = Callable(self, "next_view")
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fl := CanvasLayer.new()
	fl.layer = 20
	add_child(fl)
	fl.add_child(fade)
	_load_level(start_level)
	if _boot_ld != null:
		# la galleria si costruisce ora, sotto LOADING, a piena velocita': titolo e intro restano fluidi (le pause lunghe del motore non si vedono)
		for i in 8:
			if _pre != null:
				break
			await get_tree().process_frame
		if _pre != null and is_instance_valid(_pre):
			_pre.slice_ms = 45
			var boot_bar: ProgressBar = _boot_ld.get("bar")
			_pre.progress.connect(func(f: float): boot_bar.value = maxf(boot_bar.value, f))
			if not _pre.is_built:
				await _pre.built
		else:
			_boot_ld.set("auto_fill", true)
	Music.set_zone("mine")
	if start_level == 0 and ((LaunchArgs.get_user().is_empty() and not FileAccess.file_exists(argfile)) or args.has("--intro")):
		var resuming := DaxFlow.pending_continue      # RETRY: la schermata resta fino a salvataggio ripristinato
		flow = DaxFlow.install(self, fl)      # pista B: titolo, NEW MISSION/CONTINUE, intro, pausa, salvataggio (scripts/ui/flow.gd)
		if _boot_ld != null and not resuming:
			var bl := _boot_ld
			get_tree().create_timer(0.15).timeout.connect(func(): if is_instance_valid(bl): bl.call("dismiss", 0.8))      # il titolo e' gia' sotto: dissolvenza, nessuno stacco
	var start := 0
	for a in args:
		if a == "--entermine":      # prova: entra in miniera dopo 2 s con la schermata Loading
			get_tree().create_timer(2.0).timeout.connect(func(): _enter_mine())
		elif a.begins_with("--entermine="):      # prova: entra in miniera dopo N secondi (con --prebuild il livello e' gia' costruito)
			get_tree().create_timer(float(a.substr(12))).timeout.connect(func(): _enter_mine())
		elif a == "--torchon":
			GameState.torch_on = true
		elif a.begins_with("--arcade="):      # prova: apre subito un minigioco (nome o numero 0-3)
			var an := a.substr(9)
			var names := ["TENNIS FOR TWO", "SPACE DUEL", "WORM", "MOON LANDING", "TIC-TAC-TOE"]
			if an.is_valid_int():
				an = String(names[int(an) % 5])
			get_tree().create_timer(1.5).timeout.connect(func():
				var ui := ArcadeUI.new()
				ui.path = "user://arcade_test.cfg"
				get_tree().root.add_child(ui)
				ui.open(an))
		elif a == "--settings":      # prova: apre subito il menu impostazioni
			get_tree().create_timer(1.5).timeout.connect(func(): player.hud.settings.open())
		elif a.begins_with("--view="):
			start = int(a.substr(7))
		elif a.begins_with("--scale="):
			get_viewport().scaling_3d_scale = float(a.substr(8))
		elif a.begins_with("--clues="):
			for i in int(a.substr(8)):
				GameState.clues.append(GameState.CLUE_IDS[i])
		elif a.begins_with("--convoy="):
			call_deferred("_convoy_debug", a.substr(9))
		elif a == "--god":
			GameState.god = true
		elif a == "--openkeys":      # prova: diario aperto sulla voce KEYS con due chiavi (una trovata, una usata)
			GameState.key_found("hall2")
			GameState.key_used("hall2")
			GameState.key_found("offices")
			get_tree().create_timer(3.0).timeout.connect(func(): hud.diary.open_at("keys"))
		elif a == "--opendiary":
			call_deferred("_open_diary")
		elif a == "--powered":
			call_deferred("_powered")
		elif a == "--autofire":
			autofire = true
		elif a == "--pistol":
			call_deferred("_use_pistol")
		elif a == "--gas":
			GameState.gas_level = 0.5
			GameState.filter = 0.15
		elif a == "--power":
			GameState.has_card = true
		elif a.begins_with("--tour"):
			tour = true
			if a.begins_with("--tour="):
				tour_interval = float(a.substr(7))
		elif a.begins_with("--shotdir="):
			shot_dir = a.substr(10)
		elif a == "--selftest":
			var st = load("res://scripts/selftest.gd").new()
			st.main = self
			add_child(st)
			st.call_deferred("run")
		elif a == "--nodebug":
			hud.show_debug = false
		elif a == "--nohud":
			hud.visible = false
		elif a == "--perf":
			get_tree().create_timer(10.0).timeout.connect(func():
				RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
				get_tree().create_timer(3.0).timeout.connect(func():
					print("DAXPERF fps=", Engine.get_frames_per_second(), " draw=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " objs=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " cpu_ms=", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " gpu_ms=", RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
					get_tree().quit()))
		elif a == "--dumpdraw":
			get_tree().create_timer(6.0).timeout.connect(_dump_draw)
		elif a == "--tracershot":
			get_tree().create_timer(2.0).timeout.connect(_tracer_shot)
		elif a == "--openbarrier":
			get_tree().create_timer(1.0).timeout.connect(func(): if level.has_method("_open_barrier"): level._open_barrier())
			get_tree().create_timer(4.0).timeout.connect(func(): print("DAXBAR ", level.barrier_pivot.rotation_degrees, " ", level.barrier_open))
		elif a.begins_with("--shotseq="):      # prova: piu' foto a istanti diversi (secondi dall'avvio), file after_<s>.png nella cartella shotdir
			for sq in a.substr(10).split(","):
				var sqs := sq
				get_tree().create_timer(float(sqs)).timeout.connect(func():
					get_viewport().get_texture().get_image().save_png(shot_dir + "/after_" + sqs + ".png")
					print("DAXSHOT seq ", sqs)
					for a2 in args:      # --shotspin=GRADI: dopo ogni foto l'eroe ruota di GRADI (piu' inquadrature in un solo lancio)
						if a2.begins_with("--shotspin="):
							player.yaw += deg_to_rad(float(a2.substr(11))))
		elif a.begins_with("--viewpts="):      # prova: x,y,z,yaw,pitch;... (y = quota piedi): l'eroe va a ciascun punto (ogni 8 s dal 12 s) e fa 4 foto a 90 gradi: viewpt_<k>_<0-3>.png
			var vps := a.substr(10).split(";")
			for vk in vps.size():
				var vp := vps[vk].split(",")
				var vkk := vk
				var t0 := 12.0 + 8.0 * float(vk)
				get_tree().create_timer(t0).timeout.connect(func():
					player.teleport(Vector3(float(vp[0]), float(vp[1]), float(vp[2])), deg_to_rad(float(vp[3])), deg_to_rad(float(vp[4])) if vp.size() > 4 else 0.0))
				for vq in 4:
					var vqq := vq
					get_tree().create_timer(t0 + 2.0 + 1.5 * float(vq)).timeout.connect(func():
						get_viewport().get_texture().get_image().save_png(shot_dir + "/viewpt_%d_%d.png" % [vkk, vqq])
						player.yaw += deg_to_rad(90.0))
		elif a.begins_with("--shotafter="):
			var secs := float(a.substr(12))
			get_tree().create_timer(secs).timeout.connect(func():
				var img := get_viewport().get_texture().get_image()
				img.save_png(shot_dir + "/after.png")
				print("DAXSHOT after")
				if "--nearscan" in args:      # prova: nodi a meno di 9 m dal giocatore (nome e percorso)
					var stk: Array = [get_tree().root]
					while not stk.is_empty():
						var nd: Node = stk.pop_back()
						for ch in nd.get_children():
							stk.append(ch)
						var n3 := nd as Node3D
						if n3 != null and nd is Light3D and (nd as Light3D).is_visible_in_tree() and (nd as Light3D).light_energy > 0.01 and n3.global_position.distance_to(player.global_position) < 14.0:
							print("DAXLIGHT ", nd.get_path(), " ", n3.global_position, " e=", (nd as Light3D).light_energy)
						if n3 != null and n3.global_position.distance_to(player.global_position) < 9.0 and (nd is MeshInstance3D or nd is MultiMeshInstance3D) and (nd as GeometryInstance3D).visible:
							print("DAXNEAR ", nd.get_path(), " ", n3.global_position)
							var mi3 := nd as MeshInstance3D
							if mi3 != null and mi3.mesh != null:
								for si3 in mi3.mesh.get_surface_count():
									var m3: Material = mi3.get_active_material(si3)
									if m3 is BaseMaterial3D and ((m3 as BaseMaterial3D).emission_enabled or (m3 as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED):
										print("DAXLIT ", nd.get_path(), " ", n3.global_position, " emis=", (m3 as BaseMaterial3D).emission_enabled, " unsh=", (m3 as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, " alb=", (m3 as BaseMaterial3D).albedo_color)
									elif m3 is ShaderMaterial:
										print("DAXLIT shader ", nd.get_path(), " ", n3.global_position)
							var mmn := nd as MultiMeshInstance3D
							if mmn != null:
								for mi2 in mmn.multimesh.instance_count:
									var gp2: Vector3 = mmn.global_transform * mmn.multimesh.get_instance_transform(mi2).origin
									if gp2.distance_to(player.global_position) < 9.0:
										print("DAXMM ", mi2, " ", gp2, " dom=", (level.convoy.lab2_sp[mi2] as Array)[6], " loc=", (level.convoy.lab2_sp[mi2] as Array)[0], " nrm=", (level.convoy.lab2_sp[mi2] as Array)[1], " mmglobal=", mmn.global_position)
				for en in get_tree().get_nodes_in_group("enemies"):      # prova: elenca i nemici vivi con posizione e stato
					print("DAXENEMY ", en.kind, " ", en.global_position, " ", en.state)
				if "--noquit" not in args:
					get_tree().create_timer(0.5).timeout.connect(func(): get_tree().quit()))
		elif a == "--slowmo":
			Engine.time_scale = 0.08      # prova visiva: rallenta tutto per vedere la scia dei traccianti
		elif a == "--novsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
		elif a == "--smoothtest":      # Misura della fluidita' dei personaggi (scripts/smooth_probe.gd)
			var sp = load("res://scripts/smooth_probe.gd").new()
			sp.main = self
			add_child(sp)
			get_tree().create_timer(1.0).timeout.connect(sp.run)
		elif a == "--route":
			var rb = load("res://scripts/route_bot.gd").new()
			rb.main = self
			add_child(rb)
			rb.call_deferred("run")
		elif a.begins_with("--secretplay="):      # I segreti giocati con i comandi veri (scripts/secrets_bot.gd)
			var sb = load("res://scripts/secrets_bot.gd").new()
			sb.main = self
			add_child(sb)
			sb.call_deferred("run")
		elif a == "--fullroute":      # Percorso completo a piedi dal titolo al finale (scripts/fullroute_bot.gd)
			var fb = load("res://scripts/fullroute_bot.gd").new()
			fb.main = self
			add_child(fb)
			fb.call_deferred("run")
		elif a == "--escapetest":      # Fuga dal reattore con comandi del giocatore e foto del finale (scripts/escape_bot.gd)
			var eb = load("res://scripts/escape_bot.gd").new()
			eb.main = self
			add_child(eb)
			eb.call_deferred("run")
	_goto(start)
	# prova: --pos=x,z,yaw_gradi mette il giocatore in un punto del livello 0
	for a in args:
		if a.begins_with("--pos=") and level_n == 1:
			var p1 := a.substr(6).split(",")
			if p1.size() >= 3:
				player.teleport(Vector3(float(p1[0]), float(p1[3]) if p1.size() > 3 else 0.15, float(p1[1])), deg_to_rad(float(p1[2])), 0.0)
		if a.begins_with("--gal=") and level_n == 1:
			var pg := a.substr(6).split(",")
			if pg.size() >= 4:
				var tb: Tube = level.tubes[pg[0]]
				var sg := float(pg[1])
				player.teleport(tb.floor_point(sg, float(pg[2]), 0.15), tb.yaw[int((sg - tb.s0) / Tube.DS)] + deg_to_rad(float(pg[3])), 0.0)
		if a.begins_with("--conv=") and level_n == 1 and level.convoy != null:
			var pc := a.substr(7).split(",")
			if pc.size() >= 3:
				var cv: Node3D = level.convoy
				player.teleport(cv.to_global(Vector3(float(pc[0]), 0.15, float(pc[1]))), cv.rotation.y + deg_to_rad(float(pc[2])), deg_to_rad(float(pc[3])) if pc.size() > 3 else 0.0)
				print("DAXCONV convoglio ", cv.global_position, " rot_y ", cv.rotation.y, " macerie ", (cv as Convoy).rubble.global_position, " eroe ", player.global_position)
		if a.begins_with("--aatest=") and level_n == 1 and level.convoy != null:      # prova: porte e cartelli; foto nella cartella indicata
			var aad := a.substr(9)
			get_tree().create_timer(14.0).timeout.connect(func():
				var aat = load("res://scripts/aa_test.gd")
				await aat.run(self, aad)
				get_tree().quit(aat.fails))
		if a.begins_with("--aftest=") and level_n == 1 and level.convoy != null:      # prova: foto dai punti scelti (AF_SHOTS) e controlli dei cadaveri del racconto
			var afd := a.substr(9)
			get_tree().create_timer(14.0).timeout.connect(func():
				var aft = load("res://scripts/af_test.gd")
				await aft.run(self, afd)
				get_tree().quit(0))
		if a.begins_with("--cadtest=") and level_n == 1 and level.convoy != null:      # prova: foto di ogni cadavere con la torcia
			var cad_d := a.substr(10)
			get_tree().create_timer(14.0).timeout.connect(func():
				var cadt = load("res://scripts/cad_test.gd")
				await cadt.run(self, cad_d)
				get_tree().quit(0))
		if a.begins_with("--dxtest=") and level_n == 1 and level.convoy != null:      # prova: spari a tocco, doppietta, dum dum; foto nella cartella indicata
			var dxd := a.substr(9)
			get_tree().create_timer(14.0).timeout.connect(func():
				var dxt = load("res://scripts/dx_test.gd")
				await dxt.run(self, dxd)
				get_tree().quit(dxt.fails))
		if a.begins_with("--ctrltest=") and level_n == 1 and level.convoy != null:      # prova dei comandi touch: joystick, visuale, FIRE, aiuto alla mira, foto del HUD
			var ctd := a.substr(11)
			get_tree().create_timer(14.0).timeout.connect(func():
				var ct = load("res://scripts/ctrl_test.gd")
				await ct.run(self, ctd)
				get_tree().quit(ct.fails))
		if a == "--resumetest" and level_n == 1 and level.convoy != null:      # prova: dopo il resume (salva, azzera, ripristina) l'arma spara in mensa e altrove
			get_tree().create_timer(14.0).timeout.connect(func():
				var rst = load("res://scripts/resume_test.gd")
				await rst.run(self)
				get_tree().quit(rst.fails))
		if a.begins_with("--ztest=") and level_n == 1 and level.convoy != null:      # prova: foto dell'allarme anticipato, dei compagni in perlustrazione e del secondo drone
			var zdir := a.substr(8)
			get_tree().create_timer(14.0).timeout.connect(func():
				await load("res://scripts/selftest_z.gd").photos_all(self, zdir)
				get_tree().quit())
		if a.begins_with("--spidertest=") and level_n == 1 and level.convoy != null:      # prova: N ragni nell'atrio, foto della camminata e log fps/ragni in dettaglio
			var spp := a.substr(13).split(",")
			var spn := int(spp[0])
			var spd0 := float(spp[1]) if spp.size() > 1 else 5.5
			get_tree().create_timer(12.0).timeout.connect(func(): _spider_test(spn, spd0, spp.size() > 2 and spp[2] == "kill"))
		if a == "--stairwalk" and level_n == 1 and level.convoy != null:      # prova: salita e discesa a piedi della scala della galleria ventilazione, log quota/posizione e foto
			get_tree().create_timer(14.0).timeout.connect(_stair_walk)
		if a == "--doortour" and level_n == 1 and level.convoy != null:      # prova: l'eroe attraversa a piedi ogni porta (varchi, vetri, stagne), 4 foto per porta
			get_tree().create_timer(14.0).timeout.connect(_door_tour)
		if a.begins_with("--pickwalk=") and level_n == 1 and level.convoy != null:      # prova: l'eroe cammina fino a una chiave e la raccoglie; foto prima/durante/dopo
			var pwk := a.substr(11)
			get_tree().create_timer(14.0).timeout.connect(func(): _pick_walk(pwk))
		if a.begins_with("--furntest=") and level_n == 1 and level.convoy != null:      # prova: l'eroe cammina contro l'ostacolo piu' vicino con ogni arma; Rex e Moschito vicino a lui
			var fnm := a.substr(11)
			get_tree().create_timer(14.0).timeout.connect(func(): _furn_test(fnm))
		if a == "--roomshots" and level_n == 1 and level.convoy != null:      # prova: una foto per ogni punto stanza (rivolta verso la direzione piu' libera)
			get_tree().create_timer(14.0).timeout.connect(_room_shots)
		if a.begins_with("--world=") and level_n == 1:      # prova: teletrasporto a coordinate del mondo x,y,z,yaw[,pitch] (y = quota dei piedi)
			var pw := a.substr(8).split(",")
			if pw.size() >= 4:
				get_tree().create_timer(3.0).timeout.connect(func(): player.teleport(Vector3(float(pw[0]), float(pw[1]), float(pw[2])), deg_to_rad(float(pw[3])), deg_to_rad(float(pw[4])) if pw.size() > 4 else 0.0))
		if a.begins_with("--camat="):      # prova (solo con flag): --camat=x,y,z,tx,ty,tz posizione (y = quota piedi) e punto guardato in coordinate mondo; con --camroom=NOME sono invece offset nel sistema locale di quella stanza, relativi al suo punto
			var pca := a.substr(8).split(",")
			if pca.size() >= 6:
				var cam_room := ""
				for a6 in args:
					if String(a6).begins_with("--camroom="):
						cam_room = String(a6).substr(10)
				get_tree().create_timer(3.5).timeout.connect(func():
					var pa := Vector3(float(pca[0]), float(pca[1]), float(pca[2]))
					var pt := Vector3(float(pca[3]), float(pca[4]), float(pca[5]))
					if cam_room != "" and level.convoy != null and (level.convoy as Convoy).room_pts.has(cam_room):
						var rpc: Array = (level.convoy as Convoy).room_pts[cam_room]
						var nd := rpc[0] as Node3D
						var base: Vector3 = rpc[1]
						pa = nd.to_global(base + pa)
						pt = nd.to_global(base + pt)
					var dv := pt - (pa + Vector3(0.0, 1.6, 0.0))
					player.teleport(pa, atan2(-dv.x, -dv.z), atan2(dv.y, Vector2(dv.x, dv.z).length())))
		if a.begins_with("--shells="):      # prova: cartucce di riserva per fucile a pompa e doppietta
			GameState.shells = int(a.substr(9))
		if a.begins_with("--usetest=") and level_n == 1 and level.convoy != null:      # prova: --usetest=PROMPT,punto,volte: va a mano all'oggetto con quel prompt e lo usa, una foto prima e dopo ogni uso
			var ut := a.substr(10).split(",")
			get_tree().create_timer(14.0).timeout.connect(func(): _use_test(ut[0], ut[1], int(ut[2]) if ut.size() > 2 else 1))
		if a == "--primscan" and level_n == 1 and level.convoy != null:      # prova: elenca le mesh primitive (Box/Cylinder/Sphere/Capsule/Quad) rimaste nel livello, non unite in mesh di modelli
			get_tree().create_timer(16.0).timeout.connect(_prim_scan)
		if a == "--signscan" and level_n in [0, 1]:      # prova: ogni cartello deve avere una superficie dietro (raggio sul retro entro 0,3 m) oppure essere su palo con base
			get_tree().create_timer(16.0).timeout.connect(_sign_scan)
		if a == "--bandscan" and level_n == 1 and level.convoy != null:      # prova: porte con una fascia/zoccolo di altre mesh sovrapposto
			get_tree().create_timer(16.0).timeout.connect(_band_scan)
		if a.begins_with("--colldump=") and level_n == 1:      # prova: cosa regge Rex quando fluttua
			var cd_spec := a.substr(11)
			get_tree().create_timer(14.0).timeout.connect(func(): _coll_dump(cd_spec))
		if a == "--penscan" and level_n == 1 and level.convoy != null:      # prova: nemici, ragni, oggetti raccoglibili e istanze di MultiMesh la cui posizione cade dentro un solido statico
			get_tree().create_timer(16.0).timeout.connect(_pen_scan)
		if a == "--textscan" and level_n == 1 and level.convoy != null:      # prova: scritte il cui volume tocca il retro di una superficie sottile (testo specchiato sull'altro lato)
			get_tree().create_timer(16.0).timeout.connect(_text_scan)
		if a == "--gate" and level_n == 1 and level.convoy != null:      # prova: breccia e portone del bunker gia' aperti
			var cvg: Convoy = level.convoy
			get_tree().create_timer(1.0).timeout.connect(func():
				if is_instance_valid(cvg):
					cvg._open_breach(Vector3.ZERO)
					cvg.debug_gate_open())
		if a.begins_with("--wpn="):      # prova: arma in mano (double, dagger, shotgun)
			var wn := a.substr(6)
			get_tree().create_timer(1.0).timeout.connect(func():
				match wn:
					"double":
						GameState.has_double = true
						GameState.mags[GameState.Weapon.DOUBLE] = 2
						GameState.weapon = GameState.Weapon.DOUBLE
					"flame":
						GameState.has_flame = true
						GameState.mags[GameState.Weapon.FLAME] = 100
						GameState.fuel = 200
						GameState.weapon = GameState.Weapon.FLAME
					"m60":
						GameState.has_m60 = true
						GameState.mags[GameState.Weapon.M60] = 100
						GameState.belts = 200
						GameState.weapon = GameState.Weapon.M60
					"smg":      # Coppia di SMG in mano (30+30 colpi, scorta 2000 per le prove di fuoco continuo)
						GameState.has_smg = true
						GameState.smg_l = GameState.SMG_MAG
						GameState.smg_r = GameState.SMG_MAG
						GameState.smg_sync()
						GameState.reserve = 2000
						GameState.weapon = GameState.Weapon.SMG
					"magnum":      # Due revolver .44
						GameState.has_magnum = true
						GameState.mag44_l = GameState.CYL_MAG
						GameState.mag44_r = GameState.CYL_MAG
						GameState.magnum_sync()
						GameState.r44 = 120
						GameState.weapon = GameState.Weapon.MAGNUM
					"fifty":      # Pistole .50
						GameState.has_fifty = true
						GameState.mag50_l = GameState.FIFTY_CLIP
						GameState.mag50_r = GameState.FIFTY_CLIP
						GameState.fifty_sync()
						GameState.r50 = 140
						GameState.weapon = GameState.Weapon.FIFTY
					"launcher":
						GameState.has_launcher = true
						GameState.mags[GameState.Weapon.LAUNCHER] = 6
						GameState.grenades = 40
						GameState.weapon = GameState.Weapon.LAUNCHER
					"pistol":
						GameState.weapon = GameState.Weapon.PISTOL
					"rifle":
						GameState.weapon = GameState.Weapon.RIFLE
					"dagger":
						GameState.has_dagger = true
						GameState.weapon = GameState.Weapon.DAGGER
					"shotgun":
						GameState.has_shotgun = true
						GameState.mags[GameState.Weapon.SHOTGUN] = 6
						GameState.weapon = GameState.Weapon.SHOTGUN
				GameState.weapon_changed.emit()
				GameState.changed.emit())
		if a == "--dmap":      # prova: mappa del drone aperta
			get_tree().create_timer(7.0).timeout.connect(func(): GameState.drone_map_open = true)
		if a.begins_with("--lookat="):      # prova: si porta davanti a una scritta (testo con _ al posto degli spazi) e la guarda; riprova ogni secondo finche' esiste
			var want := a.substr(9).replace("_", " ")
			var ldist := 4.5
			for a2 in LaunchArgs.get_user():
				if String(a2).begins_with("--lookdist="):
					ldist = float(String(a2).substr(11))
			get_tree().create_timer(5.0).timeout.connect(_look_try.bind(want, ldist, 0))
		if a == "--dogfront":
			Dog999.debug_front = true
		if a == "--doff":      # prova: modalita' offensiva del drone attiva
			GameState.drone_offensive = true
		if a == "--labon" and level_n == 1 and level.convoy != null:
			var cvl: Convoy = level.convoy
			get_tree().create_timer(1.0).timeout.connect(func(): if is_instance_valid(cvl): cvl.debug_lab_on())
		if a == "--opendoors" and level_n == 1 and level.convoy != null:      # prova: tutte le chiavi, porte aperte, luci accese
			var cvo: Convoy = level.convoy
			get_tree().create_timer(1.5).timeout.connect(func(): if is_instance_valid(cvo): cvo.debug_open_all())
		if a.begins_with("--room=") and level_n == 1 and level.convoy != null:      # prova: teletrasporto al centro di una stanza (bagni, spogliatoio, control, lab, quadri, officina)
			var cvr: Convoy = level.convoy
			var rnm := a.substr(7)
			get_tree().create_timer(3.0).timeout.connect(func():
				if is_instance_valid(cvr):
					var rg: Variant = cvr.room_global(rnm)
					if rg != null:
						var ryaw := 0.0
						var rpit := 0.0
						for a3 in args:
							if String(a3).begins_with("--roomyaw="):
								ryaw = float(String(a3).substr(10))
							if String(a3).begins_with("--roompitch="):
								rpit = float(String(a3).substr(12))
						var roff := Vector3.ZERO
						var rloc := Vector3(1e9, 0.0, 0.0)
						for a5 in args:
							if String(a5).begins_with("--roomloc="):      # prova: coordinate locali x,y,z nel nodo della stanza
								var rl := String(a5).substr(10).split(",")
								rloc = Vector3(float(rl[0]), float(rl[1]), float(rl[2]))
						for a4 in args:
							if String(a4).begins_with("--roomoff="):
								var ro := String(a4).substr(10).split(",")
								roff = Vector3(float(ro[0]), 0.0, float(ro[1]))
						if rloc.x < 1e8:
							rg = (cvr.room_pts[rnm][0] as Node3D).to_global(rloc)
						player.teleport((rg as Vector3) + roff, deg_to_rad(ryaw), deg_to_rad(rpit))
						print("DAXROOM ", rnm, " ", rg, " local ", cvr.room_pts[rnm][1])
					else:
						print("DAXROOM ignota ", rnm))
		if a == "--closeglass" and level_n == 1 and level.convoy != null:      # prova: chiude la porta a vetri della sala controllo del reattore
			var cvg: Convoy = level.convoy
			get_tree().create_timer(5.0).timeout.connect(func(): if is_instance_valid(cvg) and cvg.reactor != null: cvg.reactor.close_glass())
		if a.begins_with("--sw=") and level_n == 1 and level.convoy != null:      # prova: aziona interruttori della sala radio dopo 8 s
			var cvs: Convoy = level.convoy
			var swn := a.substr(5).split(",")
			get_tree().create_timer(8.0).timeout.connect(func(): if is_instance_valid(cvs): cvs.debug_sw(swn))
		if a == "--breach" and level_n == 1 and level.convoy != null:      # prova: varco gia' aperto (macerie rimosse), niente esplosione da attendere
			var cvb: Convoy = level.convoy
			get_tree().create_timer(1.0).timeout.connect(func(): if is_instance_valid(cvb): cvb._open_breach(Vector3.ZERO))
		if a.begins_with("--pos=") and level_n == 0:
			var pp := a.substr(6).split(",")
			if pp.size() >= 2:
				var px := float(pp[0])
				var pz := float(pp[1])
				var yw := float(pp[2]) if pp.size() > 2 else 0.0
				player.teleport(Vector3(px, level.height(px, pz) + 0.15, pz), deg_to_rad(yw), deg_to_rad(float(pp[3])) if pp.size() > 3 else 0.0)

## prova (--pickwalk=tipo): parte a 3 m dalla chiave, cammina verso di lei con lo stick e la prende; foto a 3 m, a 1,2 m e dopo la raccolta
func _pick_walk(kind: String) -> void:
	var tgt: Pickup = null
	for n in get_tree().get_nodes_in_group("pickups"):
		var pk := n as Pickup
		if pk != null and pk.kind == kind and not pk.taken:
			tgt = pk
			break
	if tgt == null:
		print("PICKWALK nessuna chiave ", kind)
		get_tree().quit()
		return
	var gp := tgt.global_position
	var best := Vector3.ZERO
	var okp := false
	for ang in [0.0, 90.0, 180.0, 270.0, 45.0, 135.0, 225.0, 315.0]:
		var v := Vector3(sin(deg_to_rad(ang)), 0, cos(deg_to_rad(ang)))
		var q := PhysicsRayQueryParameters3D.create(gp + Vector3(0, 0.3, 0), gp + Vector3(0, 0.3, 0) + v * 3.0)
		if player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			best = gp + v * 3.0
			okp = true
			break
	if not okp:
		best = gp + Vector3(3, 0, 0)
	var fy := gp.y - 1.35 + 0.15
	player.teleport(Vector3(best.x, fy, best.z), atan2(-(gp.x - best.x), -(gp.z - best.z)), deg_to_rad(-12.0))
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(shot_dir + "/pick_0.png")
	print("PICKWALK start d=%.2f key=%s" % [Vector2(gp.x - player.global_position.x, gp.z - player.global_position.z).length(), str(gp)])
	hud.move_vec = Vector2(0, -1)
	var t := 0.0
	var shot1 := false
	while t < 10.0 and is_instance_valid(tgt) and not tgt.taken:
		var d := Vector2(gp.x - player.global_position.x, gp.z - player.global_position.z)
		player.yaw = lerp_angle(player.yaw, atan2(-d.x, -d.y), 0.5)
		if not shot1 and d.length() < 2.6:
			get_viewport().get_texture().get_image().save_png(shot_dir + "/pick_1.png")
			shot1 = true
		await get_tree().create_timer(0.05).timeout
		t += 0.05
	hud.move_vec = Vector2.ZERO
	print("PICKWALK taken=", (not is_instance_valid(tgt)) or tgt.taken, " reactor_key=", level.convoy.reactor_key, " t=", t, " d=", Vector2(gp.x - player.global_position.x, gp.z - player.global_position.z).length())
	await get_tree().create_timer(0.7).timeout
	get_viewport().get_texture().get_image().save_png(shot_dir + "/pick_2.png")
	get_tree().quit()

## prova (--furntest=punto): dal punto della stanza si volta verso l'ostacolo piu' vicino (raggio a 1,0 m), si mette a 2,0 m e cammina contro di esso con ogni arma; una foto per arma + posizioni di Rex e Moschito
func _furn_test(pt: String) -> void:
	var cv: Convoy = level.convoy
	var rg: Variant = cv.room_global(pt)
	if rg == null:
		print("FURN punto ignoto ", pt)
		get_tree().quit()
		return
	var p0: Vector3 = rg
	var ds := player.get_world_3d().direct_space_state
	var best_d := 99.0
	var best_v := Vector3.ZERO
	for i in 16:
		var v := Vector3(sin(TAU * float(i) / 16.0), 0, cos(TAU * float(i) / 16.0))
		var q := PhysicsRayQueryParameters3D.create(p0 + Vector3(0, 0.6, 0), p0 + Vector3(0, 0.6, 0) + v * 7.0)
		q.exclude = [player.get_rid()]
		var h := ds.intersect_ray(q)
		if not h.is_empty():
			var dd: float = (h["position"] as Vector3).distance_to(p0 + Vector3(0, 0.6, 0))
			if dd > 2.2 and dd < best_d and String(h["collider"].name) == "Collisione":
				best_d = dd
				best_v = v
	print("FURN ostacolo a %.2f m dir %s" % [best_d, str(best_v)])
	if best_v != Vector3.ZERO:
		var qq := PhysicsRayQueryParameters3D.create(p0 + Vector3(0, 0.6, 0), p0 + Vector3(0, 0.6, 0) + best_v * 7.0)
		qq.exclude = [player.get_rid()]
		print("FURN mobile: ", ds.intersect_ray(qq)["collider"].get_parent().name)
	if best_v == Vector3.ZERO:
		get_tree().quit()
		return
	var st := p0 + best_v * (best_d - 2.0)
	player.teleport(Vector3(st.x, p0.y, st.z), atan2(-best_v.x, -best_v.z), 0.0)
	GameState.has_double = true
	GameState.has_shotgun = true
	GameState.has_m60 = true
	GameState.has_flame = true
	GameState.has_dagger = true
	var wl := [["pistol", GameState.Weapon.PISTOL], ["rifle", GameState.Weapon.RIFLE], ["shotgun", GameState.Weapon.SHOTGUN], ["double", GameState.Weapon.DOUBLE], ["m60", GameState.Weapon.M60], ["flame", GameState.Weapon.FLAME], ["dagger", GameState.Weapon.DAGGER]]
	var n := 0
	for w in wl:
		GameState.weapon = w[1]
		GameState.weapon_changed.emit()
		player.teleport(Vector3(st.x, p0.y, st.z), atan2(-best_v.x, -best_v.z), 0.0)
		await get_tree().create_timer(0.6).timeout
		hud.move_vec = Vector2(0, -1)
		var tw := 0.0
		while tw < 3.0 and (player.global_position - p0).dot(best_v) < best_d - 1.15:
			await get_tree().create_timer(0.05).timeout
			tw += 0.05
		hud.move_vec = Vector2.ZERO
		await get_tree().create_timer(0.4).timeout
		get_viewport().get_texture().get_image().save_png("%s/furn_%d.png" % [shot_dir, n])
		hud.move_vec = Vector2(0, -1)
		await get_tree().create_timer(1.6).timeout
		hud.move_vec = Vector2.ZERO
		var cam3 := Camera3D.new()
		level.add_child(cam3)
		var side := best_v.cross(Vector3.UP)
		cam3.global_position = player.global_position + Vector3(0, 2.3, 0) - best_v * 1.9 + side * 1.6
		cam3.look_at(player.global_position + best_v * 1.2 + Vector3(0, 0.7, 0), Vector3.UP)
		cam3.fov = 75.0
		cam3.current = true
		await get_tree().create_timer(0.3).timeout
		get_viewport().get_texture().get_image().save_png("%s/furn3_%d.png" % [shot_dir, n])
		cam3.queue_free()
		player.cam.current = true
		var dgs := get_tree().get_first_node_in_group("dog999")
		var drs := get_tree().get_nodes_in_group("drone")
		print("FURN %s hero d_obst=%.2f wall_k=%.2f rex=%s dist=%.2f" % [w[0], (player.global_position - p0).dot(best_v) + 0.0, player.wall_k, "-" if dgs == null else str((dgs as Node3D).global_position), 0.0 if dgs == null else (dgs as Node3D).global_position.distance_to(player.global_position)])
		n += 1
	get_tree().quit()

## prova (--roomshots): per ogni punto stanza di convoy.room_pts una foto, rivolta verso la direzione con piu' spazio davanti
func _room_shots() -> void:
	var cv: Convoy = level.convoy
	var names: Array = cv.room_pts.keys()
	names.sort()
	var four := false
	for a6 in LaunchArgs.get_user():
		if String(a6).begins_with("--roomsel="):
			names = String(a6).substr(10).split(",")
			four = true      # con --roomsel: quattro foto per punto (0, 90, 180, 270 gradi)
	var ds := player.get_world_3d().direct_space_state
	var k := 0
	for nm in names:
		var rg: Variant = cv.room_global(String(nm))
		if rg == null:
			continue
		var p0: Vector3 = rg
		var bd := -1.0
		var bv := Vector3(0, 0, -1)
		for i in 12:
			var v := Vector3(sin(TAU * float(i) / 12.0), 0, cos(TAU * float(i) / 12.0))
			var q := PhysicsRayQueryParameters3D.create(p0 + Vector3(0, 1.4, 0), p0 + Vector3(0, 1.4, 0) + v * 12.0)
			q.exclude = [player.get_rid()]
			var h := ds.intersect_ray(q)
			var dd := 12.0 if h.is_empty() else (h["position"] as Vector3).distance_to(p0 + Vector3(0, 1.4, 0))
			if dd > bd:
				bd = dd
				bv = v
		if four:
			for qy in 4:
				player.teleport(p0, deg_to_rad(90.0 * float(qy)), deg_to_rad(-8.0))
				await get_tree().create_timer(1.2).timeout
				get_viewport().get_texture().get_image().save_png("%s/room_%s_%d.png" % [shot_dir, String(nm), qy])
			k += 1
			continue
		player.teleport(p0, atan2(-bv.x, -bv.z), deg_to_rad(-4.0))
		await get_tree().create_timer(1.3).timeout
		get_viewport().get_texture().get_image().save_png("%s/room_%s.png" % [shot_dir, String(nm)])
		k += 1
	print("ROOMSHOTS ", k)
	get_tree().quit()

## prova (--usetest): parte dal punto stanza, cammina con lo stick fino all'interattivo con quel prompt (nome grezzo, es. LBL_VENT_CONSOLE), lo usa `n` volte con una foto dopo ciascun uso
func _use_test(prompt: String, pt: String, n: int) -> void:
	var cv: Convoy = level.convoy
	var rg: Variant = cv.room_global(pt)
	if rg != null:
		player.teleport(rg as Vector3, 0.0, 0.0)
	await get_tree().create_timer(1.0).timeout
	var best: Node3D = null
	var bd := 1e9
	for it in get_tree().get_nodes_in_group("interactables"):
		if it.prompt == prompt:
			var dd: float = it.global_position.distance_to(player.global_position)
			if dd < bd:
				bd = dd
				best = it
	if best == null:
		print("USETEST nessun interattivo ", prompt)
		get_tree().quit()
		return
	var t := 0.0
	while t < 20.0 and player.current_interact != best:
		var d := Vector2(best.global_position.x - player.global_position.x, best.global_position.z - player.global_position.z)
		player.yaw = lerp_angle(player.yaw, atan2(-d.x, -d.y), 0.5)
		hud.move_vec = Vector2(0, -1) if d.length() > float(best.reach) * 0.6 else Vector2.ZERO
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	hud.move_vec = Vector2.ZERO
	print("USETEST raggiunto=", player.current_interact == best, " t=", t, " d=", best.global_position.distance_to(player.global_position))
	var k := 0
	while k < n:
		get_viewport().get_texture().get_image().save_png("%s/use_%d_prima.png" % [shot_dir, k])
		player.do_interact()
		await get_tree().create_timer(2.0).timeout
		get_viewport().get_texture().get_image().save_png("%s/use_%d_dopo.png" % [shot_dir, k])
		print("USETEST uso ", k, " vent_mode=", cv.vent_mode if "vent_mode" in cv else -1)
		k += 1
	get_tree().quit()

## prova (--primscan): scrive in primscan.txt (shot_dir) ogni MeshInstance3D con mesh primitiva: classe, dimensioni, posizione, percorso; le mesh dei modelli .glb sono ArrayMesh e non compaiono
func _prim_scan() -> void:
	var rows: Array = []
	var flat_n := 0
	for mi in level.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		var cls := m.get_class()
		if cls in ["BoxMesh", "CylinderMesh", "SphereMesh", "CapsuleMesh", "QuadMesh", "PlaneMesh", "PrismMesh", "TorusMesh"]:
			var mat: Material = (mi as MeshInstance3D).material_override
			var lsz: Vector3 = m.get_aabb().size
			var flat := cls == "QuadMesh" or cls == "PlaneMesh"      # piano con immagine/decal: non e' un oggetto
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and minf(lsz.x, minf(lsz.y, lsz.z)) < 0.06:
				flat = true      # vetro / pellicola sottile trasparente
			if mat is ShaderMaterial:      # coni di luce volumetrici e altri effetti a shader: non sono oggetti
				flat = true
			if flat:
				flat_n += 1
				continue
			var bb: AABB = (mi as MeshInstance3D).global_transform * m.get_aabb()
			var pth := String((mi as Node).get_path())
			rows.append("%s size=(%.2f,%.2f,%.2f) at=(%.1f,%.1f,%.1f) vis=%s %s" % [cls, bb.size.x, bb.size.y, bb.size.z, bb.get_center().x, bb.get_center().y, bb.get_center().z, str((mi as Node3D).is_visible_in_tree()), pth])
	var f := FileAccess.open(shot_dir + "/primscan.txt", FileAccess.WRITE)
	for r in rows:
		f.store_line(r)
	f.close()
	print("PRIMSCAN ", rows.size(), " (oggetti; esclusi ", flat_n, " piani con immagine o vetri sottili)")
	get_tree().quit()

## prova (--signscan): cartelli (nodi sign_*, safety_post, hazard_sign, Cartello*); i cartelli a parete guardano +Z locale, il retro e' -Z: raggio all'indietro entro 0,3 m. Su palo (safety_post, hazard_sign) basta il pavimento sotto
## Numero di cartelli sospesi (nessuna superficie dietro entro 0,3 m e non su palo) del livello corrente; usato dal selftest
func sign_floating_count() -> int:
	var r := _sign_rows()
	for row in r[1]:
		if String(row).begins_with("SOSPESO"):
			print("SELFTEST cartello sospeso: ", String(row).left(260))
	return int(r[2])

func _sign_scan() -> void:
	var sr := _sign_rows()
	var n: int = sr[0]
	var rows: Array = sr[1]
	rows.sort()
	var f := FileAccess.open(shot_dir + "/signscan.txt", FileAccess.WRITE)
	f.store_line("cartelli controllati: %d, sospesi: %d" % [n, sr[2]])
	for r in rows:
		f.store_line(r)
	f.close()
	print("SIGNSCAN ", n)
	get_tree().quit()

## restituisce [numero controllati, righe, numero sospesi]
func _sign_rows() -> Array:
	var rows: Array = []
	var n := 0
	var ds := player.get_world_3d().direct_space_state
	for nd in level.find_children("*", "Node3D", true, false):
		var nm := String(nd.name)
		var base := nm.rstrip("0123456789@_")
		if not (nm.begins_with("sign_") or nm.begins_with("safety_post") or nm.begins_with("hazard_sign") or nm.begins_with("Cartello")):
			continue
		if nd.get_child_count() == 0 and not (nd is MeshInstance3D):
			continue
		var par := nd.get_parent()
		if par != null and (String(par.name).begins_with("sign_") or String(par.name).begins_with("safety_post")):
			continue      # sotto-nodo dello stesso modello
		if not (nd as Node3D).is_visible_in_tree():
			continue      # cartello/lampada nascosto perche' senza parete (WALLSNAP): non e' piu' sospeso a vista
		n += 1
		var gp := (nd as Node3D).global_position
		var back := (nd as Node3D).global_transform.basis.z * -1.0      # retro del cartello (fronte verso +Z)
		var qb := PhysicsRayQueryParameters3D.create(gp, gp + back.normalized() * 0.3)
		var hb := ds.intersect_ray(qb)
		if hb.is_empty():      # cartello montato con la faccia verso -Z locale: prova anche l'altro verso (la parete puo' stare dietro l'altra faccia)
			var qb2 := PhysicsRayQueryParameters3D.create(gp, gp - back.normalized() * 0.3)
			hb = ds.intersect_ray(qb2)
		var qd := PhysicsRayQueryParameters3D.create(gp + Vector3(0, 0.8, 0), gp + Vector3(0, -3.0, 0))
		var hd := ds.intersect_ray(qd)
		var on_post := nm.begins_with("safety_post") or nm.begins_with("hazard_sign") or nm.begins_with("Cartello")
		var st := "ok parete" if not hb.is_empty() else ("ok su palo" if on_post and not hd.is_empty() and gp.y - (hd["position"] as Vector3).y < 1.8 else "SOSPESO")
		var diag := " yaw=%.0f" % rad_to_deg((nd as Node3D).global_rotation.y) if st != "SOSPESO" else ""
		if st == "SOSPESO":      # diagnosi: distanza della prima superficie nelle 6 direzioni (entro 1,5 m) e rotazione del cartello
			for dv in [["+x", Vector3.RIGHT], ["-x", Vector3.LEFT], ["+z", Vector3.BACK], ["-z", Vector3.FORWARD], ["+y", Vector3.UP], ["-y", Vector3.DOWN]]:
				var hh := ds.intersect_ray(PhysicsRayQueryParameters3D.create(gp, gp + (dv[1] as Vector3) * 1.5))
				if not hh.is_empty():
					diag += " %s=%.2f(%s)" % [dv[0], gp.distance_to(hh["position"]), String((hh["collider"] as Node).name)]
			diag += " yaw=%.0f" % rad_to_deg((nd as Node3D).global_rotation.y)
		rows.append("%s %s at=(%.1f,%.1f,%.1f) %s %s%s" % [st, nm, gp.x, gp.y, gp.z, "dietro a %.2f m" % gp.distance_to(hb["position"]) if not hb.is_empty() else "", str(nd.get_path()), diag])
	return [n, rows, rows.filter(func(r): return String(r).begins_with("SOSPESO")).size()]

## prova (bandscan): per ogni porta ("Porta*"/"*Door*" con mesh) elenca le fasce basse (zoccoli, battiscopa, strisce: facce verticali alte meno di 0,9 m dal pavimento) di ALTRE mesh che le passano davanti o dentro il varco
func _band_scan() -> void:
	var rows: Array = []
	var doors: Array = []
	var meshes: Array = level.find_children("*", "MeshInstance3D", true, false)
	for nd in level.find_children("*", "Node3D", true, false):
		var nm := String(nd.name)
		if not (nm.begins_with("Porta") or nm.begins_with("door") or nm.begins_with("Door") or nm.begins_with("nuke")):
			continue
		if nd is MeshInstance3D or (nd as Node3D).get_child_count() == 0:
			continue
		if String(nd.get_parent().name).begins_with("Porta"):
			continue
		var bb := AABB()
		var first := true
		for m in nd.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
			bb = ab if first else bb.merge(ab)
			first = false
		if first or bb.size.y < 1.2:
			continue
		doors.append([nd, bb])
	for d in doors:
		var dn: Node = d[0]
		var bb: AABB = d[1]
		var zone := bb.grow(0.3)
		var fy := bb.position.y
		var seen := {}
		for m in meshes:
			var mi := m as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree() or dn.is_ancestor_of(mi):
				continue
			var gab: AABB = mi.global_transform * mi.mesh.get_aabb()
			if not gab.intersects(zone):
				continue
			var hits := 0
			for sidx in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(sidx)
				if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
					continue
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx: Variant = arr[Mesh.ARRAY_INDEX]
				var tcount: int = (idx.size() if idx != null and idx.size() > 0 else vs.size()) / 3
				for t in tcount:
					var tri: Array = []
					for k in 3:
						var vi: int = idx[t * 3 + k] if (idx != null and idx.size() > 0) else t * 3 + k
						tri.append(mi.global_transform * vs[vi])
					var nrm: Vector3 = ((tri[1] - tri[0]).cross(tri[2] - tri[0])).normalized()
					if absf(nrm.y) > 0.3:
						continue
					var ymin := minf(tri[0].y, minf(tri[1].y, tri[2].y))
					var ymax := maxf(tri[0].y, maxf(tri[1].y, tri[2].y))
					if ymin < fy - 0.1 or ymax > fy + 0.95 or ymax - ymin < 0.05:
						continue
					var cen: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
					if zone.has_point(Vector3(cen.x, bb.get_center().y, cen.z)):
						hits += 1
			if hits > 0:
				var col := ""
				var mat: Material = mi.material_override if mi.material_override != null else mi.get_active_material(0)
				if mat is StandardMaterial3D:
					col = str((mat as StandardMaterial3D).albedo_color)
				seen[String(mi.get_path())] = [hits, col]
		for k in seen:
			rows.append("FASCIA %s door_at=(%.1f,%.1f,%.1f) size=(%.1f,%.1f,%.1f) mesh=%s facce=%d colore=%s" % [dn.name, bb.get_center().x, fy, bb.get_center().z, bb.size.x, bb.size.y, bb.size.z, k, seen[k][0], seen[k][1]])
	rows.sort()
	var f := FileAccess.open(shot_dir + "/bandscan.txt", FileAccess.WRITE)
	f.store_line("porte controllate: %d, con fasce sovrapposte: %d" % [doors.size(), rows.size()])
	for r in rows:
		f.store_line(r)
	f.close()
	print("BANDSCAN porte ", doors.size(), " fasce ", rows.size())
	get_tree().quit()

## prova (--colldump=x,y,z;...): elenca tutti i corpi fisici che toccano una sfera di 0,7 m attorno al punto e tutte le superfici attraversate da un raggio verticale (da +2 a -3 m); serve a trovare cosa regge Rex quando "fluttua"
func _coll_dump(spec: String) -> void:
	var ds := player.get_world_3d().direct_space_state
	for pt in spec.split(";"):
		var c := pt.split(",")
		var pos := Vector3(float(c[0]), float(c[1]), float(c[2]))
		print("COLLDUMP punto ", pos)
		var sq := PhysicsShapeQueryParameters3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.7
		sq.shape = sp
		sq.transform = Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.3, 0))
		for h in ds.intersect_shape(sq, 16):
			var co := h["collider"] as Node
			var pn := String(co.get_parent().name) if co.get_parent() != null else ""
			var lay := (co as CollisionObject3D).collision_layer if co is CollisionObject3D else 0
			print("  corpo ", co.name, " / ", pn, " classe ", co.get_class(), " layer ", lay, " path ", co.get_path())
		var from := pos + Vector3(0, 2.0, 0)
		var excl: Array = []
		for k in 8:
			var q := PhysicsRayQueryParameters3D.create(from, pos + Vector3(0, -3.0, 0))
			q.exclude = excl
			q.hit_from_inside = true
			var hr := ds.intersect_ray(q)
			if hr.is_empty():
				break
			var hp: Vector3 = hr["position"]
			print("  raggio hit y=%.2f dy=%.2f n=(%.2f,%.2f,%.2f) %s/%s" % [hp.y, hp.y - pos.y, (hr["normal"] as Vector3).x, (hr["normal"] as Vector3).y, (hr["normal"] as Vector3).z, (hr["collider"] as Node).name, (hr["collider"] as Node).get_parent().name])
			excl.append(hr["rid"])
	get_tree().quit()

## prova (--penscan): per ogni nemico vivo, nodo "life_forms", Pickup e istanza di MultiMesh (ragni, pipistrelli, ecc.) controlla se il punto cade dentro un collider statico (muro, pannello, mobile); scrive penscan.txt
func _pen_scan() -> void:
	var rows: Array = []
	var space := player.get_world_3d().direct_space_state
	var n := 0
	var pts: Array = []      # [descrizione, punto]
	for e in get_tree().get_nodes_in_group("enemies"):
		pts.append(["enemy " + str(e.kind) + " " + str(e.get_path()), (e as Node3D).global_position + Vector3(0, 0.25, 0)])
	for lf in get_tree().get_nodes_in_group("life_forms"):
		if level.convoy != null and lf in level.convoy.lab_spider_nodes:
			continue      # ragnetti dentro i terrari di vetro del lab: ammessi (volume chiuso apposta)
		pts.append(["life " + str(lf.get_path()), (lf as Node3D).global_position + Vector3(0, 0.05, 0)])
	for pk in level.find_children("*", "Pickup", true, false):
		pts.append(["pickup " + str(pk.get_path()), (pk as Node3D).global_position + Vector3(0, 0.15, 0)])
	for mmn in level.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mmn as MultiMeshInstance3D
		if mmi.multimesh == null or String(mmi.name).begins_with(("Ciotto")) or String(mmi.name).begins_with("Blocchi") or String(mmi.name).begins_with("Erba") or String(mmi.name).begins_with("Binari"):
			continue      # sassi, erba e traversine posati sul terreno: non sono fauna ne' arredo
		for i in mmi.multimesh.instance_count:
			var tf: Transform3D = mmi.multimesh.get_instance_transform(i)
			if tf.basis.get_scale().length() < 0.001:
				continue
			pts.append(["mm " + str(mmi.get_path()) + " #" + str(i), mmi.global_transform * tf.origin])
	for pr in pts:
		n += 1
		var q := PhysicsPointQueryParameters3D.new()
		q.position = pr[1]
		q.collide_with_bodies = true
		q.collision_mask = 0xFFFFFFFF
		var hits := space.intersect_point(q, 4)
		for h in hits:
			var col: Object = h["collider"]
			if col is StaticBody3D:
				rows.append("%s at=(%.2f,%.2f,%.2f) dentro %s" % [pr[0], pr[1].x, pr[1].y, pr[1].z, str((col as Node).get_path())])
				break
	var f := FileAccess.open(shot_dir + "/penscan.txt", FileAccess.WRITE)
	f.store_line("controllati %d punti, dentro solidi: %d" % [n, rows.size()])
	for r in rows:
		f.store_line(r)
	f.close()
	print("PENSCAN controllati ", n, " dentro solidi ", rows.size())
	get_tree().quit()

## prova (--textscan): per ogni Decal di testo, raggio dal fondo del volume verso la scritta: se colpisce una faccia rivolta al contrario del lettore dentro il volume, il testo compare specchiato sul retro
func _text_scan() -> void:
	var rows: Array = []
	var meshes: Array = level.find_children("*", "MeshInstance3D", true, false)
	var n := 0
	for d in level.find_children("*", "Decal", true, false):
		var dc := d as Decal
		if not (dc.name == "Scritta" or str(dc.name).begins_with("Stencil_")):
			continue
		n += 1
		var inv := dc.global_transform.affine_inverse()
		var gb := dc.global_transform.basis
		var pdir := (-gb.y).normalized()
		var half := dc.size * 0.5
		var box := dc.global_transform * AABB(-half, dc.size)
		var bad := 0
		var who := ""
		for m in meshes:
			var mi := m as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var gaabb: AABB = mi.global_transform * mi.mesh.get_aabb()
			if not gaabb.intersects(box):
				continue
			var fc := mi.mesh.get_faces()
			if fc.size() > 6000 * 3:
				continue
			var xf := mi.global_transform
			var i := 0
			while i + 2 < fc.size():
				var a1 := xf * fc[i]
				var b1 := xf * fc[i + 1]
				var c1 := xf * fc[i + 2]
				var nrm := (b1 - a1).cross(c1 - a1)
				if nrm.length() > 0.0001:
					nrm = nrm.normalized()
					if nrm.dot(pdir) > 0.7:
						var ce := inv * ((a1 + b1 + c1) / 3.0)
						if absf(ce.x) < half.x and absf(ce.y) < half.y and absf(ce.z) < half.z:
							bad += 1
							who = str(mi.get_path()).get_file()
				i += 3
		if bad > 0:
			var tx := str(dc.get_meta("txt", dc.name))
			var c := dc.global_position
			rows.append("%s | at=(%.1f,%.1f,%.1f) back_tris=%d mesh=%s %s" % [tx.left(40), c.x, c.y, c.z, bad, who, str((dc as Node).get_path())])
	var f := FileAccess.open(shot_dir + "/textscan.txt", FileAccess.WRITE)
	for r in rows:
		f.store_line(r)
	f.close()
	print("TEXTSCAN decal=", n, " sospetti=", rows.size())
	get_tree().quit()

## prova (--doortour): per ogni porta l'eroe parte a 2,8 m, cammina in avanti (stick) e attraversa; foto a -1,8 / -0,6 / +0,4 / +1,6 m
func _door_tour() -> void:
	var cv: Convoy = level.convoy
	cv.office_key = true      # le porte a chiave si aprono con il tasto di uso
	cv.lab_sector_key = true
	var cases: Array = []
	for e in cv.door_log:
		var par: Node3D = e[0]
		if is_instance_valid(par):
			var b := par.global_transform.basis
			cases.append(["gap_%d" % cases.size(), par.to_global(Vector3(float(e[1]), 0.0, float(e[2]))), (b * Vector3(0, 0, float(e[3]))).normalized()])
	for e in cv.gl_doors:
		var h: Node3D = e[0]
		if is_instance_valid(h):
			cases.append(["glass_%s" % h.name, h.global_position, (h.global_transform.basis * Vector3(1, 0, 0)).normalized()])
	for e in cv.en_doors:
		var h2: Node3D = e[0]
		if is_instance_valid(h2):
			cases.append(["sealed_%s" % h2.name, h2.global_position, (h2.global_transform.basis * Vector3(1, 0, 0)).normalized()])
	var n := -1
	var sel: Array = []
	for a5 in LaunchArgs.get_user():
		if String(a5).begins_with("--doorsel="):
			sel = String(a5).substr(10).split(",")
	for c in cases:
		n += 1
		if sel.size() > 0 and not (str(n) in sel):
			continue
		var org: Vector3 = c[1]
		var dir: Vector3 = c[2]
		dir.y = 0.0
		dir = dir.normalized()
		var st := org - dir * 2.8
		player.teleport(Vector3(st.x, org.y + 0.15, st.z), atan2(-dir.x, -dir.z), 0.0)
		await get_tree().create_timer(0.8).timeout
		var marks := [-1.8, -0.6, 0.4, 1.6] if sel.size() == 0 else [-2.75, -2.0, -1.3, -0.7]
		var k := 0
		var t := 0.0
		var line := ""
		var used := ""
		var last_s := -99.0
		hud.move_vec = Vector2(0, -1)
		while t < 9.0 and k < 4:
			var s := (player.global_position - org).dot(dir)
			if used == "" and t > 0.6 and last_s > -9.0 and absf(s - last_s) < 0.01 and player.current_interact != null and String(player.current_interact.prompt).contains("DOOR"):
				used = String(player.current_interact.prompt)      # bloccato davanti a una porta chiusa: la apre con il tasto di uso, come il giocatore
				player.do_interact()
			if s >= float(marks[k]):
				get_viewport().get_texture().get_image().save_png("%s/door_%02d_%d.png" % [shot_dir, n, k])
				line += " s%d=%.2f" % [k, s]
				k += 1
			last_s = s
			await get_tree().create_timer(0.05).timeout
			t += 0.05
		hud.move_vec = Vector2.ZERO
		print("DOORTOUR %02d %s at=(%.1f,%.1f) marks=%d%s used=%s end=%.2f" % [n, c[0], org.x, org.z, k, line, used, (player.global_position - org).dot(dir)])
	print("DOORTOUR done ", n + 1)
	get_tree().quit()

## prova (--lookat): cerca la scritta e ci si porta davanti; riprova ogni secondo (il convoglio si costruisce a pezzi)
func _look_try(want: String, ldist: float, tries: int) -> void:
	if level == null:
		return
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for dn in level.find_children("*", "Decal", true, false):
		if String(dn.get_meta("txt", "")).find(want) >= 0:
			var nn: Vector3 = (dn as Decal).global_basis.y.normalized()
			var gp: Vector3 = (dn as Decal).global_position
			var fx := gp.x + nn.x * ldist
			var fz := gp.z + nn.z * ldist
			var rq := PhysicsRayQueryParameters3D.create(Vector3(fx, gp.y - 0.4, fz), Vector3(fx, gp.y - 8.0, fz))
			var rh := player.get_world_3d().direct_space_state.intersect_ray(rq)
			var fy: float = float(rh["position"].y) + 0.1 if not rh.is_empty() else gp.y - 1.7
			var up_ang := clampf(atan2(gp.y - (fy + 1.7), ldist), -1.2, 1.2)
			player.teleport(Vector3(fx, fy, fz), atan2(nn.x, nn.z), up_ang)
			print("LOOKAT ok ", want, " ", gp, " eroe ", player.global_position, " yaw ", rad_to_deg(player.yaw))
			get_tree().create_timer(3.0).timeout.connect(func():
				get_viewport().get_texture().get_image().save_png(shot_dir + "/after.png")
				print("DAXSHOT lookat")
				print("DAXPERF fps=", Engine.get_frames_per_second(), " gpu_ms=", RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), " cpu_ms=", RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()))
				get_tree().quit())
			return
	if tries < 150:
		get_tree().create_timer(1.0).timeout.connect(_look_try.bind(want, ldist, tries + 1))
	else:
		print("LOOKAT non trovata ", want)

var _pre: Node = null      # Livello 1 costruito in anticipo (nascosto) mentre si gioca il livello 0
var _pre_t0 := 0
var _pre_frames := 0
var _pre_max := 0.0
var _pre_slow := 0

## avvia la costruzione anticipata del livello 1 (a fasi, un po' per frame); spento con --noprebuild; attivo nel gioco normale (senza argomenti) o con --prebuild[=secondi]
func _prebuild_start() -> void:
	if _pre != null or level_n != 0:
		return
	var l: Node = load("res://scenes/level1.tscn").instantiate()
	l.player = player
	l.staged = true
	l.prebuild = true
	l.position = Vector3(20000.0, 0.0, 0.0)
	l.process_mode = Node.PROCESS_MODE_DISABLED
	l.visible = false
	_pre_t0 = Time.get_ticks_msec()
	add_child(l)
	_pre = l
	l.built.connect(func(): print("DAXPREBUILD pronto dopo ", Time.get_ticks_msec() - _pre_t0, " ms; frame durante la costruzione ", _pre_frames, ", frame max %.0f ms, frame oltre 100 ms: %d" % [_pre_max * 1000.0, _pre_slow]))

func _load_level(n: int, staged := false) -> void:
	GameState.air_tox = 0.0
	if n == 0 and _pre != null:
		_pre.queue_free()
		_pre = null
	if level != null:
		level.queue_free()
		level = null
	level_n = n
	if n == 0:
		level = load("res://scenes/level0.tscn").instantiate()
		add_child(level)
		level.player = player
		level.enter_mine.connect(_enter_mine)
		GameState.torch_on = false
		hud.mask_allowed = false
		player.teleport(level.start_point, 0.0, deg_to_rad(2))
		var pa := LaunchArgs.get_user()
		var pre_delay := -1.0
		if pa.is_empty() and not FileAccess.file_exists("/storage/emulated/0/Android/data/it.dax.godot/files/args.txt"):
			pre_delay = 1.0      # parte subito, mentre si e al titolo/intro (schermate ferme: gli scatti della costruzione non si vedono)
		for a7 in pa:
			if String(a7) == "--prebuild":
				pre_delay = 8.0
			elif String(a7).begins_with("--prebuild="):
				pre_delay = float(String(a7).substr(11))
			elif String(a7) == "--noprebuild":
				pre_delay = -1.0
		if _boot_ld != null and pre_delay >= 0.0:
			pre_delay = 0.0      # all'avvio la costruzione parte subito, sotto la schermata LOADING
		if pre_delay >= 0.0:
			get_tree().create_timer(pre_delay).timeout.connect(_prebuild_start)
	else:
		var t_load := Time.get_ticks_msec()
		if _pre != null and is_instance_valid(_pre):
			level = _pre      # costruito in anticipo: si porta in scena (se non e' ancora pronto resta la schermata Loading)
			_pre = null
			level.slice_ms = 45
			if _loading_bar != null:
				level.progress.connect(func(f: float): if _loading_bar != null: _loading_bar.value = maxf(_loading_bar.value, f))
			if not level.is_built:
				await level.built
			level.adopt()
			print("DAXPREBUILD adottato, attesa al Loading ", Time.get_ticks_msec() - t_load, " ms")
		else:
			level = load("res://scenes/level1.tscn").instantiate()
			level.player = player
			level.staged = staged
			level.slice_ms = 45
			if staged and _loading_bar != null:
				level.progress.connect(func(f: float): if _loading_bar != null: _loading_bar.value = maxf(_loading_bar.value, f))
			add_child(level)
			if staged and not level.is_built:
				await level.built
			print("DAXPREBUILD costruzione normale al Loading ", Time.get_ticks_msec() - t_load, " ms")
		GameState.torch_on = false      # in galleria si entra con la torcia spenta
		hud.mask_allowed = true
		var sx: Transform3D = level.spawn_transform()
		player.teleport(sx.origin, sx.basis.get_euler().y)
	# il livello va dietro al giocatore nell'albero cosi' i suoi nodi sono pronti prima di _process del giocatore
	move_child(level, 0)

## prova: salta a una fase della regia del convoglio (rec = parte la registrazione, 4 = ragni dalla fessura, 6 = mutanti dai container, 7 = ex membro)
	# il drone compagno segue l'eroe in ogni livello
	var old_d := get_tree().get_first_node_in_group("drone")
	if old_d != null:
		old_d.queue_free()
	var dr := Drone.make(player)
	level.add_child(dr)
	# DOG-999: droide americano che segue l'eroe in ogni livello (rinasce vicino a lui a ogni cambio di livello)
	var old_g := get_tree().get_first_node_in_group("dog999")
	if old_g != null:
		old_g.queue_free()
	var dg := Dog999.make(player)
	level.add_child(dg)
	dg.global_position = player.global_position + Vector3(-1.1, 0.05, -2.2)
	get_tree().create_timer(6.0).timeout.connect(func(): if is_instance_valid(dg): GameState.say("MSG_DOG_JOIN"))
	if "--dogdbg" in LaunchArgs.get_user():
		get_tree().create_timer(5.0).timeout.connect(func(): if is_instance_valid(dg): print("DAXDOG ", dg.global_position, " eroe ", player.global_position, " vis ", dg.visible, " hp ", dg.hp))
	dr.global_position = player.global_position + Vector3(0.7, 1.9, 0.0)
	get_tree().create_timer(3.5).timeout.connect(func():
		if is_instance_valid(dr):
			GameState.say("MSG_DRONE_MINE" if n == 1 else "MSG_DRONE_HELLO")
			dr.chirp())
	if n == 0:
		get_tree().create_timer(12.0).timeout.connect(func():
			if is_instance_valid(dr):
				GameState.say("MSG_DRONE_RECON")
				dr.chirp())
	# indicazione sul drone offensivo nelle prime fasi (livello 0 a 26 s; in galleria a 40 s se non l'ha ancora usato)
	get_tree().create_timer(26.0 if n == 0 else 40.0).timeout.connect(func():
		if is_instance_valid(dr) and not GameState.drone_offensive and not GameState.flags.has("off_hint"):
			GameState.flags["off_hint"] = true
			GameState.say("MSG_DRONE_OFF_HINT")
			dr.chirp())


func _convoy_debug(what: String) -> void:
	if level_n != 1 or level.convoy == null:
		return
	var cv: Convoy = level.convoy
	if what == "rec":
		cv.start_recording()
		return
	if what == "exmember_die" or what == "spider_die":      # prova: il nemico davanti al giocatore muore dopo 1 s
		var kind := what.split("_")[0]
		var e2 := cv._spawn(kind, Vector3(0.9, 0.0, -9.6), false)
		e2.frozen = true
		get_tree().create_timer(0.7).timeout.connect(func():
			if is_instance_valid(e2):
				var fw2 := -player.global_transform.basis.z
				e2.global_position = Vector3(player.global_position.x, e2.global_position.y, player.global_position.z) + Vector3(fw2.x, 0, fw2.z).normalized() * 2.6
				e2.rotation.y = player.global_transform.basis.get_euler().y + PI)
		get_tree().create_timer(1.2).timeout.connect(func():
			if is_instance_valid(e2):
				e2.take_damage(999))
		return
	if what == "spider" or what == "mutant" or what == "exmember":      # primo piano: il nemico fermo davanti al giocatore
		var e := cv._spawn(what, Vector3(0.9, 0.0, -9.6), false)
		e.frozen = true
		get_tree().create_timer(0.7).timeout.connect(func():      # davanti al giocatore, a 2,6 m, rivolto verso di lui
			if is_instance_valid(e):
				var fw := -player.global_transform.basis.z
				e.global_position = Vector3(player.global_position.x, e.global_position.y, player.global_position.z) + Vector3(fw.x, 0, fw.z).normalized() * 2.2
				e.rotation.y = player.global_transform.basis.get_euler().y + PI)
		return
	if what == "blast":      # fusto armato, esplode subito
		cv.drum_armed = true
		cv.phase = 8
		get_tree().create_timer(0.3).timeout.connect(func():
			if is_instance_valid(cv.drum):
				cv.drum.take_damage(10))
		return
	if what == "drum":      # solo il fusto armato: esplode da solo dopo 9 s
		cv.drum_armed = true
		cv.phase = 8
		get_tree().create_timer(9.0).timeout.connect(func():
			if is_instance_valid(cv.drum):
				cv.drum.take_damage(10))
		return
	cv.phase = int(what)
	cv.pt = 0.0
	cv.flags.clear()
	cv.drum_armed = int(what) >= 5

func _enter_mine() -> void:
	if transitioning:
		return
	transitioning = true
	var t_enter := Time.get_ticks_msec()
	print("DAXENTER start t_ms=", t_enter)
	# schermata LOADING con barra e suggerimenti: entra in dissolvenza sopra il gioco, nessun nero in mezzo
	var up := has_loading()
	var ld := show_loading(0.6)
	if not up:
		await get_tree().create_timer(0.65).timeout
	ld.set("auto_fill", false)
	_loading_bar = ld.get("bar")
	await get_tree().process_frame
	await _load_level(1, true)
	_loading_bar = null
	print("DAXENTER livello pronto dopo ", Time.get_ticks_msec() - t_enter, " ms")
	GameState.say("MSG_ENTER_MINE")
	if not keep_loading:
		hide_loading(1.0)
	var tw2 := create_tween()
	tw2.tween_interval(0.3)
	tw2.tween_callback(func(): transitioning = false)
	get_tree().create_timer(0.3, true).timeout.connect(func(): print("DAXENTER controllo al giocatore dopo ", Time.get_ticks_msec() - t_enter, " ms; transitioning=", transitioning, " paused=", get_tree().paused))

var _loading_bar: ProgressBar

func has_loading() -> bool:
	return _boot_ld != null and is_instance_valid(_boot_ld) and not bool(_boot_ld.get("done"))

## LOADING sopra tutto: quella gia' a schermo oppure una nuova
func show_loading(fade_in := 0.0) -> Control:
	if not has_loading():
		_boot_ld = (load("res://scripts/ui/loading_screen.gd") as GDScript).call("attach", self, 90, "LOADING", fade_in)
		_boot_ld.set("auto_fill", true)
	return _boot_ld

func hide_loading(secs := 0.8) -> void:
	keep_loading = false
	if has_loading():
		_boot_ld.call("dismiss", secs)

## Intro: Dax visto dall'alto con Rex e Moschito, testo in inglese a macchina da scrivere; tocco o tasto per proseguire, SKIP sempre disponibile.
## Parte solo senza argomenti da riga di comando (le prove e i test automatici la saltano).
func _intro(parent: CanvasLayer) -> void:
	var root := Control.new()
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.03, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	# fase 1: BLUEPRINT: sfondo blu, i tre personaggi sempre in blu, scritte bianche (nome, ruolo, caratteristiche)
	var bp_bg := ColorRect.new()
	bp_bg.color = Color(0.02, 0.09, 0.27, 1.0)
	bp_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bp_bg)
	var bp := Control.new()
	bp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bp)
	var art := IntroArt.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsh := Shader.new()
	bsh.code = "shader_type canvas_item;\nvoid fragment() { float l = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)); COLOR = vec4(mix(vec3(0.05, 0.22, 0.62), vec3(0.5, 0.78, 1.0), clamp(l * 1.5, 0.0, 1.0)), COLOR.a); }\n"
	var bmat := ShaderMaterial.new()
	bmat.shader = bsh
	art.material = bmat
	bp.add_child(art)
	var grid := BlueprintGrid.new()
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bp.add_child(grid)
	var fnt: Font = load("res://assets/fonts/SairaStencilOne-Regular.ttf") if ResourceLoader.exists("res://assets/fonts/SairaStencilOne-Regular.ttf") else ThemeDB.fallback_font
	var txt := Label.new()
	txt.text = tr("INTRO_TEXT")
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.add_theme_font_override("font", fnt)
	txt.add_theme_font_size_override("font_size", int(clampf(get_viewport().get_visible_rect().size.y / 30.0, 20.0, 34.0)))      # leggibile anche su schermi grandi
	txt.add_theme_color_override("font_color", Color(0.92, 0.85, 0.65))
	txt.anchor_left = 0.12
	txt.anchor_right = 0.88
	txt.anchor_top = 0.08
	txt.anchor_bottom = 0.92
	txt.visible_ratio = 0.0
	txt.modulate.a = 0.0
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(txt)
	var skip := Button.new()
	skip.text = tr("INTRO_SKIP")
	skip.add_theme_font_override("font", fnt)
	skip.anchor_left = 0.86
	skip.anchor_right = 0.97
	skip.anchor_top = 0.93
	skip.anchor_bottom = 0.99
	root.add_child(skip)
	get_tree().paused = true
	Music.set_zone("intro")
	var close := func():
		if is_instance_valid(root) and not root.has_meta("closing"):
			root.set_meta("closing", true)
			Music.set_zone("mine")
			get_tree().paused = false
			root.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var fo := root.create_tween()      # dissolvenza verso il gioco, non un taglio
			fo.tween_property(root, "modulate:a", 0.0, 0.9)
			fo.tween_callback(root.queue_free)
	skip.pressed.connect(close)
	var tw := root.create_tween()
	tw.tween_interval(13.0)                                        # il blueprint resta a schermo
	tw.tween_property(bp, "modulate:a", 0.0, 2.5)                  # transizione blueprint -> testo
	tw.parallel().tween_property(bp_bg, "modulate:a", 0.0, 2.5)
	tw.parallel().tween_property(txt, "modulate:a", 1.0, 1.5)
	tw.tween_property(txt, "visible_ratio", 1.0, 32.0)
	tw.tween_interval(2.0)
	tw.tween_callback(close)
	root.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			if txt.visible_ratio < 1.0:
				tw.kill()
				bp.modulate.a = 0.0
				bp_bg.modulate.a = 0.0
				txt.modulate.a = 1.0
				txt.visible_ratio = 1.0
			else:
				close.call())

class BlueprintGrid extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var gc := Color(0.35, 0.6, 1.0, 0.18)
		var step := maxf(24.0, h / 24.0)
		var x := 0.0
		while x < w:
			draw_line(Vector2(x, 0), Vector2(x, h), gc, 1.0)
			x += step
		var y := 0.0
		while y < h:
			draw_line(Vector2(0, y), Vector2(w, y), gc, 1.0)
			y += step
		draw_rect(Rect2(10, 10, w - 20, h - 20), Color(0.9, 0.95, 1.0, 0.8), false, 2.0)
		var c := Vector2(w * 0.25, h * 0.5)
		var u := minf(w * 0.5, h) / 520.0
		var fnt := ThemeDB.fallback_font
		var white := Color(1, 1, 1, 0.96)
		var tx := w * 0.52
		var fs := int(clampf(h / 38.0, 14.0, 30.0))
		var blocks := [
			[tr("BP_MOS_T"), tr("BP_MOS_B"), c + Vector2(100, -100) * u, h * 0.12],
			[tr("BP_DAX_T"), tr("BP_DAX_B"), c + Vector2(30, -10) * u, h * 0.40],
			[tr("BP_REX_T"), tr("BP_REX_B"), c + Vector2(-110, 90) * u, h * 0.68]]
		var avail := w - tx - 24.0       # schermo stretto (verticale): il carattere si riduce finche' la riga piu' lunga sta nel riquadro
		for b in blocks:
			for ln in String(b[1]).split("\n"):
				var lw := fnt.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				if lw > avail and lw > 0.0:
					fs = maxi(8, int(float(fs) * avail / lw))
		for b in blocks:
			var ty: float = b[3]
			draw_string(fnt, Vector2(tx, ty), b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs + 6, white)
			var lines: PackedStringArray = String(b[1]).split("\n")
			for i in lines.size():
				draw_string(fnt, Vector2(tx, ty + float(i + 1) * float(fs) * 1.4), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.85, 0.93, 1.0, 0.95))
			var tgt: Vector2 = b[2]
			draw_line(Vector2(tx - 12, ty + 8), tgt, white, 1.5)
			draw_line(Vector2(tx - 12, ty + 8), Vector2(minf(tx + 300.0, w - 14.0), ty + 8), white, 1.5)
			draw_circle(tgt, 4.0, white)
		draw_string(fnt, Vector2(30, h - 26), "BLUEPRINT - ZOGRED MINE OPERATION - FIELD UNITS", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.85, 0.93, 1.0, 0.8))

class IntroArt extends Control:
	var t := 0.0
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _draw() -> void:
		var c := Vector2(size.x * 0.25, size.y * 0.5)
		var u := minf(size.x * 0.5, size.y) / 520.0
		draw_circle(c, 230.0 * u, Color(0.1, 0.1, 0.08, 1))
		draw_arc(c, 230.0 * u, 0, TAU, 64, Color(0.4, 0.33, 0.15, 0.8), 2.0)
		for k in 12:
			var a := TAU * float(k) / 12.0
			draw_line(c + Vector2(cos(a), sin(a)) * 222.0 * u, c + Vector2(cos(a), sin(a)) * 236.0 * u, Color(0.4, 0.33, 0.15, 0.8), 2.0)
		var dk := Color(0.0, 0.0, 0.0, 1)
		var br := Color(0.16, 0.16, 0.14, 1)
		# Dax dall'alto: spalle, testa, braccia, fucile
		draw_set_transform(c, 0.0, Vector2(u, u))
		draw_rect(Rect2(-4, -2, 8, 60), Color(0.08, 0.08, 0.08, 1))            # fucile
		draw_circle(Vector2(0, 0), 8, Color(0.3, 0.3, 0.26, 1))
		draw_colored_polygon(PackedVector2Array([Vector2(-34, 10), Vector2(-20, -10), Vector2(20, -10), Vector2(34, 10), Vector2(26, 34), Vector2(-26, 34)]), Color(0.5, 0.5, 0.42, 1))
		draw_circle(Vector2(0, 8), 13, Color(0.62, 0.56, 0.42, 1))   # elmetto
		draw_line(Vector2(-30, 14), Vector2(-6, 52), Color(0.42, 0.42, 0.35, 1), 9.0)
		draw_line(Vector2(30, 14), Vector2(8, 50), Color(0.42, 0.42, 0.35, 1), 9.0)
		# Rex: cane robotico quadrupede a sinistra in basso
		draw_set_transform(c + Vector2(-110, 90) * u, -0.5, Vector2(u, u))
		draw_rect(Rect2(-18, -44, 36, 88), Color(0.82, 0.8, 0.72, 1))
		draw_rect(Rect2(-9, -52, 18, 14), Color(0.9, 0.5, 0.15, 1))
		for lp in [Vector2(-26, -34), Vector2(26, -34), Vector2(-26, 34), Vector2(26, 34)]:
			draw_line(Vector2(lp.x * 0.5, lp.y), lp, Color(0.15, 0.15, 0.15, 1), 7.0)
			draw_circle(lp, 6, Color(0.08, 0.08, 0.08, 1))
		# Moschito: quadricottero piccolo che oscilla in alto a destra
		draw_set_transform(c + Vector2(100 + sin(t * 1.3) * 8.0, -100 + cos(t * 1.1) * 6.0) * u, t * 0.2, Vector2(u, u))
		draw_rect(Rect2(-10, -10, 20, 20), Color(0.2, 0.22, 0.24, 1))
		draw_circle(Vector2(0, 0), 4, Color(0.2, 0.8, 1.0, 0.6 + 0.4 * sin(t * 6.0)))
		for ang in [0.78, 2.35, 3.92, 5.5]:
			var q := Vector2(cos(ang), sin(ang)) * 30.0
			draw_line(Vector2.ZERO, q, Color(0.2, 0.22, 0.24, 1), 4.0)
			draw_circle(q, 14, Color(0.5, 0.55, 0.6, 0.35 + 0.15 * sin(t * 40.0 + ang)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var fnt := ThemeDB.fallback_font
		draw_string(fnt, c + Vector2(-22, 86) * u, "DAX", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.95, 0.8, 0.35))
		draw_string(fnt, c + Vector2(-150, 160) * u, "REX", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.85, 0.85, 0.8))
		draw_string(fnt, c + Vector2(60, -150) * u, "MOSCHITO", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.4, 0.85, 1.0))

func _define_views() -> void:
	views0 = [[Vector3(0, 0.15, 22), 0, 2], [Vector3(0.5, 0.15, -20), 0, 6], [Vector3(-3, 0.15, 14), 55, 0], [Vector3(14, 0.15, 6), 140, 8], [Vector3(-26, 0.15, 6), -100, 2], [Vector3(0, 0.15, -25), 0, 4], [Vector3(-11.0, 0.15, -2.2), 90, 2], [Vector3(-11.5, 0.15, 5.5), 50, 3], [Vector3(-0.5, 1.2, -24.0), 20, 12], [Vector3(1.9, 1.1, -11.2), 25, 12]]
	views = [
		["A", 2.0, 0.0, 0, -4], ["A", 14.0, 0.0, 0, -3], ["A", 33.0, 0.0, 0, -2], ["A", 38.0, -2.5, 90, -14],
		["A", 62.0, 0.0, 0, -6], ["A", 88.0, 0.0, 0, -10], ["A", 114.0, 0.0, 0, -4], ["A", 148.0, 0.0, 12, -5],
		["A", 163.0, -0.5, 55, -4], ["A", 199.0, 0.0, 0, -8], ["A", 209.0, 0.0, 0, -22], ["B", 2.0, 0.0, 180, 35], ["B", 1.0, 0.0, 0, -5], ["B", 14.0, 0.0, 0, -3],
		["B", 56.0, 0.0, 0, -3], ["B", 102.0, 0.0, 0, -3], ["S", 0.0, 2.2, 0, 62], ["C", 0.0, 0.0, 0, 0], ["P", 0.0, 0.0, 0, 0], ["W", 0.0, 0.0, 0, 0],
		["K", 0.5, 18.5, 0, -3], ["K", -2.0, 13.3, 90, 0], ["K", -3.5, 13.2, 180, -8], ["K", -1.2, -2.4, 90, -4], ["K", 0.0, -10.0, 0, -2], ["K", 2.0, -11.0, 180, -2], ["K", 0.5, -2.0, 0, -3], ["K", 0.0, 8.0, 180, -3], ["K", 0.9, -12.0, 0, -4.5], ["K", 0.5, -2.0, 0, -16], ["B", 164.0, 0.0, 180, -2], ["K", 0.0, -20.0, 0, -2], ["K", 1.0, 12.5, 90, -3], ["K", 2.5, 9.0, 55, -3], ["K", -0.6, 14.4, 90, -3], ["K", 1.4, -9.2, 0, -3.5], ["K", 0.3, -19.5, 0, -3], ["K", 0.6, 8.6, -35, -4], ["K", -1.4, -12.6, 20, -4], ["K", 0.8, -1.6, -75, -3], ["K", -0.4, 6.2, 90, -3], ["K", -0.4, -8.4, 90, -3], ["K", 0.6, 12.2, -90, -3], ["K", -3.95, -2.5, 0, -4], ["K", 3.9, 7.0, 180, -4]]

func _goto(i: int) -> void:
	if level_n == 0:
		view_i = i % views0.size()
		var v0: Array = views0[view_i]
		var pos: Vector3 = v0[0]
		pos.y = level.height(pos.x, pos.z) + 0.15
		player.teleport(pos, deg_to_rad(v0[1]), deg_to_rad(v0[2]))
		return
	view_i = i % views.size()
	var v: Array = views[view_i]
	if v[0] == "K":   # sala del convoglio: coordinate locali (x, z), rotazione in gradi
		var cv: Convoy = level.convoy
		var kyaw := cv.global_transform.basis.get_euler().y + deg_to_rad(v[3])
		player.teleport(cv.to_global(Vector3(v[1], 0.12, v[2])), kyaw, deg_to_rad(v[4]))
		return
	if v[0] == "C":   # nella cabina, rivolto verso l'uscita per B
		var ec: Elevator = level.elevator
		player.teleport(Vector3(ec.center.x, ec.ybot + 0.1, ec.center.z), atan2(-ec.right.x, -ec.right.z), 0.0)
		return
	if v[0] == "W":   # davanti alle botti dell'ingresso: provare a camminarci contro
		var wp: Vector3 = level.A.floor_point(9.5, 1.3, 0.1)
		var wf: Vector3 = -level.A.frame_at(9.5).basis.z
		player.teleport(wp, atan2(-wf.x, -wf.z), deg_to_rad(-10))
		return
	if v[0] == "P":   # davanti al generatore
		var gp: Vector3 = level.A.floor_point(170.0, 2.2, 0.1)
		var gx: Vector3 = level.A.frame_at(170.0).basis.x
		player.teleport(gp, atan2(-gx.x, -gx.z), deg_to_rad(-12))
		return
	if v[0] == "S":   # fondo del pozzo, di fianco alla cabina
		var e: Elevator = level.elevator
		player.teleport(Vector3(e.center.x, e.ybot + 0.1, e.center.z) + e.right * v[2], atan2(e.fwd.x, e.fwd.z) + PI + deg_to_rad(v[3]), deg_to_rad(v[4]))
		return
	var t: Tube = level.tubes[v[0]]
	var idx := clampi(int((float(v[1]) - t.s0) / Tube.DS), 0, t.yaw.size() - 1)
	player.teleport(t.floor_point(v[1], v[2], 0.1), -t.yaw[idx] + deg_to_rad(v[3]), deg_to_rad(v[4]))

func next_view() -> void:
	_goto(view_i + 1)

func _on_died() -> void:
	var ending: String = String(GameState.flags.get("ending", ""))
	if flow != null and flow.on_died(ending):      # pista B: schermata game over / vittoria
		return
	GameState.reset()
	_goto(0)
	GameState.say("MSG_END_WIN_TITLE" if ending == "win" else "end_lost_title".to_upper())

func _process(delta: float) -> void:
	if _pre != null and is_instance_valid(_pre) and not bool(_pre.get("is_built")):      # Statistica dei frame durante la costruzione anticipata
		_pre_frames += 1
		_pre_max = maxf(_pre_max, delta)
		if delta > 0.1:
			_pre_slow += 1
	if autofire:
		fire_t += delta
		if fire_t > (0.0 if (GameState.weapon == GameState.Weapon.FLAME or GameState.weapon == GameState.Weapon.M60 or GameState.weapon == GameState.Weapon.SMG) else 0.5):      # le armi a raffica sparano di continuo
			fire_t = 0.0
			player.try_fire()
	if tour:
		tour_t += delta
		if tour_t > tour_interval:
			tour_t = 0.0
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/tour_%02d.png" % [shot_dir, shot_n])
			print("DAXSHOT ", shot_n)
			shot_n += 1
			next_view()

func _use_pistol() -> void:
	if GameState.weapon != GameState.Weapon.PISTOL:
		player.switch_weapon()

func _open_diary() -> void:
	hud.diary.open_at("clue_07")

func _powered() -> void:
	GameState.has_card = true
	GameState.generator_on = true
	level.elevator.power_on()
	level.elevator.cage.position.y = level.elevator.ytop
	level.elevator.state = "top"
	level.elevator._set_gates()


## prova di prestazioni: elenca le mesh visibili nel campo visivo raggruppate per nodo padre / materiale
func _dump_draw() -> void:
	var cam := get_viewport().get_camera_3d()
	var groups := {}
	var total := 0
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var d := cam.global_position.distance_to(mi.global_position)
		if mi.visibility_range_end > 0.0 and d > mi.visibility_range_end:
			continue
		if mi.visibility_range_begin > 0.0 and d < mi.visibility_range_begin:
			continue
		var aabb := mi.global_transform * mi.get_aabb()
		var vis := false
		for k in 8:
			if cam.is_position_in_frustum(aabb.get_endpoint(k)):
				vis = true
				break
		if not vis and not aabb.has_point(cam.global_position):
			continue
		var key := "%s/%s [%s]" % [mi.get_parent().name, mi.name.rstrip("0123456789@"), mi.mesh.get_class()]
		var ns := mi.mesh.get_surface_count()
		groups[key] = groups.get(key, 0) + ns
		total += ns
	var arr := groups.keys()
	arr.sort_custom(func(a, b): return groups[a] > groups[b])
	print("DAXDRAW totale superfici ", total)
	for i in mini(18, arr.size()):
		print("DAXDRAW ", groups[arr[i]], " ", arr[i])


## prova visiva dei traccianti: due colpi e uno screenshot pochi fotogrammi dopo (scia in volo)
func _tracer_shot() -> void:
	player.cooldown = 0.0
	player.pitch = -0.25
	await get_tree().process_frame
	player.try_fire()
	for i in 3:
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png((shot_dir if shot_dir != "" else "user://") + "/tracer%d.png" % i)
		print("DAXTRACER ", i, " ", player.tr_state)


## cammina con lo stick verso un punto del mondo (orizzontale); ritorna true se arrivato. Registra quota e posizione ogni 0,2 s in log
func _walk_to(tp: Vector3, tag: String, log: Array, shots: Array, limit := 12.0) -> bool:
	var t := 0.0
	var acc := 0.0
	hud.move_vec = Vector2(0, -1)
	while t < limit:
		var d := Vector2(tp.x - player.global_position.x, tp.z - player.global_position.z)
		if d.length() < 0.3:
			break
		player.yaw = lerp_angle(player.yaw, atan2(-d.x, -d.y), 0.6)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		acc += get_physics_process_delta_time()
		if acc >= 0.2:
			acc = 0.0
			var lo: Vector3 = (level.convoy.room_pts["ventstair"][0] as Node3D).to_local(player.global_position)
			var sc := player.get_last_slide_collision()
			log.append([tag, snappedf(player.global_position.y, 0.01), snappedf(lo.x, 0.01), snappedf(lo.y, 0.01), snappedf(lo.z, 0.01), player.is_on_floor(), (str(sc.get_collider().name) + " n" + str(snapped(sc.get_normal(), Vector3(0.01, 0.01, 0.01))) + " p" + str(snapped((level.convoy.room_pts["ventstair"][0] as Node3D).to_local(sc.get_position()), Vector3(0.01, 0.01, 0.01))) if sc != null and sc.get_collider() != null else "-")])
			for sh in shots:
				if tag == sh[0] and not sh[2] and Vector2(tp.x - player.global_position.x, tp.z - player.global_position.z).length() < float(sh[1]):
					sh[2] = true
					get_viewport().get_texture().get_image().save_png(shot_dir + "/" + String(sh[3]) + ".png")
	hud.move_vec = Vector2.ZERO
	return t < limit

## prova (--stairwalk): dal fondo della scala sale al soppalco e ridiscende; stampa STAIRWALK con quota minima/massima e salti di quota
func _stair_walk() -> void:
	var cv: Convoy = level.convoy
	var rp: Array = cv.room_pts["ventstair"]
	var o: Node3D = rp[0]
	var c: Vector3 = rp[1]
	var base := Vector3(c.x, 0.15, c.z - 3.0)
	var door := Vector3(c.x, 0.15, c.z - 0.3)
	var base_in := Vector3(c.x - 2.6, 0.15, c.z - 0.3)
	var top := Vector3(c.x - 2.6, 3.35, c.z + 4.9)
	var inside := Vector3(c.x, 3.35, c.z + 6.2)
	var gb: Vector3 = o.to_global(base)
	print("STAIRWALK c=", c, " base=", base, " ramp=", o.get_node_or_null("RampaScala").position if o.get_node_or_null("RampaScala") != null else "?")
	var log: Array = []
	var shots: Array = [["up", 3.0, false, "stair_up0"], ["up", 1.5, false, "stair_up1"], ["down", 3.0, false, "stair_dn0"], ["down", 1.2, false, "stair_dn1"]]
	player.teleport(gb, o.global_rotation.y + PI, deg_to_rad(-8.0))
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(shot_dir + "/stair_start.png")
	var ok0: bool = await _walk_to(o.to_global(door), "up", log, shots)
	var ok1: bool = await _walk_to(o.to_global(base_in), "up", log, shots)
	var ok2: bool = await _walk_to(o.to_global(top), "up", log, shots, 20.0)
	get_viewport().get_texture().get_image().save_png(shot_dir + "/stair_top.png")
	var ok3: bool = await _walk_to(o.to_global(inside), "up", log, shots)
	var ok4: bool = await _walk_to(o.to_global(top), "down", log, shots)
	var ok5: bool = await _walk_to(o.to_global(base_in), "down", log, shots, 20.0)
	var ok5b: bool = await _walk_to(o.to_global(door), "down", log, shots)
	var ok6: bool = await _walk_to(o.to_global(base), "down", log, shots)
	get_viewport().get_texture().get_image().save_png(shot_dir + "/stair_end.png")
	var ymin := 99.0
	var ymax := -99.0
	var jump := 0.0
	var prev := NAN
	for r in log:
		ymin = minf(ymin, float(r[1]))
		ymax = maxf(ymax, float(r[1]))
		if not is_nan(prev):
			jump = maxf(jump, absf(float(r[1]) - prev))
		prev = float(r[1])
	var f := FileAccess.open(shot_dir + "/stairwalk.txt", FileAccess.WRITE)
	for r in log:
		f.store_line(str(r))
	f.close()
	print("STAIRWALK tappe ", [ok0, ok1, ok2, ok3, ok4, ok5, ok5b, ok6], " campioni ", log.size(), " quota min %.2f max %.2f salto max %.2f (0,2 s)" % [ymin - float(log[0][1]), ymax - float(log[0][1]), jump])
	get_tree().quit()


## prova: sposta l'eroe nell'atrio, fa nascere N ragni a 6-12 m che lo inseguono, foto ogni 0,5 s e log fps ogni secondo per 14 s
func _spider_test(n: int, d0 := 5.5, kill := false) -> void:
	var cv: Convoy = level.convoy
	if n == 0:      # sotto il nido, sguardo verso il soffitto: ragni che camminano a testa in giu'
		var np: Vector3 = cv.nest.global_position
		var stand := np + Vector3(-3.2, -3.4, 0.0)
		var dv := np - stand
		player.teleport(stand, atan2(-dv.x, -dv.z), deg_to_rad(38.0))
		for i in 28:
			var ii := i
			get_tree().create_timer(0.5 * float(i + 1)).timeout.connect(func():
				get_viewport().get_texture().get_image().save_png(shot_dir + "/sp_%02d.png" % ii))
		get_tree().create_timer(15.0).timeout.connect(func(): get_tree().quit())
		return
	var rp: Array = cv.room_pts["hall1"]
	var base: Vector3 = (rp[0] as Node3D).to_global(rp[1])
	if n < 0:      # ragni sulla parete: due ClimbSpider sul muro davanti all'eroe, foto a 1,8 m
		var fw := (cv.global_transform.basis * Vector3(1, 0, 0)).normalized()      # muro di destra dell'atrio
		player.teleport(base, cv.rotation.y, 0.0)
		var wl: Array = []
		for k in 2:
			var cs := ClimbSpider.make(0.3)
			cv.add_child(cs)
			cs.global_position = base + Vector3(0, 1.3 + 0.4 * float(k), 0) + cv.global_transform.basis * Vector3(0, 0, 0.6 * float(k) - 0.3)
			cs.snap(fw, 14.0)
			wl.append(cs)
		var hp0: Vector3 = (wl[0] as Node3D).global_position
		player.teleport(Vector3(hp0.x, base.y, hp0.z) - fw * 1.8, cv.rotation.y - PI / 2.0, deg_to_rad(5.0))
		for i in 30:
			var ii := i
			get_tree().create_timer(0.5 * float(i + 1)).timeout.connect(func():
				get_viewport().get_texture().get_image().save_png(shot_dir + "/sp_%02d.png" % ii))
		get_tree().create_timer(28.0).timeout.connect(func(): get_tree().quit())
		return
	player.teleport(base, cv.rotation.y, deg_to_rad(-30.0 if kill else -22.0))
	for dg in get_tree().get_nodes_in_group("dog999"):      # Rex e' fuori dalla prova: altrimenti uccide i ragni in un secondo
		(dg as Node).queue_free()
	for i in n:
		var a := (float(i) / float(maxi(n - 1, 1)) - 0.5) * 1.1 if n > 1 else 0.0
		var dd := d0 + float(i % 3) * 1.3
		var gp := base + cv.global_transform.basis * Vector3(sin(a) * dd, 0.0, -cos(a) * dd)
		var se := cv._spawn("spider", cv.to_local(gp))
		if kill:      # prova della morte: dopo 9 s il ragno muore (colpo da 999)
			get_tree().create_timer(8.0).timeout.connect(func(): if is_instance_valid(se): se.take_damage(999))
	for i in (0 if OS.get_environment("DAX_SP_NOSHOT") != "" else 44):      # DAX_SP_NOSHOT=1: niente foto, cosi' gli fps misurati non includono la codifica PNG
		var ii := i
		get_tree().create_timer(0.35 * float(i + 1)).timeout.connect(func():
			get_viewport().get_texture().get_image().save_png(shot_dir + "/sp_%02d.png" % ii))
	for i in 26:
		var ii := i
		get_tree().create_timer(1.0 * float(i + 1)).timeout.connect(func():
			print("SPIDERFPS t=", ii + 1, " fps=", Engine.get_frames_per_second(), " ragni=", n, " in_dettaglio=", Enemy.spider_detail_count, " ms_frame=%.1f ms_fisica=%.1f" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0]))
	get_tree().create_timer(28.0).timeout.connect(func(): get_tree().quit())
