extends RefCounted
## Finiture delle pareti: battiscopa a smusso, canalina con fascette sotto il soffitto, sporco al piede e in alto, colature e macchie.
## Chi costruisce una parete la registra con face() / shell() / wall_x() / wall_z(); flush() unisce tutto in UNA mesh per nodo padre con due superfici
## (vernice scura, sporco in moltiplicazione senza luci): due draw call a stanza, nessuna collisione, nessuna ombra.

const BASE_H := 0.12          # battiscopa: faccia verticale
const BASE_D := 0.022         # sporgenza
const GRIME_H := 0.62         # fascia sporca sopra il battiscopa
const TOP_H := 0.42           # alone sotto il soffitto
const OFF := 0.004

var _jobs := {}               # nodo padre -> [[a, b, n, h, skirt, top]]
static var _paint: StandardMaterial3D
static var _dirt: StandardMaterial3D

## faccia di parete: da a a b (quota del pavimento), n = normale verso la stanza, h = altezza del soffitto (0 = niente fascia alta)
func face(parent: Node3D, a: Vector3, b: Vector3, n: Vector3, h: float, skirt := true, top := true) -> void:
	if a.distance_to(b) < 0.06:
		return
	if not _jobs.has(parent):
		_jobs[parent] = []
	_jobs[parent].append([a, b, n, h, skirt, top])

## parete spessa 0,2 lungo x, facce a z = z0 e z0 + 0,2
func wall_x(parent: Node3D, x0: float, x1: float, z_mid: float, h: float, y := 0.0, skirt := true, top := true) -> void:
	face(parent, Vector3(x0, y, z_mid - 0.1), Vector3(x1, y, z_mid - 0.1), Vector3.FORWARD, h, skirt, top)
	face(parent, Vector3(x0, y, z_mid + 0.1), Vector3(x1, y, z_mid + 0.1), Vector3.BACK, h, skirt, top)

## parete spessa 0,2 lungo z
func wall_z(parent: Node3D, z0: float, z1: float, x_mid: float, h: float, y := 0.0, skirt := true, top := true) -> void:
	face(parent, Vector3(x_mid - 0.1, y, z0), Vector3(x_mid - 0.1, y, z1), Vector3.LEFT, h, skirt, top)
	face(parent, Vector3(x_mid + 0.1, y, z0), Vector3(x_mid + 0.1, y, z1), Vector3.RIGHT, h, skirt, top)

## facce interne di una stanza a scatola (stessi 'skip' di Convoy._lab_shell: 1 = -x, 2 = +x, 4 = -z, 8 = +z)
func shell(parent: Node3D, c: Vector3, sz: Vector3, skip := 0) -> void:
	var hx := sz.x / 2.0
	var hz := sz.z / 2.0
	var p := [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]
	for w in [[1, 0, 3, Vector3.RIGHT], [2, 1, 2, Vector3.LEFT], [4, 0, 1, Vector3.BACK], [8, 3, 2, Vector3.FORWARD]]:
		if (skip & int(w[0])) == 0:
			face(parent, c + (p[w[1]] as Vector3), c + (p[w[2]] as Vector3), w[3], sz.y)

## lo stesso modello nostro in piu' punti: un MultiMesh per ogni sua mesh, quindi le chiamate di disegno non crescono con le copie
static func repeat(parent: Node3D, model: String, xforms: Array) -> void:
	var root := (load("res://assets/models/props/%s.glb" % model) as PackedScene).instantiate() as Node3D
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var local := Transform3D.IDENTITY
		var n: Node = mi
		while n != root:
			local = (n as Node3D).transform * local
			n = n.get_parent()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = (mi as MeshInstance3D).mesh
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, (xforms[i] as Transform3D) * local)
		var out := MultiMeshInstance3D.new()
		out.name = model
		out.multimesh = mm
		parent.add_child(out)
	root.free()

func flush() -> void:
	for parent in _jobs:
		if is_instance_valid(parent):
			_build(parent as Node3D, _jobs[parent])
	_jobs.clear()

