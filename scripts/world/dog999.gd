class_name Dog999
extends CharacterBody3D
## Robot quadrupede da combattimento DOG-999 "Rex" (americano attuale, Varnholt Dynamics QD-9, non e' un cane: non abbaia, suoni meccanici): segue l'eroe in ogni livello, si teletrasporta vicino se resta indietro,
## attacca i nemici con le STESSE caratteristiche del drone (scarica 1 di danno, 1 s di cadenza, portata 14 m con linea di tiro libera,
## raggio rosso di 0,1 s, suono "pistol" -10 dB a 1,6, autonomia di fuoco 30 s e ricarica 60 s). Ha 12 punti vita: i nemici vicini lo danneggiano
## (1 al secondo ciascuno entro 1,5 m); a zero si disattiva e dopo 45 s si riavvia con 6 punti vita.

const VisSmooth := preload("res://scripts/world/vis_smooth.gd")
const PR := "res://assets/models/pista_i/"
const FIRE_CD := 1.0
const RANGE := 14.0
const ATK_TIME := 30.0
const ATK_RECHARGE := 60.0
const MAX_HP := 12.0
const L1 := 0.30                 # coscia (anca -> ginocchio)
const L2 := 0.322                # stinco (ginocchio -> suola)
const HIP_Y := 0.62
const REST_Y := -0.035           # quota del corpo a riposo rispetto al modello (ginocchia leggermente piegate)

var target: Node3D
var hp := MAX_HP
var down_t := 0.0
var fire_cd := 0.0
var energy := ATK_TIME
var cool_t := 0.0
var head: Node3D
var lidar: Node3D
var rig: Node3D
var legs: Array = []             # [coscia, stinco, fase, x anca, z anca]
var eyes: Array = []             # materiali dei led (luci anteriori e spie)
var status_mats: Array = []      # spie di stato
var phase := 0.0
var stuck_t := 0.0
var last_pos := Vector3.ZERO
var beam: MeshInstance3D
var beam_t := 0.0
var announced_cool := false
var yaw := 0.0
var shots := 0
var tp_count := 0
var trail: Array = []      # scia dei punti percorsi dall'eroe: Rex la segue quando e' bloccato, invece di teletrasportarsi
var dodge_t := 0.0      # Per quanto ancora cammina di fianco a un arredo che lo ferma
var dodge_dir := Vector3.ZERO
var tp_why := ""
var air_t := 0.0
var hq := true
# animazione
var gait_t := 0.0
var spd := 0.0
var crouch := 0.0
var land_t := 0.0
var was_air := false
var scan_t := 0.0
var idle_t := 0.0
var alert := 0.0
var alert_cd := 0.0
var turn_rate := 0.0
var prev_yaw := 0.0
var dmg_t := 0.0
var hp_prev := MAX_HP
var spark_t := 2.0
var foot_fz: Array = [0.0, 0.0, 0.0, 0.0]
var foot_lift: Array = [0.0, 0.0, 0.0, 0.0]
var foot_gy: Array = [0.0, 0.0, 0.0, 0.0]
var foot_st: Array = [true, true, true, true]
var rig_off := 0.0
var hum: AudioStreamPlayer3D
var spot: SpotLight3D
var flash: OmniLight3D
var had_foe := false
var seq_t := 0.0                 # prova: DAX_REX_SHOTS=cartella salva una foto ogni DAX_REX_EVERY secondi (default 2) e stampa REXLOG
var seq_n := 0
var float_t := 0.0
var chase_cam: Camera3D = null
var fshot_n := 0
var fshot_cd := 0.0
var pod_t := 0.0
var pod_n := 0
var dbg := false                 # vista di prova: velocita' e posa imposte
var dbg_vel := 0.0
var dbg_turn := 0.0
var dbg_air := false
var dbg_down := false
var dbg_crouch := 0.0
var dbg_alert := 0.0
var dbg_last_t := 0.0
static var no_fire := false           # prova automatica: il cane non spara (i test sui nemici non devono essere alterati)
static var debug_front := false      # prova (--dogfront): resta davanti all'eroe per le inquadrature

static func make(pl: Node3D) -> Dog999:
	var d := Dog999.new()
	d.target = pl
	d.name = "DOG999"
	d.add_to_group("dog999")
	d.collision_layer = 0
	d.collision_mask = 1
	d.floor_snap_length = 0.8      # Segue pendenze, gradini e rampe senza staccarsi dal pavimento
	d.floor_max_angle = deg_to_rad(50.0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.5, 0.9, 1.0)
	cs.shape = bs
	cs.position = Vector3(0, 0.46, 0)
	d.add_child(cs)
	d._build()
	return d

func _ready() -> void:
	if rig != null:
		VisSmooth.attach(self, [rig])      # Modello senza scatti fra un passo di fisica e l'altro

func _inst(f: String) -> Node3D:
	var path := PR + f.replace(".glb", "") + ("" if hq else "_med") + ".glb"
	if not ResourceLoader.exists(path):
		path = PR + f
	var ps := load(path) as PackedScene
	if ps == null:
		return Node3D.new()
	return ps.instantiate() as Node3D

