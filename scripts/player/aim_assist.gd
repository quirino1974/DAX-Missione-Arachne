extends RefCounted
## Aiuto alla mira leggero (opzione AIM ASSIST in Impostazioni). Due effetti, solo mentre il giocatore guarda o spara:
## rotazione rallentata quando il mirino passa vicino a un nemico, e un richiamo lento verso il nemico mentre si tiene FIRE.
## Non muove mai la visuale da solo e non aggancia nemici coperti (raggio di vista), morti o ancora fermi e nascosti.

const CONE := 0.12                # rad (~7 gradi) attorno al mirino
const RANGE := 22.0
const FRICTION := 0.6             # moltiplicatore della rotazione vicino a un nemico
const PULL := 0.4                 # rad/s (~23 gradi al secondo)
const DEAD_ZONE := 0.012          # sotto questo errore non richiama piu'

## punto del nemico piu' vicino al mirino entro il cono e visibile; Vector3.INF se non c'e'
static func find(cam: Camera3D, me: CollisionObject3D) -> Vector3:
	var from := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var best := Vector3.INF
	var best_a := CONE
	var tree := cam.get_tree()
	for n in tree.get_nodes_in_group("enemies") + tree.get_nodes_in_group("climb_spiders"):
		if not (n is Node3D) or not (n as Node3D).is_visible_in_tree() or n.get("frozen") == true:
			continue
		var cs := (n as Node).find_children("*", "CollisionShape3D", true, false)
		if cs.is_empty():
			continue
		var p: Vector3 = (cs[0] as Node3D).global_position
		var v := p - from
		var d := v.length()
		if d > RANGE or d < 0.6:
			continue
		var a := fwd.angle_to(v)
		if a >= best_a:
			continue
		var q := PhysicsRayQueryParameters3D.create(from, p)
		q.exclude = [me.get_rid()]
		var h := me.get_world_3d().direct_space_state.intersect_ray(q)
		if h.is_empty():
			continue      # nemico morto (senza collisione)
		var col: Node = h["collider"]
		if col != n and not (n as Node).is_ancestor_of(col):
			continue      # coperto da un muro o da un arredo
		best = p
		best_a = a
	return best

## yaw/pitch dopo il richiamo verso il punto p
static func pull(cam: Camera3D, p: Vector3, yaw: float, pitch: float, delta: float) -> Vector2:
	var v := (p - cam.global_position).normalized()
	var fwd := -cam.global_transform.basis.z
	var ey := wrapf(atan2(-v.x, -v.z) - atan2(-fwd.x, -fwd.z), -PI, PI)
	var ep := asin(clampf(v.y, -1.0, 1.0)) - asin(clampf(fwd.y, -1.0, 1.0))
	var e := Vector2(ey, ep)
	if e.length() <= DEAD_ZONE:
		return Vector2(yaw, pitch)
	e = e.limit_length(minf(PULL * delta, e.length() - DEAD_ZONE))
	return Vector2(yaw + e.x, clampf(pitch + e.y, -1.45, 1.45))
