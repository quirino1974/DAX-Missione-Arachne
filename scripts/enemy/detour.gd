extends RefCounted
## Aggiramento degli arredi per i nemici piccoli fuori dalla griglia A* del convoglio (ragni, ragnetti, cacciatore, sputatore, ratti).
## Se la via dritta e' libera si va dritti; altrimenti A* su una grigliatina di prove fisiche attorno a nemico e bersaglio (solo le celle
## visitate). Si contano pareti e arredi, non l'eroe ne' gli altri nemici (si spostano; tra piccoli non si urtano, vedi Enemy.separate).

const CELL := 0.2
const MARGIN := 4.0       # quanto si puo' girare largo oltre il rettangolo nemico-bersaglio (m)
const MAX_OPEN := 1200    # celle espanse al massimo per ricerca

static func is_small(e: Enemy) -> bool:
	return e.kind == "spider" or e.kind == "rat" or e.kind == "spitter" or e.kind == "hunter"

static func radius(e: Enemy) -> float:
	for c in e.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is CapsuleShape3D:
			return ((c as CollisionShape3D).shape as CapsuleShape3D).radius
	return 0.2

## punti da seguire per arrivare a `goal`; vuoto = si puo' andare dritti (o non si e' trovato di meglio)
static func plan(e: Enemy, goal: Vector3, reach: float) -> PackedVector3Array:
	var space := e.get_world_3d().direct_space_state
	var r := radius(e)
	var sh := SphereShape3D.new()
	sh.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1
	var skip: Array[RID] = []
	for n in e.get_tree().get_nodes_in_group("enemies"):
		skip.append((n as CollisionObject3D).get_rid())
	if e.target is CollisionObject3D:
		skip.append((e.target as CollisionObject3D).get_rid())
	q.exclude = skip
	var from := e.global_position
	var up := Vector3(0.0, r + 0.07, 0.0)
	var to := Vector2(goal.x - from.x, goal.z - from.z)
	var dist := to.length()
	if dist <= reach:
		return PackedVector3Array()
	var dir := to / dist
	q.transform = Transform3D(Basis.IDENTITY, from + up)
	sh.radius = r + 0.02      # a filo di un arredo il controllo "via dritta" non vale: cast_motion ignora cio' che gia' tocca
	var touching := not space.intersect_shape(q, 1).is_empty()
	sh.radius = r
	if not touching:
		q.motion = Vector3(dir.x, 0.0, dir.y) * (dist - reach * 0.8)
		if space.cast_motion(q)[0] >= 1.0:
			return PackedVector3Array()
		q.motion = Vector3.ZERO
	# A* sulla grigliatina: celle relative alla posizione del nemico
	var lo := Vector2i(floori((minf(0.0, to.x) - MARGIN) / CELL), floori((minf(0.0, to.y) - MARGIN) / CELL))
	var hi := Vector2i(ceili((maxf(0.0, to.x) + MARGIN) / CELL), ceili((maxf(0.0, to.y) + MARGIN) / CELL))
	var start := Vector2i.ZERO
	var open: Array = [[to.length(), start]]
	var cost := {start: 0.0}
	var prev := {}
	var free := {Vector2.ZERO: true}
	var best := start
	var best_h := dist
	var n_open := 0
	while not open.is_empty() and n_open < MAX_OPEN:
		var bi := 0
		for i in range(1, open.size()):
			if open[i][0] < open[bi][0]:
				bi = i
		var cur: Vector2i = open[bi][1]
		open.remove_at(bi)
		n_open += 1
		var h := (Vector2(cur) * CELL).distance_to(to)
		if h < best_h:
			best_h = h
			best = cur
		if h <= maxf(reach * 0.9, CELL):
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var nx: Vector2i = cur + d
			if nx.x < lo.x or nx.y < lo.y or nx.x > hi.x or nx.y > hi.y:
				continue
			var diag: bool = d.x != 0 and d.y != 0
			if diag and not _free(space, q, from + up, Vector2(cur) + Vector2(d) * 0.5, free):
				continue      # in diagonale conta il punto di mezzo (le strettoie oblique tra due arredi si passano)
			if not _free(space, q, from + up, Vector2(nx), free):
				continue
			var g: float = cost[cur] + (CELL * 1.414 if diag else CELL)
			if cost.has(nx) and cost[nx] <= g:
				continue
			cost[nx] = g
			prev[nx] = cur
			open.append([g + (Vector2(nx) * CELL).distance_to(to), nx])
	var out := PackedVector3Array()
	var c := best
	while c != start:
		out.append(from + Vector3(c.x * CELL, 0.0, c.y * CELL))
		c = prev[c]
	out.reverse()
	return out

static func _free(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D, origin: Vector3, c: Vector2, memo: Dictionary) -> bool:
	if not memo.has(c):
		q.transform = Transform3D(Basis.IDENTITY, origin + Vector3(c.x * CELL, 0.0, c.y * CELL))
		memo[c] = space.intersect_shape(q, 1).is_empty()
	return memo[c]
