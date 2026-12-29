class_name NestEgg
extends StaticBody3D
## Uovo o bozzolo del nido. Ha salute: i colpi delle armi lo scoppiano in poltiglia (particelle, schizzo a terra, guscio rotto,
## a volte ragnetti); i colpi dum dum lo fanno esplodere subito. Il lanciafiamme lo incendia: brucia alcuni secondi, la membrana si consuma,
## resta un guscio carbonizzato. Il fuoco si propaga alle uova e alle ragnatele vicine. Luce solo emissiva nei modelli (nessuna luce dinamica per uovo).
## Gruppo "nest_flammable": e' la lista che legge il lanciafiamme (NestEgg.flame_hit, chiamata da player.gd).

enum St { INTACT, BURNING, BURST, CHARRED }

const KINDS := {
	"egg_a": {"model": "nest_egg_a", "hp": 4, "r": 0.3, "h": 0.72, "shell": "nest_egg_shell", "burnt": "nest_egg_burnt", "kids": 0.5, "splat": Color(0.16, 0.3, 0.07)},
	"egg_b": {"model": "nest_egg_b", "hp": 5, "r": 0.27, "h": 0.84, "shell": "nest_egg_shell", "burnt": "nest_egg_burnt", "kids": 0.35, "splat": Color(0.3, 0.05, 0.03)},
	"cocoon": {"model": "nest_cocoon", "hp": 8, "r": 0.34, "h": 1.6, "shell": "nest_cocoon_shell", "burnt": "nest_cocoon_burnt", "kids": 0.0, "splat": Color(0.22, 0.03, 0.03)},
}

static var _scenes := {}
static var _mats_fixed := false
static var _puff: GradientTexture2D
static var _splat_tex: ImageTexture
static var _crackle: AudioStreamWAV
static var bursts := 0            # prove
static var ignitions := 0

var kind := "egg_a"
var hp := 4
var max_hp := 4
var state := St.INTACT
var heat := 0.0
var burn_t := 0.0
var burn_len := 5.0
var nest: EggNest
var model: Node3D
var embryos: Array = []
var membranes: Array = []
var phase := 0.0
var t := 0.0
var fire: Node3D
var crackle: AudioStreamPlayer3D
var hurt_t := 0.0
var spread_t := 0.0
var base_scale := 1.0
var col: CollisionShape3D
var yaw := 0.0

static func make(k: String, sc := 1.0) -> NestEgg:
	var e := NestEgg.new()
	e.kind = k
	e.name = "Nest_" + k
	e.base_scale = sc
	e.max_hp = int(KINDS[k]["hp"])
	e.hp = e.max_hp
	e.phase = randf() * TAU
	e.yaw = randf() * TAU
	e.col = CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = float(KINDS[k]["r"]) * sc
	cs.height = float(KINDS[k]["h"]) * sc
	e.col.shape = cs
	e.col.position.y = float(KINDS[k]["h"]) * sc * 0.5
	e.add_child(e.col)
	e._set_model(String(KINDS[k]["model"]))
	return e

static func scene(nm: String) -> PackedScene:
	if not _scenes.has(nm):
		_scenes[nm] = load("res://assets/models/props/%s.glb" % nm)
	return _scenes[nm]

