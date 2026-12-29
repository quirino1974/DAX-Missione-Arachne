class_name LeninVoice
extends Node
const VoiceEnvC := preload("res://scripts/ui/voice_env.gd")      # preload: non dipende dalla cache delle classi
## Voce del robot LENIN DRONE SERIES 01042: clip lenin_01..08 sul bus Voice, sottotitolo, lampada che pulsa a tempo
## (gruppo "lenin_lamp", inviluppo calcolato dal WAV) e menu delle domande. Legge solo segnali di GameState: nessun file dei livelli toccato.
## Eventi: convoy_event "lenin_woken" (clip 1), messaggi MSG_ROBOT_1 (clip 2+3) e MSG_ROBOT_2 (clip 4), "dc_door_locked" (5), "dc_door_opened" (6),
## "lenin_ask" (clip 7 + menu domande).

const DIR := "res://assets/audio/voices/"
const CLIPS := {1: "lenin_01_online", 2: "lenin_02_key", 3: "lenin_03_smirnov", 4: "lenin_04_hint", 5: "lenin_05_sealed", 6: "lenin_06_granted", 7: "lenin_07_records", 8: "lenin_08_arachne", 9: "hero_dd1", 10: "hero_dd2", 11: "hero_flame", 12: "rv_lenin_report", 13: "rv_lenin_stop", 14: "rv_msg_robot_3"}      # 12-14 (voice 178): .ogg, see _path()
const WIN := 0.05          # finestra dell'inviluppo, secondi
const QUESTIONS := [        # [chiave domanda, clip da riprodurre (0 = nessuna), chiave del testo di risposta]
	["LENIN_Q0", 0, "LENIN_REPORT"],      # Rapporto sulle condizioni della base (si apre da solo alla prima conversazione)
	["LENIN_Q1", 2, "LENIN_2"],
	["LENIN_Q2", 3, "LENIN_3"],
	["LENIN_Q5", 4, "LENIN_4"],
	["LENIN_Q3", 14, "MSG_ROBOT_3"],
	["LENIN_Q4", 8, "LENIN_A4"],
	["LENIN_Q6", 13, "LENIN_STOP"],      # Compare dopo il rapporto; "fermi tutto facendo esplodere il reattore, la porta e chiusa, cerca la chiave"
]

