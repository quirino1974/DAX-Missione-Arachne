class_name Enemy
extends CharacterBody3D
## Nemico: vita, danno, vista (cono + linea di vista), udito (rumore degli spari), percorso A* sulla griglia del convoglio, animazioni procedurali.

const VisSmooth := preload("res://scripts/world/vis_smooth.gd")
const Detour := preload("res://scripts/enemy/detour.gd")      # Aggiramento fuori dalla griglia

enum S { IDLE, SEARCH, CHASE, ATTACK, WINDUP, CHARGE, STUN, DEAD }

var kind := "rat"
var hit_k := 0.0     # reazione al colpo: 1 al momento dell'impatto, poi decade
var hit_dir := 1.0
var hp := 4
var max_hp := 4
var speed := 4.2
var dmg := 8
var attack_range := 1.3
var attack_cd := 0.0
var sight := 22.0
var fov_cos := cos(deg_to_rad(70))
var state := S.IDLE
var rig: Dictionary
var grid: Convoy            # fornisce path()
var target: Node3D
var path: PackedVector3Array = PackedVector3Array()
var path_t := 0.0
var path_i := 0
var last_known := Vector3.ZERO
var heard := false
var anim_t := 0.0
var state_t := 0.0
var charge_dir := Vector3.ZERO
var frozen := false          # fermo (ex membro prima di voltarsi)
var turn_t := -1.0
var gravity := 14.0
signal died(e: Enemy)

const SPIDER_SCALE := 0.42
static var _table: Dictionary = {}

## tabella unica di bilanciamento: gamedata/enemies.csv, letta una volta sola
static func stats(k: String) -> Dictionary:
	if _table.is_empty():
		var f := FileAccess.open("res://gamedata/enemies.txt", FileAccess.READ)
		if f != null:
			f.get_line()
			while not f.eof_reached():
				var ln := f.get_line().strip_edges()
				if ln == "":
					continue
				var c := ln.split(",")
				if c.size() >= 6:
					_table[c[0]] = {"hp": int(c[1]), "speed": float(c[2]), "dmg": int(c[3]), "range": float(c[4]), "sight": float(c[5])}
	return _table.get(k, {})

static func make(k: String, g: Convoy, t: Node3D) -> Enemy:
	var e := Enemy.new()
	e.kind = k
	e.grid = g
	e.target = t
	e.name = k.capitalize()
	e.add_to_group("enemies")
	match k:
		"rat":
			e.rig = EModels.rat(1.0)
			e.hp = 5
			e.speed = 4.6
			e.dmg = 7
			e.attack_range = 1.15
			e.sight = 20.0
		"spider":
			e.rig = EModels.spider()
			(e.rig["rig"] as Node3D).scale = Vector3.ONE * SPIDER_SCALE
			for mi in (e.rig["rig"] as Node3D).find_children("*", "MeshInstance3D", true, false):      # LOD: oltre 32 m i pezzi del ragno non si disegnano
				(mi as MeshInstance3D).visibility_range_end = 8.0 if (mi as MeshInstance3D).mesh is SphereMesh else 32.0      # occhi solo entro 8 m   # grande come un gatto (corpo ~0,5 m, apertura zampe ~0,6 m)
			e.hp = 1
			e.speed = 4.0
			e.dmg = 5
			e.attack_range = 0.85
			e.sight = 18.0
		"exmember":
			e.rig = EModels.ex_member()
			e.hp = 4
			e.speed = 1.7
			e.dmg = 18
			e.attack_range = 1.3
			e.sight = 26.0
		"mutant":      # membro della spedizione americana infettato dai ragni: modello Blender con scheletro, vedi EModels.mutant
			e.rig = EModels.mutant(mut_variant)
			e.mut_variant_name = mut_variant
			mut_variant = ""
			e.mut_pace = randf_range(0.82, 1.2)      # passo diverso per ogni mutante
			e.mut_hit_rate = randf_range(1.35, 2.0)
			e.hp = 6
			e.speed = 2.3
			e.dmg = 14
			e.attack_range = 1.35
			e.sight = 26.0
	var st := stats(k)
	if not st.is_empty():
		e.hp = int(st["hp"])
		e.speed = float(st["speed"]) * (e.mut_pace if k == "mutant" else 1.0)
		e.dmg = int(st["dmg"])
		e.attack_range = float(st["range"])
		e.sight = float(st["sight"])
	e.max_hp = e.hp
	e.add_child(e.rig["rig"])
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	match k:
		"spider":
			sh.radius = 0.17
			sh.height = 0.4
			cs.position.y = 0.2
		"rat":
			sh.radius = 0.35
			sh.height = 0.8
			cs.position.y = 0.45
		_:
			sh.radius = 0.32
			sh.height = 1.8
			cs.position.y = 0.9
	cs.shape = sh
	e.add_child(cs)
	e.floor_snap_length = 0.5
	e.collision_mask = 1
	return e

func _ready() -> void:
	GameState.noise_made.connect(_on_noise)
	if kind == "exmember":
		frozen = true
	if Detour.is_small(self):      # Vedi separate
		for n in get_tree().get_nodes_in_group("enemies"):
			var o := n as Enemy
			if o != null and o != self and Detour.is_small(o):
				add_collision_exception_with(o)
				o.add_collision_exception_with(self)
	if rig.has("rig"):
		VisSmooth.attach(self, [rig["rig"]])      # Niente scatti fra un passo di fisica e l'altro

## origine dell'ultimo colpo, impostata da chi colpisce prima di take_damage: "" = eroe (arma in mano), "rex", "drone", "barrel", "nest"
var hit_src := ""
var pre_hit_state := 0

