extends Enemy
## Ragno SPUTATORE: vede l'eroe, si avvicina fino alla portata, si ferma, mira (si impenna) e lancia un getto lento di veleno
## che si schiva spostandosi. Un solo proiettile attivo. Valori: riga "spitter" di gamedata/enemies.txt.

const Rig := preload("res://scripts/enemy/spider_rig.gd")
const AIM := 0.8          # tempo di mira
const CD := 2.2
const SHOT_SPEED := 6.0

var shots := 0
var hits := 0
var shot: MeshInstance3D = null
var shot_v := Vector3.ZERO
var shot_left := 0.0

static func create(cv: Convoy, pl: Node3D) -> Enemy:
	var e: Enemy = load("res://scripts/enemy/spitter.gd").new()
	Rig.setup(e, "spitter", cv, pl, false, 0.5, 0.26)
	return e

func _physics_process_impl(delta: float) -> void:
	_shot_step(delta)
	velocity.x = 0.0
	velocity.z = 0.0
	if state != S.DEAD:
		state_t += delta
		attack_cd = maxf(0.0, attack_cd - delta)
		var tp := target.global_position if target != null else global_position
		var flat := Vector2(tp.x - global_position.x, tp.z - global_position.z).length()
		var sees := can_see()
		if sees:
			last_known = tp
			if state == S.IDLE or state == S.SEARCH:
				state = S.CHASE
				state_t = 0.0
				_alert()
		match state:
			S.SEARCH:
				if global_position.distance_to(last_known) > 1.0:
					_follow_path(last_known, speed * 0.6, delta)
				else:
					state = S.IDLE
			S.CHASE:
				if sees and flat < attack_range * 0.85:
					var d := tp - global_position
					rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 8.0))
					if attack_cd <= 0.0 and shot == null:
						state = S.ATTACK
						state_t = 0.0
						Sfx.play("rasp", -5.0, 1.5)
				else:
					_follow_path(last_known, speed, delta)
					if not sees and global_position.distance_to(last_known) < 1.0:
						state = S.IDLE
			S.ATTACK:
				var d2 := tp - global_position
				rotation.y = lerp_angle(rotation.y, atan2(-d2.x, -d2.z), minf(1.0, delta * 6.0))
				if state_t >= AIM:
					spit()
					attack_cd = CD
					state = S.CHASE
					state_t = 0.0
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.5
	separate()
	move_and_slide()

func spit() -> void:
	if target == null or shot != null or get_parent() == null:
		return
	var a := global_position + Vector3(0, 0.55, 0) - global_transform.basis.z * 0.25
	var b := target.global_position + Vector3(0, 1.0, 0)
	shot = MeshInstance3D.new()
	shot.name = "Veleno"
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 8
	sm.rings = 4
	shot.mesh = sm
	shot.material_override = Mats.emissive(Color(0.45, 0.9, 0.1), 1.6)
	get_parent().add_child(shot)
	shot.global_position = a
	shot_v = (b - a).normalized() * SHOT_SPEED
	shot_left = attack_range + 1.0
	shots += 1
	Sfx.play("splat", -8.0, 1.6)

## il getto viaggia in linea retta: colpisce l'eroe se lo sfiora, si ferma sui muri o a fine corsa
func _shot_step(delta: float) -> void:
	if shot == null:
		return
	var a := shot.global_position
	var b := a + shot_v * delta
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = [get_rid()]
	if target is CollisionObject3D:
		q.exclude = [get_rid(), (target as CollisionObject3D).get_rid()]
	var wall := get_world_3d().direct_space_state.intersect_ray(q)
	if wall.is_empty() and target != null:
		var tp := target.global_position
		if Vector2(b.x - tp.x, b.z - tp.z).length() < 0.4 and b.y > tp.y and b.y < tp.y + 1.8:
			hits += 1
			GameState.hurt(dmg)
			Sfx.play("hit", -3.0, 1.2)
			if target.has_method("shake"):
				target.shake(0.3)
			_end_shot(b)
			return
	shot_left -= SHOT_SPEED * delta
	if not wall.is_empty() or shot_left <= 0.0:
		_end_shot(a if wall.is_empty() else wall["position"])
		return
	shot.global_position = b

func _end_shot(at: Vector3) -> void:
	ClimbSpider.splat(get_parent(), at, Vector3.UP, 0.1)
	shot.queue_free()
	shot = null

func _exit_tree() -> void:
	if shot != null and is_instance_valid(shot):
		shot.queue_free()

func _physics_process(delta: float) -> void:
	_physics_process_impl(delta)
