class_name Mats
extends RefCounted
## Materiali condivisi del livello (texture nostre pd_* e kit_* generate da tools/blender/pista_d/textures_d.py e tools/materials_kit.py; REMAP traduce i vecchi nomi di libreria, ora non piu' presenti nel progetto).

static var cache := {}

## Pista D: texture di terzi sostituite da texture nostre (assets/tex/pista_d, tools/blender/pista_d/textures_d.py). Prefisso vecchio -> prefisso nuovo
const REMAP := {"Ground109": "pd_ground", "Gravel023": "pd_gravel", "Rock018": "pd_rock_light", "ph_dark_rock": "pd_dark_rock", "Rock030": "pd_rock_dark",
	"ph_cliff_side": "pd_cliff", "Bricks084": "pd_bricks", "Rust005": "pd_rust", "Metal034": "pd_metal"}

static func tex(n: String) -> Texture2D:
	for k in REMAP:
		if n.begins_with(k + "_"):
			n = "pista_d/" + REMAP[k] + n.substr(k.length())
			break
	var p := "res://assets/tex/%s.jpg" % n
	if not ResourceLoader.exists(p):
		p = "res://assets/tex/%s.png" % n
	return load(p) as Texture2D

static func _shader(path: String) -> Shader:
	return load(path) as Shader

static func rock_wall() -> ShaderMaterial:
	if cache.has("rock_wall"):
		return cache["rock_wall"]
	var m := ShaderMaterial.new()
	m.shader = _shader("res://shaders/rock_strata.gdshader")
	m.set_shader_parameter("alb_a", tex("ph_dark_rock_Color"))      # nome storico, la texture e' la nostra pd_dark_rock (REMAP): dettaglio tinto in shader a strati ocra
	m.set_shader_parameter("nor_a", tex("ph_dark_rock_NormalGL"))
	m.set_shader_parameter("rou_a", tex("ph_dark_rock_Roughness"))
	m.set_shader_parameter("alb_b", tex("Rock018_Color"))
	m.set_shader_parameter("nor_b", tex("Rock018_NormalGL"))
	m.set_shader_parameter("scale_a", 0.45)
	m.set_shader_parameter("scale_b", 0.4)
	m.set_shader_parameter("normal_depth", 1.2)
	cache["rock_wall"] = m
	return m

static func floor_mat() -> ShaderMaterial:
	if cache.has("floor"):
		return cache["floor"]
	var m := ShaderMaterial.new()
	m.shader = _shader("res://shaders/rock_blend.gdshader")
	m.set_shader_parameter("alb_a", tex("Ground109_Color"))
	m.set_shader_parameter("nor_a", tex("Ground109_NormalGL"))
	m.set_shader_parameter("rou_a", tex("Ground109_Roughness"))
	m.set_shader_parameter("alb_b", tex("Gravel023_Color"))
	m.set_shader_parameter("nor_b", tex("Gravel023_NormalGL"))
	m.set_shader_parameter("rou_b", tex("Gravel023_Roughness"))
	m.set_shader_parameter("tint_a", Vector3(0.7, 0.64, 0.58))
	m.set_shader_parameter("tint_b", Vector3(0.78, 0.74, 0.7))
	m.set_shader_parameter("scale_a", 0.5)
	m.set_shader_parameter("scale_b", 0.7)
	m.set_shader_parameter("normal_depth", 1.4)
	m.set_shader_parameter("wet_darken", 0.5)
	cache["floor"] = m
	return m

static func shaft_floor() -> ShaderMaterial:
	return floor_mat()

static func wood() -> StandardMaterial3D:
	if cache.has("wood"):
		return cache["wood"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex("kit_wood_Color")
	m.albedo_color = Color(0.9, 0.84, 0.76)       # legno vecchio, grigio e scurito dall'umidita'
	m.normal_enabled = true
	m.normal_texture = tex("kit_wood_NormalGL")
	m.normal_scale = 1.3
	m.roughness_texture = tex("kit_wood_Roughness")
	m.vertex_color_use_as_albedo = true
	m.uv1_scale = Vector3(0.7, 0.45, 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	cache["wood"] = m
	return m

static func _pbr(name: String, uv: float, metal: bool, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(name + "_Color")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = tex(name + "_NormalGL")
	m.roughness_texture = tex(name + "_Roughness")
	if metal:
		m.metallic_texture = tex(name + "_Metalness")
		m.metallic = 1.0
	m.vertex_color_use_as_albedo = true
	m.uv1_scale = Vector3(uv, uv, 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

## Texture nostre (nomi storici, REMAP): lamiera verniciata e scrostata (pannelli grigi), cemento ruvido (cemento spruzzato)
static func ph(key: String, name: String, tint: Color, metal := 0.0) -> StandardMaterial3D:
	if not cache.has(key):
		var m := _pbr(name, 1.0, false, tint)
		m.metallic = metal
		cache[key] = m
	return cache[key]

static func rust() -> StandardMaterial3D:
	if not cache.has("rust"):
		var m := _pbr("Rust005", 1.0, true, Color(0.75, 0.66, 0.6))
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		cache["rust"] = m
	return cache["rust"]

static func metal() -> StandardMaterial3D:
	if not cache.has("metal"):
		var mm := _pbr("Metal034", 1.0, true, Color(0.95, 0.97, 1.0))
		mm.metallic = 0.18
		mm.roughness = 0.62
		cache["metal"] = mm
	return cache["metal"]

static func plain(c: Color, rough := 0.7, metal_v := 0.0) -> StandardMaterial3D:
	var k := "plain_%s_%s_%s" % [c.to_html(), rough, metal_v]
	if not cache.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal_v
		cache[k] = m
	return cache[k]

static func emissive(c: Color, energy := 2.0) -> StandardMaterial3D:
	var k := "emi_%s_%s" % [c.to_html(), energy]
	if not cache.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = energy
		cache[k] = m
	return cache[k]

static func puddle() -> StandardMaterial3D:
	if not cache.has("puddle"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.1, 0.09, 0.08)
		m.roughness = 0.04
		m.metallic_specular = 1.0
		cache["puddle"] = m
	return cache["puddle"]

static func glow(c: Color) -> ShaderMaterial:
	var k := "glow_%s" % c.to_html()
	if not cache.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/glow.gdshader")
		m.set_shader_parameter("col", c)
		cache[k] = m
	return cache[k]

static func cone_shader() -> ShaderMaterial:
	if not cache.has("cone"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/torch_cone.gdshader")
		cache["cone"] = m
	return cache["cone"]
