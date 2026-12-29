extends Control
## HUD e comandi touch: joystick a sinistra, sguardo a destra, pulsanti (spara, ricarica, torcia, arma, usa, diario),
## barre di salute, batteria e filtro, munizioni, punteggio, messaggi, maschera.

signal diary_requested

const Desktop = preload("res://scripts/ui/desktop.gd")      # comandi da PC

var move_vec := Vector2.ZERO
var look_acc := Vector2.ZERO
var fire_held := false
## Tocco/clic sparano dove si tocca (opzione "tap to fire" in Impostazioni)
var aim_req := 0                  # contatore: un tocco breve = un colpo nel punto aim_req_pos
var aim_req_pos := Vector2.ZERO
var aim_active := false           # dito premuto da piu' di TAP_HOLD s: sparo a ripetizione nel punto aim_pos (segue il dito)
var aim_pos := Vector2.ZERO
var aim_ver := 0                  # cambia quando il dito si sposta
var tap_cand := {}                # indice del tocco -> [partenza, tempo, spostamento, ultima posizione]
var safe_taps := {}                # Tocchi "sguardo" iniziati in zona sicura, indice -> [partenza, msec]
var panel_taps := {}              # Tocchi fuori dai pulsanti, indice -> [partenza, msec]: un tocco breve sulla pulsantiera la preme
const PANEL_TAP := 140.0          # raggio attorno alla pulsantiera (px): la mira non deve essere precisa
const TAP_HOLD := 0.25
const TAP_SLOP := 30.0            # oltre questo spostamento (px) il tocco e' un trascinamento: guarda in giro come prima
## joystick di movimento: nasce dove appoggia il pollice nella meta' sinistra
const JOY_R := 95.0               # raggio (x dimensione pulsanti)
const JOY_DEAD := 0.14            # zona morta (frazione del raggio)
const JOY_FULL := 0.92            # a questa frazione si cammina gia' a velocita' piena
const RUN_AT := 1.35              # pollice oltre l'anello, in avanti: corsa
const JOY_FOLLOW := 1.8           # oltre questa frazione l'origine segue il pollice (inversione rapida)
const HIT_PAD := 14.0
const FIRE_TAP_BUFFER := 0.3      # un tocco rapido su FIRE resta valido finche' l'arma puo' sparare
var run_on := false
var fire_tap_t := 0.0
var _fire_from := {}              # indice -> punto di partenza del dito su FIRE (finche' non supera FIRE_SLOP)
const FIRE_SLOP := 6.0
## pulsanti di gioco: nome, distanza dall'angolo in basso a destra (x, y), raggio
const PAD := [["fire", 150, 160, 92], ["reload", 320, 82, 52], ["weapon", 320, 212, 52], ["use", 305, 345, 56], ["torch", 150, 330, 46],
	["tracer", 440, 196, 40], ["dbl", 56, 330, 40], ["ammo", 56, 425, 38], ["gas", 440, 82, 46]]
