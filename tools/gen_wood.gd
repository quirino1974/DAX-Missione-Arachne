extends SceneTree
## Strumento: genera le texture del legno (colore, normale, rugosita') con venature lungo V, ripetibili in tutte le direzioni.
## Uso: godot --headless --path . --script res://tools/gen_wood.gd

func _init() -> void:
	var n := 512
	var f1 := FastNoiseLite.new()
	f1.seed = 5
	f1.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	f1.frequency = 1.0
	f1.fractal_octaves = 3
	var f2 := FastNoiseLite.new()
	f2.seed = 17
	f2.frequency = 1.0
	var col := Image.create(n, n, false, Image.FORMAT_RGB8)
	var hgt := PackedFloat32Array()
	hgt.resize(n * n)
	for y in n:
		var av := TAU * y / n
		var cz := cos(av) * 0.35
		for x in n:
			var au := TAU * x / n
			var cx := cos(au) * 2.2
			var sx := sin(au) * 2.2
			# venature: anelli attorno a un asse lungo V, disturbati
			var d: float = f1.get_noise_3d(cx, sx, cz)
			var ring := sin((d * 9.0 + cx * 0.6) * 3.0) * 0.5 + 0.5
			var fine: float = f2.get_noise_3d(cx * 6.0, sx * 6.0, cz * 0.5) * 0.5 + 0.5
			var t := clampf(ring * 0.55 + fine * 0.45, 0.0, 1.0)
			var c := Color(0.36, 0.25, 0.15).lerp(Color(0.62, 0.45, 0.28), t)
			c = c.darkened(0.25 * pow(1.0 - fine, 2.0))
			col.set_pixel(x, y, c)
			hgt[y * n + x] = t
	col.save_png("res://assets/tex/Wood_Color.png")
	var nm := Image.create(n, n, false, Image.FORMAT_RGB8)
	var rg := Image.create(n, n, false, Image.FORMAT_L8)
	for y in n:
		for x in n:
			var dx := hgt[y * n + (x + 1) % n] - hgt[y * n + (x + n - 1) % n]
			var dy := hgt[((y + 1) % n) * n + x] - hgt[((y + n - 1) % n) * n + x]
			var v := Vector3(-dx * 2.5, -dy * 2.5, 1.0).normalized()
			nm.set_pixel(x, y, Color(v.x * 0.5 + 0.5, v.y * 0.5 + 0.5, v.z * 0.5 + 0.5))
			rg.set_pixel(x, y, Color.from_hsv(0, 0, 0.78 + 0.2 * (1.0 - hgt[y * n + x])))
	nm.save_png("res://assets/tex/Wood_NormalGL.png")
	rg.save_png("res://assets/tex/Wood_Roughness.png")
	print("legno generato")
	quit()
