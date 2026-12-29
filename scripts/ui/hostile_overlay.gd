class_name HostileOverlay
extends Control
## Scritta e indicatore di direzione dell'ALLARME ANTICIPATO del drone, in stile HUD di un drone militare attuale:
## bolla piccola sul bordo sinistro nel formato degli avvisi di Moschito (prima era una scritta grande al centro), testo in maiuscolo (HOSTILE LIFE FORM DETECTED / MULTIPLE HOSTILE LIFE FORMS DETECTED),
## riga dati (nome del drone, rilevamento, distanza, tempo stimato) e frecce sottili sul bordo dello schermo verso la provenienza.
## Compare e sfuma; le scritte sono in coda (mai due insieme, nessuna sovrapposizione). Gruppo "hostile_overlay".

const FADE_IN := 0.25
const HOLD := 2.6
const FADE_OUT := 0.9
const RED := Color(1.0, 0.28, 0.18)
const AMBER := Color(1.0, 0.72, 0.2)
const BUBBLE_X := 14.0      # Posizione della bolla (bordo sinistro, sotto le barre); i messaggi del HUD scendono sotto di essa
const BUBBLE_Y := 150.0

var font: Font
var queue: Array = []        # in attesa: {text, sub, dirs, drone, plural, range, eta}
var cur: Dictionary = {}     # in corso
var t := 0.0                 # tempo dall'inizio della scritta in corso
var shown_log: Array = []    # per i test: testi mostrati {text, plural, t}
var alpha := 0.0
var last_w := 0.0            # larghezza della bolla disegnata
var last_h := 0.0            # altezza della bolla disegnata (il HUD ci scende sotto)
var top_y := BUBBLE_Y        # il HUD la abbassa sotto il conto alla rovescia
var move_to := Vector2.INF    # Posto alternativo mentre il joystick premuto la coprirebbe

func _ready() -> void:
	add_to_group("hostile_overlay")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	if font == null:
		font = ThemeDB.fallback_font

## mette in coda un avviso. dirs = posizioni del mondo da cui arrivano (una o piu'), range_m e eta_s per la riga dati
func show_alert(text: String, sub: String, dirs: Array, drone_name: String, plural: bool, range_m: float, eta_s: float) -> void:
	queue.append({"text": text, "sub": sub, "dirs": dirs.duplicate(), "drone": drone_name, "plural": plural, "range": range_m, "eta": eta_s})

func busy() -> bool:
	return not cur.is_empty() or not queue.is_empty()

func _process(delta: float) -> void:
	if cur.is_empty():
		if queue.is_empty():
			alpha = 0.0
			return
		cur = queue.pop_front()
		t = 0.0
		shown_log.append({"text": cur["text"], "plural": cur["plural"], "t": Time.get_ticks_msec() * 0.001})
		if shown_log.size() > 32:
			shown_log.pop_front()
	t += delta
	var total := FADE_IN + HOLD + FADE_OUT
	if t < FADE_IN:
		alpha = t / FADE_IN
	elif t < FADE_IN + HOLD:
		alpha = 1.0
	else:
		alpha = clampf(1.0 - (t - FADE_IN - HOLD) / FADE_OUT, 0.0, 1.0)
	if t >= total:
		cur = {}
		alpha = 0.0
	queue_redraw()

func _bearing_to(wp: Vector3) -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	var v := wp - cam.global_position
	var f := -cam.global_transform.basis.z
	var r := cam.global_transform.basis.x
	return atan2(v.dot(r), v.dot(f))      # 0 = davanti, positivo = a destra

