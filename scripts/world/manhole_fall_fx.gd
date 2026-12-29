extends Node
## Caduta nel tombino. L'eroe non sparisce piu' di colpo: per circa 1,65 s la camera scende nel pozzo (caduta libera, accelerata), leggero zoom (FOV piu' stretto),
## sguardo che sale verso il foro, tremore, vignetta che si chiude ai bordi, suono di caduta (vento che cala di tono) e tonfo all'arrivo. Poi la morte come prima
## (Convoy.manhole_fall: stessa causa "manhole", stesso messaggio). Nessun class_name: si usa con preload("res://scripts/world/manhole_fall_fx.gd").
## Con kill = false (prova) non uccide e rimette tutto a posto; i risultati restano in cv.manhole_fall_s, cv.manhole_fall_depth, cv.manhole_fall_done.

const FALL := 1.25        # secondi di discesa
const TOTAL := 1.65       # durata totale prima della morte (discesa + buio dopo il tonfo)
const DROP := 2.6         # metri di discesa rispetto al punto dove l'eroe e' entrato nel foro
const RATE := 22050

var cv: Node
var pl: Node3D
var kill := true
var shots: Array = []     # secondi (dall'inizio) a cui salvare una foto in shot_dir
var shot_dir := ""
var t := 0.0
var y0 := 0.0
var x0 := 0.0
var z0 := 0.0
var cx := 0.0
var cz := 0.0
var fov0 := 76.0
var pitch0 := 0.0
var vig: CanvasLayer
var vig_mat: ShaderMaterial
var landed := false
var finished := false
var snd_fall: AudioStreamPlayer
var snd_thud: AudioStreamPlayer
var shot_i := 0

static func start(convoy: Node, player: Node3D, center: Vector3, do_kill := true) -> Node:
	var n: Node = (load("res://scripts/world/manhole_fall_fx.gd") as GDScript).new()
	n.name = "ManholeFallFx"
	n.cv = convoy
	n.pl = player
	n.kill = do_kill
	n.cx = center.x
	n.cz = center.z
	convoy.add_child(n)
	return n

