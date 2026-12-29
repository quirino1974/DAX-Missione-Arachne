extends RefCounted
## Spia di servizio: indizio visivo per i nascondigli che senza torcia non si vedono (griglia del condotto, cumulo di macerie).
## Una piccola lente accesa su una base d'acciaio e una luce debole e corta, senza ombre, spenta da lontano (costa poco sul telefono).

static func make(parent: Node3D, pos: Vector3, yaw := 0.0, energy := 0.35, radius := 1.3) -> Node3D:
	var n := Node3D.new()
	n.name = "SpiaIndizio"
	n.position = pos
	n.rotation.y = yaw      # +Z = verso di chi guarda
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.09, 0.07, 0.04)
	base.mesh = bm
	base.material_override = Mats.plain(Color(0.14, 0.13, 0.11), 0.6)
	n.add_child(base)
	var lens := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.022
	sm.height = 0.044
	sm.radial_segments = 10
	sm.rings = 5
	lens.mesh = sm
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(1.0, 0.66, 0.22)
	lens.material_override = lm
	lens.position.z = 0.025
	n.add_child(lens)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.68, 0.3)
	lt.light_energy = energy
	lt.omni_range = radius
	lt.position.z = 0.16
	lt.distance_fade_enabled = true
	lt.distance_fade_begin = 16.0
	lt.distance_fade_length = 4.0
	n.add_child(lt)
	parent.add_child(n)
	return n
