extends RefCounted
## Convoglio fuori dai muri e sala giochi ben segnalata. Da solo: DAX_ONLY_FM=1 ... -- --selftest

static func run(st: Node, cv: Convoy, pl: Node3D) -> void:
	await _train(st, cv, pl)
	await _signs(st, cv, pl)
	if OS.get_environment("FM_SHOTS") != "":
		await _sign_shots(st, cv, pl, OS.get_environment("FM_SHOTS"))
		await _train_shots(st, cv, pl, OS.get_environment("FM_SHOTS"))

## il convoglio non entra mai in muri, respingenti o nel vagone in sosta: tutte le posizioni da 0 a fine corsa (collisioni) e ingombro delle mesh alle soste
static func _train(st: Node, cv: Convoy, pl: Node3D) -> void:
	var ref := cv.train.get_parent() as Node3D
	var space := cv.get_world_3d().direct_space_state
	var x0: float = cv.train.position.x
	var shapes := cv.train.find_children("*", "CollisionShape3D", false, false)
	var bad := []
	var pos := []
	var x := 0.0
	while x < Convoy.TRAIN_RUN:
		pos.append(x)
		x += 0.5
	pos.append(Convoy.TRAIN_RUN_LAB)
	pos.append(Convoy.TRAIN_RUN)
	for tx in pos:
		if tx > Convoy.TRAIN_RUN_LAB and tx < Convoy.TRAIN_RUN_LAB + 6.0:
			pass
		for cs in shapes:
			var s := cs as CollisionShape3D
			var q := PhysicsShapeQueryParameters3D.new()
			var box := BoxShape3D.new()
			box.size = (s.shape as BoxShape3D).size - Vector3(0.02, 0.06, 0.02)
			q.shape = box
			q.transform = ref.global_transform * Transform3D(Basis.IDENTITY, s.position + Vector3(tx, 0.03, 0.0))
			q.collision_mask = 1
			for h in space.intersect_shape(q, 8):
				var col := h["collider"] as Node3D
				if col == cv.train or col is CharacterBody3D or col is AnimatableBody3D or String(col.name).begins_with("AntaStagna"):      # le porte stagne si aprono al passaggio del muso
					continue
				var shp := col.find_children("*", "CollisionShape3D", true, false)
				bad.append([tx, str(col.name), str(ref.to_local(col.global_position).snappedf(0.1))])
	for b in bad.slice(0, 12):
		print("FM urto a x=%.1f: %s %s" % b)
	st.check("treno (FM): nessun urto delle collisioni del convoglio con muri e respingenti lungo tutta la corsa (%d urti)" % bad.size(), bad.is_empty())
	var train_bb := AABB()
	var first := true
	var parts := bounds(cv.train, ref)
	for k in parts:
		if (parts[k] as AABB).position.x < 1.0:
			continue
		train_bb = parts[k] if first else train_bb.merge(parts[k])
		first = false
	var rear: float = train_bb.position.x - x0
	var nose: float = train_bb.end.x - x0
	var bufs := []
	for c in ref.get_children():
		if not String(c.name).begins_with("buffer") and c.find_children("buffer*", "", true, false).is_empty():
			continue
		for m in c.find_children("*", "MeshInstance3D", true, false):
			var q: AABB = (ref.global_transform.affine_inverse() * (m as MeshInstance3D).global_transform) * (m as MeshInstance3D).get_aabb()
			if absf(q.get_center().z - train_bb.get_center().z) < 1.0:
				bufs.append(q)
	var back := 1e9
	var back_gap := 1e9
	var front_gap := 1e9
	for q in bufs:
		var bb: AABB = q
		if bb.get_center().x < rear:
			back = minf(back, bb.position.x)
			back_gap = minf(back_gap, rear - bb.end.x)
		else:
			front_gap = minf(front_gap, bb.position.x - (nose + Convoy.TRAIN_RUN))
	print("FM convoglio coda x %.2f, muso x %.2f (+%.0f a fine corsa); galleria di coda da %.2f; respingente di partenza: fondo %.2f, spazio %.2f m; arrivo: spazio %.2f m" % [rear, nose, Convoy.TRAIN_RUN, Convoy.DEP_TUNNEL_X, back, back_gap, front_gap])
	st.check("treno (FM): in partenza la coda sta a %.2f m dal respingente e il respingente e' davanti al fondo galleria" % back_gap, back_gap > 0.5 and back >= Convoy.DEP_TUNNEL_X)
	st.check("treno (FM): a fine corsa il muso si ferma prima del respingente (%.2f m)" % front_gap, front_gap > 0.3)
	# il varco della galleria di coda si percorre a piedi
	var a := ref.to_global(Vector3(53.0, 1.0, train_bb.get_center().z + 1.9))
	var b := ref.to_global(Vector3(Convoy.DEP_TUNNEL_X + 0.5, 1.0, train_bb.get_center().z + 1.9))
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
	st.check("treno (FM): la parete ovest e' aperta sulla galleria di coda", hit.is_empty())

