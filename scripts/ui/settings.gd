class_name SettingsMenu
extends Control
## Menu IMPOSTAZIONI: volumi separati MASTER / MUSIC / EFFECTS / AMBIENT / VOICE, interruttore per bus, salvataggio automatico.
## Pensato per il telefono: righe alte, slider con presa grande, pulsanti grandi. Nessun flag di prova nel menu.

const Desktop = preload("res://scripts/ui/desktop.gd")
const ROWS := [["Master", "SET_MASTER"], ["Music", "SET_MUSIC"], ["SFX", "SET_SFX"], ["Ambient", "SET_AMBIENT"], ["Voice", "SET_VOICE"]]
var sliders: Dictionary = {}
var pct: Dictionary = {}
var mutebtn: Dictionary = {}
var _building := false

static func _knob(r: int, col: Color) -> ImageTexture:
	var img := Image.create(r * 2, r * 2, false, Image.FORMAT_RGBA8)
	for y in r * 2:
		for x in r * 2:
			var d := Vector2(x - r + 0.5, y - r + 0.5).length()
			if d < r - 1.0:
				img.set_pixel(x, y, col if d < r - 5.0 else Color(0.1, 0.08, 0.02, 1))
	return ImageTexture.create_from_image(img)

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fnt: Font = load("res://assets/fonts/SairaStencilOne-Regular.ttf") if ResourceLoader.exists("res://assets/fonts/SairaStencilOne-Regular.ttf") else ThemeDB.fallback_font
	var gold := Color(0.95, 0.8, 0.35)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.04, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var strip := ColorRect.new()          # banda gialla e nera in alto, come l'HUD
	strip.color = Color(0.95, 0.75, 0.1)
	strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	strip.custom_minimum_size = Vector2(0, 10)
	add_child(strip)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 70
	box.offset_right = -70
	box.offset_top = 22
	box.offset_bottom = -16
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	var t := Label.new()
	t.text = tr("SET_TITLE")
	t.add_theme_font_override("font", fnt)
	t.add_theme_font_size_override("font_size", 44)
	t.add_theme_color_override("font_color", gold)
	box.add_child(t)
	var sub := Label.new()
	sub.text = tr("SET_SUB")
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.6, 0.62, 0.68))
	box.add_child(sub)
	var knob := _knob(22, gold)
	var knob_h := _knob(26, Color(1.0, 0.95, 0.6))
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.14, 0.14, 0.16)
	track.set_corner_radius_all(6)
	track.content_margin_top = 8
	track.content_margin_bottom = 8
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.62, 0.1)
	fill.set_corner_radius_all(6)
	fill.content_margin_top = 8
	fill.content_margin_bottom = 8
	for r in ROWS:
		var bus: String = r[0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(row)
		var lb := Label.new()
		lb.text = tr(r[1])
		lb.custom_minimum_size = Vector2(250, 0)
		lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lb.add_theme_font_override("font", fnt)
		lb.add_theme_font_size_override("font_size", 30)
		lb.add_theme_color_override("font_color", Color(0.92, 0.9, 0.8))
		row.add_child(lb)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 100.0
		sl.step = 1.0
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.custom_minimum_size = Vector2(300, 54)
		sl.add_theme_icon_override("grabber", knob)
		sl.add_theme_icon_override("grabber_highlight", knob_h)
		sl.add_theme_icon_override("grabber_disabled", knob)
		sl.add_theme_stylebox_override("slider", track)
		sl.add_theme_stylebox_override("grabber_area", fill)
		sl.add_theme_stylebox_override("grabber_area_highlight", fill)
		sl.value_changed.connect(func(v: float): _on_slider(bus, v))
		sl.drag_ended.connect(func(_c: bool): _preview(bus))
		row.add_child(sl)
		sliders[bus] = sl
		var pc := Label.new()
		pc.custom_minimum_size = Vector2(90, 0)
		pc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pc.add_theme_font_size_override("font_size", 28)
		pc.add_theme_color_override("font_color", gold)
		row.add_child(pc)
		pct[bus] = pc
		var mb := Button.new()
		mb.toggle_mode = true
		mb.custom_minimum_size = Vector2(130, 54)
		mb.add_theme_font_size_override("font_size", 26)
		mb.toggled.connect(func(on: bool): _on_mute(bus, on))
		row.add_child(mb)
		mutebtn[bus] = mb
	_extra_rows(box, fnt, gold, knob, knob_h, track, fill)
	# in verticale le righe si allungano: slider e pulsanti restano centrati sull'etichetta
	for rw in box.get_children():
		if rw is HBoxContainer and rw.size_flags_vertical == Control.SIZE_EXPAND_FILL:
			for ch in rw.get_children():
				if not (ch is Label):
					ch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 24)
	box.add_child(bottom)
	var rst := Button.new()
	rst.text = tr("SET_RESET")
	rst.custom_minimum_size = Vector2(0, 76)
	rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rst.add_theme_font_size_override("font_size", 30)
	rst.pressed.connect(func():
		AudioSettings.reset_defaults()
		refresh())
	bottom.add_child(rst)
	drone2_btn = Button.new()      # Secondo drone volante; nella riga di fondo, con una riga a parte RESET e BACK uscivano dallo schermo
	drone2_btn.custom_minimum_size = Vector2(0, 76)
	drone2_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drone2_btn.add_theme_font_size_override("font_size", 26)
	drone2_btn.pressed.connect(func():
		GameSettings.set_second_drone(not GameSettings.second_drone())
		refresh())
	bottom.add_child(drone2_btn)
	var back := Button.new()
	back.text = tr("SET_BACK")
	back.custom_minimum_size = Vector2(0, 76)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.add_theme_font_size_override("font_size", 30)
	back.pressed.connect(close)
	bottom.add_child(back)
	refresh()

