extends Node
## Agguati in tre tempi su tutte le griglie e i tombini: prima salta la griglia, poi i ragni.
## Tombini (corridoio del data center e atrio), aeratore basso del corridoio amministrativo e prese aperte della galleria dei binari partono
## coperti. Avviso (1,6 s: colpi da sotto o da dietro, la griglia sussulta, polvere), pausa (1,3 s, silenzio), uscita: la griglia salta via, poi i ragni.
## La fessura e i container sono in grotto_events.gd. Nel selftest e' spento (auto = false): lo arma selftest_fq.

const Fx := preload("res://scripts/world/ambush_fx.gd")
const WARN := 1.6
const PAUSE := 1.3
const SPIDER_GAP := 0.35

var cv: Convoy
var list: Array = []      # dizionari, vedi _add
var auto := true
var armed := false
var _wait := 1.0

static func build(convoy: Convoy) -> Node:
	var m: Node = load("res://scripts/level/ambushes.gd").new()
	m.name = "Agguati"
	m.set("cv", convoy)
	if LaunchArgs.get_user().has("--selftest"):
		m.set("auto", false)
	convoy.add_child(m)
	return m

func arm() -> void:
	if armed:
		return
	armed = true
	if cv.manhole_wave == 0:      # subito: le ondate del tombino aspettano il coperchio
		cv.manhole_wave = -1
	_manholes()
	_admin_vent()
	_gallery_vents()

## cover = la griglia da far saltare; home = dov'e' montata, rest = dove finisce; out = direzione d'uscita dei ragni
func _add(nm: String, parent: Node3D, cover: Node3D, rest: Transform3D, mouth: Vector3, land: Vector3, radius: float, count: int) -> Dictionary:
	var a := {"name": nm, "cover": cover, "home": cover.transform, "rest": rest, "mouth": mouth, "land": land, "radius": radius, "count": count,
		"stage": 0, "t": 0.0, "hits": 0, "spiders": [], "dir": parent}
	list.append(a)
	return a

func _manholes() -> void:
	var k := 0
	for n in cv.find_children("*", "Node3D", true, false):
		if not (n is Manhole):
			continue
		var mh := n as Manhole
		var lid := mh.find_child("ManholeLid", true, false) as Node3D
		if lid == null:
			continue
		var rest := lid.transform
		if mh.closed:
			rest = Transform3D(Basis.from_euler(mh.lid_tilt), Vector3(0.95, 0.075, 0.35))
		else:      # aperto: il coperchio torna sul foro finche' non salta
			lid.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.065, 0.0))
		var main := mh == cv.manhole
		var p := mh.global_position
		var a := _add("tombino_dc" if main else "tombino_%d" % k, mh, lid, rest, p + Vector3(0, -0.15, 0), p + Vector3(0, 0.05, 0), 8.0 if main else 5.0, 0 if main else 2)
		a["manhole"] = mh
		a["main"] = main
		k += 1

## griglia a lamelle (piano XY, fronte +z)
func _plate(w: float, h: float) -> Node3D:
	var n := Node3D.new()
	var pb := PB.new()
	for sx in [-1.0, 1.0]:
		pb.rbox(Vector3(sx * (w / 2.0 - 0.025), 0, 0), Vector3(0.05, h, 0.035), 0.006, "steel")
	for sy in [-1.0, 1.0]:
		pb.rbox(Vector3(0, sy * (h / 2.0 - 0.025), 0), Vector3(w, 0.05, 0.035), 0.006, "steel")
	var k := int((h - 0.1) / 0.09)
	for i in k:
		pb.rbox(Vector3(0, -h / 2.0 + 0.1 + i * 0.09, 0), Vector3(w - 0.08, 0.04, 0.012), 0.003, "steel", Vector3(0.5, 0, 0))
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			pb.rbox(Vector3(sx * (w / 2.0 - 0.025), sy * (h / 2.0 - 0.025), 0.022), Vector3(0.02, 0.02, 0.012), 0.004, "dark")
	n.add_child(pb.build("Griglia"))
	return n

