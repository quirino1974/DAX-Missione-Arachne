extends RefCounted
## Paesaggio dell'uscita della base (rifatto): altopiano arido a dune, pista battuta dalla baracca, affioramenti di roccia
## stratificata, sassi, cespugli secchi ed erba mossi dal vento, mesa e due file di creste lontane nella foschia, cielo con nuvole e sole.
## Modelli nostri di tools/blender/exit_landscape.py (assets/models/props/exit_*.glb); terreno, creste, cielo e grana della sabbia generati in codice.
## Uso: ExitLand.sky() per il cielo, ExitLand.build(sv, rng, mine_pos, qualita 0..2). Leggero: istanze in MultiMesh, pochi materiali.

const SIZE := 560.0          # lato del terreno (m)
const CELL := 4.0
const FLAT_PATH_X := 7.0     # corsia piatta davanti alla baracca (x in -7..7, z -4..45)

static var _noise: FastNoiseLite
static var _noise2: FastNoiseLite
static var _cache := {}

static func _ensure() -> void:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 1992
		_noise.frequency = 0.012
		_noise.fractal_octaves = 4
		_noise2 = FastNoiseLite.new()
		_noise2.seed = 77
		_noise2.frequency = 0.09

static func _sm(a: float, b: float, x: float) -> float:
	var k := clampf((x - a) / (b - a), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)

## quota del terreno: dune dolci, un greto asciutto, piatto vicino alla baracca, al sentiero e alla miniera
static func height(x: float, z: float, mine: Vector3) -> float:
	_ensure()
	var h := _noise.get_noise_2d(x, z) * 5.5 + _noise2.get_noise_2d(x, z) * 0.35
	h += maxf(0.0, _noise.get_noise_2d(x * 0.35 + 100.0, z * 0.35)) * 6.0          # rilievi piu' larghi e alti, lontano
	var near_hut := _sm(9.0, 26.0, Vector2(x, z).length())
	var lane := _sm(FLAT_PATH_X, FLAT_PATH_X + 14.0, absf(x)) if z > -4.0 and z < 46.0 else 1.0
	var near_mine := _sm(45.0, 95.0, Vector2(x - mine.x, z - mine.z).length())
	var wash := 1.0 - 0.5 * exp(-pow((x * 0.8 + z * 0.6 - 30.0) / 9.0, 2.0))          # greto: leggero avvallamento diagonale
	return h * minf(near_hut, minf(lane, near_mine)) * wash - 0.1

static func _glb_mesh(path: String) -> Mesh:
	if not ResourceLoader.exists(path):
		return null
	var n: Node = (load(path) as PackedScene).instantiate()
	var out: Mesh = null
	for c in n.find_children("*", "MeshInstance3D", true, false):
		out = (c as MeshInstance3D).mesh
		break
	n.free()
	return out

static func _multi(parent: Node, mesh: Mesh, xfs: Array, vis_end := 0.0, shadow := false, mat: Material = null) -> void:
	if mesh == null or xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## immagine di rumore ripetibile (una volta per esecuzione)
static func _noise_img(seed_: int, freq: float, octaves: int, size := 256) -> Image:
	var f := FastNoiseLite.new()
	f.seed = seed_
	f.frequency = freq
	f.fractal_octaves = octaves
	return f.get_seamless_image(size, size)

