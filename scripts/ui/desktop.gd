extends Node
## Comandi da PC (Windows/Linux): mouse catturato, tasti, schermo intero, testi senza i pulsanti del telefono.
## Attivo solo fuori da Android, e nelle build di sviluppo solo senza argomenti di prova (o con --pcmode):
## selftest, route e prove touch vedono il gioco del telefono, identico. Si carica con preload (nessun class_name).

const CFG := "user://desktop.cfg"
const HUD_SCRIPT := "res://scripts/ui/hud.gd"
## [tasto, azione]: elenco mostrato nel menu di pausa
const KEYS := [["W A S D / arrows", "move"], ["SHIFT", "run forward"], ["Mouse", "look"], ["Left button", "fire"],
	["Right button / B", "fire both barrels"], ["R", "reload"], ["Q / wheel", "change weapon"], ["X", "shell type"],
	["E / SPACE", "use"], ["F", "torch"], ["T", "tracer"], ["G", "gas grenade"], ["V", "drone attack"], ["M", "map"],
	["TAB", "diary"], ["ESC", "pause / back"], ["F11", "full screen"]]
## frasi dei messaggi di gioco che nominano i pulsanti del telefono
const WORDS := [["press USE", "press E"], ["Use the TRACE button", "Press T"], ["press WEAPON", "press Q"],
	["Press ATTACK (or V)", "Press V"], ["Press GAS to throw", "Press G to throw"], ["PRESS MAP TO CLOSE", "PRESS M TO CLOSE"]]

static var _on := -1

var hud
var fullscreen := true

static func on() -> bool:
	if _on < 0:
		var pc := not OS.has_feature("mobile")
		if pc and not OS.has_feature("release"):
			var args := OS.get_cmdline_user_args()
			pc = args.is_empty() or args.has("--pcmode")
		_on = 1 if pc else 0
	return _on == 1

static func words(t: String) -> String:
	if on():
		for w in WORDS:
			t = t.replace(w[0], w[1])
	return t

static func help_text() -> String:
	var s := ""
	for k in KEYS:
		s += "%s: %s\n" % [k[0], k[1]]
	return s.strip_edges()

func _ready() -> void:
	name = "Desktop"
	add_to_group("desktop")
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.emulate_touch_from_mouse = false      # il clic non deve muovere il joystick ne la visuale come un dito
	var cf := ConfigFile.new()
	if cf.load(CFG) == OK:
		fullscreen = bool(cf.get_value("video", "fullscreen", true))
	_apply_window()
	get_tree().auto_accept_quit = false

## chiusura (QUIT GAME, finestra, ALT+F4). Nella build release di Linux lo smontaggio del motore va in "double free" dopo l'ultimo
## fotogramma : salvataggi e impostazioni sono gia' su disco, quindi il processo si chiude senza smontaggio.
func quit_game() -> void:
	if OS.has_feature("release"):
		OS.kill(OS.get_process_id())
	else:
		get_tree().quit()

func _apply_window() -> void:
	DisplayServer.window_set_min_size(Vector2i(960, 540))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	_apply_window()
	var cf := ConfigFile.new()
	cf.set_value("video", "fullscreen", fullscreen)
	cf.save(CFG)

## il mouse serve al gioco (catturato) o ai menu (libero)?
func wants_capture() -> bool:
	return DisplayServer.window_is_focused() and hud.player != null and not hud._menu_open() \
		and get_tree().get_first_node_in_group("recording") == null

func captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func _flow() -> Node:
	var sc := get_tree().current_scene
	return sc.get("flow") if sc != null else null

func _process(_delta: float) -> void:
	var want := wants_capture()
	if want != captured():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if want else Input.MOUSE_MODE_VISIBLE
	if not want:
		hud.fire_held = false
		hud.run_on = false
		hud.look_acc = Vector2.ZERO
	else:
		hud.run_on = Input.is_key_pressed(KEY_SHIFT) and (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	var f := _flow()
	if f != null and f.pause_btn != null:      # niente pulsante II sul PC: c'e' ESC
		f.pause_btn.modulate.a = 0.0
		f.pause_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.pause_btn.focus_mode = Control.FOCUS_NONE

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and hud != null:
		hud.fire_held = false
		var f := _flow()
		if f != null and not get_tree().paused:
			f.open_pause()

func _input(ev: InputEvent) -> void:
	var p = hud.player
	if ev is InputEventMouseMotion:
		if captured() and p != null and p.input_enabled:
			hud.look_acc += (ev as InputEventMouseMotion).screen_relative * 0.72      # con LOOK SPEED al 100%: 0,003 rad per pixel
	elif ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			hud.fire_held = false
		if not captured() or not mb.pressed or p == null or not p.input_enabled:
			return
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				hud.fire_held = true
				hud.fire_tap_t = hud.FIRE_TAP_BUFFER
			MOUSE_BUTTON_RIGHT: _fire_both()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN: p.switch_weapon()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var k := ev as InputEventKey
		if k.keycode == KEY_F11 or (k.keycode == KEY_ENTER and k.alt_pressed):
			toggle_fullscreen()
			get_viewport().set_input_as_handled()
		elif (k.keycode == KEY_ESCAPE and _back()) or (k.physical_keycode == KEY_TAB and hud.diary.visible):
			if k.physical_keycode == KEY_TAB:
				hud.diary.close_panel()
			get_viewport().set_input_as_handled()
		elif captured() and p != null and p.input_enabled:
			if k.physical_keycode == KEY_T:
				GameState.set_tracer(not GameState.tracer_on)
				Sfx.play("click")
			elif k.physical_keycode == KEY_B:
				_fire_both()

func _fire_both() -> void:
	if GameState.weapon == GameState.Weapon.DOUBLE:
		hud.player.fire_double()

## ESC con un pannello aperto: lo chiude. Ritorna false se non c'era niente (allora e' la pausa di Flow)
func _back() -> bool:
	if hud.keypad.visible:
		return false      # il tastierino gestisce ESC da solo
	if hud.diary.visible:
		hud.diary.close_panel()
		return true
	if hud.settings.visible:
		hud.settings.close()
		return true
	if hud.about.visible:
		hud.about.visible = false
		return true
	var f := _flow()
	if f == null:
		return false
	for ch in f.get_children():
		if ch is LeninVoice and ch.menu != null:
			ch.close_questions()
			return true
	if f.overlay != null:
		f._set_overlay(null)
		return true
	return false
