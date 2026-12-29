class_name EModels
extends RefCounted
## Modelli procedurali dei nemici: ogni rig e' un Node3D con perni nominati (zampe, coda, mascelle...) animati da Enemy.

static func _m(col: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.vertex_color_use_as_albedo = false
	return m

static func _blob(parent: Node3D, pos: Vector3, radii: Vector3, mat: Material, jitter := 0.1, seed_ := 1, segs := 12, rings := 8) -> MeshInstance3D:
	var mb := MB.new(seed_)
	mb.blob(Transform3D.IDENTITY, radii, segs, rings, jitter)
	var mi := MB.instance(mb.commit(mat))
	mi.position = pos
	parent.add_child(mi)
	return mi

static func _cyl(parent: Node3D, pos: Vector3, r0: float, r1: float, h: float, mat: Material, rot := Vector3.ZERO, segs := 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r0
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _eye(parent: Node3D, pos: Vector3, r: float, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 4
	mi.mesh = s
	mi.material_override = Mats.emissive(col, 2.5)
	mi.position = pos
	parent.add_child(mi)

## Topo mutato: ~1 m di lunghezza con volume, coda a segmenti, zampe con perni, occhi lattiginosi, incisivi, chiazze senza pelo.
static func rat(scale := 1.0) -> Dictionary:
	var rig := Node3D.new()
	rig.name = "Topo"
	var fur := _m(Color(0.22, 0.19, 0.17), 0.95)
	var skin := _m(Color(0.62, 0.45, 0.44), 0.7)
	var dark := _m(Color(0.1, 0.08, 0.07), 0.9)
	var body := Node3D.new()
	body.name = "Corpo"
	body.position.y = 0.38
	rig.add_child(body)
	_blob(body, Vector3(0, 0, 0.0), Vector3(0.28, 0.25, 0.55), fur, 0.12, 3)
	_blob(body, Vector3(0.0, 0.1, 0.12), Vector3(0.22, 0.14, 0.3), skin, 0.2, 4, 8, 5)        # chiazza senza pelo sul dorso
	_blob(body, Vector3(0, 0.05, -0.1), Vector3(0.22, 0.22, 0.3), fur, 0.18, 5)               # spalle
	for i in 5:   # spuntoni sulla schiena
		_cyl(body, Vector3(0, 0.25, 0.3 - i * 0.14), 0.035, 0.0, 0.16 + (i % 2) * 0.05, dark, Vector3(-0.2, 0, 0), 5)
	var head := Node3D.new()
	head.name = "Testa"
	head.position = Vector3(0, 0.02, -0.52)
	body.add_child(head)
	_blob(head, Vector3(0, 0, -0.05), Vector3(0.17, 0.15, 0.2), fur, 0.08, 6)
	_cyl(head, Vector3(0, -0.03, -0.27), 0.095, 0.02, 0.26, skin, Vector3(-PI / 2, 0, 0), 8)        # muso
	_blob(head, Vector3(0, -0.02, -0.4), Vector3(0.035, 0.03, 0.035), dark, 0.0, 7, 6, 4)       # naso
	for sx in [-1.0, 1.0]:
		_blob(head, Vector3(sx * 0.12, 0.14, 0.02), Vector3(0.07, 0.09, 0.025), skin, 0.1, 8, 8, 5)   # orecchie
		_eye(head, Vector3(sx * 0.1, 0.06, -0.2), 0.03, Color(0.85, 0.95, 0.6))
		_cyl(head, Vector3(sx * 0.02, -0.1, -0.36), 0.012, 0.004, 0.07, _m(Color(0.9, 0.85, 0.65), 0.5), Vector3.ZERO, 5)   # incisivi
	var jaw := Node3D.new()
	jaw.name = "Mascella"
	jaw.position = Vector3(0, -0.08, -0.2)
	head.add_child(jaw)
	_cyl(jaw, Vector3(0, -0.01, -0.08), 0.06, 0.02, 0.18, skin, Vector3(-PI / 2, 0, 0), 6)
	var legs := []
	for def in [[-1.0, -0.3], [1.0, -0.3], [-1.0, 0.32], [1.0, 0.32]]:
		var piv := Node3D.new()
		piv.position = Vector3(def[0] * 0.2, -0.1, def[1])
		body.add_child(piv)
		_cyl(piv, Vector3(0, -0.12, 0), 0.07, 0.045, 0.26, fur, Vector3.ZERO, 6)
		_blob(piv, Vector3(0, -0.26, -0.04), Vector3(0.06, 0.03, 0.09), skin, 0.1, 9, 6, 4)
		for k in 3:
			_cyl(piv, Vector3((k - 1) * 0.03, -0.27, -0.12), 0.008, 0.002, 0.07, dark, Vector3(-PI / 2, 0, 0), 4)
		legs.append(piv)
	var tail: Array = []
	var parent: Node3D = body
	var tpos := Vector3(0, 0.0, 0.5)
	for i in 6:
		var seg := Node3D.new()
		seg.position = tpos
		parent.add_child(seg)
		_cyl(seg, Vector3(0, 0, 0.09), 0.035 - i * 0.004, 0.03 - i * 0.004, 0.2, skin, Vector3(PI / 2, 0, 0), 6)
		tail.append(seg)
		parent = seg
		tpos = Vector3(0, 0, 0.18)
	rig.scale = Vector3.ONE * scale
	return {"rig": rig, "body": body, "head": head, "jaw": jaw, "legs": legs, "tail": tail}

## Scarabeo corazzato: guscio lucido a cupola, testa con mandibole, sei zampe a due segmenti, antenne.
static func beetle() -> Dictionary:
	var rig := Node3D.new()
	rig.name = "Scarabeo"
	var shell := _m(Color(0.07, 0.09, 0.08), 0.22, 0.6)
	var plate := _m(Color(0.16, 0.13, 0.1), 0.4, 0.4)
	var flesh := _m(Color(0.35, 0.25, 0.16), 0.6)
	var body := Node3D.new()
	body.name = "Corpo"
	body.position.y = 0.55
	rig.add_child(body)
	_blob(body, Vector3(0, 0.12, 0.2), Vector3(0.62, 0.42, 0.95), shell, 0.04, 21, 16, 10)
	_blob(body, Vector3(0, 0.0, -0.45), Vector3(0.45, 0.28, 0.45), plate, 0.06, 22, 12, 8)
	for i in 4:
		_cyl(body, Vector3(0, 0.5 - i * 0.02, 0.0 + i * 0.28 - 0.05), 0.03, 0.0, 0.14, plate, Vector3(PI / 2 * 0.0, 0, 0), 5)
	var head := Node3D.new()
	head.name = "Testa"
	head.position = Vector3(0, -0.02, -0.82)
	body.add_child(head)
	_blob(head, Vector3.ZERO, Vector3(0.3, 0.22, 0.28), plate, 0.05, 23)
	for sx in [-1.0, 1.0]:
		_eye(head, Vector3(sx * 0.18, 0.1, -0.2), 0.045, Color(1.0, 0.45, 0.1))
	var mand: Array = []
	for sx in [-1.0, 1.0]:
		var m := Node3D.new()
		m.position = Vector3(sx * 0.12, -0.05, -0.25)
		head.add_child(m)
		_cyl(m, Vector3(sx * 0.07, 0, -0.14), 0.05, 0.01, 0.34, flesh, Vector3(PI / 2, 0, sx * -0.5), 6)
		mand.append(m)
		var an := _cyl(head, Vector3(sx * 0.12, 0.18, -0.34), 0.012, 0.004, 0.5, plate, Vector3(-1.1, 0, sx * 0.35), 4)
	var legs := []
	for i in 3:
		for sx in [-1.0, 1.0]:
			var piv := Node3D.new()
			piv.position = Vector3(sx * 0.45, -0.05, -0.35 + i * 0.5)
			body.add_child(piv)
			_cyl(piv, Vector3(sx * 0.22, 0.04, 0.0), 0.05, 0.035, 0.48, plate, Vector3(0, 0, sx * -1.15), 6)
			var low := Node3D.new()
			low.position = Vector3(sx * 0.44, 0.1, 0)
			piv.add_child(low)
			_cyl(low, Vector3(sx * 0.07, -0.23, 0), 0.035, 0.01, 0.55, plate, Vector3(0, 0, sx * 0.25), 5)
			legs.append(piv)
	return {"rig": rig, "body": body, "head": head, "mand": mand, "legs": legs}

## Ex membro della spedizione, mutato: tuta tecnica arancione/grigia strappata, pelle verdastra, mani sproporzionate, postura curva.
static func ex_member_old() -> Dictionary:
	var rig := Node3D.new()
	rig.name = "ExMembro"
	var suit := _m(Color(0.55, 0.27, 0.1), 0.85)
	var grey := _m(Color(0.22, 0.24, 0.26), 0.8)
	var skin := _m(Color(0.5, 0.58, 0.45), 0.65)
	var dark := _m(Color(0.07, 0.07, 0.07), 0.9)
	var refl := _m(Color(0.8, 0.8, 0.7), 0.3, 0.5)
	var hips := Node3D.new()
	hips.name = "Corpo"
	hips.position.y = 0.95
	rig.add_child(hips)
	_blob(hips, Vector3(0, 0.05, 0), Vector3(0.23, 0.17, 0.15), grey, 0.04, 31)
	var chest := Node3D.new()
	chest.name = "Busto"
	chest.position = Vector3(0, 0.2, 0)
	chest.rotation.x = 0.28
	hips.add_child(chest)
	var tm := MeshInstance3D.new()
	tm.mesh = Geo.rbox(Vector3(0.52, 0.62, 0.3), 0.09, 4)
	tm.material_override = suit
	tm.position = Vector3(0, 0.27, 0)
	chest.add_child(tm)
	_blob(chest, Vector3(0, 0.35, 0.03), Vector3(0.28, 0.12, 0.2), grey, 0.04, 33)          # zaino/imbracatura
	for sx in [-1.0, 1.0]:   # strisce riflettenti
		_cyl(chest, Vector3(sx * 0.15, 0.22, -0.16), 0.025, 0.025, 0.3, refl, Vector3(0, 0, 0), 6)
	var head := Node3D.new()
	head.name = "Testa"
	head.position = Vector3(0, 0.62, -0.08)
	head.rotation.x = 0.22
	chest.add_child(head)
	_blob(head, Vector3.ZERO, Vector3(0.14, 0.17, 0.15), skin, 0.1, 34)
	for sx in [-1.0, 1.0]:
		_eye(head, Vector3(sx * 0.06, 0.03, -0.13), 0.022, Color(0.9, 1.0, 0.5))
	_cyl(head, Vector3(0, -0.07, -0.1), 0.06, 0.05, 0.05, dark, Vector3(PI / 2, 0, 0), 8)       # bocca scura
	var lb := Label3D.new()
	lb.text = "MDSC LAB"
	lb.font_size = 64
	lb.pixel_size = 0.0035
	lb.modulate = Color(0.9, 0.9, 0.85)
	lb.outline_size = 0
	lb.position = Vector3(0, 0.38, -0.155)
	lb.double_sided = false
	chest.add_child(lb)
	var lb2 := Label3D.new()
	lb2.text = "MDSC LAB"
	lb2.font_size = 64
	lb2.pixel_size = 0.0045
	lb2.modulate = Color(0.9, 0.9, 0.85)
	lb2.outline_size = 0
	lb2.position = Vector3(0, 0.35, 0.155)
	lb2.rotation.y = PI
	lb2.double_sided = false
	chest.add_child(lb2)
	var arms := []
	for sx in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.position = Vector3(sx * 0.35, 0.5, 0)
		chest.add_child(sh)
		_cyl(sh, Vector3(0, -0.22, 0), 0.075, 0.06, 0.5, suit, Vector3.ZERO, 8)
		var el := Node3D.new()
		el.position = Vector3(0, -0.48, 0)
		sh.add_child(el)
		_cyl(el, Vector3(0, -0.22, 0), 0.06, 0.05, 0.46, grey, Vector3.ZERO, 8)
		_blob(el, Vector3(0, -0.52, 0), Vector3(0.1, 0.16, 0.075), skin, 0.12, 35)          # mano sproporzionata
		for k in 3:
			_cyl(el, Vector3((k - 1) * 0.04, -0.7, 0), 0.015, 0.004, 0.16, dark, Vector3.ZERO, 4)
		arms.append(sh)
	var legs := []
	for sx in [-1.0, 1.0]:
		var hp := Node3D.new()
		hp.position = Vector3(sx * 0.12, -0.05, 0)
		hips.add_child(hp)
		_cyl(hp, Vector3(0, -0.24, 0), 0.095, 0.075, 0.5, grey, Vector3.ZERO, 8)
		var kn := Node3D.new()
		kn.position = Vector3(0, -0.5, 0)
		hp.add_child(kn)
		_cyl(kn, Vector3(0, -0.22, 0), 0.075, 0.06, 0.46, grey, Vector3.ZERO, 8)
		_blob(kn, Vector3(0, -0.46, -0.07), Vector3(0.07, 0.05, 0.14), dark, 0.04, 36, 8, 5)
		legs.append(hp)
	return {"rig": rig, "body": hips, "chest": chest, "head": head, "arms": arms, "legs": legs}


## Ragno di caverna gigante, mutato (sostituisce il topo): cefalotorace e addome con macchie, otto zampe a tre segmenti con ginocchio,
## cheliceri con zanne, otto occhi; i perni delle anche e delle ginocchia sono animati da Enemy per una camminata a tetrapodi.
static func spider_old() -> Dictionary:
	var rig := Node3D.new()
	rig.name = "Ragno"
	var chit := _m(Color(0.1, 0.085, 0.07), 0.35, 0.35)
	var hair := _m(Color(0.2, 0.15, 0.1), 0.9)
	var pale := _m(Color(0.55, 0.48, 0.36), 0.7)
	var fang := _m(Color(0.85, 0.8, 0.6), 0.4)
	var body := Node3D.new()
	body.name = "Corpo"
	body.position.y = 0.5
	rig.add_child(body)
	_blob(body, Vector3(0, 0.02, -0.12), Vector3(0.3, 0.2, 0.34), chit, 0.05, 41, 14, 9)      # cefalotorace
	_blob(body, Vector3(0, 0.08, -0.08), Vector3(0.17, 0.08, 0.2), hair, 0.15, 42, 8, 5)       # placca dorsale
	var abd := Node3D.new()
	abd.name = "Addome"
	abd.position = Vector3(0, 0.07, 0.55)
	body.add_child(abd)
	_blob(abd, Vector3.ZERO, Vector3(0.42, 0.36, 0.52), chit, 0.04, 43, 16, 10)
	for i in 4:   # macchie chiare sull'addome
		_blob(abd, Vector3(0, 0.3 - i * 0.04, -0.2 + i * 0.16), Vector3(0.1 - i * 0.015, 0.05, 0.07), pale, 0.1, 44 + i, 6, 4)
	for i in 14:   # setole
		var a := i * 2.4
		_cyl(abd, Vector3(sin(a) * 0.3, 0.2 + cos(a * 1.3) * 0.12, cos(a) * 0.4), 0.012, 0.0, 0.12, hair, Vector3(cos(a) * 0.6, 0, -sin(a) * 0.6), 4)
	var head := Node3D.new()
	head.name = "Testa"
	head.position = Vector3(0, -0.02, -0.46)
	body.add_child(head)
	_blob(head, Vector3.ZERO, Vector3(0.16, 0.12, 0.12), chit, 0.05, 50, 8, 5)
	for i in 8:   # occhi
		var row := i / 4
		var col := i % 4
		_eye(head, Vector3((col - 1.5) * 0.045, 0.07 + row * 0.03, -0.1 - row * 0.005), 0.018 if row == 0 else 0.014, Color(1.0, 0.25, 0.1))
	var fangs: Array = []
	for sx in [-1.0, 1.0]:
		var f := Node3D.new()
		f.position = Vector3(sx * 0.06, -0.05, -0.1)
		head.add_child(f)
		_cyl(f, Vector3(0, -0.06, -0.03), 0.04, 0.025, 0.14, chit, Vector3(0.3, 0, 0), 6)
		_cyl(f, Vector3(0, -0.15, -0.07), 0.022, 0.0, 0.14, fang, Vector3(0.5, 0, 0), 5)
		fangs.append(f)
	for sx in [-1.0, 1.0]:   # pedipalpi
		_cyl(head, Vector3(sx * 0.12, -0.04, -0.12), 0.02, 0.015, 0.16, hair, Vector3(PI / 2 - 0.3, 0, sx * 0.4), 5)
	var legs := []
	var knees := []
	var spread := [-0.55, -0.2, 0.2, 0.6]    # angoli degli attacchi lungo il corpo (da avanti a dietro)
	for i in 4:
		for sx in [-1.0, 1.0]:
			var hip := Node3D.new()
			hip.position = Vector3(sx * 0.2, 0.0, -0.3 + i * 0.17)
			hip.rotation.y = sx * (0.75 - i * 0.5)
			hip.set_meta("base_yaw", hip.rotation.y)
			hip.set_meta("side", sx)
			hip.set_meta("idx", i)
			body.add_child(hip)
			# femore: dall'anca verso l'esterno e in alto
			var fem := Node3D.new()
			fem.rotation.z = -sx * 1.05
			hip.add_child(fem)
			var femur_len := 0.55 - absf(i - 1.5) * 0.04
			_cyl(fem, Vector3(0, femur_len * 0.5, 0), 0.04, 0.032, femur_len, chit, Vector3.ZERO, 6)
			_cyl(fem, Vector3(0, femur_len * 0.2, 0), 0.043, 0.043, 0.05, hair, Vector3.ZERO, 6)
			var knee := Node3D.new()
			knee.position = Vector3(0, femur_len, 0)
			knee.rotation.z = -sx * 1.6
			fem.add_child(knee)
			_blob(knee, Vector3.ZERO, Vector3(0.05, 0.05, 0.05), chit, 0.0, 60 + i, 6, 4)
			var tib_len := 0.85
			_cyl(knee, Vector3(0, tib_len * 0.5, 0), 0.03, 0.012, tib_len, chit, Vector3.ZERO, 6)
			for k in 3:   # peli sulla tibia
				_cyl(knee, Vector3(0.0, 0.15 + k * 0.2, 0), 0.006, 0.0, 0.09, hair, Vector3(0, 0, PI / 2), 3)
			hip.set_meta("fem", fem)
			hip.set_meta("knee", knee)
			legs.append(hip)
			knees.append(knee)
	rig.scale = Vector3.ONE * 0.95
	return {"rig": rig, "body": body, "head": head, "abd": abd, "legs": legs, "knees": knees, "fangs": fangs}


# ------------------------------------------------------------------ modelli Blender (tools/blender/creature.py)
const CR := "res://assets/models/creatures/"

static func _part(nm: String, parent: Node3D, pos := Vector3.ZERO, scl := Vector3.ONE) -> Node3D:
	var n: Node3D = (load(CR + nm + ".glb") as PackedScene).instantiate()
	n.position = pos
	n.scale = scl
	parent.add_child(n)
	return n


static func has_models() -> bool:
	return ResourceLoader.exists(CR + "spider_thorax.glb") and ResourceLoader.exists(CR + "ex_chest.glb")


## Ragno gigante: cefalotorace, addome, testa con cheliceri, otto zampe (femore + tibia) tutte modellate e texturizzate in Blender;
## stessa gerarchia di perni di prima, quindi _anim_spider continua a pilotare anche e ginocchia.
const SP_LEG_F := 1.45
const SP_LEG_T := 1.55
const SP_THIN := 0.95
const SP_TINT := Color(0.78, 0.68, 0.55)      # bruno-ocra caldo sopra le texture grigie
static func spider() -> Dictionary:
	if not has_models():
		return spider_old()
	var rig := Node3D.new()
	rig.name = "Ragno"
	var body := Node3D.new()
	body.name = "Corpo"
	body.position.y = 0.5
	rig.add_child(body)
	_part("spider_thorax", body)
	var abd := Node3D.new()
	abd.name = "Addome"
	abd.position = Vector3(0, 0.07, 0.55)
	body.add_child(abd)
	_part("spider_abd", abd)
	var head := Node3D.new()
	head.name = "Testa"
	head.position = Vector3(0, -0.02, -0.46)
	body.add_child(head)
	_part("spider_head", head)
	for i in 8:   # otto occhi che brillano nel buio
		var row := i / 4
		var col := i % 4
		_eye(head, Vector3((col - 1.5) * 0.045, 0.07 + row * 0.03, -0.108 - row * 0.005), 0.016 if row == 0 else 0.012, Color(1.0, 0.25, 0.1))
	var fangs: Array = []
	for sx in [-1.0, 1.0]:
		var f := Node3D.new()
		f.position = Vector3(sx * 0.06, -0.05, -0.1)
		head.add_child(f)
		_part("spider_fang", f)
		fangs.append(f)
	var legs := []
	var knees := []
	for i in 4:
		for sx in [-1.0, 1.0]:
			var hip := Node3D.new()
			hip.position = Vector3(sx * 0.2, 0.0, -0.3 + i * 0.17)
			hip.rotation.y = sx * (0.75 - i * 0.5)
			hip.set_meta("base_yaw", hip.rotation.y)
			hip.set_meta("side", sx)
			hip.set_meta("idx", i)
			body.add_child(hip)
			var fem := Node3D.new()
			fem.rotation.z = -sx * 1.05
			hip.add_child(fem)
			var femur_len := 0.55 - absf(i - 1.5) * 0.04
			femur_len *= SP_LEG_F             # zampe lunghe e sottili, ginocchio alto sopra il corpo
			_part("spider_femur", fem, Vector3.ZERO, Vector3(SP_THIN, femur_len / 0.53, SP_THIN))
			var knee := Node3D.new()
			knee.position = Vector3(0, femur_len, 0)
			knee.rotation.z = -sx * 1.6
			fem.add_child(knee)
			_part("spider_tibia", knee, Vector3.ZERO, Vector3(SP_THIN, SP_LEG_T, SP_THIN))
			hip.set_meta("fem", fem)
			hip.set_meta("knee", knee)
			legs.append(hip)
			knees.append(knee)
	rig.scale = Vector3.ONE * 0.95
	body.position.y = 0.95
	abd.scale = Vector3.ONE * 1.1
	_tint_spider(rig)
	return {"rig": rig, "body": body, "head": head, "abd": abd, "legs": legs, "knees": knees, "fangs": fangs}

static func _tint_spider(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i)
				if m is StandardMaterial3D:
					var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					d.albedo_color = SP_TINT
					mi.set_surface_override_material(i, d)
		_tint_spider(c)


## Ex membro MDSC mutato: tuta tecnica con scritta, imbracatura, bombole e radio; pelle gonfia e venata, mani con artigli.
## Mutante della spedizione americana: modello Blender proprio con scheletro e clip (tools/blender/mutant.py ->
## assets/models/creatures/mutant.glb): idle, walk, run, attack, emerge, death, death_dumdum. Giacca softshell, zaino, radio, cappellino con lampada.
const MUTANT_PATH := "res://assets/models/creatures/mutant.glb"
## varianti: "" = spedizione (originale), cave2/cave3 = tute e giacche da grotta sporche di roccia, base1 = camice da laboratorio, base2 = tuta da base.
## Corporatura: scala del rig (larghezza, altezza) diversa per variante e leggermente a caso per ogni individuo.
const MUT_BUILD := {"": Vector2(1.0, 1.0), "cave2": Vector2(1.1, 0.97), "cave3": Vector2(1.04, 1.06), "base1": Vector2(0.93, 1.03), "base2": Vector2(1.0, 0.99)}
const MutantFlinch := preload("res://scripts/enemy/mutant_flinch.gd")
const MUTANT_ANIM := "res://assets/models/creatures/mutant_anim.glb"      # tools/blender/mutant.py ANIM=1 (mutant_anim.py)
static var _mut_anims: AnimationLibrary

static func mutant_anims() -> AnimationLibrary:
	if _mut_anims == null:
		var n := (load(MUTANT_ANIM) as PackedScene).instantiate()
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		_mut_anims = ap.get_animation_library("")
		for nm in ["idle", "guard", "walk", "run", "rush", "sit"]:
			_mut_anims.get_animation(nm).loop_mode = Animation.LOOP_LINEAR
		for nm in ["attack", "attack_b", "attack_c", "emerge", "death", "death_b", "death_dumdum", "stand"]:
			_mut_anims.get_animation(nm).loop_mode = Animation.LOOP_NONE
		n.free()
	return _mut_anims

static func mutant(variant := "") -> Dictionary:
	var rig := Node3D.new()
	rig.name = "Mutante"
	var path := MUTANT_PATH if variant == "" else MUTANT_PATH.replace(".glb", "_" + variant + ".glb")
	if not ResourceLoader.exists(path):
		path = MUTANT_PATH
	var inst := (load(path) as PackedScene).instantiate() as Node3D
	var bd: Vector2 = MUT_BUILD.get(variant, Vector2.ONE)
	rig.scale = Vector3(bd.x * randf_range(0.95, 1.06), bd.y * randf_range(0.96, 1.05), bd.x * randf_range(0.95, 1.06))
	rig.add_child(inst)
	var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
	ap.remove_animation_library("")      # Clip nuove, uguali per tutte le varianti (stesso scheletro)
	ap.add_animation_library("", mutant_anims())
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = 60.0      # oltre 60 m il mutante non si disegna
		(mi as MeshInstance3D).extra_cull_margin = 0.6
	var fl: SkeletonModifier3D = MutantFlinch.new()      # contraccolpo quando viene colpito
	(inst.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).add_child(fl)
	ap.play("idle")
	ap.seek(randf() * ap.current_animation_length)      # fase diversa per ogni mutante: niente movimenti sincronizzati
	return {"rig": rig, "ap": ap, "mutant": true, "flinch": fl}

static func ex_member() -> Dictionary:
	if ResourceLoader.exists(MUTANT_PATH):
		return mutant("cave2")      # l'ex membro del convoglio e' ora un membro infettato della spedizione americana (stesso modello del mutante)
	if not has_models():
		return ex_member_old()
	var rig := Node3D.new()
	rig.name = "ExMembro"
	var hips := Node3D.new()
	hips.name = "Corpo"
	hips.position.y = 0.95
	rig.add_child(hips)
	_part("ex_hips", hips)
	var chest := Node3D.new()
	chest.name = "Busto"
	chest.position = Vector3(0, 0.2, 0)
	chest.rotation.x = 0.42
	hips.add_child(chest)
	_part("ex_chest", chest)
	var head := Node3D.new()
	head.name = "Testa"
	head.position = Vector3(0, 0.62, -0.08)
	head.rotation.x = 0.22
	chest.add_child(head)
	_part("ex_head", head, Vector3(0, 0.1, 0))
	_eye(head, Vector3(0.08, 0.13, -0.105), 0.03, Color(0.9, 1.0, 0.45))      # occhio destro grande
	_eye(head, Vector3(-0.06, 0.1, -0.128), 0.014, Color(0.9, 1.0, 0.45))     # sinistro piccolo e basso
	var arms := []
	var elbows := []
	for sx in [-1.0, 1.0]:
		var big: bool = sx > 0.0       # il braccio destro e' ipertrofico
		var sh := Node3D.new()
		sh.position = Vector3(sx * 0.35, 0.5 if not big else 0.45, 0)
		chest.add_child(sh)
		_part("ex_uarm_big" if big else "ex_uarm", sh)
		var el := Node3D.new()
		el.position = Vector3(0, -0.48, 0)
		sh.add_child(el)
		_part("ex_farm_big" if big else "ex_farm", el, Vector3.ZERO, Vector3(sx, 1, 1))
		arms.append(sh)
		elbows.append(el)
	var legs := []
	var knees := []
	for sx in [-1.0, 1.0]:
		var hp := Node3D.new()
		hp.position = Vector3(sx * 0.12, -0.05, 0)
		hips.add_child(hp)
		_part("ex_thigh", hp, Vector3.ZERO, Vector3(sx, 1, 1))
		var kn := Node3D.new()
		kn.position = Vector3(0, -0.5, 0)
		hp.add_child(kn)
		_part("ex_shin", kn)
		legs.append(hp)
		knees.append(kn)
	return {"rig": rig, "body": hips, "chest": chest, "head": head, "arms": arms, "elbows": elbows, "legs": legs, "knees": knees}
