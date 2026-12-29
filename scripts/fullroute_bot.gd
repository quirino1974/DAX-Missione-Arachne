extends "res://scripts/route_bot.gd"
## Percorso completo a piedi: dal campo al finale usando solo i comandi del giocatore. Avvio: --fullroute [--frmode=dump|map].
## Navigazione nel convoglio: A* 3D a richiesta sulla fisica (capsula dell'eroe), nessuna mappa scritta a mano.

var CELL := 0.4
var cap_r := 0.34
var cv: Convoy
var plan_ignore_glass := true
var plan_ignore_doors := true
var plan_exp := 0
var plan_ext := [1e9, -1e9, 1e9, -1e9]
var _caps := CapsuleShape3D.new()

func _ex_rids() -> Array[RID]:
	var out: Array[RID] = []
	out.append(pl.get_rid())
	for g in ["enemies", "dog999", "drone"]:
		for n in get_tree().get_nodes_in_group(g):
			if n is CollisionObject3D:
				out.append((n as CollisionObject3D).get_rid())
	if plan_ignore_glass:
		for lf in get_tree().get_nodes_in_group("aa_door_leaf"):
			var m: Dictionary = lf.get_meta("aa_door")
			if plan_ignore_doors or String(m["type"]).begins_with("scorrevole a vetro"):
				for ch in (lf as Node).get_children():
					if ch is CollisionObject3D:
						out.append((ch as CollisionObject3D).get_rid())
				if lf is CollisionObject3D:
					out.append((lf as CollisionObject3D).get_rid())
	if plan_ignore_doors:
		for n in get_tree().get_nodes_in_group("interactables"):
			if n.prompt == "LBL_SIDE_DOOR" and n.get_parent() != null:
				for ch in n.get_parent().get_children():
					if ch is StaticBody3D:
						for cc in ch.get_children():
							if cc is CollisionShape3D and (cc as CollisionShape3D).shape is BoxShape3D:
								var bs: Vector3 = ((cc as CollisionShape3D).shape as BoxShape3D).size
								if bs.y > 2.0 and bs.y < 3.0 and minf(bs.x, bs.z) < 0.35 and maxf(bs.x, bs.z) < 2.6:
									out.append((ch as CollisionObject3D).get_rid())
	return out

## quota del pavimento a (lx,lz) locali al convoglio, partendo da y_ref (locale): raggio verso il basso
func _floor_y(ds: PhysicsDirectSpaceState3D, lx: float, lz: float, y_ref: float, ex: Array[RID]) -> float:
	var a := cv.to_global(Vector3(lx, y_ref + 0.75, lz))
	var b := cv.to_global(Vector3(lx, y_ref - 0.75, lz))
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = ex
	var h := ds.intersect_ray(q)
	if h.is_empty():
		return NAN
	if (h["normal"] as Vector3).y < 0.55:
		return NAN
	return cv.to_local(h["position"]).y

func _free_at(ds: PhysicsDirectSpaceState3D, lx: float, lz: float, fy: float, ex: Array[RID]) -> bool:
	var pq := PhysicsShapeQueryParameters3D.new()
	pq.shape = _caps
	pq.transform = Transform3D(Basis(), cv.to_global(Vector3(lx, fy + 0.2 + _caps.height * 0.5, lz)))
	pq.collision_mask = 1
	pq.exclude = ex
	return ds.intersect_shape(pq, 1).is_empty()

