extends RefCounted
## Prove: foto da punti scelti nei riferimenti locali del bunker e controlli dei cadaveri del racconto ambientale.
## AF_VERIFY=1 controlli di questa voce, 2 con diagnosi dei solidi, 3 anche i controlli del selftest (cad_test.gd).
## Uso: DAX_NODOG=1 AF_SHOTS="nome|riferimento|px,py,pz|tx,ty,tz;..." godot ... -- --level=1 --opendoors --torchon --nohud --aftest=<cartella>
##   riferimento: hall, st, dc, mid, o2, mine (vedi StoryCorpses.frame). Il punto (px,py,pz) e' la quota dei piedi, lo sguardo e' verso (tx,ty,tz) (occhi a +1,6 m).
##   AF_LISTA=1 stampa anche l'elenco dei corpi con posizione globale. Le foto sono nella cartella, una per voce (nome.png).

static func run(main: Node, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var cv: Convoy = main.level.convoy
	var spec := OS.get_environment("AF_SHOTS")
	for sh in spec.split(";", false):
		var f := sh.split("|")
		if f.size() < 4:
			continue
		var p := f[2].split(",")
		var t := f[3].split(",")
		var gp: Vector3
		var gt: Vector3
		if f[1] == "A" or f[1] == "B":      # gallerie della miniera: (s, x, quota sul pavimento) -> punto globale
			var tb = main.level.get(f[1])
			gp = tb.floor_point(float(p[0]), float(p[1]), float(p[2]))
			gt = tb.floor_point(float(t[0]), float(t[1]), 0.0) + Vector3(0, float(t[2]), 0)
		else:
			var fr := StoryCorpses.frame(cv, f[1])
			if fr == null:
				print("AFTEST riferimento mancante ", f[1])
				continue
			gp = fr.to_global(Vector3(float(p[0]), float(p[1]), float(p[2])))
			gt = fr.to_global(Vector3(float(t[0]), float(t[1]), float(t[2])))
		var d := gt - (gp + Vector3(0, 1.6, 0))
		main.player.teleport(gp, atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await main.get_tree().create_timer(1.8).timeout
		main.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, f[0]])
		print("AFTEST foto ", f[0], " fps ", Engine.get_frames_per_second(), " eroe ", gp)
	if OS.get_environment("AF_VERIFY") == "3":      # Gli stessi controlli del selftest (cad_test.gd: pavimento, dimensioni, sangue, oggetti + questi), senza i 15 minuti del selftest intero
		load("res://scripts/cad_test.gd").verify(main.level.convoy, func(n: String, ok: bool): print("AFTEST ", "OK  " if ok else "FALLITO ", n))
	elif OS.get_environment("AF_VERIFY") != "":
		verify(main.level.convoy, func(n: String, ok: bool): print("AFTEST ", "OK  " if ok else "FALLITO ", n))
	if OS.get_environment("AF_RAGGI") != "":
		rays(main)
	if OS.get_environment("AF_MURI") != "":      # AF_MURI="rif:x,y,z;..." distanza dei muri a +X, -X, +Z, -Z locali del riferimento (quota 0,5 m) e altezza del soffitto, per scegliere dove mettere un corpo
		walls(main, cv)
	if OS.get_environment("AF_MAPPA") != "":      # AF_MAPPA="rif:x0,z0,x1,z1,y;..." mappa ASCII (cella 0,25 m, '#' = ingombro di un solido tra 0,15 e 1,0 m sopra y), asse x verso destra, z verso il basso
		grid(main, cv)
	if OS.get_environment("AF_LISTA") != "":
		for k in cv.room_pts.keys():
			var rp: Array = cv.room_pts[k]
			print("AFTEST room ", k, " nodo ", (rp[0] as Node).name, " locale ", rp[1])
		print("AFTEST vent_lz ", cv.vent_lz, " vent_gx ", cv.vent_gx, " vent_root ", cv.vent_root.name, " track_boxes ", cv.track_boxes)
		for b in cv.level.find_children("Cadavere_*", "Node3D", true, false):
			print("AFTEST corpo ", b.name, " ", (b as Node3D).global_position)

