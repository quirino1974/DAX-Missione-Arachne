class_name Gear
extends RefCounted
const Wheels := preload("res://scripts/level/wheels.gd")
## Attrezzature di cantiere e di estrazione per le gallerie: quadri elettrici, ventilatori con condotti, bombole, taniche, casse di attrezzi,
## martelli pneumatici, perforatrici, vagoncini, pompe, casse esplosivi vuote, tavoli di servizio, estintori, cartelli, puntelli, scalette, secchi e teli.
## Origine = pavimento, fronte verso +Z locale (viene girato verso il centro della galleria). Ogni oggetto ha la sua collisione a scatola.

static func _body(p: PB, nm: String, cols: Array) -> StaticBody3D:
	var b := p.build_body(nm)
	for c in cols:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = c[1]
		cs.shape = bs
		cs.position = c[0]
		b.add_child(cs)
	return b

## scritta dipinta: Decal3D proiettato sulla superficie (nessun quad che fluttua). pos = punto sulla superficie, yaw = direzione della normale (come Label3D)
## scritta a bomboletta con mascherina (stencil): ponti nelle lettere, vernice sbavata attorno, granelli, colature, scrostature e graffi. Lavora sull'immagine renderizzata (alfa)
static func _spray_img(img: Image, sd: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var a := PackedFloat32Array()
	a.resize(w * h)
	var y0 := h
	var y1 := 0
	var colink := PackedByteArray()
	colink.resize(w)
	for y in h:
		for x in w:
			var v := img.get_pixel(x, y).a
			a[y * w + x] = v
			if v > 0.5:
				y0 = mini(y0, y)
				y1 = maxi(y1, y)
				colink[x] = 1
	if y1 <= y0:
		return
	var th := y1 - y0
	# ponti da mascherina: un taglio per lettera, orizzontale o verticale alternati
	var x := 0
	var gi := 0
	while x < w:
		if colink[x] == 1:
			var xs := x
			while x < w and colink[x] == 1:
				x += 1
			var xe := x
			if xe - xs > 8:
				var xc := (xs + xe) / 2
				if gi % 2 == 0:
					for yy in range(y0 + th * 45 / 100, y0 + th * 45 / 100 + maxi(3, th / 22)):
						for xx in range(xs, xe):
							a[yy * w + xx] = 0.0
				else:
					for yy in range(y0, y1 + 1):
						if yy < y0 + th / 3 or yy > y0 + th * 2 / 3:
							for xx in range(xc - 1, xc + maxi(2, th / 28)):
								a[yy * w + xx] = 0.0
			gi += 1
		else:
			x += 1
	# alone di vernice sfumato attorno ai segni (box blur 5x5 al 40%)
	var b := PackedFloat32Array()
	b.resize(w * h)
	for y in range(2, h - 2):
		for xx in range(2, w - 2):
			var sum := 0.0
			for dy in range(-2, 3, 2):
				for dx in range(-2, 3, 2):
					sum += a[(y + dy) * w + xx + dx]
			b[y * w + xx] = sum / 9.0
	# scrostature e granulosita'
	var n1 := FastNoiseLite.new()
	n1.seed = sd + 1
	n1.frequency = 0.05
	var n2 := FastNoiseLite.new()
	n2.seed = sd + 2
	n2.frequency = 0.7
	for y in h:
		for xx in w:
			var v := maxf(a[y * w + xx], b[y * w + xx] * 0.45)
			var cn := n1.get_noise_2d(xx, y)
			if cn > 0.3:
				v *= 0.2 + (0.5 - cn) * 0.8
			var gn := n2.get_noise_2d(xx, y)
			v *= clampf(0.78 + gn * 0.35, 0.3, 1.0)
			a[y * w + xx] = v
	# colature: gocce che scendono dal bordo basso di alcune lettere
	var drips := 0
	var tries := 0
	while drips < 4 and tries < 120:
		tries += 1
		var dx := rng.randi_range(2, w - 3)
		var dy := y0 + th / 2 + rng.randi_range(0, th / 2)
		if a[dy * w + dx] > 0.6 and a[mini(dy + 4, h - 1) * w + dx] < 0.2:
			var ln := rng.randi_range(th / 4, th * 2 / 3)
			for k in ln:
				var yy := dy + k
				if yy >= h - 1:
					break
				var fall := 0.7 * (1.0 - float(k) / float(ln))
				a[yy * w + dx] = maxf(a[yy * w + dx], fall)
				a[yy * w + dx + 1] = maxf(a[yy * w + dx + 1], fall * 0.6)
			drips += 1
	# granelli di overspray attorno
	for k in 90:
		var sx := rng.randi_range(0, w - 2)
		var sy := rng.randi_range(maxi(0, y0 - th / 4), mini(h - 2, y1 + th / 4))
		a[sy * w + sx] = maxf(a[sy * w + sx], rng.randf_range(0.25, 0.7))
	for y in h:
		for xx in w:
			img.set_pixel(xx, y, Color(1, 1, 1, clampf(a[y * w + xx], 0.0, 1.0)))

## scritta consumata: ponticelli da stencil nel cirillico (il font stencil ha solo il latino), scaglie di vernice staccata e graffi in tutte le scritte grandi
static func _wear_img(img: Image, seed_i: int, bridges: bool, lines := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var w := img.get_width()
	var h := img.get_height()
	var minx := w
	var maxx := 0
	var miny := h
	var maxy := 0
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			if img.get_pixel(x, y).a > 0.3:
				minx = mini(minx, x)
				maxx = maxi(maxx, x)
				miny = mini(miny, y)
				maxy = maxi(maxy, y)
	if maxx <= minx:
		return
	var th := (maxy - miny) / lines      # altezza di UNA riga: con l'altezza del blocco intero scaglie e graffi cancellavano le lettere delle scritte a piu' righe (VENT 4)
	var clear := func(cx: int, cy: int, rx: int, ry: int) -> void:
		for yy in range(maxi(0, cy - ry), mini(h, cy + ry + 1)):
			for xx in range(maxi(0, cx - rx), mini(w, cx + rx + 1)):
				var c := img.get_pixel(xx, yy)
				if c.a > 0.0:
					img.set_pixel(xx, yy, Color(c.r, c.g, c.b, 0.0))
	if bridges:
		var bw := maxi(2, th / 24)
		for bx in range(minx + th / 2, maxx, maxi(th * 3 / 4, 8)):
			if rng.randf() < 0.7:
				clear.call(bx + rng.randi_range(-th / 8, th / 8), (miny + maxy) / 2, bw / 2, th / 2)         # ponticello verticale
		for ln in lines:
			clear.call((minx + maxx) / 2, miny + (maxy - miny) * (2 * ln + 1) / (2 * lines) + rng.randi_range(-th / 10, th / 10), (maxx - minx) / 2, bw / 2)    # ponticello orizzontale centrale (come la O e la A dei vani stencil)
	for k in maxi(6, (maxx - minx) / 40):             # scaglie di vernice staccata
		clear.call(rng.randi_range(minx, maxx), rng.randi_range(miny, maxy), rng.randi_range(2, maxi(3, th / 10)), rng.randi_range(2, maxi(3, th / 12)))
	for k in 5:                                       # graffi sottili obliqui
		var gx := rng.randi_range(minx, maxx)
		var gy := rng.randi_range(miny, maxy)
		for t in rng.randi_range(th / 3, th):
			var xx := gx + t
			var yy := gy + t / 3
			if xx < w and yy < h and xx >= 0 and yy >= 0:
				var c := img.get_pixel(xx, yy)
				img.set_pixel(xx, yy, Color(c.r, c.g, c.b, c.a * 0.25))

## scala unica di tutte le scritte sui muri e sui cartelli: si regola qui. Si applica alle scritte con corpo >= WALL_TEXT_MIN (le targhette minuscole restano com'erano)
const WALL_TEXT_SCALE := 1.5
const WALL_TEXT_MIN := 0.055
const WALL_TEXT_MAXW := 2.9

static func text_decal(parent: Node3D, text: String, pos: Vector3, yaw: float, size: float, col: Color, depth := 0.12, spray := false, maxw := WALL_TEXT_MAXW, quad := false) -> Decal:
	var fs := 96
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_size_override("font_size", fs)
	lb.add_theme_color_override("font_color", Color.WHITE)
	var fnt: Font = load("res://assets/fonts/SairaStencilOne-Regular.ttf") if ResourceLoader.exists("res://assets/fonts/SairaStencilOne-Regular.ttf") else ThemeDB.fallback_font
	var cyr := false
	for ch in text:
		if ch.unicode_at(0) > 0x24F:
			cyr = true
		if ch.unicode_at(0) > 0x24F:      # cirillico e altri alfabeti: Liberation Sans Bold (OFL), il font stencil ha solo il latino
			fnt = load("res://assets/fonts/LiberationSans-Bold.ttf")
			break
	lb.add_theme_font_override("font", fnt)
	var ms := fnt.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs) + Vector2(0, fnt.get_height(fs) - fnt.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).y)
	if text.contains("\n"):      # piu' righe: misura della riga piu' lunga e di tutte le altezze (prima: una riga sola larghissima, si vedeva solo un pezzo della prima)
		ms = fnt.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs) + Vector2(0, lb.get_theme_constant("line_spacing") * text.count("\n"))
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.size = ms
	if size >= WALL_TEXT_MIN:
		size *= WALL_TEXT_SCALE
		var tw := ms.x * size / float(fs)
		if tw > maxw:
			size *= maxw / tw
		col = Color(col.r, col.g, col.b, maxf(col.a, 0.93))
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	var pad_y := 0.0
	if spray:
		pad_y = fnt.get_height(fs) * 0.45      # spazio sotto per le colature
	vp.size = Vector2i(int(ms.x) + 8, int(ms.y + pad_y) + 8)      # (memoria): niente potenza di due (la texture non ha mipmap ne ripetizione): meta' e meno della VRAM per ogni scritta
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	lb.position = Vector2((vp.size.x - ms.x) * 0.5, (vp.size.y - ms.y - pad_y) * 0.5)
	vp.add_child(lb)
	depth = maxf(depth, 0.22)      #una scritta a 5-10 cm dalla parete con volume di 0,1 m non la toccava e spariva (insegne della stazione di partenza)
	var d := Decal.new()
	d.name = "Scritta"
	d.set_meta("txt", text)
	var mpp := size / float(fs)
	d.size = Vector3(vp.size.x * mpp, depth, vp.size.y * mpp)
	# la scritta viene resa una volta in un SubViewport e poi copiata in una texture normale
	d.ready.connect(func() -> void:
		await d.get_tree().process_frame
		await d.get_tree().process_frame
		await d.get_tree().process_frame
		_trim_decal_depth(d)
		var img := vp.get_texture().get_image()
		if img != null and not img.is_empty():
			if spray:
				_spray_img(img, int(abs(hash(text + str(pos)))) % 100000)
			elif size >= WALL_TEXT_MIN * 1.5:
				_wear_img(img, int(abs(hash(text + str(pos)))) % 100000, cyr, text.count("\n") + 1)
			img.convert(Image.FORMAT_LA8)      # il testo e' bianco con alfa (il colore viene dal modulate): 2 byte per pixel invece di 4
			var ttx := ImageTexture.create_from_image(img)
			if quad:      # scritta su porta o pannello sottile: piano a una faccia sola (niente testo specchiato sul retro, come accade con il decal che attraversa la lamiera)
				var qm := MeshInstance3D.new()
				qm.name = "ScrittaPiano"
				var qq := QuadMesh.new()
				qq.size = Vector2(vp.size.x * mpp, vp.size.y * mpp)
				qm.mesh = qq
				var qmat := StandardMaterial3D.new()
				qmat.albedo_texture = ttx
				qmat.albedo_color = col
				qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				qmat.cull_mode = BaseMaterial3D.CULL_BACK
				qmat.roughness = 0.9
				if size >= 0.15:
					qmat.emission_enabled = true
					qmat.emission_texture = ttx
					qmat.emission = col
					qmat.emission_energy_multiplier = 0.9
				qm.material_override = qmat
				qm.position = pos
				qm.basis = Basis(Vector3.UP, yaw)
				parent.add_child(qm)
				d.visible = false
				vp.queue_free()
				return
			d.texture_albedo = ttx
			if size >= 0.15:      # scritte grandi: emissione, leggibili anche nella penombra senza torcia (colore premoltiplicato: fuori dalle lettere non emette)
				var eimg: Image = img.duplicate()
				eimg.convert(Image.FORMAT_RGBA8)
				eimg.premultiply_alpha()
				eimg.convert(Image.FORMAT_LA8)
				d.texture_emission = ImageTexture.create_from_image(eimg)
				d.emission_energy = 0.9
		vp.queue_free())
	d.modulate = col
	d.normal_fade = 0.0
	d.distance_fade_enabled = true
	d.distance_fade_begin = 28.0
	d.distance_fade_length = 8.0
	d.position = pos
	d.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	d.add_child(vp)
	parent.add_child(d)
	return d

