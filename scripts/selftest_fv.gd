extends RefCounted
## Sito dell'autore www.mdsc.it, gioco di prova senza supporto, licenza aperta con menzione:
## CREDITS e About. Solo queste: DAX_ONLY_FV=1 -- --selftest (foto: DAX_FV_SHOTS=cartella)

static func _wait(st: Node, s: float) -> void:
	await st.get_tree().create_timer(s).timeout

static func run(st: Node, pl) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	st.add_child(layer)
	var credits := DaxScreens.credits(func(): pass)
	layer.add_child(credits)
	await _panel(st, "CREDITS", credits, "credits")
	layer.queue_free()
	var about: Control = pl.hud.about
	var was := about.visible
	about.visible = true
	await _panel(st, "About", about, "about")
	about.visible = was

static func _panel(st: Node, title: String, panel: Control, shot: String) -> void:
	await _wait(st, 0.6)
	var link := panel.find_child("AuthorLink", true, false) as LinkButton
	var note := panel.find_child("TrialNotice", true, false) as Label
	var lic := panel.find_child("LicenceNotice", true, false) as Label
	var sc: ScrollContainer = null
	for n in panel.find_children("*", "ScrollContainer", true, false):
		sc = n
	var ok := link != null and note != null and lic != null and sc != null
	st.check("%s: sito dell'autore, avviso di prova e licenza presenti" % title, ok
			and link.text == "Author's website: www.mdsc.it" and link.uri == "https://www.mdsc.it"
			and note.text == "This is a trial game, provided without any support."
			and lic.text.begins_with("(c) 2026 Quirino Scaramastra. Code: MIT License. Original game content: CC BY 4.0"))
	if not ok:
		return
	var screen := panel.get_viewport_rect()
	var above := true
	var prev := 0.0
	for c: Control in [link, note, lic]:
		var r := c.get_global_rect()
		above = above and c.is_visible_in_tree() and screen.encloses(r) and r.position.y >= prev - 0.5 and not sc.is_ancestor_of(c)
		prev = r.end.y
	var a := link.get_global_rect()
	st.check("%s: le righe sono a schermo, sopra la lista e fuori dallo scorrimento" % title,
			above and prev <= sc.get_global_rect().position.y + 0.5 and a.size.y >= 56.0 and sc.size.y > 200.0)
	var dir := OS.get_environment("DAX_FV_SHOTS")
	if dir != "" and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(dir)
		await RenderingServer.frame_post_draw
		st.get_viewport().get_texture().get_image().save_png(dir.path_join(shot + ".png"))
	# trascinamento col dito sulla lista: scorre, e le righe in alto restano ferme
	sc.scroll_vertical = 0
	var p := sc.get_global_rect().get_center()
	var xf := panel.get_viewport().get_final_transform()
	var t := InputEventScreenTouch.new()
	t.position = xf * p
	t.pressed = true
	Input.parse_input_event(t)
	await _wait(st, 0.1)
	for i in 8:
		var d := InputEventScreenDrag.new()
		d.relative = xf.basis_xform(Vector2(0, -30))
		p.y -= 30.0
		d.position = xf * p
		Input.parse_input_event(d)
		await _wait(st, 0.05)
	var u := InputEventScreenTouch.new()
	u.position = xf * p
	Input.parse_input_event(u)
	await _wait(st, 0.3)
	st.check("%s: la lista scorre ancora col dito (%d) e il link resta al suo posto" % [title, sc.scroll_vertical],
			sc.scroll_vertical > 0 and link.get_global_rect().position.is_equal_approx(a.position))
	sc.scroll_vertical = 0
