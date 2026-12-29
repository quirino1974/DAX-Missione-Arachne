class_name AaTest
extends RefCounted
## Prove: porte e cartelli della galleria.
## Dal selftest: `await AaTest.doors(self_selftest)`. Da solo con le foto: godot ... -- --aatest=<cartella> (parte quando il convoglio e' costruito, vedi main.gd).

static var fails := 0
static var photo_dir := ""
static var rows: Array = []

static func check(name: String, cond: bool) -> void:
	print("SELFTEST ", "OK   " if cond else "FAIL ", name)
	if not cond:
		fails += 1

static func _shot(main: Node, nm: String) -> void:
	if photo_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(photo_dir)
	main.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [photo_dir, nm])

static func _wait(main: Node, s: float) -> void:
	await main.get_tree().create_timer(s).timeout

static func _phys(main: Node, n := 2) -> void:
	for i in n:
		await main.get_tree().physics_frame

## AABB dei mesh dell'anta nello spazio locale dell'anta (esclude il collider)
static func _leaf_aabb(leaf: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in leaf.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).findn("_frame") >= 0:
			continue      # Il glb dell'anta del reattore contiene anche i pezzi del telaio (7,4 m): non fanno parte dell'anta
		var xf := Transform3D.IDENTITY
		var nd: Node = mi
		while nd != null and nd != leaf:
			xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		var bb: AABB = xf * (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	return box

static func _body_of(leaf: Node3D) -> AnimatableBody3D:
	for c in leaf.get_children():
		if c is AnimatableBody3D and c.name == "AntaSolida":
			return c
	return null

## centro globale e asse sottile (globale, orizzontale) del collider dell'anta
static func _collider_frame(leaf: Node3D, meta: Dictionary) -> Dictionary:
	var sz: Vector3 = meta["size"]
	var ctr: Vector3 = meta["center"]
	var gx := leaf.global_transform
	var axes := [gx.basis.x.normalized(), gx.basis.y.normalized(), gx.basis.z.normalized()]
	var dims := [sz.x * gx.basis.x.length(), sz.y * gx.basis.y.length(), sz.z * gx.basis.z.length()]
	# asse sottile = quello piu' corto tra i due piu' orizzontali
	var best := -1
	for i in 3:
		var a: Vector3 = axes[i]
		if absf(a.y) > 0.7:
			continue
		if best < 0 or float(dims[i]) < float(dims[best]):
			best = i
	var n: Vector3 = axes[best]
	n.y = 0.0
	return {"center": gx * ctr, "n": n.normalized(), "thin": float(dims[best]), "size": Vector3(dims[0], dims[1], dims[2]), "base_y": (gx * ctr).y - sz.y * gx.basis.y.length() / 2.0, "top_y": (gx * ctr).y + sz.y * gx.basis.y.length() / 2.0}

## raggi sull'anta: 4 altezze x 3 posizioni, dall'esterno verso l'esterno attraverso lo spessore, sul mesh visibile dell'anta. Ritorna [colpiti, totali]
static func _ray_leaf(main: Node, leaf: Node3D, pl_rid: RID) -> Array:
	var space := (main.level as Node3D).get_world_3d().direct_space_state
	var bb := _leaf_aabb(leaf)
	if bb.size == Vector3.ZERO:
		return [0, 0]
	var sz := bb.size
	var ax := 0
	for i in 3:
		if sz[i] < sz[ax]:
			ax = i
	var o := [0, 1, 2]
	o.erase(ax)
	var vert := -1
	for i in o:
		var bas := leaf.global_transform.basis
		var col: Vector3 = bas.x if i == 0 else (bas.y if i == 1 else bas.z)
		if absf(col.normalized().y) > 0.7:
			vert = i
	if vert < 0:
		vert = o[1]
	var hor: int = o[0] if o[1] == vert else o[1]
	var hit := 0
	var tot := 0
	for fy in [0.12, 0.38, 0.62, 0.88]:
		for fx in [0.2, 0.5, 0.8]:
			var lp := bb.position + Vector3.ZERO
			lp[vert] = bb.position[vert] + bb.size[vert] * float(fy)
			lp[hor] = bb.position[hor] + bb.size[hor] * float(fx)
			lp[ax] = bb.position[ax] + bb.size[ax] * 0.5
			var dir_l := Vector3.ZERO
			dir_l[ax] = 1.0
			var gp: Vector3 = leaf.global_transform * lp
			var gd: Vector3 = (leaf.global_transform.basis * dir_l).normalized()
			var half := bb.size[ax] * 0.5 * leaf.global_transform.basis.get_scale()[ax] + 0.45
			var q := PhysicsRayQueryParameters3D.create(gp - gd * half, gp + gd * half)
			q.collision_mask = 1
			q.exclude = [pl_rid]
			tot += 1
			if not space.intersect_ray(q).is_empty():
				hit += 1
	return [hit, tot]

## stand-in a scatola o capsula o sfera mosso a passi: true se arriva in fondo senza urtare. kind: hero (capsula 0,3 x 1,7), rex (scatola 0,5 x 0,9 x 1,0), drone (sfera 0,25 a quota alta)
static var blockers := {}

static func _stand_path(space_owner: Node3D, kind: String, start: Vector3, dir: Vector3, length: float, base_y: float, pl_rid: RID, height := 1.5) -> bool:
	var b := CharacterBody3D.new()
	var plb := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("player") as PhysicsBody3D
	if plb != null:
		b.add_collision_exception_with(plb)
	b.collision_layer = 0
	b.collision_mask = 1
	var cs := CollisionShape3D.new()
	if kind == "hero":
		var c := CapsuleShape3D.new()
		c.radius = 0.3
		c.height = 1.7
		cs.shape = c
		cs.position = Vector3(0, 0.85 + 0.04, 0)
	elif kind == "rex":
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.5, 0.9, 1.0)
		cs.shape = bs
		cs.position = Vector3(0, 0.46 + 0.04, 0)
	else:
		var sp := SphereShape3D.new()
		sp.radius = 0.25
		cs.shape = sp
		cs.position = Vector3(0, height, 0)
	b.add_child(cs)
	space_owner.add_child(b)
	b.global_position = Vector3(start.x, base_y, start.z)
	b.look_at(b.global_position + dir, Vector3.UP)      # davanti = -Z locale = verso dir
	var ok := true
	var steps := int(length / 0.05)
	for i in steps:
		var col := b.move_and_collide(dir * 0.05)
		if col != null:
			ok = false
			var cn := col.get_collider() as Node
			if cn != null:
				blockers[String(cn.get_path()) + " @" + str(cn.global_position.snapped(Vector3.ONE * 0.01)) + " k=" + str(col.get_collider_shape_index())] = true      # diagnosi: chi ostruisce il varco
			break
	b.queue_free()
	return ok

