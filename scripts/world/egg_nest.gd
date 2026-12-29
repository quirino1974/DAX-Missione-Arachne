class_name EggNest
extends StaticBody3D
## Nido di uova di ragno appeso al soffitto davanti al reattore.
## Quattro stadi con modelli propri (integro, incrinato, rotto, vuoto), barra di vita interna, uova che pulsano, luce verde che pulsa e gocce di liquido.
## Quando il giocatore si avvicina (entro `guard_dist`) chiama le tre guardie (ragni normali, mai il gigante) tramite `spawn_cb`.
## Si puo' distruggere con le armi: ogni colpo scheggia le uova e spruzza liquido verde; a zero crolla, le guardie restano e diventano piu' aggressive.

signal destroyed
signal guards_called

var max_hp := 60
var hp := 60
var stage := 0
var guard_dist := 7.0
var spawn_cb := Callable()          # Callable(index:int) -> Enemy
var guards: Array = []
var called := false
var announced := false              # Allarme anticipato gia' dato
var dead := false
var damage_taken := 0               # contatore del danno inflitto al nido
var t := 0.0
var holder: Node3D
var stages: Array = []
var glow: OmniLight3D
var drips: CPUParticles3D
var col: CollisionShape3D
var pool: Node3D                    # Pozza di liquido tossico sul pavimento sotto il nido (mesh piatta lucida, bolle)
var pool_mat: StandardMaterial3D
var pool_hit_t := 0.0
var drop_snd: AudioStreamPlayer3D
var drop_t := 1.5
var floor_drop := 3.7               # distanza dal soffitto del nido al pavimento (corretta con un raggio quando e' nel mondo)
const POOL_R := 1.45

# ---- uova e bozzoli distruggibili e bruciabili attorno al nido, ragnatele, fuoco, suono
var spawn_small_cb := Callable()    # Callable(pos:Vector3) -> Enemy: ragnetto che esce da un uovo (impostato da Convoy)
var eggs: Array = []
var webs: Array = []
var eggs_total := 0
var eggs_destroyed := 0
var eggs_burnt := 0
var small: Array = []
var burning := false                # il nido appeso brucia
var burn_t := 0.0
var burn_hurt_t := 0.0
var heat := 0.0
var charred := false
var cleared := false
var fire_node: Node3D
var fire_light: OmniLight3D
var nest_snd: AudioStreamPlayer3D
var mist: CPUParticles3D
var near_t := 0.0
static var char_mat: StandardMaterial3D
const LAYOUT := [
	# [tipo, dx, dz, scala, inclinazione x, inclinazione z] rispetto al nido: sotto, lungo le pareti, senza chiudere il passaggio dalla scala alla porta nucleare
	["egg_a", -2.6, -3.0, 1.0, 0, 0], ["egg_b", -1.5, -3.3, 0.9, 0, 0], ["egg_a", -0.3, -3.1, 1.1, 0, 0], ["egg_b", 0.9, -3.4, 1.0, 0, 0],
	["egg_a", 1.8, -2.9, 0.85, 0, 0], ["egg_a", -1.9, -2.2, 0.7, 0, 0], ["egg_b", 0.3, -2.3, 0.75, 0, 0],
	["egg_a", 1.0, 3.3, 1.0, 0, 0], ["egg_b", 2.0, 3.1, 0.9, 0, 0], ["egg_a", -0.4, 3.2, 0.8, 0, 0],
	["cocoon", 1.7, -2.4, 1.0, 0, -0.2], ["cocoon", 1.7, 3.0, 1.0, 0, -0.2],
	["cocoon", -3.0, -3.7, 0.95, -0.2, 0], ["cocoon", -0.9, -3.7, 1.0, -0.2, 0], ["cocoon", 1.4, -3.7, 0.9, -0.2, 0],
]