## una scritta su una superficie sottile (porta, vetro, lamiera) con il volume che arriva al retro compare specchiata sull'altro lato: se dentro il volume c'e' una faccia rivolta al contrario del lettore, il volume si ferma dietro la faccia anteriore
static func _trim_decal_depth(d: Decal) -> void:
	if not d.is_inside_tree():
		return
	var pdir := (-d.global_transform.basis.y).normalized()
	var half := d.size.y * 0.5
	var c := d.global_position
	var sp := d.get_world_3d().direct_space_state
	var qb := PhysicsRayQueryParameters3D.create(c + pdir * half, c - pdir * half)
	qb.collide_with_areas = false
	var hb := sp.intersect_ray(qb)
	if hb.is_empty() or (hb["normal"] as Vector3).dot(pdir) < 0.5:
		return
	var start := c - pdir * half
	var qf := PhysicsRayQueryParameters3D.create(start, c + pdir * half)
	qf.collide_with_areas = false
	var hf := sp.intersect_ray(qf)
	if hf.is_empty() or (hf["normal"] as Vector3).dot(pdir) > -0.5:
		return      # nessuna faccia anteriore sicura: non si tocca (la scritta resta com'era)
	var t := start.distance_to(hf["position"]) + 0.03
	if t >= start.distance_to(hb["position"]) - 0.005:
		return
	t = clampf(t, 0.06, d.size.y)
	d.size.y = t
	d.global_position = start + pdir * (t * 0.5)

