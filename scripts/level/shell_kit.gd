extends RefCounted
## Gusci a scatola con moduli Blender nostri (tools/blender/shell_set.py): la parete o il pavimento di misura data e' riempita di moduli
## affiancati, uniti in una sola mesh (due superfici: cemento col materiale della stanza, viteria col materiale del modello). Le UV sono in metri, come in MB.

static var _src := {}

## superfici del modulo: [[materiale o null per 'concrete', vertici, normali, indici], ...]
static func _parts(model: String) -> Array:
	if _src.has(model):
		return _src[model]
	var out: Array = []
	var root := (load("res://assets/models/props/%s.glb" % model) as PackedScene).instantiate()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != root:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var m: Mesh = (mi as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var v: PackedVector3Array = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var nr: PackedVector3Array = Transform3D(xf.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			var keep := String(mi.name).ends_with("concrete")
			out.append([null if keep else m.surface_get_material(s), v, nr, a[Mesh.ARRAY_INDEX]])
	root.free()
	_src[model] = out
	return out

## tutto il modello in una superficie sola, senza materiale (per chi gliene da' uno proprio): unisce anche le parti di metallo diverso
static func mesh(model: String) -> Mesh:
	var key := "uno:" + model
	if _src.has(key):
		return _src[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in _parts(model):
		var verts: PackedVector3Array = p[1]
		var norms: PackedVector3Array = p[2]
		for q in (p[3] as PackedInt32Array):
			st.set_normal(norms[q].normalized())
			st.add_vertex(verts[q])
	st.index()
	_src[key] = st.commit()
	return _src[key]

## scatola 'size' centrata sull'origine, spessore lungo il lato piu' corto; 'unit' = misure del modulo (larghezza, altezza, spessore nel riferimento Godot del modello).
## 'flat' vale per i modelli stesi (pavimento: spessore lungo Y). 'inward' != zero: tiene solo le facce rivolte da quella parte (guscio visto solo da dentro).
static func slab(size: Vector3, model: String, unit: Vector3, step: float, mat: Material, flat := false, inward := Vector3.ZERO) -> ArrayMesh:
	var n := 0
	for i in 3:
		if size[i] < size[n]:
			n = i
	var u := Vector3.RIGHT
	var v := Vector3.UP
	if n == 1:
		v = Vector3.FORWARD
	elif n == 0:
		u = Vector3.FORWARD
	var w := u.cross(v)
	var su := absf(size.dot(u))
	var sv := absf(size.dot(v))
	var nu := maxi(1, roundi(su / step))
	var nv := maxi(1, roundi(sv / step))
	# nel modello: asse 0 = larghezza, poi (parete) altezza Y e spessore Z, oppure (pavimento) profondita' -Z e spessore Y
	var mu := Vector3.RIGHT
	var mv := Vector3.FORWARD if flat else Vector3.UP
	var mw := mu.cross(mv)
	var model_basis := Basis(mu, mv, mw)
	var sc := Basis.from_scale(Vector3(su / nu / unit.x, sv / nv / unit.y, size[n] / unit.z))
	var basis := Basis(u, v, w) * sc * model_basis.transposed()
	var nb := basis.inverse().transposed()
	var tools := {}
	var parts := _parts(model)
	for i in nu:
		for j in nv:
			var org: Vector3 = u * (-su / 2.0 + (i + 0.5) * su / nu) + v * (-sv / 2.0 + (j + 0.5) * sv / nv)
			for p in parts:
				var m: Material = mat if p[0] == null else p[0]
				if not tools.has(m):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					tools[m] = st
				var t: SurfaceTool = tools[m]
				var verts: PackedVector3Array = p[1]
				var norms: PackedVector3Array = p[2]
				var idx: PackedInt32Array = p[3]
				for k in range(0, idx.size(), 3):
					if inward != Vector3.ZERO and (nb * norms[idx[k]]).normalized().dot(inward) < 0.3:
						continue
					for c in 3:
						var q: int = idx[k + c]
						var nn: Vector3 = (nb * norms[q]).normalized()
						var pos: Vector3 = basis * verts[q] + org
						var an := nn.abs()
						var uv := Vector2(pos.x, pos.y)
						if an.x >= an.y and an.x >= an.z:
							uv = Vector2(pos.z, pos.y)
						elif an.y >= an.z:
							uv = Vector2(pos.x, pos.z)
						t.set_normal(nn)
						t.set_uv(uv)
						t.add_vertex(pos)
	var out := ArrayMesh.new()
	for m in tools:
		var st2: SurfaceTool = tools[m]
		st2.index()
		st2.generate_tangents()
		st2.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, m)
	return out

static func wall(size: Vector3, mat: Material) -> ArrayMesh:
	return slab(size, "shell_wall", Vector3(2.0, 2.0, 0.2), 2.0, mat)

static func floor_slab(size: Vector3, mat: Material, step := 2.0) -> ArrayMesh:
	return slab(size, "shell_floor", Vector3(2.0, 2.0, 0.1), step, mat, true)
