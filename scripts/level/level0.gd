class_name Level0
extends Node3D
## Livello 0: il piazzale fuori dalla miniera, sulla collina di calcare di una regione senza nome. Pomeriggio limpido, luce dura e calda.
## Il giocatore parte sul piazzale e, entrando nel portale, passa alla discesa (livello 1). Campo dei soccorritori con attrezzatura moderna, senza persone.

signal enter_mine

const HALF := 97.5        # mezza estensione del terreno (griglia di 1.5 m, vertici su -97.5 + 1.5 i)
const CELL := 1.5
const CLIFF_Z0 := -28.5   # piede della parete di roccia
const CLIFF_Z1 := -30.0   # sommità della parete
const CLIFF_H := 9.0
const FACE_H := 4.6      # altezza del fronte di roccia attorno all'imbocco
const HOLE_X := 3.0       # semi-larghezza del varco della parete (celle intere)

var player: Node3D
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var noise2 := FastNoiseLite.new()
var terrain_body: StaticBody3D
var mine_trigger: Area3D
var entered := false
var hinted := false
var camp_hint_t := 2.0
var start_point := Vector3(0, 0.15, 22.0)
var solids: Array = []
var barrier_open := false
var barrier_opening := false
var barrier_pivot: Node3D
var barrier_body: StaticBody3D
var barrier_pos := Vector3.ZERO

func _ready() -> void:
	rng.seed = 11
	noise.seed = 5
	noise.frequency = 0.045
	noise2.seed = 9
	noise2.frequency = 0.35
	_environment()
	_terrain()
	_portal()
	_rails_and_cart()
	_shed()
	_fence()
	_cistern_and_walls()
	_vegetation()
	_camp()
	_pickups()
	var merged := Gear.merge_static(self, 40.0)
	print("DAXMERGE mesh unificati ", merged)
	Gear.cull_small(self, 60.0)
	if GameState.flags.has("nohist"):
		var h := {}
		for n in find_children("*", "MeshInstance3D", true, false):
			var k := String((n as Node).name).rstrip("0123456789@")
			if k == "@MeshInstance3D" or k == "MeshInstance3D":
				k = "par:" + String(n.get_parent().name).rstrip("0123456789@") + "/" + str((n as MeshInstance3D).mesh.get_class()) + "/" + str((n as MeshInstance3D).mesh.get_surface_count())
			h[k] = int(h.get(k, 0)) + 1
		print("DAXHIST ", h)

# ------------------------------------------------------------------ cielo e luce
## colorazione a due toni: ombre verde-petrolio, luci arancio sodio (LUT 1D sulla luminanza)
static func grade_lut(shadow: Color, light: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, shadow)
	g.set_color(1, light)
	g.add_point(0.5, Color(0.5, 0.5, 0.5).lerp(shadow.lerp(light, 0.5), 0.35))
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

func _environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.38, 0.72)
	sky_mat.sky_horizon_color = Color(0.78, 0.8, 0.8)
	sky_mat.ground_horizon_color = Color(0.72, 0.66, 0.58)
	sky_mat.ground_bottom_color = Color(0.45, 0.38, 0.3)
	sky_mat.sky_curve = 0.16
	sky_mat.sun_angle_max = 20.0
	sky_mat.sun_curve = 0.1
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.74, 0.66)
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.4
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.18
	env.adjustment_saturation = 0.82
	env.adjustment_color_correction = grade_lut(Color(0.03, 0.05, 0.07), Color(1.0, 0.95, 0.86))
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sole"
	sun.rotation_degrees = Vector3(-27.0, -38.0, 0.0)
	sun.light_color = Color(1.0, 0.88, 0.7)
	sun.light_energy = 2.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 55.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	add_child(sun)

# ------------------------------------------------------------------ terreno
func height(x: float, z: float) -> float:
	var h := 0.0
	# piazzale quasi piatto con lievi ondulazioni
	var plaza := smoothstep(26.0, 48.0, Vector2(x * 0.7, z - 4.0).length())
	h += noise.get_noise_2d(x, z) * 2.2 * plaza
	h += noise2.get_noise_2d(x, z) * 0.07
	# collina a nord: parete di roccia e poi pendio a terrazze
	# fronte di roccia bassa (4.6 m) attorno all'imbocco, poi scarpata inclinata a terrazze con sperone e avvallamenti
	var fh := lerpf(FACE_H, 2.2, smoothstep(7.0, 30.0, absf(x))) + noise.get_noise_2d(x * 0.7, 3.0) * 1.1 * smoothstep(4.0, 12.0, absf(x))
	if z < CLIFF_Z0:
		var cl := smoothstep(CLIFF_Z0, CLIFF_Z1, z)
		h += fh * cl
		if z < CLIFF_Z1:
			var up := (CLIFF_Z1 - z)
			var t := up * 0.09
			var terr := (floorf(t) + smoothstep(0.75, 1.0, t - floorf(t))) / 0.09
			var slope := 17.0 * (1.0 - exp(-up * 0.62 / 17.0))
			h += slope + terr * 0.18 + noise.get_noise_2d(x * 0.9, z * 0.9) * 2.2 * smoothstep(0.0, 12.0, up) + noise2.get_noise_2d(x, z) * 0.35 * smoothstep(0.0, 6.0, up)
	# ai lati il terreno sale a collina bassa
	h += smoothstep(46.0, 96.0, absf(x)) * 9.0 * smoothstep(-40.0, 30.0, -z + 30.0) * 0.6
	return h

func _terrain() -> void:
	var n := int(HALF * 2.0 / CELL) + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(n * n)
	norms.resize(n * n)
	uvs.resize(n * n)
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for j in n:
		for i in n:
			var x := -HALF + i * CELL
			var z := -HALF + j * CELL
			hs[j * n + i] = height(x, z)
	for j in n:
		for i in n:
			var x := -HALF + i * CELL
			var z := -HALF + j * CELL
			var hh := hs[j * n + i]
			verts[j * n + i] = Vector3(x, hh, z)
			var hl := hs[j * n + maxi(i - 1, 0)]
			var hr := hs[j * n + mini(i + 1, n - 1)]
			var hu := hs[maxi(j - 1, 0) * n + i]
			var hd := hs[mini(j + 1, n - 1) * n + i]
			norms[j * n + i] = Vector3(hl - hr, 2.0 * CELL, hu - hd).normalized()
			uvs[j * n + i] = Vector2(x, z)
	var idx := PackedInt32Array()
	for j in n - 1:
		for i in n - 1:
			var cx := -HALF + (i + 0.5) * CELL
			var cz := -HALF + (j + 0.5) * CELL
			# varco della galleria nella parete (le celle della parete davanti all'imbocco)
			if absf(cx) < HOLE_X and cz < CLIFF_Z0 + 0.1 and cz > CLIFF_Z1 - 0.1:
				continue
			var a := j * n + i
			idx.append_array([a, a + 1, a + n + 1, a, a + n + 1, a + n])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Terreno"
	mi.mesh = mesh
	mi.material_override = _terrain_mat()
	add_child(mi)
	terrain_body = StaticBody3D.new()
	terrain_body.name = "CollisioneTerreno"
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	terrain_body.add_child(cs)
	add_child(terrain_body)