## larghezza libera del varco (m): si prova a passare con la capsula dell'eroe a scarti laterali di 5 cm; si prende l'intervallo continuo piu' largo
static func _free_width(owner: Node3D, kind: String, center: Vector3, n: Vector3, base_y: float, pl_rid: RID, height := 1.5) -> Array:
	var t := n.cross(Vector3.UP).normalized()
	var good: Array = []
	var offs: Array = []
	var x := -1.6
	while x <= 1.6001:
		offs.append(x)
		x += 0.05
	for off in offs:
		var st: Vector3 = center + t * float(off) - n * 1.5
		good.append(_stand_path(owner, kind, st, n, 3.0, base_y, pl_rid, height))
	var best := 0
	var cur := 0
	var best_c := 0.0
	var cur_s := 0.0
	var best_mid := 0.0
	for i in good.size():
		if good[i]:
			if cur == 0:
				cur_s = float(offs[i])
			cur += 1
			if cur > best:
				best = cur
				best_mid = (cur_s + float(offs[i])) / 2.0
		else:
			cur = 0
	return [best, best_mid]

static func doors(main: Node, st: Node = null) -> void:
	var cv: Convoy = main.level.convoy
	var pl: Node3D = main.player
	var pl_rid: RID = (pl as CollisionObject3D).get_rid()
	var gs := Engine.get_main_loop() as SceneTree
	var by_name := {}
	var order: Array = []
	for lf in gs.get_nodes_in_group(DoorSolid.GROUP):
		var m: Dictionary = lf.get_meta("aa_door")
		if not by_name.has(m["name"]):
			by_name[m["name"]] = []
			order.append(m["name"])
		(by_name[m["name"]] as Array).append(lf)
	print("AADOOR porte censite: ", order.size())
	cv.lab_power = true
	cv.station_power = true
	cv.office_key = true
	cv.lab_sector_key = true
	var out_rows: Array = []
	var bad_total := 0
	var shot_n := 0
	for nm in order:
		var leaves: Array = by_name[nm]
		var m0: Dictionary = (leaves[0] as Node3D).get_meta("aa_door")
		var type_s := String(m0["type"])
		var auto := type_s.begins_with("scorrevole a vetro automatica") or type_s.begins_with("porta stagna")
		# stato prima: chiusa (con close_fn se serve)
		for lf in leaves:
			var mm: Dictionary = (lf as Node3D).get_meta("aa_door")
			if (mm["close"] as Callable).is_valid():
				(mm["close"] as Callable).call()
		if not auto:
			await _phys(main)
		# misura del varco con l'anta chiusa
		var cen := Vector3.ZERO
		var nn := Vector3.ZERO
		var base_y := 0.0
		var top_y := 0.0
		for lf in leaves:
			var fr := _collider_frame(lf, (lf as Node3D).get_meta("aa_door"))
			cen += fr["center"]
			nn += fr["n"] * (1.0 if (fr["n"] as Vector3).dot((leaves[0] as Node3D).global_transform.basis.z) >= 0.0 or true else -1.0)
			base_y = fr["base_y"]
			top_y = fr["top_y"]
		cen /= float(leaves.size())
		var nrm := _collider_frame(leaves[0], (leaves[0] as Node3D).get_meta("aa_door"))["n"] as Vector3
		# sul pavimento: base dell'anta chiusa (le porte stagne/vetro hanno la base a ~0,06)
		var floor_y := minf(base_y, cen.y - 1.0)
		if auto:
			floor_y = base_y - 0.0
		var before_blocked := false
		if not auto:
			var wb: Array = _free_width(main.level, "hero", cen, nrm, floor_y, pl_rid)
			before_blocked = int(wb[0]) < 12      # meno di 0,6 m libero con l'anta chiusa
		else:
			pl.global_position = cen + nrm * 6.0
			await _phys(main)
			var wb2: Array = _free_width(main.level, "hero", cen, nrm, floor_y, pl_rid)
			before_blocked = int(wb2[0]) < 12
		# apertura
		if auto:
			var gl := false
			for e in cv.gl_doors:
				if (e[1] == leaves[0]) or (e[2] == leaves[0]):
					gl = true
			pl.global_position = cen + Vector3(0, 0.1, 0) + nrm * 1.0
			for k in 4:
				if gl:
					cv._glass_doors_step(pl, 1.0)
				else:
					cv._en_door_step(pl, 1.0)
			await _phys(main)
		else:
			for lf in leaves:
				var mm2: Dictionary = (lf as Node3D).get_meta("aa_door")
				if (mm2["open"] as Callable).is_valid():
					(mm2["open"] as Callable).call()
			await _phys(main, 3)
		# raggi sull'anta aperta
		var h := 0
		var t := 0
		var rbad := ""
		for lf in leaves:
			var r := _ray_leaf(main, lf, pl_rid)
			h += int(r[0])
			t += int(r[1])
			if int(r[0]) < int(r[1]):
				rbad += " %s %d/%d" % [lf.name, int(r[0]), int(r[1])]
		if auto:
			pl.global_position = cen + Vector3(0, 0.1, 0) + nrm * 3.0      # eroe lontano dal sensore? no: la porta resta aperta solo con l'eroe vicino
		# varco libero
		var pdir: Vector3 = nrm
		if auto:
			pl.global_position = cen + nrm * 1.0
			for k in 2:
				if cv.gl_doors.size() > 0:
					cv._glass_doors_step(pl, 1.0)
				cv._en_door_step(pl, 1.0)
			await _phys(main)
		blockers.clear()
		var fh: Array = _free_width(main.level, "hero", cen, pdir, floor_y, pl_rid)
		if int(fh[0]) == 0:
			print("AADOOR bloccata ", nm, " da: ", blockers.keys().slice(0, 10), " centro ", cen, " n ", pdir)
		var fr2: Array = _free_width(main.level, "rex", cen, pdir, floor_y, pl_rid)
		var fd: Array = _free_width(main.level, "drone", cen, pdir, floor_y, pl_rid, 1.5)
		var wh := 0.3 * 2.0 + 0.05 * float(int(fh[0]) - 1) if int(fh[0]) > 0 else 0.0
		var wr := 0.5 + 0.05 * float(int(fr2[0]) - 1) if int(fr2[0]) > 0 else 0.0
		var wd := 0.5 + 0.05 * float(int(fd[0]) - 1) if int(fd[0]) > 0 else 0.0
		# l'anta e' ostacolo per Rex e Moschito: stand-in lanciato contro il centro dell'anta (dal lato libero) deve urtare
		var obst_rex := true
		var obst_drone := true
		for lf in leaves:
			var fr3 := _collider_frame(lf, (lf as Node3D).get_meta("aa_door"))
			var cn: Vector3 = fr3["center"]
			var nn3: Vector3 = fr3["n"]
			if fr3["top_y"] < 2.0 and false:
				pass
			var yb: float = fr3["base_y"]
			var rex_ok := not _stand_path(main.level, "rex", Vector3(cn.x, 0, cn.z) - nn3 * 1.2, nn3, 2.4, yb, pl_rid)
			var hh: float = clampf(0.5 * (fr3["base_y"] + fr3["top_y"]) - yb, 0.3, 1.5)
			var dr_ok := not _stand_path(main.level, "drone", Vector3(cn.x, 0, cn.z) - nn3 * 1.2, nn3, 2.4, yb, pl_rid, hh)
			if not rex_ok:
				obst_rex = false
			if not dr_ok:
				obst_drone = false
		var ok_rays := t > 0 and h == t
		var ok_gap := wh >= 0.8 and wr >= 0.7 and wd >= 0.6
		var ok_obs := obst_rex and obst_drone
		var good := ok_rays and ok_gap and ok_obs
		if not good:
			bad_total += 1
		check("porta %s (%s): anta solida %d/%d raggi, varco eroe %.2f Rex %.2f Moschito %.2f m, anta ostacolo per Rex %s e Moschito %s%s" % [nm, type_s, h, t, wh, wr, wd, str(obst_rex), str(obst_drone), rbad], good)
		out_rows.append([nm, type_s, String(m0["before"]) + (", varco bloccato" if before_blocked else ", varco libero"), "aperta: raggi sull'anta %d/%d, varco libero eroe %.2f m (serve 0,80), Rex %.2f m, Moschito %.2f m; anta ostacolo per Rex %s, per Moschito %s" % [h, t, wh, wr, wd, "si" if obst_rex else "NO", "si" if obst_drone else "NO"], good, cen, nrm, leaves])
		# foto (solo con cartella): le prime porte aperte
		if photo_dir != "" and shot_n < 12:
			var side_t := nrm.cross(Vector3.UP).normalized()
			var lf0: Node3D = leaves[0]
			var fr4 := _collider_frame(lf0, lf0.get_meta("aa_door"))
			var lc: Vector3 = fr4["center"]
			var toward_leaf := (lc - cen)
			toward_leaf.y = 0
			var sgn := 1.0 if toward_leaf.dot(side_t) >= 0.0 else -1.0
			if toward_leaf.length() < 0.2:
				sgn = 1.0
			var cam_pos := cen - nrm * 2.0 - side_t * sgn * 0.1 + Vector3(0, 0.1, 0)
			cam_pos.y = floor_y + 0.15
			var look := (lc * 0.6 + cen * 0.4) - cam_pos
			look.y = 0
			pl.teleport(cam_pos, atan2(-look.x, -look.z), 0.0)
			var dg := gs.get_first_node_in_group("dog999") as Node3D
			if dg != null:
				dg.global_position = cen - nrm * 1.3 + side_t * (-sgn) * 0.15 + Vector3(0, 0.3, 0)
			var dr := gs.get_first_node_in_group("drone") as Node3D
			if dr != null:
				dr.global_position = cen - nrm * 0.9 + side_t * (-sgn) * 0.35 + Vector3(0, 1.5, 0)
			if auto:
				for k in 2:
					cv._glass_doors_step(pl, 1.0)
					cv._en_door_step(pl, 1.0)
			await _wait(main, 0.6)
			_shot(main, "porta_%02d_%s" % [shot_n, String(nm).validate_filename().replace(" ", "_")])
			shot_n += 1
		# si lascia la porta com'era: richiusa quando possibile
		for lf in leaves:
			var mm3: Dictionary = (lf as Node3D).get_meta("aa_door")
			if (mm3["close"] as Callable).is_valid() and String(mm3["before"]) == "chiusa":
				(mm3["close"] as Callable).call()
	check("porte: tutte le %d porte con ante registrate hanno l'anta solida da aperta, il varco libero e l'anta come ostacolo per i droni" % order.size(), bad_total == 0 and order.size() >= 20)
	rows = out_rows
	_write_table(cv, order.size(), bad_total)

