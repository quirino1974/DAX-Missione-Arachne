class_name DaxFlow
extends Node
## Flusso del gioco: titolo, NEW MISSION / CONTINUE, intro, pausa, game over, vittoria, salvataggio ai checkpoint,
## controllo degli obiettivi e notifiche. Si installa da main.gd con una sola riga e solo in avvio "vero" (senza argomenti di prova):
## selftest, route e prove a schermo non lo vedono e non toccano il salvataggio.

const META := "user://dax_meta.cfg"
const SAVE_EVERY := 1.0
const EVAL_EVERY := 0.5

## dopo un reload della scena (QUIT TO TITLE / RETRY)
static var pending_continue := false
static var pending_title := false
static var carry_deaths := 0
static var carry_time := 0.0
static var script_seg := 0      # prove: --flowscript=a:b|c:d  (un segmento per ogni ricaricamento della scena)

var main: Node
var parent_layer: CanvasLayer         # il layer 20 di main (usato dall'intro)
var ui: CanvasLayer
var screen: Control = null            # schermata mostrata (titolo, pausa, fine partita)
var overlay: Control = null           # conferma / crediti
var pause_btn: Button
var toast: Label
var toast_q: Array = []
var toast_t := 0.0
var playing := false                  # partita in corso (dopo titolo / continue)
var paused_by_me := false
var eval_t := 0.0
var save_t := 0.0
var sig := ""
var ended := false
var hud: Control
var last_save_ok := true
var last_hp := 100
var tips_box: Control = null
var tips_lbl: Label
var tip_i := 0
var tip_t := 0.0
const TIPS := [
	"The torch battery lasts about five minutes. Switch it off in safe corridors.",
	"Gas wears out your filter. Find spare filters before going deeper.",
	"Rex covers you, but its weapon overheats after long fire.",
	"Moschito scans for life forms and marks hazards on the map.",
	"Every file you find is saved in the Diary. Open OBJECTIVES to see what to do next.",
	"Locked doors need a key. The KEYS page shows the ones you hold.",
	"Six brass seals are hidden in the base. Look where nobody is supposed to look.",
	"Crates and lockers hold ammo, batteries and medkits.",
	"Not every fight is worth winning. Spiders follow noise.",
]

static func install(main_node: Node, layer: CanvasLayer) -> DaxFlow:
	var f := DaxFlow.new()
	f.main = main_node
	f.parent_layer = layer
	main_node.add_child(f)
	return f

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fs := ""
	var sd := "user://"
	for a in LaunchArgs.get_user():
		if a.begins_with("--flowscript="):
			fs = a.substr(13)
		elif a.begins_with("--shotdir="):
			sd = a.substr(10)
	if fs != "":
		var segs := fs.split("|")
		if script_seg < segs.size():
			call_deferred("run_script", segs[script_seg], sd)
		script_seg += 1
	hud = main.hud
	ui = CanvasLayer.new()
	ui.layer = 25
	add_child(ui)
	toast = DaxScreens.label("", 30, Color(1, 0.9, 0.6), false)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast.offset_top = 84
	toast.offset_bottom = 130
	toast.modulate.a = 0.0
	ui.add_child(toast)
	pause_btn = DaxScreens.button("II", open_pause, 64)
	pause_btn.size = Vector2(64, 44)
	pause_btn.custom_minimum_size = Vector2(64, 44)
	pause_btn.add_theme_font_size_override("font_size", 28)
	pause_btn.position = Vector2(608, 3)
	pause_btn.visible = false
	pause_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.add_child(pause_btn)
	Objectives.notify = _toast
	add_child(LeninVoice.new())      # voce del robot Lenin (scripts/ui/lenin_voice.gd)
	add_child(preload("res://scripts/ui/robot_voice.gd").new())      # Moschito, Rex e frasi del robot solo sottotitolo (scripts/ui/robot_voice.gd)
	add_child(preload("res://scripts/ui/hero_lines.gd").new())      # Battute dell'eroe (voce, arrivo alla miniera, primo nido)
	if pending_continue:
		pending_continue = false
		call_deferred("_continue_from_save", true)
	else:
		pending_title = false
		call_deferred("_show_title")

# ------------------------------------------------------------------ utilita
func _block_hud(on: bool) -> void:
	if hud != null:
		hud.set_process_input(not on)