var player: AudioStreamPlayer
var queue: Array = []              # clip in attesa
var sub: Label
var sub_t := 0.0
var layer: CanvasLayer
var env: Array = []                # inviluppo del clip corrente (0..1 per finestra)
var t_play := 0.0
var cur := 0
var last_locked := -100.0
var woken_done := false
var menu: Control
var menu_was_paused := false
var _base := {}                    # luce -> energia base

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = CanvasLayer.new()
	layer.layer = 24      # sotto le schermate di Flow (layer 25): niente sottotitoli sopra game over e pausa
	add_child(layer)
	sub = DaxScreens.label("", 30, Color(0.95, 0.9, 0.7), false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	sub.offset_left = 120
	sub.offset_right = -120
	sub.offset_top = -190
	sub.offset_bottom = -110
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	sub.add_theme_constant_override("outline_size", 8)
	sub.modulate.a = 0.0
	sub.visible = false      # La riga grande non si mostra piu' (resta il testo per i controlli); il sottotitolo e' una bolla del HUD
	layer.add_child(sub)
	player = AudioStreamPlayer.new()
	player.bus = "Voice"
	player.volume_db = -1.0
	add_child(player)
	player.finished.connect(_next)
	GameState.convoy_event.connect(_on_event)
	if "--leninmenu" in OS.get_cmdline_user_args():      # prova: apre il menu del robot dopo 14 s
		get_tree().create_timer(14.0).timeout.connect(func(): open_questions())
	GameState.message.connect(_on_message)

func _on_event(ev: String) -> void:
	match ev:
		"lenin_woken": say([1], false)
		"dc_door_locked":
			var now := Time.get_ticks_msec() / 1000.0
			if now - last_locked > 8.0:
				last_locked = now
				say([5], true)
		"dc_door_opened":
			if cur != 6 and not queue.has(6):
				say([6], true)
		"hero_dd1": say([9], false)      # Battuta dell'eroe alla prima raccolta dei dum dum (il sottotitolo e' il messaggio del HUD)
		"hero_dd2": say([10], false)
		"hero_flame": say([11], false)      # Battuta alla prima raccolta del lanciafiamme
		"lenin_ask":
			say([7], true)
			open_questions()

func _on_message(text: String) -> void:
	if text == tr("MSG_ROBOT_1"):
		say([2, 3], false)
	elif text == tr("MSG_ROBOT_2"):
		say([4], false)

## accoda clip; with_sub = mostra il sottotitolo proprio (i clip legati a un messaggio del HUD usano il testo del messaggio)
var _sub_clips := {}
func say(clips: Array, with_sub: bool) -> void:
	for c in clips:
		queue.append(c)
		_sub_clips[c] = with_sub
	if not player.playing:
		_next()

func _next() -> void:
	cur = 0
	if queue.is_empty():
		return
	cur = int(queue.pop_front())
	var path: String = DIR + String(CLIPS[cur]) + (".ogg" if cur >= 12 else ".wav")
	if not ResourceLoader.exists(path):
		_next()
		return
	var st := load(path) as AudioStream
	player.stream = st
	player.play()
	t_play = 0.0
	env = (VoiceEnvC.DATA.get(String(CLIPS[cur]), []) as Array)      # inviluppo precalcolato (voice_env.gd)
	if _sub_clips.get(cur, false):
		sub.text = tr("LENIN_%d" % cur)
		sub_t = st.get_length() + 0.6
		var hh := get_tree().get_first_node_in_group("hud")      # Il sottotitolo e' una bolla piccola sul bordo sinistro (non piu' la riga grande in basso)
		if hh != null and hh.has_method("bubble"):
			hh.call("bubble", sub.text, Color(0.9, 0.35, 0.25), maxf(4.5, st.get_length() + 0.8))
	print("LENINVOICE clip ", cur, " ", snappedf(st.get_length(), 0.1), " s")

func _process(delta: float) -> void:
	GameState.flags["lenin_menu"] = true      # dice al convoglio che il menu domande esiste (il tocco emette lenin_ask)
	if menu != null:
		sub.modulate.a = 0.0
	elif sub_t > 0.0:
		sub_t -= delta
		sub.modulate.a = clampf(sub_t / 0.4, 0.0, 1.0) if sub_t < 0.4 else minf(1.0, sub.modulate.a + delta * 5.0)
	else:
		sub.modulate.a = 0.0
	var e := 0.0
	if player.playing and not env.is_empty():
		t_play = player.get_playback_position()
		e = float(env[clampi(int(t_play / WIN), 0, env.size() - 1)])
	for n in get_tree().get_nodes_in_group("lenin_lamp"):
		if n is Light3D:
			var l := n as Light3D
			if not _base.has(l):
				_base[l] = l.light_energy
			l.light_energy = float(_base[l]) * (1.0 + 2.2 * e)

# ------------------------------------------------------------------ menu domande
func open_questions() -> void:
	if menu != null:
		return
	menu_was_paused = get_tree().paused
	get_tree().paused = true
	menu = DaxScreens.root()
	DaxScreens.shade(menu, 0.93)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.offset_left = -430
	col.offset_right = 430
	col.offset_top = -300
	col.offset_bottom = 300
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_child(col)
	var h := DaxScreens.label("LENIN DRONE 01042", 40)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(h)
	var first := not bool(GameState.flags.get("lenin_report", false))      # La prima volta il robot riferisce le condizioni della base
	if first:
		say([12], false)      # Il rapporto e' anche parlato
	var ans := DaxScreens.label(tr("LENIN_REPORT") if first else tr("LENIN_7"), 20 if first else 24, Color(0.95, 0.9, 0.7), false)
	ans.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ans.custom_minimum_size = Vector2(860, 150 if first else 96)
	col.add_child(ans)
	GameState.flags["lenin_report"] = true
	var grid := GridContainer.new()      # due colonne: a 720 p di altezza sette domande in fila unica portavano CLOSE fuori schermo
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	col.add_child(grid)
	for q in QUESTIONS:
		if q[0] == "LENIN_Q6" and not bool(GameState.flags.get("lenin_report", false)):
			continue
		var b := DaxScreens.button(tr(q[0]), func(): _ask(q, ans), 426)
		b.add_theme_font_size_override("font_size", 24)
		b.custom_minimum_size.y = 64
		grid.add_child(b)
	var cl := DaxScreens.button("CLOSE", close_questions, 860, true)
	cl.custom_minimum_size.y = 64
	col.add_child(cl)
	layer.add_child(menu)
	sub.modulate.a = 0.0
	sub_t = 0.0      # il menu copre il sottotitolo: la risposta e nel testo del menu

func _ask(q: Array, ans: Label) -> void:
	ans.text = tr(q[2])
	ans.add_theme_font_size_override("font_size", 20 if q[0] in ["LENIN_Q0", "LENIN_Q6"] else 24)
	if q[0] == "LENIN_Q6":
		GameState.flags["lenin_stop"] = true      # salvato con GameState.flags: il Diario registra la tappa (pista + obiettivo "TAKE THE REACTOR CONTROL KEY")
		Objectives.lead("reactordoor")
	if q[0] == "LENIN_Q3":
		GameState.flags["hint_cooling_robot"] = true      # seconda fonte sul raffreddamento del reattore (diario: appunto / MISSION CHANGED)
	if int(q[1]) > 0:
		queue.clear()
		player.stop()
		say([int(q[1])], false)

func close_questions() -> void:
	if menu != null:
		menu.queue_free()
		menu = null
	get_tree().paused = menu_was_paused