## righe di gioco: sensibilita' della camera, vibrazione, qualita' grafica (scripts/save/game_settings.gd)
var sens_slider: HSlider
var sens_pct: Label
var vib_btn: Button
var touch_btn: Button
var tap_btn: Button
var aim_btn: Button
const TOUCH_SIZES := [0.8, 1.0, 1.15, 1.3]
var qual_btn: Button
var full_btn: Button
var drone2_btn: Button
var blood_btn: Button
const QUAL_NAMES := ["LOW", "MEDIUM", "HIGH", "AUTO"]

func _extra_rows(box: VBoxContainer, fnt: Font, gold: Color, knob: Texture2D, knob_h: Texture2D, track: StyleBox, fill: StyleBox) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(row)
	var lb := Label.new()
	lb.text = "LOOK SPEED"
	lb.custom_minimum_size = Vector2(210, 0)
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.add_theme_font_override("font", fnt)
	lb.add_theme_font_size_override("font_size", 26)
	lb.add_theme_color_override("font_color", Color(0.92, 0.9, 0.8))
	row.add_child(lb)
	sens_slider = HSlider.new()
	sens_slider.min_value = 40.0
	sens_slider.max_value = 200.0
	sens_slider.step = 5.0
	sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens_slider.custom_minimum_size = Vector2(120, 56)
	sens_slider.add_theme_icon_override("grabber", knob)
	sens_slider.add_theme_icon_override("grabber_highlight", knob_h)
	sens_slider.add_theme_stylebox_override("slider", track)
	sens_slider.add_theme_stylebox_override("grabber_area", fill)
	sens_slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	sens_slider.value_changed.connect(func(v: float):
		if _building:
			return
		GameSettings.set_sensitivity(v / 100.0)
		sens_pct.text = "%d%%" % int(v))
	row.add_child(sens_slider)
	sens_pct = Label.new()
	sens_pct.custom_minimum_size = Vector2(80, 0)
	sens_pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sens_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sens_pct.add_theme_font_size_override("font_size", 28)
	sens_pct.add_theme_color_override("font_color", gold)
	row.add_child(sens_pct)
	vib_btn = Button.new()
	vib_btn.custom_minimum_size = Vector2(160, 56)
	vib_btn.add_theme_font_size_override("font_size", 22)
	vib_btn.pressed.connect(func():
		GameSettings.set_vibration(not GameSettings.vibrate_on())
		if GameSettings.vibrate_on():
			Input.vibrate_handheld(60)
		refresh())
	row.add_child(vib_btn)
	qual_btn = Button.new()
	qual_btn.custom_minimum_size = Vector2(160, 56)
	qual_btn.add_theme_font_size_override("font_size", 22)
	qual_btn.pressed.connect(func():
		AutoQuality.cycle()
		refresh())
	row.add_child(qual_btn)
	blood_btn = Button.new()
	blood_btn.custom_minimum_size = Vector2(230, 56)
	blood_btn.add_theme_font_size_override("font_size", 22)
	blood_btn.pressed.connect(func():
		GameSettings.set_reduced_blood(not GameSettings.reduced_blood())
		preload("res://scripts/render/blood_fx.gd").refresh()
		refresh())
	row.add_child(blood_btn)
	var crow := HBoxContainer.new()      # riga dei comandi touch
	crow.add_theme_constant_override("separation", 18)
	crow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(crow)
	var cl := Label.new()
	cl.text = "CONTROLS"
	cl.custom_minimum_size = Vector2(210, 0)
	cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cl.add_theme_font_override("font", fnt)
	cl.add_theme_font_size_override("font_size", 26)
	cl.add_theme_color_override("font_color", Color(0.92, 0.9, 0.8))
	crow.add_child(cl)
	touch_btn = Button.new()
	touch_btn.pressed.connect(func():
		var cur := GameSettings.touch()
		var i := 0
		while i < TOUCH_SIZES.size() and TOUCH_SIZES[i] <= cur + 0.01:
			i += 1
		GameSettings.set_touch(TOUCH_SIZES[i % TOUCH_SIZES.size()])
		refresh())
	aim_btn = Button.new()
	aim_btn.pressed.connect(func():
		GameSettings.set_aim_assist(not GameSettings.aim_assist())
		refresh())
	tap_btn = Button.new()
	tap_btn.pressed.connect(func():
		GameSettings.set_tap_fire(not GameSettings.tap_fire())
		refresh())
	for b in [touch_btn, aim_btn, tap_btn]:
		b.custom_minimum_size = Vector2(0, 58)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 24)
		crow.add_child(b)
	if Desktop.on():      # sul PC i comandi touch non servono: resta lo schermo intero
		for b in [vib_btn, touch_btn, aim_btn, tap_btn]:
			b.visible = false
		cl.text = "SCREEN"
		full_btn = Button.new()
		full_btn.custom_minimum_size = Vector2(0, 58)
		full_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		full_btn.add_theme_font_size_override("font_size", 24)
		full_btn.pressed.connect(func():
			get_tree().call_group("desktop", "toggle_fullscreen")
			refresh())
		crow.add_child(full_btn)

