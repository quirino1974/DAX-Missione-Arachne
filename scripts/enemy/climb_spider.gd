class_name ClimbSpider
extends Node3D
## Ragno che cammina su qualsiasi superficie (soffitto, muro, terra) con le zampe che si agganciano.
## Usa SpiderGait (IK + raggio per punta): la Y locale del rig e' la normale della superficie. Va avanti lungo la superficie,
## passa da soffitto a muro e da muro a terra negli spigoli concavi (raggio in avanti), si ferma, ruota sul posto e riparte.
## Solo scena: non fa danno. Per decorazione/atmosfera dei nidi e delle sale a tema.
## NESSUN ragno animato e' indistruttibile. Ogni ragno di superficie ha una zona di colpo (corpo statico sul livello 2, solo per i raggi
## dell'arma): un colpo lo uccide (schizzo verde, macchia sulla superficie), il segnale `killed` avvisa chi lo gestisce (reactor.gd). Gruppo "climb_spiders".

var rig: Dictionary
var gait: SpiderGait
var up := Vector3.DOWN           # normale della superficie (parte dal soffitto)
var fwd := Vector3.RIGHT
var speed := 0.0
var want_speed := 0.35
var state_t := 0.0
var mode := 0                    # 0 cammina, 1 pausa, 2 ruota sul posto
var turn_target := 0.0
var detail_dist := 9.0
var root_scale := 0.3
var mask := 1
var anim_t := 0.0
var cam: Camera3D
signal killed(sp: ClimbSpider)
var alive := true
var hitbox: StaticBody3D
var plane_mode := false          # superficie analitica (vetro senza collisione): piano pl_p/pl_n con limiti decisi da bounds_fn
var pl_p := Vector3.ZERO
var pl_n := Vector3.UP
var bounds_fn := Callable()

## I ragni del soffitto ATTACCANO. Con `attacker` il ragno, quando l'eroe e' entro trigger_dist e in vista, si fa avanti:
## mode 3 = si prepara (si gira, stridio), 4 = salto dal soffitto/parete verso l'eroe (balistico, morso all'arrivo), 5 = a terra insegue e morde. Un colpo lo uccide sempre.
var attacker := false
var trigger_dist := 4.5
var bite_dmg := 5                # come il ragno nemico (enemy.gd, dmg 5)
var bite_cd := 0.0
var detached := false            # staccato dalla superficie: non e' piu' ancorato al vetro/soffitto
var vel := Vector3.ZERO
var bit_in_leap := false
var bites := 0                   # morsi dati (per le prove)
const LEAP_T := 0.45
const LEAP_G := 14.0

func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D

func _attack_trigger(space: PhysicsDirectSpaceState3D) -> bool:
	var pl := _player()
	if pl == null or plane_mode:      # Piano analitico = vetro sigillato: non si attacca attraverso
		return false
	var chest := pl.global_position + Vector3(0, 1.1, 0)
	if chest.distance_to(global_position) > trigger_dist:
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position + (chest - global_position).normalized() * 0.7, chest, mask)      # parte a 0,7 m: gli ingombri vicini al soffitto (canaline, costole) non contano come muro
	q.exclude = [pl.get_rid()] if pl is CollisionObject3D else []
	var blk := space.intersect_ray(q)
	if not blk.is_empty():
		return false                   # muro in mezzo
	mode = 3
	state_t = 0.5
	speed = 0.0
	Sfx.play("screech", -6.0, randf_range(1.0, 1.4))
	return true

## davanti allo sguardo dell'eroe, in piano: il balzo (e la caduta dal soffitto) arriva li', non dentro la telecamera (audit a schermo: zampe e peli a tutto schermo)
const LEAP_AHEAD := 0.7

func _view_front() -> Vector3:
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.05 else Vector3.FORWARD

