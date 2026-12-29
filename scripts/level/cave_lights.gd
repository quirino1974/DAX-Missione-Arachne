class_name CaveLights
extends Node3D
## Luci di emergenza della grotta del convoglio (dove arrivano i ragni dalla fessura e i mutanti dai container).
## Quadro con spia rossa lampeggiante, cartello EMERGENCY LIGHTS / АВАРИЙНОЕ ОСВЕЩЕНИЕ e freccia, azionabile con USE; quattro proiettori
## sui tetti dei container (SpotLight senza ombre) piu' un rialzo della luce ambiente finche' l'eroe e' nella grotta: sul renderer Mobile
## (massimo 8 faretti per mesh) e ai livelli Bassa/Media i nemici restano comunque leggibili.
## Stato in GameState.flags[FLAG]: lo salva e lo ripristina SaveGame insieme agli altri flag (morte, ripresa, CONTINUE).
## Dalla fessura esce anche un fumo verde rado (meno particelle ai livelli bassi); le rocce sono in rock_fissure.glb (tools/blender).
## Prova con foto: --cavelightshot=CARTELLA (quadro dall'ingresso, poi la stessa scena con nemici a luci spente e accese).

const FLAG := "cave_lights"
const SAID := "cave_dark_said"
const SIGN_PATH := "res://assets/models/props/cave_sign.glb"
const SIGN_Y := 2.43      # centro del cartello (1,90 x 1,10 m)
const SIGN_GLOW_OFF := 0.36      # emissione del cartello a luci spente / accese
const SIGN_GLOW_ON := 0.12
const PANEL_POS := Vector3(1.9, 0.0, 4.2)      # nel corridoio fra i container, accanto al generatore; la faccia guarda l'ingresso (+z)
const ZONE := AABB(Vector3(-6.2, -0.5, -25.0), Vector3(12.4, 5.0, 40.0))      # locale del convoglio
const AMB_ENERGY := 1.35
const AMB_COLOR := Color(0.56, 0.56, 0.58)
const SPOT_ENERGY := 5.0
const SMOKE_AMOUNT := [10, 18, 24]      # particelle del fumo verde per livello Bassa / Media / Alta
## proiettori: [posizione sul tetto, punto mirato, angolo]
const LAMPS := [
	[Vector3(3.3, 3.35, -4.9), Vector3(4.6, 0.0, -8.6), 52.0],      # fessura dei ragni
	[Vector3(-3.0, 3.35, -5.7), Vector3(1.2, 0.0, -9.6), 55.0],     # spiazzo davanti alla fessura
	[Vector3(-2.75, 3.35, -1.6), Vector3(2.0, 0.4, -0.4), 58.0],    # porta del rimorchio (mutante)
	[Vector3(2.75, 3.35, -0.2), Vector3(-2.0, 0.4, -2.6), 58.0],    # porta del container campioni (mutante)
]

var cv: Convoy
var on := false
var spots: Array = []
var lenses: Array = []
var lamp_mat: StandardMaterial3D
var sign_mat: StandardMaterial3D
var lens_mat: StandardMaterial3D
var beacon_light: OmniLight3D
var use_point: Interactable
var lever: Node3D
var blend := 0.0        # rialzo dell'ambiente (0..1)
var power_t := 0.0      # secondi dall'accensione (i proiettori partono uno dopo l'altro)
var smoke: CPUParticles3D      # fumo verde che esce dalla fessura dei ragni
var _t := 0.0

static func build(convoy: Convoy, parent: Node) -> CaveLights:
	var c := CaveLights.new()
	c.name = "LuciGrotta"
	c.cv = convoy
	parent.add_child(c)
	c._build_panel()
	c._build_lamps()
	c._build_smoke()
	return c