static func _write_table(cv: Convoy, n: int, bad: int) -> void:
	var path := ProjectSettings.globalize_path("res://docs/TABELLA_PORTE.md")
	var old := ""
	if FileAccess.file_exists(path):
		old = FileAccess.get_file_as_string(path)
		var k := old.find("\n## Porte con ante")
		if k >= 0:
			old = old.substr(0, k)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(old.rstrip("\n") + "\n")
	f.store_line("")
	f.store_line("## Porte con ante: anta solida da aperta (selftest AaTest.doors, %s)" % Time.get_datetime_string_from_system())
	f.store_line("Metodo: per ogni porta si porta l'anta nello stato chiuso, si misura il varco con una capsula dell'eroe (r 0,3 m, h 1,7 m) fatta passare a scarti di 5 cm, poi si APRE la porta (stessa apertura del gioco, blocco di chiusura compreso; per le automatiche il passo del sensore con l'eroe vicino) e si lanciano 12 raggi (4 altezze x 3 posizioni) attraverso lo spessore del mesh dell'anta: ogni raggio deve colpire un solido. Poi varco libero per eroe (capsula), Rex (scatola 0,5 x 0,9 x 1,0 m, come il suo collider) e Moschito (sfera r 0,25 m); infine Rex e Moschito lanciati contro l'anta devono urtarla. Totale %d, fallite %d. Le ante hanno un AnimatableBody3D a scatola sottile figlio del nodo che ruota/scorre (scripts/level/door_solid.gd): segue il movimento per costruzione." % [n, bad])
	f.store_line("")
	f.store_line("| Porta | Tipo | Stato prima | Stato dopo (aperta) | Esito |")
	f.store_line("|---|---|---|---|---|")
	for r in rows:
		f.store_line("| %s | %s | %s | %s | %s |" % [r[0], r[1], r[2], r[3], "OK" if r[4] else "FALLITA"])
	f.close()