func _led_mat(col: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col * 0.3
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = e
	return m

func _led(p: Node3D, pos: Vector3, col: Color, e: float, sc: Vector3, r := 0.011) -> StandardMaterial3D:
	var em := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	em.mesh = sm
	var mt := _led_mat(col, e)
	em.material_override = mt
	em.position = pos
	em.scale = sc
	em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(em)
	eyes.append(mt)
	return mt

func _build() -> void:
	hq = AutoQuality.rich()
	rig = Node3D.new()
	rig.name = "Rig"
	add_child(rig)
	if not ResourceLoader.exists(PR + "rex_body.glb"):
		return
	rig.add_child(_inst("rex_body.glb"))
	head = Node3D.new()
	head.position = Vector3(0, 0.64, 0.5)
	head.add_child(_inst("rex_head.glb"))
	rig.add_child(head)
	lidar = Node3D.new()
	lidar.position = Vector3(0, 0.151, 0.045)       # sul piedistallo del sensore
	lidar.add_child(_inst("rex_lidar.glb"))
	head.add_child(lidar)
	# luci da lavoro anteriori (bianco freddo) e spia del sensore
	for sx in [-1.0, 1.0]:
		_led(head, Vector3(float(sx) * 0.1, 0.0, 0.1855), Color(0.85, 0.95, 1.0), 2.0, Vector3(1.0, 0.8, 0.35), 0.0085)
	status_mats.append(_led(lidar, Vector3(0.03, 0.066, 0.0), Color(0.3, 0.9, 1.0), 3.0, Vector3(1, 0.6, 1), 0.006))
	# spie di stato sui fianchi (3 per lato): in allarme diventano rosse
	for sg in [-1.0, 1.0]:
		for k in 3:
			status_mats.append(_led(rig, Vector3(float(sg) * 0.1832, 0.612, 0.05 - float(k) * 0.1), Color(0.25, 1.0, 0.4), 3.0, Vector3(0.45, 0.8, 1.2), 0.0085))
	for lg in [[1.0, 0.33, 0.0], [-1.0, 0.33, 0.5], [1.0, -0.33, 0.5], [-1.0, -0.33, 0.0]]:
		var up := Node3D.new()
		up.position = Vector3(float(lg[0]) * 0.235, HIP_Y, float(lg[1]))
		up.add_child(_inst("rex_upper.glb"))
		var lo := Node3D.new()
		lo.position = Vector3(0, -L1, 0)
		lo.add_child(_inst("rex_lower.glb"))
		up.add_child(lo)
		rig.add_child(up)
		legs.append([up, lo, float(lg[2]), float(lg[0]), float(lg[1])])
	# marcature in inglese: sigla, produttore fittizio, numero di serie
	for sg in [-1.0, 1.0]:
		_lbl(rig, "DOG-999", Vector3(sg * 0.1858, 0.665, -0.1), sg * PI / 2.0, 0.044, Color(0.05, 0.05, 0.05))
		_lbl(rig, "DOGBOT SERIES 999  VARNHOLT DYNAMICS", Vector3(sg * 0.1858, 0.7, 0.045), sg * PI / 2.0, 0.017, Color(0.06, 0.06, 0.05))
		_flag(rig, Vector3(sg * 0.1858, 0.668, 0.095), sg * PI / 2.0)
	_lbl(rig, "SN 0999-17  U.S. PROPERTY", Vector3(0, 0.735, -0.4), PI, 0.015, Color(0.05, 0.05, 0.05))
	_lbl(rig, "DOG-999", Vector3(0, 0.7455, -0.02), 0.0, 0.05, Color(0.05, 0.05, 0.05), true)
	var bl := OmniLight3D.new()
	bl.light_color = Color(0.7, 0.85, 1.0)
	bl.light_energy = 0.35
	bl.omni_range = 2.2
	bl.shadow_enabled = false
	bl.position = Vector3(0, 0.8, 0.5)
	rig.add_child(bl)
	# faro frontale (funziona anche al buio, senza ombre)
	spot = SpotLight3D.new()
	spot.light_color = Color(0.9, 0.96, 1.0)
	spot.light_energy = 1.2
	spot.spot_range = 6.5
	spot.spot_angle = 32.0
	spot.shadow_enabled = false
	spot.position = Vector3(0, 0.0, 0.2)
	spot.rotation_degrees = Vector3(-6, 180, 0)
	head.add_child(spot)
	flash = OmniLight3D.new()
	flash.light_color = Color(1.0, 0.6, 0.25)
	flash.light_energy = 0.0
	flash.omni_range = 1.8
	flash.shadow_enabled = false
	flash.position = Vector3(0, 0.55, 0.0)
	rig.add_child(flash)
	hum = AudioStreamPlayer3D.new()
	if Sfx.streams.has("rex_hum_loop"):
		hum.stream = Sfx.streams["rex_hum_loop"]
		hum.unit_size = 2.0
		hum.max_distance = 9.0
		hum.volume_db = -24.0 + Sfx.COMPANION_DB
		hum.autoplay = true
	add_child(hum)

func _lbl(p: Node3D, text: String, pos: Vector3, yaw_v: float, size: float, col: Color, flat := false) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = size / 64.0
	l.modulate = col
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.position = pos
	if flat:
		l.rotation = Vector3(-PI / 2.0, PI, 0)
	else:
		l.rotation.y = yaw_v
	p.add_child(l)

func _flag(p: Node3D, pos: Vector3, yaw_v: float) -> void:
	var img := Image.create(190, 100, false, Image.FORMAT_RGB8)
	for y in 100:
		for x in 190:
			var c := Color(0.75, 0.1, 0.15) if (y / 8) % 2 == 0 else Color(0.95, 0.95, 0.95)
			if x < 76 and y < 54:
				c = Color(0.1, 0.15, 0.45)
				if (x % 12 == 6 and y % 10 == 5) or (x % 12 == 0 and y % 10 == 0 and x > 0 and y > 0):
					c = Color(1, 1, 1)
			img.set_pixel(x, y, c)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.1, 0.0526)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.8
	q.material_override = m
	q.position = pos
	q.rotation.y = yaw_v
	p.add_child(q)

