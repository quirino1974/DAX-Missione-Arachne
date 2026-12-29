class_name ReactorRoom
extends Node3D
## Sala di controllo del propulsore/reattore. Costruita nel sistema di coordinate del pozzo scale (o2):
## +x entra verso il reattore, +z a destra. Livello -3, pavimento y = -10.5. Tutto procedurale, nessun asset esterno.
## Sequenza: porta a vetri si chiude -> ragni sul vetro, crepe a stadi -> plancia: valvola A, valvola B, interruttore pompe
## -> timer 3 minuti, allarme rosso, reattore che si scalda -> condotto di fuga (porta piccola a destra) -> portello.
## Allo zero: esplosione e morte di Dax. Fuga in tempo: finale di vittoria.

signal finished(escaped: bool)

const YF := -10.5
const X_GLASS := 17.8
const X_WIN := 31.8
const TIMER_S := 180.0
const Shell := preload("res://scripts/level/shell_kit.gd")      # gusci a moduli Blender nostri

var cv: Convoy
var wall_m: Material
var floor_m: Material
var player: Node3D
var hud_label: Label
var layer: CanvasLayer

# stato della sequenza
var entered := false
var glass_closed := false
var valve_a := false
var valve_b := false
var cooling_stopped := false
var timer_left := 0.0
var exploded := false
var escaped := false
var door_unlocked := false
var crack_stage := 0
var crack_t := 0.0
var elapsed_in := 0.0
var alarm_t := 0.0
var siren_t := 0.0
var shake := 0.0

var glass_l: Node3D
var glass_r: Node3D
var glass_col: Node
var glass_it: Interactable      # Comando sul vetro chiuso
var esc_door: Node3D
var esc_col: Node
var handle_door: Node3D
var handle_col: Node
var reactor_mat: StandardMaterial3D
var core_light: OmniLight3D
var alarm_lights: Array = []
var crack_quads: Array = []
var heat := 0.0
var spiders_mm: MultiMesh
var sp_data: Array = []
var steam: CPUParticles3D
var steam2: CPUParticles3D          # Strato denso di fumo che compare quando si chiudono le valvole
var steam_mat: StandardMaterial3D
var steam2_mat: StandardMaterial3D
var steam_level := 0.0              # 0..1: livello visibile di fumo (segue steam_target con gradualita')
var steam_target := 0.0
var press_t := 0.0
var pre_siren_t := 0.0
var status_mat: StandardMaterial3D

func build(convoy: Convoy, wm: Material, fm: Material) -> void:
	cv = convoy
	wall_m = wm
	floor_m = fm
	name = "SalaReattore"
	_lobby_and_control()
	_console()
	_hall()
	_escape_duct()
	_glass_door()
	_spiders()
	for ua in OS.get_cmdline_user_args():      # prova: --valvesteam=N chiude N valvole dopo 8 s (foto del fumo a 0, meta e massimo)
		if String(ua).begins_with("--valvesteam="):
			var nv := int(String(ua).substr(13))
			get_tree().create_timer(8.0).timeout.connect(func():
				for vv in nv:
					_valve(vv))
	if "--glassview" in OS.get_cmdline_user_args():
		call_deferred("_glass_view")
	layer = CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	hud_label = Label.new()
	hud_label.visible = false
	# Niente conto alla rovescia grande al centro: striscia piccola sul bordo sinistro (sotto i punti), formato degli avvisi di Moschito
	hud_label.add_theme_font_size_override("font_size", 16)
	hud_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.05, 0.02, 0.02, 0.86)
	hsb.border_color = Color(1.0, 0.28, 0.18, 0.9)
	hsb.border_width_left = 3
	hsb.border_width_top = 3
	hsb.content_margin_left = 12.0
	hsb.content_margin_right = 12.0
	hsb.content_margin_top = 2.0
	hsb.content_margin_bottom = 2.0
	hud_label.add_theme_stylebox_override("normal", hsb)
	hud_label.position = Vector2(14.0, 148.0)      # sotto il pannello di stato (piccolo)
	hud_label.add_to_group("hud_timer")      # messaggi e allarmi del HUD gli stanno sotto
	hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud_label)

# ---------- utilita'
func _solid(pos: Vector3, size: Vector3, parent: Node3D = null) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	b.position = pos
	(parent if parent != null else self).add_child(b)
	return b

## Il vetro chiuso ferma i colpi, ma un colpo sul vetro uccide il ragnetto attaccato dall'altra parte (entro 30 cm dal punto colpito)
class GlassBody extends StaticBody3D:
	var room: Node
	func take_damage(_n: int, hit_pos := Vector3.ZERO) -> void:
		if room != null and is_instance_valid(room):
			room.call("glass_hit", hit_pos)

