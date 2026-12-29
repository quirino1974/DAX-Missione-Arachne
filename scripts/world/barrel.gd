class_name ExplosiveBarrel
extends StaticBody3D
## Fusto esplosivo: un colpo lo innesca. Esplosione con danno ad area (giocatore e nemici), scossa, polvere, luce e suono.

signal exploded(pos: Vector3)

var radius := 7.0
var done := false
var armed_check := Callable()

static func make() -> ExplosiveBarrel:
	var b := ExplosiveBarrel.new()
	b.name = "FustoEsplosivo"
	# aspetto: bidone dell'olio rosso (modello Blender) con rombo di pericolo infiammabile; meccaniche invariate
	b.add_child(Modern.oil_drum("red"))
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.31
	sh.height = 0.92
	cs.shape = sh
	cs.position.y = 0.46
	b.add_child(cs)
	b.scale = Vector3.ONE * 1.25
	return b

func take_damage(_n: int, _hit_pos := Vector3.ZERO) -> void:
	if armed_check.is_valid() and not armed_check.call():
		Sfx.play("clang", -10.0, 1.6)
		return
	explode()

func explode() -> void:
	if done:
		return
	done = true
	var c := global_position + Vector3(0, 0.6, 0)
	exploded.emit(c)
	Sfx.play("explosion", 2.0)
	GameState.noise_made.emit(c, 60.0)
	var root := get_parent()
	# danno ad area, con attenuazione e linea di vista
	for p in get_tree().get_nodes_in_group("player"):
		var d: float = p.global_position.distance_to(c)
		if d < radius:
			GameState.hurt(int(40.0 * (1.0 - d / radius)) + 5)
		if p.has_method("shake"):
			p.shake(clampf(1.6 - d * 0.08, 0.3, 1.6))
	for e in get_tree().get_nodes_in_group("enemies"):
		var d2: float = e.global_position.distance_to(c)
		if d2 < radius:
			e.set("hit_src", "barrel")
			e.take_damage(int(30.0 * (1.0 - d2 / radius)) + 4, c)
	# lampo e fiamme
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.65, 0.3)
	l.light_energy = 14.0
	l.omni_range = 20.0
	root.add_child(l)
	l.global_position = c      # dopo add_child: fuori dall'albero global_position dava errore e ignorava la posizione del padre
	var tw := root.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 1.4)
	tw.tween_callback(l.queue_free)
	_burst(root, c, Color(0.18, 0.15, 0.13), 60, 5.0, 2.5, 1.8, 4.0)    # polvere
	_burst(root, c, Color(1.0, 0.55, 0.15), 34, 7.0, 0.5, 0.7, 1.8)     # fiamme e scintille
	# fumo nero che resta
	_burst(root, c + Vector3(0, 0.5, 0), Color(0.05, 0.05, 0.05), 20, 1.6, 2.2, 6.0, 5.0)
	queue_free()

## amount e' il valore pieno (Alta): sul telefono si dimezza, e comunque non si superano mai 40 particelle per getto (overdraw e CPU)
static func _burst(root: Node, pos: Vector3, col: Color, amount: int, speed: float, size: float, life: float, spread: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = mini(40, maxi(1, int(amount * (1.0 if AutoQuality.rich() else 0.5)) if amount > 2 else amount))
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -2.0, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	var fire := col.r > 0.6
	var m := QuadMesh.new()
	m.size = Vector2(1.0, 1.0)
	p.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _puff_tex()
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.particles_anim_h_frames = 1
	mat.particles_anim_v_frames = 1
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if fire:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	p.material_override = mat
	# rampa di colore: lampo caldo -> colore -> sfuma; il fumo cresce e si dissolve
	var g := Gradient.new()
	if fire:
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1.0, 0.95, 0.7, 0.9), col, Color(0.35, 0.1, 0.03, 0.5), Color(0.1, 0.05, 0.03, 0.0)])
	else:
		g.offsets = PackedFloat32Array([0.0, 0.12, 0.7, 1.0])
		g.colors = PackedColorArray([Color(col.r * 1.6, col.g * 1.5, col.b * 1.4, 0.0), Color(col.r * 1.3, col.g * 1.25, col.b * 1.2, 0.75), Color(col.r * 0.8, col.g * 0.8, col.b * 0.8, 0.4), Color(col.r * 0.5, col.g * 0.5, col.b * 0.5, 0.0)])
	p.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0.0, 0.35))
	cv.add_point(Vector2(0.4, 0.9))
	cv.add_point(Vector2(1.0, 1.2))
	p.scale_amount_curve = cv
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -40.0
	p.angular_velocity_max = 40.0
	p.scale_amount_min = size * 0.45
	p.scale_amount_max = size * 0.9
	root.add_child(p)
	p.global_position = pos
	p.emitting = true
	root.get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)

static var _puff: ImageTexture

## nuvola morbida: rumore a bassa frequenza modulato da un profilo radiale (nessun file esterno)
static func _puff_tex() -> ImageTexture:
	if _puff == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var fn := FastNoiseLite.new()
		fn.seed = 5
		fn.frequency = 0.09
		fn.fractal_octaves = 3
		for y in n:
			for x in n:
				var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
				var nv := fn.get_noise_2d(x, y) * 0.5 + 0.5
				var a := clampf((1.0 - d) * 1.6, 0.0, 1.0) * (0.45 + 0.75 * nv)
				a = clampf(a, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
		img.generate_mipmaps()
		_puff = ImageTexture.create_from_image(img)
	return _puff
