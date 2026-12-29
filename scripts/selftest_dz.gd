extends RefCounted
## Luci di emergenza della grotta (quadro, USE, proiettori senza ombre, suggerimento di Moschito, salvataggio, livelli di qualita').
## Da solo: DAX_ONLY_DZ=1 --selftest --level=1.

static func run(st: Node, cv: Convoy, pl: Node3D) -> void:
	var tree := st.get_tree()
	var cl: CaveLights = cv.grotto.cave_lights
	var keep_pos: Vector3 = pl.global_position
	var keep_yaw: float = pl.yaw
	var keep_flags: Dictionary = GameState.flags.duplicate()
	var keep_phase := cv.phase
	for e in tree.get_nodes_in_group("enemies"):
		e.take_damage(999)
	st.check("grotta buia: quadro e quattro proiettori costruiti", cl != null and cl.spots.size() == 4 and cl.use_point != null)
	st.check("grotta buia: i punti di comparsa di ragni e mutanti stanno nella zona illuminata", CaveLights.ZONE.has_point(cv.grotto.fissure_pos) and CaveLights.ZONE.has_point(cv.grotto.doors[0]["to"]) and CaveLights.ZONE.has_point(cv.grotto.doors[1]["to"]))
	GameState.flags.erase(CaveLights.FLAG)
	GameState.flags.erase(CaveLights.SAID)
	cv.phase = 4
	var keep_breach := cv.breach_open      # nella prova completa il varco e' gia' stato aperto: dopo, il suggerimento non serve e non parte
	cv.breach_open = false
	var said: Array = []
	var on_msg := func(t: String): said.append(t)
	GameState.message.connect(on_msg)
	pl.teleport(cv.to_global(Vector3(0.0, 0.2, 10.0)), pl.yaw)
	await tree.create_timer(1.0).timeout
	st.check("grotta buia: entrando Moschito suggerisce il quadro (una volta)", GameState.flags.has(CaveLights.SAID) and said.count(cl.tr("MSG_DRONE_CAVE_DARK")) <= 1 and cl.tr("MSG_DRONE_CAVE_DARK") != "MSG_DRONE_CAVE_DARK")
	var env: Environment = cv.level.get("level_env")
	var amb0 := env.ambient_light_energy
	st.check("grotta buia: da spento i proiettori non illuminano e USE e' attivo", not cl.on and cl.use_point.enabled and not (cl.spots[0] as SpotLight3D).visible)
	# USE dal punto davanti al quadro, con lo stesso criterio del gioco
	var front := cv.to_global(CaveLights.PANEL_POS + Vector3(0.0, 0.15, 1.3))
	pl.teleport(front, atan2(cv.global_basis.z.x, cv.global_basis.z.z))
	await tree.create_timer(0.6).timeout
	st.check("grotta buia: davanti al quadro l'oggetto da usare e' la leva delle luci", pl.current_interact == cl.use_point)
	pl.do_interact()
	await tree.create_timer(1.6).timeout
	var lit := true
	var noshadow := true
	for s in cl.spots:
		lit = lit and (s as SpotLight3D).visible and (s as SpotLight3D).light_energy > 1.0
		noshadow = noshadow and not (s as SpotLight3D).shadow_enabled
	st.check("grotta buia: USE accende i quattro proiettori, senza ombre", GameState.flags.has(CaveLights.FLAG) and lit and noshadow and not cl.use_point.enabled)
	st.check("grotta buia: nella grotta la luce ambiente sale (%.2f -> %.2f)" % [amb0, env.ambient_light_energy], env.ambient_light_energy > amb0 + 0.4)
	var tier0 := RenderFx.current
	for t in [0, 1]:
		RenderFx.current = t
		await tree.create_timer(0.3).timeout
		var ok := env.ambient_light_energy > amb0 + 0.4
		for s in cl.spots:
			ok = ok and (s as SpotLight3D).visible and not (s as SpotLight3D).shadow_enabled
		st.check("grotta buia: luci accese e senza ombre anche al livello %d (Bassa/Media)" % t, ok)
	RenderFx.current = tier0
	# fumo verde della fessura: rado, piu' leggero ai livelli bassi, sopra l'altezza dei ragni; le rocce non hanno collisioni (non ostruiscono nessuno)
	var sm := cl.smoke
	var amounts: Array = []
	for t in [0, 1, 2]:
		RenderFx.current = t
		await tree.create_timer(0.3).timeout
		amounts.append(sm.amount)
	RenderFx.current = tier0
	st.check("grotta buia: fumo verde dalla fessura, poche particelle (%s per Bassa/Media/Alta)" % str(amounts), sm.emitting and amounts == CaveLights.SMOKE_AMOUNT and sm.position.distance_to(cv.grotto.fissure_pos) < 1.6 and sm.position.y - sm.emission_box_extents.y > 0.4)
	var tris := 0
	for mi in cv.grotto.fissure.find_children("*", "MeshInstance3D", true, false):
		tris += (mi as MeshInstance3D).mesh.get_faces().size() / 3
	st.check("grotta buia: rocce nuove attorno alla fessura (%d triangoli), senza corpi di collisione" % tris, tris > 6000 and tris < 14000 and cv.grotto.fissure.find_children("*", "CollisionObject3D", true, false).is_empty())
	# salvataggio e ripresa: stesso percorso del checkpoint
	var data: Dictionary = SaveGame.capture(st.main, {})
	var back: Dictionary = SaveGame._unwrap(SaveGame._wrap(data))
	GameState.flags.erase(CaveLights.FLAG)
	await tree.create_timer(0.3).timeout
	st.check("grotta buia: ripresa da un punto precedente = luci spente e leva di nuovo usabile", not cl.on and cl.use_point.enabled and not (cl.spots[0] as SpotLight3D).visible)
	GameState.flags[CaveLights.FLAG] = (back["gs"]["flags"] as Dictionary).get(CaveLights.FLAG, false)
	await tree.create_timer(0.3).timeout
	st.check("grotta buia: lo stato acceso e' nel salvataggio e si ripristina", bool((back["gs"]["flags"] as Dictionary).get(CaveLights.FLAG, false)) and cl.on and (cl.spots[3] as SpotLight3D).light_energy > 1.0)
	GameState.message.disconnect(on_msg)
	GameState.flags = keep_flags
	cv.phase = keep_phase
	cv.breach_open = keep_breach
	pl.teleport(keep_pos, keep_yaw)
