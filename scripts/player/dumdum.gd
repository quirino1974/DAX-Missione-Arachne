class_name DumDum
extends RefCounted
## Colpi dum dum: cartucce a espansione per pompa e doppietta.
## Regola per tipo di nemico dalla colonna "dd" di gamedata/enemies.txt: explode (il ragno esplode), kill (un colpo solo), xN (danno moltiplicato).
## Senza riga in tabella: i tipi che iniziano per "mutant" (equipaggio infettato) valgono "kill", gli altri x3.

static var _rules := {}
static var _loaded := false
static var explosions := 0      # prove
static var kills_mutant := 0

static func rule(kind: String) -> String:
	if not _loaded:
		_loaded = true
		var f := FileAccess.open("res://gamedata/enemies.txt", FileAccess.READ)
		if f != null:
			f.get_line()
			while not f.eof_reached():
				var c := f.get_line().strip_edges().split(",")
				if c.size() >= 7 and c[0] != "":
					_rules[c[0]] = c[6].strip_edges()
	if _rules.has(kind):
		return String(_rules[kind])
	return "kill" if kind.begins_with("mutant") else "x3"

## chiamato da Enemy.take_damage con GameState.shot_dd vero; torna vero se il colpo e' stato gestito qui
static func hit(e: Enemy, n: int, pos: Vector3) -> bool:
	var r := rule(e.kind)
	GameState.shot_dd = false      # i danni che seguono non rientrano qui
	var big := maxi(e.hp, 1) + 99
	if r == "explode":
		var at := e.global_position + Vector3(0, 0.12, 0)
		e.take_damage(big, pos)
		if e.rig.has("rig"):
			(e.rig["rig"] as Node3D).visible = false
		explode(e.get_parent(), at, 1.0)
		GameState.flags["dd_spider_kills"] = int(GameState.flags.get("dd_spider_kills", 0)) + 1
	elif r == "kill":
		e.take_damage(big, pos)
		kills_mutant += 1
		GameState.flags["dd_kills"] = int(GameState.flags.get("dd_kills", 0)) + 1
	elif r.begins_with("x"):
		e.take_damage(n * maxi(int(r.substr(1)), 1), pos)
	else:
		e.take_damage(n, pos)
	GameState.shot_dd = true
	return true

static func _ramp(cols: Array, offs: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offs)
	g.colors = PackedColorArray(cols)
	return g

static var _puff: GradientTexture2D

## esplosione di materia: palla di fuoco, schizzi e pezzi (zampe e frammenti di corpo), una luce breve. Tre sistemi di particelle in tutto, libera da sola.
static func explode(parent: Node, at: Vector3, k := 1.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	explosions += 1
	if _puff == null:
		_puff = GradientTexture2D.new()
		_puff.fill = GradientTexture2D.FILL_RADIAL
		_puff.fill_from = Vector2(0.5, 0.5)
		_puff.fill_to = Vector2(1.0, 0.5)
		_puff.width = 48
		_puff.height = 48
		_puff.gradient = _ramp([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)], [0.0, 0.5, 1.0])
	var root := Node3D.new()
	root.name = "EsplosioneDD"
	parent.add_child(root)
	root.global_position = at
	# 1 palla di fuoco e fumo (quad billboard)
	var fx := CPUParticles3D.new()
	fx.amount = 14
	fx.one_shot = true
	fx.explosiveness = 1.0
	fx.lifetime = 0.55
	fx.direction = Vector3.UP
	fx.spread = 180.0
	fx.initial_velocity_min = 0.6 * k
	fx.initial_velocity_max = 2.4 * k
	fx.gravity = Vector3(0, 0.6, 0)
	fx.scale_amount_min = 0.5 * k
	fx.scale_amount_max = 0.9 * k
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(0.4, 1.0))
	sc.add_point(Vector2(1, 1.5))
	fx.scale_amount_curve = sc
	fx.color_ramp = _ramp([Color(1.0, 0.85, 0.4, 1.0), Color(1.0, 0.4, 0.08, 0.9), Color(0.25, 0.12, 0.06, 0.55), Color(0.08, 0.06, 0.05, 0.0)], [0.0, 0.25, 0.65, 1.0])
	var qm := QuadMesh.new()
	qm.size = Vector2(0.5, 0.5)
	fx.mesh = qm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = _puff
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.billboard_keep_scale = true
	fx.material_override = mt
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fx)
	fx.emitting = true
	# 2 pezzi: zampe e frammenti scuri che volano e ricadono
	var pc := CPUParticles3D.new()
	pc.amount = 16
	pc.one_shot = true
	pc.explosiveness = 1.0
	pc.lifetime = 1.1
	pc.direction = Vector3.UP
	pc.spread = 120.0
	pc.initial_velocity_min = 2.0 * k
	pc.initial_velocity_max = 5.5 * k
	pc.gravity = Vector3(0, -9.0, 0)
	pc.angular_velocity_min = -540.0
	pc.angular_velocity_max = 540.0
	pc.scale_amount_min = 0.6
	pc.scale_amount_max = 1.5
	var bm := BoxMesh.new()
	bm.size = Vector3(0.012, 0.012, 0.085)
	pc.mesh = bm
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.1, 0.075, 0.05)
	pm.roughness = 0.6
	pc.material_override = pm
	pc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pc)
	pc.emitting = true
	# 3 schizzi di materia verdastra
	var sp := CPUParticles3D.new()
	sp.amount = 22
	sp.one_shot = true
	sp.explosiveness = 1.0
	sp.lifetime = 0.8
	sp.direction = Vector3.UP
	sp.spread = 90.0
	sp.initial_velocity_min = 1.5 * k
	sp.initial_velocity_max = 4.5 * k
	sp.gravity = Vector3(0, -10.0, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.02
	sm.height = 0.04
	sm.radial_segments = 4
	sm.rings = 2
	sp.mesh = sm
	var sg := StandardMaterial3D.new()
	sg.albedo_color = Color(0.32, 0.42, 0.08)
	sg.emission_enabled = true
	sg.emission = Color(0.2, 0.3, 0.04)
	sg.emission_energy_multiplier = 0.6
	sp.material_override = sg
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sp)
	sp.emitting = true
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.6, 0.25)
	lt.light_energy = 2.2
	lt.omni_range = 4.0
	lt.shadow_enabled = false
	root.add_child(lt)
	var tw := root.create_tween()
	tw.tween_property(lt, "light_energy", 0.0, 0.22)
	Sfx.play("splat", -3.0, randf_range(0.9, 1.1))
	Sfx.play("explosion", -10.0, 1.7)
	GameState.noise_made.emit(at, 18.0)
	root.get_tree().create_timer(1.6).timeout.connect(func(): if is_instance_valid(root): root.queue_free())