func _ready() -> void:
	y0 = pl.global_position.y
	x0 = pl.global_position.x
	z0 = pl.global_position.z
	pl.input_enabled = false
	pl.set_physics_process(false)
	if "velocity" in pl:
		pl.velocity = Vector3.ZERO
	var cam = pl.get("cam")
	if cam != null:
		fov0 = cam.fov
	pitch0 = float(pl.get("pitch"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shotdir="):
			shot_dir = a.substr(10)
	_build_vignette()
	snd_fall = _player(_fall_wav(), -3.0)
	snd_thud = _player(_thud_wav(), 0.0)
	snd_fall.play()
	if cv != null:
		cv.set("manhole_fall_done", false)
		cv.set("manhole_fall_s", 0.0)
		cv.set("manhole_fall_depth", 0.0)

func _player(w: AudioStreamWAV, vol: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = w
	p.volume_db = vol
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(p)
	return p

func _build_vignette() -> void:
	vig = CanvasLayer.new()
	vig.layer = 18
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform float strength = 0.0;\nuniform float dark = 0.0;\nvoid fragment() {\n\tvec2 q = UV - vec2(0.5);\n\tfloat d = length(q * vec2(1.0, 0.85)) * 1.55;\n\tfloat v = smoothstep(0.18, 0.95, d);\n\tCOLOR = vec4(0.0, 0.0, 0.0, clamp(v * strength + dark, 0.0, 1.0));\n}\n"
	vig_mat = ShaderMaterial.new()
	vig_mat.shader = sh
	r.material = vig_mat
	vig.add_child(r)
	get_tree().root.add_child(vig)

func _process(delta: float) -> void:
	if finished or not is_instance_valid(pl):
		return
	t += delta
	var u := clampf(t / FALL, 0.0, 1.0)
	var e := u * u      # caduta libera: la discesa accelera
	var s := smoothstep(0.0, 0.35, u)      # prima il corpo scivola sull'asse del foro
	pl.global_position = Vector3(lerpf(x0, cx, s), y0 - DROP * e, lerpf(z0, cz, s))
	var cam = pl.get("cam")
	if cam != null:
		var zoom := 12.0 * smoothstep(0.0, 1.0, u)      # leggero zoom: FOV piu' stretto
		if landed:
			zoom = 12.0 - 5.0 * clampf((t - FALL) / 0.15, 0.0, 1.0)      # al tonfo la vista rimbalza un poco indietro
		cam.fov = fov0 - zoom
	pl.set("pitch", lerpf(pitch0, -0.55, smoothstep(0.0, 0.9, u)))      # lo sguardo sale verso il foro che si allontana
	if not landed:
		pl.shake(0.25 + 0.55 * u)
	if t >= FALL and not landed:
		landed = true
		snd_fall.stop()
		snd_thud.play()
		pl.shake(1.7)
	if vig_mat != null:
		vig_mat.set_shader_parameter("strength", clampf(0.35 + 0.65 * u, 0.0, 1.0))
		vig_mat.set_shader_parameter("dark", 0.0 if t < FALL else 0.55 * clampf((t - FALL) / (TOTAL - FALL), 0.0, 1.0))
	if shot_dir != "" and shot_i < shots.size() and t >= float(shots[shot_i]):
		_shot(shot_i)
		shot_i += 1
	if t >= TOTAL:
		_finish()

func _shot(i: int) -> void:
	var name := "caduta_%d_%03d" % [i, int(round(float(shots[i]) * 100.0))]
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, name])
	print("DAXMANHOLESHOT ", name, " y=", snappedf(pl.global_position.y, 0.01) if is_instance_valid(pl) else 0.0)

func _finish() -> void:
	finished = true
	if cv != null:
		cv.set("manhole_fall_s", t)
		cv.set("manhole_fall_depth", y0 - pl.global_position.y)
		cv.set("manhole_fall_done", true)
	var cam = pl.get("cam")
	if cam != null:
		cam.fov = fov0
	pl.set("pitch", pitch0)
	pl.input_enabled = true
	pl.set_physics_process(true)
	if kill:
		# la morte e' quella di prima (come in Convoy.manhole_fall): la vignetta si dissolve in mezzo secondo mentre compare la schermata finale
		var g := GameState.god
		GameState.god = false
		GameState.hurt(9999)
		GameState.god = g
		var vm := vig_mat      # copia locale: la dissolvenza continua anche dopo che questo nodo e' stato liberato
		vm.set_shader_parameter("dark", 0.55)
		var tw := vig.create_tween()
		tw.tween_method(func(v: float): vm.set_shader_parameter("dark", v), 0.55, 0.0, 0.6)
		tw.tween_callback(vig.queue_free)
	else:
		vig.queue_free()
	queue_free()

## scena ricaricata o livello tolto a meta' caduta: la vignetta (figlia della radice) non deve restare nera sullo schermo
func _exit_tree() -> void:
	if not finished and vig != null and is_instance_valid(vig):
		vig.queue_free()

# ------------------------------------------------------------------ suoni generati (nessun file: ascolto non verificabile, si misurano solo durata e picco)
func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(samples.size() * 2)
	for i in samples.size():
		b.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = b
	return w

## caduta: vento (rumore passa-basso) che sale di volume e un fischio che scende di tono, 1,25 s
func _fall_wav() -> AudioStreamWAV:
	var n := int(FALL * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 184
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var u := float(i) / float(n)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * (0.08 + 0.12 * (1.0 - u))
		var f := 900.0 * pow(0.22, u)      # fischio 900 Hz -> 200 Hz
		ph += TAU * f / float(RATE)
		var env := smoothstep(0.0, 0.12, u) * (0.45 + 0.55 * u) * (1.0 - smoothstep(0.95, 1.0, u))
		s[i] = (lp * 1.6 * 0.55 + sin(ph) * 0.16) * env
	return _wav(s)

## tonfo: colpo sordo 75 Hz -> 32 Hz con un po' di rumore cupo e un secondo rimbalzo, 0,6 s
func _thud_wav() -> AudioStreamWAV:
	var n := int(0.6 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1841
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var tt := float(i) / float(RATE)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.07
		ph += TAU * lerpf(75.0, 32.0, clampf(tt / 0.3, 0.0, 1.0)) / float(RATE)
		var env := exp(-tt * 9.0)
		var env2 := exp(-maxf(tt - 0.16, 0.0) * 14.0) * smoothstep(0.16, 0.17, tt) * 0.4
		s[i] = (sin(ph) * 0.9 + lp * 0.9) * (env + env2)
	return _wav(s)