func _mat(col: Color, emit := 0.0, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.6
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func _text(parent: Node3D, text: String, pos: Vector3, h: float, col: Color) -> Label3D:
	var l := Label3D.new()      # non illuminata: si legge anche al buio
	l.text = text
	l.font = load("res://assets/fonts/LiberationSans-Bold.ttf")
	l.font_size = 96
	l.pixel_size = h / 96.0
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	parent.add_child(l)
	return l

func _build_panel() -> void:
	var p := Node3D.new()
	p.name = "QuadroLuci"
	p.position = PANEL_POS
	add_child(p)
	var steel := _mat(Color(0.16, 0.17, 0.18))
	var yellow := _mat(Color(0.95, 0.72, 0.05), 0.35)
	var black := _mat(Color(0.03, 0.03, 0.03))
	# basamento, montante, armadietto giallo con bordo a strisce
	_box(p, Vector3(0.62, 0.05, 0.42), Vector3(0, 0.025, 0), steel)
	for sx in [-0.26, 0.26]:
		_box(p, Vector3(0.06, 2.0, 0.06), Vector3(sx, 1.0, -0.08), steel)
	_box(p, Vector3(0.66, 0.74, 0.18), Vector3(0, 1.18, 0), yellow)
	_box(p, Vector3(0.54, 0.6, 0.02), Vector3(0, 1.18, 0.095), steel)
	for i in 6:
		_box(p, Vector3(0.055, 0.07, 0.19), Vector3(-0.275 + 0.11 * i, 0.845, 0.001), black)
		_box(p, Vector3(0.055, 0.07, 0.19), Vector3(-0.22 + 0.11 * i, 1.515, 0.001), black)
	# leva rossa: in alto = spento, abbassata = acceso
	lever = Node3D.new()
	lever.position = Vector3(0.1, 1.15, 0.12)
	lever.rotation_degrees.x = 40.0
	p.add_child(lever)
	_box(lever, Vector3(0.05, 0.3, 0.05), Vector3(0, 0.15, 0), _mat(Color(0.7, 0.7, 0.72)))
	_box(lever, Vector3(0.2, 0.08, 0.08), Vector3(0, 0.31, 0), _mat(Color(0.85, 0.05, 0.03), 0.8))
	_text(p, "ON\n\nOFF", Vector3(-0.16, 1.18, 0.112), 0.07, Color(0.95, 0.95, 0.9))
	# spia: rossa lampeggiante da spento, verde fissa da acceso
	lamp_mat = _mat(Color(1.0, 0.08, 0.03), 3.0, true)
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.075
	sm.height = 0.15
	bulb.mesh = sm
	bulb.material_override = lamp_mat
	bulb.position = Vector3(0, 1.62, 0.02)
	p.add_child(bulb)
	beacon_light = OmniLight3D.new()
	beacon_light.light_color = Color(1.0, 0.15, 0.05)
	beacon_light.omni_range = 3.0
	beacon_light.shadow_enabled = false
	beacon_light.position = Vector3(0, 1.62, 0.3)
	p.add_child(beacon_light)
	# cartello sopra il quadro, leggibile dall'ingresso
	_build_sign(p)
	# freccia verde che indica la leva (lampeggia con la spia)
	var am := _mat(Color(0.25, 1.0, 0.35), 2.0, true)
	var arrow := Node3D.new()
	arrow.name = "Freccia"
	arrow.position = Vector3(-0.56, 1.22, 0.06)
	p.add_child(arrow)
	_box(arrow, Vector3(0.22, 0.07, 0.02), Vector3(-0.04, 0, 0), am)
	for s in [-1.0, 1.0]:
		var tip := _box(arrow, Vector3(0.16, 0.065, 0.02), Vector3(0.06, s * 0.05, 0), am)
		tip.rotation_degrees.z = -s * 42.0
	# cavo dal quadro al generatore
	_box(p, Vector3(0.05, 0.04, 2.7), Vector3(0.28, 0.02, 1.4), black)
	var body := StaticBody3D.new()
	body.name = "QuadroLuciCorpo"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.7, 1.55, 0.26)
	cs.shape = bs
	cs.position = Vector3(0, 0.775, 0)
	body.add_child(cs)
	p.add_child(body)
	cv._rect(PANEL_POS.x, PANEL_POS.z, 0.7, 0.4, 0.2)      # i nemici lo aggirano
	use_point = Interactable.new()
	use_point.prompt = "LBL_CAVE_LIGHTS"
	use_point.reach = 2.4
	use_point.position = Vector3(0, 1.25, 0.2)
	use_point.callback = switch_on
	p.add_child(use_point)