## scritta stencil consumata: decal con texture RGBA ricavata dalla tavola di Gemini (tools/stencil_decals.py), segue le ondulazioni e i rivetti della superficie
## yaw come _label (0 = leggibile da +z, PI = da -z, PI/2 = da +x); width in metri, l'altezza segue le proporzioni dell'immagine
static func stencil_decal(parent: Node3D, nm: String, pos: Vector3, yaw: float, width: float, col := Color(1, 1, 1), depth := 0.2) -> Decal:
	var tx := load("res://assets/textures/stencil/%s.png" % nm) as Texture2D
	var d := Decal.new()
	d.name = "Stencil_" + nm
	d.texture_albedo = tx
	d.size = Vector3(width, depth, width * float(tx.get_height()) / float(tx.get_width()))
	d.modulate = col
	d.normal_fade = 0.0
	d.distance_fade_enabled = true
	d.distance_fade_begin = 30.0
	d.distance_fade_length = 8.0
	d.position = pos
	d.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	parent.add_child(d)
	return d

static func _label(b: Node3D, text: String, pos: Vector3, size: float, col: Color, yaw := 0.0) -> void:
	text_decal(b, text, pos, yaw, size, col, 0.1)


const PR := "res://assets/models/props/"

## prop modellato in Blender (tools/blender/props.py) con collisioni a scatola; null se il GLB manca (si usa il modello a primitive)
static func _glb(file: String, nm: String, cols: Array) -> StaticBody3D:
	if not ResourceLoader.exists(PR + file + ".glb"):
		return null
	var b := StaticBody3D.new()
	b.name = nm
	b.add_child((load(PR + file + ".glb") as PackedScene).instantiate())
	for c in cols:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = c[1]
		cs.shape = bs
		cs.position = c[0]
		b.add_child(cs)
	return b