var _tm: ShaderMaterial
func _terrain_mat() -> ShaderMaterial:
	if _tm != null:
		return _tm
	_tm = ShaderMaterial.new()
	_tm.shader = load("res://shaders/terrain.gdshader")
	_tm.set_shader_parameter("alb_ground", Mats.tex("Ground109_Color"))
	_tm.set_shader_parameter("nor_ground", Mats.tex("Ground109_NormalGL"))
	_tm.set_shader_parameter("alb_rock", Mats.tex("ph_cliff_side_Color"))     # nome storico: texture nostra pd_cliff (REMAP), calcare stratificato per la collina
	_tm.set_shader_parameter("nor_rock", Mats.tex("ph_cliff_side_NormalGL"))
	return _tm

static func _radial_tex() -> GradientTexture2D:
	# alone morbido e quadrato: pieno al centro, svanisce lungo tutti i bordi (nessun disco netto)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_SQUARE
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t

# ------------------------------------------------------------------ utilita'
func _body(nm: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = nm
	add_child(b)
	return b

func _col(body: Node, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(Basis.from_euler(rot), pos)
	body.add_child(cs)

func _put(n: Node3D, x: float, z: float, yaw_deg := 0.0, dy := 0.0, sc := 1.0) -> Node3D:
	n.position = Vector3(x, height(x, z) + dy, z)
	n.rotation.y = deg_to_rad(yaw_deg)
	n.scale = Vector3.ONE * sc
	add_child(n)
	return n

func _model(name: String) -> Node3D:
	if name == "Barrel":
		return Modern.oil_drum()
	if name in ["Crate_Wooden", "Crate_Metal", "Chest_Wood"]:
		return Modern.crate_visual(name)
	var r = load("res://assets/props/%s.gltf" % name)
	return r.instantiate() if r != null else Node3D.new()

# ------------------------------------------------------------------ imbocco della miniera
func _portal() -> void:
	var zf := CLIFF_Z0 + 0.05
	var body := _body("Portale0")
	solids.append(["portale0", body])
	# blocchi di roccia che chiudono il varco attorno all'apertura (3.6 x 3.4 m)
	var rock := _terrain_mat()
	var fill := MB.new(3)
	var fx := 1.8
	for s in [-1.0, 1.0]:
		fill.box(Transform3D(Basis.IDENTITY, Vector3(s * (fx + HOLE_X) * 0.5, FACE_H * 0.5, (CLIFF_Z0 + CLIFF_Z1) * 0.5)), Vector3(HOLE_X - fx + 0.2, FACE_H + 0.3, 1.6))
		_col(body, Vector3(s * (fx + HOLE_X) * 0.5, FACE_H * 0.5, (CLIFF_Z0 + CLIFF_Z1) * 0.5), Vector3(HOLE_X - fx + 0.2, FACE_H + 0.3, 1.6))
	fill.box(Transform3D(Basis.IDENTITY, Vector3(0, 3.4 + (FACE_H - 3.4) * 0.5 + 0.15, (CLIFF_Z0 + CLIFF_Z1) * 0.5)), Vector3(fx * 2.0 + 0.2, FACE_H - 3.4 + 0.3, 1.6))
	_col(body, Vector3(0, 3.4 + (FACE_H - 3.4) * 0.5 + 0.15, (CLIFF_Z0 + CLIFF_Z1) * 0.5), Vector3(fx * 2.0 + 0.2, FACE_H - 3.4 + 0.3, 1.6))
	var fm := MB.instance(fill.commit(rock), "BlocchiRoccia")
	add_child(fm)
	# interno: scatola nera con pavimento solido (il giocatore entra fino al trigger)
	var depth := 7.0
	var inner := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.6, 3.4, depth)
	inner.mesh = bm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.2, 0.16, 0.12)     # roccia scura, mai nero pieno
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.cull_mode = BaseMaterial3D.CULL_FRONT
	inner.material_override = dm
	inner.position = Vector3(0, 1.7, CLIFF_Z0 - depth * 0.5 + 0.3)
	add_child(inner)
	var il := OmniLight3D.new()
	il.light_color = Color(1.0, 0.72, 0.4)
	il.light_energy = 1.2
	il.omni_range = 5.0
	il.position = Vector3(0, 2.8, CLIFF_Z0 - 1.5)
	add_child(il)
	# interno visibile: binari che proseguono, luce che si perde in fondo, lampade sul soffitto
	var inr := MB.new(61)
	var zin0 := CLIFF_Z0 - 0.2
	var zin1 := CLIFF_Z0 - depth + 0.5
	for rx in [-0.62, 0.62]:
		inr.box(Transform3D(Basis.IDENTITY, Vector3(rx, 0.05, (zin0 + zin1) * 0.5)), Vector3(0.07, 0.1, zin0 - zin1))
	var zz := zin0
	while zz > zin1:
		inr.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.02, zz)), Vector3(1.6, 0.05, 0.16))
		zz -= 0.75
	add_child(MB.instance(inr.commit(Mats.plain(Color(0.25, 0.17, 0.12), 0.8, 0.3)), "BinariInterni"))
	for gdef in [[3.4, zin1 + 0.1, 0.55], [2.6, zin1 + 2.8, 0.4]]:
		var glow := MeshInstance3D.new()
		var gq := QuadMesh.new()
		gq.size = Vector2(gdef[0], 3.2)
		glow.mesh = gq
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = Color(1.0, 0.66, 0.36)
		gm.emission_enabled = true
		gm.emission = Color(1.0, 0.55, 0.28)
		gm.emission_energy_multiplier = gdef[2]
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.albedo_texture = _radial_tex()
		glow.material_override = gm
		glow.position = Vector3(0, 1.7, gdef[1])
		add_child(glow)
	for lz in [zin0 - 1.4, zin0 - 3.6]:
		var lamp := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.9, 0.06, 0.12)
		lamp.mesh = lb
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = Color(1.0, 0.9, 0.7)
		lamp.material_override = lm
		lamp.position = Vector3(0, 3.25, lz)
		add_child(lamp)
		var ol := OmniLight3D.new()
		ol.light_color = Color(1.0, 0.8, 0.55)
		ol.light_energy = 0.8
		ol.omni_range = 4.0
		ol.position = Vector3(0, 2.9, lz)
		add_child(ol)
	var ib := _body("InternoImbocco")
	_col(ib, Vector3(0, -0.15, CLIFF_Z0 - depth * 0.5 + 0.3), Vector3(3.8, 0.3, depth))
	_col(ib, Vector3(-1.85, 1.7, CLIFF_Z0 - depth * 0.5 + 0.3), Vector3(0.3, 3.4, depth))
	_col(ib, Vector3(1.85, 1.7, CLIFF_Z0 - depth * 0.5 + 0.3), Vector3(0.3, 3.4, depth))
	_col(ib, Vector3(0, 1.7, CLIFF_Z0 - depth + 0.2), Vector3(3.8, 3.4, 0.3))
	# ---- bocca di miniera moderna: roccia irregolare, centine, cemento spruzzato, cancello aperto, impianti (niente simmetrie da tempio)
	var cb := body
	var r2 := RandomNumberGenerator.new()
	r2.seed = 17
	# massi che rendono irregolare il bordo della bocca (fuori dal vano percorribile)
	var rk := MB.new(91)
	for d in [[-2.05, 3.4, 0.55, 0.7, 0.5], [-1.95, 0.6, 0.45, 0.55, 0.55], [-1.0, 3.75, 0.5, 0.45, 0.45], [0.7, 3.65, 0.4, 0.5, 0.45], [1.4, 3.55, 0.35, 0.35, 0.4]]:
		rk.blob(Transform3D(Basis(Vector3.UP, r2.randf() * TAU), Vector3(d[0], d[1], zf + 0.15)), Vector3(d[2] + 0.35, d[3] * 0.6, d[4]), 8, 5, 0.3, Color.WHITE, true)
	# massi sopra l'architrave e ai lati: nascondono lo spigolo dei riempimenti e rendono irregolare la sagoma
	var mr := RandomNumberGenerator.new()
	mr.seed = 29
	for i in 11:
		var bx := -4.6 + i * 0.92 + mr.randf_range(-0.2, 0.2)
		rk.blob(Transform3D(Basis(Vector3.UP, mr.randf() * TAU), Vector3(bx, FACE_H - 0.15 + mr.randf_range(-0.35, 0.5), zf - 0.3 - mr.randf() * 1.0)), Vector3(0.9 + mr.randf() * 0.7, 0.55 + mr.randf() * 0.5, 0.9 + mr.randf() * 0.6), 9, 6, 0.35, Color.WHITE, true)
	for i in 8:     # ghiaione ai piedi del fronte
		var bx2 := mr.randf_range(-6.0, 6.0)
		if absf(bx2) < 2.4:
			continue
		rk.blob(Transform3D(Basis(Vector3.UP, mr.randf() * TAU), Vector3(bx2, 0.25, zf + 0.2 + mr.randf() * 0.8)), Vector3(0.5 + mr.randf() * 0.7, 0.35, 0.5 + mr.randf() * 0.5), 8, 5, 0.3, Color.WHITE, true)
	add_child(MB.instance(rk.commit(_terrain_mat()), "BordoRoccia"))
	# cemento spruzzato: lastre irregolari nella parte alta, piu' estese a sinistra
	var conc := PB.new()
	conc.rbox(Vector3(-0.2, 3.28, zf + 0.12), Vector3(3.3, 0.38, 0.22), 0.07, "concrete", Vector3(0, 0, 0.03))
	conc.rbox(Vector3(-1.62, 2.55, zf + 0.12), Vector3(0.38, 1.3, 0.22), 0.07, "concrete", Vector3(0, 0, -0.02))
	conc.rbox(Vector3(1.0, 3.0, zf + 0.15), Vector3(1.1, 0.3, 0.2), 0.06, "grey", Vector3(0, 0, -0.08))
	add_child(conc.build("CementoSpruzzato"))
	# tre telai di sostegno: legno, acciaio, legno con tavolato; leggermente fuori squadra
	var tim := MB.new(31)
	for k in 3:
		var z := zf - 0.35 - k * 1.5
		var tilt := (k - 1) * 0.025
		# centine: modelli propri (tools/blender/mine_frames.py); la seconda e' d'acciaio a doppio T
		var fr := (load("res://assets/models/props/%s.glb" % ("mine_frame_steel" if k == 1 else "mine_frame_timber")) as PackedScene).instantiate() as Node3D
		fr.position = Vector3(0, 0, z)
		fr.rotation.z = tilt * 1.2
		fr.name = "Centina%d" % k
		add_child(fr)
		if k == 2:   # tavolato di rivestimento sopra il telaio
			for q in 6:
				tim.box(Transform3D(Basis.IDENTITY, Vector3(-1.5 + q * 0.6, 3.5, z - 0.6 - (q % 2) * 0.1)), Vector3(0.55, 0.06, 1.2))
	add_child(MB.instance(tim.commit(Mats.wood()), "CentineLegno"))
	# cancello a grata: un'anta aperta contro la parete destra e una catena penzolante
	var gate := PB.new()
	var gx := 1.48
	for i in 7:
		gate.box(Vector3(0.0, 1.0, i * 0.17 + 0.05), Vector3(0.03, 1.9, 0.03), "steel")
	for y in [0.2, 1.0, 1.85]:
		gate.box(Vector3(0.0, y, 0.55), Vector3(0.04, 0.05, 1.1), "steel")
	var gn := gate.build_body("CancelloAperto")
	_col(gn, Vector3(0, 1.0, 0.55), Vector3(0.1, 1.9, 1.1))
	gn.position = Vector3(gx, 0.0, zf + 0.15)
	gn.rotation.y = deg_to_rad(176)
	add_child(gn)
	var chain := PB.new()
	for i in 6:
		chain.box(Vector3(1.25 - i * 0.06, 1.1 - sin(i * 0.5) * 0.12, zf + 0.5 - i * 0.05), Vector3(0.07, 0.04, 0.04), "dark", Vector3(0, 0, i * 0.4))
	add_child(chain.build("Catena"))
	# nessun ragno all'aperto: i due ClimbSpider di prova a destra del portale sono stati tolti
	# cartelli: pericolo (giallo), casco obbligatorio (blu), divieto di accesso (rosso); nastro di segnalazione
	var ppe := Modern.prop_glb("sign_ppe")        # casco obbligatorio: lamiera smaltata invecchiata
	ppe.position = Vector3(-2.7, 1.4, zf + 0.05)
	ppe.rotation.z = -0.03
	add_child(ppe)
	var noe := Modern.prop_glb("sign_noentry")
	noe.position = Vector3(2.55, 2.35, zf + 0.05)
	noe.rotation.z = 0.04
	add_child(noe)
	_barrier(zf)
	var dsg := Modern.prop_glb("sign_danger")      # lamiera smaltata invecchiata, DANGER / PERICOLO
	dsg.position = Vector3(-2.7, 1.9, zf + 0.05)
	add_child(dsg)
	# insegna 'MDSC LAB - DAX': asse di legno con scritta dipinta, inchiodata ai montanti
	var bd := Modern.prop_glb("sign_board")
	bd.position = Vector3(-3.15, 3.0, zf + 0.33)
	bd.rotation.z = 0.02
	add_child(bd)
	var bdm := StaticBody3D.new()      # collisione dei montanti e della traversa del modello (l'asse e' inchiodata li')
	bdm.name = "MontantiInsegna"
	for sx in [-0.9, 0.9]:
		_col(bdm, Vector3(sx, -1.5, -0.085), Vector3(0.11, 3.5, 0.09))
	_col(bdm, Vector3(0.0, -0.02, -0.07), Vector3(1.9, 0.09, 0.07))
	bdm.transform = bd.transform
	add_child(bdm)
	# quadro elettrico con luci di stato e cavi che entrano in miniera
	var pan := PB.new()
	pan.rbox(Vector3(0, 0.55, 0), Vector3(0.85, 1.1, 0.28), 0.03, "grey")
	pan.rbox(Vector3(0, 0.55, 0.15), Vector3(0.75, 1.0, 0.03), 0.015, "lgrey")
	pan.rbox(Vector3(0.28, 0.55, 0.18), Vector3(0.05, 0.22, 0.04), 0.01, "dark")
	for i in 3:
		pan.rbox(Vector3(-0.25 + i * 0.12, 0.88, 0.17), Vector3(0.06, 0.06, 0.02), 0.01, "screen_g" if i != 1 else "screen_r")
	pan.rbox(Vector3(0, 0.15, 0.17), Vector3(0.4, 0.15, 0.02), 0.01, "yellow")
	var pn := pan.build_body("QuadroElettrico")
	_col(pn, Vector3(0, 0.55, 0), Vector3(0.85, 1.1, 0.3))
	pn.position = Vector3(2.75, height(2.75, zf + 0.5) + 0.4, zf + 0.5)
	add_child(pn)
	solids.append(["quadro", pn])
	var cab := PB.new()
	for i in 7:
		var xx := 2.75 - i * 0.38
		cab.rcyl(Vector3(xx, 1.2 + sin(i * 0.9) * 0.22 - i * 0.12, zf + 0.55), 0.025, 0.42, "dark", 0, 0.004, 6)
	cab.rcyl(Vector3(0.2, 3.2, zf + 0.55), 0.025, 2.2, "dark", 0, 0.004, 6)
	cab.rcyl(Vector3(2.75, 1.7, zf + 0.5), 0.025, 1.0, "dark", 1, 0.004, 6)
	cab.rcyl(Vector3(-1.2, 3.1, zf - 2.5), 0.025, 5.0, "dark", 2, 0.004, 6)
	add_child(cab.build("CaviElettrici"))
	# condotto di ventilazione che entra dall'alto, con fascette
	var vent := PB.new()
	vent.rcyl(Vector3(-1.05, 2.85, zf - 3.2), 0.26, 6.4, "lgrey", 2, 0.02, 20)       # tubo zincato che resta dentro il tunnel, non sporge
	for z in [-0.2, -1.6, -3.0, -4.4, -5.8]:
		vent.rcyl(Vector3(-1.05, 2.85, zf + z), 0.285, 0.05, "dark", 2, 0.01, 20)  # flange
		vent.rbox(Vector3(-1.05, 3.2, zf + z), Vector3(0.05, 0.4, 0.05), 0.005, "dark")       # tiranti ancorati al soffitto
		vent.rbox(Vector3(-1.05, 3.4, zf + z), Vector3(0.22, 0.04, 0.08), 0.005, "dark")
	add_child(vent.build("CondottoAria"))
	# sacchi di sabbia, detriti e un po' di materiale rovesciato davanti alla bocca
	# muretto di sacchi di sabbia (tela di juta, cuciture, colli legati con spago, sacchi sfondati e sabbia versata), appoggiato al terreno senza compenetrazioni
	var sk := PB.new()
	var bx0 := -3.4
	var bzc := zf + 0.9
	var bgy := height(-2.7, bzc)
	var jut := ["lining", "khaki", "lining", "olive"]
	for row in 3:
		var nb := 4 - row
		for k in nb:
			var jx := bx0 + 0.22 * float(row) + 0.46 * float(k)
			var jz := bzc + 0.02 * float((k + row * 2) % 3 - 1)
			var jy := bgy + 0.1 + 0.19 * float(row)
			var jr := float((k * 5 + row * 11) % 7 - 3) * 0.02
			sk.rbox(Vector3(jx, jy, jz), Vector3(0.44, 0.19, 0.3), 0.07, jut[(k + row) % 4], Vector3(0, jr, 0.0))
			sk.box(Vector3(jx, jy + 0.095, jz), Vector3(0.38, 0.012, 0.012), "dark", Vector3(0, jr, 0))                # cucitura sul dorso
			sk.rbox(Vector3(jx + 0.22 * cos(jr), jy - 0.01, jz - 0.22 * sin(jr) * 0.0), Vector3(0.05, 0.1, 0.12), 0.02, "dark", Vector3(0, jr, 0))   # collo legato con lo spago
	# due sacchi caduti davanti al muretto, uno sfondato con la sabbia fuoriuscita
	sk.rbox(Vector3(-2.3, bgy + 0.09, bzc + 0.55), Vector3(0.44, 0.17, 0.3), 0.07, "lining", Vector3(0, 0.7, 0.0))
	sk.rbox(Vector3(-3.1, bgy + 0.08, bzc + 0.58), Vector3(0.4, 0.15, 0.28), 0.07, "khaki", Vector3(0, -0.4, 0.0))
	var skm := MB.new(93)
	skm.blob(Transform3D(Basis(Vector3.UP, 0.3), Vector3(-2.55, bgy + 0.03, bzc + 0.62)), Vector3(0.38, 0.07, 0.28), 8, 4, 0.2, Color(0.62, 0.55, 0.4))
	skm.blob(Transform3D(Basis(Vector3.UP, 1.1), Vector3(-2.75, bgy + 0.02, bzc + 0.8)), Vector3(0.2, 0.04, 0.14), 7, 4, 0.2, Color(0.6, 0.52, 0.38))
	var skmat := StandardMaterial3D.new()
	skmat.vertex_color_use_as_albedo = true
	skmat.roughness = 1.0
	add_child(MB.instance(skm.commit(skmat), "SabbiaVersata"))
	add_child(sk.build("Sacchi"))
	var sb := _body("SacchiCol")
	_col(sb, Vector3(-2.7, 0.35, zf + 0.9), Vector3(1.6, 0.7, 0.9))
	var db := MB.new(94)
	for i in 9:
		db.blob(Transform3D(Basis(Vector3.UP, i), Vector3(r2.randf_range(-3.0, 3.2), 0.0, zf + r2.randf_range(1.9, 3.4))), Vector3(0.18 + r2.randf() * 0.2, 0.1, 0.2), 7, 4, 0.3)
	var dm2 := db.commit(_terrain_mat())
	var dmi := MB.instance(dm2, "Detriti")
	dmi.position.y = 0.05
	add_child(dmi)
	# lampade industriali a LED e luce sulla bocca
	var lamp := PB.new()
	for d in [[-0.9, 3.05, 0.5], [0.9, 3.05, -1.0], [-0.9, 3.0, -2.5]]:
		lamp.rbox(Vector3(d[0], d[1], zf + d[2]), Vector3(0.14, 0.07, 0.9), 0.02, "led")
		lamp.rbox(Vector3(d[0], d[1] + 0.06, zf + d[2]), Vector3(0.2, 0.05, 1.0), 0.02, "dark")
	add_child(lamp.build("LampadeLED"))
	var ol := OmniLight3D.new()
	ol.light_color = Color(0.95, 0.97, 1.0)
	ol.light_energy = 1.0
	ol.omni_range = 7.0
	ol.position = Vector3(0, 2.8, zf - 1.2)
	add_child(ol)
	# trigger: oltre la soglia, nel buio
	mine_trigger = Area3D.new()
	mine_trigger.name = "TriggerMiniera"
	var tcs := CollisionShape3D.new()
	var tb := BoxShape3D.new()
	tb.size = Vector3(3.0, 3.0, 1.5)
	tcs.shape = tb
	mine_trigger.add_child(tcs)
	mine_trigger.position = Vector3(0, 1.5, CLIFF_Z0 - 3.2)
	mine_trigger.body_entered.connect(_on_enter)
	add_child(mine_trigger)

