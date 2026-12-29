extends Control
## Disegno del HUD (targhe, barre, icone, pulsanti). Vive in un SubViewport e viene ridisegnato solo quando cambia qualcosa:
## a schermo arriva una sola texture, invece di ~160 chiamate di disegno a ogni fotogramma (pesanti sul telefono).
const Desktop = preload("res://scripts/ui/desktop.gd")
var hud
var font: Font

## I messaggi sono bolle piccole sul bordo sinistro, nel formato degli avvisi di Moschito (nessuna scritta grande al centro)
const MSG_FS := 14      # Riquadri piccoli, adattati al contenuto
const MSG_X := 14.0
const MSG_TOP := 148.0      # sotto il pannello dei valori e dei punti
const PANEL := Rect2(8, 8, 240, 132)      # salute, torcia, filtro, aria, punti (le chiavi stanno in basso a sinistra)
const KEYS_H := 36.0       # altezza della striscia delle chiavi in basso a sinistra
var safe_test := Vector2.ZERO      # prova: margini di sicurezza simulati (sinistra, sotto)

## margini da lasciare a sinistra e in basso per notch e angoli dello schermo, in unita' del canvas
func safe_inset() -> Vector2:
	if safe_test != Vector2.ZERO or not OS.has_feature("mobile"):
		return safe_test
	var sa := DisplayServer.get_display_safe_area()
	var win := Vector2(DisplayServer.window_get_size())
	if win.x <= 0.0 or win.y <= 0.0 or size.x <= 0.0:
		return Vector2.ZERO
	return Vector2(maxf(0.0, float(sa.position.x)) * size.x / win.x, maxf(0.0, win.y - float(sa.end.y)) * size.y / win.y)

## rettangolo dell'intera striscia delle chiavi
func keys_rect() -> Rect2:
	var a := key_at(0)
	return a.merge(key_at(GameState.KEY_DEFS.size() - 1)).grow(4.0)

func key_at(i: int) -> Rect2:
	return key_rect(i, size.y if size.y > 0.0 else 720.0, safe_inset())

## larghezza massima del testo di una bolla
func msg_wrap() -> float:
	var sx := size.x if size.x > 0.0 else 1280.0
	return minf(sx * 0.3, 320.0) - 20.0

## altezza della bolla di un messaggio (altezza reale del testo, anche col font di ripiego del cirillico)
func msg_box_h(t: String) -> float:
	return font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, msg_wrap(), MSG_FS).y + 10.0

## il conto alla rovescia della fusione (reactor.gd), se visibile
func timer_rect() -> Rect2:
	var l := get_tree().get_first_node_in_group("hud_timer") as Label if is_inside_tree() else null
	return l.get_global_rect() if l != null and l.visible else Rect2()

## bordo alto della bolla dell'allarme del drone: sotto il conto alla rovescia quando c'e'
func alert_top() -> float:
	var tr_ := timer_rect()
	return maxf(HostileOverlay.BUBBLE_Y, tr_.end.y + 6.0) if tr_.has_area() else HostileOverlay.BUBBLE_Y

## bordo alto della pila: scende sotto il conto alla rovescia e sotto la bolla dell'allarme del drone
func msg_top() -> float:
	var top := MSG_TOP
	var tr_ := timer_rect()
	if tr_.has_area():
		top = maxf(top, tr_.end.y + 8.0)
	var ov = hud.hostile_ov if hud != null else null
	if ov != null and not ov.cur.is_empty() and float(ov.alpha) > 0.01:
		top = maxf(top, alert_top() + float(ov.last_h) + 8.0)
	return top

## targa delle munizioni: scritta, carattere, centro e rettangolo
func ammo_plate() -> Dictionary:
	var gs := GameState
	var sz := size
	var at := "%s  %d / %d" % [gs.weapon_name(), gs.mag(), gs.reserve_now()]
	if gs.weapon == gs.Weapon.SMG:      # I due contatori, uno per mano (sinistra | destra), poi la scorta comune
		at = "SMG  L %d  |  R %d   / %d" % [gs.smg_l, gs.smg_r, gs.reserve_now()]
	if gs.weapon == gs.Weapon.MAGNUM:      # I due tamburi, poi la scorta .44
		at = ".44  L %d  |  R %d   / %d" % [gs.mag44_l, gs.mag44_r, gs.r44]
	if gs.weapon == gs.Weapon.FIFTY:      # I due caricatori, poi la scorta .50
		at = ".50  L %d  |  R %d   / %d" % [gs.mag50_l, gs.mag50_r, gs.r50]
	if gs.uses_shells():      # tipo di cartucce: normali o COLPI DUM DUM
		if gs.ammo_sel == 1:
			at += "  [DUM DUM]"
		elif gs.dd_shells > 0:
			at += "  [STD +%d DD]" % gs.dd_shells
	if gs.reloading:
		at += "  ..."
	var rlb: Array = hud.buttons["reload"]
	var right := (rlb[0] as Vector2).x - float(rlb[1]) - 8.0      # la targa finisce prima di RELOAD
	if gs.bug_nades > 0:      # E prima del pulsante GAS
		right = (hud.buttons["gas"][0] as Vector2).x - float(hud.buttons["gas"][1]) - 8.0
	var max_w := clampf(right - 36.0 - 276.0, 200.0, 380.0)      # a sinistra resta posto per i pannelli di Moschito
	var afs := 22
	var aw := font.get_string_size(at, HORIZONTAL_ALIGNMENT_LEFT, -1, afs).x
	while aw > max_w and afs > 15:      # scritte lunghe (doppietta con DUM DUM): carattere ridotto, targa mai sopra il pulsante TRACE
		afs -= 1
		aw = font.get_string_size(at, HORIZONTAL_ALIGNMENT_LEFT, -1, afs).x
	var acx := minf(sz.x * 0.5, right - aw * 0.5 - 18.0)
	var dy := 0.0      # schermi stretti: la targa sale sopra la striscia delle chiavi
	if acx - aw * 0.5 - 18.0 < keys_rect().end.x + 4.0:
		dy = KEYS_H + safe_inset().y
	return {"text": at, "fs": afs, "w": aw, "cx": acx, "dy": dy, "rect": Rect2(acx - aw * 0.5 - 18.0, sz.y - 54.0 - dy, aw + 36.0, 36.0)}

## pannelli di Moschito: {fs, items:[[indice in dmsgs, rettangolo]]}. Stanno sotto i messaggi, a sinistra della targa delle munizioni
## e dentro lo schermo: se non c'e' altezza si riduce il carattere, poi resta solo il piu' recente
func drone_layout(texts: Array, lay: Array, has_msgs: bool) -> Dictionary:
	var sz := size
	var w := drone_width()
	var top := (float(lay.back()) + 8.0) if has_msgs else msg_top()
	var out := {"fs": 15, "items": []}
	if texts.is_empty():
		return out
	var hs := []
	var from := 0
	var total := 0.0
	for step in [[15, 0], [13, 0], [15, 1], [13, 1], [12, 1]]:
		out.fs = step[0]
		from = texts.size() - 1 if step[1] == 1 else 0
		hs = []
		total = -6.0
		for i in range(from, texts.size()):
			var h: float = 24.0 + font.get_multiline_string_size(texts[i], HORIZONTAL_ALIGNMENT_LEFT, w - 20.0, out.fs).y
			hs.append(h)
			total += h + 6.0
		if top + total <= sz.y - KEYS_H - 8.0 - safe_inset().y:
			break
	var y := maxf(minf(maxf(sz.y * 0.5 + 40.0, top), sz.y - KEYS_H - 8.0 - safe_inset().y - total), top)
	for i in hs.size():
		out.items.append([from + i, Rect2(MSG_X, y, w, hs[i])])
		y += float(hs[i]) + 6.0
	return out

