class_name DaxScreens
extends RefCounted
## Schermate di DAX: Missione Arachne: titolo, pausa, conferma, crediti, game over, vittoria. Solo testo inglese, tutte in pausa-sicure
## (process_mode ALWAYS). Le costruisce Flow; i pulsanti sono grandi per il pollice (altezza minima 76 px).

const AMBER := Color(1.0, 0.78, 0.45)
const FONT_PATH := "res://assets/fonts/SairaStencilOne-Regular.ttf"
const Desktop = preload("res://scripts/ui/desktop.gd")
const VERSION_TEXT := "v1.0 candidate"

static func font() -> Font:
	return load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else ThemeDB.fallback_font

static func root() -> Control:
	var c := Control.new()
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	return c

static func shade(parent: Control, a: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, a)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

static func picture(parent: Control, path: String) -> TextureRect:
	var t := TextureRect.new()
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(path):
		t.texture = load(path)
	parent.add_child(t)
	return t

static func label(text: String, size: int, color := AMBER, stencil := true) -> Label:
	var l := Label.new()
	l.text = text
	if stencil:
		l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", maxi(2, size / 9))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(text: String, cb: Callable, w := 360.0, accent := false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", 32)
	b.add_theme_color_override("font_color", AMBER if not accent else Color(1, 0.92, 0.7))
	b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.4, 0.33))
	b.custom_minimum_size = Vector2(w, 76 if w > 70 else 44)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.06, 0.05, 0.82) if st != "pressed" else Color(0.35, 0.22, 0.08, 0.95)
		if st == "hover":
			sb.bg_color = Color(0.14, 0.1, 0.06, 0.9)
		sb.border_color = Color(0.85, 0.6, 0.25, 0.9 if accent else 0.55)
		sb.set_border_width_all(3 if accent else 2)
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	return b

## nevicata leggera (CPUParticles2D, nessuna texture)
static func snow(parent: Control) -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(640, -20)
	p.amount = 90
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(900, 4)
	p.direction = Vector2(-0.35, 1)
	p.spread = 12.0
	p.gravity = Vector2(0, 0)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 130.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.2
	p.color = Color(0.9, 0.95, 1.0, 0.55)
	parent.add_child(p)

