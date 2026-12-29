class_name Manhole
extends Node3D
## Tombino aperto davanti al data center: modello proprio manhole.glb (telaio con foro vero e pozzo di mattoni con scaletta, coperchio spesso 5 cm
## appoggiato storto), nastro giallo-nero, cartello, cono, luce fioca dal fondo, vapore, goccia che cade. Chi cade nel foro muore; dal pozzo escono pochi ragni.

signal spider_wave(count: int)
const R := 0.45
var lid_tilt := Vector3(deg_to_rad(11.0), deg_to_rad(35.0), deg_to_rad(6.0))
var fell := false
var closed := false     # coperchio chiuso al suo posto (tombini dell'atrio)
var decor := true      # nastro, cartello, cono: solo nel corridoio del data center
var wave_done := false
var drip_t := 0.0
var steam: GPUParticles3D
var glow: OmniLight3D

func _ready() -> void:
	if name == "TombinoAperto" and "--manholefall" in OS.get_cmdline_user_args():
		call_deferred("_fall_view_test")
	var m: Node3D = null
	var lid: Node3D = null
	var fpath := Weapons._pc("manhole_frame")      # pista C (tools/blender/pista_c/manhole_pc.py): telaio, pozzo, scaletta, tubo, cavi
	var lpath := Weapons._pc("manhole_grate" if closed else "manhole_lid")      # coperchio in ghisa (aperto) o griglia a lamelle (chiusi)
	var fps: PackedScene = load(fpath) as PackedScene if ResourceLoader.exists(fpath) else null
	var lps: PackedScene = load(lpath) as PackedScene if ResourceLoader.exists(lpath) else null
	if fps != null and lps != null:
		m = Node3D.new()
		add_child(m)
		m.add_child(fps.instantiate())
		lid = lps.instantiate() as Node3D
		lid.name = "ManholeLid"
		m.add_child(lid)
	else:
		var res := load("res://assets/models/props/manhole.glb") as PackedScene
		if res == null:
			return
		m = res.instantiate() as Node3D
		m.rotation.x = 0.0
		add_child(m)
		lid = _find(m, "ManholeLid")
	if lid and closed:
		lid.position = Vector3(0.0, 0.105 if lpath.find("grate") >= 0 else 0.065, 0.0)      # sopra l'anello di battuta
		lid.rotation = Vector3.ZERO
		return
	if lid:
		# coperchio spostato di lato e appoggiato storto su un bordo: un lato poggia a terra, l'altro e' sollevato dalla piastra
		lid.position = Vector3(0.95, 0.075, 0.35)
		lid.rotation = lid_tilt
	if not decor:
		glow = OmniLight3D.new()
		glow.light_color = Color(0.9, 0.2, 0.1)
		glow.light_energy = 0.6
		glow.omni_range = 3.5
		glow.shadow_enabled = false
		glow.position = Vector3(0, -2.6, 0)
		add_child(glow)
		return
	# nastro giallo-nero teso attorno al foro su quattro paletti: nastro vero (striscia con strisce diagonali a texture, leggermente cadente e svolazzante), non un box
	var tape_m := _tape_material()
	for k in 4:
		var a := float(k) * TAU / 4.0 + PI / 4.0
		var p := Vector3(cos(a), 0.0, sin(a)) * 1.05
		var post := _model("barrier_post")      # modello proprio (tools/blender/manhole_cordon.py)
		post.position = p
		add_child(post)
		var b := float(k + 1) * TAU / 4.0 + PI / 4.0
		var q := Vector3(cos(b), 0.0, sin(b)) * 1.05
		var ribbon := MeshInstance3D.new()
		ribbon.mesh = _ribbon_mesh(p + Vector3(0, 0.78 - 0.04 * float(k % 2), 0), q + Vector3(0, 0.78 - 0.04 * float((k + 1) % 2), 0), 0.07 + 0.02 * float(k % 3), k)
		ribbon.material_override = tape_m
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ribbon)
	# cartello di pericolo
	var sign := _model("hazard_sign")
	sign.position = Vector3(0.0, 0.72, -1.05)
	add_child(sign)
	Gear.text_decal(self, "DANGER", Vector3(0.0, 0.78, -1.03), 0.0, 0.075, Color(0.05, 0.04, 0.02), 0.1)
	Gear.text_decal(self, "OPEN MANHOLE", Vector3(0.0, 0.67, -1.03), 0.0, 0.04, Color(0.05, 0.04, 0.02), 0.1)
	# cono stradale rovesciato di lato
	var cone := _model("traffic_cone")
	cone.position = Vector3(-1.05, 0.2, 0.7)
	cone.rotation = Vector3(0, 0, deg_to_rad(80))
	add_child(cone)
	# luce fioca dal fondo (verde/rossa) e vapore
	glow = OmniLight3D.new()
	glow.light_color = Color(0.9, 0.2, 0.1)
	glow.light_energy = 0.8
	glow.omni_range = 4.5
	glow.shadow_enabled = false
	glow.position = Vector3(0, -2.6, 0)
	add_child(glow)
	steam = GPUParticles3D.new()
	steam.amount = 30
	steam.lifetime = 5.0
	steam.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 5, 4))
	var pm2 := ParticleProcessMaterial.new()
	pm2.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm2.emission_sphere_radius = 0.3
	pm2.direction = Vector3(0, 1, 0)
	pm2.spread = 18.0
	pm2.initial_velocity_min = 0.25
	pm2.initial_velocity_max = 0.5
	pm2.gravity = Vector3(0, 0.12, 0)
	pm2.damping_min = 0.15
	pm2.damping_max = 0.3
	pm2.turbulence_enabled = true
	pm2.turbulence_noise_strength = 0.6
	pm2.turbulence_noise_scale = 1.4
	pm2.scale_min = 0.5
	pm2.scale_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(1.0, 2.6))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm2.scale_curve = sct
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.18, 0.7, 1.0])
	gr.colors = PackedColorArray([Color(0.75, 0.8, 0.85, 0.0), Color(0.75, 0.8, 0.85, 0.2), Color(0.65, 0.7, 0.75, 0.1), Color(0.6, 0.65, 0.7, 0.0)])
	var grt := GradientTexture1D.new()
	grt.gradient = gr
	pm2.color_ramp = grt
	steam.process_material = pm2
	var q2 := QuadMesh.new()
	q2.size = Vector2(0.6, 0.6)
	var qm := StandardMaterial3D.new()
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.vertex_color_use_as_albedo = true
	qm.albedo_texture = FinalScene._puff()
	q2.material = qm
	steam.draw_pass_1 = q2
	steam.position = Vector3(0, -0.1, 0)
	add_child(steam)

