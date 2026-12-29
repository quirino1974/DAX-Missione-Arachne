class_name Layout
extends RefCounted
## Tracciato del livello 1: galleria A (dall'ingresso al pozzo), pozzo con ascensore, galleria B (dal fondo del pozzo al convoglio).
## Usato sia dallo strumento di bake sia dal gioco (per piazzare oggetti sulle stesse coordinate).

const SHAFT_R := 4.6
const SHAFT_DEPTH := 22.0
const POKE := 0.5

static func tube_a() -> Tube:
	var t := Tube.new()
	t.name = "A"
	t.seed_ = 1
	t.s0 = -3.0
	t.s1 = 212.0
	t.origin = Vector3.ZERO
	t.yaw0 = 0.0
	t.yaw_keys = [[0, 0], [28, 12], [52, -28], [76, -20], [96, -20], [112, -20], [135, 8], [160, 32], [190, 32], [212, 32]]
	# discesa: ingresso dolce, slargo piatto, tratto ripido, rampa di scale, pianerottolo, tratto lungo, sala del generatore, piano finale
	t.pitch_keys = [[-3, -2], [24, -3], [34, 0], [46, 0], [52, -5], [62, -9], [78, -12], [86, -24], [108, -24], [112, 0], [124, 0], [130, -7], [150, -8], [158, 0], [190, 0], [196, -2], [204, 0], [212, 0]]
	t.h_keys = [[-3, 2.7], [24, 2.7], [29, 4.2], [43, 4.2], [48, 2.8], [84, 2.8], [88, 2.9], [106, 2.9], [110, 3.8], [122, 3.8], [127, 2.8], [154, 2.8], [159, 4.8], [182, 4.8], [188, 3.0], [212, 3.0]]
	t.wl_keys = [[-3, 1.8], [24, 1.8], [29, 3.0], [32, 3.0], [34, 5.0], [41, 5.0], [43, 3.0], [46, 3.0], [50, 1.7], [86, 1.6], [90, 1.6], [106, 1.7], [110, 3.0], [122, 3.0], [127, 1.8], [154, 1.8], [159, 3.4], [182, 3.4], [188, 2.0], [200, 1.5], [212, 1.4]]
	t.wr_keys = [[-3, 1.8], [24, 1.8], [29, 3.2], [46, 3.2], [50, 1.7], [86, 1.6], [90, 1.6], [106, 1.7], [110, 3.0], [112, 3.0], [114, 5.2], [119, 5.2], [121, 3.0], [127, 1.8], [154, 1.8], [159, 5.8], [182, 5.8], [188, 2.0], [200, 1.5], [212, 1.4]]
	t.lime_keys = [[-3, -0.25], [20, -0.2], [30, 0.35], [45, 0.3], [60, -0.25], [90, -0.15], [110, 0.3], [125, 0.2], [140, -0.3], [160, 0.25], [185, 0.1], [212, -0.2]]
	t.setup()
	return t

static func shaft_info(a: Tube) -> Dictionary:
	var fa := a.frame_at(a.s1)
	var f := Vector3(-fa.basis.z.x, 0, -fa.basis.z.z).normalized()
	var r := Vector3(fa.basis.x.x, 0, fa.basis.x.z).normalized()
	var ytop := fa.origin.y - Tube.FD
	var c := Vector3(fa.origin.x, 0, fa.origin.z) + f * (SHAFT_R - POKE)
	return {"center": c, "fwd": f, "right": r, "ytop": ytop, "ybot": ytop - SHAFT_DEPTH, "frame_a": fa}

