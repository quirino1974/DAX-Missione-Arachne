extends Node3D
## Granata a mano insetticida: emana un gas rosso che uccide i ragni piccoli.
## All'urto (o dopo FUSE) lascia una nuvola rossa che per CLOUD_S secondi uccide i ragni
## piccoli entro RADIUS e non dietro un muro. Non fa male all'eroe, ai compagni ne' agli altri nemici.

const Grenade := preload("res://scripts/player/grenade.gd")
const MODEL := "res://assets/models/pista_c/bugnade_pc.glb"
const RADIUS := 3.0
const CLOUD_S := 6.0
const TICK := 0.2
const SPEED := 10.0
const GRAV := 9.8
const FUSE := 1.8
const COOLDOWN := 0.9
const SMALL_KINDS := ["spider", "spiderling", "ceiling"]      # ragni e ragnetti; sputatore, cacciatore, sentinella e bozzolo restano

var vel := Vector3.ZERO
var life := 0.0
var cloud_t := -1.0      # >= 0: la nuvola e' aperta
var tick_t := 0.0
var fx: CPUParticles3D
var glow: OmniLight3D

static func launch(parent: Node, from: Vector3, dir: Vector3) -> Node3D:
	var g: Node3D = (load("res://scripts/player/bug_grenade.gd") as GDScript).new()
	g.name = "GranataInsetticida"
	g.add_to_group("bug_grenades")
	g.set("vel", dir.normalized() * SPEED + Vector3(0, 1.8, 0))
	g.add_child((load(MODEL) as PackedScene).instantiate())
	parent.add_child(g)
	g.global_position = from
	return g

func _physics_process(delta: float) -> void:
	if cloud_t >= 0.0:
		_cloud(delta)
		return
	life += delta
	var p := global_position
	vel.y -= GRAV * delta
	var q := p + vel * delta
	var rq := PhysicsRayQueryParameters3D.create(p, q, 1)
	var pl := get_tree().get_first_node_in_group("player") as CollisionObject3D
	if pl != null:
		rq.exclude = [pl.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(rq)
	if not hit.is_empty():
		open_cloud((hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.15)
		return
	global_position = q
	rotate_object_local(Vector3.RIGHT, delta * 8.0)
	if life >= FUSE:
		open_cloud(q)

func open_cloud(at: Vector3) -> void:
	global_position = at
	global_rotation = Vector3.ZERO
	cloud_t = 0.0
	tick_t = 0.0
	Sfx.play("gas_hiss", -2.0)
	GameState.noise_made.emit(at, 12.0)
	fx = CPUParticles3D.new()      # leggera: 46 sbuffi, nessuna ombra ne' collisione
	fx.amount = 46
	fx.lifetime = 2.2
	fx.explosiveness = 0.25
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fx.emission_sphere_radius = 0.6
	fx.direction = Vector3.UP
	fx.spread = 180.0
	fx.flatness = 0.7
	fx.initial_velocity_min = 0.5
	fx.initial_velocity_max = 1.5
	fx.damping_min = 0.5
	fx.damping_max = 1.0
	fx.gravity = Vector3(0, 0.12, 0)
	fx.scale_amount_min = 1.0
	fx.scale_amount_max = 1.8
	fx.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	quad.material = _puff_mat()
	fx.mesh = quad
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.65, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)])
	fx.color_ramp = ramp
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fx)
	fx.position = Vector3(0, 0.35, 0)
	glow = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.12, 0.08)
	glow.light_energy = 1.3
	glow.omni_range = RADIUS + 0.5
	glow.shadow_enabled = false
	add_child(glow)
	glow.position = Vector3(0, 0.6, 0)

static var _mat: StandardMaterial3D

static func _puff_mat() -> StandardMaterial3D:
	if _mat == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var fn := FastNoiseLite.new()
		fn.seed = 71
		fn.frequency = 0.09
		for y in n:
			for x in n:
				var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
				var a := clampf((1.0 - d) * 1.5 + fn.get_noise_2d(x, y) * 0.6, 0.0, 1.0) * clampf((1.0 - d) * 3.0, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_mat.vertex_color_use_as_albedo = true
		_mat.albedo_color = Color(0.85, 0.08, 0.05, 0.85)
		_mat.albedo_texture = ImageTexture.create_from_image(img)
		_mat.proximity_fade_enabled = false
	return _mat

func _cloud(delta: float) -> void:
	cloud_t += delta
	tick_t -= delta
	var left := CLOUD_S - cloud_t
	glow.light_energy = 1.3 * clampf(left / 1.5, 0.0, 1.0)
	if left <= 0.0:
		fx.emitting = false
		if left <= -fx.lifetime:
			queue_free()
		return
	if tick_t <= 0.0:
		tick_t = TICK
		gas(get_tree(), global_position + Vector3(0, 0.3, 0))

## uccide i ragni piccoli entro RADIUS da c; torna quanti
static func gas(tree: SceneTree, c: Vector3) -> int:
	var pl := tree.get_first_node_in_group("player") as CharacterBody3D
	if pl == null:
		return 0
	var space := pl.get_world_3d().direct_space_state
	var killed := 0
	for n in tree.get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e == null or not e.kind in SMALL_KINDS or e.state == Enemy.S.DEAD:
			continue
		var p := e.global_position + Vector3(0, 0.25, 0)
		if p.distance_to(c) > RADIUS or not Grenade._open(space, pl, c, p, 0.3):
			continue
		e.set("hit_src", "gas")
		e.take_damage(9999, p)
		killed += 1
	for grp in ["climb_spiders", "flame_small"]:
		for n in tree.get_nodes_in_group(grp):
			var hb: StaticBody3D = (n as ClimbSpider).hitbox if n is ClimbSpider else n as StaticBody3D
			if hb == null or hb.collision_layer == 0:
				continue
			var hc := (hb.get_child(0) as Node3D).global_position
			if hc.distance_to(c) > RADIUS or not Grenade._open(space, pl, c, hc, 0.2):
				continue
			hb.call("take_damage", 9999, hc)
			killed += 1
	var cv: Object = GameState.convoy_node
	if cv != null and is_instance_valid(cv):
		killed += int(cv.call("gas_lab2", c, RADIUS))      # ragnetti liberi del laboratorio 2 (un solo MultiMesh)
	return killed
