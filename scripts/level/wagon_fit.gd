extends RefCounted
## Vagoni. Lamiera usurata condivisa (triplanare, tinta col colore del modello), collisioni, scale e porta apribile.

const TX := "res://assets/textures/wagon/paint_"
const PAINTED := ["w_paint", "w_band", "w_inner", "w_roof", "w_olive", "wag", "olive", "inner"]

const INNER_LAYER := 1 << 18      # lamiera interna: le scritte esterne (decal) non la toccano

static var _cache := {}

static func _paint(src: StandardMaterial3D) -> StandardMaterial3D:
	var key := src.resource_name + src.albedo_color.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	var inner := src.resource_name in ["w_inner", "inner"]
	m.albedo_texture = load(("res://assets/textures/wagon/clean_" if inner else TX) + "albedo.jpg")
	m.albedo_color = src.albedo_color.lightened(0.04) * Color(1.12, 1.12, 1.12, 1.0)
	m.normal_enabled = true
	m.normal_texture = load(TX + "normal.png")
	m.normal_scale = 0.8
	if not inner:
		m.roughness_texture = load(TX + "rough.jpg")
	else:
		m.roughness = 0.75
	m.metallic = 0.2
	m.uv1_triplanar = true      # nello spazio dell'oggetto: la vernice non scorre quando il treno si muove
	m.uv1_scale = Vector3(0.45, 0.45, 0.45)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m

