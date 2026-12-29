extends Control
class_name Keypad
## Tastierino numerico a 4 cifre (pannello del portone del bunker). Gioco in pausa mentre e' aperto. Tasti a schermo, tastiera numerica, Invio, Backspace, Esc.

signal solved
const CODE := "1870"      # anno di nascita di Lenin
var code := CODE
var entry := ""
var shown: Label
var info: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.03, 0.82)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var pn := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.13, 0.12)
	sb.set_border_width_all(4)
	sb.border_color = Color(0.45, 0.42, 0.3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(22)
	pn.add_theme_stylebox_override("panel", sb)
	cc.add_child(pn)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pn.add_child(v)
	var t := Label.new()
	t.text = tr("LBL_KEYPAD_TITLE")
	t.add_theme_font_size_override("font_size", 26)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	shown = Label.new()
	shown.add_theme_font_size_override("font_size", 56)
	shown.add_theme_color_override("font_color", Color(0.3, 1.0, 0.45))
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shown.custom_minimum_size = Vector2(300, 80)
	v.add_child(shown)
	info = Label.new()
	info.add_theme_font_size_override("font_size", 22)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "C", "0", "OK"]:
		var b := Button.new()
		b.text = k
		b.custom_minimum_size = Vector2(110, 84)
		b.add_theme_font_size_override("font_size", 38)
		b.pressed.connect(_key.bind(k))
		g.add_child(b)
	var cl := Button.new()
	cl.text = tr("ABOUT_BACK")
	cl.custom_minimum_size = Vector2(0, 60)
	cl.add_theme_font_size_override("font_size", 26)
	cl.pressed.connect(close)
	v.add_child(cl)
	_refresh()

func open() -> void:
	code = CODE
	_open_common()

## stesso tastierino con un altro codice (armadietto, console):
func open_with(c: String) -> void:
	code = c
	_open_common()

func _open_common() -> void:
	entry = ""
	info.text = ""
	_refresh()
	visible = true
	get_tree().paused = true

func close() -> void:
	visible = false
	get_tree().paused = false

func _refresh() -> void:
	var s := entry
	while s.length() < 4:
		s += "_"
	shown.text = " ".join(s.split(""))

func _key(k: String) -> void:
	Sfx.play("click")
	if k == "C":
		entry = ""
	elif k == "OK":
		_submit()
		return
	elif entry.length() < 4:
		entry += k
	info.text = ""
	_refresh()

func _submit() -> void:
	if entry == code:
		close()
		GameState.direct(func(): solved.emit())
	else:
		info.text = tr("LBL_KEYPAD_NO")
		info.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25))
		entry = ""
		_refresh()
		Sfx.play("static", -8.0)

func _unhandled_key_input(ev: InputEvent) -> void:
	if not visible or not ev.pressed:
		return
	var e := ev as InputEventKey
	if e.keycode >= KEY_0 and e.keycode <= KEY_9:
		_key(str(e.keycode - KEY_0))
	elif e.keycode >= KEY_KP_0 and e.keycode <= KEY_KP_9:
		_key(str(e.keycode - KEY_KP_0))
	elif e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER:
		_submit()
	elif e.keycode == KEY_BACKSPACE:
		entry = entry.substr(0, maxi(entry.length() - 1, 0))
		_refresh()
	elif e.keycode == KEY_ESCAPE:
		close()
	get_viewport().set_input_as_handled()