static func make() -> EggNest:
	var n := EggNest.new()
	n.name = "NidoUova"
	n.holder = Node3D.new()
	n.add_child(n.holder)
	for i in 4:
		var old: bool = "--oldnest" in OS.get_cmdline_user_args()      # solo per le foto "prima" della modifica
		var sc := (load("res://assets/models/props/egg_nest_v2_%d.glb" % i) if (not old and ResourceLoader.exists("res://assets/models/props/egg_nest_v2_%d.glb" % i)) else load("res://assets/models/props/egg_nest_%d.glb" % i)) as PackedScene
		var m := sc.instantiate() as Node3D
		m.visible = i == 0
		n.holder.add_child(m)
		n.stages.append(m)
	n.col = CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.3
	n.col.shape = sh
	n.col.position.y = -0.5
	n.add_child(n.col)
	n.glow = OmniLight3D.new()
	n.glow.light_color = Color(0.25, 0.7, 0.18)
	n.glow.light_energy = 1.0
	n.glow.omni_range = 7.0
	n.glow.position.y = -0.9
	n.glow.shadow_enabled = false
	n.add_child(n.glow)
	n.drips = CPUParticles3D.new()
	n.drips.amount = 10
	n.drips.lifetime = 1.6
	n.drips.direction = Vector3.DOWN
	n.drips.spread = 8.0
	n.drips.initial_velocity_min = 0.2
	n.drips.initial_velocity_max = 0.6
	n.drips.gravity = Vector3(0, -3.0, 0)
	var dm := SphereMesh.new()                 # gocce minuscole (particelle, non oggetti di scena)
	dm.radius = 0.015
	dm.height = 0.04
	dm.radial_segments = 5
	dm.rings = 3
	n.drips.mesh = dm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 1.0, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.9, 0.1)
	mat.emission_energy_multiplier = 1.5
	n.drips.material_override = mat
	n.drips.position = Vector3(0, -0.9, 0)
	n.add_child(n.drips)
	if not ("--oldnest" in OS.get_cmdline_user_args()):
		n._build_pool()
	return n

## pozza tossica sotto il nido: modello Blender piatto (toxic_pool.glb) con liquido verde-giallo lucido e bolle, un suono di goccia che cade
func _build_pool() -> void:
	pool = Node3D.new()
	pool.name = "PozzaTossica"
	var res := load("res://assets/models/props/toxic_pool.glb") as PackedScene
	if res != null:
		pool.add_child(res.instantiate())
	pool.position = Vector3(0, -floor_drop, 0)
	pool.rotation.y = 0.7
	add_child(pool)
	pool_mat = null
	var mi := pool.find_children("*", "MeshInstance3D", true, false)
	for m in mi:
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pl2 := OmniLight3D.new()                 # riflesso verde sul pavimento, senza ombre
	pl2.light_color = Color(0.45, 1.0, 0.2)
	pl2.light_energy = 0.08      # Pozza meno luminosa (prima 0.25)
	pl2.omni_range = 3.2
	pl2.shadow_enabled = false
	pl2.position = Vector3(0, 0.35, 0)
	pool.add_child(pl2)
	var fog := CPUParticles3D.new()              # nebbiolina e bolle che salgono dalla pozza
	fog.amount = 7
	fog.lifetime = 3.0
	fog.direction = Vector3.UP
	fog.spread = 20.0
	fog.initial_velocity_min = 0.05
	fog.initial_velocity_max = 0.18
	fog.gravity = Vector3.ZERO
	fog.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fog.emission_sphere_radius = 0.9
	var fm := SphereMesh.new()
	fm.radius = 0.12
	fm.height = 0.24
	fm.radial_segments = 6
	fm.rings = 3
	fog.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.3, 0.6, 0.15, 0.05)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fog.material_override = fmat
	fog.scale_amount_min = 0.6
	fog.scale_amount_max = 1.8
	fog.position = Vector3(0, 0.08, 0)
	pool.add_child(fog)
	drop_snd = AudioStreamPlayer3D.new()
	drop_snd.stream = _drop_stream()
	drop_snd.bus = "Ambient"
	drop_snd.volume_db = -14.0
	drop_snd.unit_size = 3.0
	drop_snd.max_distance = 14.0
	pool.add_child(drop_snd)

