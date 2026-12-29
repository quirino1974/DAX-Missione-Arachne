extends Node
## Getto del lanciafiamme contro i nemici (FlameBurn.fire) e ustione su chi e' stato colpito (questo nodo, figlio del bersaglio).
## Prima il giocatore provava UN punto a 0,5 m da terra di ogni nemico: con lo sguardo dritto ratti e ragni vicini e il mutante addosso restavano
## fuori dal cono; bozzoli, ragni di superficie e pipistrelli non erano nemmeno nell'elenco. Ora conta l'ingombro del corpo, il getto investe cio'
## che sta addosso, solo muri e porte lo fermano; chi e' colpito prende fuoco e continua a bruciare per BURN_TIME secondi.

const SELF := "res://scripts/player/flame_burn.gd"
const BURN_TIME := 3.0
const BURN_EVERY := 0.4
const MAX_FIRES := 8          # fiamme a schermo insieme (telefono)
const NEAR := 2.0             # a meno di cosi' (in piano) e davanti si e' investiti anche con lo sguardo dritto

var left := BURN_TIME
var acc := 0.0
var after := 1.8              # fiamme che restano sul corpo dopo la morte
var fire_node: Node3D
var charred := false

## il punto p (raggio r) e' dentro il cono del getto? `feet` = piede del bersaglio
static func in_cone(from: Vector3, fw: Vector3, p: Vector3, r: float, feet: Vector3, rng: float) -> bool:
	var dv := p - from
	var dist := dv.length()
	if dist - r > rng:
		return false
	if dist <= r + 0.2:
		return true
	var half := acos(lerpf(0.86, 0.95, clampf(dist / rng, 0.0, 1.0)))
	if acos(clampf(dv.dot(fw) / dist, -1.0, 1.0)) - asin(clampf(r / dist, 0.0, 1.0)) <= half:
		return true
	var flat := Vector2(feet.x - from.x, feet.z - from.z)
	var f2 := Vector2(fw.x, fw.z)
	return flat.length() - r < NEAR and absf(from.y - feet.y - 1.6) < 1.2 and fw.y < 0.6 and f2.length() > 0.2 and flat.normalized().dot(f2.normalized()) > 0.7

## primo punto dell'ingombro (segmento a-b, raggio r) che il getto raggiunge: cono e niente muri. INF = non colpito
static func reach(space: PhysicsDirectSpaceState3D, pl: CollisionObject3D, from: Vector3, fw: Vector3, a: Vector3, b: Vector3, r: float, rng: float) -> Vector3:
	var cands: Array = []
	for i in 5:
		var p := a.lerp(b, i * 0.25)
		if in_cone(from, fw, p, r, a, rng):
			cands.append([(p - from).normalized().dot(fw), p])
	cands.sort_custom(func(x, y): return x[0] > y[0])
	for c in cands:
		var blk := _blocker(space, pl, from, c[1])
		if blk.is_empty() or (blk["position"] as Vector3).distance_to(c[1]) <= r + 0.05:
			return c[1]
		# vetro sigillato del reattore: il getto sul vetro, come il proiettile, uccide il ragnetto attaccato di la'
		var col: Object = blk["collider"]
		if col.has_method("take_damage") and "room" in col:
			col.call("take_damage", 1, blk["position"])
	return Vector3.INF

## il primo ostacolo vero fra from e p: le altre creature non fanno da scudo
static func _blocker(space: PhysicsDirectSpaceState3D, pl: CollisionObject3D, from: Vector3, p: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, p, 1)
	var ex: Array[RID] = [pl.get_rid()]
	for i in 12:
		q.exclude = ex
		var h := space.intersect_ray(q)
		if h.is_empty():
			return h
		var col := h["collider"] as Node
		if col == null or not (col is CharacterBody3D or col.is_in_group("enemies") or col.is_in_group("cocoons") or col.is_in_group("nest_flammable")):
			return h
		ex.append(h["rid"])
	return {}