func take_damage(n: int, hit_pos := Vector3.ZERO) -> void:
	if state == S.DEAD:
		return
	if GameState.shot_dd:
		dd_death = true      # la morte (clip "death_dumdum" del mutante) dipende dal tipo di colpo
	if GameState.shot_dd and DumDum.hit(self, n, hit_pos):      # colpo dum dum: il ragno esplode, il mutante muore, gli altri danno alto
		return
	pre_hit_state = state
	hp -= n
	hit_k = 1.0
	hit_dir = -1.0 if randf() < 0.5 else 1.0
	Sfx.play("hit", -6.0, randf_range(0.6, 0.9))
	if not has_meta("in_flame"):      # Col fuoco niente sangue, ci sono le fiamme (flame_burn.gd)
		_blood(hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0, 0.5, 0))
	if frozen:
		frozen = false
		if seated:      # colpito da seduto: si alza subito
			seated = false
			stand_t = 1.0
			collision_mask = 1
	if state == S.IDLE or state == S.SEARCH:
		state = S.CHASE
	if (kind == "rat" or kind == "spider") and randf() < 0.5:
		Sfx.play("squeal", -6.0, randf_range(0.5, 0.8))
	if hp <= 0:
		_die()

func _blood(p: Vector3) -> void:
	var c := CPUParticles3D.new()
	c.amount = 8
	c.one_shot = true
	c.explosiveness = 1.0
	c.lifetime = 0.5
	c.direction = Vector3.UP
	c.spread = 60.0
	c.initial_velocity_min = 1.0
	c.initial_velocity_max = 2.2
	c.gravity = Vector3(0, -9.0, 0)
	var m := SphereMesh.new()
	m.radius = 0.02
	m.height = 0.04
	m.radial_segments = 4
	m.rings = 2
	c.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.03, 0.03)
	if preload("res://scripts/render/blood_fx.gd").reduced():      # reduced blood: a few dark specks, still a visible hit
		c.amount = 3
		mat.albedo_color = Color(0.07, 0.065, 0.06)
	c.material_override = mat
	get_parent().add_child(c)
	c.global_position = p
	c.emitting = true
	get_tree().create_timer(0.8).timeout.connect(c.queue_free)

func _die() -> void:
	state = S.DEAD
	state_t = 0.0
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 1
	GameState.score += 50 if kind == "rat" or kind == "spider" else 150
	GameState.changed.emit()
	if kind == "spider":      # eventi per gli obiettivi opzionali del diario (pista B): GameState.flags["rex_saved_dax"], ["spider_gun_kill"]
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		if hit_src == "rex":
			var near := pl != null and global_position.distance_to(pl.global_position) < 4.0
			if near or pre_hit_state == S.ATTACK or pre_hit_state == S.WINDUP or pre_hit_state == S.CHARGE:
				GameState.flags["rex_saved_dax"] = true
				GameState.flags["rex_saves"] = int(GameState.flags.get("rex_saves", 0)) + 1
		elif hit_src == "" and GameState.weapon != GameState.Weapon.DAGGER and GameState.weapon != GameState.Weapon.FLAME:
			GameState.flags["spider_gun_kill"] = true
			GameState.flags["spider_gun_kills"] = int(GameState.flags.get("spider_gun_kills", 0)) + 1
	Sfx.play("squeal" if kind == "rat" else "rasp", -4.0, 0.7)
	died.emit(self)

func _on_noise(pos: Vector3, loud: float) -> void:
	if state == S.DEAD or frozen:
		return
	if global_position.distance_to(pos) < loud and (state == S.IDLE or state == S.SEARCH):
		heard = true
		last_known = pos
		state = S.SEARCH

# ------------------------------------------------------------------ percezione
var _see_t := 0.0
var _see_cache := false

## la vista (raggio fisico) si ricalcola al massimo ogni 0.12 s: il risultato precedente vale nel mezzo
func can_see() -> bool:
	if target == null:
		return false
	var now := Time.get_ticks_msec() * 0.001
	if now - _see_t < 0.12:
		return _see_cache
	_see_t = now
	_see_cache = _can_see_raw()
	return _see_cache

func _can_see_raw() -> bool:
	var eye := global_position + Vector3(0, 0.7 if kind != "exmember" else 1.5, 0)
	var tp := target.global_position + Vector3(0, 1.2, 0)
	var d := tp - eye
	if d.length() > sight:
		return false
	var fwd := -global_transform.basis.z
	if fwd.dot(d.normalized()) < fov_cos and d.length() > 3.0:
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, tp)
	q.exclude = [get_rid(), target.get_rid()] if target is CollisionObject3D else [get_rid()]
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# ------------------------------------------------------------------ movimento
func _steer_to(p: Vector3, spd: float, delta: float) -> void:
	var d := p - global_position
	d.y = 0
	if d.length() < 0.05:
		velocity.x = 0
		velocity.z = 0
		return
	d = d.normalized()
	velocity.x = d.x * spd
	velocity.z = d.z * spd
	var want := atan2(-d.x, -d.z)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 8.0))

func _follow_path(goal: Vector3, spd: float, delta: float) -> void:
	path_t -= delta
	if path_t <= 0.0 or path.is_empty():
		path_t = 0.4 if (target == null or global_position.distance_to(target.global_position) < 20.0) else 1.2      # lontani: percorso ricalcolato di rado (tick ridotto)
		path = grid.path(global_position, goal)
		path_i = 0
	while path_i < path.size() - 1 and global_position.distance_to(path[path_i]) < 0.6:
		path_i += 1
	if path.is_empty():
		if Detour.is_small(self):
			_steer_around(goal, spd, delta)
		else:
			_steer_to(goal, spd, delta)
	else:
		_steer_to(path[mini(path_i, path.size() - 1)], spd, delta)

