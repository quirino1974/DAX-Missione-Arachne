class_name MB
extends RefCounted
## Costruttore di solidi con UV in metri (la venatura corre lungo il lato lungo), normali e tangenti corrette.

var st := SurfaceTool.new()
var rng := RandomNumberGenerator.new()

func _init(seed_ := 1) -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = seed_

func box(xf: Transform3D, size: Vector3, col := Color.WHITE) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.BACK],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]
	var off := Vector2(rng.randf(), rng.randf())
	for f in faces:
		var n: Vector3 = f[0]
		var a: Vector3 = f[1]
		var b: Vector3 = f[2]
		var da := absf(size.dot(a))
		var db := absf(size.dot(b))
		if da > db:
			var t := a
			a = b
			b = t
			var td := da
			da = db
			db = td
		# ora: da <= db, quindi la V (db) corre lungo il lato lungo = direzione della venatura
		var cn := n * absf(size.dot(n)) * 0.5
		var ha := a * da * 0.5
		var hb := b * db * 0.5
		var ps := [cn - ha - hb, cn + ha - hb, cn + ha + hb, cn - ha + hb]
		var us := [Vector2(0, 0), Vector2(da, 0), Vector2(da, db), Vector2(0, db)]
		var wn: Vector3 = (xf.basis * n).normalized()
		var wp: Array = []
		for j in 4:
			wp.append(xf * ps[j])
		_quad(wp, [us[0] + off, us[1] + off, us[2] + off, us[3] + off], wn, col)

func _quad(p: Array, uv: Array, wn: Vector3, col: Color) -> void:
	for t in [[0, 1, 2], [0, 2, 3]]:
		var n: Vector3 = (p[t[1]] - p[t[0]]).cross(p[t[2]] - p[t[0]])
		var order: Array = t
		if n.dot(wn) > 0.0:
			order = [t[0], t[2], t[1]]
		for j in order:
			st.set_color(col)
			st.set_normal(wn)
			st.set_uv(uv[j])
			st.add_vertex(p[j])

## asse lungo da a a b (trave)
func beam(a: Vector3, b: Vector3, thick_x: float, thick_y: float, up_hint := Vector3.UP, col := Color.WHITE) -> void:
	var z := (b - a).normalized()
	var x := up_hint.cross(z)
	if x.length() < 0.01:
		x = Vector3.RIGHT.cross(z)
	x = x.normalized()
	var y := z.cross(x)
	box(Transform3D(Basis(x, y, z), (a + b) * 0.5), Vector3(thick_x, thick_y, a.distance_to(b)), col)

