class_name GameMoon
extends ArcadeGame
## MOON LANDING (ispirato ai lander testuali del 1969): il modulo scende con la gravita' lunare; ruota, spingi e atterra piano sulla piazzola.
## Sinistra/destra ruotano, SU o AZIONE spingono. Carburante limitato. Ogni atterraggio riuscito da' punti e porta a un livello piu' difficile.

var p := Vector2(120, 60)
var v := Vector2(30, 0)
var ang := 0.0          # 0 = verso l'alto
var fuel := 100.0
var level := 1
var pad_x := 420.0
var pad_w := 90.0
var ground: PackedFloat32Array = PackedFloat32Array()
var state := 0          # 0 vola, 1 atterrato, 2 schiantato
var state_t := 0.0
var msg := ""
const GRAV := 38.0

func _init() -> void:
	title = "MOON LANDING"
	col_fg = Color(0.85, 0.95, 0.85)
	col_bg = Color(0.0, 0.0, 0.0)

func _ready() -> void:
	_new_level()

func _new_level() -> void:
	p = Vector2(randf_range(60, 200), 60)
	v = Vector2(randf_range(20, 45), 0)
	ang = 0.0
	fuel = maxf(55.0, 110.0 - float(level) * 8.0)
	pad_w = maxf(46.0, 100.0 - float(level) * 8.0)
	pad_x = randf_range(300.0, 520.0)
	ground.resize(65)
	var base := 410.0
	var y := base
	for i in 65:
		var x := float(i) * 10.0
		if absf(x - pad_x) < pad_w * 0.5 + 12.0:
			y = base
		else:
			y = clampf(y + randf_range(-14.0, 14.0), 330.0, 440.0)
		ground[i] = y
	for i in 65:
		if absf(float(i) * 10.0 - pad_x) <= pad_w * 0.5:
			ground[i] = base
	state = 0

func _gy(x: float) -> float:
	var i := clampi(int(x / 10.0), 0, 63)
	return lerpf(ground[i], ground[i + 1], fposmod(x, 10.0) / 10.0)

func step(d: float) -> void:
	if state != 0:
		state_t -= d
		if state_t <= 0.0:
			if state == 1:
				level += 1
				_new_level()
			else:
				end_game()
		return
	if inp["left"]:
		ang -= 2.0 * d
	if inp["right"]:
		ang += 2.0 * d
	v.y += GRAV * d
	var thrust: bool = (bool(inp["up"]) or bool(inp["act"])) and fuel > 0.0
	if thrust:
		v += Vector2(sin(ang), -cos(ang)) * 85.0 * d
		fuel = maxf(0.0, fuel - 14.0 * d)
	p += v * d
	if p.x < 0.0 or p.x > W:
		p.x = fposmod(p.x, W)
	if p.y >= _gy(p.x) - 8.0:
		var on_pad := absf(p.x - pad_x) <= pad_w * 0.5
		if on_pad and absf(v.y) < 32.0 and absf(v.x) < 22.0 and absf(ang) < 0.3:
			state = 1
			score += 100 + int(fuel) * 2
			msg = "THE EAGLE HAS LANDED"
			msg = "TOUCHDOWN"
			Sfx.play("pickup", -10.0, 1.0)
		else:
			state = 2
			msg = "CRASH"
			Sfx.play("explosion", -12.0, 1.3)
		state_t = 2.0
		v = Vector2.ZERO

func paint() -> void:
	hud()
	txt(Vector2(16, 54), "FUEL %d" % int(fuel), 18)
	txt(Vector2(16, 76), "SPEED %d/%d" % [int(v.x), int(v.y)], 16, Color(1, 0.6, 0.4) if absf(v.y) >= 32.0 or absf(v.x) >= 22.0 else col_fg)
	var pts := PackedVector2Array()
	for i in 65:
		pts.append(Vector2(float(i) * 10.0, ground[i]))
	draw_polyline(pts, col_fg, 2.0)
	draw_line(Vector2(pad_x - pad_w * 0.5, 410.0 + 2.0), Vector2(pad_x + pad_w * 0.5, 410.0 + 2.0), Color(1, 0.8, 0.2), 4.0)
	if state != 2:
		var c := p
		var up := Vector2(sin(ang), -cos(ang))
		var rt := Vector2(cos(ang), sin(ang))
		draw_colored_polygon(PackedVector2Array([c + up * 8 - rt * 6, c + up * 8 + rt * 6, c - up * 2 + rt * 8, c - up * 2 - rt * 8]), col_fg)
		draw_line(c - up * 2 - rt * 8, c - up * 9 - rt * 13, col_fg, 2.0)
		draw_line(c - up * 2 + rt * 8, c - up * 9 + rt * 13, col_fg, 2.0)
		if (inp["up"] or inp["act"]) and fuel > 0.0:
			draw_colored_polygon(PackedVector2Array([c - up * 3 - rt * 4, c - up * 3 + rt * 4, c - up * (10.0 + randf() * 8.0)]), Color(1, 0.6, 0.2))
	else:
		for k in 10:
			draw_line(p, p + Vector2.from_angle(float(k) * 0.63 + t) * (10.0 + 20.0 * (2.0 - state_t)), Color(1, 0.5, 0.2), 2.0)
	if state != 0:
		txt(Vector2(230, 200), msg, 28)
	txt(Vector2(120, 466), "LEFT/RIGHT TURN   UP OR ACTION = THRUST", 14, Color(col_fg.r, col_fg.g, col_fg.b, 0.6))
