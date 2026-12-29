extends RefCounted
## Foto del HUD pieno (valori, chiavi, messaggi, Moschito,
## allarme) su piu' formati di schermo e controlli di ingombro, sovrapposizioni e aree di tocco. Solo queste: DAX_ONLY_HUD=1 -- --selftest (DAX_HUD_SHOTS=cartella)

const SIZES := [Vector2i(1600, 720), Vector2i(1280, 720), Vector2i(2400, 1080), Vector2i(1024, 768), Vector2i(960, 540)]

static func _wait(st: Node, s: float) -> void:
	await st.get_tree().create_timer(s).timeout

static func run(st: Node, pl) -> void:
	var hud = pl.hud
	var win: Window = st.get_window()
	var was := win.size
	var dir := OS.get_environment("DAX_HUD_SHOTS")
	pl.input_enabled = true
	var god_was := GameState.god
	GameState.god = true
	var nades := GameState.bug_nades
	GameState.bug_nades = 6
	for sz in SIZES:
		win.size = sz
		hud.msgs.clear()
		hud.pending.clear()
		hud.dmsgs.clear()
		await _wait(st, 0.5)
		GameState.say("You found 6 insecticide grenades. Press GAS to throw one: the red gas kills small spiders.")
		GameState.say("Moschito: sweeping the area around you. Stay in cover.")
		GameState.changed.emit()
		await _wait(st, 3.0)
		var pt = hud.painter
		hud._layout()
		var tag := "%dx%d" % [sz.x, sz.y]
		var blocks: Array = [["stato", pt.PANEL], ["chiavi", pt.keys_rect()], ["munizioni", pt.ammo_plate().rect]]
		var texts: Array = pt.text_blocks()
		for i in texts.size():
			blocks.append(["testo%d" % i, texts[i]])
		var bad := []
		for i in blocks.size():
			var a: Rect2 = blocks[i][1]
			if a.position.x < -0.5 or a.position.y < -0.5 or a.end.x > pt.size.x + 0.5 or a.end.y > pt.size.y + 0.5:
				bad.append(blocks[i][0] + " fuori")
			for j in range(i + 1, blocks.size()):
				if a.intersects(blocks[j][1]):
					bad.append("%s/%s" % [blocks[i][0], blocks[j][0]])
			for k in hud.buttons:
				if k in ["use", "dbl", "ammo", "debug"]:
					continue
				var c: Vector2 = hud.buttons[k][0]
				if c.distance_to(c.clamp(a.position, a.end)) < float(hud.buttons[k][1]) - 0.5:
					bad.append("%s sotto %s" % [blocks[i][0], k])
		st.check("HUD %s: nessun riquadro fuori schermo, sovrapposto o sotto un pulsante %s" % [tag, bad], bad.is_empty())
		var names: Array = ["fire", "reload", "weapon", "torch", "tracer", "gas", "diary", "map", "dmode", "settings", "about", "quality"]
		var miss := []
		for k in names:
			var c: Vector2 = hud.buttons[k][0]
			var r: float = float(hud.buttons[k][1]) + hud.HIT_PAD
			if r < 44.0 or hud._hit(c) != k or hud._hit(c + Vector2(0, 30)) != k:
				miss.append(k)
		st.check("HUD %s: ogni pulsante si preme (tocco di almeno 88 punti) %s" % [tag, miss], miss.is_empty())
		if dir != "" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			st.get_viewport().get_texture().get_image().save_png("%s/hud_%s.png" % [dir, tag])
	GameState.bug_nades = nades
	GameState.changed.emit()
	win.size = was
	GameState.god = god_was
