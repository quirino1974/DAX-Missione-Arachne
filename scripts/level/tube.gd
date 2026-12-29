class_name Tube
extends RefCounted
## Galleria generata come "sweep": una sezione ad arco (larghezze sinistra/destra e altezza variabili)
## trascinata lungo un percorso con curve e pendenze, con la roccia spostata da rumore.
## La mesh si costruisce una volta sola (tools/bake_level.gd) e viene salvata in assets/level/.

const RING_N := 56
const DS := 0.5
const FD := 0.15          # profondita' della "conca" del pavimento
const AMP := 0.34         # spostamento massimo della roccia
const CH := 24            # anelli per blocco (chunk)

var name := "tube"
var origin := Vector3.ZERO
var yaw0 := 0.0
var s0 := -2.0
var s1 := 100.0
var yaw_keys: Array = [[0.0, 0.0]]       # [[s, angolo in gradi]]
var pitch_keys: Array = [[0.0, 0.0]]     # [[s, pendenza in gradi, negativo = discesa]]
var wl_keys: Array = [[0.0, 1.8]]
var wr_keys: Array = [[0.0, 1.8]]
var h_keys: Array = [[0.0, 2.7]]
var lime_keys: Array = [[0.0, 0.0]]      # tendenza al calcare chiaro (-0.5..0.5)
var seed_ := 1

var pos := PackedVector3Array()
var yaw := PackedFloat32Array()
var pitch := PackedFloat32Array()
var noise := FastNoiseLite.new()
var noise2 := FastNoiseLite.new()
var noise3 := FastNoiseLite.new()

func setup() -> void:
	noise.seed = 11 + seed_
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.45
	noise2.seed = 23 + seed_
	noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise2.frequency = 1.6
	noise3.seed = 37 + seed_
	noise3.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise3.frequency = 0.08
	var n := int((s1 - s0) / DS) + 2
	var p := origin
	pos.resize(n)
	yaw.resize(n)
	pitch.resize(n)
	for i in n:
		var s := s0 + i * DS
		var y := yaw0 + deg_to_rad(interp(yaw_keys, s))
		var pi := deg_to_rad(interp(pitch_keys, s))
		pos[i] = p
		yaw[i] = y
		pitch[i] = pi
		p += fwd_of(y, pi) * DS

static func interp(keys: Array, s: float) -> float:
	if s <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if s <= keys[i][0]:
			var a: Array = keys[i - 1]
			var b: Array = keys[i]
			var t: float = (s - a[0]) / (b[0] - a[0])
			t = t * t * (3.0 - 2.0 * t)
			return lerpf(a[1], b[1], t)
	return keys[keys.size() - 1][1]

static func fwd_of(y: float, p: float) -> Vector3:
	return Vector3(sin(y) * cos(p), sin(p), -cos(y) * cos(p))

static func basis_of(y: float, p: float) -> Basis:
	var f := fwd_of(y, p)
	var r := Vector3(cos(y), 0, sin(y))
	var z := -f
	var u := z.cross(r).normalized()
	return Basis(r, u, z)

func frame_at(s: float) -> Transform3D:
	var f := clampf((s - s0) / DS, 0.0, float(pos.size() - 1) - 0.001)
	var i := int(f)
	var k := f - i
	var p := pos[i].lerp(pos[i + 1], k)
	return Transform3D(basis_of(lerpf(yaw[i], yaw[i + 1], k), lerpf(pitch[i], pitch[i + 1], k)), p)

func wl(s: float) -> float:
	return interp(wl_keys, s) + 0.15 * sin(s * 0.21)

func wr(s: float) -> float:
	return interp(wr_keys, s) + 0.15 * sin(s * 0.23 + 1.0)

func hh(s: float) -> float:
	return interp(h_keys, s) + 0.2 * sin(s * 0.17)

func bump(s: float, x: float) -> float:
	return noise2.get_noise_2d(s * 1.1, x * 1.7) * 0.07 * smoothstep(0.8, 1.6, absf(x))

## quota locale del pavimento a distanza laterale x dal centro (stessa formula usata per la mesh)
func floor_y(x: float, s: float) -> float:
	var w := wr(s) if x >= 0.0 else wl(s)
	var u := pow(minf(absf(x) / w, 0.999), 1.0 / 0.7)
	return -FD * sqrt(1.0 - u * u) + bump(s, x)

