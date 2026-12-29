class_name Modern
extends RefCounted
const Wheels := preload("res://scripts/level/wheels.gd")
## Oggetti dell'epoca moderna (2026) costruiti con mesh semplici ma curate: indizi (tablet, laptop, telefono, quaderno,
## chiavetta, tesserino, radio, registratore) e attrezzatura del campo e del convoglio. Origine = base dell'oggetto, fronte verso -Z.

# ------------------------------------------------------------------ indizi
## k = scala (gli oggetti piccoli sono ingranditi per essere visibili e raccoglibili)
static func clue_model(kind: String, k := 1.0) -> Node3D:
	var n: Node3D
	match kind:
		"tablet": n = tablet(false)
		"rugged": n = tablet(true)
		"laptop": n = laptop()
		"phone": n = phone()
		"notebook": n = notebook()
		"usb": n = usb()
		"floppy": n = floppy()
		"badge": n = badge()
		"recorder": n = recorder()
		"radio": n = radio()
		_: n = tablet(false)
	n.scale = Vector3.ONE * k
	return n

static func tablet(rugged: bool) -> Node3D:
	var p := PB.new()
	var w := 0.25
	var d := 0.17
	p.box(Vector3(0, 0.006, 0), Vector3(w, 0.012, d), "orange" if rugged else "dark")
	if rugged:
		for sx in [-1.0, 1.0]:
			p.box(Vector3(sx * (w * 0.5 + 0.012), 0.009, 0), Vector3(0.025, 0.018, d + 0.02), "dark")
		p.box(Vector3(0, 0.009, d * 0.5 + 0.012), Vector3(w, 0.018, 0.025), "dark")
		p.box(Vector3(0, 0.009, -d * 0.5 - 0.012), Vector3(w, 0.018, 0.025), "dark")
	p.box(Vector3(0, 0.0135, 0), Vector3(w - 0.03, 0.002, d - 0.03), "screen")
	# righe di testo sullo schermo
	for i in 5:
		p.box(Vector3(-0.02, 0.0152, -0.05 + i * 0.022), Vector3(0.14 - (i % 2) * 0.04, 0.001, 0.008), "white")
	p.box(Vector3(0.09, 0.0152, -0.065), Vector3(0.025, 0.001, 0.025), "screen_g")
	return p.build()

static func laptop() -> Node3D:
	var p := PB.new()
	p.box(Vector3(0, 0.01, 0.06), Vector3(0.33, 0.02, 0.22), "dark")
	p.box(Vector3(0, 0.0215, 0.09), Vector3(0.28, 0.002, 0.1), "grey")   # tastiera
	p.box(Vector3(0, 0.0215, 0.015), Vector3(0.09, 0.002, 0.05), "grey")
	# schermo inclinato
	var xf := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-100)), Vector3(0, 0.12, -0.045))
	p.boxx(xf, Vector3(0.33, 0.01, 0.22), "dark")
	p.boxx(Transform3D(xf.basis, xf * Vector3(0, 0.006, 0)), Vector3(0.3, 0.002, 0.19), "screen")
	for i in 4:
		p.boxx(Transform3D(xf.basis, xf * Vector3(-0.03, 0.0075, -0.05 + i * 0.03)), Vector3(0.16 - (i % 2) * 0.05, 0.001, 0.01), "white")
	return p.build()

static func phone() -> Node3D:
	var p := PB.new()
	p.box(Vector3(0, 0.005, 0), Vector3(0.075, 0.01, 0.155), "dark")
	p.box(Vector3(0, 0.0105, 0), Vector3(0.067, 0.001, 0.145), "screen")
	for i in 3:
		p.box(Vector3(0, 0.0118, -0.04 + i * 0.03), Vector3(0.05, 0.001, 0.014), "white")
	return p.build()

