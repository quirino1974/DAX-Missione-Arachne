extends RefCounted
## Prova dei cadaveri: dopo la costruzione del bunker l'eroe va davanti a ogni "Cadavere_*" (con la torcia, flag --torchon) e fa 2 foto + misura fps.
## Il punto di vista e' scelto tra 16 posizioni attorno al corpo: la prima con visuale libera (raggio fisico dalla testa al corpo e dal corpo alla testa).
## Uso: DAX_NODOG=1 godot ... -- --level=1 --opendoors --torchon --nohud --cadtest=<cartella>   (parte a 14 s dall'avvio, vedi main.gd)

static func _clear(main: Node, a: Vector3, b: Vector3) -> bool:
	var sp: PhysicsDirectSpaceState3D = main.get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.collision_mask = 0xFFFFF
	return sp.intersect_ray(q).is_empty()

static func run(main: Node, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var cv: Node = main.level.convoy
	var bodies: Array = (cv.get("level") if cv.get("level") != null else cv).find_children("Cadavere_*", "Node3D", true, false)
	print("CADTEST corpi ", bodies.size())
	# CAD_VIEWS_IN=<file> rifa le foto dagli stessi punti di vista (foto "prima", con --nostorycorpses); CAD_VIEWS_OUT=<file> li salva
	var vin := OS.get_environment("CAD_VIEWS_IN")
	if vin != "" and FileAccess.file_exists(vin):
		for ln in FileAccess.get_file_as_string(vin).split("\n", false):
			var pf := ln.split("|")
			var pp := pf[1].split(",")
			main.player.teleport(Vector3(float(pp[0]), float(pp[1]), float(pp[2])), float(pf[2]), float(pf[3]))
			await main.get_tree().create_timer(1.6).timeout
			main.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, pf[0]])
			print("CADTEST prima ", pf[0], " fps ", Engine.get_frames_per_second())
		return
	var vout := OS.get_environment("CAD_VIEWS_OUT")
	var vtxt := ""
	verify(cv, func(n: String, c: bool): print("SELFTEST ", "OK   " if c else "FAIL ", n))
	var idx := 0
	for b in bodies:
		var bn := b as Node3D
		var gp := bn.global_position
		var ctr := gp + Vector3(0, 0.25, 0)
		var found: Array = []
		var only := OS.get_environment("CADONLY")      # prova: solo i corpi il cui nome contiene una di queste parole (separate da virgola)
		if only != "":
			var hit := false
			for w in only.split(","):
				if String(bn.name).contains(w):
					hit = true
			if not hit:
				idx += 1
				continue
		if bn.position.x > 60.0 and bn.position.x < 73.0:
			# sala di controllo: stretta cabina lungo X, l'eroe sta dentro, ai due lati del corpo
			var pb := bn.get_parent() as Node3D
			for off in [Vector3(-1.7, 0, 0.15), Vector3(1.4, 0, 0.15)]:
				var hp0: Vector3 = gp + pb.global_transform.basis * off
				hp0.y = gp.y + 0.15
				found.append([hp0, 0.0])
		for dist in ([] if found.size() > 0 else [2.1, 1.7, 1.3, 1.0]):
			for k in 16:
				var ang := float(k) * TAU / 16.0
				var hp := gp + Vector3(sin(ang), 0, cos(ang)) * float(dist)
				hp.y = gp.y + 0.15
				var eye := hp + Vector3(0, 1.6, 0)
				if _clear(main, eye, ctr) and _clear(main, ctr + Vector3(0, 0.6, 0), eye):
					found.append([hp, ang])
					if found.size() >= 2:
						break
			if found.size() >= 2:
				break
		print("CADTEST ", idx, " ", bn.name, " viste libere ", found.size())
		for vi in found.size():
			var hp2: Vector3 = found[vi][0]
			var dd := ctr - (hp2 + Vector3(0, 1.6, 0))
			main.player.teleport(hp2, atan2(-dd.x, -dd.z), atan2(dd.y, Vector2(dd.x, dd.z).length()))
			await main.get_tree().create_timer(1.6).timeout
			main.get_viewport().get_texture().get_image().save_png("%s/cad_%d_%d.png" % [dir, idx, vi])
			vtxt += "cad_%d_%d|%f,%f,%f|%f|%f\n" % [idx, vi, hp2.x, hp2.y, hp2.z, atan2(-dd.x, -dd.z), atan2(dd.y, Vector2(dd.x, dd.z).length())]
			print("CADTEST ", idx, " ", vi, " ", bn.name, " pos ", gp, " fps ", Engine.get_frames_per_second())
		idx += 1
	if vout != "":
		var vf := FileAccess.open(vout, FileAccess.WRITE)
		vf.store_string(vtxt)
		vf.close()

## controlli del selftest: 7 corpi Blender, appoggiati al pavimento, di dimensioni umane, con decal di sangue e (per la spedizione) oggetti accanto
static func verify(cv: Node, check: Callable) -> void:
	var bodies: Array = (cv.get("level") if cv.get("level") != null else cv).find_children("Cadavere_*", "Node3D", true, false)
	check.call("cadaveri: almeno i 7 corpi del bunker con modello Blender nostro (cad_*.glb)", bodies.size() >= 7)
	var ok_floor := true
	var ok_size := true
	var ok_blood := true
	var ok_props := true
	var info := ""
	for b in bodies:
		var bb := b as Node3D
		var box := AABB()
		var first := true
		for mi in bb.find_children("*", "MeshInstance3D", true, false):
			var skip := false
			var nd: Node = mi
			while nd != bb:
				if String(nd.name).begins_with("Oggetto_"):
					skip = true
				nd = nd.get_parent()
			if skip:
				continue
			var bbx: AABB = bb.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			box = bbx if first else box.merge(bbx)
			first = false
		if first or box.position.y < -0.02 or box.position.y > 0.06:
			ok_floor = false
			info += " %s y=%.2f" % [bb.name, box.position.y]
		var ln := maxf(box.size.x, box.size.z)
		var is_coc := String(bb.name).contains("bozzolo")      # Vittime avvolte in piedi o appese (fino a 3,4 m), senza sangue a decal
		if box.size.y > (3.4 if is_coc else 1.35) or ln < 0.5 or ln > 2.3:
			ok_size = false
			info += " %s dim=%s" % [bb.name, box.size]
		var par := bb.get_parent()
		var bl := par.get_children().filter(func(c): return c.name.begins_with("SangueCadavere") and (c as Node3D).global_position.distance_to(bb.global_position) < 0.05)
		if bl.is_empty() and not is_coc and not String(bb.name).contains("sgabello"):      # il morto del cabinato e i bozzoli non hanno decal di sangue
			ok_blood = false
		if String(bb.name).begins_with("Cadavere_spedizione") and bb.find_children("Oggetto_*", "Node3D", false, false).is_empty():
			ok_props = false
	check.call("cadaveri: tutti appoggiati al pavimento (nessun arto nel pavimento o sospeso)" + info, ok_floor)
	check.call("cadaveri: dimensioni umane (non oltre 1,35 m di altezza, 0,5-2,3 m di lunghezza; bozzoli in piedi o appesi fino a 3,4 m)", ok_size)
	check.call("cadaveri: decal di sangue sotto ogni corpo", ok_blood)
	check.call("cadaveri: i membri della spedizione hanno gli oggetti accanto (torcia, radio, zaino)", ok_props)
	# Corpi del racconto ambientale
	load("res://scripts/af_test.gd").verify(cv, check)
	# Mani, gomiti, piedi e testa appoggiati, misurati sulla mesh caricata
	load("res://scripts/selftest_ff.gd").verify(cv, check)