func _glass_solid(pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := GlassBody.new()
	b.room = self
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	b.position = pos
	add_child(b)
	return b

func glass_hit(gpos: Vector3) -> bool:
	var lp := to_local(gpos)
	var best := 0.32
	var bi := -1
	var bw: ClimbSpider = null
	for i in sp_data.size():
		if sp_dead.has(i):
			continue
		var pp: Vector3
		if sp_walk.has(i) and is_instance_valid(sp_walk[i]):
			pp = to_local((sp_walk[i] as Node3D).global_position)
		else:
			pp = sp_data[i][0]
		var d := Vector2(pp.y - lp.y, pp.z - lp.z).length()
		if d < best:
			best = d
			bi = i
			bw = sp_walk[i] if (sp_walk.has(i) and is_instance_valid(sp_walk[i])) else null
	if bi < 0:
		return false
	if bw != null:
		bw.die(to_global(Vector3(X_GLASS - 0.1, lp.y, lp.z)))
	else:
		kill_mm(bi, to_global(Vector3(X_GLASS - 0.1, lp.y, lp.z)))
	return true

func _wall(pos: Vector3, size: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Shell.wall(size, wall_m)
	m.position = pos
	add_child(m)
	_solid(pos, size)

func _floor_ceil(x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Shell.floor_slab(Vector3(x1 - x0, 0.1, z1 - z0), floor_m)
	m.position = Vector3((x0 + x1) / 2.0, YF - 0.05, (z0 + z1) / 2.0)
	add_child(m)
	_solid(Vector3((x0 + x1) / 2.0, YF - 0.2, (z0 + z1) / 2.0), Vector3(x1 - x0, 0.4, z1 - z0))
	_wall(Vector3((x0 + x1) / 2.0, YF + h + 0.2, (z0 + z1) / 2.0), Vector3(x1 - x0 + 0.4, 0.4, z1 - z0 + 0.4))

func _light(pos: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	l.position = pos
	add_child(l)
	return l

func _inter(prompt: String, pos: Vector3, cb: Callable, reach := 2.2) -> Interactable:
	var it := Interactable.new()
	it.prompt = prompt
	it.reach = reach
	it.position = pos
	it.callback = cb
	add_child(it)
	return it

func _glass_mat(a := 0.18) -> StandardMaterial3D:
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.55, 0.75, 0.8, a)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	return gm

# ---------- ingresso e sala controllo
func _lobby_and_control() -> void:
	var h := 4.4
	# anticamera x 14..17.8 (porta nucleare a x=14), z 2.4..5.6
	# anticamera allargata: z 1.2..6.8 (5.6 m) davanti alla nuova porta a vetri, il varco della porta nucleare resta a z 2.4..5.6 con due fianchi pieni
	_floor_ceil(14.2, X_GLASS, 1.2, 6.8, 3.4)
	_wall(Vector3(16.0, YF + 1.7, 1.1), Vector3(3.8, 3.4, 0.2))
	_wall(Vector3(16.0, YF + 1.7, 6.9), Vector3(3.8, 3.4, 0.2))
	_wall(Vector3(14.1, YF + 1.7, 1.75), Vector3(0.2, 3.4, 1.3))
	_wall(Vector3(14.1, YF + 1.7, 6.25), Vector3(0.2, 3.4, 1.3))
	# sala controllo
	_floor_ceil(X_GLASS, X_WIN, -2.0, 10.0, h)
	_wall(Vector3((X_GLASS + X_WIN) / 2.0, YF + h / 2.0, -2.1), Vector3(X_WIN - X_GLASS + 0.4, h, 0.2))
	# parete sud con porticina di fuga a x=22 (apertura 1.0 x 2.1)
	# Apertura portata da 1,2 a 1,5 m (la prova automatica della fuga restava incastrata negli stipiti con la capsula del giocatore)
	_wall(Vector3(19.325, YF + h / 2.0, 10.1), Vector3(3.05, h, 0.2))          # da 17.8 a 20.85
	_wall(Vector3(27.075, YF + h / 2.0, 10.1), Vector3(9.45, h, 0.2))          # da 22.35 a 31.8 (porta 20.85..22.35)
	_wall(Vector3(21.6, YF + 2.1 + (h - 2.1) / 2.0, 10.1), Vector3(1.5, h - 2.1, 0.2))
	# parete della porta a vetri (x=17.8): fasce sopra e ai lati dell'apertura z 3..5
	_wall(Vector3(X_GLASS, YF + h / 2.0, -0.4), Vector3(0.2, h, 3.2))       # da -2 a 1.2
	_wall(Vector3(X_GLASS, YF + h / 2.0, 8.4), Vector3(0.2, h, 3.2))        # da 6.8 a 10 (lascia 1.2..6.8 aperto: 5.6 m, il doppio e piu' di prima)
	_wall(Vector3(X_GLASS, YF + 3.1 + (h - 3.1) / 2.0, 4.0), Vector3(0.2, h - 3.1, 5.6))
	# parete finestra (x=31.8): sotto 1.1, sopra 4.0, pilastri laterali; finestra z 0..8
	_wall(Vector3(X_WIN, YF + 0.25, 4.0), Vector3(0.3, 0.5, 12.0))            # vetrata quasi a tutta parete: da 0.5 a 4.15 m, z -1..9
	_wall(Vector3(X_WIN, YF + 4.15 + (h - 4.15) / 2.0, 4.0), Vector3(0.3, h - 4.15, 12.0))
	_wall(Vector3(X_WIN, YF + h / 2.0, -1.5), Vector3(0.3, h, 1.0))
	_wall(Vector3(X_WIN, YF + h / 2.0, 9.5), Vector3(0.3, h, 1.0))
	var win := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.06, 3.65, 10.0)
	win.mesh = wm
	win.material_override = _glass_mat(0.1)
	win.position = Vector3(X_WIN, YF + 2.325, 4.0)
	add_child(win)
	_solid(Vector3(X_WIN, YF + 2.325, 4.0), Vector3(0.2, 3.65, 10.0))
	var pb := PB.new()
	for mz in [-1.0, 2.33, 5.67, 9.0]:        # montanti della finestra
		pb.box(Vector3(X_WIN - 0.1, YF + 2.325, mz), Vector3(0.14, 3.65, 0.12), "yellow")
	pb.box(Vector3(X_WIN - 0.1, YF + 0.5, 4.0), Vector3(0.14, 0.1, 10.1), "yellow")
	pb.box(Vector3(X_WIN - 0.1, YF + 4.15, 4.0), Vector3(0.14, 0.1, 10.1), "yellow")
	# luci al neon e tubi al soffitto
	for lx in [21.0, 26.0]:
		pb.box(Vector3(lx, YF + h - 0.15, 1.5), Vector3(0.12, 0.06, 3.0), "led")
		pb.box(Vector3(lx, YF + h - 0.15, 6.5), Vector3(0.12, 0.06, 3.0), "led")
	for k in 3:
		pb.cyl(Vector3(24.0, YF + h - 0.4 - float(k) * 0.16, 4.0 + float(k) * 0.3), 0.07, 14.0, "dark", Vector3(0, 0, PI / 2.0), 8)
	add_child(pb.build("DettagliSala"))
	_light(Vector3(21.5, YF + h - 0.5, 4.0), Color(0.75, 0.9, 0.8), 1.4, 10.0)
	_light(Vector3(27.0, YF + h - 0.5, 4.0), Color(0.75, 0.9, 0.8), 1.2, 10.0)
	_light(Vector3(16.0, YF + 2.8, 4.0), Color(1.0, 0.8, 0.5), 0.7, 5.0)
	# scritte (inglese; cirillico solo ЗОНА ЯДЕРНОГО РЕАКТОРА)
	cv._label(self, "REACTOR CONTROL - AUTHORISED PERSONNEL", Vector3(X_GLASS + 0.12, YF + 3.7, 8.6), PI / 2.0, 0.1, Color(0.95, 0.85, 0.2, 0.95), false, 2.4)
	cv._label(self, "EMERGENCY EXIT", Vector3(21.6, YF + 2.5, 10.0), PI, 0.09, Color(0.2, 0.9, 0.35, 0.95), false, 1.2)
	cv._label(self, "ЗОНА ЯДЕРНОГО РЕАКТОРА", Vector3(X_GLASS + 0.12, YF + 3.7, 0.0), PI / 2.0, 0.11, Color(0.95, 0.85, 0.2, 0.95), false, 2.4)
	cv._label(self, "CORE TEMPERATURE: SEE PANEL", Vector3(16.0, YF + 2.6, 5.5), PI, 0.07, Color(0.9, 0.9, 0.85, 0.9), false, 2.0)

# ---------- plancia di controllo
func _console() -> void:
	var pb := PB.new()
	var cx := 29.6
	pb.box(Vector3(cx, YF + 0.45, 4.0), Vector3(1.1, 0.9, 5.2), "steel")                    # mobile piu' piccolo e centrale: la vetrata resta libera
	pb.box(Vector3(cx - 0.08, YF + 0.95, 4.0), Vector3(0.8, 0.08, 5.2), "dark", Vector3(0, 0, -0.35))   # piano inclinato
	pb.box(Vector3(cx - 0.2, YF + 1.2, 4.0), Vector3(0.08, 0.45, 5.0), "dark")             # pannello basso
	var cr := cv._prop(self, "console_reactor", Vector3(cx, YF, 4.0), -PI / 2.0)
	cr.scale = Vector3(0.72, 0.7, 0.8)        # monitor, manometri, fascia strumenti
	_solid(Vector3(cx, YF + 0.6, 4.0), Vector3(1.4, 1.2, 5.4))
	# valvole A e B e interruttore pompe: modelli propri (tools/blender/reactor_controls.py); il volantino gira quando la valvola si apre
	cv._prop(self, "reactor_console_front", Vector3(cx - 0.55, YF, 4.0), 0.0)      # fronte del mobile: spie, pulsanti, levette, fungo di emergenza, magnetotermici
	for vi in 2:
		var vz: float = [1.8, 3.3][vi]
		cv._prop(self, "reactor_valve", Vector3(cx - 0.6, YF + 1.2, vz), 0.0)
		var wp := Node3D.new()
		wp.name = "VolantinoValvola%s" % ["A", "B"][vi]
		wp.position = Vector3(cx - 0.6, YF + 1.2, vz)
		add_child(wp)
		cv._prop(wp, "reactor_valve_wheel", Vector3.ZERO, 0.0)
		wheel_nodes.append(wp)
	var bp := Vector3(cx - 0.45, YF + 1.2, 5.0)
	cv._prop(self, "reactor_breaker", bp, 0.0)
	var ln := Node3D.new()
	ln.name = "LevaPompe"
	ln.position = bp
	add_child(ln)
	cv._prop(ln, "reactor_breaker_lever", Vector3.ZERO, 0.0)
	lever_node = ln
	# poltrona e scrivania laterale
	pb.box(Vector3(27.6, YF + 0.45, 4.0), Vector3(0.5, 0.1, 0.5), "dark")
	pb.box(Vector3(27.8, YF + 0.9, 4.0), Vector3(0.08, 0.7, 0.5), "dark")
	pb.cyl(Vector3(27.6, YF + 0.22, 4.0), 0.04, 0.4, "steel", Vector3.ZERO, 6)
	add_child(pb.build("Plancia"))
	# schermo di stato
	var sm := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.96, 0.26)
	sm.mesh = qm
	status_mat = StandardMaterial3D.new()
	status_mat.albedo_color = Color(0.008, 0.02, 0.012)      # Non piu' un rettangolo verde acceso, ora un vetro scuro con bagliore tenue dentro la cornice
	status_mat.emission_enabled = true
	status_mat.emission = Color(0.1, 0.8, 0.3)
	status_mat.emission_energy_multiplier = 0.015
	sm.material_override = status_mat
	sm.position = Vector3(cx - 0.3, YF + 1.72, 4.0)
	sm.rotation.y = -PI / 2.0
	add_child(sm)
	cv._prop(self, "reactor_status_screen", Vector3(cx - 0.29, YF + 1.72, 4.0), 0.0)      # cornice, staffe e spie intorno allo schermo
	status_label = cv._label(self, "COOLING: NOMINAL", Vector3(cx - 0.36, YF + 2.1, 4.0), -PI / 2.0, 0.1, Color(0.3, 1.0, 0.45, 0.95), false, 1.5)
	cv._label(self, "VALVE A", Vector3(cx - 0.62, YF + 0.8, 1.8), -PI / 2.0, 0.06, Color(0.9, 0.9, 0.85, 0.95), false, 0.8)
	cv._label(self, "VALVE B", Vector3(cx - 0.62, YF + 0.8, 3.3), -PI / 2.0, 0.06, Color(0.9, 0.9, 0.85, 0.95), false, 0.8)
	cv._label(self, "PUMP BREAKER", Vector3(cx - 0.62, YF + 0.8, 5.0), -PI / 2.0, 0.06, Color(0.9, 0.9, 0.85, 0.95), false, 1.1)
	_inter("LBL_VALVE_A", Vector3(cx - 1.0, YF + 1.2, 1.8), func(): _valve(0))
	_inter("LBL_VALVE_B", Vector3(cx - 1.0, YF + 1.2, 3.3), func(): _valve(1))
	_inter("LBL_PUMP_BREAKER", Vector3(cx - 1.0, YF + 1.2, 5.0), func(): _breaker())

var lever_node: Node3D
var wheel_nodes: Array[Node3D] = []
var status_label: Decal

func _valve(i: int) -> void:
	if cooling_stopped:
		return
	if i == 0:
		if valve_a:
			return
		valve_a = true
		_turn_wheel(0)
		_valve_pressure(1)
		GameState.say("MSG_VALVE_A")
	else:
		if not valve_a:
			GameState.say("MSG_VALVE_ORDER")
			Sfx.play("click", -6.0, 0.7)
			return
		if valve_b:
			return
		valve_b = true
		_turn_wheel(1)
		_valve_pressure(2)
		GameState.say("MSG_VALVE_B")
	Sfx.play("clang", -8.0, 1.2)

## il volantino fa un giro e mezzo attorno al suo asse
func _turn_wheel(i: int) -> void:
	if i < wheel_nodes.size() and is_instance_valid(wheel_nodes[i]):
		var tw := wheel_nodes[i].create_tween()
		tw.tween_property(wheel_nodes[i], "rotation:x", -TAU * 1.5, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

static var _puff_tex: GradientTexture2D
static func _soft_puff() -> GradientTexture2D:
	if _puff_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_puff_tex = GradientTexture2D.new()
		_puff_tex.gradient = g
		_puff_tex.fill = GradientTexture2D.FILL_RADIAL
		_puff_tex.fill_from = Vector2(0.5, 0.5)
		_puff_tex.fill_to = Vector2(1.0, 0.5)
		_puff_tex.width = 64
		_puff_tex.height = 64
	return _puff_tex

## A ogni valvola chiusa il fumo sale (A = 0,4, B = 1,0 = massimo), con colpo di pressione sempre piu' profondo
func _valve_pressure(n: int) -> void:
	steam_target = 0.4 if n == 1 else 1.0
	Sfx.play("thud", -4.0 + 2.0 * float(n), 0.7 - 0.15 * float(n))
	Sfx.play("hum", -6.0, 0.6 + 0.3 * float(n))

## Aggiorna fumo, bagliore rosso, rumore di pressione, preallarme e tremori leggeri in base a steam_level
func _steam_step(delta: float, pl: Node3D) -> void:
	if cooling_stopped:
		steam_target = 1.0
	steam_level = move_toward(steam_level, steam_target, delta * 0.25)
	var L := steam_level
	if steam_mat != null:
		steam_mat.albedo_color = Color(0.85, 0.9, 0.9, 0.14).lerp(Color(1.0, 0.62, 0.5, 0.45), L)
	if steam2_mat != null:
		steam2_mat.albedo_color = Color(1.0, 0.55, 0.42, clampf(L * 0.7, 0.0, 0.7))
	if steam != null:
		steam.initial_velocity_min = 1.5 + 2.5 * L
		steam.initial_velocity_max = 2.5 + 4.0 * L
		steam.emission_sphere_radius = 1.2 + 1.6 * L
		steam.scale_amount_min = 1.0 + 0.8 * L
		steam.scale_amount_max = 1.0 + 1.4 * L
	if steam2 != null:
		steam2.emitting = L > 0.02
		steam2.initial_velocity_min = 2.0 + 3.0 * L
		steam2.initial_velocity_max = 3.0 + 5.0 * L
		steam2.scale_amount_min = 0.8 + 0.8 * L
		steam2.scale_amount_max = 1.0 + 1.6 * L
	if L > 0.02 and not cooling_stopped and not exploded and not escaped:
		# bagliore rosso crescente sul nucleo (materiale e luce gia' esistenti), senza luci nuove
		reactor_mat.emission = Color(0.1, 0.7, 0.9).lerp(Color(1.0, 0.35, 0.05), L * 0.5)
		reactor_mat.emission_energy_multiplier = 1.2 + L * 1.5
		core_light.light_color = Color(0.2, 0.8, 1.0).lerp(Color(1.0, 0.3, 0.05), L * 0.5)
		core_light.light_energy = 4.0 + L * 3.0
		# rumore di pressione e preallarme che salgono con il livello
		press_t -= delta
		if press_t <= 0.0:
			press_t = lerpf(3.2, 1.1, L)
			Sfx.play("thud", -16.0 + 8.0 * L, 0.5 - 0.1 * L)
		pre_siren_t -= delta
		if pre_siren_t <= 0.0:
			pre_siren_t = lerpf(3.0, 1.2, L)
			Sfx.play("note", -18.0 + 8.0 * L, 0.6 + 0.5 * L)
		if pl != null and pl.get("cam") != null and entered and steam_target > 0.0:
			var sh := 0.0015 + 0.004 * L
			var c: Camera3D = pl.cam
			c.h_offset = randf_range(-sh, sh)
			c.v_offset = randf_range(-sh, sh)

func _breaker() -> void:
	if cooling_stopped:
		return
	if not (valve_a and valve_b):
		GameState.say("MSG_BREAKER_LOCKED")
		Sfx.play("click", -6.0, 0.6)
		return
	stop_cooling()

## arresto del raffreddamento: parte il timer di 3 minuti
func stop_cooling() -> void:
	if cooling_stopped:
		return
	cooling_stopped = true
	timer_left = TIMER_S
	if lever_node != null:
		var tw := lever_node.create_tween()
		tw.tween_property(lever_node, "rotation:z", -1.0, 0.4)
	Sfx.play("clang", -4.0, 0.6)
	GameState.say("MSG_COOL_STOP")
	_unlock_escape()
	start_alarm_lights()
	hud_label.visible = true
	if status_mat != null:
		status_mat.emission = Color(1.0, 0.15, 0.1)
		status_mat.emission_energy_multiplier = 0.5
		status_mat.albedo_color = Color(0.3, 0.03, 0.03)

# ---------- sala del reattore, vista dal vetro
func _hall() -> void:
	var pb := PB.new()
	var hx0 := X_WIN + 0.2
	var hx1 := 76.0
	var hz0 := -16.0
	var hz1 := 24.0
	var yb := YF - 14.0
	var ytop := YF + 12.0
	# pareti e pavimento della sala enorme (solo visivi, la finestra e' sigillata)
	var hall := Vector3(hx1 - hx0, ytop - yb, hz1 - hz0)
	var hc := Vector3((hx0 + hx1) / 2.0, (ytop + yb) / 2.0, (hz0 + hz1) / 2.0)
	for ax in 3:
		for side in [-1.0, 1.0]:
			var face := hall
			face[ax] = 0.4
			var off := Vector3.ZERO
			off[ax] = side * (hall[ax] / 2.0 + 0.2)
			var inw := Vector3.ZERO
			inw[ax] = -side
			var hm := MeshInstance3D.new()
			hm.mesh = Shell.slab(face, "shell_hall", Vector3(6.0, 6.0, 0.4), 6.0, wall_m, false, inw)
			hm.position = hc + off
			add_child(hm)
	_solid(Vector3(hx0 + 0.5, YF - 4.0, 4.0), Vector3(1.0, 8.0, 14.0))
	# reattore: cilindro con anelli e nucleo luminoso
	var rx := 54.0
	var rz := 4.0
	reactor_mat = StandardMaterial3D.new()
	reactor_mat.albedo_color = Color(0.25, 0.3, 0.3)
	reactor_mat.emission_enabled = true
	reactor_mat.emission = Color(0.1, 0.7, 0.9)
	reactor_mat.emission_energy_multiplier = 1.2
	var core := MeshInstance3D.new()
	core.mesh = Shell.mesh("reactor_heart")
	core.material_override = reactor_mat
	core.position = Vector3(rx, yb + 10.0, rz)
	add_child(core)
	cv._prop(self, "reactor_core", Vector3(rx, yb, rz), 0.0)      # cerchiatura, anelli, costole e coperchio del vessel: modello proprio (tools/blender/reactor_parts.py)
	# tubazioni gigantesche dal reattore alle pareti
	for a in [0.0, 1.2, 2.4, 3.6, 4.8]:
		var dirv := Vector3(cos(a), 0, sin(a))
		cv._prop(self, "reactor_pipe", Vector3(rx, yb + 16.0, rz) + dirv * 11.0, 0.0)
	for k in 6:
		cv._prop(self, "reactor_pipe_rust", Vector3(rx - 14.0 + float(k) * 6.0, yb + 14.0, hz0 + 1.5), 0.0)
	# dettagli della sala: costole verticali sul nucleo, flange sui tubi, ringhiera e montanti della passerella ad anello, volantini di valvola
	for k in 16:
		var ar2 := TAU * float(k) / 16.0
		var rp := Vector3(rx + cos(ar2) * 8.2, yb + 9.7, rz + sin(ar2) * 8.2)
		pb.box(rp, Vector3(0.12, 1.1, 0.12), "yellow")
		pb.box(Vector3(rx + cos(ar2) * 8.2, yb + 10.25, rz + sin(ar2) * 8.2), Vector3(0.1, 0.1, 3.2), "yellow", Vector3(0, -ar2 + PI / 2.0, 0))
	# passerella ad anello e scale monumentali che scendono dalla finestra
	pb.box(Vector3(X_WIN + 3.2, YF - 0.2, 4.0), Vector3(6.0, 0.3, 9.0), "steel")                     # balcone sotto la finestra
	for k in 18:
		var sx := X_WIN + 6.2 + float(k) * 0.9
		pb.box(Vector3(sx, YF - 0.2 - float(k) * 0.55, 4.0), Vector3(0.9, 0.3, 8.0), "steel")
	for sz in [0.0, 8.0]:
		pb.box(Vector3(X_WIN + 3.2 + 7.0, YF + 0.7, sz), Vector3(18.0, 0.07, 0.07), "yellow")
	for k in 10:
		pb.box(Vector3(X_WIN + 2.0 + float(k) * 0.6, YF + 0.55, 0.0), Vector3(0.05, 1.1, 0.05), "yellow")
		pb.box(Vector3(X_WIN + 2.0 + float(k) * 0.6, YF + 0.55, 8.0), Vector3(0.05, 1.1, 0.05), "yellow")
	for k in 16:      # anello di passerella attorno al reattore
		var a2 := TAU * float(k) / 16.0
		pb.box(Vector3(rx + cos(a2) * 7.4, yb + 9.0, rz + sin(a2) * 7.4), Vector3(2.2, 0.2, 1.6), "steel", Vector3(0, -a2, 0))
	# silos, quadri e luci di servizio
	for k in 4:
		cv._prop(self, "reactor_silo", Vector3(hx1 - 4.0, yb, hz0 + 5.0 + float(k) * 9.0), 0.0)
	for k in 8:
		pb.box(Vector3(hx1 - 0.3, yb + 2.0 + float(k % 2), hz0 + 3.0 + float(k) * 4.5), Vector3(0.4, 1.6, 2.0), "lgrey")
	add_child(pb.build("SalaReattore"))
	core_light = _light(Vector3(rx - 6.0, YF - 3.0, rz), Color(0.2, 0.8, 1.0), 4.0, 40.0)
	_light(Vector3(X_WIN + 4.0, YF + 3.0, 4.0), Color(0.9, 0.9, 0.8), 2.0, 14.0)
	cv._label(self, "ЗОНА ЯДЕРНОГО РЕАКТОРА", Vector3(hx1 - 0.2, YF + 5.0, 4.0), -PI / 2.0, 1.1, Color(0.95, 0.85, 0.2, 0.95), false, 14.0)
	cv._label(self, "REACTOR HALL - UNIT 1", Vector3(rx - 20.0, YF - 1.0, hz1 - 0.2), PI, 0.8, Color(0.9, 0.9, 0.85, 0.9), false, 10.0)
	# vapore
	steam = CPUParticles3D.new()
	steam.amount = 24
	steam.lifetime = 4.0
	steam.position = Vector3(rx - 6.0, yb + 2.0, rz + 3.0)
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steam.emission_sphere_radius = 1.2
	steam.direction = Vector3.UP
	steam.initial_velocity_min = 1.5
	steam.initial_velocity_max = 2.5
	steam.gravity = Vector3.ZERO
	var sq := QuadMesh.new()
	sq.size = Vector2(2.2, 2.2)
	var smt := StandardMaterial3D.new()
	steam_mat = smt
	smt.albedo_color = Color(0.85, 0.9, 0.9, 0.14)
	smt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sq.material = smt
	smt.albedo_texture = _soft_puff()      # Macchia morbida al posto del quadrato netto
	steam.mesh = sq
	add_child(steam)
	# Secondo strato, 20 particelle, spento finche' non si chiude una valvola; stessa mesh leggera, nessuna luce dinamica
	steam2 = CPUParticles3D.new()
	steam2.amount = 40
	steam2.lifetime = 5.0
	steam2.position = Vector3(rx - 6.0, yb + 1.0, rz + 3.0)
	steam2.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steam2.emission_sphere_radius = 4.0
	steam2.direction = Vector3.UP
	steam2.spread = 25.0
	steam2.initial_velocity_min = 2.0
	steam2.initial_velocity_max = 3.0
	steam2.gravity = Vector3.ZERO
	var sq2 := QuadMesh.new()
	sq2.size = Vector2(5.5, 5.5)
	steam2_mat = StandardMaterial3D.new()
	steam2_mat.albedo_color = Color(0.9, 0.7, 0.6, 0.0)
	steam2_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam2_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	steam2_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam2_mat.albedo_texture = _soft_puff()
	sq2.material = steam2_mat
	steam2.mesh = sq2
	steam2.emitting = false
	add_child(steam2)

# ---------- porta a vetri a due ante (si richiude alle spalle)
func _glass_door() -> void:
	# Telaio e ante con modelli propri (tools/blender/reactor_door.py): montanti gialli a strisce, carter motore, carrucole, soglia, fotocellule, maniglioni
	var fr := (load("res://assets/models/props/reactor_door_frame.glb") as PackedScene).instantiate() as Node3D
	fr.name = "TelaioVetri"
	fr.position = Vector3(X_GLASS, YF, 4.0)
	add_child(fr)
	var gm := _glass_mat(0.2)
	glass_l = _leaf(gm, 2.6)
	glass_r = _leaf(gm, 5.4)
	glass_l.position.z = -0.2       # aperta: ante da 2.8 m scorrevoli dietro i pannelli laterali
	glass_r.position.z = 8.2
	# Il glb dell'anta contiene anche i pezzi del telaio (7,4 m): solid_auto faceva una scatola di 7,4 m e il varco aperto si riduceva a 1 m; scatola esplicita = solo vetro/alluminio (2,8 x 3,0 m)
	DoorSolid.solid(glass_l, Vector3(0.1, 3.0, 2.8), Vector3(0.0, 1.5, 0.0), "Porta a vetri del reattore (sinistra)", "scorrevole a vetro motorizzata", func(): open_glass_now(), "aperta", func(): glass_l.position.z = 2.6)      # L'anta aperta resta solida
	DoorSolid.solid(glass_r, Vector3(0.1, 3.0, 2.8), Vector3(0.0, 1.5, 0.0), "Porta a vetri del reattore (destra)", "scorrevole a vetro motorizzata", func(): open_glass_now(), "aperta", func(): glass_r.position.z = 5.4)
	# USE sul vetro chiuso (lato controllo) dice perche' non si apre e da dove si esce
	glass_it = _inter("LBL_GLASS_DOOR", Vector3(X_GLASS + 0.4, YF + 1.3, 4.0), func(): _use_glass_door(), 2.4)
	glass_it.enabled = false
	# crepe a stadi: quattro quad con texture (visibili dal lato controllo)
	for k in 4:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 1.0)
		q.mesh = qm
		var m := StandardMaterial3D.new()
		m.albedo_texture = Convoy._lab2crack_tex()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(1, 1, 1, 0.0)
		q.material_override = m
		q.position = Vector3(X_GLASS + 0.03, YF + 1.2 + 0.7 * float(k % 2), 3.3 + float(k) * 0.45)
		q.rotation.y = PI / 2.0
		q.scale = Vector3(0.8, 0.8, 1.0)
		add_child(q)
		crack_quads.append(q)

func _leaf(gm: Material, z: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(X_GLASS + 0.17, YF, z)
	var m := (load("res://assets/models/props/reactor_door_leaf.glb") as PackedScene).instantiate() as Node3D
	m.rotation.y = PI if z < 4.0 else 0.0      # il maniglione sta sempre sul bordo verso il centro dell'apertura
	n.add_child(m)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		if String((mi as MeshInstance3D).name).findn("frame") >= 0:
			(mi as MeshInstance3D).visible = false      # il glb dell'anta porta con se' una copia del telaio: a porta aperta lasciava due montanti in mezzo al varco
			continue
		if String((mi as MeshInstance3D).name).findn("glass") >= 0:
			(mi as MeshInstance3D).material_override = gm
	add_child(n)
	return n

func close_glass() -> void:
	if glass_closed:
		return
	glass_closed = true
	glass_it.enabled = true
	var t := create_tween().set_parallel(true)
	t.tween_property(glass_l, "position:z", 2.6, 1.2)
	t.tween_property(glass_r, "position:z", 5.4, 1.2)
	glass_col = _glass_solid(Vector3(X_GLASS, YF + 1.5, 4.0), Vector3(0.3, 3.0, 5.6))
	Sfx.play("clang", -3.0, 0.5)
	GameState.say("MSG_GLASS_SEALED")

## la porta a vetri resta sigillata per tutta la sequenza: il messaggio dice cosa fare (valvole e pompe, poi uscita di servizio)
func _use_glass_door() -> void:
	GameState.say("MSG_GLASS_STUCK_RUN" if cooling_stopped else "MSG_GLASS_STUCK")
	Sfx.play("click", -6.0, 0.6)

## apertura istantanea per le prove: ante indietro, tolta la collisione di chiusura se la porta era stata chiusa (come open_glass senza tween)
func open_glass_now() -> void:
	glass_closed = false
	glass_it.enabled = false
	glass_l.position.z = -0.2
	glass_r.position.z = 8.2
	if glass_col != null and is_instance_valid(glass_col):
		glass_col.queue_free()
		glass_col = null

## riapre la porta (prova --glasscycle e usi futuri): ante scorrevoli indietro, tolta la collisione
func open_glass() -> void:
	if not glass_closed:
		return
	glass_closed = false
	glass_it.enabled = false
	var t := create_tween().set_parallel(true)
	t.tween_property(glass_l, "position:z", -0.2, 1.2)
	t.tween_property(glass_r, "position:z", 8.2, 1.2)
	if glass_col != null and is_instance_valid(glass_col):
		glass_col.queue_free()
		glass_col = null
	Sfx.play("clang", -6.0, 0.7)

# ---------- ragni sul vetro (un MultiMesh), esterni al lato lobby
func _spiders() -> void:
	var tn := cv._tiny_spider()
	var mi: MeshInstance3D = tn.find_children("*", "MeshInstance3D", true, false)[0]
	spiders_mm = MultiMesh.new()
	spiders_mm.transform_format = MultiMesh.TRANSFORM_3D
	spiders_mm.mesh = mi.mesh
	spiders_mm.instance_count = 18
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = spiders_mm
	mmi.custom_aabb = AABB(Vector3(12.0, YF, 2.0), Vector3(6.0, 4.0, 4.0))
	add_child(mmi)
	var rr := RandomNumberGenerator.new()
	rr.seed = 305
	for i in 18:
		var mh := MmHit.new()
		mh.room = self
		mh.add_to_group("flame_small")      # Il lanciafiamme li brucia come i proiettili
		mh.idx = i
		mh.collision_layer = 0      # si accende quando i ragnetti si muovono (spiders_active)
		mh.collision_mask = 0
		var mhs := CollisionShape3D.new()
		var msp := SphereShape3D.new()
		msp.radius = 0.14
		mhs.shape = msp
		mh.add_child(mhs)
		add_child(mh)
		mm_hits.append(mh)
		var p := Vector3(X_GLASS - 0.06, YF + 0.4 + rr.randf() * 2.4, 1.6 + rr.randf() * 4.8)
		sp_data.append([p, p, 0.2 + rr.randf() * 0.5, rr.randf() * 0.4, 3.6 + rr.randf() * 2.0, Vector3.UP])
		spiders_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), p))
	spiders_active = false

