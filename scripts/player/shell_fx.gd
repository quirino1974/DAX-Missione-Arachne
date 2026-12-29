class_name ShellFx
extends Node3D
## Bossolo espulso dalla doppietta: balistica leggera senza RigidBody (un raggio per frame per bossolo), rimbalza sul pavimento con
## rumore metallico, si ferma, sparisce dopo qualche secondo. Al massimo MAX_LIVE insieme: nessun peso sugli fps.

const MAX_LIVE := 8
const LIFE := 4.2
static var live := 0
static var _scenes := {}
static var spawned_total := 0      # prove
static var bounce_total := 0

var vel := Vector3.ZERO
var spin := Vector3.ZERO
var age := 0.0
var rest := false
var bounces := 0
var _body: Node3D
var sc_k := 1.0
var life := LIFE

static func spawn(parent: Node, pos: Vector3, v: Vector3, dd := false, sc := 1.0) -> ShellFx:      # sc: scala (il bossolo della SMG e' piu' piccolo)
	if parent == null or live >= MAX_LIVE:
		return null
	var path := "res://assets/models/pista_c/%s.glb" % ("dd_shell_pc" if dd else "shell_pc")
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	var ps = _scenes[path]
	var s := ShellFx.new()
	s.sc_k = sc
	s.life = LIFE * clampf(sc * 2.0, 0.4, 1.0)
	s.name = "Bossolo"
	var body := Node3D.new()
	s._body = body
	if ps != null:
		var m: Node3D = (ps as PackedScene).instantiate()
		m.position = Vector3(-0.033, 0, 0)      # centro del bossolo (lungo 6,6 cm) sull'origine: ruota attorno al baricentro
		body.add_child(m)
		_nocast(m)
	else:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.01
		cm.bottom_radius = 0.01
		cm.height = 0.066
		mi.mesh = cm
		mi.rotation.z = PI / 2
		body.add_child(mi)
	body.scale = Vector3.ONE * 1.3 * sc
	s.add_child(body)
	parent.add_child(s)
	s.global_position = pos
	s.vel = v
	s.spin = Vector3(randf_range(-14, 14), randf_range(-9, 9), randf_range(-16, 16))
	s.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	live += 1
	spawned_total += 1
	return s

static func _nocast(n: Node) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_nocast(c)

func _exit_tree() -> void:
	live = maxi(live - 1, 0)

func _physics_process(delta: float) -> void:
	age += delta
	if age > life:
		queue_free()
		return
	if age > life - 0.5 and _body != null:      # scompare rimpicciolendo
		_body.scale = Vector3.ONE * 1.3 * sc_k * maxf((life - age) / 0.5, 0.01)
	if rest:
		return
	vel.y -= 9.8 * delta
	var a := global_position
	var b := a + vel * delta
	var q := PhysicsRayQueryParameters3D.create(a, b + vel.normalized() * 0.012)
	q.collision_mask = 1
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h:
		var n: Vector3 = h["normal"]
		var sp := vel.length()
		var vn := n * vel.dot(n)
		vel = (vel - vn) * 0.72 - vn * 0.36
		global_position = (h["position"] as Vector3) + n * 0.011
		bounces += 1
		bounce_total += 1
		if sp > 0.7:
			var vol := clampf(-26.0 + sp * 3.2, -24.0, -4.0)
			Sfx.play("clink" if bounces % 2 == 1 else "clink2", vol, randf_range(0.9, 1.2))
		if bounces >= 4 or sp < 0.9:
			rest = true
			rotation = Vector3(0, randf() * TAU, 0)
			global_position += Vector3(0, 0.0, 0)
	else:
		global_position = b
		rotation += spin * delta