func _admin_vent() -> void:
	var v := cv.find_child("AeratoreParete", true, false) as Node3D
	if v == null or cv.vent_spiders:
		return
	var old := v.get_node_or_null("BocchettaAperta") as Node3D
	if old != null:
		old.visible = false
	var pb := PB.new()
	pb.rbox(Vector3(0, 0.45, 0.03), Vector3(0.82, 0.64, 0.05), 0.008, "dark")
	for sx in [-0.42, 0.42]:
		pb.rbox(Vector3(sx, 0.45, 0.06), Vector3(0.07, 0.74, 0.04), 0.006, "steel")
	for sy in [0.08, 0.82]:
		pb.rbox(Vector3(0, sy, 0.06), Vector3(0.91, 0.07, 0.04), 0.006, "steel")
	v.add_child(pb.build("BocchettaCornice"))
	var cover := _plate(0.8, 0.66)
	cover.name = "GrigliaAgguato"
	cover.position = Vector3(0, 0.45, 0.09)
	v.add_child(cover)
	var rest := Transform3D(Basis.from_euler(Vector3(-0.35, 0.5, 0.15)), Vector3(-0.85, 0.4, 0.3))
	var fw := v.global_transform.basis.z.normalized()
	var a := _add("aeratore_basso", v, cover, rest, v.to_global(Vector3(0, 0.3, 0.1)), v.global_position + fw * 1.1 + Vector3(0, 0.05, 0), 5.0, 3)
	a["admin"] = true
	cv.vent_spiders = true      # l'uscita la regola l'agguato, non piu' la vicinanza secca
	cv.vent_ann = true

func _gallery_vents() -> void:
	if cv.vent_root == null:
		return
	for i in cv.vent_items.size():
		var it: Array = cv.vent_items[i]
		if String(it[0]) != "open":
			continue
		var frame := cv.vent_root.find_child("GrigliaStaccata%d" % i, true, false) as Node3D
		if frame == null:
			continue
		var par := frame.get_parent() as Node3D
		var vp: Vector3 = it[3]
		var side: float = it[4]
		var cover := _plate(0.95, 0.72)
		cover.name = "GrigliaAgguato%d" % i
		par.add_child(cover)
		cover.position = vp + Vector3(0, 0, -side * 0.09)
		cover.rotation.y = PI if side > 0.0 else 0.0
		var rest := Transform3D(Basis(Vector3.UP, 0.5 * float(i)) * Basis(Vector3.RIGHT, -PI / 2.0), Vector3(frame.position.x, 0.04, frame.position.z))
		var inward := Vector3(0, 0, -side)
		var a := _add("presa_%d" % i, par, cover, rest, par.to_global(vp + inward * 0.05 + Vector3(0, -0.2, 0)), par.to_global(Vector3(vp.x, 0.05, vp.z) + inward * 1.0), 4.5, 2)
		a["loose"] = frame
		a["gallery"] = true
		frame.visible = false

func find(nm: String) -> Dictionary:
	for a in list:
		if a["name"] == nm:
			return a
	return {}

func trigger(a: Dictionary) -> void:
	if int(a["stage"]) != 0:
		return
	a["stage"] = 1
	a["t"] = 0.0
	Enemy.announce_incoming(get_tree(), "spider", a["mouth"], WARN + PAUSE, maxi(int(a["count"]), 2))