func _seq_debug(delta: float) -> void:
	if OS.has_environment("DAX_REX_WALKHERO") and target != null and "hud" in target and target.hud != null:
		target.hud.move_vec = Vector2(0, -1)      # prova: l'eroe cammina in avanti da solo
	if OS.has_environment("DAX_REX_FLOATLOG"):
		float_t -= delta
		if float_t <= 0.0:
			float_t = 0.4
			var qf := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position + Vector3(0, -4.0, 0))
			qf.exclude = [get_rid()]
			var hf := get_world_3d().direct_space_state.intersect_ray(qf)
			if not hf.is_empty():
				var hh := global_position.y - (hf["position"] as Vector3).y
				if hh > 0.35:
					var cn := str(hf["collider"].name) + "/" + str(hf["collider"].get_parent().name)
					print("REXFLOAT h=%.2f pos=%s floor=%s coll=%s vel=%s tp=%d dist_hero=%.1f" % [hh, str(global_position), str(is_on_floor()), cn, str(velocity), tp_count, global_position.distance_to(target.global_position)])
	if OS.has_environment("DAX_REX_CHASE"):      # prova: camera dietro e sopra Rex, rivolta a Rex (inseguimento)
		if chase_cam == null:
			chase_cam = Camera3D.new()
			chase_cam.fov = 70.0
			get_tree().root.add_child(chase_cam)
			chase_cam.make_current()
		if not chase_cam.current:
			chase_cam.make_current()      # la camera del route la riprende: la si forza ogni frame
		var fw := -global_transform.basis.z
		fw.y = 0.0
		fw = fw.normalized() if fw.length() > 0.01 else Vector3.FORWARD
		chase_cam.global_position = global_position - fw * 2.6 + Vector3(0, 1.3, 0)
		chase_cam.look_at(global_position + Vector3(0, 0.5, 0) + fw * 0.8, Vector3.UP)
	if OS.has_environment("DAX_REX_FLOATLOG"):      # prova: motivo della quota alta (collider su cui sta, aria, velocita)
		var ql := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position + Vector3(0, -4.0, 0))
		ql.exclude = [get_rid()]
		var hl := get_world_3d().direct_space_state.intersect_ray(ql)
		if not hl.is_empty() and global_position.y - (hl["position"] as Vector3).y > 0.35:
			var fc := ""
			if is_on_floor():
				var kc := get_last_slide_collision()
				for ci in get_slide_collision_count():
					var cc := get_slide_collision(ci)
					fc += "%s n=%s | " % [str(cc.get_collider()), str(snapped(cc.get_normal(), Vector3(0.01, 0.01, 0.01)))]
			print("REXHIGH q=%.2f floor=%s air_t=%.2f v=%s perch=%.2f col=%s" % [global_position.y - (hl["position"] as Vector3).y, str(is_on_floor()), air_t, str(velocity), perch_t, fc])
	if OS.has_environment("DAX_REX_FLOATSHOT"):      # foto quando Rex e' a piu' di 0,35 m dal suolo sotto di lui
		fshot_cd -= delta
		if fshot_cd <= 0.0 and fshot_n < 40:
			var qh := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position + Vector3(0, -4.0, 0))
			qh.exclude = [get_rid()]
			var hh2 := get_world_3d().direct_space_state.intersect_ray(qh)
			if not hh2.is_empty() and global_position.y - (hh2["position"] as Vector3).y > 0.35:
				fshot_cd = 1.5
				var dd := OS.get_environment("DAX_REX_FLOATSHOT")
				DirAccess.make_dir_recursive_absolute(dd)
				get_viewport().get_texture().get_image().save_png("%s/float_%02d.png" % [dd, fshot_n])
				print("REXFLOATSHOT n=%d h=%.2f pos=%s" % [fshot_n, global_position.y - (hh2["position"] as Vector3).y, str(global_position)])
				fshot_n += 1
	if OS.has_environment("DAX_POD_SHOT"):      # prova: foto ravvicinate dei bozzoli della sala 2
		pod_t += delta
		if pod_t > 8.0 + 2.0 * pod_n and pod_n < 4:
			var pods := get_tree().root.find_children("pod_cocoon*", "Node3D", true, false)
			if pods.size() > 0:
				if chase_cam == null:
					chase_cam = Camera3D.new()
					chase_cam.fov = 60.0
					get_tree().root.add_child(chase_cam)
					chase_cam.make_current()
				var pn: Node3D = pods[pod_n % pods.size()]
				if OS.has_environment("DAX_POD_OLD") and pn.get_node_or_null("OldSphere") == null:      # prima: la vecchia sfera schiacciata al posto del modello
					for c0 in pn.get_children():
						(c0 as Node3D).visible = false
					var os_ := MeshInstance3D.new()
					os_.name = "OldSphere"
					var sm0 := SphereMesh.new()
					sm0.radius = 0.11
					sm0.height = 0.22
					sm0.radial_segments = 8
					sm0.rings = 4
					os_.mesh = sm0
					var m0 := StandardMaterial3D.new()
					m0.albedo_color = Color(0.82, 0.8, 0.7)
					m0.roughness = 0.5
					os_.material_override = m0
					os_.scale = Vector3(1, 1, 2.2)
					pn.add_child(os_)
				var pp := pn.global_position
				var toward := (target.global_position - pp)
				toward.y = 0.0
				toward = toward.normalized() if toward.length() > 0.01 else Vector3.RIGHT
				chase_cam.global_position = pp + toward * 0.9 + Vector3(0, 0.55, 0)
				chase_cam.look_at(pp, Vector3.UP)
				await get_tree().process_frame
				await get_tree().process_frame
				var pd := OS.get_environment("DAX_POD_SHOT")
				DirAccess.make_dir_recursive_absolute(pd)
				get_viewport().get_texture().get_image().save_png("%s/pod_%d.png" % [pd, pod_n])
				print("PODSHOT n=%d of %d at %s" % [pod_n, pods.size(), str(pp)])
			pod_n += 1
	if not OS.has_environment("DAX_REX_SHOTS") or seq_n >= 80:
		return
	seq_t += delta
	var every := float(OS.get_environment("DAX_REX_EVERY")) if OS.has_environment("DAX_REX_EVERY") else 2.0
	if seq_t < every:
		return
	seq_t = 0.0
	var dir := OS.get_environment("DAX_REX_SHOTS")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png("%s/rex_%02d.png" % [dir, seq_n])
	print("REXLOG n=%d pos=%s on_floor=%s spd=%.2f gait=%.2f off=%.3f hp=%.1f" % [seq_n, str(global_position), str(is_on_floor()), spd, gait_t, rig_off, hp])
	seq_n += 1

func _forward() -> Vector3:
	var f := -target.global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD

## punto di accompagnamento come per il drone (dietro e di lato all'eroe), accorciato se tra l'eroe e il punto c'e' una parete e appoggiato al pavimento
func _escort_goal() -> Vector3:
	var f := _forward()
	var adv := 0.0
	var dr := get_tree().get_first_node_in_group("drone") as Drone
	if dr != null and dr.busy():
		adv = 3.6        # avanguardia: mentre Moschito ispeziona avanti, Rex precede l'eroe di qualche metro
	var raw := target.global_position + f * ((4.0 if debug_front else 2.2) + adv) + f.cross(Vector3.UP) * (-1.6 if debug_front else -1.1)
	var from := target.global_position + Vector3(0, 0.9, 0)
	var to := Vector3(raw.x, from.y, raw.z)
	var ds := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	if target is CollisionObject3D:
		q.exclude.append((target as CollisionObject3D).get_rid())
	var hit := ds.intersect_ray(q)
	if not hit.is_empty():
		to = from.lerp(hit["position"] as Vector3, 0.8)
	# raggio verso il basso dalla destinazione (anche su pendii ripidi: fino a 5 m), primo punto trovato; se manca, si ripiega sulla posizione dell'eroe
	var q2 := PhysicsRayQueryParameters3D.create(to + Vector3(0, 0.6, 0), to + Vector3(0, -5.0, 0))
	q2.exclude = q.exclude
	var h2 := ds.intersect_ray(q2)
	if not h2.is_empty() and absf((h2["position"] as Vector3).y - target.global_position.y) < 4.0:
		return Vector3(to.x, (h2["position"] as Vector3).y + 0.05, to.z)
	var hp := target.global_position
	var q3 := PhysicsRayQueryParameters3D.create(hp + Vector3(0, 0.6, 0) - f * 1.0, hp + Vector3(0, -3.0, 0) - f * 1.0)
	q3.exclude = q.exclude
	var h3 := ds.intersect_ray(q3)
	if not h3.is_empty():
		return (h3["position"] as Vector3) + Vector3(0, 0.05, 0)
	return Vector3(hp.x, hp.y + 0.05, hp.z)