## percorso (punti mondo) da `from_w` a `to_w` dentro il convoglio; vuoto se non esiste. `tol` = distanza orizzontale accettata dal punto
func plan(from_w: Vector3, to_w: Vector3, tol := 0.7, max_exp := 40000) -> Array[Vector3]:
	_caps.radius = cap_r
	_caps.height = 1.6
	var ds: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var ex := _ex_rids()
	var f := cv.to_local(from_w)
	var g := cv.to_local(to_w)
	var sfy := _floor_y(ds, f.x, f.z, f.y + 0.2, ex)
	if is_nan(sfy):
		sfy = f.y
	var kx := func(x: float) -> int: return roundi(x / CELL)
	var open: Array = []      # heap binario di [f, g, ix, iz, y, parent_key]
	var best := {}
	var parent := {}
	var ykey := func(y: float) -> int: return roundi(y * 2.0)
	var sk := Vector3i(kx.call(f.x), kx.call(f.z), ykey.call(sfy))
	best[sk] = 0.0
	parent[sk] = Vector3i(-99999, 0, 0)
	var ypos := {sk: sfy}
	_heap_push(open, [_h(f.x, f.z, g, 0.0), 0.0, sk])
	var gl := Vector2(g.x, g.z)
	plan_exp = 0
	plan_ext = [1e9, -1e9, 1e9, -1e9]
	var goal_key := Vector3i(-99999, 0, 0)
	var closed := {}
	while not open.is_empty() and plan_exp < max_exp:
		var cur: Array = _heap_pop(open)
		var ck: Vector3i = cur[2]
		if closed.has(ck):
			continue
		closed[ck] = true
		plan_exp += 1
		plan_ext = [minf(plan_ext[0], float(ck.x) * CELL), maxf(plan_ext[1], float(ck.x) * CELL), minf(plan_ext[2], float(ck.y) * CELL), maxf(plan_ext[3], float(ck.y) * CELL)]
		var cx := float(ck.x) * CELL
		var cz := float(ck.y) * CELL
		var cy: float = ypos[ck]
		if Vector2(cx, cz).distance_to(gl) < tol and absf(cy - g.y) < 1.3:
			goal_key = ck
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var nx: float = cx + float(d.x) * CELL
			var nz: float = cz + float(d.y) * CELL
			var nfy := _floor_y(ds, nx, nz, cy, ex)
			if is_nan(nfy) and (d.x == 0 or d.y == 0):      # fessura nel pavimento piu' stretta del diametro della capsula (soglie): si attraversa se subito dopo il suolo riprende alla stessa quota
				for kk in range(2, int(0.9 / CELL) + 2):
					var bf := _floor_y(ds, cx + float(d.x * kk) * CELL, cz + float(d.y * kk) * CELL, cy, ex)
					if not is_nan(bf):
						if absf(bf - cy) < 0.15:
							nfy = cy
						break
			if is_nan(nfy) or absf(nfy - cy) > 0.6:
				continue
			if not _free_at(ds, nx, nz, nfy, ex):
				continue
			if d.x != 0 and d.y != 0:      # diagonale: entrambi i lati devono essere liberi (niente spigoli)
				var f1 := _floor_y(ds, cx + float(d.x) * CELL, cz, cy, ex)
				var f2 := _floor_y(ds, cx, cz + float(d.y) * CELL, cy, ex)
				if is_nan(f1) or is_nan(f2) or not _free_at(ds, cx + float(d.x) * CELL, cz, f1, ex) or not _free_at(ds, cx, cz + float(d.y) * CELL, f2, ex):
					continue
			var nk := Vector3i(ck.x + d.x, ck.y + d.y, ykey.call(nfy))
			var ng: float = float(cur[1]) + CELL * (1.414 if (d.x != 0 and d.y != 0) else 1.0) + absf(nfy - cy) * 0.5
			if best.has(nk) and float(best[nk]) <= ng:
				continue
			best[nk] = ng
			parent[nk] = ck
			ypos[nk] = nfy
			_heap_push(open, [_h(nx, nz, g, ng), ng, nk])
	var out: Array[Vector3] = []
	if goal_key.x == -99999:
		return out
	var k := goal_key
	while k.x != -99999:
		out.append(cv.to_global(Vector3(float(k.x) * CELL, float(ypos[k]), float(k.y) * CELL)))
		k = parent[k]
	out.reverse()
	return out

func _h(x: float, z: float, g: Vector3, gg: float) -> float:
	return gg + 1.15 * Vector2(x - g.x, z - g.z).length()

func _heap_push(h: Array, e: Array) -> void:
	h.append(e)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if float(h[p][0]) <= float(h[i][0]):
			break
		var t = h[p]
		h[p] = h[i]
		h[i] = t
		i = p

func _heap_pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	if not h.is_empty():
		h[0] = last
		var i := 0
		var n := h.size()
		while true:
			var l := 2 * i + 1
			var r := l + 1
			var m := i
			if l < n and float(h[l][0]) < float(h[m][0]):
				m = l
			if r < n and float(h[r][0]) < float(h[m][0]):
				m = r
			if m == i:
				break
			var t = h[m]
			h[m] = h[i]
			h[i] = t
			i = m
	return top

func _dump() -> void:
	print("FULLDUMP convoglio ", cv.global_position, " rot ", cv.rotation.y)
	for it in get_tree().get_nodes_in_group("interactables"):
		var lp: Vector3 = cv.to_local(it.global_position)
		print("FULLDUMP IT %s reach=%.1f en=%s local=(%.1f,%.1f,%.1f)" % [it.prompt, it.reach, str(it.enabled), lp.x, lp.y, lp.z])