## lamiera smaltata arrugginita (tools/blender/cave_sign.py): illuminata dalla scena, con poca emissione della sua texture per leggerla al buio
func _build_sign(p: Node3D) -> void:
	var ps: PackedScene = load(SIGN_PATH) as PackedScene if ResourceLoader.exists(SIGN_PATH) else null
	if ps == null:      # modello assente o non ancora importato: resta la sola scritta
		push_warning("CaveLights: manca %s" % SIGN_PATH)
		_text(p, "EMERGENCY LIGHTS\nАВАРИЙНОЕ ОСВЕЩЕНИЕ", Vector3(0, SIGN_Y, -0.02), 0.15, Color(1.0, 0.85, 0.15))
		return
	var sign: Node3D = ps.instantiate()
	sign.name = "Cartello"
	sign.position = Vector3(0, SIGN_Y, -0.015)
	p.add_child(sign)
	for n in sign.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sign_mat = (mi.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
		sign_mat.emission_enabled = true
		sign_mat.emission = Color.BLACK
		sign_mat.emission_texture = sign_mat.albedo_texture
		sign_mat.emission_energy_multiplier = SIGN_GLOW_OFF
		mi.material_override = sign_mat

func _build_lamps() -> void:
	var steel := _mat(Color(0.14, 0.15, 0.16))
	lens_mat = _mat(Color(0.12, 0.12, 0.11))
	for d in LAMPS:
		var pos: Vector3 = d[0]
		var head := Node3D.new()
		head.name = "Proiettore"
		add_child(head)
		head.transform = Transform3D(Basis.looking_at((d[1] as Vector3) - pos, Vector3.UP), pos)
		_box(head, Vector3(0.46, 0.34, 0.2), Vector3(0, 0, 0.08), steel)
		lenses.append(_box(head, Vector3(0.38, 0.26, 0.02), Vector3(0, 0, -0.03), lens_mat))
		_box(self, Vector3(0.06, 0.34, 0.06), pos + Vector3(0, -0.22, 0), steel)      # staffa sul tetto
		var s := SpotLight3D.new()
		s.light_color = Color(1.0, 0.95, 0.85)
		s.light_energy = 0.0
		s.spot_range = 11.0
		s.spot_angle = float(d[2])
		s.spot_attenuation = 0.7
		s.shadow_enabled = false
		s.visible = false
		s.position = Vector3(0, 0, -0.1)
		head.add_child(s)
		spots.append(s)

## fumo verde rado dalla spaccatura: parte sopra l'altezza dei ragni, sale e si allarga; non illuminato, trasparente, senza ombre
func _build_smoke() -> void:
	if LaunchArgs.has("--nosmoke"):      # prova: foto di confronto senza fumo
		smoke = CPUParticles3D.new()
		smoke.emitting = false
		add_child(smoke)
		return
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.proximity_fade_enabled = false
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.75)
	q.material = m
	smoke = CPUParticles3D.new()
	smoke.name = "FumoFessura"
	smoke.mesh = q
	smoke.amount = SMOKE_AMOUNT[1]
	smoke.lifetime = 4.0
	smoke.preprocess = 4.0
	smoke.randomness = 0.6
	smoke.local_coords = true
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	smoke.emission_box_extents = Vector3(0.05, 0.55, 0.14)
	smoke.direction = Vector3(-1.0, 0.25, 0.0)
	smoke.spread = 22.0
	smoke.initial_velocity_min = 0.12
	smoke.initial_velocity_max = 0.32
	smoke.gravity = Vector3(0.0, 0.14, 0.0)
	smoke.damping_min = 0.02
	smoke.damping_max = 0.08
	smoke.angle_min = 0.0
	smoke.angle_max = 360.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.6))
	smoke.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.65, 1.0])
	fade.colors = PackedColorArray([Color(0.25, 0.9, 0.2, 0.0), Color(0.3, 0.95, 0.22, 0.17), Color(0.4, 0.85, 0.3, 0.09), Color(0.45, 0.7, 0.35, 0.0)])
	smoke.color_ramp = fade
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.position = (get_parent() as GrottoEvents).fissure_pos + Vector3(-0.5, 1.15, 0.0)      # cv.grotto qui non e' ancora assegnato
	add_child(smoke)

## la leva: chiamata da USE
func switch_on() -> void:
	if GameState.flags.has(FLAG):
		return
	GameState.flags[FLAG] = true
	_apply(true, false)
	Sfx.play("lever", 0.0, 0.8)
	Sfx.play("thud", -6.0, 1.2)
	get_tree().create_timer(0.35).timeout.connect(func(): Sfx.play("clang", -12.0, 1.5))
	GameState.say("MSG_CAVE_LIGHTS_ON")

