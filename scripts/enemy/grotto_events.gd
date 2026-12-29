class_name GrottoEvents
extends Node3D
## Eventi della grotta del convoglio.
## - FESSURA: nella roccia a destra (parete +x) c'e' una spaccatura (modello Blender rock_fissure.glb). Da li' escono i 4 RAGNI della grotta, uno dopo l'altro,
##   con rumore di roccia che cede, polvere e ritardo di 2,2 s tra l'uno e l'altro (Enemy.begin_emerge: camminano fuori dalla fessura e poi inseguono).
## - CONTAINER: sulle porte dei due container (campioni e rimorchio) ci sono ante di lamiera (container_door_a/b.glb). Quando l'eroe si avvicina
##   (dopo i ragni) l'anta trema da dentro (colpi), poi si spalanca di colpo e un MUTANTE della spedizione esce (clip "emerge") con ringhi.
## Allarme anticipato (hook per il drone): prima di ogni uscita si chiama Enemy.announce_incoming.
## Coordinate: tutte nel sistema del convoglio (cv).

const Fx := preload("res://scripts/world/ambush_fx.gd")      # Agguati in tre tempi

var cv: Convoy
var warn_n := 0
var fissure: Node3D
var fissure_light: OmniLight3D
var cave_lights: CaveLights      # Luci di emergenza accese dal quadro
var fissure_pos := Vector3(5.9, 0.0, -8.2)       # locale del convoglio; la lastra guarda -x
const FISSURE_YAW := 90.0
const SPIDER_COUNT := 4
const SPIDER_GAP := 2.2

var wave_started := false
var wave_t := 0.0
var spiders_out := 0
var spiders: Array = []
var wave_announced := false

var doors: Array = []      # {name, pivot, body, closed_deg, open_deg, from, to, state, t, mutant, trig}
var containers_started := false
var _clock := 0.0

static func build(convoy: Convoy) -> GrottoEvents:
	var g := GrottoEvents.new()
	g.name = "EventiGrotta"
	g.cv = convoy
	convoy.add_child(g)
	g._build_fissure()
	g._build_doors()
	g.cave_lights = CaveLights.build(convoy, g)
	return g

# ------------------------------------------------------------------ costruzione
func _build_fissure() -> void:
	fissure = (load("res://assets/models/props/rock_fissure.glb") as PackedScene).instantiate() as Node3D
	fissure.name = "FessuraRoccia"
	fissure.position = fissure_pos
	fissure.rotation_degrees.y = FISSURE_YAW
	add_child(fissure)
	fissure_light = OmniLight3D.new()
	fissure_light.light_color = Color(0.55, 1.0, 0.45)
	fissure_light.light_energy = 0.0
	fissure_light.omni_range = 3.2
	fissure_light.shadow_enabled = false
	fissure_light.position = fissure_pos + Vector3(-0.5, 1.0, 0.0)
	add_child(fissure_light)

func _build_doors() -> void:
	# container campioni: porta sul lato +x, piano x = -2.6, centro z = -2.4, cerniera a z = -3.05, l'anta si apre verso +x
	_add_door("PortaCampioni", "res://assets/models/props/container_door_a.glb", Vector3(-2.6, 0.0, -3.05), -90.0, 1.04, 95.0, 1.0,
		Vector3(-3.5, 0.0, -2.4), Vector3(-1.5, 0.0, -2.4), Vector3(-1.9, 0.0, -2.4))
	# rimorchio scuro: porta sul lato -x, piano x = 2.6, centro z = -0.6, cerniera a z = 0.0, l'anta si apre verso -x
	_add_door("PortaRimorchio", "res://assets/models/props/container_door_b.glb", Vector3(2.6, 0.0, 0.0), 90.0, 0.96, 95.0, -1.0,
		Vector3(3.5, 0.0, -0.6), Vector3(1.5, 0.0, -0.6), Vector3(1.9, 0.0, -0.6))