var det_t := 0.0
var det_i := 0
var det_pts := PackedVector3Array()
var det_len := 0.0      # da quanto si segue il piano attuale
var det_from := Vector3.ZERO
var det_esc := Vector3.ZERO
var det_esc_t := 0.0

## Fuori dalla griglia i nemici piccoli girano attorno agli arredi (prima andavano dritti e restavano fermi contro un banco)
func _steer_around(goal: Vector3, spd: float, delta: float) -> void:
	det_t -= delta
	if det_esc_t > 0.0:      # incastrato in un angolo tra due arredi: un attimo via dagli urti, poi si ricalcola
		det_esc_t -= delta
		_steer_to(global_position + det_esc, spd, delta)
		return
	if det_t <= 0.0:
		var stuck := det_len > 0.0 and det_len < 0.6 and global_position.distance_to(det_from) < spd * det_len * 0.15
		det_len = 0.0
		det_t = randf_range(0.3, 0.45)      # sfasati: le ricerche non cadono tutte nello stesso fotogramma
		det_from = global_position
		if stuck:
			det_esc = _away_from_hits()
			if det_esc != Vector3.ZERO:
				det_esc_t = 0.2
				det_t = 0.0
				return
		det_pts = Detour.plan(self, goal, attack_range)
		det_i = 0
	det_len += delta
	while det_i < det_pts.size() and Vector2(det_pts[det_i].x - global_position.x, det_pts[det_i].z - global_position.z).length() < 0.14:
		det_i += 1
		if det_i >= det_pts.size():
			det_t = 0.0      # percorso parziale finito: si ricalcola
	_steer_to(det_pts[det_i] if det_i < det_pts.size() else goal, spd, delta)

## bisettrice delle normali degli urti, ciascuna contata una volta (lo stesso arredo compare piu' volte)
func _away_from_hits() -> Vector3:
	var seen: Array[Vector3] = []
	var sum := Vector3.ZERO
	for k in get_slide_collision_count():
		var n := get_slide_collision(k).get_normal()
		if n.y >= 0.7:
			continue
		n = Vector3(n.x, 0.0, n.z).normalized()
		if seen.all(func(m): return m.dot(n) < 0.95):
			seen.append(n)
			sum += n
	return sum.normalized() if sum.length() > 0.1 else Vector3.ZERO

## Tra nemici piccoli niente urti fisici (si bloccavano in fila o a nodo contro un arredo), solo una spinta di lato che li distanzia
func separate() -> void:
	if state == S.IDLE or not Detour.is_small(self):
		return
	var push := Vector2.ZERO
	var r := Detour.radius(self)
	for n in get_tree().get_nodes_in_group("enemies"):
		var o := n as Enemy
		if o == null or o == self or not Detour.is_small(o):
			continue
		var d := Vector2(global_position.x - o.global_position.x, global_position.z - o.global_position.z)
		var want := r + Detour.radius(o)
		if d.length() >= want or absf(global_position.y - o.global_position.y) > 0.6:
			continue
		var away := d.normalized() if d.length() > 0.01 else Vector2.from_angle(float(get_instance_id() % 628) * 0.01)
		push += away * (1.0 - d.length() / want)
	if push == Vector2.ZERO:
		return
	push *= 1.6
	var v := Vector2(velocity.x, velocity.z)
	if v.length() > 0.1:      # la spinta non frena mai: resta solo la parte di lato o in avanti
		var vd := v.normalized()
		push -= vd * minf(0.0, push.dot(vd))
	velocity.x += push.x
	velocity.z += push.y

var _far_acc := 0.0

func _physics_process(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	if state != S.DEAD and target != null and global_position.distance_squared_to(target.global_position) > 900.0:
		# tick ridotto per i nemici a piu' di 30 m dal giocatore: un passo fisico ogni tre, con il delta accumulato
		_far_acc += delta
		if (Engine.get_physics_frames() + get_instance_id()) % 3 != 0:
			if not emerging and (velocity.x != 0.0 or velocity.z != 0.0):      # Si sposta a ogni passo (prima 20 scatti al secondo e un terzo della velocita')
				move_and_slide()
			return
		delta = _far_acc
		_far_acc = 0.0
	else:
		_far_acc = 0.0
	_physics_process_impl(delta)
	GameState.prof_add("en_phys", Time.get_ticks_usec() - _t0)

func _physics_process_impl(delta: float) -> void:
	if emerging:
		if state == S.DEAD:
			emerging = false
			collision_mask = 1
		else:
			_emerge_step(delta)
			return
	if state == S.DEAD:
		if not is_on_floor():
			velocity.y -= gravity * delta
		velocity.x = 0
		velocity.z = 0
		move_and_slide()
		return
	state_t += delta
	attack_cd = maxf(0.0, attack_cd - delta)
	var tp := target.global_position if target != null else global_position
	var dist := global_position.distance_to(tp)
	var flat := Vector2(tp.x - global_position.x, tp.z - global_position.z).length()
	velocity.x = 0
	velocity.z = 0
	if frozen:
		_physics_frozen(delta, flat)
	else:
		var sees := can_see()
		if sees:
			last_known = tp
			if state == S.IDLE or state == S.SEARCH:
				state = S.CHASE
				state_t = 0.0
				_alert()
		match state:
			S.IDLE:
				pass
			S.SEARCH:
				if global_position.distance_to(last_known) > 1.0:
					_follow_path(last_known, speed * 0.6, delta)
				else:
					state = S.IDLE
			S.CHASE:
				if flat < attack_range and absf(tp.y - global_position.y) < 1.8:
					state = S.ATTACK
					state_t = 0.0
				else:
					_follow_path(tp if sees else last_known, speed, delta)
					if not sees and global_position.distance_to(last_known) < 1.0:
						state = S.IDLE
			S.ATTACK:
				var d := tp - global_position
				rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 10.0))
				if state_t > 0.35 and attack_cd <= 0.0:
					attack_cd = 1.0 if kind != "rat" else 0.8
					mut_struck = true      # l'animazione del colpo del mutante e' al contatto in questo istante
					if flat < attack_range + 0.5:
						GameState.hurt(dmg)
						Sfx.play("hit", -2.0, 0.7)
						if target.has_method("shake"):
							target.shake(0.5)
				if state_t > 0.6:
					state = S.CHASE
					state_t = 0.0
			S.WINDUP:
				if state_t > 1.0:
					state = S.CHARGE
					state_t = 0.0
					Sfx.play("growl", -2.0, 0.6)
			S.CHARGE:
				velocity.x = charge_dir.x * 9.5
				velocity.z = charge_dir.z * 9.5
				rotation.y = lerp_angle(rotation.y, atan2(-charge_dir.x, -charge_dir.z), minf(1.0, delta * 10.0))
				if flat < 1.6 and attack_cd <= 0.0:
					attack_cd = 1.2
					GameState.hurt(dmg + 4)
					Sfx.play("hit", -1.0, 0.6)
					if target.has_method("shake"):
						target.shake(1.0)
					state = S.STUN
					state_t = 0.0
				elif state_t > 0.3 and get_slide_collision_count() > 0 and velocity.length() < 3.0:
					state = S.STUN
					state_t = 0.0
					Sfx.play("thud", 0.0)
					if target.has_method("shake") and dist < 18.0:
						target.shake(0.5)
				elif state_t > 1.6:
					state = S.CHASE
					state_t = 0.0
			S.STUN:
				if state_t > 1.8:
					state = S.CHASE
					state_t = 0.0
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.5
	separate()
	move_and_slide()

