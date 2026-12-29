extends Node3D
## Lanciagranate: l'esplosione uccide tutto nel raggio di 3 m e lascia bruciato e rovinato.
## Granata con traiettoria a parabola e scoppio: ogni nemico (mutanti, ragni di ogni tipo, sentinelle, bozzoli, uova, ragnatele, nido,
## pipistrelli, ratti) entro RADIUS e non dietro un muro muore; restano bruciature su terra e pareti, detriti, corpi anneriti, arredi spostati.
## L'eroe dentro il raggio si fa molto male ma non muore del colpo; Rex e Moschito sono immuni. Chiavi, porte, indizi e treno non si toccano.

const FlameBurn := preload("res://scripts/player/flame_burn.gd")
const RADIUS := 3.0
const SPEED := 21.0
const GRAV := 7.0
const FUSE := 4.0
const HERO_NEAR := 60      # danno all'eroe al centro dello scoppio
const HERO_FAR := 25       # al bordo del raggio
const MAX_SCORCH := 14     # bruciature a schermo (telefono): le piu' vecchie spariscono
const MAX_DEBRIS := 5      # mucchi di detriti
const RUINABLE := ["crates", "chair", "oil_drum", "drum", "jerrycan", "bucket", "bag", "stool", "camp_table", "shelf", "pallet", "cart_"]

var vel := Vector3.ZERO
var life := 0.0

static func launch(parent: Node, from: Vector3, dir: Vector3) -> Node3D:
	var g: Node3D = (load("res://scripts/player/grenade.gd") as GDScript).new()
	g.name = "Granata"
	g.add_to_group("grenades")
	g.set("vel", dir.normalized() * SPEED + Vector3(0, 1.0, 0))
	if ResourceLoader.exists("res://assets/models/pista_c/launcher_nade_pc.glb"):
		g.add_child((load("res://assets/models/pista_c/launcher_nade_pc.glb") as PackedScene).instantiate())
	parent.add_child(g)
	g.global_position = from
	return g