static func _build(parent: Node3D, faces: Array) -> void:
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirt := SurfaceTool.new()
	dirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	for f in faces:
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		var n: Vector3 = f[2]
		var h: float = f[3]
		var len := a.distance_to(b)
		var t := (b - a) / len
		rng.seed = hash(Vector3i((a * 10.0).round())) ^ hash(Vector3i((b * 10.0).round()))
		var u0 := rng.randf()
		var u1 := u0 + len / 2.6
		if f[4]:
			# battiscopa: fronte, smusso e le due testate
			var prof := [Vector2(BASE_D, 0.0), Vector2(BASE_D, BASE_H), Vector2(0.004, BASE_H + 0.022)]
			for i in 2:
				var p: Vector2 = prof[i]
				var q: Vector2 = prof[i + 1]
				var pn := (n * (q.y - p.y) + Vector3.UP * (p.x - q.x)).normalized()
				_quad(paint, [a + n * p.x + Vector3.UP * p.y, b + n * p.x + Vector3.UP * p.y, b + n * q.x + Vector3.UP * q.y, a + n * q.x + Vector3.UP * q.y], pn, [Vector2(0, p.y), Vector2(len, p.y), Vector2(len, q.y), Vector2(0, q.y)])
			for e in [[a, -t], [b, t]]:
				var o: Vector3 = e[0]
				_quad(paint, [o, o + n * BASE_D, o + n * BASE_D + Vector3.UP * BASE_H, o + Vector3.UP * (BASE_H + 0.022)], e[1], [Vector2.ZERO, Vector2(BASE_D, 0), Vector2(BASE_D, BASE_H), Vector2(0, BASE_H)])
			_band(dirt, a + n * OFF, b + n * OFF, n, BASE_H, BASE_H + GRIME_H, u0, u1, 0.375, 0.0)      # piede: scuro in basso
		if h > 0.0 and f[5]:
			_band(dirt, a + n * OFF, b + n * OFF, n, h - TOP_H, h, u0 + 0.37, u1 + 0.37, 0.625, 0.39)      # alone in alto
			# canalina con fascette su una delle due pareti opposte (+x e +z), solo sulle pareti lunghe e alte
			if len > 3.0 and h >= 2.8 and (n.x > 0.5 or n.z > 0.5):
				var y := h - 0.2
				_box(paint, a + t * 0.05, b - t * 0.05, n, y, 0.055, 0.045)
				var k := 0.6
				while k < len - 0.4:
					_box(paint, a + t * k, a + t * (k + 0.05), n, y - 0.012, 0.079, 0.055)
					k += 1.8
			# colature dal soffitto
			var s := 1.2 + rng.randf() * 2.5
			while s < len - 1.0:
				var w := rng.randf_range(0.35, 0.8)
				var dh := rng.randf_range(0.7, minf(1.6, h - 1.0))
				var p0 := a + t * s + n * (OFF + 0.001)
				var us := 0.0 if rng.randf() < 0.5 else 0.5
				_quad(dirt, [p0 + Vector3.UP * (h - dh), p0 + t * w + Vector3.UP * (h - dh), p0 + t * w + Vector3.UP * h, p0 + Vector3.UP * h], n,
					[Vector2(us, 0.999), Vector2(us + 0.5, 0.999), Vector2(us + 0.5, 0.645), Vector2(us, 0.645)])
				s += w + rng.randf_range(2.2, 5.0)
	var mesh := ArrayMesh.new()
	for pair in [[paint, _paint_mat()], [dirt, _dirt_mat()]]:
		var st: SurfaceTool = pair[0]
		st.index()
		var arr := st.commit_to_arrays()
		if arr[Mesh.ARRAY_VERTEX] == null or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, pair[1])
	if mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Finiture"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## fascia di sporco tra le quote y0 e y1; v0 = riga dell'atlante in basso, v1 = in alto
static func _band(st: SurfaceTool, a: Vector3, b: Vector3, n: Vector3, y0: float, y1: float, u0: float, u1: float, v0: float, v1: float) -> void:
	var lo := v0 - 0.004 if v0 > v1 else v0 + 0.004
	var hi := v1 + 0.004 if v0 > v1 else v1 - 0.004
	_quad(st, [a + Vector3.UP * y0, b + Vector3.UP * y0, b + Vector3.UP * y1, a + Vector3.UP * y1], n, [Vector2(u0, lo), Vector2(u1, lo), Vector2(u1, hi), Vector2(u0, hi)])