var perch_t := 0.0
var perch_count := 0

## PERLUSTRAZIONE e PROTEZIONE: a intervalli e nelle zone sicure Rex fa un breve giro a terra di 8-15 m attorno all'eroe, segnala cio' che trova
## e torna subito se l'eroe corre o combatte; con un nemico vicino si mette tra l'eroe e il nemico (come prima) e ne attira l'attenzione.
var patrol_pts: Array = []
var patrol_i := 0
var patrolling := false
var patrol_dwell := 0.0
var patrol_t := 25.0
var patrol_origin := Vector3.ZERO
var patrol_seen := {}
var patrol_rmax := 0.0
var patrol_said_t := -100.0
var patrol_log: Array = []
var lure_t := 0.0
var lure_n := 0
var patrol_grace := 0.0      # dopo il giro Rex ha qualche secondo per rientrare a piedi senza teletrasporto
const PATROL_LEG_MAX := 8.0      # s to reach one point (17 m at 2 m/s): sliding back and forth along furniture never counted as "stuck" and the round never ended
const PATROL_MAX := 30.0      # s for the whole round
var patrol_age := 0.0
var patrol_leg_age := 0.0

func _rex_say(key: String) -> void:
	GameState.say("Rex (DogBot Series 999): %s" % tr(key))

func begin_patrol(pts: Array) -> void:
	patrol_pts = pts.duplicate()
	patrol_i = 0
	patrol_dwell = 0.0
	patrol_age = 0.0
	patrol_leg_age = 0.0
	patrolling = true
	patrol_origin = target.global_position
	patrol_rmax = 0.0
	var nowp := Time.get_ticks_msec() * 0.001
	if nowp - patrol_said_t > 40.0:
		patrol_said_t = nowp
		_rex_say("HOSTILE_PATROL_%d" % (1 + randi() % 3))
		_snd("rex_ack", -10.0)

func patrol_end(why: String) -> void:
	if not patrolling:
		return
	patrol_log.append({"pts": patrol_pts.size(), "rmax": patrol_rmax, "fine": why, "visited": patrol_i})
	if patrol_log.size() > 32:
		patrol_log.pop_front()
	patrolling = false
	patrol_grace = 7.0
	patrol_pts.clear()

## chiamata a ogni passo fisico: decide se partire, dove andare, quando tornare. Ritorna l'obiettivo di marcia (o Vector3.INF se resta l'accompagnamento)
func _patrol_goal(delta: float, foe: Enemy) -> Vector3:
	var excl: Array = [get_rid()]
	if target is CollisionObject3D:
		excl.append((target as CollisionObject3D).get_rid())
	if not patrolling:
		patrol_t -= delta
		if patrol_t <= 0.0 and foe == null and hp > 0.0 and Scout.hero_calm(target, get_tree()):
			var pts := Scout.pick(get_world_3d(), target.global_position, 3, true, excl)
			var safe: bool = target.has_method("in_rest_area") and bool(target.call("in_rest_area"))
			patrol_t = randf_range(14.0, 22.0) if safe else randf_range(45.0, 80.0)
			if pts.size() >= 1:      # anche un solo punto: va, guarda e torna
				begin_patrol(pts)
		elif patrol_t <= 0.0:
			patrol_t = 4.0
		return Vector3.INF
	var tdist := global_position.distance_to(target.global_position)
	patrol_rmax = maxf(patrol_rmax, tdist)
	patrol_age += delta
	patrol_leg_age += delta
	if foe != null or Scout.hero_busy(target, get_tree()):
		patrol_end("rientro: l'eroe corre o combatte")
		return Vector3.INF
	if tdist > 17.0 or target.global_position.distance_to(patrol_origin) > 7.0:
		patrol_end("rientro: troppo lontano")
		return Vector3.INF
	if patrol_i >= patrol_pts.size():
		patrol_end("giro finito")
		return Vector3.INF
	if patrol_dwell > 0.0:
		patrol_dwell -= delta
		if patrol_dwell <= 0.0:
			patrol_i += 1
			patrol_leg_age = 0.0
		return global_position
	if patrol_leg_age > PATROL_LEG_MAX or patrol_age > PATROL_MAX:
		patrol_end("rientro: punto non raggiunto in tempo")
		return Vector3.INF
	var gp: Vector3 = patrol_pts[patrol_i]
	if Vector2(gp.x - global_position.x, gp.z - global_position.z).length() < 0.9:
		patrol_dwell = 1.5
		_snd("rex_scan", -12.0)
		_patrol_report(gp)
	elif stuck_t > 0.9:
		patrol_end("rientro: passaggio bloccato")
		stuck_t = 0.0
		return Vector3.INF
	return gp

func _patrol_report(p: Vector3) -> void:
	var said := false
	var dr := get_tree().get_first_node_in_group("drone") as Drone
	for f in Scout.scan(get_tree(), p, patrol_seen):
		if String(f[0]) == "enemy":
			var en := f[1] as Enemy
			if not en.has_meta("hostile_noticed"):
				en.set_meta("hostile_noticed", true)
				if dr != null and dr.alerter != null:
					dr.alerter.on_incoming("mutant" if (en.kind == "mutant" or en.kind == "exmember") else "spider", en.global_position, 2.0, 1)
			continue
		var n := f[1] as Node3D
		patrol_seen[n.get_instance_id()] = true
		if not said:
			said = true
			_rex_say(String(f[2]))
			_snd("rex_beep", -10.0)

## scende da un appoggio in bilico (tubo, corrimano): sceglie tra i punti vicini quello libero col suolo piu' basso e piu' vicino all'eroe
func _step_off_perch() -> void:
	var ds := get_world_3d().direct_space_state
	var best := Vector3.ZERO
	var bd := 1e9
	for rad in [0.5, 0.9, 1.3]:
		for k in 8:
			var a := float(k) * TAU / 8.0
			var c := global_position + Vector3(cos(a), 0, sin(a)) * float(rad)
			var qd := PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.6, 0), c + Vector3(0, -2.5, 0))
			qd.exclude = [get_rid()]
			var h := ds.intersect_ray(qd)
			if h.is_empty():
				continue
			var gp: Vector3 = h["position"]
			if gp.y > global_position.y - 0.4 or (h["normal"] as Vector3).y < 0.7:
				continue
			var t0 := global_transform
			t0.origin = gp + Vector3(0, 0.05, 0)
			if test_move(t0, Vector3.ZERO):
				continue
			var dd := gp.distance_to(target.global_position) + float(rad) * 0.3
			if dd < bd:
				bd = dd
				best = gp
	if bd < 1e8:
		global_position = best + Vector3(0, 0.05, 0)
		velocity = Vector3.ZERO
		perch_count += 1
		print("REXPERCH n=%d -> %s" % [perch_count, str(global_position)])