static func cabinet() -> StaticBody3D:
	var g := _glb("cabinet", "QuadroElettrico", [[Vector3(0, 0.7, 0), Vector3(0.8, 1.4, 0.4)]])
	if g != null:
		return g
	var p := PB.new()
	p.rbox(Vector3(0, 0.7, 0), Vector3(0.8, 1.4, 0.35), 0.03, "grey")
	p.rbox(Vector3(0, 0.7, 0.18), Vector3(0.7, 1.3, 0.03), 0.015, "lgrey")
	p.rbox(Vector3(0.27, 0.7, 0.21), Vector3(0.05, 0.25, 0.04), 0.01, "dark")
	for i in 3:
		p.rbox(Vector3(-0.2 + i * 0.1, 1.2, 0.2), Vector3(0.05, 0.05, 0.02), 0.008, ["screen_g", "screen_r", "screen_g"][i])
	p.rbox(Vector3(0, 0.12, 0.2), Vector3(0.5, 0.12, 0.02), 0.008, "yellow")
	p.rcyl(Vector3(-0.2, 1.5, -0.05), 0.02, 0.2, "dark", 1, 0.004, 6)
	var b := _body(p, "QuadroElettrico", [[Vector3(0, 0.7, 0), Vector3(0.8, 1.4, 0.4)]])
	_label(b, "400V", Vector3(0, 0.45, 0.205), 0.12, Color(0.1, 0.1, 0.1))
	return b

static func fan() -> StaticBody3D:
	var g := _glb("fan", "Ventilatore", [[Vector3(0, 0.55, -0.4), Vector3(0.9, 1.0, 2.0)]])
	if g != null:
		return g
	var p := PB.new()
	p.rbox(Vector3(0, 0.12, 0), Vector3(0.7, 0.24, 0.5), 0.03, "dark")
	p.rcyl(Vector3(0, 0.55, 0), 0.42, 0.5, "olive", 2, 0.04, 24)
	p.rcyl(Vector3(0, 0.55, 0.26), 0.3, 0.04, "dark", 2, 0.01, 16)
	for i in 6:
		p.rbox(Vector3(0, 0.55, 0.28), Vector3(0.6, 0.03, 0.01), 0.004, "dark", Vector3(0, 0, i * PI / 6))
	p.rcyl(Vector3(0, 0.55, -0.9), 0.3, 1.4, "lgrey", 2, 0.02, 20)
	for z in [-0.4, -1.1, -1.6]:
		p.rcyl(Vector3(0, 0.55, z), 0.32, 0.05, "dark", 2, 0.01, 20)
	return _body(p, "Ventilatore", [[Vector3(0, 0.55, -0.4), Vector3(0.9, 1.0, 2.0)]])

## cilindro di contenimento da laboratorio con liquido verde (Blender: PROP=plasmacell)
static func plasmacell(broken := false) -> StaticBody3D:
	var g := _glb("plasmacell_broken" if broken else "plasmacell", "CilindroContenimento", [[Vector3(0, 0.8, 0), Vector3(0.6, 1.6, 0.6)]])
	if g != null:
		return g
	var p := PB.new()
	p.rcyl(Vector3(0, 0.05, 0), 0.3, 0.1, "grey", 1, 0.01, 20)
	p.rcyl(Vector3(0, 0.8, 0), 0.18, 1.2, "green", 1, 0.01, 20)
	p.rcyl(Vector3(0, 1.45, 0), 0.22, 0.08, "steel", 1, 0.01, 20)
	return _body(p, "CilindroContenimento", [[Vector3(0, 0.8, 0), Vector3(0.6, 1.6, 0.6)]])

## microscopio da laboratorio (Blender: PROP=microscope); senza collisione, poggia sui banchi
static func microscope() -> StaticBody3D:
	var g := _glb("microscope", "Microscopio", [])
	if g != null:
		return g
	var p := PB.new()
	p.rbox(Vector3(0, 0.015, 0), Vector3(0.2, 0.03, 0.26), 0.008, "dark")
	p.rbox(Vector3(0, 0.2, 0.1), Vector3(0.05, 0.4, 0.05), 0.01, "dark")
	return _body(p, "Microscopio", [])

## ecografo su carrello (Blender: PROP=ultrasound)
static func ultrasound() -> StaticBody3D:
	var g := _glb("ultrasound", "Ecografo", [[Vector3(0, 0.7, 0.1), Vector3(0.55, 1.4, 0.75)]])
	if g != null:
		return g
	var p := PB.new()
	p.rbox(Vector3(0, 0.55, 0.1), Vector3(0.42, 0.9, 0.42), 0.02, "lgrey")
	p.rbox(Vector3(0, 1.25, 0.1), Vector3(0.46, 0.34, 0.06), 0.015, "dark")
	return _body(p, "Ecografo", [[Vector3(0, 0.7, 0.1), Vector3(0.55, 1.4, 0.75)]])

static func cylinders() -> StaticBody3D:
	var g := _glb("cylinders", "Bombole", [[Vector3(0, 0.67, 0), Vector3(0.85, 1.35, 0.3)]])
	if g != null:
		return g
	var p := PB.new()
	var prof := [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.115, 0.04), Vector2(0.115, 1.0), Vector2(0.09, 1.2), Vector2(0.03, 1.27), Vector2(0.03, 1.33), Vector2(0, 1.33)]
	var cols := ["green", "blue", "red", "yellow"]
	for i in 3:
		p.add(Geo.lathe(prof, 14), Transform3D(Basis.IDENTITY, Vector3(-0.25 + i * 0.26, 0, 0)), cols[(i + randi()) % 4])
		p.rcyl(Vector3(-0.25 + i * 0.26, 1.38, 0), 0.05, 0.06, "steel", 1, 0.01, 8)
	p.rbox(Vector3(0, 0.85, 0.13), Vector3(0.8, 0.04, 0.02), 0.005, "dark")
	return _body(p, "Bombole", [[Vector3(0, 0.67, 0), Vector3(0.85, 1.35, 0.3)]])

