extends RefCounted
## Blood setting (GameSettings.reduced_blood): "realistic" (default, the game as built) or "reduced".
## Every blood element registers here when it is created; switching the setting in the menu updates the ones already in the world.
## No model is rebuilt: corpse blood is hidden or repainted with material overrides.
##  "hide"   pools, splats, drag marks, footprints, smears: hidden in reduced mode
##  "paint"  the HELP writing (a Decal): stays readable, in dark paint instead of blood
##  "corpse" a corpse model: the "SangueSecco" material turns into a plain dark one, cloth textures lose the red stains

const CLOTH := ["Giacca", "Pannello", "Pantaloni", "Camicia", "CamiceBianco", "CamiceSporco"]
const PAINT := Color(0.13, 0.9, 1.1)      # multiplies the red of help_blood.png down to a near black brown

static var _items: Array = []      # [WeakRef, kind]
static var _mats: Dictionary = {}      # original material -> reduced material
static var _shader: Shader

static func reduced() -> bool:
	return GameSettings.reduced_blood()

static func reg(n: Node, kind := "hide") -> void:
	_items.append([weakref(n), kind])
	_apply(n, kind, reduced())

static func refresh() -> void:
	var on := reduced()
	var alive: Array = []
	for it in _items:
		var n: Object = (it[0] as WeakRef).get_ref()
		if n != null:
			alive.append(it)
			_apply(n as Node, String(it[1]), on)
	_items = alive

## registered nodes still alive, by kind (used by the selftest)
static func items(kind: String) -> Array:
	var out: Array = []
	for it in _items:
		var n: Object = (it[0] as WeakRef).get_ref()
		if n != null and String(it[1]) == kind:
			out.append(n)
	return out

## colour of a red splash of goo (eggs, cocoons): dull brown-olive in reduced mode
static func goo(c: Color) -> Color:
	return Color(0.09, 0.09, 0.05) if reduced() and c.r > c.g else c

static func _apply(n: Node, kind: String, on: bool) -> void:
	if kind == "hide":
		(n as Node3D).visible = not on
	elif kind == "paint":
		(n as Decal).modulate = PAINT if on else Color.WHITE
	elif kind == "corpse":
		var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
		for mi in meshes:
			var m := mi as MeshInstance3D
			if m.mesh == null:
				continue
			for i in m.mesh.get_surface_count():
				var src := m.mesh.surface_get_material(i) as StandardMaterial3D
				if src == null:
					continue
				var nm := src.resource_name
				if nm == "SangueSecco" or CLOTH.has(nm):
					m.set_surface_override_material(i, _reduced_mat(src) if on else null)

static func _reduced_mat(src: StandardMaterial3D) -> Material:
	if _mats.has(src):
		return _mats[src]
	var out: Material
	if src.resource_name == "SangueSecco":      # the same material draws lashes, mouth and veins: they stay, dark and matte
		var d := src.duplicate() as StandardMaterial3D
		d.albedo_color = Color(0.07, 0.06, 0.05)
		d.roughness = 0.9
		out = d
	elif src.albedo_texture == null:
		out = src
	else:
		if _shader == null:
			_shader = load("res://shaders/noblood_cloth.gdshader")
		var s := ShaderMaterial.new()
		s.shader = _shader
		s.set_shader_parameter("albedo_tex", src.albedo_texture)
		s.set_shader_parameter("tint", src.albedo_color)
		s.set_shader_parameter("uv_scale", Vector2(src.uv1_scale.x, src.uv1_scale.y))
		if src.normal_enabled and src.normal_texture != null:
			s.set_shader_parameter("normal_tex", src.normal_texture)
			s.set_shader_parameter("normal_depth", src.normal_scale)
		if src.roughness_texture != null:
			s.set_shader_parameter("orm_tex", src.roughness_texture)
		s.set_shader_parameter("rough_k", src.roughness)
		out = s
	_mats[src] = out
	return out