const TOP_ROW := ["diary", "map", "dmode", "settings", "about", "quality", "debug"]
var player: Node
var diary: Control
var keypad: Keypad
var about: Control
var settings: SettingsMenu
var mask: ColorRect
var touches := {}          # indice -> ruolo
var joy_origin := Vector2.ZERO
var joy_pos := Vector2.ZERO
var joy_active := false
var dmsgs: Array = []      # messaggi del drone [testo, tempo residuo]
var msgs: Array = []       # [testo, tempo residuo]
var pending: Array = []    # messaggi in coda: entrano quando c'e' posto sullo schermo (nessuna sovrapposizione)
const MSG_STACK_BOTTOM := 392.0      # bordo basso massimo della pila: i pannelli del drone partono a 400
var fps_text := ""
var fps_acc := 0.0
var breath_t := 0.0
var debug_cb := Callable()
var font: Font
var show_debug := true
var buttons := {}          # nome -> [centro, raggio]
var flash := 0.0
var hostile_ov: HostileOverlay

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hud")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = load("res://assets/fonts/SairaStencilOne-Regular.ttf") if ResourceLoader.exists("res://assets/fonts/SairaStencilOne-Regular.ttf") else ThemeDB.fallback_font
	if font is FontFile and ResourceLoader.exists("res://assets/fonts/LiberationSans-Bold.ttf"):      # il font stencil ha solo il latino: il cirillico passa a Liberation Sans Bold
		font = (font as FontFile).duplicate()
		font.fallbacks = [load("res://assets/fonts/LiberationSans-Bold.ttf")]
	mask = ColorRect.new()
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mm := ShaderMaterial.new()
	mm.shader = load("res://shaders/mask_overlay.gdshader")
	mask.material = mm
	mm.set_shader_parameter("visor", _visor_tex())
	mm.set_shader_parameter("grain", _grain_tex())
	if GameState.flags.has("nograin"):
		mm.set_shader_parameter("grain_amt", 0.0)
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	painter = load("res://scripts/ui/hud_paint.gd").new()
	painter.hud = self
	painter.font = font
	vp.add_child(painter)
	view = TextureRect.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture = vp.get_texture()
	add_child(view)
	static_mask = TextureRect.new()
	static_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	static_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	static_mask.stretch_mode = TextureRect.STRETCH_SCALE
	static_mask.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	static_mask.texture = _static_visor_tex()
	static_mask.show_behind_parent = true
	add_child(static_mask)
	mask.visible = not GameState.flags.has("nomask")
	mask.show_behind_parent = true
	add_child(mask)
	hostile_ov = HostileOverlay.new()      # Scritta e frecce dell'allarme anticipato del drone
	hostile_ov.font = font
	add_child(hostile_ov)
	diary = load("res://scripts/ui/diary.gd").new()
	add_child(diary)
	about = load("res://scripts/ui/about.gd").new()
	add_child(about)
	settings = SettingsMenu.new()
	add_child(settings)
	keypad = Keypad.new()
	add_child(keypad)
	if Desktop.on():
		var desk := Desktop.new()
		desk.hud = self
		add_child(desk)
	GameState.message.connect(_on_message)
	GameState.read_requested.connect(func(id): diary.open_at(id))
	if "--textprobe" in OS.get_cmdline_user_args():      # prova: scritte di esempio per le foto prima/dopo
		var tp = load("res://scripts/ui/text_probe.gd").new()
		tp.hud = self
		add_child(tp)
	

func _on_message(t: String) -> void:
	t = Desktop.words(t)
	if t.begins_with("Moschito") or t.begins_with("Drone") or t.begins_with("Calabrone"):
		var dd := maxf(9.0, 4.0 + t.length() * 0.07)     # tempo di lettura: ~14 caratteri al secondo piu' 4 s
		dmsgs.append([t, dd, dd])
		if dmsgs.size() > 2:
			dmsgs.pop_front()
		return
	var d := maxf(4.5, 2.5 + t.length() * 0.06)
	if GameState.direct_depth > 0:
		_show_direct(t, d)
		return
	pending.append([t, d, d])
	_promote_pending()

## risposta diretta a un'azione: entra subito in cima alla pila. Le bolle che non ci stanno piu' tornano in testa alla coda (nessun avviso perso);
## si scartano solo le risposte ad azioni precedenti gia' rimaste a schermo almeno 1,5 s
func _show_direct(t: String, d: float) -> void:
	msgs = msgs.filter(func(m): return m[0] != t)
	pending = pending.filter(func(m): return m[0] != t)
	var id := GameState.direct_id
	var at := 0
	while at < msgs.size() and msgs[at].size() > 4 and msgs[at][4] == id:
		at += 1
	msgs.insert(at, [t, d, d, Color(0.93, 0.72, 0.08), id])
	while msgs.size() > at + 1 and not _stack_fits(msgs):
		var old: Array = msgs.pop_back()
		if old.size() > 4 and float(old[2]) - float(old[1]) >= 1.5:
			continue
		old[1] = maxf(float(old[1]), 3.0)
		old[2] = old[1]
		pending.push_front(old)

