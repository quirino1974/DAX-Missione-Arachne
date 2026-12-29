class_name FinalScene
extends SubViewportContainer
## Finale di vittoria (animazione rifatta). Tutto in un SubViewport con mondo proprio, senza tagli di camera:
## Dax risale dal tombino nella baracca buia (soggettiva), apre la porta di ferro, resta abbagliato, esce con passo che rallenta, alza lo sguardo
## sull'altopiano; il boato della miniera lo fa voltare, Rex e Moschito escono dalla porta; chiama il recupero alla radio, la camera scivola dietro
## di lui (terza persona), fumogeno blu, fumo che sale, elicottero che arriva. Un tocco salta la scena.
## `light` (0..1) schiarisce dal buio; `t` e' il tempo di scena (le posizioni dipendono solo da t: si puo' impostare a piacere).

signal skip_requested

var t := 0.0
var light := 0.0
var cam: Camera3D
var sun: DirectionalLight3D
var glow: OmniLight3D
var shade: ColorRect
var flash: ColorRect      # Lampo caldo a schermo quando la base salta
var glare: ColorRect      # abbagliamento all'uscita dal buio
var skip_hint: Label
var skipped := false
var env: Environment
var hero: Node3D
var hero_ap: AnimationPlayer
var dog: Dog999
var drone: Drone
var door: Node3D
var lamp: OmniLight3D
const MINE := Vector3(-62.0, 0.0, -140.0)
const ExitLandScript := preload("res://scripts/level/exit_land.gd")
const EYE := 1.64
const T_CLIMB := 3.2          # Dax e' fuori dal pozzo
const T_DOOR := 5.6           # la porta si apre
const T_WALK := 7.2           # esce
const T_BLAST := 14.6         # La base salta, boato e bagliore dalla miniera (Dax e' gia' fuori e si volta)
const T_RADIO := 18.6         # chiama il recupero
const T_PULL := 18.6          # la camera esce dalla soggettiva
const T_THROW := 24.8         # lancia il fumogeno blu
const T_LAND := 25.8          # il fumogeno tocca terra e comincia a fumare
const T_HELI := 27.0          # l'elicottero di recupero entra da lontano
const T_END := 40.0           # durata della scena
const Z_STOP := 7.6           # dove si ferma Dax
var radio: Node3D
var gren: Node3D
var blue: CPUParticles3D
var blue_light: OmniLight3D
var sub: Label
var thrown_target := Vector3(-3.4, 0.0, 4.6)
var heli: Node3D
var heli_rotor: Node3D
var heli_tail: Node3D
var heli_snd: AudioStreamPlayer
var _blast_done := false
var _anim_now := ""
var _quality := 2

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_quality = clampi(RenderFx.current, 0, 2)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_2X if _quality >= 2 else Viewport.MSAA_DISABLED
	add_child(sv)
	_build(sv)
	shade = _rect(Color(0, 0, 0, 1))
	glare = _rect(Color(1.0, 0.95, 0.84, 0.0))
	flash = _rect(Color(1.0, 0.72, 0.38, 0.0))
	sub = Label.new()
	sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	sub.offset_top = -110.0
	sub.offset_bottom = -40.0
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color(0.95, 0.95, 0.9))
	sub.add_theme_constant_override("outline_size", 8)
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	add_child(sub)
	skip_hint = Label.new()
	skip_hint.text = tr("INTRO_SKIP") + "  >>"
	skip_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip_hint.offset_left = -190.0
	skip_hint.offset_right = -46.0
	skip_hint.offset_top = -44.0
	skip_hint.offset_bottom = -12.0
	skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip_hint.add_theme_font_size_override("font_size", 18)
	skip_hint.add_theme_constant_override("outline_size", 6)
	skip_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	skip_hint.modulate.a = 0.0
	add_child(skip_hint)
	_process(0.0)

func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r