static func jerrycans() -> StaticBody3D:
	var p := PB.new()
	for i in 3:
		p.rbox(Vector3(-0.3 + i * 0.3, 0.25, 0), Vector3(0.3, 0.5, 0.16), 0.03, ["olive", "red", "yellow"][i])
		p.rbox(Vector3(-0.3 + i * 0.3, 0.53, 0), Vector3(0.08, 0.05, 0.1), 0.01, "dark")
		p.rbox(Vector3(-0.3 + i * 0.3 + 0.1, 0.4, 0.085), Vector3(0.08, 0.1, 0.01), 0.004, "dark")
	return _body(p, "Taniche", [[Vector3(0, 0.27, 0), Vector3(0.95, 0.55, 0.2)]])

static func tool_crate() -> StaticBody3D:
	var g := _glb("crates", "CassaAttrezzi", [[Vector3(-0.25, 0.45, 0), Vector3(1.5, 0.9, 0.6)]])
	if g != null:
		return g
	var p := PB.new()
	p.rbox(Vector3(0, 0.22, 0), Vector3(0.9, 0.44, 0.5), 0.03, "olive")
	p.rbox(Vector3(0, 0.45, 0), Vector3(0.94, 0.04, 0.54), 0.02, "dark")
	p.rbox(Vector3(0.3, 0.5, 0.0), Vector3(0.5, 0.05, 0.05), 0.01, "steel", Vector3(0, 0.3, 0))      # chiave inglese
	p.rcyl(Vector3(-0.2, 0.52, 0.1), 0.02, 0.5, "wood", 0, 0.004, 6)                                   # manico di martello
	p.rbox(Vector3(-0.42, 0.54, 0.1), Vector3(0.05, 0.1, 0.06), 0.01, "steel")
	p.rbox(Vector3(0.1, 0.1, 0.26), Vector3(0.3, 0.12, 0.01), 0.004, "yellow")
	return _body(p, "CassaAttrezzi", [[Vector3(0, 0.25, 0), Vector3(0.95, 0.5, 0.55)]])

static func jackhammer() -> StaticBody3D:
	var g := _glb("jackhammer", "MartelloPneumatico", [[Vector3(0, 0.5, 0), Vector3(0.3, 1.0, 0.3)]])
	if g != null:
		g.rotation.z = 0.12
		return g
	var p := PB.new()
	p.rcyl(Vector3(0, 0.45, 0), 0.05, 0.9, "steel", 1, 0.01, 10)
	p.rbox(Vector3(0, 0.95, 0), Vector3(0.26, 0.12, 0.09), 0.02, "dark")
	p.rbox(Vector3(0, 0.78, 0), Vector3(0.14, 0.28, 0.14), 0.03, "orange")
	p.rcyl(Vector3(0, 0.12, 0), 0.02, 0.24, "grey", 1, 0.005, 8)
	p.rcyl(Vector3(0.12, 0.6, -0.3), 0.012, 0.9, "dark", 2, 0.003, 6)   # tubo dell'aria
	var b := _body(p, "MartelloPneumatico", [[Vector3(0, 0.5, 0), Vector3(0.3, 1.0, 0.3)]])
	b.rotation.z = 0.12
	return b

static func drill() -> StaticBody3D:
	var g := _glb("drill", "Perforatrice", [[Vector3(0, 0.7, 0), Vector3(0.6, 1.4, 0.6)], [Vector3(0, 0.15, -0.6), Vector3(0.55, 0.3, 0.45)]])
	if g != null:
		return g
	var p := PB.new()
	for i in 3:
		var a := i * TAU / 3.0
		p.rcyl(Vector3(sin(a) * 0.22, 0.45, cos(a) * 0.22), 0.025, 1.0, "steel", 1, 0.005, 8)
	p.rcyl(Vector3(0, 0.9, 0), 0.06, 0.3, "orange", 1, 0.01, 12)
	p.rcyl(Vector3(0, 1.3, 0), 0.025, 0.9, "steel", 1, 0.005, 8)
	p.rbox(Vector3(0, 0.15, 0.55), Vector3(0.5, 0.3, 0.4), 0.03, "olive")
	p.rcyl(Vector3(0, 0.3, 0.3), 0.02, 0.6, "dark", 2, 0.004, 6)
	return _body(p, "Perforatrice", [[Vector3(0, 0.7, 0), Vector3(0.6, 1.4, 0.6)], [Vector3(0, 0.15, 0.55), Vector3(0.5, 0.3, 0.4)]])

static func ore_cart() -> StaticBody3D:
	var g := _glb("ore_cart", "Vagoncino", [[Vector3(0, 0.55, 0), Vector3(1.0, 0.9, 1.55)]])
	if g != null:
		Wheels.attach(g, "ore")
		return g
	var p := PB.new()
	p.rbox(Vector3(0, 0.55, 0), Vector3(0.95, 0.7, 1.5), 0.08, "rust")
	p.rbox(Vector3(0, 0.62, 0), Vector3(0.8, 0.6, 1.35), 0.04, "dark")
	for sx in [-0.4, 0.4]:
		for sz in [-0.5, 0.5]:
			p.rcyl(Vector3(sx, 0.2, sz), 0.2, 0.07, "steel", 0, 0.01, 14)
	p.rbox(Vector3(0, 0.98, 0), Vector3(0.7, 0.12, 1.2), 0.05, "grey")
	return _body(p, "Vagoncino", [[Vector3(0, 0.55, 0), Vector3(1.0, 0.9, 1.55)]])