func _ready() -> void:
	add_to_group("nest_flammable")
	if pool != null:
		get_tree().create_timer(1.5).timeout.connect(_find_floor)
	if not ("--oldnest" in OS.get_cmdline_user_args()):
		get_tree().create_timer(1.7).timeout.connect(_populate)
	if "--eggview" in OS.get_cmdline_user_args():
		call_deferred("_egg_view_test")
	if "--nestview" in OS.get_cmdline_user_args():
		call_deferred("_view_test")

func _nshot(nm: String) -> void:
	var dir := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shotdir="):
			dir = a.substr(10)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])
	print("DAXNESTSHOT ", nm)

## prova (nestview [--oldnest]): foto del nido e della pozza dal punto di vista dell'eroe, con torcia e al buio, da lontano e da vicino
func _view_test() -> void:
	await get_tree().create_timer(16.0).timeout
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null or not pl.has_method("teleport"):
		return
	var tag := "vecchio" if "--oldnest" in OS.get_cmdline_user_args() else "nuovo"
	var base := global_position
	var spots := [["lontano", Vector3(-5.2, -3.4, 0.0), 0.0, 28.0], ["medio", Vector3(-3.0, -3.4, 0.6), 0.0, 40.0], ["sotto", Vector3(-0.6, -3.4, 1.3), 0.0, 62.0], ["pozza", Vector3(-3.6, -3.4, -1.0), 0.0, -30.0]]
	for sp in spots:
		var hp: Vector3 = base + (get_parent() as Node3D).global_transform.basis * (sp[1] as Vector3)
		hp.y = base.y - 3.55
		var look: Vector3 = (base + Vector3(0, -0.8 if sp[0] != "pozza" else -floor_drop, 0)) - hp
		look.y = 0.0
		for tc in [true, false]:
			if sp[0] == "pozza" and not tc:
				continue
			GameState.torch_on = tc
			pl.teleport(hp, atan2(-look.x, -look.z), deg_to_rad(sp[3]))
			await get_tree().create_timer(1.2).timeout
			await _nshot("n_%s_%s_%s" % [tag, sp[0], "torcia" if tc else "buio"])
	GameState.torch_on = true
	print("DAXNEST fine pool=", pool != null, " floor_drop=", floor_drop)
	get_tree().quit()

## raggio verso il basso: la pozza si appoggia sul pavimento vero
func _find_floor() -> void:
	if pool == null or not is_inside_tree():
		return
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, -1.0, 0), global_position + Vector3(0, -9.0, 0))
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		floor_drop = global_position.y - (hit["position"] as Vector3).y
		pool.global_position = Vector3(global_position.x, (hit["position"] as Vector3).y + 0.01, global_position.z)