## la pila resta sopra i pannelli di Moschito (meta' schermo)?
func _stack_fits(list: Array) -> bool:
	var texts := []
	for m in list:
		texts.append(m[0])
	var lay: Array = painter.msg_layout(texts)
	return float(lay.back()) <= maxf(MSG_STACK_BOTTOM, painter.size.y * 0.5 + 32.0)

## Bolla piccola sul bordo sinistro per chi non passa da GameState.message (sottotitoli di Lenin, avvisi degli obiettivi); non riemette il messaggio (niente doppie voci)
func bubble(t: String, accent := Color(0.93, 0.72, 0.08), dur := -1.0) -> void:
	t = Desktop.words(t)
	var d := dur if dur > 0.0 else maxf(4.5, 2.5 + t.length() * 0.06)
	pending.append([t, d, d, accent])
	_promote_pending()

## porta i messaggi in coda sullo schermo finche' la pila resta sopra i pannelli di Moschito (meta' schermo); il primo entra sempre
func _promote_pending() -> void:
	while pending.size() > 0:
		if msgs.size() > 0 and not _stack_fits(msgs + [pending[0]]):
			return
		msgs.append(pending.pop_front())

func open_diary() -> void:
	diary.open_at("")

func take_look() -> Vector2:
	var v := look_acc
	look_acc = Vector2.ZERO
	return v

func _layout() -> void:
	var sz := size
	# comandi di gioco: posizioni e raggi scalati insieme dall'angolo in basso a destra, quindi senza sovrapposizioni a ogni dimensione (80-130%)
	var ts := GameSettings.touch()
	buttons = {}
	for g in PAD:
		buttons[g[0]] = [Vector2(sz.x, sz.y) - Vector2(g[1], g[2]) * ts, float(g[3]) * ts]
	# comandi di servizio: una sola riga in alto a destra, di misura fissa
	for i in TOP_ROW.size():
		buttons[TOP_ROW[i]] = [Vector2(sz.x - 39.0 - i * 78.0, 39.0), 31.0]

## pulsante AMMO (normale / dum dum): solo con pompa o doppietta in mano e se si hanno cartucce dum dum (o se sono selezionate)
func ammo_button_visible() -> bool:
	return GameState.uses_shells() and (GameState.dd_shells > 0 or GameState.ammo_sel == 1 or GameState.shot_is_dd())

## pulsante sotto il dito; con due bersagli vicini vince quello col bordo piu' vicino
func _hit(pos: Vector2) -> String:
	var best := ""
	var best_d := HIT_PAD
	for k in buttons:
		if k == "use" and (player == null or player.current_interact == null):
			continue
		if k == "debug" and not show_debug:
			continue
		if k == "dbl" and GameState.weapon != GameState.Weapon.DOUBLE:
			continue
		if k == "ammo" and not ammo_button_visible():
			continue
		if k == "gas" and GameState.bug_nades <= 0:
			continue
		var b: Array = buttons[k]
		var d: float = pos.distance_to(b[0]) - float(b[1])
		if d <= best_d:
			best = k
			best_d = d
	return best

func _menu_open() -> bool:
	return diary.visible or about.visible or keypad.visible or settings.visible or get_tree().paused