## cielo: gradiente, nuvole a strati e disco del sole (la direzione viene dalla prima luce direzionale). Fermo: nessun ricalcolo per fotogramma.
static func sky() -> Sky:
	if not _cache.has("sky"):
		var sh := Shader.new()
		sh.code = """shader_type sky;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 col = mix(vec3(0.80, 0.66, 0.52), vec3(0.42, 0.55, 0.74), smoothstep(0.0, 0.16, up));
	col = mix(col, vec3(0.13, 0.27, 0.55), smoothstep(0.12, 0.75, up));
	float sd = 0.0;
	if (LIGHT0_ENABLED) {
		sd = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		col += vec3(0.55, 0.32, 0.12) * pow(sd, 6.0) * (1.0 - up);
		col += vec3(1.0, 0.78, 0.45) * pow(sd, 90.0) * 0.55;
		col = mix(col, vec3(1.6, 1.45, 1.15), smoothstep(0.99955, 0.99985, sd));
	}
	if (EYEDIR.y > 0.0) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.12);
		float a = texture(clouds, p * 0.11).r;
		float b = texture(clouds, p * 0.37 + vec2(0.31, 0.17)).r;
		float streak = texture(clouds, vec2(p.x * 0.05, p.y * 0.22) + vec2(0.6, 0.2)).r;
		float d = smoothstep(0.50, 0.78, a * 0.70 + b * 0.38) + smoothstep(0.52, 0.85, streak) * 0.45;
		d = clamp(d, 0.0, 1.0) * smoothstep(0.015, 0.16, up);
		float shade = smoothstep(0.55, 0.85, b);
		vec3 cc = mix(vec3(1.05, 0.90, 0.76), vec3(0.62, 0.56, 0.62), shade * 0.7) + vec3(0.7, 0.42, 0.18) * pow(sd, 8.0);
		col = mix(col, cc, d * 0.92);
	}
	COLOR = col;
}
"""
		var m := ShaderMaterial.new()
		m.shader = sh
		var img := _noise_img(5, 0.014, 5, 512)
		img.generate_mipmaps()
		m.set_shader_parameter("clouds", ImageTexture.create_from_image(img))
		var s := Sky.new()
		s.sky_material = m
		s.radiance_size = Sky.RADIANCE_SIZE_64
		_cache["sky"] = s
	return _cache["sky"]

## grana della sabbia e del ghiaino: colore (chiaro, moltiplica il colore dei vertici) e rilievo a increspature
static func _ground_material() -> StandardMaterial3D:
	if not _cache.has("ground"):
		var a := _noise_img(3, 0.02, 4)
		var b := _noise_img(9, 0.16, 2)
		var n := a.get_width()
		var col := Image.create(n, n, false, Image.FORMAT_RGB8)
		var hgt := Image.create(n, n, false, Image.FORMAT_RF)
		var r := RandomNumberGenerator.new()
		r.seed = 21
		for y in n:
			for x in n:
				var va := a.get_pixel(x, y).r
				var vb := b.get_pixel(x, y).r
				var v := 0.91 + (va - 0.5) * 0.34 + (vb - 0.5) * 0.18
				col.set_pixel(x, y, Color(v, v * 0.985, v * 0.96))
				var rip := sin((float(x) / n * 14.0 + va * 3.0) * TAU) * 0.5 + 0.5       # increspature del vento
				hgt.set_pixel(x, y, Color(rip * 0.35 + vb * 0.65, 0, 0))
		for k in 900:      # sassolini
			var px := r.randi() % n
			var py := r.randi() % n
			var v2 := r.randf_range(0.66, 1.08)
			var rad := 1 + int(r.randf() < 0.18)
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1):
					if dx * dx + dy * dy <= rad * rad:
						col.set_pixel((px + dx + n) % n, (py + dy + n) % n, Color(v2, v2 * 0.96, v2 * 0.90))
						hgt.set_pixel((px + dx + n) % n, (py + dy + n) % n, Color(1.0 - 0.18 * (dx * dx + dy * dy), 0, 0))
		col.generate_mipmaps()
		hgt.bump_map_to_normal_map(2.6)
		hgt.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = ImageTexture.create_from_image(col)
		m.normal_enabled = true
		m.normal_texture = ImageTexture.create_from_image(hgt)
		m.roughness = 1.0
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_cache["ground"] = m
	return _cache["ground"]

## roccia: colore dei vertici per grana e strati orizzontali (proiezione dal mondo, senza UV) e rilievo, cosi' le facce grandi non restano lisce
static func rock_material() -> StandardMaterial3D:
	if not _cache.has("rock"):
		var a := _noise_img(13, 0.03, 5)
		var b := _noise_img(17, 0.012, 3)
		var n := a.get_width()
		var col := Image.create(n, n, false, Image.FORMAT_RGB8)
		for y in n:
			for x in n:
				var va := a.get_pixel(x, y).r
				var warp := (b.get_pixel(x, y).r - 0.5) * 2.2
				var s := sin((float(y) / n * 7.0 + warp) * TAU) * 0.5 + sin((float(y) / n * 17.0 + warp * 1.7) * TAU) * 0.3       # strati
				var v := 0.84 + (va - 0.5) * 0.75 + s * 0.13
				col.set_pixel(x, y, Color(v, v * 0.95, v * 0.90))
		col.generate_mipmaps()
		var hgt := _noise_img(29, 0.035, 5)
		hgt.convert(Image.FORMAT_RF)
		hgt.bump_map_to_normal_map(14.0)
		hgt.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color(0.86, 0.76, 0.70)
		m.albedo_texture = ImageTexture.create_from_image(col)
		m.normal_enabled = true
		m.normal_texture = ImageTexture.create_from_image(hgt)
		m.roughness = 1.0
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.16
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_cache["rock"] = m
	return _cache["rock"]

