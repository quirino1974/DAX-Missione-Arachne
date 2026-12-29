extends Node
## Misura della fluidita' dei personaggi. A ogni fotogramma disegnato registra dove si VEDE ognuno e calcola:
## fermi = fotogrammi in cui chi cammina non si sposta (%), irregolarita' = media |passo - passo precedente| / passo medio (0 = perfettamente regolare).
## Uso: godot --headless --fixed-fps 90 --path . -- --level=0 --god --smoothtest   (con schermo: --smoothshots=CARTELLA)

const WARM := 4.0
const SPAN := 3.0
const ORIGIN := Vector3(0, 400, 0)

var main: Node
var t := 0.0
var walkers: Array = []      # [nemico, meta, velocita']
var tracks := {}             # nome -> [nodo, posizioni disegnate]
var far: Enemy
var yaws := PackedFloat32Array()
var shot_dir := ""
var shot_n := 0
var done := false
var plat: AnimatableBody3D
var plat_t := 0.0
var rel: Array = []      # visuale meno piattaforma: deve restare ferma
var walking := true

func run() -> void:
	process_priority = 1000
	process_physics_priority = 500      # dopo il tick dei nemici
	for a in LaunchArgs.get_user():
		if a.begins_with("--smoothshots="):
			shot_dir = a.substr(14)
	Dog999.no_fire = true
	var pl = main.player
	var floor_b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(80, 1, 120)
	cs.shape = bs
	floor_b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	mi.mesh = bm
	floor_b.add_child(mi)
	add_child(floor_b)
	floor_b.global_position = ORIGIN + Vector3(0, -0.5, 0)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	pl.teleport(ORIGIN + Vector3(0, 0.1, 30), 0.0)
	var dg = get_tree().get_first_node_in_group("dog999")
	dg.global_position = ORIGIN + Vector3(-1.1, 0.1, 27.8)
	var dr = get_tree().get_first_node_in_group("drone")
	dr.global_position = ORIGIN + Vector3(0.7, 1.9, 30)
	var x := -10.0
	for k in ["sentinel", "exmember", "mutant", "spider", "rat"]:
		var at := ORIGIN + Vector3(x, 0.05, 8.0)
		var e: Enemy
		if k == "sentinel":
			e = load("res://scripts/enemy/sentinel.gd").create(null, pl, at, at + Vector3(0, 0, 12))
		else:
			e = Enemy.make(k, null, pl)
		main.level.add_child(e)
		e.global_position = at
		e.sight = 0.0
		e.frozen = false
		e.remove_from_group("enemies")      # Rex e droni non li contano come bersagli
		if k != "sentinel":      # la sentinella fa la sua ronda da sola
			walkers.append([e, at + Vector3(0, 0, 14), 1.4])
		tracks[k] = [e, []]
		x += 1.5
	tracks["eroe"] = [pl.cam, []]
	tracks["rex"] = [dg.rig, []]
	tracks["drone"] = [dr, []]
	far = Enemy.make("exmember", null, pl)      # oltre 30 m: tick ridotto
	main.level.add_child(far)
	far.global_position = ORIGIN + Vector3(8, 0.05, -45)
	far.sight = 0.0
	far.frozen = false
	far.state = Enemy.S.CHARGE      # va dritto senza griglia, a 1,4 m/s
	far.charge_dir = Vector3(0, 0, 0.15)
	far.remove_from_group("enemies")
	tracks["nemico_lontano"] = [far, []]
	_key(true)

## come il dito sul comando di movimento: avanti (-1) o fermo (0)
func _key(on: bool) -> void:
	main.hud.move_vec = Vector2(0, -1) if on else Vector2.ZERO

func _physics_process(_d: float) -> void:
	if plat != null:
		plat.position.x += 6.0 * _d
	if walking and not tracks.is_empty():
		_key(true)      # il HUD riscrive il comando: si ripete a ogni passo
	if is_instance_valid(far):
		far.state_t = 0.0
	for w in walkers:
		var e: Enemy = w[0]
		e._steer_to(w[1], float(w[2]), get_physics_process_delta_time())
		e.move_and_slide()

## posizione disegnata: quella del primo pezzo visibile (il modello), non quella fisica del corpo
func _seen(n: Node3D) -> Vector3:
	if n is Enemy:
		return ((n as Enemy).rig["rig"] as Node3D).global_position
	return n.global_position

func _process(delta: float) -> void:
	if tracks.is_empty() or done:
		return
	t += delta
	var pl = main.player
	if t > WARM + SPAN and walking:
		walking = false
		_key(false)
	if t > WARM + SPAN * 2.0:
		pass
	elif t > WARM + SPAN:      # seconda parte: eroe che gira la visuale a velocita' costante
		yaws.append(pl.cam.global_rotation.y)
		pl.yaw += 1.0 * delta
	elif t > WARM:
		for k in tracks:
			(tracks[k][1] as Array).append(_seen(tracks[k][0]))
	if shot_dir != "" and shot_n < 3 and t > 1.0 + 1.6 * shot_n:
		shot_n += 1
		DirAccess.make_dir_recursive_absolute(shot_dir)
		get_viewport().get_texture().get_image().save_png("%s/smooth_%d.png" % [shot_dir, shot_n])
	if t > WARM + SPAN * 2.0 and plat == null:      # terza parte: eroe fermo su una piattaforma a 6 m/s (come la cabina del treno)
		plat = AnimatableBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(6, 1, 6)
		cs.shape = bs
		plat.add_child(cs)
		plat.position = ORIGIN + Vector3(-20, 3, -20)
		add_child(plat)
		pl.teleport(plat.position + Vector3(0, 0.6, 0), pl.yaw)
	if plat != null:
		plat_t += delta
		if plat_t > 1.0:
			rel.append(pl.cam.global_position.x - plat.global_position.x)
	if plat_t > 2.5:
		done = true
		_report()

func _stats(steps: PackedFloat32Array) -> String:
	var mean := 0.0
	for s in steps:
		mean += s
	mean /= maxf(steps.size(), 1)
	var frozen := 0
	var jit := 0.0
	for i in steps.size():
		if steps[i] < mean * 0.25:
			frozen += 1
		if i > 0:
			jit += absf(steps[i] - steps[i - 1])
	jit /= maxf(steps.size() - 1, 1)
	return "passo=%.4f fermi=%.1f%% irregolarita=%.3f" % [mean, 100.0 * frozen / maxf(steps.size(), 1), jit / maxf(mean, 1e-6)]

func _report() -> void:
	for k in tracks:
		var p: Array = tracks[k][1]
		var st := PackedFloat32Array()
		for i in range(1, p.size()):
			var d: Vector3 = p[i] - p[i - 1]
			st.append(Vector2(d.x, d.z).length())
		print("LISCIO %-15s %s  da=%s a=%s" % [k, _stats(st), str(p[0] - ORIGIN), str(p[p.size() - 1] - ORIGIN)])
	var sy := PackedFloat32Array()
	for i in range(1, yaws.size()):
		sy.append(absf(angle_difference(yaws[i - 1], yaws[i])))
	print("LISCIO %-15s %s" % ["visuale(yaw)", _stats(sy)])
	print("LISCIO %-15s oscillazione=%.4f m (%d campioni)" % ["su_piattaforma", rel.max() - rel.min(), rel.size()])
	get_tree().quit()