static func notebook() -> Node3D:
	var p := PB.new()
	p.box(Vector3(0, 0.008, 0), Vector3(0.16, 0.016, 0.22), "green")   # copertina
	p.box(Vector3(0.002, 0.018, 0), Vector3(0.15, 0.004, 0.21), "paper")
	for i in 7:   # spirale
		p.cyl(Vector3(-0.08, 0.012, -0.09 + i * 0.03), 0.006, 0.026, "steel", Vector3(PI / 2, 0, 0), 6)
	# foto stampate incollate
	p.box(Vector3(0.03, 0.021, -0.04), Vector3(0.07, 0.001, 0.05), "sand")
	p.box(Vector3(0.03, 0.0222, -0.04), Vector3(0.06, 0.001, 0.04), "olive")
	p.box(Vector3(0.0, 0.021, 0.05), Vector3(0.09, 0.001, 0.02), "dark")
	p.box(Vector3(0.02, 0.021, 0.08), Vector3(0.07, 0.001, 0.012), "dark")
	return p.build()

static func usb() -> Node3D:
	var p := PB.new()
	p.box(Vector3(0, 0.005, 0.02), Vector3(0.022, 0.01, 0.055), "dark")
	p.box(Vector3(0, 0.005, -0.025), Vector3(0.016, 0.006, 0.02), "steel")
	p.box(Vector3(0, 0.011, 0.03), Vector3(0.012, 0.001, 0.02), "red")
	p.box(Vector3(0, 0.002, 0.065), Vector3(0.008, 0.003, 0.05), "red")   # cordino
	p.box(Vector3(0, 0.0015, 0.0), Vector3(0.11, 0.003, 0.17), "white")   # cartoncino etichetta
	return p.build()

## dischetto floppy da 3,5 pollici (oggetto del 1992): custodia scura, otturatore metallico, etichetta bianca
static func floppy() -> Node3D:
	var p := PB.new()
	p.box(Vector3(0, 0.0015, 0), Vector3(0.09, 0.003, 0.094), "dark")
	p.box(Vector3(0.0, 0.0034, -0.027), Vector3(0.026, 0.001, 0.034), "steel")        # otturatore
	p.box(Vector3(0.0, 0.0034, 0.024), Vector3(0.062, 0.001, 0.04), "white")          # etichetta
	p.box(Vector3(0.0, 0.0038, 0.014), Vector3(0.05, 0.001, 0.004), "red")
	p.box(Vector3(0.0, 0.0038, 0.026), Vector3(0.05, 0.001, 0.003), "dark")
	return p.build()

static func badge() -> Node3D:
	var p := PB.new()
	p.box(Vector3(0, 0.002, 0), Vector3(0.056, 0.004, 0.088), "white")
	p.box(Vector3(0, 0.0045, -0.03), Vector3(0.056, 0.001, 0.02), "orange")
	p.box(Vector3(-0.012, 0.0048, -0.005), Vector3(0.022, 0.001, 0.026), "grey")   # foto
	for i in 12:   # codice a barre
		var wd := 0.001 + (i % 3) * 0.0007
		p.box(Vector3(-0.022 + i * 0.0038, 0.0048, 0.03), Vector3(wd, 0.001, 0.022), "dark")
	p.box(Vector3(0, 0.002, 0.07), Vector3(0.012, 0.002, 0.06), "blue")   # laccetto
	return p.build()

static func recorder() -> Node3D:
	var p := PB.new()
	p.box(Vector3(0, 0.011, 0), Vector3(0.05, 0.022, 0.12), "grey")
	p.box(Vector3(0, 0.0225, -0.03), Vector3(0.036, 0.002, 0.03), "screen_g")
	p.cyl(Vector3(0, 0.0235, 0.02), 0.011, 0.002, "red")
	p.box(Vector3(0, 0.0225, 0.045), Vector3(0.03, 0.002, 0.012), "dark")
	p.cyl(Vector3(0, 0.022, -0.066), 0.012, 0.012, "dark", Vector3(PI / 2, 0, 0), 8)   # microfono
	return p.build()

static func radio() -> Node3D:
	var p := PB.new()
	p.box(Vector3(0, 0.035, 0), Vector3(0.07, 0.07, 0.04), "dark")
	p.cyl(Vector3(0.02, 0.105, 0), 0.004, 0.11, "dark", Vector3.ZERO, 6)   # antenna
	p.box(Vector3(0, 0.055, 0.0205), Vector3(0.048, 0.02, 0.001), "screen_g")
	p.cyl(Vector3(-0.022, 0.078, 0), 0.01, 0.014, "orange", Vector3.ZERO, 8)
	for i in 3:
		p.box(Vector3(-0.015 + i * 0.015, 0.02, 0.0205), Vector3(0.011, 0.009, 0.001), "grey")
	return p.build()

