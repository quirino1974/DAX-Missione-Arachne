class_name IntroCine
extends Control
## Intro cinematica: pannelli fissi con movimento lento (zoom/parallasse), didascalia a macchina da scrivere, titolo con scossone.
## Usa assets/ui/intro_01..03.jpg se presenti (i pannelli mancanti vengono saltati). Tocco = avanza, SKIP = salta tutto.

signal finished(skipped: bool)

const PANELS := [
	["res://assets/ui/intro_01.jpg", "ZOGRED MINE, TODAY. A high plateau in the Karaksu range. An expedition digging in Gallery 9 breaks through the rock of a mountain that hides a secret."],
	["res://assets/ui/intro_02.jpg", "Behind it, an underground base that was sealed after an accident in 1992 and has stayed shut for over thirty years. Two of the mine's men come back up talking of aggressive spiders and things that should not be alive."],
	["res://assets/ui/intro_03.jpg", "The MDSC LAB expedition, sent a few days ago and unknown to the rest of the world, has gone silent. The Company sends Dax to find it."],
]
const PANEL_SECS := 6.5

static func available() -> bool:
	for p in PANELS:
		if ResourceLoader.exists(p[0]):
			return true
	return false

var tw: Tween
var cap: Label
var pic: TextureRect
var pic_b: TextureRect          # seconda immagine: la nuova entra mentre la vecchia esce (dissolvenza incrociata, mai nero in mezzo)
var done := false
var skip_req := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var clip := Control.new()
	clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	pic = TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.modulate.a = 0.0
	clip.add_child(pic)
	pic_b = TextureRect.new()
	pic_b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic_b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic_b.modulate.a = 0.0
	clip.add_child(pic_b)
	var vig := ColorRect.new()          # fascia scura in basso per la didascalia
	vig.color = Color(0, 0, 0, 0.55)
	vig.anchor_top = 0.74
	vig.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE)
	vig.anchor_top = 0.72
	vig.anchor_bottom = 1.0
	vig.offset_top = 0
	vig.offset_bottom = 0
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig)
	cap = DaxScreens.label("", 30, Color(0.95, 0.9, 0.75), false)
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.anchor_left = 0.1
	cap.anchor_right = 0.9
	cap.anchor_top = 0.745
	cap.anchor_bottom = 0.97
	cap.visible_ratio = 0.0
	add_child(cap)
	var skip := DaxScreens.button("SKIP", func(): _finish(true), 150)
	skip.custom_minimum_size = Vector2(150, 56)
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.offset_left = -170
	skip.offset_right = -20
	skip.offset_top = 16
	skip.offset_bottom = 72
	add_child(skip)
	gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_next())
	_run()

var _advance := false
func _next() -> void:
	_advance = true

func _run() -> void:
	var first := true
	for p in PANELS:
		if done:
			return
		if not ResourceLoader.exists(p[0]):
			continue
		# il caricamento della texture avviene qui, a ogni pannello, ma le immagini sono piccole (jpg): nessun frame lungo
		await _show_panel(String(p[0]), String(p[1]), first)
		first = false
	if not done:
		await _title_slam()
	_finish(false)

## mostra un pannello: la nuova immagine entra in dissolvenza SOPRA la precedente, che continua il suo movimento e sparisce solo a dissolvenza finita
var front: TextureRect = null
func _show_panel(path: String, text: String, first: bool) -> void:
	_advance = false
	var nxt := pic_b if front == pic else pic
	var cur := front
	nxt.texture = load(path)
	var sz := get_viewport_rect().size
	nxt.size = sz * 1.18
	nxt.position = Vector2(-sz.x * 0.04, -sz.y * 0.03)
	nxt.modulate.a = 0.0
	nxt.get_parent().move_child(nxt, -1)
	var fade := 0.9 if first else 1.4
	var tn := create_tween().set_parallel(true)
	tn.tween_property(nxt, "modulate:a", 1.0, fade)
	tn.tween_property(nxt, "position", Vector2(-sz.x * 0.14, -sz.y * 0.12), PANEL_SECS + fade + 1.0).set_trans(Tween.TRANS_SINE)
	tw = tn
	front = nxt
	if cur != null:
		get_tree().create_timer(fade + 0.05).timeout.connect(func(): cur.modulate.a = 0.0)
	# didascalia: la vecchia sfuma e la nuova si scrive; nessun salto
	if not first:
		var cout := create_tween()
		cout.tween_property(cap, "modulate:a", 0.0, 0.5)
		await cout.finished
	cap.text = text
	_fit_caption(text)
	cap.visible_ratio = 0.0
	cap.modulate.a = 1.0
	var ct := create_tween()
	ct.tween_property(cap, "visible_ratio", 1.0, minf(PANEL_SECS - 1.5, text.length() * 0.045))
	var t := 0.0
	while t < PANEL_SECS and not _advance and not done:
		await get_tree().process_frame
		t += get_process_delta_time()

## la didascalia deve stare tutta nella fascia scura (anche con 4 righe o su schermi stretti): si riduce il corpo del testo finche' ci sta
func _fit_caption(text: String) -> void:
	var sz := get_viewport_rect().size
	var w := sz.x * (cap.anchor_right - cap.anchor_left)
	var h := sz.y * (cap.anchor_bottom - cap.anchor_top)
	var f: Font = cap.get_theme_font("font")
	var fs := 30
	while fs > 16 and f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, w, fs).y > h:
		fs -= 1
	cap.add_theme_font_size_override("font_size", fs)

func _title_slam() -> void:
	var out := create_tween().set_parallel(true)
	out.tween_property(pic, "modulate:a", 0.0, 0.8)
	out.tween_property(pic_b, "modulate:a", 0.0, 0.8)
	out.tween_property(cap, "modulate:a", 0.0, 0.5)
	await out.finished
	cap.text = ""
	cap.modulate.a = 1.0
	var l := DaxScreens.label("DAX: Missione Arachne", 96, Color(0.95, 0.72, 0.32))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.offset_left = -600
	l.offset_right = 600
	l.offset_top = -60
	l.offset_bottom = 60
	l.pivot_offset = Vector2(600, 60)
	l.scale = Vector2(2.4, 2.4)
	l.modulate.a = 0.0
	add_child(l)
	Sfx.play("explosion", -8.0, 1.4)
	var s := create_tween().set_parallel(true)
	s.tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	s.tween_property(l, "modulate:a", 1.0, 0.2)
	await s.finished
	for i in 8:                                   # scossone
		l.position += Vector2(randf_range(-14, 14), randf_range(-10, 10))
		await get_tree().create_timer(0.04).timeout
		l.position = Vector2.ZERO + (l.position * 0.0)
	await get_tree().create_timer(2.0).timeout

func _finish(skipped: bool) -> void:
	if done:
		return
	done = true
	if tw != null:
		tw.kill()
	finished.emit(skipped)
	# l'intro non sparisce di colpo: si dissolve sulla schermata che il flusso ha messo sotto (blueprint o gioco)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var o := create_tween()
	o.tween_property(self, "modulate:a", 0.0, 0.5 if skipped else 1.0)
	o.tween_callback(queue_free)