## sbarra rosso-bianca all'ingresso: asta sul perno, chiusa = collisione, si alza quando il giocatore si avvicina (o preme USA vicino) e poi resta alzata
func _barrier(zf: float) -> void:
	var z := zf + 1.1
	var px := -1.75
	barrier_pos = Vector3(0.0, 1.15, z)
	var post := PB.new()
	post.rbox(Vector3(px - 0.1, 0.65, z), Vector3(0.3, 1.3, 0.3), 0.03, "steel")
	post.rbox(Vector3(px - 0.1, 0.06, z), Vector3(0.5, 0.12, 0.5), 0.02, "dark")
	post.rbox(Vector3(px - 0.1, 1.38, z), Vector3(0.2, 0.12, 0.2), 0.02, "red")
	post.rbox(Vector3(1.75, 0.5, z), Vector3(0.12, 1.0, 0.12), 0.01, "steel")    # appoggio sul lato opposto
	var pb := post.build_body("PerniSbarra")
	_col(pb, Vector3(px - 0.1, 0.65, z), Vector3(0.3, 1.3, 0.3))
	add_child(pb)
	solids.append(["perno sbarra", pb])
	barrier_pivot = Node3D.new()
	barrier_pivot.name = "Sbarra"
	barrier_pivot.position = Vector3(px, 1.15, z)
	var arm := PB.new()
	var n := 9
	for i in n:
		arm.box(Vector3(0.18 + i * 0.37, 0, 0), Vector3(0.37, 0.12, 0.1), "red" if i % 2 == 0 else "white")
	arm.box(Vector3(-0.3, 0, 0), Vector3(0.5, 0.1, 0.1), "dark")           # contrappeso
	arm.box(Vector3(-0.5, 0, 0), Vector3(0.18, 0.28, 0.2), "steel")
	barrier_body = arm.build_body("AstaSbarra")
	_col(barrier_body, Vector3(1.75, 0.0, 0.0), Vector3(3.5, 1.4, 0.2))
	barrier_body.add_to_group("nomerge")      # l'unione dei mesh statici lasciava le strisce rosse ferme in aria quando l'asta si alza
	barrier_pivot.add_to_group("nomerge")
	barrier_pivot.add_child(barrier_body)
	add_child(barrier_pivot)
	solids.append(["asta sbarra", barrier_body])