func _add_door(nm: String, path: String, hinge: Vector3, yaw: float, sx: float, swing: float, side: float, from_p: Vector3, to_p: Vector3, trig: Vector3) -> void:
	var pivot := Node3D.new()
	pivot.name = nm
	pivot.position = hinge
	pivot.rotation_degrees.y = yaw
	add_child(pivot)
	var leaf := (load(path) as PackedScene).instantiate() as Node3D
	leaf.scale = Vector3(sx, 1.0, 1.0)
	pivot.add_child(leaf)
	# collisione dell'anta chiusa (sul pivot: ruota con lui, la si disattiva all'apertura)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.25 * sx, 2.3, 0.12)
	cs.shape = bx
	cs.position = Vector3(0.625 * sx, 1.15, -0.03)
	body.add_child(cs)
	pivot.add_child(body)
	doors.append({"name": nm, "pivot": pivot, "body": body, "closed": yaw, "swing": swing, "from": from_p, "to": to_p, "trig": trig, "state": 0, "t": 0.0, "mutant": null, "hit_n": 0})

# ------------------------------------------------------------------ regia
## i quattro ragni della fessura (chiamato dalla regia del convoglio quando parte la fase dei ragni)
func start_fissure() -> void:
	if wave_started:
		return
	wave_started = true
	wave_t = -3.0       # tre secondi prima del primo ragno: ~1,6 s di rumori, movimento e sassi, poi silenzio
	warn_n = 0
	var wp := to_global(fissure_pos + Vector3(-0.6, 0.4, 0.0))
	Enemy.announce_incoming(get_tree(), "spider", wp, 3.0, SPIDER_COUNT)
	Sfx.play("thud", -6.0, 0.6)
	_dust(wp, 28)
	fissure_light.light_energy = 0.7

## avviso della fessura: quattro scosse (rumore dalla crepa, la lastra sussulta, sassi e polvere), poi pausa fino all'uscita
func _fissure_warn() -> void:
	if wave_t >= 0.0:
		fissure.position = fissure_pos
		return
	var t := wave_t + 3.0
	var wp := to_global(fissure_pos + Vector3(-0.5, 0.9, 0.0))
	if warn_n < 4 and t >= 0.42 * float(warn_n):
		Fx.sound(self, wp, "scratch" if warn_n % 2 == 1 else "thud", -2.0 + 2.0 * float(warn_n), 0.6 + 0.1 * float(warn_n))
		if warn_n >= 2:
			Fx.sound(self, wp, "skitter", -6.0, 0.7)
		Fx.rubble(self, wp + Vector3(-0.2, 1.3, randf_range(-0.5, 0.5)), 8 + 3 * warn_n)
		_dust(wp, 10)
		if cv.level.player.global_position.distance_to(wp) < 14.0:
			cv.level.player.shake(0.1 + 0.05 * float(warn_n))
		warn_n += 1
	var k := exp(-6.0 * fmod(t, 0.42)) if t < 1.7 else 0.0
	fissure.position = fissure_pos + Vector3(0.0, 0.0, 0.035 * k * sin(t * 60.0))
	fissure_light.light_energy = 0.7 + 1.1 * k

func fissure_done() -> bool:
	if not wave_started or spiders_out < SPIDER_COUNT:
		return false
	for s in spiders:
		if is_instance_valid(s) and (s as Enemy).state != Enemy.S.DEAD:
			return false
	return true

## i due mutanti dei container (fase 6): ciascuna anta parte quando l'eroe e' vicino, oppure dopo 18 s comunque
func start_containers() -> void:
	containers_started = true
	_clock = 0.0

func containers_done() -> bool:
	if not containers_started:
		return false
	for d in doors:
		if int(d["state"]) < 3:
			return false
		for key in ["mutant", "mutant2"]:
			var m = d.get(key)
			if m != null and is_instance_valid(m) and (m as Enemy).state != Enemy.S.DEAD:
				return false
		if not d.has("mutant2"):
			return false
	return true

func _mutants_alive() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and (e.kind == "mutant" or e.kind == "exmember") and e.state != Enemy.S.DEAD:
			n += 1
	return n

