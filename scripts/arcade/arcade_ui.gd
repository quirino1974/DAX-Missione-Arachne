class_name ArcadeUI
extends CanvasLayer
## Schermata di gioco a tutto schermo del cabinato: il minigioco, i comandi a schermo per il telefono (croce direzionale e AZIONE, pulsanti grandi),
## tastiera (frecce/WASD, spazio, Esc), inserimento delle 3 iniziali per il record, classifica salvata in user://arcade.cfg. Il resto del gioco e' in pausa.

signal closed(best_score: int)
const Desktop = preload("res://scripts/ui/desktop.gd")
const GAMES := {
	"TENNIS FOR TWO": "res://scripts/arcade/game_tennis.gd",
	"SPACE DUEL": "res://scripts/arcade/game_duel.gd",
	"WORM": "res://scripts/arcade/game_worm.gd",
	"MOON LANDING": "res://scripts/arcade/game_moon.gd",
	"TIC-TAC-TOE": "res://scripts/arcade/game_ttt.gd"}
var path := "user://arcade.cfg"
var game: ArcadeGame
var game_name := ""
var root: Control
var title_lbl: Label
var info: Label
var entering := false
var letters := [0, 0, 0]
var slot := 0
var final_score := 0
var entry_panel: Control
var entry_lbl: Label
var last_best := 0

static func load_table(p: String, gname: String) -> Array:
	var cf := ConfigFile.new()
	if cf.load(p) != OK:
		return []
	return cf.get_value("scores", gname, [])

static func add_score(p: String, gname: String, initials: String, sc: int) -> Array:
	var tbl := load_table(p, gname)
	tbl.append([initials, sc])
	tbl.sort_custom(func(a, b): return int(a[1]) > int(b[1]))
	tbl = tbl.slice(0, 5)
	var cf := ConfigFile.new()
	cf.load(p)
	cf.set_value("scores", gname, tbl)
	cf.save(p)
	return tbl

static func qualifies(p: String, gname: String, sc: int) -> bool:
	if sc <= 0:
		return false
	var tbl := load_table(p, gname)
	return tbl.size() < 5 or sc > int((tbl[tbl.size() - 1] as Array)[1])

func open(gname: String) -> void:
	game_name = gname
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.01, 0.015)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	game = (load(String(GAMES[gname])) as GDScript).new() as ArcadeGame
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.offset_left = 200
	game.offset_right = -200
	game.offset_top = 20
	game.offset_bottom = -135
	game.process_mode = Node.PROCESS_MODE_ALWAYS
	game.finished.connect(_on_finished)
	root.add_child(game)
	_controls()
	var quit := Button.new()
	quit.text = "X"
	quit.add_theme_font_size_override("font_size", 28)
	quit.custom_minimum_size = Vector2(80, 70)
	quit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	quit.position = Vector2(-90, 10)
	quit.pressed.connect(close)
	root.add_child(quit)
	var tbl := load_table(path, gname)
	var best := "BEST " + (("%s %d" % [(tbl[0] as Array)[0], (tbl[0] as Array)[1]]) if not tbl.is_empty() else "---")
	info = Label.new()
	info.text = best
	info.add_theme_color_override("font_color", Color(0.9, 0.8, 0.4))
	info.position = Vector2(70, 56)
	root.add_child(info)
	get_tree().paused = true

func _btn(txt: String, pos: Vector2, size: Vector2, key: String, act := false) -> void:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 34)
	b.custom_minimum_size = size
	b.size = size
	b.position = pos
	b.focus_mode = Control.FOCUS_NONE
	b.modulate = Color(1, 1, 1, 0.55)
	b.button_down.connect(func():
		if entering:
			_entry_key(key)
		else:
			game.inp[key] = true
			if act:
				game.press_act())
	b.button_up.connect(func():
		if game != null:
			game.inp[key] = false)
	b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if key != "act" else Control.PRESET_BOTTOM_RIGHT)
	root.add_child(b)

