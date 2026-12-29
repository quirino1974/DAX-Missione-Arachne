class_name Geo
extends RefCounted
## Generatore di solidi smussati e di rotazione per dare dettaglio ai modelli in codice: scatole con spigoli raccordati,
## solidi di rivoluzione (canne, ruote, serbatoi, tubi), lastre con piega. Restituisce ArrayMesh con normali lisce e UV in metri.

## scatola con raggio di raccordo r sugli spigoli, n suddivisioni per faccia
static func rbox(size: Vector3, r: float, n := 4) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	r = minf(r, minf(h.x, minf(h.y, h.z)) - 0.0005)
	var inner := h - Vector3(r, r, r)
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f in faces:
		var nrm: Vector3 = f[0]
		var a: Vector3 = f[1]
		var b: Vector3 = f[2]
		for i in n:
			for j in n:
				var quad := []
				for c in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					var u := (float(i + c[0]) / n) * 2.0 - 1.0
					var v := (float(j + c[1]) / n) * 2.0 - 1.0
					var p := nrm * h + a * (v * h) + b * (u * h)
					# fissa la componente lungo la normale, poi "arrotonda" proiettando sul guscio interno
					var cl := Vector3(clampf(p.x, -inner.x, inner.x), clampf(p.y, -inner.y, inner.y), clampf(p.z, -inner.z, inner.z))
					var d := p - cl
					var dn := d.normalized() if d.length() > 0.0001 else nrm
					quad.append([cl + dn * r, dn, Vector2(p.dot(b.abs()) , p.dot(a.abs()))])
				for t in [[0, 1, 2], [0, 2, 3]]:
					var q0: Array = quad[t[0]]
					var q1: Array = quad[t[1]]
					var q2: Array = quad[t[2]]
					var order: Array = t
					if ((q1[0] - q0[0]).cross(q2[0] - q0[0])).dot(nrm) < 0.0:
						order = [t[0], t[2], t[1]]
					for k in order:
						var qq: Array = quad[k]
						st.set_normal(qq[1])
						st.set_uv(qq[2])
						st.add_vertex(qq[0])
	st.generate_tangents()
	return st.commit()

## solido di rivoluzione attorno a Y: profilo = lista di Vector2(raggio, y) dal basso in alto; segs lati
static func lathe(profile: Array, segs := 16, smooth := true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var np := profile.size()
	for i in range(np - 1):
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[i + 1]
		var t := p1 - p0
		var n2 := Vector2(t.y, -t.x).normalized()   # normale nel piano (raggio, y)
		for k in segs:
			var a0 := TAU * k / segs
			var a1 := TAU * (k + 1) / segs
			var v00 := Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x)
			var v10 := Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x)
			var v01 := Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)
			var v11 := Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x)
			var n0 := Vector3(cos(a0) * n2.x, n2.y, sin(a0) * n2.x)
			var n1 := Vector3(cos(a1) * n2.x, n2.y, sin(a1) * n2.x)
			if not smooth:
				var am := (a0 + a1) * 0.5
				n0 = Vector3(cos(am) * n2.x, n2.y, sin(am) * n2.x)
				n1 = n0
			var u0 := float(k) / segs * TAU * maxf(p0.x, 0.05)
			var u1 := float(k + 1) / segs * TAU * maxf(p0.x, 0.05)
			for tri in [[v00, v01, v11, n0, n0, n1, Vector2(u0, p0.y), Vector2(u0, p1.y), Vector2(u1, p1.y)], [v00, v11, v10, n0, n1, n1, Vector2(u0, p0.y), Vector2(u1, p1.y), Vector2(u1, p0.y)]]:
				var fn: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0])
				var flip: bool = fn.dot(tri[3]) < 0.0
				var idx: Array = [0, 2, 1] if flip else [0, 1, 2]
				for q in idx:
					st.set_normal(tri[3 + q])
					st.set_uv(tri[6 + q])
					st.add_vertex(tri[q])
	st.generate_tangents()
	return st.commit()

## cilindro con smussi (raggio, lunghezza lungo Y, raccordo)
static func rcyl(radius: float, length: float, bevel := 0.01, segs := 20) -> ArrayMesh:
	var b := minf(bevel, radius * 0.5)
	var h := length * 0.5
	return lathe([Vector2(0, -h), Vector2(radius - b, -h), Vector2(radius, -h + b), Vector2(radius, h - b), Vector2(radius - b, h), Vector2(0, h)], segs)

## pneumatico con battistrada a tasselli + cerchio: ritorna due mesh [gomma, cerchio] attorno all'asse X, centrati
static func wheel(radius: float, width: float, rim_ratio := 0.6) -> Array:
	var rb := radius
	var w2 := width * 0.5
	var rim := radius * rim_ratio
	var tyre := lathe([Vector2(rim, -w2), Vector2(rb * 0.9, -w2), Vector2(rb * 0.99, -w2 * 0.8), Vector2(rb, -w2 * 0.5), Vector2(rb, w2 * 0.5), Vector2(rb * 0.99, w2 * 0.8), Vector2(rb * 0.9, w2), Vector2(rim, w2), Vector2(rim, -w2)], 28)
	var rim_m := lathe([Vector2(0.0, -w2 * 0.8), Vector2(rim * 0.9, -w2 * 0.8), Vector2(rim, -w2 * 0.6), Vector2(rim, w2 * 0.6), Vector2(rim * 0.9, w2 * 0.8), Vector2(0.0, w2 * 0.8)], 20)
	var tm := MeshInstance3D.new()
	return [tyre, rim_m]

## fascio di tasselli del battistrada (box piccoli sul battistrada), in una mesh a parte
static func tread(radius: float, width: float, lugs := 24) -> ArrayMesh:
	var mb := MB.new(5)
	for i in lugs:
		var a := TAU * i / lugs
		var p := Vector3(0, sin(a) * radius, cos(a) * radius)
		var bas := Basis(Vector3.RIGHT, -a)
		mb.box(Transform3D(bas, p), Vector3(width * 0.92, 0.035, 0.07))
	return mb.commit(Mats.plain(Color(0.04, 0.04, 0.04), 0.95))