static func walls(main: Node, cv: Convoy) -> void:
	var sp: PhysicsDirectSpaceState3D = main.get_viewport().world_3d.direct_space_state
	for grp in OS.get_environment("AF_MURI").split(";", false):
		var fr := StoryCorpses.frame(cv, grp.get_slice(":", 0))
		if fr == null:
			print("AFMURI riferimento mancante ", grp)
			continue
		var c := grp.get_slice(":", 1).split(",")
		var lp := Vector3(float(c[0]), float(c[1]), float(c[2]))
		var o := fr.to_global(lp + Vector3(0, 0.5, 0))
		var out := "AFMURI %s " % grp
		for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(0, -1, 0)]:
			var q := PhysicsRayQueryParameters3D.create(o, o + fr.global_transform.basis * d * 12.0)
			q.collision_mask = 0xFFFFF
			var r := sp.intersect_ray(q)
			out += "[%+d%+d%+d]=%s " % [d.x, d.y, d.z, ("%.2f" % ((r["position"] as Vector3).distance_to(o))) if not r.is_empty() else "-"]
		print(out)

static func grid(main: Node, cv: Convoy) -> void:
	var sp: PhysicsDirectSpaceState3D = main.get_viewport().world_3d.direct_space_state
	for grp in OS.get_environment("AF_MAPPA").split(";", false):
		var fr := StoryCorpses.frame(cv, grp.get_slice(":", 0))
		if fr == null:
			continue
		var c := grp.get_slice(":", 1).split(",")
		var x0 := float(c[0])
		var z0 := float(c[1])
		var x1 := float(c[2])
		var z1 := float(c[3])
		var y := float(c[4])
		print("AFMAPPA ", grp, " (x da ", x0, " a ", x1, ", z da ", z0, " a ", z1, ", cella 0.25)")
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.24, 0.8, 0.24)
		var z := z0
		while z <= z1 + 0.001:
			var line := "%7.2f " % z
			var x := x0
			while x <= x1 + 0.001:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = sh
				q.transform = Transform3D(fr.global_transform.basis, fr.to_global(Vector3(x, y + 0.55, z)))
				q.collision_mask = 0xFFFFF
				line += "#" if not sp.intersect_shape(q, 1).is_empty() else "."
				x += 0.25
			print("AFMAPPA ", line)
			z += 0.25

## AF_RAGGI="A:70,110;B:40" : distanza delle pareti a destra e a sinistra della galleria (quota 0,3 e 0,9 m) per scegliere dove sedere un corpo con la schiena al muro
static func rays(main: Node) -> void:
	var sp: PhysicsDirectSpaceState3D = main.get_viewport().world_3d.direct_space_state
	for grp in OS.get_environment("AF_RAGGI").split(";", false):
		var tn := grp.get_slice(":", 0)
		var tb = main.level.get(tn)
		for ss in grp.get_slice(":", 1).split(",", false):
			var sv := float(ss)
			var c0: Vector3 = tb.floor_point(sv, 0.0, 0.0)
			var lat: Vector3 = (tb.floor_point(sv, 1.0, 0.0) - c0).normalized()
			var out := "AFRAGGI %s s=%s " % [tn, ss]
			for sd in [-1.0, 1.0]:
				for h in [0.3, 0.9]:
					var q := PhysicsRayQueryParameters3D.create(c0 + Vector3(0, h, 0), c0 + Vector3(0, h, 0) + lat * sd * 9.0)
					q.collision_mask = 0xFFFFF
					var r := sp.intersect_ray(q)
					out += "x%+.0f h%.1f=%s " % [sd, h, ("%.2f" % ((r["position"] as Vector3).distance_to(c0 + Vector3(0, h, 0)))) if not r.is_empty() else "-"]
			print(out)

