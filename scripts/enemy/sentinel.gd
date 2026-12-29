extends Enemy
## Sentinella russa: droide cingolato della base (tools/blender/sentinel.py). Pattuglia fra due punti; se vede l'eroe si avvicina,
## si ferma, carica (occhio da arancio a rosso, ronzio) e spara una scarica elettrica: si evita uscendo dalla vista. Perso di vista torna alla ronda.
## Posizioni in BaseThreats. Uso: `Sentinel.create(convoy, eroe, a, b)` (preload di questo file), a e b in coordinate globali.

const PATH := "res://assets/models/creatures/sentinel.glb"
const FIRE_RANGE := 7.0
const FIRE_CHARGE := 0.8
const FIRE_CD := 1.8
const LEASH := 8.0      # non si allontana oltre questa distanza dalla ronda: non va a fermarsi in porte e scale

var home_a := Vector3.ZERO
var home_b := Vector3.ZERO
var goal_b := true
var wait_t := 0.0
var lost_t := 0.0
var shots := 0
var head: Node3D
var eye_m: StandardMaterial3D
var lamp_m: StandardMaterial3D
var beam: MeshInstance3D
var beam_t := 0.0

static func create(cv: Convoy, pl: Node3D, a: Vector3, b: Vector3) -> Enemy:
	var e: Enemy = load("res://scripts/enemy/sentinel.gd").new()
	e.call("_setup", cv, pl, a, b)
	return e

func _setup(cv: Convoy, pl: Node3D, a: Vector3, b: Vector3) -> void:
	kind = "sentinel"
	grid = cv
	target = pl
	name = "Sentinella"
	add_to_group("enemies")
	set_meta("hostile_noticed", true)      # macchina: niente avviso "forma di vita ostile"
	home_a = a
	home_b = b
	var st := Enemy.stats("sentinel")
	hp = int(st.get("hp", 10))
	max_hp = hp
	speed = float(st.get("speed", 1.8))
	dmg = int(st.get("dmg", 10))
	attack_range = float(st.get("range", FIRE_RANGE))
	sight = float(st.get("sight", 16.0))
	var root := Node3D.new()
	root.name = "Droide"
	var inst := (load(PATH) as PackedScene).instantiate() as Node3D
	root.add_child(inst)
	head = inst.find_child("testa", true, false) as Node3D
	for n in [["occhio", true], ["spia", false]]:
		var mi := inst.find_child(String(n[0]), true, false) as MeshInstance3D
		var m := mi.get_active_material(0).duplicate() as StandardMaterial3D
		mi.set_surface_override_material(0, m)
		if bool(n[1]):
			eye_m = m
		else:
			lamp_m = m
	for mi2 in inst.find_children("*", "MeshInstance3D", true, false):
		(mi2 as MeshInstance3D).visibility_range_end = 45.0
	rig = {"rig": root}
	add_child(root)
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.36
	sh.height = 1.5
	cs.shape = sh
	cs.position.y = 0.75
	add_child(cs)
	beam = MeshInstance3D.new()
	beam.name = "Scarica"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.025, 1.0)
	beam.mesh = bm
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.albedo_color = Color(0.7, 0.9, 1.0)
	beam.material_override = em
	beam.top_level = true
	beam.visible = false
	add_child(beam)
	floor_snap_length = 0.5
	collision_mask = 1

func _alert() -> void:
	Sfx.play("static", -6.0, 1.5)

func _blood(p: Vector3) -> void:      # niente sangue: scintille
	_sparks(p, 8)

func _sparks(p: Vector3, n: int) -> void:
	if get_parent() == null:
		return
	var fx := CPUParticles3D.new()
	fx.amount = n
	fx.one_shot = true
	fx.explosiveness = 1.0
	fx.lifetime = 0.4
	fx.direction = Vector3.UP
	fx.spread = 80.0
	fx.initial_velocity_min = 1.0
	fx.initial_velocity_max = 2.6
	var q := BoxMesh.new()
	q.size = Vector3.ONE * 0.022
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.75, 0.25)
	q.material = m
	fx.mesh = q
	get_parent().add_child(fx)
	fx.global_position = p
	fx.emitting = true
	get_tree().create_timer(1.0).timeout.connect(fx.queue_free)

func _die() -> void:
	state = S.DEAD
	state_t = 0.0
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 1
	beam.visible = false
	GameState.score += 150
	GameState.changed.emit()
	eye_m.emission_enabled = false
	eye_m.albedo_color = Color(0.03, 0.03, 0.03)
	lamp_m.emission_enabled = false
	lamp_m.albedo_color = Color(0.05, 0.02, 0.01)
	_sparks(global_position + Vector3(0, 1.2, 0), 24)
	Sfx.play("clang", -4.0, 0.7)
	died.emit(self)

