class_name Bats
extends Node3D
## Sciame di pipistrelli innocui: centinaia di pipistrelli appesi a testa in giu' in ammassi al soffitto della grotta/galleria; quando l'eroe
## passa a meno di 11 m o spara/fa rumore a meno di 30 m, l'intero stormo si stacca e vola via a nuvola lungo la galleria con battito d'ali e squittii, poi si disperde.
## Nessun danno, non sono nemici. Un solo MultiMesh (1 draw call): modello proprio tools/blender/bat_lo.py (da bat.py, 275 triangoli), il battito e' fatto nello shader.

var tube: Tube
var s_pos := 34.0
var n := 220
var fled := false
var t_fly := 0.0
var player: Node3D
var mm: MultiMesh
var mmi: MultiMeshInstance3D
var d_s := PackedFloat32Array()
var d_x := PackedFloat32Array()
var d_dy := PackedFloat32Array()
var d_dir := PackedFloat32Array()
var d_spd := PackedFloat32Array()
var d_del := PackedFloat32Array()
var d_ph := PackedFloat32Array()
var d_yaw := PackedFloat32Array()
var d_sz := PackedFloat32Array()
var d_x0 := PackedFloat32Array()
var d_dy0 := PackedFloat32Array()
var center := Vector3.ZERO
var dead := {}            # Indice -> vero, bruciati dal lanciafiamme

const SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 fur : source_color = vec4(0.2, 0.15, 0.12, 1.0);
void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	float fold = INSTANCE_CUSTOM.y;
	float ax = abs(VERTEX.x);
	float f = sin(TIME * 24.0 + ph * 6.2831);
	VERTEX.y += ax * f * 0.8 * (1.0 - fold);
	VERTEX.x *= mix(1.0, 0.2, fold);
}
void fragment() {
	ALBEDO = fur.rgb;
	ROUGHNESS = 0.85;
}
"""

static func make(t: Tube, s: float, count: int) -> Bats:
	var b := Bats.new()
	b.tube = t
	b.s_pos = s
	b.n = count
	b.name = "Pipistrelli"
	return b

func _ready() -> void:
	var scn := load("res://assets/models/creatures/bat_lo.glb") as PackedScene
	if scn == null:
		return
	var inst := scn.instantiate() as Node3D
	var mesh: Mesh = null
	for c in inst.find_children("*", "MeshInstance3D", true, false):
		mesh = (c as MeshInstance3D).mesh
		break
	inst.queue_free()
	if mesh == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 426
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	sm.shader = sh
	mmi = MultiMeshInstance3D.new()
	mmi.name = "SciamePipistrelli"
	mmi.multimesh = mm
	mmi.material_override = sm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-400, -400, -400), Vector3(800, 800, 800))
	add_child(mmi)
	# ammassi: pochi grappoli lungo la volta, ognuno con decine di pipistrelli vicini
	var clusters := 5
	for i in n:
		var cl := i % clusters
		var cs := s_pos + (float(cl) - 2.0) * 1.5 + rng.randf_range(-0.6, 0.6)
		var cx := clampf(rng.randf_range(-0.7, 0.7) + sin(float(cl) * 2.1) * 0.3, -0.9, 0.9)
		var cdy := tube.hh(cs) - 0.1 - rng.randf_range(0.0, 0.12)
		d_s.append(cs)
		d_x.append(cx)
		d_dy.append(cdy)
		d_x0.append(cx)
		d_dy0.append(cdy)
		d_dir.append(1.0)
		d_spd.append(rng.randf_range(4.0, 8.5))
		d_del.append(rng.randf_range(0.0, 1.3))
		d_ph.append(rng.randf())
		d_yaw.append(rng.randf_range(0.0, TAU))
		d_sz.append(rng.randf_range(0.75, 1.1))      # apertura 33-48 cm (a 1,2-1,7 passavano davanti agli occhi come sagome nere enormi)
	center = tube.floor_point(s_pos, 0.0, tube.hh(s_pos) - 0.1)
	_apply(0.0)
	add_to_group("bats")
	GameState.noise_made.connect(_on_noise)

func _apply(t: float) -> void:
	for i in n:
		var pos := tube.floor_point(d_s[i], d_x[i], d_dy[i])
		var b: Basis
		var fold := 1.0
		var sc: float = d_sz[i]
		if fled and t > d_del[i]:
			fold = 0.0
			# direzione presa dentro il tubo: oltre le estremita' frame_at blocca s e la differenza sarebbe nulla
			var a: float = clampf(d_s[i], tube.s0, tube.s0 + tube.DS * float(tube.pos.size() - 1) - 0.6)
			var fwd := (tube.floor_point(a + 0.5, d_x[i], d_dy[i]) - tube.floor_point(a, d_x[i], d_dy[i])).normalized() * d_dir[i]
			b = Basis.looking_at(fwd, Vector3.UP) * Basis(Vector3.UP, PI)
			b = b.rotated(fwd, sin(t * 3.0 + d_ph[i] * 6.0) * 0.35)
			if t > 6.5:
				sc *= clampf(1.0 - (t - 6.5) / 1.4, 0.0, 1.0)
		else:
			b = Basis(Vector3.RIGHT, PI) * Basis(Vector3.UP, d_yaw[i])
		b = b.scaled(Vector3.ONE * (0.0 if dead.has(i) else sc))
		mm.set_instance_transform(i, Transform3D(b, pos))
		mm.set_instance_custom_data(i, Color(d_ph[i], fold, 0.0, 0.0))

## Scoppio di una granata: muoiono i pipistrelli entro il raggio
func blast_hit(c: Vector3, radius: float) -> int:
	if mm == null:
		return 0
	var hit := 0
	for i in n:
		if dead.has(i):
			continue
		var local := tube.floor_point(d_s[i], d_x[i], d_dy[i])
		if mmi.to_global(local).distance_to(c) > radius:
			continue
		dead[i] = true
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), local))
		hit += 1
	return hit

## Il getto abbatte i pipistrelli che investe (appesi o in volo); ritorna quanti ne ha presi in questo tick.
## La posizione si ricalcola da d_s/d_x/d_dy (come in _apply), senza rileggere il MultiMesh dalla scheda grafica.
func flame_hit(space: PhysicsDirectSpaceState3D, from: Vector3, fw: Vector3, rng: float) -> int:
	if mm == null or from.distance_to(mmi.to_global(tube.floor_point(d_s[0], 0.0, d_dy[0]))) > rng + 14.0:
		return 0
	var hit := 0
	var puffs := 0
	var pl := get_tree().get_first_node_in_group("player") as CollisionObject3D
	for i in n:
		if dead.has(i):
			continue
		var local := tube.floor_point(d_s[i], d_x[i], d_dy[i])
		var p := mmi.to_global(local)
		var dv := p - from
		var dist := dv.length()
		if dist > rng or dv.dot(fw) < dist * lerpf(0.86, 0.95, dist / rng):
			continue
		var q := PhysicsRayQueryParameters3D.create(from, from + dv * 0.9, 1)
		if pl != null:
			q.exclude = [pl.get_rid()]
		if not space.intersect_ray(q).is_empty():
			continue
		dead[i] = true
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), local))
		hit += 1
		if puffs < 2 and get_tree().get_nodes_in_group("flame_fx").size() < 8:
			puffs += 1
			var f := NestEgg.make_fire(0.2, 0.1)
			f.add_to_group("flame_fx")
			add_child(f)
			f.global_position = p
			var tw := f.create_tween()      # cade bruciando
			tw.tween_property(f, "global_position", p + Vector3(0, -1.6, 0), 0.7).set_ease(Tween.EASE_IN)
			tw.tween_callback(f.queue_free)
	if hit > 0:
		Sfx.play("squeal", -10.0, randf_range(1.7, 2.3))
	return hit

func _on_noise(p: Vector3, loud: float) -> void:
	if fled or n == 0 or mm == null:
		return
	if p.distance_to(center) < loud + 5.0:
		if player == null:
			player = get_tree().get_first_node_in_group("player") as Node3D
		_scare()

func _process(delta: float) -> void:
	if mm == null:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Node3D
		return
	if not fled:
		if player.global_position.distance_to(center) < 11.0:
			_scare()
		return
	t_fly += delta
	for i in n:
		if t_fly > d_del[i]:
			var tt: float = t_fly - d_del[i]
			d_s[i] += d_dir[i] * d_spd[i] * delta * minf(1.0, tt * 1.5)
			d_x[i] = clampf(d_x0[i] + sin(tt * 1.7 + d_ph[i] * 9.0) * 0.55, -1.0, 1.0)
			var rise: float = minf(1.0, tt * 1.2)
			var top: float = tube.hh(d_s[i]) - 0.25      # volano sopra la testa dell'eroe (occhi a 1,6 m)
			var fly_dy: float = minf(2.15 + 0.35 * sin(tt * 2.3 + d_ph[i] * 7.0), top)
			d_dy[i] = lerpf(d_dy0[i], fly_dy, rise)
	_apply(t_fly)
	if t_fly > 8.2:
		queue_free()

func _scare() -> void:
	if fled:
		return
	fled = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var tan := (tube.floor_point(s_pos + 1.0, 0.0) - tube.floor_point(s_pos, 0.0)).normalized()
	var away := 1.0
	if player != null:
		away = 1.0 if (center - player.global_position).dot(tan) > 0.0 else -1.0
	for i in n:
		d_dir[i] = away if rng.randf() < 0.82 else -away      # la maggior parte fugge dall'eroe, qualcuno dall'altra parte
	# polvere dal soffitto, battito d'ali e squittii
	var dust := CPUParticles3D.new()
	dust.amount = 60
	dust.one_shot = true
	dust.explosiveness = 0.9
	dust.lifetime = 2.2
	dust.direction = Vector3.DOWN
	dust.spread = 50.0
	dust.initial_velocity_min = 0.2
	dust.initial_velocity_max = 1.1
	dust.gravity = Vector3(0, -0.8, 0)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.05)
	dust.mesh = qm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.7, 0.62, 0.5, 0.5)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust.material_override = mt
	dust.position = center
	add_child(dust)
	dust.emitting = true
	for i in 6:
		get_tree().create_timer(0.2 * float(i)).timeout.connect(func():
			Sfx.play("wings", -4.0 - float(i) * 0.8, randf_range(0.85, 1.2))
			if i % 2 == 0:
				Sfx.play("squeal", -9.0, randf_range(1.5, 2.1)))
	GameState.say("MSG_DRONE_BATS")