## tronco/trave grezza per i supporti delle gallerie: sezione ottagonale smussata, leggermente rastremata e imbarcata, spigoli irregolari,
## testate col taglio della sega, colore piu' scuro e verdastro (umido) verso il piede (damp 0..1). Sostituisce le travi a parallelepipedo.
func log_beam(a: Vector3, b: Vector3, thick_x: float, thick_y: float, up_hint := Vector3.UP, col := Color.WHITE, damp := 0.5) -> void:
	var z := (b - a).normalized()
	var x := up_hint.cross(z)
	if x.length() < 0.01:
		x = Vector3.RIGHT.cross(z)
	x = x.normalized()
	var y := z.cross(x)
	var len := a.distance_to(b)
	var nr := 4
	var ns := 8
	var rings: Array = []
	var bow := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0.0).normalized() * rng.randf_range(0.0, 0.025) * minf(len, 3.0)
	var taper := rng.randf_range(0.82, 1.0)       # il lato in alto e' piu' sottile
	var twist := rng.randf_range(-0.12, 0.12)
	for r in nr + 1:
		var t := float(r) / float(nr)
		var k := lerpf(1.0, taper, t)
		var centre := a.lerp(b, t) + (x * bow.x + y * bow.y) * sin(t * PI)
		var ring: Array = []
		for sI in ns:
			var ang := TAU * float(sI) / float(ns) + PI / float(ns) + twist * t
			var cx := cos(ang)
			var cy := sin(ang)
			# sezione ottagonale: i vertici stanno su un'ellisse "quadrata" (potenza 4) per avere facce piane con spigoli smussati
			var sq := pow(pow(absf(cx), 4.0) + pow(absf(cy), 4.0), 0.25)
			var jit := 1.0 + rng.randf_range(-0.06, 0.06)
			if r == 0 or r == nr:
				jit *= 1.0 + rng.randf_range(-0.04, 0.0)
			var px := cx / sq * thick_x * 0.5 * k * jit
			var py := cy / sq * thick_y * 0.5 * k * jit
			ring.append(centre + x * px + y * py)
		rings.append(ring)
	for r in nr:
		var t0 := float(r) / float(nr)
		var t1 := float(r + 1) / float(nr)
		var c0 := col * Color(1, 1, 1, 1)
		var d0 := lerpf(1.0 - damp * 0.3, 1.0, t0)
		var d1 := lerpf(1.0 - damp * 0.3, 1.0, t1)
		for sI in ns:
			var sn := (sI + 1) % ns
			var p := [rings[r][sI], rings[r][sn], rings[r + 1][sn], rings[r + 1][sI]]
			var wn: Vector3 = ((p[1] - p[0]).cross(p[3] - p[0])).normalized()
			if wn.dot((p[0] + p[2]) * 0.5 - (a.lerp(b, (t0 + t1) * 0.5))) < 0.0:
				wn = -wn
			var du := 0.2 + float(sI) * 0.13
			var uv0 := Vector2(du, t0 * len)
			var uv1 := Vector2(du + 0.18, t0 * len)
			var uv2 := Vector2(du + 0.18, t1 * len)
			var uv3 := Vector2(du, t1 * len)
			var damp_c0 := Color(c0.r * d0, c0.g * d0 * 1.03, c0.b * d0 * 0.9)
			var damp_c1 := Color(c0.r * d1, c0.g * d1 * 1.03, c0.b * d1 * 0.9)
			var ids := [0, 1, 2, 0, 2, 3]
			var cols := [damp_c0, damp_c0, damp_c1, damp_c1]
			var uvs := [uv0, uv1, uv2, uv3]
			var tri_order := ids
			if (p[1] - p[0]).cross(p[2] - p[0]).dot(wn) > 0.0:
				tri_order = [0, 2, 1, 0, 3, 2]
			for j in tri_order:
				st.set_color(cols[j])
				st.set_normal(wn)
				st.set_uv(uvs[j])
				st.add_vertex(p[j])
	# testate (taglio): due ventagli di triangoli
	for end in [0, nr]:
		var ctr := a if end == 0 else b
		var wn2 := -z if end == 0 else z
		for sI in ns:
			var sn := (sI + 1) % ns
			var p2 := [ctr, rings[end][sI], rings[end][sn]]
			var order := [0, 1, 2]
			if (p2[1] - p2[0]).cross(p2[2] - p2[0]).dot(wn2) > 0.0:
				order = [0, 2, 1]
			for j in order:
				st.set_color(col * Color(0.8, 0.75, 0.7))
				st.set_normal(wn2)
				st.set_uv(Vector2(p2[j].x * 0.5, p2[j].z * 0.5) + Vector2(3.0, 3.0))
				st.add_vertex(p2[j])

## lamiera ondulata: striscia lungo xf.x, altezza lungo xf.y, onde in z
func corrugated(xf: Transform3D, width: float, height: float, amp: float, lam: float) -> void:
	var nx := int(width / lam * 5.0)
	for i in nx:
		var x0 := -width * 0.5 + width * float(i) / nx
		var x1 := -width * 0.5 + width * float(i + 1) / nx
		var z0 := amp * sin(x0 / lam * TAU)
		var z1 := amp * sin(x1 / lam * TAU)
		var p := [xf * Vector3(x0, 0, z0), xf * Vector3(x1, 0, z1), xf * Vector3(x1, height, z1), xf * Vector3(x0, height, z0)]
		var wn: Vector3 = (xf.basis * Vector3(0, 0, 1)).normalized()
		var u0 := x0 + width * 0.5
		var u1 := x1 + width * 0.5
		_quad(p, [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, height), Vector2(u0, height)], wn, Color.WHITE)

