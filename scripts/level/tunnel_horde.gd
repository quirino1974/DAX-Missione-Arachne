extends Node
## Dentro al tunnel, dopo l'apertura della porta nel tunnel del treno, arriva un'orda di mutanti; prima della porta sulla destra
## c'e' il munizionamento. Procedendo con il treno vengono travolti tutti, anche i robot sentinella.
## Porta: la stagna "SECTOR B - ENERGY LINE" (x 176, riferimento della stazione dei laboratori = genitore del treno).
## Leggera per il telefono: 7 mutanti (5 in qualita' media) e 2 sentinelle, fatti nascere uno ogni 0,4 s.

const Sentinel := preload("res://scripts/enemy/sentinel.gd")
const DOOR_X := 176.1
const NOSE := 70.7             # muso della motrice rispetto a train.position.x
const FLAG := "horde_done"

var cv: Convoy
var frame: Node3D
var lz := 0.0
var queue: Array = []          # [tipo, x, z]
var horde: Array = []
var started := false
var crushed := 0
var _t := 0.0
var _acc := 0.0

static func build(convoy: Convoy) -> Node:
	var m: Node = load("res://scripts/level/tunnel_horde.gd").new()
	m.name = "OrdaTunnel"
	m.set("cv", convoy)
	convoy.add_child(m)
	m.call("_cache")
	return m

## munizioni prima della porta, sulla destra (guardando verso il tunnel: +z)
func _cache() -> void:
	frame = cv.train.get_parent() as Node3D
	for r in cv.en_doors:      # il binario sta alla quota z della porta "SECTOR B" (il nodo del treno ha origine nel riferimento della stazione)
		var h := r[0] as Node3D
		if h.get_parent() == frame and absf(h.position.x - DOOR_X) < 0.5:
			lz = h.position.z
	cv._prop(frame, "stor_crates", Vector3(175.4, 0.0, lz + 4.0), -PI / 2.0)
	cv._lab_solid(frame, Vector3(175.4, 0.6, lz + 4.0), Vector3(0.6, 1.2, 1.2))
	var spots := [["ammo", 30, 174.3, 2.2], ["shells", 6, 174.3, 2.8], ["ammo44", 12, 174.3, 3.4], ["ammo50", 14, 174.3, 4.0],
		["ammo", 30, 173.6, 2.5], ["ammo40", 6, 173.6, 3.1], ["shells", 6, 173.6, 3.7], ["health", 40, 173.6, 4.3]]
	for i in spots.size():
		var d: Array = spots[i]
		var p := Pickup.make(String(d[0]), int(d[1]))
		p.save_id = "horde_ammo%d" % i
		p.name = p.save_id
		p.add_to_group("horde_ammo")
		p.position = Vector3(float(d[2]), 0.12, lz + float(d[3]))
		frame.add_child(p)
	cv._label(frame, "AMMUNITION", Vector3(175.96, 2.45, lz + 3.4), -PI / 2.0, 0.2, Color(0.85, 0.68, 0.12, 0.95), true, 2.4)
	cv._label(frame, "БОЕПРИПАСЫ", Vector3(175.96, 2.1, lz + 3.4), -PI / 2.0, 0.13, Color(0.85, 0.68, 0.12, 0.9), true, 2.4)
	var l := OmniLight3D.new()
	l.name = "LuceMunizioni"
	l.light_color = Color(1.0, 0.82, 0.55)
	l.light_energy = 0.9
	l.omni_range = 3.5
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 22.0
	l.distance_fade_length = 6.0
	l.position = Vector3(174.2, 2.2, lz + 3.2)
	frame.add_child(l)

func _door_open() -> bool:
	for r in cv.en_doors:
		var h := r[0] as Node3D
		if h != null and is_instance_valid(h) and h.get_parent() == frame and absf(h.position.x - DOOR_X) < 0.5:
			return float(r[3]) > 0.5
	return false

func start() -> void:
	if started:
		return
	started = true
	var back := OmniLight3D.new()      # controluce rosso in fondo: le sagome dell'orda si vedono da lontano
	back.name = "LuceOrda"
	back.light_color = Color(1.0, 0.3, 0.18)
	back.light_energy = 2.2
	back.omni_range = 16.0
	back.shadow_enabled = false
	back.distance_fade_enabled = true
	back.distance_fade_begin = 60.0
	back.distance_fade_length = 10.0
	back.position = Vector3(226.0, 2.6, lz)
	frame.add_child(back)
	var rich := false
	var aq := get_tree().root.get_node_or_null("AutoQuality")
	rich = aq != null and aq.rich()
	queue = [["sentinel", 214.0, -0.7]]
	var xs := [218.0, 219.5, 222.0, 224.0, 226.5, 229.0, 232.0]
	var zs := [0.8, -0.9, 0.0, 1.1, -0.5, 0.7, -1.0]
	for i in (7 if rich else 5):
		queue.append(["mutant", xs[i], zs[i]])
	queue.append(["sentinel", 230.0, 0.7])

