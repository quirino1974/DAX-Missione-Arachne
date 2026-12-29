extends Control
## Diario degli indizi: elenco a sinistra, testo a destra. Mette il gioco in pausa mentre e' aperto.

signal closed

var list_box: VBoxContainer
var title_lbl: Label
var text_lbl: RichTextLabel
var empty_lbl: Label
var selected := ""
var title_head: Label
var close_btn: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.025, 0.02, 0.93)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var root := VBoxContainer.new()
	margin.add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	var t := Label.new()
	title_head = t
	t.text = tr("DIARY_TITLE")
	t.add_theme_font_size_override("font_size", 34)
	t.add_theme_color_override("font_color", Color(1.0, 0.78, 0.45))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := Button.new()
	close_btn = close
	close.text = tr("DIARY_CLOSE")
	close.add_theme_font_size_override("font_size", 28)
	close.custom_minimum_size = Vector2(170, 56)
	close.pressed.connect(close_panel)
	head.add_child(close)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	root.add_child(body)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(430, 0)
	body.add_child(sc)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list_box)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	title_lbl = Label.new()
	title_lbl.add_theme_font_size_override("font_size", 30)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.6))
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(title_lbl)
	text_lbl = RichTextLabel.new()
	text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_lbl.add_theme_font_size_override("normal_font_size", 28)
	text_lbl.add_theme_color_override("default_color", Color(0.92, 0.88, 0.8))
	right.add_child(text_lbl)

func open_at(id := "") -> void:
	if id == "" or id == "objectives":
		Objectives.unread = false      # Aprendo la pagina degli obiettivi la novita' e' vista
	title_head.text = tr("DIARY_TITLE")
	close_btn.text = tr("DIARY_CLOSE")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = true
	get_tree().paused = true
	_rebuild()
	if id == "":
		id = "objectives"      # aprendo il diario a mano si vede subito cosa fare (l'ultimo indizio e' in fondo alla pagina OBJECTIVES)
	_show(id)

func close_panel() -> void:
	visible = false
	get_tree().paused = false
	closed.emit()

func _rebuild() -> void:
	for c in list_box.get_children():
		c.queue_free()
	var ob := Button.new()
	ob.text = "OBJECTIVES"
	ob.alignment = HORIZONTAL_ALIGNMENT_LEFT
	ob.add_theme_font_size_override("font_size", 25)
	ob.custom_minimum_size = Vector2(0, 54)
	ob.pressed.connect(_show.bind("objectives"))
	list_box.add_child(ob)
	var kb := Button.new()
	kb.text = tr("DIARY_KEYS")
	kb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	kb.add_theme_font_size_override("font_size", 25)
	kb.custom_minimum_size = Vector2(0, 54)
	kb.pressed.connect(_show.bind("keys"))
	list_box.add_child(kb)
	if Secrets.count() > 0 or Secrets.has_uv():
		var sb := Button.new()
		sb.text = tr("DIARY_SEALS") + "  %d/%d" % [Secrets.count(), Secrets.SEAL_COUNT]
		sb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sb.add_theme_font_size_override("font_size", 25)
		sb.custom_minimum_size = Vector2(0, 54)
		sb.pressed.connect(_show.bind("seals"))
		list_box.add_child(sb)
	if Secrets.has_flag("cipher"):
		var cb := Button.new()
		cb.text = tr("DIARY_CIPHER")
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.add_theme_font_size_override("font_size", 25)
		cb.custom_minimum_size = Vector2(0, 54)
		cb.pressed.connect(_show.bind("cipher"))
		list_box.add_child(cb)
	if GameState.clues.is_empty():
		var l := Label.new()
		l.text = tr("DIARY_EMPTY")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 26)
		list_box.add_child(l)
		return
	for id in GameState.CLUE_IDS:
		if not (id in GameState.clues):
			continue
		var b := Button.new()
		b.text = tr(id.to_upper() + "_TITLE")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 25)
		b.custom_minimum_size = Vector2(0, 54)
		b.pressed.connect(_show.bind(id))
		list_box.add_child(b)

func _show(id: String) -> void:
	selected = id
	if id == "":
		title_lbl.text = ""
		text_lbl.text = tr("DIARY_SELECT")
		return
	if id == "objectives":
		title_lbl.text = "OBJECTIVES"
		text_lbl.bbcode_enabled = true
		text_lbl.text = Objectives.page_text()
		return
	if id == "keys":
		title_lbl.text = tr("DIARY_KEYS")
		var lines := ""
		for kd in GameState.KEY_DEFS:
			var st: String = GameState.keys.get(kd[0], "")
			var stt := tr("KEY_STATE_NONE") if st == "" else (tr("KEY_STATE_FOUND") if st == "found" else tr("KEY_STATE_USED"))
			var nm := tr(kd[1]) if st != "" else "???"
			lines += "[b]%s[/b]\n%s %s\n%s %s\n\n" % [nm, tr("KEY_OPENS"), tr(kd[2]) if st != "" else "???", tr("KEY_STATUS"), stt]
		text_lbl.text = ""
		text_lbl.bbcode_enabled = true
		text_lbl.text = lines
		return
	if id == "cipher":
		title_lbl.text = tr("DIARY_CIPHER")
		text_lbl.bbcode_enabled = false
		text_lbl.text = tr("DIARY_CIPHER_TEXT")
		return
	if id == "seals":
		title_lbl.text = tr("DIARY_SEALS")
		text_lbl.bbcode_enabled = false
		var ls := tr("DIARY_SEALS_INTRO") + "\n\n" + tr("DIARY_SEALS_COUNT") % [Secrets.count(), Secrets.SEAL_COUNT] + "\n\n"
		for k in range(1, Secrets.SEAL_COUNT + 1):      # I sigilli non trovati con l'indizio gia' dato appaiono come ipotesi con "?"
			var st := "[found] " + tr("SEAL_%d_NOTE" % k) if Secrets.seals.has(k) else ("[?] " + tr("SEALHINT_%d" % k) if Objectives.seal_hint_known(k) else "[?] ???")
			ls += ("%d. " % k) + st + "\n"
		text_lbl.text = ls
		return
	text_lbl.bbcode_enabled = false
	title_lbl.text = tr(id.to_upper() + "_TITLE")
	text_lbl.text = tr(id.to_upper() + "_TEXT")