## membrana, muco e ragnatele: i materiali importati diventano trasparenti (una volta sola, condivisi da tutte le uova)
static func _fix_mats(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 30.0
		m.visibility_range_end_margin = 4.0
		m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		for s in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(s) as StandardMaterial3D
			if sm == null:
				continue
			var nm := sm.resource_name
			if nm in ["membrane", "mucus", "web", "ash_web"]:
				sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				sm.cull_mode = BaseMaterial3D.CULL_DISABLED
				if nm == "membrane":
					sm.albedo_color.a = minf(sm.albedo_color.a, 0.66)
			sm.cull_mode = BaseMaterial3D.CULL_DISABLED

func _set_model(nm: String) -> void:
	if model != null:
		model.queue_free()
	var ps := scene(nm)
	model = ps.instantiate() as Node3D
	model.scale = Vector3.ONE * base_scale
	model.rotation.y = yaw
	add_child(model)
	_fix_mats(model)
	embryos = model.find_children("Embryo*", "MeshInstance3D", true, false)
	membranes = model.find_children("Membrane*", "MeshInstance3D", true, false)

func _ready() -> void:
	add_to_group("nest_flammable")

## Il bozzolo ha il volto sul lato +Z del modello; lo si gira verso un punto (dx, dz) nel riferimento del nido, cosi' il volto guarda la zona di passaggio e non un muro a caso
func face_local(dx: float, dz: float) -> void:
	yaw = atan2(dx, dz)
	if model != null:
		model.rotation.y = yaw

## direzione (nel mondo) verso cui guarda il volto del bozzolo
func face_dir() -> Vector3:
	return (global_transform.basis * Vector3(sin(yaw), 0.0, cos(yaw))).normalized()

func flame_center() -> Vector3:
	return global_position + Vector3(0, float(KINDS[kind]["h"]) * base_scale * 0.5, 0)

func is_live() -> bool:
	return state == St.INTACT or state == St.BURNING

# ------------------------------------------------------------------ colpi
func take_damage(n: int, hit_pos := Vector3.ZERO) -> void:
	if state == St.BURST or state == St.CHARRED:
		return
	var big := GameState.shot_dd or n >= hp
	hp -= n
	Sfx.play("hit", -9.0, randf_range(0.5, 0.8))
	var at := hit_pos if hit_pos != Vector3.ZERO else flame_center()
	_goo(at, 7, 1.0, 0.5)
	if hp <= 0 or big:
		burst(at, GameState.shot_dd)
	else:
		var tw := create_tween()
		tw.tween_property(model, "scale", Vector3.ONE * base_scale * 0.93, 0.05)
		tw.tween_property(model, "scale", Vector3.ONE * base_scale, 0.2)

func burst(at: Vector3, dd := false) -> void:
	if state == St.BURST or state == St.CHARRED:
		return
	var was_burning := state == St.BURNING
	state = St.BURST
	bursts += 1
	_stop_fire()
	collision_layer = 0
	col.set_deferred("disabled", true)
	var c := flame_center()
	Sfx.play("splat", -2.0, randf_range(0.65, 0.9))
	Sfx.play("thud", -12.0, randf_range(1.2, 1.6))
	_goo(c, 34 if dd else 24, 1.6 if dd else 1.0, 1.0)
	_chips(c)
	_splat()
	if dd:
		DumDum.explode(get_parent(), c, 0.5)
	_set_model(String(KINDS[kind]["shell"]))
	var kids: float = float(KINDS[kind]["kids"])
	if nest != null and not was_burning and nest.spawn_small_cb.is_valid() and randf() < kids:
		for i in (2 if randf() < 0.4 else 1):
			if nest.small_alive() < 5:
				nest.spawn_small(global_position + Vector3(randf_range(-0.2, 0.2), 0.1, randf_range(-0.2, 0.2)))
	if nest != null:
		nest.egg_gone(self, "burst")

# ------------------------------------------------------------------ fuoco
## colpo di lanciafiamme su questo uovo (da flame_hit)
func flame(amount: float) -> void:
	if state == St.BURST or state == St.CHARRED:
		return
	heat += amount
	if state == St.INTACT and heat >= 1.0:
		ignite()

func ignite() -> void:
	if state != St.INTACT:
		return
	state = St.BURNING
	ignitions += 1
	burn_t = 0.0
	burn_len = randf_range(4.5, 7.0)
	fire = make_fire(float(KINDS[kind]["h"]) * base_scale, float(KINDS[kind]["r"]) * base_scale)
	add_child(fire)
	crackle = AudioStreamPlayer3D.new()
	crackle.stream = crackle_stream()
	crackle.bus = "Ambient"
	crackle.volume_db = -8.0
	crackle.unit_size = 3.0
	crackle.max_distance = 22.0
	crackle.pitch_scale = randf_range(0.85, 1.2)
	crackle.position.y = 0.3
	add_child(crackle)
	crackle.play()
	if nest != null:
		nest.fire_changed()

func _stop_fire() -> void:
	if fire != null:
		fire.queue_free()
		fire = null
	if crackle != null:
		crackle.queue_free()
		crackle = null

func _char() -> void:
	state = St.CHARRED
	_stop_fire()
	collision_layer = 0
	col.set_deferred("disabled", true)
	_set_model(String(KINDS[kind]["burnt"]))
	# fumo che sale ancora un poco dal guscio nero
	var sm := make_smoke(float(KINDS[kind]["h"]) * base_scale * 0.5)
	add_child(sm)
	get_tree().create_timer(5.0).timeout.connect(func(): if is_instance_valid(sm): (sm.get_child(0) as CPUParticles3D).emitting = false)
	get_tree().create_timer(9.0).timeout.connect(func(): if is_instance_valid(sm): sm.queue_free())
	Sfx.play("thud", -16.0, 1.5)
	if nest != null:
		nest.egg_gone(self, "burnt")

func _process(delta: float) -> void:
	t += delta
	if state == St.INTACT:
		# forma interna che pulsa piano (battito doppio), membrana che respira
		var b := pow(maxf(sin(t * 1.5 + phase), 0.0), 3.0) + 0.5 * pow(maxf(sin(t * 1.5 + phase - 0.9), 0.0), 3.0)
		for e in embryos:
			(e as Node3D).scale = Vector3.ONE * (1.0 + 0.05 * b)
		if heat > 0.0:
			heat = maxf(0.0, heat - delta * 0.15)
	elif state == St.BURNING:
		burn_t += delta
		var k := burn_t / burn_len
		for e in embryos:
			(e as Node3D).scale = Vector3.ONE * maxf(0.25, 1.0 - k * 0.8)
		for m in membranes:
			(m as MeshInstance3D).visible = k < 0.55
		model.scale = Vector3.ONE * base_scale * (1.0 - 0.06 * k)
		# calore verso i vicini
		spread_t -= delta
		if spread_t <= 0.0:
			spread_t = 0.35
			heat_neighbors(flame_center(), 1.9, 0.35)
			if nest != null:      # il calore sale lungo i fili fino al nido appeso: con piu' uova accese prende fuoco anche lui
				nest.flame(0.12)
		# nessun danno all'eroe se non vicinissimo
		hurt_t -= delta
		if hurt_t <= 0.0:
			var pl := get_tree().get_first_node_in_group("player") as Node3D
			if pl != null:
				var d := pl.global_position - global_position
				if Vector2(d.x, d.z).length() < float(KINDS[kind]["r"]) * base_scale + 0.55 and absf(d.y) < 1.6:
					hurt_t = 0.9
					GameState.hurt(1)
		if burn_t >= burn_len:
			_char()

## scalda i bersagli infiammabili vicini (uova, ragnatele, nido appeso)
static func heat_neighbors_of(tree: SceneTree, from_node: Node, pos: Vector3, radius: float, dt: float) -> void:
	for n in tree.get_nodes_in_group("nest_flammable"):
		if n == from_node:
			continue
		var f := n as Node3D
		var d := (f.call("flame_center") as Vector3).distance_to(pos)
		if d < radius:
			f.call("flame", dt * (0.8 if d < radius * 0.6 else 0.5))

func heat_neighbors(pos: Vector3, radius: float, dt: float) -> void:
	heat_neighbors_of(get_tree(), self, pos, radius, dt)

## chiamata dal giocatore a ogni colpo del lanciafiamme: scalda tutto cio' che e' nel cono e in vista
static func flame_hit(tree: SceneTree, space: PhysicsDirectSpaceState3D, from: Vector3, fw: Vector3, rng: float, ex: RID, tick: int) -> void:
	for n in tree.get_nodes_in_group("nest_flammable"):
		var f := n as Node3D
		var tp: Vector3 = f.call("flame_center")
		var dv := tp - from
		var dist := dv.length()
		# Conta l'ingombro (uovo, ragnatela, nido), non un punto solo: le uova ai piedi restavano fuori dal cono
		var rad := 0.7 if f is EggNest else 0.4 if f is NestWeb else float(NestEgg.KINDS[(f as NestEgg).kind]["r"])
		if not (load("res://scripts/player/flame_burn.gd") as GDScript).call("in_cone", from, fw, tp, rad, f.global_position, rng):
			continue
		var rq := PhysicsRayQueryParameters3D.create(from, tp)
		rq.exclude = [ex]
		var rh := space.intersect_ray(rq)
		if not rh.is_empty():
			var c: Object = rh["collider"]
			if c != f and not (c is Node and (c as Node).is_in_group("nest_flammable")) and (rh["position"] as Vector3).distance_to(tp) > 0.7:
				continue
		var amt := 0.34 if dist <= rng * 0.5 else 0.2
		f.call("flame", amt)

# ------------------------------------------------------------------ effetti
static func puff() -> GradientTexture2D:
	if _puff == null:
		_puff = GradientTexture2D.new()
		_puff.fill = GradientTexture2D.FILL_RADIAL
		_puff.fill_from = Vector2(0.5, 0.5)
		_puff.fill_to = Vector2(1.0, 0.5)
		_puff.width = 48
		_puff.height = 48
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.65), Color(1, 1, 1, 0)])
		_puff.gradient = g
	return _puff