static func pump() -> StaticBody3D:
	var p := PB.new()
	p.rbox(Vector3(0, 0.1, 0), Vector3(0.9, 0.2, 0.5), 0.03, "dark")
	p.rcyl(Vector3(-0.2, 0.42, 0), 0.2, 0.5, "blue", 0, 0.03, 18)
	p.rbox(Vector3(0.25, 0.4, 0), Vector3(0.3, 0.4, 0.35), 0.04, "grey")
	p.rcyl(Vector3(0.0, 0.75, 0), 0.05, 0.3, "steel", 1, 0.01, 8)
	p.rcyl(Vector3(0.45, 0.2, 0.4), 0.05, 0.9, "dark", 2, 0.01, 8)
	return _body(p, "Pompa", [[Vector3(0, 0.35, 0), Vector3(0.95, 0.7, 0.55)]])

static func explosives_crate() -> StaticBody3D:
	var p := PB.new()
	p.rbox(Vector3(0, 0.2, 0), Vector3(0.8, 0.4, 0.45), 0.02, "wood")
	p.rbox(Vector3(0, 0.42, 0), Vector3(0.84, 0.04, 0.49), 0.01, "wood")
	p.rbox(Vector3(0.0, 0.3, 0.226), Vector3(0.5, 0.2, 0.01), 0.004, "yellow")
	p.rbox(Vector3(0.4, 0.2, 0.0), Vector3(0.02, 0.08, 0.45), 0.005, "steel")
	var b := _body(p, "CassaEsplosiviVuota", [[Vector3(0, 0.22, 0), Vector3(0.85, 0.45, 0.5)]])
	_label(b, "EXPLOSIVES - EMPTY", Vector3(0, 0.3, 0.235), 0.07, Color(0.1, 0.1, 0.1))
	return b

static func service_table() -> StaticBody3D:
	var p := PB.new()
	p.rbox(Vector3(0, 0.82, 0), Vector3(1.3, 0.06, 0.65), 0.015, "wood")
	for sx in [-0.58, 0.58]:
		for sz in [-0.27, 0.27]:
			p.rcyl(Vector3(sx, 0.4, sz), 0.03, 0.8, "steel", 1, 0.006, 8)
	p.rbox(Vector3(-0.3, 0.92, 0), Vector3(0.28, 0.14, 0.2), 0.02, "orange")
	p.rcyl(Vector3(0.1, 0.95, 0.05), 0.07, 0.2, "yellow", 1, 0.01, 12)     # casco
	p.rbox(Vector3(0.4, 0.86, 0.0), Vector3(0.4, 0.015, 0.3), 0.004, "paper")
	p.rbox(Vector3(0.35, 0.89, 0.1), Vector3(0.12, 0.03, 0.2), 0.01, "dark")  # radio
	return _body(p, "TavoloServizio", [[Vector3(0, 0.45, 0), Vector3(1.35, 0.9, 0.7)]])

static func extinguisher() -> StaticBody3D:
	var p := PB.new()
	p.add(Geo.lathe([Vector2(0, 0), Vector2(0.075, 0), Vector2(0.09, 0.03), Vector2(0.09, 0.4), Vector2(0.05, 0.46), Vector2(0.03, 0.5), Vector2(0, 0.5)], 14), Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), "red")
	p.rbox(Vector3(0, 0.52, 0.0), Vector3(0.14, 0.04, 0.05), 0.01, "dark")
	p.rbox(Vector3(0, 0.95, 0), Vector3(0.35, 0.02, 0.02), 0.004, "dark")
	var b := _body(p, "Estintore", [[Vector3(0, 0.28, 0), Vector3(0.2, 0.56, 0.2)]])
	b.position.y = 0.0
	return b

static func prop_post() -> StaticBody3D:
	# tronco, cappello e soletta: legni modellati in Blender
	var wood = load("res://scripts/level/timber.gd").new(35)
	wood.log_beam(Vector3(0, 0.07, 0), Vector3(0, 2.6, 0), 0.2, 0.2, Vector3.BACK, Color.WHITE, 0.7)
	wood.square_beam(Vector3(-0.27, 2.63, 0), Vector3(0.27, 2.63, 0), 0.3, 0.09, Vector3.UP)
	wood.square_beam(Vector3(-0.21, 0.045, 0), Vector3(0.21, 0.045, 0), 0.3, 0.09, Vector3.UP, Color.WHITE, 0.8)
	var body := _body(PB.new(), "Puntello", [[Vector3(0, 1.3, 0), Vector3(0.25, 2.6, 0.25)]])
	wood.build(body, "PuntelloLegno", Mats.wood())
	return body

static func ladder() -> StaticBody3D:
	var p := PB.new()
	for sx in [-0.22, 0.22]:
		p.rcyl(Vector3(sx, 1.1, 0), 0.025, 2.3, "wood", 1, 0.005, 6)
	for i in 8:
		p.rcyl(Vector3(0, 0.2 + i * 0.28, 0), 0.018, 0.44, "wood", 0, 0.004, 6)
	var b := _body(p, "Scaletta", [[Vector3(0, 1.1, 0), Vector3(0.5, 2.2, 0.1)]])
	b.rotation.x = -0.18
	return b