## --------------------------------------------------------------- titolo
static func title(flow: Node, has_save: bool) -> Control:
	var c := root()
	picture(c, "res://assets/ui/title_keyart.jpg")
	shade(c, 0.18)
	snow(c)
	var em := TextureRect.new()
	if ResourceLoader.exists("res://assets/ui/emblem_arachne.png"):
		em.texture = load("res://assets/ui/emblem_arachne.png")
	em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	em.anchor_left = 0.5
	em.anchor_right = 0.5
	em.offset_left = -62
	em.offset_right = 62
	em.offset_top = 16
	em.offset_bottom = 140
	em.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(em)
	var logo := label("DAX: Missione Arachne", 84, Color(0.95, 0.72, 0.32))
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	logo.offset_top = 128
	logo.offset_bottom = 240
	c.add_child(logo)
	var sub := label("ZOGRED MINE  /  THE SEALED BASE  /  PRESENT DAY", 22, Color(0.8, 0.8, 0.78), false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	sub.offset_top = 232
	sub.offset_bottom = 266
	c.add_child(sub)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.anchor_left = 1.0
	col.anchor_right = 1.0
	col.anchor_top = 1.0
	col.anchor_bottom = 1.0
	col.offset_left = -420
	col.offset_right = -36
	col.offset_top = -456
	col.offset_bottom = -44
	c.add_child(col)
	var cont := button("CONTINUE", flow.on_continue, 384, true)
	cont.disabled = not has_save
	col.add_child(button("NEW MISSION", flow.on_new_mission, 384, not has_save))
	col.add_child(cont)
	col.add_child(button("SETTINGS", flow.on_settings, 384))
	col.add_child(button("CREDITS", flow.on_credits, 384))
	if Desktop.on():
		col.add_child(button("QUIT GAME", func(): flow.get_tree().call_group("desktop", "quit_game"), 384))
		_compact(col)
	var ver := label(VERSION_TEXT, 18, Color(0.7, 0.7, 0.65), false)
	ver.anchor_top = 1.0
	ver.anchor_bottom = 1.0
	ver.offset_left = 24
	ver.offset_top = -40
	ver.offset_bottom = -10
	c.add_child(ver)
	# tremolio lento della luce (torcia che oscilla)
	var tw := c.create_tween().set_loops()
	tw.tween_property(em, "modulate:a", 0.6, 2.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(em, "modulate:a", 1.0, 2.4).set_trans(Tween.TRANS_SINE)
	return c

## --------------------------------------------------------------- pausa
static func pause(flow: Node) -> Control:
	var c := root()
	shade(c, 0.88)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.offset_left = -190
	col.offset_right = 190
	col.offset_top = -270
	col.offset_bottom = 290
	c.add_child(col)
	var h := label("PAUSED", 56)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(h)
	col.add_child(button("RESUME", flow.close_pause, 380, true))
	col.add_child(button("SETTINGS", flow.on_settings, 380))
	col.add_child(button("MAP", flow.on_map, 380))
	col.add_child(button("DIARY", flow.on_diary, 380))
	col.add_child(button("QUIT TO TITLE", flow.on_quit_to_title, 380))
	if Desktop.on():
		col.add_child(button("QUIT GAME", func(): flow.get_tree().call_group("desktop", "quit_game"), 380))
		_compact(col)
		var keys := label("CONTROLS\n" + Desktop.help_text(), 17, Color(0.82, 0.8, 0.72), false)
		keys.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		keys.offset_left = 40
		keys.offset_top = -340
		keys.offset_right = 420
		c.add_child(keys)
	# suggerimento a caso, stesso elenco della schermata LOADING
	var tip := label("TIP: " + String((load("res://scripts/ui/loading_screen.gd") as GDScript).call("random_tip")), 24, Color(0.9, 0.85, 0.7), false)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.anchor_left = 0.12
	tip.anchor_right = 0.88
	tip.anchor_top = 0.86
	tip.anchor_bottom = 0.97
	c.add_child(tip)
	return c

## PC: un pulsante in piu' (QUIT GAME), righe piu' basse
static func _compact(col: VBoxContainer) -> void:
	col.add_theme_constant_override("separation", 8)
	for b in col.get_children():
		if b is Button:
			(b as Button).custom_minimum_size.y = 62

## --------------------------------------------------------------- conferma
static func confirm(text: String, yes_text: String, yes_cb: Callable, no_cb: Callable) -> Control:
	var c := root()
	shade(c, 0.8)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.offset_left = -330
	box.offset_right = 330
	box.offset_top = -150
	box.offset_bottom = 150
	c.add_child(box)
	var l := label(text, 32, Color(1, 0.9, 0.7), false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(660, 0)
	box.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	row.add_child(button("CANCEL", no_cb, 280, true))
	row.add_child(button(yes_text, yes_cb, 280))
	return c

## --------------------------------------------------------------- crediti
static func credits(on_back: Callable) -> Control:
	var c := root()
	shade(c, 0.9)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 80
	box.offset_right = -80
	box.offset_top = 36
	box.offset_bottom = -36
	box.add_theme_constant_override("separation", 14)
	c.add_child(box)
	box.add_child(label("CREDITS", 52))
	var view := load("res://scripts/ui/credits_view.gd") as GDScript
	box.add_child(view.call("header"))
	box.add_child(view.call("scroll"))
	box.add_child(button("BACK", on_back, 300, true))
	return c

## --------------------------------------------------------------- fine partita
static func _stat_rows(stats: Array) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	for s in stats:
		var row := HBoxContainer.new()
		var a := label(String(s[0]), 28, Color(0.85, 0.8, 0.7), false)
		a.custom_minimum_size = Vector2(300, 0)
		row.add_child(a)
		row.add_child(label(String(s[1]), 28, Color(1, 0.92, 0.7), false))
		v.add_child(row)
	return v

static func game_over(flow: Node, stats: Array, has_checkpoint: bool) -> Control:
	var c := root()
	picture(c, "res://assets/ui/gameover_bg.jpg")
	shade(c, 0.35)
	var h := label("THE DARK CLAIMED DAX", 70, Color(0.85, 0.2, 0.15))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	h.offset_top = 40
	h.offset_bottom = 150
	c.add_child(h)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	col.offset_left = -200
	col.offset_right = 200
	col.offset_top = -220
	col.offset_bottom = -36
	c.add_child(col)
	var retry := button("RETRY LAST CHECKPOINT" if has_checkpoint else "RETRY", flow.on_retry, 400, true)
	col.add_child(retry)
	col.add_child(button("TITLE", flow.on_quit_to_title, 400))
	var st := _stat_rows(stats)
	st.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	st.offset_left = 48
	st.offset_top = -80
	st.offset_right = 600
	c.add_child(st)
	return c

static func victory(flow: Node, stats: Array) -> Control:
	var c := root()
	picture(c, "res://assets/ui/victory_bg.jpg")
	shade(c, 0.25)
	var h := label("YOU ESCAPED", 76, Color(1.0, 0.85, 0.5))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	h.offset_top = 30
	h.offset_bottom = 140
	c.add_child(h)
	var sub := label("THE COMPANY LOST ITS WEAPON", 34, Color(0.95, 0.95, 0.9))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	sub.offset_top = 140
	sub.offset_bottom = 190
	c.add_child(sub)
	var pan := ColorRect.new()      # pannello scuro dietro le statistiche: sulla neve non si leggevano
	pan.color = Color(0.02, 0.03, 0.05, 0.62)
	pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pan.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	pan.offset_left = 30
	pan.offset_top = -80
	pan.offset_right = 470
	pan.offset_bottom = 160
	c.add_child(pan)
	var st := _stat_rows(stats)
	st.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	st.offset_left = 48
	st.offset_top = -60
	st.offset_right = 600
	c.add_child(st)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	col.offset_left = -200
	col.offset_right = 200
	col.offset_top = -170
	col.offset_bottom = -36
	c.add_child(col)
	col.add_child(button("TITLE", flow.on_quit_to_title, 400, true))
	col.add_child(button("CREDITS", flow.on_credits, 400))
	return c