func _process(delta: float) -> void:
	if cv == null or cv.level == null or cv.level.player == null:
		return
	if not armed:
		if not auto:
			return
		_wait -= delta
		if _wait <= 0.0:
			arm()
		return
	var pl: Node3D = cv.level.player
	for a in list:
		var main: bool = a.get("main", false)
		if main:      # le ondate del convoglio aspettano che il coperchio salti
			if int(a["stage"]) < 3:
				if cv.manhole_wave == 0:
					cv.manhole_wave = -1
				elif cv.manhole_wave >= 1:      # gia' aperto (partita ripresa o regia): coperchio via
					_open(a)
		if a.get("gallery", false) and cv.vent_spiders_out and int(a["stage"]) == 0:
			trigger(a)
			a["count"] = 0      # i ragni li fa uscire la console dell'areazione
		var stage := int(a["stage"])
		if stage == 0:
			var m: Vector3 = a["mouth"]
			var d := Vector2(pl.global_position.x - m.x, pl.global_position.z - m.z).length()
			if d < float(a["radius"]) and absf(pl.global_position.y - (a["land"] as Vector3).y) < 1.8 and _sees(pl, a["land"]):
				trigger(a)
			continue
		if stage >= 4:
			continue
		a["t"] = float(a["t"]) + delta
		var t: float = a["t"]
		var cover: Node3D = a["cover"]
		if not is_instance_valid(cover):
			continue
		var par: Node3D = a["dir"]
		if stage == 1:      # avviso: tre serie di colpi
			var hits := int(a["hits"])
			if hits < 3 and t >= 0.5 * float(hits):
				a["hits"] = hits + 1
				Fx.sound(par, a["mouth"], "clang", -8.0 + 3.0 * float(hits), 1.5)
				Fx.sound(par, a["mouth"], "skitter", -6.0, 0.9 + 0.1 * float(hits))
				Fx.dust(par, (a["home"] as Transform3D).origin * 0.0 + cover.global_position, 6)
			var k := exp(-7.0 * fmod(t, 0.5)) if t < 1.5 else 0.0
			var hm: Transform3D = a["home"]
			cover.transform = Transform3D(hm.basis * Basis(Vector3.RIGHT, 0.09 * k * sin(t * 55.0)), hm.origin + Vector3(0, 0.025 * k * absf(sin(t * 47.0)), 0))
			if t >= WARN:
				cover.transform = hm
				a["stage"] = 2
				a["t"] = 0.0
		elif stage == 2:      # pausa: niente si muove
			if t >= PAUSE:
				a["stage"] = 3
				a["t"] = 0.0
				_blow(a)
		elif stage == 3:      # volo della griglia, poi i ragni
			var u := clampf(t / 0.55, 0.0, 1.0)
			var from: Transform3D = a["home"]
			var to: Transform3D = a["rest"]
			var bs := from.basis.orthonormalized().slerp(to.basis.orthonormalized(), u) * Basis(Vector3.RIGHT, sin(u * PI) * 1.6)
			cover.transform = Transform3D(bs, from.origin.lerp(to.origin, u) + Vector3(0, sin(u * PI) * 0.7, 0))
			if u >= 1.0:
				if not a.get("landed", false):
					a["landed"] = true
					cover.transform = to
					Fx.sound(par, cover.global_position, "clang", -2.0, 0.8)
					if a.has("loose"):
						cover.visible = false
						(a["loose"] as Node3D).visible = true
				var sp: Array = a["spiders"]
				if sp.size() < int(a["count"]):
					if t >= 0.6 + SPIDER_GAP * float(sp.size()):
						_spider(a, pl)
				else:
					a["stage"] = 4

func _sees(pl: Node3D, at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3(0, 1.4, 0), at + Vector3(0, 0.7, 0), 1)
	q.exclude = [(pl as CollisionObject3D).get_rid()]
	var h := cv.get_world_3d().direct_space_state.intersect_ray(q)
	return h.is_empty() or (h["position"] as Vector3).distance_to(at + Vector3(0, 0.7, 0)) < 0.5

## buco nero sotto il coperchio saltato (il pavimento sotto i tombini chiusi non e' forato)
func _hole(a: Dictionary) -> void:
	if not a.has("manhole") or not (a["manhole"] as Manhole).closed:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.43
	cm.bottom_radius = 0.43
	cm.height = 0.004
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.004, 0.004, 0.005)
	mi.material_override = m
	mi.position = Vector3(0, 0.03, 0)
	mi.name = "Foro"
	(a["manhole"] as Manhole).add_child(mi)

func _blow(a: Dictionary) -> void:
	var par: Node3D = a["dir"]
	Fx.sound(par, a["mouth"], "explosion", -12.0, 1.7)
	Fx.sound(par, a["mouth"], "clang", 0.0, 0.6)
	Fx.dust(par, (a["cover"] as Node3D).global_position, 20)
	_hole(a)
	var pl: Node3D = cv.level.player
	if pl.has_method("shake") and pl.global_position.distance_to(a["mouth"]) < 12.0:
		pl.shake(0.4)
	if a.get("main", false) and cv.manhole_wave <= 0:
		cv.manhole_wave = 1
		cv.manhole_t = 0.0
	if a.get("admin", false):
		GameState.say("MSG_VENT_SPIDERS")

## subito aperto, senza scena
func _open(a: Dictionary) -> void:
	a["stage"] = 4
	(a["cover"] as Node3D).transform = a["rest"]
	_hole(a)

func _spider(a: Dictionary, pl: Node3D) -> void:
	var sp: Array = a["spiders"]
	if sp.size() >= 1 and cv._live() >= 7:      # non si ammucchiano oltre il tetto
		a["count"] = sp.size()
		return
	var from: Vector3 = a["mouth"]
	var to: Vector3 = a["land"]
	var to_pl := pl.global_position - to
	to_pl.y = 0.0
	if a.has("manhole"):
		to += to_pl.normalized() * 0.8
	to += Vector3(to_pl.z, 0, -to_pl.x).normalized() * 0.3 * (float(sp.size()) - 0.5)
	var e := cv._spawn("spider", cv.to_local(from), false)
	e.begin_emerge(from, to, 0.8, Vector2(0.0, 1.0))
	Fx.sound(a["dir"], from, "screech" if sp.is_empty() else "skitter", -5.0, 1.3)
	sp.append(e)