func _drop_stream() -> AudioStreamWAV:
	var n := 2400
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / 22050.0
		var f := 1500.0 - 7000.0 * t
		var env := exp(-t * 38.0)
		var v := int(clampf(sin(TAU * maxf(f, 380.0) * t) * env * 0.7, -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.data = data
	return w

func _pool_tick(delta: float) -> void:
	if pool == null:
		return
	drop_t -= delta
	if drop_t <= 0.0:
		drop_t = randf_range(1.2, 3.5)
		if not dead and drop_snd != null:
			drop_snd.pitch_scale = randf_range(0.8, 1.3)
			drop_snd.play()
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	var d := pool.global_position - pl.global_position
	if Vector2(d.x, d.z).length() < POOL_R * pool.scale.x and absf(d.y + 0.15) < 0.7:
		pool_hit_t -= delta
		if pool_hit_t <= 0.0:
			pool_hit_t = 1.4
			GameState.hurt(1)      # danno lento, solo se si cammina nel liquido
	else:
		pool_hit_t = minf(pool_hit_t, 0.6)

func _process(delta: float) -> void:
	t += delta
	_pool_tick(delta)
	_nest_tick(delta)
	if burning:
		_burn_tick(delta)
	if dead:
		return
	var life := float(hp) / float(max_hp)
	var pulse := 0.5 + 0.5 * sin(t * (2.0 + 2.0 * (1.0 - life)))
	glow.light_energy = 0.15 + 0.35 * pulse * (0.4 + life)      # Meno abbagliante a torcia accesa
	holder.scale = Vector3.ONE * (1.0 + 0.025 * pulse)
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl != null and not called and not announced and global_position.distance_to(pl.global_position) < guard_dist + 6.0:
		announced = true
		Enemy.announce_incoming(get_tree(), "spider", global_position + Vector3(0, -3.0, 0), 2.6, 3)      # Il drone avvisa prima che escano le guardie
	if pl != null and not called and global_position.distance_to(pl.global_position) < guard_dist:
		call_guards()

func call_guards() -> void:
	if called:
		return
	called = true
	guards_called.emit()
	Sfx.play("scratch", -4.0, 0.7)
	if not spawn_cb.is_valid():
		return
	for i in 3:
		var e = spawn_cb.call(i)
		if e != null:
			guards.append(e)

func take_damage(n: int, hit_pos := Vector3.ZERO) -> void:
	_hurt(maxi(n, 18) if GameState.shot_dd else n, hit_pos, false)      # Un dum dum vale un colpo pesante

func _hurt(n: int, hit_pos: Vector3, quiet: bool) -> void:
	if dead:
		return
	hp = maxi(0, hp - n)
	damage_taken += n
	if not quiet:
		Sfx.play("hit", -6.0, randf_range(0.6, 0.9))
	splash(hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0, -0.8, 0), 14)
	if not called:
		call_guards()
	for g in guards:                                # le guardie reagiscono: piu' veloci e furiose
		if is_instance_valid(g) and g.get("speed") != null and not g.has_meta("furious"):
			g.set_meta("furious", true)
			g.speed = float(g.speed) * 1.3
	var life := float(hp) / float(max_hp)
	var ns := 0
	if life <= 0.0:
		ns = 3
	elif life <= 0.33:
		ns = 2
	elif life <= 0.66:
		ns = 1
	if ns != stage:
		set_stage(ns)
	if hp <= 0:
		collapse()

func set_stage(s: int) -> void:
	stage = s
	for i in stages.size():
		(stages[i] as Node3D).visible = i == s
	if charred:
		_char_look()
	splash(global_position + Vector3(0, -0.8, 0), 24)

func collapse() -> void:
	dead = true
	destroyed.emit()
	Sfx.play("thud", -2.0, 0.7)
	glow.light_energy = 0.0
	drips.emitting = false
	splash(global_position + Vector3(0, -1.0, 0), 40)
	col.set_deferred("disabled", true)
	collision_layer = 0
	# macchia verde a terra sotto il nido
	var tw := create_tween()
	tw.tween_property(holder, "scale", Vector3.ONE * 0.9, 0.4)
	if pool != null:      # il nido crollato versa tutto: la pozza si allarga
		tw.parallel().tween_property(pool, "scale", Vector3(1.3, 1.0, 1.3), 2.5)
	if burning:      # crollato mentre brucia: resta nero
		charred = true
		_char_look()
	_check_cleared()

func splash(pos: Vector3, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.9
	p.direction = Vector3.DOWN
	p.spread = 80.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -9.0, 0)
	var m := SphereMesh.new()
	m.radius = 0.03
	m.height = 0.07
	m.radial_segments = 5
	m.rings = 3
	p.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 1.0, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.9, 0.1)
	mat.emission_energy_multiplier = 1.2
	p.material_override = mat
	get_parent().add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.4).timeout.connect(p.queue_free)