func drone_width() -> float:
	var plate: Rect2 = ammo_plate().rect
	return clampf(plate.position.x - 28.0, 240.0, minf(size.x * 0.3, 340.0))

## Area del joystick premuto (anello, arco e pomello della corsa, scritta RUN); vuota se non e' premuto
func joy_rect() -> Rect2:
	if hud == null or not hud.joy_active:
		return Rect2()
	var jr: float = hud.JOY_R * GameSettings.touch()
	var side: float = jr * 1.12
	var up: float = jr * (hud.RUN_AT + 0.3)      # fino alla scritta RUN; il pomello in corsa e' trasparente
	return Rect2(hud.joy_origin - Vector2(side, up), Vector2(side * 2.0, up + side))

var msgs_moved := false      # restano spostati finche' il dito non si alza: niente avanti e indietro mentre il pollice si muove
var panels_moved := false

## cio' che i blocchi spostati non devono coprire: pannello di stato, joystick, mirino, targa munizioni, conto alla rovescia, allarme, pulsanti
func _obstacles(with_alert := true) -> Array:
	var out := [PANEL.grow(2.0), keys_rect(), joy_rect(), Rect2(size * 0.5 - Vector2(40, 40), Vector2(80, 80)), ammo_plate().rect]
	if timer_rect().has_area():
		out.append(timer_rect())
	var ov = hud.hostile_ov
	if with_alert and ov != null and not ov.cur.is_empty() and float(ov.alpha) > 0.01:
		var at: Vector2 = ov.move_to if ov.move_to != Vector2.INF else Vector2(HostileOverlay.BUBBLE_X, alert_top())
		out.append(Rect2(at, Vector2(ov.last_w, ov.last_h)))
	var use := use_label()
	if not use.is_empty():
		out.append(use.rect)
	if Desktop.on():      # sul PC non ci sono pulsanti: resta libero solo il riquadro dei tasti
		out.append(pc_rect())
		return out
	for k in hud.buttons:
		if (k == "use" and use.is_empty()) or (k == "dbl" and GameState.weapon != GameState.Weapon.DOUBLE) or (k == "ammo" and not hud.ammo_button_visible()) or (k == "gas" and GameState.bug_nades <= 0):
			continue
		var br: float = float(hud.buttons[k][1]) * 1.04
		out.append(Rect2((hud.buttons[k][0] as Vector2) - Vector2(br, br), Vector2(br, br) * 2.0))
	return out

## primo posto libero per un blocco grande `box`. Candidati: le colonne preferite (centro, accanto al pannello di stato) e i bordi degli
## ostacoli. Prima sopra il mirino (sotto la riga dei pulsanti, poi anche accanto a essa); solo con `low` anche piu' in basso
func _free_spot(box: Vector2, obs: Array, low := true) -> Vector2:
	var xs := [(size.x - box.x) * 0.5, PANEL.end.x + 8.0, PANEL.end.x + 54.0]
	var ys := [84.0, 10.0]
	for o in obs:
		var r0: Rect2 = o
		xs.append(r0.end.x + 4.0)
		xs.append(r0.position.x - 4.0 - box.x)
		ys.append(r0.end.y + 4.0)
	xs.append(MSG_X)
	ys.sort()
	var passes := [[84.0, size.y * 0.5 - 40.0], [10.0, size.y * 0.5 - 40.0]]
	if low:
		passes.append([10.0, size.y - 4.0 - safe_inset().y])
	for ps in passes:
		for y in ys:
			if y < float(ps[0]) or y + box.y > float(ps[1]):
				continue
			for x in xs:
				var r := Rect2(x, y, box.x, box.y)
				if x >= 4.0 and r.end.x <= size.x - 4.0 and obs.all(func(o): return not r.intersects(o)):
					return r.position
	return Vector2.INF

var _alert_key := []
var _alert_at := Vector2.INF

## anche la bolla dell'allarme di Moschito lascia il posto al joystick premuto: nuova posizione, o INF = resta dov'e'
func alert_spot() -> Vector2:
	var ov = hud.hostile_ov
	var j := joy_rect()
	if ov == null or ov.cur.is_empty() or not j.has_area() or float(ov.last_w) <= 0.0:
		_alert_key = []
		_alert_at = Vector2.INF
		return _alert_at
	var box := Vector2(ov.last_w, ov.last_h)
	if _alert_at == Vector2.INF and not Rect2(Vector2(HostileOverlay.BUBBLE_X, alert_top()), box).intersects(j):
		return Vector2.INF
	var key := [box, j.position.snapped(Vector2(8, 8)), size]
	if key != _alert_key:
		_alert_key = key
		_alert_at = _free_spot(box, _obstacles(false))
	return _alert_at

## Posizioni effettive di messaggi (come msg_layout) e pannelli di Moschito: {msg, drone}. Di norma a sinistra; il blocco che il joystick
## premuto coprirebbe passa nel primo posto libero (di solito in alto al centro). Nessun avviso nascosto: se non c'e' posto resta dov'e'
func text_layout(mtexts: Array, dtexts: Array) -> Dictionary:
	var lay := msg_layout(mtexts)
	var dl := drone_layout(dtexts, lay, not mtexts.is_empty())
	var j := joy_rect()
	if not j.has_area():
		msgs_moved = false
		panels_moved = false
		return {"msg": lay, "drone": dl}
	for i in mtexts.size():
		if Rect2(lay[i][3], lay[i][0], lay[i][2], lay[i][1]).intersects(j):
			msgs_moved = true
	for it in dl.items:
		if (it[1] as Rect2).intersects(j):
			panels_moved = true
	if not msgs_moved and not panels_moved:
		return {"msg": lay, "drone": dl}
	var obs := _obstacles()
	if not panels_moved:
		for it in dl.items:
			obs.append(it[1])
	if msgs_moved and not mtexts.is_empty():
		for i in mtexts.size():      # una bolla alla volta: cosi' si usano anche gli spazi piccoli
			var box := Vector2(float(lay[i][2]), float(lay[i][1]))
			var at := _free_spot(box, obs)
			if at != Vector2.INF:
				lay[i] = [at.y, box.y, box.x, at.x]
			obs.append(Rect2(lay[i][3], lay[i][0], lay[i][2], lay[i][1]).grow(3.0))
	else:
		for i in mtexts.size():
			obs.append(Rect2(lay[i][3], lay[i][0], lay[i][2], lay[i][1]))
	if panels_moved and not dtexts.is_empty():
		var moved := _panels_elsewhere(dtexts, obs)
		if not moved.is_empty():
			dl = moved
	return {"msg": lay, "drone": dl}

