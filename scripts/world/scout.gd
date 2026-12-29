class_name Scout
extends RefCounted
## Perlustrazione dei compagni: brevi giri di 8-15 m attorno all'eroe, senza attraversare pareti e ante, e segnalazione di cio' che trovano.
## Funzioni comuni a Moschito, al secondo drone e a Rex.

const R_MIN := 8.0
const R_MAX := 15.0
static var ignore_enemies := false      # solo per i test

## condizioni per uscire in perlustrazione: l'eroe non corre, non c'e' nessun nemico vivo vicino, la salute e' buona
static func hero_calm(hero: Node3D, tree: SceneTree) -> bool:
	if hero == null or not is_instance_valid(hero):
		return false
	var v: Vector3 = hero.get("velocity") if hero.get("velocity") != null else Vector3.ZERO
	if Vector2(v.x, v.z).length() > 4.2 or GameState.health < 35:
		return false
	for e in ([] if ignore_enemies else tree.get_nodes_in_group("enemies")):
		var en := e as Enemy
		if en != null and en.state != Enemy.S.DEAD and en.global_position.distance_to(hero.global_position) < 20.0:
			return false
	return true

## l'eroe corre o combatte (rientro immediato)
static func hero_busy(hero: Node3D, tree: SceneTree) -> bool:
	if hero == null or not is_instance_valid(hero):
		return true
	var v: Vector3 = hero.get("velocity") if hero.get("velocity") != null else Vector3.ZERO
	if Vector2(v.x, v.z).length() > 5.0 or GameState.health < 35:
		return true
	for e in ([] if ignore_enemies else tree.get_nodes_in_group("enemies")):
		var en := e as Enemy
		if en != null and en.state != Enemy.S.DEAD and en.global_position.distance_to(hero.global_position) < 14.0:
			return true
	return false

## punti del giro: fino a `count` punti, a 8-15 m dall'eroe in direzioni distinte, ciascuno raggiungibile in linea retta senza pareti, ante o vuoti
## (raggio orizzontale dall'eroe e dal punto precedente); `ground` = punti a quota del pavimento (Rex), altrimenti in volo a 1,6-2,3 m.
static func pick(world: World3D, hero_pos: Vector3, count: int, ground: bool, exclude: Array = []) -> Array:
	var ss := world.direct_space_state
	var ex: Array[RID] = []
	for r in exclude:
		ex.append(r)
	var out: Array = []
	var a0 := randf() * TAU
	var h0 := 0.7 if ground else 1.7
	var prev := hero_pos + Vector3(0, h0, 0)
	var used: Array = []      # angoli gia' scelti: i punti del giro stanno in direzioni distinte (almeno 50 gradi)
	for k in 24:
		if out.size() >= count:
			break
		var a := a0 + float(k) * (TAU / 24.0) * 7.0
		var near := false
		for ua in used:
			if absf(angle_difference(float(ua), a)) < deg_to_rad(50.0):
				near = true
		if near:
			continue
		var dir := Vector3(cos(a), 0, sin(a))
		var want := randf_range(R_MIN, R_MAX)
		var q := PhysicsRayQueryParameters3D.create(hero_pos + Vector3(0, h0, 0), hero_pos + Vector3(0, h0, 0) + dir * (want + 0.8))
		q.exclude = ex
		var hit := ss.intersect_ray(q)
		var free := want if hit.is_empty() else (hit["position"] as Vector3).distance_to(hero_pos + Vector3(0, h0, 0)) - 0.9
		if free < 5.0:
			continue
		var p := hero_pos + Vector3(0, h0, 0) + dir * minf(want, free)
		if ground:
			var qd := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p + Vector3(0, -2.5, 0))
			qd.exclude = ex
			var hd := ss.intersect_ray(qd)
			if hd.is_empty() or absf((hd["position"] as Vector3).y - hero_pos.y) > 0.5:
				continue      # vuoto o altro piano: niente
			p = (hd["position"] as Vector3) + Vector3(0, 0.05, 0)
			var ok := true
			for s in range(1, 5):      # il tragitto non attraversa vuoti
				var pp := hero_pos.lerp(p, float(s) / 5.0)
				var qs := PhysicsRayQueryParameters3D.create(pp + Vector3(0, 0.5, 0), pp + Vector3(0, -1.2, 0))
				qs.exclude = ex
				if ss.intersect_ray(qs).is_empty():
					ok = false
			if not ok:
				continue
		else:
			p.y = hero_pos.y + randf_range(1.6, 2.3)
		var qb := PhysicsRayQueryParameters3D.create(prev, p + Vector3(0, 0.4 if ground else 0.0, 0))
		qb.exclude = ex
		if not ss.intersect_ray(qb).is_empty():
			continue      # tra un punto e l'altro c'e' una parete o un'anta
		out.append(p)
		used.append(a)
		prev = p + Vector3(0, 0.4 if ground else 0.0, 0)
	return out

## cosa si trova vicino a `p`: [[tipo, nodo, chiave testo]] con tipi "enemy", "item", "door", "vent"; i nodi gia' segnalati (`seen`) non si ripetono
static func scan(tree: SceneTree, p: Vector3, seen: Dictionary) -> Array:
	var out: Array = []
	for e in tree.get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en != null and en.state != Enemy.S.DEAD and en.global_position.distance_to(p) < 12.0 and absf(en.global_position.y - p.y) < 6.0:
			out.append(["enemy", en, ""])
	for pk in tree.get_nodes_in_group("pickups"):
		var n := pk as Node3D
		if n != null and not bool(pk.get("taken")) and n.global_position.distance_to(p) < 5.0 and not seen.has(n.get_instance_id()):
			out.append(["item", n, "HOSTILE_PATROL_OBJ"])
	for it in tree.get_nodes_in_group("interactables"):
		var n2 := it as Node3D
		if n2 == null or not bool(it.get("enabled")) or seen.has(n2.get_instance_id()) or n2.global_position.distance_to(p) > 5.0:
			continue
		var pr := String(it.get("prompt")).to_upper()
		if pr.contains("DOOR"):
			out.append(["door", n2, "HOSTILE_PATROL_DOOR"])
		elif pr.contains("VENT"):
			out.append(["vent", n2, "HOSTILE_PATROL_VENT"])
		elif pr.contains("CLUE") or pr.contains("NOTE") or pr.contains("BODY"):
			out.append(["item", n2, "HOSTILE_PATROL_OBJ"])
	return out
