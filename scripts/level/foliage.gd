class_name Foliage
extends RefCounted
## Fogliame a cartoline con alpha (texture generata): chiome di ulivo e cespugli secchi.
## Niente palloni: ogni cartolina e' un ramoscello con foglie lanceolate e vuoti tra l'una e l'altra.

static var _tex := {}

static func _leaf_image(kind: String) -> Image:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := RandomNumberGenerator.new()
	r.seed = 11 if kind == "olive" else 23
	var twigs := 5 if kind == "olive" else 7
	for t in twigs:
		var x := r.randf_range(n * 0.25, n * 0.75)
		var y := float(n) - 2.0
		var ang := r.randf_range(-0.5, 0.5) - PI * 0.5
		var seg := r.randi_range(26, 40)
		for s in seg:
			x += cos(ang) * 1.6
			y += sin(ang) * 1.6
			ang += r.randf_range(-0.07, 0.07)
			if x < 3 or x > n - 3 or y < 3:
				break
			_dot(img, x, y, 1.0, Color(0.30, 0.24, 0.17))
			if s % 2 == 0 and s > 4:
				for side in [-1.0, 1.0]:
					var la: float = ang + float(side)  * r.randf_range(0.7, 1.1)
					var ll: float = r.randf_range(6.0, 11.0) if kind == "olive" else r.randf_range(3.0, 6.0)
					var base := Color(0.40, 0.47, 0.32) if kind == "olive" else Color(0.55, 0.47, 0.27)
					var tip := Color(0.62, 0.68, 0.52) if kind == "olive" else Color(0.40, 0.33, 0.18)
					var col := base.lerp(tip, r.randf())
					for k in int(ll * 2.0):
						var f := float(k) / (ll * 2.0)
						var w: float = (1.0 + 1.6 * sin(f * PI)) if kind == "olive" else (0.8 + 0.8 * sin(f * PI))
						_dot(img, x + cos(la) * f * ll, y + sin(la) * f * ll, w, col.darkened(0.12 * (1.0 - f)))
	img.generate_mipmaps()
	return img

static func _dot(img: Image, cx: float, cy: float, rad: float, c: Color) -> void:
	var n := img.get_width()
	for dy in range(-int(rad) - 1, int(rad) + 2):
		for dx in range(-int(rad) - 1, int(rad) + 2):
			if dx * dx + dy * dy <= rad * rad:
				var px := int(cx) + dx
				var py := int(cy) + dy
				if px >= 0 and px < n and py >= 0 and py < n:
					img.set_pixel(px, py, c)

static func material(kind: String) -> StandardMaterial3D:
	if not _tex.has(kind):
		_tex[kind] = ImageTexture.create_from_image(_leaf_image(kind))
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex[kind]
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m

## cartoline orientate a caso dentro un ellissoide, normali rivolte verso l'esterno (ombreggiatura morbida)
static func cards(center: Vector3, radii: Vector3, count: int, card: float, seed_: int, light := 0.55, dark := 0.8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	for i in count:
		var u := Vector3(r.randf_range(-1, 1), r.randf_range(-0.6, 1), r.randf_range(-1, 1))
		if u.length() > 1.0:
			u = u.normalized() * r.randf_range(0.6, 1.0)
		var pos := center + u * radii
		var out := (u * Vector3(1.0 / radii.x, 1.0 / radii.y, 1.0 / radii.z)).normalized() if u.length() > 0.05 else Vector3.UP
		var fwd := Vector3(r.randf_range(-1, 1), r.randf_range(-0.5, 0.5), r.randf_range(-1, 1)).normalized()
		var rt := fwd.cross(Vector3.UP).normalized()
		var up := rt.cross(fwd).normalized()
		var sz := card * r.randf_range(0.75, 1.2)
		var shade := lerpf(dark, 1.0, clampf(0.5 + u.y * 0.5, 0.0, 1.0)) * r.randf_range(0.85, 1.0)
		var tint := Color(shade, shade * r.randf_range(0.95, 1.05), shade * 0.95)
		var corners := [pos - rt * sz * 0.5, pos + rt * sz * 0.5, pos + rt * sz * 0.5 + up * sz, pos - rt * sz * 0.5 + up * sz]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(tint)
			st.set_normal((out * 0.7 + Vector3.UP * 0.3).normalized())
			st.set_uv(uvs[k])
			st.add_vertex(corners[k])
	return st.commit()