var spiders_active := false
var mm_hits: Array = []          # Zone di colpo dei ragnetti lontani (istanze del MultiMesh), una per ragno

class MmHit extends StaticBody3D:
	var room: Node
	var idx := 0
	func take_damage(_n: int, hit_pos := Vector3.ZERO) -> void:
		if room != null and is_instance_valid(room):
			room.call("kill_mm", idx, hit_pos)

func kill_mm(i: int, hit_pos: Vector3) -> void:
	if sp_dead.has(i) or sp_walk.has(i):
		return
	sp_dead[i] = true
	(mm_hits[i] as StaticBody3D).collision_layer = 0
	ClimbSpider.splat(self, hit_pos, (global_transform.basis * Vector3(-1, 0, 0)).normalized(), 0.12)

var sp_dead: Dictionary = {}     # Ragnetti del vetro uccisi (non tornano mai, ne' come modello lontano ne' come ragno con zampe)
var sp_walk: Dictionary = {}     # indice ragnetto -> ClimbSpider con zampe vere (solo i piu' vicini, entro 8 m, al massimo 6)
var sp_lod_t := 0.0

func _spiders_lod(delta: float) -> void:
	sp_lod_t -= delta
	if sp_lod_t > 0.0:
		return
	sp_lod_t = 0.4
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cands: Array = []
	for i in sp_data.size():
		var d := cam.global_position.distance_to(to_global(sp_data[i][0] as Vector3))
		if d < 12.0 and not sp_dead.has(i):      # Dal 12 m il ragno e' un vero ragno colpibile (prima 8 m: i lontani del MultiMesh non si potevano colpire)
			cands.append([d, i])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var want: Array = []
	for k in mini(6, cands.size()):
		want.append(cands[k][1])
	for i in sp_walk.keys():
		if not want.has(i):
			var w: ClimbSpider = sp_walk[i]
			if is_instance_valid(w) and w.detached:
				continue      # Il ragno che ha attaccato resta in gioco finche' non muore
			if is_instance_valid(w):
				sp_data[i][0] = to_local(w.global_position)
				sp_data[i][1] = sp_data[i][0]
				w.queue_free()
			sp_walk.erase(i)
	for i in want:
		if sp_walk.has(i):
			continue
		var w := ClimbSpider.make(0.05 + 0.007 * float(i % 3))
		w.plane_mode = true
		w.pl_p = to_global(Vector3(X_GLASS - 0.06, 0.0, 0.0))
		w.pl_n = (global_transform.basis * Vector3(-1, 0, 0)).normalized()
		w.bounds_fn = func(g: Vector3) -> bool:
			var l := to_local(g)
			return l.y > YF + 0.3 and l.y < YF + 2.9 and l.z > 1.4 and l.z < 6.6
		w.want_speed = 0.12 + 0.02 * float(i % 4)
		w.detail_dist = 8.0
		w.attacker = false      # Stanno DIETRO il vetro chiuso (lato anticamera): prima attaccavano attraverso la porta e mordevano l'eroe in sala controllo senza vedersi
		w.killed.connect(func(_sp): sp_dead[i] = true; sp_walk.erase(i))
		add_child(w)
		w.global_position = to_global(sp_data[i][0] as Vector3)
		w.fwd = Vector3.UP.rotated(w.pl_n, randf() * TAU)
		sp_walk[i] = w
		spiders_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), sp_data[i][0]))

