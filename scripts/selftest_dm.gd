extends RefCounted
## L'eroe non resta incastrato contro casse e arredi delle gallerie (segnalazione a profondita' 19: cassa sul tratto in pendenza).
## Per ogni arredo solido di A e B l'eroe ci cammina contro da 8 lati, poi deve riuscire a venirne via in almeno una direzione.
## Giro completo degli arredi (diversi minuti): DAX_ONLY_DM=1 -- --selftest --level=1. Il selftest normale prova solo il punto segnalato.

const SPEED := 2.9
const DIRS := 8
const Unstick := preload("res://scripts/player/unstick.gd")

static func _walk(pl: CharacterBody3D, v: Vector3, n: int) -> void:
	var dt := pl.get_physics_process_delta_time()
	for i in n:
		pl.velocity = Vector3(v.x, -0.5 if pl.is_on_floor() else pl.velocity.y - 12.0 * dt, v.z)
		var before: Vector3 = pl.global_position
		pl.move_and_slide()
		Unstick.step(pl, before, v, dt)      # come in player.gd

static func _dir(i: int) -> Vector3:
	return Vector3(sin(i * TAU / DIRS), 0, cos(i * TAU / DIRS))

## spostamento orizzontale migliore ottenibile da qui (si ferma appena supera 0,5 m)
static func _escape(pl: CharacterBody3D) -> float:
	var p0: Vector3 = pl.global_position
	var best := 0.0
	for i in DIRS:
		_walk(pl, _dir(i) * SPEED, 20)
		best = maxf(best, Vector2(pl.global_position.x - p0.x, pl.global_position.z - p0.z).length())
		if best > 0.5:
			break
	return best

## la capsula, qui, e' gia' compenetrata in un arredo (non nella roccia)?
static func _inside_prop(pl: CharacterBody3D) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, pl.global_position + Vector3(0, 0.85, 0))
	q.exclude = [pl.get_rid()]
	for h in pl.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if not String(h["collider"].name).begins_with("Collisione"):
			return true
	return false

## arredi solidi vicini al pavimento di un tubo: [forma, tubo, s]
static func _props(level: Node) -> Array:
	var out: Array = []
	var stack: Array = [level]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not (n is CollisionShape3D and n.get_parent() is StaticBody3D):
			continue
		if String(n.get_parent().name).begins_with("Collisione") or (n as CollisionShape3D).disabled or (n.get_parent().collision_layer & 1) == 0:
			continue
		var p: Vector3 = (n as CollisionShape3D).global_position
		for tn in ["A", "B"]:
			var t: Tube = level.tubes[tn]
			var hit := -1.0
			var s := t.s0 + 2.0
			while s < t.s1 - 2.0:
				var q := t.floor_point(s, 0.0)
				if Vector2(p.x - q.x, p.z - q.z).length() < 6.0 and absf((p - q).dot(t.frame_at(s).basis.z)) < 0.3 and p.y - q.y > -0.5 and p.y - q.y < 1.8:
					hit = s
					break
				s += 0.5
			if hit >= 0.0:
				out.append([n, t, hit])
				break
	return out

