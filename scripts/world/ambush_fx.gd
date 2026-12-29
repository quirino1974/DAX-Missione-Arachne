extends RefCounted
## Mattoni comuni degli agguati in tre tempi (avviso, pausa, uscita): suono che viene dalla direzione giusta, polvere, sassi che cadono.

## suono posizionato (stessi campioni di Sfx): si capisce da dove arriva
static func sound(parent: Node3D, at: Vector3, name: String, vol_db := 0.0, pitch := 1.0) -> AudioStreamPlayer3D:
	if not Sfx.enabled or not Sfx.streams.has(name):
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = Sfx.streams[name]
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.unit_size = 6.0
	p.max_distance = 30.0
	parent.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()
	return p

static func _burst(parent: Node3D, at: Vector3, n: int, mesh: Mesh, col: Color, g: float, v: float, life: float) -> void:
	var c := CPUParticles3D.new()
	c.amount = n
	c.one_shot = true
	c.explosiveness = 0.7
	c.lifetime = life
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.3, 0.1, 0.3)
	c.direction = Vector3(0, -1, 0)
	c.spread = 50.0
	c.initial_velocity_min = v * 0.3
	c.initial_velocity_max = v
	c.gravity = Vector3(0, g, 0)
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.3
	var mt := StandardMaterial3D.new()
	mt.albedo_color = col
	if col.a < 1.0:
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	c.mesh = mesh
	c.material_override = mt
	parent.add_child(c)
	c.global_position = at
	c.emitting = true
	parent.get_tree().create_timer(life + 0.5).timeout.connect(c.queue_free)

static func dust(parent: Node3D, at: Vector3, n := 14) -> void:
	var m := SphereMesh.new()
	m.radius = 0.035
	m.height = 0.07
	m.radial_segments = 5
	m.rings = 3
	_burst(parent, at, n, m, Color(0.36, 0.31, 0.26, 0.55), -0.8, 0.6, 1.3)

## sassi e schegge che cadono
static func rubble(parent: Node3D, at: Vector3, n := 10) -> void:
	var m := BoxMesh.new()
	m.size = Vector3(0.09, 0.06, 0.07)
	_burst(parent, at, n, m, Color(0.2, 0.17, 0.14), -9.0, 0.8, 0.9)