## --------------------------------------------------------------- cartelli della galleria
static func _sign_groups(main: Node) -> Array:
	var out: Array = []
	var gs := Engine.get_main_loop() as SceneTree
	for n in gs.get_nodes_in_group("wall_mount"):
		if n is Node3D and String(n.name).begins_with("Cartell") and main.level.is_ancestor_of(n) and (n as Node3D).is_visible_in_tree():
			out.append(n)
	return out

static func _photo_front(main: Node, nd: Node3D, nm: String, dist := 1.7) -> void:
	var pl: Node3D = main.player
	var o := nd.global_position
	var front := nd.global_transform.basis.z
	front.y = 0.0
	front = front.normalized()
	var pos := o + front * dist
	var fl := (main.level.convoy as Node3D) if false else null
	var rq := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 2.0, 0), pos + Vector3(0, -3.0, 0))
	rq.collision_mask = 1
	var hit := (main.level as Node3D).get_world_3d().direct_space_state.intersect_ray(rq)
	if not hit.is_empty():
		pos.y = (hit["position"] as Vector3).y + 0.15
	else:
		pos.y = o.y + 0.15
	var d := o - pos
	d.y = 0.0
	pl.teleport(pos, atan2(-d.x, -d.z), deg_to_rad(4.0))
	await _wait(main, 0.8)
	_shot(main, nm)