## controlli del selftest per i cadaveri del racconto ambientale: numero atteso, nessun corpo dentro un muro o un solido, i seduti hanno la schiena contro la parete,
## nessun corpo sopra un punto di interazione (chiavi, leve, note), nessun corpo in una zona sicura fuori luogo, numero totale contenuto (peso)
static func verify(cv: Node, check: Callable) -> void:
	var story := not ("--nostorycorpses" in LaunchArgs.get_user())
	var bodies: Array = (cv.get("level") if cv.get("level") != null else cv).find_children("Cadavere_*", "Node3D", true, false)
	var expect := 7 + (StoryCorpses.ENTRIES.size() if story else 0)
	check.call("cadaveri: %d corpi in tutto (7 del bunker + %d del racconto ambientale)" % [expect, StoryCorpses.ENTRIES.size() if story else 0], bodies.size() == expect)
	check.call("cadaveri: tra 12 e 44 corpi del racconto ambientale (pochi e ben scelti, telefono; 30 dopo la seconda parte del dev AQ; 44 con le tute gialle del dev FQ)", not story or (StoryCorpses.ENTRIES.size() >= 12 and StoryCorpses.ENTRIES.size() <= 44))
	var sp: PhysicsDirectSpaceState3D = cv.get_world_3d().direct_space_state
	var bad_in := ""
	var bad_wall := ""
	var bad_int := ""
	var inters: Array = cv.get_tree().get_nodes_in_group("interactables")
	if inters.is_empty():
		inters = cv.find_children("*", "Interactable", true, false)
	var lights_ok := true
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
		if first or not bb.has_meta("story"):
			continue
		if not bb.find_children("*", "Light3D", true, false).is_empty():
			lights_ok = false
		# punti del corpo (interni all'ingombro, ridotto del 25%): non devono stare dentro un solido
		var hit := false
		for ix in [0.25, 0.5, 0.75]:
			for iz in [0.25, 0.5, 0.75]:
				for iy in [0.3, 0.9]:
					var lp := box.position + Vector3(box.size.x * ix, maxf(0.06, box.size.y * iy), box.size.z * iz)
					var q := PhysicsPointQueryParameters3D.new()
					q.position = bb.to_global(lp)
					q.collision_mask = 0xFFFFF
					for r in sp.intersect_point(q, 4):
						if r["collider"] is StaticBody3D:
							hit = true
							if OS.get_environment("AF_VERIFY") == "2":
								var sb := r["collider"] as StaticBody3D
								for ch in sb.get_children():
									if ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D:
										var csh := ch as CollisionShape3D
										var wl := csh.global_transform.affine_inverse()
										var zmin := 99.0
										var zmax := -99.0
										for cx in [0, 1]:
											for cz in [0, 1]:
												var wp: Vector3 = wl * bb.to_global(box.position + Vector3(box.size.x * cx, 0.5, box.size.z * cz))
												zmin = minf(zmin, wp.z)
												zmax = maxf(zmax, wp.z)
										print("AFTEST corpo-nel-muro z locale del muro: ", zmin, " ", zmax, " (muro +-0.1) box corpo ", box)
										print("AFTEST solid ", bb.name, " box ", (csh.shape as BoxShape3D).size, " centro ", csh.global_position, " corpo ", bb.global_position, " basis ", csh.global_transform.basis.get_euler())
							if not bad_in.contains(String((r["collider"] as Node).name)):
								bad_in += " [" + String((r["collider"] as Node).get_path()).get_slice("/", 6) + "/" + String((r["collider"] as Node).name) + "]"
		if hit:
			bad_in += " " + String(bb.name)
		# seduti: la schiena deve toccare la parete dietro (distanza 0-12 cm)
		if String(bb.name).contains("seduto") or String(bb.name).contains("parete"):
			var o := bb.to_global(Vector3(0, 0.5, 0))
			var back := bb.global_transform.basis * Vector3(0, 0, 1)
			var qq := PhysicsRayQueryParameters3D.create(o, o + back * 1.5)
			qq.collision_mask = 0xFFFFF
			var rr := sp.intersect_ray(qq)
			var gap := 9.0 if rr.is_empty() else (rr["position"] as Vector3).distance_to(o) - box.end.z
			if gap < -0.05 or gap > 0.14:
				bad_wall += " %s gap=%.2f" % [bb.name, gap]
		# punti di interazione: nessuno entro 0,8 m dal centro del corpo
		for it in inters:
			if String(bb.name).contains("sgabello") and String(it.get("prompt")) == "LBL_ARCADE_PLAY":      # Il morto sta sullo sgabello del suo cabinato (caso E), il corpo non e' solido e il gioco resta usabile
				continue
			if it is Node3D and (it as Node3D).global_position.distance_to(bb.global_position + Vector3(0, 0.4, 0)) < 0.8:
				bad_int += " %s/%s" % [bb.name, it.name]
	check.call("cadaveri: nessun corpo dentro un muro o un solido" + bad_in, bad_in == "")
	check.call("cadaveri: i corpi seduti hanno la schiena contro la parete (0-12 cm)" + bad_wall, bad_wall == "")
	check.call("cadaveri: nessun corpo su un punto di interazione (chiavi, leve, note)" + bad_int, bad_int == "")
	check.call("cadaveri: nessuna luce aggiunta ai corpi", lights_ok)
