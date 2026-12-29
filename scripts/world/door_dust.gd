extends RefCounted
## Polvere sul portone della base.
## Un velo chiaro proiettato sulle due ante (scorre con loro), piu' spesso in basso con le colature pulite, e il mucchio a terra.

static var _cache := {}

static func _tex(floor_dust: bool) -> ImageTexture:
	if not _cache.has(floor_dust):
		var n := 256
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var fn := FastNoiseLite.new()
		fn.seed = 91 if floor_dust else 17
		fn.frequency = 0.025
		fn.fractal_octaves = 4
		var sf := FastNoiseLite.new()      # colature verticali: rumore schiacciato in y
		sf.seed = 4
		sf.frequency = 0.09
		for y in n:
			for x in n:
				var k := float(y) / float(n - 1)      # 0 = alto
				var nz := fn.get_noise_2d(x, y) * 0.5 + 0.5
				var grain := fn.get_noise_2d(x * 7.0, y * 7.0) * 0.5 + 0.5
				var a: float
				if floor_dust:
					var v := Vector2(float(x) / (n - 1) - 0.5, k - 0.5) * 2.0
					a = clampf(1.0 - absf(v.y) * absf(v.y) - pow(absf(v.x), 6.0), 0.0, 1.0) * (0.3 + 0.8 * nz) * 0.8
				else:
					var streak := clampf(sf.get_noise_2d(x * 1.6, y * 0.09) * 2.4, 0.0, 1.0)
					a = (0.20 + 0.50 * smoothstep(0.55, 1.0, k) + 0.25 * (nz - 0.5) + 0.2 * (grain - 0.5)) * (1.0 - 0.7 * streak)
					a *= clampf(minf(x, n - 1 - x) / 10.0, 0.0, 1.0)
				var c := Color(0.50, 0.44, 0.34).lerp(Color(0.72, 0.66, 0.54), grain)
				img.set_pixel(x, y, Color(c.r, c.g, c.b, clampf(a, 0.0, 0.85)))
		img.generate_mipmaps()
		_cache[floor_dust] = ImageTexture.create_from_image(img)
	return _cache[floor_dust]

static func _decal(nm: String, floor_dust: bool, size: Vector3) -> Decal:
	var d := Decal.new()
	d.name = nm
	d.texture_albedo = _tex(floor_dust)
	d.size = size
	d.normal_fade = 0.3
	d.distance_fade_enabled = true
	d.distance_fade_begin = 24.0
	d.distance_fade_length = 6.0
	return d

static func place(bunker: Node3D, leaves: Array) -> void:
	for lf in leaves:
		var d := _decal("Polvere", false, Vector3(1.5, 0.5, 2.6))
		(lf as Node3D).add_child(d)
		d.position = Vector3(0.0, 1.3, 0.1)
		d.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	var f := _decal("PolvereTerra", true, Vector3(3.2, 0.4, 1.5))
	bunker.add_child(f)
	f.position = Vector3(0.0, 0.02, 0.9)