static func _ramp(cols: Array, offs: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offs)
	g.colors = PackedColorArray(cols)
	return g

static func _billboard_mat(add: bool) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = puff()
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.billboard_keep_scale = true
	if add:
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return mt

## fiamme e fumo su un uovo alto h
static func make_fire(h: float, r: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Fuoco"
	var fx := CPUParticles3D.new()
	fx.amount = 16
	fx.lifetime = 0.8
	fx.direction = Vector3.UP
	fx.spread = 25.0
	fx.initial_velocity_min = 0.3
	fx.initial_velocity_max = 0.9
	fx.gravity = Vector3(0, 0.8, 0)
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fx.emission_sphere_radius = r * 0.8
	fx.scale_amount_min = 0.5 * (0.5 + h)
	fx.scale_amount_max = 0.9 * (0.5 + h)
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.6))
	sc.add_point(Vector2(0.5, 1.0))
	sc.add_point(Vector2(1, 0.2))
	fx.scale_amount_curve = sc
	fx.color_ramp = _ramp([Color(1.0, 0.9, 0.45, 0.9), Color(1.0, 0.45, 0.1, 0.8), Color(0.6, 0.12, 0.03, 0.4), Color(0.1, 0.05, 0.03, 0.0)], [0.0, 0.3, 0.7, 1.0])
	var qm := QuadMesh.new()
	qm.size = Vector2(0.4, 0.4)
	fx.mesh = qm
	fx.material_override = _billboard_mat(true)
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.position.y = h * 0.4
	root.add_child(fx)
	fx.emitting = true
	root.add_child(make_smoke(h * 0.8))
	return root