static func bucket_tarp() -> StaticBody3D:
	var p := PB.new()
	p.add(Geo.lathe([Vector2(0, 0), Vector2(0.15, 0), Vector2(0.19, 0.3), Vector2(0.2, 0.3), Vector2(0.2, 0.0)], 14), Transform3D(Basis.IDENTITY, Vector3(0.3, 0, 0.1)), "steel")
	p.rcyl(Vector3(0.3, 0.32, 0.1), 0.2, 0.03, "dark", 1, 0.005, 14)
	p.rbox(Vector3(-0.2, 0.05, 0), Vector3(0.9, 0.1, 0.7), 0.04, "blue", Vector3(0, 0.3, 0))
	p.rbox(Vector3(-0.35, 0.14, 0.05), Vector3(0.35, 0.1, 0.3), 0.04, "blue", Vector3(0.1, 0.5, 0.15))
	return _body(p, "SeccchioETelo", [[Vector3(0, 0.15, 0), Vector3(1.0, 0.3, 0.8)]])

static var _sign_n := 0
const SIGN_POOLS := [
	["sign_danger_skull", "sign_high_voltage", "sign_no_flame", "sign_caution_step", "sign_reactor"],
	["sign_hard_hat", "sign_us_helmet", "sign_hard_hat", "sign_us_helmet"],
	["sign_exit", "sign_gallery_a", "sign_shaft_9", "sign_level_1", "sign_notice"],
]

static func wall_signs() -> Node3D:
	var n := Node3D.new()
	n.name = "Cartelli"
	n.add_to_group("wall_mount")      # Dopo la costruzione il livello li appoggia davvero alla parete (raggio verso il retro)
	n.set_meta("mount_h", 1.45)
	var old := GSigns.old_mode()
	var defs := [["sign_warn", 0.0, 1.5, 0.0], ["sign_ppe", 0.75, 1.42, 0.03], ["sign_exit", -0.8, 1.45, -0.02]]
	_sign_n += 1
	for i in 3:
		var d: Array = defs[i]
		var g: Node3D
		if old:
			g = Modern.prop_glb(d[0])
		else:
			# Modelli Blender (un solo atlas); tipo diverso a ogni gruppo, scelto con un contatore (niente cartelli tutti uguali)
			var pool: Array = SIGN_POOLS[i]
			var sid: String = pool[(_sign_n + i * 2) % pool.size()]
			g = GSigns.make(sid)
			g.name = "sign_" + sid.substr(5)
			d = [sid, [0.0, 0.8, -0.8][i], [1.45, 1.40, 1.42][i], d[3]]
			if sid == "sign_exit" or sid == "sign_gallery_a":
				d[2] = 1.5
		g.position = Vector3(d[1], d[2], 0.02)
		g.rotation.z = d[3]
		n.add_child(g)
	return n

static func by_index(i: int) -> StaticBody3D:
	match i % 14:
		0: return cabinet()
		1: return fan()
		2: return cylinders()
		3: return jerrycans()
		4: return tool_crate()
		5: return jackhammer()
		6: return drill()
		7: return service_table()      # niente vagoncini con rocce nei cunicoli: solo nella sala ampia e all'esterno
		8: return pump()
		9: return explosives_crate()
		10: return service_table()
		11: return extinguisher()
		12: return prop_post()
		_: return ladder()

static func cull(n: Node, far := 38.0) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).visibility_range_end = far
		cull(c, far)

## culling generico: i mesh piccoli (< 1.6 m) spariscono oltre `far` metri (con fade corto), cosi' non pesano a distanza
static func cull_small(n: Node, far := 45.0) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null and (c as GeometryInstance3D).visibility_range_end == 0.0:
			var sz: Vector3 = (c as MeshInstance3D).mesh.get_aabb().size
			if maxf(sz.x, maxf(sz.y, sz.z)) < 1.6 and not (c as Node).name.begins_with("Rock"):
				(c as GeometryInstance3D).visibility_range_end = far
				(c as GeometryInstance3D).visibility_range_end_margin = 4.0
		cull_small(c, far)

## Unisce i mesh statici (stesso materiale, stessa cella di griglia) in un solo MeshInstance3D: meno draw call.
## Esclusi: nodi con script tra l'oggetto e la radice, mesh con piu' superfici, mesh con visibility range, gruppo "nomerge".
static func merge_static(root: Node3D, cell := 40.0) -> int:
	var groups := {}
	var removed := 0
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not (mi.mesh is ArrayMesh) or mi.mesh.get_surface_count() != 1:
			continue
		if mi.visibility_range_end > 0.0 or mi.layers != 1 or mi.is_in_group("nomerge") or not mi.visible:
			continue
		var skip := mi.global_transform.basis.determinant() < 0.0
		var a: Node = mi.get_parent()
		while a != null and a != root:
			if a.get_script() != null or a.is_in_group("nomerge") or (a is Node3D and not (a as Node3D).visible):
				skip = true
				break
			a = a.get_parent()
		if skip or String(mi.get_parent().name).begins_with("CondottoAria"):
			continue
		var m: Material = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0)
		if m == null:
			continue
		var c := mi.global_transform * mi.mesh.get_aabb().get_center()
		var key := "%d|%d|%d|%d" % [m.get_instance_id(), int(floor(c.x / cell)), int(floor(c.z / cell)), mi.cast_shadow]
		if not groups.has(key):
			groups[key] = [m, mi.cast_shadow, []]
		groups[key][2].append(mi)
	var inv := root.global_transform.affine_inverse()
	for k in groups:
		var g: Array = groups[k]
		var list: Array = g[2]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		for mi in list:
			st.append_from((mi as MeshInstance3D).mesh, 0, inv * (mi as MeshInstance3D).global_transform)
		var out := MeshInstance3D.new()
		out.name = "Unito"
		out.mesh = st.commit()
		out.material_override = g[0]
		out.cast_shadow = g[1]
		root.add_child(out)
		for mi in list:
			(mi as Node).get_parent().remove_child(mi)
			(mi as Node).queue_free()
			removed += 1
	return removed