## mappa di occupazione del convoglio (PNG in user://map_*.png): bianco = libero, nero = bloccato, rosso = interattivi, verde = oggetti
func _map(x0: float, x1: float, z0: float, z1: float, y_ref: float, name: String, sc := 2.0) -> void:
	_caps.radius = 0.30
	_caps.height = 1.5
	var ds: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var ex := _ex_rids()
	var w := int((x1 - x0) * sc)
	var h := int((z1 - z0) * sc)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(Color(0.1, 0.1, 0.1))
	for ix in w:
		for iz in h:
			var lx := x0 + (float(ix) + 0.5) / sc
			var lz := z0 + (float(iz) + 0.5) / sc
			var fy := _floor_y(ds, lx, lz, y_ref, ex)
			if is_nan(fy):
				continue
			img.set_pixel(ix, iz, Color(0.85, 0.85, 0.85) if _free_at(ds, lx, lz, fy, ex) else Color(0.35, 0.35, 0.5))
	for it in get_tree().get_nodes_in_group("interactables"):
		var lp: Vector3 = cv.to_local(it.global_position)
		var px := int((lp.x - x0) * sc)
		var pz := int((lp.z - z0) * sc)
		if px >= 0 and px < w and pz >= 0 and pz < h and absf(lp.y - y_ref) < 4.0:
			img.set_pixel(px, pz, Color(1, 0, 0))
	for n in get_tree().get_nodes_in_group("pickups"):
		var lp2: Vector3 = cv.to_local(n.global_position)
		var px2 := int((lp2.x - x0) * sc)
		var pz2 := int((lp2.z - z0) * sc)
		if px2 >= 0 and px2 < w and pz2 >= 0 and pz2 < h and absf(lp2.y - y_ref) < 4.0:
			img.set_pixel(px2, pz2, Color(0, 0.9, 0.2))
	img.save_png("user://map_%s.png" % name)

## ---------------------------------------------------------------- percorso a piedi
var holes: Array = []
var stage_res: Array = []
var _ticks := 0

func _secs() -> float:
	return float(_ticks) / 60.0

func _tick() -> void:
	await get_tree().physics_frame
	_ticks += 1

func _L(x: float, y: float, z: float) -> Vector3:
	return cv.to_global(Vector3(x, y, z))