var _dbg_fiss := -1.0
var _dbg_cont := -1.0
var _dbg_mut := -1.0
var _dbg_clock := 0.0
func _ready() -> void:
	for a in LaunchArgs.get_user():      # prove: --gtfiss=S e --gtcont=S avviano la fessura / i container S secondi dopo l'avvio del programma
		if String(a).begins_with("--gtfiss="):
			_dbg_fiss = float(String(a).substr(9))
		if String(a).begins_with("--gtcont="):
			_dbg_cont = float(String(a).substr(9))
		if String(a).begins_with("--gtmut="):      # prova fps: tre mutanti che inseguono davanti all'eroe
			_dbg_mut = float(String(a).substr(8))
		if String(a).begins_with("--evshot="):      # prova AH: porta l'eroe nel punto giusto, avvia l'evento e fotografa ogni 0,4 s (vedi _ev_step)
			_ev_mode = String(a).substr(9)
		if String(a).begins_with("--shotdir="):
			_ev_dir = String(a).substr(10)

func _process(delta: float) -> void:
	if cv == null or cv.level == null or cv.level.player == null:
		return
	var pl: Node3D = cv.level.player
	_dbg_clock += delta      # secondi dall'inizio del gioco vero (la costruzione del livello non conta)
	if _ev_mode != "":
		_ev_step(delta, pl)
	var now := _dbg_clock
	if _dbg_fiss >= 0.0 and now >= _dbg_fiss:
		_dbg_fiss = -1.0
		start_fissure()
	if _dbg_mut >= 0.0 and now >= _dbg_mut:
		_dbg_mut = -1.0
		var fw := -pl.global_transform.basis.z
		fw.y = 0.0
		fw = fw.normalized()
		for i in 3:
			var e := cv._spawn("mutant", cv.to_local(pl.global_position + fw * (5.0 + 1.5 * float(i)) + Vector3((float(i) - 1.0) * 1.4, 0.0, 0.0)), true)
			e.state = Enemy.S.CHASE
	if _dbg_cont >= 0.0 and now >= _dbg_cont:
		_dbg_cont = -1.0
		start_containers()
	if wave_started and spiders_out < SPIDER_COUNT:
		_fissure_warn()
		wave_t += delta
		if wave_t >= float(spiders_out) * SPIDER_GAP:
			_spider_out()
	if containers_started:
		_clock += delta
		var k := 0
		for d in doors:
			var near: bool = pl.global_position.distance_to(to_global(d["trig"])) < 9.0
			_door_step(d, delta, near or _clock > 18.0 + 6.0 * float(k))
			k += 1

func _spider_out() -> void:
	var idx := spiders_out
	spiders_out += 1
	var zoff := (float(idx) - 1.5) * 0.28
	var from_l := fissure_pos + Vector3(-0.15, 0.0, zoff - 0.05)
	var to_l := fissure_pos + Vector3(-2.3 - 0.35 * float(idx % 2), 0.0, zoff * 3.0)
	var e := cv._spawn("spider", from_l, false)
	spiders.append(e)
	e.begin_emerge(cv.to_global(from_l), cv.to_global(to_l), 1.5, Vector2(0.0, 1.0))
	Sfx.play("skitter", -8.0, 0.9 + 0.12 * float(idx))
	if idx == 0:
		Sfx.play("scratch", -6.0, 0.8)
	_dust(cv.to_global(from_l + Vector3(-0.2, 0.5, 0.0)), 8)

func _dust(p: Vector3, n: int) -> void:
	var c := CPUParticles3D.new()
	c.amount = n
	c.one_shot = true
	c.explosiveness = 0.9
	c.lifetime = 1.4
	c.direction = Vector3(-1, 0.3, 0)
	c.spread = 55.0
	c.initial_velocity_min = 0.5
	c.initial_velocity_max = 1.8
	c.gravity = Vector3(0, -1.2, 0)
	var m := SphereMesh.new()
	m.radius = 0.05
	m.height = 0.1
	m.radial_segments = 5
	m.rings = 3
	c.mesh = m
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.32, 0.28, 0.24, 0.6)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	c.material_override = mt
	cv.level.add_child(c)
	c.global_position = p
	c.emitting = true
	get_tree().create_timer(2.0).timeout.connect(c.queue_free)