func _set_screen(c: Control) -> void:
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
	screen = c
	if c != null:
		ui.add_child(c)
		_block_hud(true)
		get_tree().paused = true
		pause_btn.visible = false
	else:
		_block_hud(false)
		pause_btn.visible = playing and not ended

func _set_overlay(c: Control) -> void:
	if overlay != null and is_instance_valid(overlay):
		overlay.queue_free()
	overlay = c
	if c != null:
		ui.add_child(c)

func _meta_get(k: String, d: Variant) -> Variant:
	var cf := ConfigFile.new()
	if cf.load(META) != OK:
		return d
	return cf.get_value("meta", k, d)

func _meta_set(k: String, v: Variant) -> void:
	var cf := ConfigFile.new()
	cf.load(META)
	cf.set_value("meta", k, v)
	cf.save(META)

func _toast(text: String) -> void:
	# Niente scritta grande al centro; l'avviso diventa una bolla piccola sul bordo sinistro (come quelli di Moschito), verde per distinguerla
	if hud != null:
		hud.bubble(text, Color(0.45, 0.9, 0.5))
		Sfx.play("note", -8.0, 1.2)
	else:
		toast_q.append(text)

# ------------------------------------------------------------------ titolo
func _show_title() -> void:
	playing = false
	Music.set_zone("intro")
	_set_screen(DaxScreens.title(self, SaveGame.exists()))

func on_new_mission() -> void:
	if SaveGame.exists():
		_set_overlay(DaxScreens.confirm("Start a new mission? Your saved progress will be deleted.", "DELETE AND START",
			func():
				SaveGame.erase_all()
				Secrets.reset_all()
				_set_overlay(null)
				_start_new(),
			func(): _set_overlay(null)))
	else:
		_start_new()

func _start_new() -> void:
	Objectives.reset()
	GameState.reset()
	GameState.hero_said.clear()      # Nuova missione, le battute dell'eroe tornano da dire
	_set_screen(null)
	get_tree().paused = false
	playing = true
	ended = false
	pause_btn.visible = true
	sig = ""
	Music.set_zone("mine")
	# intro: alla seconda partita e' saltata di default (SKIP e' sempre disponibile)
	if not bool(_meta_get("intro_seen", false)):
		_meta_set("intro_seen", true)
		await _play_intro()

func _play_intro() -> void:
	var skipped := false
	if IntroCine.available():
		var ic := IntroCine.new()
		ui.add_child(ic)
		get_tree().paused = true
		_block_hud(true)
		Music.set_zone("intro")
		skipped = await ic.finished
		_block_hud(false)
		get_tree().paused = false
	if not skipped:
		main._intro(parent_layer)      # schede dei tre personaggi (blueprint + vista reale), con SKIP
	else:
		Music.set_zone("mine")

func on_continue() -> void:
	_continue_from_save(false)

func _continue_from_save(retry: bool) -> void:
	var d := SaveGame.load_best()
	if d.is_empty():
		main.hide_loading()
		if retry:
			_show_title()
		return
	_set_screen(null)
	get_tree().paused = false
	await _restore(d, retry)

func on_settings() -> void:
	var was: Control = screen
	var was_ov := overlay
	if was != null:
		was.visible = false
	hud.settings.open()
	await get_tree().process_frame
	while hud.settings.visible:
		await get_tree().process_frame
	get_tree().paused = true
	if was != null and is_instance_valid(was):
		was.visible = true

func on_credits() -> void:
	_set_overlay(DaxScreens.credits(func(): _set_overlay(null)))

# ------------------------------------------------------------------ pausa
func open_pause() -> void:
	if not playing or ended or screen != null or main.transitioning or get_tree().paused:
		return
	if hud.diary.visible or hud.settings.visible or hud.keypad.visible or hud.about.visible:
		return
	_set_screen(DaxScreens.pause(self))

func close_pause() -> void:
	_set_screen(null)
	get_tree().paused = false

func on_map() -> void:
	GameState.drone_map_open = true
	close_pause()

func on_diary() -> void:
	var was: Control = screen
	was.visible = false
	hud.diary.open_at("")
	await hud.diary.closed
	get_tree().paused = true
	if was != null and is_instance_valid(was):
		was.visible = true