## ogni pannello in un posto libero (contigui se c'e' spazio): prima si stringe, poi si riduce il carattere. {} se non ci stanno tutti
func _panels_elsewhere(texts: Array, obs: Array) -> Dictionary:
	var full := drone_width()
	var tries := []
	for low in [false, true]:
		for fs_ in [15, 13, 12]:
			for w_ in [full, 300.0, 250.0, 220.0]:
				tries.append([low, fs_, w_])
	for tr_ in tries:
			var low: bool = tr_[0]
			var fs: int = tr_[1]
			var w: float = tr_[2]
			var out := {"fs": fs, "items": []}
			var used := obs.duplicate()
			for i in texts.size():
				var h: float = 24.0 + font.get_multiline_string_size(texts[i], HORIZONTAL_ALIGNMENT_LEFT, w - 20.0, fs).y
				var at := _free_spot(Vector2(w, h), used, low)
				if at == Vector2.INF:
					break
				out.items.append([i, Rect2(at, Vector2(w, h))])
				used.append(Rect2(at, Vector2(w, h)).grow(3.0))
			if out.items.size() == texts.size():
				return out
	return {}

## joystick a riposo (solo un suggerimento, nasce comunque sotto il pollice): non si disegna se li' ci sono scritte
func joy_rest(blocks: Array) -> Vector2:
	var jr: float = hud.JOY_R * GameSettings.touch()
	var c := Vector2(maxf(180.0, jr + 12.0), size.y - maxf(170.0, jr + 8.0) - KEYS_H - safe_inset().y)      # sopra le chiavi
	for r in blocks:
		var rr: Rect2 = r
		if c.distance_to(c.clamp(rr.position, rr.end)) < jr + 4.0:
			return Vector2.INF
	return c

## rettangoli di messaggi e pannelli di Moschito attualmente a schermo
func text_blocks() -> Array:
	var mtexts := []
	for m in hud.msgs:
		mtexts.append(m[0])
	var dtexts := []
	for m in hud.dmsgs:
		dtexts.append(m[0])
	var tl := text_layout(mtexts, dtexts)
	var lay: Array = tl.msg
	var out := []
	for i in mtexts.size():
		out.append(Rect2(lay[i][3], lay[i][0], lay[i][2], lay[i][1]))
	for it in tl.drone.items:
		out.append(it[1])
	return out

## scritta sopra il pulsante USE: {text, pos (linea di base), rect}
func use_label() -> Dictionary:
	if hud.player == null or hud.player.current_interact == null:
		return {}
	var lab := tr(hud.player.current_interact.text())
	if Desktop.on():
		lab = "[E]  " + lab
	var fs := use_fs()
	var lsz := font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var bc: Vector2 = hud.buttons["use"][0]
	var br: float = hud.buttons["use"][1]
	var lp := Vector2(bc.x + br - lsz.x, bc.y - br * 1.04 - 3.0 - font.get_descent(fs))      # allineata al bordo destro del pulsante (non finisce sotto TORCH), tutta sopra la piastra
	if Desktop.on():      # scritta al centro, sotto il mirino
		lp = Vector2((size.x - lsz.x) * 0.5, size.y * 0.63)
	return {"text": lab, "pos": lp, "rect": Rect2(lp.x, lp.y - font.get_ascent(fs), lsz.x, lsz.y)}

## comandi dell'ascensore: scritta piu' grande e pulsante ambrato, si devono notare
func use_fs() -> int:
	return 26 if hud.player.current_interact.zone.is_valid() else 19

## posizione delle bolle impilate: restituisce [y_alto, altezza, larghezza, x] per ogni testo, e in .back() il bordo basso; usata sia dal disegno sia dalla coda in hud.gd
func msg_layout(texts: Array) -> Array:
	var mw := msg_wrap()
	var y := msg_top()
	var out := []
	for t in texts:
		var msz := font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, mw, MSG_FS)
		var bw := minf(msz.x, mw) + 20.0
		var bh := msz.y + 10.0
		out.append([y, bh, bw, MSG_X])
		y += bh + 5.0
	out.append(y - 5.0)
	return out

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

const STEEL := Color(0.07, 0.075, 0.08, 0.82)
const EDGE := Color(0.62, 0.55, 0.42, 0.75)
const AMBER := Color(1.0, 0.8, 0.45)
const KEY_COL := {"generator": Color(1.0, 0.62, 0.15), "hall2": Color(1.0, 0.8, 0.3), "offices": Color(0.45, 0.9, 0.5), "labsector": Color(0.4, 0.7, 1.0), "datacenter": Color(0.8, 0.5, 1.0), "reactor": Color(1.0, 0.4, 0.35)}

## targa d'acciaio con angoli smussati, bordo e rivetti
func _plate(r: Rect2, cut := 10.0, fill := STEEL) -> void:
	var p := PackedVector2Array([
		r.position + Vector2(cut, 0), r.position + Vector2(r.size.x - cut, 0), r.position + Vector2(r.size.x, cut),
		r.position + Vector2(r.size.x, r.size.y - cut), r.position + Vector2(r.size.x - cut, r.size.y), r.position + Vector2(cut, r.size.y),
		r.position + Vector2(0, r.size.y - cut), r.position + Vector2(0, cut)])
	draw_colored_polygon(p, fill)
	var q := p.duplicate()
	q.append(p[0])
	draw_polyline(q, EDGE, 1.6, true)
	for c in [Vector2(6, 6), Vector2(r.size.x - 6, 6), Vector2(6, r.size.y - 6), Vector2(r.size.x - 6, r.size.y - 6)]:
		draw_circle(r.position + c, 1.8, Color(0.75, 0.7, 0.58, 0.8))

## striscia gialla e nera di segnalazione
func _hazard(r: Rect2) -> void:
	draw_rect(r, Color(0.06, 0.06, 0.05, 0.9), true)
	var x := r.position.x
	var step := r.size.y * 1.6
	while x + r.size.y + step * 0.5 <= r.position.x + r.size.x:
		draw_colored_polygon(PackedVector2Array([Vector2(x, r.end.y), Vector2(x + step * 0.5, r.end.y), Vector2(x + step * 0.5 + r.size.y, r.position.y), Vector2(x + r.size.y, r.position.y)]), Color(0.93, 0.72, 0.08, 0.95))
		x += step
	draw_rect(r, Color(0.62, 0.55, 0.42, 0.7), false, 1.2)