## linea di tiro: dall'occhio al petto dell'eroe senza muri (ignora cono e distanza)
func _clear_shot() -> bool:
	if target == null:
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.2, 0), target.global_position + Vector3(0, 1.2, 0))
	q.exclude = [get_rid(), (target as CollisionObject3D).get_rid()]
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _face(p: Vector3, k: float, delta: float) -> void:
	var d := p - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * k))

func _home_dist() -> float:
	var p := global_position
	return p.distance_to(Geometry3D.get_closest_point_to_segment(p, home_a, home_b))

func _physics_process_impl(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if state == S.DEAD:
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		return
	state_t += delta
	attack_cd = maxf(0.0, attack_cd - delta)
	var tp := target.global_position if target != null else global_position
	var flat := Vector2(tp.x - global_position.x, tp.z - global_position.z).length()
	var sees := can_see()
	if sees:
		last_known = tp
		lost_t = 0.0
		if state == S.IDLE or state == S.SEARCH:
			state = S.CHASE
			state_t = 0.0
			_alert()
	match state:
		S.IDLE:      # ronda
			if wait_t > 0.0:
				wait_t -= delta
			else:
				var g := home_b if goal_b else home_a
				if Vector2(g.x - global_position.x, g.z - global_position.z).length() < 0.3:
					goal_b = not goal_b
					wait_t = 1.5
				else:
					_steer_to(g, speed * 0.55, delta)
		S.SEARCH:      # colpo sentito o bersaglio perso: si gira verso il rumore, poi torna alla ronda
			_face(last_known, 3.0, delta)
			lost_t += delta
			if lost_t > 4.0:
				state = S.IDLE
		S.CHASE:
			_face(last_known, 6.0, delta)
			if sees and flat < FIRE_RANGE and attack_cd <= 0.0:
				state = S.ATTACK
				state_t = 0.0
				Sfx.play("static", -4.0, 0.6)
			elif flat > FIRE_RANGE * 0.7 and _home_dist() < LEASH:
				_steer_to(last_known, speed, delta)
			if not sees:
				lost_t += delta
				if lost_t > 4.0:
					state = S.IDLE
		S.ATTACK:
			_face(tp, 5.0, delta)
			if state_t >= FIRE_CHARGE:
				_fire()
				attack_cd = FIRE_CD
				state = S.CHASE
				state_t = 0.0
		_:
			state = S.CHASE
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.5
	move_and_slide()

func _fire() -> void:
	if not _clear_shot() or target.global_position.distance_to(global_position) > FIRE_RANGE + 1.0:
		return
	shots += 1
	var a := global_position + global_transform.basis * Vector3(0.32, 0.7, -0.55)
	var b := target.global_position + Vector3(0, 1.0, 0)
	beam.global_transform = Transform3D(Basis.looking_at(b - a), (a + b) * 0.5)
	beam.scale = Vector3(1.0, 1.0, a.distance_to(b))
	beam.visible = true
	beam_t = 0.15
	GameState.hurt(dmg)
	Sfx.play("hit", -2.0, 1.6)
	if target.has_method("shake"):
		target.shake(0.4)

func _process_impl(delta: float) -> void:
	hit_k = maxf(0.0, hit_k - delta * 3.5)
	var root: Node3D = rig["rig"]
	if state == S.DEAD:      # si accascia di lato e la testa cade in avanti
		dead_t += delta
		var k := _sm(dead_t / 0.8)
		root.rotation.z = 0.16 * k
		head.rotation.x = -0.55 * k
		return
	anim_t += delta
	if beam_t > 0.0:
		beam_t -= delta
		beam.visible = beam_t > 0.0
	var moving := Vector2(velocity.x, velocity.z).length() > 0.05
	root.position.y = absf(sin(anim_t * 22.0)) * 0.006 if moving else 0.0      # vibrazione dei cingoli
	root.rotation.z = hit_dir * hit_k * 0.08
	head.rotation.y = sin(anim_t * 0.9) * 0.8 if state == S.IDLE else lerp_angle(head.rotation.y, 0.0, minf(1.0, delta * 8.0))
	var hot := state == S.ATTACK
	var col := Color(1.0, 0.05, 0.02) if hot else (Color(1.0, 0.2, 0.02) if state == S.CHASE else Color(1.0, 0.55, 0.02))
	eye_m.albedo_color = col
	eye_m.emission = col
	eye_m.emission_energy_multiplier = 3.0 + (5.0 * state_t / FIRE_CHARGE if hot else 0.0)
	lamp_m.emission_energy_multiplier = 2.5 if (state != S.IDLE and fmod(anim_t, 0.4) < 0.2) else 0.4