## un tocco (o clic, invio, ESC) dopo il primo secondo e mezzo porta subito all'ultima inquadratura
func _input(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT)
	if tap or ev.is_action_pressed("ui_accept") or ev.is_action_pressed("ui_cancel"):
		skip()

func skip() -> void:
	if skipped or t < 1.5 or t >= T_END - 1.0:
		return
	skipped = true
	t = T_END
	_blast_done = true
	light = 1.0
	_process(0.0)
	skip_requested.emit()

func _mat(c: Color, rough := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _seg(x: float, a: float, b: float) -> float:
	var k := clampf((x - a) / (b - a), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)

func _build(sv: SubViewport) -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = ExitLandScript.sky()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.80)
	env.ambient_light_energy = 0.05
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.80, 0.63, 0.50)
	env.fog_density = 0.0016
	env.fog_sun_scatter = 0.25
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	sv.add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-17, -52, 0)      # sole basso davanti a destra di chi esce: ombre lunghe di traverso
	sun.light_color = Color(1.0, 0.80, 0.56)
	sun.light_energy = 0.0
	sun.shadow_enabled = _quality > 0
	sun.directional_shadow_max_distance = 70.0
	sv.add_child(sun)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1992
	ExitLandScript.build(sv, rng, MINE, _quality)
	_build_mine(sv, rng)
	# la baracca (modello proprio) con il tombino
	var hut := (load("res://assets/models/props/hut.glb") as PackedScene).instantiate() as Node3D
	sv.add_child(hut)
	door = _find(hut, "HutDoor")
	var mh := Manhole.new()
	mh.decor = false
	sv.add_child(mh)
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.75, 0.4)
	lamp.light_energy = 0.9
	lamp.omni_range = 5.0
	lamp.position = Vector3(0.85, 2.0, 1.25)
	sv.add_child(lamp)
	# i personaggi
	hero = HeroRig.display_model("idle")      # eroe nuovo (pista H), stesso modello del riflesso: si vede quando la camera lascia la soggettiva
	if hero != null:
		hero.visible = false
		sv.add_child(hero)
		hero_ap = hero.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for nm in ["idle", "walk"]:
			if hero_ap != null and hero_ap.has_animation(nm):
				hero_ap.get_animation(nm).loop_mode = Animation.LOOP_LINEAR
	var dummy := Node3D.new()
	sv.add_child(dummy)
	dog = Dog999.make(dummy)
	dog.process_mode = Node.PROCESS_MODE_DISABLED
	dog.dbg = true
	dog.visible = false
	sv.add_child(dog)
	drone = Drone.make(dummy)
	drone.process_mode = Node.PROCESS_MODE_DISABLED
	drone.top_level = false
	drone.scale = Vector3.ONE * 1.4
	drone.visible = false
	sv.add_child(drone)
	cam = Camera3D.new()
	cam.fov = 66.0
	cam.far = 1500.0
	cam.near = 0.05
	sv.add_child(cam)
	cam.current = true
	# radio e fumogeno: modelli propri, compaiono solo nelle loro fasi
	radio = (load("res://assets/models/props/radio.glb") as PackedScene).instantiate() as Node3D
	radio.visible = false
	sv.add_child(radio)
	gren = (load("res://assets/models/props/smoke_grenade.glb") as PackedScene).instantiate() as Node3D
	gren.scale = Vector3.ONE * 1.6
	gren.visible = false
	sv.add_child(gren)
	blue = _smoke(Vector3.ZERO, Color(0.12, 0.38, 0.95, 0.55))
	blue.amount = 260 if _quality > 0 else 130
	blue.lifetime = 8.0
	blue.preprocess = 0.0
	blue.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	blue.emission_sphere_radius = 0.15
	blue.direction = Vector3(0.12, 1.0, 0.0)
	blue.spread = 9.0
	blue.initial_velocity_min = 1.6
	blue.initial_velocity_max = 2.4
	blue.gravity = Vector3(0.28, 0.12, 0.0)
	blue.scale_amount_min = 1.6
	blue.scale_amount_max = 3.2
	blue.emitting = false
	sv.add_child(blue)
	sv.add_child(_dust(Vector3(-9, 0.25, 8), Vector3(2.0, 0.2, 16.0), 90, 0.035, 0.7, 4.5))      # granelli portati dal vento
	sv.add_child(_dust(Vector3(-16, 0.5, 2), Vector3(4.0, 0.4, 22.0), 26, 2.6, 0.10, 2.6))       # sbuffi di polvere radenti
	heli = (load("res://assets/models/props/heli.glb") as PackedScene).instantiate() as Node3D
	heli.visible = false
	sv.add_child(heli)
	heli_rotor = heli.find_child("Rotor", true, false) as Node3D
	heli_tail = heli.find_child("TailRotor", true, false) as Node3D
	heli_snd = AudioStreamPlayer.new()
	heli_snd.bus = "SFX"
	heli_snd.stream = Sfx.streams["heli_loop"]
	heli_snd.volume_db = -60.0
	add_child(heli_snd)
	blue_light = OmniLight3D.new()
	blue_light.light_color = Color(0.2, 0.5, 1.0)
	blue_light.light_energy = 0.0
	blue_light.omni_range = 8.0
	blue_light.shadow_enabled = false
	sv.add_child(blue_light)