# ------------------------------------------------------------------ cartello di sicurezza moderno (laminato su palo)
static func safety_sign(kind := "yellow") -> Node3D:
	if GSigns.old_mode():
		return prop_glb("safety_post")      # modello proprio (tools/blender/camp_gear.py)
	return GSigns.make("sign_work_closed" if kind == "yellow" else "sign_no_entry")      # Cartello su palo Blender (tools/blender/gallery_signs.py)

# ------------------------------------------------------------------ attrezzatura del campo
static func led_tripod(height := 2.2) -> Node3D:
	var n := prop_glb("led_tripod_m")      # modello proprio alto 2,2 m (tools/blender/camp_gear.py), allungato per le altezze maggiori
	n.scale = Vector3(1.0, height / 2.2, 1.0)
	return n

static func tent(w := 3.0, l := 3.6, h := 2.0, col := "khaki") -> StaticBody3D:
	# tenda modellata in Blender (telo con pieghe, pali, tiranti, brandina); scalata alle dimensioni richieste, fronte aperto su +Z
	var body := StaticBody3D.new()
	body.name = "Tenda"
	var g = load("res://assets/models/props/tent_%s.glb" % ("olive" if col == "olive" else "khaki"))
	if g != null:
		var m: Node3D = g.instantiate()
		m.scale = Vector3(w / 3.0, h / 2.0, l / 3.6)
		body.add_child(m)
	var half := w * 0.5
	for s in [-1.0, 1.0]:
		_col(body, Vector3(s * half, h * 0.5, 0), Vector3(0.1, h, l))
	_col(body, Vector3(0, h * 0.5, -l * 0.5), Vector3(w, h, 0.1))
	return body

static func _col(body: Node, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(Basis.from_euler(rot), pos)
	body.add_child(cs)

## Veicolo da file esterno (oggi nessun file presente: restituisce un corpo vuoto; i veicoli sono i modelli Blender nostri) con fronte verso -Z, materiali sporcati e collisione a scatola. sc = scala, tint = moltiplicatore colore
static func kenney(mname: String, sc := 1.0, tint := Color(0.85, 0.85, 0.8), rough := 0.62) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = mname
	var path := "res://assets/models/vehicles/%s.glb" % mname
	if not ResourceLoader.exists(path):
		return body
	var m: Node3D = load(path).instantiate()
	m.scale = Vector3.ONE * sc
	m.rotation.y = PI
	body.add_child(m)
	var out := [AABB(), false]
	_aabb(m, Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * sc), Vector3.ZERO), out)
	var bb: AABB = out[0]
	_grime(m, tint, rough)
	_col(body, bb.position + bb.size * 0.5 + Vector3(0, 0.0, 0), bb.size * Vector3(0.96, 0.9, 0.98))
	return body

## 'MDSC LAB' su entrambe le fiancate di un veicolo (dimensioni ricavate dalla scatola di collisione)
static func vehicle_decal(body: Node3D, col := Color(0.06, 0.08, 0.14)) -> void:
	var cs: CollisionShape3D = null
	for c in body.get_children():
		if c is CollisionShape3D:
			cs = c
	if cs == null:
		return
	var sz: Vector3 = (cs.shape as BoxShape3D).size
	var ctr: Vector3 = cs.position
	for sx in [-1.0, 1.0]:
		Gear.text_decal(body, "MDSC LAB", Vector3(sx * (sz.x * 0.5 / 0.96 - 0.04), ctr.y + sz.y * 0.05, ctr.z), sx * PI / 2, 0.43, col, 0.4)

static func _aabb(n: Node, xf: Transform3D, out: Array) -> void:
	for c in n.get_children():
		var cx := xf
		if c is Node3D:
			cx = xf * (c as Node3D).transform
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var a: AABB = cx * (c as MeshInstance3D).mesh.get_aabb()
			out[0] = a if not out[1] else (out[0] as AABB).merge(a)
			out[1] = true
		_aabb(c, cx, out)

