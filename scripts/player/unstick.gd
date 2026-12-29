extends RefCounted
## Sblocco dell'eroe incastrato contro casse e arredi (segnalazione "profondita' 19"). Se la capsula parte a filo o dentro un solido
## (sui tratti in pendenza il pavimento la spinge contro la cassa; due arredi accostati la stringono) il motore fisico azzera il movimento in OGNI
## direzione. Se c'e' un comando, l'eroe non si sposta e non puo' muoversi da NESSUNA parte, lo si porta nel punto libero piu' vicino.

const LIFTS := [0.06, 0.18, 0.35]                        # il punto libero si cerca un po' sopra il pavimento irregolare; poi si riappoggia
const RADII := [0.03, 0.07, 0.12, 0.2, 0.3, 0.45, 0.65, 0.9, 1.2]  # quanto lontano cercare (m), dal piu' vicino
const DIRS := 16
const EVERY := 6                                           # passi fermi di fila prima di controllare (0,1 s): spingere un muro non costa nulla

## before = posizione prima di move_and_slide; wanted = velocita' orizzontale comandata
static func step(pl: CharacterBody3D, before: Vector3, wanted: Vector3, delta: float) -> void:
	var w := Vector2(wanted.x, wanted.z).length()
	if w < 0.1 or Vector2(pl.global_position.x - before.x, pl.global_position.z - before.z).length() > w * delta * 0.2:
		pl.set_meta("stalled", 0)
		if w >= 0.1:
			_remember(pl)
		return
	var stalled: int = pl.get_meta("stalled", 0) + 1
	pl.set_meta("stalled", stalled % EVERY)
	if stalled < EVERY:
		return
	if _can_move(pl, pl.global_position):
		return      # fermo solo perche' spinge contro qualcosa: si puo' venire via
	var cs: CollisionShape3D = null
	for c in pl.get_children():
		if c is CollisionShape3D:
			cs = c
			break
	if cs == null:
		return
	var space := pl.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.collision_mask = pl.collision_mask
	q.exclude = [pl.get_rid()]
	var from := pl.global_position
	var fwd := Vector3(wanted.x, 0.0, wanted.z).normalized()
	for r in RADII:
		for lift in LIFTS:
			for i in DIRS:
				# prima indietro rispetto al comando (da dove si e' venuti), poi via via di lato
				var a := PI + float((i + 1) / 2) * (TAU / DIRS) * (1.0 if i % 2 == 0 else -1.0)
				var p: Vector3 = from + fwd.rotated(Vector3.UP, a) * float(r) + Vector3(0.0, lift, 0.0)
				q.transform = Transform3D(Basis.IDENTITY, p + cs.position)
				if not space.intersect_shape(q, 1).is_empty():
					continue
				var ray := PhysicsRayQueryParameters3D.create(from + cs.position, p + cs.position, pl.collision_mask, [pl.get_rid()])
				if not space.intersect_ray(ray).is_empty():      # non si salta oltre pareti o arredi
					continue
				if not _can_move(pl, p):
					continue
				pl.global_position = p
				return
	# nessun punto libero li' attorno: si torna di un passo dove l'eroe camminava (ci e' gia' passato)
	var trail: Array = pl.get_meta("trail", [])
	for i in range(trail.size() - 1, -1, -1):
		var back: Vector3 = trail[i]
		var d := back.distance_to(from)
		if d > 0.15 and d < 2.5 and _can_move(pl, back):
			pl.global_position = back
			return

## ultime posizioni in cui l'eroe camminava davvero, a un quarto di metro l'una dall'altra
static func _remember(pl: CharacterBody3D) -> void:
	var trail: Array = pl.get_meta("trail", [])
	if not trail.is_empty() and pl.global_position.distance_to(trail[-1]) < 0.25:
		return
	trail.append(pl.global_position)
	if trail.size() > 8:
		trail.pop_front()
	pl.set_meta("trail", trail)

## prova vera: sei passi di move_and_slide da quel punto (poi tutto come prima). Il body_test_motion da solo non dice la verita'.
static func _can_move(pl: CharacterBody3D, at: Vector3) -> bool:
	var pos := pl.global_position
	var vel := pl.velocity
	var free := false
	for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		pl.global_position = at
		for k in 6:
			pl.velocity = d * 2.9 + Vector3.DOWN * 0.5
			pl.move_and_slide()
		if Vector2(pl.global_position.x - at.x, pl.global_position.z - at.z).length() > 0.12:
			free = true
			break
	pl.global_position = pos
	pl.velocity = vel
	return free
