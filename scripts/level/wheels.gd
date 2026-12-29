extends RefCounted
## Ruote dei veicoli: modelli nostri (tools/blender/wheels_mdsc.py) piazzati con un MultiMesh per veicolo (una sola chiamata di disegno).
## Coordinate del nodo del modello (Godot): asse delle ruote stradali lungo X, fronte del mezzo verso -Z. Uso: preload(...).attach(nodo_modello, "van").

const V := "res://assets/models/vehicles/wheel_mdsc_%s.glb"
const ROAD_R := 0.5
const ROAD_W := 0.33
static var _meshes := {}

static func attach(node: Node3D, kind: String) -> void:
	for f in ["road", "rail"]:      # modello non ancora importato (cache .godot vecchia): il mezzo resta senza ruote, niente errore
		if not ResourceLoader.exists(V % f):
			push_warning("Ruote non importate: " + V % f)
			return
	match kind:
		"van": _road(node, _pairs([-1.4, 1.3], [0.83], 0.42, 0.27))
		"truck":
			var t := _pairs([-1.4], [1.06], 0.5, 0.3)
			t.append_array(_pairs([0.68, 1.74], [1.0, 1.31], 0.5, 0.28))
			_road(node, t)
		"ambulance": _road(node, _pairs([-1.55, 1.45], [0.83], 0.44, 0.27))
		"suv":
			var s := _pairs([-1.4, 1.4], [0.83], 0.43, 0.28)
			s.append([Vector3(0.1, 0.98, 2.47), 0.4, 0.22, -PI / 2.0])      # ruota di scorta sul portellone
			_road(node, s)
		"camper": _road(node, _pairs([-2.36, -1.22], [1.24], 0.44, 0.28))
		"container": _road(node, _pairs([1.3, 2.6], [1.02, 1.29], 0.43, 0.26))
		"train":      # vagone: ruote piccole (stanno sotto le panche); motrice: grandi e in vista nei due carrelli di loco_tem.py
			_rail(node, [54.1, 55.9, 58.7, 60.5], true, 0.72, 1.17, 0.26, 0.13)
			_rail(node, [62.88, 63.92, 67.78, 68.82], true, 0.72, 0.99, 0.36, 0.13)
		"wagon": _rail(node, [-4.2, -2.4, 2.4, 4.2], true, 0.72, 0.89, 0.42, 0.0)
		"ore": _rail(node, [-0.5, 0.5], false, 0.43, 0.0, 0.2, 0.0)

## ruote stradali: [centro, raggio, larghezza, rotazione attorno a Y]; a destra la faccia esterna guarda +X, a sinistra -X
static func _pairs(zs: Array, xs: Array, r: float, w: float) -> Array:
	var out := []
	for z in zs:
		for x in xs:
			for sx in [1.0, -1.0]:
				out.append([Vector3(sx * x, r - 0.006, z), r, w, 0.0 if sx > 0.0 else PI])
	return out

static func _road(node: Node3D, defs: Array) -> void:
	var xf := []
	for d in defs:
		var b := Basis(Vector3.UP, d[3]).scaled_local(Vector3(d[2] / ROAD_W, d[1] / ROAD_R, d[1] / ROAD_R))
		xf.append(Transform3D(b, d[0]))
	_multi(node, "Ruote", _mesh("road", "Ruota"), xf)

## ruote ferroviarie: along_x = il mezzo corre lungo X (assi lungo Z). gauge = semi scartamento, box = distanza delle boccole (0 = senza),
## radius = raggio di rotolamento, ground = altezza del piano di rotolamento (cima della rotaia o terra)
static func _rail(node: Node3D, along: Array, along_x: bool, gauge: float, box: float, radius: float, ground: float) -> void:
	var wheels := []
	var boxes := []
	var axles := []
	var s := radius / ROAD_R
	var y := ground + radius if ground > 0.0 else 0.558 * s      # senza rotaia sotto: appoggia sul bordino
	var thick := clampf(s, 0.45, 0.8)
	for a in along:
		var at := func(side: float, lat: float) -> Vector3:
			return Vector3(a, y, side * lat) if along_x else Vector3(side * lat, y, a)
		for side in [1.0, -1.0]:
			var yaw: float = (0.0 if side > 0.0 else PI) + (-PI / 2.0 if along_x else 0.0)
			wheels.append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(thick, s, s)), at.call(side, gauge)))
			if box > 0.0:
				var bs := clampf(s * 1.4, 0.62, 0.75)
				boxes.append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(bs, bs, bs)), at.call(side, box)))
		var end := box if box > 0.0 else gauge
		var ab := Basis(Vector3.UP, -PI / 2.0 if along_x else 0.0).scaled_local(Vector3(end * 2.0, thick, thick))
		axles.append(Transform3D(ab, at.call(-1.0, end)))
	_multi(node, "RuoteFerro", _mesh("rail", "Ruota"), wheels)
	_multi(node, "Assali", _mesh("rail", "Assale"), axles)
	if not boxes.is_empty():
		_multi(node, "Boccole", _mesh("rail", "Boccola"), boxes)

static func _mesh(file: String, part: String) -> Mesh:
	var key := file + "/" + part
	if not _meshes.has(key):
		var inst: Node = (load(V % file) as PackedScene).instantiate()
		var mi := inst.find_child(part, true, false) as MeshInstance3D
		_meshes[key] = mi.mesh
		inst.free()
	return _meshes[key]

static func _multi(node: Node3D, nm: String, mesh: Mesh, xf: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var m := MultiMeshInstance3D.new()
	m.name = nm
	m.multimesh = mm
	node.add_child(m)