## un tick di getto (chiamato da player.gd a ogni colpo del lanciafiamme)
static func fire(pl: CharacterBody3D, from: Vector3, fw: Vector3, rng: float, tick: int) -> void:
	var tree := pl.get_tree()
	var space := pl.get_world_3d().direct_space_state
	for grp in ["enemies", "cocoons"]:
		for n in tree.get_nodes_in_group(grp):
			var e := n as Node3D
			if e == null or not e.is_visible_in_tree() or not e.has_method("take_damage") or e.get("done") == true:
				continue
			var body := _body(e)
			var p := reach(space, pl, from, fw, body[0], body[1], body[2], rng)
			if p == Vector3.INF:
				continue
			var dmg := _damage(maxf(from.distance_to(p) - float(body[2]), 0.0), rng, tick)
			if dmg > 0:
				hurt(e, dmg, p)
				ignite(e, (body[1] as Vector3).y - (body[0] as Vector3).y, body[2])
	# ragni di superficie (soffitto, muri, balzati a terra) e ragnetti lontani del vetro: un tocco di fiamma li uccide
	for grp in ["climb_spiders", "flame_small"]:
		for n in tree.get_nodes_in_group(grp):
			var hb: StaticBody3D = (n as ClimbSpider).hitbox if n is ClimbSpider else n as StaticBody3D
			if hb == null or hb.collision_layer == 0 or not hb.is_visible_in_tree():
				continue
			var c := (hb.get_child(0) as Node3D).global_position
			var p := reach(space, pl, from, fw, c, c, 0.15, rng)
			if p == Vector3.INF:
				continue
			var host: Node = n.get_parent()
			hb.call("take_damage", 1, p)
			if host is Node3D and tree.get_nodes_in_group("flame_fx").size() < MAX_FIRES:
				_puff(host as Node3D, p)
	for n in tree.get_nodes_in_group("bats"):
		n.call("flame_hit", space, from, fw, rng)

static func _damage(dist: float, rng: float, tick: int) -> int:
	if dist <= rng * 0.35:
		return 2
	if dist <= rng * 0.7:
		return 1
	return 1 if tick % 2 == 0 else 0      # verso la punta: un colpo ogni due

## ingombro del bersaglio dal suo collisore: [basso, alto, raggio]
static func _body(e: Node3D) -> Array:
	var h := 0.6
	var r := 0.3
	var cy := 0.3
	for c in e.get_children():
		var cs := c as CollisionShape3D
		if cs != null and (cs.shape is CapsuleShape3D or cs.shape is CylinderShape3D):
			h = cs.shape.height
			r = cs.shape.radius
			cy = cs.position.y
			break
	var base := e.global_position + Vector3(0, cy - h * 0.5, 0)
	return [base + Vector3(0, minf(r, h * 0.5) * 0.5, 0), base + Vector3(0, h, 0), r]

## danno da fuoco: niente sangue ne' scintille, e l'uccisione non conta come colpo d'arma
static func hurt(e: Node3D, n: int, p: Vector3) -> void:
	var src = e.get("hit_src")
	e.set_meta("in_flame", true)
	if src != null:
		e.set("hit_src", "flame")
	e.call("take_damage", n, p)
	e.remove_meta("in_flame")
	if src != null:
		e.set("hit_src", src)

static func ignite(e: Node3D, h: float, r: float) -> void:
	var b := e.get_node_or_null("Ustione")
	if b != null:
		b.set("left", BURN_TIME)
		return
	b = (load(SELF) as GDScript).new()
	b.name = "Ustione"
	if e.get_tree().get_nodes_in_group("flame_fx").size() < MAX_FIRES:
		var f := NestEgg.make_fire(clampf(h, 0.25, 1.3), clampf(r, 0.14, 0.4))
		f.add_to_group("flame_fx")
		b.set("fire_node", f)
		b.add_child(f)
	e.add_child(b)
	Sfx.play("squeal" if h < 0.9 else "rasp", -9.0, randf_range(1.2, 1.6))

static func _puff(host: Node3D, at: Vector3) -> void:
	var f := NestEgg.make_fire(0.25, 0.1)
	f.add_to_group("flame_fx")
	host.add_child(f)
	f.global_position = at
	host.get_tree().create_timer(1.0).timeout.connect(func(): if is_instance_valid(f): f.queue_free())

func _ready() -> void:
	_place()

## il nodo dell'ustione non e' un Node3D: le fiamme si tengono sul bersaglio a mano
func _place() -> void:
	var host := get_parent() as Node3D
	if fire_node != null and host != null:
		fire_node.global_position = host.global_position

func _process(delta: float) -> void:
	_place()
	var e := get_parent() as Node3D
	var dead: bool = e.get("done") == true or (e is Enemy and (e as Enemy).state == Enemy.S.DEAD)
	if dead:
		if not charred:
			charred = true
			_char(e)
		after -= delta
		if after <= 0.0:
			queue_free()
		return
	left -= delta
	acc += delta
	if acc >= BURN_EVERY:
		acc -= BURN_EVERY
		hurt(e, 1, e.global_position + Vector3(0, 0.3, 0))
	if left <= 0.0:
		queue_free()

## il corpo bruciato resta annerito
static func _char(e: Node3D) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.012, 0.008, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	for mi in e.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = m
