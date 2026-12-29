extends RefCounted
## ("la porta a vetri della sala del reattore non si apre, c'e' qualcosa che attacca che non si vede"):
## da chiamare a sequenza avviata (eroe in sala controllo, porta a vetri chiusa).

static func run(st: Node, cv: Convoy, pl: Node3D) -> void:
	var rr: ReactorRoom = cv.reactor
	var tree := st.get_tree()
	var back: Vector3 = pl.global_position
	var god_before := GameState.god
	var hp_before := GameState.health
	pl.global_position = rr.to_global(Vector3(ReactorRoom.X_GLASS + 1.3, ReactorRoom.YF + 0.15, 4.0))
	await tree.create_timer(0.3).timeout
	rr.sp_lod_t = 0.0
	rr._spiders_lod(0.1)
	await tree.physics_frame
	var space := rr.get_world_3d().direct_space_state
	var bad := 0
	for w in rr.sp_walk.values():
		if (w as ClimbSpider).attacker or (w as ClimbSpider)._attack_trigger(space):
			bad += 1
	st.check("reattore (FC): i ragnetti del vetro non attaccano attraverso la porta chiusa (%d su %d)" % [bad, rr.sp_walk.size()], bad == 0 and rr.sp_walk.size() > 0)
	# un ragno a terra dall'altra parte del vetro non lo attraversa e non morde
	GameState.god = false
	GameState.health = 100
	var s := ClimbSpider.make(0.08)
	rr.add_child(s)
	s.set_process(false)
	s.global_position = rr.to_global(Vector3(ReactorRoom.X_GLASS - 0.6, ReactorRoom.YF + 0.02, 4.0))
	s.mode = 5
	s.detached = true
	for k in 90:
		await tree.physics_frame
		s.bite_cd = 0.0
		s._attack_step(1.0 / 30.0, space)
	var sx := rr.to_local(s.global_position).x
	st.check("reattore (FC): un ragno non attraversa il vetro (x %.2f, morsi %d)" % [sx, s.bites], sx < ReactorRoom.X_GLASS and s.bites == 0)
	s.queue_free()
	GameState.god = god_before
	GameState.health = hp_before
	# USE sul vetro: c'e' il comando e spiega cosa fare
	var cam_pos := pl.global_position + Vector3(0, 1.6, 0)
	var glass_p := rr.to_global(Vector3(ReactorRoom.X_GLASS, ReactorRoom.YF + 1.3, 4.0))
	var it := Interactable.pick(tree.get_nodes_in_group("interactables"), cam_pos, (glass_p - cam_pos).normalized())
	st.check("reattore (FC): davanti al vetro chiuso c'e' USE (%s)" % (it.prompt if it != null else "niente"), it == rr.glass_it)
	var k1 := "MSG_GLASS_STUCK_RUN" if rr.cooling_stopped else "MSG_GLASS_STUCK"
	st.check("reattore (FC): testi della porta chiusa tradotti", st.tr(k1) != k1 and st.tr("LBL_GLASS_DOOR") != "LBL_GLASS_DOOR" and st.tr("MSG_SPIDER_FEET") != "MSG_SPIDER_FEET")
	pl.global_position = back
	# ripresa da checkpoint: la porta nucleare gia' aperta resta aperta
	var saved := cv.get_saved_state()
	saved["nuke_open"] = true
	cv.nuke_col = cv._nuke_solid(cv.reactor_o2, Vector3(13.95, -8.9, 4.0), Vector3(0.2, 3.2, 2.7))
	cv.apply_saved_state(saved)
	st.check("reattore (FC): dopo la ripresa la porta nucleare aperta resta aperta", cv.nuke_col == null)
