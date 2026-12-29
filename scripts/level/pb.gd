class_name PB
extends RefCounted
## Costruttore di oggetti "moderni" a piu' materiali: ogni materiale ha il suo MB; build() restituisce un Node3D con le mesh.
## Opzionalmente aggiunge box di collisione (StaticBody3D) per l'oggetto.

var parts := {}
var col_boxes: Array = []   # [Transform3D, Vector3]
var seed_ := 1
var meshes: Array = []   # [Mesh, Transform3D, key]

static func mat(key: String) -> Material:
	match key:
		"dark": return Mats.plain(Color(0.07, 0.075, 0.08), 0.5, 0.1)
		"grey": return Mats.ph("ph_grey", "kit_metal_painted", Color(0.75, 0.78, 0.8), 0.25)
		"concrete": return Mats.ph("ph_conc", "kit_concrete", Color(0.85, 0.85, 0.82))
		"lgrey": return Mats.plain(Color(0.7, 0.72, 0.74), 0.5, 0.2)
		"white": return Mats.plain(Color(0.86, 0.87, 0.85), 0.55)
		"orange": return Mats.plain(Color(0.9, 0.38, 0.05), 0.5)
		"red": return Mats.plain(Color(0.65, 0.05, 0.04), 0.5)
		"yellow": return Mats.plain(Color(0.92, 0.75, 0.08), 0.5)
		"green": return Mats.plain(Color(0.14, 0.3, 0.17), 0.6)
		"blue": return Mats.plain(Color(0.1, 0.2, 0.5), 0.5)
		"screen": return Mats.emissive(Color(0.35, 0.75, 1.0), 1.4)
		"screen_g": return Mats.emissive(Color(0.3, 1.0, 0.5), 1.4)
		"screen_r": return Mats.emissive(Color(1.0, 0.2, 0.15), 1.8)
		"led": return Mats.emissive(Color(1.0, 0.97, 0.9), 3.0)
		"paper": return Mats.plain(Color(0.72, 0.69, 0.6), 0.95)
		"rubber": return Mats.plain(Color(0.03, 0.03, 0.03), 0.95)
		"khaki": return Mats.plain(Color(0.7, 0.62, 0.42), 0.95)
		"olive": return Mats.plain(Color(0.28, 0.32, 0.24), 0.45, 0.25)
		"sand": return Mats.plain(Color(0.78, 0.7, 0.55), 0.85)
		"glass": return Mats.plain(Color(0.35, 0.45, 0.5), 0.1, 0.6)
		"steel": return Mats.metal()
		"rust": return Mats.ph("ph_rust", "kit_rust", Color(0.85, 0.8, 0.78), 0.4)
		"wood": return Mats.wood()
		"lining": return Mats.plain(Color(0.42, 0.38, 0.32), 0.9)
		"tube": return Mats.plain(Color(0.75, 0.9, 0.8, 1.0), 0.15, 0.1)
	return Mats.plain(Color(0.5, 0.5, 0.5))

func _mb(key: String) -> MB:
	if not parts.has(key):
		parts[key] = MB.new(seed_ + parts.size())
	return parts[key]

func box(pos: Vector3, size: Vector3, key: String, rot := Vector3.ZERO) -> PB:
	_mb(key).box(Transform3D(Basis.from_euler(rot), pos), size)
	return self

func boxx(xf: Transform3D, size: Vector3, key: String) -> PB:
	_mb(key).box(xf, size)
	return self

func cyl(pos: Vector3, radius: float, height: float, key: String, rot := Vector3.ZERO, segs := 12) -> PB:
	_mb(key).cylinder(Transform3D(Basis.from_euler(rot), pos), radius, height, segs)
	return self

## aggiunge una mesh gia' pronta (Geo.rbox, Geo.lathe...) con materiale per chiave
func add(m: Mesh, xf: Transform3D, key: String) -> PB:
	meshes.append([m, xf, key])
	return self

func rbox(pos: Vector3, size: Vector3, r: float, key: String, rot := Vector3.ZERO) -> PB:
	return add(Geo.rbox(size, r), Transform3D(Basis.from_euler(rot), pos), key)

## cilindro smussato lungo un asse: axis 0=X 1=Y 2=Z
func rcyl(pos: Vector3, radius: float, length: float, key: String, axis := 1, bevel := 0.01, segs := 20) -> PB:
	var b := Basis.IDENTITY
	if axis == 0:
		b = Basis(Vector3.BACK, PI / 2)
	elif axis == 2:
		b = Basis(Vector3.RIGHT, PI / 2)
	return add(Geo.rcyl(radius, length, bevel, segs), Transform3D(b, pos), key)

func solid(pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> PB:
	col_boxes.append([Transform3D(Basis.from_euler(rot), pos), size])
	return self

func build(nm := "") -> Node3D:
	var n := Node3D.new()
	if nm != "":
		n.name = nm
	for k in parts:
		var mi := MB.instance((parts[k] as MB).commit(mat(k)))
		n.add_child(mi)
	_build_meshes(n)
	return n

func _build_meshes(n: Node3D) -> void:
	var cache := {}
	for e in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = e[0]
		mi.transform = e[1]
		var k: String = e[2]
		if not cache.has(k):
			cache[k] = mat(k)
		mi.material_override = cache[k]
		n.add_child(mi)

## nodo StaticBody3D con mesh e collisione; i box di collisione di default sono quelli registrati con solid()
func build_body(nm := "") -> StaticBody3D:
	var b := StaticBody3D.new()
	if nm != "":
		b.name = nm
	for k in parts:
		b.add_child(MB.instance((parts[k] as MB).commit(mat(k))))
	_build_meshes(b)
	for c in col_boxes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = c[1]
		cs.shape = bs
		cs.transform = c[0]
		b.add_child(cs)
	return b
