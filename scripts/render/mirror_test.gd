extends Node3D
## Prova autonoma dello specchio (scenes/test_mirror.tscn): stanza con specchio, torcia, figura. Argomenti: --mtier=N --mshot=DIR --mfixed (camera ferma)  --nomirror
func _ready() -> void:
	var tier := 2
	var shot := ""
	var nomirror := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mtier="): tier = int(a.substr(8))
		elif a.begins_with("--mshot="): shot = a.substr(8)
		elif a == "--nomirror": nomirror = true
	RenderFx.current = tier
	RenderFx._last = tier
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.01, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.34, 0.36)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var mk := func(pos: Vector3, sz: Vector3, col: Color) -> void:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = sz; mi.mesh = bm
		var m := StandardMaterial3D.new(); m.albedo_color = col; mi.material_override = m
		mi.position = pos; add_child(mi)
	mk.call(Vector3(0, -0.1, 0), Vector3(8, 0.2, 8), Color(0.3, 0.3, 0.32))
	mk.call(Vector3(0, 1.5, -4), Vector3(8, 3, 0.2), Color(0.35, 0.33, 0.3))
	mk.call(Vector3(-4, 1.5, 0), Vector3(0.2, 3, 8), Color(0.3, 0.3, 0.35))
	mk.call(Vector3(1.2, 0.5, 0.5), Vector3(0.5, 1.0, 0.5), Color(0.8, 0.2, 0.1))    # cassa rossa
	mk.call(Vector3(0.0, 0.9, 1.5), Vector3(0.5, 1.8, 0.3), Color(0.2, 0.5, 0.8))    # figura (eroe finto)
	if not nomirror:
		var m := Mirror.make(Vector2(2.0, 1.8))
		add_child(m)
		m.position = Vector3(0, 1.4, -3.88)       # sul muro di fondo, faccia verso +Z
	var cam := Camera3D.new(); cam.position = Vector3(0.5, 1.6, 2.5); cam.fov = 70; add_child(cam); cam.rotation_degrees = Vector3(-5, 8, 0)
	var torch := SpotLight3D.new(); torch.light_energy = 4.0; torch.spot_range = 12; torch.spot_angle = 30; torch.shadow_enabled = true
	cam.add_child(torch)
	get_tree().create_timer(4.0).timeout.connect(func():
		if shot != "":
			DirAccess.make_dir_recursive_absolute(shot)
			get_viewport().get_texture().get_image().save_png(shot + "/after.png")
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		get_tree().create_timer(3.0).timeout.connect(func():
			print("MIRRORPERF tier=", tier, " nomirror=", nomirror, " fps=", Engine.get_frames_per_second(), " gpu_ms=", RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), " draw=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			get_tree().quit()))
