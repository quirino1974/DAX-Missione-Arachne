extends RefCounted
## Dettagli in piu' del bagno della base: sifoni, portasapone, asciugamani ad aria, portarotoli, piastrelle cadute e crepate, cocci di specchio,
## cartello "pavimento bagnato", plafoniera che sfarfalla, presa d'aria, tracce di sangue (strisciata sulla porta del bagno aperto e trascinamento a terra).
## Si aggiunge al nodo "Bagni" costruito da Convoy._bathroom (stesse quote: parete nord z -9,4, sud z -5,0, larghezza 5,4 m).

static func place(cv: Convoy) -> void:
	if not cv.room_pts.has("bagni"):
		return
	var bt := (cv.room_pts["bagni"] as Array)[0] as Node3D
	var c: Vector3 = (cv.room_pts["bagni"] as Array)[1]
	var xe := c.x + 2.7
	var xw := c.x - 2.7
	var zn := -9.4
	var zs := -5.0
	var rs := RandomNumberGenerator.new()
	rs.seed = 1986
	var pb := PB.new()
	# sifone e tubi di alimentazione sotto ogni lavandino, portasapone a muro
	for k in 4:
		var sx := xe - 1.2 - float(k) * 1.0
		pb.cyl(Vector3(sx, 0.58, zn + 0.2), 0.022, 0.22, "steel", Vector3.ZERO, 8)
		pb.cyl(Vector3(sx, 0.47, zn + 0.14), 0.022, 0.14, "steel", Vector3(PI / 2.0, 0, 0), 8)
		pb.cyl(Vector3(sx, 0.47, zn + 0.05), 0.04, 0.02, "steel", Vector3(PI / 2.0, 0, 0), 10)
		for side in [-0.1, 0.1]:
			pb.cyl(Vector3(sx + side, 0.62, zn + 0.05), 0.008, 0.3, "rust", Vector3.ZERO, 6)
			pb.cyl(Vector3(sx + side, 0.48, zn + 0.05), 0.02, 0.02, "steel", Vector3(PI / 2.0, 0, 0), 8)
	# asciugamani ad aria sulla parete ovest, con bocchetta e pulsante
	pb.rbox(Vector3(xw + 0.09, 1.25, zn + 3.75), Vector3(0.16, 0.26, 0.24), 0.04, "white")
	pb.cyl(Vector3(xw + 0.12, 1.09, zn + 3.75), 0.04, 0.07, "steel", Vector3.ZERO, 10)
	pb.cyl(Vector3(xw + 0.175, 1.28, zn + 3.75), 0.028, 0.012, "steel", Vector3(0, 0, PI / 2.0), 10)
	# portarotoli nelle cabine, con il rotolo (uno srotolato fino a terra)
	var px: Array = [xe - 0.9, xe - 2.2, xe - 3.5, xe - 4.8]
	for k in 3:
		var x := float(px[k]) - 0.07
		pb.box(Vector3(x, 0.78, zs - 0.55), Vector3(0.05, 0.02, 0.14), "steel")
		pb.cyl(Vector3(x - 0.04, 0.74, zs - 0.55), 0.055, 0.1, "paper", Vector3(PI / 2.0, 0, 0), 12)
	pb.box(Vector3(float(px[1]) - 0.11, 0.37, zs - 0.55), Vector3(0.006, 0.74, 0.095), "paper")
	pb.box(Vector3(float(px[1]) - 0.38, 0.006, zs - 0.66), Vector3(0.55, 0.004, 0.095), "paper", Vector3(0, 0.35, 0))
	# piastrelle cadute: il buco con la malta sulla parete, i pezzi rotti a terra sotto
	for h in [[xw + 1.1, 1.35], [xe - 4.75, 0.75], [xe - 0.55, 1.55]]:
		for i in 3:
			pb.box(Vector3(float(h[0]) + float(i % 2) * 0.15, float(h[1]) + float(i / 2) * 0.15, zn + 0.008), Vector3(0.145, 0.145, 0.004), "rust" if i == 1 else "grey")
		for i in 4:
			pb.box(Vector3(float(h[0]) + rs.randf_range(-0.2, 0.3), 0.012, zn + rs.randf_range(0.55, 0.85)), Vector3(rs.randf_range(0.05, 0.13), 0.012, rs.randf_range(0.04, 0.11)), "white", Vector3(0, rs.randf() * TAU, 0))
	# crepe: spezzate sottili che partono da un punto
	for start in [Vector3(xe - 3.55, 1.85, zn + 0.009), Vector3(xw + 0.6, 1.7, zn + 0.009)]:
		var p: Vector3 = start
		for i in 7:
			var ang := -PI / 2.0 + rs.randf_range(-0.9, 0.9)
			var ln := rs.randf_range(0.09, 0.2)
			var q := p + Vector3(cos(ang), sin(ang), 0.0) * ln
			pb.box((p + q) / 2.0, Vector3(ln, 0.005, 0.003), "dark", Vector3(0, 0, ang))
			p = q
	# cocci di specchio sotto il terzo lavandino
	for i in 14:
		pb.box(Vector3(xe - 3.2 + rs.randf_range(-0.35, 0.35), 0.006, zn + rs.randf_range(0.55, 1.15)), Vector3(rs.randf_range(0.02, 0.09), 0.004, rs.randf_range(0.01, 0.06)), "glass", Vector3(0, rs.randf() * TAU, 0))
	# cartello a cavalletto "pavimento bagnato"
	var sp := Vector3(xe - 1.9, 0.0, -7.45)
	pb.box(sp + Vector3(0, 0.3, 0.085), Vector3(0.3, 0.62, 0.018), "yellow", Vector3(-0.27, 0, 0))
	pb.box(sp + Vector3(0, 0.3, -0.085), Vector3(0.3, 0.62, 0.018), "yellow", Vector3(0.27, 0, 0))
	pb.box(sp + Vector3(0, 0.6, 0), Vector3(0.14, 0.03, 0.05), "dark")
	# presa d'aria a soffitto e plafoniera
	pb.box(Vector3(xw + 1.3, 2.985, -6.2), Vector3(0.6, 0.03, 0.45), "steel")
	for i in 6:
		pb.box(Vector3(xw + 1.3, 2.965, -6.37 + float(i) * 0.068), Vector3(0.52, 0.012, 0.024), "dark")
	pb.box(Vector3(c.x, 2.96, -7.2), Vector3(1.3, 0.08, 0.24), "grey")
	for side in [-0.06, 0.06]:
		pb.cyl(Vector3(c.x, 2.9, -7.2 + side), 0.022, 1.2, "white", Vector3(0, 0, PI / 2.0), 8)
	bt.add_child(pb.build("DettagliBagni"))
	for f in [[0.0145, -0.27], [-0.0145, 0.27]]:
		cv._label(bt, "CAUTION\nWET FLOOR", sp + Vector3(0, 0.34, 0.085 if float(f[0]) > 0.0 else -0.085) + Vector3(0, 0, float(f[0])), 0.0 if float(f[0]) > 0.0 else PI, 0.045, Color(0.06, 0.05, 0.02), false, 0.28)
	var lamp := OmniLight3D.new()
	lamp.name = "PlafonieraBagni"
	lamp.light_color = Color(0.82, 0.92, 0.88)
	lamp.light_energy = 0.7
	lamp.omni_range = 5.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 16.0
	lamp.distance_fade_length = 4.0
	lamp.position = Vector3(c.x, 2.7, -7.2)
	bt.add_child(lamp)
	var tw := lamp.create_tween().set_loops()
	tw.tween_interval(2.3)
	for e in [0.1, 0.7, 0.15, 0.7]:
		tw.tween_property(lamp, "light_energy", e, 0.07)
	tw.tween_interval(0.9)
	tw.tween_property(lamp, "light_energy", 0.3, 0.05)
	tw.tween_property(lamp, "light_energy", 0.7, 0.3)
	# sangue: strisciata sulla parete accanto agli orinatoi e trascinamento verso il bagno aperto
	_decal(bt, "SangueMuroBagni", "blood_smear", Vector3(xw + 2.0, 0.95, zs - 0.02), Vector3(0, 0, -1), Vector2(0.34, 1.0), 0.0)
	var bx := (float(px[1]) + float(px[2])) / 2.0
	_decal(bt, "SangueTrascinato", "blood_drag", Vector3(bx + 0.35, 0.01, -6.75), Vector3.UP, Vector2(0.75, 1.8), 2.75)
	_decal(bt, "ImpronteBagni", "blood_prints", Vector3(bx + 1.0, 0.01, -7.55), Vector3.UP, Vector2(0.7, 1.4), -1.0)

static func _decal(parent: Node3D, nm: String, tex: String, pos: Vector3, nrm: Vector3, size: Vector2, turn: float) -> void:
	var d := Decal.new()
	d.name = nm
	d.texture_albedo = load("res://assets/textures/decals/%s.png" % tex)
	d.size = Vector3(size.x, 0.12, size.y)
	d.normal_fade = 0.4
	var basis := Basis.IDENTITY
	if absf(nrm.y) < 0.9:
		var right := Vector3.UP.cross(nrm).normalized()
		basis = Basis(right, nrm, right.cross(nrm))
	d.transform = Transform3D(basis.rotated(nrm, turn), pos)
	parent.add_child(d)
	if tex.begins_with("blood_"):
		preload("res://scripts/render/blood_fx.gd").reg(d)