## valore in percentuale: icona e nome a sinistra, numero a destra (niente celle)
func _bar(pos: Vector2, w: float, frac: float, col: Color, label: String, icon := "") -> void:
	_icon(icon, pos + Vector2(8, 7), 7.0, col)
	draw_string(font, pos + Vector2(22, 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, AMBER)
	var v := percent_text(frac)
	draw_string(font, pos + Vector2(w - font.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, 13), v, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)

## un residuo non nullo non diventa mai 0%
static func percent_text(frac: float) -> String:
	return "%d%%" % ceili(clampf(frac, 0.0, 1.0) * 100.0 - 0.001)

## icone industriali disegnate (croce medica, pila, filtro, cartuccia, ingranaggio...)
func _icon(kind: String, c: Vector2, r: float, col: Color) -> void:
	match kind:
		"health":
			draw_rect(Rect2(c - Vector2(r * 0.28, r), Vector2(r * 0.56, r * 2)), col, true)
			draw_rect(Rect2(c - Vector2(r, r * 0.28), Vector2(r * 2, r * 0.56)), col, true)
		"battery":
			draw_rect(Rect2(c - Vector2(r, r * 0.55), Vector2(r * 1.8, r * 1.1)), col, false, 1.8)
			draw_rect(Rect2(c + Vector2(r * 0.8, -r * 0.25), Vector2(r * 0.3, r * 0.5)), col, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.1, -r * 0.45), c + Vector2(-r * 0.55, r * 0.1), c + Vector2(-r * 0.05, r * 0.1), c + Vector2(-r * 0.3, r * 0.5), c + Vector2(r * 0.45, -r * 0.15), c + Vector2(0, -r * 0.15)]), col)
		"filter":
			draw_arc(c, r, 0, TAU, 18, col, 1.8)
			for k in 3:
				draw_line(c + Vector2(-r * 0.6, (k - 1) * r * 0.5), c + Vector2(r * 0.6, (k - 1) * r * 0.5), col, 1.5)
		"fire":
			draw_arc(c, r, 0, TAU, 24, col, 2.0)
			for a in 4:
				var d := Vector2.from_angle(a * PI * 0.5)
				draw_line(c + d * r * 0.45, c + d * r * 1.25, col, 2.0)
			draw_circle(c, 2.4, col)
		"reload":
			draw_arc(c, r, 0.6, TAU - 0.5, 18, col, 2.2)
			var t := c + Vector2.from_angle(0.6) * r
			draw_colored_polygon(PackedVector2Array([t + Vector2(-5, -6), t + Vector2(6, 0), t + Vector2(-3, 7)]), col)
		"weapon":
			draw_rect(Rect2(c + Vector2(-r * 1.2, -r * 0.2), Vector2(r * 2.4, r * 0.4)), col, true)
			draw_rect(Rect2(c + Vector2(-r * 0.5, r * 0.2), Vector2(r * 0.35, r * 0.8)), col, true)
			draw_rect(Rect2(c + Vector2(-r * 1.2, -r * 0.45), Vector2(r * 0.5, r * 0.3)), col, true)
		"torch":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r, -r * 0.4), c + Vector2(0, -r * 0.6), c + Vector2(0, r * 0.6), c + Vector2(-r, r * 0.4)]), col)
			draw_rect(Rect2(c + Vector2(0, -r * 0.3), Vector2(r * 1.0, r * 0.6)), col, true)
			draw_line(c + Vector2(-r * 1.1, 0), c + Vector2(-r * 1.6, 0), col, 1.6)
			draw_line(c + Vector2(-r * 1.1, -r * 0.5), c + Vector2(-r * 1.5, -r * 0.8), col, 1.6)
			draw_line(c + Vector2(-r * 1.1, r * 0.5), c + Vector2(-r * 1.5, r * 0.8), col, 1.6)
		"diary":
			draw_rect(Rect2(c - Vector2(r * 0.8, r), Vector2(r * 1.6, r * 2)), col, false, 1.8)
			for k in 3:
				draw_line(c + Vector2(-r * 0.4, (k - 1) * r * 0.55), c + Vector2(r * 0.4, (k - 1) * r * 0.55), col, 1.4)
		"use":
			draw_arc(c, r, 0, TAU, 18, col, 2.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.3, -r * 0.5), c + Vector2(r * 0.55, 0), c + Vector2(-r * 0.3, r * 0.5)]), col)
		"tracer":
			draw_line(c + Vector2(-r * 1.3, r * 0.5), c + Vector2(r * 0.3, -r * 0.3), Color(col.r, col.g, col.b, 0.35), 2.0)
			draw_line(c + Vector2(-r * 0.7, r * 0.2), c + Vector2(r * 1.1, -r * 0.7), col, 2.6)
			draw_circle(c + Vector2(r * 1.1, -r * 0.7), 2.4, Color(1, 1, 1, 0.9))
		"quality":
			draw_arc(c, r * 0.6, 0, TAU, 14, col, 2.0)
			for k in 8:
				var d2 := Vector2.from_angle(k * PI / 4)
				draw_line(c + d2 * r * 0.75, c + d2 * r * 1.05, col, 2.4)

## riquadro della chiave i-esima nel pannello in alto a sinistra
static func key_rect(i: int, sh := 720.0, inset := Vector2.ZERO) -> Rect2:
	return Rect2(12.0 + inset.x + i * 43.0, sh - 33.0 - inset.y, 40.0, 27.0)      # Sei chiavi (c'e' anche la tessera del generatore); in basso a sinistra

## una chiave: trovata = colore pieno e bordo acceso; usata = colore smorzato con spunta verde; non trovata = grigia con lucchetto
func _key_slot(r: Rect2, col: Color, state: String) -> void:
	var c := col if state == "found" else (col.darkened(0.35) if state == "used" else Color(0.42, 0.44, 0.48))
	draw_rect(r, Color(col.r, col.g, col.b, 0.2) if state == "found" else Color(0, 0, 0, 0.4), true)
	draw_rect(r, c if state != "" else Color(c.r, c.g, c.b, 0.55), false, 2.5 if state == "found" else 1.5)
	var o := r.position
	draw_arc(o + Vector2(15, 18), 8.5, 0, TAU, 24, c, 5.0, true)
	draw_line(o + Vector2(23, 18), o + Vector2(56, 18), c, 6.0)
	draw_rect(Rect2(o + Vector2(42, 20), Vector2(5, 11)), c, true)
	draw_rect(Rect2(o + Vector2(51, 20), Vector2(5, 8)), c, true)
	var bc := o + Vector2(52, 31)
	if state == "":
		draw_circle(bc, 10.0, Color(0.05, 0.05, 0.06, 0.95))
		draw_arc(bc + Vector2(0, -2), 4.0, PI, TAU, 12, Color(0.95, 0.88, 0.62), 2.2, true)
		draw_rect(Rect2(bc + Vector2(-6, -2), Vector2(12, 9)), Color(0.95, 0.88, 0.62), true)
	elif state == "used":
		draw_circle(bc, 10.0, Color(0.05, 0.05, 0.06, 0.95))
		draw_polyline(PackedVector2Array([bc + Vector2(-6, 0), bc + Vector2(-2, 5), bc + Vector2(6, -5)]), Color(0.45, 1.0, 0.5), 3.5, true)

func _btn(name: String, label: String, col: Color, active := false, icon := "") -> void:
	var b: Array = hud.buttons[name]
	var c: Vector2 = b[0]
	var r: float = b[1]
	# piastra ottagonale d'acciaio con anello interno e quattro viti
	var oc := PackedVector2Array()
	for k in 8:
		oc.append(c + Vector2.from_angle(PI / 8 + k * PI / 4) * (r * 1.04))
	draw_colored_polygon(oc, Color(0.07, 0.075, 0.08, 0.74 if not active else 0.9))
	var oc2 := oc.duplicate()
	oc2.append(oc[0])
	draw_polyline(oc2, col * Color(1, 1, 1, 0.9 if active else 0.7), 3.0 if active else 2.2, true)
	draw_arc(c, r * 0.8, 0, TAU, 36, Color(1, 1, 1, 0.12), 1.5)
	for k in 4:
		draw_circle(c + Vector2.from_angle(PI / 4 + k * PI / 2) * (r * 0.92), 1.8, Color(0.75, 0.7, 0.58, 0.75))
	var fs := 26 if r >= 70 else (19 if r >= 46 else 15)
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if icon != "":
		_icon(icon, c + Vector2(0, -r * 0.2), r * 0.3, col)
		draw_string(font, c + Vector2(-w * 0.5, r * 0.55), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, AMBER)
	else:
		draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, AMBER)