## ------------------------------------------------------------------ uscita da container e da fessure, morte dum dum, allarme anticipato
## USCITA: begin_emerge(da, a, durata) porta il nemico da `da` ad `a` (coordinate globali) senza collisioni, con la sua animazione di uscita
## (mutante: clip "emerge"; ragno: camminata), poi lo lascia all'IA (CHASE). Mentre esce non attacca ma si puo' colpire.
var emerging := false
var emerge_t := 0.0
var emerge_dur := 1.9
var emerge_from := Vector3.ZERO
var emerge_to := Vector3.ZERO
var emerge_win := Vector2(0.25, 0.85)      # frazione della durata in cui si sposta davvero
var dd_death := false                      # morto per un colpo dum dum (il mutante gioca "death_dumdum")

func begin_emerge(from_p: Vector3, to_p: Vector3, dur := 1.9, win := Vector2(0.25, 0.85)) -> void:
	emerging = true
	emerge_t = 0.0
	emerge_dur = dur
	emerge_from = from_p
	emerge_to = to_p
	emerge_win = win
	collision_mask = 0
	state = S.IDLE
	global_position = from_p
	var d := to_p - from_p
	d.y = 0.0
	if d.length() > 0.01:
		rotation.y = atan2(-d.x, -d.z)
	if is_in_group("incoming_hostile"):
		remove_from_group("incoming_hostile")
	if rig.has("ap"):
		_mut_clip = ""      # la clip "emerge" parte dal primo _anim_mutant

func _emerge_step(delta: float) -> void:
	emerge_t += delta
	var u := _sm((emerge_t / emerge_dur - emerge_win.x) / maxf(emerge_win.y - emerge_win.x, 0.01))
	var np := emerge_from.lerp(emerge_to, u)
	var mv := (np - global_position) / maxf(delta, 0.001)
	global_position = np
	velocity = Vector3(mv.x, 0.0, mv.z)
	if emerge_t >= emerge_dur:
		emerging = false
		collision_mask = 1
		velocity = Vector3.ZERO
		state = S.CHASE
		state_t = 0.0
		if target != null:
			last_known = target.global_position
		_alert()

## ALLARME ANTICIPATO (a cura del drone): chi sta per apparire si annuncia con Enemy.announce_incoming; i nodi del gruppo
## "hostile_watchers" (il drone) che hanno `on_hostile_incoming(kind, world_pos, eta_s, count)` vengono chiamati; l'elenco degli annunci
## ancora in corso e' in Enemy.incoming (kind, pos, eta_fine). Nessun effetto se nessuno ascolta.
static var incoming: Array = []
static func announce_incoming(tree: SceneTree, kind: String, pos: Vector3, eta: float, count := 1) -> void:
	incoming.append({"kind": kind, "pos": pos, "until": Time.get_ticks_msec() * 0.001 + eta, "count": count})
	if tree == null:
		return
	for w in tree.get_nodes_in_group("hostile_watchers"):
		if w.has_method("on_hostile_incoming"):
			w.call("on_hostile_incoming", kind, pos, eta, count)

## MORTE DUM DUM: da chiamare per un colpo a espansione. Il mutante muore con un colpo solo (clip "death_dumdum"), il ragno esplode
## (DumDum.explode) e gli altri ricevono danno alto. Equivale a take_damage con GameState.shot_dd vero, ma funziona anche da solo.
func kill_dumdum(hit_pos := Vector3.ZERO) -> void:
	if state == S.DEAD:
		return
	dd_death = true
	var was := GameState.shot_dd
	GameState.shot_dd = false
	take_damage(max_hp + 99, hit_pos)
	GameState.shot_dd = was