func _open_barrier() -> void:
	if barrier_opening or barrier_open:
		return
	barrier_opening = true
	Sfx.play("lever", -2.0, 0.8)
	var tw := create_tween()
	tw.tween_property(barrier_pivot, "rotation:z", deg_to_rad(82.0), 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_callback(func() -> void:
		Sfx.play("clang", -6.0, 0.7)).set_delay(0.9)
	tw.tween_callback(func() -> void:
		for c in barrier_body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = true
		barrier_open = true)
	# via libera appena l'asta e' sopra i 35 gradi
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		for c in barrier_body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = true)

func _lab(pos: Vector3, text: String, size: float, col: Color) -> void:
	Gear.text_decal(self, text, pos, 0.0, size, col, 0.2)

func _on_enter(b: Node) -> void:
	if entered or not b.is_in_group("player"):
		return
	entered = true
	enter_mine.emit()

# ------------------------------------------------------------------ binari esterni, carrello, casse
func _rails_and_cart() -> void:
	var rb := MB.new(5)
	var sb := MB.new(6)
	var z := CLIFF_Z0 + 0.5
	while z < -3.0:
		var y0 := height(0, z)
		for sx in [-0.45, 0.45]:
			rb.box(Transform3D(Basis.IDENTITY, Vector3(sx, y0 + 0.1, z)), Vector3(0.07, 0.1, 0.55))
		sb.box(Transform3D(Basis.IDENTITY, Vector3(0, y0 + 0.03, z)), Vector3(1.3, 0.07, 0.2))
		z += 0.5
	add_child(MB.instance(rb.commit(Mats.rust()), "BinariEsterni"))
	add_child(MB.instance(sb.commit(Mats.wood()), "TraverseEsterne"))
	# respingente povero al capo aperto dei binari esterni: in asse, la piastra guarda verso -z (dentro il tratto), collisione solo sul suo ingombro
	var eb := StaticBody3D.new()
	eb.name = "RespingenteEsterno"
	var ebm: Node3D = (load("res://assets/models/props/buffer_mine.glb") as PackedScene).instantiate()
	ebm.scale = Vector3(1.0, 1.0, 0.65)
	eb.add_child(ebm)
	var ebc := CollisionShape3D.new()
	var ebs := BoxShape3D.new()
	ebs.size = Vector3(1.3, 1.0, 0.9)
	ebc.shape = ebs
	ebc.position = Vector3(0.0, 0.5, 0.35)
	eb.add_child(ebc)
	eb.position = Vector3(0.0, height(0, -3.0) + 0.0, -2.9)
	eb.rotation.y = PI / 2.0
	add_child(eb)
	# carrello da miniera
	var cart: StaticBody3D = Gear.ore_cart()       # modello Blender: telaio, cassone nervato, ruote a raggi, carico di minerale
	cart.name = "CarrelloEsterno"
	_put(cart, 0.0, -14.0, 0.0)
	cart.position.y = height(0, -14.0)
	solids.append(["carrello0", cart])
	# casse di legno e botti vicino all'ingresso
	for def in [["Crate_Wooden", 4.2, -24.8, 20.0, 1.2], ["Crate_Wooden", 5.6, -25.2, -10.0, 1.2], ["Barrel", -4.3, -24.9, 0.0, 1.3], ["Barrel", -5.4, -25.4, 30.0, 1.3], ["Crate_Metal", -6.4, -24.6, 15.0, 1.2]]:
		var sp := _solid_model(def[0], def[4])
		_put(sp, def[1], def[2], def[3])
		solids.append([def[0], sp])