func _controls() -> void:
	var s := Vector2(120, 100)
	if Desktop.on():      # sul PC si gioca da tastiera: niente croce a schermo
		var hint := Label.new()
		hint.text = "ARROWS / WASD = MOVE     SPACE = ACTION     ESC = LEAVE"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.add_theme_font_size_override("font_size", 26)
		hint.add_theme_color_override("font_color", Color(0.9, 0.8, 0.4))
		hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		hint.offset_top = -80
		hint.offset_bottom = -30
		root.add_child(hint)
		return
	# croce direzionale in basso a sinistra, AZIONE in basso a destra
	_btn("<", Vector2(10, -s.y - 10), s, "left")
	_btn(">", Vector2(10 + s.x * 2 + 20, -s.y - 10), s, "right")
	_btn("^", Vector2(10 + s.x + 10, -s.y * 2 - 20), s, "up")
	_btn("v", Vector2(10 + s.x + 10, -s.y - 10), s, "down")
	_btn("ACTION", Vector2(-260, -s.y - 20), Vector2(240, 130), "act", true)

func _input(ev: InputEvent) -> void:
	if game == null:
		return
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var key := ""
		match k.keycode:
			KEY_LEFT, KEY_A: key = "left"
			KEY_RIGHT, KEY_D: key = "right"
			KEY_UP, KEY_W: key = "up"
			KEY_DOWN, KEY_S: key = "down"
			KEY_SPACE, KEY_ENTER, KEY_CTRL: key = "act"
		if k.keycode == KEY_ESCAPE and k.pressed:
			close()
			get_viewport().set_input_as_handled()
			return
		if key != "":
			if entering:
				if k.pressed and not k.echo:
					_entry_key(key)
			else:
				game.inp[key] = k.pressed
				if k.pressed and key == "act" and not k.echo:
					game.press_act()
			get_viewport().set_input_as_handled()

func _on_finished(sc: int) -> void:
	final_score = sc
	last_best = sc
	if qualifies(path, game_name, sc):
		_start_entry()
	else:
		info.text = "GAME OVER   SCORE %d" % sc
		get_tree().create_timer(2.5, true, false, true).timeout.connect(close)

func _start_entry() -> void:
	entering = true
	for k in game.inp:
		game.inp[k] = false
	entry_panel = ColorRect.new()
	(entry_panel as ColorRect).color = Color(0, 0, 0, 0.82)
	entry_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(entry_panel)
	entry_lbl = Label.new()
	entry_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	entry_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	entry_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	entry_lbl.add_theme_font_size_override("font_size", 40)
	entry_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.4))
	entry_panel.add_child(entry_lbl)
	_entry_refresh()

func _entry_text() -> String:
	var s := ""
	for i in 3:
		var ch := char(65 + int(letters[i]))
		s += ("[%s]" % ch) if i == slot else (" %s " % ch)
		s += " "
	return "NEW RECORD  %d\n\nENTER YOUR INITIALS\n\n%s\n\nUP/DOWN = LETTER   LEFT/RIGHT = SLOT   %s = OK" % [final_score, s, "SPACE" if Desktop.on() else "ACTION"]

func _entry_refresh() -> void:
	entry_lbl.text = _entry_text()

func _entry_key(key: String) -> void:
	match key:
		"up": letters[slot] = (int(letters[slot]) + 1) % 26
		"down": letters[slot] = (int(letters[slot]) + 25) % 26
		"left": slot = (slot + 2) % 3
		"right": slot = (slot + 1) % 3
		"act":
			if slot < 2:
				slot += 1
			else:
				var ini := char(65 + int(letters[0])) + char(65 + int(letters[1])) + char(65 + int(letters[2]))
				add_score(path, game_name, ini, final_score)
				entering = false
				close()
				return
	_entry_refresh()

func close() -> void:
	get_tree().paused = false
	closed.emit(last_best)
	queue_free()