# ------------------------------------------------------------------ camper laboratorio (guscio esterno da Blender)
## vetri del modello: trasparenti con un po' di riflesso, senza ombre
static func glass_tweak(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if String(mi.name).contains("Vetri"):
				for i in mi.mesh.get_surface_count():
					var m := mi.mesh.surface_get_material(i)
					if m is StandardMaterial3D and String(m.resource_name).begins_with("Vetro"):
						var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
						d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						d.albedo_color = Color(0.25, 0.32, 0.38, 0.4)
						d.roughness = 0.05
						d.metallic_specular = 0.9
						mi.set_surface_override_material(i, d)
		glass_tweak(c)

## istanzia il guscio esterno con le luci esterne (LED sopra la porta e sul retro); null se il modello manca
static func _tint_meshes(n: Node, tint: Color) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i)
				if m is StandardMaterial3D and not String(m.resource_name).begins_with("Vetro"):
					var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					d.albedo_color = tint
					mi.set_surface_override_material(i, d)
		_tint_meshes(c, tint)

static func camper_shell(tint := Color(1, 1, 1)) -> Node3D:
	var glb = load("res://assets/models/vehicles/camper_mdsc.glb")
	if glb == null:
		return null
	var cm: Node3D = glb.instantiate()
	cm.name = "GuscioCamper"
	glass_tweak(cm)
	if tint != Color(1, 1, 1):
		_tint_meshes(cm, tint)
	Wheels.attach(cm, "camper")
	for def in [[Vector3(2.0, 2.4, 0.8), Color(1.0, 0.95, 0.85), 1.1, 5.5], [Vector3(0, 2.3, 4.2), Color(1.0, 0.45, 0.25), 0.6, 4.0], [Vector3(-2.0, 2.2, -0.5), Color(0.8, 0.9, 1.0), 0.5, 5.0]]:
		var l := OmniLight3D.new()
		l.position = def[0]
		l.light_color = def[1]
		l.light_energy = def[2]
		l.omni_range = def[3]
		l.shadow_enabled = false
		l.light_specular = 0.0
		cm.add_child(l)
	return cm

## camper del livello 0: guscio Blender + collisioni di pareti, tetto e pavimento, porta aperta (lato +X, z=+0.8, larga 1.15) e interno semplice
static func camper_level0() -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = "CamperCampo"
	var add := func(pos: Vector3, size: Vector3) -> void:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = pos
		b.add_child(cs)
	add.call(Vector3(-1.29, 1.5, 0), Vector3(0.12, 3.0, 7.0))
	add.call(Vector3(1.29, 1.5, -1.64), Vector3(0.12, 3.0, 3.72))      # z -3.5 .. 0.225
	add.call(Vector3(1.29, 1.5, 2.44), Vector3(0.12, 3.0, 2.25))       # z 1.375 .. 3.5
	add.call(Vector3(1.29, 2.63, 0.8), Vector3(0.12, 0.75, 1.15))      # architrave
	add.call(Vector3(0, 1.5, -3.44), Vector3(2.7, 3.0, 0.12))
	add.call(Vector3(0, 1.5, 3.44), Vector3(2.7, 3.0, 0.12))
	add.call(Vector3(0, 3.05, 0), Vector3(2.7, 0.2, 7.0))
	add.call(Vector3(0, 0.05, 0), Vector3(2.5, 0.1, 6.9))
	add.call(Vector3(1.14, 0.5, -1.78), Vector3(0.22, 1.0, 1.95))     # cofani passaruota
	add.call(Vector3(0.62, 0.5, -3.0), Vector3(0.95, 1.0, 0.6))       # cuccetta
	add.call(Vector3(0.7, 0.45, 3.0), Vector3(1.0, 0.9, 0.55))        # cucinino
	add.call(Vector3(1.6, 0.05, 0.8), Vector3(0.5, 0.1, 1.25))         # scalino
	var sh := camper_shell(Color(0.62, 0.6, 0.57))
	if sh != null:
		b.add_child(sh)
	# pavimento e interno: modello proprio (tools/blender/camper_l0_interior.py)
	var inner := (load("res://assets/models/props/camper_l0_interior.glb") as PackedScene).instantiate() as Node3D
	inner.name = "InternoCamper"
	b.add_child(inner)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.4, 0)
	lamp.light_color = Color(1.0, 0.82, 0.6)
	lamp.light_energy = 0.7
	lamp.omni_range = 5.0
	lamp.shadow_enabled = false
	b.add_child(lamp)
	return b

## quadro piatto con un'immagine (locandine, insegne, lavagna del bar, fiancate dei container): textures/gemini/<name>.png, normale verso +Z del nodo ruotato di yaw.
## emit > 0 la fa brillare (insegne al neon); shaded con luce vera altrimenti.
static func image_quad(parent: Node3D, tex_name: String, pos: Vector3, yaw: float, size: Vector2, emit := 0.0, dir := "gemini") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Img_" + tex_name
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	var m := StandardMaterial3D.new()
	var tx = load("res://assets/textures/%s/%s.png" % [dir, tex_name])
	m.albedo_texture = tx
	m.roughness = 0.85
	if emit > 0.0:
		m.emission_enabled = true
		m.emission_texture = tx
		m.emission_energy_multiplier = emit
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi
