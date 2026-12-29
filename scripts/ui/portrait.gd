extends Control
## Ritratto 2D stilizzato di un ricercatore che parla (disegnato proceduralmente: nessun asset esterno).
## Immagine da videocamera di bordo: tinta verde, linee di scansione, strappi orizzontali quando il disturbo e' forte.
var talk := 0.0         # 0..1 apertura della bocca
var noise := 0.2        # intensita' del disturbo
var t := 0.0
var female := false
const W := 300.0
const H := 340.0

func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	clip_contents = true

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _ell(c: Vector2, rx: float, ry: float, col: Color, n := 28) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)

func _tint(c: Color) -> Color:
	var l := c.r * 0.3 + c.g * 0.55 + c.b * 0.15
	return Color(lerpf(c.r, l * 0.75, 0.55), lerpf(c.g, l * 1.05, 0.55), lerpf(c.b, l * 0.8, 0.55), c.a)

func _poly(pts: Array, o: Vector2, col: Color) -> void:
	var p := PackedVector2Array()
	for v in pts:
		p.append((v as Vector2) + o)
	draw_colored_polygon(p, col)

func _draw() -> void:
	var jit := 0.0
	if noise > 0.5 and fmod(t * 9.0, 1.0) > 0.7:
		jit = (hash(int(t * 9.0)) % 17 - 8) * noise * 0.6
	var o := Vector2(jit + sin(t * 0.6) * 2.5, cos(t * 0.45) * 1.5 + talk * 1.5)      # leggero dondolio della testa
	# sfondo: parete di laboratorio con una luce
	draw_rect(Rect2(0, 0, W, H), _tint(Color(0.16, 0.2, 0.24)), true)
	draw_rect(Rect2(0, H * 0.55, W, H * 0.45), _tint(Color(0.2, 0.22, 0.25)), true)
	_ell(Vector2(60, 60) + o, 40, 22, _tint(Color(0.55, 0.6, 0.62, 0.5)))
	# camice, maglia scura, colletto, badge
	_poly([Vector2(20, H), Vector2(40, 262), Vector2(100, 238), Vector2(200, 238), Vector2(260, 262), Vector2(280, H)], o, _tint(Color(0.86, 0.88, 0.9)))
	_poly([Vector2(118, 240), Vector2(182, 240), Vector2(150, 300)], o, _tint(Color(0.1, 0.18, 0.3)))
	draw_line(Vector2(100, 238) + o, Vector2(150, 305) + o, _tint(Color(0.6, 0.62, 0.66)), 3.0)
	draw_line(Vector2(200, 238) + o, Vector2(150, 305) + o, _tint(Color(0.6, 0.62, 0.66)), 3.0)
	draw_rect(Rect2(212 + o.x, 268, 34, 44), _tint(Color(0.95, 0.95, 0.9)), true)
	draw_rect(Rect2(212 + o.x, 268, 34, 10), _tint(Color(0.9, 0.4, 0.05)), true)
	draw_rect(Rect2(218 + o.x, 284, 14, 14), _tint(Color(0.5, 0.35, 0.3)), true)
	# collo
	draw_rect(Rect2(128 + o.x, 200, 44, 48), _tint(Color(0.76, 0.58, 0.46)), true)
	draw_rect(Rect2(128 + o.x, 224, 44, 14), _tint(Color(0.62, 0.45, 0.36)), true)
	# orecchie e testa
	var sk := _tint(Color(0.82, 0.63, 0.5))
	_ell(Vector2(98, 150) + o, 9, 16, sk)
	_ell(Vector2(202, 150) + o, 9, 16, sk)
	_ell(Vector2(150, 138) + o, 54, 68, sk)
	_ell(Vector2(150, 175) + o, 44, 44, sk)
	# volumi del viso: ombra a sinistra (luce del monitor da destra), zigomi, sotto il mento, riflesso sulla fronte
	var shade := Color(0.25, 0.12, 0.08, 0.28)
	_poly([Vector2(98, 120), Vector2(112, 110), Vector2(118, 150), Vector2(122, 196), Vector2(140, 214), Vector2(116, 208), Vector2(104, 170)], o, shade)
	_ell(Vector2(121, 168) + o, 14, 9, Color(0.4, 0.15, 0.1, 0.16))
	_ell(Vector2(179, 168) + o, 14, 9, Color(0.9, 0.55, 0.4, 0.1))
	_ell(Vector2(150, 222) + o, 36, 10, Color(0.15, 0.07, 0.05, 0.3))          # ombra sotto il mento sul collo
	_ell(Vector2(170, 100) + o, 22, 12, Color(1, 1, 1, 0.1))                    # riflesso sulla fronte
	_ell(Vector2(188, 150) + o, 10, 40, Color(0.6, 0.85, 1.0, 0.13))            # luce azzurra del monitor sul lato destro
	# capelli corti con riga laterale
	_poly([Vector2(94, 128), Vector2(98, 92), Vector2(122, 70), Vector2(160, 66), Vector2(196, 82), Vector2(206, 126), Vector2(194, 108), Vector2(160, 96), Vector2(122, 104), Vector2(106, 128)], o, _tint(Color(0.14, 0.1, 0.08)))
	if female:
		_poly([Vector2(88, 120), Vector2(96, 80), Vector2(130, 58), Vector2(176, 60), Vector2(208, 86), Vector2(214, 130), Vector2(222, 230), Vector2(196, 262), Vector2(196, 140), Vector2(184, 104), Vector2(150, 92), Vector2(116, 104), Vector2(104, 140), Vector2(104, 262), Vector2(78, 230)], o, _tint(Color(0.45, 0.22, 0.1)))
	for i in 14:                                                                 # ciocche
		var a := -0.9 + i * 0.14
		draw_line(Vector2(150 + sin(a) * 44, 100 - cos(a) * 28) + o, Vector2(150 + sin(a) * 56, 112 - cos(a) * 22) + o, _tint(Color(0.3, 0.22, 0.16, 0.5)), 1.5)
	# sopracciglia
	var hc := _tint(Color(0.14, 0.1, 0.08))
	draw_line(Vector2(114, 126) + o, Vector2(138, 122 - talk * 2.0) + o, hc, 4.0)
	draw_line(Vector2(162, 122 - talk * 2.0) + o, Vector2(186, 126) + o, hc, 4.0)
	# occhi con ammiccamento
	var blink := 1.0 if fmod(t, 3.4) > 0.12 else 0.1
	for ex in [126.0, 174.0]:
		_ell(Vector2(ex, 140) + o, 11, 7 * blink, _tint(Color(0.95, 0.95, 0.92)))
		_ell(Vector2(ex + sin(t * 0.7) * 1.5, 140) + o, 4.2, 4.2 * blink, _tint(Color(0.2, 0.14, 0.1)))
	for ex in [126.0, 174.0]:
		draw_arc(Vector2(ex, 138) + o, 12, PI * 1.1, PI * 1.9, 10, _tint(Color(0.45, 0.3, 0.24)), 2.0)         # piega della palpebra
		_ell(Vector2(ex + 1.5, 138.5) + o, 1.4, 1.4 * blink, Color(1, 1, 1, 0.9))                                  # riflesso nella pupilla
		_ell(Vector2(ex, 156) + o, 10, 3, Color(0.3, 0.12, 0.1, 0.18))                                              # occhiaia
	# occhiali
	var gc := _tint(Color(0.08, 0.08, 0.1))
	for ex in [126.0, 174.0]:
		draw_rect(Rect2(ex - 17 + o.x, 128, 34, 26), gc, false, 3.0)
	draw_line(Vector2(143, 138) + o, Vector2(157, 138) + o, gc, 3.0)
	for ex in [126.0, 174.0]:
		draw_line(Vector2(ex - 12, 132) + o, Vector2(ex - 4, 150) + o, Color(0.8, 0.95, 1.0, 0.22), 2.0)
	draw_line(Vector2(109, 136) + o, Vector2(98, 134) + o, gc, 3.0)
	draw_line(Vector2(191, 136) + o, Vector2(202, 134) + o, gc, 3.0)
	# naso
	var nc := _tint(Color(0.6, 0.42, 0.34))
	draw_line(Vector2(150, 144) + o, Vector2(145, 168) + o, nc, 3.0)
	draw_line(Vector2(145, 168) + o, Vector2(155, 168) + o, nc, 3.0)
	# bocca che parla
	var mo := 3.0 + talk * 15.0
	_ell(Vector2(150, 192) + o, 17, mo, _tint(Color(0.3, 0.1, 0.1)))
	if talk > 0.3:
		draw_rect(Rect2(140 + o.x, 192 - mo, 20, 4), _tint(Color(0.95, 0.95, 0.9)), true)
	draw_line(Vector2(132, 192) + o, Vector2(168, 192) + o, _tint(Color(0.55, 0.3, 0.28)), 2.0)
	_ell(Vector2(150, 184) + o, 14, 3.5, _tint(Color(0.66, 0.38, 0.34, 0.8)))                                     # labbro superiore
	_ell(Vector2(150, 192 + mo * 0.9 + 2) + o, 13, 4, _tint(Color(0.7, 0.4, 0.36, 0.85)))                         # labbro inferiore
	for i in (0 if female else 40):       # barba corta leggera
		var p := Vector2(120 + (i * 37) % 60, 196 + (i * 53) % 22)
		draw_rect(Rect2(p + o, Vector2(1.5, 1.5)), Color(0.1, 0.15, 0.12, 0.35), true)
	# linee di scansione, disturbo, cornice
	var y := 0.0
	while y < H:
		draw_rect(Rect2(0, y, W, 1.5), Color(0, 0.05, 0.02, 0.28), true)
		y += 4.0
	var rnd := RandomNumberGenerator.new()
	rnd.seed = int(t * 14.0)
	for i in int(2 + noise * 14.0):
		var yy := rnd.randf() * H
		draw_rect(Rect2(0, yy, W, rnd.randf_range(1.0, 3.0 + noise * 6.0)), Color(0.7, 1.0, 0.8, rnd.randf_range(0.05, 0.25) * (0.5 + noise)), true)
	for i in int(noise * 160.0):
		draw_rect(Rect2(rnd.randf() * W, rnd.randf() * H, 2, 2), Color(0.8, 1.0, 0.85, 0.5), true)
	# artefatti di compressione: blocchi 16x16 che cambiano tinta a scatti, piu' forti col disturbo
	var cr := RandomNumberGenerator.new()
	cr.seed = int(t * 6.0) * 7 + 3
	for i in int(3 + noise * 22.0):
		var bx := int(cr.randf() * (W / 16.0)) * 16.0
		var by := int(cr.randf() * (H / 16.0)) * 16.0
		draw_rect(Rect2(bx, by, 16, 16), Color(0.3, 0.6, 0.4, cr.randf_range(0.04, 0.16 + noise * 0.15)), true)
	# vignettatura
	for k in 6:
		draw_rect(Rect2(k * 3, k * 3, W - k * 6, H - k * 6), Color(0, 0, 0, 0.07), false, 6.0)
	# indicatore REC e codice temporale
	if fmod(t, 1.2) < 0.7:
		_ell(Vector2(16, 18), 4.5, 4.5, Color(1.0, 0.15, 0.1, 0.9))
	draw_string(ThemeDB.fallback_font, Vector2(26, 23), "REC", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.8, 1.0, 0.85, 0.85))
	draw_string(ThemeDB.fallback_font, Vector2(W - 98, H - 8), "%02d:%02d:%02d" % [int(t / 3600.0) % 24, int(t / 60.0) % 60, int(t) % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 1.0, 0.85, 0.7))
	draw_rect(Rect2(0, 0, W, H), Color(0.4, 1.0, 0.6, 0.7), false, 3.0)