func _spiders_step(delta: float) -> void:
	_spiders_lod(delta)
	for hi in mm_hits.size():      # la zona di colpo segue il ragnetto lontano; spenta se e' un ragno con zampe (ha la sua) o e' morto
		var hb: StaticBody3D = mm_hits[hi]
		if sp_walk.has(hi) or sp_dead.has(hi):
			hb.collision_layer = 0
		else:
			hb.collision_layer = 2
			hb.position = sp_data[hi][0]
	for i in sp_data.size():
		if sp_walk.has(i) or sp_dead.has(i):
			if sp_dead.has(i):
				spiders_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO))
			continue
		var e: Array = sp_data[i]
		var pos: Vector3 = e[0]
		var tgt: Vector3 = e[1]
		if float(e[3]) > 0.0:
			e[3] = float(e[3]) - delta
		else:
			var dv := tgt - pos
			if dv.length() < 0.05:
				e[1] = Vector3(X_GLASS - 0.06, clampf(pos.y + randf_range(-0.9, 0.9), YF + 0.3, YF + 2.9), clampf(pos.z + randf_range(-0.9, 0.9), 1.4, 6.6))
				e[3] = randf_range(0.0, 0.4) if randf() < 0.5 else 0.0
				e[2] = randf_range(0.3, 1.0)
			else:
				var dir := dv.normalized()
				pos += dir * minf(float(e[2]) * delta, dv.length())
				e[0] = pos
				var z_ax := -dir
				var nrm := Vector3(-1, 0, 0)       # contro il vetro: la faccia guarda verso il corridoio
				var x_ax := nrm.cross(z_ax).normalized()
				var bs := Basis(x_ax, z_ax.cross(x_ax).normalized(), z_ax).scaled(Vector3.ONE * float(e[4]))
				spiders_mm.set_instance_transform(i, Transform3D(bs, pos))

