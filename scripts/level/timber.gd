extends RefCounted
## Sostegni di legno delle gallerie: pezzi modellati in Blender (tools/blender/mine_timbers.py) copiati, orientati e scalati tra due punti.
## Le mesh si uniscono per tratti di 30 m (una chiamata di disegno per tratto, cosi' i tratti fuori vista vengono scartati).

const SRC := "res://assets/models/props/mine_timber.glb"
const CHUNK := 30.0

var rng := RandomNumberGenerator.new()
var chunk := 0
var _parts := {}
var _wood := {}      # tratto -> [vertici, normali, uv, colori, indici]
var _iron := {}

func _init(seed_ := 1) -> void:
	rng.seed = seed_
	var sc := (load(SRC) as PackedScene).instantiate()
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		_parts[String(mi.name)] = (mi as MeshInstance3D).mesh.surface_get_arrays(0)
	sc.free()

func set_position(s: float) -> void:
	chunk = int(s / CHUNK)

## tronco scortecciato da a a b; damp 0..1 = piede scuro e verdastro
func log_beam(a: Vector3, b: Vector3, thick_x: float, thick_y: float, up_hint := Vector3.UP, col := Color.WHITE, damp := 0.5) -> void:
	_between("log_%d" % (rng.randi() % 3), a, b, thick_x, thick_y, up_hint, col, damp)

## trave squadrata con l'ascia
func square_beam(a: Vector3, b: Vector3, thick_x: float, thick_y: float, up_hint := Vector3.UP, col := Color.WHITE, damp := 0.3) -> void:
	_between("sq_%d" % (rng.randi() % 2), a, b, thick_x, thick_y, up_hint, col, damp)

## cuneo: base in a, punta in b
func wedge(a: Vector3, b: Vector3, width: float, depth: float, up_hint := Vector3.UP, col := Color.WHITE) -> void:
	_between("wedge", a, b, width, depth, up_hint, col, 0.0)

## piastra di ferro bullonata: centro, asse laterale, asse verticale, verso della faccia
func strap(pos: Vector3, side: Vector3, up: Vector3, face: Vector3, col := Color.WHITE) -> void:
	_add(_iron, "strap", Basis(side.normalized(), up.normalized(), face.normalized()), pos, Vector3.ONE, col, 0.0)

func _between(part: String, a: Vector3, b: Vector3, tx: float, ty: float, up_hint: Vector3, col: Color, damp: float) -> void:
	var z := (b - a).normalized()
	var x := up_hint.cross(z)
	if x.length() < 0.01:
		x = Vector3.RIGHT.cross(z)
	x = x.normalized()
	var y := z.cross(x)
	# nel pezzo: X = sezione, Y = lunghezza, Z = sezione
	var basis := Basis(x, z, -y)
	if rng.randf() < 0.5:      # stesso tronco girato: meno ripetizioni
		basis = Basis(-x, z, y)
	_add(_wood, part, basis, (a + b) * 0.5, Vector3(tx, a.distance_to(b), ty), col, damp)

func _add(dst: Dictionary, part: String, basis: Basis, centre: Vector3, scale: Vector3, col: Color, damp: float) -> void:
	if not dst.has(chunk):
		dst[chunk] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	var d: Array = dst[chunk]
	var src: Array = _parts[part]
	var v: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var c: PackedColorArray = src[Mesh.ARRAY_COLOR] if src[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var verts: PackedVector3Array = d[0]
	var norms: PackedVector3Array = d[1]
	var uvs: PackedVector2Array = d[2]
	var cols: PackedColorArray = d[3]
	var idx: PackedInt32Array = d[4]
	var base := verts.size()
	var u0 := rng.randf()
	var mirrored := basis.determinant() < 0.0
	for i in v.size():
		var p := v[i] * scale
		verts.append(centre + basis * p)
		norms.append((basis * (n[i] / scale)).normalized())
		var t := uv[i]
		uvs.append(Vector2(t.x + u0, t.y * scale.y if t.y < 1.5 else t.y))
		var k := c[i] if i < c.size() else Color.WHITE
		var wet := lerpf(1.0 - damp * 0.35, 1.0, clampf(v[i].y + 0.5, 0.0, 1.0))
		cols.append(Color(k.r * col.r * wet, k.g * col.g * wet * (1.0 + 0.03 * damp), k.b * col.b * wet * (1.0 - 0.1 * damp)))
	var src_idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	for i in range(0, src_idx.size(), 3):
		idx.append(base + src_idx[i])
		idx.append(base + src_idx[i + (2 if mirrored else 1)])
		idx.append(base + src_idx[i + (1 if mirrored else 2)])
	d[0] = verts
	d[1] = norms
	d[2] = uvs
	d[3] = cols
	d[4] = idx

## aggiunge a parent un MeshInstance3D per tratto
func build(parent: Node, name: String, wood: Material, iron: Material = null) -> void:
	for group in [[_wood, wood, name], [_iron, iron, name + "Ferro"]]:
		for key in group[0]:
			var d: Array = group[0][key]
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = d[0]
			arr[Mesh.ARRAY_NORMAL] = d[1]
			arr[Mesh.ARRAY_TEX_UV] = d[2]
			arr[Mesh.ARRAY_COLOR] = d[3]
			arr[Mesh.ARRAY_INDEX] = d[4]
			var tmp := ArrayMesh.new()
			tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var st := SurfaceTool.new()
			st.create_from(tmp, 0)
			st.generate_tangents()
			st.set_material(group[1])
			var mi := MeshInstance3D.new()
			mi.name = "%s_%d" % [group[2], key]
			mi.mesh = st.commit()
			parent.add_child(mi)