static func tube_b(a: Tube) -> Tube:
	var sh := shaft_info(a)
	var d: Vector3 = sh["right"]
	var t := Tube.new()
	t.name = "B"
	t.seed_ = 2
	t.s0 = 0.0
	t.s1 = 174.0
	var c: Vector3 = sh["center"]
	t.origin = Vector3(c.x + d.x * (SHAFT_R - POKE), sh["ybot"] + Tube.FD, c.z + d.z * (SHAFT_R - POKE))
	t.yaw0 = atan2(d.x, -d.z)
	t.yaw_keys = [[0, 0], [20, -18], [45, 10], [70, 25], [95, 5], [124, 0], [170, 0], [174, 0]]
	t.pitch_keys = [[0, 0], [12, -3], [40, -6], [56, 0], [72, 0], [82, -5], [100, -4], [110, 0], [170, 0], [174, 0]]
	# sala del convoglio (s 106-150): larga 13 m e alta 6.5 m; poi cunicolo verso le rovine (s 153-170)
	t.h_keys = [[0, 3.0], [8, 2.8], [52, 2.8], [58, 4.4], [72, 4.4], [78, 2.8], [100, 2.8], [108, 6.6], [148, 6.6], [154, 3.4], [170, 3.4], [174, 3.4]]
	t.wl_keys = [[0, 2.0], [10, 1.8], [52, 1.8], [58, 3.4], [72, 3.4], [78, 1.8], [100, 1.9], [108, 6.5], [148, 6.5], [154, 2.2], [170, 2.2], [174, 2.2]]
	t.wr_keys = [[0, 2.0], [10, 1.8], [30, 1.8], [34, 4.2], [40, 4.2], [43, 1.8], [52, 1.8], [58, 3.4], [72, 3.4], [78, 1.8], [100, 1.9], [108, 6.5], [148, 6.5], [154, 2.2], [170, 2.2], [174, 2.2]]
	t.lime_keys = [[0, 0.1], [30, 0.3], [60, -0.1], [90, 0.2], [124, 0.0], [160, 0.4]]
	t.setup()
	return t

