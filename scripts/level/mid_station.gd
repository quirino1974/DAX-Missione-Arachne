class_name MidStation
extends RefCounted
## Stazione intermedia della galleria dell'energia, con corridoio verso la MENSA e gli ALLOGGI e la chiave del reattore.
## Costruita nel frame `o` del convoglio, a meta' della galleria di 62 m, sul lato +z. Usa gli stessi costruttori del convoglio (`cv`) e modelli propri
## (tools/blender/dorm.py, furniture.py): letti a castello, armadietti, tavoli da mensa, cucina industriale, banco self-service, frigoriferi, divani.
## Geografia: galleria A..B lungo x, stazione 24 x 6 m accanto ai binari (z da tz+1.9), porta nella parete di fondo a mid+8, corridoio di 2,4 m verso +z,
## mensa a ovest del corridoio e alloggi a est. Nessun tratto e' piu' vicino di 5 m alla stazione dell'energia (che parte a hx0 = tx0+62).

const STATION_L := 24.0
const STATION_D := 6.0
const H := 3.6

static func gap(tx0: float) -> Vector2:
	var mid := tx0 + 31.0
	return Vector2(mid - STATION_L / 2.0, mid + STATION_L / 2.0)

static func _wall_x(cv: Convoy, o: Node3D, x: float, z0: float, z1: float, doors: Array, h: float, wm: Material, seed_: int) -> void:
	# parete lungo z a quota x, da z0 a z1, con porte larghe 1,5 m e alte 2,4 m (centri in `doors`)
	var om := MB.new(seed_)
	var ds := doors.duplicate()
	ds.sort()
	var cur := z0
	for d in ds:
		var a := float(d) - 0.75
		if a > cur:
			cv.trim.wall_z(o, cur, a, x, h, 0.0, true, false)
			om.box(Transform3D(Basis.IDENTITY, Vector3(x, h / 2.0, (cur + a) / 2.0)), Vector3(0.2, h, a - cur))
			cv._lab_solid(o, Vector3(x, h / 2.0, (cur + a) / 2.0), Vector3(0.2, h, a - cur))
		om.box(Transform3D(Basis.IDENTITY, Vector3(x, 2.4 + (h - 2.4) / 2.0, float(d))), Vector3(0.2, h - 2.4, 1.5))
		cv._lab_solid(o, Vector3(x, 2.4 + (h - 2.4) / 2.0, float(d)), Vector3(0.2, h - 2.4, 1.5))
		cur = float(d) + 0.75
	cv.trim.wall_z(o, z0, z1, x, h, 0.0, false, true)
	if z1 > cur:
		cv.trim.wall_z(o, cur, z1, x, h, 0.0, true, false)
		om.box(Transform3D(Basis.IDENTITY, Vector3(x, h / 2.0, (cur + z1) / 2.0)), Vector3(0.2, h, z1 - cur))
		cv._lab_solid(o, Vector3(x, h / 2.0, (cur + z1) / 2.0), Vector3(0.2, h, z1 - cur))
	o.add_child(MB.instance(om.commit(wm), "ParetiMensaAlloggi"))