# ======================================================================: uova, bozzoli, ragnatele, fuoco, suono
func _populate() -> void:
	if not is_inside_tree() or not eggs.is_empty():
		return
	var par := get_parent()
	var space := get_world_3d().direct_space_state
	var fy := global_position.y - floor_drop
	for L in LAYOUT:
		var wp := global_position + _off(float(L[1]), float(L[2]))      # Offset nel riferimento del nido (il pozzo e' ruotato di -90 gradi: prima le uova finivano lungo il passaggio)
		var q := PhysicsRayQueryParameters3D.create(wp + Vector3(0, -1.0, 0), wp + Vector3(0, -9.0, 0))
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf((hit["position"] as Vector3).y - fy) > 0.35:
			continue
		var e := NestEgg.make(String(L[0]), float(L[3]) * 1.25)
		e.nest = self
		par.add_child(e)
		e.global_position = hit["position"]
		e.rotation = Vector3(float(L[4]), 0.0, float(L[5]))
		if String(L[0]) == "cocoon":      # Volto e mano verso la zona di passaggio (asse del pozzo, un po' verso la scala da cui arriva l'eroe), non verso un muro
			var tl := to_local(e.global_position)
			e.face_local(-2.5, -tl.z)
		eggs.append(e)
	eggs_total = eggs.size()
	_build_webs(par, fy)
	nest_snd = AudioStreamPlayer3D.new()
	nest_snd.stream = _nest_stream()
	nest_snd.bus = "Ambient"
	nest_snd.volume_db = -9.0
	nest_snd.unit_size = 5.0
	nest_snd.max_distance = 20.0
	nest_snd.position = Vector3(0, -floor_drop * 0.5, 0)
	add_child(nest_snd)
	nest_snd.play()
	mist = CPUParticles3D.new()      # nebbiolina bassa sopra le uova
	mist.amount = 12
	mist.lifetime = 4.0
	mist.direction = Vector3.UP
	mist.spread = 15.0
	mist.initial_velocity_min = 0.03
	mist.initial_velocity_max = 0.1
	mist.gravity = Vector3.ZERO
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(2.8, 0.1, 3.3)
	mist.scale_amount_min = 1.0
	mist.scale_amount_max = 2.2
	mist.color_ramp = NestEgg._ramp([Color(0.45, 0.8, 0.3, 0.0), Color(0.45, 0.8, 0.3, 0.1), Color(0.4, 0.7, 0.3, 0.0)], [0.0, 0.3, 1.0])
	var qm := QuadMesh.new()
	qm.size = Vector2(1.2, 0.7)
	mist.mesh = qm
	mist.material_override = NestEgg._billboard_mat(false)
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.position = Vector3(0, -floor_drop + 0.35, 0)
	add_child(mist)
	mist.emitting = true

## offset orizzontale (dx, dz) nel riferimento del nido, non in quello del mondo
func _off(dx: float, dz: float) -> Vector3:
	return global_transform.basis * Vector3(dx, 0.0, dz)

func _build_webs(par: Node, fy: float) -> void:
	# [tipo, dx, y sopra il pavimento, dz, rotazione gradi x/y/z, scala]
	var W := [["strands", -0.3, 3.1, 0.2, Vector3(0, 0, 0), 1.2], ["strands", 0.6, 3.0, -0.4, Vector3(0, 90, 0), 1.1], ["strands", -1.4, 2.4, -3.2, Vector3(0, 20, 0), 1.3],
		["strands", 0.8, 2.6, -3.3, Vector3(0, -30, 0), 1.2], ["corner", 2.5, 0.0, -3.6, Vector3(0, 0, 0), 1.3], ["corner", 2.5, 0.0, 3.6, Vector3(0, 90, 0), 1.3],
		["strands", 2.2, 2.8, 0.0, Vector3(0, 90, 0), 1.3], ["strands", -2.2, 3.0, -2.6, Vector3(0, 40, 0), 1.0]]
	for w in W:
		var nw := NestWeb.new()
		nw.nest = self
		par.add_child(nw)
		nw.global_position = global_position + _off(float(w[1]), float(w[3]))
		nw.global_position.y = fy + float(w[2])
		Webs.place(nw, String(w[0]), Vector3.ZERO, w[4] as Vector3, float(w[5]), true)
		webs.append(nw)

func small_alive() -> int:
	var n := 0
	for e in small:
		if is_instance_valid(e) and e.get("state") != null and int(e.state) != Enemy.S.DEAD:
			n += 1
	return n

func spawn_small(pos: Vector3) -> void:
	if not spawn_small_cb.is_valid():
		return
	var e = spawn_small_cb.call(pos)
	if e != null:
		small.append(e)

func web_burnt() -> void:
	pass