## Porta di lamiera con modello proprio (tools/blender/bulkhead_door.py, 1,5 x 2,1 m, origine in basso al centro)
func _bulkhead(parent: Node3D, w: float, h: float) -> void:
	var m := (load("res://assets/models/props/bulkhead_door.glb") as PackedScene).instantiate() as Node3D
	m.scale = Vector3(w / 1.5, h / 2.1, 1.0)
	parent.add_child(m)

# ---------- condotto di fuga e portello
func _escape_duct() -> void:
	var dx := 21.6
	var z0 := 10.2
	var z1 := 34.0
	var h := 2.4
	# porticina
	var dn := Node3D.new()
	dn.position = Vector3(dx, YF, 10.0)
	_bulkhead(dn, 1.5, 2.1)
	add_child(dn)
	esc_door = dn
	DoorSolid.solid(dn, Vector3(1.5, 2.1, 0.08), Vector3(0, 1.05, 0), "Porticina di fuga del reattore", "scorrevole di lamiera", func(): dn.position.x += 1.6)
	esc_col = _solid(Vector3(dx, YF + 1.05, 10.0), Vector3(1.6, 2.1, 0.2))
	DoorSolid.set_fns(dn, func(): (esc_col.queue_free() if esc_col != null else null); esc_col = null; dn.position.x = dx + 1.6, func(): dn.position.x = dx)      # Prova
	esc_lamp = _light(Vector3(dx, YF + 2.2, 9.6), Color(1.0, 0.1, 0.05), 0.8, 3.0)
	_inter("LBL_ESC_DOOR", Vector3(dx, YF + 1.2, 9.4), func(): _use_escape_door())
	# soglia della porticina: tra il pavimento della sala (finisce a z 10.0) e quello del condotto (inizia a z 10.2) restava una fessura sotto il muro; pezzo di pavimento di lamiera su tutta l'apertura, sotto il blocco della porta (che sta sopra YF)
	var sill := MeshInstance3D.new()
	sill.mesh = Shell.floor_slab(Vector3(1.6, 0.1, 0.2), floor_m)
	sill.position = Vector3(dx, YF - 0.05, 10.1)
	sill.name = "SogliaFuga"
	add_child(sill)
	_solid(Vector3(dx, YF - 0.2, 10.1), Vector3(1.6, 0.4, 0.8)).name = "SogliaFugaSolid"
	# guscio del condotto: pavimento, tetto, pareti
	var w := 1.4
	var m := MeshInstance3D.new()
	m.mesh = Shell.floor_slab(Vector3(w, 0.1, z1 - z0), floor_m)
	m.position = Vector3(dx, YF - 0.05, (z0 + z1) / 2.0)
	add_child(m)
	_solid(Vector3(dx, YF - 0.2, (z0 + z1) / 2.0), Vector3(w + 0.4, 0.4, z1 - z0))
	_wall(Vector3(dx, YF + h + 0.2, (z0 + z1) / 2.0), Vector3(w + 0.4, 0.4, z1 - z0))
	_wall(Vector3(dx - w / 2.0 - 0.1, YF + h / 2.0, (z0 + z1) / 2.0), Vector3(0.2, h, z1 - z0))
	_wall(Vector3(dx + w / 2.0 + 0.1, YF + h / 2.0, (z0 + z1) / 2.0), Vector3(0.2, h, z1 - z0))
	_wall(Vector3(dx, YF + h / 2.0, z1 + 0.1), Vector3(w + 0.4, h, 0.2))
	var pb := PB.new()
	for k in 7:      # luci di emergenza gialle e tubi
		pb.box(Vector3(dx, YF + h - 0.1, 12.0 + float(k) * 3.2), Vector3(0.3, 0.05, 0.3), "yellow")
	pb.cyl(Vector3(dx - 0.5, YF + 1.9, (z0 + z1) / 2.0), 0.06, z1 - z0, "rust", Vector3(PI / 2.0, 0, 0), 8)
	pb.cyl(Vector3(dx + 0.5, YF + 0.4, (z0 + z1) / 2.0), 0.05, z1 - z0, "steel", Vector3(PI / 2.0, 0, 0), 8)
	# scala a pioli e portello in fondo
	for k in 7:
		pb.box(Vector3(dx, YF + 0.35 + float(k) * 0.33, z1 - 0.1), Vector3(0.6, 0.04, 0.04), "steel")
	pb.box(Vector3(dx - 0.3, YF + 1.3, z1 - 0.1), Vector3(0.04, 2.6, 0.04), "steel")
	pb.box(Vector3(dx + 0.3, YF + 1.3, z1 - 0.1), Vector3(0.04, 2.6, 0.04), "steel")
	pb.cyl(Vector3(dx, YF + h - 0.05, z1 - 0.5), 0.45, 0.06, "olive", Vector3.ZERO, 14)
	# porta con maniglia a meta' condotto (z=21)
	hd_z = 21.0
	var hn := Node3D.new()
	hn.position = Vector3(dx, YF, hd_z)
	_bulkhead(hn, w, h)
	var hp := PB.new()
	hp.box(Vector3(0.4, 1.1, -0.08), Vector3(0.25, 0.06, 0.06), "steel")
	hp.box(Vector3(0.4, 1.1, 0.08), Vector3(0.25, 0.06, 0.06), "steel")
	hn.add_child(hp.build("Maniglia"))
	add_child(hn)
	handle_door = hn
	DoorSolid.solid(hn, Vector3(w, h, 0.08), Vector3(0, h / 2.0, 0), "Porta del maniglione (condotto di fuga)", "scorrevole di lamiera", func(): hn.position.x += 1.5)
	handle_col = _solid(Vector3(dx, YF + h / 2.0, hd_z), Vector3(w + 0.2, h, 0.2))
	DoorSolid.set_fns(hn, func(): (handle_col.queue_free() if handle_col != null else null); handle_col = null; hn.position.x = dx + 1.5, func(): hn.position.x = dx)      # Prova
	_inter("LBL_ESC_HANDLE", Vector3(dx, YF + 1.1, hd_z - 0.8), func(): _use_handle())
	_inter("LBL_HATCH", Vector3(dx, YF + 1.3, z1 - 0.9), func(): _hatch())
	add_child(pb.build("Condotto"))
	# rivestimento in lamiera ondulata: 7 tratti da 3 m con nervature, costole, griglia, canalina cavi
	var seg_n := int(ceil((z1 - 0.2 - (z0 + 0.1)) / 3.0))
	for k in seg_n:
		cv._prop(self, "duct_segment", Vector3(dx, YF, z0 + 0.1 + 1.5 + float(k) * 3.0), 0.0)
	Webs.hang(self, "corner", Vector3(dx - 0.68, YF + h - 0.02, 12.0), Vector3(0, 0, -90), 0.8)
	Webs.hang(self, "corner", Vector3(dx + 0.68, YF + h - 0.02, 17.0), Vector3(0, 0, 180), 0.8)
	Webs.hang(self, "net", Vector3(dx, YF + h - 0.02, 26.0), Vector3.ZERO, 1.2)
	_light(Vector3(dx, YF + 2.0, 15.0), Color(1.0, 0.7, 0.3), 0.6, 6.0)
	_light(Vector3(dx, YF + 2.0, 28.0), Color(1.0, 0.7, 0.3), 0.6, 6.0)
	cv._label(self, "SERVICE DUCT - EXIT", Vector3(dx - 0.57, YF + 1.6, 12.0), PI / 2.0, 0.08, Color(0.2, 0.9, 0.35, 0.95), false, 1.6)
	# ragnetti decorativi nel condotto (non fanno danno, solo tensione)
	for sz in [16.0, 25.0, 30.0]:
		var sp := ClimbSpider.make(0.08)      # Zampe vere con IK, cammina sul pavimento del condotto
		sp.want_speed = 0.18
		sp.detail_dist = 8.0
		add_child(sp)
		sp.position = Vector3(dx + 0.5, YF + 0.3, sz)
		sp.attacker = true      # I tre ragni del condotto stanno sul soffitto e attaccano l'eroe (salto + morso)
		sp.call_deferred("snap", Vector3.UP, 2.6)