func _alert() -> void:
	match kind:
		"rat", "spider": Sfx.play("screech", -6.0, randf_range(1.0, 1.4))
		"spitter": Sfx.play("screech", -6.0, randf_range(0.8, 1.0))
		"hunter": Sfx.play("screech", -2.0, randf_range(0.55, 0.7))
		"mutant", "exmember": Sfx.play("growl", -2.0, randf_range(0.7, 0.95))
		_: Sfx.play("rasp", -3.0)

## ex membro: immobile, di spalle; quando il giocatore e' vicino (o dopo un colpo) si volta lentamente, poi avanza
func _physics_frozen(delta: float, flat: float) -> void:
	if seated or stand_t > 0.0:      # il mutante seduto e' comandato da MutantZones
		return
	if turn_t < 0.0:
		if flat < 15.0 and can_see_loose():
			turn_t = 0.0
	else:
		turn_t += delta
		var d := target.global_position - global_position
		var want := atan2(-d.x, -d.z)
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 0.7))
		if turn_t > 4.5:
			frozen = false
			state = S.CHASE
			Sfx.play("rasp", -2.0)
			GameState.say("MSG_BARREL")

func can_see_loose() -> bool:
	var eye := global_position + Vector3(0, 1.5, 0)
	var tp := target.global_position + Vector3(0, 1.2, 0)
	var q := PhysicsRayQueryParameters3D.create(eye, tp)
	q.exclude = [get_rid()]
	q.collision_mask = 1
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.is_empty() or h["collider"] == target