func teleport_near() -> void:
	global_position = _escort_goal()
	if test_move(global_transform, Vector3.ZERO):      # destinazione dentro un solido: prova punti liberi vicini, poi vicino all'eroe
		var fr := false
		for off in [Vector3(0, 0.25, 0), Vector3(0.5, 0.1, 0), Vector3(-0.5, 0.1, 0), Vector3(0, 0.1, 0.5), Vector3(0, 0.1, -0.5), Vector3(0, 0.6, 0)]:
			var t0 := global_transform
			t0.origin += off
			if not test_move(t0, Vector3.ZERO):
				global_transform = t0
				fr = true
				break
		if not fr:
			global_position = target.global_position + Vector3(0, 0.05, 0) - _forward() * 1.2
	velocity = Vector3.ZERO
	stuck_t = 0.0
	tp_count += 1
	print("REXTP n=%d %s -> %s" % [tp_count, tp_why, str(global_position)])

func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	_seq_debug(delta)
	fire_cd -= delta
	beam_t -= delta
	if beam != null:
		beam.visible = beam_t > 0.0
	if hp <= 0.0:
		_down_step(delta)
		return
	_energy_step(delta)
	_damage_step(delta)
	var goal := _escort_goal()
	var foe0 := _best_target()
	if foe0 != null:      # minaccia: si porta tra l'eroe e il nemico
		var tf := foe0.global_position - target.global_position
		tf.y = 0.0
		if tf.length() > 2.5:
			goal = Vector3(target.global_position.x, goal.y, target.global_position.z) + tf.normalized() * 2.2
		lure_t -= delta
		if lure_t <= 0.0:      # attira i nemici che non inseguono ancora: vengono verso Rex, non verso l'eroe
			lure_t = 2.0
			for e2 in get_tree().get_nodes_in_group("enemies"):
				var en2 := e2 as Enemy
				if en2 != null and (en2.state == Enemy.S.SEARCH or en2.state == Enemy.S.IDLE) and not en2.frozen and en2.global_position.distance_to(global_position) < 12.0:
					en2.last_known = global_position
					lure_n += 1
	patrol_grace = maxf(0.0, patrol_grace - delta)
	var pg := _patrol_goal(delta, foe0)
	if pg != Vector3.INF:
		goal = pg
	if trail.is_empty() or trail[trail.size() - 1].distance_to(target.global_position) > 0.8:
		trail.append(target.global_position)
		if trail.size() > 40:
			trail.pop_front()
	if stuck_t > 0.4 and trail.size() > 2 and not patrolling:      # bloccato: segue la scia dell'eroe (punto piu' vicino a Rex, poi due avanti)
		var bi := 0
		var bd := 1e9
		for ti in trail.size():
			var dd2: float = (trail[ti] as Vector3).distance_to(global_position)
			if dd2 < bd:
				bd = dd2
				bi = ti
		goal = trail[mini(bi + 2, trail.size() - 1)]
	var dv := goal - global_position
	dv.y = 0.0
	var dist := dv.length()
	var tdist := (target.global_position - global_position).length()
	var foe := _best_target()
	if foe != null and not had_foe:
		_snd("rex_target", -9.0)      # bersaglio acquisito: trillo elettronico
	had_foe = foe != null
	var moving := false
	dodge_t = maxf(0.0, dodge_t - delta)
	if dist > 0.5:
		var sp := clampf(dist * 1.6, 1.0, 5.5)
		var dir := dv.normalized()
		if dodge_t > 0.0:      # aggira l'ostacolo invece di spingerci contro
			dir = dodge_dir
			sp = maxf(sp, 3.0)
		velocity.x = dir.x * sp
		velocity.z = dir.z * sp
		moving = true
		yaw = lerp_angle(yaw, atan2(dir.x, dir.z), clampf(delta * 7.0, 0.0, 1.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	if foe != null:
		var fd := foe.global_position - global_position
		yaw = lerp_angle(yaw, atan2(fd.x, fd.z), clampf(delta * 8.0, 0.0, 1.0))
		if fire_cd <= 0.0 and energy > 0.0 and not no_fire:
			_shoot(foe)
	if is_on_floor() and perch_t > 0.08:      # centro sopra il vuoto (bordo di un salto): scende subito in fretta invece di restare sospeso sul bordo
		velocity.y = -16.0
	else:
		velocity.y = velocity.y - 14.0 * delta if not is_on_floor() else -0.5
	rotation.y = yaw
	move_and_slide()
	# Fermo contro un arredo (respingente, cartello, cassa): per 0,6 s va lungo il suo fianco, dal lato dell'eroe
	if moving and stuck_t > 0.3 and dodge_t <= 0.0:
		for ci in get_slide_collision_count():
			var n := get_slide_collision(ci).get_normal()
			if n.y < 0.6:
				n = Vector3(n.x, 0.0, n.z).normalized()
				var side := Vector3(-n.z, 0.0, n.x)
				if side.dot(target.global_position - global_position) < 0.0:
					side = -side
				dodge_dir = (side + n * 0.3).normalized()
				dodge_t = 0.6
				break
	# Niente volo. Se resta in aria piu' di 0,12 s con un pavimento sotto entro 3 m, scende in fretta (16 m/s) invece di cadere piano;
	# oltre 0,5 s in aria si posa sul pavimento (ridurre la quota alta nelle discese della miniera)
	if is_on_floor():
		air_t = 0.0
	else:
		air_t += delta
		if air_t > 0.12:
			var qf := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.4, 0), global_position + Vector3(0, -3.0, 0))
			qf.exclude = [get_rid()]
			var hf := get_world_3d().direct_space_state.intersect_ray(qf)
			if not hf.is_empty():
				var gy: float = (hf["position"] as Vector3).y
				if air_t > 0.5 or global_position.y - gy < 0.15:
					global_position.y = gy + 0.02
					velocity.y = 0.0
					air_t = 0.0
				else:
					velocity.y = minf(velocity.y, -16.0)
	# In bilico su un tubo o un corrimano (pavimento sotto il centro a piu' di 0,6 m): dopo 0,3 s scende sul suolo vicino, dal lato dell'eroe
	if is_on_floor():
		var qc := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position + Vector3(0, -0.6, 0))
		qc.exclude = [get_rid()]
		if get_world_3d().direct_space_state.intersect_ray(qc).is_empty():
			perch_t += delta
			if perch_t > 0.3:
				_step_off_perch()
				perch_t = 0.0
		else:
			perch_t = 0.0
	else:
		perch_t = 0.0
	# fermo troppo a lungo lontano dall'eroe, troppo distante o su un altro piano: si teletrasporta vicino
	if moving and global_position.distance_to(last_pos) < 0.5 * delta * 4.0 and tdist > 3.0:
		stuck_t += delta
	else:
		stuck_t = maxf(0.0, stuck_t - delta)
	last_pos = global_position
	var why := ""
	if tdist > (17.5 if (patrolling or patrol_grace > 0.0) else 9.0):
		why = "lontano"
	elif stuck_t > 1.2:
		why = "bloccato"
	elif absf(target.global_position.y - global_position.y) > 1.8 and tdist > 3.0:
		why = "altro piano"
	if why != "":
		# ultima risorsa e fuori dalla vista dell'eroe: se l'eroe lo vede, aspetta (segue la scia) fino a un limite piu' alto
		var hf2 := -target.global_transform.basis.z
		var to_r := global_position - target.global_position
		var seen: bool = tdist < 25.0 and hf2.dot(to_r.normalized()) > 0.3
		if seen:
			var qv := PhysicsRayQueryParameters3D.create(target.global_position + Vector3(0, 1.5, 0), global_position + Vector3(0, 0.5, 0))
			qv.exclude = [get_rid(), (target as CollisionObject3D).get_rid()] if target is CollisionObject3D else [get_rid()]
			seen = get_world_3d().direct_space_state.intersect_ray(qv).is_empty()
		if not seen or tdist > 16.0 or stuck_t > 4.0:
			var urti: Array = []
			for ci in get_slide_collision_count():
				var col := get_slide_collision(ci)
				if col.get_normal().y < 0.6:      # non il pavimento
					urti.append(String((col.get_collider() as Node).name))
			tp_why = "%s dist=%.1f fermo=%.1f dy=%.1f visto=%s da %s urta %s" % [why, tdist, stuck_t, target.global_position.y - global_position.y, str(seen), str(snapped(global_position, Vector3.ONE * 0.1)), str(urti)]
			teleport_near()
	_animate(delta, moving and Vector2(velocity.x, velocity.z).length() > 0.4, foe)