var esc_lamp: OmniLight3D
var hd_z := 21.0

func _unlock_escape() -> void:
	door_unlocked = true
	if esc_lamp != null:
		esc_lamp.light_color = Color(0.2, 1.0, 0.3)
	GameState.say("MSG_ESC_OPEN")

func _use_escape_door() -> void:
	if not door_unlocked:
		GameState.say("MSG_ESC_LOCKED")
		Sfx.play("click", -6.0, 0.6)
		return
	if esc_col == null:
		return
	esc_col.queue_free()
	esc_col = null
	var tw := esc_door.create_tween()
	tw.tween_property(esc_door, "position:x", esc_door.position.x + 1.6, 0.8)
	Sfx.play("clang", -6.0, 0.9)

func _use_handle() -> void:
	if handle_col == null:
		return
	handle_col.queue_free()
	handle_col = null
	var tw := handle_door.create_tween()
	tw.tween_property(handle_door, "position:x", handle_door.position.x + 1.5, 0.7)
	Sfx.play("clang", -6.0, 1.1)

func _hatch() -> void:
	if not cooling_stopped:
		GameState.say("MSG_HATCH_EARLY")
		return
	escape()

func escape() -> void:
	if exploded or escaped:
		return
	escaped = true
	hud_label.visible = false
	finished.emit(true)