# ------------------------------------------------------------------ animazione
func _process(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_process_impl(delta)
	GameState.prof_add("en_proc", Time.get_ticks_usec() - _t0)

func _process_impl(delta: float) -> void:
	var sp := Vector2(velocity.x, velocity.z).length()
	anim_t += delta * (2.0 + sp * 1.6)
	hit_k = maxf(0.0, hit_k - delta * 3.5)
	var r := rig
	match kind:
		"rat": _anim_rat(r, sp, delta)
		"spider", "spitter", "hunter": _anim_spider(r, sp, delta)
		"mutant", "exmember": _anim_mutant(r, sp, delta)
		_: _anim_ex(r, sp, delta)

## camminata a tetrapodi: coppie di zampe alternate, anche che avanzano e ginocchia che si sollevano; corpo con peso (oscilla e si abbassa)
func _anim_spider(r: Dictionary, sp: float, delta: float) -> void:
	var body: Node3D = r["body"]
	var legs: Array = r["legs"]
	var abd: Node3D = r["abd"]
	var fangs: Array = r["fangs"]
	if state == S.DEAD:
		body.rotation.z = lerpf(body.rotation.z, PI, minf(1.0, delta * 3.0))
		body.position.y = lerpf(body.position.y, 0.35, minf(1.0, delta * 3.0))
		dead_t += delta
		for l in legs:     # zampe che si ripiegano verso il corpo, una alla volta (ritardo e piega diversi per zampa), niente blocco unico
			var hp := l as Node3D
			var kn: Node3D = hp.get_meta("knee")
			var fm: Node3D = hp.get_meta("fem")
			var sd: float = hp.get_meta("side")
			var ix: int = hp.get_meta("idx")
			var jit := sin(float(ix) * 2.3 + sd * 1.7)
			var go := clampf((dead_t - 0.12 * float(ix) - 0.05 * (1.0 if sd > 0.0 else 0.0)) * 2.5, 0.0, 1.0)
			var kk := minf(1.0, delta * (2.0 + 2.0 * go))
			fm.rotation.z = lerpf(fm.rotation.z, -sd * (2.35 + 0.3 * jit), kk * go)
			kn.rotation.z = lerpf(kn.rotation.z, -sd * (1.5 + 0.35 * jit), kk * go)
			hp.rotation.y = lerpf(hp.rotation.y, float(hp.get_meta("base_yaw")) * 0.6, kk * go)
		return
	if _spider_detail():
		_anim_spider_ik(r, sp, delta)
		return
	gait = null
	var moving := sp > 0.4
	var ph := anim_t * 1.8
	for l in legs:
		var hip := l as Node3D
		var sd: float = hip.get_meta("side")
		var i: int = hip.get_meta("idx")
		var q := ph + (PI if (i + (0 if sd > 0 else 1)) % 2 == 0 else 0.0)
		var swing := sin(q)
		var lift := maxf(0.0, cos(q))
		var kn: Node3D = hip.get_meta("knee")
		var fem: Node3D = hip.get_meta("fem")
		hip.rotation.y = sd * (0.75 - i * 0.5) + (swing * 0.3 if moving else sin(anim_t * 0.4 + i) * 0.03)
		fem.rotation.z = -sd * (1.05 + (lift * 0.35 if moving else 0.0))
		kn.rotation.z = -sd * (1.6 - (lift * 0.4 if moving else 0.0))
	body.position.y = 0.5 - (0.03 if moving else 0.0) + sin(ph * 2.0) * (0.015 if moving else 0.008) - hit_k * 0.07
	body.rotation.z = sin(ph) * (0.04 if moving else 0.0) + hit_k * hit_dir * 0.18
	body.rotation.x = hit_k * 0.3
	if hit_k > 0.0:   # le zampe si contraggono al colpo
		for l in legs:
			var kn2: Node3D = (l as Node3D).get_meta("knee")
			var sd2: float = (l as Node3D).get_meta("side")
			kn2.rotation.z -= sd2 * hit_k * 0.45
	for f in fangs:
		(f as Node3D).rotation.x = -hit_k * 0.5
	abd.rotation.x = sin(anim_t * 0.6) * 0.04 + (0.15 if state == S.ATTACK else 0.0)
	if state == S.ATTACK:
		var k := clampf(state_t / 0.35, 0.0, 1.0)
		body.rotation.x = -0.4 * sin(k * PI)
		for l in legs:   # le zampe anteriori si sollevano nell'assalto
			var hp0 := l as Node3D
			if int(hp0.get_meta("idx")) == 0:
				(hp0.get_meta("fem") as Node3D).rotation.z -= float(hp0.get_meta("side")) * -0.6 * sin(k * PI)
		body.position.z = -0.35 * sin(k * PI)
		for f in fangs:
			(f as Node3D).rotation.x = -0.6 * sin(k * PI)
	else:
		body.position.z = 0.0

## LOD dei ragni: al massimo SPIDER_DETAIL_MAX ragni vicini al giocatore (entro SPIDER_DETAIL_DIST) usano IK completa;
## gli altri la vecchia camminata a seno, molto piu' leggera. Classifica ricalcolata ogni mezzo secondo.
const SPIDER_DETAIL_MAX := 6
const SPIDER_DETAIL_DIST := 14.0
static var _detail_ids: Dictionary = {}
static var _detail_t := -1.0
var gait: SpiderGait = null
static var spider_detail_count := 0

func _spider_detail() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _detail_t > 0.5 or now < _detail_t:
		_detail_t = now
		_detail_ids.clear()
		var cands: Array = []
		var tr := get_tree()
		if tr != null and target != null:
			for n in tr.get_nodes_in_group("enemies"):
				var en := n as Enemy
				if en == null or not en.kind in ["spider", "spitter", "hunter"] or en.state == S.DEAD:
					continue
				var dd := en.global_position.distance_to(target.global_position)
				if dd < SPIDER_DETAIL_DIST:
					cands.append([dd, en.get_instance_id()])
			cands.sort_custom(func(a, b): return a[0] < b[0])
			for k in mini(SPIDER_DETAIL_MAX, cands.size()):
				_detail_ids[cands[k][1]] = true
		spider_detail_count = _detail_ids.size()
	return _detail_ids.has(get_instance_id())

func _anim_spider_ik(r: Dictionary, sp: float, delta: float) -> void:
	var body: Node3D = r["body"]
	var legs: Array = r["legs"]
	var abd: Node3D = r["abd"]
	var fangs: Array = r["fangs"]
	if gait == null:
		gait = SpiderGait.new()
		gait.setup(r["rig"], body, legs, [get_rid()])
	var atk := state == S.ATTACK
	var k := clampf(state_t / 0.35, 0.0, 1.0) if atk else 0.0
	gait.update(delta, 1 if atk else 0, k)
	var moving := sp > 0.4
	var ph := anim_t * 1.8
	body.position.y = 0.5 - gait.dip - (0.03 if moving else 0.0) + sin(anim_t * 0.9) * 0.008 - hit_k * 0.07
	body.rotation.z = gait.sway + hit_k * hit_dir * 0.18
	body.rotation.x = hit_k * 0.3
	for f in fangs:
		(f as Node3D).rotation.x = -hit_k * 0.5
	abd.rotation.x = sin(anim_t * 0.6) * 0.04 + (0.15 if atk else 0.0)
	if atk:
		body.rotation.x = -0.4 * sin(k * PI)
		body.position.z = -0.35 * sin(k * PI)
		for f in fangs:
			(f as Node3D).rotation.x = -0.6 * sin(k * PI)
		body.position.y += 0.45 * sin(k * PI)      # salto d'attacco: il corpo si stacca, le zampe posteriori si raccolgono, le anteriori si sollevano
	else:
		body.position.z = 0.0

func _anim_rat(r: Dictionary, sp: float, delta: float) -> void:
	var body: Node3D = r["body"]
	var legs: Array = r["legs"]
	if state == S.DEAD:
		body.rotation.z = lerpf(body.rotation.z, PI * 0.85, minf(1.0, delta * 6.0))
		body.position.y = lerpf(body.position.y, 0.2, minf(1.0, delta * 6.0))
		return
	var ph := anim_t * 1.6
	for i in 4:
		(legs[i] as Node3D).rotation.x = sin(ph + (0.0 if i % 3 == 0 else PI)) * (0.9 if sp > 0.5 else 0.05)
	body.position.y = 0.38 + absf(sin(ph)) * 0.05 * (1.0 if sp > 0.5 else 0.0)
	body.rotation.x = 0.0
	var tail: Array = r["tail"]
	for i in tail.size():
		(tail[i] as Node3D).rotation.y = sin(anim_t * 0.9 - i * 0.7) * 0.35
	var jaw: Node3D = r["jaw"]
	jaw.rotation.x = 0.0
	if state == S.ATTACK:
		var k := clampf(state_t / 0.35, 0.0, 1.0)
		body.rotation.x = -0.35 * sin(k * PI)
		body.position.z = -0.25 * sin(k * PI)
		jaw.rotation.x = 0.7 * sin(k * PI * 2.0)
	else:
		body.position.z = 0.0

var dead_t := 0.0
static func _sm(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)

## morte in tre tempi: le ginocchia cedono con le braccia in avanti, il busto si piega e crolla all'indietro, poi gli arti si assestano
## (una gamba piu' piegata dell'altra, braccia aperte, testa reclinata); il lato dipende dall'istanza. Niente rotazione rigida del manichino.
func _anim_ex_death(r: Dictionary, delta: float) -> void:
	dead_t += delta
	var t := dead_t
	var side := 1.0 if (get_instance_id() % 2) == 0 else -1.0
	var legs: Array = r["legs"]
	var arms: Array = r["arms"]
	var elbows: Array = r.get("elbows", [])
	var knees: Array = r.get("knees", [])
	var body: Node3D = r["body"]
	var head: Node3D = r["head"]
	var chest: Node3D = r["chest"]
	var u1 := _sm(t / 0.32)                    # cedimento
	var u2 := _sm((t - 0.18) / 0.5)            # caduta
	var u3 := _sm((t - 0.65) / 0.5)            # assestamento
	var bounce := 0.04 * sin(clampf((t - 0.62) * 9.0, 0.0, PI)) * (1.0 - u3)
	body.position.y = lerpf(lerpf(0.95, 0.58, u1), 0.2, u2) + bounce
	body.rotation.x = lerpf(-0.35 * u1, 1.5, u2) - 0.05 * u3
	body.rotation.z = side * 0.35 * u2 * (1.0 - 0.5 * u3)
	body.rotation.y = side * 0.25 * u2
	chest.rotation.x = lerpf(0.42, 0.9, u1) * (1.0 - u2) + lerpf(0.0, -0.1, u3) * u2
	chest.rotation.z = lerpf(0.1, side * 0.2, u2)
	head.rotation.x = lerpf(lerpf(0.3, 0.7, u1), -0.35, u2)
	head.rotation.z = lerpf(0.2, side * 0.55, u2)
	head.rotation.y = side * 0.4 * u2
	for i in 2:
		var sgn := -1.0 if i == 0 else 1.0
		var arm: Node3D = arms[i]
		# braccia in avanti per istinto, poi cadono: una verso l'esterno, l'altra sul petto
		arm.rotation.x = lerpf(lerpf(-0.25, -0.95, u1), 0.25 + 0.2 * i * side, u2)
		arm.rotation.z = lerpf(sgn * 0.12, sgn * (0.85 if (i == 0) == (side > 0.0) else 0.3), u2)
		if i < elbows.size():
			(elbows[i] as Node3D).rotation.x = lerpf(-0.5, -0.4 - 0.5 * float(i), u1) - 0.3 * u2 * (1.0 if i == 0 else 0.4)
		var leg: Node3D = legs[i]
		var bent := (i == 0) == (side > 0.0)
		leg.rotation.x = lerpf(0.95 * u1, 0.1 if not bent else 0.55, u2)
		leg.rotation.z = sgn * 0.22 * u2
		if i < knees.size():
			(knees[i] as Node3D).rotation.x = lerpf(-1.4 * u1, -0.25 if not bent else -1.0, u2)

## mutante: clip Blender (idle, walk, run, attack, emerge, death, death_dumdum) con passaggi sfumati; la velocita' di camminata segue il movimento reale
var _mut_clip := ""
static var mut_variant := ""              # variante del prossimo mutante creato (si imposta subito prima di _spawn, poi torna vuota)
var mut_variant_name := ""
var mut_pace := 1.0
var mut_hit_rate := 1.7
var stand_t := 0.0                        # >0 mentre si alza dalla sedia (clip "stand")
var seated := false                       # Seduto di spalle e immobile (clip "sit")
var _mut_growl := 4.0
func _mut_play(ap: AnimationPlayer, clip: String, spd: float, blend := 0.2) -> void:
	if _mut_clip != clip:
		var gait_pos := -1.0      # corsa e carica hanno lo stesso passo: si cambia senza ripartire da capo
		if (clip == "run" and _mut_clip == "rush") or (clip == "rush" and _mut_clip == "run"):
			gait_pos = ap.current_animation_position
		_mut_clip = clip
		ap.play(clip, blend)
		if gait_pos >= 0.0:
			ap.seek(gait_pos)
	ap.speed_scale = spd

## Colpo: il contatto della clip (MUT_CONTACT secondi) cade nell'istante del danno deciso dalla fisica, che non cambia.
const MUT_CONTACT := 0.4
const MUT_ATTACKS: Array[String] = ["attack", "attack_b", "attack_c"]
const MUT_WALK_V := 1.7      # velocita' a cui i piedi delle clip non scivolano (tools/blender/mutant_anim.py)
const MUT_RUN_V := 2.5
var mut_struck := false
var _mut_swing := false
var _mut_last_atk := ""
var _mut_hk := 0.0

## secondi mancanti al prossimo danno, con le stesse regole dello stato ATTACK (finestra 0,35-0,6 s, ricarica attack_cd)
static func mut_hit_eta(st: float, cd: float) -> float:
	var h := maxf(0.35 - st, cd)
	if st + h <= 0.61:
		return maxf(h, 0.0)
	var w := maxf(0.6 - st, 0.0) + 1.0 / 60.0
	for i in 3:
		h = maxf(0.35, cd - w)
		if h <= 0.61:
			break
		w += 0.6 + 2.0 / 60.0
	return w + h

func _anim_mutant(r: Dictionary, sp: float, delta: float) -> void:
	var ap: AnimationPlayer = r["ap"]
	var fl: SkeletonModifier3D = r.get("flinch")
	if state == S.DEAD:
		if fl != null:
			fl.active = false
		if not _mut_clip.begins_with("death"):
			_mut_clip = "death_dumdum" if dd_death else ("death_b" if get_instance_id() % 3 == 0 else "death")
			ap.play(_mut_clip, 0.14)
			ap.speed_scale = 1.0
		return
	if hit_k > _mut_hk and fl != null:
		fl.call("kick", hit_dir)
	_mut_hk = hit_k
	if emerging:
		_mut_play(ap, "emerge", 1.0, 0.0)
		return
	if seated:
		_mut_play(ap, "sit", 1.0, 0.1)
		return
	if stand_t > 0.0:
		stand_t -= delta
		_mut_play(ap, "stand", 1.0, 0.1)
		return
	var flat := 99.0
	if target != null:
		flat = Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z).length()
	# tra un colpo e l'altro la fisica passa un istante da CHASE: se la preda e' a tiro il mutante resta in guardia
	var engaged := state == S.ATTACK or (state == S.CHASE and sp <= 0.25 and flat < attack_range + 0.3 and (_mut_clip == "guard" or MUT_ATTACKS.has(_mut_clip)))
	if engaged:
		_mut_attack(ap)
		return
	_mut_swing = false
	mut_struck = false
	# la velocita' dell'animazione segue la velocita' reale e la taglia del mutante: i piedi non pattinano
	var sc := (r["rig"] as Node3D).scale.z
	if sp > 1.8:
		var charge := state == S.CHASE and flat < attack_range + 1.8      # carica: artigli protesi nell'ultimo tratto
		_mut_play(ap, "rush" if charge else "run", clampf(sp / (MUT_RUN_V * sc), 0.6, 1.5), 0.22)
	elif sp > 0.25:
		_mut_play(ap, "walk", clampf(sp / (MUT_WALK_V * sc), 0.4, 1.6), 0.25)
	else:
		_mut_play(ap, "idle", 1.0, 0.25)
	if state == S.CHASE and target != null and not frozen:      # ringhi ogni tanto durante l'inseguimento
		_mut_growl -= delta
		if _mut_growl <= 0.0:
			_mut_growl = randf_range(4.0, 8.0)
			if global_position.distance_to(target.global_position) < 22.0:
				Sfx.play("growl", -9.0, randf_range(0.65, 0.95))