func _physics_process(delta: float) -> void:
	life += delta
	var p := global_position
	vel.y -= GRAV * delta
	var q := p + vel * delta
	var rq := PhysicsRayQueryParameters3D.create(p, q)
	rq.collide_with_areas = false
	var ex: Array[RID] = []
	for grp in ["player", "dog999", "drone"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n is CollisionObject3D:
				ex.append((n as CollisionObject3D).get_rid())
	rq.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(rq)
	if not hit.is_empty():
		explode(get_parent(), hit["position"], hit["normal"])
		queue_free()
		return
	global_position = q
	rotate_object_local(Vector3.FORWARD, delta * 9.0)
	if life >= FUSE or _enemy_at(q):
		explode(get_parent(), q, Vector3.UP)
		queue_free()

func _enemy_at(p: Vector3) -> bool:
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node3D
		if e != null and e.is_visible_in_tree() and p.distance_to(e.global_position + Vector3(0, 0.6, 0)) < 0.55:
			return true
	return false

## punto del segmento a-b piu' vicino a c
static func _closest(c: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var ab := b - a
	var t := 0.0 if ab.length_squared() < 0.0001 else clampf((c - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return a + ab * t

## niente muri fra lo scoppio e il punto
static func _open(space: PhysicsDirectSpaceState3D, pl: CollisionObject3D, c: Vector3, p: Vector3, r: float) -> bool:
	var h := FlameBurn._blocker(space, pl, c, p)
	return h.is_empty() or (h["position"] as Vector3).distance_to(p) <= r + 0.1

static func explode(world: Node, at: Vector3, normal: Vector3) -> int:
	var tree := world.get_tree()
	var pl := tree.get_first_node_in_group("player") as CharacterBody3D
	var space := pl.get_world_3d().direct_space_state
	var c := at + normal * 0.2
	var killed := 0
	GameState.shot_dd = false      # lo scoppio non e' un colpo dum dum
	Sfx.play("explosion", 2.0)
	GameState.noise_made.emit(c, 60.0)
	for grp in ["enemies", "cocoons"]:
		for n in tree.get_nodes_in_group(grp):
			var e := n as Node3D
			if e == null or not e.has_method("take_damage") or e.get("done") == true:
				continue
			var body: Array = FlameBurn._body(e)
			var p := _closest(c, body[0], body[1])
			if p.distance_to(c) - float(body[2]) > RADIUS or not _open(space, pl, c, p, body[2]):
				continue
			var src = e.get("hit_src")
			if src != null:
				e.set("hit_src", "grenade")
			e.set_meta("in_flame", true)      # niente schizzi di sangue: restano anneriti
			e.call("take_damage", 9999, p)
			e.remove_meta("in_flame")
			FlameBurn._char(e)
			killed += 1
	for grp in ["climb_spiders", "flame_small"]:
		for n in tree.get_nodes_in_group(grp):
			var hb: StaticBody3D = (n as ClimbSpider).hitbox if n is ClimbSpider else n as StaticBody3D
			if hb == null or hb.collision_layer == 0:
				continue
			var hc := (hb.get_child(0) as Node3D).global_position
			if hc.distance_to(c) > RADIUS or not _open(space, pl, c, hc, 0.2):
				continue
			var host := n.get_parent() as Node3D
			hb.call("take_damage", 9999, hc)
			if host != null:
				FlameBurn._char(host)
			killed += 1
	for n in tree.get_nodes_in_group("nest_flammable"):      # uova, ragnatele, nido
		var f := n as Node3D
		var fc: Vector3 = f.call("flame_center")
		var rad := 0.9 if f is EggNest else 0.4
		if fc.distance_to(c) - rad > RADIUS or not _open(space, pl, c, fc, rad):
			continue
		if f.has_method("take_damage"):
			f.call("take_damage", 9999, fc)
		else:
			f.call("flame", 5.0)
		killed += 1
	for n in tree.get_nodes_in_group("bats"):
		killed += int(n.call("blast_hit", c, RADIUS))
	# fusti e casse fragili
	var sq := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = RADIUS
	sq.shape = sph
	sq.transform = Transform3D(Basis.IDENTITY, c)
	for h in space.intersect_shape(sq, 48):
		var col := h["collider"] as Node3D
		if (col is ExplosiveBarrel or col is Destructible) and _open(space, pl, c, col.global_position + Vector3(0, 0.5, 0), 0.6):
			col.call("take_damage", 9999, c)
	# l'eroe: male, non morte
	var hp := pl.global_position + Vector3(0, 0.9, 0)
	var d := _closest(c, pl.global_position + Vector3(0, 0.2, 0), pl.global_position + Vector3(0, 1.7, 0)).distance_to(c)
	if d < RADIUS and _open(space, pl, c, hp, 0.4):
		var dmg := int(lerpf(HERO_NEAR, HERO_FAR, d / RADIUS))
		GameState.hurt(mini(dmg, GameState.health - 1))
	if pl.has_method("shake"):
		pl.call("shake", clampf(1.8 - pl.global_position.distance_to(c) * 0.1, 0.3, 1.8))
	_effects(world, space, pl, c, at, normal)
	_ruin(tree, c)
	return killed

static func _effects(world: Node, space: PhysicsDirectSpaceState3D, pl: CollisionObject3D, c: Vector3, at: Vector3, normal: Vector3) -> void:
	var tree := world.get_tree()
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.65, 0.3)
	l.light_energy = 10.0
	l.omni_range = 12.0
	l.shadow_enabled = false
	world.add_child(l)
	l.global_position = c + Vector3(0, 0.3, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.9)
	tw.tween_callback(l.queue_free)
	ExplosiveBarrel._burst(world, c, Color(1.0, 0.55, 0.15), 30, 6.0, 0.6, 0.55, 1.5)      # palla di fuoco e scintille
	ExplosiveBarrel._burst(world, c, Color(0.16, 0.13, 0.11), 36, 3.6, 1.6, 1.6, 3.0)      # polvere
	ExplosiveBarrel._burst(world, c + Vector3(0, 0.3, 0), Color(0.06, 0.055, 0.05), 14, 1.0, 1.4, 4.0, 2.0)      # fumo che resta
	var chips := CPUParticles3D.new()      # schegge
	chips.amount = 24
	chips.one_shot = true
	chips.explosiveness = 1.0
	chips.lifetime = 1.1
	chips.direction = normal
	chips.spread = 75.0
	chips.initial_velocity_min = 2.0
	chips.initial_velocity_max = 7.0
	chips.gravity = Vector3(0, -9.8, 0)
	chips.scale_amount_min = 0.4
	chips.scale_amount_max = 1.4
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.035, 0.08)
	chips.mesh = bm
	chips.material_override = _rubble_mat()
	world.add_child(chips)
	chips.global_position = c
	chips.emitting = true
	tree.create_timer(1.5).timeout.connect(chips.queue_free)
	# bruciature: sulla superficie colpita, a terra e sulle pareti vicine
	_scorch(world, at, normal, 2.8)
	var done := 1
	for dv: Vector3 in [Vector3.DOWN, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var rq := PhysicsRayQueryParameters3D.create(c, c + dv * 1.8, 1)
		rq.exclude = [pl.get_rid()]
		var h := space.intersect_ray(rq)
		if h.is_empty() or h["collider"] is CharacterBody3D or (h["normal"] as Vector3).dot(normal) > 0.9:
			continue
		_scorch(world, h["position"], h["normal"], 2.0)
		done += 1
		if done >= 3:
			break
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3.DOWN * 1.6, 1, [pl.get_rid()]))
	if not down.is_empty():
		_debris(world, down["position"])

static var _scorch_tex: ImageTexture

static func scorch_tex() -> ImageTexture:
	if _scorch_tex == null:
		var n := 128
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var fn := FastNoiseLite.new()
		fn.seed = 40
		fn.frequency = 0.06
		fn.fractal_octaves = 4
		for y in n:
			for x in n:
				var v := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
				var ang := v.angle()
				var ray := fn.get_noise_2d(cos(ang) * 40.0, sin(ang) * 40.0)      # lingue di fuliggine a raggiera
				var nz := fn.get_noise_2d(x * 1.7, y * 1.7)
				var d := v.length() * (1.0 - 0.45 * ray - 0.3 * nz)
				var a := clampf((0.95 - d) * 1.8, 0.0, 1.0)
				var core := clampf(1.0 - d * 2.2, 0.0, 1.0)
				var col := Color(0.012, 0.01, 0.008).lerp(Color(0.09, 0.07, 0.055), clampf(nz + 0.5, 0.0, 1.0) * (1.0 - core))
				img.set_pixel(x, y, Color(col.r, col.g, col.b, a * 0.96))
		img.generate_mipmaps()
		_scorch_tex = ImageTexture.create_from_image(img)
	return _scorch_tex

## lastra piatta sulla superficie (non un Decal: il renderer mobile ne disegna al massimo 8 per mesh e in galleria sparivano)
static func _scorch(world: Node, at: Vector3, n: Vector3, size: float) -> void:
	var old := world.get_tree().get_nodes_in_group("scorch")
	while old.size() >= MAX_SCORCH:
		(old.pop_front() as Node).free()
	var d := MeshInstance3D.new()
	d.add_to_group("scorch")
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size) * randf_range(0.8, 0.95)
	if _scorch_mat == null:
		_scorch_mat = StandardMaterial3D.new()
		_scorch_mat.albedo_texture = scorch_tex()
		_scorch_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_scorch_mat.roughness = 1.0
		_scorch_mat.render_priority = -1
	pm.material = _scorch_mat
	d.mesh = pm
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.visibility_range_end = 36.0
	world.add_child(d)
	var up := n.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	d.global_basis = Basis(side, up, side.cross(up)).rotated(up, randf() * TAU)
	d.global_position = at + up * (0.015 + 0.001 * float(old.size() % 6))      # sfalsate: niente sfarfallio fra lastre sovrapposte