# ---------- ciclo
func tick(delta: float, pl: Node3D) -> void:
	player = pl
	var lp := to_local(pl.global_position)
	# la quota ha anche un limite in alto: sopra la sala di controllo passano il pianerottolo e la cima del pozzo (quota stazione), e
	# camminandoci la porta a vetri si chiudeva prima di arrivarci
	if not entered and lp.x > X_GLASS + 0.8 and lp.x < X_WIN and lp.z > -2.0 and lp.z < 10.0 and lp.y > YF - 1.0 and lp.y < YF + 2.5:
		entered = true
		close_glass()
		spiders_active = true
	# riparo: la porta e' chiusa per chi sta DENTRO; se l'eroe e' in anticamera (lato portone nucleare) si riapre, non resta mai fuori
	elif entered and glass_closed and lp.x > 14.2 and lp.x < X_GLASS - 0.3 and lp.z > 1.2 and lp.z < 6.8 and absf(lp.y - YF) < 1.5:
		entered = false
		spiders_active = false
		open_glass()
	if entered and not escaped and not exploded:
		elapsed_in += delta
		crack_t += delta
		var gap := 22.0 if not cooling_stopped else 9.0
		if crack_t > gap and crack_stage < 4:
			crack_t = 0.0
			crack_stage += 1
			_apply_cracks()
		if spiders_active:
			_spiders_step(delta)
	if not exploded and not escaped:
		_steam_step(delta, pl)
	if cooling_stopped and not exploded and not escaped:
		timer_left = maxf(0.0, timer_left - delta)
		heat = 1.0 - timer_left / TIMER_S
		var mm := int(timer_left) / 60
		var ss := int(timer_left) % 60
		hud_label.text = "%s %d:%02d" % [tr("HUD_MELTDOWN"), mm, ss]
		alarm_t += delta
		for i in alarm_lights.size():
			var al: OmniLight3D = alarm_lights[i]
			al.light_energy = (2.5 if int(alarm_t * 2.5 + float(i) * 0.5) % 2 == 0 else 0.1)
		siren_t -= delta
		if siren_t <= 0.0:
			siren_t = 1.4
			Sfx.play("hum", -6.0, 1.6)
			Sfx.play("note", -8.0, 0.5)
		shake = clampf(0.004 + heat * 0.02, 0.0, 0.03)
		if pl.get("cam") != null:
			var c: Camera3D = pl.cam
			c.h_offset = randf_range(-shake, shake)
			c.v_offset = randf_range(-shake, shake)
		reactor_mat.emission = Color(0.1, 0.7, 0.9).lerp(Color(1.0, 0.35, 0.05), heat)
		reactor_mat.emission_energy_multiplier = 1.2 + heat * 4.0
		core_light.light_color = Color(0.2, 0.8, 1.0).lerp(Color(1.0, 0.3, 0.05), heat)
		core_light.light_energy = 4.0 + heat * 8.0
		if timer_left <= 0.0:
			_explode()