## stacca un dito: annulla solo cio' che quel dito teneva; `tap` = sollevato davvero (puo' valere come colpo), non annullato
func _release(idx: int, pos: Vector2, tap: bool) -> void:
	var role: String = touches.get(idx, "")
	touches.erase(idx)
	_fire_from.erase(idx)
	var pt: Array = panel_taps.get(idx, [])
	panel_taps.erase(idx)
	var on_panel := tap and not pt.is_empty() and pos.distance_to(pt[0]) <= TAP_SLOP and Time.get_ticks_msec() - int(pt[1]) < 400 and _press_lift_panel(pos)
	if on_panel and role == "tap":      # il tocco ha premuto la pulsantiera: non e' un colpo
		tap_cand.erase(idx)
		role = ""
	if role == "move":
		move_vec = Vector2.ZERO
		joy_active = false
		run_on = false
	elif role == "fire":
		fire_held = touches.values().has("fire")
		if not tap:      # tocco annullato dal sistema: non resta nessun colpo in attesa
			fire_tap_t = 0.0
	elif role == "tap":      # tocco breve: un colpo nel punto toccato
		var cd: Array = tap_cand.get(idx, [pos, 0.0, Vector2.ZERO, pos])
		if tap:
			aim_req_pos = cd[3]
			aim_req += 1
		tap_cand.erase(idx)
	elif role == "aim":
		aim_active = false
	elif role == "look" and tap and safe_taps.has(idx):      # Tocco breve e fermo dove si voleva sparare
		var st: Array = safe_taps[idx]
		if pos.distance_to(st[0]) <= TAP_SLOP and Time.get_ticks_msec() - int(st[1]) < 400:
			player.warn_safe_zone()
	safe_taps.erase(idx)
	if on_panel:
		safe_taps.clear()

## tocco diretto sulla pulsantiera dell'ascensore proposta in quel momento (i soli comandi con zona d'uso)
func _press_lift_panel(pos: Vector2) -> bool:
	if player == null or not player.input_enabled or player.current_interact == null or not player.current_interact.zone.is_valid():
		return false
	var at: Vector3 = player.current_interact.global_position
	if player.cam.is_position_behind(at) or player.cam.unproject_position(at).distance_to(pos) > PANEL_TAP:
		return false
	player.do_interact()
	return true

## menu, pausa, app in secondo piano: nessun comando deve restare incastrato (il sollevamento del dito puo' non arrivare)
func release_all() -> void:
	for idx in touches.keys():
		_release(idx, Vector2.ZERO, false)
	look_acc = Vector2.ZERO
	fire_tap_t = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or (what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("mobile")):
		release_all()

func _input(ev: InputEvent) -> void:
	if _menu_open():
		if not touches.is_empty():
			release_all()
		return
	_layout()
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if touches.has(ev.index):      # stesso dito ripremuto senza sollevamento ricevuto
				_release(ev.index, ev.position, false)
			var b := _hit(ev.position)
			if b != "":
				touches[ev.index] = b
				if b == "fire":
					_fire_from[ev.index] = ev.position
				_press(b)
				return
			panel_taps[ev.index] = [ev.position, Time.get_ticks_msec()]
			if ev.position.x < size.x * 0.5:
				if not touches.values().has("move"):
					touches[ev.index] = "move"
					joy_active = true
					joy_origin = ev.position
					joy_pos = ev.position
					move_vec = Vector2.ZERO
					run_on = false
			else:
				if player != null and tap_cand.is_empty() and not aim_active and player.tap_fire_ok():
					touches[ev.index] = "tap"
					tap_cand[ev.index] = [ev.position, 0.0, Vector2.ZERO, ev.position]
				else:
					touches[ev.index] = "look"
					if player != null and GameSettings.tap_fire() and not player.can_fire_here():
						safe_taps[ev.index] = [ev.position, Time.get_ticks_msec()]
		else:
			_release(ev.index, ev.position, not ev.canceled)
	elif ev is InputEventScreenDrag:
		var role: String = touches.get(ev.index, "")
		if role == "move":
			_joy_drag(ev.position)
		elif role == "look":
			look_acc += ev.relative
		elif role == "fire":      # mira trascinando mentre si tiene FIRE
			if _fire_from.has(ev.index):
				if ev.position.distance_to(_fire_from[ev.index]) > FIRE_SLOP:
					look_acc += ev.position - (_fire_from[ev.index] as Vector2)
					_fire_from.erase(ev.index)
			else:
				look_acc += ev.relative
		elif role == "tap":
			var cd: Array = tap_cand.get(ev.index, [])
			if not cd.is_empty():
				cd[2] += ev.relative
				cd[3] = ev.position
				if (cd[2] as Vector2).length() > TAP_SLOP:      # trascinamento: e' uno sguardo, non uno sparo
					touches[ev.index] = "look"
					look_acc += cd[2]
					tap_cand.erase(ev.index)
		elif role == "aim":
			aim_pos = ev.position
			aim_ver += 1

