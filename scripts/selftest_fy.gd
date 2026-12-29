extends RefCounted
## ("la porta a vetri davanti al reattore non si apre"): nel livello 1 costruito in anticipo e adottato, come nel gioco vero.
## 1) nessun corpo, area o comando rimasto ai 20 km della costruzione anticipata (per il server fisico, non solo per i nodi);
## 2) camminare sopra la sala di controllo (cima del pozzo, quota stazione) non chiude la porta a vetri;
## 3) dall'anticamera si cammina attraverso la porta a vetri, che si chiude alle spalle; se l'eroe si ritrova fuori, si riapre.

static func run(st: Node, main: Node) -> void:
	var cv: Convoy = main.level.convoy
	var rr: ReactorRoom = cv.reactor
	var pl: Node3D = main.player
	var tree := st.get_tree()
	var far: Array = []
	_far(main.level, far)
	st.check("FY preload: nessun corpo, area o comando ai 20 km (%d: %s)" % [far.size(), ", ".join(PackedStringArray(far.slice(0, 5)))], far.is_empty())
	var god_before := GameState.god
	GameState.god = true
	var y := ReactorRoom.YF
	pl.teleport(rr.to_global(Vector3(16.0, 0.1, 4.0)), _yaw(rr))
	await _frames(tree, 30)
	await _walk(tree, pl, rr, 21.0, 4.0)
	var lp: Vector3 = rr.to_local(pl.global_position)
	st.check("FY: camminando sopra la sala del reattore la porta a vetri resta aperta (x %.1f, quota %.1f)" % [lp.x, lp.y], lp.x > ReactorRoom.X_GLASS + 1.0 and lp.y > -1.0 and not rr.entered and not rr.glass_closed)
	pl.teleport(rr.to_global(Vector3(15.5, y + 0.1, 4.0)), _yaw(rr))
	await _frames(tree, 30)
	await _walk(tree, pl, rr, 20.5, 4.0)
	lp = rr.to_local(pl.global_position)
	st.check("FY: dall'anticamera si passa la porta a vetri a piedi (x %.1f) e si chiude alle spalle" % lp.x, lp.x > ReactorRoom.X_GLASS + 0.8 and rr.entered and rr.glass_closed)
	pl.teleport(rr.to_global(Vector3(15.5, y + 0.1, 4.0)), _yaw(rr))
	await _frames(tree, 30)
	st.check("FY: se l'eroe e' fuori dalla sala la porta a vetri si riapre", not rr.glass_closed and not rr.entered)
	GameState.god = god_before

## rotazione con cui l'eroe guarda verso +x della sala
static func _yaw(rr: Node3D) -> float:
	var d: Vector3 = rr.global_transform.basis.x
	return atan2(-d.x, -d.z)

static func _frames(tree: SceneTree, n: int) -> void:
	for i in n:
		await tree.physics_frame

static func _walk(tree: SceneTree, pl: Node3D, rr: Node3D, x: float, z: float) -> void:
	for i in 300:
		var q: Vector3 = rr.to_local(pl.global_position)
		if q.x >= x:
			break
		var d: Vector3 = rr.to_global(Vector3(x + 0.5, q.y, z)) - pl.global_position
		pl.yaw = atan2(-d.x, -d.z)
		pl.hud.move_vec = Vector2(0, -1)
		await tree.physics_frame
	pl.hud.move_vec = Vector2.ZERO
	await _frames(tree, 5)

static func _far(n: Node, out: Array) -> void:
	if n is CollisionObject3D:
		var co := n as CollisionObject3D
		var t: Transform3D
		if co is Area3D:
			t = PhysicsServer3D.area_get_transform(co.get_rid())
		else:
			t = PhysicsServer3D.body_get_state(co.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)
		if t.origin.x > 10000.0:
			out.append(String(co.name))
	elif n is Interactable and (n as Node3D).global_position.x > 10000.0:
		out.append(String(n.name))
	for c in n.get_children():
		_far(c, out)