func _solid_model(mname: String, sc: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	var m := _model(mname)
	m.scale = Vector3.ONE * sc
	body.add_child(m)
	var out := [AABB(), false]
	_aabb_walk(m, Transform3D.IDENTITY, out)
	var bb: AABB = out[0]
	bb = AABB(bb.position * sc, bb.size * sc)
	_col(body, bb.position + bb.size * 0.5, bb.size.max(Vector3(0.1, 0.1, 0.1)))
	body.name = mname
	return body

func _aabb_walk(n: Node, xf: Transform3D, out: Array) -> void:
	for c in n.get_children():
		if c is Node3D:
			var cx: Transform3D = xf * (c as Node3D).transform
			if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
				var a: AABB = cx * (c as MeshInstance3D).mesh.get_aabb()
				out[0] = a if not out[1] else (out[0] as AABB).merge(a)
				out[1] = true
			_aabb_walk(c, cx, out)

# ------------------------------------------------------------------ baracca degli attrezzi
func _shed() -> void:
	var cx := -17.0
	var cz := -21.0
	var w := 5.0
	var d := 3.6
	var h := 2.7
	var y0 := height(cx, cz)
	var root := Node3D.new()
	root.name = "Baracca"
	root.position = Vector3(cx, y0, cz)
	root.rotation.y = deg_to_rad(8.0)
	add_child(root)
	var door_w := 1.1
	var seg := (w - door_w) * 0.5
	root.add_child(Modern.prop_glb("shed"))      # modello Blender: assi singole, porta, tetto in lamiera, interno attrezzato
	var body := StaticBody3D.new()
	body.name = "CollisioneBaracca"
	root.add_child(body)
	_col(body, Vector3(0, h * 0.5, -d * 0.5), Vector3(w, h, 0.2))
	_col(body, Vector3(-w * 0.5, h * 0.5, 0), Vector3(0.2, h, d))
	_col(body, Vector3(w * 0.5, h * 0.5, 0), Vector3(0.2, h, d))
	_col(body, Vector3(-(door_w + seg) * 0.5, h * 0.5, d * 0.5), Vector3(seg, h, 0.2))
	_col(body, Vector3((door_w + seg) * 0.5, h * 0.5, d * 0.5), Vector3(seg, h, 0.2))
	_col(body, Vector3(0, h + 0.3, 0), Vector3(w + 0.6, 0.3, d + 0.6), Vector3(0.0, 0.0, 0.0))
	solids.append(["baracca", body])
	var bb := StaticBody3D.new()
	bb.name = "BancoBaracca"
	_col(bb, Vector3(1.4, 0.45, -d * 0.5 + 0.5), Vector3(1.6, 0.9, 0.7))
	root.add_child(bb)
	var dr := Modern.oil_drum("green")           # bidone nell'angolo e lampada LED sul fondo
	dr.position = Vector3(0.35, 0.0, -d * 0.5 + 0.45)
	root.add_child(dr)
	_col(bb, Vector3(0.35, 0.45, -d * 0.5 + 0.45), Vector3(0.6, 0.9, 0.6))
	var sl := Modern.led_lamp(true)
	sl.position = Vector3(-0.2, 2.25, -d * 0.5 + 0.08)
	sl.rotation.y = 0.0
	root.add_child(sl)
	preload("res://scripts/world/magnum_ammo.gd").place_shed(root)      # Le due .44 sul banco

# ------------------------------------------------------------------ recinto
func _fence() -> void:
	var pts := [Vector2(13, -8), Vector2(30, -8), Vector2(30, -22), Vector2(13, -22), Vector2(13, -14)]
	var mb := MB.new(51)
	var body := _body("CollisioneRecinto")
	solids.append(["recinto", body])
	var steel := Mats.plain(Color(0.42, 0.44, 0.46), 0.45, 0.8)
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var len := a.distance_to(b)
		var steps := int(len / 2.2) + 1
		var prev := Vector3.ZERO
		for k in range(steps + 1):
			var p := a.lerp(b, float(k) / steps)
			var y := height(p.x, p.y)
			mb.box(Transform3D(Basis.IDENTITY, Vector3(p.x, y + 0.85, p.y)), Vector3(0.07, 1.7, 0.07))
			mb.box(Transform3D(Basis.IDENTITY, Vector3(p.x, y + 0.02, p.y)), Vector3(0.22, 0.05, 0.22))
			var cur := Vector3(p.x, y, p.y)
			if k > 0:
				add_child(Modern.chainlink_panel(prev + Vector3(0, 0.05, 0), cur + Vector3(0, 0.05, 0), 1.55))
			prev = cur
		var ya := height(a.x, a.y)
		var yb := height(b.x, b.y)
		for hy in [1.62]:
			mb.beam(Vector3(a.x, ya + hy, a.y), Vector3(b.x, yb + hy, b.y), 0.04, 0.04, Vector3.UP)
		mb.beam(Vector3(a.x, ya + 0.08, a.y), Vector3(b.x, yb + 0.08, b.y), 0.025, 0.025, Vector3.UP)
		var mid := (a + b) * 0.5
		var dir := b - a
		_col(body, Vector3(mid.x, (ya + yb) * 0.5 + 0.8, mid.y), Vector3(0.14, 1.6, len), Vector3(0, atan2(dir.x, dir.y), 0))
	add_child(MB.instance(mb.commit(steel), "Recinto"))

# ------------------------------------------------------------------ cisterna e muri a secco
var _wall_mat: StandardMaterial3D
func _dry_stone() -> StandardMaterial3D:
	if _wall_mat == null:
		_wall_mat = StandardMaterial3D.new()
		_wall_mat.albedo_texture = Mats.tex("Bricks084_Color")
		_wall_mat.albedo_color = Color(0.66, 0.56, 0.44)
		_wall_mat.normal_enabled = true
		_wall_mat.normal_texture = Mats.tex("Bricks084_NormalGL")
		_wall_mat.roughness_texture = Mats.tex("Bricks084_Roughness")
		_wall_mat.uv1_scale = Vector3(0.7, 0.7, 1.0)
		_wall_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _wall_mat

func _cistern_and_walls() -> void:
	var c := Modern.water_cistern()
	_put(c, 24.0, -26.0, 0.0)
	solids.append(["cisterna", c])
	# muri a secco: base della parete, bordo del piazzale, terrazza
	var lines := [
		[Vector2(8, -27.4), Vector2(30, -27.4)], [Vector2(-9, -27.4), Vector2(-40, -27.4)],
		[Vector2(36, -26), Vector2(36, 4), Vector2(30, 22)], [Vector2(-36, -24), Vector2(-36, 6), Vector2(-30, 24)],
		[Vector2(-24, 38), Vector2(-4, 40)], [Vector2(10, 40), Vector2(30, 36)]]
	var mb := MB.new(61)
	var body := _body("CollisioneMuri")
	solids.append(["muro a secco", body])
	for ln in lines:
		for i in range(ln.size() - 1):
			var a: Vector2 = ln[i]
			var b: Vector2 = ln[i + 1]
			var len := a.distance_to(b)
			var n := int(len / 1.6) + 1
			var dir := (b - a).normalized()
			var yaw := atan2(dir.x, dir.y)
			for k in n:
				var p := a.lerp(b, (k + 0.5) / n)
				var y := height(p.x, p.y)
				var hgt := 0.85 + rng.randf() * 0.25
				var seg_len := len / n + 0.05
				var perp := Vector3(dir.y, 0, -dir.x)
				# corsi di pietre irregolari: ogni pietra con dimensione, scarto e rotazione propri
				var courses := 3
				for cr in courses:
					var cy := y - 0.1 + (cr + 0.5) * hgt / courses
					var m := 3
					for q in m:
						var t := (float(q) + 0.5) / m - 0.5
						var along := Vector3(dir.x, 0, dir.y) * (t * seg_len + rng.randf_range(-0.08, 0.08))
						var sz := Vector3(rng.randf_range(0.5, 0.65), hgt / courses * rng.randf_range(0.95, 1.2), seg_len / m * rng.randf_range(0.95, 1.18))
						mb.box(Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.12, 0.12)), Vector3(p.x, cy, p.y) + along + perp * rng.randf_range(-0.05, 0.05)), sz)
				_col(body, Vector3(p.x, y + hgt * 0.5, p.y), Vector3(0.6, hgt, seg_len), Vector3(0, yaw, 0))
	add_child(MB.instance(mb.commit(_dry_stone()), "MuriASecco"))