func cylinder(xf: Transform3D, radius: float, height: float, segs := 12, col := Color.WHITE) -> void:
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var p := [xf * Vector3(cos(a0) * radius, -height * 0.5, sin(a0) * radius), xf * Vector3(cos(a1) * radius, -height * 0.5, sin(a1) * radius),
			xf * Vector3(cos(a1) * radius, height * 0.5, sin(a1) * radius), xf * Vector3(cos(a0) * radius, height * 0.5, sin(a0) * radius)]
		var nm := (xf.basis * Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))).normalized()
		_quad(p, [Vector2(a0 * radius, 0), Vector2(a1 * radius, 0), Vector2(a1 * radius, height), Vector2(a0 * radius, height)], nm, col)
	# coperchi
	for sgn in [-1.0, 1.0]:
		for i in segs:
			var a0 := TAU * i / segs
			var a1 := TAU * (i + 1) / segs
			var c := xf * Vector3(0, sgn * height * 0.5, 0)
			var p := [c, xf * Vector3(cos(a0) * radius, sgn * height * 0.5, sin(a0) * radius), xf * Vector3(cos(a1) * radius, sgn * height * 0.5, sin(a1) * radius)]
			var wn: Vector3 = (xf.basis * Vector3(0, sgn, 0)).normalized()
			for t in [[0, 1, 2]]:
				var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
				var order: Array = [0, 1, 2]
				if n.dot(wn) > 0.0:
					order = [0, 2, 1]
				for j in order:
					st.set_color(col)
					st.set_normal(wn)
					st.set_uv(Vector2(p[j].x, p[j].z))
					st.add_vertex(p[j])

func commit(mat: Material) -> ArrayMesh:
	st.generate_tangents()
	st.set_material(mat)
	return st.commit()

static func instance(mesh: Mesh, name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if name != "":
		mi.name = name
	return mi

## ellissoide irregolare (chioma, cespuglio, masso): raggi per asse, rumore opzionale sulle coordinate
func blob(xf: Transform3D, radii: Vector3, segs := 8, rings := 5, jitter := 0.0, col := Color.WHITE, facet := false) -> void:
	var fn_noise := FastNoiseLite.new()
	fn_noise.seed = rng.randi()
	fn_noise.frequency = 1.6
	if facet:
		segs = maxi(segs, 11)
		rings = maxi(rings, 7)
	# massa arrotondata: spostamento morbido (armoniche con fasi casuali) piu' un filo di rumore; normali lisce dal gradiente dell'ellissoide
	var ph := Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
	var segs2: int = maxi(segs, 10) if jitter > 0.0 else segs
	var rings2: int = maxi(rings, 7) if jitter > 0.0 else rings
	var pts := []
	var nrm := []
	for r in range(rings2 + 1):
		var phi := PI * r / rings2
		var row := []
		var nrow := []
		for k in range(segs2):
			var th := TAU * k / segs2
			var u := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			var wob := 0.55 * sin(u.x * 2.3 + ph.x) * cos(u.y * 1.9 + ph.y) + 0.45 * sin(u.z * 2.7 + u.x * 1.3 + ph.z)
			var j := 1.0 + wob * jitter * 0.9 + (rng.randf() - 0.5) * jitter * 0.25
			if facet:
				# roccia: rumore a media frequenza, spigoli netti (piani di frattura) e base piatta
				j *= 1.0 + fn_noise.get_noise_3dv(u * 2.2) * 0.55
				var q := roundf(j * 7.0) / 7.0
				j = lerpf(j, q, 0.55)
			var lp := Vector3(u.x * radii.x, u.y * radii.y, u.z * radii.z) * j
			row.append(xf * lp)
			nrow.append((xf.basis * Vector3(u.x / radii.x, u.y / radii.y, u.z / radii.z)).normalized())
		pts.append(row)
		nrm.append(nrow)
	for r in range(rings2):
		for k in range(segs2):
			var k2 := (k + 1) % segs2
			var idx := [[r, k], [r, k2], [r + 1, k2], [r + 1, k]]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var v0: Vector3 = pts[idx[tri[0]][0]][idx[tri[0]][1]]
				var v1: Vector3 = pts[idx[tri[1]][0]][idx[tri[1]][1]]
				var v2: Vector3 = pts[idx[tri[2]][0]][idx[tri[2]][1]]
				var fn := (v1 - v0).cross(v2 - v0)
				if fn.length() < 0.00001:
					continue
				var order: Array = tri
				if fn.dot(((v0 + v1 + v2) / 3.0) - xf.origin) > 0.0:
					order = [tri[0], tri[2], tri[1]]
				var flat_n := fn.normalized()
				if flat_n.dot(((v0 + v1 + v2) / 3.0) - xf.origin) < 0.0:
					flat_n = -flat_n
				for t in order:
					var v: Vector3 = pts[idx[t][0]][idx[t][1]]
					st.set_color(col)
					st.set_normal(flat_n if facet else nrm[idx[t][0]][idx[t][1]])
					st.set_uv(Vector2(v.x, v.z) * 0.5)
					st.add_vertex(v)
