extends RefCounted
## Rig dei ragni nuovi (cacciatore e sputatore), stessa gerarchia di EModels.spider (pilotata da Enemy._anim_spider e SpiderGait).
## Modelli nostri: tools/blender/hunter.py (parti "hunter_*" e "spitter_abd"); lo sputatore riusa le altre parti del ragno.

static func build(hunter: bool) -> Dictionary:
	var pre := "hunter_" if hunter else "spider_"
	var rig := Node3D.new()
	rig.name = "Ragno"
	var body := Node3D.new()
	body.name = "Corpo"
	body.position.y = 0.95
	rig.add_child(body)
	EModels._part(pre + "thorax", body)
	var abd := Node3D.new()
	abd.name = "Addome"
	abd.position = Vector3(0, 0.07, 0.55)
	body.add_child(abd)
	EModels._part("hunter_abd" if hunter else "spitter_abd", abd)
	var head := Node3D.new()
	head.name = "Testa"
	head.position = Vector3(0, -0.02, -0.46)
	body.add_child(head)
	EModels._part(pre + "head", head)
	if hunter:      # due grandi occhi frontali e due piccoli
		for sx in [-1.0, 1.0]:
			EModels._eye(head, Vector3(sx * 0.055, 0.075, -0.135), 0.032, Color(1.0, 0.55, 0.05))
			EModels._eye(head, Vector3(sx * 0.13, 0.085, -0.095), 0.016, Color(1.0, 0.3, 0.05))
	else:
		for i in 4:
			EModels._eye(head, Vector3((i - 1.5) * 0.045, 0.08, -0.11), 0.015, Color(0.6, 1.0, 0.15))
	var fangs: Array = []
	for sx in [-1.0, 1.0]:
		var f := Node3D.new()
		f.position = Vector3(sx * (0.085 if hunter else 0.06), -0.05, -0.1)
		head.add_child(f)
		EModels._part(pre + "fang", f)
		fangs.append(f)
	var legs := []
	var knees := []
	for i in 4:
		for sx in [-1.0, 1.0]:
			var hip := Node3D.new()
			hip.position = Vector3(sx * 0.2, 0.0, -0.3 + i * 0.17)
			hip.rotation.y = sx * (0.75 - i * 0.5)
			hip.set_meta("base_yaw", hip.rotation.y)
			hip.set_meta("side", sx)
			hip.set_meta("idx", i)
			body.add_child(hip)
			var fem := Node3D.new()
			fem.rotation.z = -sx * 1.05
			hip.add_child(fem)
			var femur_len := (0.55 - absf(i - 1.5) * 0.04) * EModels.SP_LEG_F
			EModels._part(pre + "femur", fem, Vector3.ZERO, Vector3(EModels.SP_THIN, femur_len / 0.53, EModels.SP_THIN))
			var knee := Node3D.new()
			knee.position = Vector3(0, femur_len, 0)
			knee.rotation.z = -sx * 1.6
			fem.add_child(knee)
			EModels._part(pre + "tibia", knee, Vector3.ZERO, Vector3(EModels.SP_THIN, EModels.SP_LEG_T, EModels.SP_THIN))
			hip.set_meta("fem", fem)
			hip.set_meta("knee", knee)
			legs.append(hip)
			knees.append(knee)
	abd.scale = Vector3.ONE * 1.1
	if not hunter:
		_tint(rig, Color(0.72, 0.85, 0.45))
		_tint(abd, Color(1.0, 1.0, 1.0))
	return {"rig": rig, "body": body, "head": head, "abd": abd, "legs": legs, "knees": knees, "fangs": fangs}

static func _tint(n: Node, col: Color) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh is SphereMesh:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m is StandardMaterial3D:
				var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				d.albedo_color = col
				mi.set_surface_override_material(i, d)

## vita, velocita', danno, portata e vista dalla riga `kind` di gamedata/enemies.txt, corpo e collisione
static func setup(e: Enemy, kind: String, cv: Convoy, pl: Node3D, hunter: bool, sc: float, radius: float) -> void:
	e.kind = kind
	e.grid = cv
	e.target = pl
	e.name = kind.capitalize()
	e.add_to_group("enemies")
	var st := Enemy.stats(kind)
	e.hp = int(st["hp"])
	e.max_hp = e.hp
	e.speed = float(st["speed"])
	e.dmg = int(st["dmg"])
	e.attack_range = float(st["range"])
	e.sight = float(st["sight"])
	e.rig = build(hunter)
	var r: Node3D = e.rig["rig"]
	r.scale = Vector3.ONE * sc
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = 40.0
	e.add_child(r)
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = radius
	sh.height = maxf(radius * 2.0, sc)
	cs.shape = sh
	cs.position.y = sh.height * 0.5
	e.add_child(cs)
	e.floor_snap_length = 0.5
	e.collision_mask = 1

## ragno CACCIATORE: taglia cane (non gigante), stessa IA di inseguimento e morso di Enemy
static func hunter(cv: Convoy, pl: Node3D) -> Enemy:
	var e := Enemy.new()
	setup(e, "hunter", cv, pl, true, 0.72, 0.36)
	return e