## sassolino: pochi triangoli (se ne disegnano centinaia)
static func _pebble_mesh() -> Mesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 1.3
	s.radial_segments = 5
	s.rings = 2
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.46, 0.34, 0.24)
	m.roughness = 1.0
	s.material = m
	return s

## cespugli ed erba: colori dei vertici e oscillazione al vento (piu' forte in cima, fase diversa da pianta a pianta, raffiche)
static func _wind_material(amp: float) -> ShaderMaterial:
	var key := "wind%.3f" % amp
	if not _cache.has(key):
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float amp = 0.1;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float gust = 0.6 + 0.4 * sin(TIME * 0.7 + o.x * 0.11 + o.z * 0.07);
	float k = VERTEX.y * VERTEX.y * amp * gust;
	VERTEX.x += k * (0.55 + sin(TIME * 2.6 + o.x * 1.7 + o.z * 0.9 + VERTEX.y * 2.0));
	VERTEX.z += k * 0.35 * sin(TIME * 3.3 + o.z * 1.3);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
}
"""
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("amp", amp)
		_cache[key] = m
	return _cache[key]

## quanto il punto sta sulla pista battuta che parte dalla porta (0..1)
static func _track(x: float, z: float) -> float:
	if z < 1.5:
		return 0.0
	var cx := sin(z * 0.075) * 2.2 * _sm(6.0, 20.0, z)
	var d := absf(x - cx)
	var ruts := exp(-pow((d - 0.75) / 0.28, 2.0))
	return clampf((1.0 - _sm(0.7, 1.9, d)) * 0.55 + ruts * 0.6, 0.0, 1.0) * (1.0 - _sm(70.0, 130.0, z))

static func _terrain(sv: Node, mine: Vector3) -> void:
	var n := int(SIZE / CELL) + 1
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	verts.resize(n * n)
	cols.resize(n * n)
	uvs.resize(n * n)
	# righe e colonne piu' fitte vicino alla baracca (la pista e i solchi si leggono), rade lontano
	var coord := PackedFloat32Array()
	coord.resize(n)
	for i in n:
		var u := float(i) / float(n - 1) * 2.0 - 1.0
		coord[i] = SIZE * 0.5 * (0.22 * u + 0.78 * u * u * u)
	for j in n:
		for i in n:
			var x := coord[i]
			var z := coord[j]
			var h := height(x, z, mine)
			verts[j * n + i] = Vector3(x, h, z)
			uvs[j * n + i] = Vector2(x, z) * 0.23
			var t := _noise2.get_noise_2d(x * 0.4, z * 0.4) * 0.5 + 0.5
			var base := Color(0.66, 0.49, 0.31).lerp(Color(0.52, 0.31, 0.20), clampf(h / 6.0, 0.0, 1.0))
			base = base.lerp(Color(0.77, 0.64, 0.45), _sm(0.2, -0.6, h) * 0.7)
			base = base.lerp(Color(0.48, 0.36, 0.25), _sm(0.05, 0.4, _noise2.get_noise_2d(x * 0.9 + 40.0, z * 0.9)) * 0.55)      # chiazze di ghiaia
			base = base.lerp(Color(0.80, 0.66, 0.47), _track(x, z) * 0.75)
			cols[j * n + i] = base * (0.88 + 0.24 * t)
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			idx.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new()
	st.create_from(am, 0)
	st.generate_normals()
	st.generate_tangents()
	var tm := st.commit()
	tm.surface_set_material(0, _ground_material())
	var ground := MeshInstance3D.new()
	ground.mesh = tm
	sv.add_child(ground)

## creste lontane: anello di quinte frastagliate, colore gia' sfumato nella foschia (senza luci ne' nebbia: costo quasi nullo)
static func _ridge(sv: Node, radius: float, h_min: float, h_max: float, seed_: int, low: Color, high: Color) -> void:
	var f := FastNoiseLite.new()
	f.seed = seed_
	f.frequency = 1.0
	f.fractal_octaves = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 220
	var pts: Array = []
	for i in steps + 1:
		var a := TAU * float(i) / float(steps)
		var v := f.get_noise_2d(cos(a) * 3.4, sin(a) * 3.4) * 0.5 + 0.5
		var h := lerpf(h_min, h_max, _sm(0.28, 0.72, v))
		h = lerpf(h, roundf(h / 14.0) * 14.0, 0.45)                              # terrazzi: cime piatte
		var r := radius + f.get_noise_2d(a * 9.0, 4.0) * 30.0
		var dir := Vector3(cos(a), 0, sin(a))
		pts.append([dir * r + Vector3(0, -8, 0), dir * (r + 12.0) + Vector3(0, h * 0.55, 0), dir * (r + 30.0) + Vector3(0, h, 0)])
	for i in steps:
		var p: Array = pts[i]
		var q: Array = pts[i + 1]
		var tone := 0.97 + 0.06 * (f.get_noise_2d(float(i) * 0.19, 9.0) + 0.5)
		for band in 2:
			var c0 := low.lerp(high, float(band) * 0.5) * tone
			var c1 := low.lerp(high, float(band + 1) * 0.5) * tone
			for v in [[p[band], c0], [q[band], c0], [p[band + 1], c1], [q[band], c0], [q[band + 1], c1], [p[band + 1], c1]]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sv.add_child(mi)

static func _rock_xf(p: Vector3, yaw: float, s: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(s), p)

static func build(sv: Node, rng: RandomNumberGenerator, mine: Vector3, quality := 2) -> void:
	_ensure()
	_terrain(sv, mine)
	# ---- rocce stratificate (tre forme), cespugli secchi (due), ciuffi d'erba, sassi
	var rocks := [_glb_mesh("res://assets/models/props/exit_rock_a.glb"), _glb_mesh("res://assets/models/props/exit_rock_b.glb"), _glb_mesh("res://assets/models/props/exit_rock_c.glb")]
	var rx := [[], [], []]
	var cliffs := []       # rocce in vista e affioramenti: il modello dettagliato
	var shrubs := [_glb_mesh("res://assets/models/props/exit_shrub_a.glb"), _glb_mesh("res://assets/models/props/exit_shrub_b.glb")]
	var sx := [[], []]
	var gx := []
	var pebbles := []
	var tries := 0
	var dens: float = [0.5, 0.75, 1.0][clampi(quality, 0, 2)]
	while tries < 6000 and (rx[0].size() + rx[1].size() + rx[2].size() < 60 or sx[0].size() + sx[1].size() < int(45 * dens) or gx.size() < int(320 * dens)):
		tries += 1
		var p := Vector2(rng.randf_range(-130.0, 130.0), rng.randf_range(-150.0, 120.0))
		if p.length() < 8.0 or (absf(p.x) < 5.0 and p.y > -2.0 and p.y < 46.0):
			continue                                    # non sul sentiero dell'eroe ne' dentro la baracca
		if Vector2(p.x - mine.x, p.y - mine.z).length() < 40.0:
			continue
		var y := height(p.x, p.y, mine)
		var yaw := rng.randf() * TAU
		var kind := rng.randi() % 3
		var roll := rng.randf()
		if roll < 0.20 and rx[0].size() + rx[1].size() + rx[2].size() < 60:
			var s := rng.randf_range(0.4, 1.7) * (1.0 + 0.9 * _sm(40.0, 120.0, p.length()))      # le rocce lontane sono piu' grandi
			var near := p.length() < 70.0
			(cliffs if near else rx[kind] as Array).append(_rock_xf(Vector3(p.x, y - 0.12 * s, p.y), yaw, Vector3(s * rng.randf_range(0.8, 1.3), s * rng.randf_range(0.6, 1.1), s * rng.randf_range(0.8, 1.3))))
		elif roll < 0.5 and sx[0].size() + sx[1].size() < int(45 * dens):
			var s2 := rng.randf_range(0.6, 1.6)
			(sx[rng.randi() % 2] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s2), Vector3(p.x, y - 0.03, p.y)))
		elif gx.size() < int(320 * dens):
			for c in 3:                                    # a ciuffi, non sparsi uno per uno
				var o := Vector2(p.x + rng.randf_range(-0.7, 0.7), p.y + rng.randf_range(-0.7, 0.7))
				gx.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.5)), Vector3(o.x, height(o.x, o.y, mine) - 0.02, o.y)))
	# vicino alla baracca e lungo la pista: erba bassa, cespugli e sassi per dare scala
	var placed := 0
	for k in 700:
		var q := Vector2(rng.randf_range(-13.0, 13.0), rng.randf_range(-7.0, 42.0))
		if q.length() < 3.2 or _track(q.x, q.y) > 0.25 or (absf(q.x) < 1.8 and q.y > 0.0 and q.y < 14.0):
			continue
		var yq := height(q.x, q.y, mine)
		if placed < int(70 * dens):
			gx.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 1.1)), Vector3(q.x, yq - 0.02, q.y)))
			placed += 1
			if placed % 9 == 0 and absf(q.x) > 4.5:
				(sx[rng.randi() % 2] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.0)), Vector3(q.x, yq - 0.03, q.y)))
	for k in int(900 * dens):
		var q2 := Vector2(rng.randf_range(-11.0, 11.0), rng.randf_range(-5.0, 30.0))
		if Vector2(q2.x, q2.y).length() < 2.6:
			continue
		var s5 := rng.randf_range(0.012, 0.05) * (2.2 if rng.randf() < 0.04 else 1.0)
		pebbles.append(_rock_xf(Vector3(q2.x, height(q2.x, q2.y, mine) + s5 * 0.1, q2.y), rng.randf() * TAU, Vector3(s5 * rng.randf_range(0.8, 1.5), s5, s5 * rng.randf_range(0.8, 1.5))))
	# affioramenti attorno alla baracca: il tombino sta ai piedi di un costone di roccia (lasciata libera la vista verso la porta e verso la miniera)
	for r in [[-9.5, -4.5, 2.3, 2.6], [-12.5, 0.5, 1.7, 1.6], [-18.0, -10.0, 3.0, 3.6], [-15.0, -3.0, 2.6, 2.2], [9.0, -5.0, 1.9, 2.4], [11.5, -9.5, 2.8, 3.2], [13.0, -1.0, 1.5, 1.3], [8.0, -12.0, 1.4, 1.7],
			[-15.0, 21.0, 1.2, 1.1], [10.5, 14.0, 1.2, 1.1], [-12.0, 29.0, 1.6, 1.9], [14.0, 33.0, 2.0, 2.0]]:
		cliffs.append(_rock_xf(Vector3(r[0], height(r[0], r[1], mine) - 0.35, r[1]), rng.randf() * TAU, Vector3(r[2], r[3], r[2] * rng.randf_range(0.8, 1.2))))
	var rm := rock_material()
	for i in 3:
		_multi(sv, rocks[i], rx[i], 0.0, quality > 0, rm)
	_multi(sv, _glb_mesh("res://assets/models/props/exit_cliff.glb"), cliffs, 0.0, quality > 0, rm)
	_multi(sv, _pebble_mesh(), pebbles)
	for i in 2:
		_multi(sv, shrubs[i], sx[i], 170.0, false, _wind_material(0.07))
	_multi(sv, _glb_mesh("res://assets/models/props/exit_grass.glb"), gx, 95.0, false, _wind_material(0.45))
	# ---- mesa e altopiani a media distanza
	var mesas := [_glb_mesh("res://assets/models/props/exit_mesa_a.glb"), _glb_mesh("res://assets/models/props/exit_mesa_b.glb")]
	var mx := [[], []]
	for i in 9:
		var a := TAU * float(i) / 9.0 + rng.randf() * 0.3
		var d := rng.randf_range(290.0, 390.0)
		var pos := Vector3(cos(a) * d, -2.0, sin(a) * d)
		if pos.distance_to(mine) < 190.0:
			pos = pos.normalized() * 430.0
		var yawm := atan2(-pos.x, -pos.z)          # il versante in scarpata (y negativo nel file) guarda il centro
		var s4 := rng.randf_range(0.8, 1.5)
		(mx[i % 2] as Array).append(Transform3D(Basis(Vector3.UP, yawm + PI) * Basis.from_scale(Vector3(s4, rng.randf_range(0.7, 1.3), s4)), pos))
	for i in 2:
		_multi(sv, mesas[i], mx[i])
	_ridge(sv, 520.0, 18.0, 75.0, 31, Color(0.64, 0.47, 0.36), Color(0.45, 0.33, 0.36))
	_ridge(sv, 720.0, 50.0, 165.0, 58, Color(0.68, 0.55, 0.48), Color(0.43, 0.44, 0.60))