static func _fps(main: Node, secs: float) -> float:
	var acc := 0.0
	var n := 0
	var t := 0.0
	while t < secs:
		await _wait(main, 0.25)
		t += 0.25
		acc += Engine.get_frames_per_second()
		n += 1
	return acc / float(maxi(n, 1))

static func signs(main: Node, st: Node = null) -> void:
	var old := GSigns.old_mode()
	var gs := Engine.get_main_loop() as SceneTree
	if not old:
		var ids := GSigns.ids()
		check("cartelli: il file Blender ha %d tipi (servono almeno 14)" % ids.size(), ids.size() >= 14)
		var mats := {}
		var tris_max := 0
		for id in ids:
			var n := GSigns.make(String(id))
			var mi := n.get_node("Modello") as MeshInstance3D
			for sidx in mi.mesh.get_surface_count():
				mats[mi.mesh.surface_get_material(sidx)] = true
			tris_max = maxi(tris_max, mi.mesh.get_faces().size() / 3)
			n.free()
		check("cartelli: un solo materiale condiviso da tutti i tipi (atlas), trovati %d" % mats.size(), mats.size() == 1)
		check("cartelli: nessun cartello oltre 4500 triangoli (max %d)" % tris_max, tris_max <= 4500)
		var lights := 0
		var kinds := {}
		var navs := 0
		for g in _sign_groups(main):
			for l in g.find_children("*", "Light3D", true, false):
				lights += 1
			for ch in g.get_children():
				if ch.get_child_count() > 0 and String(ch.name).begins_with("sign_"):
					kinds[String(ch.name)] = true
					if String(ch.name).begins_with("sign_dir_") or ch.name == "sign_reactor" or ch.name == "sign_shaft_9":
						navs += 1
		check("cartelli: nessuna luce aggiuntiva per cartello (%d)" % lights, lights == 0)
		check("cartelli: almeno 8 tipi diversi montati nella galleria (%d: %s)" % [kinds.size(), ", ".join(kinds.keys())], kinds.size() >= 8)
		check("cartelli: indicazioni (direzione, pozzo, reattore) presenti nella galleria (%d)" % navs, navs >= 3)
		check("cartelli: la distanza di visibilita' e' impostata (%.0f m)" % GSigns.VIS_END, GSigns.VIS_END > 10.0)
	# foto: i primi gruppi di cartelli visti dall'eroe con la torcia
	var gr := _sign_groups(main)
	for cn in main.level.find_children("Cartello_clue*", "StaticBody3D", true, false):      # cartelli degli indizi (su palo) e cartello di fine lavori
		gr.append((cn as Node3D).get_parent())
	var cf: Node = main.level.find_child("CartelloFine", true, false)
	if cf != null:
		gr.append(cf)
	print("AASIGN gruppi visibili: ", gr.size(), " modo ", "PRIMA" if old else "DOPO")
	if photo_dir != "":
		var k := 0
		for g in gr:
			if k >= 14:
				break
			await _photo_front(main, g, "cartelli_%s_%02d" % ["prima" if old else "dopo", k])
			k += 1
		# fps in galleria A (stesso punto prima e dopo)
		var f := await _fps(main, 4.0)
		print("AAFPS %s %.1f" % ["PRIMA" if old else "DOPO", f])
		if not old:
			for g in gr:
				for ch in g.get_children():
					if String(ch.name).begins_with("sign_dir_") or ch.name == "sign_reactor" or ch.name == "sign_shaft_9" or ch.name == "sign_notice":
						await _photo_front(main, ch as Node3D, "cartello_%s" % String(ch.name), 1.5)