## Pozzo verticale: pareti + fondo, con le aperture verso le due gallerie.
static func build_shaft(a: Tube, b: Tube) -> ArrayMesh:
	var sh := shaft_info(a)
	var c: Vector3 = sh["center"]
	var ytop: float = sh["ytop"]
	var ybot: float = sh["ybot"]
	var ytot := ytop + 5.0
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 0.5
	var noise2 := FastNoiseLite.new()
	noise2.seed = 78
	noise2.frequency = 0.07
	var na := 56
	var ny := int((ytot - ybot) / 0.5)
	var fa: Transform3D = sh["frame_a"]
	var inv_a := fa.affine_inverse()
	var fb := b.frame_at(b.s0)
	var inv_b := fb.affine_inverse()
	var ha := a.hh(a.s1)
	var hb := b.hh(b.s0)
	var wa := maxf(a.wl(a.s1), a.wr(a.s1))
	var wb := maxf(b.wl(b.s0), b.wr(b.s0))
	var P: Array = []
	var Cc: Array = []
	for j in ny + 1:
		var y := ybot + j * 0.5
		var row := PackedVector3Array()
		var crow := PackedColorArray()
		for k in na + 1:
			var th := TAU * (k % na) / na
			var r := SHAFT_R + 0.5 * noise.get_noise_3d(cos(th) * 4.0, y * 0.9, sin(th) * 4.0) + 0.3 * noise2.get_noise_2d(th * 3.0, y)
			if y > ytop + 3.2:
				var tt := clampf((y - (ytop + 3.2)) / 1.8, 0.0, 1.0)
				r *= cos(tt * PI * 0.5) * 0.95 + 0.05
			var p := c + Vector3(cos(th) * r, 0, sin(th) * r)
			p.y = y
			row.append(p)
			var lime := clampf(0.5 + noise2.get_noise_3d(p.x * 8.0, y * 2.0, p.z * 8.0) * 1.5, 0.0, 1.0)
			var ao := 0.75 + 0.25 * noise.get_noise_3d(p.x, y, p.z)
			crow.append(Color(ao, lime, 0.0))
		P.append(row)
		Cc.append(crow)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vi := 0
	for j in ny + 1:
		for k in na + 1:
			var nn: Vector3 = Vector3(c.x - P[j][k].x, 0, c.z - P[j][k].z).normalized()
			st.set_normal(nn)
			st.set_uv(Vector2(TAU * k / na * SHAFT_R, P[j][k].y))
			st.set_color(Cc[j][k])
			st.add_vertex(P[j][k])
	for j in ny:
		for k in na:
			var mid: Vector3 = (P[j][k] + P[j][k + 1] + P[j + 1][k] + P[j + 1][k + 1]) * 0.25
			var la := inv_a * mid
			var lb := inv_b * mid
			if absf(la.x) < wa + 0.3 and la.y > -0.8 and la.y < ha + 0.3 and absf(la.z) < 3.0:
				continue
			if absf(lb.x) < wb + 0.3 and lb.y > -0.8 and lb.y < hb + 0.3 and absf(lb.z) < 3.0:
				continue
			var a0 := j * (na + 1) + k
			var a1 := a0 + 1
			var a2 := a0 + na + 1
			var a3 := a2 + 1
			# fronte verso l'interno (orario visto dall'interno)
			for t in [[a0, a1, a3], [a0, a3, a2]]:
				var va: Vector3 = st_pos(P, t[0], na)
				var vb: Vector3 = st_pos(P, t[1], na)
				var vc: Vector3 = st_pos(P, t[2], na)
				var toward := Vector3(c.x - va.x, 0, c.z - va.z)
				if (vb - va).cross(vc - va).dot(toward) > 0.0:
					st.add_index(t[0])
					st.add_index(t[2])
					st.add_index(t[1])
				else:
					st.add_index(t[0])
					st.add_index(t[1])
					st.add_index(t[2])
	st.generate_tangents()
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	# fondo
	var sf := SurfaceTool.new()
	sf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 6
	var vcount := 0
	sf.set_normal(Vector3.UP)
	sf.set_uv(Vector2(c.x, c.z))
	sf.set_color(Color(1, 0.4, 0.5))
	sf.add_vertex(Vector3(c.x, ybot, c.z))
	vcount += 1
	for ri in range(1, rings + 1):
		for k in na:
			var th := TAU * k / na
			var rr := SHAFT_R * 0.97 * ri / rings
			var yb := 0.07 * noise.get_noise_2d(c.x + cos(th) * rr * 1.5, c.z + sin(th) * rr * 1.5) * smoothstep(1.2, 3.0, rr)
			var p := Vector3(c.x + cos(th) * rr, ybot + yb, c.z + sin(th) * rr)
			sf.set_normal(Vector3.UP)
			sf.set_uv(Vector2(p.x, p.z))
			var gx := noise.get_noise_2d(p.x * 0.8, p.z * 0.8)
			sf.set_color(Color(lerpf(1.0, 0.55, smoothstep(0.6, 1.0, float(ri) / rings)), clampf(0.5 + gx * 1.8, 0, 1), smoothstep(0.1, 0.4, noise2.get_noise_2d(p.x * 6.0, p.z * 6.0))))
			sf.add_vertex(p)
			vcount += 1
	for k in na:
		var k2 := (k + 1) % na
		sf.add_index(0)
		sf.add_index(1 + k)
		sf.add_index(1 + k2)
	for ri in range(1, rings):
		for k in na:
			var k2 := (k + 1) % na
			var i0 := 1 + (ri - 1) * na
			var i1 := 1 + ri * na
			sf.add_index(i0 + k)
			sf.add_index(i1 + k2)
			sf.add_index(i0 + k2)
			sf.add_index(i0 + k)
			sf.add_index(i1 + k)
			sf.add_index(i1 + k2)
	sf.generate_tangents()
	sf.commit(mesh)
	return mesh

static func st_pos(P: Array, idx: int, na: int) -> Vector3:
	var j := idx / (na + 1)
	var k := idx % (na + 1)
	return P[j][k]
