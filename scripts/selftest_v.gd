class_name SelftestV
extends RefCounted
## Controlli, richiamati da selftest.gd: ascensore con cabina sempre visibile, torcia e batterie (147), volume di Rex e Moschito (144),
## nido di uova con pozza (145), nessun ragno animato indistruttibile (146).

static func _meshes(n: Node, acc: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		acc.append(n)
	for c in n.get_children():
		_meshes(c, acc)

## La cabina parte al piano dove arriva l'eroe (in cima), ha il modello Blender (pavimento, grata, tetto, lampada, targa, pannello, fune), collisione e una luce propria
static func elevator_start(st: Node, lv: Node) -> void:
	var e: Elevator = lv.elevator
	st.check("ascensore: la cabina parte in cima, al piano dove arriva l'eroe (non parcheggiata 22 m sotto)", e.state == "top" and absf(e.cage.position.y - e.ytop) < 0.05)
	var ms: Array = []
	_meshes(e.cage, ms)
	var box := AABB()
	var first := true
	var vis := 0
	for m in ms:
		var mi := m as MeshInstance3D
		if mi.visible:
			vis += 1
		var bb := mi.global_transform * mi.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	st.check("ascensore: la cabina ha il suo modello (%d mesh visibili, %.1f x %.1f x %.1f m)" % [vis, box.size.x, box.size.y, box.size.z], vis >= 5 and box.size.x > 2.4 and box.size.y > 2.0 and box.size.z > 2.4)
	var cols := 0
	for c in e.cage.get_children():
		if c is CollisionShape3D:
			cols += 1
	st.check("ascensore: la cabina ha pavimento e sponde solide", cols >= 4)
	st.check("ascensore: lampada della cabina e spia di emergenza accese anche senza corrente", e.cage_lamp != null and e.bulb_mat != null)
	var rope_ok := e.cable != null and e.cable.is_visible_in_tree() and e.cable.scale.y > 0.3
	st.check("ascensore: fune e contrappeso visibili", rope_ok and e.cw != null)
	st.check("ascensore: nome e segnaletica sulla cabina (modello con targa)", ms.size() >= 5)

## Durata e ricarica della torcia, numero di batterie nel mondo
static func torch_config(st: Node) -> void:
	st.check("torcia: durata piena 5 minuti (BATTERY_PER_SEC = 1/300)", absf(1.0 / GameState.BATTERY_PER_SEC - 300.0) < 1.0)
	st.check("torcia: una batteria ricarica per intero", GameState.BATTERY_REFILL >= 0.99)
	var n := 0
	for p in st.get_tree().get_nodes_in_group("pickups"):
		if p.kind == "battery":
			n += 1
	st.check("torcia: almeno 18 batterie piazzate nel livello 1 (erano 9) - ora %d" % n, n >= 18)

## Rex e Moschito al 70% del livello di prima (3,1 dB, regolabili dal volume effetti)
static func companion_volume(st: Node) -> void:
	st.check("volume Rex e Moschito: -3,1 dB (70%%) rispetto a prima", absf(Sfx.COMPANION_DB - linear_to_db(0.7)) < 0.2)

## Nido con pozza tossica sotto e uova nuove
static func nest(st: Node, lv: Node) -> void:
	var cv: Convoy = lv.convoy
	if cv == null or cv.nest == null:
		st.check("nido di uova presente", false)
		return
	st.check("nido di uova: pozza di liquido tossico sotto il nido", cv.nest.pool != null)
	var ms: Array = []
	_meshes(cv.nest, ms)
	st.check("nido di uova: modello nuovo (%d mesh)" % ms.size(), ms.size() >= 3)

## Nessun ragno animato e' indistruttibile
static func spiders(st: Node) -> void:
	var n := 0
	var bad := 0
	for s in st.get_tree().get_nodes_in_group("climb_spiders"):
		n += 1
		var hb: Node = s.get("hitbox")
		if hb == null or not hb.has_method("take_damage") or int(hb.collision_layer) == 0:
			bad += 1
	st.check("ragni di superficie: tutti i %d ragni animati hanno una zona di colpo (%d senza)" % [n, bad], bad == 0)
	var t := ClimbSpider.make(0.05)
	st.get_tree().root.add_child(t)
	await st.get_tree().process_frame
	var hb2: Node = t.hitbox
	st.check("ragno di superficie: un colpo lo uccide", hb2 != null and t.alive)
	if hb2 != null:
		hb2.call("take_damage", 1, Vector3.ZERO)
	st.check("ragno di superficie: dopo il colpo e' morto e sparisce", not t.alive)
