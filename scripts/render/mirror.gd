class_name Mirror
extends Node3D
## Specchio planare con riflesso vero (lato tecnico, pista F). Nodo riutilizzabile.
## Uso: var m := Mirror.make(Vector2(1.0, 1.8)); parent.add_child(m); m.global_transform = ...  La FACCIA riflettente guarda +Z locale del nodo, il centro e' l'origine.
## SubViewport con camera speculare off-axis (frustum): stessa scena del mondo (torcia, Rex, luci), quindi il bunker buio resta buio.
## Attivo solo se vicino (max_dist), davanti allo specchio e dentro l'inquadratura; UN solo specchio per volta (il piu' vicino).
## Qualita' (RenderFx.current): Alta = 512 px ogni frame; Media = 256 px ogni 3 frame; Bassa = 256 px (lato lungo al piu' 384) ogni 4 frame e vista corta (LOW_FAR).
## Il riflesso c'e' a OGNI livello: in Automatica il telefono scende a Bassa sotto i 27 fps e uno specchio nero sembrava rotto.
## Eroe in prima persona: se il suo corpo e' nascosto alla camera principale, metterlo sul livello visivo HERO_LAYER (20): lo vede solo lo specchio.
const MIRROR_LAYER := 19            # bit 1<<18: il quadro dello specchio, escluso dalla camera speculare
const HERO_LAYER := 20              # bit 1<<19: corpo eroe solo per il riflesso (lo imposta il dev dell'eroe)
const LOW_FAR := 14.0               # Bassa: metri visti oltre il vetro (basta per la stanza, meno oggetti da ridisegnare)
@export var size := Vector2(1.0, 1.8)
@export var max_dist := 7.0

static var _cand: Mirror = null      # candidato di questo frame
static var _cand_d := 1e9
static var _winner: Mirror = null    # vincitore del frame precedente
static var _frame := -1

var quad: MeshInstance3D
var vp: SubViewport
var cam: Camera3D
var mat: ShaderMaterial
var dark: StandardMaterial3D
var tick := 0

static func make(sz: Vector2, dist := 7.0) -> Mirror:
	var m := Mirror.new()
	m.size = sz
	m.max_dist = dist
	return m

func _ready() -> void:
	add_to_group("mirror")      # HeroRig si accende solo con uno specchio entro 9 m
	var qm := QuadMesh.new()
	qm.size = size
	quad = MeshInstance3D.new()
	quad.mesh = qm
	quad.layers = 1 << (MIRROR_LAYER - 1)
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(quad)
	dark = StandardMaterial3D.new()
	dark.albedo_color = Color(0.02, 0.025, 0.03)
	dark.metallic = 0.9
	dark.roughness = 0.08
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, cull_back;\nuniform sampler2D tex : source_color, filter_linear;\nuniform vec3 tint = vec3(0.92, 0.95, 0.95);\nvoid fragment(){ vec2 uv = vec2(1.0 - UV.x, UV.y); ALBEDO = texture(tex, uv).rgb * tint; }"
	mat = ShaderMaterial.new()
	mat.shader = sh
	quad.material_override = dark
	vp = SubViewport.new()
	vp.size = Vector2i(16, 16)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.transparent_bg = false
	vp.audio_listener_enable_3d = false
	vp.handle_input_locally = false
	add_child(vp)
	cam = Camera3D.new()
	cam.cull_mask = 0xFFFFF & ~(1 << (MIRROR_LAYER - 1)) & ~(1 << 1)      # esclude il quadro specchio e il layer 2 (armi in prima persona)
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	vp.add_child(cam)

func _process(_delta: float) -> void:
	var fr := Engine.get_process_frames()
	if fr != _frame:           # nuovo frame: il candidato diventa vincitore
		_frame = fr
		_winner = _cand
		_cand = null
		_cand_d = 1e9
	var main_cam := get_viewport().get_camera_3d()
	var tier := RenderFx.current
	if main_cam == null:
		_off()
		return
	var local := global_transform.affine_inverse() * main_cam.global_position
	var d := local.length()
	var near := local.z > 0.05 and d < max_dist and absf(local.x) < size.x * 4.0 + d and _in_view(main_cam)
	if near:
		if d < _cand_d:
			_cand = self
			_cand_d = d
	if not near or _winner != self:
		_off()
		return
	var res := 512 if tier >= 2 else 256
	var cap := 384 if tier <= 0 else 1024
	var vsz := Vector2i(res, maxi(16, int(round(res * size.y / size.x))))
	if vsz.y > cap:
		vsz = Vector2i(int(cap * size.x / size.y), cap)
	if vp.size != vsz:
		vp.size = vsz
		tick = -1      # texture nuova: va disegnata subito
	if mat.get_shader_parameter("tex") == null:
		mat.set_shader_parameter("tex", vp.get_texture())
	if quad.material_override != mat:      # appena riacceso: ridisegna subito (in MEDIA si vedrebbe per 2 frame l'immagine vecchia)
		quad.material_override = mat
		tick = -1
		_flat_environment()
	# camera speculare: posizione riflessa dietro il piano, asse perpendicolare allo specchio, frustum che passa per i bordi dello specchio
	var gx := global_transform
	var cb := gx.basis.rotated(gx.basis.y.normalized(), PI)
	var cpos := gx * Vector3(local.x, local.y, -local.z)
	cam.global_transform = Transform3D(cb, cpos)
	cam.fov = main_cam.fov
	var far := minf(main_cam.far, local.z + LOW_FAR) if tier <= 0 else main_cam.far
	cam.far = far
	cam.near = local.z
	cam.set_frustum(size.y, Vector2(local.x * 1.0, -local.y), local.z, far)
	tick += 1
	var every := 1 if tier >= 2 else (3 if tier == 1 else 4)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE if tick % every == 0 else SubViewport.UPDATE_DISABLED

## almeno un punto del vetro (griglia 5 x 3) dentro l'inquadratura: lo specchio largo visto di lato ha il centro fuori campo
func _in_view(main_cam: Camera3D) -> bool:
	for ix in 5:
		for iy in 3:
			var p := Vector3((float(ix) / 4.0 - 0.5) * size.x, (float(iy) / 2.0 - 0.5) * size.y, 0.0)
			if main_cam.is_position_in_frustum(global_transform * p):
				return true
	return false

## la vista principale applica gia' tonemap, esposizione, glow e correzione colore a tutto il quadro, riflesso compreso:
## la camera speculare non deve applicarli una seconda volta (il riflesso usciva lattiginoso e bruciato)
func _flat_environment() -> void:
	var src := get_world_3d().environment
	if src == null or OS.has_environment("DAX_MIRRORRAW"):      # (la variabile serve solo al confronto prima/dopo)
		cam.environment = null
		return
	var env := src.duplicate() as Environment
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	env.adjustment_enabled = false
	cam.environment = env

## specchio non attivo: vetro scuro (altrimenti resta l'ultima immagine, ferma, anche con l'eroe dentro)
func _off() -> void:
	if vp != null:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if quad != null and quad.material_override != dark:
		quad.material_override = dark