static func make_smoke(y: float) -> Node3D:
	var root := Node3D.new()
	var sp := CPUParticles3D.new()
	sp.amount = 9
	sp.lifetime = 2.6
	sp.direction = Vector3.UP
	sp.spread = 14.0
	sp.initial_velocity_min = 0.25
	sp.initial_velocity_max = 0.55
	sp.gravity = Vector3(0, 0.15, 0)
	sp.scale_amount_min = 0.4
	sp.scale_amount_max = 0.7
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 1.8))
	sp.scale_amount_curve = sc
	sp.color_ramp = _ramp([Color(0.2, 0.18, 0.16, 0.0), Color(0.18, 0.16, 0.15, 0.45), Color(0.1, 0.1, 0.1, 0.0)], [0.0, 0.25, 1.0])
	var qm := QuadMesh.new()
	qm.size = Vector2(0.5, 0.5)
	sp.mesh = qm
	sp.material_override = _billboard_mat(false)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.position.y = y
	root.add_child(sp)
	sp.emitting = true
	return root

## spruzzo di poltiglia (particelle) col colore dell'uovo
func _goo(pos: Vector3, amount: int, k: float, life_k: float) -> void:
	var c: Color = preload("res://scripts/render/blood_fx.gd").goo(KINDS[kind]["splat"])
	var p := CPUParticles3D.new()
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.9 * life_k + 0.3
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = 1.0 * k
	p.initial_velocity_max = 3.8 * k
	p.gravity = Vector3(0, -9.0, 0)
	var m := SphereMesh.new()
	m.radius = 0.035
	m.height = 0.08
	m.radial_segments = 5
	m.rings = 3
	p.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c * 0.7
	mat.emission_energy_multiplier = 1.2
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)