## cinematica a 2 segmenti nel piano della gamba: (dz avanti, dy verso il basso dall'anca) -> angoli di coscia e stinco (ginocchio rivolto all'indietro)
func _leg_ik(lg: Array, dz: float, dy_down: float) -> void:
	var D := clampf(Vector2(dz, dy_down).length(), 0.14, L1 + L2 - 0.004)
	var phi := atan2(dz, dy_down)
	var cg := clampf((D * D - L1 * L1 - L2 * L2) / (2.0 * L1 * L2), -1.0, 1.0)
	var gam := acos(cg)
	var al := phi - atan2(L2 * sin(gam), L1 + L2 * cos(gam))
	(lg[0] as Node3D).rotation.x = -al
	(lg[1] as Node3D).rotation.x = -gam

func _ground_dy(i: int, fz: float) -> float:
	if dbg or not is_inside_tree():
		return 0.0
	var lg: Array = legs[i]
	var hp := global_position + Vector3(float(lg[3]) * 0.235, 0.0, float(lg[4]) + fz).rotated(Vector3.UP, rotation.y)
	var q := PhysicsRayQueryParameters3D.create(hp + Vector3(0, 0.55, 0), hp + Vector3(0, -1.1, 0))
	q.exclude = [get_rid()]
	if target is CollisionObject3D:
		q.exclude.append((target as CollisionObject3D).get_rid())
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		return 0.0
	return clampf((h["position"] as Vector3).y - global_position.y, -0.5, 0.5)

## rumore meccanico di un passo: servo a ogni appoggio, volume secondo la distanza dall'eroe
func _step_sound(spd_v: float) -> void:
	var dist := 4.0
	if target != null and is_instance_valid(target):
		dist = global_position.distance_to(target.global_position)
	var v := -17.0 - dist * 1.2 + clampf(spd_v, 0.0, 5.0) * 0.6
	if v < -42.0:
		return
	Sfx.play("rex_servo", v + Sfx.COMPANION_DB, randf_range(0.9, 1.15))

func _snd(name: String, vol: float, pitch := 1.0) -> void:
	var dist := 3.0
	if target != null and is_instance_valid(target):
		dist = global_position.distance_to(target.global_position)
	var v := vol - dist * 1.0
	if v > -45.0 and Sfx.streams.has(name):
		Sfx.play(name, v + Sfx.COMPANION_DB, pitch)

## posa di prova: idle, walk, trot, run, turn, crouch, jump, down, alert, scan
func pose_debug(pose_name: String, tt: float) -> void:
	dbg = true
	var dt := clampf(tt - dbg_last_t, 0.0, 0.1)
	dbg_last_t = tt
	dbg_vel = 0.0
	dbg_turn = 0.0
	dbg_air = false
	dbg_down = false
	dbg_crouch = 0.0
	dbg_alert = 0.0
	match pose_name:
		"walk": dbg_vel = 1.4
		"trot": dbg_vel = 3.2
		"run": dbg_vel = 5.4
		"turn": dbg_turn = 2.5
		"crouch": dbg_crouch = 1.0
		"jump": dbg_air = fmod(tt, 2.0) < 0.9
		"down": dbg_down = true
		"alert": dbg_alert = 1.0
	velocity = Vector3(0, 0, dbg_vel)
	if dbg_down:
		hp = 0.0
	else:
		hp = MAX_HP
	if rig != null:
		_animate(maxf(dt, 0.001), dbg_vel > 0.1, null)