# ------------------------------------------------------------------ vegetazione
func _vegetation() -> void:
	# ulivo: tronco contorto e chioma grigio-verde a masse
	var tr := MB.new(71)
	tr.cylinder(Transform3D(Basis(Vector3(0, 0, 1), 0.1), Vector3(0, 0.7, 0)), 0.27, 1.4, 8)
	tr.cylinder(Transform3D(Basis(Vector3(0, 0, 1), -0.16), Vector3(-0.08, 1.45, 0)), 0.2, 1.1, 8)
	tr.cylinder(Transform3D(Basis(Vector3(0, 0, 1), -0.62), Vector3(0.38, 2.0, 0.05)), 0.13, 1.3, 6)
	tr.cylinder(Transform3D(Basis(Vector3(1, 0, 0), 0.6), Vector3(-0.15, 2.0, 0.38)), 0.12, 1.2, 6)
	tr.cylinder(Transform3D(Basis(Vector3(0, 0, 1), 0.7), Vector3(-0.45, 2.1, -0.1)), 0.1, 1.0, 6)
	var trunk_mesh := tr.commit(Mats.plain(Color(0.3, 0.26, 0.22), 0.95))
	var crown_mesh := Foliage.cards(Vector3(0.0, 3.0, 0.0), Vector3(1.9, 0.95, 1.7), 90, 1.15, 72)
	crown_mesh.surface_set_material(0, Foliage.material("olive"))
	var tree_pos := [Vector2(-26, 14), Vector2(-32, -6), Vector2(28, 8), Vector2(34, 28), Vector2(-14, 36), Vector2(20, 34), Vector2(40, -12), Vector2(-40, 18), Vector2(-28, -30), Vector2(26, -33),
		Vector2(-10, -38), Vector2(8, -40), Vector2(-46, -34), Vector2(44, -36), Vector2(-3, 44)]
	var tbody := _body("CollisioneAlberi")
	solids.append(["albero", tbody])
	for p in tree_pos:
		var sc := rng.randf_range(0.85, 1.3)
		var y := height(p.x, p.y)
		var rot := rng.randf() * TAU
		var t := MB.instance(trunk_mesh)
		t.transform = Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * sc), Vector3(p.x, y, p.y))
		add_child(t)
		var c := MB.instance(crown_mesh)
		c.transform = t.transform
		c.visibility_range_end = 120.0
		add_child(c)
		_col(tbody, Vector3(p.x, y + 1.0, p.y), Vector3(0.5, 2.2, 0.5))
	# cespugli e arbusti secchi (MultiMesh)
	var bush_mesh := Foliage.cards(Vector3(0, 0.38, 0), Vector3(0.7, 0.38, 0.65), 22, 0.75, 73)
	bush_mesh.surface_set_material(0, Foliage.material("shrub"))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bush_mesh
	var count := 90
	mm.instance_count = count
	for i in count:
		var x := rng.randf_range(-70, 70)
		var z := rng.randf_range(-60, 60)
		if Vector2(x * 0.7, z - 4.0).length() < 18.0:
			x += 30.0 * signf(x if x != 0.0 else 1.0)
		var s := rng.randf_range(0.6, 1.5)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.2), s)), Vector3(x, height(x, z), z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.name = "Arbusti"
	mmi.visibility_range_end = 90.0
	add_child(mmi)
	# massi di calcare sparsi
	var rk := MB.new(74)
	rk.blob(Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)), Vector3(0.9, 0.55, 0.7), 12, 8, 0.3, Color.WHITE, true)
	rk.blob(Transform3D(Basis(Vector3.UP, 0.8), Vector3(0.65, 0.18, -0.25)), Vector3(0.4, 0.3, 0.38), 9, 6, 0.25, Color.WHITE, true)
	var rmesh := rk.commit(_terrain_mat())
	for i in 26:
		var x := rng.randf_range(-60, 60)
		var z := rng.randf_range(-55, 40)
		if Vector2(x * 0.7, z - 4.0).length() < 20.0:
			continue
		var r := MB.instance(rmesh)
		var s := rng.randf_range(0.6, 2.0)
		r.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, height(x, z) - 0.1, z))
		add_child(r)