func _hd(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _frlog(m: String) -> void:
	print("FULLROUTE t=%.0f %s" % [_secs(), m])

func _hole(name: String, why: String, to_w: Vector3) -> void:
	holes.append([name, why])
	_frlog("HOLE %s: %s -> teletrasporto a %s" % [name, why, str(cv.to_local(to_w))])
	pl.teleport(to_w, pl.yaw)
	for i in 10:
		await _tick()

func _nearest_door() -> Interactable:
	var best: Interactable = null
	var bd := 3.2
	for n in get_tree().get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it == null or not it.enabled or it.prompt != "LBL_SIDE_DOOR":
			continue
		var d := it.global_position.distance_to(pl.cam.global_position)
		if d < bd:
			bd = d
			best = it
	return best

func _face(p: Vector3) -> void:
	_aim_at(p)

func _press(it: Interactable) -> bool:
	_face(it.global_position)
	for i in 4:
		await _tick()
	if pl.current_interact != it:
		return false
	pl.do_interact()
	return true

## cammina lungo il percorso; ritorna "ok", "stuck" o "timeout"
func _follow_path(p: Array[Vector3], tol: float, goal: Vector3, max_s: float) -> String:
	var i := 0
	var t_end := _secs() + max_s
	var last_p: Vector3 = pl.global_position
	var last_t := _secs()
	while _secs() < t_end:
		await _tick()
		var pos: Vector3 = pl.global_position
		if _hd(pos, goal) < tol and absf(pos.y - goal.y) < 1.8:
			pl.hud.move_vec = Vector2.ZERO
			return "ok"
		while i < p.size() - 1 and _hd(pos, p[i]) < 0.55:
			i += 1
		var tgt := p[mini(i + 1, p.size() - 1)]
		_steer(tgt)
		pl.hud.move_vec = Vector2(0, -1)
		if _secs() - last_t > 1.0:
			if pos.distance_to(last_p) < 0.12:
				pl.hud.move_vec = Vector2.ZERO
				return "stuck"
			last_p = pos
			last_t = _secs()
	pl.hud.move_vec = Vector2.ZERO
	return "timeout"

func _go(name: String, w: Vector3, tol := 1.0, max_s := 150.0) -> bool:
	var t_end := _secs() + max_s
	var tries := 0
	while _secs() < t_end:
		if _hd(pl.global_position, w) < tol and absf(pl.global_position.y - w.y) < 1.8:
			return true
		var p := plan(pl.global_position, w, maxf(tol * 0.9, 0.5))
		if p.is_empty():      # varco stretto (porticine): riprova con griglia fine e capsula appena piu' sottile
			CELL = 0.2
			cap_r = 0.31
			p = plan(pl.global_position, w, maxf(tol * 0.9, 0.5), 150000)
			CELL = 0.4
			cap_r = 0.34
		if p.is_empty():
			_frlog("  %s: nessun percorso da %s (esp %d, regione x %.1f..%.1f z %.1f..%.1f)" % [name, str(cv.to_local(pl.global_position)), plan_exp, plan_ext[0], plan_ext[1], plan_ext[2], plan_ext[3]])
			return false
		var r := await _follow_path(p, tol, w, minf(t_end - _secs(), 60.0))
		if r == "ok":
			return true
		if r == "stuck":
			if await _clear_blockers(name):      # nemici addosso: si abbattono come farebbe il giocatore, non e' un blocco del percorso
				continue
			tries += 1
			var d := _nearest_door()
			if d != null:
				var pressed := await _press(d)
				_frlog("  %s: fermo vicino a una porta (%s), uso porta: %s, pos %s" % [name, str(cv.to_local(d.global_position)), str(pressed), str(cv.to_local(pl.global_position))])
				for i in 90:
					await _tick()
			else:
				pl.hud.move_vec = Vector2(1 if tries % 2 == 0 else -1, 0.3)
				for i in 30:
					await _tick()
				pl.hud.move_vec = Vector2.ZERO
			if tries > 8:
				_frlog("  %s: bloccato dopo %d tentativi in %s" % [name, tries, str(cv.to_local(pl.global_position))])
				return false
	return false

## spara (con i comandi del giocatore) ai nemici vivi entro 2,5 m che chiudono la strada; true se ne ha abbattuto almeno uno
func _clear_blockers(name: String) -> bool:
	var killed := 0
	var t_end := _secs() + 12.0
	while _secs() < t_end:
		var tgt: Enemy = null
		for e in _enemies():
			if _hd(e.global_position, pl.global_position) < 2.5 and absf(e.global_position.y - pl.global_position.y) < 2.0:
				tgt = e
				break
		if tgt == null:
			break
		var aim: Vector3 = tgt.global_position
		for c in tgt.get_children():
			if c is CollisionShape3D:
				aim = (c as CollisionShape3D).global_position
		_aim_at(aim)
		for i in 6:
			await _tick()
		if GameState.mag() == 0 and GameState.reserve == 0:
			GameState.reserve = 24
		pl.try_fire()
		if GameState.mag() == 0:
			pl.start_reload()
		if tgt.state == Enemy.S.DEAD:
			killed += 1
			_frlog("  %s: abbattuto il nemico che chiudeva la strada (%s in %s)" % [name, tgt.kind, str(cv.to_local(tgt.global_position))])
	return killed > 0

func _find_it(prompt: String, near_local: Vector3, radius := 4.0) -> Interactable:
	var best: Interactable = null
	var bd := radius
	for n in get_tree().get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it == null or it.prompt != prompt:
			continue
		var d := cv.to_local(it.global_position).distance_to(near_local)
		if d < bd:
			bd = d
			best = it
	return best

func _wait(secs: float) -> void:
	var n := int(secs * 60.0)
	for i in n:
		await _tick()

## va vicino a un comando e lo preme
func _use(name: String, prompt: String, near_local: Vector3) -> bool:
	var it := _find_it(prompt, near_local)
	if it == null:
		_frlog("  %s: comando %s non trovato vicino a %s" % [name, prompt, str(near_local)])
		return false
	var gy := cv.to_global(Vector3(0, near_local.y - 1.2, 0)).y
	var ok := false
	for tl in [minf(it.reach * 0.6, 1.2), it.reach * 0.85]:
		ok = await _go(name, Vector3(it.global_position.x, gy, it.global_position.z), tl, 90.0)
		if ok:
			break
	if not ok:
		return false
	for k in 3:
		if await _press(it):
			await _wait(0.6)
			return true
		pl.hud.move_vec = Vector2(0, -0.5)
		for i in 8:
			await _tick()
		pl.hud.move_vec = Vector2.ZERO
	_frlog("  %s: il comando %s non e' puntabile da %s (corrente %s)" % [name, prompt, str(cv.to_local(pl.global_position)), str(pl.current_interact)])
	return false

func _take(kind: String, tol := 1.6) -> bool:
	for n in get_tree().get_nodes_in_group("pickups"):
		var pk := n as Pickup
		if pk != null and pk.kind == kind and not pk.taken:
			var w := Vector3(pk.global_position.x, pl.global_position.y, pk.global_position.z)
			var ok := await _go("prendi " + kind, w, tol, 120.0)
			for i in 20:
				await _tick()
			return ok and (not is_instance_valid(pk) or pk.taken)
	return false

## elenco dei corpi che bloccano la capsula attorno a un punto locale (diagnosi dei buchi)
func _blockers(cx: float, cz: float, half := 1.6, step := 0.4) -> void:
	var ds0: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	_caps.radius = 0.34
	_caps.height = 1.6
	var ex := _ex_rids()
	var seen := {}
	var x := cx - half
	while x <= cx + half:
		var z := cz - 1.0
		while z <= cz + 1.0:
			var fy := _floor_y(ds0, x, z, 0.0, ex)
			var pq := PhysicsShapeQueryParameters3D.new()
			pq.shape = _caps
			pq.transform = Transform3D(Basis(), cv.to_global(Vector3(x, (0.0 if is_nan(fy) else fy) + 1.0, z)))
			pq.collision_mask = 1
			pq.exclude = ex
			for h in ds0.intersect_shape(pq, 4):
				var c: Node = h["collider"]
				var key := "%s/%s/%s" % [c.name, c.get_parent().name, c.get_parent().get_parent().name if c.get_parent().get_parent() != null else ""]
				if not seen.has(key):
					seen[key] = true
					var sz := ""
					for cc in c.get_children():
						if cc is CollisionShape3D and (cc as CollisionShape3D).shape is BoxShape3D:
							sz = str(((cc as CollisionShape3D).shape as BoxShape3D).size)
					_frlog("  BLOCCA @(%.1f,%.1f): %s size %s" % [x, z, key, sz])
			z += step
		x += step

func _stage(name: String, ok: bool, detail := "") -> void:
	stage_res.append([name, ok])
	_frlog("TAPPA %s: %s %s" % [name, "OK" if ok else "FALLITA", detail])

func _walk_route() -> void:
	if "--frlate" in LaunchArgs.get_user():
		await _walk_late()
		return
	await _walk_early()
	await _walk_late()

func _walk_early() -> void:
	# tappa 0: portone del bunker, pannello a tastierino (codice 1870, suggerito dal drone)
	var ok := await _use("pannello portone", "LBL_BUNKER_PANEL", Vector3(2.0, 1.3, -44.6))
	if ok and pl.hud.keypad.visible:
		for ch in "1870":
			pl.hud.keypad._key(ch)
			for i in 6:
				await _tick()
		pl.hud.keypad._submit()
		for i in 240:
			await _tick()
	_stage("portone del bunker", cv.bunker_open, "bunker_open=%s" % str(cv.bunker_open))
	# tappa 0b: generatore del bunker (corrente ai laboratori), tessera di riserva sul tavolo della sala 1
	ok = await _use("generatore bunker", "LBL_GENERATOR", Vector3(-4.9, 1.1, -66.3))
	_stage("generatore del bunker", ok and cv.lab_power, "lab_power=%s" % str(cv.lab_power))
	ok = await _take("labkey")
	_stage("tessera di riserva (sala 1)", ok and cv.lab_key, "lab_key=%s" % str(cv.lab_key))
	# tappa 1: spogliatoio, chiave degli uffici
	ok = await _take("officekey")
	_stage("chiave uffici (spogliatoio)", ok and cv.office_key, "office_key=%s" % str(cv.office_key))
	# tappa 2: ufficio 5, chiave dei laboratori
	ok = await _take("lskey")
	_stage("chiave laboratori (ufficio 5)", ok and cv.lab_sector_key, "lab_sector_key=%s" % str(cv.lab_sector_key))
	# tappa 3: porta LABORATORIES in fondo alla sala 2, poi Smirnov
	ok = await _go("laboratori", _L(0.0, 0.0, -100.0), 1.2)
	_stage("laboratori raggiunti", ok and cv.labs_open, "labs_open=%s" % str(cv.labs_open))
	ok = await _take("dckey")
	_stage("chiave data center (Smirnov)", ok and cv.dc_key, "dc_key=%s" % str(cv.dc_key))
	# tappa 4: data center
	ok = await _go("datacenter", _L(60.0, 0.0, -68.6), 1.5)
	_stage("data center raggiunto", ok, "dc_door_open=%s" % str(cv.dc_door_open))
	if not ok:
		var lp: Vector3 = cv.to_local(pl.global_position)
		_blockers(plan_ext[1], lp.z if absf(lp.z + 75.0) > 20.0 else -74.5)
	# tappa 5: terminali del data center (5 letture)
	for k in 5:
		ok = await _use("terminale DC %d" % (k + 1), "LBL_DC_TERMINAL", Vector3(60.6, 1.0, -70.9))
	_stage("dati del data center recuperati", cv.data_recovered, "data_recovered=%s" % str(cv.data_recovered))
	# tappa 6: sala radio, quadro generale, riprogrammazione del drone e del robot, domande
	ok = await _use("quadro radio", "LBL_SW_MAIN", Vector3(44.5, 1.7, -69.6))
	await _wait(6.0)
	_stage("sala radio accesa", ok and cv.comms_reset, "comms_reset=%s" % str(cv.comms_reset))
	ok = await _use("programmazione drone", "LBL_DRONE_PROG", Vector3(52.4, 1.0, -68.0))
	_stage("drone riprogrammato", ok and GameState.drone_reprog, "drone_reprog=%s" % str(GameState.drone_reprog))
	for k in 3:
		ok = await _use("collegamento robot %d" % (k + 1), "LBL_ROBOT_LINK", Vector3(52.4, 1.0, -67.1))
		await _wait(1.0)
	var tw := 0.0
	while not bool(GameState.flags.get("robot_en", false)) and tw < 40.0:
		await _wait(1.0)
		tw += 1.0
	_stage("robot in inglese", bool(GameState.flags.get("robot_en", false)), "dopo %.0f s" % tw)
	var have_lv := false
	for n in get_tree().root.find_children("*", "", true, false):
		if n is LeninVoice:
			have_lv = true
	if not have_lv:      # l'avvio diretto al livello 1 non crea il Flow che ospita la voce del robot: la si aggiunge (nota nel rapporto)
		_frlog("  nota: LeninVoice assente in avvio diretto, aggiunta dal bot")
		main.add_child(LeninVoice.new())
		await _wait(1.0)
	ok = await _use("parla col robot", "LBL_ROBOT", Vector3(51.1, 1.0, -67.4))
	await _wait(0.5)
	_frlog("  parla col robot: uso=%s lenin_menu=%s" % [str(ok), str(GameState.flags.get("lenin_menu", false))])
	var lv_node: Node = null
	for n in get_tree().root.find_children("*", "", true, false):
		if n is LeninVoice:
			lv_node = n
	if lv_node != null and lv_node.menu != null:
		for btn in lv_node.menu.find_children("*", "Button", true, false):
			var tx := String((btn as Button).text)
			if tx != "CLOSE":
				(btn as Button).pressed.emit()
				await _wait(0.2)
		lv_node.close_questions()
	_stage("domande al robot (come fermare tutto)", bool(GameState.flags.get("lenin_stop", false)), "lenin_stop=%s menu=%s" % [str(GameState.flags.get("lenin_stop", false)), str(lv_node != null)])
	# tappa 7: posto di controllo, energia alla stazione
	ok = await _use("interruttore generale", "LBL_POST_BREAKER", Vector3(75.9, 1.2, -76.8))
	ok = await _use("alimentazione linea", "LBL_POST_FEED", Vector3(75.4, 1.2, -76.8))
	_stage("energia alla stazione", cv.station_power, "station_power=%s" % str(cv.station_power))
	# tappa 8: treno, avviamento, marcia fino a Zogred-2
	ok = await _use("sale sul treno", "LBL_TRAIN_BOARD", Vector3(70.9, 1.2, -81.5))
	await _wait(1.0)
	_stage("a bordo del treno", ok, "")
	for k in 3:
		await _use("avviamento %d" % (k + 1), "LBL_TRAIN_START", Vector3(71.5, 2.06, -84.6))
	for k in 2:
		if cv.train_dir != 1:
			await _use("direzione", "LBL_TRAIN_DIR", Vector3(71.5, 2.06, -83.9))
	_frlog("  train_dir=%d engine=%d" % [cv.train_dir, cv.train_engine])
	await _use("clacson", "LBL_TRAIN_HORN", Vector3(71.5, 2.06, -84.3))
	await _use("acceleratore (lento)", "LBL_TRAIN_THR", Vector3(71.5, 2.06, -83.5))
	# Zogred-2: si scende in banchina (l'uscita porta l'eroe a train_x + 70,9) senza infilare il muso nella galleria oltre la stazione (train_x sotto 148),
	# che il treno occupa tutta: di li' si passa a piedi verso il reattore; si frena in anticipo
	tw = 0.0
	var stop_x := 142.0
	while tw < 200.0 and cv.train_x + cv.train_v * cv.train_v / 5.2 < stop_x:
		await _wait(0.25)
		tw += 0.25
	_frlog("  freno a x=%.1f v=%.2f" % [cv.train_x, cv.train_v])
	await _use("freno", "LBL_TRAIN_BRAKE", Vector3(71.5 + cv.train_x, 2.06, -83.2))
	tw = 0.0
	while absf(cv.train_v) > 0.1 and tw < 60.0:
		await _wait(0.5)
		tw += 0.5
	_stage("treno fermo a Zogred-2", absf(cv.train_v) <= 0.1, "x=%.1f (cercato %.1f), v=%.2f" % [cv.train_x, stop_x, cv.train_v])
	ok = await _use("scende dal treno", "LBL_TRAIN_EXIT", Vector3(70.9 + cv.train_x, 1.86, -82.9))
	_stage("sceso dal treno", ok, "")
	_frlog("  eroe dopo discesa: %s" % str(cv.to_local(pl.global_position)))

func _walk_late() -> void:
	var ok := false
	# tappa 9: stazione Zogred-2, mensa, chiave del reattore
	ok = await _take("reactorkey", 2.1)
	if not ok:
		_blockers(223.5, -76.5, 3.0)
	_stage("chiave del reattore (mensa di Zogred-2)", ok and cv.reactor_key, "reactor_key=%s pos=%s" % [str(cv.reactor_key), str(cv.to_local(pl.global_position))])
	# tappa 10: linea verso il reattore a piedi, scale, porta nucleare
	ok = await _use("porta nucleare", "LBL_NUKE_DOOR", Vector3(277.0, -9.3, -52.8))
	if not ok:
		var lp3: Vector3 = cv.to_local(pl.global_position)
		_blockers(lp3.x, lp3.z - 1.0, 1.4, 0.2)
		_frlog("  enemies=%d" % get_tree().get_nodes_in_group("enemies").size())
	await _wait(3.0)
	_stage("porta nucleare aperta", cv.nuke_col == null, "nuke_col=%s pos=%s" % [str(cv.nuke_col), str(cv.to_local(pl.global_position))])
	# tappa 11: sala del reattore, valvole, leva delle pompe (timer di 3 minuti)
	_stage("porta a vetri del reattore ancora aperta all'arrivo", not cv.reactor.glass_closed and not cv.reactor.entered, "entered=%s" % str(cv.reactor.entered))
	ok = await _go("sala reattore", _L(277.0, -10.3, -44.7), 1.5, 120.0)
	_stage("sala del reattore", ok and cv.reactor.entered, "entered=%s pos=%s" % [str(cv.reactor.entered), str(cv.to_local(pl.global_position))])
	ok = await _use("valvola A", "LBL_VALVE_A", Vector3(279.2, -9.3, -37.1))
	ok = await _use("valvola B", "LBL_VALVE_B", Vector3(277.7, -9.3, -37.1))
	ok = await _use("leva pompe", "LBL_PUMP_BREAKER", Vector3(276.0, -9.3, -37.1))
	_stage("raffreddamento fermato", cv.reactor.cooling_stopped, "timer_left=%.0f" % cv.reactor.timer_left)
	# tappa 12: fuga nel condotto
	ok = await _use("porticina del condotto", "LBL_ESC_DOOR", Vector3(271.6, -9.3, -44.1))
	_frlog("  porticina: esc_col=%s door_unlocked=%s eroe %s" % [str(cv.reactor.esc_col), str(cv.reactor.door_unlocked), str(cv.to_local(pl.global_position))])
	var dsx: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	for xx in [273.0, 272.2, 271.6, 271.2, 270.8, 270.4, 270.0, 269.0, 268.0, 266.0, 264.0]:
		var a := cv.to_global(Vector3(xx, -8.5, -44.1))
		var b := cv.to_global(Vector3(xx, -13.0, -44.1))
		var q := PhysicsRayQueryParameters3D.create(a, b)
		var h := dsx.intersect_ray(q)
		var fy := _floor_y(dsx, xx, -44.1, -10.5, _ex_rids())
		_frlog("  SUOLO x=%.1f: raggio %s floor_y=%s" % [xx, ("%s y=%.2f n=%.2f" % [h["collider"].name, cv.to_local(h["position"]).y, h["normal"].y]) if not h.is_empty() else "nessuno", str(fy)])
	_blockers(270.8, -44.1, 1.2, 0.1)
	ok = await _use("porta con maniglia", "LBL_ESC_HANDLE", Vector3(260.8, -9.4, -44.1))
	ok = await _use("portello", "LBL_HATCH", Vector3(247.9, -9.2, -44.1))
	await _wait(2.0)
	_stage("fuga dal portello", cv.reactor.escaped, "escaped=%s timer_left=%.0f" % [str(cv.reactor.escaped), cv.reactor.timer_left])

func run() -> void:
	pl = main.player
	GameState.god = true
	var mode := ""
	for a in LaunchArgs.get_user():
		if String(a).begins_with("--frmode="):
			mode = String(a).substr(9)
	await get_tree().create_timer(6.0).timeout
	cv = main.level.convoy
	if mode == "map":
		_map(-14.0, 40.0, -112.0, -40.0, 0.0, "w1", 10.0)
		_map(30.0, 100.0, -112.0, -55.0, 0.0, "w2", 10.0)
		_map(195.0, 300.0, -100.0, -60.0, 0.0, "w3", 8.0)
		_map(255.0, 300.0, -100.0, -30.0, -9.5, "w4", 10.0)
		print("FULLMAP fatto")
	elif mode == "map2":
		_map(219.0, 227.0, -78.0, -72.0, 0.0, "z2", 60.0)
		print("FULLMAP z2 fatto")
	elif mode == "probe":
		for pt in [Vector3(217.6, 0, -69.9), Vector3(217.0, 0, -69.9), Vector3(216.4, 0, -69.9), Vector3(215.6, 0, -69.9), Vector3(217.0, 0, -71.4), Vector3(217.0, 0, -73.0), Vector3(217.0, 0, -67.5), Vector3(214.0,0,-69.9)]:
			var pp := plan(pl.global_position, _L(pt.x, 0.0, pt.z), 0.5)
			print("FULLPROBE %s -> nodi %d esp %d regione x %.1f..%.1f z %.1f..%.1f" % [str(pt), pp.size(), plan_exp, plan_ext[0], plan_ext[1], plan_ext[2], plan_ext[3]])
	elif mode == "blk":
		_blockers(223.1, -75.2, 1.2, 0.2)
		var ds3: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
		for zz in [-76.2, -75.8, -75.4, -75.0, -74.6]:
			print("FULLRAY floor z=%.1f -> %s" % [zz, str(_floor_y(ds3, 223.1, zz, 0.0, _ex_rids()))])
	elif mode == "ray":
		var ds: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
		var z := -77.0
		while z < -73.0:
			var a := cv.to_global(Vector3(223.1, 1.5, z))
			var b := cv.to_global(Vector3(223.1, -1.0, z))
			var q := PhysicsRayQueryParameters3D.create(a, b)
			q.exclude = _ex_rids()
			var h := ds.intersect_ray(q)
			var q2 := PhysicsRayQueryParameters3D.create(a, b)
			var h2 := ds.intersect_ray(q2)
			print("FULLRAY z=%.1f ex: %s | all: %s" % [z, ("%s/%s y=%.2f n=%.2f" % [h["collider"].name, h["collider"].get_parent().name, cv.to_local(h["position"]).y, h["normal"].y]) if not h.is_empty() else "NESSUNO", ("%s/%s y=%.2f" % [h2["collider"].name, h2["collider"].get_parent().name, cv.to_local(h2["position"]).y]) if not h2.is_empty() else "NESSUNO"])
			z += 0.3
	elif mode == "plan":
		pl.teleport(cv.to_global(Vector3(0, 0.15, -10)), cv.rotation.y)
		await get_tree().create_timer(1.0).timeout
		var t0 := Time.get_ticks_msec()
		var p := plan(pl.global_position, cv.room_global("key_lab") as Vector3)
		print("FULLPLAN nodi %d espansioni %d ms %d" % [p.size(), plan_exp, Time.get_ticks_msec() - t0])
	elif mode == "flame":      # Dal soppalco (punto ventroom, in cima alla scala) fino al tavolo al centro, raccolta di lanciafiamme e due ricariche
		Engine.time_scale = 3.0
		pl.teleport(cv.room_global("ventroom") as Vector3, cv.rotation.y)      # in cima alla scala: la salita sulla rampa inclinata (35 gradi) e' provata da --stairwalk, il pianificatore a celle non la pianifica
		await get_tree().create_timer(1.0).timeout
		var got := {}
		for kd in ["flamethrower", "fuel", "fuel"]:
			var kfound := false
			for n in get_tree().get_nodes_in_group("pickups"):
				var pk := n as Pickup
				if pk != null and pk.kind == kd and not pk.taken:
					var w := pk.global_position - Vector3(0, 0.95, 0)      # quota dei piedi: pickup a 1,1 m sopra il soppalco
					var okp := await _go("prendi " + kd, w, 1.0, 120.0)
					for i in 25:
						await _tick()
					kfound = okp and (not is_instance_valid(pk) or pk.taken)
					break
			got[kd] = int(got.get(kd, 0)) + (1 if kfound else 0)
		var lp3: Vector3 = cv.to_local(pl.global_position)
		_stage("lanciafiamme e ricariche al centro del soppalco", GameState.has_flame and GameState.fuel >= 116 and get_tree().get_nodes_in_group("pickups").filter(func(q): return q is Pickup and cv.vent_root.is_ancestor_of(q) and (q.kind == "flamethrower" or q.kind == "fuel") and not q.taken).is_empty(),"has_flame=%s fuel=%d pos=%s presi=%s" % [str(GameState.has_flame), GameState.fuel, str(lp3), str(got)])
		for h in holes:
			_frlog("BUCO %s: %s" % [h[0], h[1]])
	elif mode == "walk":
		Engine.time_scale = 3.0
		pl.hud.move_vec = Vector2.ZERO
		await _walk_route()
		_frlog("RIEPILOGO tappe %d, ok %d, buchi %d" % [stage_res.size(), stage_res.filter(func(r): return r[1]).size(), holes.size()])
		for h in holes:
			_frlog("BUCO %s: %s" % [h[0], h[1]])
	else:
		_dump()
	get_tree().quit()