func _attack_step(delta: float, space: PhysicsDirectSpaceState3D) -> void:
	var pl := _player()
	if pl == null:
		mode = 1
		return
	var chest := pl.global_position + Vector3(0, 1.1, 0)
	match mode:
		3:
			var d := chest - global_position
			fwd = d.slide(up).normalized() if d.slide(up).length() > 0.01 else fwd
			_align(minf(1.0, delta * 10.0))
			if state_t <= 0.0:
				var g := Vector3(0, -LEAP_G, 0)
				vel = (chest + _view_front() * LEAP_AHEAD - global_position - 0.5 * g * LEAP_T * LEAP_T) / LEAP_T
				mode = 4
				state_t = 1.2
				detached = true
				plane_mode = false
				gait.ground_fn = Callable()
				bit_in_leap = false
		4:
			vel.y -= LEAP_G * delta
			var np := global_position + vel * delta
			var d2 := chest - np
			if not bit_in_leap and d2.length() < 0.8:
				_bite(pl)
				bit_in_leap = true
				vel = _view_front() * 0.6 + Vector3(0, 0.5, 0)      # rimbalza davanti al petto e cade
			var hq := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.05, 0), np + Vector3(0, -0.02, 0), mask)
			hq.exclude = [pl.get_rid()] if pl is CollisionObject3D else []
			var hh := space.intersect_ray(hq)
			if not hh.is_empty() and absf((hh["normal"] as Vector3).y) < 0.5:      # Muro o porta nel balzo: non si passa attraverso, si cade di qua
				np = global_position
				vel.x = 0.0
				vel.z = 0.0
				hh = {}
			if not hh.is_empty() and vel.y <= 0.0:
				up = Vector3.UP
				global_position = (hh["position"] as Vector3)
				mode = 5
				state_t = 0.0
			else:
				global_position = np
				var hd := Vector3(vel.x, 0, vel.z)
				if hd.length() > 0.1:
					fwd = hd.normalized()
				up = up.slerp(Vector3.UP, minf(1.0, delta * 6.0)).normalized()
				_align(1.0)
			if state_t <= 0.0 and mode == 4:
				mode = 5
		5:
			up = Vector3.UP
			var flat := Vector3(chest.x - global_position.x, 0, chest.z - global_position.z)
			var fl := flat.length()
			if fl > 0.01:
				fwd = flat / fl
			var step_v := 2.4 * delta if fl > 0.7 else 0.0
			var np2 := global_position + fwd * step_v
			var wq := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.35, 0), np2 + fwd * 0.08 + Vector3(0, 0.35, 0), mask)
			wq.exclude = [pl.get_rid()] if pl is CollisionObject3D else []
			var walled := not space.intersect_ray(wq).is_empty()      # L'inseguimento a terra non attraversa muri, vetri e porte chiuse
			if walled:
				np2 = global_position
			var fq := PhysicsRayQueryParameters3D.create(np2 + Vector3(0, 0.4, 0), np2 + Vector3(0, -0.8, 0), mask)
			fq.exclude = [pl.get_rid()] if pl is CollisionObject3D else []
			var fh := space.intersect_ray(fq)
			if not fh.is_empty():
				np2 = fh["position"]
			global_position = np2
			_align(1.0)
			if not walled and fl < 0.9 and absf(chest.y - global_position.y) < 2.0 and bite_cd <= 0.0:
				_bite(pl)

func _bite(pl: Node3D) -> void:
	if bite_cd > 0.0:
		return
	bite_cd = 1.0
	bites += 1
	GameState.hurt(bite_dmg)
	Sfx.play("hit", -2.0, 0.9)
	if not GameState.flags.has("spider_feet_said"):      # I ragni del soffitto sono minuscoli e finiscono sotto la visuale: la prima volta si dice dove guardare
		GameState.flags["spider_feet_said"] = true
		GameState.say("MSG_SPIDER_FEET")
	if pl.has_method("shake"):
		pl.shake(0.4)
	print("DAXSPIDERBITE dmg=", bite_dmg, " hp=", GameState.health, " detached=", detached)

static func make(sc := 0.3) -> ClimbSpider:
	var c := ClimbSpider.new()
	c.name = "RagnoSuperficie"
	c.root_scale = sc
	c.rig = EModels.spider()
	var r: Node3D = c.rig["rig"]
	r.scale = Vector3.ONE * sc
	c.add_child(r)
	return c

## zona di colpo: sfera piu' grande del ragno minuscolo (con 5 cm di corpo non si centrerebbe mai), sul livello 2 e senza maschera: non ferma ne' eroe ne' nemici
class SpiderHit extends StaticBody3D:
	var spider: ClimbSpider
	func take_damage(_n: int, hit_pos := Vector3.ZERO) -> void:
		if spider != null and is_instance_valid(spider):
			spider.die(hit_pos)

func _ready() -> void:
	set_process(true)
	add_to_group("climb_spiders")
	hitbox = SpiderHit.new()
	hitbox.name = "ZonaColpo"
	(hitbox as SpiderHit).spider = self
	hitbox.collision_layer = 2
	hitbox.collision_mask = 0
	var hs := CollisionShape3D.new()
	var hsp := SphereShape3D.new()
	hsp.radius = clampf(root_scale * 1.6, 0.11, 0.55)
	hs.shape = hsp
	hs.position = Vector3(0, root_scale * 0.5, 0)
	hitbox.add_child(hs)
	add_child(hitbox)
	state_t = randf() * 2.0
	var tw: Array = rig["legs"]
	gait = SpiderGait.new()
	gait.setup(rig["rig"], rig["body"], tw, [], mask)
	if plane_mode:
		gait.ground_fn = func(g: Vector3) -> Vector3: return g - pl_n * (g - pl_p).dot(pl_n)
		up = pl_n
	_align(1.0)
	if "--spiderattack" in OS.get_cmdline_user_args():
		call_deferred("_probe_claim")