## allinea scena e flag (anche dopo morte, ripresa o CONTINUE); instant = senza accensione in sequenza
func _apply(v: bool, instant: bool) -> void:
	on = v
	power_t = 10.0 if instant else 0.0
	use_point.enabled = not v
	lever.rotation_degrees.x = 135.0 if v else 40.0
	lamp_mat.albedo_color = Color(0.15, 1.0, 0.25) if v else Color(1.0, 0.08, 0.03)
	lamp_mat.emission = lamp_mat.albedo_color
	if sign_mat != null:
		sign_mat.emission_energy_multiplier = SIGN_GLOW_ON if v else SIGN_GLOW_OFF
	lens_mat.albedo_color = Color(1.0, 0.97, 0.88) if v else Color(0.12, 0.12, 0.11)
	lens_mat.emission_enabled = v
	lens_mat.emission = Color(1.0, 0.95, 0.85)
	lens_mat.emission_energy_multiplier = 3.0
	beacon_light.light_color = Color(0.2, 1.0, 0.3) if v else Color(1.0, 0.15, 0.05)
	if not v:
		blend = 0.0
		for s in spots:
			(s as SpotLight3D).visible = false
			(s as SpotLight3D).light_energy = 0.0

func _process(delta: float) -> void:
	if cv == null or cv.level == null or cv.level.player == null:
		return
	var v := GameState.flags.has(FLAG)
	if v != on:
		_apply(v, true)
	var pl: Node3D = cv.level.player
	var lp := cv.to_local(pl.global_position)
	var inside := ZONE.has_point(lp)
	_t += delta
	var amt: int = SMOKE_AMOUNT[clampi(RenderFx.current, 0, 2)]
	if smoke.amount != amt:      # cambiare il numero riavvia il fumo: solo al cambio di livello
		smoke.amount = amt
	if on:
		power_t += delta
		beacon_light.light_energy = 0.35
		lamp_mat.emission_energy_multiplier = 2.0
		for i in spots.size():
			var s := spots[i] as SpotLight3D
			var u := clampf((power_t - 0.22 * float(i)) / 0.15, 0.0, 1.0)
			s.visible = u > 0.0
			s.light_energy = SPOT_ENERGY * u
	else:
		var k := 1.0 if fposmod(_t, 0.9) < 0.5 else 0.08
		lamp_mat.emission_energy_multiplier = 4.0 * k
		lamp_mat.albedo_color = Color(1.0, 0.08, 0.03) * (0.25 + 0.75 * k)
		beacon_light.light_energy = 1.4 * k
		# suggerimento di Moschito, una volta, quando l'eroe entra nella grotta
		if inside and lp.z < 16.0 and cv.phase < 20 and not cv.breach_open and not GameState.flags.has(SAID) and not is_instance_valid(cv.overlay) and pl.get("input_enabled"):
			GameState.flags[SAID] = true
			GameState.say("MSG_DRONE_CAVE_DARK")
			if cv.drone != null and is_instance_valid(cv.drone):
				cv.drone.chirp()
	# rialzo dell'ambiente solo dentro la grotta; convoy._lab_env riscrive i valori di base a ogni frame prima di questo nodo (nessun accumulo)
	blend = move_toward(blend, 1.0 if (on and inside) else 0.0, delta * 1.6)
	var env: Environment = cv.level.get("level_env") as Environment
	if env != null and blend > 0.0:
		env.ambient_light_color = env.ambient_light_color.lerp(AMB_COLOR, blend)
		env.ambient_light_energy = lerpf(env.ambient_light_energy, AMB_ENERGY, blend)

# ------------------------------------------------------------------ prova con foto
var _shot_dir := ""

func _ready() -> void:
	for a in LaunchArgs.get_user():
		if String(a).begins_with("--cavelightshot="):
			_shot_dir = String(a).substr(16)
	if _shot_dir != "":
		if LaunchArgs.has("--cavefissure"):
			_fissure_photos.call_deferred()
		else:
			_photos.call_deferred()

func _look(from_l: Vector3, to_l: Vector3) -> void:
	var from_g := cv.to_global(from_l)
	var dv := cv.to_global(to_l) - (from_g + Vector3(0, 1.6, 0))
	(cv.level.player as Object).call("teleport", from_g, atan2(-dv.x, -dv.z), atan2(dv.y, Vector2(dv.x, dv.z).length()))

func _snap(nm: String) -> void:
	await get_tree().create_timer(0.8).timeout
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_shot_dir, nm])
	print("CAVESHOT ", nm, " luci=", on, " tier=", RenderFx.current, " fps=", Engine.get_frames_per_second())