## listello a parete da a a b: fronte, sopra, sotto (la canalina e le fascette)
static func _box(st: SurfaceTool, a: Vector3, b: Vector3, n: Vector3, y: float, hh: float, d: float) -> void:
	var lo := Vector3.UP * (y - hh / 2.0)
	var hi := Vector3.UP * (y + hh / 2.0)
	var o := n * d
	var t := (b - a).normalized()
	var uv := [Vector2.ZERO, Vector2(1, 0), Vector2(1, 0.1), Vector2(0, 0.1)]
	_quad(st, [a + o + lo, b + o + lo, b + o + hi, a + o + hi], n, uv)
	_quad(st, [a + hi, b + hi, b + o + hi, a + o + hi], Vector3.UP, uv)
	_quad(st, [a + lo, b + lo, b + o + lo, a + o + lo], Vector3.DOWN, uv)
	_quad(st, [a + lo, a + o + lo, a + o + hi, a + hi], -t, uv)
	_quad(st, [b + lo, b + o + lo, b + o + hi, b + hi], t, uv)

static func _quad(st: SurfaceTool, p: Array, wn: Vector3, uv: Array) -> void:
	for tri in [[0, 1, 2], [0, 2, 3]]:
		var order: Array = tri
		if ((p[tri[1]] as Vector3) - (p[tri[0]] as Vector3)).cross((p[tri[2]] as Vector3) - (p[tri[0]] as Vector3)).dot(wn) > 0.0:
			order = [tri[0], tri[2], tri[1]]
		for j in order:
			st.set_normal(wn)
			st.set_uv(uv[j])
			st.add_vertex(p[j])

static func _paint_mat() -> StandardMaterial3D:
	if _paint == null:
		_paint = Mats.ph("trim_paint", "kit_metal_painted", Color(0.42, 0.44, 0.42)).duplicate() as StandardMaterial3D
		_paint.uv1_triplanar = true
		_paint.uv1_scale = Vector3(0.8, 0.8, 0.8)
		_paint.vertex_color_use_as_albedo = false
	return _paint

## atlante dello sporco (256 x 256, bianco = nulla): piede della parete, 100-159 alone sotto il soffitto, 164-255 due colature
static func _dirt_mat() -> StandardMaterial3D:
	if _dirt != null:
		return _dirt
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	var fn := FastNoiseLite.new()
	fn.seed = 66
	fn.frequency = 0.045
	var stain := Color(0.36, 0.3, 0.22)
	for x in 256:
		var ang := TAU * float(x) / 256.0      # rumore preso su un cerchio: la fascia si ripete senza giunte
		var cx := cos(ang) * 40.7
		var cz := sin(ang) * 40.7
		var edge := 0.55 + 0.45 * fn.get_noise_3d(cx, 3.0, cz)
		for y in 96:
			var k := float(y) / 95.0                     # 1 = a terra
			var blot := fn.get_noise_3d(cx * 2.0, float(y) * 1.6, cz * 2.0)
			var a := clampf((k - 1.0 + edge * 0.9) * 1.1, 0.0, 1.0) * 0.55 + clampf(blot - 0.15, 0.0, 1.0) * k * 0.7 + pow(k, 6.0) * 0.25
			img.set_pixel(x, y, Color.WHITE.lerp(stain, clampf(a, 0.0, 0.85) * smoothstep(0.0, 0.12, k)))
		for y in 60:
			var k2 := 1.0 - float(y) / 59.0              # 1 = al soffitto
			var a2 := clampf(k2 * k2 * (0.55 + 0.9 * fn.get_noise_3d(cx * 1.3, float(y) * 1.3 + 90.0, cz * 1.3)), 0.0, 0.6)
			img.set_pixel(x, 100 + y, Color.WHITE.lerp(stain, a2))
	for i in 2:
		for x in 128:
			for y in 92:
				var dx := (float(x) - 64.0) / 60.0
				var ky := float(y) / 91.0
				var streak := fn.get_noise_2d(float(x) * 4.0 + 500.0 * float(i), float(y) * 0.35)
				var side := clampf(1.0 - dx * dx * (1.0 + 2.5 * ky), 0.0, 1.0)
				var tail := 1.0 - smoothstep(0.2, 0.55 + clampf(streak + 0.25, 0.0, 0.45), ky)      # la colatura finisce sfumata e frastagliata, senza bordo
				var a3 := side * side * tail * clampf(0.4 + streak * 1.3, 0.0, 0.65)
				img.set_pixel(i * 128 + x, 164 + y, Color.WHITE.lerp(stain, a3))
	img.generate_mipmaps()
	_dirt = StandardMaterial3D.new()
	_dirt.albedo_texture = ImageTexture.create_from_image(img)
	_dirt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dirt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dirt.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	_dirt.disable_fog = true
	_dirt.render_priority = -2
	return _dirt