## macchina a stati dell'anta: 0 chiusa, 1 colpi da dentro, 2 aperta di colpo (mutante in uscita), 3 finito
func _door_step(d: Dictionary, delta: float, go: bool) -> void:
	var pivot: Node3D = d["pivot"]
	match int(d["state"]):
		0:
			if go and _mutants_alive() < 3:
				d["state"] = 1
				d["t"] = 0.0
				Enemy.announce_incoming(get_tree(), "mutant", pivot.global_position + Vector3(0, 1.0, 0), 2.4, 1)
		1:
			d["t"] = float(d["t"]) + delta
			var t: float = d["t"]
			# tre colpi dall'interno: l'anta sussulta, lamiera che risuona, un ringhio
			var hn: int = d["hit_n"]
			if hn < 3 and t > 0.5 + 0.55 * float(hn):
				d["hit_n"] = hn + 1
				var inside := pivot.to_global(Vector3(0.6, 1.2, -0.4))
				Fx.sound(self, inside, "clang", -2.0 + 3.0 * float(hn), 0.7 + 0.08 * float(hn))
				Fx.sound(self, inside, "growl" if hn > 0 else "scratch", -3.0, 0.7)
				Fx.dust(self, pivot.to_global(Vector3(0.6, 2.25, 0.1)), 8 + 4 * hn)      # polvere che cade dall'architrave
				cv.level.player.shake(0.12 + 0.05 * float(hn))
			var kick := 0.0
			if hn > 0:
				kick = 2.5 * sin(t * 40.0) * exp(-4.0 * (t - (0.5 + 0.55 * float(hn - 1))))
			pivot.rotation_degrees.y = float(d["closed"]) + kick
			if t > 3.2:      # dopo il terzo colpo un secondo e mezzo di silenzio
				_door_burst(d)
		2:
			d["t"] = float(d["t"]) + delta
			var t2: float = d["t"]
			var u := minf(t2 / 0.32, 1.0)
			var ang: float = float(d["swing"]) * u
			if t2 > 0.32:      # rimbalzo sul fermo
				ang = float(d["swing"]) * (1.0 - 0.1 * sin(minf((t2 - 0.32) * 5.0, PI)))
			pivot.rotation_degrees.y = float(d["closed"]) + ang
			if t2 > 0.34 and not bool(d.get("slam", false)):
				d["slam"] = true
				Sfx.play("clang", 0.0, 0.55)
				Sfx.play("thud", -2.0, 0.8)
				cv.level.player.shake(0.7)
			if t2 > 1.6 and not d.has("mutant2"):
				_door_second(d)
			if t2 > 2.2:
				d["state"] = 3
				var abody := d["body"] as StaticBody3D      # A fine apertura l'anta (aperta di 95 gradi) torna solida: ruota con il pivot, ostacolo per eroe, Rex e Moschito
				abody.collision_layer = 1
				for ach in abody.get_children():
					if ach is CollisionShape3D:
						(ach as CollisionShape3D).disabled = false

## Dal container escono in due
func _door_second(d: Dictionary) -> void:
	Enemy.mut_variant = "cave3" if doors.find(d) == 0 else "cave2"
	var e := cv._spawn("mutant", d["from"], false)
	d["mutant2"] = e
	var side := Vector3(0.0, 0.0, 0.8)
	e.begin_emerge(cv.to_global(d["from"]), cv.to_global((d["to"] as Vector3) + side), 1.96, Vector2(0.28, 0.78))
	Sfx.play("growl", -3.0, 0.8)

func _door_burst(d: Dictionary) -> void:
	d["state"] = 2
	d["t"] = 0.0
	(d["body"] as StaticBody3D).collision_layer = 0
	for ch in (d["body"] as StaticBody3D).get_children():
		if ch is CollisionShape3D:
			(ch as CollisionShape3D).disabled = true
	Sfx.play("explosion", -14.0, 1.8)
	Sfx.play("screech", -3.0, 0.5)
	Enemy.mut_variant = "cave2" if doors.find(d) == 0 else "cave3"      # I due della grotta vestiti diversi (tuta da lavoro / giacca da spedizione)
	var e := cv._spawn("mutant", d["from"], false)
	d["mutant"] = e
	e.begin_emerge(cv.to_global(d["from"]), cv.to_global(d["to"]), 1.96, Vector2(0.28, 0.78))