## analogico: zona morta, poi velocita' proporzionale fino a piena; oltre l'anello in avanti si corre
func _joy_drag(pos: Vector2) -> void:
	var r := JOY_R * GameSettings.touch()
	var d := pos - joy_origin
	if d.length() > r * JOY_FOLLOW:
		joy_origin = pos - d.normalized() * r * JOY_FOLLOW
		d = pos - joy_origin
	var k := d.length() / r
	var dir := d.normalized()
	move_vec = dir * clampf((k - JOY_DEAD) / (JOY_FULL - JOY_DEAD), 0.0, 1.0)
	run_on = k >= RUN_AT and dir.y < -0.5
	joy_pos = joy_origin + d.limit_length(r * (RUN_AT if run_on else 1.0))

func _press(b: String) -> void:
	match b:
		"fire":
			fire_held = true
			fire_tap_t = FIRE_TAP_BUFFER
		"reload": player.start_reload()
		"dbl": player.fire_double()
		"weapon": player.switch_weapon()
		"tracer":
			GameState.set_tracer(not GameState.tracer_on)
			Sfx.play("click")
		"torch":
			GameState.toggle_torch()
			Sfx.play("click")
		"ammo": player.cycle_ammo()
		"gas": player.throw_bug_nade()
		"use": player.do_interact()
		"diary": open_diary()
		"map":
			GameState.drone_map_open = not GameState.drone_map_open
			Sfx.play("click")
		"dmode":
			GameState.drone_attack_toggle()
		"about": about.visible = true
		"settings": settings.open()
		"quality": AutoQuality.cycle()
		"debug":
			if debug_cb.is_valid():
				debug_cb.call()

var redraw_t := 0.0
var vp: SubViewport
var static_mask: TextureRect
var mask_allowed := true
var painter: Control
var view: TextureRect
var sig := ""
var force_redraw := true
var grain_t := 0.0

## texture precalcolata della visiera (bordo, appannamento, allarme): evita il calcolo per pixel a schermo intero
func _visor_tex() -> ImageTexture:
	var w := 256
	var h := 144
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var asp := float(w) / float(h)
	for y in h:
		for x in w:
			var uv := Vector2((x + 0.5) / w, (y + 0.5) / h)
			var p := (uv - Vector2(0.5, 0.5)) * Vector2(asp, 1.0)
			var q := (p / Vector2(asp * 0.5, 0.5)).abs()
			var r := pow(pow(q.x, 3.0) + pow(q.y, 3.0), 1.0 / 3.0)
			var rim := smoothstep(1.0, 1.22, r)
			var vig := smoothstep(0.65, 1.3, r) * 0.4
			img.set_pixel(x, y, Color(clampf(rim + vig * 0.85, 0.0, 1.0), smoothstep(0.35, 1.1, r), smoothstep(0.75, 1.3, r), 1.0))
	return ImageTexture.create_from_image(img)