## sporco e usura: tinta piu' scura e opaca, un filo di metallo; la normal map procedurale di roccia/metallo da' grana
static func _grime(n: Node, tint: Color, rough: float) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i)
				if mat is StandardMaterial3D:
					var d := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					d.albedo_color = d.albedo_color * tint
					d.roughness = rough
					d.metallic = 0.25
					d.metallic_specular = 0.5
					mi.set_surface_override_material(i, d)
		_grime(c, tint, rough)

static func suv() -> StaticBody3D:
	# fuoristrada MDSC modellato in Blender (tools/blender/suv.py): ruote, vetri, portapacchi con attrezzatura e scritte sono nel modello
	var glb = load("res://assets/models/vehicles/suv_mdsc.glb")
	if glb == null:
		return suv_old()
	var body := StaticBody3D.new()
	body.name = "Fuoristrada"
	var m: Node3D = glb.instantiate()
	m.rotation.y = PI
	Gear.glass_tweak(m)
	Wheels.attach(m, "suv")
	body.add_child(m)
	_col(body, Vector3(0, 0.95, 0), Vector3(2.0, 1.9, 4.7))
	return body

## cabine del convoglio modellate in Blender (tools/blender/cabs.py): furgone, motrice, ambulanza. Fronte verso -Z. Se il file manca: corpo vuoto (nessun modello di terzi nel progetto).
static func cab(kind: String, fallback: String, sc: float, tint: Color, size: Vector3) -> StaticBody3D:
	var glb = load("res://assets/models/vehicles/cab_%s.glb" % kind)
	if glb == null:
		var k := kenney(fallback, sc, tint, 0.6)
		vehicle_decal(k)
		return k
	var body := StaticBody3D.new()
	body.name = kind
	var m: Node3D = glb.instantiate()
	Gear.glass_tweak(m)
	Wheels.attach(m, kind)
	body.add_child(m)
	_col(body, Vector3(0, size.y * 0.5, 0), size)
	return body

static func suv_old() -> StaticBody3D:
	var body := kenney("suv", 1.5, Color(0.62, 0.66, 0.56))
	vehicle_decal(body, Color(0.95, 0.95, 0.9))
	var p := PB.new()
	# portapacchi con attrezzatura, antenna radio, barra LED, specchietti e tanica
	p.rbox(Vector3(0, 2.05, 0.1), Vector3(1.6, 0.06, 1.6), 0.02, "dark")
	p.rbox(Vector3(0.35, 2.3, 0.2), Vector3(0.7, 0.45, 0.5), 0.05, "orange")
	p.rbox(Vector3(-0.4, 2.2, 0.55), Vector3(0.7, 0.25, 0.9), 0.04, "olive")
	p.rbox(Vector3(0, 2.1, -0.7), Vector3(1.3, 0.07, 0.12), 0.02, "led")
	p.rcyl(Vector3(0.85, 2.8, 1.5), 0.012, 1.4, "dark", 1, 0.004, 6)
	p.rbox(Vector3(0.0, 1.15, 2.05), Vector3(0.35, 0.5, 0.2), 0.04, "olive")
	body.add_child(p.build("Accessori"))
	return body

static func portable_generator() -> StaticBody3D:
	if ResourceLoader.exists("res://assets/models/props/generator.glb"):
		var gb := StaticBody3D.new()
		gb.name = "GruppoElettrogeno"
		gb.add_child(prop_glb("generator"))
		_col(gb, Vector3(0.0, 0.4, 0), Vector3(0.9, 0.8, 0.62))
		return gb
	var p := PB.new()
	p.box(Vector3(0, 0.1, 0), Vector3(0.75, 0.08, 0.55), "dark")
	p.box(Vector3(0, 0.4, 0), Vector3(0.7, 0.5, 0.5), "red")
	p.box(Vector3(0, 0.67, 0), Vector3(0.5, 0.06, 0.4), "dark")
	p.box(Vector3(0, 0.4, 0.26), Vector3(0.5, 0.25, 0.02), "dark")
	p.box(Vector3(-0.15, 0.42, 0.275), Vector3(0.12, 0.08, 0.005), "screen_g")
	p.cyl(Vector3(0.22, 0.45, 0.275), 0.03, 0.02, "yellow", Vector3(PI / 2, 0, 0), 8)
	# gabbia di protezione
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			p.box(Vector3(sx * 0.37, 0.35, sz * 0.27), Vector3(0.03, 0.7, 0.03), "steel")
	p.box(Vector3(0, 0.72, 0), Vector3(0.78, 0.03, 0.03), "steel")
	p.cyl(Vector3(0.45, 0.25, -0.05), 0.12, 0.45, "orange", Vector3(PI / 2, 0, 0), 10)   # tanica
	var body := p.build_body("GruppoElettrogeno")
	_col(body, Vector3(0.05, 0.4, 0), Vector3(1.0, 0.8, 0.6))
	return body