func _animate(delta: float, moving: bool, foe: Enemy) -> void:
	if rig == null or legs.size() < 4 or head == null:
		return      # modello mancante: nessun errore
	var sp := Vector2(velocity.x, velocity.z).length()
	if dbg:
		sp = dbg_vel
	spd = lerpf(spd, sp, clampf(delta * 6.0, 0.0, 1.0))
	var yr := wrapf(yaw - prev_yaw, -PI, PI) / maxf(delta, 0.0001)
	if dbg:
		yr = dbg_turn
	prev_yaw = yaw
	turn_rate = lerpf(turn_rate, clampf(yr, -6.0, 6.0), clampf(delta * 8.0, 0.0, 1.0))
	var air := (not is_on_floor() and air_t > 0.08) or dbg_air
	var down := hp <= 0.0
	# ---- andatura: ferma / passo / trotto / corsa, con fase continua (transizioni fluide)
	var gait := 0
	if spd > 0.2:
		gait = 1
	if spd > 2.4:
		gait = 2
	if spd > 4.4:
		gait = 3
	var duty := 0.62 if gait <= 1 else (0.5 if gait == 2 else 0.4)
	var amp := clampf(0.06 + spd * 0.026, 0.06, 0.19) * clampf(spd / 0.6, 0.0, 1.0)
	var turning := spd < 0.6 and absf(turn_rate) > 0.5 and not down
	if turning:
		amp = 0.05
	var freq := clampf(spd * duty / maxf(2.0 * amp, 0.06), 0.9, 3.6) if spd > 0.2 else (2.2 if turning else 0.0)
	gait_t = fposmod(gait_t + freq * delta, 1.0)
	var swing_h := 0.06 + clampf(spd * 0.012, 0.0, 0.05)
	# ---- postura del corpo
	var danger := foe != null or dbg_alert > 0.0
	alert = move_toward(alert, 1.0 if danger else 0.0, delta * 2.0)
	if danger and alert_cd <= 0.0 and alert > 0.9 and not dbg:
		alert_cd = 9.0
		_snd("rex_warn", -8.0)
	alert_cd -= delta
	var firing := foe != null and fire_cd > 0.5
	var crouch_t := 0.0
	if dbg:
		crouch_t = dbg_crouch
	elif firing:
		crouch_t = 0.35
	elif alert > 0.5:
		crouch_t = 0.15
	if down:
		crouch_t = 2.2
	crouch = lerpf(crouch, crouch_t, clampf(delta * (3.0 if not down else 2.0), 0.0, 1.0))
	if air and not was_air:
		land_t = 0.0
	if was_air and not air:
		land_t = 0.4                       # atterraggio ammortizzato
		_snd("rex_land", -6.0)
		_snd("rex_piston", -12.0, 0.8)
	was_air = air
	land_t = maxf(0.0, land_t - delta)
	var land_dip := sin(land_t / 0.4 * PI) * 0.1 if land_t > 0.0 else 0.0
	var gsum := 0.0
	var gfront := 0.0
	var grear := 0.0
	var gl := 0.0
	var gr := 0.0
	for i in 4:
		var lg: Array = legs[i]
		var tt := fposmod(gait_t + (float(lg[2]) if gait <= 1 else (0.0 if float(lg[2]) < 0.25 else 0.5)), 1.0)
		var fz := 0.0
		var lift := 0.0
		var stance := true
		if tt < duty:
			fz = amp - 2.0 * amp * (tt / duty)
		else:
			var u := (tt - duty) / (1.0 - duty)
			fz = -amp + 2.0 * amp * u
			lift = swing_h * sin(PI * u)
			stance = false
		if turning:
			var side := signf(float(lg[3])) * signf(turn_rate)
			fz *= side
		foot_fz[i] = lerpf(foot_fz[i], fz, clampf(delta * 14.0, 0.0, 1.0))
		foot_lift[i] = lerpf(foot_lift[i], lift, clampf(delta * 18.0, 0.0, 1.0))
		var gdy := _ground_dy(i, foot_fz[i])
		foot_gy[i] = lerpf(foot_gy[i], gdy, clampf(delta * 14.0, 0.0, 1.0))
		gsum += foot_gy[i]
		if float(lg[4]) > 0.0:
			gfront += foot_gy[i]
		else:
			grear += foot_gy[i]
		if float(lg[3]) > 0.0:
			gl += foot_gy[i]
		else:
			gr += foot_gy[i]
		if stance and not foot_st[i] and gait > 0 and not air:
			_step_sound(spd)
			if gait >= 2 and i % 3 == 0:
				_snd("rex_piston", -17.0, 1.0 + randf() * 0.2)
		foot_st[i] = stance
	# quota e inclinazione del corpo sulla pendenza (rampe e scale)
	var tilt_p := -atan2((gfront - grear) * 0.5, 0.66) * 0.85
	var tilt_r := atan2((gl - gr) * 0.5, 0.47) * 0.6
	var bob := 0.0
	if gait >= 1:
		bob = absf(sin(gait_t * TAU * (2.0 if gait >= 2 else 1.0))) * (0.012 + 0.006 * float(gait)) - 0.01
	var breathe := sin(Time.get_ticks_msec() / 1100.0) * 0.003
	var off_t := REST_Y + (gsum / 4.0) * 0.8 - crouch * 0.17 - land_dip + bob + breathe
	if air:
		off_t = REST_Y + 0.04 - 0.05
	rig_off = lerpf(rig_off, off_t, clampf(delta * (10.0 if not down else 3.0), 0.0, 1.0))
	rig.position.y = rig_off
	var pitch_extra := 0.0
	if gait >= 3:
		pitch_extra = -0.03 + sin(gait_t * TAU * 2.0) * 0.025
	if down:
		pitch_extra = 0.12
	rig.rotation.x = lerpf(rig.rotation.x, tilt_p + pitch_extra + (0.05 * crouch), clampf(delta * 6.0, 0.0, 1.0))
	rig.rotation.z = lerpf(rig.rotation.z, tilt_r + sin(gait_t * TAU) * 0.012 * float(gait) + clampf(turn_rate, -2.0, 2.0) * 0.015 * clampf(spd * 0.3, 0.0, 1.0), clampf(delta * 6.0, 0.0, 1.0))
	# ---- gambe (IK)
	for i in 4:
		var lg: Array = legs[i]
		var fz: float = foot_fz[i]
		var fy: float = foot_gy[i] + foot_lift[i]
		var hip_y := HIP_Y + rig.position.y
		if air:
			fz = 0.0 + (0.12 if float(lg[4]) > 0.0 else -0.12)
			fy = 0.2
		elif down:
			fz = (0.26 if float(lg[4]) > 0.0 else -0.26) + float(lg[3]) * 0.0
			fy = foot_gy[i] + 0.0
		_leg_ik(lg, fz + (0.0), hip_y - fy)
	# ---- testa e sensori
	idle_t = idle_t + delta if (spd < 0.3 and not danger and not down) else 0.0
	scan_t = maxf(0.0, scan_t - delta)
	if idle_t > 6.0 and scan_t <= 0.0:
		scan_t = 3.5
		idle_t = 0.0
		_snd("rex_scan", -10.0)
	var tt_ms := Time.get_ticks_msec() / 1000.0
	if head != null:
		var hy := 0.0
		var hx := 0.0
		if down:
			hx = 0.55
			hy = 0.25
		elif danger:
			hy = clampf(sin(tt_ms * 5.0) * 0.12, -0.3, 0.3) if foe == null else 0.0
			hx = 0.05
		elif scan_t > 0.0:
			hy = sin(scan_t * 2.4) * 0.9
		else:
			hy = sin(tt_ms * 0.9) * 0.35 + sin(tt_ms * 2.3) * 0.04
			hx = sin(tt_ms * 0.5) * 0.04
		head.rotation.y = lerpf(head.rotation.y, hy, clampf(delta * 6.0, 0.0, 1.0))
		head.rotation.x = lerpf(head.rotation.x, hx - tilt_p * 0.5, clampf(delta * 5.0, 0.0, 1.0))
		head.position.y = 0.64 + (sin(phase * 2.0) * 0.0 + bob * 0.5)
	phase += delta * (1.0 + spd)
	if lidar != null:
		var ls := 3.0 if scan_t > 0.0 or danger else 1.1
		lidar.rotation.y += delta * (0.0 if down else ls * TAU * 0.5)
	# ---- led e luci
	for mt in status_mats:
		var m := mt as StandardMaterial3D
		var col := Color(0.25, 1.0, 0.4)
		var e := 2.6 + sin(tt_ms * 3.0) * 0.6          # pulsazione di sistema
		if danger:
			col = Color(1.0, 0.18, 0.12)
			e = 3.4 if fmod(tt_ms * 3.0, 1.0) < 0.5 else 1.0
		elif scan_t > 0.0:
			col = Color(0.3, 0.8, 1.0)
		if dmg_t > 0.0:
			col = Color(1.0, 0.45, 0.1)
			e = 4.0 if fmod(tt_ms * 14.0, 1.0) < 0.5 else 0.2
		if down:
			e = 0.0
		m.emission = col
		m.albedo_color = col * 0.3
		m.emission_energy_multiplier = e
	if spot != null:
		spot.visible = not down
	if hum != null:
		hum.pitch_scale = 0.9 + minf(spd * 0.06, 0.4)
		hum.volume_db = -60.0 if down else -24.0 + Sfx.COMPANION_DB
	# ---- danni: scossone e scintille; spegnimento: scintille sporadiche
	dmg_t = maxf(0.0, dmg_t - delta)
	if dmg_t > 0.0:
		rig.rotation.z += sin(tt_ms * 60.0) * 0.03 * dmg_t
	var sparking := dmg_t > 0.0 or (down and true)
	if sparking:
		spark_t -= delta
		if spark_t <= 0.0:
			spark_t = randf_range(0.12, 0.3) if dmg_t > 0.0 else randf_range(1.2, 3.0)
			if flash != null:
				flash.light_energy = 2.5
			_snd("rex_spark", -10.0, randf_range(0.8, 1.3))
	if flash != null and flash.light_energy > 0.0:
		flash.light_energy = maxf(0.0, flash.light_energy - delta * 20.0)