static func _light(o: Node3D, pos: Vector3, col: Color, e: float, r: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = e
	l.omni_range = r
	l.shadow_enabled = false
	l.position = pos
	o.add_child(l)

static func build(cv: Convoy, o: Node3D, tx0: float, hx0: float, tz: float, wall_m: Material, floor_m: Material) -> Node3D:
	var root := Node3D.new()
	root.name = "StazioneIntermedia"
	o.add_child(root)
	var mid := tx0 + 31.0
	var g := gap(tx0)
	var zb := tz + 1.9 + STATION_D          # parete di fondo della stazione
	# --- stazione: guscio con parete di fondo che ha la porta del corridoio
	cv._lab_shell(root, Vector3(mid, 0, tz + 1.9 + STATION_D / 2.0), Vector3(STATION_L, H, STATION_D), wall_m, floor_m, 201, 4 | 8)
	cv._wall_with_doors(root, g.x, g.y, zb, 1.0, H, [mid + 8.0], wall_m, 202)
	var pb := PB.new()
	pb.box(Vector3(mid, 0.012, tz + 2.2), Vector3(STATION_L, 0.02, 0.14), "yellow")                     # linea gialla del bordo banchina
	for k in 60:
		pb.box(Vector3(g.x + 0.2 + float(k) * 0.4, 0.014, tz + 2.45), Vector3(0.2, 0.012, 0.2), "dark")     # fascia tattile
	pb.box(Vector3(mid, 0.1, zb - 0.04), Vector3(STATION_L, 0.2, 0.06), "dark")                          # battiscopa
	# orologio, tabellone, pannelli, semafori
	cv._prop(root, "wall_clock", Vector3(mid - 3.0, 3.2, zb - 0.02), PI)      # orologio: modello proprio
	cv._prop(root, "departure_board", Vector3(mid + 2.5, 3.2, zb - 0.07), PI)      # tabellone: modello proprio
	for sx in [-1.0, 1.0]:                                                                                   # semafori ai due capi dei binari, lato banchina
		var px: float = mid + float(sx) * 11.0
		cv._prop(root, "signal_post", Vector3(px, 0.0, tz + 1.55), 0.0)      # semaforo: modello proprio (tools/blender/signal_post.py)
		_light(root, Vector3(px, 2.68, tz + 1.3), Color(1.0, 0.15, 0.1), 0.6, 3.0)
	root.add_child(pb.build("StazioneArredi"))
	for k in 6:
		cv._room_neon(root, Vector3(g.x + 3.0 + float(k) * 3.6, 3.4, tz + 4.6), true, 1.4, 1.2)
	_light(root, Vector3(mid, 2.6, tz + 4.5), Color(0.8, 0.9, 1.0), 0.8, 12.0)
	# scritte: nome della stazione, piattaforma, direzioni, graffiti, avvisi
	cv._label(root, "ЗОГРЕД-2", Vector3(mid - 8.0, 2.9, zb - 0.04), PI, 0.34, Color(0.95, 0.9, 0.7, 0.95), true)
	cv._label(root, "ZOGRED-2 STATION", Vector3(mid - 8.0, 2.5, zb - 0.04), PI, 0.12, Color(0.95, 0.9, 0.7, 0.95))
	if not GSigns.old_mode():      # Cartello Blender "DORMITORIES - MESS HALL" (indizio)
		var dsn := GSigns.make("sign_dir_dorm")
		dsn.position = Vector3(mid + 10.4, 2.05, zb - 0.04)      # A destra (+x) della porta del corridoio (mid+8): da qui la freccia a destra (x, guardando la parete) riporta alla porta
		dsn.rotation.y = PI
		root.add_child(dsn)
	cv._label(root, "PLATFORM 1  /  ПЛАТФОРМА 1", Vector3(mid + 5.0, 3.35, zb - 0.04), PI, 0.07, Color(0.9, 0.85, 0.2, 0.95))
	cv._label(root, "<- LABS        REACTOR ->", Vector3(mid + 2.5, 2.8, zb - 0.2), PI, 0.07, Color(0.3, 1.0, 0.5, 0.95))
	cv._label(root, "NEXT TRAIN: CANCELLED", Vector3(mid + 2.5, 2.7, zb - 0.2), PI, 0.05, Color(0.3, 1.0, 0.5, 0.95))
	cv._label(root, "CANTEEN / СТОЛОВАЯ  ->  DORMITORIES / ОБЩЕЖИТИЕ", Vector3(mid + 8.0, 2.65, zb - 0.04), PI, 0.06, Color(0.9, 0.9, 0.85, 0.95))
	cv._spray_label(root, "НЕ ХОДИ ТУДА", Vector3(mid - 3.0, 1.2, zb - 0.04), PI, 0.2, Color(0.6, 0.06, 0.04))
	cv._spray_label(root, "SAFETY FIRST", Vector3(mid + 12.0 - 0.05, 1.4, tz + 4.9), -PI / 2.0, 0.12, Color(0.8, 0.7, 0.1))
	# panche della sala d'attesa, armadi elettrici, cestino
	for k in 3:
		var bp := cv._prop(root, "mess_table", Vector3(g.x + 3.0 + float(k) * 4.0, 0.0, zb - 1.0), 0.0)
		bp.scale = Vector3(0.7, 0.8, 0.5)
		cv._lab_solid(root, Vector3(g.x + 3.0 + float(k) * 4.0, 0.4, zb - 1.0), Vector3(1.8, 0.8, 0.5))
	cv._prop(root, "locker2", Vector3(mid + 6.0, 0.0, zb - 0.4), PI)
	cv._lab_solid(root, Vector3(mid + 6.0, 0.9, zb - 0.4), Vector3(0.8, 1.8, 0.45))
	cv._label(root, "ЩИТ 3 - 380V", Vector3(mid + 6.0, 1.5, zb - 0.04), PI, 0.05, Color(0.9, 0.7, 0.1, 0.95))
	cv._label(root, "ELECTRICAL PANEL 3", Vector3(mid + 6.0, 1.4, zb - 0.04), PI, 0.04, Color(0.9, 0.9, 0.9, 0.9))
	# registro di turno (indizio sulla chiave del reattore)
	var lg := Interactable.new()
	lg.prompt = "LBL_NOTE"
	lg.reach = 2.2
	lg.position = Vector3(mid - 6.0, 1.0, zb - 0.8)
	lg.callback = func():
		GameState.say("MSG_STATION_LOG")
		Objectives.lead("reactorkey")
	root.add_child(lg)
	# segreto 6: sotto il registro di turno, un sigillo di ottone dimenticato
	var lg2 := Interactable.new()
	lg2.prompt = "LBL_SEAL6"
	lg2.reach = 2.0
	lg2.position = Vector3(mid - 5.5, 0.9, zb - 0.8)
	lg2.callback = func():
		if Secrets.seals.has(6):
			return
		GameState.say("MSG_SEAL6_FOUND")
		Secrets.claim_seal(6)
	root.add_child(lg2)
	Secrets.register_spot("seal6", lg2)
	var logb := PB.new()
	logb.box(Vector3(mid - 6.0, 0.78, zb - 0.8), Vector3(0.3, 0.02, 0.22), "paper")
	root.add_child(logb.build("RegistroTurno"))
	# manifesti sulla parete di fondo della stazione: alternati, lontani da cartelli, quadro elettrico e registro di turno
	cv._poster(root, "poster_partito_01", Vector3(mid - 0.3, 1.75, zb - 0.1), PI, 1.3, 0.03, "tape", 0.85)
	cv._poster(root, "poster_lenin_01", Vector3(mid - 9.5, 1.75, zb - 0.1), PI, 1.3, -0.04, "tape", 0.85)
	cv._poster(root, "poster_falcemartello_01", Vector3(mid + 10.8, 1.75, zb - 0.1), PI, 1.3, 0.05, "tape", 0.85)
	# --- corridoio verso mensa e alloggi
	var cxm := mid + 8.0
	var cz0 := zb + 0.1
	var cz1 := zb + 14.0
	cv._lab_shell(root, Vector3(cxm, 0, (cz0 + cz1) / 2.0), Vector3(2.4, 3.2, cz1 - cz0), wall_m, floor_m, 203, 1 | 2 | 4)
	var door_z := zb + 6.0
	_wall_x(cv, root, cxm - 1.3, cz0, cz1, [door_z], 3.2, wall_m, 204)
	_wall_x(cv, root, cxm + 1.3, cz0, cz1, [door_z], 3.2, wall_m, 205)
	cv._lab_solid(root, Vector3(cxm, 1.6, cz1 + 0.1), Vector3(2.6, 3.2, 0.2))
	cv.room_pts["vetri_mensa"] = [root, Vector3(cxm, 0.15, cz0 + 6.5)]
	cv._glass_door(root, Vector3(cxm, 0.0, cz0 + 1.2), PI / 2.0, 1.0, 1.0, "")      # porta a vetri all'ingresso del corridoio mensa-alloggi
	for k in 3:
		cv._room_neon(root, Vector3(cxm, 3.0, cz0 + 2.0 + float(k) * 4.6), false, 1.2, 1.1)
	cv._label(root, "СТОЛОВАЯ", Vector3(cxm - 1.19, 2.7, door_z), PI / 2.0, 0.14, Color(0.95, 0.9, 0.7, 0.95), true)
	cv._label(root, "CANTEEN", Vector3(cxm - 1.19, 2.5, door_z), PI / 2.0, 0.08, Color(0.95, 0.9, 0.7, 0.95))
	cv._label(root, "ОБЩЕЖИТИЕ", Vector3(cxm + 1.19, 2.7, door_z), -PI / 2.0, 0.14, Color(0.95, 0.9, 0.7, 0.95), true)
	cv._label(root, "DORMITORIES", Vector3(cxm + 1.19, 2.5, door_z), -PI / 2.0, 0.08, Color(0.95, 0.9, 0.7, 0.95))
	# --- mensa (ovest del corridoio): 14 x 9
	var mz := door_z
	var mx := cxm - 1.3 - 7.0 + 0.1
	cv._lab_shell(root, Vector3(mx, 0, mz), Vector3(14.0, 3.2, 9.0), wall_m, floor_m, 206, 2)
	var rows := [mz - 3.6, mz - 1.6, mz + 0.4]
	var cols := [mx - 3.2, mx + 1.2]
	var ti := 0
	for rz in rows:
		for cxx in cols:
			if rz == rows[2] and cxx == cols[0]:      #"ultimo pasto", tre corpi seduti sulla panca sud: solido solo il piano del tavolo (le panche restano libere per i corpi), niente scatola automatica del modello
				var tbl := (load("res://assets/models/props/mess_table.glb") as PackedScene).instantiate() as Node3D
				tbl.position = Vector3(cxx, 0.0, rz)
				root.add_child(tbl)
				cv._lab_solid(root, Vector3(cxx, 0.675, rz), Vector3(2.6, 0.25, 0.8))
			else:
				cv._prop(root, "mess_table", Vector3(cxx, 0.0, rz), 0.0)
				cv._lab_solid(root, Vector3(cxx, 0.4, rz), Vector3(2.6, 0.8, 1.6))
			ti += 1
	# sedie rovesciate e spostate, avanzi sui tavoli (nei modelli)
	var ch_pos := [Vector3(mx - 1.0, 0.18, mz - 2.7), Vector3(mx + 3.4, 0.18, mz - 0.5), Vector3(mx - 5.2, 0.18, mz + 1.6), Vector3(mx + 2.6, 0.18, mz + 3.1), Vector3(mx - 2.4, 0.18, mz - 0.8)]
	for i in ch_pos.size():
		var cp := cv._prop(root, "chair_m", ch_pos[i] as Vector3, 0.9 * float(i))
		cp.rotation.x = PI / 2.0 if i % 2 == 0 else 0.0
		cp.rotation.z = 0.4 * float(i)
		if i % 2 == 1:
			cp.position.y = 0.0
	# cucina e banco self-service lungo la parete nord, frigoriferi sulla parete ovest
	var nz := mz + 4.5
	cv._prop(root, "kitchen_line", Vector3(mx - 3.5, 0.0, nz - 0.45), PI)
	cv._prop(root, "kitchen_line", Vector3(mx - 0.9, 0.0, nz - 0.45), PI)
	cv._lab_solid(root, Vector3(mx - 2.2, 0.9, nz - 0.45), Vector3(5.0, 1.8, 0.85))
	cv._prop(root, "self_service", Vector3(mx + 3.0, 0.0, nz - 1.3), PI)
	cv._lab_solid(root, Vector3(mx + 3.0, 0.5, nz - 1.3), Vector3(3.0, 1.0, 0.85))
	for k in 2:
		cv._prop(root, "fridge_ind", Vector3(mx - 6.6, 0.0, mz + 2.2 - float(k) * 1.2), PI / 2.0)
		cv._lab_solid(root, Vector3(mx - 6.6, 1.0, mz + 2.2 - float(k) * 1.2), Vector3(0.85, 2.0, 0.95))
	for k in 3:
		cv._room_neon(root, Vector3(mx - 4.0 + float(k) * 4.0, 3.0, mz - 1.0), true, 1.4, 1.2)
	_light(root, Vector3(mx, 2.8, mz + 2.0), Color(1.0, 0.85, 0.6), 0.7, 8.0)
	cv._label(root, "СТОЛОВАЯ  -  CANTEEN", Vector3(mx - 3.0, 2.7, mz + 4.54), PI, 0.2, Color(0.95, 0.9, 0.7, 0.95), true)
	cv._label(root, "SERVING 12:00 - 14:00  /  18:00 - 20:00", Vector3(mx + 3.0, 2.1, mz + 4.54), PI, 0.06, Color(0.9, 0.9, 0.85, 0.95))
	cv._label(root, "CLEAN YOUR TRAY", Vector3(mx + 3.0, 1.9, mz + 4.54), PI, 0.07, Color(0.6, 0.06, 0.04, 0.9))
	cv._label(root, "ХОЛОДИЛЬНИК", Vector3(mx - 6.99, 2.3, mz + 1.6), PI / 2.0, 0.07, Color(0.2, 0.2, 0.25, 0.9))
	# manifesti della mensa: uno grande sul fondo visibile dall'ingresso, uno vicino al banco, uno vicino all'ingresso, uno sulla parete sud
	cv._poster(root, "poster_lenin_01", Vector3(mx - 6.88, 2.0, mz - 2.0), PI / 2.0, 2.0, 0.0, "frame", 0.9)
	cv._poster(root, "poster_partito_01", Vector3(mx + 5.9, 1.75, mz + 4.4), PI, 1.3, 0.03, "tape", 0.85)
	cv._poster(root, "poster_falcemartello_01", Vector3(mx + 6.88, 1.75, mz - 3.0), -PI / 2.0, 1.3, -0.04, "tape", 0.85)
	cv._poster(root, "poster_partito_01", Vector3(mx - 2.0, 1.75, mz - 4.4), 0.0, 1.3, 0.05, "tape", 0.85)
	# segreto 2 (idea A): bozzolo di ragno nell'angolo della mensa; col pugnale si taglia e dentro c'e' un badge con il sigillo 2
	var cocoon := cv._prop(root, "nest_cocoon", Vector3(mx - 6.2, 0.0, mz + 3.9), 0.6)      # Stesso look scuro del nido, non piu' il vecchio nido verde-bianco
	cocoon.scale = Vector3.ONE * 0.8
	NestEgg._fix_mats(cocoon)
	var cit := Interactable.new()
	cit.prompt = "LBL_COCOON"
	cit.reach = 2.0
	cit.position = Vector3(mx - 6.0, 0.9, mz + 3.7)
	cit.callback = func():
		if Secrets.seals.has(2):
			return
		if GameState.has_dagger:
			GameState.say("MSG_COCOON_CUT")
			var shell_ps := load("res://assets/models/props/nest_cocoon_shell.glb") as PackedScene
			if shell_ps != null and is_instance_valid(cocoon):      # bozzolo squarciato dal pugnale (stesso modello del nido)
				var shell_i := shell_ps.instantiate() as Node3D
				shell_i.position = cocoon.position
				shell_i.rotation = cocoon.rotation
				shell_i.scale = cocoon.scale
				cocoon.get_parent().add_child(shell_i)
				NestEgg._fix_mats(shell_i)
				cocoon.queue_free()
			else:
				cocoon.scale = Vector3.ONE * 0.6
			Secrets.claim_seal(2)
		else:
			GameState.say("MSG_COCOON_NO")
	root.add_child(cit)
	Secrets.register_spot("seal2", cit)
	# un osso sotto il tavolo vicino ai frigoriferi (omaggio per Rex)
	cv._prop(root, "bone", Vector3(mx - 5.9, 0.0, mz - 2.5), 0.7)
	var bone_i := Interactable.new()
	bone_i.prompt = "LBL_BONE"
	bone_i.reach = 1.8
	bone_i.once = true
	bone_i.position = Vector3(mx - 5.9, 0.3, mz - 2.5)
	bone_i.callback = func():
		Sfx.play("pickup", -8.0, 0.7)
		GameState.say("MSG_BONE")
	root.add_child(bone_i)
	# la chiave del pannello di controllo del reattore: su un tavolo della mensa, ben visibile, ruota in verticale
	var rk := Pickup.make("reactorkey")
	rk.position = Vector3(cols[1], 1.35, rows[1])
	rk.on_collect = func():
		cv.reactor_key = true
		GameState.key_found("reactor")
		GameState.say("MSG_REACTORKEY")
	root.add_child(rk)
	cv.reactor_key_pickup = rk
	cv.room_pts["key_reactor"] = [root, Vector3(cols[1] + 2.4, 0.15, rows[1])]
	cv.room_pts["mensa"] = [root, Vector3(mx + 5.5, 0.15, mz - 3.0)]
	cv.room_pts["bone"] = [root, Vector3(mx - 3.6, 0.15, mz - 2.5)]
	# --- alloggi (est del corridoio): 14 x 9
	var ax := cxm + 1.3 + 7.0 - 0.1
	cv._lab_shell(root, Vector3(ax, 0, mz), Vector3(14.0, 3.2, 9.0), wall_m, floor_m, 207, 1)
	for k in 5:
		cv._prop(root, "bunk_a" if k % 2 == 0 else "bunk_b", Vector3(ax - 5.3 + float(k) * 2.3, 0.0, mz - 3.55), 0.0)
		cv._lab_solid(root, Vector3(ax - 5.3 + float(k) * 2.3, 0.9, mz - 3.55), Vector3(2.0, 1.8, 0.9))
		cv._prop(root, "bunk_b" if k % 2 == 0 else "bunk_a", Vector3(ax - 5.3 + float(k) * 2.3, 0.0, mz + 3.55), PI)
		cv._lab_solid(root, Vector3(ax - 5.3 + float(k) * 2.3, 0.9, mz + 3.55), Vector3(2.0, 1.8, 0.9))
	for k in range(1, 4):
		cv._prop(root, "locker2", Vector3(ax + 6.55, 0.0, mz - 2.4 + float(k) * 1.6), -PI / 2.0)
		cv._lab_solid(root, Vector3(ax + 6.55, 0.9, mz - 2.4 + float(k) * 1.6), Vector3(0.45, 1.8, 0.85))
	# bagno nell'angolo nord-est: doccia con tendina, wc, lavabo con specchio
	cv._prop(root, "shower", Vector3(ax + 6.45, 0.0, mz - 3.95), -PI / 2.0)
	cv._lab_solid(root, Vector3(ax + 6.45, 1.0, mz - 3.95), Vector3(0.95, 2.0, 0.95))
	cv._prop(root, "toilet", Vector3(ax + 6.7, 0.0, mz - 2.95), -PI / 2.0)
	cv._lab_solid(root, Vector3(ax + 6.6, 0.45, mz - 2.95), Vector3(0.6, 0.9, 0.45))
	cv._prop(root, "sink_mirror", Vector3(ax + 6.7, 0.0, mz - 2.0), -PI / 2.0)
	var smir := Mirror.make(Vector2(0.44, 0.64))      # Vetro riflettente sopra il quadro dipinto del lavabo (modello sink_mirror, faccia a 0,27 m dal centro)
	smir.name = "SpecchioAlloggi"
	smir.position = Vector3(ax + 6.7 + 0.267, 1.5, mz - 2.0)
	smir.rotation.y = -PI / 2.0
	root.add_child(smir)
	cv._lab_solid(root, Vector3(ax + 6.6, 0.5, mz - 2.0), Vector3(0.5, 1.0, 0.6))
	cv._label(root, "ТУАЛЕТ  /  WC", Vector3(ax + 6.9, 2.35, mz - 3.0), -PI / 2.0, 0.1, Color(0.95, 0.9, 0.7, 0.95), true)
	# radio da campo sul tavolo di mezzo e tavolino con sedie, lampada, foto appese
	cv._prop(root, "coffee_table", Vector3(ax - 1.0, 0.0, mz), 0.0)
	cv._prop(root, "radio", Vector3(ax - 1.0, 0.43, mz), 0.7)
	cv._prop(root, "chair_m", Vector3(ax - 1.0, 0.0, mz - 0.8), 0.0)
	cv._prop(root, "chair_m", Vector3(ax - 1.0, 0.0, mz + 0.8), PI)
	cv._prop(root, "floor_lamp", Vector3(ax - 5.8, 0.0, mz + 0.5), 0.0)
	cv._prop(root, "coat_stand", Vector3(ax - 6.4, 0.0, mz - 1.8), 0.0)
	cv._prop(root, "plant_dry", Vector3(ax - 6.4, 0.0, mz + 2.2), 0.0)
	for k in 3:
		cv._room_neon(root, Vector3(ax - 4.0 + float(k) * 4.0, 3.0, mz), true, 1.4, 1.0)
	_light(root, Vector3(ax - 5.8, 1.5, mz + 0.5), Color(1.0, 0.85, 0.55), 0.7, 4.0)
	cv._label(root, "ОБЩЕЖИТИЕ  -  DORMITORY 2", Vector3(ax + 1.0, 2.7, mz + 4.54), PI, 0.18, Color(0.95, 0.9, 0.7, 0.95), true)
	cv._label(root, "BUG HUNT - TEAM 4 - OFF DUTY", Vector3(ax + 1.0, 2.35, mz - 4.54), 0.0, 0.1, Color(0.9, 0.7, 0.1, 0.92), true)
	cv._label(root, "LIGHTS OUT 22:00", Vector3(ax + 5.0, 2.2, mz + 4.54), PI, 0.07, Color(0.6, 0.06, 0.04, 0.9))
	cv._label(root, "НЕ КУРИТЬ", Vector3(ax - 5.0, 2.3, mz + 4.54), PI, 0.09, Color(0.6, 0.06, 0.04, 0.9))
	# pubblicita' retro sopra i letti, stile nastro adesivo, scolorite
	cv._poster(root, "pubblicita_retro_01", Vector3(ax - 2.3, 2.3, mz + 4.4), PI, 0.8, 0.04, "tape", 0.72)
	cv._poster(root, "pubblicita_retro_03", Vector3(ax - 3.0, 2.3, mz - 4.4), 0.0, 0.8, -0.03, "tape", 0.72)
	cv._poster(root, "pubblicita_retro_02", Vector3(ax + 3.2, 2.3, mz + 4.4), PI, 0.8, -0.05, "tape", 0.72)
	cv.track_boxes = {"mess": Rect2(mx - 7.0, mz - 4.5, 14.0, 9.0), "dorm": Rect2(ax - 7.0, mz - 4.5, 14.0, 9.0)}      # Stanze segnalate dal drone
	cv.room_pts["alloggi"] = [root, Vector3(ax - 5.0, 0.15, mz - 0.5)]
	cv.room_pts["stazione2"] = [root, Vector3(mid - 9.0, 0.15, tz + 4.2)]
	cv.room_pts["stazione2b"] = [root, Vector3(mid + 9.0, 0.15, tz + 4.2)]
	return root
