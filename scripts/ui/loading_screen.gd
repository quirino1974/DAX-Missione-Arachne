extends Control
## Schermata LOADING riutilizzabile: sfondo, scritta LOADING, barra e suggerimenti a rotazione (testo inglese).
## Ogni passaggio che altrimenti resterebbe nero la usa: avvio del gioco, ritorno al titolo, ripetizione, ingresso in miniera.
## Uso: var ld = load("res://scripts/ui/loading_screen.gd").attach(nodo); ld.bar.value = 0.5; ld.dismiss() (dissolvenza in uscita, poi si libera da sola).

const TIPS := [
	"The torch battery lasts about five minutes. Switch it off in safe corridors.",
	"Gas wears out your filter. Find spare filters before going deeper.",
	"Rex covers you, but its weapon overheats after long fire.",
	"Moschito scans for life forms and marks hazards on the map.",
	"Every file you find is saved in the Diary. Open OBJECTIVES to see what to do next.",
	"Locked doors need a key. The KEYS page shows the ones you hold.",
	"Six brass seals are hidden in the base. Look where nobody is supposed to look.",
	"Crates and lockers hold ammo, batteries and medkits.",
	"Not every fight is worth winning. Spiders follow noise.",
	"The elevator needs power: find the generator first.",
]

static func random_tip() -> String:
	return String(TIPS[randi() % TIPS.size()])

var bar: ProgressBar
var tip_lbl: Label
var title_lbl: Label
var tip_i := 0
var tip_t := 0.0
var dots_t := 0.0
var done := false
var auto_fill := false          # senza progresso reale la barra avanza da sola fino al 90% (non resta ferma)
var base_text := "LOADING"

static func attach(parent: Node, layer := 90, text := "LOADING", fade_in := 0.0) -> Control:
	var holder: Node = parent
	if layer >= 0:
		var cl := CanvasLayer.new()
		cl.layer = layer
		cl.process_mode = Node.PROCESS_MODE_ALWAYS
		parent.add_child(cl)
		cl.set_meta("loading_layer", true)
		holder = cl
	var l: Control = (load("res://scripts/ui/loading_screen.gd") as GDScript).new()
	l.base_text = text
	holder.add_child(l)
	if fade_in > 0.0:
		l.modulate.a = 0.0
		l.create_tween().tween_property(l, "modulate:a", 1.0, fade_in)
	return l

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# le immagini di titolo e intro si caricano in un thread mentre si aspetta: all'apertura dei pannelli non c'e' piu' il frame lungo del decoding
	for pth in ["res://assets/ui/title_keyart.jpg", "res://assets/ui/intro_01.jpg", "res://assets/ui/intro_02.jpg", "res://assets/ui/intro_03.jpg", "res://assets/ui/emblem_arachne.png"]:
		if ResourceLoader.exists(pth):
			ResourceLoader.load_threaded_request(pth)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.03, 1)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var bgp := "res://assets/ui/loading_bg.jpg"
	if ResourceLoader.exists(bgp):
		var t := TextureRect.new()
		t.texture = load(bgp)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t)
	var box := CenterContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	box.add_child(vb)
	title_lbl = Label.new()
	title_lbl.text = base_text
	title_lbl.add_theme_font_override("font", DaxScreens.font())
	title_lbl.add_theme_font_size_override("font_size", 44)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.8, 0.35))
	title_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title_lbl.add_theme_constant_override("outline_size", 6)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title_lbl)
	bar = ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(420, 16)
	vb.add_child(bar)
	tip_lbl = DaxScreens.label("", 26, Color(0.9, 0.85, 0.7), false)
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_lbl.anchor_left = 0.12
	tip_lbl.anchor_right = 0.88
	tip_lbl.anchor_top = 0.76
	tip_lbl.anchor_bottom = 0.93
	add_child(tip_lbl)
	tip_i = randi() % TIPS.size()
	tip_lbl.text = "TIP: " + String(TIPS[tip_i])

func _process(delta: float) -> void:
	if done:
		return
	tip_t += delta
	if tip_t > 4.5:
		tip_t = 0.0
		tip_i = (tip_i + 1) % TIPS.size()
		tip_lbl.text = "TIP: " + String(TIPS[tip_i])
	dots_t += delta
	title_lbl.text = base_text + ".".repeat(int(dots_t * 2.0) % 4)
	if auto_fill and bar.value < 0.9:
		bar.value = minf(0.9, bar.value + delta * 0.12 * (1.0 - bar.value))

## dissolvenza in uscita (nessuno stacco brusco) e liberazione
func dismiss(secs := 0.5) -> void:
	if done:
		return
	done = true
	bar.value = 1.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, secs)
	tw.tween_callback(func():
		var p := get_parent()
		if p != null and p.has_meta("loading_layer"):      # solo lo strato creato da attach: quello di chi ospita la schermata (finale) resta
			p.queue_free()
		else:
			queue_free())