func _probe_claim() -> void:
	if attacker and not plane_mode and not ClimbSpider._probe_started:
		ClimbSpider._probe_started = true
		_attack_probe()

static var _probe_started := false

## prova (spiderattack): porta l'eroe sotto il primo ragno attaccante del condotto, foto prima/durante/dopo, log della vita e dei morsi
func _attack_probe() -> void:
	await get_tree().create_timer(14.0).timeout
	var pl := _player()
	if pl == null or not alive:
		print("DAXSPIDERPROBE niente eroe o ragno")
		return
	var dir := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shotdir="):
			dir = a.substr(10)
	var sp0 := global_position
	print("DAXSPIDERPROBE parent=", get_parent().name, " ppos=", (get_parent() as Node3D).global_position, " local=", position)
	var fq := PhysicsRayQueryParameters3D.create(sp0, sp0 + Vector3.DOWN * 5.0, 0xFFFFFFFF)
	var fh := get_world_3d().direct_space_state.intersect_ray(fq)
	var floor_p: Vector3 = fh["position"] if not fh.is_empty() else sp0 + Vector3.DOWN * 2.4
	GameState.god = false
	GameState.torch_on = true
	var axis := ((get_parent() as Node3D).global_transform.basis * Vector3(0, 0, 1)).normalized()
	var yaw_a := atan2(-axis.x, -axis.z)
	var from := floor_p - axis * 6.0
	pl.teleport(from, yaw_a, deg_to_rad(8))      # guarda lungo il condotto
	print("DAXSPIDERPROBE ragno=", sp0, " eroe=", from, " hp=", GameState.health)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/s1_prima_lontano.png" % dir)
	var hp0 := GameState.health
	pl.teleport(floor_p - axis * 2.2, yaw_a, deg_to_rad(-30))
	var t := 0.0
	var n := 0
	while t < 5.0:
		await get_tree().create_timer(0.35).timeout
		t += 0.35
		await RenderingServer.frame_post_draw
		if n < 8:
			get_viewport().get_texture().get_image().save_png("%s/s2_attacco_%d.png" % [dir, n])
			n += 1
		print("DAXSPIDERPROBE t=%.2f mode=%d detached=%s bites=%d hp=%d pos=%s" % [t, mode, str(detached), bites, GameState.health, str(global_position)])
	print("DAXSPIDERPROBE fine hp %d -> %d bites=%d" % [hp0, GameState.health, bites])
	get_tree().quit()

func _basis_for(n: Vector3, f: Vector3) -> Basis:
	var z := -f.slide(n).normalized()      # il ragno guarda verso -Z locale
	var x := n.cross(z).normalized()
	return Basis(x, n, z).orthonormalized()

func _align(k: float) -> void:
	var tb := _basis_for(up, fwd)
	global_transform = Transform3D(global_transform.basis.slerp(tb, k).orthonormalized() if k < 1.0 else tb, global_position)