## un uovo o bozzolo e' stato rotto o bruciato: conteggio, messaggio, nido sgombro
func egg_gone(e: NestEgg, how: String) -> void:
	eggs_destroyed += 1
	if how == "burnt":
		eggs_burnt += 1
	fire_changed()
	if cleared:
		return
	GameState.message.emit("Nest eggs destroyed: %d / %d" % [eggs_destroyed, eggs_total])
	_check_cleared()

func _check_cleared() -> void:
	if cleared or eggs_total == 0 or eggs_destroyed < eggs_total or not dead:
		return
	cleared = true
	GameState.flags["nest_cleared"] = true      # Unico aggancio alla storia, nessun obiettivo nuovo
	GameState.convoy_event.emit("nest_cleared")
	GameState.message.emit("The nest is dead.")
	if nest_snd != null:
		var tw := create_tween()
		tw.tween_property(nest_snd, "volume_db", -60.0, 3.0)
		tw.tween_callback(nest_snd.stop)

func _nest_tick(delta: float) -> void:
	near_t -= delta
	if near_t > 0.0:
		return
	near_t = 0.3
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	for e in eggs:       # solo le uova vicine all'eroe pulsano (risparmio sul telefono)
		if is_instance_valid(e):
			(e as NestEgg).set_process((e as NestEgg).global_position.distance_to(pl.global_position) < 22.0 or (e as NestEgg).state == NestEgg.St.BURNING)
	if nest_snd != null and not cleared:
		var live := float(eggs_total - eggs_destroyed) / float(maxi(eggs_total, 1))
		nest_snd.volume_db = lerpf(-24.0 if dead else -9.0, -9.0 if not dead else -14.0, live)

# ---- il nido appeso brucia
func flame_center() -> Vector3:
	return global_position + Vector3(0, -0.8, 0)

func flame(amount: float) -> void:
	if dead and charred:
		return
	heat += amount * 0.55
	if not burning and not charred and heat >= 1.0:
		ignite()

func ignite() -> void:
	if burning or charred:
		return
	burning = true
	burn_t = 0.0
	fire_node = NestEgg.make_fire(1.3, 0.9)
	fire_node.position = Vector3(0, -1.6, 0)
	add_child(fire_node)
	fire_node.scale = Vector3.ONE * 1.6
	Sfx.play("flame", -10.0, 0.7)
	if not called:
		call_guards()
	fire_changed()

func _burn_tick(delta: float) -> void:
	burn_t += delta
	burn_hurt_t -= delta
	if burn_hurt_t <= 0.0:
		burn_hurt_t = 0.5
		if not dead:
			_hurt(4, flame_center(), true)
	if burn_t > 3.0 and not charred:
		charred = true
		_char_look()
	if burn_t > 9.0:
		burning = false
		if fire_node != null:
			fire_node.queue_free()
			fire_node = null
		if not dead:
			hp = 0
			_hurt(1, flame_center(), true)
		fire_changed()

func _char_look() -> void:
	if char_mat == null:
		char_mat = StandardMaterial3D.new()
		char_mat.albedo_color = Color(0.03, 0.028, 0.026)
		char_mat.roughness = 0.9
		char_mat.emission_enabled = true
		char_mat.emission = Color(0.6, 0.15, 0.02)
		char_mat.emission_energy_multiplier = 0.12
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = char_mat

## una sola luce calda per tutto il nido, solo mentre qualcosa brucia (nessuna luce per uovo)
func fire_changed() -> void:
	var pts: Array = []
	for e in eggs:
		if is_instance_valid(e) and (e as NestEgg).state == NestEgg.St.BURNING:
			pts.append((e as NestEgg).global_position + Vector3(0, 0.5, 0))
	if burning:
		pts.append(global_position + Vector3(0, -1.2, 0))
	if pts.is_empty():
		if fire_light != null:
			fire_light.light_energy = 0.0
			fire_light.visible = false
		return
	if fire_light == null:
		fire_light = OmniLight3D.new()
		fire_light.light_color = Color(1.0, 0.5, 0.15)
		fire_light.omni_range = 9.0
		fire_light.shadow_enabled = false
		get_parent().add_child(fire_light)
	var c := Vector3.ZERO
	for p in pts:
		c += p as Vector3
	fire_light.visible = true
	fire_light.global_position = c / float(pts.size())
	fire_light.light_energy = clampf(1.0 + 0.5 * float(pts.size()), 1.0, 4.0)