func floor_point(s: float, x: float, dy := 0.0) -> Vector3:
	return frame_at(s) * Vector3(x, floor_y(x, s) + dy, 0)

func _profile(k: int, wlv: float, wrv: float, h: float) -> Vector2:
	var a := float(k) / RING_N * TAU
	var c := sin(a)
	var sn := -cos(a)
	var w := wrv if c >= 0.0 else wlv
	var x := w * signf(c) * pow(absf(c), 0.7)
	var y := h * pow(sn, 0.8) if sn >= 0.0 else FD * sn
	return Vector2(x, y)

func is_floor_k(k: int) -> bool:
	return k < RING_N / 4 or k >= RING_N * 3 / 4

## Costruisce tutti i blocchi: ritorna [{mesh, shape, aabb}]. Superficie 0 = pareti, 1 = pavimento.
func build_chunks(step := 1) -> Array:
	var rings := pos.size() - 1
	var P: Array = []
	var CW: Array = []
	var CF: Array = []
	var UW: Array = []
	var UF: Array = []
	for i in rings:
		var s := s0 + i * DS
		var wlv := wl(s)
		var wrv := wr(s)
		var h := hh(s)
		var xf := frame_at(s)
		var lime_bias := interp(lime_keys, s)
		var rp := PackedVector3Array()
		var rcw := PackedColorArray()
		var rcf := PackedColorArray()
		var ruw := PackedVector2Array()
		var ruf := PackedVector2Array()
		var arc := 0.0
		var prev := Vector2.ZERO
		for k in RING_N + 1:
			var kk := k % RING_N
			var pr := _profile(kk, wlv, wrv, h)
			var wp := xf * Vector3(pr.x, pr.y, 0)
			var f := smoothstep(0.05, 0.9, pr.y)
			var wside := wrv if pr.x >= 0.0 else wlv
			var dir := Vector2(pr.x / wside, pr.y / h - 0.4).normalized()
			var n1 := noise.get_noise_3d(wp.x, wp.y, wp.z)
			var n2 := noise2.get_noise_3d(wp.x, wp.y, wp.z)
			var d := f * (AMP * (n1 * 0.5 + 0.5) + 0.06 * (n2 * 0.5 + 0.5))
			d += f * 0.18 * maxf(0.0, noise.get_noise_3d(wp.x * 0.4 + 9.0, wp.y * 0.4, wp.z * 0.4))
			# i muri alti hanno blocchi piu' grossi e le nicchie larghe sono piu' irregolari
			d += f * 0.22 * maxf(0.0, noise3.get_noise_3d(wp.x * 3.0, wp.y * 3.0, wp.z * 3.0))
			pr += dir * d
			if is_floor_k(kk):
				pr.y += bump(s, pr.x)
			if k > 0:
				arc += pr.distance_to(prev)
			prev = pr
			rp.append(xf * Vector3(pr.x, pr.y, 0))
			var t := clampf(d / (AMP * 0.9), 0.0, 1.0)
			var ao := lerpf(1.0, 0.42, pow(t, 1.1)) * (0.88 + 0.12 * n2)
			# calcare chiaro: zone dove il rumore a bassa frequenza e' alto
			var ln := noise3.get_noise_3d(wp.x + 50.0, wp.y * 2.0, wp.z + 50.0)
			var lime := clampf(0.5 + ln * 1.6 + lime_bias, 0.0, 1.0)
			var tone := 0.9 + 0.2 * noise3.get_noise_3d(wp.x * 2.0, wp.y * 2.0, wp.z * 2.0 + 20.0)
			var wet_w := smoothstep(0.5, 0.0, pr.y) * 0.4
			rcw.append(Color(ao * tone, lime, wet_w))
			ruw.append(Vector2(arc, s))
			# pavimento: ghiaia dove il rumore e' alto, bagnato nelle conche
			var gx := noise.get_noise_2d(s * 0.7, pr.x * 0.9 + 30.0)
			var gravel := clampf(0.5 + gx * 1.8, 0.0, 1.0)
			var wetn := noise3.get_noise_2d(s * 3.0, pr.x * 3.0 + 70.0)
			var wet_f := smoothstep(0.18, 0.42, wetn + (0.12 if absf(pr.x) < 1.0 else 0.0))
			var edge := smoothstep(0.55, 1.0, absf(pr.x) / wside)
			rcf.append(Color(lerpf(1.0, 0.6, edge) * tone, gravel, wet_f))
			ruf.append(Vector2(pr.x, s))
		P.append(rp)
		CW.append(rcw)
		CF.append(rcf)
		UW.append(ruw)
		UF.append(ruf)
	# normali dalla griglia (continue tra i blocchi), orientate verso l'interno
	var N: Array = []
	for i in rings:
		var rn := PackedVector3Array()
		var ctr: Vector3 = frame_at(s0 + i * DS) * Vector3(0, 1.0, 0)
		for k in RING_N + 1:
			var ka: int = (k + 1) % RING_N
			var kb: int = (k + RING_N - 1) % RING_N
			var tk: Vector3 = P[i][ka] - P[i][kb]
			var ts: Vector3 = P[mini(i + 1, rings - 1)][k] - P[maxi(i - 1, 0)][k]
			var nn := tk.cross(ts).normalized()
			if nn.dot(ctr - P[i][k]) < 0.0:
				nn = -nn
			rn.append(nn)
		N.append(rn)
	var out: Array = []
	var i0 := 0
	while i0 < rings - 1:
		var i1 := mini(i0 + CH, rings - 1)
		var mesh := ArrayMesh.new()
		for floor_pass in [false, true]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var idx := {}
			var vcount := 0
			for i in range(i0, i1, step):
				var ni := mini(i + step, i1)
				for k in range(0, RING_N, step):
					if is_floor_k(k) != floor_pass:
						continue
					var q := [[i, k], [i, k + step], [ni, k + step], [ni, k]]
					var ids := []
					for e in q:
						var key: int = e[0] * 1000 + e[1]
						if not idx.has(key):
							idx[key] = vcount
							vcount += 1
							var ii: int = e[0]
							var kk: int = e[1]
							st.set_normal(N[ii][kk])
							st.set_uv((UF if floor_pass else UW)[ii][kk])
							st.set_color((CF if floor_pass else CW)[ii][kk])
							st.add_vertex(P[ii][kk])
						ids.append(idx[key])
					for tri in [[0, 1, 2], [0, 2, 3]]:
						var va: Vector3 = P[q[tri[0]][0]][q[tri[0]][1]]
						var vb: Vector3 = P[q[tri[1]][0]][q[tri[1]][1]]
						var vc: Vector3 = P[q[tri[2]][0]][q[tri[2]][1]]
						var nrm: Vector3 = N[q[tri[0]][0]][q[tri[0]][1]]
						var order: Array = tri
						if (vb - va).cross(vc - va).dot(nrm) > 0.0:
							order = [tri[0], tri[2], tri[1]]
						for o in order:
							st.add_index(ids[o])
			st.generate_tangents()
			st.commit(mesh)
		out.append({"mesh": mesh, "shape": mesh.create_trimesh_shape() if step == 1 else null, "index": out.size()})
		i0 = i1
	return out

## Tappo chiuso (nero): fine=true all'ultimo anello, false al primo.
func build_cap(at_end: bool) -> ArrayMesh:
	var s := s1 if at_end else s0
	var xf := frame_at(s)
	var wlv := wl(s)
	var wrv := wr(s)
	var h := hh(s)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ctr := xf * Vector3(0, h * 0.4, 0)
	var view_dir := xf.basis.z if at_end else -xf.basis.z   # verso chi guarda dall'interno
	for k in RING_N:
		var a := xf * Vector3(_profile(k, wlv, wrv, h).x, _profile(k, wlv, wrv, h).y, 0)
		var b := xf * Vector3(_profile(k + 1, wlv, wrv, h).x, _profile(k + 1, wlv, wrv, h).y, 0)
		a += (a - ctr).normalized() * 0.6
		b += (b - ctr).normalized() * 0.6
		var tri := [ctr, a, b]
		if (a - ctr).cross(b - ctr).dot(view_dir) > 0.0:
			tri = [ctr, b, a]
		for v in tri:
			st.set_normal(-view_dir)
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)
	st.generate_tangents()
	return st.commit()
