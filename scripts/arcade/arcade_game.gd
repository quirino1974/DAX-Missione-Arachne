class_name ArcadeGame
extends Control
## Base dei minigiochi da sala giochi. Giochi, grafica e suoni sono PROPRI: si riprendono solo meccaniche storiche generiche, mai nomi,
## grafica o suoni di terzi. Area logica 640x480 scalata; comandi tramite `inp` (tastiera o pulsanti a schermo), punteggio in `score`.

signal finished(score: int)
const W := 640.0
const H := 480.0
var inp := {"left": false, "right": false, "up": false, "down": false, "act": false}
var act_pressed := false       # fronte di salita del pulsante azione (si consuma)
var score := 0
var over := false
var t := 0.0
var title := ""
var col_fg := Color(0.4, 1.0, 0.5)
var col_bg := Color(0.0, 0.05, 0.02)

## tocco/clic su un punto dello schermo: coordinate logiche 640x480 (i giochi che lo usano lo ridefiniscono)
func tap(_p: Vector2) -> void:
	pass

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var k := minf(size.x / W, size.y / H)
		var off := (size - Vector2(W, H) * k) * 0.5
		tap(((ev as InputEventMouseButton).position - off) / k)
	elif ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed:
		var k2 := minf(size.x / W, size.y / H)
		var off2 := (size - Vector2(W, H) * k2) * 0.5
		tap(((ev as InputEventScreenTouch).position - off2) / k2)

func press_act() -> void:
	act_pressed = true

func _process(delta: float) -> void:
	t += delta
	if not over:
		step(minf(delta, 0.05))
	act_pressed = false
	queue_redraw()

func step(_d: float) -> void:
	pass

func end_game() -> void:
	if over:
		return
	over = true
	finished.emit(score)

func _draw() -> void:
	var k := minf(size.x / W, size.y / H)
	var off := (size - Vector2(W, H) * k) * 0.5
	draw_set_transform(off, 0.0, Vector2(k, k))
	draw_rect(Rect2(0, 0, W, H), col_bg)
	paint()
	# scanline e bordo, come un monitor CRT
	for y in range(0, int(H), 4):
		draw_line(Vector2(0, y), Vector2(W, y), Color(0, 0, 0, 0.18), 1.0)
	draw_rect(Rect2(0, 0, W, H), Color(col_fg.r, col_fg.g, col_fg.b, 0.5), false, 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func paint() -> void:
	pass

func txt(p: Vector2, s: String, sz := 22, col := Color(-1, 0, 0, 0)) -> void:
	var c := col_fg if col.r < 0 else col
	draw_string(ThemeDB.fallback_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)

func hud() -> void:
	txt(Vector2(16, 28), "SCORE %d" % score, 22)
	txt(Vector2(W - 220, 28), title, 18, Color(col_fg.r, col_fg.g, col_fg.b, 0.7))