func _find(n: Node, nm: String) -> Node3D:
	for c in n.find_children("*", "Node3D", true, false):
		if String(c.name).begins_with(nm):
			return c as Node3D
	return null

## la miniera lontana: costone di roccia stratificata (le stesse rocce del paesaggio), imbocco puntellato in legno, frana, bagliore e colonne di fumo
func _build_mine(sv: SubViewport, rng: RandomNumberGenerator) -> void:
	var portal := Node3D.new()
	portal.position = MINE
	portal.rotation.y = atan2(-MINE.x, -MINE.z)      # l'imbocco guarda la baracca
	sv.add_child(portal)
	var rocks: Array = []
	for f in ["exit_cliff", "exit_cliff", "exit_rock_c"]:
		rocks.append(ExitLandScript._glb_mesh("res://assets/models/props/%s.glb" % f))
	var xf := [[], [], []]
	# [x, y, z, sx, sy, sz]: spalle e architrave attorno al vano (10 x 8 m), massiccio dietro che sale a gradoni
	for r in [[-10.0, -1.0, 0.0, 3.4, 8.0, 3.4], [10.0, -1.0, 0.0, 3.2, 7.2, 3.6], [-19.0, -2.0, -3.0, 6.0, 8.5, 5.0], [20.0, -2.0, -4.0, 6.5, 7.0, 5.0],
			[0.0, 8.6, -3.0, 6.5, 4.0, 4.0], [0.0, -2.0, -14.0, 10.0, 13.0, 6.0], [-15.0, -2.0, -18.0, 9.0, 15.0, 7.0], [17.0, -2.0, -20.0, 9.5, 12.0, 7.0],
			[-4.0, 12.0, -20.0, 8.0, 9.0, 6.0], [-33.0, -3.0, -10.0, 8.0, 6.0, 6.0], [34.0, -3.0, -12.0, 8.5, 5.0, 6.0], [-27.0, -3.0, -26.0, 10.0, 9.0, 8.0], [28.0, -3.0, -28.0, 10.0, 8.0, 8.0]]:
		(xf[rng.randi() % 3] as Array).append(ExitLandScript._rock_xf(Vector3(r[0], r[1], r[2]), rng.randf_range(-0.35, 0.35), Vector3(r[3], r[4], r[5])))
	for i in 46:      # frana davanti all'ingresso
		var ds := rng.randf_range(0.25, 1.2)
		var px := rng.randf_range(-9.0, 9.0)
		(xf[i % 3] as Array).append(ExitLandScript._rock_xf(Vector3(px, -0.3, rng.randf_range(1.5, 9.0) - absf(px) * 0.25), rng.randf() * TAU, Vector3(ds, ds * rng.randf_range(0.5, 0.9), ds)))
	for i in 3:
		ExitLandScript._multi(portal, rocks[i], xf[i], 0.0, false, ExitLandScript.rock_material())
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.025, 0.018, 0.015)
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var dark := MeshInstance3D.new()
	var dq := QuadMesh.new()
	dq.size = Vector2(17.0, 10.0)
	dark.mesh = dq
	dark.position = Vector3(0, 4.6, -3.0)
	dark.material_override = dm
	portal.add_child(dark)
	var wood := _mat(Color(0.52, 0.4, 0.3))
	if ResourceLoader.exists("res://assets/tex/kit_wood_Color.png"):
		wood.albedo_texture = load("res://assets/tex/kit_wood_Color.png")
		wood.uv1_triplanar = true
		wood.uv1_scale = Vector3.ONE * 0.4
	for b in [[-4.6, 3.2, 0.9, 0.85, 7.4, 0.85, -0.10], [4.6, 2.9, 0.9, 0.85, 6.8, 0.85, 0.16], [0.4, 6.6, 1.0, 11.0, 0.95, 0.95, 0.11], [-2.6, 1.6, 2.6, 0.6, 6.0, 0.6, 1.15]]:      # puntelli storti e spezzati
		var mi := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(b[3], b[4], b[5])
		mi.mesh = bx
		mi.position = Vector3(b[0], b[1], b[2])
		mi.rotation.z = b[6]
		mi.material_override = wood
		portal.add_child(mi)
	var flare := MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(16, 10)
	flare.mesh = fq
	var fmt := StandardMaterial3D.new()
	fmt.albedo_texture = _puff()
	fmt.albedo_color = Color(1.0, 0.5, 0.18, 0.8)
	fmt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flare.material_override = fmt
	flare.position = Vector3(0, 3.5, 2.0)
	portal.add_child(flare)
	glow = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.5, 0.2)
	glow.light_energy = 3.0
	glow.omni_range = 45.0
	glow.position = Vector3(0, 4, 6)
	portal.add_child(glow)
	for sp in [Vector3(0, 5, 0), Vector3(-7, 3, 1), Vector3(8, 4, -2), Vector3(0, 16, -12)]:
		var s := _smoke(MINE + sp, Color(0.11, 0.09, 0.085, 0.55))
		s.amount = 60 if _quality > 0 else 34
		s.lifetime = 16.0
		s.preprocess = 16.0
		s.direction = Vector3(0.18, 1.0, 0.0)
		s.spread = 14.0
		s.initial_velocity_min = 2.4
		s.initial_velocity_max = 4.2
		s.gravity = Vector3(0.55, 0.22, 0.0)
		s.scale_amount_min = 11.0
		s.scale_amount_max = 24.0
		sv.add_child(s)