static var _scorch_mat: StandardMaterial3D

static var _rubble: StandardMaterial3D

static func _rubble_mat() -> StandardMaterial3D:
	if _rubble == null:
		_rubble = StandardMaterial3D.new()
		_rubble.albedo_color = Color(0.07, 0.055, 0.045)
		_rubble.roughness = 0.95
	return _rubble

## sassi e schegge annerite intorno al cratere (senza collisione: non intralciano)
static func _debris(world: Node, at: Vector3) -> void:
	var old := world.get_tree().get_nodes_in_group("blast_debris")
	while old.size() >= MAX_DEBRIS:
		(old.pop_front() as Node).free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var m := SphereMesh.new()
	m.radius = 0.07
	m.height = 0.11
	m.radial_segments = 5
	m.rings = 2
	m.material = _rubble_mat()
	mm.mesh = m
	mm.instance_count = 26
	for i in mm.instance_count:
		var a := randf() * TAU
		var r := 0.35 + randf() * 0.55 if i < 16 else randf_range(0.8, 1.7)      # bordo del cratere e schegge lontane
		var s := randf_range(0.5, 1.5) if i < 16 else randf_range(0.25, 0.7)
		var b := Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)).scaled(Vector3(s, s * 0.6, s))
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * r, 0.02, sin(a) * r)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.add_to_group("blast_debris")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.global_position = at

## arredi non necessari alla storia entro il raggio: spostati, inclinati e anneriti
static func _ruin(tree: SceneTree, c: Vector3) -> void:
	var soot := StandardMaterial3D.new()
	soot.albedo_color = Color(0.02, 0.012, 0.008, 0.6)
	soot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	soot.roughness = 1.0
	var stack: Array = [tree.current_scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var n3 := n as Node3D
		if n3 != null and n3.scene_file_path != "" and not n3.has_meta("ruined") and n3.global_position.distance_to(c) < RADIUS:
			var f := n3.scene_file_path.get_file()
			if RUINABLE.any(func(k): return f.contains(k)):
				n3.set_meta("ruined", true)
				var away := n3.global_position - c
				away.y = 0.0
				away = away.normalized() * randf_range(0.12, 0.3)
				n3.global_position += away
				n3.rotate_y(randf_range(-0.5, 0.5))
				n3.rotate_x(randf_range(-0.14, 0.14))
				for mi in n3.find_children("*", "MeshInstance3D", true, false):
					(mi as MeshInstance3D).material_overlay = soot
				continue
		stack.append_array(n.get_children())