static func table_with_laptop() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "TavoloCampo"
	var tg = load("res://assets/models/props/camp_table.glb")      # modello proprio (tools/blender/camp_table.py)
	if tg != null:
		body.add_child(tg.instantiate())
	_col(body, Vector3(0, 0.4, 0), Vector3(1.5, 0.8, 0.75))
	# laptop, radio, tazza, mappa e cuffie
	var lp := laptop()
	lp.scale = Vector3.ONE * 1.5
	lp.position = Vector3(-0.35, 0.77, 0.05)
	body.add_child(lp)
	var pp := PB.new()
	pp.box(Vector3(0.1, 0.775, 0.1), Vector3(0.55, 0.004, 0.4), "paper")   # mappa
	pp.box(Vector3(0.1, 0.78, 0.1), Vector3(0.3, 0.003, 0.003), "red")
	pp.cyl(Vector3(0.55, 0.82, 0.2), 0.04, 0.09, "white", Vector3.ZERO, 10)
	pp.box(Vector3(0.45, 0.8, -0.15), Vector3(0.18, 0.06, 0.12), "orange")   # cassetta pronto soccorso
	pp.box(Vector3(0.45, 0.835, -0.15), Vector3(0.05, 0.01, 0.12), "white")
	body.add_child(pp.build())
	var rd := radio()
	rd.scale = Vector3.ONE * 2.0
	rd.position = Vector3(-0.1, 0.77, -0.2)
	body.add_child(rd)
	return body

## casse moderne al posto dei bauli: contenitore militare in lamiera, cassa di trasporto in plastica rinforzata, valigia stagna arancio.
## Dimensione di base ~0,75 x 0,5 x 0,5 m (chi la usa applica la scala). Solo geometria, senza collisione.
## bidone dell'olio (modello Blender); variante a rotazione tra blu, verde, grigio
static var _drum_n := 0
static func oil_drum(variant := "") -> Node3D:
	if variant == "":
		variant = ["blue", "green", "grey", "blue", "green"][_drum_n % 5]
		_drum_n += 1
	var g = load("res://assets/models/props/oildrum_%s.glb" % variant)
	return g.instantiate() if g != null else Node3D.new()