# ------------------------------------------------------------------ campo dei soccorritori (attrezzatura moderna, nessun personaggio)
## stencil sulle due fiancate di un mezzo: lato lungo dedotto dal riquadro; along = posizione lungo la lunghezza (0..1), yh = quota
func _stencil_sides(veh: Node3D, nm: String, width: float, along: float, yh: float) -> void:
	var out := [AABB(), false]
	_aabb_walk(veh, Transform3D.IDENTITY, out)
	var bb: AABB = out[0]
	var lx: bool = bb.size.x > bb.size.z
	for sg in [-1.0, 1.0]:
		if lx:
			var zz := bb.position.z + (bb.size.z - 0.02 if sg > 0.0 else 0.02)
			Gear.stencil_decal(veh, nm, Vector3(bb.position.x + bb.size.x * along, yh, zz), 0.0 if sg > 0.0 else PI, width, Color(0.02, 0.02, 0.02, 1.0), 0.3)
		else:
			var xx := bb.position.x + (bb.size.x - 0.02 if sg > 0.0 else 0.02)
			Gear.stencil_decal(veh, nm, Vector3(xx, yh, bb.position.z + bb.size.z * along), PI / 2.0 if sg > 0.0 else -PI / 2.0, width, Color(0.02, 0.02, 0.02, 1.0), 0.3)