func _process(delta: float) -> void:
	if not is_inside_tree():
		return
	if cam == null:
		cam = get_viewport().get_camera_3d()
	if cam == null:
		return
	var dist := cam.global_position.distance_to(global_position)
	if dist > 28.0:
		return                         # lontano: fermo e senza costo
	state_t -= delta
	anim_t += delta
	var space := get_world_3d().direct_space_state
	if attacker and alive:
		bite_cd -= delta
		if mode >= 3:
			_attack_step(delta, space)
			_gait_tail(delta, dist)
			return
		if _attack_trigger(space):
			_gait_tail(delta, dist)
			return
	match mode:
		0:
			speed = lerpf(speed, want_speed, minf(1.0, delta * 5.0))
			var p := global_position + fwd * speed * delta
			if plane_mode:
				if bounds_fn.is_valid() and not bounds_fn.call(p):
					mode = 2
					turn_target = PI * randf_range(0.6, 1.0)
					speed = 0.0
				else:
					global_position = p
				_align(minf(1.0, delta * 8.0))
				if state_t <= 0.0 and mode == 0:
					mode = 1 if randf() < 0.5 else 2
					state_t = randf_range(0.5, 1.5)
					turn_target = randf_range(-1.6, 1.6)
					speed = 0.0
				_gait_tail(delta, dist)
				return
			# spigolo concavo davanti: sale sulla nuova superficie
			var a := p + up * 0.12
			var q := PhysicsRayQueryParameters3D.create(a, a + fwd * 0.4, mask)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var nn: Vector3 = hit["normal"]
				var old_up := up
				up = nn
				fwd = old_up
				p = hit["position"] + nn * 0.02
			else:
				# segue la superficie sotto di se'
				var q2 := PhysicsRayQueryParameters3D.create(p + up * 0.2, p - up * 0.4, mask)
				var h2 := space.intersect_ray(q2)
				if h2.is_empty():
					mode = 2          # niente superficie: torna indietro ruotando
					turn_target = PI
					speed = 0.0
				else:
					p = (h2["position"] as Vector3) + up * 0.0
					up = up.slerp(h2["normal"], minf(1.0, delta * 6.0)).normalized()
			global_position = p
			_align(minf(1.0, delta * 8.0))
			if state_t <= 0.0:
				mode = 1 if randf() < 0.5 else 2
				state_t = randf_range(0.6, 1.8)
				turn_target = randf_range(-1.6, 1.6)
				speed = 0.0
		1:
			speed = 0.0
			if state_t <= 0.0:
				mode = 0
				state_t = randf_range(2.0, 5.0)
		2:
			speed = 0.0
			var step := clampf(turn_target, -delta * 1.4, delta * 1.4)
			turn_target -= step
			fwd = fwd.rotated(up, step)
			_align(1.0)
			if absf(turn_target) < 0.02:
				mode = 0
				state_t = randf_range(2.0, 5.0)
	_gait_tail(delta, dist)

func _gait_tail(delta: float, dist: float) -> void:
	if dist < detail_dist:
		gait.update(delta, 0, 0.0)
		var body: Node3D = rig["body"]
		body.position.y = 0.5 - gait.dip
		body.rotation.z = gait.sway
	else:
		gait.seeded = false

## cerca la superficie piu' vicina lungo una direzione (soffitto: Vector3.UP) e vi si appoggia
func snap(dir := Vector3.UP, reach := 4.0) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + dir * reach, mask)
	var h := space.intersect_ray(q)
	if h.is_empty():
		return false
	up = h["normal"]
	global_position = (h["position"] as Vector3) + up * 0.0
	fwd = Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	fwd = fwd.rotated(up, randf() * TAU)
	_align(1.0)
	return true

## muore al colpo: schizzo di materia verde, squittio, macchia sulla superficie, sparisce
func die(hit_pos := Vector3.ZERO) -> void:
	if not alive:
		return
	alive = false
	set_process(false)
	var at := hit_pos if hit_pos != Vector3.ZERO else global_position
	var pr := get_parent()
	if pr != null:
		ClimbSpider.splat(pr, at, up, root_scale)
	killed.emit(self)
	if hitbox != null:
		hitbox.collision_layer = 0
	queue_free()

## schizzo e macchia di un ragno ucciso (anche per i ragnetti del vetro del reattore che sono solo istanze di un MultiMesh)
static func splat(pr: Node, at: Vector3, normal: Vector3, scl: float) -> void:
	var c := CPUParticles3D.new()
	c.amount = 14
	c.one_shot = true
	c.explosiveness = 1.0
	c.lifetime = 0.6
	c.direction = normal
	c.spread = 70.0
	c.initial_velocity_min = 0.6
	c.initial_velocity_max = 1.8
	c.gravity = Vector3(0, -6.0, 0)
	var m := SphereMesh.new()
	m.radius = 0.012
	m.height = 0.03
	m.radial_segments = 4
	m.rings = 2
	c.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.4, 0.05)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.5, 0.05)
	mat.emission_energy_multiplier = 0.6
	c.material_override = mat
	pr.add_child(c)
	c.global_position = at
	c.emitting = true
	c.get_tree().create_timer(1.2).timeout.connect(c.queue_free)
	var st := MeshInstance3D.new()      # macchia: disco piatto verde scuro appoggiato alla superficie
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * clampf(scl * 2.4, 0.1, 0.5)
	st.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.14, 0.24, 0.04, 0.85)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.roughness = 0.2
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.material_override = sm
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pr.add_child(st)
	st.global_position = at + normal * 0.01
	var xb := normal.cross(Vector3.RIGHT if absf(normal.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD).normalized()
	st.global_transform.basis = Basis(xb, normal.cross(xb).normalized(), normal)
	Sfx.play("squeal", -6.0, randf_range(1.1, 1.5))
