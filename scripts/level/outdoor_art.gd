class_name OutdoorArt
extends Control
## Uscita all'aria aperta: all'alba, fuori dalla miniera di Zogred, valle aperta, rocce, polvere, cielo.
## Disegnata a codice (nessun asset esterno). `light` va da 0 (buio) a 1 (luce piena): la dissolvenza dal buio alla luce.

var light := 0.0
var t := 0.0
var rng := RandomNumberGenerator.new()
var specks: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng.seed = 1992
	for i in 70:
		specks.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.3, 1.0)))

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _col(c: Color) -> Color:
	var k := clampf(light, 0.0, 1.0)
	return Color(c.r * k, c.g * k, c.b * k, c.a)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var hz := h * 0.58
	# cielo: dal blu-viola in alto all'arancio dell'alba all'orizzonte
	var bands := 36
	for i in bands:
		var f := float(i) / float(bands)
		var c := Color(0.16, 0.2, 0.42).lerp(Color(0.98, 0.62, 0.34), pow(f, 1.6))
		draw_rect(Rect2(0, f * hz, w, hz / float(bands) + 1.0), _col(c))
	# sole basso e alone
	var sun := Vector2(w * 0.72, hz - h * 0.03)
	for i in 14:
		var r := h * (0.05 + 0.028 * float(i))
		draw_circle(sun, r, _col(Color(1.0, 0.85, 0.5, 0.05)))
	draw_circle(sun, h * 0.045, _col(Color(1.0, 0.96, 0.8, 1.0)))
	# nuvole sottili
	for i in 5:
		var cy := h * (0.1 + 0.07 * float(i))
		var cx := fposmod(w * (0.15 + 0.2 * float(i)) + t * (4.0 + float(i)), w + 400.0) - 200.0
		draw_rect(Rect2(cx, cy + 40.0, 260.0 + 30.0 * float(i), 5.0), _col(Color(0.95, 0.7, 0.55, 0.22)))
	# tre file di creste: lontane azzurre, vicine scure; vette con neve
	var cols := [Color(0.55, 0.5, 0.62), Color(0.4, 0.34, 0.4), Color(0.26, 0.21, 0.22)]
	for layer in 3:
		var pts := PackedVector2Array()
		pts.append(Vector2(0, h))
		var base := hz - h * (0.16 - 0.05 * float(layer))
		var n := 40
		for i in n + 1:
			var x := w * float(i) / float(n)
			var y := base + sin(float(i) * 0.7 + float(layer) * 2.1) * h * 0.03 + sin(float(i) * 1.9 + float(layer)) * h * 0.02
			y -= absf(sin(float(i) * 0.33 + float(layer) * 1.3)) * h * (0.12 - 0.03 * float(layer))
			pts.append(Vector2(x, y))
		pts.append(Vector2(w, h))
		draw_colored_polygon(pts, _col(cols[layer]))
		if layer == 0:
			for i in range(1, n):
				if pts[i].y < base - h * 0.08:
					draw_colored_polygon(PackedVector2Array([pts[i] + Vector2(-w * 0.012, h * 0.03), pts[i], pts[i] + Vector2(w * 0.012, h * 0.03)]), _col(Color(0.95, 0.9, 0.9)))
	# piana di roccia e polvere in primo piano
	draw_rect(Rect2(0, hz + h * 0.02, w, h), _col(Color(0.34, 0.26, 0.21)))
	for i in 24:
		var f := float(i) / 24.0
		draw_rect(Rect2(0, hz + h * 0.02 + f * h * 0.4, w, h * 0.02), _col(Color(0.4, 0.31, 0.24, 0.35)))
	# rocce
	var rr := RandomNumberGenerator.new()
	rr.seed = 7
	for i in 14:
		var rx := rr.randf() * w
		var ry := hz + h * (0.06 + rr.randf() * 0.34)
		var rs := h * (0.02 + rr.randf() * 0.06) * (0.6 + (ry - hz) / h)
		draw_colored_polygon(PackedVector2Array([Vector2(rx - rs, ry), Vector2(rx - rs * 0.5, ry - rs * 0.9), Vector2(rx + rs * 0.4, ry - rs), Vector2(rx + rs, ry)]), _col(Color(0.2, 0.16, 0.14)))
		draw_colored_polygon(PackedVector2Array([Vector2(rx - rs * 0.5, ry - rs * 0.9), Vector2(rx + rs * 0.4, ry - rs), Vector2(rx + rs * 0.1, ry - rs * 0.5)]), _col(Color(0.5, 0.38, 0.28)))
	# sbocco del cunicolo: arco scuro con lamiera arrugginita, alle spalle
	var ax := w * 0.2
	var ay := hz + h * 0.1
	draw_colored_polygon(PackedVector2Array([Vector2(ax - 120, ay + 20), Vector2(ax - 90, ay - 110), Vector2(ax, ay - 160), Vector2(ax + 90, ay - 110), Vector2(ax + 120, ay + 20)]), _col(Color(0.18, 0.14, 0.12)))
	draw_colored_polygon(PackedVector2Array([Vector2(ax - 80, ay + 20), Vector2(ax - 62, ay - 90), Vector2(ax, ay - 125), Vector2(ax + 62, ay - 90), Vector2(ax + 80, ay + 20)]), _col(Color(0.02, 0.02, 0.03)))
	# Dax: figura in piedi di spalle che guarda l'alba, con il fucile a tracolla; accanto Rex
	var fx := w * 0.42
	var fy := hz + h * 0.3
	var fc := _col(Color(0.06, 0.06, 0.07))
	draw_rect(Rect2(fx - 17, fy - 86, 34, 66), fc)
	draw_circle(Vector2(fx, fy - 98), 14.0, fc)
	draw_rect(Rect2(fx - 15, fy - 22, 12, 52), fc)
	draw_rect(Rect2(fx + 3, fy - 22, 12, 52), fc)
	draw_line(Vector2(fx - 22, fy - 70), Vector2(fx + 26, fy - 20), fc, 5.0)
	var rx2 := fx + 80.0
	draw_rect(Rect2(rx2 - 30, fy - 30, 60, 18), fc)
	for lx in [-26, -10, 10, 24]:
		draw_rect(Rect2(rx2 + lx, fy - 14, 5, 34), fc)
	draw_line(Vector2(rx2 + 18, fy - 30), Vector2(rx2 + 26, fy - 54), fc, 2.0)
	# polvere sospesa nell'aria
	for sp in specks:
		var v: Vector3 = sp
		var px := fposmod(v.x * w + t * 20.0 * v.z, w)
		var py := fposmod(v.y * h + sin(t * v.z + v.x * 9.0) * 8.0, h)
		draw_circle(Vector2(px, py), 1.2 + v.z, _col(Color(1.0, 0.9, 0.7, 0.35)))
