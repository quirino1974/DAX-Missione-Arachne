extends RefCounted
## Ogni specchio riflette a OGNI livello di qualita' (in Bassa restava nero: sul telefono "non si vede piu' l'immagine riflessa").
## Senza schermo (selftest --headless) controlla lo stato; con lo schermo controlla anche l'immagine: il riflesso non e' una tinta unica
## e il vetro non e' coperto da nulla (con riflesso forzato bianco e poi nero i pixel del vetro a schermo cambiano).
## Da solo: DAX_ONLY_DW=1 --selftest --level=1. DAX_DW_DIR=cartella: salva una foto per specchio e livello.

const NAMES := ["Bassa", "Media", "Alta"]

static func run(st: Node, pl: Node3D) -> void:
	var tree := st.get_tree()
	var vp := st.get_viewport()
	var draws := DisplayServer.get_name() != "headless"
	var keep_tier := RenderFx.current
	var keep_pos: Vector3 = pl.global_position
	var keep_cam := vp.get_camera_3d()
	var dir := OS.get_environment("DAX_DW_DIR")
	var cam := Camera3D.new()
	cam.cull_mask = 0xFFFFF & ~(1 << (Mirror.HERO_LAYER - 1)) & ~(1 << 1)      # come la camera di gioco, senza l'arma in mano
	cam.fov = 75.0
	st.add_child(cam)
	var list: Array = tree.get_nodes_in_group("mirror")
	st.check("SPECCHI DW: nel livello ci sono i 5 specchi (bagni 2, spogliatoio 2, alloggi 1): %d" % list.size(), list.size() >= 5)
	for k in list.size():
		var m := list[k] as Mirror
		var n := m.global_basis.z.normalized()
		var at := m.global_position + n * 1.4
		var feet := m.global_position + n * 2.0
		feet.y = m.global_position.y - 1.4
		pl.teleport(feet, atan2(n.x, n.z), 0.0)
		cam.global_position = at
		cam.look_at(m.global_position, Vector3.UP)
		cam.make_current()
		var label := "%s/%s %.2f x %.2f" % [m.get_parent().get_parent().name, m.get_parent().name, m.size.x, m.size.y]
		for tier in 3:
			GameState.health = 100
			RenderFx.current = tier
			var drawn := false
			for f in 14:
				await tree.process_frame
				drawn = drawn or m.vp.render_target_update_mode != SubViewport.UPDATE_DISABLED
			var on: bool = drawn and m.quad.material_override == m.mat and m.mat.get_shader_parameter("tex") != null
			st.check("SPECCHI DW: %s in %s e' acceso e ridisegna il riflesso" % [label, NAMES[tier]], on)
			if not draws or not on:
				continue
			await RenderingServer.frame_post_draw
			var img := m.vp.get_texture().get_image()
			var spread := _spread(img)
			if dir != "":
				vp.get_texture().get_image().save_png("%s/spec_%d_%d.png" % [dir, k, tier])
				img.save_png("%s/riflesso_%d_%d.png" % [dir, k, tier])
			st.check("SPECCHI DW: %s in %s mostra un'immagine e non una tinta unica (scarto %.3f)" % [label, NAMES[tier], spread], spread > 0.05)
			var white := await _screen(tree, vp, m, Color.WHITE)
			var black := await _screen(tree, vp, m, Color.BLACK)
			m.mat.set_shader_parameter("tex", m.vp.get_texture())
			var seen := _glass_visible(cam, m, white, black)
			if dir != "":
				white.save_png("%s/bianco_%d_%d.png" % [dir, k, tier])
			st.check("SPECCHI DW: %s in %s il vetro non e' coperto (%d punti su %d mostrano il riflesso)" % [label, NAMES[tier], seen.x, seen.y], seen.y > 0 and seen.x * 10 >= seen.y * 4)
	RenderFx.current = keep_tier
	if keep_cam != null:
		keep_cam.make_current()
	cam.queue_free()
	pl.teleport(keep_pos, 0.0, 0.0)

## differenza tra il punto piu' chiaro e il piu' scuro del riflesso (ridotto a 32 x 32)
static func _spread(img: Image) -> float:
	img.resize(32, 32, Image.INTERPOLATE_BILINEAR)
	var lo := 1.0
	var hi := 0.0
	for y in 32:
		for x in 32:
			var l := img.get_pixel(x, y).get_luminance()
			lo = minf(lo, l)
			hi = maxf(hi, l)
	return hi - lo

static func _screen(tree: SceneTree, vp: Viewport, m: Mirror, col: Color) -> Image:
	var one := Image.create(4, 4, false, Image.FORMAT_RGB8)
	one.fill(col)
	m.mat.set_shader_parameter("tex", ImageTexture.create_from_image(one))
	for f in 3:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()

## quanti punti del vetro inquadrati cambiano davvero a schermo (x) sul totale inquadrato (y).
## Soglia 40%: lo specchio medio dei bagni e' in parte dietro il divisorio delle cabine (com'e' costruito).
static func _glass_visible(cam: Camera3D, m: Mirror, white: Image, black: Image) -> Vector2i:
	var rect := cam.get_viewport().get_visible_rect().size
	var out := Vector2i.ZERO
	for ix in 7:
		for iy in 5:
			var p := m.global_transform * Vector3((float(ix) / 6.0 - 0.5) * m.size.x * 0.8, (float(iy) / 4.0 - 0.5) * m.size.y * 0.8, 0.0)
			var s := cam.unproject_position(p) / rect
			if cam.is_position_behind(p) or s.x < 0.33 or s.x > 0.7 or s.y < 0.15 or s.y > 0.85:      # ai bordi c'e' l'interfaccia
				continue
			var px := Vector2i(int(s.x * white.get_width()), int(s.y * white.get_height()))
			out.y += 1
			if white.get_pixelv(px).get_luminance() - black.get_pixelv(px).get_luminance() > 0.12:
				out.x += 1
	return out