## pezzi di membrana e nebbiolina
func _chips(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 12
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 1.2
	p.direction = Vector3.UP
	p.spread = 100.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -8.0, 0)
	p.angular_velocity_min = -420.0
	p.angular_velocity_max = 420.0
	var bm := BoxMesh.new()
	bm.size = Vector3(0.09, 0.012, 0.07)
	p.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.78, 0.5)
	mat.roughness = 0.3
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)
	var mist := make_smoke(0.0)
	var mp := mist.get_child(0) as CPUParticles3D
	mp.one_shot = true
	mp.explosiveness = 0.9
	mp.amount = 6
	mp.lifetime = 1.6
	mp.color_ramp = _ramp([Color(0.5, 0.8, 0.3, 0.0), Color(0.5, 0.8, 0.3, 0.3), Color(0.4, 0.7, 0.3, 0.0)], [0.0, 0.2, 1.0])
	get_parent().add_child(mist)
	mist.global_position = pos
	get_tree().create_timer(2.2).timeout.connect(mist.queue_free)

static func splat_tex() -> ImageTexture:
	if _splat_tex == null:
		var n := 128
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var nz := FastNoiseLite.new()
		nz.frequency = 0.06
		nz.seed = 17
		for y in n:
			for x in n:
				var dx := (float(x) - n * 0.5) / (n * 0.5)
				var dy := (float(y) - n * 0.5) / (n * 0.5)
				var a := atan2(dy, dx)
				var r := sqrt(dx * dx + dy * dy)
				var edge := 0.55 + 0.25 * nz.get_noise_2d(cos(a) * 60.0, sin(a) * 60.0) + 0.15 * sin(a * 5.0)
				var v := clampf((edge - r) * 6.0, 0.0, 1.0)
				var drop := nz.get_noise_2d(float(x) * 3.0, float(y) * 3.0)
				if r > edge and r < 0.97 and drop > 0.28:
					v = maxf(v, 0.8)
				var core := 1.0 - clampf(r / maxf(edge, 0.1), 0.0, 1.0) * 0.5
				img.set_pixel(x, y, Color(core, core, core, v * 0.85))
		_splat_tex = ImageTexture.create_from_image(img)
	return _splat_tex

## schizzo piatto sul pavimento sotto l'uovo (non e' un oggetto: un quad col colore dell'uovo)
func _splat() -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var s := (1.7 if kind == "cocoon" else 1.25) * base_scale * randf_range(0.9, 1.2)
	qm.size = Vector2(s, s)
	q.mesh = qm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = splat_tex()
	mt.albedo_color = (KINDS[kind]["splat"] as Color) * 0.8
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.roughness = 0.12
	mt.emission_enabled = true
	mt.emission = (KINDS[kind]["splat"] as Color) * 0.18
	q.material_override = mt
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.rotation = Vector3(-PI / 2.0, 0.0, randf() * TAU)
	q.name = "Poltiglia"
	if (KINDS[kind]["splat"] as Color).r > (KINDS[kind]["splat"] as Color).g:      # red goo: hidden with the reduced blood setting
		preload("res://scripts/render/blood_fx.gd").reg(q)
	q.visibility_range_end = 30.0
	get_parent().add_child(q)
	q.global_position = global_position + Vector3(0, 0.014, 0)

## crepitio del fuoco: raffiche di rumore a impulsi, ciclo di 2 s (generato, nessun file)
static func crackle_stream() -> AudioStreamWAV:
	if _crackle == null:
		var rate := 16000
		var n := rate * 2
		var data := PackedByteArray()
		data.resize(n * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		var env := 0.0
		var low := 0.0
		for i in n:
			if rng.randf() < 0.0012:
				env = rng.randf_range(0.5, 1.0)
			env *= 0.9965
			var w := rng.randf_range(-1.0, 1.0)
			low = low * 0.92 + w * 0.08
			var v := (w * env * 0.55 + low * 0.25 + rng.randf_range(-0.04, 0.04))
			data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
		_crackle = AudioStreamWAV.new()
		_crackle.format = AudioStreamWAV.FORMAT_16_BITS
		_crackle.mix_rate = rate
		_crackle.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_crackle.loop_end = n
		_crackle.data = data
	return _crackle