static var _puff_tex: GradientTexture2D

## macchia tonda con bordo sfumato per fumo e polvere (niente quadrati)
static func _puff() -> GradientTexture2D:
	if _puff_tex == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 1.0])
		_puff_tex = GradientTexture2D.new()
		_puff_tex.gradient = g
		_puff_tex.fill = GradientTexture2D.FILL_RADIAL
		_puff_tex.fill_from = Vector2(0.5, 0.5)
		_puff_tex.fill_to = Vector2(1.0, 0.5)
		_puff_tex.width = 64
		_puff_tex.height = 64
	return _puff_tex

## fumo: sbuffi che nascono piccoli, si allargano e sfumano
func _smoke(pos: Vector3, col: Color) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.position = pos
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(0.35, 0.65))
	grow.add_point(Vector2(1.0, 1.0))
	c.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.08, 0.55, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1.15, 1.15, 1.15, 0.7), Color(1.3, 1.3, 1.3, 0)])
	c.color_ramp = fade
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	c.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = _puff()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	c.material_override = m
	c.emitting = true
	return c

func _dust(pos: Vector3, ext: Vector3, n: int, size: float, alpha: float, speed: float) -> CPUParticles3D:
	var c := _smoke(pos, Color(0.86, 0.68, 0.47, alpha))
	c.amount = n if _quality > 0 else n / 2
	c.lifetime = 24.0 / speed
	c.preprocess = 5.0
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = ext
	c.direction = Vector3(1, 0.04, 0)
	c.spread = 8.0
	c.initial_velocity_min = speed * 0.7
	c.initial_velocity_max = speed * 1.2
	c.gravity = Vector3.ZERO
	c.scale_amount_min = size * 0.6
	c.scale_amount_max = size * 1.5
	return c