## suono del nido (generato qui, nessun file): battito lento, respiro e scricchiolii in un ciclo di 6 s; ascolto non verificato dal dev
static func _nest_stream() -> AudioStreamWAV:
	var rate := 16000
	var n := rate * 6
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1790
	var low := 0.0
	for i in n:
		var tt := float(i) / float(rate)
		var cyc := fmod(tt, 1.5)
		var beat := sin(TAU * 52.0 * cyc) * exp(-cyc * 16.0) * 0.8
		var c2 := cyc - 0.3
		if c2 > 0.0:
			beat += sin(TAU * 44.0 * c2) * exp(-c2 * 18.0) * 0.5
		low = low * 0.96 + rng.randf_range(-1.0, 1.0) * 0.04
		var breath := low * (0.5 - 0.5 * cos(TAU * tt / 3.0)) * 2.2
		var creak := 0.0
		for st in [0.9, 2.6, 4.4]:
			var u := tt - float(st)
			if u > 0.0 and u < 0.3:
				var f := 330.0 - 280.0 * u
				var sq := fmod(tt * f, 1.0) * 2.0 - 1.0
				creak += sq * sin(PI * u / 0.3) * 0.12 * (0.6 + 0.4 * sin(u * 90.0))
		var v := clampf(beat * 0.7 + breath * 0.5 + creak, -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 24000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	w.data = data
	return w

## prova (eggview): foto da piu' angoli prima, dopo i colpi (pistola, fucile, dum dum) e durante l'incendio col lanciafiamme. Uscita: --shotdir=
func _egg_view_test() -> void:
	await get_tree().create_timer(16.0).timeout
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null or not pl.has_method("teleport"):
		return
	GameState.torch_on = true
	var fy := global_position.y - floor_drop
	# [nome, dx, dz, bersaglio dx, bersaglio dz, beccheggio gradi]
	var spots := [["ovest", -4.8, 0.2, 0.5, -2.8, 8.0], ["sud", -1.0, 2.2, 0.8, -2.6, 8.0], ["est", 1.7, 0.8, -1.5, -3.2, 10.0], ["cocoon", 0.2, 0.3, 1.7, -2.4, 10.0], ["sopra", -4.5, 2.5, 1.6, 3.2, 8.0], ["alto", -3.0, 0.0, 0.0, 0.0, 30.0], ["vicino", -1.3, -0.3, -0.3, -3.1, 12.0]]
	await _egg_round("prima", spots, pl, fy)
	await _face_round("prima", pl, fy)
	print("DAXEGG uova=", eggs_total, " live=", _live_eggs(), " webs=", webs.size())
	# armi: pistola (non rompe), fucile (rompe), dum dum (esplode), un bozzolo a colpi
	var live: Array = []
	for e in eggs:
		if is_instance_valid(e) and (e as NestEgg).is_live():
			live.append(e)
	var north: Array = []
	for e in live:
		if to_local((e as NestEgg).global_position).z < -2.0 and (e as NestEgg).kind != "cocoon":
			north.append(e)
	if north.size() >= 4:
		(north[0] as NestEgg).take_damage(1, (north[0] as NestEgg).flame_center())
		for k in 3:
			(north[1] as NestEgg).take_damage(2, (north[1] as NestEgg).flame_center())
		GameState.shot_dd = true
		(north[2] as NestEgg).take_damage(2, (north[2] as NestEgg).flame_center())
		GameState.shot_dd = false
	for e in live:
		if (e as NestEgg).kind == "cocoon":
			GameState.shot_dd = true
			(e as NestEgg).take_damage(2, (e as NestEgg).flame_center())
			GameState.shot_dd = false
			break
	await get_tree().create_timer(2.0).timeout
	await _egg_round("dopo_armi", spots, pl, fy)
	print("DAXEGG dopo armi distrutte=", eggs_destroyed, "/", eggs_total, " scoppiate=", NestEgg.bursts)
	# lanciafiamme: raffiche dal punto "sud" verso le uova e i bozzoli ancora intatti
	var sp: Array = spots[1]
	var hp := global_position + _off(float(sp[1]), float(sp[2]))
	hp.y = fy
	var cam := pl.get("cam") as Camera3D
	var ti := 0
	for tgt in [Vector2(0.8, -2.6), Vector2(1.7, -2.4), Vector2(0.0, -1.0), Vector2(1.4, 3.2), Vector2(1.7, 3.0)]:
		var lk := global_position + _off(tgt.x, tgt.y)
		lk.y = fy + (0.5 if tgt.y != -1.0 else 2.6)
		var look := lk - (hp + Vector3(0, 1.5, 0))
		pl.teleport(hp, atan2(-look.x, -look.z), asin(look.normalized().y))
		await get_tree().create_timer(0.3).timeout
		for k in 16:
			var fw := -cam.global_transform.basis.z
			NestEgg.flame_hit(get_tree(), get_world_3d().direct_space_state, cam.global_position, fw, 11.0, pl.get_rid(), k)
			await get_tree().create_timer(0.11).timeout
		if ti == 0 or ti == 2:
			await _nshot("e_fiamma_%d" % ti)
		ti += 1
	for tt in [[1.0, 1], [2.0, 3], [3.0, 6], [4.0, 10]]:
		await get_tree().create_timer(float(tt[0])).timeout
		await _egg_round("fuoco_%d" % int(tt[1]), spots.slice(0, 3), pl, fy)
	print("DAXEGG fuoco bruciate=", eggs_burnt, " distrutte=", eggs_destroyed, "/", eggs_total, " nido_brucia=", burning, " nido_dead=", dead, " ignitions=", NestEgg.ignitions, " webs_bruciate=", NestWeb.burnt_count)
	await get_tree().create_timer(10.0).timeout
	await _egg_round("dopo_fuoco", spots, pl, fy)
	print("DAXEGG fine distrutte=", eggs_destroyed, "/", eggs_total, " nido_dead=", dead, " cleared=", cleared, " charred=", charred)
	get_tree().quit()

## Foto del volto e della mano dei bozzoli, a 1,7 m davanti al volto (dove guarda), e una dal passaggio
func _face_round(tag: String, pl: Node3D, fy: float) -> void:
	var k := 0
	for e in eggs:
		if not is_instance_valid(e) or (e as NestEgg).kind != "cocoon":
			continue
		var ne := e as NestEgg
		var hp := ne.global_position + ne.face_dir() * 1.7
		hp.y = fy
		var look := ne.global_position + Vector3(0, 1.45, 0) - (hp + Vector3(0, 1.5, 0))
		pl.teleport(hp, atan2(-look.x, -look.z), asin(look.normalized().y))
		await get_tree().create_timer(0.9).timeout
		await _nshot("e_%s_volto_%d" % [tag, k])
		k += 1
		if k >= 3:
			break
	var hp2 := global_position + _off(-2.2, 0.0)      # dal passaggio, guardando il bozzolo a est-nord
	hp2.y = fy
	var lk2 := global_position + _off(1.7, -2.4)
	lk2.y = fy + 1.3
	var look2 := lk2 - (hp2 + Vector3(0, 1.5, 0))
	pl.teleport(hp2, atan2(-look2.x, -look2.z), asin(look2.normalized().y))
	await get_tree().create_timer(0.9).timeout
	await _nshot("e_%s_passaggio" % tag)

func _live_eggs() -> int:
	var n := 0
	for e in eggs:
		if is_instance_valid(e) and (e as NestEgg).is_live():
			n += 1
	return n

func _egg_round(tag: String, spots: Array, pl: Node3D, fy: float) -> void:
	for sp in spots:
		var hp := global_position + _off(float(sp[1]), float(sp[2]))
		hp.y = fy
		var lk := global_position + _off(float(sp[3]), float(sp[4]))
		lk.y = fy
		var look := lk - hp
		pl.teleport(hp, atan2(-look.x, -look.z), deg_to_rad(float(sp[5])))
		await get_tree().create_timer(0.9).timeout
		await _nshot("e_%s_%s" % [tag, sp[0]])