func on_quit_to_title() -> void:
	carry_deaths = Objectives.deaths
	carry_time = Objectives.play_time
	pending_title = true
	_reload_under_loading()

func on_retry() -> void:
	carry_deaths = Objectives.deaths
	carry_time = Objectives.play_time
	if SaveGame.exists():
		pending_continue = true
	_reload_under_loading()

## La schermata LOADING va a schermo PRIMA di ricaricare la scena (niente fotogramma fermo o nero)
func _reload_under_loading() -> void:
	main.transitioning = true
	main.show_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false
	_block_hud(false)
	get_tree().reload_current_scene()

func _notification(what: int) -> void:
	# tasto Indietro di Android: apre la pausa (o la chiude); nei pannelli aperti li chiude
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if hud != null and hud.diary.visible:
			hud.diary.close_panel()
		elif hud != null and hud.settings.visible:
			hud.settings.close()
		elif screen != null and playing and overlay == null and not ended:
			close_pause()
		elif overlay != null:
			_set_overlay(null)
		else:
			open_pause()

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		if screen != null and playing and overlay == null and not ended:
			close_pause()
		else:
			open_pause()

# ------------------------------------------------------------------ fine partita
func _stats() -> Array:
	var files := 0
	for id in GameState.CLUE_IDS:
		if id in GameState.clues:
			files += 1
	var obj := 0
	for s in Objectives.STEPS:
		if Objectives.is_done(s[0]):
			obj += 1
	return [["TIME", Objectives.stamp()], ["SEALS", "%d/%d" % [Secrets.count(), Secrets.SEAL_COUNT]],
		["FILES FOUND", "%d/%d" % [files, GameState.CLUE_IDS.size()]], ["OBJECTIVES", "%d/%d" % [obj, Objectives.STEPS.size()]],
		["DEATHS", str(Objectives.deaths)]]

## chiamata da main._on_died PRIMA del reset dello stato. Ritorna true se la gestione e' sua.
func on_died(ending: String) -> bool:
	if not playing or ended:
		return false
	ended = true
	Objectives.evaluate(main.level_n, main.player)
	if ending == "win":
		SaveGame.erase_all()          # a fine partita non resta un salvataggio nel finale
		_set_screen(DaxScreens.victory(self, _stats()))
		Music.set_zone("intro")
	else:
		Objectives.deaths += 1
		_set_screen(DaxScreens.game_over(self, _stats(), SaveGame.exists()))
	return true

# ------------------------------------------------------------------ ciclo
func _process(delta: float) -> void:
	# notifiche a coda
	toast.visible = not (hud.diary.visible or hud.settings.visible)
	if toast_t > 0.0:
		toast_t -= delta
		toast.modulate.a = clampf(toast_t / 0.6, 0.0, 1.0) if toast_t < 0.6 else clampf((3.6 - toast_t) / 0.3, 0.0, 1.0)
	elif not toast_q.is_empty():
		toast.text = String(toast_q.pop_front())
		toast_t = 3.6
		Sfx.play("note", -8.0, 1.2)
	if pause_btn != null:
		pause_btn.visible = playing and not ended and screen == null and not main.transitioning and not get_tree().paused \
			and not (hud.diary.visible or hud.settings.visible or hud.keypad.visible or hud.about.visible)
	_loading_tips(delta)
	if playing and GameState.health < last_hp and GameState.health >= 0:
		GameSettings.buzz(70 if GameState.health > 0 else 400)
	last_hp = GameState.health
	if not playing or ended or get_tree().paused or main.transitioning or main.level == null:
		return
	Objectives.play_time += delta
	eval_t += delta
	if eval_t >= EVAL_EVERY:
		eval_t = 0.0
		Objectives.evaluate(main.level_n, main.player)
	save_t += delta
	if save_t >= SAVE_EVERY:
		save_t = 0.0
		_checkpoint()