## distanza percorsa sulla pedana d'uscita: parte, cammina e rallenta fino a fermarsi
func _walk_z(x: float) -> float:
	if x <= T_CLIMB + 0.3:
		return 0.1
	if x < T_WALK:
		return lerpf(0.1, 0.6, _seg(x, T_CLIMB + 0.2, T_DOOR - 0.1))
	var k := clampf((x - T_WALK) / 6.6, 0.0, 1.0)
	return 0.6 + (Z_STOP - 0.6) * (1.0 - pow(1.0 - k, 2.0)) * _seg(k, -0.25, 0.2)

## soggettiva: posizione degli occhi (risalita a spinte, passo con oscillazione, respiro)
func _eye(x: float) -> Vector3:
	var p := Vector3(0.0, EYE, _walk_z(x))
	if x < T_CLIMB:
		var k := clampf((x - 0.3) / (T_CLIMB - 0.3), 0.0, 1.0)
		var steps := k * 3.0
		var st := (floorf(steps) + _seg(steps - floorf(steps), 0.1, 0.85)) / 3.0 if k < 1.0 else 1.0      # tre pioli
		p.y = lerpf(-0.25, EYE, st)
		p.z = lerpf(-0.45, 0.1, _seg(k, 0.55, 1.0))
		p.x = sin(st * 3.0 * PI) * 0.05
		return p
	var v := clampf((_walk_z(x + 0.1) - _walk_z(x - 0.1)) / 0.2 / 1.6, 0.0, 1.0)      # quanto sta camminando
	var phase := _walk_z(x) / 0.72 * PI
	p.y += -absf(sin(phase)) * 0.055 * v + 0.025 * v + sin(x * 1.9) * 0.008
	p.x = sin(phase) * 0.028 * v
	p.y -= 0.10 * sin(clampf((_walk_z(x) - 1.7) / 1.1, 0.0, 1.0) * PI) * 0.6      # i due scalini
	return p

## direzione dello sguardo: [tempo, imbardata (gradi, 0 = +Z fuori dalla porta, positiva a sinistra), beccheggio]
const LOOK := [
	[0.0, -20.0, 48.0], [1.4, -8.0, 30.0], [2.4, -55.0, 2.0], [3.2, -30.0, -18.0], [4.0, 14.0, -14.0], [5.0, -3.0, -5.0], [5.8, 0.0, -3.0],
	[7.4, -2.0, -20.0], [9.0, -8.0, -15.0], [10.8, -38.0, 1.0], [12.4, -20.0, 11.0], [13.8, 34.0, 6.0], [14.7, 30.0, 3.0],
	[15.9, 196.0, 2.0], [17.0, 201.0, 6.0], [18.6, 188.0, -1.0], [19.8, 186.0, 0.0]]

func _look_angles(x: float) -> Vector2:
	var n := LOOK.size()
	if x >= float(LOOK[n - 1][0]):
		return Vector2(LOOK[n - 1][1], LOOK[n - 1][2])
	for i in n - 1:
		var a: Array = LOOK[i]
		var b: Array = LOOK[i + 1]
		if x <= float(b[0]):
			var k := _seg(x, a[0], b[0])
			return Vector2(lerpf(a[1], b[1], k), lerpf(a[2], b[2], k))
	return Vector2(LOOK[0][1], LOOK[0][2])