func _draw() -> void:
	if cur.is_empty() or alpha <= 0.01:
		return
	var sz := size
	var a := alpha
	var col: Color = RED if bool(cur["plural"]) else AMBER
	var txt: String = cur["text"]
	var fs := int(clampf(sz.y * 0.052, 22.0, 40.0))      # solo per le frecce sul bordo (non e' testo)
	# Niente scritta grande al centro. Bolla piccola sul bordo sinistro, come gli avvisi di Moschito (stesso formato, accento ambra/rosso), con dissolvenza
	var tfs := 14
	var dfs := 10
	var sfs := 12
	var bearing_deg := 0
	var dirs: Array = cur["dirs"]
	if not dirs.is_empty():
		bearing_deg = int(round(rad_to_deg(_bearing_to(dirs[0])))) % 360
		if bearing_deg < 0:
			bearing_deg += 360
	var data := "%s  //  BRG %03d  //  RNG %d M  //  T-%.1f S" % [String(cur["drone"]).to_upper(), bearing_deg, int(cur["range"]), maxf(0.0, float(cur["eta"]) - t)]
	var sub: String = cur["sub"]
	var wmax := minf(sz.x * 0.3, 340.0)
	var bw := maxf(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x, font.get_string_size(data, HORIZONTAL_ALIGNMENT_LEFT, -1, dfs).x) + 20.0
	var sh := 0.0
	if sub != "":
		bw = maxf(bw, minf(font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x + 20.0, wmax))
		sh = font.get_multiline_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, bw - 20.0, sfs).y + 3.0
	bw = minf(bw, wmax)
	var bh := 6.0 + dfs + 4.0 + tfs + 4.0 + sh + 3.0
	last_h = bh
	last_w = bw
	var x0 := BUBBLE_X if move_to == Vector2.INF else move_to.x
	var y0 := top_y if move_to == Vector2.INF else move_to.y
	draw_rect(Rect2(x0, y0, bw, bh), Color(0.01, 0.05, 0.07, 0.86 * a), true)
	draw_rect(Rect2(x0, y0, bw, 3), Color(col.r, col.g, col.b, 0.9 * a), true)
	draw_rect(Rect2(x0, y0, 3, bh), Color(col.r, col.g, col.b, 0.9 * a), true)
	draw_string(font, Vector2(x0 + 10, y0 + 5 + dfs), data, HORIZONTAL_ALIGNMENT_LEFT, bw - 14.0, dfs, Color(0.75, 0.95, 0.8, 0.85 * a))
	var blink := 1.0 if (t > 0.9 or fmod(t * 8.0, 1.0) < 0.7) else 0.55      # piccolo lampeggio all'inizio
	draw_string(font, Vector2(x0 + 10, y0 + 5 + dfs + 4 + tfs), txt, HORIZONTAL_ALIGNMENT_LEFT, bw - 14.0, tfs, Color(col.r, col.g, col.b, a * blink))
	if sub != "":
		draw_multiline_string(font, Vector2(x0 + 10, y0 + 5 + dfs + 4 + tfs + 4 + sfs), sub, HORIZONTAL_ALIGNMENT_LEFT, bw - 20.0, sfs, -1, Color(0.85, 1.0, 0.9, 0.85 * a))
	# frecce sottili sul bordo dello schermo, una per direzione
	var pulse := 0.65 + 0.35 * sin(t * 12.0)
	var rx := sz.x * 0.46
	var ry := sz.y * 0.42
	var c := sz * 0.5
	var drawn: Array = []
	for wp in dirs:
		var b := _bearing_to(wp)
		var dup := false
		for pb in drawn:
			if absf(angle_difference(float(pb), b)) < 0.35:
				dup = true
		if dup:
			continue
		drawn.append(b)
		var dirv := Vector2(sin(b), -cos(b))
		var p := c + Vector2(dirv.x * rx, dirv.y * ry)
		var ac := Color(col.r, col.g, col.b, a * pulse)
		var perp := Vector2(-dirv.y, dirv.x)
		var tip := p + dirv * fs * 0.55
		draw_line(p - dirv * fs * 0.9, tip, ac, 2.0, true)      # asta sottile
		draw_line(tip, tip - dirv * fs * 0.45 + perp * fs * 0.32, ac, 2.0, true)
		draw_line(tip, tip - dirv * fs * 0.45 - perp * fs * 0.32, ac, 2.0, true)
		# lampo morbido sul bordo
		var gp := c + Vector2(dirv.x * sz.x * 0.5, dirv.y * sz.y * 0.5)
		draw_circle(gp, fs * 1.4, Color(col.r, col.g, col.b, 0.10 * a * pulse))
		draw_circle(gp, fs * 0.8, Color(col.r, col.g, col.b, 0.10 * a * pulse))