func _draw() -> void:
	hud._layout()
	var sz := size
	var gs := GameState
	# barre in alto a sinistra
	_plate(PANEL, 9.0)
	_hazard(Rect2(13, 11, 230, 4))
	_bar(Vector2(16, 19), 224, float(gs.health) / gs.MAX_HEALTH, Color(0.85, 0.18, 0.12), tr("HUD_HEALTH"), "health")
	_bar(Vector2(16, 38), 224, gs.battery, Color(0.95, 0.72, 0.2) if gs.battery > 0.2 else Color(0.95, 0.3, 0.15), tr("HUD_BATTERY") + ("" if gs.torch_on else "  " + tr("UI_OFF")), "battery")
	_bar(Vector2(16, 57), 224, gs.filter, Color(0.35, 0.85, 0.45) if gs.filter > 0.2 else Color(0.95, 0.3, 0.15), tr("HUD_FILTER"), "filter")
	var tx := gs.air_tox
	var tcol := Color(0.4, 0.85, 0.4).lerp(Color(0.95, 0.85, 0.2), clampf(tx * 2.5, 0.0, 1.0)).lerp(Color(0.95, 0.25, 0.15), clampf((tx - 0.4) * 2.5, 0.0, 1.0))
	_bar(Vector2(16, 76), 224, tx, tcol, tr("HUD_TOXIC") + (" !" if tx > 0.4 else ""), "filter")
	draw_line(Vector2(16, 96), Vector2(240, 96), Color(0.62, 0.55, 0.42, 0.45), 1.0)
	draw_string(font, Vector2(16, 114), "%s %d" % [tr("HUD_SCORE"), gs.score], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.92, 0.78))
	var clues := tr("UI_CLUES") % [gs.clues.size(), gs.CLUE_IDS.size()]
	draw_string(font, Vector2(240 - font.get_string_size(clues, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x, 114), clues, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.85, 0.55))
	draw_string(font, Vector2(16, 132), tr("LBL_DEPTH") % int(gs.depth_m), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.8, 0.78, 0.72))
	if gs.rubles > 0:
		var rub := "%s %d" % [tr("HUD_RUBLES"), gs.rubles]
		draw_string(font, Vector2(240 - font.get_string_size(rub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, 132), rub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.8, 0.35))
	# inventario chiavi: 5 riquadri grandi, leggibili anche sul telefono
	_plate(keys_rect(), 6.0)
	for i in gs.KEY_DEFS.size():
		var kd: Array = gs.KEY_DEFS[i]
		draw_set_transform(key_at(i).position, 0.0, Vector2.ONE * (key_at(i).size.x / 64.0))      # disegno del riquadro 64x42 ridotto
		_key_slot(Rect2(0, 0, 64, 42), KEY_COL.get(kd[0], Color(0.9, 0.9, 0.9)), str(gs.keys.get(kd[0], "")))
		draw_set_transform(Vector2.ZERO)
	# munizioni al centro in basso
	var ap := ammo_plate()
	var at: String = ap.text
	var afs: int = ap.fs
	var aw: float = ap.w
	var acx: float = ap.cx
	var low_ammo := gs.mag() == 0
	_plate(ap.rect, 7.0)
	draw_string(font, Vector2(acx - aw * 0.5, sz.y - 28 - float(ap.dy)), at, HORIZONTAL_ALIGNMENT_LEFT, -1, afs, Color(1, 0.35, 0.25) if low_ammo else Color(1, 0.92, 0.78))
	# mirino: bianco caldo con contorno scuro (leggibile su sfondi chiari, scuri e rossi), scala col telefono, si apre mentre si spara
	var c := sz * 0.5
	var cs := clampf(sz.y / 720.0, 1.0, 1.7)
	var gap := (8.0 + (5.0 if hud.fire_held else 0.0)) * cs
	var tl := 11.0 * cs
	var ccol := Color(1.0, 0.97, 0.85, 0.95)
	var ocol := Color(0, 0, 0, 0.85)
	for a in 4:
		var d := Vector2.from_angle(a * PI * 0.5)
		draw_line(c + d * (gap - 1.0 * cs), c + d * (gap + tl + 1.0 * cs), ocol, 5.6 * cs)
	for a in 4:
		var d := Vector2.from_angle(a * PI * 0.5)
		draw_line(c + d * gap, c + d * (gap + tl), ccol, 3.0 * cs)
	draw_circle(c, 4.2 * cs, ocol)
	draw_circle(c, 2.6 * cs, ccol)
	# Il punto toccato (tocco-per-sparare): anello che scorre verso il centro mentre l'eroe ruota, poi sparisce
	var apl = hud.player
	if apl != null and apl.get("aim_marker_t") != null and float(apl.aim_marker_t) > 0.0 and (apl.aim_dir as Vector3) != Vector3.ZERO:
		var acam: Camera3D = apl.cam
		var awp: Vector3 = acam.global_position + (apl.aim_dir as Vector3) * 20.0
		if not acam.is_position_behind(awp):
			var asp := acam.unproject_position(awp)
			var aal := clampf(float(apl.aim_marker_t) / 0.4, 0.0, 1.0)
			draw_arc(asp, 20.0 * cs, 0.0, TAU, 28, Color(0, 0, 0, 0.8 * aal), 5.4 * cs)
			draw_arc(asp, 20.0 * cs, 0.0, TAU, 28, Color(1.0, 0.45, 0.2, aal), 3.0 * cs)
			draw_circle(asp, 3.0 * cs, Color(1.0, 0.45, 0.2, aal))
	# messaggi (+): bolle piccole sul bordo sinistro, formato degli avvisi di Moschito, impilate senza sovrapposizioni, con dissolvenza in entrata e in uscita
	var mw := msg_wrap()
	var mtexts := []
	for m in hud.msgs:
		mtexts.append(m[0])
	var dtexts := []
	for m in hud.dmsgs:
		dtexts.append(m[0])
	var tlay := text_layout(mtexts, dtexts)
	var lay: Array = tlay.msg
	for i in hud.msgs.size():
		var m: Array = hud.msgs[i]
		var a := clampf(m[1], 0.0, 1.0)
		if m.size() > 2:
			a = minf(a, clampf((float(m[2]) - float(m[1])) / 0.35, 0.0, 1.0))
		var acc := Color(0.93, 0.72, 0.08)
		if m.size() > 3:
			acc = m[3]
		var y: float = lay[i][0]
		var bh: float = lay[i][1]
		var bw: float = lay[i][2]
		var px: float = lay[i][3]
		draw_rect(Rect2(px, y, bw, bh), Color(0.02, 0.04, 0.05, 0.86 * a), true)
		draw_rect(Rect2(px, y, bw, 2), Color(acc.r, acc.g, acc.b, 0.9 * a), true)
		draw_rect(Rect2(px, y, 3, bh), Color(acc.r, acc.g, acc.b, 0.9 * a), true)
		draw_multiline_string(font, Vector2(px + 10, y + 5 + MSG_FS), m[0], HORIZONTAL_ALIGNMENT_LEFT, mw, MSG_FS, -1, Color(1, 0.95, 0.8, a))
	# monitor del drone: pannello a sinistra con testo a capo e cursore lampeggiante
	var dl: Dictionary = tlay.drone
	for it in dl.items:
		var m: Array = hud.dmsgs[it[0]]
		var rc: Rect2 = it[1]
		var dy := rc.position.y
		var da := clampf(m[1], 0.0, 1.0)
		var shown := int(minf(float((m[0] as String).length()), (m[2] - m[1]) * 60.0)) if m[1] > 0.0 else 0
		var txt := (m[0] as String).substr(0, shown)
		draw_rect(rc, Color(0.01, 0.05, 0.07, 0.86 * da), true)
		draw_rect(Rect2(rc.position.x, dy, rc.size.x, 2), Color(0.3, 0.9, 1.0, 0.9 * da), true)
		draw_rect(Rect2(rc.position.x, dy, 3, rc.size.y), Color(0.3, 0.9, 1.0, 0.9 * da), true)
		draw_string(font, Vector2(rc.position.x + 10.0, dy + 15), "MOSCHITO LINK", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.3, 0.9, 1.0, da))
		draw_multiline_string(font, Vector2(rc.position.x + 10.0, dy + 19 + int(dl.fs)), txt, HORIZONTAL_ALIGNMENT_LEFT, rc.size.x - 20.0, dl.fs, -1, Color(0.8, 1.0, 0.97, da))
	if Desktop.on():
		_draw_pc()
		return
	# pulsanti
	_btn("fire", tr("HUD_FIRE"), Color(1, 0.5, 0.35), hud.fire_held, "fire")
	_btn("reload", tr("HUD_RELOAD").substr(0, 6), Color(1, 0.8, 0.5), false, "reload")
	_btn("weapon", tr("HUD_WEAPON"), Color(1, 0.8, 0.5), false, "weapon")
	if GameState.weapon == GameState.Weapon.DOUBLE:
		_btn("dbl", "BOTH", Color(1.0, 0.55, 0.3), false)
	if hud.ammo_button_visible():
		_btn("ammo", "DUM" if gs.ammo_sel == 1 else "STD", Color(1.0, 0.3, 0.2) if gs.ammo_sel == 1 else Color(1, 0.8, 0.5), gs.ammo_sel == 1)
	if gs.bug_nades > 0:      # Granate insetticide, con il conto
		_btn("gas", "GAS %d" % gs.bug_nades, Color(1.0, 0.32, 0.25))
	_btn("tracer", "TRACE", Color(1.0, 0.75, 0.3) if GameState.tracer_on else Color(0.55, 0.55, 0.55), GameState.tracer_on, "tracer")
	_btn("torch", tr("HUD_TORCH").substr(0, 6), Color(1, 0.8, 0.5), gs.torch_on, "torch")
	_btn("diary", tr("HUD_DIARY").substr(0, 5), Color(0.9, 0.75, 0.5), false, "diary")
	if Objectives.unread:      # Novita' negli obiettivi, pallino rosso che pulsa sul pulsante DIARY
		var db: Array = hud.buttons["diary"]
		var bp: Vector2 = (db[0] as Vector2) + Vector2(float(db[1]) * 0.72, -float(db[1]) * 0.72)
		var pu := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		draw_circle(bp, 11.0 + 2.0 * pu, Color(0.9, 0.12, 0.08, 0.95))
		draw_string(font, bp + Vector2(-3.5, 7.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1))
	_btn("map", tr("HUD_MAP"), Color(0.5, 0.9, 1.0) if GameState.drone_map_open else Color(0.6, 0.75, 0.85), GameState.drone_map_open)
	var dlabel := tr("HUD_DRONE_ATK")
	if GameState.drone_offensive:
		dlabel = "%d s" % int(ceil(GameState.drone_energy))
	elif GameState.drone_cd > 0.0:
		dlabel = "%d s" % int(ceil(GameState.drone_cd))
	_btn("dmode", dlabel, Color(1.0, 0.4, 0.3) if GameState.drone_offensive else (Color(0.5, 0.5, 0.52) if GameState.drone_cd > 0.0 else Color(0.6, 0.6, 0.65)), GameState.drone_offensive)
	if GameState.drone_offensive or GameState.drone_cd > 0.0:      # Conto alla rovescia con anello e scritta (FIRE / WAIT)
		var bd: Array = hud.buttons["dmode"]
		var bc: Vector2 = bd[0]
		var br: float = bd[1]
		var on := GameState.drone_offensive
		var fr := GameState.drone_energy / GameState.DRONE_ATK_TIME if on else 1.0 - GameState.drone_cd / GameState.DRONE_ATK_RECHARGE
		var rc := Color(1.0, 0.3, 0.2) if on else Color(0.45, 0.8, 1.0)
		draw_arc(bc, br * 0.82, -PI / 2.0, -PI / 2.0 + TAU * clampf(fr, 0.0, 1.0), 40, rc, 4.0, true)
		var cap := "FIRE" if on else "WAIT"
		var cw := font.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, bc + Vector2(-cw * 0.5, br * 0.62), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, rc)
	_btn("about", "i", Color(0.75, 0.8, 0.9))
	_btn("settings", tr("HUD_SETTINGS"), Color(0.75, 0.8, 0.9))
	if GameState.drone_map_open:
		_draw_map()
	_btn("quality", AutoQuality.label(), Color(0.75, 0.8, 0.9))
	if hud.show_debug:
		_btn("debug", ">>", Color(0.6, 0.6, 0.7))
	if hud.player != null and hud.player.current_interact != null:
		var big: bool = hud.player.current_interact.zone.is_valid()
		var ucol := Color(1.0, 0.82, 0.3) if big else Color(0.5, 1.0, 0.6)
		_btn("use", tr("UI_USE"), ucol, big, "use")
		if big:
			draw_arc(hud.buttons["use"][0], float(hud.buttons["use"][1]) * 0.9, 0, TAU, 40, ucol, 5.0)
		var ul := use_label()
		var lab: String = ul.text
		var lp: Vector2 = ul.pos
		if big:
			draw_rect((ul.rect as Rect2).grow(6.0), Color(0.05, 0.04, 0.02, 0.85), true)
		draw_string_outline(font, lp, lab, HORIZONTAL_ALIGNMENT_LEFT, -1, use_fs(), 6, Color(0, 0, 0, 0.8))
		draw_string(font, lp, lab, HORIZONTAL_ALIGNMENT_LEFT, -1, use_fs(), ucol if big else Color(0.7, 1, 0.75))
	# fps
	draw_string(font, Vector2(PANEL.end.x + 12.0, 20), hud.fps_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.8, 0.7, 0.8))
	# joystick (nasce dove appoggia il pollice)
	var jr: float = hud.JOY_R * GameSettings.touch()
	if hud.joy_active:
		draw_circle(hud.joy_origin, jr, Color(0, 0, 0, 0.18))
		draw_arc(hud.joy_origin, jr, 0, TAU, 48, Color(1, 0.8, 0.5, 0.6), 3.0)
		draw_arc(hud.joy_origin, jr * hud.JOY_DEAD, 0, TAU, 20, Color(1, 0.8, 0.5, 0.35), 1.5)
		if hud.run_on:
			draw_arc(hud.joy_origin, jr * hud.RUN_AT, -PI * 0.8, -PI * 0.2, 24, Color(1, 0.55, 0.25, 0.9), 6.0)
			draw_string(font, hud.joy_origin + Vector2(-22, -jr * hud.RUN_AT - 12.0), "RUN", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, AMBER)
		draw_circle(hud.joy_pos, jr * 0.4, Color(1, 0.8, 0.5, 0.55))
	else:
		var jc := joy_rest(text_blocks())
		if jc != Vector2.INF:
			draw_arc(jc, jr, 0, TAU, 48, Color(1, 0.8, 0.5, 0.22), 3.0)
			draw_circle(jc, jr * 0.4, Color(1, 0.8, 0.5, 0.1))