## schermata di caricamento (l'ingresso in miniera la mostra: LOADING + barra in main.gd): sopra aggiungo suggerimenti a rotazione
func _loading_tips(delta: float) -> void:
	return      # i suggerimenti ora sono dentro la schermata LOADING stessa (scripts/ui/loading_screen.gd)
	var loading: bool = main._loading_bar != null
	if loading and tips_box == null:
		tips_box = DaxScreens.root()
		tips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tips_lbl = DaxScreens.label("", 26, Color(0.9, 0.85, 0.7), false)
		tips_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tips_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tips_lbl.anchor_left = 0.12
		tips_lbl.anchor_right = 0.88
		tips_lbl.anchor_top = 0.74
		tips_lbl.anchor_bottom = 0.92
		tips_box.add_child(tips_lbl)
		tip_i = randi() % TIPS.size()
		tip_t = 0.0
		ui.add_child(tips_box)
		tips_lbl.text = "TIP: " + String(TIPS[tip_i])
	elif not loading and tips_box != null:
		tips_box.queue_free()
		tips_box = null
	if tips_box != null:
		tip_t += delta
		if tip_t > 4.5:
			tip_t = 0.0
			tip_i = (tip_i + 1) % TIPS.size()
			tips_lbl.text = "TIP: " + String(TIPS[tip_i])

func _signature() -> String:
	var cv: Object = GameState.convoy_node if (GameState.convoy_node != null and is_instance_valid(GameState.convoy_node)) else null
	var parts: Array = [main.level_n, GameState.keys, GameState.clues.size(), Secrets.count(), GameState.has_card, GameState.generator_on,
		GameState.has_shotgun, GameState.has_double, GameState.has_dagger, GameState.has_m60, GameState.has_flame, GameState.has_magnum, GameState.has_fifty, GameState.has_launcher, GameState.bug_nades, GameState.hero_said.size(), Objectives.done.size(), GameState.flags.has(CaveLights.FLAG)]      # Le luci della grotta fanno salvare
	if cv != null:
		for k in SaveGame.CONVOY_BOOLS:
			if k in cv:
				parts.append(cv.get(k))
		parts.append(cv.get("dc_door_open"))
	return str(parts)

func _checkpoint() -> void:
	if not SaveGame.stable(main):
		return
	var cv: Object = GameState.convoy_node if (GameState.convoy_node != null and is_instance_valid(GameState.convoy_node)) else null
	if cv != null and cv.get("reactor") != null and is_instance_valid(cv.get("reactor")):
		var r = cv.get("reactor")
		if r.entered:          # sequenza finale: nessun checkpoint dentro la sala del reattore
			return
	var s := _signature()
	if s == sig:
		return
	sig = s
	last_save_ok = SaveGame.write(SaveGame.capture(main, {"objectives": Objectives.to_data()}))
	if last_save_ok:
		print("DAXSAVE ok ", s.length())
	else:
		print("DAXSAVE FAIL ", SaveGame.last_error)

# ------------------------------------------------------------------ ripristino
func _restore(d: Dictionary, retry: bool) -> void:
	Objectives.from_data(d.get("objectives", {}))
	if retry:
		Objectives.deaths = maxi(Objectives.deaths, carry_deaths)
		Objectives.play_time = maxf(Objectives.play_time, carry_time)
	GameState.reset()
	var gs: Dictionary = d.get("gs", {})
	_apply_gs(gs)
	Secrets.seals = (d.get("seals", {}) as Dictionary).duplicate()
	Secrets.flags = (d.get("secret_flags", {}) as Dictionary).duplicate()
	Secrets.uv_on = false
	playing = true
	ended = false
	Music.set_zone("mine")
	if int(d.get("level", 0)) == 1 and main.level_n != 1:
		main.show_loading()
		main.keep_loading = true
		main._enter_mine()
		await get_tree().process_frame
		while main.transitioning:
			await get_tree().process_frame
	_apply_gs(gs)      # il caricamento del livello azzera chiavi, torcia ecc.: si riapplica tutto
	_apply_convoy(d.get("convoy", {}))
	var at: Vector3 = d["pos"]
	if gs.get("generator_on", false):
		at = _replay_generator(String(d.get("elevator", "")), at)
	main.player.teleport(at + Vector3(0, 0.1, 0), float(d.get("yaw", 0.0)))
	SaveGame.apply_companions(main, d)      # Rex e Moschito (stesso codice del selftest)
	SaveGame.after_restore(main)
	GameState.changed.emit()
	pause_btn.visible = true
	sig = _signature()
	main.hide_loading()
	_toast("MISSION RESTORED")