func _dir(a: Vector2) -> Vector3:
	var y := deg_to_rad(a.x)
	var p := deg_to_rad(a.y)
	return Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p))

static func _bez(a: Vector3, b: Vector3, c: Vector3, k: float) -> Vector3:
	return a.lerp(b, k).lerp(b.lerp(c, k), k)

func _hero_anim(name_: String, speed: float) -> void:
	if hero_ap == null or not hero_ap.has_animation(name_):
		return
	if _anim_now != name_:
		_anim_now = name_
		hero_ap.play(name_, 0.35)
	hero_ap.speed_scale = speed

## Rex lungo un percorso a punti: posizione, velocita' (per l'andatura vera delle zampe) e direzione
func _dog_step(delta: float, hero_p: Vector3) -> void:
	var path := [Vector3(0.1, 0.0, 0.2), Vector3(0.0, 0.0, 2.3), Vector3(1.0, 0.0, 4.4), Vector3(1.35, 0.0, 6.6)]
	var at := func(x: float) -> Vector3:
		var k := _seg(x, 15.0, 19.4) * 3.0
		var i := mini(int(k), 2)
		var f := k - float(i)
		var p0: Vector3 = path[maxi(i - 1, 0)]
		var p1: Vector3 = path[i]
		var p2: Vector3 = path[i + 1]
		var p3: Vector3 = path[mini(i + 2, 3)]
		return p1.cubic_interpolate(p2, p0, p3, f)
	dog.visible = t > 14.9
	var p: Vector3 = at.call(t)
	var v: Vector3 = ((at.call(t + 0.08) as Vector3) - (at.call(t - 0.08) as Vector3)) / 0.16
	var spd := Vector2(v.x, v.z).length()
	dog.position = p
	var face := atan2(v.x, v.z) if spd > 0.25 else 0.0
	var at_hero := atan2(hero_p.x - p.x, hero_p.z - p.z)
	face = lerp_angle(face, at_hero, _seg(t, 19.0, 20.2))
	face = lerp_angle(face, 0.35, _seg(t, 26.5, 29.0))      # poi guarda arrivare il recupero
	dog.rotation.y = face
	dog.dbg_vel = spd
	dog.velocity = Vector3(0, 0, spd)
	if delta > 0.0 and dog.visible:
		dog._animate(minf(delta, 0.05), spd > 0.2, null)

func _drone_step(delta: float, hero_p: Vector3) -> void:
	drone.visible = t > 15.4
	var out := _seg(t, 15.4, 17.4)
	var up := _seg(t, 17.0, 19.2)
	var a := Vector3(0.0, 1.55, 0.4)
	var b := Vector3(-0.15, 1.7, 3.2)
	var c := hero_p + Vector3(-1.7, 2.1, -1.7)
	var p := _bez(a, b, c, out)
	p.y += sin(t * 2.0) * 0.07 + 0.3 * up
	p.x += sin(t * 0.9) * 0.12 * up
	drone.position = p - Vector3(0, 0.0, 0)
	var head := atan2(hero_p.x - p.x, hero_p.z - p.z)
	drone.rotation = Vector3(0.0, lerp_angle(0.0, head, _seg(t, 16.4, 17.8)), 0.0)
	drone.rotation.z = -sin((t - 18.0) * 3.2) * 0.3 * clampf(1.0 - absf(t - 18.6) / 0.6, 0.0, 1.0)      # dondolio di saluto
	if drone.rig != null:
		drone.rig.position = Vector3.ZERO
		drone.rig.rotation = Vector3(0.16 * sin(out * PI), 0, 0)
	for i in drone.rotors.size():
		var rn := drone.rotors[i] as Node3D
		rn.rotation.y += delta * 85.0 * (1.0 if i % 3 == 0 else -1.0)
		var dm: StandardMaterial3D = rn.get_meta("disc")
		dm.albedo_color.a = 0.25

