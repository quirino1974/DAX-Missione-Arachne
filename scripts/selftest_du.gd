extends RefCounted
## I nemici piccoli fuori dalla griglia A* aggirano gli arredi e non si bloccano fra loro. Da solo: DAX_ONLY_DU=1 --selftest --level=1.
## DAX_DU_ROUNDS = giri per bozzolo (predefinito 12), DAX_DU_SEED = seme.

static func run(st: Node, cv: Convoy, pl: Node3D) -> void:
	var bt: Node = cv.get_node_or_null("MinacceBase")
	var keep_auto: bool = bt.auto
	var keep_pos: Vector3 = pl.global_position
	bt.auto = false
	for e in st.get_tree().get_nodes_in_group("enemies"):
		e.take_damage(999)
	bt.zone("")
	var rounds := int(OS.get_environment("DAX_DU_ROUNDS")) if OS.has_environment("DAX_DU_ROUNDS") else 12
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("DAX_DU_SEED")) if OS.has_environment("DAX_DU_SEED") else 7
	seed(rng.seed)
	var space := cv.get_world_3d().direct_space_state
	for nm in ["bozzolo_laboratorio", "bozzolo_corridoio", "cacciatore_laboratori", "cacciatore_discesa"]:
		var z: Dictionary = bt.zone(nm)
		var at: Vector3 = bt.gpt(z, 0)
		var room: Vector3 = (z["frame"] as Node3D).to_global(cv.room_pts[z["room"]][1])
		var back := room - at
		back.y = 0.0
		var hunter: bool = z["type"] == "hunter"
		# posti dell'eroe: quello della prova originale piu' punti liberi attorno (anche dietro gli arredi, stanza raggiungibile a piedi)
		var spots: Array = [at + back.limit_length(2.2)]
		var tries := 0
		while spots.size() < rounds and tries < 2000:
			tries += 1
			var a := rng.randf() * TAU
			var p := at + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(1.6, 4.0 if hunter else 2.7)
			if not bt.space_free(p):
				continue
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p + Vector3(0, -0.5, 0), 1)).is_empty():
				continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.4, 0), p + Vector3(0, 1.2, 0), 1)).is_empty():
				continue
			spots.append(p)
		var bitten := 0
		var got := 0
		var born := 0
		var fails: Array = []
		var cost: Array = []
		for i in spots.size():
			GameState.health = 100
			var spot: Vector3 = (spots[i] as Vector3) + Vector3(0, 0.05, 0)
			pl.teleport(spot, 0.0, 0.0)
			var brood: Array = []
			var c: StaticBody3D = null
			if hunter:
				var e: Enemy = bt.spawn(z, pl)
				e.look_at(Vector3(spot.x, e.global_position.y, spot.z), Vector3.UP)
				e.state = Enemy.S.CHASE
				e.last_known = spot
				brood = [e]
			else:
				c = bt.Cocoon.create(cv, pl)
				cv.level.add_child(c)
				c.global_position = at
				c.call("release")
				brood = c.get("brood")
			var reached := {}
			var t := 0
			var trace := {}
			while t < 600 and reached.size() < brood.size():
				await st.get_tree().physics_frame
				t += 1
				GameState.health = 100
				for b in brood:
					var en := b as Enemy
					if t % 60 == 0:
						if not trace.has(en.get_instance_id()):
							trace[en.get_instance_id()] = []
						var lp := cv.to_local(en.global_position)
						trace[en.get_instance_id()].append([Vector2(lp.x, lp.z).snappedf(0.1), en.state, en.det_pts.size()])
					if t == 20:      # costo di una ricerca (quella vera la fa il nemico ogni 0,3-0,45 s)
						var t0 := Time.get_ticks_usec()
						Enemy.Detour.plan(en, pl.global_position, en.attack_range)
						cost.append((Time.get_ticks_usec() - t0) / 1000.0)
					if en.state == Enemy.S.ATTACK:
						reached[en.get_instance_id()] = true
			born += brood.size()
			got += reached.size()
			if reached.size() == brood.size():
				bitten += 1
			else:
				for b in brood:
					var en := b as Enemy
					if not reached.has(en.get_instance_id()):
						var pts: PackedVector3Array = Enemy.Detour.plan(en, pl.global_position, en.attack_range)
						print("SELFTEST dbg DU   traccia ", trace[en.get_instance_id()], " vede ", en.can_see(), " piano ", pts.size(), " fine ", cv.to_local(pts[-1]) if pts.size() > 0 else Vector3.ZERO, " raggio ", Enemy.Detour.radius(en), " portata ", en.attack_range)
						var sl := []
						for k in en.get_slide_collision_count():
							var cl := en.get_slide_collision(k)
							sl.append([str((cl.get_collider() as Node).name), cl.get_normal().snappedf(0.01), cv.to_local(cl.get_position()).snappedf(0.01)])
						var tm := []
						for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
							tm.append(en.test_move(en.global_transform, d * 0.2))
						print("SELFTEST dbg DU   urti ", sl, " bloccato +x -x +z -z (globali) ", tm, " pos ", cv.to_local(en.global_position), " eroe ", cv.to_local(pl.global_position), " vel ", en.velocity, " stato ", en.state)
				fails.append([cv.to_local(spot), brood.filter(func(b): return not reached.has((b as Enemy).get_instance_id())).map(func(b): return [cv.to_local((b as Enemy).global_position), (b as Enemy).state])])
			for b in brood:
				(b as Enemy).take_damage(999)
				(b as Enemy).queue_free()
				cv.enemies.erase(b)
			if c != null:
				c.queue_free()
			z["spawned"] = false
			await st.get_tree().physics_frame
			await st.get_tree().physics_frame
		print("SELFTEST dbg DU ", nm, ": arrivati ", got, "/", born, " giri completi ", bitten, "/", spots.size(), " ricerca max ", snappedf(cost.max() if cost else 0.0, 0.01), " ms, media ", snappedf(cost.reduce(func(a, b): return a + b, 0.0) / maxf(1.0, cost.size()), 0.01), " ms")
		for f in fails.slice(0, 6):
			print("SELFTEST dbg DU   eroe ", f[0], " fermi ", f[1])
		st.check("DU %s: tutti i nemici piccoli raggiungono l'eroe (%d/%d)" % [nm, got, born], got == born and born > 0)
	bt.auto = keep_auto
	pl.teleport(keep_pos, 0.0, 0.0)