func _camp() -> void:
	var suv := Modern.suv()
	_put(suv, -13.0, 9.0, 28.0)
	solids.append(["fuoristrada", suv])
	var suv2 := Modern.suv()
	_put(suv2, -19.5, 3.0, -50.0)
	solids.append(["fuoristrada", suv2])
	_stencil_sides(suv, "unit07", 0.8, 0.5, 0.84)         # stencil sulla porta, sopra il "MDSC LAB" gia' nel modello del mezzo (vale anche per il secondo): a 0,75 le due scritte si sovrapponevano
	# camper laboratorio MDSC: porta verso il piazzale (+X), interno praticabile
	var cam := Gear.camper_level0()
	_put(cam, -17.5, -3.0, 0.0, 0.0)
	solids.append(["camper", cam])
	var t1 := Modern.tent(3.2, 4.0, 2.1, "khaki")
	_put(t1, -23.0, -4.0, 90.0)
	solids.append(["tenda", t1])
	var t2 := Modern.tent(2.6, 3.2, 1.8, "olive")
	_put(t2, -10.0, -10.5, 20.0)
	solids.append(["tenda", t2])
	var gen := Modern.portable_generator()
	_put(gen, -6.4, 4.8, 180.0)
	solids.append(["gruppo elettrogeno", gen])
	var tab := Modern.table_with_laptop()
	_put(tab, -4.6, 1.2, 10.0)
	solids.append(["tavolo campo", tab])
	# cavo dal gruppo al tavolo
	var cb := PB.new()
	var a := Vector3(-6.4, height(-6.4, 4.8) + 0.45, 4.8)
	var b := Vector3(-5.2, height(-5.2, 1.5) + 0.8, 1.6)
	cb.box((a + b) * 0.5 + Vector3(0, -0.4, 0), Vector3(0.03, 0.03, a.distance_to(b)), "dark", Vector3(0, atan2(b.x - a.x, b.z - a.z) + PI * 0.0, 0))
	add_child(cb.build("Cavo"))
	for def in [[-1.6, -0.6, 25.0, Vector3(0.9, 0.5, 0.55), "orange"], [-0.8, 0.5, -15.0, Vector3(0.7, 0.4, 0.5), "olive"], [-3.0, 6.0, 0.0, Vector3(0.9, 0.5, 0.6), "dark"]]:
		var cc := Modern.crate_case(def[3], def[4])
		_put(cc, def[0] - 2.2, def[1] + 7.0, def[2])
		solids.append(["valigia", cc])
	# bidone d'acqua e taniche, zaino e corda
	for i in 3:
		var jb := Modern.jerrycan()
		_put(jb, -12.0 + i * 0.5, 2.0 - i * 0.2, 10.0 * i)
		solids.append(["tanica", jb])
	for pos in [Vector2(-8.0, -2.0), Vector2(1.0, -6.0), Vector2(-16.0, 12.0)]:
		var tp := Modern.led_tripod(2.2)
		_put(tp, pos.x, pos.y, 0.0)
		var ol := OmniLight3D.new()
		ol.light_color = Color(1.0, 0.97, 0.9)
		ol.light_energy = 0.6
		ol.omni_range = 7.0
		ol.shadow_enabled = false
		ol.position = Vector3(pos.x, height(pos.x, pos.y) + 2.0, pos.y + 0.4)
		add_child(ol)
	# casse di attrezzatura accatastate
	var sb := StaticBody3D.new()      # pila di casse: due valigie rinforzate col modello proprio case.glb (prima due scatole)
	sb.name = "PilaCasse"
	var pc1 := Modern.prop_glb("case")
	pc1.scale = Vector3(1.0 / 0.9, 0.6 / 0.45, 0.7 / 0.6)
	sb.add_child(pc1)
	var pc2 := Modern.prop_glb("case")
	pc2.scale = Vector3(0.8 / 0.9, 0.6 / 0.45, 0.6 / 0.6)
	pc2.position = Vector3(0.1, 0.6, 0.0)
	pc2.rotation.y = 0.2
	sb.add_child(pc2)
	_col(sb, Vector3(0, 0.45, 0), Vector3(1.0, 1.2, 0.7))
	_put(sb, -9.2, 7.6, 15.0)
	solids.append(["pila casse", sb])
	_containers()

## Container ISO da trasporto del campo base: modelli Blender propri, uno verde-grigio chiuso e uno blu con porta socchiusa e casse dentro, scritte a vernice "MDSC LABS".
func _containers() -> void:
	var defs := [["container_a", -3.0, 15.5, 90.0, "MDSC LAB"], ["container_open_b", -3.0, 22.1, -80.0, "MDSC LAB - SAMPLES"]]      # A 19 entrava di 2,5 m nell'altro container e ne tagliava la scritta
	for d in defs:
		var body := StaticBody3D.new()
		body.name = "Container"
		var m := (load("res://assets/models/props/%s.glb" % d[0]) as PackedScene).instantiate() as Node3D
		body.add_child(m)
		_col(body, Vector3(0, 1.3, 0), Vector3(6.06, 2.6, 2.44))
		var ftex := "container_mdsc" if String(d[0]) == "container_a" else "container_blu"      # fiancate dipinte, MDSC LAB (immagini di Gemini v2)
		Gear.image_quad(body, ftex, Vector3(0.0, 1.3, 1.228), 0.0, Vector2(6.0, 1.5))
		Gear.image_quad(body, ftex, Vector3(0.0, 1.3, -1.228), PI, Vector2(6.0, 1.5))
		_put(body, float(d[1]), float(d[2]), float(d[3]), 0.0)
		solids.append(["container", body])
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.9, 0.7)
	lamp.light_energy = 0.7
	lamp.omni_range = 8.0
	lamp.shadow_enabled = false
	lamp.position = Vector3(-6.0, height(-6.0, 17.0) + 3.0, 17.0)
	add_child(lamp)

func _pickups() -> void:
	for def in [["ammo", -3.0, 9.0], ["battery", -2.2, 8.4], ["health", -3.8, 8.2]]:
		var p := Pickup.make(def[0], 8 if def[0] == "ammo" else 35)
		p.position = Vector3(def[1], height(def[1], def[2]) + 0.55, def[2])
		add_child(p)
	preload("res://scripts/world/extra_health.gd").place_camp(self)      # Una cassetta in piu' verso la miniera
	# sul tavolo del campo, una cassa dedicata con il necessario
	var cc := Modern.crate_case(Vector3(0.9, 0.45, 0.6), "orange")
	_put(cc, -2.6, 8.8, 5.0)
	solids.append(["valigia", cc])

func _process(delta: float) -> void:
	if player == null:
		return
	if not barrier_opening and barrier_pivot != null:
		var dxz := Vector2(player.global_position.x - barrier_pos.x, player.global_position.z - barrier_pos.z)
		if dxz.length() < 4.2:
			_open_barrier()
	camp_hint_t -= delta
	if not hinted and camp_hint_t < 0.0:
		hinted = true
		GameState.say("MSG_RESCUE_CAMP")