func _process(delta: float) -> void:
	t += delta
	if cam == null or shade == null:
		return
	var kb := exp(-(t - T_BLAST) * 1.4) if t > T_BLAST else 0.0      # Scossa e lampo del boato (decadono in circa 3 s)
	var shake := Vector3(sin(t * 47.0), sin(t * 39.0 + 1.0), sin(t * 31.0)) * 0.035 * kb * clampf((t - T_BLAST) * 8.0, 0.0, 1.0)
	flash.color.a = 0.3 * kb * clampf((t - T_BLAST) * 12.0, 0.0, 1.0)
	if t > T_BLAST and not _blast_done:
		_blast_done = true
		Sfx.play("explosion", -3.0, 0.4)
	lamp.light_energy = 0.7 + sin(t * 17.0) * 0.12 + sin(t * 5.3) * 0.1 + (0.35 if fmod(t, 3.7) < 0.12 else 0.0)
	if door != null:
		door.rotation.y = -deg_to_rad(108.0) * (0.12 * _seg(t, T_DOOR, T_DOOR + 0.4) + 0.88 * _seg(t, T_DOOR + 0.55, T_DOOR + 2.2))      # cede, poi si spalanca
	# luce: buio dentro, poi il sole entra; abbagliamento e adattamento dell'occhio
	var lit := _seg(t, T_DOOR, T_DOOR + 1.8)
	var adapt := _seg(t, T_DOOR + 1.6, T_WALK + 3.4)
	env.ambient_light_energy = lerpf(0.05, 0.82, lit)
	sun.light_energy = lerpf(0.0, 1.5, lit)
	env.tonemap_exposure = lerpf(1.0, lerpf(1.9, 0.92, adapt), lit)
	glare.color.a = 0.4 * _seg(t, T_DOOR + 0.5, T_DOOR + 1.9) * (1.0 - _seg(t, T_DOOR + 2.0, T_WALK + 3.4))
	# --- Dax
	var hz := _walk_z(t)
	var hero_p := Vector3(0.0, 0.0, hz)
	if hero != null:
		hero.position = hero_p
		var yaw := PI                                            # in terza persona guarda la miniera e la baracca
		yaw = lerp_angle(yaw, atan2(thrown_target.x - hero_p.x, thrown_target.z - hero_p.z), _seg(t, T_THROW - 1.2, T_THROW - 0.2))
		yaw = lerp_angle(yaw, atan2(-0.35, -1.0), _seg(t, 28.0, 31.0))
		hero.rotation.y = yaw
		_hero_anim("interact" if t > T_THROW - 0.25 and t < T_LAND else "idle", 1.0)
	_dog_step(delta, hero_p)
	_drone_step(delta, hero_p)
	# --- camera: soggettiva, poi scivola dietro la spalla e si alza (mai un taglio)
	var eye := _eye(t)
	var look := eye + _dir(_look_angles(t)) * 8.0
	var cp := eye
	var fov := 66.0
	if t > T_PULL:
		var k := _seg(t, T_PULL, T_PULL + 3.4)
		var stop := Vector3(0.0, EYE, Z_STOP)
		cp = _bez(eye, stop + Vector3(1.6, 0.35, 1.3), stop + Vector3(2.0, 0.45, 4.2), k)
		look = look.lerp(Vector3(-1.1, 1.35, 1.5), _seg(k, 0.0, 0.8))
		var k2 := _seg(t, T_LAND + 0.4, 33.0)
		cp = cp.lerp(Vector3(8.0, 4.6, 20.0), k2)
		look = look.lerp(Vector3(-4.0, 5.0, -6.0), k2)
		var k3 := _seg(t, 31.0, T_END)
		cp = cp.lerp(Vector3(12.0, 8.5, 27.0), k3)
		look = look.lerp(Vector3(-11.0, 5.0, -22.0), k3)
		fov = lerpf(66.0, 58.0, k)
	cam.fov = fov
	cam.position = cp + shake
	cam.look_at(look, Vector3.UP)
	if hero != null:
		hero.visible = cp.distance_to(eye) > 1.3
	# --- radio: nella mano in soggettiva, poi alla testa di Dax
	var rad_on := t > T_RADIO and t < T_THROW - 0.3 and hero != null and hero.visible      # in soggettiva non si vede la mano: la radio compare quando la camera esce
	radio.visible = rad_on
	if rad_on:
		radio.position = hero.position + hero.basis * Vector3(-0.17, 1.52, 0.17)
		radio.basis = hero.basis
		radio.scale = Vector3.ONE * 0.4
	if t > T_RADIO and t < T_RADIO + 5.6:
		sub.text = tr("MSG_FINAL_RADIO_DAX")
	elif t > T_RADIO + 5.8 and t < T_RADIO + 10.0:
		sub.text = tr("MSG_FINAL_RADIO_REPLY")
	else:
		sub.text = ""
	# --- fumogeno blu
	var gk := _seg(t, T_THROW, T_LAND)
	gren.visible = t > T_THROW and t < T_END
	var gp := hero_p + Vector3(-0.3, 1.5, -0.2)
	var land := thrown_target + Vector3(0, 0.06, 0)
	gren.position = gp.lerp(land, gk) + Vector3(0, 1.5 * sin(gk * PI), 0)
	gren.rotation.x = gk * 14.0 if gk < 1.0 else PI * 0.5
	if t >= T_LAND:
		if not blue.emitting:
			blue.position = thrown_target + Vector3(0, 0.15, 0)
			blue.emitting = true
			blue_light.position = thrown_target + Vector3(0, 0.8, 0)
		blue_light.light_energy = 1.6 + sin(t * 3.0) * 0.35
	# --- elicottero di recupero: dall'orizzonte fino a calare oltre la baracca, con il rombo delle pale che cresce
	var hk := _seg(t, T_HELI, T_END + 0.5)
	heli.visible = t > T_HELI
	var hp := _bez(Vector3(130.0, 55.0, -320.0), Vector3(-5.0, 30.0, -100.0), Vector3(3.0, 8.5, -5.0), 1.0 - pow(1.0 - hk, 1.3))
	var ahead := _bez(Vector3(130.0, 55.0, -320.0), Vector3(-5.0, 30.0, -100.0), Vector3(3.0, 8.5, -5.0), minf(1.0 - pow(1.0 - hk, 1.3) + 0.04, 1.04))
	heli.position = hp + Vector3(0, sin(t * 2.1) * 0.15, 0)
	heli.rotation = Vector3(-0.1 * (1.0 - hk), lerp_angle(atan2(ahead.x - hp.x, ahead.z - hp.z), 0.55, _seg(hk, 0.6, 1.0)), 0.0)
	heli.scale = Vector3.ONE * 2.2
	if heli_rotor != null:
		heli_rotor.rotate_object_local(Vector3.UP, 32.0 * delta)
	if heli_tail != null:
		heli_tail.rotate_object_local(Vector3.RIGHT, 40.0 * delta)
	if t > T_HELI - 2.0 and not heli_snd.playing and heli_snd.is_inside_tree():
		heli_snd.play()
	heli_snd.volume_db = lerpf(-44.0, -12.0, _seg(t, T_HELI - 2.0, T_END))
	glow.light_energy = 3.0 + sin(t * 9.0) * 0.9 + sin(t * 23.0) * 0.5 + (20.0 * exp(-(t - T_BLAST) * 1.1) if t > T_BLAST else 0.0)
	shade.color.a = 1.0 - clampf(light, 0.0, 1.0)
	skip_hint.modulate.a = 0.0 if skipped else 0.75 * _seg(t, 2.0, 3.0) * (1.0 - _seg(t, T_END - 2.0, T_END - 1.0))