## striscia di nastro tra due punti: catenaria con freccia `sag`, larghezza 5 cm, con una leggera torsione; UV lungo il nastro per le strisce
static func _ribbon_mesh(p: Vector3, q: Vector3, sag: float, seed_i: int) -> ArrayMesh:
	var n := 12
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var len := p.distance_to(q)
	var side := Vector3.UP.cross((q - p).normalized()).normalized()
	for i in n + 1:
		var t := float(i) / float(n)
		var c := p.lerp(q, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0)
		var tw := sin(t * 6.0 + float(seed_i)) * 0.35 * sin(t * PI)      # torsione del nastro (svolazza)
		var w := Vector3.UP * cos(tw) * 0.025 + side * sin(tw) * 0.025
		verts.append(c + w)
		verts.append(c - w)
		uvs.append(Vector2(t * len / 0.12, 0.0))
		uvs.append(Vector2(t * len / 0.12, 1.0))
		norms.append(side)
		norms.append(side)
	for i in n:
		var a := i * 2
		idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

static var _tape_mat: StandardMaterial3D
## nastro segnaletico: strisce diagonali giallo/nero con un po' di sporco, texture generata una volta
static func _tape_material() -> StandardMaterial3D:
	if _tape_mat != null:
		return _tape_mat
	var img := Image.create(128, 32, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90
	for y in 32:
		for x in 128:
			var stripe := int(floor(float(x + y) / 12.0)) % 2 == 0
			var col := Color(0.88, 0.7, 0.04) if stripe else Color(0.05, 0.045, 0.04)
			var grime := rng.randf_range(0.82, 1.0)
			if y < 2 or y > 29:
				grime *= 0.8
			img.set_pixel(x, y, Color(col.r * grime, col.g * grime, col.b * grime))
	img.generate_mipmaps()
	_tape_mat = StandardMaterial3D.new()
	_tape_mat.albedo_texture = ImageTexture.create_from_image(img)
	_tape_mat.roughness = 0.75
	_tape_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tape_mat.texture_repeat = true
	return _tape_mat

func _dark() -> StandardMaterial3D:
	var d := StandardMaterial3D.new()
	d.albedo_color = Color(0.05, 0.05, 0.05)
	return d

func _find(n: Node, nm: String) -> Node3D:
	for c in n.find_children("*", "Node3D", true, false):
		if String(c.name).begins_with(nm):
			return c as Node3D
	return null

## vero se il punto (in coordinate globali) e' sopra il foro ed e' sotto il livello del pavimento
func is_falling(p: Vector3) -> bool:
	var l := to_local(p)
	return Vector2(l.x, l.z).length() < R - 0.04 and l.y < -0.3

## distanza orizzontale dal centro del foro
func dist_h(p: Vector3) -> float:
	var l := to_local(p)
	return Vector2(l.x, l.z).length()

func _model(nm: String) -> Node3D:
	return (load("res://assets/models/props/%s.glb" % nm) as PackedScene).instantiate() as Node3D

## prova (manholefall [--shotdir=DIR]):. Dopo 16 s l'eroe viene messo sopra il foro e cade con tutti gli effetti (senza morire): foto prima e durante la caduta
## (`caduta_*.png`), righe `DAXMANHOLE` con durata e metri scesi, poi esce. Si lancia con --level=1 (il tombino e' nel corridoio del data center).
func _fall_view_test() -> void:
	await get_tree().create_timer(16.0).timeout
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var cv: Node = get_parent()
	while cv != null and not ("manhole_test" in cv):
		cv = cv.get_parent()
	if pl == null or cv == null or not pl.has_method("teleport"):
		print("DAXMANHOLE prova impossibile: eroe o convoglio mancanti")
		return
	cv.set("manhole_wave", 99)      # niente ragni durante la prova
	cv.set("manhole_test", true)      # non uccide
	cv.set("manhole_fx_test", true)      # ma la caduta con effetti gira
	pl.teleport(global_position + Vector3(-1.6, 0.3, 0.0), -PI / 2.0, 0.0)      # a lato del foro, vista verso di esso
	await get_tree().create_timer(1.0).timeout
	var dir := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shotdir="):
			dir = a.substr(10)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/caduta_prima.png" % dir)
	pl.teleport(global_position + Vector3(0.0, 0.3, 0.0), -PI / 2.0, 0.0)      # sopra il foro: cade da solo e il convoglio avvia la sequenza
	var t0 := Time.get_ticks_msec()
	var fx_ok := false
	for i in 400:
		await get_tree().process_frame
		var fxn := cv.get_node_or_null("ManholeFallFx")
		if fxn != null and not fx_ok:
			fx_ok = true
			fxn.shots = [0.1, 0.45, 0.8, 1.15, 1.3, 1.55]
			fxn.shot_dir = dir
		if bool(cv.get("manhole_fall_done")):
			break
	print("DAXMANHOLE avvio_s=%.2f durata_s=%.2f metri=%.2f" % [float(Time.get_ticks_msec() - t0) / 1000.0, float(cv.get("manhole_fall_s")), float(cv.get("manhole_fall_depth"))])
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()