# ------------------------------------------------------------------ prova AH: --evshot=fissura|container|container2|seduto|dormitori|propulsore|laboratorio
# Porta l'eroe nel punto giusto con la camera orientata, ATTENDE l'avvio vero dell'evento e scatta una foto ogni 0,4 s in --shotdir (ev_<modo>_NN.png), stampando EVSHOT con le posizioni.
var _ev_mode := ""
var _ev_dir := ""
var _ev_t := -1.0
var _ev_next := 0.0
var _ev_n := 0
var _ev_len := 20.0
var _ev_stage := 0

func _ev_look(pl: Node3D, from_g: Vector3, to_g: Vector3) -> void:
	var dv := to_g - (from_g + Vector3(0.0, 1.6, 0.0))
	(pl as Object).call("teleport", from_g, atan2(-dv.x, -dv.z), atan2(dv.y, Vector2(dv.x, dv.z).length()))

func _ev_step(delta: float, pl: Node3D) -> void:
	if _ev_t < 0.0:
		if _dbg_clock < 4.0:
			return
		if _ev_mode == "fissura":
			_ev_look(pl, to_global(Vector3(fissure_pos.x - 5.4, 0.1, fissure_pos.z)), to_global(fissure_pos + Vector3(0.0, 1.1, 0.0)))
			_ev_len = 24.0
			start_fissure()
		elif _ev_mode == "parete":      # rassegna della parete est della grotta (dove mettere la fessura): una foto ogni 1,2 s, l'eroe avanza di 3 m in z
			_ev_look(pl, to_global(Vector3(1.0, 0.1, 15.0)), to_global(Vector3(5.9, 1.2, 15.0)))
			_ev_len = 14.0
		elif _ev_mode == "container":
			_ev_look(pl, to_global(Vector3(0.4, 0.1, -2.4)), to_global(Vector3(-2.6, 1.2, -2.4)))
			_ev_len = 14.0
			if not containers_started:
				start_containers()
		elif _ev_mode == "container2":
			_ev_look(pl, to_global(Vector3(-0.4, 0.1, -0.6)), to_global(Vector3(2.6, 1.2, -0.6)))
			_ev_len = 14.0
			if not containers_started:
				start_containers()
		elif _ev_mode == "seduto":
			if cv.mutants == null or cv.mutants.seat.is_empty() or cv.mutants.seat["e"] == null:
				return
			var vr: Node3D = cv.vent_root
			_ev_look(pl, vr.to_global(Vector3(cv.vent_gx - 2.6, 0.2, cv.vent_lz + 3.5)), vr.to_global(cv.mutants.seat["pos"] + Vector3(0.0, 1.0, 0.0)))
			_ev_len = 22.0
		else:
			if cv.mutants == null or cv.mutants.zones.is_empty():
				return
			var zz: Dictionary = {}
			for z in cv.mutants.zones:
				if String(z["name"]) == _ev_mode:
					zz = z
			if zz.is_empty():
				print("EVSHOT modo ignoto ", _ev_mode)
				get_tree().quit()
				return
			var fr: Node3D = zz["frame"]
			var pts: Array = zz["pts"]
			var ctr := Vector3.ZERO
			for q in pts:
				ctr += q
			ctr /= float(pts.size())
			var back := Vector3(-3.4, 0.0, 0.0)
			if String(zz["tag"]) == "reactor":
				back = Vector3(-6.0, 0.0, 3.6)
			elif String(zz["tag"]) == "lab":
				back = Vector3(0.0, 0.0, -4.5)
			_ev_look(pl, fr.to_global(pts[0] + back + Vector3(0, 0.15, 0)), fr.to_global(ctr + Vector3(0, 1.0, 0)))
			cv.mutants._spawn_zone(zz, pl)
			_ev_len = 9.0
		if _ev_mode != "fissura":
			GameState.torch_on = true      # le stanze buie: senza torcia le foto sono nere
		_ev_t = 0.0
		print("EVSHOT inizio ", _ev_mode, " clock ", _dbg_clock)
		return
	_ev_t += delta
	if _ev_mode == "seduto" and _ev_stage == 0 and _ev_t > 1.6:
		_ev_stage = 1      # sale a meta' scala: da li' il mutante seduto e' in vista oltre il bordo del soppalco
		var vr2: Node3D = cv.vent_root
		_ev_look(pl, vr2.to_global(Vector3(cv.vent_gx - 2.2, 2.55, cv.vent_lz + 7.4)), vr2.to_global(cv.mutants.seat["pos"] + Vector3(0.0, 1.0, 0.0)))
	if _ev_mode == "parete" and int(_ev_t / 1.2) != _ev_stage:
		_ev_stage = int(_ev_t / 1.2)
		var pz := 15.0 - 3.0 * float(_ev_stage)
		_ev_look(pl, to_global(Vector3(1.0, 0.1, pz)), to_global(Vector3(5.9, 1.2, pz)))
	if _ev_t >= _ev_next:
		_ev_next += 0.4
		var d := _ev_dir if _ev_dir != "" else "user://"
		var fn := "%s/ev_%s_%02d.png" % [d, _ev_mode, _ev_n]
		_ev_n += 1
		get_viewport().get_texture().get_image().save_png(fn)
		print("EVSHOT t=%.1f foto %s %s" % [_ev_t, fn.get_file(), _ev_report()])
	if _ev_t > _ev_len:
		print("EVSHOT fine")
		get_tree().quit()

