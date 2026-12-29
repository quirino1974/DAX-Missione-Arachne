extends Node3D
## Flipper d'epoca "LUCKY SEAM", tema miniera, tutto nostro
## (tools/blender/flipper.py per il mobile, tools/pinball_art.py per la grafica). Fronte verso +Z locale. Si accende con la corrente; USE gioca una pallina.

const Y0 := 0.90
const SL := 0.135 / 1.24      # pendenza del piano (come in flipper.py)

var power_fn: Callable
var model: Node3D
var ball: Node3D
var flips: Array = []
var caps_mats: Array = []
var glow: Array = []      # materiali che si accendono con la corrente: [materiale, energia]
var lamp: OmniLight3D
var score_l: Label3D
var score := 42500
var lit := false
var busy := false

static func at(u: float, v: float, h := 0.019) -> Vector3:
	return Vector3(u, Y0 + v * SL + h, 0.62 - v)

func _tex_mat(path: String, rough: float, emis: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emis > 0.0:
		m.emission_enabled = true
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission = Color.WHITE
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = 0.0
		glow.append([m, emis])
	return m

func _quad(size: Vector2, pos: Vector3, rot: Vector3, m: Material, nm: String) -> void:
	var q := QuadMesh.new()
	q.size = size
	q.material = m
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = q
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 40.0
	add_child(mi)

func _ready() -> void:
	model = (load("res://assets/models/props/flipper.glb") as PackedScene).instantiate() as Node3D
	add_child(model)
	ball = model.find_child("Ball", true, false) as Node3D
	for n in ["FlipL", "FlipR"]:
		flips.append(model.find_child(n, true, false))
	var caps := model.find_child("Caps", true, false) as MeshInstance3D
	if caps != null:
		for i in caps.mesh.get_surface_count():
			var cm := caps.mesh.surface_get_material(i).duplicate() as StandardMaterial3D
			cm.emission_enabled = true
			cm.emission = cm.albedo_color
			cm.emission_energy_multiplier = 0.0
			caps.set_surface_override_material(i, cm)
			caps_mats.append(cm)
	var tilt := atan(SL)
	var tx := "res://assets/textures/pinball/"
	_quad(Vector2(0.61, 1.245), at(0.0, 0.62, -0.008), Vector3(-PI / 2.0 + tilt, 0, 0), _tex_mat(tx + "playfield.jpg", 0.6, 0.5), "PianoDipinto")
	_quad(Vector2(0.645, 0.612), Vector3(0.0, 1.502, -0.508), Vector3.ZERO, _tex_mat(tx + "backglass.jpg", 0.55, 0.85), "Testata")
	var dust := StandardMaterial3D.new()
	dust.albedo_texture = load(tx + "dust.png")
	dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust.roughness = 0.06
	dust.metallic_specular = 0.7
	_quad(Vector2(0.63, 1.30), at(0.0, 0.62, 0.082), Vector3(-PI / 2.0 + tilt, 0, 0), dust, "Vetro")
	# fiancate dipinte: trapezi appena fuori dal mobile
	var sm := _tex_mat(tx + "side.jpg", 0.5, 0.0)
	for sx in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var p := [Vector3(0.352 * sx, 0.70, 0.66 * 1.0), Vector3(0.352 * sx, 0.93, 0.66), Vector3(0.352 * sx, 1.075, -0.66), Vector3(0.352 * sx, 0.775, -0.66)]
		var uv := [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]
		if sx < 0.0:      # dal lato sinistro il davanti sta a destra di chi guarda
			uv = [Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3(sx, 0, 0))
			st.set_uv(uv[i])
			st.add_vertex(p[i])
		st.set_material(sm)
		var mi := MeshInstance3D.new()
		mi.name = "Fiancata"
		mi.mesh = st.commit()
		mi.visibility_range_end = 40.0
		add_child(mi)
	score_l = Label3D.new()
	score_l.font = load("res://assets/fonts/SairaStencilOne-Regular.ttf")
	score_l.font_size = 64
	score_l.pixel_size = 0.00085
	score_l.modulate = Color(0.35, 0.16, 0.08)
	score_l.outline_size = 0
	score_l.position = Vector3(0.0, 1.276, -0.505)
	score_l.text = "%07d" % score
	add_child(score_l)
	lamp = OmniLight3D.new()
	lamp.name = "LuceFlipper"
	lamp.light_color = Color(1.0, 0.75, 0.45)
	lamp.light_energy = 0.7
	lamp.omni_range = 1.8
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 14.0
	lamp.distance_fade_length = 6.0
	lamp.position = Vector3(0.0, 1.75, 0.35)
	lamp.visible = false
	add_child(lamp)
	var it := Interactable.new()
	it.name = "GiocaFlipper"
	it.prompt = "PLAY THE PINBALL"
	it.reach = 1.8
	it.position = Vector3(0.0, 1.0, 0.7)
	it.callback = play
	add_child(it)
	var tm := Timer.new()
	tm.wait_time = 0.45
	tm.autostart = true
	tm.timeout.connect(_tick)
	add_child(tm)

func _tick() -> void:
	var on: bool = power_fn.is_valid() and bool(power_fn.call())
	if on != lit:
		lit = on
		for g in glow:
			(g[0] as StandardMaterial3D).emission_energy_multiplier = float(g[1]) if on else 0.0
		lamp.visible = on
		score_l.modulate = Color(1.0, 0.6, 0.15) if on else Color(0.35, 0.16, 0.08)
		score_l.shaded = not on
		for m in caps_mats:
			(m as StandardMaterial3D).emission_energy_multiplier = 0.0
	if lit and not busy and not caps_mats.is_empty():      # richiamo a sala ferma
		var m := caps_mats[randi() % caps_mats.size()] as StandardMaterial3D
		m.emission_energy_multiplier = 0.0 if m.emission_energy_multiplier > 0.1 else 0.9

func _flip(i: int) -> void:
	var f := flips[i] as Node3D
	if f == null:
		return
	var t := create_tween()
	t.tween_property(f, "rotation:y", 0.75 if i == 0 else -0.75, 0.06)
	t.tween_property(f, "rotation:y", 0.0, 0.16)
	Sfx.play("lever", -12.0, 1.9)

func _hit(points: int) -> void:
	score += points
	score_l.text = "%07d" % score
	Sfx.play("pickup", -16.0, 1.3 + randf() * 0.7)
	for m in caps_mats:
		(m as StandardMaterial3D).emission_energy_multiplier = 1.6

func _dim() -> void:
	for m in caps_mats:
		(m as StandardMaterial3D).emission_energy_multiplier = 0.0

func play() -> void:
	_tick()
	if busy or ball == null:
		return
	if not lit:
		Sfx.play("click", -6.0, 0.6)
		GameState.say("The pinball machine is dead. No power.")
		return
	busy = true
	score = 0
	score_l.text = "%07d" % score
	Sfx.play("thud", -10.0, 1.8)      # lanciapalla
	var t := create_tween()
	var path := [[0.262, 0.98, 0.28, 0], [0.12, 1.19, 0.14, 0], [-0.155, 1.1, 0.25, 500], [-0.105, 0.86, 0.16, 1000], [0.075, 0.9, 0.14, 1000], [-0.02, 0.72, 0.15, 1000],
		[-0.105, 0.86, 0.14, 1000], [0.17, 0.52, 0.3, 200], [0.05, 0.17, 0.3, -2], [-0.02, 0.72, 0.28, 1000], [0.075, 0.9, 0.14, 1000], [-0.23, 0.66, 0.3, 2000],
		[-0.09, 0.15, 0.4, -1], [0.165, 0.83, 0.35, 3000], [0.075, 0.9, 0.2, 1000], [-0.02, 0.4, 0.3, 0], [-0.02, 0.06, 0.3, 0]]
	for s in path:
		t.tween_property(ball, "position", at(s[0], s[1], 0.019), s[2])
		var p: int = s[3]
		if p > 0:
			t.tween_callback(_hit.bind(p))
			t.tween_callback(_dim).set_delay(0.06)
		elif p < 0:
			t.tween_callback(_flip.bind(0 if p == -1 else 1))
	t.tween_interval(0.5)
	t.tween_callback(func() -> void:
		ball.position = at(0.272, 0.13, 0.019)
		busy = false
		Sfx.play("note", -8.0, 0.8))