func _spawn_one(pl: Node3D) -> void:
	var q: Array = queue.pop_front()
	var at := frame.to_global(Vector3(float(q[1]), 0.1, lz + float(q[2])))
	var e: Enemy
	if q[0] == "sentinel":
		if not ResourceLoader.exists(Sentinel.PATH):
			return
		e = Sentinel.create(cv, pl, at, frame.to_global(Vector3(179.0, 0.1, lz + float(q[2]))))
	else:
		Enemy.mut_variant = ["cave2", "cave3"][horde.size() % 2]
		e = Enemy.make("mutant", cv, pl)
	cv.level.add_child(e)
	e.global_position = at
	var d := pl.global_position - at
	e.rotation.y = atan2(-d.x, -d.z)
	e.sight = 60.0      # nel tunnel dritto vedono l'eroe da lontano
	e.state = Enemy.S.CHASE
	e.last_known = pl.global_position
	e.add_to_group("horde")
	cv.enemies.append(e)
	horde.append(e)

func alive() -> int:
	var n := 0
	for e in horde:
		if is_instance_valid(e) and e.state != Enemy.S.DEAD:
			n += 1
	return n

func _physics_process(delta: float) -> void:
	if cv == null or cv.level == null or cv.level.player == null or cv.train == null or not is_instance_valid(cv.train):
		return
	var pl: Node3D = cv.level.player
	_crush(pl)
	if not started:
		_acc += delta
		if _acc < 0.3:
			return
		_acc = 0.0
		if not GameState.flags.has(FLAG) and _door_open() and cv.train.position.x + NOSE < 200.0:
			var lp := frame.to_local(pl.global_position)
			if lp.x > 140.0 and lp.x < 200.0 and absf(lp.z - lz) < 9.0 and absf(lp.y) < 3.0:
				start()
		return
	_t -= delta
	if not queue.is_empty():
		if _t <= 0.0:
			_t = 0.4
			_spawn_one(pl)
		return
	_acc += delta
	if _acc < 0.5:
		return
	_acc = 0.0
	if GameState.flags.has(FLAG):
		return
	var cam := pl.get("cam") as Camera3D
	for e in horde:
		if not is_instance_valid(e) or e.state == Enemy.S.DEAD:
			continue
		if e.state == Enemy.S.IDLE or e.state == Enemy.S.SEARCH:      # l'orda non si ferma
			e.state = Enemy.S.CHASE
		e.last_known = pl.global_position
		if cam != null and not GameState.hero_said.has("horde"):
			var to: Vector3 = e.global_position + Vector3(0, 1.2, 0) - cam.global_position
			if to.length() < 65.0 and (-cam.global_transform.basis.z).dot(to.normalized()) > 0.8:
				var rq := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + to, 1)
				rq.exclude = [e.get_rid(), (pl as CollisionObject3D).get_rid()]
				var hit := cv.get_world_3d().direct_space_state.intersect_ray(rq)
				if hit.is_empty() or hit["collider"] is Enemy or hit["collider"] == cv.train:
					GameState.hero_line("horde")
	if alive() == 0:
		GameState.flags[FLAG] = true

## il treno in marcia travolge tutto quello che trova sul binario (orda, sentinelle e ogni altro nemico)
func _crush(pl: Node3D) -> void:
	if cv.train_v < 0.6:
		return
	var nose := cv.train.position.x + NOSE
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e == null or e.state == Enemy.S.DEAD:
			continue
		var p := frame.to_local(e.global_position)
		if p.x > nose + 1.4 or p.x < nose - 19.0 or absf(p.z - lz) > 2.6 or p.y < -0.5 or p.y > 3.0:
			continue
		e.hit_src = "train"
		e.take_damage(999, e.global_position + Vector3(0, 1.0, 0))
		if e.state != Enemy.S.DEAD:
			continue
		var side := 1.0 if p.z >= lz else -1.0      # sbalzato di lato, fuori dalla sagoma
		e.global_position = frame.to_global(Vector3(p.x, p.y, lz + side * 1.55))
		e.velocity = Vector3.ZERO
		crushed += 1
		Sfx.play("thud", -2.0, randf_range(0.6, 0.9))
		if pl.has_method("shake"):
			pl.shake(0.35)
