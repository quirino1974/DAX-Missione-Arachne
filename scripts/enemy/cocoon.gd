extends StaticBody3D
## Ragno BOZZOLO: fermo a terra; quando l'eroe si avvicina e lo vede si gonfia e libera 3-4 ragnetti. Si puo' distruggere prima,
## da lontano (nessun ragnetto). Modello nostro nest_cocoon / nest_cocoon_shell (tools/blender/nest_eggs.py). Riga "cocoon" di gamedata/enemies.txt.

const PROPS := "res://assets/models/props/"
const SC := 0.62
const MAX_LIVE := 10      # nemici vivi al massimo (piano nemici)

var cv: Convoy
var target: Node3D
var hp := 4
var trigger := 2.8
var sight := 4.5
var swell := -1.0         # >= 0 mentre si gonfia
var done := false
var brood: Array = []
var model: Node3D
var _acc := 0.0

static func create(convoy: Convoy, pl: Node3D) -> StaticBody3D:
	var c: StaticBody3D = load("res://scripts/enemy/cocoon.gd").new()
	c.set("cv", convoy)
	c.set("target", pl)
	c.name = "Bozzolo"
	c.add_to_group("cocoons")
	var st := Enemy.stats("cocoon")
	c.set("hp", int(st["hp"]))
	c.set("trigger", float(st["range"]))
	c.set("sight", float(st["sight"]))
	c.call("_show", "nest_cocoon")
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.24
	sh.height = 0.9
	cs.shape = sh
	cs.position.y = 0.45
	c.add_child(cs)
	return c

## modello appoggiato a terra: la base dell'ingombro va a y = 0 del corpo
func _show(nm: String) -> void:
	if model != null:
		model.queue_free()
	model = (load(PROPS + nm + ".glb") as PackedScene).instantiate() as Node3D
	model.scale = Vector3.ONE * SC
	add_child(model)
	var box := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var t := m.transform
		var p := m.get_parent()
		while p != model and p is Node3D:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		var b := t * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
		m.visibility_range_end = 35.0
	model.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z) * SC

func _process(delta: float) -> void:
	if done or target == null:
		return
	if swell >= 0.0:
		swell += delta
		var k := 1.0 + 0.12 * swell + 0.05 * sin(swell * 30.0)
		model.scale = Vector3(SC * k, SC, SC * k)
		if swell >= 0.7:
			release()
		return
	_acc += delta
	if _acc < 0.2:
		return
	_acc = 0.0
	var tp := target.global_position
	if absf(tp.y - global_position.y) > 2.0 or Vector2(tp.x - global_position.x, tp.z - global_position.z).length() > trigger:
		return
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.0, 0), tp + Vector3(0, 1.2, 0), 1)
	q.exclude = [get_rid(), (target as CollisionObject3D).get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return
	swell = 0.0
	Sfx.play("scratch", -6.0, 1.3)
	Enemy.announce_incoming(get_tree(), "spider", global_position, 0.7, 4)

func release() -> void:
	if done:
		return
	_open()
	var n := mini(randi_range(3, 4), MAX_LIVE - cv._live())
	var st := Enemy.stats("spiderling")
	var skip: Array[RID] = [get_rid()]      # eroe e fratelli stanno sul livello 1 come i muri: il raggio non li deve contare
	if target is CollisionObject3D:
		skip.append((target as CollisionObject3D).get_rid())
	for i in n:
		var a := TAU * float(i) / float(maxi(n, 1)) + randf() * 0.5
		var dir := Vector3(cos(a), 0.0, sin(a))
		var to := global_position + dir * 0.55
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.25, 0), to + Vector3(0, 0.25, 0), 1)
		q.exclude = skip
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			to = global_position + dir * 0.2      # parete vicina: nasce sul bozzolo, ma mai due nello stesso punto (si impilavano a 3 m)
		var e := cv._spawn("spider", cv.to_local(to + Vector3(0, 0.05, 0)), true)
		e.hp = int(st["hp"])
		e.max_hp = e.hp
		e.dmg = int(st["dmg"])
		e.speed = float(st["speed"])
		e.attack_range = float(st["range"])
		e.sight = float(st["sight"])
		(e.rig["rig"] as Node3D).scale = Vector3.ONE * Enemy.SPIDER_SCALE * 0.55
		e.set_meta("spiderling", true)
		brood.append(e)
		skip.append(e.get_rid())

func _open() -> void:
	done = true
	_show("nest_cocoon_shell")
	collision_layer = 0
	ClimbSpider.splat(get_parent(), global_position + Vector3(0, 0.02, 0), Vector3.UP, 0.35)
	Sfx.play("splat", -4.0, 0.8)

func take_damage(n: int, _hit_pos := Vector3.ZERO) -> void:
	if done:
		return
	if GameState.shot_dd:
		n *= 3
	hp -= n
	Sfx.play("hit", -8.0, 0.8)
	if hp <= 0:
		GameState.score += 50
		GameState.changed.emit()
		_open()