func _apply_cracks() -> void:
	for i in crack_quads.size():
		var q: MeshInstance3D = crack_quads[i]
		var m: StandardMaterial3D = q.material_override
		m.albedo_color = Color(1, 1, 1, clampf(float(crack_stage) * 0.25 - float(i) * 0.1 + 0.1, 0.0, 0.95))
		q.scale = Vector3.ONE * (0.8 + 0.25 * float(crack_stage))
	Sfx.play("hit", -8.0, 0.5 + 0.1 * float(crack_stage))
	if crack_stage >= 2:
		GameState.say("MSG_GLASS_CRACK")
	if cooling_stopped and alarm_lights.is_empty():
		pass

func start_alarm_lights() -> void:
	if not alarm_lights.is_empty():
		return
	for p in [Vector3(20.0, YF + 4.0, 0.0), Vector3(26.0, YF + 4.0, 8.0), Vector3(24.0, YF + 4.0, 4.0), Vector3(16.0, YF + 3.0, 4.0)]:
		alarm_lights.append(_light(p, Color(1.0, 0.05, 0.02), 2.0, 9.0))

func _explode() -> void:
	if exploded:
		return
	exploded = true
	hud_label.visible = false
	finished.emit(false)

func reset_camera() -> void:
	if player != null and player.get("cam") != null:
		var c: Camera3D = player.cam
		c.h_offset = 0.0
		c.v_offset = 0.0


func _gshot(nm: String) -> void:
	var dir := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shotdir="):
			dir = a.substr(10)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])
	print("DAXGLASSSHOT ", nm)

## prova (--glassview): l'eroe entra nella sala del reattore, la porta a vetri si chiude, foto dei ragnetti sul vetro, poi si spara a uno (colpo vero con try_fire) e foto della macchia
func _glass_view() -> void:
	await get_tree().create_timer(16.0).timeout
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	var inside := to_global(Vector3(X_GLASS + 2.6, YF + 0.15, 4.0))
	var dlook := (global_transform.basis * Vector3(-1, 0, 0))
	GameState.torch_on = true
	pl.teleport(inside, atan2(-dlook.x, -dlook.z), deg_to_rad(8))
	await get_tree().create_timer(7.0).timeout
	print("DAXGLASS chiuso=", glass_closed, " attivi=", spiders_active, " camminanti=", sp_walk.size())
	await _gshot("g_vetro_1_lontano")
	pl.teleport(to_global(Vector3(X_GLASS + 1.3, YF + 0.15, 4.0)), atan2(-dlook.x, -dlook.z), deg_to_rad(10))
	await get_tree().create_timer(2.0).timeout
	await _gshot("g_vetro_2_vicino")
	# bersaglio: il ragnetto piu' vicino (camminante o lontano), mira con la camera e fuoco vero
	var tpos := Vector3.ZERO
	var tn := -1
	var bd := 1e9
	for i in sp_data.size():
		if sp_dead.has(i):
			continue
		var gp: Vector3 = (sp_walk[i] as Node3D).global_position if (sp_walk.has(i) and is_instance_valid(sp_walk[i])) else to_global(sp_data[i][0])
		var dd := gp.distance_to(pl.global_position)
		if dd < bd:
			bd = dd
			tpos = gp
			tn = i
	var cam := get_viewport().get_camera_3d()
	var dv := (tpos - cam.global_position).normalized()
	pl.yaw = atan2(-dv.x, -dv.z)
	pl.pitch = asin(dv.y)
	await get_tree().create_timer(0.6).timeout
	var before := sp_dead.size()
	pl.call("try_fire")
	await get_tree().create_timer(0.35).timeout
	await _gshot("g_vetro_3_colpo")
	await get_tree().create_timer(1.2).timeout
	await _gshot("g_vetro_4_macchia")
	print("DAXGLASS bersaglio ", tn, " morti prima ", before, " dopo ", sp_dead.size())
	get_tree().quit()