func refresh() -> void:
	_building = true
	if sens_slider != null:
		sens_slider.value = GameSettings.sens() * 100.0
		sens_pct.text = "%d%%" % int(GameSettings.sens() * 100.0)
		vib_btn.text = "VIBRATE " + ("ON" if GameSettings.vibrate_on() else "OFF")
		touch_btn.text = "BUTTONS %d%%" % int(round(GameSettings.touch() * 100.0))
		tap_btn.text = "TAP TO SHOOT " + ("ON" if GameSettings.tap_fire() else "OFF")
		aim_btn.text = "AIM ASSIST " + ("ON" if GameSettings.aim_assist() else "OFF")
		drone2_btn.text = "SECOND DRONE " + ("ON" if GameSettings.second_drone() else "OFF")
		blood_btn.text = "BLOOD: " + ("REDUCED" if GameSettings.reduced_blood() else "REALISTIC")
		if full_btn != null:
			var desk := get_tree().get_first_node_in_group("desktop")
			full_btn.text = ("FULL SCREEN" if desk != null and desk.fullscreen else "WINDOW") + "  (F11)"
		qual_btn.text = "GFX " + String(QUAL_NAMES[clampi(AutoQuality.setting, 0, 3)])
	for r in ROWS:
		var bus: String = r[0]
		(sliders[bus] as HSlider).value = float(AudioSettings.vol[bus]) * 100.0
		(pct[bus] as Label).text = "%d%%" % int(round(float(AudioSettings.vol[bus]) * 100.0))
		var mb: Button = mutebtn[bus]
		mb.button_pressed = bool(AudioSettings.mute[bus])
		_label_mute(bus)
	_building = false

func _label_mute(bus: String) -> void:
	var m: bool = bool(AudioSettings.mute[bus])
	var mb: Button = mutebtn[bus]
	if bus == "Music":
		mb.text = tr("SET_OFF") if m else tr("SET_ON")
	else:
		mb.text = tr("SET_MUTED") if m else tr("SET_ON")
	mb.modulate = Color(1, 0.55, 0.45) if m else Color(0.6, 1.0, 0.65)

func _on_slider(bus: String, v: float) -> void:
	if _building:
		return
	AudioSettings.set_volume(bus, v / 100.0)
	(pct[bus] as Label).text = "%d%%" % int(round(v))

func _on_mute(bus: String, on: bool) -> void:
	if _building:
		return
	AudioSettings.set_mute(bus, on)
	_label_mute(bus)
	_preview(bus)

## suono di prova quando si muove lo slider degli effetti (o del master / ambiente)
func _preview(bus: String) -> void:
	if bus == "SFX" or bus == "Master" or bus == "Ambient":
		Sfx.play("pickup" if bus != "Ambient" else "hum", -6.0)

func open() -> void:
	refresh()
	move_to_front()
	visible = true
	get_tree().paused = true

func close() -> void:
	visible = false
	get_tree().paused = false