## righe di stato del PC (in basso a destra): [testo, colore]
func pc_rows() -> Array:
	var gs := GameState
	var rows := []
	if Objectives.unread:
		rows.append(["NEW OBJECTIVE  [TAB]", Color(1.0, 0.4, 0.3)])
	if gs.drone_offensive:
		rows.append(["DRONE FIRE %d s" % int(ceil(gs.drone_energy)), Color(1.0, 0.4, 0.3)])
	elif gs.drone_cd > 0.0:
		rows.append(["DRONE WAIT %d s" % int(ceil(gs.drone_cd)), Color(0.45, 0.8, 1.0)])
	if hud.ammo_button_visible():
		rows.append(["SHELLS %s  [X]" % ("DUM DUM" if gs.ammo_sel == 1 else "STANDARD"), Color(1, 0.8, 0.5)])
	if gs.bug_nades > 0:
		rows.append(["GAS %d  [G]" % gs.bug_nades, Color(1.0, 0.5, 0.4)])
	rows.append(["[ESC] PAUSE", Color(0.75, 0.75, 0.7)])
	return rows

func pc_rect() -> Rect2:
	var h := pc_rows().size() * 22.0 + 10.0
	return Rect2(size.x - 232.0, size.y - h - 10.0, 222.0, h)

## PC: niente pulsanti ne joystick; restano le informazioni che portavano e la scritta del comando USE
func _draw_pc() -> void:
	var r := pc_rect()
	_plate(r, 7.0)
	var y := r.position.y + 21.0
	for row in pc_rows():
		draw_string(font, Vector2(r.position.x + 10.0, y), row[0], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 16.0, 15, row[1])
		y += 22.0
	if GameState.drone_map_open:
		_draw_map()
	var ul := use_label()
	if not ul.is_empty():
		var big: bool = hud.player.current_interact.zone.is_valid()
		draw_rect((ul.rect as Rect2).grow(6.0), Color(0.05, 0.04, 0.02, 0.85 if big else 0.6), true)
		draw_string_outline(font, ul.pos, ul.text, HORIZONTAL_ALIGNMENT_LEFT, -1, use_fs(), 6, Color(0, 0, 0, 0.8))
		draw_string(font, ul.pos, ul.text, HORIZONTAL_ALIGNMENT_LEFT, -1, use_fs(), Color(1.0, 0.82, 0.3) if big else Color(0.7, 1, 0.75))
	draw_string(font, Vector2(PANEL.end.x + 12.0, 20), hud.fps_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.8, 0.7, 0.8))