func _photos() -> void:
	while cv.level == null or cv.level.player == null or not bool(cv.level.get("is_built")):
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	GameState.flags[SAID] = true
	var torches := [true, false]
	# nemici fermi nei punti in cui compaiono: tre ragni davanti alla fessura, due mutanti fra i container
	var foes: Array = []
	var spawn := func():
		for p in [Vector3(4.3, 0.1, -8.8), Vector3(3.4, 0.1, -7.6), Vector3(2.0, 0.1, -9.6)]:
			foes.append(cv._spawn("spider", p, false))
		for p in [Vector3(-1.3, 0.1, -2.6), Vector3(1.4, 0.1, -0.7)]:
			foes.append(cv._spawn("mutant", p, false))
		for e in foes:
			(e as Node).process_mode = Node.PROCESS_MODE_DISABLED
	_look(Vector3(-0.5, 0.1, 13.5), Vector3(1.6, 1.3, 4.2))
	await get_tree().create_timer(1.0).timeout
	await _snap("quadro_ingresso")
	_look(Vector3(1.2, 0.1, 5.9), Vector3(1.9, 1.5, 4.2))
	await _snap("quadro_vicino")
	await _sign_photos("spente")
	spawn.call()
	for phase_on in [false, true]:
		var tag := "dopo" if phase_on else "prima"
		if phase_on:
			_look(Vector3(1.3, 0.1, 5.6), Vector3(1.9, 1.3, 4.2))
			await get_tree().create_timer(0.5).timeout
			var pl: Object = cv.level.player
			print("CAVESHOT USE sotto mira: ", pl.get("current_interact") == use_point)
			pl.call("do_interact")
			print("CAVESHOT USE ha acceso: ", GameState.flags.has(FLAG))
			await _snap("quadro_acceso")
			await _sign_photos("accese")
		for tc in torches:
			GameState.torch_on = tc
			var s := "" if tc else "_senzatorcia"
			_look(Vector3(0.3, 0.1, 3.2), Vector3(0.0, 0.9, -2.0))
			await _snap(tag + "_mutanti" + s)
			_look(Vector3(-0.6, 0.1, -6.6), Vector3(4.4, 0.6, -9.0))
			await _snap(tag + "_ragni" + s)
	get_tree().quit()

func _sign_photos(tag: String) -> void:
	var at := PANEL_POS + Vector3(0.0, SIGN_Y, -0.015)
	for tc in [true, false]:
		GameState.torch_on = tc
		var s := tag + ("" if tc else "_senzatorcia")
		for d in [["9m", Vector3(-0.9, 0.0, 8.95)], ["vicino", Vector3(-0.1, 0.0, 2.0)], ["taglio", Vector3(-1.5, 0.0, 1.5)]]:
			_look(Vector3(at.x, 0.1, at.z) + (d[1] as Vector3), at + Vector3(0.0, -0.95 if d[0] == "9m" else 0.0, 0.0))
			await _snap("cartello_%s_%s" % [d[0], s])
	GameState.torch_on = true

## --cavefissure: solo la fessura a luci accese (rocce e fumo), da lontano, da vicino, di taglio e con i ragni davanti
func _fissure_photos() -> void:
	while cv.level == null or cv.level.player == null or not bool(cv.level.get("is_built")):
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	GameState.flags[SAID] = true
	GameState.flags[FLAG] = true
	var f: Vector3 = cv.grotto.fissure_pos
	var space := cv.get_world_3d().direct_space_state
	for dz in [-1.8, -1.0, 0.0, 1.0, 1.8]:      # dove sta il muro vero dietro la fessura
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(cv.to_global(f + Vector3(-3.0, 0.5, dz)), cv.to_global(f + Vector3(2.0, 0.5, dz)), 1))
		print("CAVESHOT muro dz=", dz, " x=", cv.to_local(h["position"]).x if not h.is_empty() else -1.0, " ", h["collider"].name if not h.is_empty() else "")
	_look(f + Vector3(-4.2, 0.1, 0.6), f + Vector3(0.0, 1.3, 0.0))
	await get_tree().create_timer(4.0).timeout
	await _snap("fessura_fronte")
	_look(f + Vector3(-2.1, 0.1, -0.2), f + Vector3(0.0, 1.0, 0.0))
	await _snap("fessura_vicino")
	_look(f + Vector3(-1.7, 0.1, 2.3), f + Vector3(-0.2, 1.0, -0.1))
	await _snap("fessura_taglio")
	for p in [Vector3(-0.7, 0.1, -0.3), Vector3(-1.4, 0.1, 0.5), Vector3(-1.0, 0.1, 1.0)]:
		var e: Node = cv._spawn("spider", f + p, false)
		e.process_mode = Node.PROCESS_MODE_DISABLED
	_look(f + Vector3(-3.6, 0.1, -0.5), f + Vector3(0.0, 0.8, 0.0))
	await _snap("fessura_ragni")
	get_tree().quit()
