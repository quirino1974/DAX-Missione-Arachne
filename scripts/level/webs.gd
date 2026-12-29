class_name Webs
extends RefCounted
## Libreria di ragnatele: modelli propri da tools/blender/webs.py, senza collisione, semitrasparenti, visibili solo entro 22 m.

static var _mat: StandardMaterial3D
static var _scenes: Dictionary = {}

static func _material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.95, 0.95, 0.92, 0.8)
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.roughness = 0.35
		_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		_mat.emission_enabled = true
		_mat.emission = Color(0.55, 0.57, 0.58)
		_mat.emission_energy_multiplier = 0.75
	return _mat

## Angolo e tenda "in piedi". I GLB sono stati esportati con il ventaglio d'angolo sdraiato (piano XZ) e la tenda
## verticale: qui i fili dell'angolo si alzano nel piano del velo e la tenda pende dal soffitto. Il nido usa place.
static func hang(parent: Node3D, kind: String, pos: Vector3, rot_deg := Vector3.ZERO, scale := 1.0) -> Node3D:
	var n := place(parent, kind, pos, rot_deg, scale)
	if n == null:
		return null
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh is QuadMesh:
			if kind == "net":
				m.position = Vector3(0.0, -0.25, 0.05)
				m.rotation.x = 0.0
		elif kind == "corner":
			m.rotation.x = PI / 2.0
	return n

## kind: corner | orb | net | strands. rot in gradi (x,y,z). Ritorna il nodo creato.
static func place(parent: Node3D, kind: String, pos: Vector3, rot_deg := Vector3.ZERO, scale := 1.0, sway := true) -> Node3D:
	var path := "res://assets/models/props/web_%s.glb" % kind
	if not _scenes.has(kind):
		_scenes[kind] = load(path)
	var ps: PackedScene = _scenes[kind]
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	n.position = pos
	n.rotation_degrees = rot_deg
	n.scale = Vector3.ONE * scale
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.material_override = _material()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 22.0
	if kind == "corner" or kind == "net":
		# velo semitrasparente (texture a raggi e anelli) sotto ai fili del modello: la tela si legge anche da lontano
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 1.0)
		q.mesh = qm
		var tm := StandardMaterial3D.new()
		tm.albedo_texture = Convoy._web_tex()
		tm.albedo_color = Color(1, 1, 1, 0.85)
		tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.cull_mode = BaseMaterial3D.CULL_DISABLED
		tm.emission_enabled = true
		tm.emission = Color(0.6, 0.62, 0.62)
		tm.emission_energy_multiplier = 0.5
		q.material_override = tm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.visibility_range_end = 22.0
		if kind == "corner":
			q.position = Vector3(0.4, 0.4, -0.01)
			q.scale = Vector3(0.8, 0.8, 1.0)
			q.rotation.z = 0.0
		else:
			q.position = Vector3(0.0, -0.05, -0.2)
			q.rotation.x = PI / 2.0
			q.scale = Vector3(1.2, 0.5, 1.0)
		n.add_child(q)
	parent.add_child(n)
	if sway:
		var t := n.create_tween().set_loops()
		var base := n.rotation
		var amp := 0.03 + randf() * 0.03
		var dur := 2.5 + randf() * 2.0
		t.tween_property(n, "rotation:z", base.z + amp, dur).set_trans(Tween.TRANS_SINE)
		t.tween_property(n, "rotation:z", base.z - amp, dur).set_trans(Tween.TRANS_SINE)
	return n