func _ev_report() -> String:
	var out := ""
	match _ev_mode:
		"fissura":
			out = "usciti=%d ragni=[" % spiders_out
			for s in spiders:
				if is_instance_valid(s):
					out += "%s st%d; " % [str((s as Node3D).global_position - global_position), (s as Enemy).state]
			out += "]"
		"container", "container2":
			for d in doors:
				out += "%s stato=%d " % [d["name"], int(d["state"])]
				var m = d["mutant"]
				if m != null and is_instance_valid(m):
					out += "mut=%s st%d; " % [str(to_local((m as Node3D).global_position)), (m as Enemy).state]
		"seduto":
			var sm: Dictionary = cv.mutants.seat
			var se = sm["e"]
			if se != null and is_instance_valid(se):
				out = "seat_stato=%d seduto=%s loc=%s st%d" % [int(sm["state"]), str((se as Enemy).seated), str(cv.vent_root.to_local((se as Node3D).global_position)), (se as Enemy).state]
		_:
			for z in cv.mutants.zones:
				if String(z["name"]) == _ev_mode:
					for e in z["enemies"]:
						if is_instance_valid(e):
							out += _ev_check(e as Enemy) + "; "
	return out

## controllo di un nemico: quota del pavimento sotto i piedi e se il centro del corpo e' dentro un solido
func _ev_check(e: Enemy) -> String:
	var sp := e.get_world_3d().direct_space_state
	var gp := e.global_position
	var rq := PhysicsRayQueryParameters3D.create(gp + Vector3(0, 1.0, 0), gp + Vector3(0, -3.0, 0), 1)
	var hit := sp.intersect_ray(rq)
	var floor_s := "NESSUN PAVIMENTO"
	if not hit.is_empty():
		floor_s = "pavimento a %.2f m sotto i piedi" % (gp.y - (hit["position"] as Vector3).y)
	var pq := PhysicsPointQueryParameters3D.new()
	pq.position = gp + Vector3(0, 0.9, 0)
	pq.collision_mask = 1
	var inside := not sp.intersect_point(pq, 2).is_empty()
	return "%s var=%s %s %s st%d" % [str(gp), e.mut_variant_name, floor_s, "DENTRO UN SOLIDO" if inside else "libero", e.state]