func _energy_step(delta: float) -> void:
	if cool_t > 0.0:
		cool_t -= delta
		if cool_t <= 0.0:
			cool_t = 0.0
			energy = ATK_TIME
			announced_cool = false
			GameState.say("MSG_DOG_READY")
			_snd("rex_ready", -8.0)
	elif fire_cd > -0.5 and energy < ATK_TIME and beam_t > -2.0:
		pass

func _damage_step(delta: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en == null or en.state == Enemy.S.DEAD:
			continue
		if en.global_position.distance_to(global_position) < 1.5:
			hp -= delta
	if hp < hp_prev - 0.05 and hp > 0.0:
		dmg_t = 0.7                      # colpito: scossone, scintille, spie arancio
	hp_prev = hp
	if hp <= 0.0:
		hp = 0.0
		down_t = 45.0
		for mt in eyes:
			(mt as StandardMaterial3D).emission_energy_multiplier = 0.0
		velocity = Vector3.ZERO
		GameState.say("MSG_DOG_DOWN")
		_snd("rex_off", -4.0)
		_snd("rex_fault", -6.0)
		Sfx.play("click", -4.0 + Sfx.COMPANION_DB, 0.5)

func _down_step(delta: float) -> void:
	down_t -= delta
	_animate(delta, false, null)         # a terra: gambe piegate, testa china, scintille sporadiche
	if down_t <= 0.0:
		hp = MAX_HP * 0.5
		hp_prev = hp
		for mt in eyes:
			(mt as StandardMaterial3D).emission_energy_multiplier = 3.0
		GameState.say("MSG_DOG_BACK")
		_snd("rex_on", -4.0)
		_snd("rex_cmd", -8.0)
		Sfx.play("note", -6.0 + Sfx.COMPANION_DB, 1.2)

func _best_target() -> Enemy:
	var best: Enemy = null
	var bd := RANGE
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en == null or en.state == Enemy.S.DEAD:
			continue
		var dist := en.global_position.distance_to(global_position)
		if dist < bd:
			var from := global_position + Vector3(0, 0.8, 0)
			var q := PhysicsRayQueryParameters3D.create(from, en.global_position + Vector3(0, 0.5, 0))
			q.exclude = [get_rid()]
			if target is CollisionObject3D:
				q.exclude.append((target as CollisionObject3D).get_rid())
			var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
			var hc: Object = hit.get("collider") if not hit.is_empty() else null
			if hit.is_empty() or hc == en or (hc is Node and en.is_ancestor_of(hc as Node)):
				bd = dist
				best = en
	return best

func _shoot(best: Enemy) -> void:
	fire_cd = FIRE_CD
	shots += 1
	energy -= FIRE_CD
	if energy <= 0.0:
		energy = 0.0
		cool_t = ATK_RECHARGE
		GameState.say("MSG_DOG_COOL")
		_snd("rex_fault", -8.0)
	var from := global_position + Vector3(0, 0.785, 0.39).rotated(Vector3.UP, yaw)
	var tp := best.global_position + Vector3(0, 0.5, 0)
	if beam == null:
		beam = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.012
		cm.bottom_radius = 0.012
		cm.height = 1.0
		cm.radial_segments = 4
		beam.mesh = cm
		beam.material_override = Mats.emissive(Color(1.0, 0.3, 0.2), 6.0)
		beam.top_level = true
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
	var dir := tp - from
	beam.global_position = (from + tp) * 0.5
	beam.global_basis = Basis.looking_at(dir.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI / 2)
	beam.scale = Vector3(1, dir.length(), 1)
	beam_t = 0.1
	Sfx.play("pistol", -10.0 + Sfx.COMPANION_DB, 1.6)
	best.hit_src = "rex"
	best.take_damage(1, tp)