func _apply_gs(gs: Dictionary) -> void:
	SaveGame.apply_gs(gs)

func _apply_convoy(cvd: Dictionary) -> void:
	SaveGame.apply_convoy(cvd)

## generatore: lampada verde, ascensore alimentato e rimesso al piano dell'eroe
func _replay_generator(elev_state: String, pos: Vector3) -> Vector3:
	var lv: Object = main.level
	if lv != null and "elevator" in lv and lv.get("elevator") != null:
		lv.get("elevator").power_on()
		pos = SaveGame.apply_elevator(lv, elev_state, pos)
	GameState.generator_on = true
	return pos

# ------------------------------------------------------------------ prove automatiche (solo con --flowscript=azione:azione:...)
## azioni: new, cont, pause, resume, diary, closediary, title, shot=nome, wait=s, enter, die=win|dead, clue=N, key=id, seal=N, power, tp=x,y,z, retry
func run_script(script: String, shot_dir: String) -> void:
	for act in script.split(":"):
		var a := act.get_slice("=", 0)
		var v := act.get_slice("=", 1) if "=" in act else ""
		match a:
			"wait": await get_tree().create_timer(float(v)).timeout
			"new": on_new_mission()
			"yes": if overlay != null: overlay.find_children("*", "Button", true, false).back().pressed.emit()
			"cont": on_continue()
			"pause": open_pause()
			"resume": close_pause()
			"title": on_quit_to_title()
			"retry": on_retry()
			"diary": hud.diary.open_at("")
			"closediary": hud.diary.close_panel()
			"credits": on_credits()
			"resetmeta": _meta_set("intro_seen", false)
			"settings": on_settings()
			"enter": main._enter_mine()
			"god": GameState.god = true
			"die":
				GameState.flags["ending"] = v if v != "" else "dead"
				GameState.player_died.emit()
			"clue": for i in int(v): GameState.add_clue(GameState.CLUE_IDS[i])
			"key": GameState.key_found(v)
			"keyused": GameState.key_used(v)
			"seal": Secrets.claim_seal(int(v))
			"card": GameState.has_card = true
			"rec":      # avvia la registrazione di bordo (prova)
				var cvr: Object = GameState.convoy_node
				if cvr != null:
					cvr.call("start_recording")
			"ev": GameState.convoy_event.emit(v)      # prova: emette un evento del convoglio (lenin_woken, dc_door_locked, ...)
			"tplamp":      # prova: davanti alla lampada del robot Lenin (gruppo lenin_lamp), a 3 m
				var lamps := get_tree().get_nodes_in_group("lenin_lamp")
				if lamps.size() > 0:
					var lp: Vector3 = (lamps[0] as Node3D).global_position
					main.player.teleport(Vector3(lp.x, lp.y - 0.9, lp.z + 3.0), 0.0)
					print("DAXLAMP ", lp, " energy=", (lamps[0] as Light3D).light_energy)
				else:
					print("DAXLAMP nessuna lampada nel gruppo")
			"lask":      # prova: sceglie la domanda N (0..4) del menu Lenin
				for ch in get_children():
					if ch is LeninVoice:
						ch._ask(ch.QUESTIONS[int(v)], Label.new())
			"lclose":
				for ch in get_children():
					if ch is LeninVoice:
						ch.close_questions()
			"lamp":
				for ln in get_tree().get_nodes_in_group("lenin_lamp"):
					print("DAXLAMPE ", snappedf((ln as Light3D).light_energy, 0.01))
			"genreal":      # prova: accensione normale del generatore (come in gioco: tessera + uso)
				GameState.has_card = true
				main.level.call("_generator_use", MeshInstance3D.new())
			"ride":      # prova: l'eroe sale sulla cabina
				var elr: Object = main.level.get("elevator")
				main.player.teleport(elr.cage.global_position + Vector3(0.3, 0.2, 0.2), 0.0)
			"lever": main.level.get("elevator").call("_top_lever")
			"elev": main.level.get("elevator").call(v)      # prova: chiama un metodo dell'ascensore (_top_lever = chiama, _cage_lever = invia, _bottom_call)
			"ridey":      # prova: eroe sulla cabina a una quota relativa (v = metri sopra il pavimento) e orientato verso B
				var elq: Object = main.level.get("elevator")
				main.player.teleport(elq.cage.global_position + Vector3(0.1, float(v) if v != "" else 0.15, 0.3), atan2(-elq.right.x, -elq.right.z), deg_to_rad(-8))
			"elog":
				var ell: Object = main.level.get("elevator")
				print("DAXELOG state=", ell.state, " cage_y=", snappedf(ell.cage.position.y, 0.1), " player_y=", snappedf(main.player.global_position.y, 0.1), " powered=", ell.powered)
			"rexset":      # prova: ferisce Rex e mette Moschito in modalita' offensiva, per vedere il ripristino
				var dg := get_tree().get_first_node_in_group("dog999")
				if dg != null:
					dg.hp = float(dg.hp) * 0.5
				GameState.drone_offensive = true
			"rlog":
				var dg2 := get_tree().get_first_node_in_group("dog999")
				var dr2 := get_tree().get_first_node_in_group("drone")
				var lv2: Object = main.level
				var es := "-"
				if lv2 != null and "elevator" in lv2 and lv2.get("elevator") != null:
					es = String(lv2.get("elevator").state) + " cage_y=" + str(snappedf(lv2.get("elevator").cage.position.y, 0.1))
				print("DAXREST rex_hp=", (dg2.hp if dg2 != null else -1.0), " rex_pos=", (dg2.global_position if dg2 != null else Vector3.ZERO), " mos_off=", GameState.drone_offensive, " mos_visited=", (dr2.visited.size() if dr2 != null else -1), " mos_pos=", (dr2.global_position if dr2 != null else Vector3.ZERO), " player=", main.player.global_position, " elevator=", es, " gen=", GameState.generator_on)
			"gen": main._powered()
			"touch": GameSettings.set_touch(float(v))
			"tpe":      # davanti all'ascensore (prova): tpe=distanza,sfasamento
				var el: Object = main.level.get("elevator")
				if el != null:
					var pr := v.split(",")
					var ctr: Vector3 = el.center + el.fwd * float(pr[0]) + el.right * (float(pr[1]) if pr.size() > 1 else 0.0)
					var yy: float = el.ybot if pr.size() > 2 and pr[2] == "b" else el.ytop
					main.player.teleport(Vector3(ctr.x, yy + 0.15, ctr.z), atan2(-el.fwd.x, -el.fwd.z) + PI, deg_to_rad(float(pr[3])) if pr.size() > 3 else 0.0)
					print("DAXELEV state=", el.state, " cage_y=", snappedf(el.cage.position.y, 0.1), " ytop=", el.ytop, " ybot=", el.ybot, " powered=", el.powered, " player_y=", snappedf(main.player.global_position.y, 0.1))
			"hurt": GameState.health = int(v)
			"tp":
				var p := v.split(",")
				main.player.teleport(Vector3(float(p[0]), float(p[1]), float(p[2])), 0.0)
			"cvpower":
				var cvp: Object = GameState.convoy_node
				if cvp != null:
					cvp.call("apply_saved_state", {"bunker_open": true, "lab_power": true, "reactor_key": true})
			"cvset":
				var cv: Object = GameState.convoy_node
				if cv != null:
					cv.call("apply_saved_state", {"office_key": true, "lab_sector_key": true, "bunker_open": true})
			"save": print("DAXSAVE manual ", SaveGame.write(SaveGame.capture(main, {"objectives": Objectives.to_data()})))
			"dump": print("DAXSTATE hp=", GameState.health, " pos=", main.player.global_position, " level=", main.level_n, " keys=", GameState.keys, " clues=", GameState.clues.size(), " seals=", Secrets.count(), " cv=", (GameState.convoy_node.call("get_saved_state") if GameState.convoy_node != null else {}), " obj=", Objectives.done.keys())
			"shot":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, v])
				print("DAXSHOT ", v)
			"say": GameState.say(v)      # prova: mostra un messaggio a schermo (chiave di traduzione o testo)
			"skipintro":      # prova: preme SKIP sulla cinematica dell'intro, se c'e'
				for ic in ui.get_children():
					if ic is IntroCine:
						ic._finish(true)
			"mark": print("DAXMARK ", v, " t_ms=", Time.get_ticks_msec())      # prova: segna un istante nel log
			"quit": get_tree().quit()