func _mut_attack(ap: AnimationPlayer) -> void:
	var in_clip := MUT_ATTACKS.has(_mut_clip) and ap.current_animation == _mut_clip      # a clip finita current_animation e' vuota
	var pos := ap.current_animation_position if in_clip else 99.0
	if mut_struck:      # il danno e' adesso
		mut_struck = false
		_mut_swing = false
		if pos >= 99.0:
			_mut_start_swing(ap, MUT_CONTACT, 1.0)
		else:
			if pos < MUT_CONTACT:
				ap.seek(MUT_CONTACT)
			ap.speed_scale = 1.0
		return
	var eta := mut_hit_eta(state_t, attack_cd)
	if _mut_swing:
		if pos < MUT_CONTACT and eta < 0.7:      # tempo giusto per arrivare al contatto insieme al danno
			ap.speed_scale = clampf((MUT_CONTACT - pos) / maxf(eta, 0.02), 0.3, 2.0)
		else:
			_mut_swing = false
			ap.speed_scale = 1.0
		return
	if state == S.ATTACK and eta <= MUT_CONTACT + 0.02 and (pos >= 99.0 or pos > 0.75):
		var start := maxf(0.0, MUT_CONTACT - eta * 1.15)
		_mut_start_swing(ap, start, clampf((MUT_CONTACT - start) / maxf(eta, 0.02), 0.5, 1.6))
		_mut_swing = true
	elif pos >= 99.0:
		_mut_play(ap, "guard", 1.0, 0.2)