## fondo da cianotipia 768x512: blu profondo uniforme con grana leggera (generato una volta)
static var _bp_tex: ImageTexture
static func _blueprint_bg() -> ImageTexture:
	if _bp_tex != null:
		return _bp_tex
	var img := Image.create(384, 256, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1938
	for y in 256:
		for x in 384:
			var g := rng.randf_range(-0.012, 0.012)
			img.set_pixel(x, y, Color(0.045 + g, 0.20 + g, 0.50 + g * 1.5))
	_bp_tex = ImageTexture.create_from_image(img)
	return _bp_tex

## mappa BLUEPRINT del complesso: solo su richiesta, fondo blu e segni bianchi, riempita dalle stanze che il drone ha attraversato e ispezionato
func _draw_map() -> void:
	var sz: Vector2 = hud.size
	var w := minf(sz.x * 0.74, sz.y * 0.74 * 1.5)
	var h := w / 1.5
	var o := Vector2((sz.x - w) * 0.5, (sz.y - h) * 0.5 + 8.0)
	var k := w / 768.0
	var white := Color(1, 1, 1, 0.95)
	var faint := Color(1, 1, 1, 0.22)
	draw_rect(Rect2(o - Vector2(12, 40), Vector2(w + 24, h + 52)), Color(0.02, 0.1, 0.3, 1.0), true)
	draw_texture_rect(_blueprint_bg(), Rect2(o, Vector2(w, h)), false)
	for gx in range(0, 768, 32):
		draw_line(o + Vector2(gx * k, 0), o + Vector2(gx * k, h), Color(1, 1, 1, 0.07), 1.0)
	for gy in range(0, 512, 32):
		draw_line(o + Vector2(0, gy * k), o + Vector2(w, gy * k), Color(1, 1, 1, 0.07), 1.0)
	draw_rect(Rect2(o + Vector2(6, 6), Vector2(w - 12, h - 12)), white, false, 2.0)
	draw_string(font, o + Vector2(10, -16), "BLUEPRINT - SUBLEVEL COMPLEX - DEPTH -49 m - SCALE 1:500", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, white)
	# stanze: esplorate = contorno pieno e tratteggio, sconosciute = contorno puntinato e "?"
	var cvn: Convoy = GameState.convoy_node as Convoy
	for i in Convoy.MAP_ROOMS.size():
		var mr: Array = Convoy.MAP_ROOMS[i]
		var rr := Rect2(o + Vector2(float(mr[1]), float(mr[2])) * k, Vector2(float(mr[3]), float(mr[4])) * k)
		if GameState.mapped.has(i):
			draw_rect(rr, white, false, 2.0)
			var hy := rr.position.y + 5.0
			while hy < rr.end.y - 2.0:
				draw_line(Vector2(rr.position.x + 2.0, hy), Vector2(rr.end.x - 2.0, hy), Color(1, 1, 1, 0.12), 1.0)
				hy += 7.0
			var lt := String(mr[0])
			var lfs := 14 if rr.size.x > 60.0 else 10
			var lsz := font.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs)
			draw_string(font, rr.get_center() - Vector2(lsz.x * 0.5, -5.0), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, white)
			if float(mr[4]) > 40.0 and float(mr[3]) > 60.0:       # quote
				var dm := "%.0f m" % (float(mr[3]) / 14.0)
				draw_string(font, Vector2(rr.get_center().x - 12.0, rr.position.y - 4.0), dm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.8))
		else:
			var cx := rr.position.x
			while cx < rr.end.x:
				draw_line(Vector2(cx, rr.position.y), Vector2(minf(cx + 4.0, rr.end.x), rr.position.y), faint, 1.0)
				draw_line(Vector2(cx, rr.end.y), Vector2(minf(cx + 4.0, rr.end.x), rr.end.y), faint, 1.0)
				cx += 8.0
			var cy := rr.position.y
			while cy < rr.end.y:
				draw_line(Vector2(rr.position.x, cy), Vector2(rr.position.x, minf(cy + 4.0, rr.end.y)), faint, 1.0)
				draw_line(Vector2(rr.end.x, cy), Vector2(rr.end.x, minf(cy + 4.0, rr.end.y)), faint, 1.0)
				cy += 8.0
			draw_string(font, rr.get_center() - Vector2(4, -5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, faint)
	for c in Convoy.MAP_CORR:
		var cr := Rect2(o + Vector2(float(c[0]), float(c[1])) * k, Vector2(float(c[2]), float(c[3])) * k)
		# un corridoio compare se almeno una delle stanze vicine e' stata ispezionata
		var known := false
		for i in Convoy.MAP_ROOMS.size():
			if GameState.mapped.has(i):
				var mr2: Array = Convoy.MAP_ROOMS[i]
				var rr2 := Rect2(Vector2(float(mr2[1]), float(mr2[2])) - Vector2(10, 10), Vector2(float(mr2[3]), float(mr2[4])) + Vector2(20, 20))
				if rr2.intersects(Rect2(float(c[0]), float(c[1]), float(c[2]), float(c[3]))):
					known = true
		draw_rect(cr, white if known else faint, false, 1.5)
	# linea del treno: binario 1 dalla stazione alla stazione dei laboratori (corsa 100 m), con la posizione del treno
	if cvn != null and is_instance_valid(cvn) and GameState.mapped.has(12):
		var ta := o + Vector2(692, 274) * k
		var tb := o + Vector2(764, 274) * k
		var tx := ta.x
		while tx < tb.x:
			draw_line(Vector2(tx, ta.y), Vector2(minf(tx + 6.0, tb.x), ta.y), white, 2.0)
			tx += 10.0
		draw_line(ta + Vector2(0, -4), ta + Vector2(0, 4), white, 2.0)
		draw_line(tb + Vector2(0, -6), tb + Vector2(0, 6), white, 3.0)
		draw_string(font, o + Vector2(560, 292) * k, "TRACK 1 >>> LAB STATION 100 m", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, white)
		var trx := ta.x + (tb.x - ta.x) * clampf(cvn.train_x / Convoy.TRAIN_RUN_LAB, 0.0, 1.0)
		draw_rect(Rect2(Vector2(trx - 5.0, ta.y - 5.0), Vector2(10.0, 10.0)), white, true)
	# La sala giochi e' segnata sulla pianta appena si conosce la stazione
	if cvn != null and is_instance_valid(cvn) and GameState.mapped.has(12):
		var gr := o + Convoy.map_px_of(cvn.arcade_map_pos()) * k
		draw_colored_polygon(PackedVector2Array([gr + Vector2(0, -7), gr + Vector2(7, 0), gr + Vector2(0, 7), gr + Vector2(-7, 0)]), Color(1.0, 0.85, 0.3))
		draw_string(font, gr + Vector2(-34, 20), "GAME ROOM", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.85, 0.3))
	# porte: portone (aperto/chiuso) e porta di vetro tra sala 1 e sala 2 (chiusa, con chiave, aperta)
	if cvn != null and is_instance_valid(cvn):
		var gp := o + Vector2(384, 433) * k
		if cvn.bunker_open:
			draw_arc(gp, 9.0, PI, TAU, 8, white, 2.0)
			draw_line(gp - Vector2(16, 0), gp - Vector2(9, 0), white, 2.0)
			draw_line(gp + Vector2(9, 0), gp + Vector2(16, 0), white, 2.0)
		else:
			draw_line(gp - Vector2(16, 0), gp + Vector2(16, 0), white, 3.0)
		if GameState.mapped.has(2):
			var dp := o + Vector2(384, 285) * k
			if cvn.lab_key and cvn.lab_power:
				draw_arc(dp, 8.0, PI, TAU, 8, white, 2.0)
			else:
				draw_line(dp - Vector2(10, 0), dp + Vector2(10, 0), white, 3.0)
				if not cvn.lab_key:
					draw_circle(dp + Vector2(0, -9), 3.0, white)       # serve la chiave
			# porta dei laboratori in fondo alla sala 2 e porte dell'incrocio: chiuse (linea, con punto se manca la chiave) o aperte (arco)
			var lp2 := o + Vector2(384, 172) * k
			if cvn.labs_open:
				draw_arc(lp2, 8.0, PI, TAU, 8, white, 2.0)
			else:
				draw_line(lp2 - Vector2(10, 0), lp2 + Vector2(10, 0), white, 3.0)
				if not cvn.lab_sector_key:
					draw_circle(lp2 + Vector2(0, -9), 3.0, white)
			for di in 2:
				var kp := o + Vector2(646, 196 + di * 14) * k
				if cvn.dc_door_open[1 - di]:
					draw_arc(kp, 5.0, PI * 0.5, PI * 1.5, 6, white, 2.0)
				else:
					draw_line(kp - Vector2(0, 6), kp + Vector2(0, 6), white, 3.0)
					if not cvn.dc_key:
						draw_circle(kp + Vector2(-8, 0), 2.5, white)
	# pericoli segnalati dal drone
	for m in GameState.map_marks:
		var mp := o + (m[0] as Vector2) * k
		var tri := PackedVector2Array([mp + Vector2(0, -9), mp + Vector2(8, 6), mp + Vector2(-8, 6)])
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), white, 2.0)
		draw_string(font, mp + Vector2(-3, 5), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, white)
		if m[1] == "air":
			draw_arc(mp, 13.0, 0, TAU, 14, faint, 1.0)
		elif m[1] == "water":
			draw_line(mp + Vector2(-8, 11), mp + Vector2(8, 11), white, 1.0)
		elif m[1] == "life":
			draw_arc(mp, 13.0, 0, TAU, 14, white, 2.0)
			draw_string(font, mp + Vector2(-16, 26), "LIFE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, white)
	# eroe (triangolo pieno) e drone (cerchio con croce)
	if cvn != null and is_instance_valid(cvn) and hud.player != null:
		var hp := o + Convoy.map_px_of(cvn.to_local(hud.player.global_position)) * k
		var a: float = hud.player.yaw
		var fw := Vector2(-sin(a), -cos(a))
		var rt := Vector2(-fw.y, fw.x)
		draw_colored_polygon(PackedVector2Array([hp + fw * 11.0, hp - fw * 7.0 + rt * 7.0, hp - fw * 7.0 - rt * 7.0]), white)
		var dr: Node = get_tree().get_first_node_in_group("drone")
		if dr is Node3D:
			var dpx := o + Convoy.map_px_of(cvn.to_local((dr as Node3D).global_position)) * k
			draw_arc(dpx, 6.0, 0, TAU, 12, white, 2.0)
			draw_line(dpx + Vector2(-9, 0), dpx + Vector2(9, 0), white, 1.5)
			draw_line(dpx + Vector2(0, -9), dpx + Vector2(0, 9), white, 1.5)
	# legenda
	# legenda in basso a destra, dove la pianta e' vuota, su piu' righe corte
	var lx := o.x + w * 0.66
	var ly := o.y + h - 62.0
	var lcol := Color(1, 1, 1, 0.85)
	for li in 4:
		var lt: String = ["TRIANGLE = YOU", "CIRCLE+CROSS = MOSCHITO", "! = HAZARD   DASHED = NOT INSPECTED", "PRESS MAP TO CLOSE"][li]
		lt = Desktop.words(lt)
		draw_string(font, Vector2(lx, ly + li * 14.0), lt, HORIZONTAL_ALIGNMENT_LEFT, w * 0.33, 11, lcol)