static func skin(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if sm != null and sm.resource_name in PAINTED:
				mi.set_surface_override_material(i, _paint(sm))
				if sm.resource_name in ["w_inner", "inner"]:
					mi.layers = INNER_LAYER

## scritta esterna: non deve proiettarsi (specchiata) sulla lamiera interna
static func outside(d: Decal) -> Decal:
	d.cull_mask &= ~INNER_LAYER
	return d

static func box(body: Node3D, c: Vector3, sz: Vector3, rot_x := 0.0) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	cs.position = c
	cs.rotation.x = rot_x
	body.add_child(cs)
	return cs

## rampa invisibile: dal bordo (z_top, y_top) scende a (z_top + run, y_bot); larghezza w centrata in x
static func ramp(body: Node3D, x: float, z_top: float, y_top: float, run: float, y_bot: float, w: float) -> CollisionShape3D:
	var rise := y_top - y_bot
	var a := atan2(rise, run)
	var n := Vector3(0.0, cos(a), sin(a))
	return box(body, Vector3(x, (y_top + y_bot) * 0.5, z_top + run * 0.5) - n * 0.05, Vector3(w, 0.1, Vector2(run, rise).length()), a)

## ante che scorrono all'esterno della fiancata, comando di apertura e tappo di collisione; out = verso esterno lungo z (+1/-1)
static func door(parent: Node3D, leaves: Array, at: Vector3, width: float, height: float, out: float, slide: float) -> Interactable:
	var stop := parent as CollisionObject3D      # sul treno il tappo sta nel corpo che si muove
	if stop == null:
		stop = StaticBody3D.new()
		stop.name = "TappoPorta"
		parent.add_child(stop)
	var cs := box(stop, at, Vector3(width, height, 0.1))
	var it := Interactable.new()
	it.name = "PortaVagone"
	it.prompt = "Open the wagon door"      # testo proprio: non e una porta di stanza (il selftest conta i LBL_SIDE_DOOR)
	it.reach = 2.2
	it.once = true      # resta aperta: richiudendola l'eroe poteva restare chiuso nel telaio
	it.position = at + Vector3(0.0, 0.1, 0.2 * out)
	it.callback = func() -> void:
		cs.set_deferred("disabled", true)
		Sfx.play("clang", -12.0, 0.7)
		var tw := parent.create_tween().set_parallel(true)
		for k in leaves.size():
			var lf: Node3D = leaves[k]
			var sg := -1.0 if k == 0 else 1.0
			tw.tween_property(lf, "position:z", lf.position.z + 0.075 * out, 0.25)
			tw.tween_property(lf, "position:x", lf.position.x + sg * slide, 1.1).set_delay(0.25).set_trans(Tween.TRANS_SINE)
	parent.add_child(it)
	return it

## vagone fermo alla stazione del reattore: wg = istanza di wagon.glb gia' posizionata (origine a terra al centro)
static func station(wg: Node3D) -> void:
	skin(wg)
	var body := StaticBody3D.new()
	body.name = "ScoccaVagone"
	wg.add_child(body)
	box(body, Vector3(0, 0.51, 0), Vector3(10.2, 1.02, 2.7))      # telaio e pavimento (piano a y 1,02)
	box(body, Vector3(0, 2.0, -1.31), Vector3(10.0, 2.0, 0.1))
	for sg in [-1.0, 1.0]:
		box(body, Vector3(sg * 2.8, 2.0, 1.31), Vector3(4.4, 2.0, 0.1))
		box(body, Vector3(sg * 4.88, 2.0, 0), Vector3(0.1, 2.0, 2.7))
	box(body, Vector3(0, 3.1, 0), Vector3(10.0, 0.28, 2.7))      # soffitto a y 2,96
	ramp(body, 0.0, 1.35, 1.02, 0.92, 0.0, 1.3)      # corta: a 0,95 m passa il treno in corsa
	for sz in [-1.0, 1.0]:
		for bx in [-3.75, -1.85]:
			box(body, Vector3(bx, 1.27, sz * 1.02), Vector3(1.65, 0.5, 0.46))
	box(body, Vector3(-2.8, 1.4, -0.93), Vector3(0.5, 0.76, 0.62))      # tavolino
	for c in [[3.4, -0.82, 0.95, 0.53, 0.56], [4.45, -0.9, 0.62, 0.8, 0.62], [4.3, 0.85, 0.92, 0.5, 0.62], [3.4, 0.95, 0.72, 0.38, 0.47], [1.6, 1.12, 0.7, 0.9, 0.2]]:
		box(body, Vector3(c[0], 1.02 + c[3] * 0.5, c[1]), Vector3(c[2], c[3], c[4]))
	door(wg, [wg.find_child("DoorL", true, false), wg.find_child("DoorR", true, false)], Vector3(0, 2.0, 1.33), 1.2, 1.96, 1.0, 0.6)
	for lx in [-2.6, 2.6]:
		var l := OmniLight3D.new()
		l.position = Vector3(lx, 2.6, 0)
		l.omni_range = 3.2
		l.light_energy = 0.55
		l.light_color = Color(1.0, 0.9, 0.7)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 18.0
		l.distance_fade_length = 6.0
		wg.add_child(l)

## vagone passeggeri del treno (train_body.glb, coordinate del nodo Treno, binario a z = lz): porta sul lato banchina, panche, interno percorribile
static func train(body: CollisionObject3D, model: Node3D, lz: float) -> void:
	skin(model)
	box(body, Vector3(57.3, 0.2725, lz), Vector3(8.64, 0.545, 2.5))      # pianale (piano a y 0,545)
	box(body, Vector3(57.3, 1.55, lz - 1.21), Vector3(8.64, 2.1, 0.08))
	for seg in [[52.98, 56.85], [57.95, 61.62]]:
		box(body, Vector3((seg[0] + seg[1]) * 0.5, 1.55, lz + 1.21), Vector3(seg[1] - seg[0], 2.1, 0.08))
	for x in [53.02, 61.58]:
		box(body, Vector3(x, 1.55, lz), Vector3(0.08, 2.1, 2.5))
	box(body, Vector3(57.3, 2.51, lz), Vector3(8.64, 0.1, 2.5))      # soffitto
	for sz in [-1.0, 1.0]:
		for k in 5:
			if k != 2 or sz < 0.0:
				box(body, Vector3(53.8 + k * 1.8, 0.85, lz + sz * 0.92), Vector3(1.2, 0.62, 0.5))
	var step := AnimatableBody3D.new()      # la rampa sporge dalla sagoma: corpo a parte, spento mentre il treno si muove
	step.name = "RampaVagone"
	step.sync_to_physics = false
	body.add_child(step)
	var rc := ramp(step, 57.4, lz + 1.25, 0.545, 0.7, 0.0, 1.0)
	door(body, [model.find_child("DoorL", true, false), model.find_child("DoorR", true, false)], Vector3(57.4, 1.36, lz + 1.19), 1.1, 1.7, 1.0, 0.55)
	var tm := Timer.new()
	tm.wait_time = 0.1
	tm.autostart = true
	body.add_child(tm)
	preload("res://scripts/world/fifty_wagon.gd").place(body, lz)      # Le due pistole .50 sulla panca
	var last := [body.position]
	tm.timeout.connect(func() -> void:
		rc.disabled = body.position.distance_to(last[0]) > 0.001
		last[0] = body.position)