static func _key(k: int, on: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()

## punto segnalato (profondita' 19, angolo della cassa a s=140 sul tratto in pendenza), coi tasti veri e il _physics_process del giocatore
static func _keys_test(st: Node, level: Node, pl: CharacterBody3D) -> void:
	var t: Tube = level.tubes["A"]
	var yaw: float = t.frame_at(140.5).basis.get_euler().y
	var moved: Array = []
	for k in [KEY_W, KEY_S, KEY_A, KEY_D]:
		pl.teleport(Vector3(-23.33613, -19.85205, -134.8315), yaw, 0.0)
		for i in 10: await st.get_tree().physics_frame
		var a: Vector3 = pl.global_position
		var shot := OS.get_environment("DAX_DM_SHOT")      # foto (serve lo schermo): prima e dopo ogni tasto
		if shot != "":
			pl.pitch = -0.85
			for i in 30: await st.get_tree().process_frame
			st.get_viewport().get_texture().get_image().save_png("%s/%s_prima.png" % [shot, OS.get_keycode_string(k)])
		_key(k, true)
		for i in 40: await st.get_tree().physics_frame
		_key(k, false)
		if shot != "":
			for i in 10: await st.get_tree().process_frame
			st.get_viewport().get_texture().get_image().save_png("%s/%s_dopo.png" % [shot, OS.get_keycode_string(k)])
		moved.append(snappedf(Vector2(pl.global_position.x - a.x, pl.global_position.z - a.z).length(), 0.01))
		for i in 5: await st.get_tree().physics_frame
	var free := 0
	for m in moved:
		if m > 0.3:
			free += 1
	st.check("profondita' 19, accanto alla cassa: coi tasti W S A D si viene via (spostamenti in m %s)" % str(moved), free >= 2)

## nel selftest completo: solo il punto segnalato (pochi secondi)
static func quick(st: Node, level: Node, pl: CharacterBody3D) -> void:
	await _keys_test(st, level, pl)
	pl.teleport(level.spawn_transform().origin, pl.yaw, 0.0)

static func run(st: Node, level: Node, pl: CharacterBody3D) -> void:
	await _keys_test(st, level, pl)
	await st.get_tree().physics_frame
	pl.set_physics_process(false)
	var props := _props(level)
	var bad: Dictionary = {}
	var tried := 0
	for pr in props:
		var cs: CollisionShape3D = pr[0]
		var t: Tube = pr[1]
		var c := cs.global_position
		var ext: AABB = cs.shape.get_debug_mesh().get_aabb()
		var half := maxf(ext.size.x, ext.size.z) * 0.5
		for a in 16:
			var away := Vector3(sin(a * TAU / 16.0), 0, cos(a * TAU / 16.0))
			for side in [-0.25, 0.0, 0.25]:
				var from: Vector3 = c + away * (half + 0.5) + away.cross(Vector3.UP) * side
				var s: float = pr[2]
				var best_s := s
				var bd := 1e9
				var k := -5.0
				while k <= 5.0:
					var q := t.floor_point(s + k, 0.0)
					var d := Vector2(from.x - q.x, from.z - q.z).length()
					if d < bd:
						bd = d
						best_s = s + k
					k += 0.25
				var f := t.frame_at(best_s)
				var x := (from - t.floor_point(best_s, 0.0)).dot(f.basis.x)
				if x > t.wr(best_s) - 0.35 or x < -(t.wl(best_s) - 0.35):
					continue
				pl.global_position = t.floor_point(best_s, x, 0.1)
				pl.velocity = Vector3.ZERO
				pl.set_meta("trail", [])
				if _inside_prop(pl):      # partenza dentro un arredo: a piedi non ci si arriva
					continue
				pl.force_update_transform()
				_walk(pl, Vector3.ZERO, 4)
				_walk(pl, -away * SPEED, 24)
				var at: Vector3 = pl.global_position
				tried += 1
				var e := _escape(pl)
				if e < 0.2:
					var key := "%s %s s=%.1f prof=%d" % [t.name, cs.get_parent().name, pr[2], int(-at.y)]
					if not bad.has(key):
						bad[key] = [at, 0]
					bad[key][1] += 1
	pl.set_physics_process(true)
	for key in bad:
		print("SELFTEST DM  incastro: ", key, " pos=", bad[key][0], " volte=", bad[key][1])
	print("SELFTEST DM  arredi provati=", props.size(), " avvicinamenti=", tried)
	st.check("gallerie: l'eroe non resta incastrato contro casse e arredi (%d arredi con incastro)" % bad.size(), bad.is_empty() and props.size() > 50 and tried > 500)
	pl.teleport(level.spawn_transform().origin, pl.yaw, 0.0)