static func _shot(st: Node, pl: Node3D, ref: Node3D, eye: Vector3, at: Vector3, path: String) -> void:
	var tree := st.get_tree()
	var e := ref.to_global(eye)
	var d := ref.to_global(at) - (e + Vector3(0, 1.6, 0))
	pl.teleport(e, atan2(-d.x, -d.z))
	pl.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await tree.create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	st.get_viewport().get_texture().get_image().save_png(path)

static func _train_shots(st: Node, cv: Convoy, pl: Node3D, dir: String) -> void:
	var ref := cv.train.get_parent() as Node3D
	var lz := -15.2
	GameState.torch_on = true
	GameState.changed.emit()
	await _shot(st, pl, ref, Vector3(56.0, 0.15, lz + 4.0), Vector3(49.5, 1.2, lz), dir + "/coda_banchina.png")
	await _shot(st, pl, ref, Vector3(52.6, 0.15, lz + 2.0), Vector3(48.0, 1.0, lz), dir + "/coda_dentro.png")

## ingombro (coordinate del nodo padre del treno = stazione) di un sottoalbero: solo mesh, per nome
static func bounds(root: Node3D, ref: Node3D) -> Dictionary:
	var out := {}
	for m in root.find_children("*", "MeshInstance3D", true, false) + root.find_children("*", "MultiMeshInstance3D", true, false):
		var vi := m as VisualInstance3D
		var bb: AABB = (ref.global_transform.affine_inverse() * vi.global_transform) * vi.get_aabb()
		var top: Node = vi
		while top.get_parent() != root:
			top = top.get_parent()
		var k := String(top.name)
		out[k] = (out[k] as AABB).merge(bb) if out.has(k) else bb
	return out


## sala giochi: insegne e frecce presenti, lampade accese senza corrente, percorso delle frecce libero a piedi
static func _signs(st: Node, cv: Convoy, pl: Node3D) -> void:
	for nm in ["InsegnaGiochiBinario", "InsegnaGiochiCoda", "InsegnaGiochiPorta"]:
		var g := cv.find_child(nm, true, false) as Node3D
		st.check("sala giochi (FM): %s presente e accesa senza corrente" % nm, g != null and (g.get_node("Luce") as Light3D).is_visible_in_tree())
	var arrows := cv.find_children("FrecciaGiochi*", "Node3D", true, false)
	var space := cv.get_world_3d().direct_space_state
	var blocked := []
	for i in arrows.size():
		var box := CapsuleShape3D.new()
		box.radius = 0.35
		box.height = 1.6
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.transform = Transform3D(Basis.IDENTITY, (arrows[i] as Node3D).global_position + Vector3(0, 0.95, 0))
		q.collision_mask = 1
		for h in space.intersect_shape(q, 4):
			if not (h["collider"] is CharacterBody3D) and not String((h["collider"] as Node).name).begins_with("Vetro"):
				var cs := (h["collider"] as Node).find_children("*", "CollisionShape3D", false, false)
				blocked.append([i, ((cs[0] as CollisionShape3D).shape.get("size") if cs.size() > 0 else null), (cv.train.get_parent() as Node3D).to_local((arrows[i] as Node3D).global_position).snappedf(0.1), (cv.train.get_parent() as Node3D).to_local((h["collider"] as Node3D).global_position).snappedf(0.1)])
	print("FM frecce ", arrows.size(), " ostruite ", blocked)
	st.check("sala giochi (FM): %d frecce a terra, percorso libero" % arrows.size(), arrows.size() >= 10 and blocked.is_empty())
	st.check("sala giochi (FM): posizione sulla mappa nota", cv.arcade_map_pos() != Vector3.ZERO)

static func _sign_shots(st: Node, cv: Convoy, pl: Node3D, dir: String) -> void:
	var ref := cv.train.get_parent() as Node3D
	var lz := -15.2
	GameState.torch_on = false
	GameState.changed.emit()
	await _shot(st, pl, ref, Vector3(53.2, 0.15, lz + 6.8), Vector3(56.0, 2.6, lz), dir + "/giochi_arrivo.png")
	await _shot(st, pl, ref, Vector3(56.0, 0.15, lz + 5.0), Vector3(50.0, 1.4, lz + 2.0), dir + "/giochi_coda.png")
	await _shot(st, pl, ref, Vector3(56.0, 0.15, lz - 3.4), Vector3(61.5, 2.6, lz - 6.8), dir + "/giochi_porta.png")
	GameState.mapped[12] = true
	GameState.drone_map_open = true
	GameState.changed.emit()
	await st.get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	st.get_viewport().get_texture().get_image().save_png(dir + "/giochi_mappa.png")
	GameState.drone_map_open = false
	GameState.changed.emit()