## lampada LED industriale da miniera (modello Blender ledlamp) con striscia LED emissiva
static var _led_mat: StandardMaterial3D
static var _led_off: StandardMaterial3D
static func led_lamp(lit := true) -> Node3D:
	var n := Node3D.new()
	var g = load("res://assets/models/props/ledlamp.glb")
	if g != null:
		n.add_child(g.instantiate())
	if _led_mat == null:
		_led_mat = StandardMaterial3D.new()
		_led_mat.albedo_color = Color(0.9, 0.95, 1.0)
		_led_mat.emission_enabled = true
		_led_mat.emission = Color(0.85, 0.93, 1.0)
		_led_mat.emission_energy_multiplier = 3.0
		_led_off = StandardMaterial3D.new()
		_led_off.albedo_color = Color(0.5, 0.52, 0.55)
	if ResourceLoader.exists("res://assets/models/props/led_tube.glb"):      # Tubo LED proprio (tools/blender/pista_a/led_tube.py), al posto della scatola
		var tube := (load("res://assets/models/props/led_tube.glb") as PackedScene).instantiate() as Node3D
		tube.position = Vector3(0, -0.04, 0.27)
		for tm in tube.find_children("*", "MeshInstance3D", true, false):
			(tm as MeshInstance3D).material_override = _led_mat if lit else _led_off
			(tm as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(tube)
		return n
	var bm := BoxMesh.new()
	bm.size = Vector3(0.58, 0.014, 0.05)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = Vector3(0, -0.04, 0.27)
	mi.material_override = _led_mat if lit else _led_off
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n

## istanza di un prop Blender da assets/models/props (nodo vuoto se manca)
static func prop_glb(nm: String) -> Node3D:
	var g = load("res://assets/models/props/%s.glb" % nm)
	return g.instantiate() if g != null else Node3D.new()

static func crate_visual(mname: String) -> Node3D:
	var p := PB.new()
	var col := "olive"
	var accent := "yellow"
	match mname:
		"Crate_Metal":
			col = "grey"
			accent = "orange"
		"Chest_Wood":
			col = "orange"
			accent = "dark"
	var w := 0.75
	var h := 0.5
	var d := 0.5
	p.rbox(Vector3(0, h * 0.5, 0), Vector3(w, h, d), 0.025, col)
	p.rbox(Vector3(0, h * 0.62, 0), Vector3(w + 0.012, 0.025, d + 0.012), 0.008, "dark")           # linea del coperchio
	for sx in [-1.0, 1.0]:
		p.rbox(Vector3(sx * (w * 0.5 - 0.035), h * 0.5, 0), Vector3(0.07, h + 0.02, d + 0.02), 0.012, "dark")   # paraspigoli
		for sz in [-1.0, 1.0]:
			p.rbox(Vector3(sx * w * 0.5, h * 0.9, sz * d * 0.5), Vector3(0.04, 0.04, 0.04), 0.01, "dark")
	for sx in [-0.22, 0.22]:        # chiusure a leva sul fronte
		p.rbox(Vector3(sx, h * 0.62, d * 0.5 + 0.012), Vector3(0.1, 0.12, 0.03), 0.008, "steel")
	p.rbox(Vector3(0, h + 0.012, 0), Vector3(w * 0.8, 0.018, d * 0.8), 0.006, "dark")                # nervature del coperchio
	for k in 3:
		p.rbox(Vector3((k - 1) * 0.2, h + 0.03, 0), Vector3(0.05, 0.03, d * 0.7), 0.01, col)
	p.rbox(Vector3(0, h * 0.82, d * 0.5 + 0.008), Vector3(0.34, 0.12, 0.012), 0.004, accent)         # fascia di segnalazione
	p.rbox(Vector3(0, h * 0.45, d * 0.5 + 0.008), Vector3(0.16, 0.06, 0.01), 0.003, "paper")          # etichetta
	for sz in [-1.0, 1.0]:          # maniglie laterali
		p.rbox(Vector3(w * 0.5 + 0.02, h * 0.7, sz * 0.12), Vector3(0.03, 0.05, 0.05), 0.008, "dark")
		p.rbox(Vector3(-w * 0.5 - 0.02, h * 0.7, sz * 0.12), Vector3(0.03, 0.05, 0.05), 0.008, "dark")
	return p.build("CassaModerna")

static func jerrycan() -> StaticBody3D:
	var jb := StaticBody3D.new()
	jb.name = "Tanica"
	jb.add_child(prop_glb("jerrycan"))
	_col(jb, Vector3(0, 0.25, 0), Vector3(0.35, 0.5, 0.18))
	return jb

static func crate_case(size := Vector3(0.8, 0.45, 0.5), col := "orange") -> StaticBody3D:
	if col == "orange" and ResourceLoader.exists("res://assets/models/props/case.glb"):
		var cb := StaticBody3D.new()
		cb.name = "Valigia"
		var cm := prop_glb("case")
		cm.scale = Vector3(size.x / 0.9, size.y / 0.45, size.z / 0.6)
		cb.add_child(cm)
		_col(cb, Vector3(0, size.y * 0.5, 0), size)
		return cb
	var p := PB.new()
	p.box(Vector3(0, size.y * 0.5, 0), size, col)
	p.box(Vector3(0, size.y + 0.01, 0), Vector3(size.x * 0.9, 0.02, size.z * 0.9), "dark")
	p.box(Vector3(0, size.y * 0.7, size.z * 0.5 + 0.01), Vector3(0.12, 0.05, 0.02), "grey")
	for sx in [-1.0, 1.0]:
		p.box(Vector3(sx * size.x * 0.3, size.y + 0.04, 0), Vector3(0.03, 0.03, size.z * 0.6), "dark")
	var body := p.build_body("Valigia")
	_col(body, Vector3(0, size.y * 0.5, 0), size)
	return body

static func water_cistern() -> StaticBody3D:
	if ResourceLoader.exists("res://assets/models/props/cistern.glb"):
		var cb := StaticBody3D.new()
		cb.name = "Cisterna"
		cb.add_child(prop_glb("cistern"))
		var ccs := CollisionShape3D.new()
		var csh := CylinderShape3D.new()
		csh.radius = 1.34
		csh.height = 2.7
		ccs.shape = csh
		ccs.position.y = 1.35
		cb.add_child(ccs)
		return cb
	var p := PB.new()
	p.cyl(Vector3(0, 1.3, 0), 1.3, 2.6, "sand", Vector3.ZERO, 20)
	p.cyl(Vector3(0, 2.62, 0), 0.9, 0.12, "dark", Vector3.ZERO, 16)
	p.cyl(Vector3(0.9, 0.5, 1.1), 0.05, 0.9, "steel", Vector3(PI / 2, 0, 0), 8)
	var body := p.build_body("Cisterna")
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 1.32
	sh.height = 2.6
	cs.shape = sh
	cs.position.y = 1.3
	body.add_child(cs)
	return body


## Ragnatela d'angolo: ventaglio di fili radiali con archi cedenti, semitrasparente. Il vertice e' l'angolo in alto a sinistra del quad.
static var _web_tex: ImageTexture
static func cobweb(size: float, seed_: int = 1) -> MeshInstance3D:
	if _web_tex == null:
		var n := 256
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var rays := 7
		for r in rays:
			var ang := (float(r) / (rays - 1)) * PI * 0.5 + rng.randf_range(-0.05, 0.05)
			var d := Vector2(cos(ang), sin(ang))
			for t in range(0, n * 14 / 10):
				var p := d * float(t)
				var x := int(p.x)
				var y := int(p.y)
				if x >= 0 and x < n and y >= 0 and y < n:
					img.set_pixel(x, y, Color(1, 1, 1, 0.85))
		for ring in range(1, 9):
			var rad := float(ring) * 27.0
			var steps := 400
			for k in steps:
				var a := float(k) / steps * PI * 0.5
				var sag := 1.0 - 0.14 * sin(a * 2.0)          # l'arco cede verso il vertice tra due fili
				var p := Vector2(cos(a), sin(a)) * rad * sag
				var x := int(p.x)
				var y := int(p.y)
				if x >= 0 and x < n and y >= 0 and y < n:
					img.set_pixel(x, y, Color(1, 1, 1, 0.55))
		_web_tex = ImageTexture.create_from_image(img)
	var mi := MeshInstance3D.new()
	mi.name = "Ragnatela"
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	qm.center_offset = Vector3(size * 0.5, -size * 0.5, 0)
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = _web_tex
	m.albedo_color = Color(0.82, 0.82, 0.78, 1)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation.z = deg_to_rad(float(seed_ % 4) * 90.0)
	return mi


## Rete metallica a maglia romboidale: pannello tra due pali, segue il terreno. Texture generata una volta sola.
static var _chain_tex: ImageTexture
static func chainlink_panel(a: Vector3, b: Vector3, h: float) -> MeshInstance3D:
	if _chain_tex == null:
		var n := 128
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var c := Color(0.62, 0.64, 0.66, 0.9)
		for i in n:
			for t in [0, 1]:
				for w in 2:
					var x := (i + w) % n
					var y := (i if t == 0 else n - 1 - i)
					img.set_pixel(x, y, c)
					img.set_pixel(x, (y + n / 2) % n, c)
		_chain_tex = ImageTexture.create_from_image(img)
	var len := a.distance_to(b)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := len / 0.5
	var v := h / 0.5
	var verts := [a, b, b + Vector3(0, h, 0), a + Vector3(0, h, 0)]
	var uvs := [Vector2(0, v), Vector2(u, v), Vector2(u, 0), Vector2(0, 0)]
	for idx in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uvs[idx])
		st.add_vertex(verts[idx])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = _chain_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.metallic = 0.6
	m.roughness = 0.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