## un colpo diverso dal precedente
func _mut_start_swing(ap: AnimationPlayer, from: float, spd: float) -> void:
	var opts := MUT_ATTACKS.duplicate()
	opts.erase(_mut_last_atk)
	_mut_last_atk = opts[randi() % opts.size()]
	_mut_clip = _mut_last_atk
	ap.play(_mut_clip, 0.12)
	ap.seek(from)
	ap.speed_scale = spd

func _anim_ex(r: Dictionary, sp: float, delta: float) -> void:
	var legs: Array = r["legs"]
	var arms: Array = r["arms"]
	var body: Node3D = r["body"]
	var head: Node3D = r["head"]
	var chest: Node3D = r["chest"]
	var elbows: Array = r.get("elbows", [])
	if state == S.DEAD:
		_anim_ex_death(r, delta)
		return
	var moving := sp > 0.3
	var ph := anim_t * 0.9
	for i in 2:   # passo trascinato: una gamba si porta dietro il peso
		(legs[i] as Node3D).rotation.x = sin(ph + PI * i) * (0.55 if moving else 0.0)
		(arms[i] as Node3D).rotation.x = -0.25 + sin(ph + PI * i + PI) * (0.3 if moving else 0.04)
		(arms[i] as Node3D).rotation.z = (-1.0 if i == 0 else 1.0) * (0.12 + (0.05 * sin(anim_t * 0.5 + i) if not moving else 0.0))
		if i < elbows.size():
			(elbows[i] as Node3D).rotation.x = -0.5 - (0.25 if i == 1 else 0.0) + sin(ph + PI * i) * 0.12
	
	body.position.y = 0.95 + absf(sin(ph)) * 0.035 * (1.0 if moving else 0.0)
	body.rotation.z = sin(ph) * (0.07 if moving else 0.0)
	chest.rotation.x = 0.42 + sin(ph * 2.0) * (0.04 if moving else 0.0) + hit_k * -0.45
	chest.rotation.z = 0.1 + hit_k * hit_dir * 0.2 + sin(ph) * (0.06 if moving else 0.0)
	head.rotation.x = 0.3 + hit_k * 0.5
	head.rotation.z = 0.2 + sin(anim_t * 0.37) * 0.12 + hit_k * hit_dir * 0.4
	head.rotation.y = sin(anim_t * 0.23) * 0.15
	if hit_k > 0.0:
		for i in 2:
			(arms[i] as Node3D).rotation.x += hit_k * 0.7
	if state == S.ATTACK:   # slancio in avanti con le braccia ad artiglio
		var k := clampf(state_t / 0.35, 0.0, 1.0)
		chest.rotation.x += 0.35 * sin(k * PI)
		head.rotation.x += 0.3 * sin(k * PI)
		for i in 2:
			(arms[i] as Node3D).rotation.x = -1.35 * sin(k * PI) + 0.1
		if elbows.size() == 2:
			(elbows[1] as Node3D).rotation.x = -0.2 * sin(k * PI) - 0.4