## visiera statica (bordo scuro, vignetta e appannamento medio) in una sola texture con alpha: per Bassa/Media, senza shader a schermo intero
func _static_visor_tex() -> ImageTexture:
	var w := 256
	var h := 144
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var asp := float(w) / float(h)
	for y in h:
		for x in w:
			var uv := Vector2((x + 0.5) / w, (y + 0.5) / h)
			var p := (uv - Vector2(0.5, 0.5)) * Vector2(asp, 1.0)
			var q := (p / Vector2(asp * 0.5, 0.5)).abs()
			var r := pow(pow(q.x, 3.0) + pow(q.y, 3.0), 1.0 / 3.0)
			var rim := smoothstep(1.0, 1.22, r)
			var vig := smoothstep(0.65, 1.3, r) * 0.4
			var dark := clampf(rim + vig * 0.85, 0.0, 1.0)
			var fog := 0.21 * smoothstep(0.35, 1.1, r)
			var c := Color(0.78, 0.84, 0.86) * fog
			var oc := c.lerp(Color(0.01, 0.01, 0.012), dark)
			img.set_pixel(x, y, Color(oc.r, oc.g, oc.b, clampf(dark + fog * 0.6, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _grain_tex() -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_L8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for y in 256:
		for x in 256:
			var g := rng.randf()
			img.set_pixel(x, y, Color(g, g, g, 1.0))
	return ImageTexture.create_from_image(img)

func _process(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_process_impl(delta)
	GameState.prof_add("hud", Time.get_ticks_usec() - _t0)

func _process_impl(delta: float) -> void:
	if _menu_open() and not touches.is_empty():
		release_all()
	elif player != null and not player.input_enabled:      # scene filmate: lo sguardo non si accumula per poi scattare alla fine
		look_acc = Vector2.ZERO
		fire_tap_t = 0.0
	if not tap_cand.is_empty() or aim_active:      # Un tocco fermo da TAP_HOLD s passa a sparo a ripetizione; con un menu aperto tutto si annulla
		if _menu_open():
			tap_cand.clear()
			aim_active = false
		else:
			for ti in tap_cand.keys():
				var cd: Array = tap_cand[ti]
				cd[1] += delta
				if cd[1] >= TAP_HOLD:
					touches[ti] = "aim"
					aim_active = true
					aim_pos = cd[3]
					aim_ver += 1
					tap_cand.erase(ti)
	for m in msgs:
		m[1] -= delta
	for m in dmsgs:
		m[1] -= delta
	while dmsgs.size() > 0 and dmsgs[0][1] <= 0.0:
		dmsgs.pop_front()
	for i in range(msgs.size() - 1, -1, -1):      # una risposta diretta sta in cima e puo' scadere dopo quelle sotto
		if msgs[i][1] <= 0.0:
			msgs.remove_at(i)
	_promote_pending()
	breath_t += delta
	var gas := GameState.gas_level
	var low := GameState.filter < 0.2 and GameState.mask_on
	var mat: ShaderMaterial = mask.material
	var cyc := 4.2 if gas < 0.05 and not low else 2.6
	mat.set_shader_parameter("breath", 0.5 + 0.5 * sin(breath_t * TAU / cyc))
	mat.set_shader_parameter("fogging", 0.1 + (0.2 if low or gas > 0.05 else 0.0))
	mat.set_shader_parameter("alert", 1.0 if (low or gas > 0.05) else 0.0)
	mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	mat.set_shader_parameter("pulse", 0.5 + 0.5 * sin(breath_t * 5.0))
	grain_t += delta
	if grain_t > 0.083:
		grain_t = 0.0
		mat.set_shader_parameter("grain_off", Vector2(randf(), randf()))
	mat.set_shader_parameter("enabled", 1.0 if GameState.mask_on else 0.0)
	# shader a schermo intero (respiro, allarme, grana) solo in Alta o in allarme; altrimenti una texture statica, molto piu' leggera sul telefono
	var heavy := (AutoQuality.rich() or low or gas > 0.05) and not GameState.flags.has("cheapmask")
	mask.visible = heavy and GameState.mask_on and mask_allowed and not GameState.flags.has("nomask")
	static_mask.visible = (not heavy) and GameState.mask_on and mask_allowed and not GameState.flags.has("nomask")
	# la grana a schermo intero si tiene solo in Alta (e in Automatica quando gli fps sono abbondanti): sul telefono costa
	mat.set_shader_parameter("grain_amt", 0.0 if (GameState.flags.has("nograin") or not AutoQuality.rich()) else 0.05)
	fps_acc += delta
	if not get_tree().paused:      # Il HUD gira anche in pausa, il tempo del drone no
		GameState.drone_attack_tick(delta)
	if fps_acc >= 1.0:
		fps_acc = 0.0
		fps_text = "%d fps" % Engine.get_frames_per_second()
		var vrid := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vrid, true)
		print("DAXMS cpu ", snappedf(RenderingServer.viewport_get_measured_render_time_cpu(vrid) + RenderingServer.get_frame_setup_time_cpu(), 0.1), " gpu ", snappedf(RenderingServer.viewport_get_measured_render_time_gpu(vrid), 0.1), " proc ", snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1), " phys ", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1))
		print("DAXPROF ", GameState.prof, " nodi ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " oggetti ", Performance.get_monitor(Performance.OBJECT_COUNT), " orfani ", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), " vram ", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
		print("DAXFPS ", Engine.get_frames_per_second(), " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " objs ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " pos ", player.global_position if player else Vector3.ZERO)
	_refresh()

## ridisegna il HUD nella texture solo se lo stato visibile e' cambiato (o a 8 Hz mentre ci sono messaggi o tocchi attivi)
func _refresh() -> void:
	var gs := GameState
	var isz := Vector2i(maxi(int(size.x), 64), maxi(int(size.y), 64))
	if isz != vp.size:
		vp.size = isz
		force_redraw = true
	var tmr: Rect2 = painter.timer_rect()
	if hostile_ov != null:
		hostile_ov.top_y = painter.alert_top()
		hostile_ov.move_to = painter.alert_spot()
	var parts := [tmr, gs.ammo_sel, int(gs.health), int(ceil(gs.battery * 100.0)), int(ceil(gs.filter * 100.0)), gs.mag(), gs.reserve_now(), gs.rubles, gs.score, gs.clues.size(), int(gs.depth_m), int(ceil(gs.air_tox * 100.0)), gs.torch_on,
		gs.reloading, gs.weapon, str(gs.keys), fire_held, joy_active, snappedf(joy_pos.x, 4.0), snappedf(joy_pos.y, 4.0), snappedf(joy_origin.x, 4.0), snappedf(joy_origin.y, 4.0), run_on, GameSettings.touch(), AutoQuality.label(),fps_text, show_debug,
		player != null and player.current_interact != null, GameState.tracer_on, GameState.drone_offensive, GameState.drone_map_open, GameState.map_ver, int(ceil(GameState.drone_cd)), int(ceil(GameState.drone_energy))]
	if GameState.drone_map_open and GameState.convoy_node != null and is_instance_valid(GameState.convoy_node) and player != null:
		parts.append(Vector2i((Convoy.map_px_of(GameState.convoy_node.to_local(player.global_position)) / 5.0)))
		parts.append(snappedf(player.yaw, 0.3))
	if player != null and player.current_interact != null:
		parts.append(player.current_interact.text())
	for m in dmsgs:
		parts.append(m[0])
		parts.append(int(clampf(m[1], 0.0, 1.0) * 10.0))
		parts.append(int(Time.get_ticks_msec() / 160.0) if m[1] > 0.0 else 0)
	for m in msgs:
		parts.append(m[0])
		parts.append(int(clampf(m[1], 0.0, 1.0) * 10.0))
		if m.size() > 2:
			parts.append(int(clampf(float(m[2]) - float(m[1]), 0.0, 0.35) * 20.0))
	if hostile_ov != null:      # la pila dei messaggi scende sotto la bolla dell'allarme
		parts.append(hostile_ov.cur.is_empty())
		parts.append(int(hostile_ov.last_h))
	if player != null and float(player.aim_marker_t) > 0.0:      # il punto toccato si sposta a ogni fotogramma
		parts.append(Engine.get_process_frames())
	var ns := str(parts)
	if ns != sig or force_redraw:
		sig = ns
		force_redraw = false
		painter.queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