static func run(main: Node, dir: String) -> void:
	photo_dir = dir
	DirAccess.make_dir_recursive_absolute(dir)
	await _wait(main, 2.0)
	var mode := "all"
	for a in LaunchArgs.get_user():
		if String(a).begins_with("--aamode="):
			mode = String(a).substr(9)
	if mode == "pairs":      # Confronto 1 a 1 prima/dopo: stessi punti dell'eroe (sei gruppi di cartelli a parete + sei punti di indicazione), foto pair_NN_prima|dopo
		var tag := "prima" if GSigns.old_mode() else "dopo"
		var pk := 0
		var grs: Array = []
		for n in main.level.find_children("Cartelli", "Node3D", true, false):
			grs.append(n)
		for n in grs:
			if pk >= 6 or not (n as Node3D).visible:
				continue
			await _photo_front(main, n as Node3D, "pair_%02d_%s" % [pk, tag], 1.9)
			pk += 1
		var lv = main.level
		for e in [["A", 22.0, 1.0], ["A", 49.0, -1.0], ["A", 110.0, -1.0], ["A", 150.0, -1.0], ["B", 50.0, 1.0], ["B", 80.0, -1.0]]:
			var t = lv.tubes[e[0]]
			var sd: float = e[2]
			var w: float = t.wr(e[1]) if sd > 0.0 else t.wl(e[1])
			var wx := (minf(w, 3.2) - 0.12) * sd
			var wp: Vector3 = t.floor_point(e[1], wx, 0.0)
			var hp: Vector3 = t.floor_point(e[1], wx - sd * 1.9, 0.15)
			var d := wp - hp
			d.y = 0.0
			(main.player as Node3D).teleport(hp, atan2(-d.x, -d.z), deg_to_rad(4.0))
			await _wait(main, 0.8)
			_shot(main, "pair_%02d_%s" % [pk, tag])
			pk += 1
		print("ADPAIRS ", tag, " ", pk)
	if mode == "convoy":      # Foto dei cartelli Blender che sostituiscono le scritte del convoglio (cunicolo energia, sigillo, sala campioni, nido, quadri, porta reattore)
		var k := 0
		for n in main.level.convoy.find_children("sign_*", "Node3D", true, false):
			if n.get_child_count() == 0 or n.get_node_or_null("Modello") == null:
				continue
			var nm := String(n.name)
			if nm.begins_with("safety_post"):
				continue
			await _photo_front(main, n as Node3D, "cv_%02d_%s" % [k, nm], 2.4)
			k += 1
		print("ADCONVOY cartelli fotografati: ", k)
	if mode == "all" or mode == "signs":
		await signs(main)
	if mode == "all" or mode == "doors":
		await doors(main)
